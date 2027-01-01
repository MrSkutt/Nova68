namespace Nova68.Core;

/// <summary>
/// A JPEG's picture (JFIF, and as cameras and Adobe's programs write them): Huffman-coded DCT of 8 bits a
/// sample, the whole picture in one pass (baseline) or in several that refine it (progressive); greys, YCbCr
/// with its colours at the same or a lower resolution than its light (made as fine as it smoothly), RGB, and
/// a printer's four inks; with restart marks. Not the arithmetic-coded, the lossless or those of 12 bits.
/// </summary>
internal static class JpegPicture
{
    public static bool Is(byte[] b) => b.Length >= 4 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

    // A block's 64 places in the order the file has them, each its place in the block (a row after another)
    private static readonly byte[] ZigZag =
    [
        0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
    ];

    private sealed class Component
    {
        public int Id, H, V, Table;                             // how many blocks of it an MCU has across and down; its quantisation table
        public int BlocksW, BlocksH;                            // its blocks in the picture's whole MCUs
        public int OwnW, OwnH;                                  // … and when a scan has it alone
        public short[] Coefficients = [];                       // 64 a block
        public int Dc, Ac, Before;                              // a scan's tables for it, and the DC value before
        public byte[] Plane = [];                               // its samples: BlocksW × 8 across
    }

    private sealed class Huffman(byte[] values)
    {
        private readonly int[] _least = new int[17], _most = new int[17], _first = new int[17];

        public byte[] Values => values;

        public static Huffman Make(ReadOnlySpan<byte> counts, byte[] values)
        {
            var h = new Huffman(values);
            int code = 0, at = 0;
            for (var length = 1; length <= 16; length++)
            {
                h._first[length] = at;
                h._least[length] = code;
                code += counts[length - 1];
                at += counts[length - 1];
                h._most[length] = counts[length - 1] == 0 ? -1 : code - 1;
                code <<= 1;
            }
            return h;
        }

        public int Symbol(Bits bits)
        {
            var code = 0;
            for (var length = 1; length <= 16; length++)
            {
                code = code << 1 | bits.Bit();
                if (code <= _most[length])
                {
                    var n = _first[length] + code - _least[length];
                    return n < values.Length ? values[n] : throw new InvalidDataException("a damaged JPEG");
                }
            }
            throw new InvalidDataException("a damaged JPEG");
        }
    }

    // The scans' bits: the highest of a byte first; FF 00 is an FF, FF and anything else a mark, where the bits end
    private sealed class Bits(byte[] b)
    {
        public int At;
        private int _byte, _left;

        public int Bit()
        {
            if (_left == 0)
            {
                _byte = 0;
                if (At < b.Length)
                {
                    _byte = b[At];
                    if (_byte != 0xFF) At++;
                    else if (At + 1 < b.Length && b[At + 1] == 0) At += 2;
                    else _byte = 0;                             // (a mark: noughts from here, and it is left where it is)
                }
                _left = 8;
            }
            return _byte >> --_left & 1;
        }

        public int Take(int count)
        {
            var v = 0;
            for (var i = 0; i < count; i++) v = v << 1 | Bit();
            return v;
        }

        /// <summary>A value of so many bits, as JPEG has them: one that begins with a nought is negative.</summary>
        public int Value(int count)
        {
            if (count == 0) return 0;
            var v = Take(count);
            return v < 1 << count - 1 ? v - (1 << count) + 1 : v;
        }

        /// <summary>The bits left of a byte dropped, and a restart mark passed if one is next.</summary>
        public void Restart()
        {
            _left = 0;
            while (At + 1 < b.Length && b[At] == 0xFF && b[At + 1] == 0xFF) At++;
            if (At + 1 < b.Length && b[At] == 0xFF && b[At + 1] is >= 0xD0 and <= 0xD7) At += 2;
        }
    }

    /// <exception cref="InvalidDataException">Damaged, or of a kind that is not read.</exception>
    public static OldPicture Read(byte[] b)
    {
        if (!Is(b)) throw new InvalidDataException("not a JPEG");
        var quantisation = new int[4][];
        var dc = new Huffman?[4];
        var ac = new Huffman?[4];
        Component[] components = [];
        int width = 0, height = 0, mostH = 1, mostV = 1, interval = 0, adobe = -1;
        var progressive = false;
        var at = 2;
        while (at + 4 <= b.Length)
        {
            if (b[at] != 0xFF) { at++; continue; }              // (to the next mark)
            var mark = b[at + 1];
            if (mark is 0xFF) { at++; continue; }
            if (mark is 0 or 1 or >= 0xD0 and <= 0xD8) { at += 2; continue; }
            if (mark == 0xD9) break;
            var length = b[at + 2] << 8 | b[at + 3];
            var from = at + 4;
            var end = at + 2 + length;
            if (length < 2 || end > b.Length) break;            // (cut short: what there was of it)
            at = end;
            switch (mark)
            {
                case 0xDB:                                      // quantisation tables
                    while (from < end)
                    {
                        int wide = b[from] >> 4, id = b[from] & 15;
                        from++;
                        if (id > 3 || from + (wide != 0 ? 128 : 64) > end) throw new InvalidDataException("a damaged JPEG");
                        var table = quantisation[id] = new int[64];
                        for (var i = 0; i < 64; i++, from += wide != 0 ? 2 : 1) table[ZigZag[i]] = wide != 0 ? b[from] << 8 | b[from + 1] : b[from];
                    }
                    break;
                case 0xC4:                                      // Huffman tables
                    while (from + 17 <= end)
                    {
                        int kind = b[from] >> 4, id = b[from] & 15;
                        var counts = b.AsSpan(from + 1, 16);
                        var many = 0;
                        foreach (var c in counts) many += c;
                        if (kind > 1 || id > 3 || from + 17 + many > end) throw new InvalidDataException("a damaged JPEG");
                        (kind == 0 ? dc : ac)[id] = Huffman.Make(counts, b.AsSpan(from + 17, many).ToArray());
                        from += 17 + many;
                    }
                    break;
                case 0xDD:
                    if (length >= 4) interval = b[from] << 8 | b[from + 1];
                    break;
                case 0xEE:                                      // Adobe's: how its colours are kept
                    if (length >= 14 && b.AsSpan(from, 5).SequenceEqual("Adobe"u8)) adobe = b[from + 11];
                    break;
                case 0xC0 or 0xC1 or 0xC2:                      // the picture: its size and its components
                    if (components.Length > 0) throw new InvalidDataException("a JPEG of more than one picture");
                    progressive = mark == 0xC2;
                    if (length < 8 || b[from] != 8) throw new InvalidDataException("a JPEG of a depth that is not read");
                    height = b[from + 1] << 8 | b[from + 2];
                    width = b[from + 3] << 8 | b[from + 4];
                    var count = b[from + 5];
                    if (width == 0 || height == 0 || (long)width * height > 64 << 20 || count is not (1 or 3 or 4) || length < 8 + count * 3)
                        throw new InvalidDataException("a JPEG of a kind that is not read");
                    components = new Component[count];
                    for (var i = 0; i < count; i++)
                    {
                        var c = components[i] = new Component { Id = b[from + 6 + i * 3], H = b[from + 7 + i * 3] >> 4, V = b[from + 7 + i * 3] & 15, Table = b[from + 8 + i * 3] };
                        if (c.H is < 1 or > 4 || c.V is < 1 or > 4 || c.Table > 3) throw new InvalidDataException("a damaged JPEG");
                        mostH = Math.Max(mostH, c.H);
                        mostV = Math.Max(mostV, c.V);
                    }
                    if (count == 1) components[0].H = components[0].V = mostH = mostV = 1;
                    int acrossAll = (width + 8 * mostH - 1) / (8 * mostH), downAll = (height + 8 * mostV - 1) / (8 * mostV);
                    foreach (var c in components)
                    {
                        (c.BlocksW, c.BlocksH) = (acrossAll * c.H, downAll * c.V);
                        c.OwnW = ((width * c.H + mostH - 1) / mostH + 7) / 8;
                        c.OwnH = ((height * c.V + mostV - 1) / mostV + 7) / 8;
                        c.Coefficients = new short[c.BlocksW * c.BlocksH * 64];
                    }
                    break;
                case 0xC3 or >= 0xC5 and <= 0xCF:
                    throw new InvalidDataException("a JPEG of a kind that is not read (arithmetic-coded or lossless)");
                case 0xDA:                                      // a scan: its header, then its bits
                    if (components.Length == 0 || length < 6) throw new InvalidDataException("a damaged JPEG");
                    var inScan = b[from];
                    if (inScan is < 1 or > 4 || length < 6 + inScan * 2) throw new InvalidDataException("a damaged JPEG");
                    var scan = new Component[inScan];
                    for (var i = 0; i < inScan; i++)
                    {
                        scan[i] = components.FirstOrDefault(c => c.Id == b[from + 1 + i * 2]) ?? throw new InvalidDataException("a damaged JPEG");
                        (scan[i].Dc, scan[i].Ac) = (b[from + 2 + i * 2] >> 4, b[from + 2 + i * 2] & 15);
                        if (scan[i].Dc > 3 || scan[i].Ac > 3) throw new InvalidDataException("a damaged JPEG");
                    }
                    int first = b[from + 1 + inScan * 2], last = b[from + 2 + inScan * 2], high = b[from + 3 + inScan * 2] >> 4, low = b[from + 3 + inScan * 2] & 15;
                    if (!progressive) (first, last, high, low) = (0, 63, 0, 0);
                    if (first > last || last > 63 || first == 0 && last != 0 && progressive || first > 0 && inScan != 1) throw new InvalidDataException("a damaged JPEG");
                    var bits = new Bits(b) { At = end };
                    Scan(bits, scan, dc, ac, progressive, first, last, high, low, interval, width, height, mostH, mostV);
                    at = bits.At;
                    break;
            }
        }
        if (components.Length == 0) throw new InvalidDataException("a JPEG with no picture in it");

        // every block from what the scans said of it: times its quantisation table, and out of the cosines
        Span<float> block = stackalloc float[64];
        foreach (var c in components)
        {
            var table = quantisation[c.Table] ?? throw new InvalidDataException("a damaged JPEG");
            var stride = c.BlocksW * 8;
            c.Plane = new byte[stride * c.BlocksH * 8];
            for (var by = 0; by < c.BlocksH; by++)
                for (var bx = 0; bx < c.BlocksW; bx++)
                {
                    var from = (by * c.BlocksW + bx) * 64;
                    for (var i = 0; i < 64; i++) block[i] = c.Coefficients[from + i] * table[i];
                    Cosines(block);
                    for (var y = 0; y < 8; y++)
                        for (var x = 0; x < 8; x++)
                            c.Plane[(by * 8 + y) * stride + bx * 8 + x] = (byte)Math.Clamp((int)MathF.Round(block[y * 8 + x]) + 128, 0, 255);
                }
            c.Coefficients = [];
        }

        // the colours: a sample of each component for every pixel; of a coarser one, between the four of its own
        // nearest the pixel, by how near each is
        var pixels = new uint[width * height];
        var across = components.Select(c => Places(width, c.H, mostH)).ToArray();
        var down = components.Select(c => Places(height, c.V, mostV)).ToArray();
        var ycc = adobe >= 0 ? adobe != 0 : components.Length == 3 && !(components[0].Id == 'R' && components[1].Id == 'G' && components[2].Id == 'B');
        byte[]? indices = components.Length == 1 ? new byte[width * height] : null;
        Span<int> s = stackalloc int[4];
        for (var y = 0; y < height; y++)
            for (var x = 0; x < width; x++)
            {
                for (var i = 0; i < components.Length; i++)
                {
                    var c = components[i];
                    var (left, right, alongX) = (across[i].First[x], across[i].Second[x], across[i].Part[x]);
                    int upper = down[i].First[y] * c.BlocksW * 8, lower = down[i].Second[y] * c.BlocksW * 8, alongY = down[i].Part[y];
                    s[i] = alongX == 0 && alongY == 0
                        ? c.Plane[upper + left]
                        : ((c.Plane[upper + left] * (256 - alongX) + c.Plane[upper + right] * alongX) * (256 - alongY)
                            + (c.Plane[lower + left] * (256 - alongX) + c.Plane[lower + right] * alongX) * alongY + 32768) >> 16;
                }
                int r, g, bl;
                if (components.Length == 1) r = g = bl = indices![y * width + x] = (byte)s[0];
                else
                {
                    (r, g, bl) = (s[0], s[1], s[2]);
                    if (ycc)
                    {
                        float cb = s[1] - 128, cr = s[2] - 128;
                        r = Math.Clamp((int)MathF.Round(s[0] + 1.402f * cr), 0, 255);
                        g = Math.Clamp((int)MathF.Round(s[0] - 0.344136f * cb - 0.714136f * cr), 0, 255);
                        bl = Math.Clamp((int)MathF.Round(s[0] + 1.772f * cb), 0, 255);
                    }
                    if (components.Length == 4)                 // four inks, kept as how little of each (Adobe's way)
                    {
                        var k = adobe >= 0 ? s[3] : 255 - s[3];
                        if (adobe < 0 || ycc) (r, g, bl) = (255 - r, 255 - g, 255 - bl);
                        (r, g, bl) = (r * k / 255, g * k / 255, bl * k / 255);
                    }
                }
                pixels[y * width + x] = (uint)(r << 16 | g << 8 | bl);
            }
        return indices is null
            ? new OldPicture(width, height, pixels, "JPEG")
            : new OldPicture(width, height, pixels, "JPEG") { Palette = [.. Enumerable.Range(0, 256).Select(i => (uint)(i * 0x010101))], Indices = indices };
    }

    // Where each pixel's sample of a component is among the component's own, across or down: the two nearest
    // (their middles), and how far from the first to the second, in 256ths. One as fine as the picture: its own
    private static (int[] First, int[] Second, int[] Part) Places(int count, int scale, int most)
    {
        var (first, second, part) = (new int[count], new int[count], new int[count]);
        var own = (count * scale + most - 1) / most;            // (those that are of the picture: the rest fill a block)
        for (var i = 0; i < count; i++)
        {
            var place = Math.Max(0, (2 * i + 1) * scale * 128 / most - 128);
            first[i] = Math.Min(place >> 8, own - 1);
            second[i] = Math.Min(first[i] + 1, own - 1);
            part[i] = scale == most ? 0 : place & 255;
        }
        return (first, second, part);
    }

    // A scan's blocks: of one component, its own blocks a row after another; of several, MCU by MCU, each
    // component's blocks of it in turn. Baseline: a block whole. Progressive: its DC or a band of its AC,
    // first their high bits (down to Low), then a bit more at a time
    private static void Scan(Bits bits, Component[] scan, Huffman?[] dc, Huffman?[] ac, bool progressive, int first, int last, int high, int low,
        int interval, int width, int height, int mostH, int mostV)
    {
        foreach (var c in scan)
        {
            c.Before = 0;
            if ((first == 0 && high == 0 && dc[c.Dc] is null) || (last > 0 && ac[c.Ac] is null)) throw new InvalidDataException("a JPEG with a table missing");
        }
        var run = 0;                                            // blocks to come with nothing more in this band
        var alone = scan.Length == 1;
        int across = alone ? scan[0].OwnW : (width + 8 * mostH - 1) / (8 * mostH), down = alone ? scan[0].OwnH : (height + 8 * mostV - 1) / (8 * mostV);
        var units = 0;
        for (var uy = 0; uy < down; uy++)
            for (var ux = 0; ux < across; ux++)
            {
                if (interval > 0 && units > 0 && units % interval == 0)
                {
                    bits.Restart();
                    run = 0;
                    foreach (var c in scan) c.Before = 0;
                }
                units++;
                foreach (var c in scan)
                    for (var v = 0; v < (alone ? 1 : c.V); v++)
                        for (var h = 0; h < (alone ? 1 : c.H); h++)
                        {
                            var block = alone ? uy * c.BlocksW + ux : (uy * c.V + v) * c.BlocksW + ux * c.H + h;
                            var o = c.Coefficients.AsSpan(block * 64, 64);
                            if (!progressive) Whole(bits, c, dc[c.Dc]!, ac[c.Ac]!, o);
                            else if (first == 0)
                            {
                                if (high == 0) o[0] = (short)((c.Before += bits.Value(dc[c.Dc]!.Symbol(bits))) << low);
                                else if (bits.Bit() != 0) o[0] |= (short)(1 << low);
                            }
                            else if (high == 0) Band(bits, ac[c.Ac]!, o, first, last, low, ref run);
                            else Refine(bits, ac[c.Ac]!, o, first, last, low, ref run);
                        }
            }
    }

    private static void Whole(Bits bits, Component c, Huffman dc, Huffman ac, Span<short> o)
    {
        o[0] = (short)(c.Before += bits.Value(dc.Symbol(bits)));
        for (var k = 1; k < 64;)
        {
            var symbol = ac.Symbol(bits);
            int zeros = symbol >> 4, size = symbol & 15;
            if (size == 0)
            {
                if (zeros != 15) break;                         // (the end of the block)
                k += 16;
                continue;
            }
            k += zeros;
            if (k > 63) throw new InvalidDataException("a damaged JPEG");
            o[ZigZag[k++]] = (short)bits.Value(size);
        }
    }

    // A band of a block's AC values for the first time: their bits down to Low
    private static void Band(Bits bits, Huffman ac, Span<short> o, int first, int last, int low, ref int run)
    {
        if (run > 0)
        {
            run--;
            return;
        }
        for (var k = first; k <= last;)
        {
            var symbol = ac.Symbol(bits);
            int zeros = symbol >> 4, size = symbol & 15;
            if (size == 0)
            {
                if (zeros == 15)
                {
                    k += 16;
                    continue;
                }
                run = (1 << zeros) - 1 + bits.Take(zeros);      // (this block and so many more have no more in the band)
                break;
            }
            k += zeros;
            if (k > 63) throw new InvalidDataException("a damaged JPEG");
            o[ZigZag[k++]] = (short)(bits.Value(size) * (1 << low));
        }
    }

    // A band once more: a bit more for each value that is not nought yet, and those that become ±1 at this bit
    private static void Refine(Bits bits, Huffman ac, Span<short> o, int first, int last, int low, ref int run)
    {
        int plus = 1 << low, minus = -1 << low;
        void More(ref short value)
        {
            if (bits.Bit() != 0 && (value & plus) == 0) value += (short)(value >= 0 ? plus : minus);
        }
        var k = first;
        if (run == 0)
            for (; k <= last; k++)
            {
                var symbol = ac.Symbol(bits);
                int zeros = symbol >> 4, fresh = 0;
                if ((symbol & 15) != 0) fresh = bits.Bit() != 0 ? plus : minus;
                else if (zeros != 15)
                {
                    run = (1 << zeros) + bits.Take(zeros);
                    break;
                }
                for (; k <= last; k++)                          // past so many noughts, and the values on the way get their bit
                {
                    ref var value = ref o[ZigZag[k]];
                    if (value != 0) More(ref value);
                    else if (--zeros < 0) break;
                }
                if (fresh != 0 && k <= last) o[ZigZag[k]] = (short)fresh;
            }
        if (run > 0)
        {
            for (; k <= last; k++)
                if (o[ZigZag[k]] != 0) More(ref o[ZigZag[k]]);
            run--;
        }
    }

    private static readonly float[] Cosine = MakeCosines();

    private static float[] MakeCosines()
    {
        var t = new float[64];
        for (var x = 0; x < 8; x++)
            for (var u = 0; u < 8; u++)
                t[x * 8 + u] = (float)((u == 0 ? Math.Sqrt(0.5) : 1) / 2 * Math.Cos((2 * x + 1) * u * Math.PI / 16));
        return t;
    }

    // A block of 8 × 8 out of its cosines (the inverse DCT), its rows and then its columns
    private static void Cosines(Span<float> block)
    {
        var flat = true;
        for (var i = 1; i < 64 && flat; i++) flat = block[i] == 0;
        if (flat)
        {
            block.Fill(block[0] / 8);
            return;
        }
        Span<float> row = stackalloc float[8];
        for (var y = 0; y < 8; y++)
        {
            for (var x = 0; x < 8; x++)
            {
                float sum = 0;
                for (var u = 0; u < 8; u++) sum += Cosine[x * 8 + u] * block[y * 8 + u];
                row[x] = sum;
            }
            row.CopyTo(block.Slice(y * 8, 8));
        }
        for (var x = 0; x < 8; x++)
        {
            for (var y = 0; y < 8; y++)
            {
                float sum = 0;
                for (var v = 0; v < 8; v++) sum += Cosine[y * 8 + v] * block[v * 8 + x];
                row[y] = sum;
            }
            for (var y = 0; y < 8; y++) block[y * 8 + x] = row[y];
        }
    }
}
