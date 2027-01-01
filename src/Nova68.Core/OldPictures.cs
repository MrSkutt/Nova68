using System.IO.Compression;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// A picture of the old computers', read: its size and its pixels ($RRGGBB, a row after another);
/// one of a palette also its colours and each pixel's (<see cref="Palette"/>, <see cref="Indices"/>)
/// and the ranges its program cycled (<see cref="Ranges"/>).
/// </summary>
public sealed record OldPicture(int Width, int Height, uint[] Pixels, string Kind)
{
    public uint[]? Palette { get; init; }
    public byte[]? Indices { get; init; }
    public IReadOnlyList<CycleRange> Ranges { get; init; } = [];

    /// <summary>
    /// An animation's frames (<see cref="OldPictures.Animation"/>): so many pictures of this width and height
    /// under each other in <see cref="Pixels"/> and <see cref="Indices"/>. Else 1.
    /// </summary>
    public int Frames { get; init; } = 1;
}

/// <summary>Colours cycled, as Deluxe Paint's CRNG has them: from Low to High, Rate 16384 = 60 steps a second, Reverse the other way.</summary>
public sealed record CycleRange(int Low, int High, int Rate, bool Active, bool Reverse);

/// <summary>
/// The Atari ST's and the Amiga's pictures, read for NovaOS (HOST_PICREAD) as PNGs: DEGAS and DEGAS
/// Elite (.PI1–.PI3, packed .PC1–.PC3), NEOchrome (.NEO), Spectrum 512 (.SPU, packed .SPC: 48
/// colours a line, as Steve Belczyk's FindIndex chooses them) and IFF (.IFF, .ILBM, .LBM: Deluxe
/// Paint's ILBM of 1 to 8 planes, Extra Half-Brite, HAM6 and HAM8, 24 planes; PBM, Deluxe Paint's
/// own on the PC; an animation's first picture: ANIM, Deluxe Paint ST's DPST). The ST's palette has 3 bits a colour (the STE's 4, its
/// extra bit the lowest, kept first); a medium-resolution picture (640 × 200, its pixels twice as
/// tall as wide) comes out with each line twice. And the pictures of pixels Calamus took: GEM's
/// (.IMG, of one plane or more, XIMG's palette if it has one) and its own (.CRG, black and white); and Outline Art's drawings (.OL), as a .CVG.
/// And the three kinds every computer of those years came to share: GIF (<see cref="GifPicture"/>), TIFF
/// (<see cref="TiffPicture"/>) and JPEG (<see cref="JpegPicture"/>); and an animation of True Paint's
/// (<see cref="TpaPicture"/>): its first frame, or all its frames (<see cref="Animation"/>).
/// </summary>
public static class OldPictures
{
    private static readonly string[] Extensions =
        [".pi1", ".pi2", ".pi3", ".pc1", ".pc2", ".pc3", ".neo", ".spu", ".spc", ".iff", ".ilbm", ".lbm", ".cvg", ".ol", ".img", ".crg",
         ".gif", ".jpg", ".jpeg", ".jpe", ".jfif", ".tif", ".tiff", ".tpa"];

    /// <summary>A Calamus vector picture (a symbol) is drawn this many pixels on its longer side.</summary>
    public const int CvgSide = 256;

    /// <summary>Whether a file of this name is one of the pictures read here.</summary>
    public static bool Known(string name) => Extensions.Contains(Path.GetExtension(name).ToLowerInvariant());

    /// <summary>The picture in the bytes (its kind from what it starts with, and its name's ending).</summary>
    /// <exception cref="InvalidDataException">Not a picture this reads, or damaged.</exception>
    public static OldPicture Read(byte[] b, string name)
    {
        var ext = Path.GetExtension(name).ToLowerInvariant();
        if (b.Length >= 12 && Ascii(b, 0, 4) == "FORM") return Iff(b);
        if (GifPicture.Is(b)) return GifPicture.Read(b);
        if (JpegPicture.Is(b)) return JpegPicture.Read(b);
        if (TiffPicture.Is(b)) return TiffPicture.Read(b);
        if (TpaPicture.Is(b)) return TpaPicture.Read(b);
        if (CvgFile.IsCvg(b)) return Cvg(b);
        if (CvgFile.IsOl(b)) return Cvg(CvgFile.FromOl(b));
        if (b.Length >= 10 && Ascii(b, 0, 10) == "CALAMUSCRG") return Crg(b);
        return ext switch
        {
            ".img" => GemImg(b),
            ".pi1" or ".pi2" or ".pi3" or ".pc1" or ".pc2" or ".pc3" => Degas(b),
            ".neo" => Neo(b),
            ".spu" => Spectrum(b.Length >= 51104 ? b : throw new InvalidDataException("a Spectrum 512 picture cut short"), b[32000..]),
            ".spc" => Spc(b),
            _ => throw new InvalidDataException("not a picture this reads"),
        };
    }

    // A Calamus vector picture, drawn CvgSide pixels on its longer side (see-through where it is not)
    private static OldPicture Cvg(byte[] b)
    {
        var (w, h) = CvgFile.Size(b);
        if (w <= 0 || h <= 0) throw new InvalidDataException("a Calamus picture of no size");
        var (dw, dh) = w >= h ? (CvgSide, Math.Max(1, CvgSide * h / w)) : (Math.Max(1, CvgSide * w / h), CvgSide);
        return new OldPicture(dw, dh, CvgFile.Render(b, dw, dh), "Calamus vector picture");
    }

    /// <summary>
    /// An animation's frames, all of them under each other (<see cref="OldPicture.Frames"/>): one of True
    /// Paint's. Of any other picture: the picture, as <see cref="Read"/> gives it.
    /// </summary>
    /// <exception cref="InvalidDataException">Not a picture this reads, or damaged.</exception>
    public static OldPicture Animation(byte[] b, string name) => TpaPicture.Is(b) ? TpaPicture.Animation(b) : Read(b, name);

    /// <summary>
    /// The picture made smaller, if it is larger than so many pixels across or down, its shape kept (each of
    /// its frames, if it has them). One of a palette keeps it and its ranges (each pixel the one at its place
    /// in the larger picture); another is each pixel the mean of those it covers.
    /// </summary>
    public static OldPicture Fit(OldPicture p, int mostWidth, int mostHeight)
    {
        if (mostWidth <= 0 || mostHeight <= 0 || p.Width <= mostWidth && p.Height <= mostHeight) return p;
        var scale = Math.Min((double)mostWidth / p.Width, (double)mostHeight / p.Height);
        int w = Math.Clamp((int)Math.Round(p.Width * scale), 1, mostWidth), h = Math.Clamp((int)Math.Round(p.Height * scale), 1, mostHeight);
        var pixels = new uint[w * h * p.Frames];
        var indices = p.Palette is not null && p.Indices is not null ? new byte[pixels.Length] : null;
        for (var frame = 0; frame < p.Frames; frame++)
        {
            int source = frame * p.Width * p.Height, to = frame * w * h;
            for (var y = 0; y < h; y++)
            {
                if (indices is not null)
                {
                    var from = source + (int)((y + 0.5) * p.Height / h) * p.Width;
                    for (var x = 0; x < w; x++)
                    {
                        var at = from + (int)((x + 0.5) * p.Width / w);
                        indices[to + y * w + x] = p.Indices![at];
                        pixels[to + y * w + x] = p.Pixels[at];
                    }
                    continue;
                }
                int top = (int)((long)y * p.Height / h), bottom = Math.Max(top + 1, (int)((long)(y + 1) * p.Height / h));
                for (var x = 0; x < w; x++)
                {
                    int left = (int)((long)x * p.Width / w), right = Math.Max(left + 1, (int)((long)(x + 1) * p.Width / w));
                    uint a = 0, r = 0, g = 0, b = 0;
                    for (var sy = top; sy < bottom; sy++)
                        for (var sx = left; sx < right; sx++)
                        {
                            var c = p.Pixels[source + sy * p.Width + sx];
                            a += c >> 24; r += c >> 16 & 255; g += c >> 8 & 255; b += c & 255;
                        }
                    var n = (uint)((bottom - top) * (right - left));
                    pixels[to + y * w + x] = (a + n / 2) / n << 24 | (r + n / 2) / n << 16 | (g + n / 2) / n << 8 | (b + n / 2) / n;
                }
            }
        }
        return p with { Width = w, Height = h, Pixels = pixels, Indices = indices };
    }

    /// <summary>
    /// A picture without a palette as one of a palette chosen for it, of so many colours at most (all its
    /// frames together): its colours, told apart by five bits of red, six of green and five of blue, are
    /// halved into boxes — the box whose colours lie widest apart, at the middle of its pixels along its
    /// longest side — until there are that many; a box's colour is the mean of its pixels', and each pixel
    /// gets the nearest of them. Nothing is dithered, so that what does not move in an animation stands
    /// still. One that has a palette, and uses no more of its colours than that, is given back as it is.
    /// </summary>
    public static OldPicture Reduced(OldPicture p, int most = 255)
    {
        most = Math.Clamp(most, 1, 256);
        if (p.Palette is not null && p.Indices is not null && (p.Palette.Length <= most || p.Indices.Distinct().Count() <= most)) return p;
        var count = new long[65536];
        var sums = new long[65536 * 3];
        static int Key(uint c) => (int)(c >> 8 & 0xF800 | c >> 5 & 0x07E0 | c >> 3 & 0x001F);
        foreach (var c in p.Pixels)
        {
            var k = Key(c);
            count[k]++;
            sums[k * 3] += c >> 16 & 255; sums[k * 3 + 1] += c >> 8 & 255; sums[k * 3 + 2] += c & 255;
        }
        var keys = Enumerable.Range(0, 65536).Where(k => count[k] > 0).ToArray();
        var mean = new double[65536 * 3];
        foreach (var k in keys)
            for (var i = 0; i < 3; i++) mean[k * 3 + i] = (double)sums[k * 3 + i] / count[k];

        // a box: keys[From .. From + Count), the side its colours lie widest along, and how wide (by their pixels)
        (int From, int Count, int Side, double Spread) Box(int from, int n)
        {
            int side = 0;
            double widest = -1, spread = 0;
            for (var i = 0; i < 3; i++)
            {
                double low = 255, high = 0, sum = 0, squares = 0;
                long pixels = 0;
                for (var j = from; j < from + n; j++)
                {
                    var v = mean[keys[j] * 3 + i];
                    low = Math.Min(low, v); high = Math.Max(high, v);
                    sum += v * count[keys[j]]; squares += v * v * count[keys[j]]; pixels += count[keys[j]];
                }
                if (high - low > widest) (widest, side, spread) = (high - low, i, squares - sum * sum / pixels);
            }
            return (from, n, side, n > 1 ? spread : -1);
        }
        var boxes = new List<(int From, int Count, int Side, double Spread)>();
        if (keys.Length > 0) boxes.Add(Box(0, keys.Length));
        while (boxes.Count < most)
        {
            var widest = 0;
            for (var i = 1; i < boxes.Count; i++)
                if (boxes[i].Spread > boxes[widest].Spread) widest = i;
            var (from, n, side, spread) = boxes.Count > 0 ? boxes[widest] : default;
            if (n < 2 || spread < 0) break;
            Array.Sort(keys, from, n, Comparer<int>.Create((a, b) => mean[a * 3 + side] != mean[b * 3 + side] ? mean[a * 3 + side].CompareTo(mean[b * 3 + side]) : a.CompareTo(b)));
            long all = 0, before = 0;
            for (var j = from; j < from + n; j++) all += count[keys[j]];
            var first = 1;                                      // how many of its colours go in the first half
            for (; first < n - 1; first++)
            {
                before += count[keys[from + first - 1]];
                if (before * 2 >= all) break;
            }
            boxes[widest] = Box(from, first);
            boxes.Add(Box(from + first, n - first));
        }
        var palette = new uint[boxes.Count];
        for (var i = 0; i < boxes.Count; i++)
        {
            double r = 0, g = 0, b = 0;
            long pixels = 0;
            for (var j = boxes[i].From; j < boxes[i].From + boxes[i].Count; j++)
            {
                var k = keys[j];
                r += sums[k * 3]; g += sums[k * 3 + 1]; b += sums[k * 3 + 2]; pixels += count[k];
            }
            palette[i] = (uint)((int)Math.Round(r / pixels) << 16 | (int)Math.Round(g / pixels) << 8 | (int)Math.Round(b / pixels));
        }
        var nearest = new byte[65536];
        foreach (var k in keys)
        {
            var best = double.MaxValue;
            for (var i = 0; i < palette.Length; i++)
            {
                double dr = mean[k * 3] - (palette[i] >> 16 & 255), dg = mean[k * 3 + 1] - (palette[i] >> 8 & 255), db = mean[k * 3 + 2] - (palette[i] & 255);
                var far = dr * dr * 2 + dg * dg * 4 + db * db * 3;      // (green tells most, as the eye has it)
                if (far < best) (best, nearest[k]) = (far, (byte)i);
            }
        }
        var indices = new byte[p.Pixels.Length];
        var pixelsOut = new uint[p.Pixels.Length];
        for (var i = 0; i < indices.Length; i++)
        {
            indices[i] = nearest[Key(p.Pixels[i])];
            pixelsOut[i] = palette[indices[i]];
        }
        return p with { Pixels = pixelsOut, Palette = palette, Indices = indices };
    }

    /// <summary>
    /// The picture as an .n68i of its own palette, as Paint keeps one: a byte a pixel, its colour
    /// + 1 (0 see-through), its palette from 0 (0 see-through) with the colours it uses (255 at most:
    /// those it uses, if it has more), a CRNG block after it (its ranges); null if it has no palette.
    /// An animation's frames (<see cref="OldPicture.Frames"/>) are its frames, under each other.
    /// </summary>
    public static byte[]? N68i(OldPicture p)
    {
        if (p.Palette is null || p.Indices is null) return null;
        var palette = p.Palette;
        var indices = p.Indices;
        var ranges = p.Ranges;
        if (palette.Length > 255)                               // (more: those it uses, in order)
        {
            var used = indices.Distinct().Order().ToArray();
            if (used.Length > 255) return null;
            var to = new byte[256];
            for (var i = 0; i < used.Length; i++) to[used[i]] = (byte)i;
            palette = [.. used.Select(u => p.Palette[u])];
            indices = [.. indices.Select(v => to[v])];
            ranges = [];
        }
        var o = new MemoryStream();
        void W16(int v) { o.WriteByte((byte)(v >> 8)); o.WriteByte((byte)v); }
        void W32(uint v) { W16((int)(v >> 16)); W16((int)(v & 0xFFFF)); }
        var colours = palette.Length + 1;
        var crng = 6 + ranges.Count * 6;
        var data = 32 + colours * 4 + crng;
        data += data & 1;
        o.Write("N68I"u8);
        W16(1); W16(1);                                         // (version 1, IMGF_INDEXED)
        W16(p.Width); W16(p.Height); W16(p.Frames); W16(0); W16(0); W16(colours);
        W32((uint)data); W32((uint)indices.Length); W32((uint)(indices.Length / p.Frames));
        W32(0);                                                 // (colour 0: see-through)
        foreach (var c in palette) W32(0xFF000000 | c);
        o.Write("CRNG"u8);
        W16(ranges.Count);
        foreach (var r in ranges)
        {
            o.WriteByte((byte)(r.Low + 1)); o.WriteByte((byte)(r.High + 1));
            W16(r.Rate); W16((r.Active ? 1 : 0) | (r.Reverse ? 2 : 0));
        }
        while (o.Length < data) o.WriteByte(0);
        foreach (var v in indices) o.WriteByte((byte)(v + 1));
        return o.ToArray();
    }

    /// <summary>The picture as a PNG (8-bit RGB, unfiltered); of an animation's frames, the first.</summary>
    public static byte[] Png(OldPicture p)
    {
        var alpha = p.Kind == "Calamus vector picture";             // (see-through round it; the old computers' are whole)
        var bytes = alpha ? 4 : 3;
        var raw = new byte[p.Height * (1 + p.Width * bytes)];
        var at = 0;
        for (var y = 0; y < p.Height; y++)
        {
            raw[at++] = 0;
            for (var x = 0; x < p.Width; x++)
            {
                var c = p.Pixels[y * p.Width + x];
                raw[at++] = (byte)(c >> 16);
                raw[at++] = (byte)(c >> 8);
                raw[at++] = (byte)c;
                if (alpha) raw[at++] = (byte)(c >> 24);
            }
        }
        using var packed = new MemoryStream();
        using (var z = new ZLibStream(packed, CompressionLevel.Optimal, true)) z.Write(raw);
        using var o = new MemoryStream();
        o.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        var header = new byte[13];
        Be32(header, 0, (uint)p.Width);
        Be32(header, 4, (uint)p.Height);
        header[8] = 8;
        header[9] = (byte)(alpha ? 6 : 2);
        Chunk(o, "IHDR", header);
        Chunk(o, "IDAT", packed.ToArray());
        Chunk(o, "IEND", []);
        return o.ToArray();
    }

    // ── The Atari ST ─────────────────────────────────────────────────────────

    // The ST's 16 colours: 3 bits each (0x0RGB), or the STE's 4 (their extra bit the lowest, kept as
    // the highest of the four) if any of them has one
    private static uint[] StPalette(byte[] b, int at, int count = 16)
    {
        var words = new int[count];
        for (var i = 0; i < count; i++) words[i] = (b[at + i * 2] << 8 | b[at + i * 2 + 1]) & 0xFFF;
        var ste = words.Any(w => (w & 0x888) != 0);
        return [.. words.Select(w => StColour(w, ste))];
    }

    private static uint StColour(int w, bool ste)
    {
        uint Channel(int n) => ste ? (uint)(((n & 7) << 1 | (n >> 3 & 1)) * 17) : (uint)((n & 7) * 255 / 7);
        return Channel(w >> 8 & 15) << 16 | Channel(w >> 4 & 15) << 8 | Channel(w & 15);
    }

    // The ST's screen: 16 pixels a group of as many words as planes (1, 2 or 4), each word a plane
    // GEM's picture (.IMG): a head of words (its version, the head's words, the planes, a pattern's bytes, a pixel's
    // width and height in microns, the picture's width and height in pixels), then line after line, each plane after
    // the other, packed: 0 0 $FF n before a line, it is there n times; in a plane 0 n and a pattern, the pattern n
    // times; $80 n and n bytes as they are; any other byte, its low seven bits so many bytes of 0 or (bit 7) of $FF.
    // A set bit is ink: black in one plane; in more a colour's number, plane 0 its lowest bit (XIMG: "XIMG" and a
    // word after the head, then each colour's red, green and blue in thousandths; else from white to black)
    private static OldPicture GemImg(byte[] b)
    {
        if (b.Length < 16) throw new InvalidDataException("a GEM picture cut short");
        int head = (b[2] << 8 | b[3]) * 2, planes = b[4] << 8 | b[5], pattern = b[6] << 8 | b[7], w = b[12] << 8 | b[13], h = b[14] << 8 | b[15];
        if (head < 16 || head > b.Length || planes is < 1 or > 8 || pattern is < 1 or > 8 || w is < 1 or > 8192 || h is < 1 or > 8192)
            throw new InvalidDataException("not a GEM picture");
        var line = (w + 7) / 8;
        var indices = new byte[w * h];
        var row = new byte[planes * line];
        int at = head, y = 0;
        while (y < h && at < b.Length)
        {
            var times = 1;
            if (at + 3 < b.Length && b[at] == 0 && b[at + 1] == 0 && b[at + 2] == 0xFF) { times = Math.Max(1, (int)b[at + 3]); at += 4; }
            Array.Clear(row);
            for (var p = 0; p < planes; p++)
            {
                var x = 0;
                void Put(byte v) { if (x < line) row[p * line + x] = v; x++; }
                while (x < line && at < b.Length)
                {
                    var c = b[at++];
                    if (c == 0)
                    {
                        if (at + pattern >= b.Length) { at = b.Length; break; }
                        var n = b[at++];
                        for (var i = 0; i < n; i++) for (var k = 0; k < pattern; k++) Put(b[at + k]);
                        at += pattern;
                    }
                    else if (c == 0x80)
                    {
                        if (at >= b.Length) break;
                        var n = b[at++];
                        for (var i = 0; i < n && at < b.Length; i++) Put(b[at++]);
                    }
                    else for (var i = c & 0x7F; i > 0; i--) Put((byte)((c & 0x80) != 0 ? 0xFF : 0));
                }
            }
            for (; times > 0 && y < h; times--, y++)
                for (var x = 0; x < w; x++)
                {
                    var c = 0;
                    for (var p = 0; p < planes; p++) c |= (row[p * line + (x >> 3)] >> (7 - (x & 7)) & 1) << p;
                    indices[y * w + x] = (byte)c;
                }
        }
        var colours = 1 << planes;
        var palette = new uint[colours];
        var own = head >= 22 + 6 * colours && Ascii(b, 16, 4) == "XIMG";
        for (var c = 0; c < colours; c++)
        {
            if (own)
            {
                uint Part(int k) => (uint)Math.Min(255, (b[22 + 6 * c + 2 * k] << 8 | b[23 + 6 * c + 2 * k]) * 255 / 1000);
                palette[c] = Part(0) << 16 | Part(1) << 8 | Part(2);
            }
            else { var v = (uint)(255 - c * 255 / (colours - 1)); palette[c] = v << 16 | v << 8 | v; }
        }
        return new OldPicture(w, h, [.. indices.Select(c => palette[c])], "GEM picture") { Palette = palette, Indices = indices };
    }

    // Calamus's own picture of pixels (.CRG): "CALAMUSCRG", then at 20 its width and at 24 its height in pixels
    // (longs), at 38 how many bytes follow, and from 42 its lines, each a bit a pixel (set: black), one after the
    // other without a gap, packed: a byte of $80 or more, the next byte that many times less 127; any other byte,
    // that many bytes and one more, as they are
    private static OldPicture Crg(byte[] b)
    {
        if (b.Length < 42) throw new InvalidDataException("a Calamus picture cut short");
        long w = Be32(b, 20), h = Be32(b, 24), n = Be32(b, 38);
        if (w is < 1 or > 8192 || h is < 1 or > 8192) throw new InvalidDataException("a Calamus picture of no size");
        var line = (int)(w + 7) / 8;
        var bits = new byte[line * (int)h];
        int o = 0, at = 42;
        var end = (int)Math.Min(b.Length, 42 + n);
        while (at < end && o < bits.Length)
        {
            var c = b[at++];
            if (c >= 0x80)
            {
                if (at >= end) break;
                var v = b[at++];
                for (var i = c - 0x7F; i > 0 && o < bits.Length; i--) bits[o++] = v;
            }
            else for (var i = c + 1; i > 0 && at < end && o < bits.Length; i--) bits[o++] = b[at++];
        }
        var indices = new byte[(int)w * (int)h];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
                indices[y * (int)w + x] = (byte)(bits[y * line + (x >> 3)] >> (7 - (x & 7)) & 1);
        uint[] palette = [0xFFFFFF, 0x000000];
        return new OldPicture((int)w, (int)h, [.. indices.Select(c => palette[c])], "Calamus raster picture") { Palette = palette, Indices = indices };
    }

    private static OldPicture StScreen(byte[] screen, int resolution, uint[] palette, string kind)
    {
        var (w, h, planes) = resolution switch { 0 => (320, 200, 4), 1 => (640, 200, 2), _ => (640, 400, 1) };
        var tall = resolution == 1 ? 2 : 1;                     // (medium: each line twice, for its pixels' shape)
        var pixels = new uint[w * h * tall];
        var indices = new byte[w * h * tall];
        if (planes == 1) palette = [0xFFFFFF, 0x000000];
        var lineBytes = w / 16 * planes * 2;
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
            {
                var group = y * lineBytes + x / 16 * planes * 2;
                var bit = 15 - (x & 15);
                var c = 0;
                for (var p = 0; p < planes; p++)
                {
                    var at = group + p * 2;
                    if (at + 1 >= screen.Length) continue;
                    var word = screen[at] << 8 | screen[at + 1];
                    c |= (word >> bit & 1) << p;
                }
                var rgb = palette[c];
                for (var k = 0; k < tall; k++)
                {
                    pixels[(y * tall + k) * w + x] = rgb;
                    indices[(y * tall + k) * w + x] = (byte)c;
                }
            }
        return new OldPicture(w, h * tall, pixels, kind) { Palette = palette[..(1 << planes)], Indices = indices };
    }

    private static OldPicture Degas(byte[] b)
    {
        if (b.Length < 34) throw new InvalidDataException("a DEGAS picture cut short");
        var word = b[0] << 8 | b[1];
        var resolution = word & 3;
        if (resolution == 3) throw new InvalidDataException("not a DEGAS picture (its resolution)");
        var palette = StPalette(b, 2);
        byte[] screen;
        if ((word & 0x8000) == 0)
        {
            if (b.Length < 32034) throw new InvalidDataException("a DEGAS picture cut short");
            screen = b[34..32034];
        }
        else
        {
            // DEGAS Elite packed: PackBits, each line's planes one after another (as IFF's BODY)
            var planes = resolution switch { 0 => 4, 1 => 2, _ => 1 };
            var rows = resolution == 2 ? 400 : 200;
            var planeBytes = resolution == 0 ? 40 : 80;         // (a plane's line: 320 or 640 pixels)
            var lines = PackBits(b, 34, rows * planes * planeBytes);
            screen = Interleave(lines, rows, planes, planeBytes);
        }
        return StScreen(screen, resolution, palette, "DEGAS") with { Ranges = DegasRanges(b, (word & 0x8000) == 0 ? 32034 : b.Length - 32) };
    }

    // DEGAS Elite's colour animation (32 bytes at its end, if it has them): 4 channels' left and
    // right colours, direction (0 left, 1 off, 2 right) and 128 − its delay in 1/60 s. Right is
    // Deluxe Paint's forward: the colours move to the right along DEGAS's palette, to higher numbers.
    // Tom Hudson's own Magic Mountain (he wrote DEGAS) bears it out: its waterfalls are colours 9–15
    // going down, cycled right, and so they fall (read the other way, as an ILBM made of it has them,
    // they would climb)
    private static IReadOnlyList<CycleRange> DegasRanges(byte[] b, int at)
    {
        if (at < 34 || at + 32 > b.Length) return [];
        int W(int i) => b[at + i * 2] << 8 | b[at + i * 2 + 1];
        var ranges = new List<CycleRange>();
        for (var c = 0; c < 4; c++)
        {
            int low = W(c) & 15, high = W(4 + c) & 15, direction = W(8 + c), delay = 128 - W(12 + c);
            if (high <= low || direction > 2) continue;
            ranges.Add(new CycleRange(low, high, 16384 / Math.Clamp(delay, 1, 128), direction != 1, direction == 0));
        }
        return ranges;
    }

    // Lines of planes one after another (each plane's bytes of a line together) → the ST's screen
    private static byte[] Interleave(byte[] lines, int rows, int planes, int planeBytes)
    {
        var screen = new byte[rows * planes * planeBytes];
        for (var y = 0; y < rows; y++)
            for (var p = 0; p < planes; p++)
                for (var i = 0; i < planeBytes; i += 2)
                {
                    var from = (y * planes + p) * planeBytes + i;
                    var to = y * planes * planeBytes + i / 2 * planes * 2 + p * 2;
                    screen[to] = lines[from];
                    screen[to + 1] = lines[from + 1];
                }
        return screen;
    }

    private static OldPicture Neo(byte[] b)
    {
        if (b.Length < 32128) throw new InvalidDataException("a NEOchrome picture cut short");
        var resolution = (b[2] << 8 | b[3]) & 3;
        if (resolution == 3) throw new InvalidDataException("not a NEOchrome picture (its resolution)");
        var neo = StScreen(b[128..32128], resolution, StPalette(b, 4), "NEOchrome");
        int limits = b[48] << 8 | b[49], speed = b[50] << 8 | b[51];
        if ((limits & 0x8000) == 0) return neo;
        int left = limits >> 4 & 15, right = limits & 15, vblanks = Math.Max(1, Math.Abs((sbyte)(speed & 0xFF)) - 1);
        return right > left ? neo with { Ranges = [new CycleRange(left, right, 16384 / vblanks, (speed & 0x8000) != 0, (sbyte)(speed & 0xFF) < 0)] } : neo;
    }

    // Spectrum 512: 199 lines (the first not shown), 48 colours each (three palettes), the colour of
    // each pixel chosen by where it is (FindIndex, Steve Belczyk's, public domain)
    private static OldPicture Spectrum(byte[] screen, byte[] palettes)
    {
        var all = new int[199 * 48];
        for (var i = 0; i < all.Length && i * 2 + 1 < palettes.Length; i++) all[i] = palettes[i * 2] << 8 | palettes[i * 2 + 1];
        var ste = all.Any(w => (w & 0x888) != 0);
        var pixels = new uint[320 * 199];
        for (var y = 1; y < 200; y++)
            for (var x = 0; x < 320; x++)
            {
                var group = y * 160 + x / 16 * 8;
                var bit = 15 - (x & 15);
                var c = 0;
                for (var p = 0; p < 4; p++) c |= ((screen[group + p * 2] << 8 | screen[group + p * 2 + 1]) >> bit & 1) << p;
                var x1 = 10 * c + ((c & 1) != 0 ? -5 : 1);
                var index = x >= x1 && x < x1 + 160 ? c + 16 : x >= x1 + 160 ? c + 32 : c;
                pixels[(y - 1) * 320 + x] = StColour(all[(y - 1) * 48 + index] & 0xFFF, ste);
            }
        return new OldPicture(320, 199, pixels, "Spectrum 512");
    }

    // Spectrum 512 packed: its planes (lines 1–199) run-length packed one after another, then each
    // palette as a bit for each colour there and the colours
    private static OldPicture Spc(byte[] b)
    {
        if (b.Length < 12 || b[0] != 'S' || b[1] != 'P') throw new InvalidDataException("not a Spectrum 512 picture");
        var dataLength = (int)Be32(b, 4);
        var paletteLength = (int)Be32(b, 8);
        if (12 + dataLength > b.Length) throw new InvalidDataException("a Spectrum 512 picture cut short");
        var screen = new byte[32000];
        int at = 12, end = 12 + dataLength, n = 0;
        var planes = new byte[31840];
        while (n < planes.Length && at < end)
        {
            var x = (sbyte)b[at++];
            if (x >= 0)
                for (var k = 0; k <= x && n < planes.Length && at < end; k++) planes[n++] = b[at++];
            else
            {
                var v = at < end ? b[at++] : (byte)0;
                for (var k = 0; k < -x + 2 && n < planes.Length; k++) planes[n++] = v;
            }
        }
        if (n < planes.Length) throw new InvalidDataException("a Spectrum 512 picture cut short");
        for (var p = 0; p < 4; p++)
            for (var i = 0; i < 7960; i += 2)
            {
                var to = 160 + i / 2 * 8 + p * 2;
                screen[to] = planes[p * 7960 + i];
                screen[to + 1] = planes[p * 7960 + i + 1];
            }
        var palettes = new byte[199 * 48 * 2];
        at = 12 + dataLength;
        end = Math.Min(b.Length, at + paletteLength);
        for (var set = 0; set < 597 && at + 1 < end; set++)
        {
            var mask = b[at] << 8 | b[at + 1];
            at += 2;
            for (var c = 0; c < 16; c++)
                if ((mask >> c & 1) != 0 && at + 1 < end)
                {
                    palettes[(set * 16 + c) * 2] = b[at];
                    palettes[(set * 16 + c) * 2 + 1] = b[at + 1];
                    at += 2;
                }
        }
        return Spectrum(screen, palettes) with { Kind = "Spectrum 512 (packed)" };
    }

    // PackBits (ByteRun1): 0–127 so many and one bytes as they are, −1 to −127 the next byte so
    // many and one times over, −128 nothing → as many bytes as asked for
    private static byte[] PackBits(byte[] b, int at, int count)
    {
        var o = new byte[count];
        var n = 0;
        while (n < count)
        {
            if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
            var x = (sbyte)b[at++];
            if (x >= 0)
                for (var k = 0; k <= x; k++)
                {
                    if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
                    var v = b[at++];
                    if (n < count) o[n++] = v;
                }
            else if (x != -128)
            {
                if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
                var v = b[at++];
                for (var k = 0; k < -x + 1; k++) if (n < count) o[n++] = v;
            }
        }
        return o;
    }

    // ── IFF (Deluxe Paint's ILBM and PBM) ────────────────────────────────────

    private static OldPicture Iff(byte[] b)
    {
        var kind = Ascii(b, 8, 4);
        if (kind is not ("ILBM" or "PBM "))                    // an animation (ANIM, DPaint ST's DPST): its first picture
        {
            for (var at = 12; at + 12 <= b.Length;)
            {
                var size = (int)Be32(b, at + 4);
                if (Ascii(b, at, 4) == "FORM" && Ascii(b, at + 8, 4) is "ILBM" or "PBM ")
                    return Iff(b[at..Math.Min(b.Length, at + 8 + size)]);
                at += 8 + size + (size & 1);
            }
            throw new InvalidDataException($"an IFF {kind.Trim()}, not a picture");
        }
        byte[]? header = null, map = null, body = null;
        uint modes = 0;
        var ranges = new List<CycleRange>();
        for (var at = 12; at + 8 <= b.Length;)
        {
            var id = Ascii(b, at, 4);
            var size = (int)Math.Min(Be32(b, at + 4), (uint)(b.Length - at - 8));
            var data = b[(at + 8)..(at + 8 + size)];
            switch (id)
            {
                case "BMHD": header = data; break;
                case "CMAP": map = data; break;
                case "CAMG" when size >= 4: modes = Be32(data, 0); break;
                case "BODY": body = data; break;
                case "CRNG" when size >= 8:                     // Deluxe Paint's colour cycling
                    int rate = data[2] << 8 | data[3], flags = data[4] << 8 | data[5];
                    if (data[7] > data[6]) ranges.Add(new CycleRange(data[6], data[7], rate, (flags & 1) != 0 && rate > 0, (flags & 2) != 0));
                    break;
            }
            at += 8 + size + (size & 1);
        }
        if (header is null || header.Length < 20 || body is null) throw new InvalidDataException("an IFF picture with no BMHD or BODY");
        int w = header[0] << 8 | header[1], h = header[2] << 8 | header[3];
        int planes = header[8], masking = header[9], compression = header[10];
        if (w is < 1 or > 4096 || h is < 1 or > 4096) throw new InvalidDataException("an IFF picture of no size");
        if (compression > 1) throw new InvalidDataException("an IFF picture packed in a way this does not read");
        var pixels = new uint[w * h];
        var palette = Palette(map, planes);
        if (kind == "PBM ")                                     // a byte a pixel, each line even
        {
            var rowBytes = w + (w & 1);
            var rows = compression == 1 ? PackBits(body, 0, rowBytes * h) : Pad(body, rowBytes * h);
            var pbmIndices = new byte[w * h];
            for (var y = 0; y < h; y++)
                for (var x = 0; x < w; x++) pixels[y * w + x] = palette[pbmIndices[y * w + x] = rows[y * rowBytes + x]];
            return new OldPicture(w, h, pixels, "Deluxe Paint (PBM)") { Palette = palette, Indices = pbmIndices, Ranges = ranges };
        }
        var ham = (modes & 0x800) != 0 && planes is 6 or 8;
        var ehb = !ham && planes == 6 && ((modes & 0x80) != 0 || map is null || map.Length / 3 <= 32);
        if (ehb)
            for (var i = 0; i < 32; i++) palette[32 + i] = palette[i] >> 1 & 0x7F7F7F;
        var bytesPerPlane = (w + 15) / 16 * 2;
        var planesInRow = planes + (masking == 1 ? 1 : 0);
        var data2 = compression == 1 ? PackBits(body, 0, bytesPerPlane * planesInRow * h) : Pad(body, bytesPerPlane * planesInRow * h);
        var indexed = planes <= 8 && !ham;
        var ilbmIndices = indexed ? new byte[w * h] : null;
        for (var y = 0; y < h; y++)
        {
            var row = y * bytesPerPlane * planesInRow;
            var previous = palette[0];
            for (var x = 0; x < w; x++)
            {
                var value = 0;
                for (var p = 0; p < planes; p++)
                    value |= (data2[row + p * bytesPerPlane + x / 8] >> (7 - (x & 7)) & 1) << p;
                uint rgb;
                if (planes == 24) rgb = (uint)((value & 0xFF) << 16 | (value >> 8 & 0xFF) << 8 | value >> 16 & 0xFF);
                else if (ham)
                {
                    var bits = planes - 2;                      // HAM6: 4 bits a change, HAM8: 6
                    var control = value >> bits;
                    var v = value & ((1 << bits) - 1);
                    var level = bits == 4 ? (uint)(v * 17) : (uint)(v << 2 | v >> 4);
                    rgb = control switch
                    {
                        0 => palette[v],
                        1 => previous & 0xFFFF00 | level,                 // blue
                        2 => previous & 0x00FFFF | level << 16,           // red
                        _ => previous & 0xFF00FF | level << 8,            // green
                    };
                }
                else
                {
                    rgb = palette[value];
                    if (ilbmIndices is not null) ilbmIndices[y * w + x] = (byte)value;
                }
                pixels[y * w + x] = previous = rgb;
            }
        }
        var what = planes == 24 ? "Deluxe Paint (24-bit)" : ham ? $"Deluxe Paint (HAM{planes})" : ehb ? "Deluxe Paint (Extra Half-Brite)" : "Deluxe Paint";
        return new OldPicture(w, h, pixels, what) with
        {
            Palette = indexed ? palette[..(ehb ? 64 : 1 << planes)] : null,
            Indices = ilbmIndices,
            Ranges = indexed ? ranges : [],
        };
    }

    // CMAP's colours (256 places: those it has not, black; none at all, greys); a palette of 4 bits a
    // colour stored as 8 (its low halves all 0) widened, as old programs wrote them
    private static uint[] Palette(byte[]? map, int planes)
    {
        var palette = new uint[256];
        if (map is null)
        {
            var count = 1 << Math.Min(planes, 8);
            for (var i = 0; i < 256; i++) { var g = (uint)(i * 255 / Math.Max(1, count - 1)) & 0xFF; palette[i] = g << 16 | g << 8 | g; }
            return palette;
        }
        var n = Math.Min(256, map.Length / 3);
        var narrow = map.Take(n * 3).All(v => (v & 15) == 0);
        for (var i = 0; i < n; i++)
        {
            uint C(byte v) => narrow ? (uint)(v | v >> 4) : v;
            palette[i] = C(map[i * 3]) << 16 | C(map[i * 3 + 1]) << 8 | C(map[i * 3 + 2]);
        }
        return palette;
    }

    private static byte[] Pad(byte[] b, int count) => b.Length >= count ? b[..count] : [.. b, .. new byte[count - b.Length]];

    // ── Small things ─────────────────────────────────────────────────────────

    private static string Ascii(byte[] b, int at, int n) => at + n <= b.Length ? Encoding.ASCII.GetString(b, at, n) : "";
    private static uint Be32(byte[] b, int at) => (uint)(b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]);
    private static void Be32(byte[] b, int at, uint v) { b[at] = (byte)(v >> 24); b[at + 1] = (byte)(v >> 16); b[at + 2] = (byte)(v >> 8); b[at + 3] = (byte)v; }

    private static void Chunk(Stream o, string type, byte[] data)
    {
        var head = new byte[8];
        Be32(head, 0, (uint)data.Length);
        Encoding.ASCII.GetBytes(type).CopyTo(head, 4);
        o.Write(head);
        o.Write(data);
        var crc = 0xFFFFFFFFu;
        foreach (var v in head.AsSpan(4).ToArray().Concat(data))
        {
            crc ^= v;
            for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
        }
        var tail = new byte[4];
        Be32(tail, 0, ~crc);
        o.Write(tail);
    }
}
