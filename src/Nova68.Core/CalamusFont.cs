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
///
/// The same font as outlines for Folio (an .n68o, <see cref="ToOutline"/>): the square is the font's body, 1000 units
/// of the .n68o's em (so a text is as large as Calamus set it at the same size in points), its curves, each by
/// two points, made the .n68o's, each by one.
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

    // A step of a contour as the file has it: 0 where it starts, 1 a line to X Y, 2 a curve to X Y by two points
    private readonly record struct Step(int Kind, double X1, double Y1, double X2, double Y2, double X, double Y);

    // A font's name, its letters by the Atari ST's code (each its contours, each its steps), and its space's width
    private static (string Name, Dictionary<int, List<List<Step>>> Letters, double Space) Parse(byte[] file)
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

        var letters = new Dictionary<int, List<List<Step>>>();
        for (var i = 0; i < Letters; i++)
        {
            var offset = L(table + 8 + i * 4);
            if (offset >= till - from) continue;
            var contours = new List<List<Step>>();
            List<Step>? steps = null;
            for (var at = from + (int)offset; at + 2 <= till;)
            {
                var what = W(at);
                at += 2;
                if (what == 0 && at + 4 <= till)
                {
                    contours.Add(steps = [new Step(0, 0, 0, 0, 0, S(at), S(at + 2))]);
                    at += 4;
                }
                else if (what == 1 && at + 4 <= till && steps is not null)
                {
                    steps.Add(new Step(1, 0, 0, 0, 0, S(at), S(at + 2)));
                    at += 4;
                }
                else if (what == 2 && at + 12 <= till && steps is not null)
                {
                    steps.Add(new Step(2, S(at), S(at + 2), S(at + 4), S(at + 6), S(at + 8), S(at + 10)));
                    at += 12;
                }
                else break;                                     // (15 ends it; anything else too)
            }
            if (contours.Count > 0) letters[32 + i] = contours;
        }
        var widths = from + (int)L(lines + 2);                  // the space's width: its ink's edges, though it has none
        double space = widths >= 0 && widths + 6 <= file.Length && W(widths) == 7 && file[widths + 5] > file[widths + 4]
            ? (file[widths + 5] - file[widths + 4]) * 64 : 2304;
        return (name, letters, space);
    }

    // A letter's contours as an outline: its curves made lines
    private static Outline Flat(List<List<Step>> contours)
    {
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
        foreach (var steps in contours)
        {
            Close();
            foreach (var s in steps)
                if (s.Kind < 2) Point(s.X, s.Y);
                else
                {
                    var (x0, y0) = points[^1];
                    const int parts = 12;
                    for (var k = 1; k <= parts; k++)
                    {
                        double t = (double)k / parts, u = 1 - t;
                        Point(u * u * u * x0 + 3 * u * u * t * s.X1 + 3 * u * t * t * s.X2 + t * t * t * s.X,
                              u * u * u * y0 + 3 * u * u * t * s.Y1 + 3 * u * t * t * s.Y2 + t * t * t * s.Y);
                    }
                }
        }
        Close();
        return o;
    }

    /// <summary>A font's name, its letters' outlines by the Atari ST's code, and its space's width (in its units).</summary>
    public static (string Name, Dictionary<int, Outline> Outlines, double Space) Read(byte[] file)
    {
        var (name, letters, space) = Parse(file);
        var outlines = new Dictionary<int, Outline>();
        foreach (var (code, contours) in letters)
            if (Flat(contours) is { Contours.Count: > 0 } o) outlines[code] = o;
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

    /// <summary>An .n68o's units an em: a Calamus font's square (its body) is made so many.</summary>
    public const int Em = 1000;
    private const double Body = 16384;                          // a letter's square
    public const double Apart = 800;                            // a letter's ink and the next's: about a 20th of the body
    private const double Near = 6;                              // a curve by one point is no farther from the font's own than this (of the body)

    /// <summary>The font as an outline font (an .n68o, Folio's: see tools/assets/system/make_outline_fonts.py), for
    /// the codes 32 to 255 of Latin-1 it has and the dashes, quotes and three dots made of its own: its square is
    /// the em (1000 units), the line its letters stand on (H's foot) the baseline, a letter as wide as its ink and
    /// a 20th of the square. A capital with an accent that the Atari ST's letters lack (Á, È, Ô …) is made of the
    /// capital and the small letter's accent. → the font, and its name.</summary>
    public static (byte[] Font, string Name) ToOutline(byte[] file)
    {
        var (name, raw, space) = Parse(file);
        var letters = new SortedDictionary<int, List<List<Step>>>();
        for (var code = 33; code < 256; code++)
            if (AtariCode(code) is > 0 and var atari && raw.TryGetValue(atari, out var contours) && Flat(contours).Contours.Count > 0)
                letters.TryAdd(code, contours);
        if (letters.Count == 0) throw new InvalidDataException("A Calamus font without letters");
        var flat = letters.ToDictionary(l => l.Key, l => Flat(l.Value));
        Outline? h = flat.GetValueOrDefault('H'), x = flat.GetValueOrDefault('x');
        var line = Math.Clamp(h?.Bottom ?? x?.Bottom ?? flat.Values.Max(o => o.Bottom), 1, Body);

        // A capital with an accent it lacks: the capital, and over it what the small letter has above the small
        // letters' top (its accent), raised as far as a capital is higher and moved over the capital's middle
        if (h is not null && x is not null)
            for (var code = 0xC0; code <= 0xDD; code++)
            {
                const string plain = "AAAAAA\0\0EEEEIIII\0NOOOOO\0\0UUUUY";
                if (letters.ContainsKey(code) || plain[code - 0xC0] is not (> '\0' and var capital)) continue;
                if (!letters.TryGetValue(capital, out var body) || !letters.TryGetValue(code + 32, out var small)) continue;
                var accent = small.Where(c => Flat([c]) is { Contours.Count: > 0 } o && o.Bottom < x.Top + 96).ToList();
                var rest = small.Except(accent).ToList();
                if (accent.Count == 0 || rest.Count == 0) continue;
                Outline over = Flat(accent), under = Flat(rest), cap = flat[capital];
                double dx = (cap.Left + cap.Right) / 2 - (under.Left + under.Right) / 2, dy = h.Top - x.Top;
                if (over.Top + dy < 0) dy = -over.Top;          // (not above the square)
                letters[code] = [.. body, .. accent.Select(c => c.Select(s =>
                    s with { X1 = s.X1 + dx, Y1 = s.Y1 + dy, X2 = s.X2 + dx, Y2 = s.Y2 + dy, X = s.X + dx, Y = s.Y + dy }).ToList())];
                flat[code] = Flat(letters[code]);
            }

        const double k = Em / Body;
        // A letter's commands: 1 x y a contour starts, 2 x y a line, 3 cx cy x y a curve, y upwards from the baseline;
        // moved so that its ink starts half of what is between two letters from its left
        List<short> Commands(List<List<Step>> contours, double left, double shift, out int[] box)
        {
            var cmd = new List<short>();
            int x0 = int.MaxValue, y0 = int.MaxValue, x1 = int.MinValue, y1 = int.MinValue;
            (short X, short Y) P(double px, double py)
            {
                int ax = (int)Math.Round((px - left + shift) * k), ay = (int)Math.Round((line - py) * k);
                (x0, y0, x1, y1) = (Math.Min(x0, ax), Math.Min(y0, ay), Math.Max(x1, ax), Math.Max(y1, ay));
                return ((short)ax, (short)ay);
            }
            foreach (var steps in contours)
            {
                if (steps.Count < 3) continue;
                double fx = steps[0].X, fy = steps[0].Y, cx = fx, cy = fy;
                var (sx, sy) = P(fx, fy);
                cmd.AddRange([1, sx, sy]);
                foreach (var s in steps.Skip(1))
                {
                    if (s.Kind == 1)
                    {
                        var (lx, ly) = P(s.X, s.Y);
                        cmd.AddRange([2, lx, ly]);
                    }
                    else
                    {
                        // a curve by two points as curves by one: in so many parts that none is far from it
                        double ex = s.X - 3 * s.X2 + 3 * s.X1 - cx, ey = s.Y - 3 * s.Y2 + 3 * s.Y1 - cy;
                        var parts = Math.Clamp((int)Math.Ceiling(Math.Cbrt(Math.Sqrt(ex * ex + ey * ey) * Math.Sqrt(3) / 36 / Near)), 1, 8);
                        (double X, double Y) At(double t)
                        {
                            var u = 1 - t;
                            return (u * u * u * cx + 3 * u * u * t * s.X1 + 3 * u * t * t * s.X2 + t * t * t * s.X,
                                    u * u * u * cy + 3 * u * u * t * s.Y1 + 3 * u * t * t * s.Y2 + t * t * t * s.Y);
                        }
                        (double X, double Y) Way(double t)      // (a third of how fast it goes there)
                        {
                            var u = 1 - t;
                            return (u * u * (s.X1 - cx) + 2 * u * t * (s.X2 - s.X1) + t * t * (s.X - s.X2),
                                    u * u * (s.Y1 - cy) + 2 * u * t * (s.Y2 - s.Y1) + t * t * (s.Y - s.Y2));
                        }
                        for (var i = 0; i < parts; i++)
                        {
                            double t0 = (double)i / parts, t1 = (double)(i + 1) / parts, dt = t1 - t0;
                            var (ax, ay) = At(t0);
                            var (bx, by) = At(t1);
                            var (wa, wb) = (Way(t0), Way(t1));
                            // the part's own two points, and the one point between them that takes their place
                            double c1x = ax + wa.X * dt, c1y = ay + wa.Y * dt, c2x = bx - wb.X * dt, c2y = by - wb.Y * dt;
                            var (qx, qy) = P((3 * (c1x + c2x) - (ax + bx)) / 4, (3 * (c1y + c2y) - (ay + by)) / 4);
                            var (px, py) = P(bx, by);
                            cmd.AddRange([3, qx, qy, px, py]);
                        }
                    }
                    (cx, cy) = (s.X, s.Y);
                }
                if (cx != fx || cy != fy) cmd.AddRange([2, sx, sy]);     // (closed)
            }
            box = x0 > x1 ? [0, 0, 0, 0] : [x0, y0, x1, y1];
            return cmd;
        }

        // Each letter: its code point, how far the next is, its commands
        var made = new SortedDictionary<int, (int Advance, List<short> Commands, int[] Box)>();
        var gap = (int)Math.Round((space + Apart) * k);
        made[32] = (gap, [], [0, 0, 0, 0]);
        made[160] = made[32];
        foreach (var (code, contours) in letters)
        {
            var o = flat[code];
            var cmd = Commands(contours, o.Left, Apart / 2, out var box);
            made[code] = ((int)Math.Round((o.Right - o.Left + Apart) * k), cmd, box);
        }
        // … and those made of others: the quotes and dashes of the typewriter's, three dots of the full stop
        void Of(int code, params int[] parts)
        {
            if (made.ContainsKey(code) || parts.Any(p => !letters.ContainsKey(p))) return;
            var cmd = new List<short>();
            int[] box = [int.MaxValue, int.MaxValue, int.MinValue, int.MinValue];
            double at = Apart / 2;
            foreach (var p in parts)
            {
                var o = flat[p];
                cmd.AddRange(Commands(letters[p], o.Left, at, out var b));
                box = [Math.Min(box[0], b[0]), Math.Min(box[1], b[1]), Math.Max(box[2], b[2]), Math.Max(box[3], b[3])];
                at += o.Right - o.Left + (p == '-' ? 0 : Apart * 3 / 4);       // (a dash's two halves meet)
            }
            made[code] = ((int)Math.Round((at + (parts[^1] == '-' ? Apart / 2 : -Apart / 4)) * k), cmd, box);
        }
        Of(0x2013, '-'); Of(0x2014, '-', '-');
        Of(0x2018, '`'); Of(0x2018, '\''); Of(0x2019, '\''); Of(0x201A, ',');
        Of(0x201C, '"'); Of(0x201D, '"'); Of(0x201E, ',', ',');
        Of(0x2022, 0xB7); Of(0x2026, '.', '.', '.');

        var ascent = (int)Math.Round(line * k);
        var bytes = new List<byte>();
        void Word(int v) { bytes.Add((byte)(v >> 8)); bytes.Add((byte)v); }
        bytes.AddRange("N68O"u8.ToArray());
        Word(1); Word(Em); Word(ascent); Word(Em - ascent); Word(0); Word(made.Count);
        var at0 = 16 + 8 * made.Count;
        var outlines = new List<byte>();
        foreach (var (code, (advance, cmd, box)) in made)
        {
            var where = at0 + outlines.Count;
            Word(code); Word(advance);
            Word(where >> 16); Word(where);
            void Out(int v) { outlines.Add((byte)(v >> 8)); outlines.Add((byte)v); }
            foreach (var b in box) Out(b);
            foreach (var c in cmd) Out(c);
            Out(0);
        }
        bytes.AddRange(outlines);
        return ([.. bytes], name);
    }

    /// <summary>The bold font that goes with a Calamus font, by the names Calamus's fonts have: four letters, then
    /// how heavy (25, 50, 100) to the name's eighth letter, or with an I after it for italic to there (TIME__50,
    /// TIME_50I, TIME_100, TIME100I). → the 100 of the same letters and slant's name, or null: it is the 100, or
    /// not so named.</summary>
    public static string? BoldName(string name)
    {
        if (name.Length != 8) return null;
        var rest = name[4..].TrimStart('_');
        var italic = rest.EndsWith('I') || rest.EndsWith('i');
        if (italic) rest = rest[..^1];
        if (rest.Length == 0 || !rest.All(char.IsAsciiDigit) || !int.TryParse(rest, out var weight) || weight >= 100) return null;
        var end = italic ? "100" + name[^1] : "100";
        return name[..4] + new string('_', 4 - end.Length) + end;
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
