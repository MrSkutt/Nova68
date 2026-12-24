#:property PublishAot=false
#:property AllowUnsafeBlocks=true
#:include rooms.cs
#:include people.cs
#:include drawings.cs
// Makes the graphics of The Hill Is Green:  dotnet run -c Release tools/assets/examples/asm/greenhill/make_graphics.cs [preview folder]
//
// A room is modelled as solids (distance functions) and seen by rays from a camera in front of it. What is written is not a
// picture but what the game makes one of: for each pixel its colour with no light on it, how far away it is and what the
// room's own lamps give it (worked out here, with what bounces between the walls); for each 2 × 2 pixels which way it faces
// and which small cube of the room it is in; what there is to point at; and where one can walk. The torch is the game's.
using System.IO.Compression;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Text;

System.Globalization.CultureInfo.DefaultThreadCurrentCulture = System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
string Here([CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/greenhill")); Directory.CreateDirectory(output);
var preview = args.Length > 0 ? args[0] : null;

// (make_graphics.cs [preview folder [names of what is wanted …]]: all of it, or only those rooms and people)
var wanted = args.Skip(1).ToHashSet(); bool Wants(string name) => wanted.Count == 0 || wanted.Contains(name);
var june = June.Person(); var ways = Baker.Directions(june, output);
foreach (var make in new Func<Person>[] { () => june, Mara.Person, Sixten.Person }) { var p = make(); if (!Wants(p.Name)) continue; Baker.WritePerson(output, p, ways); if (preview is not null) Baker.Preview(preview, p); }
foreach (var make in new Func<Room>[] { Title.Make, Bedroom.Make, Corridor.Make, Canteen.Make, Workshop.Make, Gate.Make })
{
    var r = make(); if (!Wants(r.Name)) continue; Console.WriteLine(r.Name); var baked = Baker.Bake(r); baked.Write(output, r, ways); if (preview is null) continue; baked.Preview(Path.Combine(preview, r.Name), r);
    foreach (var (part, i) in r.Parts.Select((q, i) => (q, i))) for (var k = 1; k < part.Ways.Length; k++) Baker.Bake(part.Ways[k], (part.X, part.Y, part.W, part.H)).Preview(Path.Combine(preview, r.Name, $"look{i}{k}"), part.Ways[k]);
}
if (Wants("drawings")) { Baker.Lights(output); Drawings.Make(output, preview); }
Console.WriteLine($"all {new DirectoryInfo(output).GetFiles().Where(f => f.Extension is ".room" or ".bin" or ".drawing").Sum(f => f.Length) / 1048576.0:0.00} MB");

// ── Numbers ──
readonly record struct V(double X, double Y, double Z)
{
    public static V operator +(V a, V b) => new(a.X + b.X, a.Y + b.Y, a.Z + b.Z); public static V operator -(V a, V b) => new(a.X - b.X, a.Y - b.Y, a.Z - b.Z); public static V operator *(V a, double s) => new(a.X * s, a.Y * s, a.Z * s);
    public double Dot(V b) => X * b.X + Y * b.Y + Z * b.Z; public V Cross(V b) => new(Y * b.Z - Z * b.Y, Z * b.X - X * b.Z, X * b.Y - Y * b.X); public double Length => Math.Sqrt(X * X + Y * Y + Z * Z); public V Unit() { var l = Length; return l < 1e-9 ? new V(0, 0, 1) : this * (1 / l); }
}
readonly record struct C(double R, double G, double B)
{
    public static C operator *(C a, double s) => new(a.R * s, a.G * s, a.B * s); public static C operator +(C a, C b) => new(a.R + b.R, a.G + b.G, a.B + b.B); public static C operator *(C a, C b) => new(a.R * b.R, a.G * b.G, a.B * b.B); public double Most => Math.Max(R, Math.Max(G, B)); public double Grey => R * 0.35 + G * 0.5 + B * 0.15;
}

// One thing of a room: where it is, its shape, its colour, what it is called when pointed at, and whether it shines
sealed class Solid(V lo, V hi, Func<V, double> shape, Func<V, V, C> colour) { public V Lo = lo, Hi = hi; public Func<V, double> Shape = shape; public Func<V, V, C> Colour = colour; public Func<V, double>? Bump; public Func<V, int> Thing = _ => 0; public Func<V, int> Shines = _ => 0; public bool Walls, Cold; }
// (Shines: 0 no, 1 always, 2 with the lamp on)
sealed class Lamp { public V At; public double Radius; public C Colour; public V? Aim; public double Wide = 1; public bool Switched; }                  // (Switched: only with the lamp on; in a room that is Mixed: a warm one, the others cold)
// (Parts: places of a room, in pixels, that can look different ways: each way a room of its own, the first the room itself)
sealed class Room { public bool Mixed; public double Cold = 3.3; public (V At, int Much)[] Shine = [(new(0, 0, 0), 0), (new(0, 0, 0), 0)]; public List<(int X, int Y, int W, int H, Room[] Ways)> Parts = []; public List<(V At, int Colour)> Bulbs = []; public string Name = ""; public List<Solid> Solids = []; public List<Lamp> Lamps = []; public List<(string Id, double X, double Y, int Way)> Things = []; public double Width = 600, Near = -140, Deep = 200, High = 250; }

static class Sdf
{
    public static double Hash(int x, int y, int z) { unchecked { var h = (uint)(x * 374761393 + y * 668265263 + z * 1274126177); h = (h ^ h >> 13) * 1274126177; return ((h ^ h >> 16) & 0xFFFFFF) / 16777216.0; } }
    public static double Noise(double x, double y, double z)
    {
        int ix = (int)Math.Floor(x), iy = (int)Math.Floor(y), iz = (int)Math.Floor(z); double fx = x - ix, fy = y - iy, fz = z - iz; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz); double L(double a, double b, double t) => a + (b - a) * t;
        return L(L(L(Hash(ix, iy, iz), Hash(ix + 1, iy, iz), fx), L(Hash(ix, iy + 1, iz), Hash(ix + 1, iy + 1, iz), fx), fy), L(L(Hash(ix, iy, iz + 1), Hash(ix + 1, iy, iz + 1), fx), L(Hash(ix, iy + 1, iz + 1), Hash(ix + 1, iy + 1, iz + 1), fx), fy), fz);
    }
    public static double Fbm(V p, double s) => Noise(p.X * s, p.Y * s, p.Z * s) * 0.5 + Noise(p.X * s * 2.1 + 9, p.Y * s * 2.1, p.Z * s * 2.1) * 0.27 + Noise(p.X * s * 4.3, p.Y * s * 4.3 + 5, p.Z * s * 4.3) * 0.15 + Noise(p.X * s * 8.9, p.Y * s * 8.9, p.Z * s * 8.9 + 3) * 0.08;
    public static double Box(V p, V c, V half, double r) { var q = new V(Math.Abs(p.X - c.X) - half.X + r, Math.Abs(p.Y - c.Y) - half.Y + r, Math.Abs(p.Z - c.Z) - half.Z + r); return new V(Math.Max(q.X, 0), Math.Max(q.Y, 0), Math.Max(q.Z, 0)).Length + Math.Min(Math.Max(q.X, Math.Max(q.Y, q.Z)), 0) - r; }
    public static double Capsule(V p, V a, V b, double r) { var pa = p - a; var ba = b - a; var h = Math.Clamp(pa.Dot(ba) / ba.Dot(ba), 0, 1); return (pa - ba * h).Length - r; }
    public static double Cylinder(V p, V c, double r, double half, double round) { var dx = Math.Sqrt((p.X - c.X) * (p.X - c.X) + (p.Y - c.Y) * (p.Y - c.Y)) - r + round; var dz = Math.Abs(p.Z - c.Z) - half + round; return Math.Min(Math.Max(dx, dz), 0) + Math.Sqrt(Math.Max(dx, 0) * Math.Max(dx, 0) + Math.Max(dz, 0) * Math.Max(dz, 0)) - round; }
    public static double Ball(V p, V c, double r) => (p - c).Length - r;
    public static double Egg(V p, V c, V r) { var q = new V((p.X - c.X) / r.X, (p.Y - c.Y) / r.Y, (p.Z - c.Z) / r.Z); var k = q.Length; var g = new V(q.X / r.X, q.Y / r.Y, q.Z / r.Z).Length; return g < 1e-9 ? -Math.Min(r.X, Math.Min(r.Y, r.Z)) : k * (k - 1) / g; }
    public static double Smooth(double a, double b, double k) { var h = Math.Clamp(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h); }
    public static C Mix(C a, C b, double t) { t = Math.Clamp(t, 0, 1); return new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t); }
    public static double Step(double a, double b, double x) { var t = Math.Clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
    // How much of a crayon there is at a place: strokes one way, uneven, on something rough
    public static double Crayon(double u, double v, double angle, double apart, int seed, double full = 0.62, double sways = 2.4) { double a = u * Math.Cos(angle) + v * Math.Sin(angle), b = -u * Math.Sin(angle) + v * Math.Cos(angle); var wave = Math.Sin((a + (Noise(b * 0.05, a * 0.02, seed) - 0.5) * apart * sways) * Math.PI * 2 / apart) * 0.5 + 0.5; return Step(1 - full - 0.16, 1 - full + 0.16, wave * 0.72 + Noise(u * 1.5, v * 1.5, seed + 7) * 0.42 - 0.05); }
    // … and how much of a line of it from a to b
    public static double Line(double u, double v, double ax, double ay, double bx, double by, double thick, int seed) { double px = u - ax, py = v - ay, dx = bx - ax, dy = by - ay, h = Math.Clamp((px * dx + py * dy) / (dx * dx + dy * dy + 1e-9), 0, 1); var d = Math.Sqrt((px - dx * h) * (px - dx * h) + (py - dy * h) * (py - dy * h)) + (Noise(u * 0.35, v * 0.35, seed) - 0.5) * 0.9; return Step(thick, thick * 0.35, d) * (0.55 + 0.6 * Noise(u * 1.7, v * 1.7, seed + 3)); }
    public static double Ring(double u, double v, double cx, double cy, double r, double thick, int seed) => Step(thick, thick * 0.35, Math.Abs(Math.Sqrt((u - cx) * (u - cx) + (v - cy) * (v - cy)) - r) + (Noise(u * 0.4, v * 0.4, seed) - 0.5) * 0.8) * (0.55 + 0.6 * Noise(u * 1.7, v * 1.7, seed + 3));
}

// ── The camera ──
static class Eye
{
    public const int W = 640, H = 360; public const double F = 912; public static readonly V At = new(300, -760, 230); const double Pitch = 0.1768;
    public static readonly V Right = new(1, 0, 0), Ahead = new(0, Math.Cos(Pitch), -Math.Sin(Pitch)), Up = new(0, Math.Sin(Pitch), Math.Cos(Pitch));
    public static V Ray(double sx, double sy) => (Ahead * F + Right * (sx - W / 2) - Up * (sy - H / 2)).Unit();
    public static (double X, double Y, double Far) See(V p) { var q = p - At; var d = q.Dot(Ahead); return (W / 2 + q.Dot(Right) * F / d, H / 2 - q.Dot(Up) * F / d, d); }
}

// ── What the game needs of it ──
sealed class Baker
{
    const int W = Eye.W, H = Eye.H, N = W * H; public const double Cube = 10; public const int CX = 64, CY = 38, CZ = 25;     // the small cubes: from x = -20, y = -150, z = 0
    readonly C[] _colour = new C[N]; readonly V[] _normal = new V[N], _at = new V[N]; readonly double[] _far = new double[N], _off = new double[N], _on = new double[N]; readonly byte[] _thing = new byte[N], _shines = new byte[N]; readonly bool[] _cold = new bool[N]; readonly byte[] _solid = new byte[CX * CY * CZ];
    static (Solid? Hit, double T) Trace(List<Solid> all, V o, V d, double most, bool any = false)
    {
        Solid? best = null; var far = most;
        foreach (var s in all)
        {
            double t0 = 0, t1 = far; bool Slab(double a, double v, double lo, double hi) { if (Math.Abs(v) < 1e-12) return a >= lo && a <= hi; double p = (lo - a) / v, q = (hi - a) / v; if (p > q) (p, q) = (q, p); t0 = Math.Max(t0, p); t1 = Math.Min(t1, q); return t0 <= t1; }
            if (!Slab(o.X, d.X, s.Lo.X, s.Hi.X) || !Slab(o.Y, d.Y, s.Lo.Y, s.Hi.Y) || !Slab(o.Z, d.Z, s.Lo.Z, s.Hi.Z)) continue; var t = t0;
            for (var k = 0; k < 160 && t <= t1; k++) { var dist = s.Shape(o + d * t); if (dist < 0.06) { if (t < far) { far = t; best = s; } break; } t += Math.Max(dist * 0.86, 0.05); } if (any && best is not null) return (best, far);
        }
        return (best, far);
    }
    // How much of the cube around P the thing fills: a thin post does not stop the light, or its shadow would be as wide as a cube's
    static double Filled(Solid s, V p) { var all = 0; for (var k = 0; k < 125; k++) if (s.Shape(p + new V(k % 5 - 2, k / 5 % 5 - 2, k / 25 - 2) * (Cube / 5)) < 0) all++; return all / 125.0; }
    static V Normal(Solid s, V p, bool bump) { const double e = 0.25; var n = new V(s.Shape(p + new V(e, 0, 0)) - s.Shape(p - new V(e, 0, 0)), s.Shape(p + new V(0, e, 0)) - s.Shape(p - new V(0, e, 0)), s.Shape(p + new V(0, 0, e)) - s.Shape(p - new V(0, 0, e))).Unit(); if (!bump || s.Bump is null) return n; const double b = 0.8; var f = s.Bump; var g = new V(f(p + new V(b, 0, 0)) - f(p - new V(b, 0, 0)), f(p + new V(0, b, 0)) - f(p - new V(0, b, 0)), f(p + new V(0, 0, b)) - f(p - new V(0, 0, b))) * (1 / (2 * b)); return (n - (g - n * g.Dot(n)) * 0.55).Unit(); }
    static double Direct(Room r, V p, V n, int state, Random rnd, int samples, bool blueOnly = false)
    {
        var sum = 0.0; foreach (var l in r.Lamps)
        {
            if (l.Switched ? state == 0 : r.Mixed && state == 1) continue; for (var k = 0; k < samples; k++)
            {
                var q = l.At + new V(rnd.NextDouble() * 2 - 1, rnd.NextDouble() * 2 - 1, rnd.NextDouble() * 2 - 1) * l.Radius; var to = q - p; var dist = to.Length; to = to * (1 / dist); var c = n.Dot(to); if (c <= 0) continue; var aim = l.Aim is { } a ? Sdf.Step(l.Wide - 0.42, l.Wide + 0.30, -to.Dot(a)) : 1; if (aim <= 0) continue; if (l.Radius < 3 && dist > 120) continue;
                if (Trace(r.Solids, p + n * 0.6, to, dist - l.Radius * 0.6 - 1.5, true).Hit is not null) continue; sum += l.Colour.Grey * c * aim / (dist * dist + 60) / samples;
            }
        }
        return sum;
    }
    // (only that part of the picture, when it is given)
    public static Baker Bake(Room r, (int X, int Y, int W, int H)? part = null)
    {
        const int Round = 40; bool In(int x, int y) => part is not { } q || x >= q.X - Round && x < q.X + q.W + Round && y >= q.Y - Round && y < q.Y + q.H + Round;
        var b = new Baker { _coldest = r.Mixed ? r.Cold : -1 }; var watch = System.Diagnostics.Stopwatch.StartNew();
        Parallel.For(0, H, y => { for (var x = 0; x < W; x++)
        {
            if (!In(x, y)) continue; C sum = new(0, 0, 0); var o = y * W + x; for (var s = 0; s < 4; s++) { var d = Eye.Ray(x + 0.25 + s % 2 * 0.5, y + 0.25 + s / 2 * 0.5); var (hit, t) = Trace(r.Solids, Eye.At, d, 3000); if (hit is null) continue; var p = Eye.At + d * t; sum += hit.Colour(p, Normal(hit, p, false)); if (s != 0) continue; b._at[o] = p; b._normal[o] = Normal(hit, p, true); b._far[o] = Eye.See(p).Far; b._thing[o] = (byte)hit.Thing(p); b._shines[o] = (byte)hit.Shines(p); b._cold[o] = hit.Cold; }
            b._colour[o] = sum * 0.25;
        } });
        Console.WriteLine($"seen {watch.Elapsed.TotalSeconds:0.0} s");
        // the light: straight from the lamps for each pixel, and what bounces for each 2 × 2 (smoothed after)
        foreach (var state in new[] { 0, 1 })
        {
            const int w = W / 2, h = H / 2; var bounce = new double[w * h]; Parallel.For(0, h, y => { var rnd = new Random(y * 7 + state); for (var x = 0; x < w; x++)
            {
                if (!In(x * 2, y * 2)) continue; var o = y * 2 * W + x * 2; V p = b._at[o], n = b._normal[o]; var t = Math.Abs(n.Z) < 0.9 ? n.Cross(new V(0, 0, 1)).Unit() : new V(1, 0, 0); var u = n.Cross(t); var sum = 0.0; const int rays = 160;
                for (var k = 0; k < rays; k++) { double a = rnd.NextDouble() * Math.PI * 2, q = rnd.NextDouble(), s = Math.Sqrt(q); var d = (t * (Math.Cos(a) * s) + u * (Math.Sin(a) * s) + n * Math.Sqrt(1 - q)).Unit(); var (hit, far) = Trace(r.Solids, p + n * 0.8, d, 900); if (hit is null) continue; var at = p + n * 0.8 + d * far; if (hit.Shines(at) == 1 || hit.Shines(at) == 2 && state == 1) { sum += 0.25; continue; } var hn = Normal(hit, at, false); sum += (Direct(r, at, hn, state, rnd, 1) + 0.0035) * hit.Colour(at, hn).Grey; }
                bounce[y * w + x] = sum / rays;
            } });
            for (var round = 0; round < 4; round++) { var step = 1 << round; var next = new double[w * h]; Parallel.For(0, h, y => { for (var x = 0; x < w; x++) { if (!In(x * 2, y * 2)) continue; var o = y * 2 * W + x * 2; double sum = 0, all = 0; for (var j = -2; j <= 2; j++) for (var i = -2; i <= 2; i++) { int xx = x + i * step, yy = y + j * step; if (xx < 0 || yy < 0 || xx >= w || yy >= h || !In(xx * 2, yy * 2)) continue; var q = yy * 2 * W + xx * 2; var k = Math.Exp(-(i * i + j * j) * 0.35) * Math.Pow(Math.Max(0, b._normal[o].Dot(b._normal[q])), 6) * Math.Exp(-Math.Abs((b._at[q] - b._at[o]).Dot(b._normal[o])) * 0.35); sum += bounce[yy * w + xx] * k; all += k; } next[y * w + x] = all > 1e-6 ? sum / all : bounce[y * w + x]; } }); bounce = next; }
            var into = state == 0 ? b._off : b._on; Parallel.For(0, H, y => { var rnd = new Random(y * 13 + state); for (var x = 0; x < W; x++) { if (!In(x, y)) continue; var o = y * W + x; into[o] = Direct(r, b._at[o], b._normal[o], state, rnd, 20) + bounce[y / 2 * w + x / 2] * 1.6; } });
            Console.WriteLine($"light {state}: {watch.Elapsed.TotalSeconds:0.0} s, most {into.Max():0.00}, middle {into.Order().ElementAt(N / 2):0.0000}");
        }
        Parallel.For(0, CZ, z => { for (var y = 0; y < CY; y++) for (var x = 0; x < CX; x++) { var p = new V(-20 + (x + 0.5) * Cube, -150 + (y + 0.5) * Cube, (z + 0.5) * Cube); foreach (var s in r.Solids) if (p.X >= s.Lo.X - 5 && p.X <= s.Hi.X + 5 && p.Y >= s.Lo.Y - 5 && p.Y <= s.Hi.Y + 5 && p.Z >= s.Lo.Z - 5 && p.Z <= s.Hi.Z + 5 && (s.Walls ? s.Shape(p) < 0 : Filled(s, p) >= 0.32)) { b._solid[(z * CY + y) * CX + x] = 1; break; } } });
        return b;
    }
    // light → one of the room's eight levels, 0 – 7 with parts
    // (in a room that is Mixed state 0 is what the cold lamps give and 1 the warm ones: both together)
    double _coldest = -1; double Both(int o) { var warm = _on[o]; return Math.Max(Math.Min(_coldest, Level(_off[o], 0)), warm < 0.004 ? 0 : Math.Min(7, 0.2 + Math.Pow(warm / 0.22, 0.50) * 6.4)); }
    static double Level(double e, int state) => state == 0 ? Math.Min(3.3, 0.25 + Math.Pow(e / 0.055, 0.60) * 2.6) : Math.Min(7, 1.25 + Math.Pow(e / 0.22, 0.50) * 5.8);
    static readonly int[] Bayer = [0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26, 12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22, 3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25, 15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21];
    int LevelAt(int o, int state) { if (_cold[o]) state = 0; var e = _coldest >= 0 ? Both(o) : Level(state == 0 ? _off[o] : _on[o], state); var k = (Bayer[(o / W & 7) * 8 + (o % W & 7)] + 0.5) / 64; return Math.Clamp((int)(e + k), 0, 7); }
    static int Way(V[] ways, V n) { var b = 0; var m = -9.0; for (var i = 0; i < ways.Length; i++) if (ways[i].Dot(n) is var d && d > m) (m, b) = (d, i); return b; }
    // The directions that are needed most, by June and by walls and floors that are not quite even: 31 of them (the last number is for
    // what the torch does not light). They do not depend on any room, so that the people's files stay as they are when one is changed
    public static V[] Directions(Person june, string folder)
    {
        const int Dirs = 31; var all = new List<V>(); var rnd = new Random(68); V[] flat = [new(0, -1, 0), new(0, -1, 0), new(0, -1, 0), new(0, 0, 1), new(0, 0, 1), new(0, 0, 1), new(1, 0, 0), new(-1, 0, 0)]; for (var k = 0; k < 40000; k++) all.Add((flat[k % 8] + new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5) * (k % 3 == 0 ? 1.1 : 0.5)).Unit()); foreach (var q in june.Pictures.Values) for (var i = 0; i < q.On.Length; i++) if (q.On[i] && rnd.Next(40) == 0) all.Add(q.Normal[i]); var dirs = new V[Dirs]; dirs[0] = new V(0, 0, 1); dirs[1] = new V(0, -1, 0); dirs[2] = new V(1, 0, 0); dirs[3] = new V(-1, 0, 0);
        for (var i = 4; i < Dirs; i++) { double z = 0.95 - (i - 4) / (Dirs - 4.0) * 1.5, q = Math.Sqrt(1 - z * z), a = i * 2.39996; dirs[i] = new V(q * Math.Cos(a), -Math.Abs(q * Math.Sin(a)), z).Unit(); }
        for (var round = 0; round < 14; round++) { var sum = new V[Dirs]; foreach (var n in all) sum[Way(dirs, n)] += n; for (var i = 4; i < Dirs; i++) if (sum[i].Length > 0.1) dirs[i] = (dirs[i] * 0.2 + sum[i].Unit()).Unit(); }
        using var f = File.Create(Path.Combine(folder, "normals.bin")); for (var i = 0; i < 32; i++) { var n = i < Dirs ? dirs[i] : default; W16(f, (int)Math.Round(n.X * 16384)); W16(f, (int)Math.Round(n.Y * 16384)); W16(f, (int)Math.Round(n.Z * 16384)); W16(f, 0); } return dirs;
    }
    public static byte[] Words(IEnumerable<int> all) { var f = new MemoryStream(); foreach (var v in all) W16(f, v); return f.ToArray(); }
    static byte[] Even(byte[] d) => d.Length % 4 == 0 ? d : [.. d, .. new byte[4 - d.Length % 4]];
    // Longs first, each where a part is from the file's beginning, and then the parts (from place `at`, if they lie in another file)
    static byte[] File1(int at, byte[] head, params byte[][] parts) { var f = new MemoryStream(); f.Write(head); at += head.Length + parts.Length * 4; foreach (var p in parts) { W16(f, at >> 16); W16(f, at); at += Even(p).Length; } foreach (var p in parts) f.Write(Even(p)); return f.ToArray(); }

    // What a room, or a part of it, looks like: its colours (numbers in the room's palette), light with the lamp off and on, how
    // far away, which way it faces, which cube it is in, what is pointed at
    byte[][] Look(C[] pal, V[] ways, (int X, int Y, int W, int H) q)
    {
        IEnumerable<(int X, int Y)> Each(int step) { for (var y = q.Y; y < q.Y + q.H; y += step) for (var x = q.X; x < q.X + q.W; x += step) yield return (x, y); } var pic = new byte[q.W * q.H]; Parallel.For(0, q.H, j => { for (var i = 0; i < q.W; i++) { int x = q.X + i, y = q.Y + j; var t = ((Bayer[(y & 7) * 8 + (x & 7)] + 0.5) / 64 - 0.5) * 0.026; pic[j * q.W + i] = (byte)Near(pal, _colour[y * W + x] + new C(t, t, t)); } });
        return [pic, [.. Each(1).Select(p => { var o = p.Y * W + p.X; return (byte)((_shines[o] == 1 ? 8 : LevelAt(o, 0)) << 4 | (_shines[o] > 0 ? 8 : LevelAt(o, 1))); })], [.. Each(1).Select(p => (byte)Math.Clamp((int)Math.Round((_far[p.Y * W + p.X] - 640) / 1.4), 0, 255))],
            [.. Each(2).Select(p => (byte)Facing(ways, p.X / 2, p.Y / 2))], Words(Each(2).Select(p => CubeOf(p.X / 2, p.Y / 2))),
            // (4 × 4 pixels each: the thing with the highest number there)
            [.. Each(4).Select(p => { var most = 0; for (var j = 0; j < 4; j++) for (var i = 0; i < 4; i++) { var t = _thing[(p.Y + j) * W + p.X + i]; if (t == Bedroom.Lights) return (byte)t; most = Math.Max(most, t); } return (byte)most; })]];
    }
    int Facing(V[] ways, int x, int y)
    {
        var o = y * 2 * W + x * 2; if (_shines[o] == 1) return 31; var n = _normal[o]; var soft = n; foreach (var near in new[] { 1, W, W + 1, x > 0 ? -1 : 1, y > 0 ? -W : W }) if (_normal[o + near].Dot(n) > -0.2 && (_at[o + near] - _at[o]).Length < 8) soft += _normal[o + near]; var jog = new V(Sdf.Hash(x, y, 4) - 0.5, Sdf.Hash(x, y, 5) - 0.5, Sdf.Hash(x, y, 6) - 0.5) * 0.14; return Way(ways, (soft.Unit() + jog).Unit());
    }
    int CubeOf(int x, int y)
    {
        var o = y * 2 * W + x * 2; var n = _normal[o]; var at = 0; foreach (var step in new[] { 7.0, 11, 16, 5 }) { var side = new V(Sdf.Hash(x, y, 1) - 0.5, Sdf.Hash(x, y, 2) - 0.5, Sdf.Hash(x, y, 3) - 0.5) * 9.5; side -= n * side.Dot(n); var h = _at[o] + n * step + side; int cx = Math.Clamp((int)Math.Floor((h.X + 20) / Cube), 0, CX - 1), cy = Math.Clamp((int)Math.Floor((h.Y + 150) / Cube), 0, CY - 1), cz = Math.Clamp((int)Math.Floor(h.Z / Cube), 0, CZ - 1); at = (cz * CY + cy) * CX + cx; if (_solid[at] == 0) break; } return at;
    }
    // Where she can walk: the floor in squares of 10, 60 along, 26 deep from y = -110
    static byte[] Walk(Room r)
    {
        var walk = new byte[60 * 26]; for (var y = 0; y < 26; y++) for (var x = 0; x < 60; x++) { var ok = true; foreach (var h in new[] { 12.0, 34 }) { var p = new V(x * 10 + 5, y * 10 - 105, h); if (p.X < 28 || p.X > 572 || p.Y > 172) ok = false; foreach (var s in r.Solids) if (!s.Walls && s.Hi.Z > 7 && s.Lo.Z < h + 4 && p.X > s.Lo.X - 18 && p.X < s.Hi.X + 18 && p.Y > s.Lo.Y - 18 && p.Y < s.Hi.Y + 18) { var c = new V(Math.Clamp(p.X, s.Lo.X, s.Hi.X), Math.Clamp(p.Y, s.Lo.Y, s.Hi.Y), h); if (Math.Max((p - c).Length, s.Shape(p)) < 15) ok = false; } } walk[y * 60 + x] = (byte)(ok ? 1 : 0); } return walk;
    }
    // A room, all of it in one file: the parts greenhill.s calls RO_…
    public void Write(string folder, Room r, V[] ways)
    {
        var ways1 = r.Parts.Select(p => p.Ways.Select((q, k) => k == 0 ? this : Bake(q, (p.X, p.Y, p.W, p.H))).ToArray()).ToArray(); IEnumerable<C> Of(Baker b, int x, int y, int w, int h) { for (var j = y; j < y + h; j++) for (var i = x; i < x + w; i++) yield return b._colour[j * W + i]; }
        Closest([.. _colour, .. r.Parts.SelectMany((p, i) => ways1[i].Skip(1).SelectMany(b => Of(b, p.X, p.Y, p.W, p.H)))], 256, out var pal); var all = Look(pal, ways, (0, 0, W, H)); var walk = Walk(r);
        var looks = r.Parts.Select((p, i) => ways1[i].Select(b => b.Look(pal, ways, (p.X, p.Y, p.W, p.H))).ToArray()).ToArray();
        // which cubes there are in each 32 × 32 pixels, however the room looks: 241 starts, then the cubes
        var buckets = Enumerable.Range(0, 20 * 12).Select(_ => new SortedSet<int>()).ToArray(); void Cubes(byte[] c, int x0, int y0, int w) { for (var k = 0; k < c.Length / 2; k++) buckets[(y0 / 2 + k / (w / 2)) / 16 * 20 + (x0 / 2 + k % (w / 2)) / 16].Add(c[k * 2] << 8 | c[k * 2 + 1]); } Cubes(all[4], 0, 0, W); for (var i = 0; i < looks.Length; i++) foreach (var l in looks[i]) Cubes(l[4], r.Parts[i].X, r.Parts[i].Y, r.Parts[i].W);
        var starts = new List<int> { 0 }; foreach (var b in buckets) starts.Add(starts[^1] + b.Count); var list = Words(starts.Concat(buckets.SelectMany(b => b)));
        byte[] Name(string id) => [.. Encoding.ASCII.GetBytes(id), .. new byte[10 - id.Length]]; byte[] stands = [.. r.Things.SelectMany(t => (byte[])[.. Words([(int)t.X, (int)t.Y, t.Way]), .. Name(t.Id)])], bulbs = Words(r.Bulbs.SelectMany(b => { var q = Eye.See(b.At); return (int[])[(int)Math.Round(q.X), (int)Math.Round(q.Y), b.Colour]; }).Append(-1));
        byte[][] main = [Words(pal.Select(Rgb)), .. all[..5], _solid, list, all[5], walk, stands, bulbs, Words(r.Shine.SelectMany(l => (int[])[(int)l.At.X, (int)l.At.Y, (int)l.At.Z, l.Much]))]; var at = 4 * (main.Length + 1) + main.Sum(m => Even(m).Length);
        // its parts: how many; where each is; there: x, y, how wide, how high, and where each of its looks is; there: as above, and which cubes and squares of the floor change
        var parts = new MemoryStream(); var groups = new List<byte[]>(); var from = at + 4 + r.Parts.Count * 4; W16(parts, 0); W16(parts, r.Parts.Count); foreach (var (p, i) in r.Parts.Select((p, i) => (p, i)))
        {
            var walks = p.Ways.Select(Walk).ToArray(); int[] cubes = [.. Enumerable.Range(0, _solid.Length).Where(k => ways1[i].Any(b => b._solid[k] != _solid[k]))], squares = [.. Enumerable.Range(0, walk.Length).Where(k => walks.Any(b => b[k] != walk[k]))]; W16(parts, from >> 16); W16(parts, from); var inner = new List<byte[]>(); var here = from + 8 + p.Ways.Length * 4;
            for (var k = 0; k < p.Ways.Length; k++) { var l = looks[i][k]; inner.Add(File1(here, [], [.. l, Words(cubes.SelectMany(c => (int[])[c, ways1[i][k]._solid[c]]).Prepend(cubes.Length)), Words(squares.SelectMany(c => (int[])[c, walks[k][c]]).Prepend(squares.Length))])); here += inner[^1].Length; }
            var group = new MemoryStream(); group.Write(Words([p.X, p.Y, p.W, p.H])); here = from + 8 + p.Ways.Length * 4; foreach (var b in inner) { W16(group, here >> 16); W16(group, here); here += b.Length; } foreach (var b in inner) group.Write(b); groups.Add(group.ToArray()); from += groups[^1].Length;
        }
        foreach (var g in groups) parts.Write(g); File.WriteAllBytes(Path.Combine(folder, r.Name + ".room"), File1(0, [], [.. main, parts.ToArray()])); if (r.Things.Count > 0) for (var y = 25; y >= 0; y--) Console.WriteLine(string.Concat(Enumerable.Range(0, 60).Select(x => walk[y * 60 + x] == 1 ? '.' : '#')));
    }
    // Somebody: 65536 / pixels a unit, how high over her feet her words are; where her torch is (eight ways, three arms: along x, y, z,
    // sixteenths, 0); where each picture is. A picture: left, top (from her feet), wide, high; where its four parts are: colours (words,
    // $F81F nothing), which way each pixel faces (31 it shines, 255 nothing), for each 2 × 2 which way the torch meets (31 it does not light her, 255 nothing), and each row's from and how many
    public static void WritePerson(string folder, Person p, V[] ways)
    {
        var tones = p.Pictures.Values.SelectMany(q => Enumerable.Range(0, q.On.Length).Where(i => q.On[i]).Select(i => q.Colour[i])).ToArray(); Closest(tones, 255, out var skin); var head = new MemoryStream(); var scale = (int)Math.Round(65536 / p.Size); W16(head, scale >> 16); W16(head, scale); W16(head, 0); W16(head, (int)p.Tall);
        for (var way = 0; way < 8; way++) for (var arm = 0; arm < 3; arm++) { var l = p.Lens(arm); double a = way * Math.PI / 4; foreach (var v in new[] { l.X * Math.Cos(a) - l.Y * Math.Sin(a), l.X * Math.Sin(a) + l.Y * Math.Cos(a), l.Z, 0 }) W16(head, (int)Math.Round(v * 16)); }
        var at = (int)head.Length + Person.Ways * Person.Poses * 4; var pieces = new List<byte[]>(); var there = new Dictionary<Person.Picture, int>(); for (var way = 0; way < Person.Ways; way++) for (var k = 0; k < Person.Poses; k++)
        {
            var q = p.Pictures[(way, k)]; if (there.TryGetValue(q, out var same)) { W16(head, same >> 16); W16(head, same); continue; } there[q] = at;                         // (the same picture is only there once)
            int w = p.Wide, h = p.High, x0 = w, x1 = 0, y0 = h, y1 = 0; for (var i = 0; i < q.On.Length; i++) if (q.On[i]) { x0 = Math.Min(x0, i % w); x1 = Math.Max(x1, i % w + 1); y0 = Math.Min(y0, i / w); y1 = Math.Max(y1, i / w + 1); } if (x1 == 0) (x0, x1, y0, y1) = (p.FootX, p.FootX + 4, p.FootY - 4, p.FootY);
            x0 &= ~3; y0 &= ~1; x1 = Math.Min(w, x1 + 3 & ~3); y1 = Math.Min(h, y1 + 1 & ~1); int pw = x1 - x0, ph = y1 - y0; int At(int k) => (y0 + k / pw) * w + x0 + k % pw; var colours = Words(Enumerable.Range(0, pw * ph).Select(k => q.On[At(k)] ? Rgb(skin[Near(skin, q.Colour[At(k)])]) is var c && c == 0xF81F ? 0xF81E : c : 0xF81F)); byte[] facing = [.. Enumerable.Range(0, pw * ph).Select(k => q.On[At(k)] ? q.Shines[At(k)] ? (byte)31 : (byte)Way(ways, q.Normal[At(k)]) : (byte)255)];
            byte[] half = [.. Enumerable.Range(0, pw * ph / 4).Select(k => { int x = k % (pw / 2) * 2, y = k / (pw / 2) * 2; var seen = facing[y * pw + x] != 255 ? facing[y * pw + x] : facing[y * pw + x + 1]; return seen == 255 || p.Lit ? seen : (byte)31; })]; var rows = Words(Enumerable.Range(0, ph).SelectMany(y => { int a = 0, b = pw; while (a < b && facing[y * pw + a] == 255) a++; while (b > a && facing[y * pw + b - 1] == 255) b--; return (int[])[a, b - a]; }));
            pieces.Add(File1(at, Words([x0 - p.FootX, y0 - p.FootY, pw, ph]), colours, facing, half, rows)); W16(head, at >> 16); W16(head, at); at += pieces[^1].Length;
        }
        using var f = File.Create(Path.Combine(folder, p.Name + ".bin")); f.Write(head.ToArray()); foreach (var b in pieces) f.Write(b); Console.WriteLine($"{p.Name} {f.Length / 1e6:0.00} MB");
    }
    static int[] Closest(C[] all, int most, out C[] pal)
    {
        var rnd = new Random(4); var some = Enumerable.Range(0, 20000).Select(_ => all[rnd.Next(all.Length)]).ToArray(); var p = Enumerable.Range(0, most).Select(k => some[k * (20000 / most)]).ToArray();
        for (var round = 0; round < 16; round++) { var which = new int[some.Length]; Parallel.For(0, some.Length, k => which[k] = Near(p, some[k])); var sum = new (double R, double G, double B, int N)[most]; for (var k = 0; k < some.Length; k++) { var q = which[k]; sum[q] = (sum[q].R + some[k].R, sum[q].G + some[k].G, sum[q].B + some[k].B, sum[q].N + 1); } for (var k = 0; k < most; k++) p[k] = sum[k].N > 0 ? new C(sum[k].R / sum[k].N, sum[k].G / sum[k].N, sum[k].B / sum[k].N) : some[rnd.Next(some.Length)]; }
        pal = p; var into = new int[all.Length]; Parallel.For(0, all.Length, k => into[k] = Near(p, all[k])); return into;
    }
    static int Near(C[] p, C c) { var b = 0; var m = 9.0; for (var k = 0; k < p.Length; k++) { double r = p[k].R - c.R, g = p[k].G - c.G, l = p[k].B - c.B, d = r * r * 0.8 + g * g * 1.2 + l * l * 0.7; if (d < m) (m, b) = (d, k); } return b; }
    static void W16(Stream s, int v) { s.WriteByte((byte)(v >> 8)); s.WriteByte((byte)v); }
    public static byte Byte(double v) => (byte)(Math.Clamp(v, 0, 1) * 255);
    public static int Rgb(C c) { int Q(double v, int m) => Math.Clamp((int)Math.Round(v * m), 0, m); return Q(c.R, 31) << 11 | Q(c.G, 63) << 5 | Q(c.B, 31); }
    public static void Lights(string folder)
    {
        void File1(string name, byte[] data) => File.WriteAllBytes(Path.Combine(folder, name), data);
        // a soft round light, sixteen steps; and the torch's beam, from its left edge
        var soft = new byte[64 * 64]; var beam = new byte[64 * 64]; for (var j = 0; j < 64; j++) for (var i = 0; i < 64; i++) { double q = Math.Sqrt((i - 31.5) * (i - 31.5) + (j - 31.5) * (j - 31.5)) / 32, t = (Bayer[(j & 7) * 8 + (i & 7)] + 0.5) / 64; var k = (int)(Math.Pow(Math.Max(0, 1 - q), 1.8) * 15 + t); soft[j * 64 + i] = (byte)(k <= 0 ? 0 : 192 + Math.Min(15, k)); double along = (i + 0.5) / 64, across = Math.Abs(j - 31.5) / (2.5 + along * 26); var b = Math.Max(0, 1 - across * across) * Math.Pow(1 - along, 0.8) * Math.Min(1, along * 14) * 11; k = (int)(b + t); beam[j * 64 + i] = (byte)(k <= 0 ? 0 : 192 + Math.Min(15, k)); }
        File1("glow.bin", soft); File1("beam.bin", beam);
        // how strong the torch is, by how far from its middle: 128 × 128 words, 32 times 0 – 23
        var cookie = new MemoryStream(); for (var j = 0; j < 128; j++) for (var i = 0; i < 128; i++) { double q = Math.Sqrt((i - 64) * (i - 64) + (j - 64) * (j - 64)) / 28.0; var e = 23 * (0.80 * Sdf.Step(1.06, 0.52, q) + 0.08 * Math.Cos(Math.Min(q, 1) * 9) * Sdf.Step(1.0, 0.7, q) + 0.17 * Sdf.Step(1.36, 0.5, q)); W16(cookie, Math.Clamp((int)(e + (Bayer[(j & 7) * 8 + (i & 7)] + 0.5) / 64), 0, 23) * 32); } File1("torch.bin", cookie.ToArray());
    }
    // What it will look like, here with sums the game does by its palette; and with a torch at the window
    public void Preview(string folder, Room r)
    {
        Directory.CreateDirectory(folder); double[][] lights = [[20, 24, 42], [34, 42, 68], [56, 72, 108], [92, 104, 128], [140, 118, 98], [186, 144, 98], [230, 178, 112], [276, 216, 134]];
        void Save(string name, Func<int, C> f) { var rgb = new byte[N * 3]; Parallel.For(0, N, o => { var c = f(o); rgb[o * 3] = (byte)(Math.Clamp(c.R, 0, 1) * 255); rgb[o * 3 + 1] = (byte)(Math.Clamp(c.G, 0, 1) * 255); rgb[o * 3 + 2] = (byte)(Math.Clamp(c.B, 0, 1) * 255); }); Png(Path.Combine(folder, name), W, H, rgb); }
        Save("colour.png", o => _colour[o]); C Lit(int o, int state) { if (_shines[o] == 1 || _shines[o] == 2 && state == 1) return _colour[o]; var l = lights[LevelAt(o, state)]; return new C(_colour[o].R * l[0] / 256, _colour[o].G * l[1] / 256, _colour[o].B * l[2] / 256); }
        Save("off.png", o => Lit(o, 0)); Save("on.png", o => Lit(o, 1));
        V hand = new(250, 20, 62), at = _at[150 * W + 300]; var dir = (at - hand).Unit(); Save("torch.png", o => { var c = Lit(o, 0); if (_shines[o] == 1) return c; var to = _at[o] - hand; var d = to.Length; to = to * (1 / d); var cone = Sdf.Step(0.955, 0.992, to.Dot(dir)) + Sdf.Step(0.80, 1.0, to.Dot(dir)) * 0.10; if (cone <= 0) return c; var nl = Math.Max(0, -_normal[o].Dot(to)); if (Trace(r.Solids, hand, to, d - 2, true).Hit is not null) return c; var k = cone * nl * 1.25; return c + new C(_colour[o].R * k * 1.05, _colour[o].G * k * 0.95, _colour[o].B * k * 0.74); });
        Save("normal.png", o => new C(_normal[o].X * 0.5 + 0.5, _normal[o].Z * 0.5 + 0.5, -_normal[o].Y * 0.5 + 0.5)); Save("things.png", o => _thing[o] == 0 ? _colour[o] * 0.3 : Sdf.Mix(_colour[o], new C(Sdf.Hash(_thing[o], 1, 1), Sdf.Hash(_thing[o], 2, 1), Sdf.Hash(_thing[o], 3, 1)), 0.7));
    }
    // Somebody, turned eight ways: standing, walking, speaking
    public static void Preview(string folder, Person p)
    {
        int w = p.Wide, h = p.High; int[] poses = [0, 1, 2, 4, 7, 12]; var rgb = new byte[8 * w * poses.Length * h * 3]; for (var way = 0; way < 8; way++) for (var k = 0; k < poses.Length; k++)
        { var q = p.Pictures[(way, 0)]; var over = poses[k] > 10 ? p.Pictures[(way, poses[k])] : null; if (over is null) q = p.Pictures[(way, poses[k])]; for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) { var o = ((k * h + y) * 8 * w + way * w + x) * 3; var i = y * w + x; var r = over is not null && over.On[i] ? over : q; var light = r.On[i] ? 0.35 + 0.75 * Math.Max(0, r.Normal[i].Dot(new V(-0.5, -0.65, 0.55).Unit())) : 1; var c = r.On[i] ? r.Colour[i] * (r.Shines[i] ? 1 : light) : new C(0.22, 0.24, 0.28); rgb[o] = Byte(c.R); rgb[o + 1] = Byte(c.G); rgb[o + 2] = Byte(c.B); } }
        Png(Path.Combine(folder, p.Name + ".png"), 8 * w, poses.Length * h, rgb);
    }
    public static void Png(string path, int w, int h, byte[] rgb)
    {
        using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]);
        void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write([(byte)(d.Length >> 24), (byte)(d.Length >> 16), (byte)(d.Length >> 8), (byte)d.Length]); f.Write(b); var c = 0xFFFFFFFF; foreach (var x in b) { c ^= x; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? c >> 1 ^ 0xEDB88320 : c >> 1; } c = ~c; f.Write([(byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c]); }
        Chunk("IHDR", [(byte)(w >> 24), (byte)(w >> 16), (byte)(w >> 8), (byte)w, (byte)(h >> 24), (byte)(h >> 16), (byte)(h >> 8), (byte)h, 8, 2, 0, 0, 0]);
        var raw = new MemoryStream(); using (var z = new ZLibStream(raw, CompressionLevel.Optimal, true)) for (var y = 0; y < h; y++) { z.WriteByte(0); z.Write(rgb, y * w * 3, w * 3); } Chunk("IDAT", raw.ToArray()); Chunk("IEND", []);
    }
}
