using System.Buffers.Binary;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// A Calamus font (.cfn, Calamus 1.09 for the Atari ST: its letters are outlines) made a bitmap font (an .n68f) for
/// NovaOS's Fonts (HOST_FONTREAD): each outline filled at the height asked for, its letters by Latin-1's codes.
///
/// The file, big-endian:
///   0     "CALAMUSCFN", a version (1000, 1001), words; at $20 its name, ended by a 0
///   $8E   2, a width and a height, and its name as a picture of them (160 × 16: 320 bytes)
///   …     3, and its lines' heights (218 bytes)
///   …     4, how many letters (224: the Atari ST's codes from 32), and 16 bytes each: how far its ink is from the
///         left at eight heights, then from the right (Calamus sets its letters as near as these let it)
///   …     5, a long, how many, and a long each: where its outline begins in the outlines (-2: it has none)
///   …     6, the outlines' length, and the outlines: words. 0 x y begins a contour, 1 x y is a line to there,
///         2 x1 y1 x2 y2 x y a Bézier curve by two points, 15 ends the letter. A letter is drawn in a square of
///         16384 units, y downwards; its parts may lie over each other (a W is two Vs), and a hole in it goes
///         round the other way: its ink is where the contours do not go round as often one way as the other
///   …     7, how many, and two bytes each: its ink's left and right edge (in 64 units)
/// A letter has no room of its own beside its ink, so a bitmap letter is as wide as its ink, with the font's pixels
/// between two.
/// </summary>
public static class CalamusFont
{
    public const int MinHeight = 6, MaxHeight = BitmapFont.MaxHeight, Letters = 224;
    private const int Sub = 8;                                  // scanlines a pixel row, for how much of a pixel is ink
    private const double Ink = 0.5;                             // a pixel is ink when so much of it is

    public static bool IsCfn(ReadOnlySpan<byte> file) => file.Length > 0x2B4 && file[..10].SequenceEqual("CALAMUSCFN"u8);

    /// <summary>A letter's outline: its contours, each closed, its curves made lines.</summary>
    public sealed class Outline
    {
        public List<(double X, double Y)[]> Contours { get; } = [];
        public double Left = double.MaxValue, Right = double.MinValue, Top = double.MaxValue, Bottom = double.MinValue;
    }

    /// <summary>A font's name, its letters' outlines by the Atari ST's code, and its space's width (in its units).</summary>
    public static (string Name, Dictionary<int, Outline> Outlines, double Space) Read(byte[] file)
    {
        if (!IsCfn(file)) throw new InvalidDataException("Not a Calamus font");
        int W(int at) => BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at));
        int S(int at) => BinaryPrimitives.ReadInt16BigEndian(file.AsSpan(at));
        uint L(int at) => BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(at));
        var end = Array.IndexOf(file, (byte)0, 0x20, 0x1C);
        var name = Encoding.Latin1.GetString(file, 0x20, (end < 0 ? 0x3C : end) - 0x20).Trim();
        if (name.IndexOf('\x01') is > 0 and var cut) name = name[..cut];

        // The letters' table: after the name's picture and the lines' heights (4, how many), the one the
        // outlines' table (5) and the outlines (6) follow
        ReadOnlySpan<byte> mark = [0, 4, 0, Letters];
        int table = 0, lines = 0;
        for (var at = 0x94; ; at++)
        {
            var found = file.AsSpan(at).IndexOf(mark);
            if (found < 0) throw new InvalidDataException("A Calamus font without its letters' table");
            at += found;
            table = at + 4 + Letters * 16;
            lines = table + 8 + Letters * 4;
            if (lines + 6 <= file.Length && W(table) == 5 && W(table + 6) == Letters && W(lines) == 6) break;
        }
        var from = lines + 6;
        var till = (int)Math.Min(file.Length, from + L(lines + 2));

        var outlines = new Dictionary<int, Outline>();
        for (var i = 0; i < Letters; i++)
        {
            var offset = L(table + 8 + i * 4);
            if (offset >= till - from) continue;
            var o = new Outline();
            var points = new List<(double X, double Y)>();
            void Close()
            {
                if (points.Count >= 3) o.Contours.Add([.. points]);
                points.Clear();
            }
            void Point(double x, double y)
            {
                points.Add((x, y));
                o.Left = Math.Min(o.Left, x); o.Right = Math.Max(o.Right, x);
                o.Top = Math.Min(o.Top, y); o.Bottom = Math.Max(o.Bottom, y);
            }
            for (var at = from + (int)offset; at + 2 <= till;)
            {
                var what = W(at);
                at += 2;
                if (what == 0 && at + 4 <= till)
                {
                    Close();
                    Point(S(at), S(at + 2));
                    at += 4;
                }
                else if (what == 1 && at + 4 <= till && points.Count > 0)
                {
                    Point(S(at), S(at + 2));
                    at += 4;
                }
                else if (what == 2 && at + 12 <= till && points.Count > 0)
                {
                    var (x0, y0) = points[^1];
                    double x1 = S(at), y1 = S(at + 2), x2 = S(at + 4), y2 = S(at + 6), x3 = S(at + 8), y3 = S(at + 10);
                    const int steps = 12;
                    for (var k = 1; k <= steps; k++)
                    {
                        double t = (double)k / steps, u = 1 - t;
                        Point(u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3,
                              u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3);
                    }
                    at += 12;
                }
                else break;                                     // (15 ends it; anything else too)
            }
            Close();
            if (o.Contours.Count > 0) outlines[32 + i] = o;
        }
        var widths = from + (int)L(lines + 2);                  // the space's width: its ink's edges, though it has none
        double space = widths >= 0 && widths + 6 <= file.Length && W(widths) == 7 && file[widths + 5] > file[widths + 4]
            ? (file[widths + 5] - file[widths + 4]) * 64 : 2304;
        return (name, outlines, space);
    }

    /// <summary>The Atari ST's code for a Latin-1 one (0: it has none).</summary>
    private static int AtariCode(int latin)
    {
        if (latin < 127) return latin;
        var i = Array.IndexOf(CalamusDocument.Atari, (ushort)latin);
        return i < 0 ? 0 : 128 + i;
    }

    /// <summary>The font as a bitmap one, <paramref name="height"/> rows high (6 to 32), for the codes 32 to 255 of
    /// Latin-1: the letters it has there fill the rows from their highest's top to their lowest's foot, the line they
    /// stand on and the tops of its small and its capital letters each on a row's edge. A letter is as wide as its
    /// ink; one wider than 16 pixels is narrowed to them. → the font, its name, and how many were narrowed.</summary>
    public static (BitmapFont Font, string Name, int Narrowed) ToBitmap(byte[] file, int height)
    {
        height = Math.Clamp(height, MinHeight, MaxHeight);
        var (name, outlines, space) = Read(file);
        var letters = new Dictionary<int, Outline>();
        for (var code = 33; code < 256; code++)
            if (AtariCode(code) is > 0 and var atari && outlines.TryGetValue(atari, out var o)) letters.TryAdd(code, o);
        if (letters.Count == 0) throw new InvalidDataException("A Calamus font without letters");

        // Up and down: the line the letters stand on (H's foot) is a row's edge, the rows above it shared out from
        // the highest letter's top, those under it to the lowest's foot (so each side fills its rows, though a
        // pixel is not quite as high on one as on the other); the capitals' top (H's) and the small letters'
        // (x's) are rows' edges too, and between two such edges a letter is drawn evenly
        double top = letters.Values.Min(o => o.Top), bottom = letters.Values.Max(o => o.Bottom);
        var line = letters.TryGetValue('H', out var h) ? h.Bottom : letters.TryGetValue('x', out var x) ? x.Bottom : bottom;
        line = Math.Clamp(line, top + 1, bottom);
        var under = bottom > line;
        var lineRow = Math.Clamp((int)Math.Round((line - top) / (bottom - top) * height), 1, under ? height - 1 : height);
        double above = lineRow / (line - top), below = under ? (height - lineRow) / (bottom - line) : above;
        var scale = height / (bottom - top);                    // (across: as the rows are on the whole)
        var knots = new List<(double Y, double Row)> { (line, lineRow) };
        void Knot(Outline? o)
        {
            if (o is null || o.Top >= knots[0].Y - 1 || o.Top <= top) return;
            var row = Math.Min(knots[0].Row - 1, lineRow - Math.Round((line - o.Top) * above));
            if (row >= 1) knots.Insert(0, (o.Top, row));
        }
        Knot(letters.GetValueOrDefault('x'));
        Knot(letters.GetValueOrDefault('H'));
        double Row(double y)
        {
            if (y >= line) return lineRow + (y - line) * below;
            for (var k = knots.Count - 1; k > 0; k--)
                if (y >= knots[k - 1].Y)
                    return knots[k - 1].Row + (y - knots[k - 1].Y) / (knots[k].Y - knots[k - 1].Y) * (knots[k].Row - knots[k - 1].Row);
            return knots[0].Row * (y - top) / (knots[0].Y - top);
        }

        var font = new BitmapFont(height, 32, Letters, 0, height > 20 ? 2 : 1);
        font.Letters[0].Width = Math.Clamp((int)Math.Round(space * scale), 2, BitmapFont.MaxWidth);
        var narrowed = 0;
        foreach (var (code, o) in letters)
        {
            var across = scale;
            if ((o.Right - o.Left) * across > BitmapFont.MaxWidth + 0.01)
            {
                across = BitmapFont.MaxWidth / (o.Right - o.Left);
                narrowed++;
            }
            var width = Math.Clamp((int)Math.Ceiling((o.Right - o.Left) * across - 0.01), 1, BitmapFont.MaxWidth);
            var ink = Fill([.. o.Contours.Select(c => c.Select(p => ((p.X - o.Left) * across, Row(p.Y))).ToArray())], width, height);
            var letter = font.Letters[code - 32];
            var last = -1;
            for (var row = 0; row < height; row++)
                for (var col = 0; col < width; col++)
                    if (ink[row, col])
                    {
                        letter[col, row] = true;
                        last = Math.Max(last, col);
                    }
            letter.Width = Math.Max(1, last + 1);
        }
        return (font, name, narrowed);
    }

    // The pixels that are ink: those the contours cover half of or more; where a stroke is too thin to cover any
    // pixel so far across a row's or a column's middle, the pixel at its own middle (so no stroke is lost); and
    // where a part has no pixel at all (an ä's dot, smaller than a pixel and between their middles), the pixel at
    // its middle. A letter's parts lie over each other (a W's two Vs), so ink is where the contours do not go
    // round as often one way as the other
    private static bool[,] Fill(List<(double X, double Y)[]> contours, int width, int height)
    {
        var edges = new List<(double X0, double Y0, double X1, double Y1)>();
        foreach (var c in contours)
            for (var i = 0; i < c.Length; i++)
                edges.Add((c[i].X, c[i].Y, c[(i + 1) % c.Length].X, c[(i + 1) % c.Length].Y));
        var cover = new double[height, width];
        var met = new List<(double At, int Way)>();
        var spans = new List<(double From, double To)>();
        // where a line across at y (or down at x) is in ink: from where to where
        List<(double From, double To)> Spans()
        {
            met.Sort();
            spans.Clear();
            var round = 0;
            for (var i = 0; i < met.Count; i++)
            {
                var was = round;
                round += met[i].Way;
                if (was == 0 && round != 0) spans.Add((met[i].At, met[i].At));
                else if (was != 0 && round == 0) spans[^1] = (spans[^1].From, met[i].At);
            }
            if (round != 0 && spans.Count > 0) spans.RemoveAt(spans.Count - 1);
            return spans;
        }
        List<(double From, double To)> Across(double y)
        {
            met.Clear();
            foreach (var (x0, y0, x1, y1) in edges)
                if (y0 <= y != y1 <= y) met.Add((x0 + (y - y0) / (y1 - y0) * (x1 - x0), y1 > y0 ? 1 : -1));
            return Spans();
        }
        List<(double From, double To)> Down(double x)
        {
            met.Clear();
            foreach (var (x0, y0, x1, y1) in edges)
                if (x0 <= x != x1 <= x) met.Add((y0 + (x - x0) / (x1 - x0) * (y1 - y0), x1 > x0 ? 1 : -1));
            return Spans();
        }
        for (var row = 0; row < height; row++)
            for (var s = 0; s < Sub; s++)
                foreach (var (from, to) in Across(row + (s + 0.5) / Sub))
                    for (var col = Math.Max(0, (int)Math.Floor(from)); col < width && col < to; col++)
                        cover[row, col] += Math.Max(0, Math.Min(to, col + 1) - Math.Max(from, col)) / Sub;
        var ink = new bool[height, width];
        for (var row = 0; row < height; row++)
            for (var col = 0; col < width; col++)
                ink[row, col] = cover[row, col] >= Ink;
        for (var row = 0; row < height; row++)
            foreach (var (from, to) in Across(row + 0.5))
            {
                if (to <= 0 || from >= width) continue;
                int a = Math.Clamp((int)Math.Floor(from), 0, width - 1), b = Math.Clamp((int)Math.Ceiling(to) - 1, a, width - 1);
                var any = false;
                for (var col = a; col <= b; col++) any |= ink[row, col];
                if (!any) ink[row, Math.Clamp((int)Math.Floor((from + to) / 2), 0, width - 1)] = true;
            }
        for (var col = 0; col < width; col++)
            foreach (var (from, to) in Down(col + 0.5))
            {
                if (to <= 0 || from >= height) continue;
                int a = Math.Clamp((int)Math.Floor(from), 0, height - 1), b = Math.Clamp((int)Math.Ceiling(to) - 1, a, height - 1);
                var any = false;
                for (var row = a; row <= b; row++) any |= ink[row, col];
                if (!any) ink[Math.Clamp((int)Math.Floor((from + to) / 2), 0, height - 1), col] = true;
            }
        foreach (var c in contours)
        {
            double left = c.Min(p => p.X), right = c.Max(p => p.X), up = c.Min(p => p.Y), down = c.Max(p => p.Y);
            if (right <= 0 || left >= width || down <= 0 || up >= height) continue;
            int a = Math.Clamp((int)Math.Floor(left), 0, width - 1), b = Math.Clamp((int)Math.Ceiling(right) - 1, a, width - 1);
            int first = Math.Clamp((int)Math.Floor(up), 0, height - 1), last = Math.Clamp((int)Math.Ceiling(down) - 1, first, height - 1);
            var any = false;
            for (var row = first; row <= last && !any; row++)
                for (var col = a; col <= b && !any; col++) any = ink[row, col];
            if (any) continue;
            var middle = (up + down) / 2;                       // (a hole has no ink across its middle: left as it is)
            foreach (var (from, to) in Across(middle))
                if (Math.Min(to, right) - Math.Max(from, left) > 1e-9)
                {
                    var at = (Math.Max(from, left) + Math.Min(to, right)) / 2;
                    ink[Math.Clamp((int)Math.Floor(middle), 0, height - 1), Math.Clamp((int)Math.Floor(at), 0, width - 1)] = true;
                    break;
                }
        }
        return ink;
    }
}
