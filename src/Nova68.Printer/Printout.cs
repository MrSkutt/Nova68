using Nova68.Core;

namespace Nova68.Printer;

/// <summary>
/// A print job watched as it prints: the paper coming up out of the printer as far as it is printed at
/// a moment, its head on the line it prints, and the printer's sound, all from the job's timeline.
/// </summary>
public sealed class Printout(PrintJob job) : IPrintout
{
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

    public void View(Span<byte> pixels, int w, int h, double seconds)
    {
        var dpi = w / PrintJob.PaperWidth;
        var headLine = h * 0.7f;                                    // the pins' line on the screen
        var y = PaperY(seconds) + 4 * PrintJob.PinPitch;
        var top = y - headLine / dpi;
        var rgb = Paper.Render(Job, 0, top, w, h, dpi, (float)seconds, (51, 51, 64), Paper.Screen);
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
        Fill(0, body, w, h, Case);
        Fill(0, body, w, body + 2, Slot);
        Fill(0, h - 3, w, h, CaseDark);
        Fill(0.5f * dpi, headLine + 0.04f * dpi, (PrintJob.PaperWidth - 0.5f) * dpi, body, Ribbon);
        var hx = HeadX(seconds) * dpi;                              // the head, on the ribbon
        var hw = 0.5f * dpi;
        Fill(hx - hw / 2, headLine - 0.16f * dpi, hx + hw / 2, body + 0.12f * dpi, Head);
        Fill(hx - hw / 2, headLine - 0.16f * dpi, hx + hw / 2, headLine - 0.12f * dpi, HeadLight);
        Fill(hx - 1, headLine - 0.02f * dpi, hx + 1, headLine + 0.06f * dpi, (210, 210, 220));
        ToNovaColours(rgb, pixels, w, h);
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
/// A dot matrix printer's sound, made from its job: each column of pins struck a click as strong as
/// the pins in it (some 700 a second: the screech), the head's motor humming as it moves, a knock
/// where it turns, and the paper's ratchet as it is fed.
/// </summary>
public sealed class PrinterSound : ISoundSource
{
    public const int SampleRate = 44100;
    private readonly short[] _pcm;
    private int _at;

    public PrinterSound(PrintJob job)
    {
        var length = (int)Math.Min((job.Duration + 0.5) * SampleRate, SampleRate * 900.0);
        var mix = new float[length];
        var rng = new Random(68);
        // a pin's click: a metal tick, a little noise, gone in two milliseconds
        var click = new float[96];
        for (var i = 0; i < click.Length; i++)
        {
            var e = MathF.Exp(-i / 14f);
            click[i] = e * (0.55f * MathF.Sin(i * 2 * MathF.PI * 2900 / SampleRate) + 0.45f * (float)(rng.NextDouble() * 2 - 1));
        }
        void Add(int at, float[] k, float gain)
        {
            for (var i = 0; i < k.Length && at + i < mix.Length; i++) if (at + i >= 0) mix[at + i] += k[i] * gain;
        }
        // the pins: a click for each column struck, as strong as its dots
        var dots = job.Dots;
        for (var i = 0; i < dots.Count;)
        {
            var t = dots[i].Time;
            var n = 0;
            while (i < dots.Count && dots[i].Time == t) { n++; i++; }
            Add((int)(t * SampleRate), click, 0.10f + 0.035f * n);
        }
        // the head's motor as it moves along a line, and a knock where it turns
        var knock = new float[1600];
        for (var i = 0; i < knock.Length; i++)
            knock[i] = MathF.Exp(-i / 260f) * (MathF.Sin(i * 2 * MathF.PI * 70 / SampleRate) * 0.8f + (float)(rng.NextDouble() * 2 - 1) * 0.15f);
        foreach (var p in job.Passes)
        {
            int a = (int)(p.T0 * SampleRate), b = (int)(p.T1 * SampleRate);
            for (var s = Math.Max(0, a); s < Math.Min(mix.Length, b); s++)
            {
                var phase = s * 180f / SampleRate % 1f;
                mix[s] += 0.05f * (phase * 2 - 1) + 0.025f * (float)(rng.NextDouble() * 2 - 1);
            }
            Add(b, knock, 0.35f);
        }
        // the paper: the platen's ratchet, a tick for each 1/72 inch, and its motor
        var tick = new float[300];
        for (var i = 0; i < tick.Length; i++)
            tick[i] = MathF.Exp(-i / 50f) * (MathF.Sin(i * 2 * MathF.PI * 1300 / SampleRate) * 0.6f + (float)(rng.NextDouble() * 2 - 1) * 0.4f);
        foreach (var f in job.Feeds)
        {
            var steps = Math.Max(1, (int)((f.Y1 - f.Y0) * 72));
            for (var k = 0; k < steps; k++) Add((int)((f.T0 + (f.T1 - f.T0) * k / steps) * SampleRate), tick, 0.22f);
            int a = (int)(f.T0 * SampleRate), b = (int)(f.T1 * SampleRate);
            for (var s = Math.Max(0, a); s < Math.Min(mix.Length, b); s++)
                mix[s] += 0.04f * MathF.Sin(s * 2 * MathF.PI * 110 / SampleRate);
        }
        // a little room, then into 16 bits
        _pcm = new short[mix.Length];
        float low = 0;
        for (var s = 0; s < mix.Length; s++)
        {
            low += (mix[s] - low) * 0.35f;                          // (its edge softened, as through the case)
            _pcm[s] = (short)Math.Clamp(low * 20000, -32000, 32000);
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
