using System.Text;

namespace Nova68.Archives;

/// <summary>A file (or a folder) in an LHA archive: its path ("/" between folders), how it is packed and where.</summary>
public sealed record LhaEntry(string Path, char Method, int Size, int Packed, DateTime Time, int Data, int Crc, bool IsFolder);

/// <summary>
/// LHA archives, as the Amiga's Aminet and YM songs have them: every file in one, its header of level
/// 0, 1 or 2 (its folders' names and its time from the extended headers), unpacked from -lh0-
/// (stored), -lh1- (LHarc 1.x's LZHUF, the Atari ST's archives) or -lh4- to -lh7- (Haruhiko
/// Okumura's ar002 decoder, the one LHA uses, in a 4 to 64 KB window). Each file's CRC-16 is checked.
/// </summary>
public static class Lha
{
    /// <summary>Whether the bytes start as an LHA archive does: "-l??-" after the header's size.</summary>
    public static bool IsLha(byte[] b) =>
        b.Length > 22 && b[2] == '-' && b[3] == 'l' && (b[4] == 'h' || b[4] == 'z') && b[6] == '-';

    /// <summary>The most a file in an archive may say it is unpacked: one that says more is damaged.</summary>
    public const int MostUnpacked = 256 << 20;

    /// <summary>The archive's first file, unpacked, at most <paramref name="most"/> bytes.</summary>
    /// <exception cref="InvalidDataException">Not an archive this reads, or its file is damaged.</exception>
    public static byte[] Unpack(byte[] b, int most = MostUnpacked)
    {
        if (!IsLha(b)) throw new InvalidDataException("not an LHA archive");
        var first = Entries(b).FirstOrDefault(e => !e.IsFolder) ?? throw new InvalidDataException("an LHA archive with no file");
        return Unpack(b, first, most);
    }

    /// <summary>The archive's files and folders, in its order.</summary>
    /// <exception cref="InvalidDataException">Not an archive this reads.</exception>
    public static List<LhaEntry> Entries(byte[] b)
    {
        try { return ReadEntries(b); }
        catch (Exception e) when (e is IndexOutOfRangeException or ArgumentException)
        {
            throw new InvalidDataException("the archive is damaged (a header)", e);
        }
    }

    private static List<LhaEntry> ReadEntries(byte[] b)
    {
        var found = new List<LhaEntry>();
        var at = 0;
        while (at + 22 <= b.Length && b[at] != 0)
        {
            if (b[at + 2] != '-' || b[at + 6] != '-') throw new InvalidDataException("the archive is damaged (a header)");
            var method = (char)b[at + 5];
            var methodName = Encoding.ASCII.GetString(b, at + 2, 5);
            var packed = U32(b, at + 7);
            var size = U32(b, at + 11);
            var level = b[at + 20];
            string name = "", folder = "";
            DateTime time;
            int data, crc;
            switch (level)
            {
                case 0:
                case 1:
                {
                    var nameLength = b[at + 21];
                    name = Encoding.Latin1.GetString(b, at + 22, nameLength);
                    time = DosTime(U32(b, at + 15));
                    // A level 0 header is its fields and the name, and what an LHarc put after them (the
                    // Atari ST's: a note, the file's attributes): its size byte says, when it is sense;
                    // else counted (some copies have its size and the packed size worn away)
                    var counted = 24 + nameLength;
                    var headerSize = level == 0 ? b[at] + 2 is var said && said >= counted && said <= counted + 128 && at + said <= b.Length ? said : counted
                        : b[at] + 2;
                    crc = U16(b, at + 22 + nameLength);
                    data = at + headerSize;
                    if (level == 0 && (packed < 0 || data + packed > b.Length)) packed = b.Length - data;
                    if (level == 1)
                    {
                        // the extended headers follow, counted in the packed size
                        var next = U16(b, at + headerSize - 2);
                        while (next > 0)
                        {
                            if (data + next > b.Length) throw new InvalidDataException("the archive ends in its header");
                            Extended(b, data, next, ref name, ref folder, ref time);
                            packed -= next;
                            var size2 = next;
                            next = U16(b, data + size2 - 2);
                            data += size2;
                        }
                    }
                    break;
                }
                case 2:
                {
                    var headerSize = U16(b, at);
                    crc = U16(b, at + 21);
                    time = DateTime.UnixEpoch.AddSeconds((uint)U32(b, at + 15));
                    var ext = at + 26;
                    var next = U16(b, at + 24);
                    while (next > 0 && ext + next <= at + headerSize)
                    {
                        Extended(b, ext, next, ref name, ref folder, ref time);
                        ext += next;
                        next = U16(b, ext - 2);
                    }
                    data = at + headerSize;
                    break;
                }
                default:
                    throw new InvalidDataException($"an LHA header of level {level}");
            }
            if (packed < 0 || packed > b.Length - data) throw new InvalidDataException("the archive is cut short");
            var path = ((folder.Length > 0 ? folder.TrimEnd('/') + "/" : "") + name).Replace('\\', '/').Trim('/');
            var isFolder = methodName == "-lhd-";
            if (path.Length > 0) found.Add(new LhaEntry(path, methodName[3] == 'z' ? (method == '4' ? 'S' : 'X') : method, size, packed, time, data, crc, isFolder));
            at = data + packed;
        }
        return found;
    }

    // An extended header (its type the first byte, its size given): a name, a folder, a time
    private static void Extended(byte[] b, int at, int size, ref string name, ref string folder, ref DateTime time)
    {
        var length = size - 3;
        if (length < 0) return;
        switch (b[at])
        {
            case 0x01: name = Encoding.Latin1.GetString(b, at + 1, length); break;
            case 0x02: folder = Encoding.Latin1.GetString(b, at + 1, length).Replace('\xFF', '/'); break;
            case 0x54 when length >= 4: time = DateTime.UnixEpoch.AddSeconds((uint)U32(b, at + 1)); break;
        }
    }

    private static DateTime DosTime(int v)
    {
        try
        {
            var date = v >> 16;
            return new DateTime(1980 + (date >> 9 & 0x7F), Math.Max(1, date >> 5 & 15), Math.Max(1, date & 31),
                v >> 11 & 31, v >> 5 & 63, (v & 31) * 2, DateTimeKind.Local).ToUniversalTime();
        }
        catch (ArgumentOutOfRangeException) { return DateTime.UnixEpoch; }
    }

    /// <summary>A file of the archive, unpacked.</summary>
    /// <exception cref="InvalidDataException">Packed in a way this does not read, or damaged.</exception>
    public static byte[] Unpack(byte[] b, LhaEntry e, int most = MostUnpacked)
    {
        if (e.IsFolder) return [];
        if (e.Size < 0 || e.Size > most) throw new InvalidDataException("the packed file is damaged (its size)");
        byte[] output;
        try { output = Unpacked(b, e); }
        catch (Exception x) when (x is IndexOutOfRangeException or ArgumentException)
        {
            throw new InvalidDataException("the packed file is damaged", x);
        }
        if (Crc16(output) != e.Crc) throw new InvalidDataException("the packed file is damaged (its CRC)");
        return output;
    }

    private static byte[] Unpacked(byte[] b, LhaEntry e) => e.Method switch
    {
        '0' => b.AsSpan(e.Data, Math.Min(e.Size, e.Packed)).ToArray(),
        '1' => Lh1(b, e.Data, e.Data + e.Packed, e.Size),
        '4' => new Decoder(b, e.Data, e.Data + e.Packed, 12, 14, 4).Decode(e.Size),
        '5' => new Decoder(b, e.Data, e.Data + e.Packed, 13, 14, 4).Decode(e.Size),
        '6' => new Decoder(b, e.Data, e.Data + e.Packed, 15, 16, 5).Decode(e.Size),
        '7' => new Decoder(b, e.Data, e.Data + e.Packed, 16, 17, 5).Decode(e.Size),
        'S' when e.Packed == e.Size => b.AsSpan(e.Data, e.Size).ToArray(),     // -lz4-: stored
        _ => throw new InvalidDataException($"-lh{e.Method}- packing, which this does not read"),
    };

    // -lh1- (LHarc 1.x's): LZHUF, its letters and lengths in an adaptive tree, its positions 12 bits
    // back in a fixed code; the window of 4 KB filled with spaces to start, written from 60 before its end
    private static byte[] Lh1(byte[] b, int start, int end, int size)
    {
        var output = new byte[size];
        var window = new byte[4096];
        Array.Fill(window, (byte)' ');
        var w = 4096 - LzHuf.F;
        var tree = new LzHuf();
        int at = start, buffer = 0, count = 0;
        int Bits(int n)
        {
            while (count < n)
            {
                buffer = buffer << 8 | (at < end ? b[at] : 0);
                at++;
                count += 8;
            }
            count -= n;
            return (buffer >> count) & ((1 << n) - 1);
        }
        for (var n = 0; n < size;)
        {
            if (at > end + 4) throw new InvalidDataException("the packed file is damaged (it ends too soon)");
            var c = tree.Symbol(() => Bits(1));
            if (c < 256)
            {
                window[w] = output[n++] = (byte)c;
                w = (w + 1) & 4095;
                continue;
            }
            var length = c - 255 + LzHuf.Threshold;
            var from = (w - LzHuf.Position(Bits, 6) - 1) & 4095;
            for (var k = 0; k < length && n < size; k++)
            {
                var x = window[from];
                from = (from + 1) & 4095;
                window[w] = output[n++] = x;
                w = (w + 1) & 4095;
            }
        }
        return output;
    }

    private static int U16(byte[] b, int o) => b[o] | b[o + 1] << 8;
    private static int U32(byte[] b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24;

    /// <summary>LHA's CRC-16 (polynomial 0xA001, reflected, from 0).</summary>
    public static int Crc16(byte[] data)
    {
        var crc = 0;
        foreach (var x in data)
        {
            crc ^= x;
            for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? crc >> 1 ^ 0xA001 : crc >> 1;
        }
        return crc;
    }

    /// <summary>The -lh4- to -lh7- decoder: LZSS in a window of 2^dicBit bytes, its codes Huffman-coded in blocks.</summary>
    private sealed class Decoder(byte[] input, int start, int end, int dicBit, int np, int pBit)
    {
        private const int MaxMatch = 256, Threshold = 3;
        private const int NC = 255 + MaxMatch + 2 - Threshold, CBit = 9;
        private const int NT = 16 + 3, TBit = 5, NPT = NT;
        private readonly int DicSize = 1 << dicBit, NP = np, PBit = pBit;

        private int _pos = start, _past;
        private int _bitBuf, _subBitBuf, _bitCount;
        private int _blockSize;
        private readonly byte[] _cLen = new byte[NC], _ptLen = new byte[NPT];
        private readonly int[] _cTable = new int[4096], _ptTable = new int[256];
        private readonly int[] _left = new int[2 * NC - 1], _right = new int[2 * NC - 1];

        public byte[] Decode(int size)
        {
            var output = new byte[size];
            var window = new byte[DicSize];
            var w = 0;
            FillBuf(16);
            for (var n = 0; n < size;)
            {
                var c = DecodeC();
                if (c <= 255)
                {
                    window[w] = output[n++] = (byte)c;
                    w = (w + 1) & (DicSize - 1);
                }
                else
                {
                    var length = c - (256 - Threshold);
                    var from = (w - DecodeP() - 1) & (DicSize - 1);
                    for (var k = 0; k < length && n < size; k++)
                    {
                        var x = window[from];
                        from = (from + 1) & (DicSize - 1);
                        window[w] = output[n++] = x;
                        w = (w + 1) & (DicSize - 1);
                    }
                }
            }
            return output;
        }

        // (a little past the end it reads zeros: it reads ahead; much past it, the file is not whole)
        private int NextByte() => _pos < end ? input[_pos++]
            : ++_past <= 16 ? 0 : throw new InvalidDataException("the packed file is damaged (it ends too soon)");

        private void FillBuf(int n)
        {
            _bitBuf = (_bitBuf << n) & 0xFFFF;
            while (n > _bitCount)
            {
                n -= _bitCount;
                _bitBuf |= (_subBitBuf << n) & 0xFFFF;
                _subBitBuf = NextByte();
                _bitCount = 8;
            }
            _bitCount -= n;
            _bitBuf |= _subBitBuf >> _bitCount;
            _subBitBuf &= (1 << _bitCount) - 1;
        }

        private int GetBits(int n)
        {
            var x = _bitBuf >> (16 - n);
            FillBuf(n);
            return x;
        }

        private int DecodeC()
        {
            if (_blockSize == 0)
            {
                _blockSize = GetBits(16);
                ReadPtLen(NT, TBit, 3);
                ReadCLen();
                ReadPtLen(NP, PBit, -1);
            }
            _blockSize--;
            var j = _cTable[_bitBuf >> 4];
            if (j >= NC)
            {
                var mask = 1 << 3;
                do
                {
                    j = (_bitBuf & mask) != 0 ? _right[j] : _left[j];
                    mask >>= 1;
                } while (j >= NC);
            }
            FillBuf(_cLen[j]);
            return j;
        }

        private int DecodeP()
        {
            var j = _ptTable[_bitBuf >> 8];
            if (j >= NP)
            {
                var mask = 1 << 7;
                do
                {
                    j = (_bitBuf & mask) != 0 ? _right[j] : _left[j];
                    mask >>= 1;
                } while (j >= NP);
            }
            FillBuf(_ptLen[j]);
            if (j != 0) j = (1 << (j - 1)) + GetBits(j - 1);
            return j;
        }

        private void ReadPtLen(int nn, int nBit, int special)
        {
            var n = GetBits(nBit);
            if (n == 0)
            {
                var c = GetBits(nBit);
                Array.Clear(_ptLen, 0, nn);
                Array.Fill(_ptTable, c);
                return;
            }
            var i = 0;
            while (i < n && i < NPT)
            {
                var c = _bitBuf >> 13;
                if (c == 7)
                {
                    var mask = 1 << 12;
                    while ((mask & _bitBuf) != 0) { mask >>= 1; c++; }
                }
                FillBuf(c < 7 ? 3 : c - 3);
                _ptLen[i++] = (byte)c;
                if (i == special)
                {
                    var zeros = GetBits(2);
                    while (--zeros >= 0 && i < NPT) _ptLen[i++] = 0;
                }
            }
            while (i < nn) _ptLen[i++] = 0;
            MakeTable(nn, _ptLen, 8, _ptTable);
        }

        private void ReadCLen()
        {
            var n = GetBits(CBit);
            if (n == 0)
            {
                var c = GetBits(CBit);
                Array.Clear(_cLen);
                Array.Fill(_cTable, c);
                return;
            }
            var i = 0;
            while (i < n && i < NC)
            {
                var c = _ptTable[_bitBuf >> 8];
                if (c >= NT)
                {
                    var mask = 1 << 7;
                    do
                    {
                        c = (_bitBuf & mask) != 0 ? _right[c] : _left[c];
                        mask >>= 1;
                    } while (c >= NT);
                }
                FillBuf(_ptLen[c]);
                if (c <= 2)
                {
                    c = c == 0 ? 1 : c == 1 ? GetBits(4) + 3 : GetBits(CBit) + 20;
                    while (--c >= 0 && i < NC) _cLen[i++] = 0;
                }
                else _cLen[i++] = (byte)(c - 2);
            }
            while (i < NC) _cLen[i++] = 0;
            MakeTable(NC, _cLen, 12, _cTable);
        }

        /// <summary>The decoding table for the code lengths: short codes looked up, long ones by a tree.</summary>
        private void MakeTable(int nChar, byte[] bitLen, int tableBits, int[] table)
        {
            var count = new int[17];
            var weight = new int[17];
            var startAt = new int[18];
            for (var i = 0; i < nChar; i++)
                if (bitLen[i] <= 16) count[bitLen[i]]++;
            for (var i = 1; i <= 16; i++) startAt[i + 1] = startAt[i] + (count[i] << (16 - i));
            if (startAt[17] != 1 << 16) throw new InvalidDataException("the packed file is damaged (a bad table)");
            var jutBits = 16 - tableBits;
            for (var i = 1; i <= tableBits; i++)
            {
                startAt[i] >>= jutBits;
                weight[i] = 1 << (tableBits - i);
            }
            for (var i = tableBits + 1; i <= 16; i++) weight[i] = 1 << (16 - i);
            var from = startAt[tableBits + 1] >> jutBits;
            for (var k = from; k < 1 << tableBits; k++) table[k] = 0;
            var avail = nChar;
            var mask = 1 << (15 - tableBits);
            for (var ch = 0; ch < nChar; ch++)
            {
                int len = bitLen[ch];
                if (len == 0) continue;
                var nextCode = startAt[len] + weight[len];
                if (len <= tableBits)
                {
                    for (var i = startAt[len]; i < nextCode; i++) table[i] = ch;
                }
                else
                {
                    // the path through the tree: the slot is table[k >> jutBits], then left or right
                    var k = startAt[len];
                    var arr = table;
                    var idx = k >> jutBits;
                    for (var i = len - tableBits; i != 0; i--)
                    {
                        if (arr[idx] == 0)
                        {
                            _right[avail] = _left[avail] = 0;
                            arr[idx] = avail++;
                        }
                        var node = arr[idx];
                        if ((k & mask) != 0) { arr = _right; idx = node; }
                        else { arr = _left; idx = node; }
                        k <<= 1;
                    }
                    arr[idx] = ch;
                }
                startAt[len] = nextCode;
            }
        }
    }
}
