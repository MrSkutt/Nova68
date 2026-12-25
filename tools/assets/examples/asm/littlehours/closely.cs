// What the village has in the rest of the year when it is seen closely (Village.Fine): leaves on their twigs, grass, flowers,
// tiles that lie over each other. For make_village.cs, and the Mac's Little Hours
sealed partial class Village
{
    public static bool Leafless;                                                                                                // before the leaves have come, or when they have fallen: a scene of its own, seen closely
    public static string Called => Year.Now.ToString().ToLowerInvariant() + (Leafless ? "-bare" : "");
    // Where the sun stands on the days each is for: spring-bare 5 April, spring 15 May, summer 10 July, autumn 25 September, autumn-bare 5 November
    public static double Declination => !Fine ? new[] { -22.6, 13.0, 22.3, -6.7 }[(int)Year.Now] : (Year.Now, Leafless) switch { (Season.Winter, _) => -22.6, (Season.Spring, true) => 6, (Season.Spring, _) => 18.5, (Season.Summer, _) => 22.3, (Season.Autumn, false) => -1, _ => -15.5 };

    // The ground, and how high the grass may be: worked out once for each unit
    const int GX = -1700, GY = -420, GW = 3401, GH = 1981; float[]? _high, _grass;
    void Survey() { _high = new float[GW * GH]; _grass = new float[GW * GH]; Parallel.For(0, GH, j => { for (var i = 0; i < GW; i++) { double x = GX + i, y = GY + j; var o = j * GW + i; _high[o] = (float)Ground(x, y); double much = 1; if (y < 760 && Math.Abs(x) < 720) { much = Sdf.Step(4, 11, Trodden(x, y)) * Sdf.Step(12, 20, Brook(x, y)) * Sdf.Step(1.05, 1.14, Pond(x, y)); if (Beds(x, y) < 2) much = 0; } much *= Sdf.Step(13, 19, Math.Abs(y - 660)); _grass[o] = (float)much; } }); }
    static double Of(float[] v, double x, double y) { double u = Math.Clamp(x - GX, 0, GW - 1.001), w = Math.Clamp(y - GY, 0, GH - 1.001); int i = (int)u, j = (int)w; double a = u - i, b = w - j; var o = j * GW + i; return (v[o] * (1 - a) + v[o + 1] * a) * (1 - b) + (v[o + GW] * (1 - a) + v[o + GW + 1] * a) * b; }
    double Rough(V p, out double flower)
    {
        flower = 1e9; double grass = Of(_grass!, p.X, p.Y), high = Year.Now == Season.Summer ? 1.5 : Leafless ? 0.8 : 1.2, h = 0; var rye = Math.Abs(p.X - 44) < 90 && Math.Abs(p.Y + 12) < 62 ? Rye(p.X, p.Y) : 9;
        if (rye < 1.5) { var edge = Sdf.Step(1.5, -7, rye) * grass; var u = (p.X - 44) * 0.985 - (p.Y + 12) * 0.17; var row = u / 4.4 - Math.Floor(u / 4.4); if (Year.Now == Season.Summer) return edge * (7.4 + 2.6 * Sdf.Noise(p.X * 2.6, p.Y * 2.6, 3) + 1.4 * Sdf.Noise(p.X * 0.12, p.Y * 0.12, 5) - (row < 0.12 ? 1.8 : 0)); return edge * (Leafless || Year.Now == Season.Spring ? 0.9 * (row < 0.45 ? 0.2 : 1) + 0.5 * Sdf.Noise(p.X * 1.4, p.Y * 1.4, 3) : (row < 0.45 ? 0.3 : 1.5) + 0.8 * Sdf.Noise(p.X * 3.1, p.Y * 3.1, 3)); }
        if (grass < 0.02) return 0.10 * Sdf.Noise(p.X * 1.7, p.Y * 1.7, 3); var far = Math.Clamp(1.4 - (p.Y + 200) / 1500, 0.5, 1); h = grass * high * (0.55 + 0.75 * Sdf.Noise(p.X * 0.13, p.Y * 0.13, 8)) * (0.80 * Sdf.Noise(p.X * 1.7, p.Y * 1.7, 1) + 0.42 * Sdf.Noise(p.X * 4.3, p.Y * 4.3, 2) * far);
        const double g = 4.2; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g); V c = new((ix + 0.3 + 0.4 * Sdf.Hash(ix, iy, 5)) * g, (iy + 0.3 + 0.4 * Sdf.Hash(ix, iy, 6)) * g, 0); var up = high * 0.85 + 0.6 + 0.8 * Sdf.Hash(ix, iy, 14); if (Year.Flower(c, 1 - 0.6 * Under(c)) is not null && grass > 0.6) flower = new V(p.X - c.X, p.Y - c.Y, (p.Z - Of(_high!, c.X, c.Y) - up) * 1.9).Length - 0.52 - 0.30 * Sdf.Hash(ix, iy, 15); return h;
    }
    double Under(V p) { double under = 0; foreach (var (x, y, r) in _crowns) { double dx = p.X - x, dy = p.Y - y; if (dx * dx + dy * dy < r * r * 4.41) under = Math.Max(under, Sdf.Step(r * 2.1, r * 0.5, Math.Sqrt(dx * dx + dy * dy))); } return under; }
    double Turf(V p) { var d = p.Z - Of(_high!, p.X, p.Y); if (d > 12) return (d - 11) * 0.72; var h = Rough(p, out var flower); return Math.Min((d - h) * (h > 2 ? 0.26 : 0.42), flower * 0.7); }
    C Turfed(V p, V n)
    {
        var c = Ground(p, new V(0, 0, 1)); Rough(p, out var flower); if (flower < 0.25) { const double g = 4.2; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g); return Year.Flower(new V((ix + 0.3 + 0.4 * Sdf.Hash(ix, iy, 5)) * g, (iy + 0.3 + 0.4 * Sdf.Hash(ix, iy, 6)) * g, 0), 1) ?? c; }
        double grass = Of(_grass!, p.X, p.Y), deep = p.Z - Of(_high!, p.X, p.Y); if (grass > 0.05 && Year.Left(p, Year.Cover[Year.Key]) < 0.5) c *= 0.72 + 0.34 * Math.Clamp(deep / 1.1, 0, 1.3) + 0.16 * (Sdf.Noise(p.X * 6, p.Y * 6, 4) - 0.5); return c;
    }

    // A tree that has grown: a stem that wanders a little, branches round it, and twigs on them; a birch's hang (kind as below)
    void Grown(List<(V A, V B, double R)> limbs, Random rnd, double x, double y, double z0, double high, double thick, int kind, bool near)
    {
        double R(double most) => (rnd.NextDouble() - 0.5) * 2 * most; var knots = near ? 11 : 7; var first = kind switch { 0 => 0.30, 1 => 0.26, _ => 0.24 }; V at = new(x, y, z0); var turn = rnd.NextDouble() * 6.28; for (var k = 0; k < knots; k++)
        {
            double t0 = k / (double)knots, t1 = (k + 1.0) / knots; var to = new V(x + R(high * 0.016) + (at.X - x), y + R(high * 0.016) + (at.Y - y), z0 + high * (kind == 2 ? 0.78 : 0.96) * t1); limbs.Add((at, to, thick * Math.Pow(1 - t0 * 0.92, kind == 0 ? 0.9 : 1.1))); at = to; if (t1 < first) continue; var u = (t1 - first) / (1 - first); var many = near ? (k % 2 == 0 ? 3 : 2) : 2; for (var j = 0; j < many; j++)
            {
                turn += 2.39996 + R(0.35); var length = high * kind switch { 0 => 0.27 * Math.Pow(Math.Sin(Math.PI * (0.16 + 0.80 * u)), 0.8), 1 => 0.44 * Math.Pow(Math.Sin(Math.PI * (0.24 + 0.74 * u)), 0.7), _ => 0.42 * Math.Pow(Math.Sin(Math.PI * (0.28 + 0.70 * u)), 0.7) } * (0.82 + 0.36 * rnd.NextDouble()); var rise = kind switch { 0 => 0.95, 1 => 0.45 + 0.6 * u, _ => 0.40 + 0.5 * u } + R(0.15); V way = new V(Math.Cos(turn), Math.Sin(turn), rise).Unit(), a = to - new V(0, 0, high / knots * rnd.NextDouble()); var r = Math.Max(0.13, thick * 0.42 * (1 - u * 0.75)); var b = a + way * (length * 0.5); var over = (way + new V(R(0.2), R(0.2), kind == 0 ? -0.75 : -0.1)).Unit(); var c = b + over * (length * 0.5); limbs.Add((a, b, r)); limbs.Add((b, c, r * 0.6)); _tips.Add(c); if (near) _tips.Add(b + over * (length * 0.18));
                for (var i = 0; i < (near ? 4 : 2); i++) { var from = i < (near ? 2 : 1) ? a + (b - a) * (0.55 + 0.35 * rnd.NextDouble()) : b + (c - b) * (0.25 + 0.6 * rnd.NextDouble()); var side = new V(Math.Cos(turn + (i % 2 == 0 ? 1 : -1) * (0.7 + 0.5 * rnd.NextDouble())), Math.Sin(turn + (i % 2 == 0 ? 1 : -1) * (0.7 + 0.5 * rnd.NextDouble())), kind == 0 ? -0.10 + R(0.3) : 0.35 + R(0.4)).Unit(); var m = from + side * (length * 0.26); var e = m + (side + new V(0, 0, kind == 0 ? -1.5 : 0.15)).Unit() * (length * 0.24); limbs.Add((from, m, r * 0.45)); limbs.Add((m, e, r * 0.30)); _tips.Add(e); }
            }
        }
        _tips.Add(at);
    }
    // Leaves: a tuft on each twig (kind: 0 birch, 1 oak or maple, 2 apple)
    readonly List<V> _tips = [];
    void Tufts(double x, double y, double high, double wide, int kind, int seed)
    {
        _crowns.Add((x, y, wide)); var tips = _tips.ToArray(); _tips.Clear(); if (Year.Cold || Leafless || tips.Length == 0) return; var hue = new Random(seed * 7 + 1).NextDouble(); var size = high * (kind switch { 0 => 0.043, 1 => 0.066, _ => 0.066 }) * Math.Pow(125.0 / tips.Length, 0.34) * (Year.Now == Season.Spring ? 0.86 : 1); var z0 = Ground(x, y); var each = tips.Select((q, k) => (At: q + new V(0, 0, kind == 0 ? -size * 0.7 : size * 0.1), R: new V(size, size, size * (kind == 0 ? 1.75 : 0.86)) * (0.78 + 0.44 * Sdf.Hash(k, seed, 3)))).ToArray();
        foreach (var some in each.Chunk(9))
        {
            V lo = new(1e9, 1e9, 1e9), hi = new(-1e9, -1e9, -1e9); foreach (var (at, r) in some) { lo = new(Math.Min(lo.X, at.X - r.X), Math.Min(lo.Y, at.Y - r.Y), Math.Min(lo.Z, at.Z - r.Z)); hi = new(Math.Max(hi.X, at.X + r.X), Math.Max(hi.Y, at.Y + r.Y), Math.Max(hi.Z, at.Z + r.Z)); } var s = Add(lo - new V(1.6, 1.6, 1.6), hi + new V(1.6, 1.6, 1.6), p => { var d = 1e9; foreach (var (at, r) in some) d = Math.Min(d, Sdf.Egg(p, at, r)); if (d > 2.6) return d * 0.7; return (d + (Sdf.Noise(p.X * 0.9, p.Y * 0.9, p.Z * 0.9) - 0.42) * 2.2 + (Sdf.Noise(p.X * 2.3, p.Y * 2.3, p.Z * 2.3) - 0.5) * 2.1) * 0.40; }, (p, n) => Leaves(p, kind, hue)); s.Sways = 1;
        }
    }
    static C Leaves(V p, int kind, double hue)
    {
        var k = Year.Key; var c = Year.Leaf[kind][k]; if (kind == 1 && k is 10 or 11) c = Sdf.Mix(c, k == 10 ? new C(0.78, 0.22, 0.14) : c, hue > 0.55 ? 0.75 : 0); if (kind == 0 && k is 9 or 8) c = Sdf.Mix(c, new C(0.80, 0.68, 0.22), Sdf.Step(0.60, 0.72, Sdf.Noise(p.X * 0.16, p.Y * 0.16, p.Z * 0.16)) * 0.7); if (k == 10) c = Sdf.Mix(c, Year.Autumn[(int)(Sdf.Noise(p.X * 1.4, p.Y * 1.4, p.Z * 1.4) * 4.99)], 0.28); c *= 0.58 + 0.66 * Sdf.Noise(p.X * 2.9, p.Y * 2.9, p.Z * 2.9) + 0.42 * Sdf.Noise(p.X * 0.5, p.Y * 0.5, p.Z * 0.5);
        if (kind != 2) return c; double g = k is 5 or 6 ? 1.3 : 2.4; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g), iz = (int)Math.Floor(p.Z / g); var h = Sdf.Hash(ix, iy, iz); var off = new V(p.X / g - ix - 0.5, p.Y / g - iy - 0.5, p.Z / g - iz - 0.5).Length; if (k == 5 && h > 0.22) return (h > 0.6 ? new C(0.98, 0.92, 0.93) : new C(0.96, 0.78, 0.85)) * (0.8 + 0.25 * h); if (k == 6 && h > 0.72) return new C(0.96, 0.90, 0.91); if (k is 8 or 9 && h > 0.72 && off < 0.46) return new C(0.80, 0.14, 0.11); if (k == 10 && h > 0.88 && off < 0.46) return new C(0.78, 0.17, 0.11); return c;
    }
    // A roof's tiles: each row lies over the one below it
    static double Tiled(V q) { double row = q.Z / 2.3, r = row - Math.Floor(row), across = q.X / 2.1 + (Math.Floor(row) % 2) * 0.5; return 0.42 * (1 - r) + 0.13 * Math.Cos(across * Math.PI * 2); }
}
