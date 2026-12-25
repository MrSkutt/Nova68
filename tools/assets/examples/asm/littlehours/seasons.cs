// The year in Little Hours: what is only there in some of it, and how the colours go through it. For make_village.cs
//
// There is a scene for each season, and in each scene the colours at three of its days (its beginning, its middle, its end):
// the program mixes them by the date. So the snow melts, the leaves come and turn and fall, and one season's end looks like
// the next one's beginning. What a thing's colour is when it is not there is that of what is behind it.
enum Season { Winter, Spring, Summer, Autumn }

static class Year
{
    public static Season Now; [ThreadStatic] public static int When;                                                        // (which of the three days)
    public static int Key => (int)Now * 3 + When; public static bool Cold => Now == Season.Winter;
    //                                                       1 Dec  25 Jan  20 Mar | 21 Mar  30 Apr  25 May | 1 Jun  10 Jul  31 Aug | 1 Sep  10 Oct  10 Nov
    public static readonly double[] Cover =                  [1,     1,      0.62,   0.34,    0,      0,       0,     0,      0,       0,     0,      0];
    public static readonly double[] Leaves =                 [0,     0,      0,      0,       0.5,    1,       1,     1,      1,       1,     1,      0];
    static C H(int rgb) => new((rgb >> 16) / 255.0, (rgb >> 8 & 255) / 255.0, (rgb & 255) / 255.0);
    static C[] All(params int[] rgb) => [.. rgb.Select(H)];
    public static readonly C[] Grass = All(0x6E6238, 0x6E6238, 0x6E6238, 0x645A34, 0x4A5C2C, 0x3E6228, 0x3C6026, 0x3E5828, 0x525A2C, 0x525A2C, 0x585430, 0x4E4C30);
    public static readonly C[] Dry = All(0x806C44, 0x806C44, 0x806C44, 0x74643E, 0x62663A, 0x466A2E, 0x466A2E, 0x5A6A34, 0x786E3A, 0x786E3A, 0x726438, 0x5E5438);
    public static readonly C[] Field = All(0x4A3626, 0x4A3626, 0x4A3626, 0x402E22, 0x42462A, 0x44682A, 0x46682A, 0x787A38, 0xBC8E3C, 0xBC8E3C, 0x8E7444, 0x402E22);
    // (what a leaf is like: a birch, an oak or a maple, an apple tree)
    public static readonly C[][] Leaf =
    [
        All(0x6A8A3A, 0x6A8A3A, 0x6A8A3A, 0x74904A, 0x7E9A46, 0x487636, 0x427034, 0x365E30, 0x4A6430, 0x4E6430, 0xD49E28, 0x966C32),
        All(0x5A7A34, 0x5A7A34, 0x5A7A34, 0x868042, 0x868E44, 0x38662E, 0x34602C, 0x2C5028, 0x3A542A, 0x40542A, 0xC45E24, 0x744A2A),
        All(0x5A7A34, 0x5A7A34, 0x5A7A34, 0x74884A, 0x869858, 0x406C36, 0x3C6832, 0x345A2E, 0x445C2E, 0x485C2E, 0xA08432, 0x7C6036),
    ];
    public static readonly C[] Autumn = All(0xE2B02E, 0xD87A28, 0xC2502A, 0xB88A34, 0x9A5A2C);
    // Flowers by the day: how many, and which
    static readonly C White = new(0.97, 0.96, 0.92); static readonly (double Many, C[] Which)[] Blossom =
    [
        (0, []), (0, []), (0, []), (0.10, All(0xF2D23A, 0xF2D23A, 0x9AA8F0)), (0.42, [White, White, H(0x7E8CF0), H(0xF2D23A)]), (0.50, [H(0xF6D028), H(0xF6D028), White, H(0xF6D028)]),
        (0.50, [H(0xF6D028), White, H(0xF6D028), H(0xE48AC0)]), (0.62, [White, H(0xE070B0), H(0x6A78E8), H(0xF2D23A), White, H(0xE23A2A)]), (0.22, [H(0xB47AD0), H(0xE8C23A), White]), (0.18, [H(0xB47AD0), H(0xE8C23A), White]), (0.03, [H(0xB47AD0)]), (0, []),
    ];
    public static C? Flower(V p, double much)
    {
        var (many, which) = Blossom[Key]; if (many == 0) return null; const double g = 4.2; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g); var h = Sdf.Hash(ix, iy, 71); var patch = Sdf.Step(0.48, 0.64, Sdf.Fbm(p + new V(500, 90, 0), 0.014)); if (h > many * much * (0.02 + 0.46 * patch)) return null;
        double u = p.X - (ix + 0.3 + 0.4 * Sdf.Hash(ix, iy, 5)) * g, v = p.Y - (iy + 0.3 + 0.4 * Sdf.Hash(ix, iy, 6)) * g; return u * u + v * v * 0.5 < 1.5 ? which[(int)(Sdf.Hash(ix / 9, iy / 9, 8) * 1.7 * which.Length + Sdf.Hash(ix, iy, 7) * which.Length) % which.Length] : null;
    }
    // How much snow still lies at a place, where so much of all is left
    public static double Left(V p, double cover) { if (cover >= 1) return 1; if (cover <= 0) return 0; var from = 0.5 + (0.5 - cover) * 0.52; return Sdf.Step(from - 0.05, from + 0.05, Sdf.Fbm(p + new V(31, 77, 5), 0.013) * 0.52 + Sdf.Fbm(new V(p.X * 0.5, p.Y, p.Z), 0.055) * 0.30 + Sdf.Noise(p.X * 0.30, p.Y * 0.42, 9) * 0.18); }
}

sealed partial class Village
{
    readonly Dictionary<string, C> _roofs = new() { ["shop"] = new(0.27, 0.29, 0.33), ["school"] = new(0.29, 0.30, 0.33), ["hill"] = new(0.33, 0.26, 0.22), ["station"] = new(0.30, 0.34, 0.32), ["sauna"] = new(0.30, 0.38, 0.20) }; static readonly C Clay = new(0.47, 0.21, 0.14);
    readonly List<(double X, double Y, double R)> _crowns = [];                                                             // (where leaves fall)

    // A roof: its tiles in rows, and the snow that is left on it
    static C Roof(V p, V n, V q, C tile) { if (n.Z <= 0.2) return Year.Cold ? Snow * 0.86 : Timber * 0.8; var snow = Snow * (0.97 + 0.05 * Sdf.Noise(p.X * 0.2, p.Y * 0.2, 1)); var cover = Year.Cover[Year.Key]; var left = cover >= 1 ? 1 : cover < 0.5 ? 0 : Sdf.Step(-0.08, 0.10, 0.34 + (Sdf.Fbm(p * 1.4, 0.05) - 0.5) * 1.5 + (q.Z - 46) * -0.012); if (left >= 1) return snow; double row = q.Z / 2.3, r = row - Math.Floor(row), across = q.X / 2.1 + (Math.Floor(row) % 2) * 0.5, a = across - Math.Floor(across); var c = tile * ((0.80 + 0.28 * r) * (a < 0.16 ? 0.88 : 1) * (0.86 + 0.30 * Sdf.Hash((int)Math.Floor(across), (int)Math.Floor(row), 3) * 0.6 + 0.16 * Sdf.Noise(q.X * 0.08, q.Z * 0.08, 6))); return Sdf.Mix(c, snow, left); }
    static C Bare(C bare, V p) => Sdf.Mix(bare, Snow, Year.Left(p, Year.Cover[Year.Key]));

    // ── The ground without all its snow ──
    static double Rye(double x, double y) { double u = (x - 44) * 0.985 - (y + 12) * 0.17, v = (x - 44) * 0.17 + (y + 12) * 0.985; return Math.Max(Math.Abs(u) - 74, Math.Abs(v) - 40) + (Sdf.Noise(x * 0.08, y * 0.08, 12) - 0.5) * 5; }
    static double Beds(double x, double y) => Math.Max(Math.Abs(x + 262) - 16, Math.Abs(y - 392) - 26);
    C Meadow(V p)
    {
        var k = Year.Key; double big = Sdf.Fbm(p, 0.007), small = Sdf.Fbm(p + new V(11, 3, 0), 0.10), tuft = Sdf.Noise(p.X * 0.8, p.Y * 0.42, 3); var c = Year.Grass[k] * (0.60 + 0.42 * big + 0.42 * small + 0.12 * tuft); c = Sdf.Mix(c, Year.Dry[k] * (0.8 + 0.4 * small), Sdf.Step(0.46, 0.64, Sdf.Fbm(p + new V(200, 70, 0), 0.015)) * 0.7);
        double under = 0; foreach (var (x, y, r) in _crowns) { double q = Math.Sqrt((p.X - x) * (p.X - x) + (p.Y - y) * (p.Y - y)); if (q < r * 2.1) under = Math.Max(under, Sdf.Step(r * 2.1, r * 0.5, q)); }
        if (Year.Flower(p, 1 - 0.6 * under) is { } f) c = f * 0.95; if (Year.Now == Season.Autumn && Year.When > 0) { const double g = 2.6; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g); var h = Sdf.Hash(ix, iy, 33); if (h < 0.03 + 0.80 * under && (!Fine || Fallen(p, ix, iy, g))) c = Sdf.Mix(c, Year.Autumn[(int)(Sdf.Hash(ix, iy, 34) * Year.Autumn.Length)] * (Year.When == 1 ? 0.95 : 0.62), 0.85); }
        var rye = Rye(p.X, p.Y); if (rye < 0) { double u = (p.X - 44) * 0.985 - (p.Y + 12) * 0.17, r = u / 4.4 - Math.Floor(u / 4.4), low = k is 3 or 4 or 5 or 10 or 11 ? 0.74 : 0.90; c = Year.Field[k] * (0.82 + 0.34 * Sdf.Noise(p.X * 0.6, p.Y * 0.2, 4)) * (r < 0.45 ? low : 1); if (k is 4) c = r < 0.45 ? new C(0.33, 0.23, 0.15) : c; }
        var bed = Beds(p.X, p.Y); if (bed < 0) { double r = p.X / 7.6 - Math.Floor(p.X / 7.6); var earth = new C(0.30, 0.21, 0.14) * (0.8 + 0.4 * small); c = r < 0.42 && k is >= 5 and <= 10 ? new C(0.27, 0.46, 0.15) * (0.7 + 0.6 * tuft) : earth; }
        return c;
    }
    static bool Fallen(V p, int ix, int iy, double g) { double a = Sdf.Hash(ix, iy, 35) * 6.28, u = p.X - (ix + 0.28 + 0.44 * Sdf.Hash(ix, iy, 36)) * g, v = p.Y - (iy + 0.28 + 0.44 * Sdf.Hash(ix, iy, 37)) * g, s = u * Math.Cos(a) + v * Math.Sin(a), t = -u * Math.Sin(a) + v * Math.Cos(a); return s * s / 1.1 + t * t / 0.42 < 1; }
    C Ground(V p, V n)
    {
        var cover = Year.Cover[Year.Key]; double left = Year.Left(p, cover), way = Trodden(p.X, p.Y); var rail = Math.Abs(p.Y - 660);
        C w = new(0, 0, 0), g = w; if (left > 0) { w = Snow * (0.95 + 0.07 * Sdf.Noise(p.X * 0.08, p.Y * 0.08, 2)); w = Sdf.Mix(w, new C(0.70, 0.70, 0.72) * (0.86 + 0.24 * Sdf.Noise(p.X * 0.35, p.Y * 0.35, 6)), Sdf.Step(9, 4, way) * 0.75); }
        if (left < 1 || cover < 1) { g = Meadow(p); double pond = Pond(p.X, p.Y), brook = Brook(p.X, p.Y); g = Sdf.Mix(g, new C(0.50, 0.42, 0.30) * (0.8 + 0.4 * Sdf.Fbm(p, 0.12)), Math.Max(Sdf.Step(1.13, 1.03, pond), Sdf.Step(15, 10, brook)) * 0.85); var gravel = new C(0.60, 0.51, 0.38) * (0.80 + 0.36 * Sdf.Noise(p.X * 0.35, p.Y * 0.35, 6)) * (cover > 0 ? 0.76 : 1); g = Sdf.Mix(g, gravel, Sdf.Step(8, 3.5, way) * 0.92); if (cover > 0) left *= 1 - Sdf.Step(12, 3, way) * 0.85; }
        var c = Sdf.Mix(g, w, left); if (rail < 13) { if (left < 1) c = Sdf.Mix(c, new C(0.46, 0.42, 0.38) * (0.8 + 0.4 * Sdf.Noise(p.X * 0.6, p.Y * 0.6, 2)), 0.9 * (1 - left)); c = Sdf.Mix(c, new C(0.44, 0.40, 0.38) * (Year.Cold ? 1 : 0.62), Math.Abs(p.X / 9 - Math.Round(p.X / 9)) < 0.2 && rail < 10 ? 0.6 : 0.25); if (Math.Abs(rail - 6) < 1.1) c = Year.Cold ? new C(0.34, 0.32, 0.33) : new C(0.56, 0.48, 0.44); } return c;
    }

    // ── Water ── what the ground is where it is open: it is a mirror, a little restless
    public static bool Water(V p) => !Year.Cold && (Pond(p.X, p.Y) < 1.02 && p.Z < -3.5 || Brook(p.X, p.Y) < 9 && p.Z < -4) && Lily(p) is null;
    public static V Waves(V p) { double s = Brook(p.X, p.Y) < 12 ? 0.05 : 0.016, a = Sdf.Noise(p.X * 0.16, p.Y * 0.5, 21) - 0.5, b = Sdf.Noise(p.X * 0.12, p.Y * 0.42, 22) - 0.5; return new V(a * s, b * s * 2.2, 1).Unit(); }
    static readonly (double X, double Y, double R)[] Lilies = [(-262, -52, 5), (-250, -46, 4), (-256, -62, 4.4), (-240, -60, 5), (-272, -40, 3.6), (-230, -72, 4), (-244, -76, 4.6), (-86, -88, 4.4), (-98, -94, 5), (-76, -98, 3.8), (-110, -86, 3.6)];
    static C? Lily(V p) { if (Year.Key is < 5 or > 10) return null; foreach (var (x, y, r) in Lilies) { double u = p.X - x, v = p.Y - y, q = Math.Sqrt(u * u + v * v); if (q > r || Math.Abs(Math.Atan2(v, u) - 0.6) < 0.22) continue; if (Fine) { var a = Math.Atan2(v, u); if (Year.Key is 7 or 8 or 6 && x % 3 != 0) { if (q < 0.45) return new C(0.96, 0.76, 0.24); if (q < 1.75 * (0.74 + 0.26 * Math.Abs(Math.Cos(a * 4)))) return new C(0.97, 0.88 + 0.08 * (q / 1.8), 0.93) * (0.86 + 0.14 * Math.Cos(a * 8)); } return new C(0.22, 0.43, 0.19) * (0.82 + 0.06 * q + 0.06 * Math.Cos(a * 14)); } return Year.Key is 7 or 8 && q < 1.9 && x % 3 != 0 ? new C(0.97, 0.90, 0.94) : new C(0.24, 0.46, 0.20) * (0.8 + 0.06 * q); } return null; }

    // ── Trees with leaves ── (kind: 0 birch, 1 oak or maple, 2 apple)
    void Limbs(double x, double y, double high, double thick, int levels, int seed, C bark, int kind)
    {
        var z0 = Ground(x, y) - 1; var rnd = new Random(seed); var limbs = new List<(V A, V B, double R)>(); void Grow(V a, V way, double l, double r, int left) { var b = a + way * l; limbs.Add((a, b, r)); if (left == 0) return; for (var k = 0; k < 3; k++) { var side = new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() * 0.3 - 0.05) * 1.7; Grow(a + way * (l * (0.62 + 0.19 * k)), (way + side * 0.9).Unit(), l * (0.5 + rnd.NextDouble() * 0.16), r * 0.52, left - 1); } } if (Fine) Grown(limbs, rnd, x, y, z0, high, thick, kind, levels > 3); else Grow(new V(x, y, z0), new V(0.04, 0, 1).Unit(), high * 0.54, thick, levels);
        foreach (var group in limbs.Chunk(14)) { V l1 = new(1e9, 1e9, 1e9), h1 = new(-1e9, -1e9, -1e9); foreach (var (a, b, r) in group) foreach (var q in new[] { a, b }) { l1 = new(Math.Min(l1.X, q.X - r), Math.Min(l1.Y, q.Y - r), Math.Min(l1.Z, q.Z)); h1 = new(Math.Max(h1.X, q.X + r), Math.Max(h1.Y, q.Y + r), Math.Max(h1.Z, q.Z)); } Add(l1 - new V(1, 1, 1), h1 + new V(1, 1, 1), p => { var d = 1e9; foreach (var (a, b, r) in group) d = Math.Min(d, Sdf.Capsule(p, a, b, Math.Max(Fine ? 0.12 : 0.32, r))); return d; }, (p, n) => Snowy(p, n, (Fine && kind == 0 && new V(p.X - x, p.Y - y, 0).Length > high * 0.035 + thick ? new C(0.40, 0.31, 0.30) : bark) * (0.8 + 0.4 * Sdf.Noise(p.X * 0.4, p.Y * 0.4, p.Z * 0.2)), 0.62)); }
    }
    void Crown(double x, double y, double high, double wide, int kind, int seed)
    {
        _crowns.Add((x, y, wide)); if (Year.Cold) return; var z0 = Ground(x, y); var rnd = new Random(seed * 7 + 1); var balls = new List<(V At, double R)>(); double zc = z0 + high * (kind == 2 ? 0.64 : 0.62), zr = high * (kind == 2 ? 0.30 : 0.36); var many = kind == 0 ? 15 : 12; for (var k = 0; k < many; k++) { double t = (k + 0.5) / many, a = k * 2.39996 + seed, up = 1 - 2 * t, q = Math.Sqrt(1 - up * up) * (0.50 + 0.22 * rnd.NextDouble()); balls.Add((new V(x + Math.Cos(a) * q * wide, y + Math.Sin(a) * q * wide, zc + up * zr * 0.72), wide * (kind == 0 ? 0.36 : 0.46) * (0.8 + 0.4 * rnd.NextDouble()))); }
        double most = wide * 1.35 + 3; var hue = rnd.NextDouble(); var s = Add(new V(x - most, y - most, zc - zr * 1.3 - 4), new V(x + most, y + most, zc + zr * 1.3 + 4), p => { var d = 1e9; foreach (var (at, r) in balls) d = Math.Min(d, kind == 0 ? Sdf.Egg(p, at, new V(r, r, r * 1.35)) : Sdf.Ball(p, at, r)); if (d > 6) return d * 0.8; var holes = (Sdf.Noise(p.X * 0.42, p.Y * 0.42, p.Z * 0.42) - 0.5) * (kind == 0 ? 7.5 : 5.0) + (Sdf.Noise(p.X * 1.1, p.Y * 1.1, p.Z * 1.1) - 0.5) * 2.4; return (d + holes) * 0.42; }, (p, n) =>
        {
            var k = Year.Key; var c = Year.Leaf[kind][k]; if (kind == 1 && k is 10 or 11) c = Sdf.Mix(c, k == 10 ? new C(0.78, 0.22, 0.14) : c, hue > 0.55 ? 0.75 : 0); if (kind == 0 && k is 9 or 8) c = Sdf.Mix(c, new C(0.80, 0.68, 0.22), Sdf.Step(0.60, 0.72, Sdf.Noise(p.X * 0.12, p.Y * 0.12, p.Z * 0.12)) * 0.7); c *= 0.62 + 0.75 * Sdf.Noise(p.X * 0.55, p.Y * 0.55, p.Z * 0.55);
            if (kind == 2) { double g = 3.4; int ix = (int)Math.Floor(p.X / g), iy = (int)Math.Floor(p.Y / g), iz = (int)Math.Floor(p.Z / g); var h = Sdf.Hash(ix, iy, iz); if (k == 5) c = Sdf.Mix(c, h > 0.5 ? new C(0.98, 0.90, 0.92) : new C(0.96, 0.74, 0.82), 0.85); if (k == 6) c = Sdf.Mix(c, new C(0.96, 0.88, 0.90), h > 0.6 ? 0.8 : 0); if (k is 8 or 9 && h > 0.80) c = new C(0.84, 0.16, 0.12); if (k == 10 && h > 0.90) c = new C(0.80, 0.18, 0.12); } return c;
        }); s.There = [.. Enumerable.Range(0, 3).Select(w => Year.Leaves[(int)Year.Now * 3 + w] > 0)];
    }
    void Leafy(double x, double y, double high, int kind, int seed, bool near = true) { Limbs(x, y, high * 0.95, high * (kind == 1 ? 0.040 : 0.026), near ? 4 : 2, seed, kind == 0 ? White * 0.86 : new C(0.34, 0.27, 0.22), kind); if (Fine) Tufts(x, y, high, high * (kind switch { 0 => 0.24, 1 => 0.40, _ => 0.46 }), kind, seed); else Crown(x, y, high, high * (kind switch { 0 => 0.24, 1 => 0.40, _ => 0.46 }), kind, seed); }
    // Bushes by the houses, and what flowers on them
    void Bush(double x, double y, double r, int seed, C bloom, int from, int to)
    {
        if (Year.Cold) return; var z = Ground(x, y); Add(new V(x - r * 1.5, y - r * 1.4, z - 2), new V(x + r * 1.5, y + r * 1.4, z + r * 1.7), p => Fine ? (Sdf.Egg(p, new V(x, y, z + r * 0.6), new V(r * 1.1, r * 0.95, r * 0.86)) + (Sdf.Noise(p.X * 0.6, p.Y * 0.6, p.Z * 0.6 + seed) - 0.5) * 3.0 + (Sdf.Noise(p.X * 2.2, p.Y * 2.2, p.Z * 2.2) - 0.5) * 1.8) * 0.42 : (Sdf.Egg(p, new V(x, y, z + r * 0.6), new V(r * 1.15, r, r * 0.9)) + (Sdf.Noise(p.X * 0.5, p.Y * 0.5, p.Z * 0.5 + seed) - 0.5) * 3.4) * 0.5, (p, n) => { var k = Year.Key; var c = (k == 3 ? new C(0.42, 0.34, 0.24) : k == 11 ? new C(0.40, 0.30, 0.20) : Year.Leaf[1][k == 10 ? 8 : k]) * (0.62 + 0.7 * Sdf.Noise(p.X * 0.6, p.Y * 0.6, p.Z * 0.6)); if (k == 10) c = Sdf.Mix(c, new C(0.70, 0.24, 0.16), 0.55); double g = Fine ? 1.5 : 2.5; return k >= from && k <= to && Sdf.Hash((int)Math.Floor(p.X / g), (int)Math.Floor(p.Y / g + 0.4), (int)Math.Floor(p.Z / g)) > 0.52 ? bloom * (0.85 + 0.2 * Sdf.Noise(p.X, p.Y, p.Z)) : c; });
    }

    // ── What stands in the middle of the square, when it is not the Christmas tree ──
    void Middle(double x, double y)
    {
        var z = Ground(x, y) - 1; var called = Name("tree"); var id = _ids["tree"] = Light("tree"); if (Year.Now == Season.Spring)
        {
            // a young birch, with feathers in it for Easter, and then its own leaves
            var from = Solids.Count; var rnd = new Random(5); var tips = new List<V>(); var limbs = new List<(V A, V B, double R)>(); void Grow(V a, V way, double l, double r, int left) { var b = a + way * l; limbs.Add((a, b, r)); if (left == 0) { tips.Add(b); return; } for (var k = 0; k < 3; k++) { var side = new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() * 0.3 + 0.05) * 1.5; Grow(a + way * (l * (0.5 + 0.25 * k)), (way + side).Unit(), l * 0.56, r * 0.55, left - 1); } } Grow(new V(x, y, z), new V(0, 0, 1), 42, 1.5, 3); C[] feathers = [new(0.96, 0.80, 0.16), new(0.90, 0.26, 0.42), new(0.34, 0.70, 0.30), new(0.96, 0.52, 0.14), new(0.42, 0.42, 0.86)];
            foreach (var group in limbs.Chunk(14)) Add(new V(x - 34, y - 34, z - 1), new V(x + 34, y + 34, z + 80), p => { var d = 1e9; foreach (var (a, b, r) in group) d = Math.Min(d, Sdf.Capsule(p, a, b, Math.Max(0.4, r))); return d; }, (p, n) => p.Z < z + 30 ? White * 0.86 : new C(0.42, 0.32, 0.28)); foreach (var (group, k0) in tips.Chunk(9).Select((g, k) => (g, k))) { V l1 = new(1e9, 1e9, 1e9), h1 = new(-1e9, -1e9, -1e9); foreach (var q in group) { l1 = new(Math.Min(l1.X, q.X), Math.Min(l1.Y, q.Y), Math.Min(l1.Z, q.Z)); h1 = new(Math.Max(h1.X, q.X), Math.Max(h1.Y, q.Y), Math.Max(h1.Z, q.Z)); } int Nearest(V p) { var b = 0; for (var k = 1; k < group.Length; k++) if ((p - group[k]).Length < (p - group[b]).Length) b = k; return b; } Add(l1 - new V(5, 5, 5), h1 + new V(5, 5, 5), p => { var d = 1e9; foreach (var q in group) d = Math.Min(d, Sdf.Egg(p, q, Fine ? new V(1.5, 1.5, 3.0) : new V(2.2, 2.2, 3.4))); return (d + (Fine ? (Sdf.Noise(p.X * 2.4, p.Y * 2.4, p.Z * 1.2) - 0.5) * 1.5 : (Sdf.Noise(p.X, p.Y, p.Z) - 0.5) * 1.6)) * 0.6; }, (p, n) => Year.When == 2 ? Year.Leaf[0][5] * (0.7 + 0.6 * Sdf.Noise(p.X * 0.6, p.Y * 0.6, p.Z * 0.6)) : feathers[(Nearest(p) + k0 * 2) % 5]); }
            for (var k = from; k < Solids.Count; k++) Solids[k].Name = called;
        }
        else if (Year.Now == Season.Summer)
        {
            // the maypole: leaves all the way up, its arms, two rings and a ribbon
            const double h = 104; Add(new V(x - 34, y - 6, z - 1), new V(x + 34, y + 6, z + h + 10), p => { var q = new V(p.X - x, p.Y - y, p.Z - z); var d = Sdf.Capsule(q, new V(0, 0, 0), new V(0, 0, h), 2.0); d = Math.Min(d, Sdf.Capsule(q, new V(-25, 0, h - 22), new V(25, 0, h - 22), 1.7)); foreach (var s in new[] { -1, 1 }) { var r = new V(q.X - s * 23, 0, q.Z - h + 37); d = Math.Min(d, new V(r.Length - 9.5, q.Y, 0).Length - 1.9); } d = Math.Min(d, Sdf.Ball(q, new V(0, 0, h + 3), 3.4)); return (d + (Sdf.Noise(p.X * 0.9, p.Y * 0.9, p.Z * 0.9) - 0.5) * 2.0) * 0.6; }, (p, n) =>
            {
                var q = new V(p.X - x, p.Y - y, p.Z - z); if (q.Z > h + 0.5) return new C(0.95, 0.80, 0.24); var c = Sdf.Mix(new C(0.24, 0.50, 0.16), new C(0.50, 0.42, 0.18), Year.When == 2 ? 0.75 : 0) * (0.7 + 0.6 * Sdf.Noise(p.X * 0.7, p.Y * 0.7, p.Z * 0.7)); var g = Sdf.Hash((int)Math.Floor(p.X / 2.2), (int)Math.Floor(p.Z / 2.2), 4); if (g > 0.80 && Year.When < 2) return g > 0.93 ? new C(0.90, 0.40, 0.60) : g > 0.86 ? new C(0.96, 0.82, 0.24) : White; return q.Z < 14 && Math.Abs(q.X) < 4 ? Timber : c;
            }).Name = called;
        }
        else
        {
            // Gustav's pumpkin, and some smaller ones; with a light in it when it gets dark
            (double X, double Y, double R)[] all = [(0, 0, 17), (-25, -9, 7.5), (22, -13, 6.6), (30, 2, 5.4), (-34, 5, 5.2), (9, -20, 4.4), (-12, -19, 4.8)]; double Pumpkin(V q, double r) { var a = Math.Atan2(q.Y, q.X); return Sdf.Egg(q, new V(0, 0, r * 0.76), new V(r, r, r * 0.80)) + Math.Abs(Math.Sin(a * 5)) * r * -0.055 + r * 0.03; } double Stalk(V q, double r) => Sdf.Capsule(q, new V(0, 0, r * 1.45), new V(r * 0.16, 0, r * 1.85), r * 0.11); (double D, int K) Which(V p) { var best = (1e9, 0); for (var k = 0; k < all.Length; k++) { var q = new V(p.X - x - all[k].X, p.Y - y - all[k].Y, p.Z - Ground(x + all[k].X, y + all[k].Y)); var d = Math.Min(Pumpkin(q, all[k].R), Stalk(q, all[k].R)); if (d < best.Item1) best = (d, k); } return best; }
            int Face(V p) { var (_, k) = Which(p); if (k > 2) return 0; double r = all[k].R, u = (p.X - x - all[k].X) / r, v = (p.Z - Ground(x + all[k].X, y + all[k].Y)) / r - 0.80; if (p.Y > y + all[k].Y) return 0; foreach (var s in new[] { -1, 1 }) if (v > 0.10 && v < 0.42 - Math.Abs(u - s * 0.36) * 1.6) return 1; var mouth = v + 0.26 - u * u * 0.5; return Math.Abs(u) < 0.60 && Math.Abs(mouth) < 0.10 && !(Math.Abs(u - 0.2) < 0.08 && mouth > 0) ? 1 : 0; }
            var s1 = Add(new V(x - 42, y - 27, z - 3), new V(x + 38, y + 19, z + 38), p => Which(p).D * 0.85, (p, n) => { var (_, k) = Which(p); double r = all[k].R; var q = new V(p.X - x - all[k].X, p.Y - y - all[k].Y, p.Z - Ground(x + all[k].X, y + all[k].Y)); if (Stalk(q, r) < 0.3) return new C(0.38, 0.40, 0.18); if (Face(p) != 0) return Year.When == 0 ? new C(0.90, 0.46, 0.12) : new C(1.0, 0.72, 0.28); return new C(0.92, 0.46, 0.11) * (0.78 + 0.22 * Math.Abs(Math.Sin(Math.Atan2(q.Y, q.X) * 5)) + 0.12 * (k % 3 - 1)); }); s1.Glow = (p, _) => Face(p) != 0 ? id : 0; s1.Name = called; Shines.Add(new Shine(id, new V(x, y - 27, z + 14), 420, new V(0, -1, -0.15).Unit(), 130)); Shines.Add(new Shine(id, new V(x, y - 14, z + 36), 160, null, 80));
        }
    }

    // ── What else there is when there is no snow ──
    void Others()
    {
        Boat(-96, -14, 152); (double X, double Y)[] reeds = [(-318, -40), (-306, -84), (-322, -60), (-292, -104), (-268, -114), (-36, -104), (-22, -84), (-60, -120), (-212, 22), (-232, 16)]; foreach (var (x, y) in reeds) Reeds(x, y);
        C lilac = new(0.68, 0.46, 0.80), rose = new(0.88, 0.32, 0.42), white = new(0.96, 0.94, 0.90), blue = new(0.46, 0.50, 0.86), yellow = new(0.96, 0.80, 0.24); Bush(402, 452, 13, 1, lilac, 5, 6); Bush(482, 446, 9, 2, lilac, 5, 6); Bush(-138, 236, 8, 3, rose, 6, 9); Bush(-48, 240, 7, 4, rose, 6, 9); Bush(-262, 306, 8, 5, white, 6, 7); Bush(-206, 304, 7, 6, blue, 7, 9); Bush(-404, 344, 8, 7, yellow, 4, 5); Bush(-336, 356, 7, 8, rose, 6, 8); Bush(-30, 408, 8, 9, blue, 6, 9); Bush(42, 402, 8, 10, white, 6, 8); Bush(246, 380, 10, 11, lilac, 5, 6); Bush(128, 274, 7, 12, rose, 6, 9); Bush(224, 268, 7, 13, white, 6, 8); Bush(312, 110, 8, 14, rose, 6, 9); Bush(398, 90, 9, 15, blue, 6, 9);
        if (Year.Now is Season.Spring or Season.Summer) Laundry(56, 446, 110, 462);
        if (Year.Now == Season.Autumn) { foreach (var (x, y, k) in new[] { (-262.0, 372.0, 0), (-268, 384, 1), (-258, 394, 2), (-266, 406, 3), (-254, 410, 4), (-272, 396, 5) }) { var z = Ground(x, y); double r = 3.6 + k % 3; Add(new V(x - r - 1, y - r - 1, z - 1), new V(x + r + 1, y + r + 1, z + r * 2), p => Sdf.Egg(p, new V(x, y, z + r * 0.7), new V(r, r, r * 0.8)) * 0.9, (p, n) => new C(0.92, 0.46, 0.11) * (0.8 + 0.25 * Math.Abs(Math.Sin(Math.Atan2(p.Y - y, p.X - x) * 5)))); } foreach (var (x, y, r) in new[] { (268.0, 340.0, 9.0), (-130, 116, 8), (236, 104, 9), (-296, 262, 8) }) { var z = Ground(x, y); var s = Add(new V(x - r * 1.6, y - r * 1.4, z - 1), new V(x + r * 1.6, y + r * 1.4, z + r), p => (Sdf.Egg(p, new V(x, y, z), new V(r * 1.3, r, r * 0.62)) + (Sdf.Noise(p.X * 0.8, p.Y * 0.8, p.Z * 0.8) - 0.5) * 1.6) * 0.6, (p, n) => Year.Autumn[(int)(Sdf.Hash((int)Math.Floor(p.X / 1.8), (int)Math.Floor(p.Y / 1.8), (int)Math.Floor(p.Z / 1.8)) * 5)] * (Year.When == 2 ? 0.66 : 0.95)); s.There = Fine ? [true, true, true] : [false, true, true]; } if (!(Fine && Leafless)) for (var k = 0; k < 7; k++) Stook(-8 + k % 4 * 34 + k / 4 * 16, -30 + k / 4 * 34 - k % 4 * 5); }
    }
    void Stook(double x, double y) { var z = Ground(x, y); Add(new V(x - 7, y - 7, z - 1), new V(x + 7, y + 7, z + 17), p => { double q = Math.Sqrt((p.X - x) * (p.X - x) + (p.Y - y) * (p.Y - y)), t = (p.Z - z) / 15; return (Math.Max(q - 5.4 * (1 - t * 0.78) - (t > 0.78 ? (t - 0.78) * 14 : 0), p.Z - z - 15) + (Sdf.Noise(p.X * 1.2, p.Y * 1.2, p.Z * 0.2) - 0.5) * 1.6) * 0.6; }, (p, n) => new C(0.80, 0.64, 0.30) * (0.7 + 0.5 * Sdf.Noise(p.X * 1.4, p.Y * 1.4, p.Z * 0.2))).There = Fine ? [true, true, true] : [false, true, false]; }
    void Reeds(double x, double y) { var z = -6.0; var rnd = new Random((int)(x * 3 + y)); var all = Enumerable.Range(0, Fine ? 46 : 16).Select(_ => (At: new V(x + (rnd.NextDouble() - 0.5) * 18, y + (rnd.NextDouble() - 0.5) * 11, z), High: 12 + rnd.NextDouble() * 9, Lean: (rnd.NextDouble() - 0.5) * 4, Tail: rnd.NextDouble() > 0.6)).ToArray(); Add(new V(x - 13, y - 9, z - 1), new V(x + 13, y + 9, z + 25), p => { var d = 1e9; foreach (var (at, h, l, tail) in all) { d = Math.Min(d, Sdf.Capsule(p, at, at + new V(l, 0, h), Fine ? 0.17 : 0.42)); if (tail) d = Math.Min(d, Sdf.Capsule(p, at + new V(l * 0.86, 0, h * 0.86), at + new V(l, 0, h), Fine ? 0.55 : 0.95)); } return d * 0.9; }, (p, n) => { foreach (var (at, h, l, tail) in all) if (tail && Sdf.Capsule(p, at + new V(l * 0.86, 0, h * 0.86), at + new V(l, 0, h), 0.95) < 0.3) return new C(0.36, 0.22, 0.13); return Year.Key switch { 3 or 4 or 11 => new C(0.70, 0.60, 0.38), 10 => new C(0.66, 0.58, 0.28), 8 or 9 => new C(0.46, 0.52, 0.22), _ => new C(0.32, 0.52, 0.20) }; }); }
    void Boat(double x, double y, double turn) { double z = -6, a = turn * Math.PI / 180, ca = Math.Cos(a), sa = Math.Sin(a); V Q(V p) => new((p.X - x) * ca + (p.Y - y) * sa, -(p.X - x) * sa + (p.Y - y) * ca, p.Z - z); Add(new V(x - 24, y - 24, z - 1), new V(x + 24, y + 24, z + 10), p => { var q = Q(p); double t = Math.Clamp(q.X / 20, -1, 1), half = 7.4 * (1 - Math.Pow(Math.Abs(t), t > 0 ? 2.2 : 5)), top = 5.4 + t * t * 2.2; double hull = Math.Max(Math.Max(Math.Abs(q.Y) - half * (0.7 + 0.3 * Math.Clamp(q.Z / 5, 0, 1)), Math.Abs(q.X) - 20), Math.Max(q.Z - top, -q.Z)); double hollow = Math.Max(Math.Max(Math.Abs(q.Y) - half + 1.2, Math.Abs(q.X) - 18.6), 1.6 - q.Z); var d = Math.Max(hull, -hollow); foreach (var s in new[] { -8.0, 5 }) d = Math.Min(d, Math.Max(Sdf.Box(q, new V(s, 0, 4.4), new V(1.8, 7, 0.5), 0.2), Math.Abs(q.Y) - half)); return d * 0.6; }, (p, n) => { var q = Q(p); return Math.Abs(q.Y) > 0 && n.Z < 0.5 && q.Z > 3.8 && q.Z < 5.2 ? new C(0.88, 0.86, 0.80) : n.Z > 0.5 || q.Z > 4 ? new C(0.66, 0.50, 0.32) : new C(0.20, 0.40, 0.50); }); }
    void Laundry(double x0, double y0, double x1, double y1)
    {
        double z0 = Ground(x0, y0), z1 = Ground(x1, y1), l = Math.Sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)), dx = (x1 - x0) / l, dy = (y1 - y0) / l; C[] all = [White, new(0.70, 0.20, 0.18), new(0.44, 0.58, 0.80), White, new(0.92, 0.78, 0.40)]; Add(new V(x0 - 3, y0 - 3, Math.Min(z0, z1) - 2), new V(x1 + 3, y1 + 3, Math.Max(z0, z1) + 25), p => { double t = (p.X - x0) * dx + (p.Y - y0) * dy, side = -(p.X - x0) * dy + (p.Y - y0) * dx, line = z0 + (z1 - z0) * Math.Clamp(t / l, 0, 1) + 22 - 3.0 * Math.Sin(Math.Clamp(t / l, 0, 1) * Math.PI); var d = Math.Min(new V(t - Math.Clamp(t, 0, l), side, p.Z - line).Length - 0.35, Math.Min(Math.Max(new V(t, side, 0).Length - 0.9, p.Z - z0 - 23), Math.Max(new V(t - l, side, 0).Length - 0.9, p.Z - z1 - 23))); var k = Math.Clamp(Math.Floor((t - 4) / 9.6), 0, 4); double m = 4 + (k + 0.5) * 9.6, deep = 5 + k * 3 % 4 * 1.4; return Math.Min(d, Sdf.Box(new V(t - m, side + Math.Sin(p.Z * 0.4 + k) * 0.5, p.Z - line + deep), new V(0, 0, 0), new V(3.7, 0.35, deep), 0.2)) * 0.8; }, (p, n) => { double t = (p.X - x0) * dx + (p.Y - y0) * dy; return Math.Abs(n.X * -dy + n.Y * dx) > 0.4 && t > 4 && t < l - 1 && p.Z > Ground(p.X, p.Y) + 3 ? all[(int)Math.Clamp(Math.Floor((t - 4) / 9.6), 0, 4)] : Timber; });
    }
}
