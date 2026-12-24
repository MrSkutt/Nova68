// What Little Hours makes its picture of: seen and worked out here. For make_village.cs
using System.IO.Compression;
using System.Text;

static class Eye
{
    public const int W = 640, H = 360; public const double F = 640; public static readonly V At = new(0, -700, 232); const double Pitch = 0.136;
    public static readonly V Right = new(1, 0, 0), Ahead = new(0, Math.Cos(Pitch), -Math.Sin(Pitch)), Up = new(0, Math.Sin(Pitch), Math.Cos(Pitch));
    public static V Ray(double sx, double sy) => (Ahead * F + Right * (sx - W / 2) - Up * (sy - H / 2)).Unit();
    public static (double X, double Y, double Far) See(V p) { var q = p - At; var d = q.Dot(Ahead); return (W / 2 + q.Dot(Right) * F / d, H / 2 - q.Dot(Up) * F / d, d); }
}

sealed class Baker(Village village)
{
    const int W = Eye.W, H = Eye.H, N = W * H; public const int Suns = 16;
    readonly C[] _colour = new C[N]; readonly V[] _at = new V[N], _normal = new V[N]; readonly double[] _far = new double[N], _sky = new double[N]; readonly byte[] _glow = new byte[N], _name = new byte[N], _what = new byte[N];       // (what: 0 the sky, 1 the hills far away, 2 the village)
    readonly double[][] _sun = [.. Enumerable.Range(0, Suns).Select(_ => new double[N])]; readonly (int Light, double Much)[] _lamp1 = new (int, double)[N], _lamp2 = new (int, double)[N];

    // ── Rays ── (the things in a tree of boxes, so that a ray only looks at those near it)
    sealed class Box { public V Lo, Hi; public Box? A, B; public Solid? One; }
    readonly Box _all = Tree([.. village.Solids]);
    static Box Tree(Solid[] s)
    {
        if (s.Length == 1) return new Box { Lo = s[0].Lo, Hi = s[0].Hi, One = s[0] }; V lo = new(1e9, 1e9, 1e9), hi = new(-1e9, -1e9, -1e9); foreach (var q in s) { lo = new(Math.Min(lo.X, q.Lo.X), Math.Min(lo.Y, q.Lo.Y), Math.Min(lo.Z, q.Lo.Z)); hi = new(Math.Max(hi.X, q.Hi.X), Math.Max(hi.Y, q.Hi.Y), Math.Max(hi.Z, q.Hi.Z)); }
        V d = hi - lo; Func<Solid, double> by = d.X > d.Y && d.X > d.Z ? q => q.Lo.X + q.Hi.X : d.Y > d.Z ? q => q.Lo.Y + q.Hi.Y : q => q.Lo.Z + q.Hi.Z; var o = s.OrderBy(by).ToArray(); return new Box { Lo = lo, Hi = hi, A = Tree(o[..(o.Length / 2)]), B = Tree(o[(o.Length / 2)..]) };
    }
    static bool Hits(V lo, V hi, V o, V d, ref double t0, ref double t1)
    {
        static bool One(double a, double v, double lo, double hi, ref double t0, ref double t1) { if (Math.Abs(v) < 1e-12) return a >= lo && a <= hi; double p = (lo - a) / v, q = (hi - a) / v; if (p > q) (p, q) = (q, p); t0 = Math.Max(t0, p); t1 = Math.Min(t1, q); return t0 <= t1; } return One(o.X, d.X, lo.X, hi.X, ref t0, ref t1) && One(o.Y, d.Y, lo.Y, hi.Y, ref t0, ref t1) && One(o.Z, d.Z, lo.Z, hi.Z, ref t0, ref t1);
    }
    (Solid? Hit, double T) Trace(V o, V d, double most, bool any = false, int but = -1) { Solid? best = null; var far = most; Look(_all); return (best, far); void Look(Box b) { if (any && best is not null) return; double t0 = 0, t1 = far; if (!Hits(b.Lo, b.Hi, o, d, ref t0, ref t1)) return; if (b.One is not { } s) { Look(b.A!); Look(b.B!); return; } if (s.Light == but) return; var t = t0; for (var k = 0; k < 260 && t <= t1; k++) { var q = s.Shape(o + d * t); if (q < 0.04 + t * 0.00006) { if (t < far) { far = t; best = s; } return; } t += Math.Max(q, 0.06 + t * 0.0002); } } }
    static V Normal(Solid s, V p, double e) => new V(s.Shape(p + new V(e, 0, 0)) - s.Shape(p - new V(e, 0, 0)), s.Shape(p + new V(0, e, 0)) - s.Shape(p - new V(0, e, 0)), s.Shape(p + new V(0, 0, e)) - s.Shape(p - new V(0, 0, e))).Unit();

    // where the sun is, by how far the day has gone (0 it rises, 1 it sets): midwinter, some 59 degrees north
    public static V Sun(double part) { double hour = (part - 0.5) * 2 * 0.80, lat = 59.3 * Math.PI / 180, dec = -22.6 * Math.PI / 180, up = Math.Sin(lat) * Math.Sin(dec) + Math.Cos(lat) * Math.Cos(dec) * Math.Cos(hour), west = Math.Cos(dec) * Math.Sin(hour), south = Math.Sin(lat) * Math.Cos(dec) * Math.Cos(hour) - Math.Cos(lat) * Math.Sin(dec); return new V(-west, -south, Math.Max(up, 0.035) + 0.03).Unit(); }

    public void See(bool quick)
    {
        var watch = System.Diagnostics.Stopwatch.StartNew(); var samples = quick ? 1 : 4; Parallel.For(0, H, y => { for (var x = 0; x < W; x++)
        {
            C sum = new(0, 0, 0); var o = y * W + x; for (var s = 0; s < samples; s++)
            {
                var d = Eye.Ray(x + (samples == 1 ? 0.5 : 0.25 + s % 2 * 0.5), y + (samples == 1 ? 0.5 : 0.25 + s / 2 * 0.5)); var (hit, t) = Trace(Eye.At, d, 2300); if (hit is null) { var (what, c, n) = Far(d); sum += c; if (s == 0) { _what[o] = what; _normal[o] = n; _far[o] = 3000; } continue; }
                var p = Eye.At + d * t; var normal = Normal(hit, p, 0.12 + t * 0.0004); sum += hit.Colour(p, normal); if (s != 0) continue; _what[o] = 2; _at[o] = p; _normal[o] = normal; _far[o] = (p - Eye.At).Dot(Eye.Ahead); _glow[o] = (byte)hit.Glow(p, normal); _name[o] = (byte)hit.Name;
            }
            _colour[o] = sum * (1.0 / samples);
        } }); Console.WriteLine($"seen {watch.Elapsed.TotalSeconds:0.0} s, {village.Solids.Count} things, {village.Lights.Count - 1} lights");
        // the sky: how much of it, a little less low down
        Parallel.For(0, H, y => { var rnd = new Random(y * 31); for (var x = 0; x < W; x++) { var o = y * W + x; if (_what[o] != 2) { _sky[o] = 1; continue; } var n = _normal[o]; var p = _at[o] + n * 0.5; var t = Math.Abs(n.Z) < 0.9 ? n.Cross(new V(0, 0, 1)).Unit() : new V(1, 0, 0); var u = n.Cross(t); double free = 0; var rays = quick ? 6 : 40; for (var k = 0; k < rays; k++) { double a = rnd.NextDouble() * Math.PI * 2, q = rnd.NextDouble(), s = Math.Sqrt(q); var d = (t * (Math.Cos(a) * s) + u * (Math.Sin(a) * s) + n * Math.Sqrt(1 - q)).Unit(); if (d.Z < -0.02) { free += 0.55; continue; } free += Trace(p, d, 130, true).Hit is null ? 0.75 + 0.25 * d.Z : 0.12; } _sky[o] = free / rays; } }); Console.WriteLine($"sky {watch.Elapsed.TotalSeconds:0.0} s");
        for (var k = 0; k < Suns; k++) { if (quick && k % 5 != 2) continue; var to = Sun((k + 0.5) / Suns); var into = _sun[k]; var kk = k; Parallel.For(0, H, y => { var rnd = new Random(y * 13 + kk); for (var x = 0; x < W; x++) { var o = y * W + x; if (_what[o] == 0) continue; var c = _normal[o].Dot(to); if (c <= 0.01) continue; if (_what[o] == 1) { into[o] = c; continue; } var shots = quick ? 1 : 5; var seen = 0.0; for (var s = 0; s < shots; s++) { var d = (to + new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5) * 0.035).Unit(); if (Trace(_at[o] + _normal[o] * 0.7, d, 900, true).Hit is null) seen++; } into[o] = c * seen / shots; } }); }
        Console.WriteLine($"sun {watch.Elapsed.TotalSeconds:0.0} s"); var shines = village.Shines.ToArray(); Parallel.For(0, H, y => { var rnd = new Random(y * 7); var by = new Dictionary<int, double>(); for (var x = 0; x < W; x++)
        {
            var o = y * W + x; if (_what[o] != 2) continue; by.Clear(); foreach (var l in shines) { var to = l.At - _at[o]; var q = to.Length; if (q > l.Reach) continue; to = to * (1 / q); var c = _normal[o].Dot(to) * 0.9 + 0.1; if (c <= 0) continue; if (l.Out is { } way) { var a = -to.Dot(way); if (a <= 0) continue; c *= a; } var e = l.Much * c / (q * q + 90) * Sdf.Step(l.Reach, l.Reach * 0.5, q); if (e < 0.012) continue; double seen = 0; var shots = quick ? 2 : 8; for (var s = 0; s < shots; s++) { var goal = l.At + new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5) * 4; var d = goal - _at[o]; var far = d.Length; if (Trace(_at[o] + _normal[o] * 0.6, d * (1 / far), far - 3, true, l.Light).Hit is null) seen++; } if (seen > 0) by[l.Light] = by.GetValueOrDefault(l.Light) + e * seen / shots; }
            if (_glow[o] != 0) by[_glow[o]] = 9; var best = by.OrderByDescending(q => q.Value).ToArray(); if (best.Length > 0) _lamp1[o] = (best[0].Key, best[0].Value); if (best.Length > 1) _lamp2[o] = (best[1].Key, best.Skip(1).Sum(q => q.Value));                                       // (what the rest give goes with the second)
        } }); Console.WriteLine($"lamps {watch.Elapsed.TotalSeconds:0.0} s");
    }
    // Beyond the village: three rows of hills with forest, and the sky
    static (byte What, C Colour, V Normal) Far(V d)
    {
        double a = d.X / d.Y, up = d.Z / d.Y; for (var k = 0; k < 3; k++) { double Ridge(double q) => new[] { 0.006, 0.034, 0.058 }[k] + new[] { 0.024, 0.036, 0.046 }[k] * (Sdf.Noise(q * (5 - k) + k * 9, 1, k) * 1.3 - 0.35) + (k < 2 ? 0.0035 * Sdf.Noise(q * 190, 2, k) * (1 - k * 0.3) : 0.002 * Sdf.Noise(q * 40, 3, 5)); var top = Ridge(a); if (up > top) continue; double lean = (Ridge(a + 0.004) - Ridge(a - 0.004)) * 60, deep = top - up; var forest = Sdf.Noise(a * 60, up * 260, k + 3) * 0.6 + Sdf.Noise(a * 210, up * 520, k + 5) * 0.4; var c = Sdf.Mix(new C(0.24, 0.31, 0.33), Village.Snow * 0.92, Sdf.Step(0.44, 0.62, forest + (k == 2 ? 0.22 : deep < 0.006 ? 0.0 : 0.05))); return (1, Sdf.Mix(c, new C(0.72, 0.79, 0.88), 0.22 + k * 0.20), new V(-lean, -0.75, 0.62).Unit()); } return (0, new C(0, 0, 0), new V(0, 0, 1));
    }

    static readonly int[] Bayer = [0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26, 12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22, 3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25, 15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21];
    static double Lamp(double e) => 1 - Math.Exp(-e * 1.5);
    // How it will look at some times, here with sums the program does by its tables
    public void Preview(string folder)
    {
        void Save(string name, Func<int, C> f) { var rgb = new byte[N * 3]; Parallel.For(0, N, o => { var c = f(o); static byte B(double v) => (byte)(Math.Clamp(v, 0, 1) * 255); rgb[o * 3] = B(c.R); rgb[o * 3 + 1] = B(c.G); rgb[o * 3 + 2] = B(c.B); }); Png(Path.Combine(folder, name), W, H, rgb); }
        C Day(int o, int sun, C light, C sky, C top, C low, double lamps) { if (_what[o] == 0) { var t = Math.Pow(Math.Clamp((o / W) / 105.0, 0, 1), 1.3); return Sdf.Mix(top, low, t); } var l = light * _sun[sun][o] + sky * _sky[o]; if (lamps > 0) l += new C(1.0, 0.66, 0.32) * (lamps * 1.25 * Math.Min(1.3, Lamp(_lamp1[o].Much) + Lamp(_lamp2[o].Much))); if (_glow[o] != 0) l = lamps > 0 ? new C(1.1, 1.05, 0.95) : sky * 0.16; var c = _colour[o] * l; return new C(Tone(c.R), Tone(c.G), Tone(c.B)); static double Tone(double v) => 1 - Math.Exp(-v * 1.55); }
        Save("colour.png", o => _what[o] == 0 ? new C(0.4, 0.5, 0.7) : _colour[o]); Save("noon.png", o => Day(o, 7, new C(1.5, 1.24, 0.92), new C(0.34, 0.44, 0.62), new C(0.36, 0.56, 0.82), new C(0.80, 0.86, 0.90), 0)); Save("dusk.png", o => Day(o, 12, new C(0.62, 0.28, 0.16), new C(0.30, 0.30, 0.46), new C(0.24, 0.26, 0.48), new C(0.92, 0.56, 0.44), 1)); Save("night.png", o => Day(o, 7, new C(0.05, 0.07, 0.12), new C(0.065, 0.085, 0.16), new C(0.02, 0.03, 0.08), new C(0.07, 0.10, 0.20), 1));
    }
    public static void Png(string path, int w, int h, byte[] rgb)
    {
        using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]); void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write([(byte)(d.Length >> 24), (byte)(d.Length >> 16), (byte)(d.Length >> 8), (byte)d.Length]); f.Write(b); var c = 0xFFFFFFFF; foreach (var x in b) { c ^= x; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? c >> 1 ^ 0xEDB88320 : c >> 1; } c = ~c; f.Write([(byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c]); }
        Chunk("IHDR", [(byte)(w >> 24), (byte)(w >> 16), (byte)(w >> 8), (byte)w, (byte)(h >> 24), (byte)(h >> 16), (byte)(h >> 8), (byte)h, 8, 2, 0, 0, 0]); var raw = new MemoryStream(); using (var z = new ZLibStream(raw, CompressionLevel.Optimal, true)) for (var y = 0; y < h; y++) { z.WriteByte(0); z.Write(rgb, y * w * 3, w * 3); } Chunk("IDAT", raw.ToArray()); Chunk("IEND", []);
    }
    public static void W16(Stream s, int v) { s.WriteByte((byte)(v >> 8)); s.WriteByte((byte)v); }
    public static int Near(C[] p, C c) { var b = 0; var m = 99.0; for (var k = 0; k < p.Length; k++) { double r = p[k].R - c.R, g = p[k].G - c.G, l = p[k].B - c.B, d = r * r * 0.8 + g * g * 1.2 + l * l * 0.7; if (d < m) (m, b) = (d, k); } return b; }
    public static void Closest(C[] all, int most, out C[] pal)
    {
        var rnd = new Random(4); var some = Enumerable.Range(0, 24000).Select(_ => all[rnd.Next(all.Length)]).ToArray(); var p = new C[most]; p[0] = some[0]; for (var k = 1; k < most; k++) { var far = -1.0; for (var t = 0; t < 60; t++) { var c = some[rnd.Next(some.Length)]; var q = p[Near(p[..k], c)]; var d = Math.Abs(q.R - c.R) + Math.Abs(q.G - c.G) + Math.Abs(q.B - c.B); if (d > far) (far, p[k]) = (d, c); } }
        for (var round = 0; round < 18; round++) { var which = new int[some.Length]; Parallel.For(0, some.Length, k => which[k] = Near(p, some[k])); var sum = new (C S, int N)[most]; for (var k = 0; k < some.Length; k++) sum[which[k]] = (sum[which[k]].S + some[k], sum[which[k]].N + 1); for (var k = 0; k < most; k++) if (sum[k].N > 0) p[k] = sum[k].S * (1.0 / sum[k].N); } pal = p;
    }
    // The village's file, longs first: where each part is (VI_… in littlehours.s)
    public void Write(string folder)
    {
        Closest([.. Enumerable.Range(0, N).Where(o => _what[o] != 0).Select(o => _colour[o])], 255, out var pal); var parts = new List<byte[]>(); void Part(byte[] b) => parts.Add(b.Length % 4 == 0 ? b : [.. b, .. new byte[4 - b.Length % 4]]); byte[] Each(Func<int, int> f) { var b = new byte[N]; Parallel.For(0, N, o => b[o] = (byte)f(o)); return b; } byte[] Words(IEnumerable<int> all) { var f = new MemoryStream(); foreach (var v in all) W16(f, v); return f.ToArray(); } double Dither(int o) => (Bayer[(o / W & 7) * 8 + (o % W & 7)] + 0.5) / 64;
        Part([.. pal.Prepend(new C(0, 0, 0)).SelectMany(c => new[] { c.R, c.G, c.B, 0.0 }).Select(v => (byte)Math.Clamp((int)Math.Round(v * 63), 0, 63))]);                                                                                // 0 its colours: red, green, blue 0 – 63, 0; the first is the sky
        Part(Each(o => _what[o] == 0 ? 0 : Near(pal, _colour[o] + new C(1, 1, 1) * ((Dither(o) - 0.5) * 0.022)) + 1));                                                                                              // 1 each pixel's
        Part(Each(o => _what[o] == 0 ? 0 : _glow[o] != 0 ? 4 : (int)(_sky[o] * 31 + Dither(o))));                                                                                                                   // 2 how much of the sky it sees, 0 – 31
        for (var k = 0; k < Suns; k += 2) { int S(int s, int o) => _what[o] == 0 || _glow[o] != 0 ? 0 : Math.Min(15, (int)(_sun[s][o] * 15 + Dither(o))); var q = k; Part(Each(o => S(q, o) << 4 | S(q + 1, o))); }                         // 3 – 10 of the sun: two of the sixteen times in each byte
        int Id((int Light, double Much) l, int o) => l.Light == 0 ? 0 : l.Light == _glow[o] ? l.Light + 32 : l.Light; double A(int o) => Lamp(_lamp1[o].Much); double B(int o) => _lamp2[o].Light == 0 ? 0 : Lamp(_lamp2[o].Much); double Both(int o) { var s = A(o) + B(o); return s > 1 ? 1 / s : 1; }
        Part(Each(o => Id(_lamp1[o], o))); Part(Each(o => _glow[o] != 0 ? 63 : Math.Min(63, (int)(A(o) * Both(o) * 63 + Dither(o))))); Part(Each(o => _glow[o] != 0 ? 0 : Id(_lamp2[o], o))); Part(Each(o => _glow[o] != 0 ? 0 : Math.Min(63, (int)(B(o) * Both(o) * 63 + Dither(o)))));       // 11 – 14 the two lamps that light it most: which (+ 32: it shines itself), how much
        Part(Each(o => _what[o] != 2 ? 255 : Math.Clamp((int)Math.Round((_far[o] - 380) / 5.0), 0, 254)));                                                                                                          // 15 how far: 380 and five units each
        Part([.. Enumerable.Range(0, N / 16).Select(k => { int y = k / (W / 4) * 4, x = k % (W / 4) * 4; return (byte)Enumerable.Range(0, 16).Max(i => _name[(y + i / 4) * W + x + i % 4]); })]);                              // 16 what is pointed at, 4 × 4 pixels each
        // the ways: 17 the places: ten letters, x, y, z; 18 from each to each, which place is next; 19 and how long it is
        var nodes = Village.Nodes.ToArray(); var n = nodes.Length; var far = new double[n, n]; var next = new int[n, n]; for (var i = 0; i < n; i++) for (var j = 0; j < n; j++) { far[i, j] = i == j ? 0 : 1e9; next[i, j] = j; } int At(string s) => Array.FindIndex(nodes, q => q.Key == s); foreach (var (a, b) in Village.Ways) { int i = At(a), j = At(b); var d = Math.Sqrt(Math.Pow(nodes[i].Value.X - nodes[j].Value.X, 2) + Math.Pow(nodes[i].Value.Y - nodes[j].Value.Y, 2)); far[i, j] = far[j, i] = d; } for (var k = 0; k < n; k++) for (var i = 0; i < n; i++) for (var j = 0; j < n; j++) if (far[i, k] + far[k, j] < far[i, j]) { far[i, j] = far[i, k] + far[k, j]; next[i, j] = next[i, k]; }
        Part([.. Words([n]), .. nodes.SelectMany(q => (byte[])[.. Encoding.ASCII.GetBytes(q.Key.PadRight(12, '\0')), .. Words([(int)q.Value.X, (int)q.Value.Y, (int)Math.Round(Village.Ground(q.Value.X, q.Value.Y))])])]); Part([.. Enumerable.Range(0, n * n).Select(k => (byte)next[k / n, k % n])]); Part(Words(Enumerable.Range(0, n * n).Select(k => (int)Math.Round(far[k / n, k % n]))));
        // on the screen: 20 the lights (their names, twelve letters); 21 the street lamps: which light, x, y, how large (256 a unit a pixel); 22 chimneys: which light, x, y, size; 23 the tree's lamps: x, y, colour; 24 the church's clock: x, y, size; 25 what is pointed at (twelve letters each)
        int[] Spot(int light, V p) { var q = Eye.See(p); return [light, (int)Math.Round(q.X), (int)Math.Round(q.Y), (int)(Eye.F / q.Far * 256)]; } byte[] Names(IEnumerable<string> all) => [.. Words([all.Count()]), .. all.SelectMany(s => Encoding.ASCII.GetBytes(s.PadRight(12, '\0')))];
        Part(Names(village.Lights)); var lamps = village.Places.Where(q => q.Name == "lamp").ToArray(); var first = village.Lights.IndexOf("lamp"); Part(Words([lamps.Length, .. lamps.SelectMany((q, i) => Spot(first + i, q.At + new V(0, 0, 42)))])); Part(Words([village.Smoke.Count, .. village.Smoke.SelectMany(q => Spot(q.Light, q.At))])); Part(Words([village.Bulbs.Count, .. village.Bulbs.SelectMany(q => { var s = Eye.See(q.At); return (int[])[(int)Math.Round(s.X), (int)Math.Round(s.Y), q.Colour]; })])); Part(Words(Spot(0, village.Places.First(q => q.Name == "churchclock").At))); Part(Names(village.Names));
        using var file = File.Create(Path.Combine(folder, "village.scene")); var at = parts.Count * 4; foreach (var p in parts) { W16(file, at >> 16); W16(file, at); at += p.Length; } foreach (var p in parts) file.Write(p); Console.WriteLine($"village {file.Length / 1048576.0:0.00} MB, {n} places, {village.Lights.Count} lights, {parts.Count} parts");
    }
}
