using System.Text;

namespace Nova68.Archives;

/// <summary>A file in an archive read here whole: its path ("/" between folders), its size, time and packed size, and its bytes.</summary>
public sealed record PackedFile(string Path, long Size, DateTime Time, long Packed, Func<byte[]> Bytes, bool IsFolder = false);

/// <summary>
/// LZX archives, the Amiga's (Jonathan Forbes's LZX, 1995), as unlzx reads them: "LZX" and 7 bytes,
/// then each file's 31-byte header (its sizes, its time, its data's CRC-32, the header's own), its name
/// and its comment. Files packed together ("merged") have a packed size of 0 but the last of them,
/// whose data follows: one stream for them all, unpacked as one and shared out. Its packing is LZ77
/// in a 64 KB window, in blocks: each block's Huffman tree for its 256 letters and 512 matches (its
/// lengths sent through a tree of 20), the tree before kept (1), a new one (2), or a new one and
/// a tree of 8 for the offsets' last three bits (3). Each file's CRC-32 is checked.
/// </summary>
public static class Lzx
{
    /// <summary>Whether the bytes start as an LZX archive does.</summary>
    public static bool IsLzx(byte[] b) => b.Length >= 10 && b[0] == 'L' && b[1] == 'Z' && b[2] == 'X';

    /// <summary>The archive's files, in its order.</summary>
    /// <exception cref="InvalidDataException">Not an archive this reads, or damaged.</exception>
    public static List<PackedFile> Files(byte[] b)
    {
        if (!IsLzx(b)) throw new InvalidDataException("not an LZX archive");
        var files = new List<PackedFile>();
        var group = new List<(string Name, int Size, uint Crc, DateTime Time)>();
        var at = 10;
        while (at + 31 <= b.Length)
        {
            var head = b.AsSpan(at, 31).ToArray();
            var nameLength = head[30];
            var commentLength = head[14];
            if (at + 31 + nameLength + commentLength > b.Length) throw new InvalidDataException("the archive is damaged (a header)");
            var headerCrc = U32(head, 26);
            head[26] = head[27] = head[28] = head[29] = 0;
            var crc = Crc32.Update(0, head);
            crc = Crc32.Update(crc, b.AsSpan(at + 31, nameLength + commentLength));
            if (crc != headerCrc) throw new InvalidDataException("the archive is damaged (a header's CRC)");
            var name = Encoding.Latin1.GetString(b, at + 31, nameLength).Replace('\\', '/');
            var size = (int)U32(head, 2);
            var packed = (int)U32(head, 6);
            var mode = head[11];
            group.Add((name, size, U32(head, 22), Time(head)));
            at += 31 + nameLength + commentLength;
            if (packed == 0) continue;                              // (merged: its data with the last)
            if (at + packed > b.Length) throw new InvalidDataException("the archive is damaged (cut short)");
            var data = at;
            var these = group.ToArray();
            group.Clear();
            at += packed;
            var total = these.Sum(f => (long)f.Size);
            var whole = new Lazy<byte[]>(() => mode switch
            {
                0 => b.AsSpan(data, (int)Math.Min(packed, total)).ToArray(),
                2 => new Decoder(b, data, data + packed).Unpack((int)total),
                _ => throw new InvalidDataException($"packed in a way this does not read (mode {mode})"),
            });
            var start = 0;
            foreach (var f in these)
            {
                var from = start;
                var share = these.Length == 1 ? packed : packed * (long)f.Size / Math.Max(1, total);
                files.Add(new PackedFile(f.Name, f.Size, f.Time, share, () =>
                {
                    var bytes = whole.Value.AsSpan(from, f.Size).ToArray();
                    if (Crc32.Update(0, bytes) != f.Crc) throw new InvalidDataException($"{f.Name} is damaged (its CRC)");
                    return bytes;
                }));
                start += f.Size;
            }
        }
        return files;
    }

    // The packed date: day (5 bits), month (4, from 0), year (6, from 1970), hour, minute, second
    private static DateTime Time(byte[] h)
    {
        var t = (uint)(h[18] << 24 | h[19] << 16 | h[20] << 8 | h[21]);
        try
        {
            return new DateTime((int)((t >> 17) & 63) + 1970, (int)((t >> 23) & 15) + 1, Math.Max(1, (int)((t >> 27) & 31)),
                (int)((t >> 12) & 31), (int)((t >> 6) & 63), (int)(t & 63), DateTimeKind.Utc);
        }
        catch (ArgumentOutOfRangeException) { return default; }
    }

    private static uint U32(byte[] b, int at) => (uint)(b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24);

    private static readonly byte[] Bits = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14];
    private static readonly int[] Base = [0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024,
        1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 24576, 32768, 49152];

    // The stream unpacked: its bits read as unlzx reads them, 16-bit big-endian words taken from their
    // lowest bit up, the next word put above what is left
    private sealed class Decoder(byte[] input, int at, int end)
    {
        private uint _control;
        private int _shift = -16;
        private int _method, _left, _lastOffset = 1;
        private readonly byte[] _offsetLength = new byte[8];
        private readonly ushort[] _offsetTable = new ushort[128];
        private readonly byte[] _treeLength = new byte[20];
        private readonly ushort[] _treeTable = new ushort[96];
        private readonly byte[] _literalLength = new byte[768];
        private readonly ushort[] _literalTable = new ushort[5120];

        // (past its data: nothing, as unlzx reads no further than its packed size)
        private uint Byte()
        {
            var v = at < end && at < input.Length ? input[at] : 0u;
            at++;
            return v;
        }

        // Two more bytes in when fewer than none are left (as at every step of unlzx)
        private void Fill()
        {
            if (_shift >= 0) return;
            _shift += 16;
            _control += Byte() << (8 + _shift);
            _control += Byte() << _shift;
        }

        private uint Take(int n)
        {
            var v = _control & ((1u << n) - 1);
            _control >>= n;
            _shift -= n;
            Fill();
            return v;
        }

        // One bit for a code longer than its table (as unlzx: its word read in before the bit goes)
        private uint OneBit(int at)
        {
            var v = (_control >> at) & 1;
            if (_shift-- == 0)
            {
                _shift += 16;
                _control += Byte() << 24;
                _control += Byte() << 16;
            }
            _control >>= 1;
            return v;
        }

        public byte[] Unpack(int total)
        {
            var output = new byte[total];
            var pos = 0;
            Fill();
            while (pos < total)
            {
                if (_left <= 0) ReadTables();
                var stop = pos + _left;
                var start = pos;
                while (pos < stop && pos < total)
                {
                    if (at > end + 64) throw new InvalidDataException("the archive is damaged (its data ends too soon)");
                    int symbol = _literalTable[_control & 4095];
                    if (symbol >= 768)
                    {
                        _control >>= 12;
                        _shift -= 12;
                        Fill();
                        do symbol = _literalTable[(int)OneBit(0) + (symbol << 1)];
                        while (symbol >= 768);
                    }
                    else Take(_literalLength[symbol]);
                    if (symbol < 256)
                    {
                        output[pos++] = (byte)symbol;
                        continue;
                    }
                    symbol -= 256;
                    var slot = symbol & 31;
                    var offset = Base[slot];
                    int bits = Bits[slot];
                    if (bits >= 3 && _method == 3)
                    {
                        offset += (int)Take(bits - 3) << 3;
                        int aligned = _offsetTable[_control & 127];
                        offset += aligned;
                        Take(_offsetLength[aligned]);
                    }
                    else
                    {
                        offset += (int)Take(bits);
                        if (offset == 0) offset = _lastOffset;
                    }
                    _lastOffset = offset;
                    var lengthSlot = (symbol >> 5) & 15;
                    var length = Base[lengthSlot] + 3 + (int)Take(Bits[lengthSlot]);
                    for (var k = 0; k < length; k++, pos++)
                    {
                        var from = pos - offset;
                        var v = from >= 0 ? output[from] : (byte)0;
                        if (pos < total) output[pos] = v;
                    }
                }
                _left -= pos - start;
            }
            return output;
        }

        private void ReadTables()
        {
            _method = (int)Take(3);
            if (_method is < 1 or > 3) throw new InvalidDataException($"the archive is damaged (a block of kind {_method})");
            if (_method == 3)
            {
                for (var i = 0; i < 8; i++) _offsetLength[i] = (byte)Take(3);
                if (!MakeTable(8, 7, _offsetLength, _offsetTable)) throw new InvalidDataException("the archive is damaged (a table)");
            }
            _left = (int)Take(8) << 16;
            _left += (int)Take(8) << 8;
            _left += (int)Take(8);
            if (_method == 1) return;
            var pos = 0;
            var fix = 1;
            var max = 256;
            do
            {
                for (var i = 0; i < 20; i++) _treeLength[i] = (byte)Take(4);
                if (!MakeTable(20, 6, _treeLength, _treeTable)) throw new InvalidDataException("the archive is damaged (a table)");
                do
                {
                    var symbol = TreeSymbol();
                    switch (symbol)
                    {
                        case 17 or 18:
                        {
                            var bits = symbol == 17 ? 4 : 6 - fix;
                            var count = (symbol == 17 ? 3 : 19) + (int)Take(bits) + fix;
                            while (pos < max && count-- > 0) _literalLength[pos++] = 0;
                            break;
                        }
                        case 19:
                        {
                            var count = (int)OneBit(0) + 3 + fix;
                            var next = TreeSymbol();
                            var length = (byte)((_literalLength[pos] + 17 - next) % 17);
                            while (pos < max && count-- > 0) _literalLength[pos++] = length;
                            break;
                        }
                        default:
                            _literalLength[pos] = (byte)((_literalLength[pos] + 17 - symbol) % 17);
                            pos++;
                            break;
                    }
                } while (pos < max);
                fix--;
                max += 512;
            } while (max == 768);
            if (!MakeTable(768, 12, _literalLength, _literalTable)) throw new InvalidDataException("the archive is damaged (a table)");
        }

        // A symbol of the tree of 20: its table of 6 bits, then a bit at a time
        private int TreeSymbol()
        {
            int symbol = _treeTable[_control & 63];
            if (symbol >= 20)
            {
                do symbol = _treeTable[(int)OneBit(6) + (symbol << 1)];
                while (symbol >= 20);
                Take(6);
            }
            else Take(_treeLength[symbol]);
            return symbol;
        }
    }

    /// <summary>
    /// unlzx's decode table: codes of each length in turn, in the symbols' order, their bits reversed (the
    /// lowest read first); codes longer than the table go on as a tree after it → false if the lengths
    /// do not make a whole code.
    /// </summary>
    internal static bool MakeTable(int symbols, int size, byte[] length, ushort[] table)
    {
        uint pos = 0, tableMask = 1u << size, bitMask = tableMask >> 1;
        var bitNum = 1;
        static uint Reverse(uint v, int bits)
        {
            uint r = 0;
            for (var i = 0; i < bits; i++) { r = (r << 1) | (v & 1); v >>= 1; }
            return r;
        }
        for (; bitNum <= size; bitNum++, bitMask >>= 1)
            for (var symbol = 0; symbol < symbols; symbol++)
            {
                if (length[symbol] != bitNum) continue;
                var leaf = Reverse(pos, size);
                if ((pos += bitMask) > tableMask) return false;
                var step = 1u << bitNum;
                for (var fill = bitMask; fill > 0; fill--, leaf += step) table[leaf] = (ushort)symbol;
            }
        if (pos != tableMask)
        {
            for (var symbol = pos; symbol < tableMask; symbol++) table[Reverse(symbol, size)] = 0;
            var next = tableMask >> 1;
            pos <<= 16;
            tableMask <<= 16;
            bitMask = 32768;
            for (; bitNum <= 16; bitNum++, bitMask >>= 1)
                for (var symbol = 0; symbol < symbols; symbol++)
                {
                    if (length[symbol] != bitNum) continue;
                    var leaf = Reverse(pos >> 16, size);
                    for (var fill = 0; fill < bitNum - size; fill++)
                    {
                        if (table[leaf] == 0)
                        {
                            if ((next << 1) + 1 >= table.Length) return false;
                            table[next << 1] = 0;
                            table[(next << 1) + 1] = 0;
                            table[leaf] = (ushort)next++;
                        }
                        leaf = (uint)(table[leaf] << 1);
                        leaf += (pos >> (15 - fill)) & 1;
                    }
                    table[leaf] = (ushort)symbol;
                    if ((pos += bitMask) > tableMask) return false;
                }
        }
        return pos == tableMask;
    }
}

/// <summary>CRC-32 as zip and LZX have it (the reflected 0xEDB88320).</summary>
internal static class Crc32
{
    private static readonly uint[] Table = Enumerable.Range(0, 256).Select(n =>
    {
        var c = (uint)n;
        for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
        return c;
    }).ToArray();

    public static uint Update(uint crc, ReadOnlySpan<byte> data)
    {
        var c = ~crc;
        foreach (var b in data) c = Table[(c ^ b) & 255] ^ (c >> 8);
        return ~c;
    }
}
