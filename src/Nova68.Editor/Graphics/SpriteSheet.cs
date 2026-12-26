using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;

namespace Nova68.Editor.Graphics;

/// <summary>
/// A picture cut into frames of the same size, as SPRITE LOAD, IMAGE LOAD and TILE LOAD read
/// it: the frames row by row, <see cref="Across"/> to a row. Pixels are $AARRGGBB, or with a
/// palette of its own (<see cref="Palette"/>) each pixel's colour number in it, 0 see-through.
/// </summary>
public sealed partial class SpriteSheet
{
    public string? Path { get; set; }

    /// <summary>An Atari ST or Amiga picture this was read from (DEGAS, NEOchrome, Spectrum 512, IFF): never written
    /// over, so <see cref="Path"/> is null until it is saved (as a PNG or an .n68i, beside it).</summary>
    public string? Source { get; set; }

    /// <summary>What the picture read had that is not kept here (its colour cycling), to say, or null.</summary>
    public string? Lost { get; set; }

    /// <summary>For a .n68i: its format (N68Image.Indexed …) and the palette's first colour, kept when it is saved again.</summary>
    public int ImageFormat { get; set; }
    public int First { get; set; } = 1;

    /// <summary>The picture's own palette, as NovaOS's Paint keeps one (and an .n68i, DEGAS or Deluxe Paint): with
    /// one its frames hold colour numbers in it (0 see-through, its first entry unused), so a colour changed there
    /// changes wherever it is and ranges of them cycle; null, any colour ($AARRGGBB).</summary>
    public uint[]? Palette { get; set; }

    /// <summary>Its colours cycled, as Deluxe Paint's CRNG has them (Low and High numbers in <see cref="Palette"/>).</summary>
    public List<Nova68.Core.CycleRange> Ranges { get; set; } = [];

    /// <summary>A pixel's colour, $AARRGGBB: itself, or its colour in the palette (<paramref name="shown"/>: the
    /// palette as shown, cycled).</summary>
    public uint Colour(uint value, uint[]? shown = null)
    {
        var palette = shown ?? Palette;
        return palette is null ? value : value == 0 ? 0 : value < palette.Length ? palette[value] : 0xFF00_0000;
    }

    /// <summary>A frame as $AARRGGBB pixels (itself when it is one already).</summary>
    public uint[] Argb(uint[] frame, uint[]? shown = null)
    {
        var palette = shown ?? Palette;
        if (palette is null) return frame;
        var px = new uint[frame.Length];
        for (var i = 0; i < px.Length; i++) px[i] = Colour(frame[i], palette);
        return px;
    }

    /// <summary>The frames as $AARRGGBB pixels.</summary>
    public List<uint[]> ArgbFrames() => [.. Frames.Select(f => Argb(f))];

    /// <summary>Its colours made a palette of its own: see-through 0, then each colour it uses in the order met (and
    /// <paramref name="keep"/>, the colour chosen), each pixel its number; of more than 255 the most used are kept,
    /// the others drawn in their nearest. → how many colours it had.</summary>
    public int ToOwnPalette(uint keep = 0)
    {
        if (Palette is not null) return Palette.Length - 1;
        var counts = new Dictionary<uint, int>();
        var order = new List<uint>();
        foreach (var f in Frames)
            foreach (var p in f)
                if (p >> 24 != 0)
                {
                    if (counts.TryAdd(p, 0)) order.Add(p);
                    counts[p]++;
                }
        var had = order.Count;
        if (keep >> 24 != 0 && counts.TryAdd(keep, 0)) order.Add(keep);
        if (order.Count > 255)
        {
            var most = order.OrderByDescending(c => counts[c]).Take(255).ToHashSet();
            order = [.. order.Where(most.Contains)];
        }
        var palette = new uint[order.Count + 1];
        var number = new Dictionary<uint, uint>();
        for (var i = 0; i < order.Count; i++)
        {
            palette[i + 1] = order[i];
            number[order[i]] = (uint)i + 1;
        }
        foreach (var f in Frames)
            for (var i = 0; i < f.Length; i++)
                f[i] = f[i] >> 24 == 0 ? 0 : number.TryGetValue(f[i], out var n) ? n : Palettes.Nearest(palette, f[i]);
        Palette = palette;
        Ranges = [];
        return had;
    }

    /// <summary>Any colour again: each pixel its colour, the palette and its ranges gone.</summary>
    public void ToAnyColours()
    {
        if (Palette is null) return;
        for (var f = 0; f < Frames.Count; f++) Frames[f] = Argb(Frames[f]);
        Palette = null;
        Ranges = [];
    }

    /// <summary>A sheet as this one is but its frames (its name, its palette and ranges, its .n68i format).</summary>
    public SpriteSheet Like(int w, int h, int across) => new(w, h, 0, across)
    {
        Path = Path, Source = Source, Lost = Lost, ImageFormat = ImageFormat, First = First,
        Palette = (uint[]?)Palette?.Clone(), Ranges = [.. Ranges],
    };

    public static bool IsN68i(string path) => System.IO.Path.GetExtension(path).Equals(".n68i", StringComparison.OrdinalIgnoreCase);
    public int W { get; private set; }
    public int H { get; private set; }
    public int Across { get; private set; }
    public List<uint[]> Frames { get; } = [];

    public SpriteSheet(int w, int h, int count = 1, int across = 0)
    {
        W = w;
        H = h;
        Across = across > 0 ? across : Math.Max(1, count);
        for (var i = 0; i < count; i++) Frames.Add(new uint[w * h]);
    }

    [GeneratedRegex(@"_W(\d+)_H(\d+)(?:_B(\d+))?", RegexOptions.IgnoreCase)]
    private static partial Regex SizeInName();

    /// <summary>Reads a PNG, cut into frames of <paramref name="w"/> × <paramref name="h"/> (0: from the name, else the
    /// whole picture), a .n68i, or an Atari ST or Amiga picture. With <paramref name="ownPalette"/> a picture of a palette
    /// (an .n68i of one, DEGAS, NEOchrome, Deluxe Paint's) keeps it, and its ranges: its frames colour numbers.</summary>
    public static SpriteSheet Load(string path, int w = 0, int h = 0, int count = 0, bool ownPalette = false)
    {
        var bytes = File.ReadAllBytes(path);
        if (Nova68.Core.OldPictures.Known(path))
        {
            // The old computers' pictures, as NovaOS shows them and Paint opens them: one frame, its colours as they are
            var old = Nova68.Core.OldPictures.Read(bytes, path);
            var picture = new SpriteSheet(old.Width, old.Height) { Source = path };
            var frame = picture.Frames[0];
            if (ownPalette && old.Palette is { } pal && old.Indices is { } numbers && (pal.Length <= 255 || numbers.Distinct().Count() <= 255))
            {
                // Its palette, from 1 (0 see-through), as Paint keeps it; of 256, those it uses
                var to = Enumerable.Range(0, 256).Select(i => (uint)i + 1).ToArray();
                IEnumerable<int> kept = Enumerable.Range(0, pal.Length);
                if (pal.Length > 255)
                {
                    var used = numbers.Distinct().Order().Select(v => (int)v).ToArray();
                    for (var i = 0; i < used.Length; i++) to[used[i]] = (uint)i + 1;
                    kept = used;
                    if (old.Ranges.Count > 0) picture.Lost = "its colour cycling (of its 256 colours, those it uses are kept)";
                }
                else picture.Ranges = [.. old.Ranges.Select(r => r with { Low = r.Low + 1, High = r.High + 1 })];
                picture.Palette = [0, .. kept.Select(i => 0xFF000000u | (pal[i] & 0xFFFFFF))];
                for (var i = 0; i < frame.Length; i++) frame[i] = to[numbers[i]];
                return picture;
            }
            for (var i = 0; i < frame.Length; i++) frame[i] = 0xFF000000u | (old.Pixels[i] & 0xFFFFFF);
            if (old.Ranges.Any(r => r.Active)) picture.Lost = "its colour cycling (its own palette keeps it)";
            return picture;
        }
        if (Nova68.Core.N68Image.IsN68Image(bytes))
        {
            var img = Nova68.Core.N68Image.Read(bytes);
            var n68i = new SpriteSheet(img.Width, img.Height, 0, img.Frames.Length)
            {
                Path = path, ImageFormat = img.Format, First = Math.Max(1, img.First),
            };
            if (ownPalette && img.Format is Nova68.Core.N68Image.Indexed or Nova68.Core.N68Image.Bitplanes)
            {
                // Its colours by their numbers, as the program shows them; those below its first black (unused)
                var frames = Enumerable.Range(0, img.Frames.Length).Select(img.Indices).ToList();
                var top = Math.Max(img.First + img.Palette.Length - 1, frames.Count == 0 ? 0 : frames.Max(f => f.Length == 0 ? 0 : f.Max()));
                var palette = new uint[Math.Clamp(top + 1, 2, 256)];
                for (var i = 1; i < palette.Length; i++)
                    palette[i] = i - img.First is var at && at >= 0 && at < img.Palette.Length ? img.Palette[at] : 0xFF00_0000;
                n68i.Palette = palette;
                n68i.Ranges = [.. img.Ranges.Where(r => r.Low >= 1 && r.High < palette.Length)];
                foreach (var f in frames) n68i.Frames.Add([.. f.Select(v => (uint)v)]);
                return n68i;
            }
            for (var f = 0; f < img.Frames.Length; f++) n68i.Frames.Add(img.ToArgb(f));
            return n68i;
        }
        Nova68.Basic.Picture pic;
        string? source = null;
        if (Nova68.Core.AsepriteFile.IsAseprite(bytes) || Nova68.Core.AsepriteFile.IsSheet(bytes))
        {
            // An Aseprite picture, or a sprite sheet's JSON (Aseprite's export, TexturePacker's), as a new one (Save keeps
            // it beside it): its frames, or one frame cut as a sheet is
            var ase = Nova68.Core.AsepriteFile.IsAseprite(bytes) ? Nova68.Core.AsepriteFile.Read(bytes)
                : Nova68.Core.AsepriteFile.ReadSheet(path, b => Nova68.Basic.Png.Decode(b) is var p ? (p.Width, p.Height, p.Pixels) : default);
            var tags = ase.Tags.Count == 0 ? null : $"its tags ({string.Join(", ", ase.Tags.Select(t => t.Name))}) and the frames' times";
            if (ase.Frames.Count > 1 && w <= 0)
            {
                var frames = new SpriteSheet(ase.Width, ase.Height, 0, ase.Frames.Count) { Source = path, Lost = tags };
                foreach (var f in ase.Frames) frames.Frames.Add((uint[])f.Pixels.Clone());
                return frames;
            }
            pic = new Nova68.Basic.Picture(ase.Width, ase.Height, ase.Frames[0].Pixels);
            source = path;
        }
        else pic = Nova68.Basic.Png.Decode(bytes);
        if (w <= 0 && SizeInName().Match(System.IO.Path.GetFileNameWithoutExtension(path)) is { Success: true } m)
        {
            w = int.Parse(m.Groups[1].Value);
            h = int.Parse(m.Groups[2].Value);
            if (m.Groups[3].Success) count = int.Parse(m.Groups[3].Value);
        }
        if (w <= 0 || w > pic.Width) w = pic.Width;
        if (h <= 0 || h > pic.Height) h = w <= pic.Height ? w : pic.Height;
        var across = Math.Max(1, pic.Width / w);
        var max = across * Math.Max(1, pic.Height / h);
        if (count <= 0 || count > max) count = max;
        var sheet = source is null ? new SpriteSheet(w, h, 0, across) { Path = path } : new SpriteSheet(w, h, 0, across) { Source = source };
        for (var f = 0; f < count; f++)
        {
            int fx = f % across * w, fy = f / across * h;
            var frame = new uint[w * h];
            for (var y = 0; y < h; y++)
                Array.Copy(pic.Pixels, (fy + y) * pic.Width + fx, frame, y * w, w);
            sheet.Frames.Add(frame);
        }
        // Trailing empty frames of a full sheet are not frames (a sheet of 5 in a 3 × 2 grid)
        while (count > 1 && w * h > 0 && sheet.Frames.Count > 1 && sheet.Frames[^1].All(p => p >> 24 == 0) && count == max)
            sheet.Frames.RemoveAt(sheet.Frames.Count - 1);
        return sheet;
    }

    /// <summary>The frames cut again in another size, from the same picture.</summary>
    public SpriteSheet Recut(int w, int h)
    {
        var (pw, ph, pixels) = Compose();
        var sheet = Like(w, h, Math.Max(1, pw / w));
        var across = Math.Max(1, pw / w);
        var count = across * Math.Max(1, ph / h);
        for (var f = 0; f < count; f++)
        {
            int fx = f % across * w, fy = f / across * h;
            var frame = new uint[w * h];
            for (var y = 0; y < h && fy + y < ph; y++)
                for (var x = 0; x < w && fx + x < pw; x++)
                    frame[y * w + x] = pixels[(fy + y) * pw + fx + x];
            sheet.Frames.Add(frame);
        }
        while (sheet.Frames.Count > 1 && sheet.Frames[^1].All(p => p >> 24 == 0)) sheet.Frames.RemoveAt(sheet.Frames.Count - 1);
        return sheet;
    }

    /// <summary>The whole picture: the frames (<paramref name="frames"/>: these, else its own) row by row,
    /// <see cref="Across"/> to a row.</summary>
    public (int W, int H, uint[] Pixels) Compose(IReadOnlyList<uint[]>? frames = null)
    {
        var Frames = frames ?? this.Frames;
        var across = Math.Min(Across, Math.Max(1, Frames.Count));
        var rows = (Frames.Count + across - 1) / across;
        int pw = across * W, ph = Math.Max(1, rows) * H;
        var pixels = new uint[pw * ph];
        for (var f = 0; f < Frames.Count; f++)
        {
            int fx = f % across * W, fy = f / across * H;
            for (var y = 0; y < H; y++)
                Array.Copy(Frames[f], y * W, pixels, (fy + y) * pw + fx, W);
        }
        return (pw, ph, pixels);
    }

    /// <summary>Writes the picture as a PNG (RGBA), the frames where SPRITE LOAD finds them; or as
    /// a .n68i in <see cref="ImageFormat"/>. → null, or why it could not be written.</summary>
    public string? Save(string path)
    {
        if (IsN68i(path))
        {
            var format = ImageFormat == 0 ? Nova68.Core.N68Image.Indexed : ImageFormat;
            var (img, error) = Palette is not null && format is Nova68.Core.N68Image.Indexed or Nova68.Core.N68Image.Bitplanes
                ? (Nova68.Core.N68Image.FromIndexed(Frames, W, H, format, Palette, First, Ranges), null)    // its numbers as they are
                : Nova68.Core.N68Image.FromArgb(ArgbFrames(), W, H, format, First);
            if (img is null) return error;
            Nova68.Core.SafeFile.WriteAllBytes(path, img.Write());
        }
        else
        {
            var (w, h, pixels) = Compose(ArgbFrames());
            Nova68.Core.SafeFile.WriteAllBytes(path, PngWriter.Encode(w, h, pixels));
        }
        Path = path;
        return null;
    }

    /// <summary>
    /// For assembler: name.bin with the frames one after the other as palette indices (a byte a
    /// pixel, 0 = transparent), name_pal.bin with their colours ($AARRGGBB longs) from colour
    /// <paramref name="first"/>, and name.i with the sizes. → what was written, or why not.
    /// </summary>
    public string ExportAsm(string basePath, int first)
    {
        var colours = new List<uint>();
        var data = new byte[Frames.Count * W * H];
        if (Palette is not null)
        {
            // Its own palette: the numbers as they are, its colours from the lowest it uses
            var img = Nova68.Core.N68Image.FromIndexed(Frames, W, H, Nova68.Core.N68Image.Indexed, Palette, 255, []);
            first = img.First;
            colours.AddRange(img.Palette);
            for (var f = 0; f < Frames.Count; f++) img.Frames[f].CopyTo(data, f * W * H);
        }
        else
        {
            var index = new Dictionary<uint, int>();
            foreach (var frame in Frames)
                foreach (var p in frame)
                    if (p >> 24 != 0 && !index.ContainsKey(p))
                    {
                        index[p] = colours.Count;
                        colours.Add(p);
                    }
            if (first < 1 || first + colours.Count > 256)
                return $"The picture has {colours.Count} colours: from colour {first} they do not fit in the 256 (0 is transparent).";
            for (var f = 0; f < Frames.Count; f++)
                for (var i = 0; i < W * H; i++)
                {
                    var p = Frames[f][i];
                    data[f * W * H + i] = p >> 24 == 0 ? (byte)0 : (byte)(first + index[p]);
                }
        }
        var palette = new byte[colours.Count * 4];
        for (var i = 0; i < colours.Count; i++)
        {
            var c = colours[i];
            palette[i * 4] = (byte)(c >> 24);
            palette[i * 4 + 1] = (byte)(c >> 16);
            palette[i * 4 + 2] = (byte)(c >> 8);
            palette[i * 4 + 3] = (byte)c;
        }
        var name = System.IO.Path.GetFileNameWithoutExtension(basePath);
        var dir = System.IO.Path.GetDirectoryName(basePath) ?? ".";
        var label = Regex.Replace(name, @"[^A-Za-z0-9_]", "_").ToUpperInvariant();
        File.WriteAllBytes(System.IO.Path.Combine(dir, name + ".bin"), data);
        File.WriteAllBytes(System.IO.Path.Combine(dir, name + "_pal.bin"), palette);
        var inc = new StringBuilder();
        inc.AppendLine($"; {name}: made by the Nova 68 sprite editor from {System.IO.Path.GetFileName(Path ?? name)}");
        inc.AppendLine($";   {name}.bin      {Frames.Count} frames of {W} × {H}, a byte a pixel, 0 = transparent");
        inc.AppendLine($";   {name}_pal.bin  their {colours.Count} colours, $AARRGGBB, for VID_PALETTE+({first}*4)");
        inc.AppendLine($"{label}_W{"",-8}equ     {W}");
        inc.AppendLine($"{label}_H{"",-8}equ     {H}");
        inc.AppendLine($"{label}_FRAMES{"",-3}equ     {Frames.Count}");
        inc.AppendLine($"{label}_SIZE{"",-5}equ     {W * H}                     ; bytes a frame");
        inc.AppendLine($"{label}_COLOUR{"",-3}equ     {first}                     ; its first colour");
        inc.AppendLine($"{label}_COLOURS{"",-2}equ     {colours.Count}");
        File.WriteAllText(System.IO.Path.Combine(dir, name + ".i"), inc.ToString());
        return $"Wrote {name}.bin, {name}_pal.bin and {name}.i: {Frames.Count} frames, {colours.Count} colours from colour {first}.";
    }
}

/// <summary>A small PNG writer: RGBA, 8 bits a channel.</summary>
public static class PngWriter
{
    public static byte[] Encode(int w, int h, uint[] argb)
    {
        var raw = new byte[h * (w * 4 + 1)];
        for (var y = 0; y < h; y++)
        {
            var o = y * (w * 4 + 1);
            raw[o++] = 0;                                   // no filter
            for (var x = 0; x < w; x++)
            {
                var p = argb[y * w + x];
                raw[o++] = (byte)(p >> 16);
                raw[o++] = (byte)(p >> 8);
                raw[o++] = (byte)p;
                raw[o++] = (byte)(p >> 24);
            }
        }
        using var zipped = new MemoryStream();
        using (var z = new ZLibStream(zipped, CompressionLevel.Optimal, true)) z.Write(raw);
        using var png = new MemoryStream();
        png.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        var header = new byte[13];
        BigEndian(header, 0, (uint)w);
        BigEndian(header, 4, (uint)h);
        header[8] = 8;                                      // bits a channel
        header[9] = 6;                                      // RGBA
        Chunk(png, "IHDR", header);
        Chunk(png, "IDAT", zipped.ToArray());
        Chunk(png, "IEND", []);
        return png.ToArray();
    }

    private static void Chunk(Stream s, string type, byte[] data)
    {
        var head = new byte[8];
        BigEndian(head, 0, (uint)data.Length);
        Encoding.ASCII.GetBytes(type, 0, 4, head, 4);
        s.Write(head);
        s.Write(data);
        var crc = Crc(Crc(0xFFFFFFFF, head.AsSpan(4)), data) ^ 0xFFFFFFFF;
        var tail = new byte[4];
        BigEndian(tail, 0, crc);
        s.Write(tail);
    }

    private static readonly uint[] CrcTable = Enumerable.Range(0, 256).Select(n =>
    {
        var c = (uint)n;
        for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
        return c;
    }).ToArray();

    private static uint Crc(uint crc, ReadOnlySpan<byte> data)
    {
        foreach (var b in data) crc = CrcTable[(crc ^ b) & 0xFF] ^ (crc >> 8);
        return crc;
    }

    private static void BigEndian(byte[] b, int at, uint v)
    {
        b[at] = (byte)(v >> 24);
        b[at + 1] = (byte)(v >> 16);
        b[at + 2] = (byte)(v >> 8);
        b[at + 3] = (byte)v;
    }
}

/// <summary>The pictures and maps a Basic program loads, found in its text.</summary>
public static partial class ProgramGraphics
{
    public sealed record Picture(string Path, int W, int H, int Count, bool Tileset, string Line);

    [GeneratedRegex(@"^\s*(?:\d+\s+)?(SPRITE|IMAGE)\s+LOAD\s+[^,]+,\s*""([^""]+)""(?:\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*(\d+))?)?", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex SpriteLoad();

    [GeneratedRegex(@"^\s*(?:\d+\s+)?TILE\s+LOAD\s+""([^""]+)""\s*,\s*(\d+)(?:\s*,\s*(\d+))?", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex TileLoad();

    [GeneratedRegex(@"^\s*(?:\d+\s+)?MAP\s+LOAD\s+""([^""]+)""", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex MapLoad();

    [GeneratedRegex(@"^[^;*]*\bincbin\s+""([^""]+\.n68i)""", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex IncbinImage();

    public static List<Picture> Pictures(string text, string folder)
    {
        var list = new List<Picture>();
        foreach (Match m in SpriteLoad().Matches(text))
        {
            int Num(int g) => m.Groups[g].Success ? int.Parse(m.Groups[g].Value) : 0;
            list.Add(new Picture(System.IO.Path.GetFullPath(System.IO.Path.Combine(folder, m.Groups[2].Value)), Num(3), Num(4), Num(5), false, m.Value.Trim()));
        }
        foreach (Match m in TileLoad().Matches(text))
        {
            var w = int.Parse(m.Groups[2].Value);
            var h = m.Groups[3].Success ? int.Parse(m.Groups[3].Value) : w;
            list.Add(new Picture(System.IO.Path.GetFullPath(System.IO.Path.Combine(folder, m.Groups[1].Value)), w, h, 0, true, m.Value.Trim()));
        }
        foreach (Match m in IncbinImage().Matches(text))         // assembler: incbin "logo.n68i"
            list.Add(new Picture(System.IO.Path.GetFullPath(System.IO.Path.Combine(folder, m.Groups[1].Value)), 0, 0, 0, false, m.Value.Trim()));
        return list.DistinctBy(p => (p.Path, p.W, p.H)).ToList();
    }

    public static List<string> Maps(string text, string folder) =>
        MapLoad().Matches(text).Select(m => System.IO.Path.GetFullPath(System.IO.Path.Combine(folder, m.Groups[1].Value))).Distinct().ToList();
}
