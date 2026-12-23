namespace Nova68.Host;

/// <summary>
/// The picture tube effect: the machine's picture drawn larger, as on a television or monitor
/// of the time, with scanlines, a curved glass, the phosphor's stripes, darker corners and
/// soft pixels. The same looks and maths as AMOS Like Basic's SCREEN CRT, worked out on the
/// CPU: for each pixel of the larger picture, which machine pixels it shows and how bright,
/// is computed once into tables; a frame is then a lookup and a multiplication per pixel,
/// spread over the processor's cores.
/// </summary>
public sealed class CrtFilter
{
    /// <summary>A look: each 0–1, the brightness 1 = as the picture is.</summary>
    public sealed record Look(string Name, float Scanlines, float Curvature, float Mask, float Vignette, float Brightness, float Softness)
    {
        /// <summary>In percent, in the order of SCREEN CRT: scanlines, curvature, mask, vignette, brightness, softness.</summary>
        public int[] Percent => [.. new[] { Scanlines, Curvature, Mask, Vignette, Brightness, Softness }.Select(v => (int)MathF.Round(v * 100))];

        /// <summary>A look from percentages (the brightness 50–200, the rest 0–100); one of the ready-made ones if it is the same.</summary>
        public static Look FromPercent(int[] p, string name = "custom")
        {
            float V(int i, float lo, float hi, float standard) => i < p.Length ? Math.Clamp(p[i] / 100f, lo, hi) : standard;
            var look = new Look(name, V(0, 0, 1, 0.55f), V(1, 0, 1, 0.5f), V(2, 0, 1, 0.5f), V(3, 0, 1, 0.5f), V(4, 0.5f, 2, 1.22f), V(5, 0, 1, 1f));
            return Looks.FirstOrDefault(l => l.Percent.SequenceEqual(look.Percent)) ?? look;
        }
    }

    /// <summary>AMOS Like Basic's ready-made looks.</summary>
    public static readonly Look[] Looks =
    [
        new("Standard", 0.55f, 0.50f, 0.50f, 0.50f, 1.22f, 1.00f),
        new("Subtle", 0.25f, 0.15f, 0.20f, 0.25f, 1.08f, 0.60f),
        new("Arcade monitor", 0.75f, 0.30f, 0.70f, 0.40f, 1.35f, 0.70f),
        new("Old TV", 0.60f, 0.90f, 0.60f, 0.90f, 1.28f, 1.00f),
        new("Sharp and flat", 0.45f, 0.00f, 0.00f, 0.00f, 1.12f, 0.00f),
    ];

    /// <summary>The largest picture made, in rows: more costs time and gains little.</summary>
    public const int MaxHeight = 1440;

    private int _w, _h, _scale;
    private Look? _look;
    private int[] _a = [], _b = [];          // the two machine pixels each pixel shows (−1 = outside the glass)
    private byte[] _weight = [];             // how much of the second, 0–255
    private ushort[] _gain = [];             // the scanline, the corners and the brightness: 8.8
    private readonly ushort[][] _stripes = [new ushort[3], new ushort[3], new ushort[3]];   // per column % 3: red, green, blue, 8.8

    public uint[] Output { get; private set; } = [];
    public int Width => _w * _scale;
    public int Height => _h * _scale;
    public int Scale => _scale;

    /// <summary>How many times larger to draw a picture of <paramref name="height"/> rows for a window of <paramref name="windowHeight"/> pixels.</summary>
    public static int ScaleFor(int height, int windowHeight) =>
        Math.Clamp((int)Math.Round(windowHeight / (double)height), 2, Math.Max(2, MaxHeight / height));

    /// <summary>The picture with the effect, <paramref name="scale"/> times larger, in <see cref="Output"/>.</summary>
    public uint[] Apply(uint[] pixels, int width, int height, int scale, Look look)
    {
        if (width != _w || height != _h || scale != _scale || look != _look)
            Prepare(width, height, scale, look);

        var outW = width * scale;
        Parallel.For(0, height * scale, y =>
        {
            var row = y * outW;
            for (var x = 0; x < outW; x++)
            {
                var i = row + x;
                var a = _a[i];
                if (a < 0)
                {
                    Output[i] = 0xFF00_0000;
                    continue;
                }
                uint pa = pixels[a], pb = pixels[_b[i]];
                int wb = _weight[i], wa = 256 - wb, g = _gain[i];
                var s = _stripes[x % 3];
                int r = (int)(((pa >> 16 & 255) * wa + (pb >> 16 & 255) * wb) >> 8);
                int gr = (int)(((pa >> 8 & 255) * wa + (pb >> 8 & 255) * wb) >> 8);
                int bl = (int)(((pa & 255) * wa + (pb & 255) * wb) >> 8);
                r = Math.Min(255, r * g * s[0] >> 16);
                gr = Math.Min(255, gr * g * s[1] >> 16);
                bl = Math.Min(255, bl * g * s[2] >> 16);
                Output[i] = 0xFF00_0000 | (uint)r << 16 | (uint)gr << 8 | (uint)bl;
            }
        });
        return Output;
    }

    private void Prepare(int w, int h, int scale, Look look)
    {
        _w = w;
        _h = h;
        _scale = scale;
        _look = look;
        int outW = w * scale, outH = h * scale, n = outW * outH;
        _a = new int[n];
        _b = new int[n];
        _weight = new byte[n];
        _gain = new ushort[n];
        Output = new uint[n];

        // As in the shader: the lines and stripes need a few screen pixels a row to be seen
        var fine = SmoothStep(0.7, 1.1, scale);
        var d = 1 - look.Mask * fine * 0.36;
        for (var m = 0; m < 3; m++)
            for (var c = 0; c < 3; c++)
                _stripes[m][c] = (ushort)Math.Round((m == c ? 1 : d) * 256);

        var k = look.Curvature * 0.12;
        for (var oy = 0; oy < outH; oy++)
        {
            for (var ox = 0; ox < outW; ox++)
            {
                var i = oy * outW + ox;
                // The middle of this pixel, in the machine's pixels, then pulled out by the curve
                double cx = (ox + 0.5) / scale / w * 2 - 1, cy = (oy + 0.5) / scale / h * 2 - 1;
                double bx = cx * (1 + k * cy * cy), by = cy * (1 + k * cx * cx);
                double u = bx * 0.5 + 0.5, v = by * 0.5 + 0.5;
                if (u < 0 || u > 1 || v < 0 || v > 1)
                {
                    _a[i] = -1;
                    continue;
                }
                double sx = u * w, sy = v * h;
                var row = Math.Clamp((int)sy, 0, h - 1);
                // Sharp: the pixel it falls in; soft: between the two nearest, mixed by softness
                var tx = sx - 0.5;
                var x0 = (int)Math.Floor(tx);
                var f = tx - x0;
                var second = (1 - look.Softness) * (f >= 0.5 ? 1 : 0) + look.Softness * f;
                _a[i] = row * w + Math.Clamp(x0, 0, w - 1);
                _b[i] = row * w + Math.Clamp(x0 + 1, 0, w - 1);
                _weight[i] = (byte)Math.Clamp(Math.Round(second * 255), 0, 255);
                // The scanline: brightest in the middle of the machine's row
                var fy = sy - Math.Floor(sy) - 0.5;
                var line = 1 - look.Scanlines * fine * 0.9 * (fy * fy * 4);
                var vig = Math.Pow(Math.Clamp(16 * u * v * (1 - u) * (1 - v), 0, 1), look.Vignette * 0.36);
                _gain[i] = (ushort)Math.Clamp(Math.Round(line * vig * look.Brightness * 256), 0, 65535);
            }
        }
    }

    private static double SmoothStep(double e0, double e1, double x)
    {
        var t = Math.Clamp((x - e0) / (e1 - e0), 0, 1);
        return t * t * (3 - 2 * t);
    }
}

/// <summary>
/// The user's picture tube, kept in a file that the machine window, the editor's CRT Settings and
/// exported apps share: on or off, and the six percentages. The window reads it again when it changes.
/// </summary>
public static class CrtSettings
{
    private sealed record Stored(bool On, int[] Values, string? Frame = null);

    public static string File => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Nova68", "crt.json");

    /// <summary>The look, or null for off; and the values last set (also kept while it is off).</summary>
    public static (CrtFilter.Look? Look, int[] Values) Load()
    {
        try
        {
            if (System.IO.File.Exists(File) &&
                System.Text.Json.JsonSerializer.Deserialize<Stored>(System.IO.File.ReadAllText(File)) is { Values: { Length: 6 } v } s)
                return (s.On ? CrtFilter.Look.FromPercent(v) : null, v);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException)
        {
        }
        return (null, CrtFilter.Looks[0].Percent);
    }

    public static void Save(bool on, int[] values)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(File)!);
            Nova68.Core.SafeFile.WriteAllText(File, System.Text.Json.JsonSerializer.Serialize(new Stored(on, values, LoadFrame())));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
        }
    }

    /// <summary>The monitor round the picture: a built-in one's name, a picture file, or null for none.</summary>
    public static string? LoadFrame()
    {
        try
        {
            if (System.IO.File.Exists(File) && System.Text.Json.JsonSerializer.Deserialize<Stored>(System.IO.File.ReadAllText(File)) is { } s)
                return string.IsNullOrWhiteSpace(s.Frame) ? null : s.Frame;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException)
        {
        }
        return null;
    }

    public static void SaveFrame(string? frame)
    {
        var (look, values) = Load();
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(File)!);
            Nova68.Core.SafeFile.WriteAllText(File, System.Text.Json.JsonSerializer.Serialize(new Stored(look is not null, values, frame)));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
        }
    }

    /// <summary>The line for a Basic program that wants this look.</summary>
    public static string BasicLine(bool on, int[] v) => on ? $"SCREEN CRT 1, {string.Join(", ", v)}" : "SCREEN CRT 0";
}
