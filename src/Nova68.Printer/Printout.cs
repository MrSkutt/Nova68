using Nova68.Core;

namespace Nova68.Printer;

/// <summary>
/// A print job watched as it prints: the paper coming up out of the printer as far as it is printed at
/// a moment, its head on the line it prints, and the printer's sound, all from the job's timeline.
/// </summary>
public sealed class Printout(PrintJob job) : IPrintout
{
    /// <summary>The paper it is printed on (PRNPAPER).</summary>
    public PaperKind Paper { get; set; }

    int IPrintout.Paper { get => (int)Paper; set => Paper = (PaperKind)value; }

    public PrintJob Job { get; } = job;
    public double Duration => Job.Duration;
    public int Pages => Job.Pages;

    public int PageAt(double seconds) => (int)(PaperY(seconds) / PrintJob.PageHeight) + 1;

    public ISoundSource Sound() => new PrinterSound(Job);

    /// <summary>The line the head strikes at a moment (its top pin's row, inches down the paper).</summary>
    public float PaperY(double t)
    {
        var y = PrintJob.TopMargin;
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
        Ribbon = (51, 51, 64), Head = (102, 102, 128), HeadLight = (153, 153, 191);

    /// <summary>How far the paper is pulled back to look at what was printed before (inches; 0 none).</summary>
    public double Scroll { get; set; }

    // Where the paper is in a view W × H at a moment: the paper's place at the pins' line (inches),
    // and the view's top (before it is pulled back)
    private (float Y, float Top, bool Done) Place(int w, int h, double seconds)
    {
        var dpi = w / ViewInches;
        var headLine = h * 0.7f;                                    // the pins' line on the screen
        // printed: the last lines in sight above the printer (not the paper fed on after them)
        var done = seconds >= Duration - 0.005;                    // (the app's clock in whole milliseconds)
        var y = (done && Job.Dots.Count > 0 ? _lastY + 0.3f : PaperY(done ? Duration : seconds)) + 4 * PrintJob.PinPitch;
        return (y, y - headLine / dpi, done);
    }

    private readonly float _lastY = job.Dots.Count > 0 ? job.Dots.Max(d => d.Y) : 0;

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

    public void View(Span<byte> pixels, int w, int h, double seconds)
    {
        var dpi = w / ViewInches;
        var headLine = h * 0.7f;
        var (y, top, done) = Place(w, h, seconds);
        if (done) seconds = Duration;
        y -= (float)Scroll;
        top -= (float)Scroll;
        var rgb = global::Nova68.Printer.Paper.Render(Job, -PaperLeft, top, w, h, dpi, (float)seconds, (51, 51, 64), global::Nova68.Printer.Paper.Screen, Paper);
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
        var body = headLine + 0.1f * dpi;                           // the printer: its case over the paper below the line
        Fill(X(CaseLeft), body, X(CaseRight), h, Case);
        Fill(X(CaseLeft), body, X(CaseRight), body + 2, Slot);
        Fill(X(CaseLeft), h - 3, X(CaseRight), h, CaseDark);
        Fill(X(0.5f), headLine + 0.04f * dpi, X(PrintJob.PaperWidth - 0.5f), body, Ribbon);
        var hx = X(HeadX(seconds));                                 // the head, on the ribbon
        var hw = 0.5f * dpi;
        Fill(hx - hw / 2, headLine - 0.16f * dpi, hx + hw / 2, body + 0.12f * dpi, Head);
        Fill(hx - hw / 2, headLine - 0.16f * dpi, hx + hw / 2, headLine - 0.12f * dpi, HeadLight);
        Fill(hx - 1, headLine - 0.02f * dpi, hx + 1, headLine + 0.06f * dpi, (210, 210, 220));

        // Its badge at the left of the case: NOVA on a dark plate, the model beside it
        var badgeY = body + (h - body) * 0.5f - 11;
        Fill(X(0.1f), badgeY, X(0.1f) + 78, badgeY + 22, Slot);
        Fill(X(0.1f), badgeY, X(0.1f) + 78, badgeY + 1, (102, 102, 128));
        Text(rgb, w, h, "NOVA", (int)X(0.1f) + 7, (int)badgeY + 3, 2, (204, 204, 191), true);
        Text(rgb, w, h, "DMP-68", (int)X(0.1f) + 88, (int)badgeY + 2, 1, (51, 51, 64), true);
        Text(rgb, w, h, "9-PIN DOT MATRIX", (int)X(0.1f) + 88, (int)badgeY + 13, 1, (102, 102, 128), false);

        // Its lamps at the right: POWER always, ON LINE while it prints
        var lampY = (int)(body + (h - body) * 0.5f - 3);
        var printing = !done && seconds > 0;
        Lamp(X(PrintJob.PaperWidth - 2.3f), "POWER", true);
        Lamp(X(PrintJob.PaperWidth - 1.15f), "ON LINE", printing);
        void Lamp(float x, string label, bool lit)
        {
            Fill(x, lampY, x + 7, lampY + 5, lit ? ((byte)51, (byte)255, (byte)64) : ((byte)51, (byte)102, (byte)64));
            Text(rgb, w, h, label, (int)x + 11, lampY - 2, 1, (102, 102, 128), false);
        }

        Knob(rgb, w, h, dpi, headLine, X(CaseRight), X(KnobRight), y);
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

/// <summary>
/// A dot matrix printer's sound, made from its job (and from listening to one): each pin a bright
/// tick for each column of pins (2.6–8 kHz, short and hard), struck exactly as the head goes, some
/// 700 a second — the screech; the carriage brought back by a stepper motor, a closed hum at 280 Hz
/// ("mmm"); the paper fed by a smaller one, lower.
/// </summary>
public sealed class PrinterSound : ISoundSource
{
    public const int SampleRate = 44100;
    private readonly short[] _pcm;
    private int _at;

    public PrinterSound(PrintJob job)
    {
        var length = (int)Math.Min((job.Duration + 0.6) * SampleRate, SampleRate * 900.0);
        var mix = new float[length];
        var rng = new Random(68);
        float Noise() => (float)(rng.NextDouble() * 2 - 1);

        // A column's tick: its pins' blow rung bright (2.6–8 kHz), a millisecond or two; the same tick
        // each time (two, in turn), struck exactly as the head goes: some 700 a second, a bright screech
        var ticks = new float[2][];
        for (var v = 0; v < ticks.Length; v++)
        {
            var k = new float[110];
            var res = new[] { (2650f, 0.3f), (3500f, 0.5f), (4125f, 1f), (5200f, 0.9f), (6500f, 0.8f), (8200f, 0.6f) }
                .Select(r => new Resonator(r.Item1 * (v == 0 ? 1 : 1.02f), 0.993f, r.Item2)).ToArray();
            var noise = new Random(7 + v);
            for (var i = 0; i < k.Length; i++)
            {
                var e = i < 3 ? (float)(noise.NextDouble() * 2 - 1) * (1 - i / 3f) : 0;     // (a hard, short blow)
                var o = 0f;
                foreach (var r in res) o += r.Step(e);
                k[i] = o * MathF.Exp(-i / 18f) + e * 0.5f;
            }
            var peak = k.Max(MathF.Abs);
            for (var i = 0; i < k.Length; i++) k[i] /= peak;
            ticks[v] = k;
        }
        void Add(int at, float[] k, float gain)
        {
            for (var i = 0; i < k.Length && at + i < mix.Length; i++) if (at + i >= 0) mix[at + i] += k[i] * gain;
        }
        var dots = job.Dots;
        var column = 0;
        for (var i = 0; i < dots.Count;)
        {
            var t = dots[i].Time;
            var pins = 0;
            while (i < dots.Count && dots[i].Time == t) { pins++; i++; }
            Add((int)(t * SampleRate), ticks[column++ & 1], 0.45f + 0.12f * pins);
        }
        // the head's carriage while it prints: a quiet whir under the clatter
        foreach (var p in job.Passes)
        {
            int a = (int)(p.T0 * SampleRate), b = (int)(p.T1 * SampleRate);
            Stepper(mix, a, b, 280f, 0.01f, rng);
        }
        // the carriage brought back: its stepper, loud and quick, then a knock
        var knock = new float[1800];
        for (var i = 0; i < knock.Length; i++)
            knock[i] = MathF.Exp(-i / 300f) * (MathF.Sin(i * 2 * MathF.PI * 95 / SampleRate) * 0.8f + Noise() * 0.12f);
        foreach (var r in job.Returns)
        {
            int a = (int)(r.T0 * SampleRate), b = (int)(r.T1 * SampleRate);
            Stepper(mix, a, b, 280f, 0.2f, rng);
            Add(b, knock, 0.12f);
        }
        // the paper: its own, smaller stepper
        foreach (var f in job.Feeds)
        {
            int a = (int)(f.T0 * SampleRate), b = (int)(f.T1 * SampleRate);
            Stepper(mix, a, b, 220f, 0.15f, rng);
        }
        _pcm = new short[mix.Length];
        for (var s = 0; s < mix.Length; s++) _pcm[s] = (short)Math.Clamp(mix[s] * 22000, -32000, 32000);
    }

    /// <summary>
    /// A stepper motor from sample a to b: a closed hum ("mmm", not "ooo"): a buzz at <paramref name="hum"/> Hz with
    /// its overtones falling off as a sawtooth's, softened above some 1.5 kHz and with no ringing peaks
    /// (those sounded like a throat, or a whistle); its pitch a little lower as it starts and stops.
    /// </summary>
    private static void Stepper(float[] mix, int a, int b, float hum, float gain, Random rng)
    {
        if (b <= a) return;
        var length = b - a;
        var ramp = Math.Min(length / 3, (int)(0.05f * SampleRate));
        double phase = 0;
        float low = 0, low2 = 0;
        var tail = (int)(0.015f * SampleRate);
        for (var s = a; s < Math.Min(mix.Length, b + tail); s++)
        {
            var i = s - a;
            var speed = i < ramp ? 0.75f + 0.25f * i / ramp : i > length - ramp ? 0.75f + 0.25f * Math.Max(0, length - i) / ramp : 1f;
            phase += hum * speed / SampleRate;
            phase -= Math.Floor(phase);
            var saw = (float)(phase * 2 - 1) + (float)(rng.NextDouble() * 2 - 1) * 0.08f;
            low += (saw - low) * 0.2f;                                 // (softened twice: closed, as a hum is)
            low2 += (low - low2) * 0.2f;
            var level = Math.Min(1f, i / (0.006f * SampleRate)) * (s < b ? 1 : MathF.Exp(-(s - b) / (0.004f * SampleRate)));
            mix[s] += low2 * gain * level;
        }
    }

    /// <summary>A two-pole resonator: an impulse into it rings at its frequency, dying by <paramref name="r"/> a sample.</summary>
    private sealed class Resonator(float frequency, float r, float gain)
    {
        private readonly float _a1 = 2 * r * MathF.Cos(2 * MathF.PI * frequency / SampleRate), _a2 = -r * r;
        private float _y1, _y2;
        public float Step(float x)
        {
            var y = x * gain + _a1 * _y1 + _a2 * _y2;
            _y2 = _y1;
            _y1 = y;
            return y;
        }
    }

    public int Rate => SampleRate;
    public long Frames => _pcm.Length;

    public int Read(short[] stereo, int frames)
    {
        var n = Math.Min(frames, _pcm.Length - _at);
        for (var i = 0; i < n; i++) stereo[2 * i] = stereo[2 * i + 1] = _pcm[_at + i];
        _at += Math.Max(0, n);
        return Math.Max(0, n);
    }

    public void Rewind() => _at = 0;
    public void Dispose() { }
}
