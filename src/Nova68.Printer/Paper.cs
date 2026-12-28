namespace Nova68.Printer;

/// <summary>The paper printed on: green-bar fan-fold, white fan-fold, or a laser printer's sheets (8.5 × 11 inches).</summary>
public enum PaperKind { GreenBar, White, Laser }

/// <summary>
/// A print job's paper drawn: fan-fold, green and white bars half an inch high between the tractor
/// strips, their holes, the perforations along the strips and between the pages, and the dots struck,
/// round, as the ribbon leaves them.
/// </summary>
public static class Paper
{
    private const float HoleRadius = 0.078f, HolePitch = 0.5f, BarHeight = 0.5f;
    private const float DotRadius = 0.0066f, FineRadius = 0.0046f;      // (a 24-pin head's pins are thinner)

    /// <summary>A laser printer's sheet: where it lies under the head (its left edge) and how wide.</summary>
    public const float LaserLeft = 0.5f, LaserWidth = 8.5f;

    /// <summary>The paper's colours: its white, its green bars, the ink, the perforations.</summary>
    public sealed record Colours((byte R, byte G, byte B) White, (byte R, byte G, byte B) Green,
        (byte R, byte G, byte B) Ink, (byte R, byte G, byte B) Perforation);

    /// <summary>As they are (a PDF's) …</summary>
    public static readonly Colours Print = new((252, 252, 246), (214, 236, 214), (40, 40, 52), (196, 196, 190));

    /// <summary>… and as NovaOS's colour cube has them, so that only the ink's edges are dithered.</summary>
    public static readonly Colours Screen = new((255, 255, 255), (204, 255, 191), (51, 51, 64), (204, 204, 191));

    public static readonly (byte R, byte G, byte B) Behind = (60, 60, 66);

    /// <summary>
    /// RGB, 3 bytes a pixel: the paper from (x0, y0) inches (y from the first page's top), w × h pixels at
    /// dpi, the dots struck up to the time <paramref name="until"/>; what is beside it (and in its holes)
    /// <paramref name="behind"/>.
    /// </summary>
    public static byte[] Render(PrintJob job, float x0, float y0, int w, int h, float dpi, float until = float.MaxValue,
        (byte R, byte G, byte B)? behind = null, Colours? colours = null, PaperKind kind = PaperKind.GreenBar)
    {
        var laser = kind == PaperKind.Laser;
        var back = behind ?? Behind;
        var (White, Green, Ink, Perforation) = colours ?? Print;
        var rgb = new byte[w * h * 3];
        for (var py = 0; py < h; py++)
        {
            var y = y0 + (py + 0.5f) / dpi;
            var inPage = y - MathF.Floor(y / PrintJob.PageHeight) * PrintJob.PageHeight;
            var fold = MathF.Abs(inPage) < 0.6f / dpi || MathF.Abs(inPage - PrintJob.PageHeight) < 0.6f / dpi;
            var bar = kind == PaperKind.GreenBar && inPage >= PrintJob.TopMargin && (int)((inPage - PrintJob.TopMargin) / BarHeight) % 2 == 0;
            var between = laser && (inPage < 0.05f || inPage > PrintJob.PageHeight - 0.05f);     // (sheets: a gap between them)
            var holeY = MathF.Floor(inPage / HolePitch) * HolePitch + HolePitch / 2;
            for (var px = 0; px < w; px++)
            {
                var x = x0 + (px + 0.5f) / dpi;
                var c = White;
                if (x < 0 || x > PrintJob.PaperWidth || y < 0) c = back;
                else if (laser)
                {
                    if (x < LaserLeft || x > LaserLeft + LaserWidth || between) c = back;
                }
                else
                {
                    var strip = x < 0.5f || x > PrintJob.PaperWidth - 0.5f;
                    if (!strip && bar) c = Green;
                    if (strip)
                    {
                        var hx = x < 0.5f ? 0.25f : PrintJob.PaperWidth - 0.25f;
                        var dx = x - hx;
                        var dy = inPage - holeY;
                        if (dx * dx + dy * dy < HoleRadius * HoleRadius) c = back;
                    }
                    var dashed = (int)(y * 16) % 2 == 0;
                    if (dashed && (MathF.Abs(x - 0.5f) < 0.5f / dpi || MathF.Abs(x - (PrintJob.PaperWidth - 0.5f)) < 0.5f / dpi)) c = Perforation;
                    if (fold && (int)(x * 16) % 2 == 0) c = Perforation;
                }
                var o = (py * w + px) * 3;
                rgb[o] = c.R; rgb[o + 1] = c.G; rgb[o + 2] = c.B;
            }
        }
        // the dots: those in sight (they come down the paper as they are struck), up to the time
        var dots = job.Dots;
        var first = FirstAtOrBelow(dots, y0 - 0.3f);
        // (a 9-pin head's dots stand apart, as its pins do, where there are pixels to show it: a PDF's;
        // on the screen, a pixel a dot at most, a little wider so that they can be read)
        var r = DotRadius * dpi + (dpi < 100 ? 0.28f : 0.2f);
        var fine = FineRadius * dpi + 0.3f;
        for (var i = first; i < dots.Count; i++)
        {
            var d = dots[i];
            if (d.Time > until) break;
            if (d.Y > y0 + h / dpi + 0.3f) break;
            var cx = (d.X - x0) * dpi;
            var cy = (d.Y - y0) * dpi;
            // (a cloth ribbon: no two dots as dark, and paler for a stretch where it is worn)
            var ink = 0.74f + 0.11f * (((uint)i * 2654435761u >> 16 & 255) / 255f) + 0.05f * MathF.Sin(d.X * 2.3f + d.Y * 0.9f);
            if (d.Colour == 0) Disc(rgb, w, h, cx, cy, d.Fine ? fine : r, Ink, ink);
            else Disc(rgb, w, h, cx, cy, d.Fine ? fine : r, Inks[d.Colour], ink, true);
        }
        // … and a laser printer's toner: how much of each pixel its marks cover, then black over that
        var marks = job.Marks;
        if (marks.Count > 0)
        {
            int lo = 0, hi = marks.Count;
            while (lo < hi)
            {
                var mid = (lo + hi) / 2;
                if (marks[mid].Y < y0 - 0.05f) lo = mid + 1; else hi = mid;
            }
            // (a colour laser printer's: a cover for each of its toners, black, magenta, cyan and yellow, made when
            // the first mark in it is met)
            var covers = new byte[4][];
            for (var i = lo; i < marks.Count; i++)
            {
                var m = marks[i];
                if (m.Y > y0 + h / dpi) break;
                if (m.Time > until) continue;
                float l = (m.X - x0) * dpi, t = (m.Y - y0) * dpi, rr = l + m.W * dpi, b = t + m.H * dpi;
                var toners = TonersOf[m.Colour % 7];
                for (var py = Math.Max(0, (int)MathF.Floor(t)); py < Math.Min(h, (int)MathF.Ceiling(b)); py++)
                {
                    var cy = MathF.Min(b, py + 1) - MathF.Max(t, py);
                    for (var px = Math.Max(0, (int)MathF.Floor(l)); px < Math.Min(w, (int)MathF.Ceiling(rr)); px++)
                    {
                        var c = cy * (MathF.Min(rr, px + 1) - MathF.Max(l, px));
                        if (c <= 0.002f) continue;
                        for (var toner = 0; toner < 4; toner++)
                        {
                            if ((toners & 1 << toner) == 0) continue;
                            var cover = covers[toner] ??= new byte[w * h];
                            cover[py * w + px] = (byte)Math.Min(255, cover[py * w + px] + (int)MathF.Round(c * 255));
                        }
                    }
                }
            }
            // The colours first, each taking its part of the light from what is under it (cyan over yellow: green),
            // then black over them all
            for (var toner = 3; toner >= 0; toner--)
            {
                if (covers[toner] is not { } cover) continue;
                var (tr, tg, tb) = Toners[toner];
                for (var i = 0; i < cover.Length; i++)
                {
                    if (cover[i] == 0) continue;
                    var a = cover[i] / 255f;
                    var o = i * 3;
                    if (toner == 0)
                    {
                        rgb[o] = (byte)(rgb[o] + (tr - rgb[o]) * a);
                        rgb[o + 1] = (byte)(rgb[o + 1] + (tg - rgb[o + 1]) * a);
                        rgb[o + 2] = (byte)(rgb[o + 2] + (tb - rgb[o + 2]) * a);
                    }
                    else
                    {
                        rgb[o] = (byte)(rgb[o] * (1 - a + a * tr / 255f));
                        rgb[o + 1] = (byte)(rgb[o + 1] * (1 - a + a * tg / 255f));
                        rgb[o + 2] = (byte)(rgb[o + 2] * (1 - a + a * tb / 255f));
                    }
                }
            }
        }
        return rgb;
    }

    /// <summary>A laser printer's toners: black (blacker than a ribbon's ink), and a colour laser printer's magenta,
    /// cyan and yellow: each takes its third of the light and lets most of the rest through, so that two of them
    /// over each other are a clear red, green or blue, and a colour printed is the colour it was on the screen.</summary>
    private static readonly (byte R, byte G, byte B)[] Toners = [(22, 22, 26), (240, 24, 200), (0, 188, 240), (255, 240, 0)];

    /// <summary>The toners each ink (ESC r's numbers) is printed in: bit 0 black, 1 magenta, 2 cyan, 3 yellow (violet
    /// magenta and cyan, orange yellow and magenta, green yellow and cyan).</summary>
    private static readonly byte[] TonersOf = [1, 2, 4, 2 | 4, 8, 8 | 2, 8 | 4];

    // The first dot at or below y (the dots come down the paper as they are struck)
    private static int FirstAtOrBelow(List<Dot> dots, float y)
    {
        int lo = 0, hi = dots.Count;
        while (lo < hi)
        {
            var mid = (lo + hi) / 2;
            if (dots[mid].Y < y) lo = mid + 1; else hi = mid;
        }
        return lo;
    }

    /// <summary>A colour ribbon's inks (ESC r's numbers; black is the paper's own ink).</summary>
    private static readonly (byte R, byte G, byte B)[] Inks =
        [(40, 40, 52), (226, 40, 140), (20, 160, 226), (110, 60, 170), (250, 220, 30), (245, 130, 30), (40, 160, 70)];

    // A dot of ink: its edge soft, darker where dots overlap (a colour's laid over what is under it,
    // as inks are: yellow over cyan green)
    private static void Disc(byte[] rgb, int w, int h, float cx, float cy, float r, (byte R, byte G, byte B) Ink, float ink, bool over = false)
    {
        int x0 = (int)MathF.Floor(cx - r - 1), x1 = (int)MathF.Ceiling(cx + r + 1);
        int y0 = (int)MathF.Floor(cy - r - 1), y1 = (int)MathF.Ceiling(cy + r + 1);
        for (var y = Math.Max(0, y0); y <= Math.Min(h - 1, y1); y++)
            for (var x = Math.Max(0, x0); x <= Math.Min(w - 1, x1); x++)
            {
                var dx = x + 0.5f - cx;
                var dy = y + 0.5f - cy;
                var a = Math.Clamp(r - MathF.Sqrt(dx * dx + dy * dy) + 0.5f, 0, 1) * ink;
                if (a <= 0) continue;
                var o = (y * w + x) * 3;
                if (over)
                {
                    rgb[o] = (byte)(rgb[o] * (1 - a + a * Ink.R / 255f));
                    rgb[o + 1] = (byte)(rgb[o + 1] * (1 - a + a * Ink.G / 255f));
                    rgb[o + 2] = (byte)(rgb[o + 2] * (1 - a + a * Ink.B / 255f));
                    continue;
                }
                rgb[o] = (byte)(rgb[o] + (Ink.R - rgb[o]) * a);
                rgb[o + 1] = (byte)(rgb[o + 1] + (Ink.G - rgb[o + 1]) * a);
                rgb[o + 2] = (byte)(rgb[o + 2] + (Ink.B - rgb[o + 2]) * a);
            }
    }
}
