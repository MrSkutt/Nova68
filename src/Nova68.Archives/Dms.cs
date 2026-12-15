namespace Nova68.Archives;

/// <summary>
/// DMS (Disk Masher System), the Amiga's packed disks: "DMS!" and its 56-byte header, then each
/// track's 20-byte header ("TR", its number, its lengths, how it is packed, its sums) and its data.
/// Unpacked as xDMS 1.3 does (Andre Rodrigues de la Rocha's, public domain): NOCOMP, SIMPLE (RLE),
/// QUICK, MEDIUM, DEEP (adaptive Huffman) and HEAVY 1 and 2 (LZH), each after the first with RLE
/// after it; what they learn kept from track to track while a track's flag says so. Each track's CRC
/// and sum are checked. The disk comes out as an ADF (its tracks in their places); FILE_ID.DIZ, if it
/// has one, beside it.
/// </summary>
public static class Dms
{
    public const int TrackSize = 11 * 2 * 512;                  // a double-density track, both sides

    /// <summary>Whether the bytes start as a DMS archive does.</summary>
    public static bool IsDms(byte[] b) => b.Length >= 56 && b[0] == 'D' && b[1] == 'M' && b[2] == 'S' && b[3] == '!';

    /// <summary>The disk unpacked (an ADF), and its FILE_ID.DIZ if it has one.</summary>
    /// <exception cref="InvalidDataException">Not a DMS archive this reads, or damaged.</exception>
    public static (byte[] Disk, byte[]? Diz, DateTime Time) Unpack(byte[] b)
    {
        if (!IsDms(b)) throw new InvalidDataException("not a DMS archive");
        if (Crc(b.AsSpan(4, 50)) != (b[54] << 8 | b[55])) throw new InvalidDataException("the archive is damaged (its header's CRC)");
        var info = b[10] << 8 | b[11];
        if ((info & 2) != 0) throw new InvalidDataException("it is locked with a password");
        if ((b[50] << 8 | b[51]) == 7) throw new InvalidDataException("an FMS file, not a disk");
        var time = DateTime.UnixEpoch.AddSeconds((uint)(b[12] << 24 | b[13] << 16 | b[14] << 8 | b[15]));
        var hd = (info & 16) != 0;
        var trackSize = hd ? TrackSize * 2 : TrackSize;
        var tracks = new SortedDictionary<int, byte[]>();
        byte[]? diz = null;
        var decoder = new Decoder();
        var at = 56;
        while (at + 20 <= b.Length && b[at] == 'T' && b[at + 1] == 'R')
        {
            var h = b.AsSpan(at, 20);
            if (Crc(h[..18]) != (h[18] << 8 | h[19])) throw new InvalidDataException("the archive is damaged (a track's header)");
            var number = h[2] << 8 | h[3];
            var packed = h[6] << 8 | h[7];
            var middle = h[8] << 8 | h[9];
            var size = h[10] << 8 | h[11];
            var flags = h[12];
            var mode = h[13];
            var sum = h[14] << 8 | h[15];
            var crc = h[16] << 8 | h[17];
            at += 20;
            if (at + packed > b.Length) throw new InvalidDataException("the archive is damaged (cut short)");
            var data = b.AsSpan(at, packed).ToArray();
            at += packed;
            if (Crc(data) != crc) throw new InvalidDataException($"the archive is damaged (track {number}'s CRC)");
            if (number == 80)                                     // FILE_ID.DIZ: never with the disk's state
            {
                var text = new Decoder().Track(data, middle, size, mode, flags);
                if (Sum(text) == sum) diz = text;
                continue;
            }
            if (number >= 80 || size <= 2048) continue;          // a banner, an advertising boot block
            var track = decoder.Track(data, middle, size, mode, flags);
            if (Sum(track) != sum) throw new InvalidDataException($"the archive is damaged (track {number}'s sum)");
            tracks[number] = track;
        }
        if (tracks.Count == 0) throw new InvalidDataException("a DMS archive with no tracks");
        var disk = new byte[Math.Max(80, tracks.Keys.Max() + 1) * trackSize];
        foreach (var (number, track) in tracks) track.AsSpan(0, Math.Min(track.Length, trackSize)).CopyTo(disk.AsSpan(number * trackSize));
        if (diz is not null)
        {
            var end = Array.IndexOf(diz, (byte)0);
            if (end >= 0) diz = diz[..end];
        }
        return (disk, diz, time);
    }

    private static int Sum(byte[] b)
    {
        var u = 0;
        foreach (var v in b) u += v;
        return u & 0xFFFF;
    }

    // CRC-16 (0xA001, as ARC's)
    private static readonly ushort[] CrcTable = Enumerable.Range(0, 256).Select(n =>
    {
        var c = n;
        for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xA001 ^ (c >> 1) : c >> 1;
        return (ushort)c;
    }).ToArray();

    private static int Crc(ReadOnlySpan<byte> b)
    {
        var crc = 0;
        foreach (var v in b) crc = CrcTable[(crc ^ v) & 255] ^ (crc >> 8);
        return crc;
    }

    // The tables of LZHUF's positions: the upper 6 bits from the first 8, and how many bits it took
    // (DCode: so many values, each so many times over; DLength: so many times, each length)
    private static readonly byte[] DCode = Table([(32, 1), (16, 3), (8, 8), (4, 12), (2, 24), (1, 16)], code: true);
    private static readonly byte[] DLength = Table([(32, 3), (48, 4), (64, 5), (48, 6), (48, 7), (16, 8)], code: false);

    private static byte[] Table((int Each, int Count)[] runs, bool code)
    {
        var t = new List<byte>();
        var value = 0;
        foreach (var (each, count) in runs)
            if (code)
                for (var c = 0; c < count; c++, value++)
                    for (var k = 0; k < each; k++) t.Add((byte)value);
            else
                for (var k = 0; k < each; k++) t.Add((byte)count);
        return [.. t];
    }

    // What the decrunchers keep from track to track (xDMS's globals), and each of them
    private sealed class Decoder
    {
        private readonly byte[] _text = new byte[0x3FC8 + 64];
        private int _quickLoc, _mediumLoc, _deepLoc, _heavyLoc, _heavyLast;
        private bool _deepTables;

        public Decoder() => Reset();

        // (a match may run on past a track's end: its bytes kept, as xDMS's buffer keeps them)
        private const int Overrun = 1024;

        private void Reset()
        {
            _quickLoc = 251;
            _mediumLoc = 0x3FBE;
            _heavyLast = 0;
            _heavyLoc = 0;
            _deepLoc = 0x3FC4;
            _deepTables = true;
            Array.Clear(_text);
        }

        public byte[] Track(byte[] input, int middle, int size, int mode, int flags)
        {
            byte[] result;
            switch (mode)
            {
                case 0:
                    result = input.AsSpan(0, Math.Min(size, input.Length)).ToArray();
                    if (result.Length < size) Array.Resize(ref result, size);
                    break;
                case 1: result = Rle(input, size); break;
                case 2: result = Rle(Quick(input, middle), size); break;
                case 3: result = Rle(Medium(input, middle), size); break;
                case 4: result = Rle(Deep(input, middle), size); break;
                case 5 or 6:
                    var heavy = Heavy(input, mode == 5 ? flags & 7 : flags | 8, middle);
                    if ((flags & 4) != 0) result = Rle(heavy, size);
                    else
                    {
                        result = heavy;
                        Array.Resize(ref result, size);
                    }
                    break;
                default: throw new InvalidDataException($"a track packed in a way this does not read (mode {mode})");
            }
            if ((flags & 1) == 0) Reset();
            return result;
        }

        private static byte[] Rle(byte[] input, int size)
        {
            var o = new byte[size];
            int i = 0, p = 0;
            byte In() => i < input.Length ? input[i++] : throw new InvalidDataException("the archive is damaged (a track)");
            while (p < size)
            {
                var a = In();
                if (a != 0x90) { o[p++] = a; continue; }
                var b = In();
                if (b == 0) { o[p++] = a; continue; }
                a = In();
                int n = b;
                if (b == 0xFF) n = In() << 8 | In();
                if (p + n > size) throw new InvalidDataException("the archive is damaged (a track)");
                o.AsSpan(p, n).Fill(a);
                p += n;
            }
            return o;
        }

        // ── Bits, the highest first (xDMS's getbits) ──
        private byte[] _in = [];
        private int _at;
        private uint _buffer;
        private int _count;

        private void Start(byte[] input)
        {
            _in = input;
            _at = 0;
            _buffer = 0;
            _count = 0;
            Drop(0);
        }

        private int Get(int n) => (int)((_buffer >> (_count - n)) & 0xFFFF);

        private void Drop(int n)
        {
            _count -= n;
            _buffer &= (1u << _count) - 1;
            while (_count < 16)
            {
                _buffer = (_buffer << 8) | (_at < _in.Length ? _in[_at] : 0u);
                _at++;
                _count += 8;
            }
        }

        private int Bits(int n)
        {
            var v = Get(n) & ((1 << n) - 1);
            Drop(n);
            return v;
        }

        private byte[] Quick(byte[] input, int size)
        {
            Start(input);
            var o = new byte[size + Overrun];
            var p = 0;
            while (p < size)
            {
                if (Bits(1) != 0) o[p++] = _text[_quickLoc++ & 0xFF] = (byte)Bits(8);
                else
                {
                    var j = Bits(2) + 2;
                    var i = _quickLoc - Bits(8) - 1;
                    while (j-- > 0) { var v = _text[_quickLoc++ & 0xFF] = _text[i++ & 0xFF]; if (p < o.Length) o[p] = v; p++; }
                }
            }
            _quickLoc = (_quickLoc + 5) & 0xFF;
            return o;
        }

        // An LZHUF position: its upper bits from a table, its lower read
        private int Position()
        {
            var i = Bits(8);
            var c = DCode[i] << 8;
            var j = DLength[i];
            i = ((i << j) | Bits(j)) & 0xFF;
            return c | i;
        }

        private byte[] Medium(byte[] input, int size)
        {
            Start(input);
            var o = new byte[size + Overrun];
            var p = 0;
            while (p < size)
            {
                if (Bits(1) != 0) o[p++] = _text[_mediumLoc++ & 0x3FFF] = (byte)Bits(8);
                else
                {
                    var c = Bits(8);
                    var j = DCode[c] + 3;
                    var u = DLength[c];
                    c = ((c << u) | Bits(u)) & 0xFF;
                    u = DLength[c];
                    c = (DCode[c] << 8) | (((c << u) | Bits(u)) & 0xFF);
                    var i = _mediumLoc - c - 1;
                    while (j-- > 0) { var v = _text[_mediumLoc++ & 0x3FFF] = _text[i++ & 0x3FFF]; if (p < o.Length) o[p] = v; p++; }
                }
            }
            _mediumLoc = (_mediumLoc + 66) & 0x3FFF;
            return o;
        }

        // ── DEEP: LZHUF's adaptive Huffman tree (Okumura and Yoshizaki's) ──
        private const int F = 60, Threshold = 2, NChar = 256 - Threshold + F, T = NChar * 2 - 1, R = T - 1, MaxFreq = 0x8000;
        private readonly ushort[] _freq = new ushort[T + 1];
        private readonly ushort[] _prnt = new ushort[T + NChar];
        private readonly ushort[] _son = new ushort[T];

        private void DeepTables()
        {
            for (var i = 0; i < NChar; i++)
            {
                _freq[i] = 1;
                _son[i] = (ushort)(i + T);
                _prnt[i + T] = (ushort)i;
            }
            for (int i = 0, j = NChar; j <= R; i += 2, j++)
            {
                _freq[j] = (ushort)(_freq[i] + _freq[i + 1]);
                _son[j] = (ushort)i;
                _prnt[i] = _prnt[i + 1] = (ushort)j;
            }
            _freq[T] = 0xFFFF;
            _prnt[R] = 0;
            _deepTables = false;
        }

        private byte[] Deep(byte[] input, int size)
        {
            Start(input);
            if (_deepTables) DeepTables();
            var o = new byte[size + Overrun];
            var p = 0;
            while (p < size)
            {
                int c = _son[R];
                while (c < T) c = _son[c + Bits(1)];
                c -= T;
                Update(c);
                if (c < 256) o[p++] = _text[_deepLoc++ & 0x3FFF] = (byte)c;
                else
                {
                    var j = c - 255 + Threshold;
                    var i = _deepLoc - Position() - 1;
                    while (j-- > 0) { var v = _text[_deepLoc++ & 0x3FFF] = _text[i++ & 0x3FFF]; if (p < o.Length) o[p] = v; p++; }
                }
            }
            _deepLoc = (_deepLoc + 60) & 0x3FFF;
            return o;
        }

        private void Reconstruct()
        {
            var j = 0;
            for (var i = 0; i < T; i++)
                if (_son[i] >= T)
                {
                    _freq[j] = (ushort)((_freq[i] + 1) / 2);
                    _son[j] = _son[i];
                    j++;
                }
            for (int i = 0, k2 = NChar; k2 < T; i += 2, k2++)
            {
                var f = _freq[k2] = (ushort)(_freq[i] + _freq[i + 1]);
                var k = k2 - 1;
                while (f < _freq[k]) k--;
                k++;
                var l = k2 - k;
                Array.Copy(_freq, k, _freq, k + 1, l);
                _freq[k] = f;
                Array.Copy(_son, k, _son, k + 1, l);
                _son[k] = (ushort)i;
            }
            for (var i = 0; i < T; i++)
            {
                var k = _son[i];
                if (k >= T) _prnt[k] = (ushort)i;
                else _prnt[k] = _prnt[k + 1] = (ushort)i;
            }
        }

        private void Update(int c)
        {
            if (_freq[R] == MaxFreq) Reconstruct();
            c = _prnt[c + T];
            do
            {
                var k = ++_freq[c];
                var l = c + 1;
                if (k > _freq[l])
                {
                    while (k > _freq[++l]) { }
                    l--;
                    _freq[c] = _freq[l];
                    _freq[l] = k;
                    int i = _son[c];
                    _prnt[i] = (ushort)l;
                    if (i < T) _prnt[i + 1] = (ushort)l;
                    int j = _son[l];
                    _son[l] = (ushort)i;
                    _prnt[j] = (ushort)c;
                    if (j < T) _prnt[j + 1] = (ushort)c;
                    _son[c] = (ushort)j;
                    c = l;
                }
            } while ((c = _prnt[c]) != 0);
        }

        // ── HEAVY: LZH, its trees in the track (or the last track's kept) ──
        private const int NC = 510, NPT = 20, N1 = 510, Offset = 253;
        private readonly ushort[] _left = new ushort[2 * NC - 1];
        private readonly ushort[] _right = new ushort[2 * NC - 1 + 9];
        private readonly byte[] _cLength = new byte[NC];
        private readonly byte[] _ptLength = new byte[NPT];
        private readonly ushort[] _cTable = new ushort[4096];
        private readonly ushort[] _ptTable = new ushort[256];
        private int _np;

        private byte[] Heavy(byte[] input, int flags, int size)
        {
            int mask;
            if ((flags & 8) != 0) { _np = 15; mask = 0x1FFF; }
            else { _np = 14; mask = 0x0FFF; }
            Start(input);
            if ((flags & 2) != 0)
            {
                ReadTreeC();
                ReadTreeP();
            }
            var o = new byte[size + Overrun];
            var p = 0;
            while (p < size)
            {
                var c = DecodeC();
                if (c < 256) o[p++] = _text[_heavyLoc++ & mask] = (byte)c;
                else
                {
                    var j = c - Offset;
                    var i = _heavyLoc - DecodeP() - 1;
                    while (j-- > 0) { var v = _text[_heavyLoc++ & mask] = _text[i++ & mask]; if (p < o.Length) o[p] = v; p++; }
                }
            }
            return o;
        }

        private int DecodeC()
        {
            int j = _cTable[Get(12) & 0xFFF];
            if (j < N1) Drop(_cLength[j]);
            else
            {
                Drop(12);
                var i = Get(16);
                var m = 0x8000;
                do
                {
                    j = (i & m) != 0 ? _right[j] : _left[j];
                    m >>= 1;
                } while (j >= N1);
                Drop(_cLength[j] - 12);
            }
            return j;
        }

        private int DecodeP()
        {
            int j = _ptTable[Get(8) & 0xFF];
            if (j < _np) Drop(_ptLength[j]);
            else
            {
                Drop(8);
                var i = Get(16);
                var m = 0x8000;
                do
                {
                    j = (i & m) != 0 ? _right[j] : _left[j];
                    m >>= 1;
                } while (j >= _np);
                Drop(_ptLength[j] - 8);
            }
            if (j != _np - 1)
            {
                if (j > 0) j = Bits(j - 1) | (1 << (j - 1));
                _heavyLast = j;
            }
            return _heavyLast;
        }

        private void ReadTreeC()
        {
            var n = Bits(9);
            if (n > 0)
            {
                for (var i = 0; i < n && i < NC; i++) _cLength[i] = (byte)Bits(5);
                for (var i = n; i < NC; i++) _cLength[i] = 0;
                MakeTable(NC, _cLength, 12, _cTable);
            }
            else
            {
                n = Bits(9);
                Array.Clear(_cLength);
                Array.Fill(_cTable, (ushort)n);
            }
        }

        private void ReadTreeP()
        {
            var n = Bits(5);
            if (n > 0)
            {
                for (var i = 0; i < n && i < NPT; i++) _ptLength[i] = (byte)Bits(4);
                for (var i = n; i < _np; i++) _ptLength[i] = 0;
                MakeTable(_np, _ptLength, 8, _ptTable);
            }
            else
            {
                n = Bits(5);
                Array.Clear(_ptLength);
                Array.Fill(_ptTable, (ushort)n);
            }
        }

        // xDMS's make_table: the codes laid in the table in a walk of the tree, those longer than it
        // in left and right
        private int _mtC, _mtN, _mtSize, _mtLength, _mtDepth, _mtMax, _mtAvail, _mtCode, _mtBit;
        private byte[] _mtLengths = [];
        private ushort[] _mtTable = [];

        private void MakeTable(int n, byte[] lengths, int bits, ushort[] table)
        {
            _mtN = _mtAvail = n;
            _mtLengths = lengths;
            _mtTable = table;
            _mtSize = 1 << bits;
            _mtBit = _mtSize / 2;
            _mtMax = bits + 1;
            _mtDepth = _mtLength = 1;
            _mtC = -1;
            _mtCode = 0;
            Walk();
            Walk();
            if (_mtCode != _mtSize) throw new InvalidDataException("the archive is damaged (a table)");
        }

        private int Walk()
        {
            var i = 0;
            if (_mtLength == _mtDepth)
            {
                while (++_mtC < _mtN)
                    if (_mtLengths[_mtC] == _mtLength)
                    {
                        i = _mtCode;
                        _mtCode += _mtBit;
                        if (_mtCode > _mtSize) throw new InvalidDataException("the archive is damaged (a table)");
                        while (i < _mtCode) _mtTable[i++] = (ushort)_mtC;
                        return _mtC;
                    }
                _mtC = -1;
                _mtLength++;
                _mtBit >>= 1;
            }
            _mtDepth++;
            if (_mtDepth < _mtMax)
            {
                Walk();
                Walk();
            }
            else if (_mtDepth > 32) throw new InvalidDataException("the archive is damaged (a table)");
            else
            {
                if ((i = _mtAvail++) >= 2 * _mtN - 1) throw new InvalidDataException("the archive is damaged (a table)");
                _left[i] = (ushort)Walk();
                _right[i] = (ushort)Walk();
                if (_mtCode >= _mtSize) throw new InvalidDataException("the archive is damaged (a table)");
                if (_mtDepth == _mtMax) _mtTable[_mtCode++] = (ushort)i;
            }
            _mtDepth--;
            return i;
        }
    }
}
