using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// A Calamus vector picture (.cvg), as Folio reads it and as Nova 68's symbols (system/symbols) are written: "CALAMUSCVG",
/// the words 1000 and 3, a long (the bytes after the head of 22), the picture's width and height (only their ratio
/// counts); then records, of which a path (kind 4) is drawn: its box in the picture (0–16384), whether it is filled
/// and how dark (%), whether its line is drawn and how dark, then its commands (0 a move, 1 a line, 2 a curve of three
/// points, 15 its end; points 0–16384 in the box, signed: letters set round a circle have points before their box's
/// corner). Paths are filled non-zero, so a hole is a contour wound the other way.
/// </summary>
public static class CvgFile
{
    private const int Head = 22;
    private const int Sub = 4;                          // samples a pixel, each way

    public static bool IsCvg(ReadOnlySpan<byte> file) => file.Length >= Head && file[..10].SequenceEqual("CALAMUSCVG"u8);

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
        var at = Head;
        while (at + 6 <= file.Length)
        {
            var kind = BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at));
            var len = (int)BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(at + 2));
            if (len < 6 || at + len > file.Length) break;
            if (kind == 4 && len >= 26) Path(file[at..(at + len)], width, height, grey, alpha);
            at += len;
        }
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

    private static void Path(byte[] rec, int width, int height, float[] grey, float[] alpha)
    {
        int U(int o) => BinaryPrimitives.ReadUInt16BigEndian(rec.AsSpan(o));
        int S(int o) => BinaryPrimitives.ReadInt16BigEndian(rec.AsSpan(o));     // (a box may begin, and a point lie, before 0)
        int bx = S(6), by = S(8), bw = S(10), bh = S(12), filled = U(14), fillDark = U(16) & 0xFF, lined = U(18), lineDark = U(20) & 0xFF;
        (double X, double Y) P(int o) => ((bx + S(o) * (double)bw / 16384) / 16384 * width, (by + S(o + 2) * (double)bh / 16384) / 16384 * height);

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
