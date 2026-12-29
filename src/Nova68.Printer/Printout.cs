using Nova68.Core;

namespace Nova68.Printer;

/// <summary>
/// A print job watched as it prints: the paper coming up out of the printer as far as it is printed at
/// a moment, its head on the line it prints, and the printer's sound, all from the job's timeline.
/// </summary>
public sealed class Printout(PrintJob job) : IPrintout
{
    /// <summary>The paper it is printed on (PRNPAPER); a laser printer's is sheets, whatever is chosen.</summary>
    public PaperKind Paper { get => Job.Laser ? PaperKind.Laser : _paper; set => _paper = value; }
    private PaperKind _paper;

    public bool OtherHead => Job.OtherHead;
    public bool Toners => Job.Toners;
    int IPrintout.Paper { get => (int)Paper; set => Paper = (PaperKind)value; }

    public PrintJob Job { get; } = job;
    public double Duration => Job.Duration;
    public int Pages => Job.Pages;

    public int PageAt(double seconds) => (int)(PaperY(seconds) / PrintJob.PageHeight) + 1;

    public ISoundSource Sound() => new PrinterSound(Job);

    /// <summary>The line the head strikes at a moment (its top pin's row, inches down the paper).</summary>
    public float PaperY(double t)
    {
        var y = Job.Laser ? 0 : PrintJob.TopMargin;                 // (a laser printer's sheet: all of it still inside)
        foreach (var f in Job.Feeds)
        {
            if (t < f.T0) break;
            if (t < f.T1) return f.Y0 + (float)((t - f.T0) / (f.T1 - f.T0)) * (f.Y1 - f.Y0);
            y = f.Y1;
        }
        return y;
    }

    /// <summary>Where the head is across the paper at a moment.</summary>
    public float HeadX(double t)
    {
        var passes = Job.Passes;
        if (passes.Count == 0) return PrintJob.LeftMargin;
        float x = PrintJob.LeftMargin, at = 0;
        foreach (var p in passes)
        {
            if (t < p.T0)                               // on its way to where the pass starts
                return at >= p.T0 ? p.X0 : x + (float)((t - at) / (p.T0 - at)) * (p.X0 - x);
            if (t < p.T1) return p.X0 + (float)((t - p.T0) / (p.T1 - p.T0)) * (p.X1 - p.X0);
            x = p.X1;
            at = p.T1;
        }
        return x;
    }

    // The printer's own colours
    private static readonly (byte R, byte G, byte B) Case = (204, 204, 191), CaseDark = (153, 153, 128), Slot = (51, 51, 64),
        Ribbon = (51, 51, 64), Black = (0, 0, 0), Steel = (102, 102, 128), Pale = (153, 153, 191), Bright = (204, 204, 255),
        White = (255, 255, 255);

    /// <summary>How far the paper is pulled back to look at what was printed before (inches; 0 none).</summary>
    public double Scroll { get; set; }

    /// <summary>A preview: the paper alone, all the view's height, to its last sheet's end; no printer.</summary>
    public bool PaperOnly { get; set; }

    // Where the paper is in a view W × H at a moment: the paper's place at the pins' line (inches),
    // and the view's top (before it is pulled back)
    private (float Y, float Top, bool Done) Place(int w, int h, double seconds)
    {
        var dpi = w / ViewInches;
        if (PaperOnly)
        {
            var end = Pages * PrintJob.PageHeight;
            return (end, Math.Max(-0.25f, end - h / dpi), true);
        }
        var headLine = h * 0.7f;                                    // the pins' line on the screen
        // printed: the last lines in sight above the printer (not the paper fed on after them)
        var done = seconds >= Duration - 0.005;                    // (the app's clock in whole milliseconds)
        var y = (done && (Job.Dots.Count > 0 || Job.Marks.Count > 0) ? _lastY + 0.3f : PaperY(done ? Duration : seconds)) + (Job.Laser ? 0 : 4 * PrintJob.PinPitch);
        return (y, y - headLine / dpi, done);
    }

    private readonly float _lastY = job.Dots.Count > 0 ? job.Dots.Max(d => d.Y) : job.Marks.Count > 0 ? job.Marks.Max(m => m.Y + m.H) : 0;

    /// <summary>As far as the paper can be pulled back in such a view: its start at the view's top.</summary>
    public double ScrollLimit(int w, int h, double seconds) => Math.Max(0, Place(w, h, seconds).Top + 0.25);

    /// <summary>The sheet in the middle of the view, the paper pulled back as it is.</summary>
    public int SheetInView(int w, int h, double seconds)
    {
        var (y, top, _) = Place(w, h, seconds);
        var middle = (top + y) / 2 - (float)Scroll;
        return Math.Clamp((int)(middle / PrintJob.PageHeight) + 1, 1, Pages);
    }

    /// <summary>The view's width, inches: the paper and the printer's case either side of it, its knob at the right.</summary>
    public const float ViewInches = 11.3f;

    /// <summary>Where the paper's left edge is in the view (inches from the view's left; the knob's room at the right).</summary>
    public const float PaperLeft = 0.45f;

    // The case's ends and the knob's (inches, as the paper's x), the case's top under the pins' line
    private const float CaseLeft = -0.3f, CaseRight = PrintJob.PaperWidth + 0.3f, KnobRight = PrintJob.PaperWidth + 1.05f;

    // The case's ends beside the platen: as far in as they come
    private const float CheekLeft = -0.14f, CheekRight = PrintJob.PaperWidth + 0.14f;

    public void View(Span<byte> pixels, int w, int h, double seconds)
    {
        var dpi = w / ViewInches;
        var headLine = h * 0.7f;
        var (y, top, done) = Place(w, h, seconds);
        if (done) seconds = Duration;
        y -= (float)Scroll;
        top -= (float)Scroll;
        var rgb = global::Nova68.Printer.Paper.Render(Job, -PaperLeft, top, w, h, dpi, (float)seconds, Slot, global::Nova68.Printer.Paper.Screen, Paper);
        // A laser printer's sheets lie in its tray as they come out: the one before stays where it came to rest (its
        // foot at the slot), and the next comes up out of the slot over it, a thin shadow before its edge, as a real
        // printer lays them on each other. (Pulled back to be read, they are one after the other again.)
        if (PaperOnly) { ToNovaColours(rgb, pixels, w, h); return; }
        if (Job.Laser && Scroll == 0)
        {
            var sheet = (int)((done ? _lastY : PaperY(seconds)) / PrintJob.PageHeight);
            var edge = (int)MathF.Round((sheet * PrintJob.PageHeight + 0.05f - top) * dpi);     // the top edge of the one coming out
            if (sheet > 0 && y > sheet * PrintJob.PageHeight && edge > 0)
            {
                var rest = sheet * PrintJob.PageHeight - headLine / dpi;                         // (the view as the one before came to rest)
                var lying = global::Nova68.Printer.Paper.Render(Job, -PaperLeft, rest, w, h, dpi, (float)seconds, Slot, global::Nova68.Printer.Paper.Screen, Paper);
                var rows = Math.Min(edge, h);
                lying.AsSpan(0, rows * w * 3).CopyTo(rgb);
                int x0 = Math.Max(0, (int)((global::Nova68.Printer.Paper.LaserLeft + PaperLeft) * dpi) + 1),
                    x1 = Math.Min(w, (int)((global::Nova68.Printer.Paper.LaserLeft + global::Nova68.Printer.Paper.LaserWidth + PaperLeft) * dpi));
                foreach (var (row, c) in new[] { (edge - 1, Pale), (edge - 2, Bright) })       // its shadow on the one under it
                    if (row >= 0 && row < h)
                        for (var px = x0; px < x1; px++)
                        {
                            var o = (row * w + px) * 3;
                            if (rgb[o] == 255 && rgb[o + 1] == 255) { rgb[o] = c.R; rgb[o + 1] = c.G; rgb[o + 2] = c.B; }   // (on its white: its letters stay)
                        }
            }
        }
        float X(float inches) => (inches + PaperLeft) * dpi;          // (the paper's x on the screen)
        void Fill(float x0, float y0, float x1, float y1, (byte R, byte G, byte B) c)
        {
            for (var py = Math.Max(0, (int)y0); py < Math.Min(h, (int)y1); py++)
                for (var px = Math.Max(0, (int)x0); px < Math.Min(w, (int)x1); px++)
                {
                    var o = (py * w + px) * 3;
                    rgb[o] = c.R; rgb[o + 1] = c.G; rgb[o + 2] = c.B;
                }
        }
        var laser = Paper == PaperKind.Laser;
        var mirror = Job.Laser;                                     // a laser printer: no platen, no head
        float paperL = laser ? global::Nova68.Printer.Paper.LaserLeft : 0, paperR = laser ? paperL + global::Nova68.Printer.Paper.LaserWidth : PrintJob.PaperWidth;
        var line = (int)headLine;
        var body = line + (int)(0.17f * dpi);                       // the printer's case: over the paper below the carriage

        // The platen: a black rubber roller, seen at the paper's sides (the paper goes round it)
        var platenTop = line - (int)(0.3f * dpi);
        if (!mirror)
        foreach (var (x0, x1) in new[] { (X(CheekLeft), X(paperL)), (X(paperR), X(CheekRight)) })
        {
            Fill(x0, platenTop, x1, body, Black);
            Fill(x0, platenTop + 4, x1, platenTop + 5, Slot);
            Fill(x0, platenTop + 5, x1, platenTop + 7, Steel);
            Fill(x0, platenTop + 7, x1, platenTop + 8, Slot);
        }

        // The tractors (fan-fold paper): a sprocket's pins in the paper's holes at each side, under its
        // cover's two rails, a little way up from the platen
        if (!laser && !mirror)
        {
            int tractorTop = line - (int)(1.12f * dpi), tractorBottom = line - (int)(0.22f * dpi);
            foreach (var strip in new[] { 0.25f, PrintJob.PaperWidth - 0.25f })
            {
                for (var hole = MathF.Floor(top / 0.5f) * 0.5f + 0.25f; ; hole += 0.5f)     // (the holes: half an inch apart)
                {
                    var py = (hole - top) * dpi;
                    if (py > tractorBottom - 3) break;
                    if (py < tractorTop + 4 || hole < 0) continue;
                    var pin = 0.05f * dpi;
                    for (var dy = -3; dy <= 3; dy++)
                        for (var dx = -3; dx <= 3; dx++)
                        {
                            float fx = MathF.Floor(X(strip)) + dx + 0.5f - X(strip), fy = MathF.Floor(py) + dy + 0.5f - py;
                            if (fx * fx + fy * fy > pin * pin) continue;
                            Fill(X(strip) + dx, py + dy, X(strip) + dx + 1, py + dy + 1, fy < -0.4f ? Bright : Steel);
                        }
                }
                foreach (var rail in new[] { strip - 0.36f, strip + 0.14f })
                {
                    Fill(X(rail), tractorTop, X(rail + 0.22f), tractorBottom, Steel);
                    Fill(X(rail), tractorTop, X(rail) + 1, tractorBottom, Pale);
                    Fill(X(rail + 0.22f) - 1, tractorTop, X(rail + 0.22f), tractorBottom, Slot);
                }
                Fill(X(strip - 0.36f), tractorTop, X(strip + 0.36f), tractorTop + 3, Steel);        // (its ends, across)
                Fill(X(strip - 0.36f), tractorTop, X(strip + 0.36f), tractorTop + 1, Pale);
                Fill(X(strip - 0.36f), tractorBottom - 3, X(strip + 0.36f), tractorBottom, Steel);
                Fill(X(strip - 0.36f), tractorBottom - 1, X(strip + 0.36f), tractorBottom, Slot);
            }
        }

        // The paper bail: a steel rod across the paper above the line, its rubber rollers holding the paper
        // to the platen, an arm at each end
        var bail = line - (int)(0.56f * dpi);
        if (!mirror)
        {
        Fill(X(CheekLeft), bail, X(CheekRight), bail + 1, Bright);
        Fill(X(CheekLeft), bail + 1, X(CheekRight), bail + 2, Steel);
        }
        if (!mirror)
        foreach (var roller in new[] { 0.2f, 0.5f, 0.8f })
        {
            var rx = X(paperL + (paperR - paperL) * roller);
            var rw = 0.24f * dpi;
            Fill(rx - rw, bail - 2, rx + rw, bail + 4, Slot);
            Fill(rx - rw, bail - 2, rx + rw, bail - 1, Black);
            Fill(rx - rw + 1, bail - 1, rx + rw - 1, bail, Steel);
            Fill(rx - rw, bail + 3, rx + rw, bail + 4, Black);
        }

        // The case's ends, up beside the platen (the knob out of the right one), and the case itself
        if (!mirror)
        foreach (var (x0, x1) in new[] { (X(CaseLeft), X(CheekLeft)), (X(CheekRight), X(CaseRight)) })
        {
            var cheek = line - (int)(0.62f * dpi);
            Fill(x0, cheek, x1, body, Case);
            Fill(x0, cheek, x1, cheek + 1, White);
            Fill(x1 - 1, cheek + 1, x1, body, CaseDark);
        }
        Fill(X(CaseLeft), body, X(CaseRight), h, Case);
        Fill(X(CaseLeft), body, X(CaseRight), body + 2, Slot);     // (the slot the paper comes up out of)
        Fill(X(CaseLeft), body + 2, X(CaseRight), body + 3, White);
        Fill(X(CaseLeft), h - 3, X(CaseRight), h, CaseDark);

        // The carriage: the ribbon across the line, the rail the head slides on in front of it, and the
        // head on it, its heat sink's fins above the pins
        if (mirror)
        {
            // A laser printer: the sheet comes up out of a slot in its top, between two guides, over
            // the rollers that hand it out; the tray it is laid in behind (above) them, its ribs
            body = line;
            Fill(X(CaseLeft), 0, X(paperL - 0.12f), h, Case);       // (its top, either side of the tray)
            Fill(X(paperR + 0.12f), 0, X(CaseRight), h, Case);
            Fill(X(paperL - 0.12f) - 1, 0, X(paperL - 0.12f), line, CaseDark);
            Fill(X(paperR + 0.12f), 0, X(paperR + 0.12f) + 1, line, White);
            Fill(X(CaseLeft), line, X(CaseRight), h, Case);
            Fill(X(paperL - 0.12f), line - 3, X(paperR + 0.12f), line + 3, Black);      // the slot
            for (var roller = paperL + 0.6f; roller < paperR - 0.3f; roller += 1.05f)   // its rollers
            {
                Fill(X(roller), line - 3, X(roller + 0.45f), line + 1, Steel);
                Fill(X(roller), line - 3, X(roller + 0.45f), line - 2, Pale);
            }
            Fill(X(CaseLeft), line + 3, X(CaseRight), line + 4, White);
            Fill(X(CaseLeft), h - 3, X(CaseRight), h, CaseDark);
            for (var rib = 0.8f; rib < PrintJob.PaperWidth; rib += 0.55f)               // the cover's ribs, under the slot
            {
                if (rib is > 3.9f and < 6.1f) continue;
                Fill(X(rib), line + 9, X(rib) + 2, line + 9 + (h - line) * 0.22f, CaseDark);
                Fill(X(rib) + 2, line + 9, X(rib) + 3, line + 9 + (h - line) * 0.22f, White);
            }
        }
        if (!mirror)
        {
        Fill(X(CheekLeft), line + 1, X(CheekRight), line + 5, Black);
        Fill(X(paperL + 0.4f), line + 1, X(paperR - 0.4f), line + 4, Ribbon);
        Fill(X(CheekLeft), line + 5, X(CheekRight), line + 6, Bright);
        Fill(X(CheekLeft), line + 6, X(CheekRight), body, Steel);
        var hx = (int)X(HeadX(seconds));
        var hw = (int)(0.3f * dpi);                                 // (half its width)
        Fill(hx - hw, line - 11, hx + hw + 1, line - 1, Slot);      // the heat sink
        for (var fin = hx - hw + 1; fin < hx + hw; fin += 3) Fill(fin, line - 10, fin + 2, line - 1, Pale);
        Fill(hx - hw, line - 11, hx + hw + 1, line - 10, Bright);
        Fill(hx - 4, line - 2, hx + 5, line + 4, Steel);            // its nose: the pins, at the ribbon's mask
        Fill(hx - 1, line - 1, hx + 2, line + 3, Bright);
        Fill(hx - hw - 2, line + 4, hx + hw + 3, body + 7, Steel);  // the carriage it rides on
        Fill(hx - hw - 2, line + 4, hx + hw + 3, line + 5, Pale);
        Fill(hx - hw - 2, body + 6, hx + hw + 3, body + 7, Slot);
        Fill(hx - 6, body + 1, hx + 7, body + 4, Slot);             // (the belt's clamp)
        }

        // Its badge at the left of the case: NOVA on a dark plate, the model beside it
        var badgeY = body + (h - body) * (mirror ? 0.62f : 0.5f) - 9;
        Fill(X(0.1f), badgeY, X(0.1f) + 78, badgeY + 22, Slot);
        Fill(X(0.1f), badgeY, X(0.1f) + 78, badgeY + 1, (102, 102, 128));
        Text(rgb, w, h, "NOVA", (int)X(0.1f) + 7, (int)badgeY + 3, 2, (204, 204, 191), true);
        Text(rgb, w, h, Job.InColour ? "CLP-68" : mirror ? "SLP-68" : Job.Pins == 24 ? "LQ-68" : "DMP-68", (int)X(0.1f) + 88, (int)badgeY + 2, 1, (51, 51, 64), true);
        Text(rgb, w, h, Job.InColour ? "COLOUR LASER 300 DPI" : mirror ? "LASER PRINTER 300 DPI" : Job.Pins == 24 ? "24-PIN DOT MATRIX" : "9-PIN DOT MATRIX", (int)X(0.1f) + 88, (int)badgeY + 13, 1, (102, 102, 128), false);

        // The louvres over its power supply, in the middle
        for (var slat = 0; slat < 5 && !mirror; slat++)
        {
            var sy = body + 14 + slat * 6;
            if (sy + 3 > h - 6) break;
            Fill(X(4.35f), sy, X(5.95f), sy + 2, CaseDark);
            Fill(X(4.35f), sy + 2, X(5.95f), sy + 3, White);
        }

        // Its panel at the right: the lamps (POWER always, PAPER when it is out, never here, ON LINE while
        // it prints) over the keys ON LINE, FF and LF
        int panelX = (int)X(6.3f), panelY = body + (mirror ? (int)((h - body) * 0.36f) : 9), panelR = (int)X(PrintJob.PaperWidth + 0.05f), panelB = h - 8;
        Fill(panelX, panelY, panelR, panelB, Slot);
        Fill(panelX, panelY, panelR, panelY + 1, Black);
        Fill(panelX, panelB - 1, panelR, panelB, Steel);
        var printing = !done && seconds > 0;
        Lamp(panelX + 7, "POWER", (51, 255, 64), true);
        Lamp(panelX + 55, "PAPER", (255, 51, 64), false);
        // (a laser printer's third lamp: READY, out while it takes a page in, flickering as it warms up)
        Lamp(panelX + 103, mirror ? "READY" : "ON LINE", (51, 255, 64), mirror ? !printing || (seconds < PrintJob.WarmUp && (int)(seconds * 4) % 2 == 0) : printing);
        void Lamp(int x, string label, (byte R, byte G, byte B) colour, bool lit)
        {
            var dark = ((byte)(colour.R / 255 * 51 + 51), (byte)(colour.G / 255 * 51 + 51), (byte)64);
            Fill(x, panelY + 6, x + 6, panelY + 10, lit ? colour : dark);
            Text(rgb, w, h, label, x + 9, panelY + 4, 1, Case, false);
        }
        var keyX = panelX + 7;
        foreach (var key in mirror ? ["ON LINE", "FF", "TEST"] : new[] { "ON LINE", "FF", "LF" })
        {
            var kw = key.Length * 7 + 9;
            int ky = panelY + 18, kb = Math.Min(panelB - 4, ky + 14);
            Fill(keyX, ky, keyX + kw, kb, Case);
            Fill(keyX, ky, keyX + kw, ky + 1, White);
            Fill(keyX, kb - 1, keyX + kw, kb, CaseDark);
            Text(rgb, w, h, key, keyX + 5, ky + (kb - ky - 8) / 2, 1, Slot, false);
            keyX += kw + 8;
        }

        if (!mirror) Knob(rgb, w, h, dpi, headLine, X(CaseRight), X(KnobRight), y);
        ToNovaColours(rgb, pixels, w, h);
    }

    // Text in the ROM's letters (the printer's own), each pixel SCALE × SCALE, bold: each column twice
    private static void Text(byte[] rgb, int w, int h, string text, int x, int y, int scale, (byte R, byte G, byte B) c, bool bold)
    {
        foreach (var ch in text)
        {
            var glyph = PrintJob.Glyph(ch);
            for (var r = 0; r < 8; r++)
                for (var col = 0; col < 8; col++)
                {
                    if ((glyph[r] & (0x80 >> col)) == 0) continue;
                    for (var b = 0; b < (bold ? 2 : 1); b++)
                        for (var sy = 0; sy < scale; sy++)
                            for (var sx = 0; sx < scale; sx++)
                            {
                                int px = x + (col + b) * scale + sx, py = y + r * scale + sy;
                                if (px < 0 || py < 0 || px >= w || py >= h) continue;
                                var o = (py * w + px) * 3;
                                rgb[o] = c.R; rgb[o + 1] = c.G; rgb[o + 2] = c.B;
                            }
                }
            x += (bold ? 8 : 7) * scale;
        }
    }

    /// <summary>
    /// The platen's knob, seen from the front as on the real ones: a short ribbed cylinder out of the
    /// case's right side on the platen's axis (the pins' line), round with light and shade, its ribs
    /// running round it, so that as the paper goes (Y, inches: the platen some 1.2 inches across) they
    /// roll past, up or down. Where it is, for an app to turn it: <see cref="KnobPlace"/>.
    /// </summary>
    private static void Knob(byte[] rgb, int w, int h, float dpi, float headLine, float x0, float x1, float y)
    {
        var r = 0.8f * dpi;                                         // its radius on the screen
        var turned = y / 0.6f;                                      // (radians)
        const int ribs = 20;
        for (var py = (int)(headLine - r); py <= (int)(headLine + r); py++)
        {
            if (py < 0 || py >= h) continue;
            var v = (py + 0.5f - headLine) / r;                     // −1 its top … 1 its bottom
            if (v is < -1 or > 1) continue;
            var a = MathF.Asin(v);                                  // the angle round it this row shows
            var light = 0.55f + 0.45f * MathF.Cos(a) - 0.25f * v;  // (lit from above and in front)
            var phase = (a + turned) / (MathF.PI * 2) * ribs;
            var rib = phase - MathF.Floor(phase) < 0.5f;           // ribs and grooves round it
            var edgeShade = MathF.Abs(v) > 0.93f ? 0.6f : 1f;
            for (var px = (int)x0; px < (int)x1; px++)
            {
                if (px < 0 || px >= w) continue;
                var u = (px - x0) / (x1 - x0);                      // along it: the case's side … its end
                var end = u > 0.86f ? 0.8f : 1f;                    // (its end rounded off, a little darker)
                var collar = u < 0.12f ? 0.75f : 1f;                // (a collar where it leaves the case)
                var k = Math.Clamp(light * edgeShade * end * collar * (rib ? 1f : 0.35f), 0, 1);
                var (cr, cg, cb) = KnobShades[Math.Clamp((int)MathF.Round(k * (KnobShades.Length - 1)), 0, KnobShades.Length - 1)];
                var o = (py * w + px) * 3;                          // (the cube's own greys: sharp, not dithered)
                rgb[o] = cr; rgb[o + 1] = cg; rgb[o + 2] = cb;
            }
        }
    }

    private static readonly (byte, byte, byte)[] KnobShades = [(0, 0, 0), (51, 51, 64), (102, 102, 128), (153, 153, 191), (204, 204, 255)];

    /// <summary>The knob in a view W × H (pixels): its left, top, right and bottom.</summary>
    public static (float Left, float Top, float Right, float Bottom) KnobPlace(int w, int h)
    {
        var dpi = w / ViewInches;
        var r = 0.8f * dpi;
        return ((CaseRight + PaperLeft) * dpi, h * 0.7f - r, (KnobRight + PaperLeft) * dpi, h * 0.7f + r);
    }

    // NovaOS's colour cube (76 + r·30 + g·5 + b: r, g 0–5, b 0–4), each pixel dithered into it
    private static readonly int[] Bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

    public static void ToNovaColours(byte[] rgb, Span<byte> pixels, int w, int h)
    {
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
            {
                var o = (y * w + x) * 3;
                var d = (Bayer[(y & 3) * 4 + (x & 3)] + 0.5f) / 16 - 0.5f;
                int Level(byte v, int levels) => Math.Clamp((int)MathF.Round(v / 255f * (levels - 1) + d), 0, levels - 1);
                pixels[y * w + x] = (byte)(76 + Level(rgb[o], 6) * 30 + Level(rgb[o + 1], 6) * 5 + Level(rgb[o + 2], 5));
            }
    }
}
