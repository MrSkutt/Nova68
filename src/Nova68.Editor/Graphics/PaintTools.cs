using Nova68.Core;

namespace Nova68.Editor.Graphics;

// The tools the sprite editor has from NovaOS's Paint (and Paint from Deluxe Paint): where a polygon, a curve,
// the spray and the grid's points land, the brush taken from a picture, and text in the machine's two fonts
public static partial class Shapes
{
    /// <summary>A polygon through its corners, closed: its edges, or with <paramref name="fill"/> the rows between
    /// them too (each row filled between its edges, two by two, as Paint fills it).</summary>
    public static IEnumerable<(int X, int Y)> Polygon(IReadOnlyList<(int X, int Y)> corners, bool fill)
    {
        if (corners.Count == 0) yield break;
        if (fill && corners.Count >= 3)
        {
            int top = corners.Min(c => c.Y), bottom = corners.Max(c => c.Y);
            var xs = new List<double>();
            for (var y = top; y <= bottom; y++)
            {
                xs.Clear();
                for (var i = 0; i < corners.Count; i++)
                {
                    var (ax, ay) = corners[i];
                    var (bx, by) = corners[(i + 1) % corners.Count];
                    if (ay == by || y < Math.Min(ay, by) || y >= Math.Max(ay, by)) continue;   // (each edge's top row, not its bottom)
                    xs.Add(ax + (y - ay) * (double)(bx - ax) / (by - ay));
                }
                xs.Sort();
                for (var k = 0; k + 1 < xs.Count; k += 2)
                    for (var x = (int)Math.Ceiling(xs[k]); x <= (int)Math.Floor(xs[k + 1]); x++)
                        yield return (x, y);
            }
        }
        foreach (var p in Polyline(corners, closed: true)) yield return p;
    }

    /// <summary>Lines from corner to corner (and back to the first, <paramref name="closed"/>).</summary>
    public static IEnumerable<(int X, int Y)> Polyline(IReadOnlyList<(int X, int Y)> corners, bool closed)
    {
        if (corners.Count == 1) yield return corners[0];
        var n = closed && corners.Count > 2 ? corners.Count : corners.Count - 1;
        for (var i = 0; i < n; i++)
        {
            var (ax, ay) = corners[i];
            var (bx, by) = corners[(i + 1) % corners.Count];
            foreach (var p in Line(ax, ay, bx, by)) yield return p;
        }
    }

    /// <summary>A curve from (<paramref name="ax"/>, <paramref name="ay"/>) to (<paramref name="bx"/>,
    /// <paramref name="by"/>), bent so that its middle is at (<paramref name="mx"/>, <paramref name="my"/>): Paint's
    /// curve, a line dragged and then bent to the pointer (a quadratic Bézier through that point).</summary>
    public static IEnumerable<(int X, int Y)> Curve(int ax, int ay, int bx, int by, int mx, int my)
    {
        // Its control point, so that the curve is at m halfway: a/4 + c/2 + b/4 = m
        double cx = 2.0 * mx - (ax + bx) / 2.0, cy = 2.0 * my - (ay + by) / 2.0;
        var length = Math.Abs(cx - ax) + Math.Abs(cy - ay) + Math.Abs(bx - cx) + Math.Abs(by - cy);
        var steps = Math.Max(2, (int)Math.Ceiling(length / 3)) & ~1;                    // (even: its middle one of them)
        int px = ax, py = ay;
        yield return (ax, ay);
        for (var i = 1; i <= steps; i++)
        {
            double t = i / (double)steps, u = 1 - t;
            var x = (int)Math.Round(u * u * ax + 2 * u * t * cx + t * t * bx);
            var y = (int)Math.Round(u * u * ay + 2 * u * t * cy + t * t * by);
            foreach (var p in Line(px, py, x, y).Skip(1)) yield return p;
            (px, py) = (x, y);
        }
    }

    /// <summary>The spray: <paramref name="dots"/> places in the square about (x, y), those in its round kept
    /// (<paramref name="reach"/> pixels from it), as Paint's.</summary>
    public static IEnumerable<(int X, int Y)> Spray(int x, int y, int reach, int dots, Random random)
    {
        for (var i = 0; i < dots; i++)
        {
            int dx = random.Next(-reach, reach + 1), dy = random.Next(-reach, reach + 1);
            if (dx * dx + dy * dy <= reach * reach) yield return (x + dx, y + dy);
        }
    }

    /// <summary>The nearest point of a grid of <paramref name="step"/> pixels (Paint's G).</summary>
    public static int Snap(int v, int step) => step <= 1 ? v : (int)Math.Floor((v + step / 2) / (double)step) * step;
}

/// <summary>
/// A brush, as Deluxe Paint and NovaOS's Paint have it: a part of a picture, taken with a box drawn round it,
/// that the pencil, the lines, the shapes' edges and the spray then draw with (its middle where they draw,
/// see-through where the picture was). Turned over, a quarter round, twice as large or half.
/// </summary>
public sealed class Brush
{
    /// <summary>The largest a brush is made (Twice stops there).</summary>
    public const int Most = 1024;

    public int W { get; }
    public int H { get; }

    /// <summary>Its pixels, a row after the other: $AARRGGBB, or colour numbers in <see cref="Palette"/>.</summary>
    public uint[] Pixels { get; }

    /// <summary>The palette its pixels are numbers in (0 see-through), when it was taken from a picture of its own
    /// palette; null, $AARRGGBB.</summary>
    public uint[]? Palette { get; }

    public Brush(int w, int h, uint[] pixels, uint[]? palette = null)
    {
        if (w < 1 || h < 1 || pixels.Length != w * h) throw new ArgumentException("not a brush's size");
        (W, H, Pixels, Palette) = (w, h, pixels, palette);
    }

    /// <summary>The brush for a picture of <paramref name="palette"/> (null: of any colour): numbers stay numbers,
    /// as Paint's do (their colours the picture's); colours become the nearest numbers, numbers their colours.</summary>
    public Brush For(uint[]? palette)
    {
        if ((Palette is null) == (palette is null)) return this;
        var px = new uint[Pixels.Length];
        for (var i = 0; i < px.Length; i++)
        {
            var p = Pixels[i];
            px[i] = palette is null ? (p == 0 ? 0 : p < Palette!.Length ? Palette[p] : 0xFF00_0000)
                : p >> 24 == 0 ? 0 : Palettes.Nearest(palette, p);
        }
        return new Brush(W, H, px, palette);
    }

    /// <summary>The part of a frame (<paramref name="fw"/> × <paramref name="fh"/>) from one corner to the other,
    /// both in it, cut to the frame; null when none of it is in the frame. <paramref name="palette"/>: the frame's,
    /// when its pixels are colour numbers.</summary>
    public static Brush? Take(uint[] frame, int fw, int fh, int x0, int y0, int x1, int y1, uint[]? palette = null)
    {
        (x0, x1) = (Math.Max(0, Math.Min(x0, x1)), Math.Min(fw - 1, Math.Max(x0, x1)));
        (y0, y1) = (Math.Max(0, Math.Min(y0, y1)), Math.Min(fh - 1, Math.Max(y0, y1)));
        if (x1 < x0 || y1 < y0) return null;
        int w = x1 - x0 + 1, h = y1 - y0 + 1;
        var pixels = new uint[w * h];
        for (var y = 0; y < h; y++) Array.Copy(frame, (y0 + y) * fw + x0, pixels, y * w, w);
        return new Brush(w, h, pixels, (uint[]?)palette?.Clone());
    }

    /// <summary>Turned over left to right (Paint's X).</summary>
    public Brush FlippedX() => Make(W, H, (x, y) => Pixels[y * W + W - 1 - x]);

    /// <summary>Turned over top to bottom (Y).</summary>
    public Brush FlippedY() => Make(W, H, (x, y) => Pixels[(H - 1 - y) * W + x]);

    /// <summary>Turned a quarter round, clockwise (Z): its rows its columns, from the right.</summary>
    public Brush Turned() => Make(H, W, (x, y) => Pixels[(H - 1 - x) * W + y]);

    /// <summary>Twice as large (Shift+H), not past <see cref="Most"/>.</summary>
    public Brush Twice() => W * 2 > Most || H * 2 > Most ? this : Make(W * 2, H * 2, (x, y) => Pixels[y / 2 * W + x / 2]);

    /// <summary>Half as large (H): every other pixel.</summary>
    public Brush Half() => W == 1 && H == 1 ? this : Make(Math.Max(1, (W + 1) / 2), Math.Max(1, (H + 1) / 2), (x, y) => Pixels[Math.Min(H - 1, y * 2) * W + Math.Min(W - 1, x * 2)]);

    /// <summary>Its top left corner when its middle is at (x, y).</summary>
    public (int X, int Y) Corner(int x, int y) => (x - W / 2, y - H / 2);

    /// <summary>The brush on a frame, its middle at (x, y): its pixels but the see-through ones, cut to the frame.</summary>
    public void Stamp(uint[] frame, int fw, int fh, int x, int y)
    {
        var (left, top) = Corner(x, y);
        for (var by = 0; by < H; by++)
        {
            var fy = top + by;
            if (fy < 0 || fy >= fh) continue;
            for (var bx = 0; bx < W; bx++)
            {
                var fx = left + bx;
                var p = Pixels[by * W + bx];
                if (fx >= 0 && fx < fw && (Palette is null ? p >> 24 != 0 : p != 0)) frame[fy * fw + fx] = p;
            }
        }
    }

    private Brush Make(int w, int h, Func<int, int, uint> at)
    {
        var pixels = new uint[w * h];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++) pixels[y * w + x] = at(x, y);
        return new Brush(w, h, pixels, Palette);
    }
}

/// <summary>A picture's own palette: the nearest of its colours, and its colours cycled as Deluxe Paint and Paint
/// cycle them.</summary>
public static class Palettes
{
    /// <summary>The rate of a range (Deluxe Paint's: 16384 = 60 steps a second) of so many steps a second, and back.</summary>
    public static int Rate(double stepsASecond) => (int)Math.Round(Math.Clamp(stepsASecond, 0, 60) * 16384 / 60);
    public static double StepsASecond(int rate) => rate * 60.0 / 16384;

    /// <summary>The number of <paramref name="argb"/> in a palette (0 see-through, not chosen): the same colour, or the nearest.</summary>
    public static uint Nearest(uint[] palette, uint argb)
    {
        uint best = palette.Length > 1 ? 1u : 0;
        var bestDistance = long.MaxValue;
        for (var i = 1; i < palette.Length; i++)
        {
            var c = palette[i];
            long dr = (int)(c >> 16 & 255) - (int)(argb >> 16 & 255), dg = (int)(c >> 8 & 255) - (int)(argb >> 8 & 255), db = (int)(c & 255) - (int)(argb & 255);
            var d = 2 * dr * dr + 4 * dg * dg + 3 * db * db;
            if (d < bestDistance) (best, bestDistance) = ((uint)i, d);
            if (d == 0) break;
        }
        return best;
    }

    /// <summary>The palette as shown with its ranges turned as far as <paramref name="phases"/> (steps, each range's):
    /// in a range each colour shows the one so many places before it (after it, the other way), as in Paint; a colour
    /// in two ranges is the first's.</summary>
    public static uint[] Cycled(uint[] palette, IReadOnlyList<Nova68.Core.CycleRange> ranges, IReadOnlyList<double> phases)
    {
        var shown = (uint[])palette.Clone();
        var done = new bool[palette.Length];
        for (var k = 0; k < ranges.Count; k++)
        {
            var r = ranges[k];
            if (r.Low < 1 || r.High <= r.Low || r.High >= palette.Length) continue;
            var length = r.High - r.Low + 1;
            var step = (int)((long)(k < phases.Count ? phases[k] : 0) % length);
            for (var i = r.Low; i <= r.High; i++)
            {
                if (done[i]) continue;
                done[i] = true;
                var place = ((i - r.Low + (r.Reverse ? step : -step)) % length + length) % length;
                shown[i] = palette[r.Low + place];
            }
        }
        return shown;
    }
}

/// <summary>
/// The machine's two fonts, for the text tool: the text font (8 × 8, Latin-1, from the ROM: what PRINT and TEXT
/// write) and NovaOS's (proportional, 10 rows, the ROM's uifont: what NovaOS and Paint write).
/// </summary>
public sealed class PixelFont
{
    public string Name { get; }
    public int Height { get; }
    private readonly Func<char, (int Width, int Advance, Func<int, byte> Row)> _glyph;

    private PixelFont(string name, int height, Func<char, (int, int, Func<int, byte>)> glyph) =>
        (Name, Height, _glyph) = (name, height, glyph);

    /// <summary>The text font, 8 × 8, as the ROM has it (its header's font: 256 characters of 8 rows, Latin-1).</summary>
    public static PixelFont Text { get; } = MakeText();

    /// <summary>NovaOS's font, as the ROM draws it (rom/uifont.bin: the widths, then 10 rows a letter).</summary>
    public static PixelFont NovaOS { get; } = MakeNovaOS();

    /// <summary>The pixels of <paramref name="text"/> with its top left at (x, y).</summary>
    public IEnumerable<(int X, int Y)> Draw(string text, int x, int y)
    {
        foreach (var c in text)
        {
            var (width, advance, row) = _glyph(c);
            for (var r = 0; r < Height; r++)
            {
                var bits = row(r);
                for (var b = 0; b < width; b++)
                    if ((bits << b & 0x80) != 0) yield return (x + b, y + r);
            }
            x += advance;
        }
    }

    /// <summary>How wide <paramref name="text"/> is, in pixels.</summary>
    public int Width(string text) => text.Sum(c => _glyph(c).Advance);

    private static PixelFont MakeText()
    {
        var rom = SystemRom.Load();
        var at = (int)(System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(SystemRom.FontOffset)) - MemoryMap.RomBase);
        var font = rom.AsSpan(at, 256 * 8).ToArray();
        return new PixelFont("8 × 8", 8, c =>
        {
            var code = c < 256 && (c >= 32 && c < 127 || c >= 0xA0) ? c : '?';
            return (8, 8, r => font[code * 8 + r]);
        });
    }

    // The letters past ASCII NovaOS's font has, and those it draws as one it has (rom/gui.s's g_unicode)
    private static readonly Dictionary<char, int> Unicode = new()
    {
        ['ä'] = 95, ['å'] = 96, ['ö'] = 97, ['Ä'] = 98, ['Å'] = 99, ['Ö'] = 100, ['é'] = 101, ['ü'] = 102,
        ['–'] = '-' - 32, ['—'] = '-' - 32, ['−'] = '-' - 32, ['‘'] = '\'' - 32, ['’'] = '\'' - 32, ['“'] = '"' - 32,
        ['”'] = '"' - 32, ['…'] = '.' - 32, ['×'] = 'x' - 32, ['→'] = '>' - 32, ['←'] = '<' - 32, ['·'] = '.' - 32,
        [' '] = 0, ['•'] = '*' - 32, ['°'] = 'o' - 32, ['≤'] = '<' - 32, ['≥'] = '>' - 32, ['è'] = 'e' - 32,
        ['ø'] = 97, ['æ'] = 'a' - 32, ['Ø'] = 100,
    };

    private const int NovaOSRows = 104, NovaOSHeight = 10;

    private static PixelFont MakeNovaOS()
    {
        using var stream = typeof(PixelFont).Assembly.GetManifestResourceStream("Nova68.UiFont")
                           ?? throw new InvalidOperationException("NovaOS's font is missing from the editor.");
        var font = new byte[stream.Length];
        stream.ReadExactly(font);
        var glyphs = (font.Length - NovaOSRows) / NovaOSHeight;
        return new PixelFont("NovaOS", NovaOSHeight, c =>
        {
            var g = c >= 32 && c < 127 ? c - 32 : Unicode.GetValueOrDefault(c, '?' - 32);
            if (g >= glyphs) g = '?' - 32;
            var width = font[g];
            return (width, width + 1, r => font[NovaOSRows + g * NovaOSHeight + r]);
        });
    }
}
