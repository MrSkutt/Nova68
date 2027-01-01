using System.Text;

namespace Nova68.Tests;

/// <summary>
/// Archives and disks made for the tests, as the old tools make them: LZX (its blocks of each kind,
/// matches and merged files), Amiga disks (OFS and FFS), Atari ST disks (FAT12) and MSA, DMS and zoo.
/// </summary>
internal static class ArchiveWriters
{
    // ── LZX ──────────────────────────────────────────────────────────────────

    private static readonly int[] Bits = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14];
    private static readonly int[] Base = [0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024,
        1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 24576, 32768, 49152];

    // Bits as unlzx reads them: 16-bit big-endian words, each filled from its lowest bit up
    private sealed class LzxBits
    {
        private readonly List<byte> _out = [];
        private uint _word;
        private int _count;

        public void Put(uint value, int bits)
        {
            for (var i = 0; i < bits; i++)
            {
                _word |= ((value >> i) & 1) << _count;
                if (++_count == 16) Flush();
            }
        }

        // A code: its bits as the decode table reads them, the first (its highest) first
        public void Code(uint code, int length)
        {
            for (var i = length - 1; i >= 0; i--) Put((code >> i) & 1, 1);
        }

        private void Flush()
        {
            _out.Add((byte)(_word >> 8));
            _out.Add((byte)_word);
            _word = 0;
            _count = 0;
        }

        public byte[] Done()
        {
            if (_count > 0) Flush();
            for (var i = 0; i < 8; i++) _out.Add(0);            // (unlzx reads on a little past it)
            return [.. _out];
        }
    }

    // The codes the decoder's table gives the lengths: each length in turn, in the symbols' order
    private static uint[] Codes(byte[] lengths, int tableSize)
    {
        var codes = new uint[lengths.Length];
        long pos = 0;
        for (var bit = 1; bit <= 16; bit++)
            for (var s = 0; s < lengths.Length; s++)
                if (lengths[s] == bit)
                {
                    codes[s] = (uint)(pos >> (16 - bit));
                    pos += 1L << (16 - bit);
                }
        return codes;
    }

    /// <summary>Bytes packed as LZX's mode 2: blocks of each kind in turn (2, 3, 1 …), matches found greedily.</summary>
    public static byte[] LzxPack(byte[] data)
    {
        var w = new LzxBits();
        var literal = new byte[768];
        for (var i = 0; i < 768; i++) literal[i] = (byte)(i < 256 ? 9 : 10);   // (a whole code: 256/512 + 512/1024)
        var literalCodes = Codes(literal, 12);
        var last = new byte[768];
        var pos = 0;
        var blockNumber = 0;
        var head = new Dictionary<int, List<int>>();
        while (pos < data.Length)
        {
            var kinds = new[] { 2, 3, 1 };
            var kind = blockNumber == 0 ? 2 : kinds[blockNumber % 3];
            blockNumber++;
            var blockSize = Math.Min(data.Length - pos, 3000 + 1700 * blockNumber);
            // the block's symbols first, so that its length is known
            var symbols = new List<(int Symbol, int OffsetExtra, int OffsetBits, int Aligned, int LengthExtra, int LengthBits)>();
            var end = pos + blockSize;
            var p = pos;
            while (p < end)
            {
                var (bestLength, bestOffset) = (0, 0);
                if (p + 3 <= end)
                {
                    var key = data[p] | data[p + 1] << 8 | data[p + 2] << 16;
                    if (head.TryGetValue(key, out var places))
                        for (var k = places.Count - 1; k >= 0 && k >= places.Count - 32; k--)
                        {
                            var from = places[k];
                            if (p - from > 65000) break;
                            var n = 0;
                            while (n < 255 && p + n < end && data[from + n] == data[p + n]) n++;
                            if (n > bestLength) (bestLength, bestOffset) = (n, p - from);
                        }
                }
                var stop = bestLength >= 3 ? p + bestLength : p + 1;
                for (var q = p; q < stop; q++)
                    if (q + 3 <= data.Length)
                    {
                        var key = data[q] | data[q + 1] << 8 | data[q + 2] << 16;
                        if (!head.TryGetValue(key, out var list)) head[key] = list = [];
                        list.Add(q);
                    }
                if (bestLength < 3)
                {
                    symbols.Add((data[p], 0, 0, -1, 0, 0));
                    p++;
                    continue;
                }
                var slot = 1;
                while (slot < 31 && Base[slot + 1] <= bestOffset) slot++;
                var extra = bestOffset - Base[slot];
                var lengthSlot = 0;
                while (lengthSlot < 15 && Base[lengthSlot + 1] <= bestLength - 3) lengthSlot++;
                var aligned = kind == 3 && Bits[slot] >= 3;
                symbols.Add((256 + (lengthSlot << 5 | slot), aligned ? extra >> 3 : extra, aligned ? Bits[slot] - 3 : Bits[slot],
                    aligned ? extra & 7 : -1, bestLength - 3 - Base[lengthSlot], Bits[lengthSlot]));
                p += bestLength;
            }
            // its header: the kind, (aligned: 8 lengths of 3), its length, (new trees: its lengths)
            w.Put((uint)kind, 3);
            if (kind == 3) for (var i = 0; i < 8; i++) w.Put(3, 3);
            w.Put((uint)(blockSize >> 16) & 255, 8);
            w.Put((uint)(blockSize >> 8) & 255, 8);
            w.Put((uint)blockSize & 255, 8);
            if (kind != 1)
                foreach (var (from, to) in new[] { (0, 256), (256, 768) })
                {
                    // each length as its change from the one before ((old − new) mod 17), through a tree
                    // of 20 in which the change used and one more have codes of one bit
                    var change = (last[from] - literal[from] + 17) % 17;
                    var other = change == 0 ? 1 : 0;
                    var tree = new byte[20];
                    tree[change] = 1;
                    tree[other] = 1;
                    foreach (var l in tree) w.Put(l, 4);
                    var treeCodes = Codes(tree, 6);
                    for (var s = from; s < to; s++) w.Code(treeCodes[change], 1);
                }
            Array.Copy(literal, last, 768);
            foreach (var s in symbols)
            {
                w.Code(literalCodes[s.Symbol], literal[s.Symbol]);
                if (s.Symbol < 256) continue;
                w.Put((uint)s.OffsetExtra, s.OffsetBits);
                if (s.Aligned >= 0) w.Code((uint)s.Aligned, 3);
                w.Put((uint)s.LengthExtra, s.LengthBits);
            }
            pos = end;
        }
        return w.Done();
    }

    /// <summary>An LZX archive of the files, those named together packed as one ("merged"), the rest alone; mode 0 those listed as stored.</summary>
    public static byte[] Lzx(IEnumerable<(string Name, byte[] Data)[]> groups, ISet<string>? stored = null)
    {
        var o = new List<byte> { (byte)'L', (byte)'Z', (byte)'X', 0x0C, 0x0A, 0x00, 0x04, 0x0A, 0x00, 0x00 };
        foreach (var group in groups)
        {
            var store = stored is not null && group.Any(f => stored.Contains(f.Name));
            var whole = group.SelectMany(f => f.Data).ToArray();
            var packed = store ? whole : LzxPack(whole);
            for (var i = 0; i < group.Length; i++)
            {
                var (name, data) = group[i];
                var h = new byte[31];
                h[0] = 0x0F;
                W32(h, 2, (uint)data.Length);
                W32(h, 6, i == group.Length - 1 ? (uint)packed.Length : 0);
                h[10] = 10;                                     // (an Amiga's)
                h[11] = (byte)(store ? 0 : 2);
                h[12] = (byte)(group.Length > 1 ? 1 : 0);
                h[15] = 0x0A;
                var date = (uint)(15 << 27 | 11 << 23 | (1996 - 1970) << 17 | 13 << 12 | 37 << 6 | 21);
                h[18] = (byte)(date >> 24); h[19] = (byte)(date >> 16); h[20] = (byte)(date >> 8); h[21] = (byte)date;
                W32(h, 22, Crc32(data));
                var nameBytes = Encoding.Latin1.GetBytes(name);
                h[30] = (byte)nameBytes.Length;
                W32(h, 26, Crc32([.. h, .. nameBytes]));
                o.AddRange(h);
                o.AddRange(nameBytes);
            }
            o.AddRange(packed);
        }
        return [.. o];
    }

    private static void W32(byte[] b, int at, uint v) { b[at] = (byte)v; b[at + 1] = (byte)(v >> 8); b[at + 2] = (byte)(v >> 16); b[at + 3] = (byte)(v >> 24); }

    public static uint Crc32(byte[] data)
    {
        var c = 0xFFFFFFFFu;
        foreach (var b in data)
        {
            c ^= b;
            for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
        }
        return ~c;
    }

    /// <summary>Something to pack: text that repeats with changes, and bytes that do not.</summary>
    public static byte[] Sample(int size, int seed)
    {
        var r = new Random(seed);
        var words = new[] { "Amiga ", "Nova ", "68040 ", "blitter ", "copper ", "sprite ", "LZX ", "Aminet\n", "disk ", "1996 " };
        var b = new List<byte>();
        while (b.Count < size)
        {
            if (r.Next(12) == 0) for (var i = 0; i < 40; i++) b.Add((byte)r.Next(256));
            else b.AddRange(Encoding.ASCII.GetBytes(words[r.Next(words.Length)]));
        }
        return [.. b.Take(size)];
    }

    // ── Amiga disks (ADF) ────────────────────────────────────────────────────

    /// <summary>An Amiga double-density disk with AmigaDOS (FFS or OFS), its files (paths with "/", a folder each part before the last).</summary>
    public static byte[] Adf(string name, bool ffs, params (string Path, byte[] Data)[] files)
    {
        var d = new byte[1760 * 512];
        d[0] = (byte)'D'; d[1] = (byte)'O'; d[2] = (byte)'S'; d[3] = (byte)(ffs ? 1 : 0);
        var next = 882;
        var folders = new Dictionary<string, int> { [""] = 880 };
        void L(int block, int at, int v) { var p = block * 512 + at; d[p] = (byte)(v >> 24); d[p + 1] = (byte)(v >> 16); d[p + 2] = (byte)(v >> 8); d[p + 3] = (byte)v; }
        int G(int block, int at) { var p = block * 512 + at; return d[p] << 24 | d[p + 1] << 16 | d[p + 2] << 8 | d[p + 3]; }
        void Sum(int block)
        {
            L(block, 20, 0);
            uint sum = 0;
            for (var i = 0; i < 512; i += 4) sum += (uint)G(block, i);
            L(block, 20, (int)(0 - sum));
        }
        void Name(int block, string n)
        {
            var b = Encoding.Latin1.GetBytes(n);
            d[block * 512 + 432] = (byte)b.Length;
            b.CopyTo(d, block * 512 + 433);
        }
        void Dates(int block) { L(block, 420, 6923); L(block, 424, 13 * 60 + 37); L(block, 428, 21 * 50); }   // 1996-12-15 13:37:21
        static int Hash(string n)
        {
            var h = n.Length;
            foreach (var c in n) h = (h * 13 + char.ToUpperInvariant(c)) & 0x7FF;
            return h % 72;
        }
        void Link(int folder, int entry, string n)
        {
            var slot = 24 + Hash(n) * 4;
            L(entry, 496, G(folder, slot));                     // (at its chain's head)
            L(folder, slot, entry);
            L(entry, 500, folder);
        }
        L(880, 0, 2); L(880, 12, 72); L(880, 312, -1); L(880, 316, 881); L(880, 508, 1);
        Name(880, name);
        Dates(880);
        int Folder(string path)
        {
            if (folders.TryGetValue(path, out var b)) return b;
            var cut = path.LastIndexOf('/');
            var parent = Folder(cut < 0 ? "" : path[..cut]);
            var n = cut < 0 ? path : path[(cut + 1)..];
            b = next++;
            L(b, 0, 2); L(b, 4, b); L(b, 508, 2);
            Name(b, n);
            Dates(b);
            Link(parent, b, n);
            folders[path] = b;
            return b;
        }
        var headers = new List<int>();
        foreach (var (path, data) in files)
        {
            var cut = path.LastIndexOf('/');
            var folder = Folder(cut < 0 ? "" : path[..cut]);
            var n = cut < 0 ? path : path[(cut + 1)..];
            var header = next++;
            headers.Add(header);
            L(header, 0, 2); L(header, 4, header); L(header, 324, data.Length); L(header, 508, -3);
            Name(header, n);
            Dates(header);
            Link(folder, header, n);
            var per = ffs ? 512 : 488;
            var blocks = new List<int>();
            for (var at = 0; at < data.Length; at += per)
            {
                var b = next++;
                blocks.Add(b);
                var part = data.AsSpan(at, Math.Min(per, data.Length - at));
                if (ffs) part.CopyTo(d.AsSpan(b * 512));
                else
                {
                    L(b, 0, 8); L(b, 4, header); L(b, 8, blocks.Count); L(b, 12, part.Length);
                    part.CopyTo(d.AsSpan(b * 512 + 24));
                }
            }
            if (!ffs)
                for (var i = 0; i < blocks.Count; i++)
                {
                    L(blocks[i], 16, i + 1 < blocks.Count ? blocks[i + 1] : 0);
                    Sum(blocks[i]);
                }
            L(header, 16, blocks.Count > 0 ? blocks[0] : 0);
            // its list of blocks: 72 in the header, the rest in extension blocks
            var list = header;
            for (var i = 0; i < blocks.Count; i += 72)
            {
                if (i > 0)
                {
                    var ext = next++;
                    L(ext, 0, 16); L(ext, 4, ext); L(ext, 500, header); L(ext, 508, -3);
                    L(list, 504, ext);
                    if (list != header) Sum(list);
                    list = ext;
                }
                var count = Math.Min(72, blocks.Count - i);
                L(list, 8, count);
                for (var k = 0; k < count; k++) L(list, 308 - k * 4, blocks[i + k]);
            }
            if (list != header) Sum(list);
        }
        foreach (var b in folders.Values.Concat(headers)) Sum(b);
        return d;
    }

    // ── DMS ──────────────────────────────────────────────────────────────────

    private static readonly ushort[] Crc16Table = Enumerable.Range(0, 256).Select(n =>
    {
        var c = n;
        for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xA001 ^ (c >> 1) : c >> 1;
        return (ushort)c;
    }).ToArray();

    public static int Crc16(ReadOnlySpan<byte> b)
    {
        var crc = 0;
        foreach (var v in b) crc = Crc16Table[(crc ^ v) & 255] ^ (crc >> 8);
        return crc;
    }

    // DMS's run-length packing: 90 00 a 90 itself, 90 n v a run, 90 FF v hi lo a long one
    private static byte[] DmsRle(byte[] b)
    {
        var o = new List<byte>();
        for (var i = 0; i < b.Length;)
        {
            var run = 1;
            while (i + run < b.Length && b[i + run] == b[i] && run < 65535) run++;
            if (run >= 4)
            {
                o.Add(0x90);
                if (run < 255) o.Add((byte)run);
                else { o.Add(0xFF); }
                o.Add(b[i]);
                if (run >= 255) { o.Add((byte)(run >> 8)); o.Add((byte)run); }
                i += run;
            }
            else
            {
                if (b[i] == 0x90) { o.Add(0x90); o.Add(0); } else o.Add(b[i]);
                i++;
            }
        }
        return [.. o];
    }

    // DMS's QUICK, its letters only (a 1 and 8 bits each, the highest bit first)
    private static byte[] DmsQuick(byte[] b)
    {
        var o = new List<byte>();
        int acc = 0, count = 0;
        void Put(int v, int n)
        {
            for (var i = n - 1; i >= 0; i--)
            {
                acc = acc << 1 | ((v >> i) & 1);
                if (++count == 8) { o.Add((byte)acc); acc = 0; count = 0; }
            }
        }
        foreach (var v in b) { Put(1, 1); Put(v, 8); }
        if (count > 0) Put(0, 8 - count);
        for (var i = 0; i < 4; i++) o.Add(0);
        return [.. o];
    }

    /// <summary>An Amiga disk packed as DMS: its tracks NOCOMP, SIMPLE and QUICK in turn; FILE_ID.DIZ after them if given.</summary>
    public static byte[] Dms(byte[] disk, string? diz = null)
    {
        var o = new List<byte>();
        var head = new byte[56];
        "DMS!"u8.CopyTo(head);
        var date = (uint)(new DateTime(1993, 4, 8, 12, 0, 0, DateTimeKind.Utc) - DateTime.UnixEpoch).TotalSeconds;
        head[12] = (byte)(date >> 24); head[13] = (byte)(date >> 16); head[14] = (byte)(date >> 8); head[15] = (byte)date;
        head[19] = 79;
        var c = Crc16(head.AsSpan(4, 50));
        head[54] = (byte)(c >> 8); head[55] = (byte)c;
        o.AddRange(head);
        void Track(int number, byte[] track, int mode)
        {
            byte[] packed, middle;
            switch (mode)
            {
                case 0: packed = middle = track; break;
                case 1: packed = middle = DmsRle(track); break;
                default: middle = DmsRle(track); packed = DmsQuick(middle); break;
            }
            var h = new byte[20];
            h[0] = (byte)'T'; h[1] = (byte)'R';
            h[2] = (byte)(number >> 8); h[3] = (byte)number;
            h[6] = (byte)(packed.Length >> 8); h[7] = (byte)packed.Length;
            h[8] = (byte)(middle.Length >> 8); h[9] = (byte)middle.Length;
            h[10] = (byte)(track.Length >> 8); h[11] = (byte)track.Length;
            h[13] = (byte)mode;
            var sum = track.Sum(v => v) & 0xFFFF;
            h[14] = (byte)(sum >> 8); h[15] = (byte)sum;
            var dc = Crc16(packed);
            h[16] = (byte)(dc >> 8); h[17] = (byte)dc;
            var hc = Crc16(h.AsSpan(0, 18));
            h[18] = (byte)(hc >> 8); h[19] = (byte)hc;
            o.AddRange(h);
            o.AddRange(packed);
        }
        for (var t = 0; t < 80; t++) Track(t, disk.AsSpan(t * 11264, 11264).ToArray(), t % 3);
        if (diz is not null) Track(80, Encoding.ASCII.GetBytes(diz), 0);
        return [.. o];
    }

    // ── CD images (ISO 9660) ─────────────────────────────────────────────────

    /// <summary>A CD's image, its files (paths with "/", a folder each part before the last): plain names
    /// (upper case, ";1" after a file's), or Joliet's long ones in a second descriptor.</summary>
    public static byte[] Iso(bool joliet, params (string Path, byte[] Data)[] files)
    {
        const int sector = 2048;
        var folders = new List<string> { "" };
        foreach (var (path, _) in files)
        {
            var parts = path.Split('/');
            for (var k = 1; k < parts.Length; k++)
                if (string.Join('/', parts[..k]) is var f && !folders.Contains(f)) folders.Add(f);
        }
        var firstDir = joliet ? 19 : 18;                    // 16 the first descriptor, (17 Joliet's,) the last one
        var next = firstDir + folders.Count;
        var where = new Dictionary<string, int>();
        foreach (var (path, data) in files)
        {
            where[path] = next;
            next += Math.Max(1, (data.Length + sector - 1) / sector);
        }
        var d = new byte[next * sector];
        void Both32(int at, uint v)
        {
            for (var k = 0; k < 4; k++) { d[at + k] = (byte)(v >> 8 * k); d[at + 7 - k] = (byte)(v >> 8 * k); }
        }
        byte[] Name(string name, bool folder) => joliet
            ? System.Text.Encoding.BigEndianUnicode.GetBytes(name)
            : System.Text.Encoding.ASCII.GetBytes(name.ToUpperInvariant() + (folder ? "" : ";1"));
        int Record(int at, byte[] name, int extent, int size, bool folder)
        {
            var len = 33 + name.Length;
            len += len & 1;
            d[at] = (byte)len;
            Both32(at + 2, (uint)extent);
            Both32(at + 10, (uint)size);
            byte[] when = [99, 12, 31, 23, 59, 58, 0];      // 31 December 1999, 23:59:58
            when.CopyTo(d, at + 18);
            d[at + 25] = (byte)(folder ? 2 : 0);
            d[at + 28] = 1; d[at + 31] = 1;
            d[at + 32] = (byte)name.Length;
            name.CopyTo(d, at + 33);
            return at + len;
        }
        string Parent(string f) => f.Contains('/') ? f[..f.LastIndexOf('/')] : "";
        for (var k = 0; k < folders.Count; k++)
        {
            var folder = folders[k];
            var at = (firstDir + k) * sector;
            at = Record(at, [0], firstDir + k, sector, true);
            at = Record(at, [1], firstDir + folders.IndexOf(Parent(folder)), sector, true);
            foreach (var sub in folders.Where(f => f != "" && Parent(f) == folder))
                at = Record(at, Name(sub[(sub.LastIndexOf('/') + 1)..], true), firstDir + folders.IndexOf(sub), sector, true);
            foreach (var (path, data) in files.Where(f => Parent(f.Path) == folder))
            {
                at = Record(at, Name(path[(path.LastIndexOf('/') + 1)..], false), where[path], data.Length, false);
                data.CopyTo(d, where[path] * sector);
            }
            if (at > (firstDir + k + 1) * sector) throw new InvalidOperationException("full");
        }
        void Descriptor(int at, byte type)
        {
            d[at] = type;
            "CD001"u8.CopyTo(d.AsSpan(at + 1));
            d[at + 6] = 1;
            Both32(at + 80, (uint)next);
            Record(at + 156, [0], firstDir, sector, true);
        }
        Descriptor(16 * sector, 1);
        if (joliet)
        {
            Descriptor(17 * sector, 2);
            d[17 * sector + 88] = 0x25; d[17 * sector + 89] = 0x2F; d[17 * sector + 90] = 0x45;
        }
        var end = (joliet ? 18 : 17) * sector;
        d[end] = 255;
        "CD001"u8.CopyTo(d.AsSpan(end + 1));
        d[end + 6] = 1;
        return d;
    }

    // ── Atari ST disks (FAT12) and MSA ───────────────────────────────────────

    /// <summary>A 720 KB Atari ST disk as TOS formats it, its files (paths with "/", 8.3 names, a folder each part before the last).</summary>
    public static byte[] AtariSt(params (string Path, byte[] Data)[] files)
    {
        var d = new byte[1440 * 512];
        void W16(int at, int v) { d[at] = (byte)v; d[at + 1] = (byte)(v >> 8); }
        W16(11, 512); d[13] = 2; W16(14, 1); d[16] = 2; W16(17, 112); W16(19, 1440); d[21] = 0xF9; W16(22, 5); W16(24, 9); W16(26, 2);
        const int root = 11 * 512, data = 18 * 512;
        var fat = new int[714];
        fat[0] = 0xFF9; fat[1] = 0xFFF;
        var nextCluster = 2;
        int Alloc(int clusters)
        {
            var first = nextCluster;
            for (var k = 0; k < clusters; k++) fat[nextCluster + k] = k + 1 < clusters ? nextCluster + k + 1 : 0xFFF;
            nextCluster += clusters;
            return first;
        }
        var dirs = new Dictionary<string, (int At, int Room)> { [""] = (root, 112) };
        var used = new Dictionary<string, int> { [""] = 0 };
        void Entry(string folder, string name, int attributes, int cluster, int size)
        {
            var (at, room) = dirs[folder];
            var n = used[folder]++;
            if (n >= room) throw new InvalidOperationException("full");
            var e = at + n * 32;
            var dot = name is "." or ".." ? -1 : name.IndexOf('.');
            var b = dot < 0 ? name : name[..dot];
            var x = dot < 0 ? "" : name[(dot + 1)..];
            Encoding.ASCII.GetBytes(b.PadRight(8)).CopyTo(d, e);
            Encoding.ASCII.GetBytes(x.PadRight(3)).CopyTo(d, e + 8);
            d[e + 11] = (byte)attributes;
            W16(e + 22, 13 << 11 | 37 << 5 | 10);                 // 13:37:20
            W16(e + 24, (1991 - 1980) << 9 | 6 << 5 | 17);          // 1991-06-17
            W16(e + 26, cluster);
            d[e + 28] = (byte)size; d[e + 29] = (byte)(size >> 8); d[e + 30] = (byte)(size >> 16);
        }
        string Folder(string path)
        {
            if (dirs.ContainsKey(path)) return path;
            var cut = path.LastIndexOf('/');
            var parent = Folder(cut < 0 ? "" : path[..cut]);
            var cluster = Alloc(1);
            Entry(parent, cut < 0 ? path : path[(cut + 1)..], 0x10, cluster, 0);
            dirs[path] = (data + (cluster - 2) * 1024, 32);
            used[path] = 0;
            Entry(path, ".", 0x10, cluster, 0);
            Entry(path, "..", 0x10, 0, 0);
            return path;
        }
        foreach (var (path, bytes) in files)
        {
            var cut = path.LastIndexOf('/');
            var folder = Folder(cut < 0 ? "" : path[..cut]);
            var clusters = (bytes.Length + 1023) / 1024;
            var first = clusters == 0 ? 0 : Alloc(clusters);
            Entry(folder, cut < 0 ? path : path[(cut + 1)..], 0, first, bytes.Length);
            for (var k = 0; k < clusters; k++)
                bytes.AsSpan(k * 1024, Math.Min(1024, bytes.Length - k * 1024)).CopyTo(d.AsSpan(data + (first - 2 + k) * 1024));
        }
        for (var copy = 0; copy < 2; copy++)
            for (var n = 0; n < fat.Length; n += 2)
            {
                var at = (1 + copy * 5) * 512 + n * 3 / 2;
                int a = fat[n], b = n + 1 < fat.Length ? fat[n + 1] : 0;
                d[at] = (byte)a; d[at + 1] = (byte)(a >> 8 & 15 | (b & 15) << 4); d[at + 2] = (byte)(b >> 4);
            }
        return d;
    }

    /// <summary>A disk of 9 sectors a track, 2 sides, packed as an MSA: E5 v n for runs (and for E5 itself), a track whole where that is not shorter.</summary>
    public static byte[] Msa(byte[] disk)
    {
        var o = new List<byte> { 0x0E, 0x0F, 0, 9, 0, 1, 0, 0, 0, (byte)(disk.Length / 9216 - 1) };
        for (var t = 0; t < disk.Length / 4608; t++)
        {
            var track = disk.AsSpan(t * 4608, 4608).ToArray();
            var p = new List<byte>();
            for (var i = 0; i < track.Length;)
            {
                var run = 1;
                while (i + run < track.Length && track[i + run] == track[i]) run++;
                if (run >= 4 || track[i] == 0xE5)
                {
                    p.Add(0xE5); p.Add(track[i]); p.Add((byte)(run >> 8)); p.Add((byte)run);
                    i += run;
                }
                else p.Add(track[i++]);
            }
            var body = p.Count < track.Length ? p.ToArray() : track;
            o.Add((byte)(body.Length >> 8)); o.Add((byte)body.Length);
            o.AddRange(body);
        }
        return [.. o];
    }

    // ── zoo ──────────────────────────────────────────────────────────────────

    // Zoo's LZW: 9 to 13 bits a code, the lowest first; the widths as the reader will have them
    private static byte[] ZooLzw(byte[] data)
    {
        var o = new List<byte>();
        long acc = 0;
        var count = 0;
        int bits = 9, maxCode = 512, readerFree = 258, free = 258;
        var first = true;
        var table = new Dictionary<(int, byte), int>();
        void Put(int code)
        {
            acc |= (long)code << count;
            count += bits;
            while (count >= 8) { o.Add((byte)acc); acc >>= 8; count -= 8; }
            if (code == 256) { bits = 9; maxCode = 512; readerFree = 258; first = true; return; }
            if (first) { first = false; return; }
            readerFree++;
            if (readerFree >= maxCode && bits < 13) { bits++; maxCode <<= 1; }
        }
        Put(256);
        var w = -1;
        foreach (var c in data)
        {
            if (w < 0) { w = c; continue; }
            if (table.TryGetValue((w, c), out var code)) { w = code; continue; }
            Put(w);
            table[(w, c)] = free++;
            w = c;
            if (free >= 8000)
            {
                Put(w);
                w = -1;
                Put(256);
                table.Clear();
                free = 258;
            }
        }
        if (w >= 0) Put(w);
        Put(257);
        if (count > 0) o.Add((byte)acc);
        o.Add(0); o.Add(0);
        return [.. o];
    }

    /// <summary>A zoo archive (type 2 entries): each file stored or LZW-packed, its folder in its entry.</summary>
    public static byte[] Zoo(params (string Path, byte[] Data, bool Lzw)[] files)
    {
        var o = new List<byte>();
        var text = Encoding.ASCII.GetBytes("ZOO 2.10 Archive.\x1a");
        o.AddRange(text); o.AddRange(new byte[20 - text.Length]);
        void U32(List<byte> l, uint v) { l.Add((byte)v); l.Add((byte)(v >> 8)); l.Add((byte)(v >> 16)); l.Add((byte)(v >> 24)); }
        void U16(List<byte> l, int v) { l.Add((byte)v); l.Add((byte)(v >> 8)); }
        U32(o, 0xFDC4A7DC); U32(o, 42); U32(o, unchecked((uint)-42)); o.Add(2); o.Add(0); o.Add(1); U32(o, 0); U16(o, 0); o.Add(1);
        foreach (var (path, data, lzw) in files.Append(("", [], false)))
        {
            var last = path == "";
            var cut = path.LastIndexOf('/');
            var folder = cut < 0 ? "" : path[..cut];
            var name = cut < 0 ? path : path[(cut + 1)..];
            var packed = last ? [] : lzw ? ZooLzw(data) : data;
            var variable = new List<byte> { (byte)name.Length, (byte)folder.Length };
            variable.AddRange(Encoding.ASCII.GetBytes(name)); variable.AddRange(Encoding.ASCII.GetBytes(folder));
            variable.AddRange(new byte[8]);
            var start = o.Count;
            var entryLength = 56 + variable.Count;
            var e = new List<byte>();
            U32(e, 0xFDC4A7DC); e.Add(2); e.Add((byte)(lzw ? 1 : 0));
            U32(e, last ? 0 : (uint)(start + entryLength + packed.Length));
            U32(e, last ? 0 : (uint)(start + entryLength));
            U16(e, (1991 - 1980) << 9 | 6 << 5 | 17); U16(e, 13 << 11 | 37 << 5 | 10);
            U16(e, Crc16(data)); U32(e, (uint)data.Length); U32(e, (uint)packed.Length);
            e.Add(2); e.Add(lzw ? (byte)1 : (byte)0); e.Add(0); e.Add(0); U32(e, 0); U16(e, 0);
            var shortName = Encoding.ASCII.GetBytes(name.Length > 12 ? name[..12] : name);
            e.AddRange(shortName); e.AddRange(new byte[13 - shortName.Length]);
            U16(e, variable.Count); e.Add(127); U16(e, 0);
            e.AddRange(variable);
            o.AddRange(e);
            o.AddRange(packed);
        }
        return [.. o];
    }
}
