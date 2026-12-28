using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// A Calamus vector picture (.cvg), as Folio reads it and as Nova 68's symbols (system/symbols) are written: "CALAMUSCVG",
/// the words 1000 and 3, a long (the bytes after the head of 22), the picture's width and height (only their ratio
/// counts); then records, of which a path (kind 4), a line (1), a circle (5) and an arc (7) are drawn, and those in a
/// group (kind 32: its box, then records of its own, their boxes within it). A path: its box in the picture (0–16384), whether it is filled
/// and how dark (%), whether its line is drawn and how dark, then its commands (0 a move, 1 a line, 2 a curve of three
/// points, 3 an arc: its middle, its radii and two angles in degrees, 15 or 5 its end; points 0–16384 in the box, signed: letters set round a circle have points before their box's
/// corner). Paths are filled non-zero, so a hole is a contour wound the other way.
/// </summary>
public static class CvgFile
{
    private const int Head = 22;
    private const int Sub = 4;                          // samples a pixel, each way

    public static bool IsCvg(ReadOnlySpan<byte> file) => file.Length >= Head && file[..10].SequenceEqual("CALAMUSCVG"u8);

    /// <summary>Whether the bytes are a picture of Outline Art's (.ol), Calamus's drawing program.</summary>
    public static bool IsOl(ReadOnlySpan<byte> file) => file.Length >= 16 && file[..10].SequenceEqual("CALAMUSO_L"u8);

    /// <summary>A picture of Outline Art's as a .cvg: after its head ("CALAMUSO_L", the word 1000, a long: the words
    /// after it) come records as a .cvg's, its paths drawn as they are; before those of an effect what they were made
    /// from (kind 34: a text, a path), which is not drawn. It is square.</summary>
    public static byte[] FromOl(ReadOnlySpan<byte> file)
    {
        if (!IsOl(file)) throw new InvalidDataException("not a picture of Outline Art's (.ol)");
        var cvg = new byte[Head + file.Length - 16];
        "CALAMUSCVG"u8.CopyTo(cvg);
        BinaryPrimitives.WriteUInt16BigEndian(cvg.AsSpan(10), 1000);
        BinaryPrimitives.WriteUInt16BigEndian(cvg.AsSpan(12), 3);
        BinaryPrimitives.WriteUInt32BigEndian(cvg.AsSpan(14), (uint)(cvg.Length - 18));
        BinaryPrimitives.WriteUInt16BigEndian(cvg.AsSpan(18), 16384);
        BinaryPrimitives.WriteUInt16BigEndian(cvg.AsSpan(20), 16384);
        file[16..].CopyTo(cvg.AsSpan(Head));
        return cvg;
    }

    /// <summary>The picture's width and height as it gives them (only their ratio counts).</summary>
    public static (int Width, int Height) Size(ReadOnlySpan<byte> file)
    {
        int w = BinaryPrimitives.ReadUInt16BigEndian(file[18..]), h = BinaryPrimitives.ReadUInt16BigEndian(file[20..]);
        return (Math.Max(1, w), Math.Max(1, h));
    }

    /// <summary>The picture drawn <paramref name="width"/> × <paramref name="height"/> pixels: ARGB, greys as it says how
    /// dark, see-through where it is not; its edges smoothed.</summary>
    public static uint[] Render(byte[] file, int width, int height)
    {
        if (!IsCvg(file)) throw new InvalidDataException("not a Calamus picture (.cvg)");
        var grey = new float[width * height];           // how dark, over what is under it
        var alpha = new float[width * height];
        Records(file, Head, file.Length, (0, 0, 16384, 16384), 0, width, height, grey, alpha);
        var px = new uint[width * height];
        for (var i = 0; i < px.Length; i++)
        {
            if (alpha[i] <= 0) continue;
            var v = (uint)Math.Clamp((int)Math.Round(255 * (1 - grey[i])), 0, 255);
            var a = (uint)Math.Clamp((int)Math.Round(255 * alpha[i]), 0, 255);
            px[i] = a << 24 | v << 16 | v << 8 | v;
        }
        return px;
    }

    /// <summary>The records from <paramref name="at"/> to <paramref name="end"/>, their boxes within <paramref name="frame"/>
    /// (the picture's, or a group's: kind 32, which holds more records, their kinds with the top bit set).</summary>
    private static void Records(byte[] file, int at, int end, (double X, double Y, double W, double H) frame, int depth,
        int width, int height, float[] grey, float[] alpha)
    {
        while (at + 6 <= end)
        {
            var kind = BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at)) & 0x7FFF;
            var len = (int)BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(at + 2));
            if (len < 6 || at + len > end) break;
            if (kind == 32 && len >= 14 && depth < 6)
            {
                double S(int o) => BinaryPrimitives.ReadInt16BigEndian(file.AsSpan(at + o));
                Records(file, at + 14, at + len, (frame.X + S(6) * frame.W / 16384, frame.Y + S(8) * frame.H / 16384, S(10) * frame.W / 16384, S(12) * frame.H / 16384),
                    depth + 1, width, height, grey, alpha);
            }
            else if (kind is 4 or 1 or 5 or 7 && len >= 26) Path(file[at..(at + len)], frame, width, height, grey, alpha);
            at += len;
        }
    }

    private static void Path(byte[] rec, (double X, double Y, double W, double H) frame, int width, int height, float[] grey, float[] alpha)
    {
        int U(int o) => BinaryPrimitives.ReadUInt16BigEndian(rec.AsSpan(o));
        int S(int o) => BinaryPrimitives.ReadInt16BigEndian(rec.AsSpan(o));     // (a box may begin, and a point lie, before 0)
        double bx = frame.X + S(6) * frame.W / 16384, by = frame.Y + S(8) * frame.H / 16384, bw = S(10) * frame.W / 16384, bh = S(12) * frame.H / 16384;
        int filled = U(14), fillDark = U(16) & 0xFF, lined = U(20) == 0 ? 0 : U(18), lineDark = U(20) & 0xFF;      // (a line of no colour is no line)
        (double X, double Y) B(double x, double y) => ((bx + x * bw / 16384) / 16384 * width, (by + y * bh / 16384) / 16384 * height);
        (double X, double Y) P(int o) => B(S(o), S(o + 2));

        var contours = new List<List<(double X, double Y)>>();
        List<(double X, double Y)>? c = null;
        var o = 26;
        while (o + 2 <= rec.Length)
        {
            var cmd = U(o); o += 2;
            if (cmd == 0 && o + 4 <= rec.Length) { c = [P(o)]; contours.Add(c); o += 4; }
            else if (cmd == 1 && o + 4 <= rec.Length) { (c ??= NewAt(contours, P(o))).Add(P(o)); o += 4; }
            else if (cmd == 2 && o + 12 <= rec.Length)
            {
                c ??= NewAt(contours, P(o));
                var (x0, y0) = c[^1]; var (x1, y1) = P(o); var (x2, y2) = P(o + 4); var (x3, y3) = P(o + 8);
                const int n = 16;
                for (var k = 1; k <= n; k++)
                {
                    double t = k / (double)n, u = 1 - t;
                    c.Add((u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3,
                           u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3));
                }
                o += 12;
            }
            else if (cmd == 3 && o + 12 <= rec.Length)          // an arc: its middle, its radii, from an angle to an angle
            {                                                   // (degrees, anticlockwise from the right; 0 to 360 a circle)
                int cx = S(o), cy = S(o + 2), rx = S(o + 4), ry = S(o + 6), from = U(o + 8), to = U(o + 10);
                o += 12;
                if (from > 720 || to > 720) continue;
                if (to < from) to += 360;
                for (var a = from; ; a = Math.Min(a + 5, to))
                {
                    var p = B(cx + rx * Math.Cos(a * Math.PI / 180), cy - ry * Math.Sin(a * Math.PI / 180));
                    if (c is null) c = NewAt(contours, p); else c.Add(p);
                    if (a >= to) break;
                }
            }
            else break;
        }
        if (filled != 0 && rec[22] != 1) Fill(contours, width, height, Math.Min(100, fillDark) / 100f, grey, alpha);    // (1: its line alone, a ring)
        if (lined != 0) Stroke(contours, width, height, Math.Min(100, lineDark) / 100f, grey, alpha);
    }

    private static List<(double X, double Y)> NewAt(List<List<(double X, double Y)>> contours, (double X, double Y) p)
    {
        var c = new List<(double X, double Y)> { p };
        contours.Add(c);
        return c;
    }

    /// <summary>The contours filled non-zero, <see cref="Sub"/> × <see cref="Sub"/> samples a pixel.</summary>
    private static void Fill(List<List<(double X, double Y)>> contours, int width, int height, float dark, float[] grey, float[] alpha)
    {
        var cover = new float[width * height];
        var cross = new List<(double X, int Wind)>();
        for (var sy = 0; sy < height * Sub; sy++)
        {
            var y = (sy + 0.5) / Sub;
            cross.Clear();
            foreach (var c in contours)
                for (var i = 0; i < c.Count; i++)
                {
                    var (x0, y0) = c[i]; var (x1, y1) = c[(i + 1) % c.Count];
                    if (y0 == y1 || y < Math.Min(y0, y1) || y >= Math.Max(y0, y1)) continue;
                    cross.Add((x0 + (y - y0) * (x1 - x0) / (y1 - y0), y1 > y0 ? 1 : -1));
                }
            if (cross.Count == 0) continue;
            cross.Sort((a, b) => a.X.CompareTo(b.X));
            var wind = 0;
            var row = sy / Sub * width;
            for (var i = 0; i < cross.Count - 1; i++)
            {
                wind += cross[i].Wind;
                if (wind == 0) continue;
                var from = Math.Max(0, (int)Math.Ceiling(cross[i].X * Sub - 0.5));
                var to = Math.Min(width * Sub - 1, (int)Math.Floor(cross[i + 1].X * Sub - 0.5));
                for (var sx = from; sx <= to; sx++) cover[row + sx / Sub] += 1f / (Sub * Sub);
            }
        }
        for (var i = 0; i < cover.Length; i++) Over(i, Math.Min(1, cover[i]), dark, grey, alpha);
    }

    /// <summary>The contours' lines, a pixel wide.</summary>
    private static void Stroke(List<List<(double X, double Y)>> contours, int width, int height, float dark, float[] grey, float[] alpha)
    {
        var cover = new float[width * height];
        foreach (var c in contours)
            for (var i = 0; i + 1 < c.Count; i++)
            {
                var (x0, y0) = c[i]; var (x1, y1) = c[i + 1];
                var n = Math.Max(1, (int)(Math.Max(Math.Abs(x1 - x0), Math.Abs(y1 - y0)) * 2));
                for (var k = 0; k <= n; k++)
                {
                    int x = (int)(x0 + (x1 - x0) * k / n), y = (int)(y0 + (y1 - y0) * k / n);
                    if (x >= 0 && x < width && y >= 0 && y < height) cover[y * width + x] = 1;
                }
            }
        for (var i = 0; i < cover.Length; i++) Over(i, cover[i], dark, grey, alpha);
    }

    private static void Over(int i, float cov, float dark, float[] grey, float[] alpha)
    {
        if (cov <= 0) return;
        var a = cov + alpha[i] * (1 - cov);
        grey[i] = (dark * cov + grey[i] * alpha[i] * (1 - cov)) / a;
        alpha[i] = a;
    }
}
