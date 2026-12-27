using System.Buffers.Binary;
using System.IO.Compression;
using System.Text.RegularExpressions;

namespace Nova68.Basic;

/// <summary>A picture: width, height and $AARRGGBB pixels.</summary>
public sealed record Picture(int Width, int Height, uint[] Pixels);

/// <summary>Reads PNG files: every colour type, 1–16 bits, not interlaced.</summary>
public static class Png
{
    public static Picture Decode(byte[] file)
    {
        ReadOnlySpan<byte> sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
        if (file.Length < 8 || !file.AsSpan(0, 8).SequenceEqual(sig)) throw new InvalidDataException("not a PNG file");
        int width = 0, height = 0, depth = 0, type = 0, interlace = 0;
        uint[]? palette = null;
        byte[]? trns = null;
        var idat = new MemoryStream();
        var p = 8;
        while (p + 8 <= file.Length)
        {
            var len = (int)BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(p));
            var tag = System.Text.Encoding.ASCII.GetString(file, p + 4, 4);
            var data = file.AsSpan(p + 8, len);
            switch (tag)
            {
                case "IHDR":
                    width = (int)BinaryPrimitives.ReadUInt32BigEndian(data);
                    height = (int)BinaryPrimitives.ReadUInt32BigEndian(data[4..]);
                    depth = data[8];
                    type = data[9];
                    interlace = data[12];
                    break;
                case "PLTE":
                    palette = new uint[len / 3];
                    for (var i = 0; i < palette.Length; i++)
                        palette[i] = 0xFF000000u | (uint)data[i * 3] << 16 | (uint)data[i * 3 + 1] << 8 | data[i * 3 + 2];
                    break;
                case "tRNS":
                    trns = data.ToArray();
                    break;
                case "IDAT":
                    idat.Write(data);
                    break;
            }
            p += 12 + len;
        }
        if (interlace != 0) throw new InvalidDataException("interlaced PNG files are not supported; save it without interlacing");
        if (palette is not null && trns is not null)
            for (var i = 0; i < Math.Min(palette.Length, trns.Length); i++)
                palette[i] = (palette[i] & 0xFFFFFF) | (uint)trns[i] << 24;

        var channels = type switch { 0 => 1, 2 => 3, 3 => 1, 4 => 2, 6 => 4, _ => throw new InvalidDataException($"PNG colour type {type}") };
        var bitsPerPixel = channels * depth;
        var stride = (width * bitsPerPixel + 7) / 8;
        var bpp = Math.Max(1, bitsPerPixel / 8);
        idat.Position = 0;
        using var z = new ZLibStream(idat, CompressionMode.Decompress);
        var raw = new byte[(stride + 1) * height];
        z.ReadExactly(raw);

        // Undo the filters
        var prev = new byte[stride];
        var cur = new byte[stride];
        var pixels = new uint[width * height];
        for (var y = 0; y < height; y++)
        {
            var f = raw[y * (stride + 1)];
            Array.Copy(raw, y * (stride + 1) + 1, cur, 0, stride);
            for (var x = 0; x < stride; x++)
            {
                int a = x >= bpp ? cur[x - bpp] : 0, b = prev[x], c = x >= bpp ? prev[x - bpp] : 0;
                cur[x] = (byte)(cur[x] + f switch
                {
                    1 => a,
                    2 => b,
                    3 => (a + b) / 2,
                    4 => Paeth(a, b, c),
                    _ => 0,
                });
            }
            for (var x = 0; x < width; x++)
                pixels[y * width + x] = Pixel(cur, x, type, depth, palette, trns);
            (prev, cur) = (cur, prev);
        }
        return new Picture(width, height, pixels);
    }

    private static int Paeth(int a, int b, int c)
    {
        int p = a + b - c, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - c);
        return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
    }

    private static uint Pixel(byte[] row, int x, int type, int depth, uint[]? palette, byte[]? trns)
    {
        int Sample(int index)
        {
            if (depth == 8) return row[index];
            if (depth == 16) return row[index * 2];
            var perByte = 8 / depth;
            var shift = 8 - depth * (index % perByte + 1);
            var v = row[index / perByte] >> shift & ((1 << depth) - 1);
            return type == 3 ? v : v * 255 / ((1 << depth) - 1);
        }
        switch (type)
        {
            case 3:
            {
                var i = Sample(x);
                return palette is not null && i < palette.Length ? palette[i] : 0;
            }
            case 0:
            {
                var g = (uint)Sample(x);
                var alpha = trns is { Length: >= 2 } && Sample(x) == (depth == 16 ? trns[0] : trns[1] * 255 / ((1 << depth) - 1)) ? 0u : 255u;
                return alpha << 24 | g << 16 | g << 8 | g;
            }
            case 4: { var g = (uint)Sample(x * 2); return (uint)Sample(x * 2 + 1) << 24 | g << 16 | g << 8 | g; }
            case 2:
                return 0xFF000000u | (uint)Sample(x * 3) << 16 | (uint)Sample(x * 3 + 1) << 8 | (uint)Sample(x * 3 + 2);
            default:
                return (uint)Sample(x * 4 + 3) << 24 | (uint)Sample(x * 4) << 16 | (uint)Sample(x * 4 + 1) << 8 | (uint)Sample(x * 4 + 2);
        }
    }
}

/// <summary>
/// The pictures a program loads, cut into frames and turned into palette indices with one
/// palette for all of them, colours 128–255 (0–15 are the text colours, 0 is transparent, and
/// 16–127 are free for the program).
/// </summary>
public sealed class ImageSet
{
    /// <summary>The pictures get colours 128–255; 16–127 are left for the program's own PALETTE.</summary>
    public const int FirstColour = 128;
    public const int Colours = 256 - FirstColour;

    public sealed record Entry(string File, int W, int H, int Count, List<uint[]> Frames)
    {
        public byte[] Data { get; set; } = [];

        /// <summary>For a tileset: the size of the chip's tiles (8 or 16) the cells are made of, otherwise 0.</summary>
        public int Hardware { get; init; }

        public int K => Hardware == 0 ? 1 : W / Hardware;

        /// <summary>An Aseprite picture's tags, for SPRITE ANIM (its frames as they are in the file).</summary>
        public List<Anim> Anims { get; } = [];

        /// <summary>How a Tiled tileset's picture was cut, or null.</summary>
        public Cut? Cut { get; init; }
    }

    /// <summary>
    /// How a Tiled tileset's picture is cut: a margin round it, spacing between the tiles, how many tiles across and in
    /// all (0: as many as there are room for), and a colour to see through (RGB), if it has one.
    /// </summary>
    public sealed record Cut(int Margin, int Spacing, int Columns, int Count, uint? Transparent);

    /// <summary>
    /// A tag as SPRITE ANIM plays it: its steps, each a picture and the frames it is shown (60 a second), in the
    /// order its direction gives; played <see cref="Times"/> times (0: for ever).
    /// </summary>
    public sealed record Anim(string Name, (int Picture, int Frames)[] Steps, int Times);

    /// <summary>A tag's steps, as Aseprite plays them: forward, backward, or there and back (the ends once).</summary>
    public static Anim AnimOf(Nova68.Core.AsepriteFile ase, Nova68.Core.AsepriteFile.Tag tag)
    {
        var to = Math.Min(tag.To, ase.Frames.Count - 1);
        var forward = Enumerable.Range(tag.From, Math.Max(1, to - tag.From + 1)).ToList();
        var order = tag.Direction switch
        {
            Nova68.Core.AsepriteFile.Direction.Reverse => Enumerable.Reverse(forward).ToList(),
            Nova68.Core.AsepriteFile.Direction.PingPong => [.. forward, .. Enumerable.Reverse(forward).Skip(1).SkipLast(1)],
            Nova68.Core.AsepriteFile.Direction.PingPongReverse => [.. Enumerable.Reverse(forward), .. forward.Skip(1).SkipLast(1)],
            _ => forward,
        };
        return new Anim(tag.Name, [.. order.Select(f => (f, Math.Max(1, (int)Math.Round(ase.Frames[f].Duration * 60 / 1000.0))))], tag.Repeat);
    }

    private readonly List<Entry> _entries = [];
    public IReadOnlyList<Entry> Entries => _entries;
    public uint[] Palette { get; private set; } = [];

    private static readonly Regex SizeInName = new(@"_W(\d+)_H(\d+)(?:_B(\d+))?", RegexOptions.IgnoreCase);

    /// <summary>Adds a tileset with square cells of <paramref name="cell"/> pixels, made of the chip's 8 × 8 or 16 × 16 tiles.</summary>
    public int AddTileset(string path, int cell, int line, Cut? cut = null)
    {
        if (cell is < 8 or > 128 || cell % 8 != 0)
            throw new BasicError(line, "Tiles must be square, 8 to 128 pixels, and a multiple of 8 (16 and 32 are common)");
        var index = Add(path, cell, cell, 0, line, tileset: true, cut);
        return index;
    }

    /// <summary>A Tiled tileset's tiles put side by side as TILE LOAD cuts a picture: no margin or spacing, its see-through colour see-through.</summary>
    public static Picture Recut(Picture pic, int w, int h, Cut cut)
    {
        int m = cut.Margin, s = cut.Spacing;
        var across = cut.Columns > 0 ? cut.Columns : Math.Max(1, (pic.Width - 2 * m + s) / (w + s));
        var count = cut.Count > 0 ? cut.Count : across * Math.Max(1, (pic.Height - 2 * m + s) / (h + s));
        var rows = (count + across - 1) / across;
        var px = new uint[across * w * rows * h];
        for (var t = 0; t < count; t++)
        {
            int sx = m + t % across * (w + s), sy = m + t / across * (h + s), dx = t % across * w, dy = t / across * h;
            for (var y = 0; y < h && sy + y < pic.Height; y++)
                for (var x = 0; x < w && sx + x < pic.Width; x++)
                {
                    var c = pic.Pixels[(sy + y) * pic.Width + sx + x];
                    px[(dy + y) * across * w + dx + x] = cut.Transparent is { } key && (c & 0xFFFFFF) == key ? 0 : c;
                }
        }
        return new Picture(across * w, rows * h, px);
    }

    /// <summary>Adds a picture (or a sheet cut into w × h frames) and returns its number.</summary>
    public int Add(string path, int w, int h, int count, int line) => Add(path, w, h, count, line, tileset: false);

    private int Add(string path, int w, int h, int count, int line, bool tileset, Cut? cut = null)
    {
        var existing = _entries.FindIndex(e => e.File == path && e.W == w && e.H == h && e.Count == count && (e.Hardware > 0) == tileset && e.Cut == cut);
        if (existing >= 0) return existing;

        Picture pic;
        Nova68.Core.AsepriteFile? aseprite = null;
        try
        {
            var bytes = File.ReadAllBytes(path);
            if (Nova68.Core.N68Image.IsN68Image(bytes))
            {
                // A .n68i: its frames side by side, and their size unless the program gives one
                var img = Nova68.Core.N68Image.Read(bytes);
                var all = new uint[img.Width * img.Frames.Length * img.Height];
                var pw = img.Width * img.Frames.Length;
                for (var f = 0; f < img.Frames.Length; f++)
                {
                    var px = img.ToArgb(f);
                    for (var y = 0; y < img.Height; y++) Array.Copy(px, y * img.Width, all, y * pw + f * img.Width, img.Width);
                }
                pic = new Picture(pw, img.Height, all);
                if (w <= 0) (w, h, count) = (img.Width, img.Height, img.Frames.Length);
            }
            else if (Nova68.Core.AsepriteFile.IsAseprite(bytes) || Nova68.Core.AsepriteFile.IsSheet(bytes))
            {
                // An Aseprite picture, or a sprite sheet with its JSON (Aseprite's export, TexturePacker's): its frames side
                // by side, and their size unless the program gives one
                var ase = aseprite = Nova68.Core.AsepriteFile.IsAseprite(bytes) ? Nova68.Core.AsepriteFile.Read(bytes)
                    : Nova68.Core.AsepriteFile.ReadSheet(path, b => Png.Decode(b) is var p ? (p.Width, p.Height, p.Pixels) : default);
                var pw = ase.Width * ase.Frames.Count;
                var all = new uint[pw * ase.Height];
                for (var f = 0; f < ase.Frames.Count; f++)
                    for (var y = 0; y < ase.Height; y++) Array.Copy(ase.Frames[f].Pixels, y * ase.Width, all, y * pw + f * ase.Width, ase.Width);
                pic = new Picture(pw, ase.Height, all);
                if (w <= 0) (w, h, count) = (ase.Width, ase.Height, ase.Frames.Count);
            }
            else if (Nova68.Core.CvgFile.IsCvg(bytes))
            {
                // A Calamus picture (Nova 68's symbols): drawn now at the size the program gives (64 across if it gives
                // none, as high as its shape), one frame
                var (cw, ch) = Nova68.Core.CvgFile.Size(bytes);
                var rw = w > 0 ? w : 64;
                var rh = h > 0 ? h : Math.Max(1, (int)Math.Round(rw * (double)ch / cw));
                pic = new Picture(rw, rh, Nova68.Core.CvgFile.Render(bytes, rw, rh));
                (w, h, count) = (rw, rh, 1);
            }
            else pic = Png.Decode(bytes);
            if (cut is not null)
            {
                pic = Recut(pic, w, h, cut);
                if (cut.Count > 0) count = cut.Count;
            }
        }
        catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException)
        {
            throw new BasicError(line, $"Cannot read the picture {Path.GetFileName(path)}: {e.Message}");
        }
        if (w <= 0 && SizeInName.Match(Path.GetFileNameWithoutExtension(path)) is { Success: true } m)
        {
            w = int.Parse(m.Groups[1].Value);
            h = int.Parse(m.Groups[2].Value);
            if (m.Groups[3].Success) count = int.Parse(m.Groups[3].Value);
        }
        if (w <= 0) (w, h, count) = (pic.Width, pic.Height, 1);
        if (h <= 0) h = w;
        var across = pic.Width / w;
        var max = across * (pic.Height / h);
        if (max == 0) throw new BasicError(line, $"{Path.GetFileName(path)} is smaller than one {w} × {h} picture");
        if (count <= 0 || count > max) count = max;

        var frames = new List<uint[]>();
        for (var f = 0; f < count; f++)
        {
            var fx = f % across * w;
            var fy = f / across * h;
            var frame = new uint[w * h];
            for (var y = 0; y < h; y++)
                Array.Copy(pic.Pixels, (fy + y) * pic.Width + fx, frame, y * w, w);
            frames.Add(frame);
        }
        var entry = new Entry(path, w, h, count, frames) { Hardware = tileset ? (w % 16 == 0 ? 16 : 8) : 0, Cut = cut };
        if (aseprite is not null && !tileset && w == aseprite.Width && h == aseprite.Height)
            foreach (var tag in aseprite.Tags.Where(t => t.From < count && entry.Anims.All(a => a.Name != t.Name)))
                entry.Anims.Add(AnimOf(aseprite, tag));
        _entries.Add(entry);
        return _entries.Count - 1;
    }

    /// <summary>Makes the palette and turns every frame into palette indices.</summary>
    public void Build()
    {
        static uint Key(uint c)
        {
            var a = c >> 24;
            if (a < 128) return 0; // transparent
            if (a >= 250) a = 255;
            return a << 24 | (c & 0xFFFFFF);
        }
        var used = new Dictionary<uint, int>();
        foreach (var e in _entries)
            foreach (var f in e.Frames)
                foreach (var c in f)
                    if (Key(c) is var k and not 0) used[k] = used.GetValueOrDefault(k) + 1;

        var palette = used.Count <= Colours ? used.Keys.ToList() : MedianCut(used, Colours);
        Palette = palette.ToArray();
        var lookup = new Dictionary<uint, byte>();
        byte Index(uint c)
        {
            var k = Key(c);
            if (k == 0) return 0;
            if (lookup.TryGetValue(k, out var i)) return i;
            var best = 0;
            var bestD = long.MaxValue;
            for (var j = 0; j < palette.Count; j++)
            {
                var p = palette[j];
                long dr = (int)(p >> 16 & 255) - (int)(k >> 16 & 255), dg = (int)(p >> 8 & 255) - (int)(k >> 8 & 255),
                    db = (int)(p & 255) - (int)(k & 255), da = (int)(p >> 24) - (int)(k >> 24);
                var d = dr * dr * 3 + dg * dg * 4 + db * db * 2 + da * da;
                if (d < bestD) (best, bestD) = (j, d);
            }
            return lookup[k] = (byte)(FirstColour + best);
        }
        foreach (var e in _entries)
        {
            if (e.Hardware > 0)
            {
                // The chip's tiles: an empty one first, then each cell's k × k tiles, row by row
                int hw = e.Hardware, k = e.K, size = hw * hw;
                var tiles = new byte[size * (1 + e.Count * k * k)];
                var at = size;
                for (var f = 0; f < e.Count; f++)
                    for (var ty = 0; ty < k; ty++)
                        for (var tx = 0; tx < k; tx++, at += size)
                            for (var y = 0; y < hw; y++)
                                for (var x = 0; x < hw; x++)
                                    tiles[at + y * hw + x] = Index(e.Frames[f][(ty * hw + y) * e.W + tx * hw + x]);
                e.Data = tiles;
                continue;
            }
            var data = new byte[e.W * e.H * e.Count];
            for (var f = 0; f < e.Count; f++)
                for (var i = 0; i < e.W * e.H; i++)
                    data[f * e.W * e.H + i] = Index(e.Frames[f][i]);
            e.Data = data;
        }
    }

    /// <summary>Median cut: splits the colours along their widest channel until there are enough boxes.</summary>
    private static List<uint> MedianCut(Dictionary<uint, int> colours, int count)
    {
        var boxes = new List<List<(uint C, int N)>> { colours.Select(kv => (kv.Key, kv.Value)).ToList() };
        static int Ch(uint c, int i) => (int)(c >> (i * 8) & 255); // 0 b, 1 g, 2 r, 3 a
        while (boxes.Count < count)
        {
            var box = boxes.Where(b => b.Count > 1).OrderByDescending(b => b.Sum(x => x.N)).FirstOrDefault();
            if (box is null) break;
            var channel = Enumerable.Range(0, 4).OrderByDescending(i => box.Max(x => Ch(x.C, i)) - box.Min(x => Ch(x.C, i))).First();
            box.Sort((a, b) => Ch(a.C, channel).CompareTo(Ch(b.C, channel)));
            var total = box.Sum(x => x.N);
            var half = 0;
            var split = 1;
            for (; split < box.Count - 1; split++)
            {
                half += box[split - 1].N;
                if (half * 2 >= total) break;
            }
            boxes.Remove(box);
            boxes.Add(box.Take(split).ToList());
            boxes.Add(box.Skip(split).ToList());
        }
        return boxes.Select(b =>
        {
            long n = b.Sum(x => x.N), r = 0, g = 0, bl = 0, a = 0;
            foreach (var (c, w) in b)
            {
                r += Ch(c, 2) * w;
                g += Ch(c, 1) * w;
                bl += Ch(c, 0) * w;
                a += Ch(c, 3) * w;
            }
            return (uint)(a / n) << 24 | (uint)(r / n) << 16 | (uint)(g / n) << 8 | (uint)(bl / n);
        }).ToList();
    }
}
