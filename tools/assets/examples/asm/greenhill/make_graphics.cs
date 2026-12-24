#:property PublishAot=false
#:property AllowUnsafeBlocks=true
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

var room = Bedroom.Make(); var baked = Baker.Bake(room); var people = new[] { June.Person(), Mara.Person() };
var ways = Baker.Directions(people, output);
baked.Write(output, room, ways); foreach (var p in people) Baker.WritePerson(output, p, ways); Baker.Lights(output); Drawings.Make(output, preview);
var title = Title.Make(); var drawn = Baker.Bake(title); drawn.Write(output, title, ways);
Console.WriteLine($"all {new DirectoryInfo(output).GetFiles().Where(f => f.Extension is ".room" or ".bin" or ".drawing").Sum(f => f.Length) / 1048576.0:0.00} MB");
if (preview is not null)
{
    foreach (var (part, i) in room.Parts.Select((q, i) => (q, i))) for (var k = 1; k < part.Ways.Length; k++) Baker.Bake(part.Ways[k], (part.X, part.Y, part.W, part.H)).Preview(Path.Combine(preview, $"look{i}{k}"), part.Ways[k]);
    baked.Preview(preview, room); drawn.Preview(Path.Combine(preview, "title"), title);
    foreach (var p in people)
    {
        int w = p.Wide, h = p.High; int[] poses = [0, 1, 2, 4, 7, 12]; var rgb = new byte[8 * w * poses.Length * h * 3]; for (var way = 0; way < 8; way++) for (var k = 0; k < poses.Length; k++)
        { var q = p.Pictures[(way, 0)]; var over = poses[k] > 10 ? p.Pictures[(way, poses[k])] : null; if (over is null) q = p.Pictures[(way, poses[k])]; for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) { var o = ((k * h + y) * 8 * w + way * w + x) * 3; var i = y * w + x; var r = over is not null && over.On[i] ? over : q; var light = r.On[i] ? 0.35 + 0.75 * Math.Max(0, r.Normal[i].Dot(new V(-0.5, -0.65, 0.55).Unit())) : 1; var c = r.On[i] ? r.Colour[i] * (r.Shines[i] ? 1 : light) : new C(0.22, 0.24, 0.28); rgb[o] = Baker.Byte(c.R); rgb[o + 1] = Baker.Byte(c.G); rgb[o + 2] = Baker.Byte(c.B); } }
        Baker.Png(Path.Combine(preview, p.Name + ".png"), 8 * w, poses.Length * h, rgb);
    }
}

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
sealed class Lamp { public V At; public double Radius; public C Colour; public V? Aim; public double Wide = 1; public bool Switched; }
// (Parts: places of a room, in pixels, that can look different ways: each way a room of its own, the first the room itself)
sealed class Room { public List<(int X, int Y, int W, int H, Room[] Ways)> Parts = []; public List<(V At, int Colour)> Bulbs = []; public string Name = ""; public List<Solid> Solids = []; public List<Lamp> Lamps = []; public List<(string Id, double X, double Y, int Way)> Things = []; public double Width = 600, Near = -140, Deep = 200, High = 250; }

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

// ── June's corner ──
static class Bedroom
{
    static readonly C[] Quilt = [new(0.62, 0.22, 0.20), new(0.24, 0.36, 0.52), new(0.72, 0.56, 0.26), new(0.30, 0.44, 0.34), new(0.66, 0.60, 0.50), new(0.45, 0.28, 0.42), new(0.70, 0.42, 0.24)];
    static C Concrete(V p, C basic) { var n = Sdf.Fbm(p, 0.022); var f = Sdf.Fbm(p + new V(40, 7, 3), 0.13); return Sdf.Mix(basic * 0.70, basic * 1.16, n * 0.9 + f * 0.5 - 0.22); }
    static C Steel(V p, C basic) => basic * (0.78 + Sdf.Fbm(p, 0.08) * 0.5);
    static C Wood(V p, double u, double w, double tone) => new C(0.56, 0.40, 0.25) * (0.60 + Sdf.Noise(u * 0.05, w * 0.55, 3) * 0.5 + Sdf.Noise(u * 0.13, w * 1.3, 8) * 0.2 + tone * 0.25);
    const double RoughSize = 1.6;
    static double Rough(V p) => Sdf.Fbm(p, 0.10) * RoughSize + Sdf.Fbm(p, 0.42) * 0.8;
    // The things that can be pointed at, by number (0 nothing)
    public const int Window = 1, Drawings = 2, Crayons = 3, LampThing = 4, Door = 5, Bed = 6, Mole = 7, Pipe = 8, Lights = 9, Days = 10, Blocks = 11; public enum DoorIs { Shut, Open, Blocked, Ajar }

    public static Room Make()
    {
        var r = Look(DoorIs.Shut, true); r.Parts = [(448, 48, 192, 256, [r, Look(DoorIs.Open, true), Look(DoorIs.Blocked, true), Look(DoorIs.Ajar, true)]), (264, 192, 64, 64, [r, Look(DoorIs.Shut, false)])]; return r;
    }
    static Room Look(DoorIs doorIs, bool pile)
    {
        var r = new Room { Name = "bedroom" }; var s = r.Solids; double W = r.Width, deep = r.Deep, high = r.High; var opened = doorIs is DoorIs.Open or DoorIs.Blocked;
        r.Things = [("window", 330, 128, 2), ("drawings", 232, 128, 2), ("crayons", 408, 96, 2), ("lamp", 452, 96, 2), ("door", 540, 150, 2), ("bed", 130, 84, 2), ("mole", 78, 84, 2), ("pipe", 256, 138, 2), ("lights", 300, 128, 2), ("days", 456, 96, 2), ("blocks", 312, 128, 3)];
        Solid Add(V lo, V hi, Func<V, double> shape, Func<V, V, C> colour) { var o = new Solid(lo, hi, shape, colour); s.Add(o); return o; }

        // ── The walls and the floor ──
        C Paint(V p, double u)
        {
            var upper = new C(0.70, 0.67, 0.58); var lower = new C(0.33, 0.47, 0.43); var bare = Concrete(p, new C(0.60, 0.57, 0.53)); var c = p.Z > 111 ? upper : p.Z > 106 ? new C(0.20, 0.27, 0.26) : lower;
            c = c * (0.84 + Sdf.Fbm(p, 0.03) * 0.34); var worn = Sdf.Fbm(p + new V(11, 0, 77), 0.030) + (p.Z < 26 ? (26 - p.Z) * 0.010 : 0) + Sdf.Noise(u * 0.4, p.Z * 0.4, 2) * 0.05; c = Sdf.Mix(c, bare, Sdf.Step(0.625, 0.645, worn));
            if (Math.Abs(worn - 0.625) < 0.006) c *= 0.72;
            var run = Sdf.Noise(u * 0.16, p.Z * 0.012, 5) * Sdf.Noise(u * 0.5, p.Z * 0.02, 9); return Sdf.Mix(c, new C(0.38, 0.24, 0.15), Sdf.Step(0.42, 0.75, run) * Sdf.Step(60, 215, p.Z) * 0.55);         // rust, down from the pipes
        }
        double Seams(double u, double z) { double a = Math.Abs(u / 150 - Math.Round(u / 150)) * 150, b = Math.Abs(z - 125); return Math.Max(0, 1.3 - a) * 1.1 + Math.Max(0, 1.1 - b) * 0.9; }
        double Holes(double u, double z) { double a = u - Math.Floor(u / 75) * 75 - 37.5, b = z - Math.Floor(z / 62.5) * 62.5 - 31; return Math.Max(0, 2.6 - Math.Sqrt(a * a + b * b)) * 1.2; }
        var back = Add(new V(-10, 196, 0), new V(W + 10, 214, high), p => { var wall = 200 + Seams(p.X, p.Z) + Holes(p.X, p.Z) - p.Y; return doorIs == DoorIs.Shut ? wall : Math.Max(wall, -Sdf.Box(p, new V(540, 206, 97), new V(44, 20, 98), 10)); }, (p, n) => Chalk(p, Sdf.Mix(Paint(p, p.X), new C(0.18, 0.17, 0.16), Holes(p.X, p.Z) * 0.6))); back.Bump = Rough; back.Walls = true;
        back.Thing = p => p.X is > 280 and < 380 && p.Z is > 92 and < 188 ? Window : p.X is > 424 and < 484 && p.Z is > 116 and < 168 ? Days : 0;
        var left = Add(new V(-14, -160, 0), new V(2, 212, high), p => p.X + Seams(p.Y + 40, p.Z), (p, n) => Paint(p + new V(0, 0, 0), p.Y + 300)); left.Bump = Rough; left.Walls = true;
        var right = Add(new V(W - 2, -160, 0), new V(W + 14, 212, high), p => W - p.X + Seams(p.Y + 40, p.Z), (p, n) => Paint(p, p.Y + 700)); right.Bump = Rough; right.Walls = true;
        var floor = Add(new V(-10, -220, -8), new V(W + 10, 212, 2), p => p.Z + Math.Max(0, 1.2 - Math.Abs(p.X / 200 - Math.Round(p.X / 200)) * 200) + Math.Max(0, 1.2 - Math.Abs((p.Y + 30) / 130 - Math.Round((p.Y + 30) / 130)) * 130), (p, n) =>
        {
            var c = Concrete(p, new C(0.52, 0.49, 0.45)); var crack = Math.Abs(Sdf.Fbm(p + new V(300, 20, 0), 0.018) - 0.47); c = Sdf.Mix(new C(0.16, 0.15, 0.14), c, Sdf.Step(0.0, 0.006, crack)); var stain = Sdf.Fbm(p + new V(9, 500, 0), 0.014); return Sdf.Mix(c, c * 0.62, Sdf.Step(0.52, 0.66, stain));
        }); floor.Bump = p => Sdf.Fbm(p, 0.2) * 1.0; floor.Walls = true;
        Add(new V(-10, -220, high), new V(W + 10, 212, high + 8), p => high - p.Z, (p, n) => new C(0.42, 0.41, 0.38)).Walls = true;

        // What she has drawn on the wall: a window, and how many days
        C Chalk(V p, C wall)
        {
            double u = p.X, z = p.Z; var white = new C(0.92, 0.91, 0.86); if (u is > 276 and < 386 && z is > 88 and < 192)
            {
                double x0 = 286, x1 = 374, z0 = 98, z1 = 182, hill = 118 + 24 * Math.Exp(-Math.Pow((u - 322) / 30, 2)) + 7 * Math.Sin(u * 0.055); var inside = u > x0 && u < x1 && z > z0 && z < z1;
                if (inside)
                {
                    if (z > hill) wall = Sdf.Mix(wall, new C(0.40, 0.62, 0.86), Sdf.Crayon(u, z, 0.5, 4.6, 1, 0.56) * 0.80 * Sdf.Step(hill, hill + 5, z));
                    else { var got = Sdf.Step(352, 332, u + (z - 110) * 0.7 + Sdf.Noise(u * 0.2, z * 0.2, 4) * 16); wall = Sdf.Mix(wall, new C(0.24, 0.60, 0.22), Sdf.Crayon(u, z, 1.15, 3.8, 2, 0.70) * got * 0.95); }      // (she ran out of green)
                    wall = Sdf.Mix(wall, new C(0.13, 0.42, 0.14), Sdf.Step(2.0, 0.7, Math.Abs(z - hill)) * (0.5 + 0.6 * Sdf.Noise(u * 1.5, z * 1.5, 6)));
                    double sx = u - 354, sz = z - 164, sr = Math.Sqrt(sx * sx + sz * sz); if (sr < 11) wall = Sdf.Mix(wall, new C(0.98, 0.80, 0.18), Sdf.Crayon(u, z, 2.3, 3.2, 3, 0.86)); var ray = Math.Atan2(sz, sx) / (Math.PI * 2) * 11; if (sr is > 13 and < 20 && Math.Abs(ray - Math.Round(ray)) * sr * 0.57 < 1.3) wall = Sdf.Mix(wall, new C(0.98, 0.78, 0.16), 0.85);
                    foreach (var (fx, fz, c) in new[] { (300.0, 116.0, new C(0.86, 0.24, 0.30)), (311, 124, new C(0.94, 0.70, 0.80)), (326, 113, new C(0.86, 0.24, 0.30)) }) wall = Sdf.Mix(wall, c, Sdf.Step(2.8, 1.4, Math.Sqrt((u - fx) * (u - fx) + (z - fz) * (z - fz))) * 0.95);
                }
                foreach (var (ax, az, bx, bz) in new[] { (x0, z0, x1 + 1.5, z0 + 1), (x1, z0 - 1, x1 + 1, z1), (x1 + 2, z1 + 1, x0 - 1, z1 - 1), (x0, z1 + 1, x0 - 1, z0 - 2), (330.0, z0, 329.0, z1), (x0, 141.0, x1, 139.0), (x0 - 7, z0 - 4, x1 + 8, z0 - 3) }) wall = Sdf.Mix(wall, white, Math.Max(Sdf.Line(u, z, ax, az, bx, bz, 2.5, 11), Sdf.Line(u + 1.1, z - 0.8, ax, az, bx, bz, 1.6, 12) * 0.7));
            }
            if (u is > 426 and < 486 && z is > 114 and < 170) for (var row = 0; row < 4; row++) for (var k = 0; k < 4; k++)
            {
                if (row == 3 && k > 1) break; double bx = 430 + k * 13.5, bz = 157 - row * 12.5; for (var t = 0; t < 4; t++) { if (row == 3 && k == 1 && t > 1) break; wall = Sdf.Mix(wall, white, Sdf.Line(u, z, bx + t * 2.3, bz, bx + t * 2.3 + (Sdf.Hash(row, k, t) - 0.5) * 1.6, bz + 8, 0.95, row * 9 + k)); }
                if (row < 3 || k == 0) wall = Sdf.Mix(wall, white, Sdf.Line(u, z, bx - 1.8, bz + 1, bx + 9, bz + 7, 0.95, 40 + k));
            }
            return wall;
        }

        // ── Pipes ── (one comes down between the bed and the window: it is the one that knocks)
        var lagged = Add(new V(-10, 172, 210), new V(W + 10, 200, 240), p => Math.Min(new V(0, p.Y - 186, p.Z - 226).Length - 11 - 0.5 * Math.Sin(p.X * 0.9 + p.Z * 0.6), new V(0, Math.Max(0, Math.Abs(p.X / 118 - Math.Round(p.X / 118)) * 118 - 3), new V(0, p.Y - 186, p.Z - 226).Length - 12.6).Length - 0.4), (p, n) => Math.Abs(p.X / 118 - Math.Round(p.X / 118)) * 118 < 3.4 ? Steel(p, new C(0.40, 0.38, 0.36)) : new C(0.70, 0.64, 0.52) * (0.72 + Sdf.Fbm(p, 0.09) * 0.5 - (Math.Sin(p.X * 0.9 + p.Z * 0.6) < -0.8 ? 0.16 : 0)));
        Add(new V(-10, 184, 200), new V(W + 10, 200, 212), p => new V(0, p.Y - 193, p.Z - 206).Length - 3.6, (p, n) => Sdf.Mix(new C(0.62, 0.36, 0.22), new C(0.30, 0.50, 0.42), Sdf.Step(0.5, 0.65, Sdf.Fbm(p, 0.06))) * (0.8 + Sdf.Fbm(p, 0.2) * 0.4));
        var pipe = Add(new V(244, 180, 0), new V(268, 200, 214), p => Math.Min(new V(p.X - 256, p.Y - 191, 0).Length - 5, Math.Min(Sdf.Cylinder(p, new V(256, 191, 92), 7.4, 5, 1), Math.Min(Sdf.Cylinder(p, new V(256, 191, 170), 7.4, 4, 1), Sdf.Cylinder(p, new V(256, 191, 3), 9, 3, 1)))), (p, n) => Sdf.Mix(new C(0.62, 0.20, 0.15), new C(0.40, 0.30, 0.25), Sdf.Step(0.50, 0.60, Sdf.Fbm(p, 0.09))) * (0.75 + Sdf.Fbm(p, 0.3) * 0.5)); pipe.Thing = _ => Pipe;
        var wheel = Add(new V(238, 168, 104), new V(274, 190, 140), p => { double x = p.X - 256, z = p.Z - 122, q = Math.Sqrt(x * x + z * z), a = Math.Atan2(z, x); var d = new V(q - 12.5, p.Y - 174, 0).Length - 1.9; for (var k = 0; k < 2; k++) d = Math.Min(d, Math.Max(new V(Math.Abs(k == 0 ? x : z), p.Y - 174, 0).Length - 1.4, q - 12.5)); return Math.Min(d, Sdf.Capsule(p, new V(256, 172, 122), new V(256, 190, 122), 2.2)); }, (p, n) => Steel(p, new C(0.66, 0.52, 0.20))); wheel.Thing = _ => Pipe;

        // ── The bunk ──
        double[] px = [24, 206], py = [112, 192]; C frame = new(0.40, 0.44, 0.46);
        foreach (var x in px) foreach (var y in py) Add(new V(x - 5, y - 5, 0), new V(x + 5, y + 5, 182), p => Math.Min(Sdf.Cylinder(p, new V(x, y, 89), 3, 89, 1.4), Sdf.Ball(p, new V(x, y, 178), 3.8)), (p, n) => Sdf.Mix(Steel(p, frame), new C(0.42, 0.26, 0.16), Sdf.Step(0.56, 0.66, Sdf.Fbm(p, 0.12)))).Thing = _ => Bed;
        foreach (var z in new[] { 36.0, 132.0 }) Add(new V(20, 108, z - 5), new V(210, 196, z + 7), p => Math.Min(Sdf.Box(p, new V(115, 112, z), new V(91, 2, 4), 1), Math.Min(Sdf.Box(p, new V(115, 192, z), new V(91, 2, 4), 1), Math.Min(Sdf.Box(p, new V(24, 152, z), new V(2, 40, 4), 1), Math.Min(Sdf.Box(p, new V(206, 152, z), new V(2, 40, 4), 1), Sdf.Box(p, new V(115, 152, z), new V(90, 40, 1), 0.5))))), (p, n) => Steel(p, frame * 0.94)).Thing = _ => Bed;
        Add(new V(200, 108, 60), new V(212, 196, 84), p => Math.Min(Sdf.Capsule(p, new V(206, 112, 66), new V(206, 192, 66), 1.6), Sdf.Capsule(p, new V(206, 112, 78), new V(206, 192, 78), 1.6)), (p, n) => Steel(p, frame)).Thing = _ => Bed;
        Add(new V(26, 113, 38), new V(204, 191, 58), p => Sdf.Box(p, new V(115, 152, 47), new V(87, 38, 9), 5), (p, n) => new C(0.66, 0.63, 0.56) * (((int)Math.Floor(p.X / 7) & 1) == 0 ? 1 : 0.80) * (0.85 + Sdf.Fbm(p, 0.1) * 0.3)).Thing = _ => Bed;
        double Folds(V p) => Sdf.Noise(p.X * 0.045, p.Y * 0.06, p.Z * 0.05) * 5 + Sdf.Noise(p.X * 0.13, p.Y * 0.10, p.Z * 0.03) * 2.2;
        var quilt = Add(new V(66, 98, 20), new V(206, 194, 72), p => { var top = Sdf.Box(p, new V(134, 151, 54), new V(66, 39, 6.5), 5); var fall = Sdf.Box(p, new V(134, 107.5, 44 - 3 * Math.Sin(p.X * 0.06)), new V(65, 3.2, 17), 2.6); return (Sdf.Smooth(top, fall, 7) - Folds(p) * 0.75 + 1.4) * 0.7; }, (p, n) =>
        {
            double u = p.X, v = p.Y < 111 ? 111 - (62 - p.Z) : p.Y; int a = (int)Math.Floor(u / 19), b = (int)Math.Floor((v + 300) / 19), k = (int)(Sdf.Hash(a, b, 5) * Quilt.Length) % Quilt.Length; double fu = u / 19 - a, fv = (v + 300) / 19 - b; var c = Quilt[k]; var kind = Sdf.Hash(a, b, 8);
            if (kind < 0.25) c *= Math.Sin(fu * Math.PI * 8) > 0 ? 1.1 : 0.74; else if (kind < 0.45) { var q = new V((fu * 4) % 1 - 0.5, (fv * 4) % 1 - 0.5, 0).Length; if (q < 0.22) c = Sdf.Mix(c, new C(0.92, 0.88, 0.78), 0.85); } else if (kind < 0.6 && ((int)(fu * 5) + (int)(fv * 5) & 1) == 0) c *= 0.72;
            var seam = Math.Min(Math.Min(fu, 1 - fu), Math.Min(fv, 1 - fv)) * 19; if (seam < 0.9) c *= 0.62; else if (seam is > 1.5 and < 2.4 && ((int)Math.Floor((u + v) / 1.9) & 1) == 0) c = Sdf.Mix(c, new C(0.94, 0.90, 0.80), 0.65); return c * (0.86 + Sdf.Fbm(p, 0.3) * 0.28);
        }); quilt.Thing = _ => Bed;
        Add(new V(26, 116, 52), new V(72, 190, 78), p => Sdf.Smooth(Sdf.Egg(p, new V(48, 153, 63), new V(21, 34, 9)), Sdf.Box(p, new V(48, 153, 61), new V(17, 29, 4), 4), 6) + Sdf.Noise(p.X * 0.1, p.Y * 0.1, p.Z * 0.1) * 2 - 1, (p, n) => Sdf.Mix(new C(0.86, 0.83, 0.74), new C(0.52, 0.62, 0.74), Math.Abs(p.Y / 9 - Math.Round(p.Y / 9)) < 0.12 ? 0.8 : 0)).Thing = _ => Bed;
        // the mole, of cloth
        V m = new(76, 134, 62); var mole = Add(m + new V(-20, -20, -6), m + new V(22, 20, 36), p =>
        {
            var q = p - m; var d = Sdf.Smooth(Sdf.Egg(q, new V(0, 0, 10), new V(12, 11, 13)), Sdf.Egg(q, new V(1, -5, 21), new V(8.4, 9, 7.6)), 5); d = Math.Min(d, Sdf.Smooth(Sdf.Capsule(q, new V(1, -11, 20), new V(1.5, -15.5, 19.6), 2.7), 99, 1)); d = Math.Min(d, Sdf.Ball(q, new V(1.5, -18, 20.2), 2.3));
            foreach (var side in new[] { -1, 1 }) { d = Math.Min(d, Sdf.Egg(q, new V(side * 12.5, -7, 12), new V(4.6, 3.4, 5.4))); d = Math.Min(d, Sdf.Egg(q, new V(side * 7, -12, 1.5), new V(4.2, 6.0, 3))); d = Math.Min(d, Sdf.Ball(q, new V(1 + side * 3.4, -12.8, 23.6), 1.25)); } return d;
        }, (p, n) => { var q = p - m; if ((q - new V(1.5, -18, 20.2)).Length < 2.8) return new C(0.86, 0.46, 0.50); foreach (var side in new[] { -1, 1 }) { if ((q - new V(1 + side * 3.4, -12.8, 23.6)).Length < 1.7) return new C(0.05, 0.05, 0.06); if (Sdf.Egg(q, new V(side * 12.5, -7, 12), new V(4.6, 3.4, 5.4)) < 0.5 || Sdf.Egg(q, new V(side * 7, -12, 1.5), new V(4.2, 6.0, 3)) < 0.5) return new C(0.84, 0.58, 0.56); } var patch = q.X > 4 && q.Z is > 5 and < 13 && q.Y < -4 && q.X < 11; return patch ? new C(0.66, 0.30, 0.24) * (0.8 + Sdf.Noise(p.X, p.Y, p.Z) * 0.4) : new C(0.24, 0.23, 0.29) * (0.75 + Sdf.Fbm(p, 0.7) * 0.6); }); mole.Bump = p => Sdf.Noise(p.X * 1.3, p.Y * 1.3, p.Z * 1.3) * 0.9; mole.Thing = _ => Mole;
        // up on the other bed: what there is no room for
        Add(new V(30, 122, 132), new V(100, 186, 172), p => Math.Min(Sdf.Box(p, new V(64, 154, 152), new V(31, 26, 17), 3.5), Sdf.Capsule(p, new V(56, 127, 158), new V(72, 127, 158), 1.4)), (p, n) => Math.Abs(p.X - 43) < 2.6 || Math.Abs(p.X - 85) < 2.6 ? new C(0.34, 0.20, 0.12) : Math.Abs(p.Z - 153) < 0.7 ? new C(0.16, 0.10, 0.07) : new C(0.52, 0.33, 0.20) * (0.78 + Sdf.Fbm(p, 0.12) * 0.45)).Thing = _ => Bed;
        Add(new V(100, 118, 132), new V(160, 190, 162), p => Sdf.Box(p, new V(130, 153, 146), new V(26, 30, 12), 1), (p, n) => n.Y < -0.6 && p.X is > 112 and < 148 && p.Z is > 139 and < 153 ? new C(0.82, 0.78, 0.68) * (((int)(p.Z / 2.6) & 1) == 0 && p.X < 142 ? 0.62 : 1) : Math.Abs(p.X - 130) < 3 ? new C(0.72, 0.62, 0.42) : new C(0.56, 0.44, 0.30) * (0.8 + Sdf.Fbm(p, 0.09) * 0.4)).Thing = _ => Bed;
        Add(new V(156, 116, 132), new V(204, 192, 160), p => new V(p.X - 180, 0, p.Z - 145).Length - 12.5 + Math.Max(0, Math.Abs(p.Y - 153) - 34) * 2 + Math.Sin(Math.Atan2(p.Z - 145, p.X - 180) * 1 + new V(p.X - 180, 0, p.Z - 145).Length * 1.6) * 0.5, (p, n) => new C(0.38, 0.42, 0.30) * (0.8 + Sdf.Fbm(p, 0.15) * 0.4) * (Math.Abs(Math.Abs(p.Y - 153) - 20) < 3 ? 0.5 : 1)).Thing = _ => Bed;

        // ── The window's curtains ──
        foreach (var (side, x0, x1) in new[] { (-1, 262.0, 290.0), (1, 371.0, 399.0) })
        {
            double mid = (x0 + x1) / 2; double Wide(double z) => 13.5 - 5.5 * Math.Exp(-Math.Pow((z - 128) / 16, 2));  double Centre(double z) => mid + side * 3.6 * Math.Exp(-Math.Pow((z - 128) / 18, 2));
            var cloth = Add(new V(x0 - 6, 182, 84), new V(x1 + 6, 200, 198), p => { var u = (p.X - Centre(p.Z)) / Wide(p.Z); return Math.Max(Math.Max(Math.Abs(p.Y - 193 - 2.6 * Math.Sin(u * 9 + side)) - 0.9, (Math.Abs(u) - 1) * 8), Math.Max(88 + 1.5 * Math.Sin(u * 9) - p.Z, p.Z - 196)) * 0.5; }, (p, n) =>
            {
                var u = (p.X - Centre(p.Z)) / Wide(p.Z) * 13.5; if (Math.Abs(p.Z - 128) < 2.8) return new C(0.84, 0.76, 0.52); var a = ((int)Math.Floor((u + 40) / 3.4) & 1) == 0; var b = ((int)Math.Floor(p.Z / 4.2) & 1) == 0; return (a && b ? new C(0.66, 0.13, 0.13) : a || b ? new C(0.78, 0.42, 0.38) : new C(0.88, 0.80, 0.70)) * (0.86 + Sdf.Fbm(p, 0.2) * 0.25);
            }); cloth.Thing = _ => Window;
        }
        Add(new V(262, 184, 188), new V(404, 200, 202), p => Math.Min(Sdf.Capsule(p, new V(264, 193, 195), new V(400, 193, 195), 1.5), Math.Min(Sdf.Ball(p, new V(263, 193, 195), 3), Sdf.Ball(p, new V(401, 193, 195), 3))), (p, n) => Wood(p, p.X, p.Z, 0.4)).Thing = _ => Window;

        // ── Her drawings ── (paper, a little askew, with tape)
        void Paper(double cx, double cz, double w, double h, double turn, Func<double, double, C, C> draw, int thing = Drawings)
        {
            double ca = Math.Cos(turn), sa = Math.Sin(turn); (double U, double V) At(V p) { double a = p.X - cx, b = p.Z - cz; return (a * ca + b * sa, -a * sa + b * ca); }
            var o = Add(new V(cx - w, 196.8, cz - h), new V(cx + w, 200, cz + h), p => { var (u, v) = At(p); var curl = Math.Max(0, (-v - h / 2 + 5) * 0.16); return Math.Max(Math.Abs(p.Y - 199.0 + curl) - 0.45, Math.Max(Math.Abs(u) - w / 2, Math.Abs(v) - h / 2)) * 0.7; }, (p, n) => { var (u, v) = At(p); if (Math.Abs(u) < 4.5 && v > h / 2 - 3) return new C(0.80, 0.74, 0.52); return draw(u, v, new C(0.90, 0.87, 0.78) * (0.92 + Sdf.Fbm(p, 0.12) * 0.14)); }); o.Thing = _ => thing;
        }
        C red = new(0.84, 0.18, 0.18), blue = new(0.20, 0.36, 0.76), yellow = new(0.96, 0.76, 0.16), black = new(0.14, 0.13, 0.15), brown = new(0.46, 0.28, 0.16), pink = new(0.90, 0.50, 0.60);
        C Person(C c, double u, double v, double x, double y, double tall, C dress, bool eyes = true, bool hair = true)
        {
            c = Sdf.Mix(c, dress, Sdf.Step(tall * 0.20, tall * 0.14, Math.Abs(u - x) - (y + tall * 0.62 - v) * 0.12) * Sdf.Step(y + tall * 0.24, y + tall * 0.28, v) * Sdf.Step(y + tall * 0.66, y + tall * 0.62, v) * Sdf.Crayon(u, v, 1.4, 1.6, 21, 0.85));
            foreach (var k in new[] { -1, 1 }) c = Sdf.Mix(c, black, Math.Max(Sdf.Line(u, v, x + k * tall * 0.07, y + tall * 0.25, x + k * tall * 0.09, y, 0.8, 3), Sdf.Line(u, v, x + k * tall * 0.10, y + tall * 0.56, x + k * tall * 0.30, y + tall * 0.42, 0.8, 4)));
            c = Sdf.Mix(c, black, Sdf.Ring(u, v, x, y + tall * 0.82, tall * 0.15, 0.85, 5)); if (eyes) foreach (var k in new[] { -1, 1 }) c = Sdf.Mix(c, black, Sdf.Step(0.95, 0.5, new V(u - x - k * tall * 0.055, v - y - tall * 0.84, 0).Length)); if (hair) c = Sdf.Mix(c, brown, Sdf.Step(tall * 0.19, tall * 0.16, new V(u - x, v - y - tall * 0.84, 0).Length) * Sdf.Step(y + tall * 0.88, y + tall * 0.92, v) * 0.9); return c;
        }
        Paper(229, 139, 26, 19, 0.06, (u, v, c) => { c = Sdf.Mix(c, brown, Sdf.Step(8.6, 7.4, new V(u + 1, (v + 2) * 1.25, 0).Length) * Sdf.Crayon(u, v, 0.4, 1.7, 5, 0.85)); c = Sdf.Mix(c, pink, Sdf.Step(2.2, 1.4, new V(u + 9, v + 2, 0).Length)); foreach (var x in new[] { -5.0, 5.0 }) c = Sdf.Mix(c, pink, Sdf.Step(2.4, 1.6, new V(u - x, v + 9, 0).Length)); return Sdf.Mix(c, black, Sdf.Step(1.2, 0.6, new V(u + 5, v - 0.5, 0).Length)); });
        Paper(231, 108, 21, 27, -0.09, (u, v, c) => { c = Sdf.Mix(c, red, Sdf.Step(5.4, 4.4, Math.Abs(u) + Math.Max(0, v - 3) * 0.7) * Sdf.Step(-6, -5, v) * Sdf.Step(11, 10, v) * Sdf.Crayon(u, v, 1.3, 1.7, 6, 0.85)); c = Sdf.Mix(c, blue, Sdf.Ring(u, v, 0, 3, 2.2, 0.9, 2)); foreach (var k in new[] { -3.0, 0, 3 }) c = Sdf.Mix(c, k == 0 ? yellow : new C(0.92, 0.46, 0.14), Sdf.Line(u, v, k, -6.4, k * 1.5, -11.4 + Math.Abs(k) * 0.5, 1.1, 8)); return c; });
        Paper(413, 178, 30, 22, -0.05, (u, v, c) => { c = Person(c, u, v, -8.5, -8, 15, blue); c = Person(c, u, v, 1, -8, 17, new C(0.86, 0.86, 0.88)); c = Person(c, u, v, 9.5, -8, 11, yellow); return c; });
        Paper(444, 182, 18, 15, 0.10, (u, v, c) => { c = Sdf.Mix(c, yellow, Sdf.Step(5.2, 4.2, new V(u, v, 0).Length) * Sdf.Crayon(u, v, 0.7, 1.5, 4, 0.9)); var a = Math.Atan2(v, u) / (Math.PI * 2) * 9; var q = new V(u, v, 0).Length; return q is > 5.6 and < 7.4 && Math.Abs(a - Math.Round(a)) * q * 0.7 < 0.7 ? yellow : c; });

        // ── The crate she has for a table, and what is on it ──
        Add(new V(396, 128, 0), new V(482, 190, 55), p =>
        {
            var c = new V(439, 159, 26); var d = Sdf.Box(p, c, new V(38, 26, 24), 1); foreach (var z in new[] { 6.0, 20, 34, 47 }) { d = Math.Min(d, Sdf.Box(p, new V(439, 131.8, z), new V(41, 1.6, 5.4), 0.8)); } foreach (var x in new[] { 402.0, 476 }) d = Math.Min(d, Sdf.Box(p, new V(x, 130.4, 26), new V(4, 1.6, 26), 0.8)); for (var k = 0; k < 4; k++) d = Math.Min(d, Sdf.Box(p, new V(439, 137 + k * 15, 52.4), new V(42, 6.8, 1.7), 0.7)); return d;
        }, (p, n) => p.Y > 133 && p.Z < 50 ? new C(0.12, 0.09, 0.07) : p.Z > 50.6 ? Wood(p, p.X, p.Y, Sdf.Hash((int)((p.Y - 130) / 15), 1, 2)) * 1.05 : p.Y < 131.0 && (p.X < 406.4 || p.X > 471.6) ? Wood(p, p.Z, p.X, 0.6) : Sdf.Mix(Wood(p, p.X, p.Z, Sdf.Hash((int)(p.Z / 13), 3, 2)), new C(0.16, 0.14, 0.13), p.Z is > 28 and < 40 && p.X is > 420 and < 458 && (int)((p.X - 420) / 5.4) % 2 == 0 && p.Z is > 30.5 and < 37.5 ? 0.62 : 0));
        double[][] sticks = [[-3, -1.5, 0.26, -0.10], [2.5, -2.5, 0.16, 0.20], [0.5, 2.5, -0.08, 0.05], [3.4, 1.4, 0.34, 0.12], [-2.2, 2.0, -0.30, 0.1], [0, -3.4, 0.02, -0.2]]; C[] wax = [red, blue, yellow, new(0.92, 0.46, 0.14), new(0.46, 0.24, 0.56), brown];
        var jar = Add(new V(396, 134, 53), new V(430, 168, 92), p => { var q = p - new V(412, 150, 54); var d = Math.Max(Sdf.Cylinder(q, new V(0, 0, 9), 8, 9, 1.4), -Sdf.Cylinder(q, new V(0, 0, 14), 6.6, 10, 1)); for (var k = 0; k < 6; k++) d = Math.Min(d, Sdf.Capsule(q, new V(sticks[k][0] * 0.8, sticks[k][1] * 0.8, 3), new V(sticks[k][0] + sticks[k][2] * 22, sticks[k][1] + sticks[k][3] * 22, 25 + k % 3 * 2.5), 1.45)); return d; }, (p, n) =>
        {
            var q = p - new V(412, 150, 54); for (var k = 0; k < 6; k++) if (Sdf.Capsule(q, new V(sticks[k][0] * 0.8, sticks[k][1] * 0.8, 3), new V(sticks[k][0] + sticks[k][2] * 22, sticks[k][1] + sticks[k][3] * 22, 25 + k % 3 * 2.5), 1.45) < 0.4) return wax[k] * (q.Z > 18 ? 1 : 0.8); return q.Z is > 4 and < 13 ? new C(0.84, 0.80, 0.66) * (((int)(Math.Atan2(q.Y, q.X) * 6 + 30) & 3) == 0 ? 0.7 : 1) : new C(0.52, 0.62, 0.62);
        }); jar.Thing = _ => Crayons;
        var stub = Add(new V(417, 137, 53), new V(436, 146, 59), p => Sdf.Capsule(p, new V(424, 142, 55.8), new V(429, 140, 55.8), 1.5), (p, n) => new C(0.20, 0.62, 0.22)); stub.Thing = _ => Crayons;                              // all that is left of the green
        Add(new V(420, 140, 53.6), new V(458, 176, 56), p => { double a = (p.X - 438) * 0.96 + (p.Y - 159) * 0.26, b = -(p.X - 438) * 0.26 + (p.Y - 159) * 0.96; return Math.Max(Math.Abs(p.Z - 54.6) - 0.3, Math.Max(Math.Abs(a) - 14, Math.Abs(b) - 10)); }, (p, n) => { double a = (p.X - 438) * 0.96 + (p.Y - 159) * 0.26, b = -(p.X - 438) * 0.26 + (p.Y - 159) * 0.96; return Sdf.Mix(new C(0.90, 0.88, 0.80), new C(0.20, 0.56, 0.22), Sdf.Step(1.6, 0.6, Math.Abs(b + 2 - 5 * Math.Exp(-a * a / 40))) * 0.9); }).Thing = _ => Crayons;
        // the lamp
        V headAt = new(446, 148, 96), aim = new V(-0.30, -0.42, -0.86).Unit(); double Shade(V p) { var q = p - headAt; var along = q.Dot(aim); var across = (q - aim * along).Length; return Math.Max(Math.Abs(across - (4.6 + (along + 7) * 0.62)) - 0.8, Math.Abs(along) - 7) * 0.8; }
        var lamp = Add(new V(428, 130, 52), new V(478, 184, 112), p => Math.Min(Math.Min(Shade(p), Math.Min(Sdf.Ball(p, headAt - aim * 7.4, 4.8), Sdf.Cylinder(p, new V(466, 166, 55), 9.5, 2, 1.4))), Math.Min(Sdf.Capsule(p, new V(466, 166, 56), new V(471, 172, 80), 1.3), Sdf.Capsule(p, new V(471, 172, 80), headAt - aim * 9, 1.3))), (p, n) => (p - headAt).Length < 15 ? (n.Dot(aim) > 0.1 || (p - headAt - aim * 3).Length < 5 ? new C(0.92, 0.88, 0.76) : new C(0.22, 0.46, 0.38) * (0.85 + Sdf.Fbm(p, 0.3) * 0.3)) : Steel(p, new C(0.36, 0.38, 0.38))); lamp.Thing = _ => LampThing;
        var bulb = Add(headAt + aim * 2 - new V(5, 5, 5), headAt + aim * 2 + new V(5, 5, 5), p => Sdf.Ball(p, headAt + aim * 2, 4), (p, n) => new C(1.0, 0.94, 0.72)); bulb.Thing = _ => LampThing; bulb.Shines = _ => 2;
        r.Lamps.Add(new Lamp { At = headAt + aim * 9, Radius = 4.5, Colour = new C(1.0, 0.80, 0.52) * 9200, Aim = aim, Wide = 0.62, Switched = true });

        // ── The door ── (steel, with a pane, and a blue light in the corridor behind it)
        // (it opens out into the corridor, on hinges at its right: so far)
        double swing = doorIs switch { DoorIs.Shut => 0, DoorIs.Ajar => 0.20, _ => 1.42 }, cs = Math.Cos(swing), sn = Math.Sin(swing); V Q(V p) { if (swing == 0) return p; double dx = p.X - 583, dy = p.Y - 198; return new V(583 + dx * cs - dy * sn, 198 + dx * sn + dy * cs, p.Z); } var back1 = swing == 0 ? 201 : swing < 1 ? 222 : 296;
        C Rusty(V p, C c) => Sdf.Mix(c * (0.76 + Sdf.Fbm(p, 0.05) * 0.5), new C(0.44, 0.26, 0.15), Sdf.Step(0.57, 0.68, Sdf.Fbm(p + new V(5, 0, 9), 0.055)));
        var jamb = Add(new V(484, 184, 0), new V(596, 207, 212), p => { double x = p.X - 540, z = p.Z; return Math.Max(Sdf.Box(new V(x, p.Y, z), new V(0, 198, 100), new V(53, 7, 105), 5), -Sdf.Box(new V(x, p.Y, z), new V(0, 190, 98), new V(43, 20, 96), 12)) * 0.9; }, (p, n) => Rusty(p, new C(0.50, 0.46, 0.28))); jamb.Thing = _ => Door; jamb.Bump = p => Sdf.Fbm(p, 0.3) * 0.6;
        var door = Add(new V(484, 184, 0), new V(596, back1, 212), w =>
        {
            var p = Q(w); double x = p.X - 540, z = p.Z; var leaf = Sdf.Box(new V(x, p.Y, z), new V(0, 198, 99), new V(41.5, 4, 93), 3); var q = Math.Sqrt(x * x + (z - 152) * (z - 152)); leaf = Math.Max(leaf, -Math.Max(q - 13, 190 - p.Y)); leaf = Math.Min(leaf, new V(q - 14.5, p.Y - 193.6, 0).Length - 2.1);
            foreach (var bz in new[] { 40.0, 78 }) leaf = Math.Min(leaf, Sdf.Box(new V(x, p.Y, z), new V(0, 194, bz), new V(36, 1.6, 2.4), 1)); foreach (var hz in new[] { 36.0, 158 }) leaf = Math.Min(leaf, Sdf.Cylinder(new V(x, p.Y, z), new V(42, 191, hz), 3.4, 9, 1)); var rivet = 1e9; foreach (var rx in new[] { -34.0, 34 }) { var rz = Math.Round(z / 16) * 16; rivet = Math.Min(rivet, Sdf.Ball(new V(x, p.Y, z), new V(rx, 194, Math.Clamp(rz, 16, 176)), 1.7)); } return Math.Min(leaf, rivet) * 0.9;
        }, (w, n) => { var p = Q(w); double x = p.X - 540, z = p.Z; var c = z < 17 && Math.Abs(x) < 42 ? (int)Math.Floor((x + z) / 9 + 40) % 2 == 0 ? new C(0.76, 0.60, 0.16) : new C(0.13, 0.13, 0.13) : new C(0.40, 0.46, 0.47); return Rusty(p, c); }); door.Thing = _ => Door; door.Bump = p => Sdf.Fbm(p, 0.3) * 0.6;
        var glass = Add(new V(484, 184, 138), new V(596, back1, 166), w => { var p = Q(w); return Math.Max(new V(p.X - 540, 0, p.Z - 152).Length - 13, Math.Abs(p.Y - 196) - 0.6); }, (w, n) => { var p = Q(w); return Math.Abs((p.X + p.Z) / 5 - Math.Round((p.X + p.Z) / 5)) < 0.09 || Math.Abs((p.X - p.Z) / 5 - Math.Round((p.X - p.Z) / 5)) < 0.09 ? new C(0.20, 0.30, 0.38) : new C(0.52, 0.78, 0.96) * (0.72 + 0.3 * (p.Z - 138) / 28); }); glass.Thing = _ => Door; glass.Shines = _ => opened ? 0 : 1;
        var handle = Add(new V(484, 176, 80), new V(596, back1, 122), w => { var p = Q(w); double x = p.X - 540, z = p.Z - 101, q = Math.Sqrt(x * x + z * z); var d = new V(q - 14, p.Y - 181, 0).Length - 1.8; for (var k = 0; k < 3; k++) { var a = k * Math.PI / 3 + 0.3; d = Math.Min(d, Math.Max(new V(Math.Abs(x * Math.Sin(a) - z * Math.Cos(a)), p.Y - 181, 0).Length - 1.3, q - 14)); } return Math.Min(d, Sdf.Capsule(p, new V(540, 180, 101), new V(540, 196, 101), 3)); }, (p, n) => Steel(p, new C(0.62, 0.58, 0.50))); handle.Thing = _ => Door;
        if (!opened) r.Lamps.Add(new Lamp { At = new V(540, 189, 152), Radius = 11, Colour = new C(0.50, 0.74, 1.0) * 2600, Aim = new V(-0.30, -0.86, -0.42).Unit(), Wide = 0.55 });
        if (doorIs != DoorIs.Shut)                                                                                       // the corridor behind it, and its blue light
        {
            Add(new V(380, 206, -8), new V(760, 310, 2), p => p.Z, (p, n) => Concrete(p, new C(0.46, 0.46, 0.46)) * ((int)Math.Floor(p.X / 60 + 100) % 2 == 0 && Math.Abs(p.Y - 214) < 3 ? 1.3 : 1)).Walls = true;
            Add(new V(380, 296, 0), new V(760, 312, 222), p => 300 + Seams(p.X + 40, p.Z) - p.Y, (p, n) => { var c = p.Z > 111 ? new C(0.62, 0.62, 0.60) : p.Z > 104 ? new C(0.66, 0.54, 0.16) : new C(0.28, 0.38, 0.44); c = c * (0.84 + Sdf.Fbm(p, 0.03) * 0.34); double u = p.X - 580, v = p.Z - 146; if (Math.Abs(u) < 26 && Math.Abs(v) < 15) c = Math.Max(Sdf.Line(u, v, -14, 0, 12, 0, 3.4, 5), Math.Max(Sdf.Line(u, v, -14, 0, -5, 8, 3.4, 6), Sdf.Line(u, v, -14, 0, -5, -8, 3.4, 7))) > 0.4 ? new C(0.90, 0.88, 0.78) : c; return c; }).Walls = true;
            Add(new V(380, 200, 214), new V(760, 312, 222), p => 214 - p.Z, (p, n) => new C(0.42, 0.42, 0.40)).Walls = true; Add(new V(380, 280, 176), new V(760, 298, 196), p => new V(0, p.Y - 288, p.Z - 186).Length - 7, (p, n) => Rusty(p, new C(0.40, 0.42, 0.42)));
            r.Lamps.Add(new Lamp { At = new V(548, 262, 206), Radius = 9, Colour = new C(0.44, 0.70, 1.0) * 5200 }); foreach (var o in s) if (o.Lo.Y >= 200) { o.Thing = _ => Door; o.Cold = true; }                       // (the lamp in the room changes nothing there)
        }

        // ── A string of small lamps, from the bed's post to the curtain and over the window ──
        C[] bulbs = [red, yellow, new(0.30, 0.80, 0.36), new(0.36, 0.60, 1.0), new(0.94, 0.50, 0.70)]; V Hang(double t) => t < 0.40 ? new V(206 + t / 0.40 * 58, 190, 172 + 22 * t / 0.40 - 18 * Math.Sin(t / 0.40 * Math.PI)) : new V(264 + (t - 0.40) / 0.60 * 136, 190, 194 - 15 * Math.Sin((t - 0.40) / 0.60 * Math.PI) * (1 + 0.15 * Math.Sin((t - 0.40) / 0.60 * Math.PI * 3)));
        for (var k = 0; k < 24; k++) { V a = Hang(k / 24.0), b = Hang((k + 1) / 24.0); Add(new V(Math.Min(a.X, b.X) - 1, 188, Math.Min(a.Z, b.Z) - 1), new V(Math.Max(a.X, b.X) + 1, 192, Math.Max(a.Z, b.Z) + 1), p => Sdf.Capsule(p, a, b, 0.55), (p, n) => new C(0.10, 0.12, 0.10)).Thing = _ => Lights; }
        for (var k = 0; k < 13; k++) { var at = Hang((k + 0.5) / 13); var c = bulbs[k * 2 % 5]; var o = Add(at - new V(4, 4, 7), at + new V(4, 4, 2), p => Sdf.Egg(p, at - new V(0, 1, 2.4), new V(1.9, 1.9, 2.9)), (p, n) => Sdf.Mix(c, new C(1, 1, 1), 0.30)); o.Shines = _ => 1; o.Thing = _ => Lights; r.Bulbs.Add((at - new V(0, 0, 2.4), k * 2 % 5)); if (k % 2 == 0) r.Lamps.Add(new Lamp { At = at - new V(0, 5, 3), Radius = 2, Colour = Sdf.Mix(c, new C(0.7, 0.7, 0.8), 0.4) * 46 }); }

        // ── On the floor ──
        Add(new V(206, -30, 0), new V(434, 100, 4), p => { double x = (p.X - 320) / 108, y = (p.Y - 36) / 60, q = Math.Sqrt(x * x + y * y); return Math.Max((q - 1) * 50, p.Z - 1.5 - 0.5 * Math.Abs(Math.Sin(q * 30))) * 0.6; }, (p, n) => { double x = (p.X - 320) / 108, y = (p.Y - 36) / 60, q = Math.Sqrt(x * x + y * y), a = Math.Atan2(y, x); var k = (int)Math.Floor(q * 9.55 + a / (Math.PI * 2)); var c = Quilt[(int)(Sdf.Hash(k, (int)Math.Floor(a * 2.2 + k * 1.7), 3) * Quilt.Length) % Quilt.Length]; return Sdf.Mix(c, new C(0.55, 0.50, 0.44), 0.25) * (0.68 + 0.36 * Math.Abs(Math.Sin(q * 30)) + (Math.Sin(a * 60 * q) > 0.3 ? 0.08 : 0)); });
        void Block(double x, double y, double z, double turn, C side, C sign, int letter)
        {
            double ca = Math.Cos(turn), sa = Math.Sin(turn); V Q(V p) => new((p.X - x) * ca + (p.Y - y) * sa, -(p.X - x) * sa + (p.Y - y) * ca, p.Z - z); var block = Add(new V(x - 12, y - 12, z), new V(x + 12, y + 12, z + 15), p => Sdf.Box(Q(p), new V(0, 0, 7.5), new V(7.5, 7.5, 7.5), 1.3), (p, n) =>
            {
                var q = Q(p); double u, v; if (Math.Abs(q.Y) > 7) (u, v) = (q.X * Math.Sign(-q.Y), q.Z - 7.5); else if (Math.Abs(q.X) > 7) (u, v) = (q.Y, q.Z - 7.5); else (u, v) = (q.X, q.Y); var c = Wood(p, u + 20, v, 0.9) * 1.25; if (Math.Max(Math.Abs(u), Math.Abs(v)) > 5.6) return Sdf.Mix(c, side, 0.85);
                var ink = letter == 0 ? Math.Max(Sdf.Line(u, v, -3, -3.6, 0, 3.8, 1.2, 1), Math.Max(Sdf.Line(u, v, 3, -3.6, 0, 3.8, 1.2, 1), Sdf.Line(u, v, -1.6, -0.8, 1.6, -0.8, 1.1, 1))) : letter == 1 ? Math.Max(Sdf.Ring(u, v, 0, 0, 3.2, 1.2, 1), 0) : Math.Max(Sdf.Line(u, v, 1.6, 3.8, 1.6, -2, 1.2, 1), Sdf.Line(u, v, 1.6, -2, -2.4, -3.2, 1.2, 1)); return Sdf.Mix(c, sign, ink * 1.3);
            }); block.Thing = _ => y > 190 ? Door : Blocks;
        }
        Block(266, 168, 0, 0.35, red, blue, 2); Block(284, 173, 0, -0.2, blue, red, 1); if (pile) Block(274, 170, 15, 0.12, new C(0.26, 0.52, 0.30), red, 0); if (doorIs is DoorIs.Blocked or DoorIs.Ajar) Block(511, 205, 0, 0.3, new C(0.26, 0.52, 0.30), red, 0);
        Add(new V(382, 104, 0), new V(418, 142, 34), p => { var d = Sdf.Cylinder(p, new V(400, 123, 29.5), 15, 2.6, 1.4); for (var k = 0; k < 3; k++) { var a = k * 2.094 + 0.5; d = Math.Min(d, Sdf.Capsule(p, new V(400 + Math.Cos(a) * 13.5, 123 + Math.Sin(a) * 13.5, 1.5), new V(400 + Math.Cos(a) * 9, 123 + Math.Sin(a) * 9, 28), 1.8)); } return d; }, (p, n) => p.Z > 26 ? new C(0.62, 0.24, 0.18) * (0.8 + Sdf.Fbm(p, 0.2) * 0.4) : Wood(p, p.Z, p.X, 0.5));
        foreach (var (bx, turn) in new[] { (566.0, 0.25), (583.0, -0.1) }) Add(new V(bx - 14, 120, 0), new V(bx + 14, 164, 30), p => { double ca = Math.Cos(turn), sa = Math.Sin(turn); var q = new V((p.X - bx) * ca + (p.Y - 146) * sa, -(p.X - bx) * sa + (p.Y - 146) * ca, p.Z); return Math.Min(Sdf.Smooth(Math.Max(Sdf.Cylinder(q, new V(0, 4, 14), 7, 13, 1.5), -Sdf.Cylinder(q, new V(0, 4, 22), 5.4, 10, 1)), Sdf.Egg(q, new V(0, -5, 5), new V(7, 13, 6)), 3), Sdf.Box(q, new V(0, -3, 1.4), new V(7.4, 14, 1.5), 1)); }, (p, n) => p.Z < 3 ? new C(0.12, 0.10, 0.09) : new C(0.70, 0.52, 0.14) * (0.72 + Sdf.Fbm(p, 0.14) * 0.6));               // rubber boots: she has never seen rain
        // near the eye, dark: a stack of tins on the left, a barrel on the right
        Add(new V(-30, -132, 0), new V(76, -58, 86), p => Math.Min(Sdf.Box(p, new V(22, -94, 22), new V(44, 32, 22), 1.5), Sdf.Box(p, new V(14, -92, 63), new V(34, 28, 19), 1.5)), (p, n) => { var low = p.Z < 44; double cx = low ? 22 : 14, h = low ? 22 : 63; if (n.Y < -0.6 && Math.Abs(p.X - cx) < 22 && Math.Abs(p.Z - h) < 8) return new C(0.80, 0.76, 0.62) * (Math.Abs(p.Z - h) < 2 || Math.Abs(p.Z - h - 5) < 1 && p.X < cx + 8 ? 0.42 : 1); return new C(0.36, 0.40, 0.28) * (0.75 + Sdf.Fbm(p, 0.09) * 0.5) * (Math.Abs(p.Z - (low ? 40 : 78)) < 1 ? 0.6 : 1); });
        Add(new V(508, -140, 0), new V(604, -44, 92), p => { double q = new V(p.X - 556, p.Y + 92, 0).Length; var d = Math.Max(q - 38 - 1.6 * Math.Exp(-Math.Pow((p.Z - 30) / 2.5, 2)) - 1.6 * Math.Exp(-Math.Pow((p.Z - 60) / 2.5, 2)), Math.Abs(p.Z - 44) - 44); return Math.Max(d, -Math.Max(q - 35, 84.5 - p.Z)); }, (p, n) => Sdf.Mix(new C(0.24, 0.36, 0.46) * (0.75 + Sdf.Fbm(p, 0.07) * 0.55), new C(0.46, 0.27, 0.15), Sdf.Step(0.54, 0.66, Sdf.Fbm(p, 0.045))));
        return r;
    }
}

// ── The title ── (a wall in the dark, and on it the drawing that is found in Dark Corners: a sun, a green hill, four people
// holding hands, and behind them a fifth, who has no eyes)
static class Title
{
    static readonly Dictionary<char, double[][]> Letters = new()
    {
        ['T'] = [[0, 10, 8, 10.4], [4.2, 10, 4, 0]], ['H'] = [[0.4, 10, 0, 0], [7, 10.3, 7.2, 0], [0.2, 5, 7, 5.4]], ['I'] = [[1, 10, 1.2, 0]], ['G'] = [[7.4, 8.4, 5, 10.2], [5, 10.2, 1.6, 8.6], [1.6, 8.6, 0.2, 5], [0.2, 5, 1.6, 1.2], [1.6, 1.2, 4.6, -0.1], [4.6, -0.1, 7.4, 1.6], [7.4, 1.6, 7.5, 4.6], [7.5, 4.6, 4.4, 4.6]],
        ['h'] = [[0.4, 10, 0.3, 0], [0.3, 3.6, 2.4, 5.8], [2.4, 5.8, 4.4, 4.6], [4.4, 4.6, 4.6, 0]], ['e'] = [[0.2, 3, 4.6, 3.2], [4.6, 3.2, 4.0, 5.2], [4.0, 5.2, 2, 5.9], [2, 5.9, 0.3, 4.2], [0.3, 4.2, 0.4, 1.6], [0.4, 1.6, 2.2, 0], [2.2, 0, 4.8, 1.0]], ['i'] = [[0.8, 5.6, 0.9, 0], [0.8, 8.4, 0.9, 8.0]], ['l'] = [[0.8, 10, 0.9, 0]], ['s'] = [[4, 5, 2, 5.9], [2, 5.9, 0.4, 4.7], [0.4, 4.7, 3.6, 2.4], [3.6, 2.4, 3.4, 0.5], [3.4, 0.5, 0.2, 0.4]], ['r'] = [[0.4, 5.8, 0.4, 0], [0.4, 3.4, 2, 5.5], [2, 5.5, 3.8, 5.4]], ['n'] = [[0.3, 5.8, 0.3, 0], [0.3, 3.6, 2.4, 5.8], [2.4, 5.8, 4.4, 4.6], [4.4, 4.6, 4.6, 0]],
    };
    static readonly Dictionary<char, double> Wide = new() { ['T'] = 9, ['H'] = 9.4, ['I'] = 4, ['G'] = 9.8, ['h'] = 6.8, ['e'] = 6.8, ['i'] = 3.4, ['l'] = 3.2, ['s'] = 6, ['r'] = 5.4, ['n'] = 6.8, [' '] = 5 };
    public static Room Make()
    {
        var r = new Room { Name = "title" }; double mid = 300, up = 62, wide = 262, high = 146;
        var strokes = new List<(double X0, double Y0, double X1, double Y1, int Ink)>(); void Write(string t, double x, double y, double size, Func<int, int> ink) { for (var k = 0; k < t.Length; k++) { var lift = (Sdf.Hash(k, (int)y, 3) - 0.5) * 7; var lean = (Sdf.Hash(k, (int)y, 4) - 0.5) * 0.12; foreach (var l in Letters.GetValueOrDefault(t[k], [])) strokes.Add((x + (l[0] + l[1] * lean) * size, y + lift + l[1] * size, x + (l[2] + l[3] * lean) * size, y + lift + l[3] * size, ink(k))); x += Wide[t[k]] * size; } }
        Write("The Hill", -240, 88, 4.0, _ => 0); Write("Is Green", -238, 32, 4.0, k => k < 3 ? 0 : 1); C[] inks = [new(0.72, 0.16, 0.15), new(0.18, 0.54, 0.20)];
        C yellow = new(0.97, 0.78, 0.16), black = new(0.10, 0.09, 0.11), blue = new(0.26, 0.44, 0.80), green = new(0.24, 0.62, 0.22), dark = new(0.12, 0.40, 0.14), brown = new(0.44, 0.27, 0.16);
        static double Hill(double u) => -72 + 96 * Math.Exp(-Math.Pow((u - 66) / 128, 2)) + 5 * Math.Sin(u * 0.045);
        C Body(C c, double u, double v, double x, double tall, C dress, C hair, bool eyes, int seed)
        {
            double y = Hill(x) - 3; double du = u - x, dv = (v - y) / tall; var hem = 0.15 + (0.60 - dv) * 0.13; c = Sdf.Mix(c, dress, Sdf.Step(0.02, -0.02, Math.Abs(du) / tall - hem) * Sdf.Step(0.22, 0.26, dv) * Sdf.Step(0.66, 0.62, dv) * Sdf.Crayon(u, v, 1.35, 4.2, seed, 0.80));
            foreach (var k in new[] { -1, 1 }) c = Sdf.Mix(c, black, Sdf.Line(u, v, x + k * tall * 0.08, y + tall * 0.25, x + k * tall * 0.10, y, 2.0, seed + 1)); var q = new V(du, v - y - tall * 0.80, 0).Length; c = Sdf.Mix(c, new C(0.97, 0.80, 0.66), Sdf.Step(tall * 0.165, tall * 0.15, q) * 0.85); if (eyes) c = Sdf.Mix(c, hair, Sdf.Step(tall * 0.20, tall * 0.17, q) * Sdf.Step(0.84, 0.88, dv) * Sdf.Crayon(u, v, 0.3, 3, seed + 2, 0.86));
            c = Sdf.Mix(c, black, Sdf.Ring(u, v, x, y + tall * 0.80, tall * 0.165, 1.9, seed + 3)); if (eyes) { foreach (var k in new[] { -1, 1 }) c = Sdf.Mix(c, black, Sdf.Step(2.2, 1.2, new V(du - k * tall * 0.06, v - y - tall * 0.80, 0).Length)); c = Sdf.Mix(c, new C(0.72, 0.16, 0.15), Sdf.Step(1.7, 0.9, Math.Abs(new V(du, (v - y - tall * 0.78) * 1.2, 0).Length - tall * 0.085)) * Sdf.Step(0.755, 0.74, dv)); } return c;
        }
        var wall = new Solid(new V(-80, 196, -190), new V(690, 214, 280), p => 200 - p.Y, (p, n) => { var c = new C(0.42, 0.41, 0.40) * (0.62 + Sdf.Fbm(p, 0.022) * 0.7); return Sdf.Mix(c, new C(0.30, 0.38, 0.35), Sdf.Step(0.5, 0.6, Sdf.Fbm(p + new V(80, 0, 0), 0.012))); }) { Bump = p => Sdf.Fbm(p, 0.10) * 1.6 + Sdf.Fbm(p, 0.42) * 0.8 }; r.Solids.Add(wall);
        static double Crumple(V p) => Sdf.Noise(p.X * 0.016, p.Z * 0.021, 3) * 4.2 + Math.Abs(Sdf.Noise(p.X * 0.035 + 4, p.Z * 0.030, 9) - 0.5) * 5.0; var folds = new[] { -86.0, 88 };
        var paper = new Solid(new V(mid - wide - 4, 184, up - high - 4), new V(mid + wide + 4, 200, up + high + 4), p =>
        {
            double u = p.X - mid, v = p.Z - up; var edge = 1.4 * Sdf.Noise(u * 0.09, v * 0.09, 5); return Math.Max(Math.Abs(p.Y - 194.4 + Crumple(p) * 0.7 + (Math.Abs(v) < 60 ? 0 : 0)) - 0.4, Math.Max(Math.Abs(u) - wide + edge, Math.Abs(v) - high + edge)) * 0.6;
        }, (p, n) =>
        {
            double u = p.X - mid, v = p.Z - up; var c = new C(0.93, 0.89, 0.78) * (0.90 + Sdf.Fbm(p, 0.05) * 0.18); foreach (var f in folds) c *= 1 - 0.10 * Math.Exp(-Math.Abs(u - f) * 0.7); c *= 1 - 0.10 * Math.Exp(-Math.Abs(v - 4) * 0.7); if (Math.Abs(u) > wide - 26 && Math.Abs(v) > high - 13 && Math.Abs(u) < wide - 2) return new C(0.78, 0.70, 0.46);
            var hill = Hill(u); if (v > hill) c = Sdf.Mix(c, blue, Sdf.Crayon(u, v, 0.42, 9.0, 1, 0.42, 0.7) * 0.55 * Sdf.Step(hill + 2, hill + 22, v) * Sdf.Step(0.36, 0.52, Sdf.Noise(u * 0.013, v * 0.02, 8)));
            else { c = Sdf.Mix(c, green, Sdf.Crayon(u, v, 1.20 + (u < -40 ? 0.22 : u > 150 ? -0.30 : 0), 6.4, 2, 0.76, 0.8)); c = Sdf.Mix(c, dark, Sdf.Crayon(u, v, 0.7, 11, 12, 0.30, 0.8) * 0.55); } c = Sdf.Mix(c, dark, Sdf.Step(3.4, 1.4, Math.Abs(v - hill)) * (0.5 + 0.6 * Sdf.Noise(u * 0.8, v * 0.8, 6)));
            double su = u - 196, sv = v - 92, sr = Math.Sqrt(su * su + sv * sv); c = Sdf.Mix(c, yellow, Sdf.Step(31, 28, sr) * Sdf.Crayon(u, v, 2.3, 5.4, 3, 0.86, 0.7)); var ray = Math.Atan2(sv, su) / (Math.PI * 2) * 13; if (sr is > 35 and < 54) c = Sdf.Mix(c, yellow, Sdf.Step(2.6, 1.4, Math.Abs(ray - Math.Round(ray)) * sr * 0.483) * 0.95);
            c = Body(c, u, v, 158, 96, black, black, false, 50);          // (the one behind them)
            foreach (var (x0, h0, x1, h1) in new[] { (-18.0, 78.0, 28.0, 82.0), (28.0, 82.0, 74.0, 74.0), (74.0, 74.0, 112.0, 50.0) }) { double a = Hill(x0) + h0 * 0.36, b = Hill(x1) + h1 * 0.40, m = (x0 + x1) / 2, w = Math.Min(a, b) + 1; c = Sdf.Mix(c, black, Math.Max(Math.Max(Sdf.Line(u, v, x0 + h0 * 0.09, Hill(x0) + h0 * 0.54, m, w, 1.9, 31), Sdf.Line(u, v, x1 - h1 * 0.09, Hill(x1) + h1 * 0.54, m, w, 1.9, 32)), Sdf.Step(3.4, 2.2, new V(u - m, v - w, 0).Length))); }
            c = Sdf.Mix(c, black, Math.Max(Sdf.Line(u, v, -25, Hill(-18) + 42, -40, Hill(-18) + 28, 1.9, 33), Sdf.Line(u, v, 117, Hill(112) + 26, 128, Hill(112) + 34, 1.7, 34)));
            c = Body(c, u, v, -18, 78, blue, brown, true, 60); c = Body(c, u, v, 28, 82, new C(0.95, 0.95, 0.94), new C(0.80, 0.42, 0.16), true, 70); c = Body(c, u, v, 74, 74, new C(0.52, 0.48, 0.44), black, true, 80); c = Body(c, u, v, 112, 50, yellow, black, true, 90);
            foreach (var l in strokes) if (u > Math.Min(l.X0, l.X1) - 6 && u < Math.Max(l.X0, l.X1) + 6 && v > Math.Min(l.Y0, l.Y1) - 6 && v < Math.Max(l.Y0, l.Y1) + 6) c = Sdf.Mix(c, inks[l.Ink], Sdf.Line(u, v, l.X0, l.Y0, l.X1, l.Y1, 3.3, 17)); return c;
        }) { Bump = p => Sdf.Fbm(p, 0.3) * 0.5 }; r.Solids.Add(paper);
        r.Lamps.Add(new Lamp { At = new V(700, -500, 420), Radius = 30, Colour = new C(0.5, 0.7, 1.0) * 5200 }); return r;
    }
}

// ── What she draws ── (each a file: how wide and high, W; its colours, a word a pixel; and when each pixel is drawn, 0 it is
// paper – 250)
static class Drawings
{
    const int W = 256, H = 184;
    public static void Make(string folder, string? preview)
    {
        C red = new(0.74, 0.16, 0.14), blue = new(0.20, 0.32, 0.66), black = new(0.13, 0.11, 0.14), yellow = new(0.95, 0.76, 0.18), purple = new(0.42, 0.24, 0.50), brown = new(0.46, 0.29, 0.17);
        // the one who knocks: the dark round him, the pipe, somebody without a face, and how many
        var marks = new List<(C Ink, double From, double To, Func<double, double, (double Much, double Along)> At)>();
        (double, double) Stroke(double u, double v, double wide, int seed, params double[] p) { double most = 0, when = 0, all = 0; for (var k = 0; k + 3 < p.Length; k += 2) all += Math.Sqrt((p[k + 2] - p[k]) * (p[k + 2] - p[k]) + (p[k + 3] - p[k + 1]) * (p[k + 3] - p[k + 1])); var run = 0.0; for (var k = 0; k + 3 < p.Length; k += 2) { double dx = p[k + 2] - p[k], dy = p[k + 3] - p[k + 1], l = Math.Sqrt(dx * dx + dy * dy); var m = Sdf.Line(u, v, p[k], p[k + 1], p[k + 2], p[k + 3], wide, seed); if (m > most) { most = m; when = (run + Math.Clamp(((u - p[k]) * dx + (v - p[k + 1]) * dy) / (l * l), 0, 1) * l) / all; } run += l; } return (most, when); }
        bool Body(double u, double v) { double w = v > 110 ? 0 : 15 + (110 - v) * 0.16; return Math.Abs(u - 150) < w && v is > 22 and < 112 || new V(u - 150, v - 128, 0).Length < 23; }
        marks.Add((red, 0, 0.13, (u, v) => Stroke(u, v, 11, 2, 66, 182, 64, 120, 67, 60, 65, 2))); marks.Add((red, 0.13, 0.18, (u, v) => Stroke(u, v, 4, 3, 54, 142, 78, 143))); marks.Add((red, 0.18, 0.21, (u, v) => Stroke(u, v, 4, 4, 54, 48, 79, 47)));
        marks.Add((black, 0.22, 0.30, (u, v) => { var q = new V(u - 150, v - 128, 0).Length; return (Sdf.Ring(u, v, 150, 128, 22, 3.6, 5), (Math.Atan2(v - 128, u - 150) + Math.PI) / (Math.PI * 2)); }));
        marks.Add((blue, 0.30, 0.47, (u, v) => (Math.Abs(u - 150) < 15 + (110 - v) * 0.16 && v is > 24 and < 106 ? Sdf.Crayon(u, v, 0.24, 6.6, 6, 0.80, 0.8) : 0, 1 - (v - 24) / 82)));
        marks.Add((black, 0.47, 0.53, (u, v) => Stroke(u, v, 4, 7, 138, 96, 112, 104, 84, 112))); marks.Add((black, 0.53, 0.57, (u, v) => Stroke(u, v, 4, 8, 166, 94, 182, 62))); marks.Add((black, 0.57, 0.60, (u, v) => Stroke(u, v, 4, 9, 141, 26, 139, 7))); marks.Add((black, 0.60, 0.63, (u, v) => Stroke(u, v, 4, 10, 160, 26, 163, 7)));
        for (var k = 0; k < 4; k++) { var r0 = 9 + k * 7; var n = k; marks.Add((yellow, 0.64 + k * 0.03, 0.67 + k * 0.03, (u, v) => { double a = Math.Atan2(v - 112, u - 78), q = new V(u - 78, v - 112, 0).Length; return (Math.Abs(a - 0.75) < 0.62 ? Sdf.Step(2.6, 1.2, Math.Abs(q - r0)) : 0, (a + 0.1) / 1.5); })); }
        marks.Add((purple, 0.76, 0.93, (u, v) => (u > 84 && !Body(u, v) && !(u > 196 && v > 104) && new V(u - 150, v - 88, 0).Length < 84 + 12 * Sdf.Noise(u * 0.05, v * 0.05, 9) && v > 6 ? Sdf.Crayon(u, v, 0.95, 7.4, 11, 0.52, 0.8) * 0.9 : 0, (u - 80) / 160)));
        marks.Add((red, 0.94, 1, (u, v) => Stroke(u, v, 6, 12, 222, 170, 206, 134, 238, 135))); marks.Add((red, 0.99, 1, (u, v) => Stroke(u, v, 6, 13, 228, 156, 229, 112)));
        var pic = new C[W * H]; var when = new byte[W * H]; for (var y = 0; y < H; y++) for (var x = 0; x < W; x++)
        {
            double u = x, v = H - y; var c = new C(28 / 31.0, 56 / 63.0, 25 / 31.0);              // (the very colour the game lays out the paper in)
             if (x < 2 || y < 2 || x >= W - 2 || y >= H - 2) c *= 0.80; if (Math.Abs(x - 128) < 1) c *= 0.93; var grain = Sdf.Noise(x * 0.8, y * 0.8, 21); var t = 0.0;
            foreach (var m in marks) { var (much, along) = m.At(u, v); much = Math.Clamp(much * (0.72 + grain * 0.5), 0, 1); if (much > 0.08) { c = Sdf.Mix(c, m.Ink, much); t = m.From + (m.To - m.From) * Math.Clamp(along, 0, 1); } } pic[y * W + x] = c; when[y * W + x] = (byte)(t == 0 ? 0 : 1 + (int)(t * 249));
        }
        using (var f = File.Create(Path.Combine(folder, "knocker.drawing"))) { foreach (var b in Baker.Words([W, H, .. pic.Select(Baker.Rgb)])) f.WriteByte(b); f.Write(when); }
        if (preview is not null) Baker.Png(Path.Combine(preview, "knocker.png"), W, H, [.. pic.SelectMany(c => (byte[])[Baker.Byte(c.R), Baker.Byte(c.G), Baker.Byte(c.B)])]);
        Pocket(folder, preview);
    }
    // Her pocket, and what can be in it, in the few colours the game keeps for them: 64 × 32 the pocket, then 24 × 28 each thing
    static void Pocket(string folder, string? preview)
    {
        var tones = new Dictionary<char, (int Number, C Colour)> { ['.'] = (0, new(0.22, 0.24, 0.28)), ['#'] = (245, new(0.03, 0.02, 0.06)), ['y'] = (246, new(1, 0.85, 0.38)), ['c'] = (247, new(0.90, 0.88, 0.82)), ['w'] = (250, new(0.94, 0.91, 0.80)), ['r'] = (251, new(0.78, 0.18, 0.16)), ['g'] = (252, new(0.26, 0.56, 0.30)), ['b'] = (253, new(0.24, 0.35, 0.56)), ['o'] = (255, new(0.72, 0.50, 0.28)) };
        var pocket = new char[64 * 32]; for (var y = 0; y < 32; y++) for (var x = 0; x < 64; x++)
        {
            double u = Math.Abs(x - 31.5), side = 30.5 - Math.Max(0, y - 20) * 0.35 - Math.Max(0, y - 27) * 1.4; var c = '.'; if (u <= side && y is >= 2 and < 32) { var edge = u > side - 1 || y == 2 || y >= 31; var stitch = (Math.Abs(u - side + 3.5) < 0.6 && y is > 7 and < 29 && y % 3 != 0) || ((y == 5 || y == 8) && u < side - 3 && x % 4 != 0) || y == 28 && u < side - 4 && x % 4 != 0; c = edge ? '#' : stitch ? 'y' : (x + y * 3) % 7 == 0 || Sdf.Hash(x, y, 5) > 0.93 ? '#' : 'b'; } if (y == 2 && u < 29) c = '#'; pocket[y * 64 + x] = c;
        }
        string[] knocker = ["........................", "..####################..", "..#wwwwwwwwwwwwwwwwww#..", "..#wrrwwwwww##wwwwwww#..", "..#wrrwwwww#ww#wwrwrw#..", "..#wrrwwwww#ww#wwrwrw#..", "..#wrrwwwww#ww#wwrrrw#..", "..#wrrwwwwww##wwwwwrw#..", "..#wrrwywww#bb#wwwwrw#..", "..#wrr#wywbbbbbwwwwww#..", "..#wrrw###bbbbbwwwwww#..", "..#wrrwywwbbbbb#wwwww#..", "..#wrrwwwwbbbbbw#wwww#..", "..#wrrwwwwbbbbbw#wwww#..", "..#wrrwwwwbbbbbwwwwww#..", "..#wrrwwwbbbbbbbwwwww#..", "..#wrrwwwbbbbbbbwwwww#..", "..#wrrwwwbbbbbbbwwwww#..", "..#wrrwwww#www#wwwwww#..", "..#wrrwwww#www#wwwwww#..", "..#wrrwwwwwwwwwwwwwww#..", "..#wwwwwwwwwwwwwwwwww#..", "..#wwwwwwwwwwwwwwwwww#..", "..####################..", "........................", "........................", "........................", "........................"];
        string[] block = ["........................", "........................", "......##############....", ".....#oooooooooooooo#...", "....#oooooooooooooo#g#..", "...#oooooooooooooo#gg#..", "..#################ggg#.", "..#ggggggggggggggg#ggo#.", "..#gooooooooooooog#goo#.", "..#gooooorrrooooog#ooo#.", "..#gooooorrrooooog#ooo#.", "..#goooorrorroooog#ooo#.", "..#goooorrorroooog#ooo#.", "..#gooorroooorrooo#ooo#.".Replace("oooo#ooo#.", "ooog#ooo#."), "..#gooorrooorrooog#ooo#.", "..#gooorrrrrrrooog#ooo#.", "..#goorrrrrrrrroog#ooo#.", "..#goorroooooorrog#oog#.", "..#gorrooooooorrog#ogg#.", "..#gorrooooooorrog#gg#..", "..#gooooooooooooog#g#...", "..#ggggggggggggggg##....", "..##################....", "........................", "........................", "........................", "........................", "........................"];
        foreach (var row in knocker.Concat(block)) if (row.Length != 24) throw new Exception($"{row.Length}: {row}"); var all = pocket.Concat(knocker.SelectMany(l => l)).Concat(block.SelectMany(l => l)).ToArray(); File.WriteAllBytes(Path.Combine(folder, "pocket.bin"), [.. all.Select(c => (byte)tones[c].Number)]);
        if (preview is not null) { var rgb = new byte[64 * 4 * 96 * 4 * 3]; for (var y = 0; y < 96 * 4; y++) for (var x = 0; x < 256; x++) { int px = x / 4, py = y / 4; var c = py < 32 ? pocket[py * 64 + px] : py < 60 && px < 48 ? (px < 24 ? knocker : block)[py - 32][px % 24] : '.'; var q = tones[c].Colour; var o = (y * 256 + x) * 3; rgb[o] = Baker.Byte(q.R); rgb[o + 1] = Baker.Byte(q.G); rgb[o + 2] = Baker.Byte(q.B); } Baker.Png(Path.Combine(preview, "pocket.png"), 256, 384, rgb); }
    }
}

// ── June ── (her feet at 0, 0, 0; she looks along x when turned 0; 100 units high)
// Somebody: her pictures (turned eight ways; three ways to stand, eight steps, and what of her face differs when she blinks
// and speaks), so many pixels a unit, and where in them her feet are
sealed class Person
{
    public const int Ways = 8, Poses = 13, Blinks = 11, Speaks = 12; public string Name = ""; public bool Lit; public double Size, Tall; public int Wide, High, FootX, FootY; public Func<int, V> Lens = _ => default; public Dictionary<(int Way, int Pose), Picture> Pictures = [];
    public sealed class Picture(int w, int h) { public C[] Colour = new C[w * h]; public V[] Normal = new V[w * h]; public bool[] On = new bool[w * h], Shines = new bool[w * h]; }
    const double Look = 0.21; static readonly V Up = new(0, Math.Sin(Look), Math.Cos(Look)), Ahead = new(0, Math.Cos(Look), -Math.Sin(Look));      // (one looks down at her a little)
    public delegate C Painter(V p, V n, out bool shines);
    // As she is seen: her shape and her colours by a place of her own (x ahead of her, y to her left, z up)
    public Picture See(int way, Func<V, double> shape, Painter paint)
    {
        double turn = way * Math.PI / 4, ca = Math.Cos(turn), sa = Math.Sin(turn); V Local(V p) => new(p.X * ca + p.Y * sa, -p.X * sa + p.Y * ca, p.Z); double All(V w) => shape(Local(w));
        var into = new Picture(Wide, High); Parallel.For(0, High, y => { for (var x = 0; x < Wide; x++)
        {
            C c = new(0, 0, 0); V n = default; int hits = 0, lit = 0; for (var s = 0; s < 4; s++)
            {
                double u = (x + 0.25 + s % 2 * 0.5 - FootX) / Size, v = (FootY - y - 0.25 - s / 2 * 0.5) / Size; var p = new V(u, 0, 0) + Up * v - Ahead * 60; var dist = 0.0; var hit = false; for (var k = 0; k < 110 && dist < 130; k++) { var d = All(p); if (d < 0.05) { hit = true; break; } d = Math.Max(d * 0.8, 0.04); p += Ahead * d; dist += d; } if (!hit || p.Z < -0.6) continue;
                const double e = 0.3; var m = new V(All(p + new V(e, 0, 0)) - All(p - new V(e, 0, 0)), All(p + new V(0, e, 0)) - All(p - new V(0, e, 0)), All(p + new V(0, 0, e)) - All(p - new V(0, 0, e))).Unit(); c += paint(Local(p), m, out var shines); n += m; hits++; if (shines) lit++;
            }
            if (hits < 2) continue; var o = y * Wide + x; into.On[o] = true; into.Colour[o] = c * (1.0 / hits); into.Normal[o] = n.Unit(); into.Shines[o] = lit * 2 > hits;
        } });
        return into;
    }
    // draw(way, arm, step, face): arm 0 – 2; step -1 stands, 0 – 7 walks; face 0 as it is, 1 eyes shut, 2 the mouth open
    public Person Draw(Func<int, int, int, int, Picture> draw, int walksWith)
    {
        for (var way = 0; way < Ways; way++) { for (var k = 0; k < Blinks; k++) Pictures[(way, k)] = draw(way, k < 3 ? k : walksWith, k < 3 ? -1 : k - 3, 0); Pictures[(way, Blinks)] = draw(way, 0, -1, 1); Pictures[(way, Speaks)] = draw(way, 0, -1, 2); }
        for (var way = 0; way < Ways; way++) foreach (var k in new[] { Blinks, Speaks }) { var q = Pictures[(way, k)]; var plain = Pictures[(way, 0)]; for (var i = 0; i < q.On.Length; i++) if (q.On[i] && plain.On[i]) { var d = q.Colour[i] + plain.Colour[i] * -1; if (Math.Abs(d.R) + Math.Abs(d.G) + Math.Abs(d.B) < 0.05) q.On[i] = false; } }
        return this;
    }
}

static class June
{
    static readonly Person Her = new() { Name = "june", Size = 1.4, Tall = 101, Wide = 96, High = 158, FootX = 48, FootY = 146, Lens = Lens }; public static Person Person() => Her.Draw(Draw, 1);
    // where the torch's glass is, turned 0, by how she holds it
    public static V Lens(int arm) { var f = new[] { -0.55, -0.02, 0.58 }[arm]; var t = new V(Math.Cos(f), 0.10, Math.Sin(f)).Unit(); return new V(17, -11, 47 + new[] { -4, 0, 7 }[arm]) + t * 17; }
    // arm 0 – 2 low, straight, high; step -1 stands, 0 – 7 walks; face 0 as it is, 1 eyes shut, 2 the mouth open
    static Person.Picture Draw(int way, int arm, int step, int face)
    {
        var walks = step >= 0; double phase = step * Math.PI / 4, swing = walks ? Math.Sin(phase) : 0, bob = walks ? Math.Abs(Math.Cos(phase)) * 1.8 : 0;
        V Foot(int s) => new(swing * s * 11, s * 6.6, walks ? Math.Max(0, Math.Cos(phase) * s) * 6 : 0);
        var f = new[] { -0.55, -0.02, 0.58 }[arm]; var t = new V(Math.Cos(f), 0.10, Math.Sin(f)).Unit(); V grip = new V(17, -11, 47 + new[] { -4, 0, 7 }[arm] + bob), other = new(walks ? -swing * 13 + 2 : 3, 16.5, 34 + Math.Abs(swing) * 2 + bob);
        C skin = new(0.94, 0.72, 0.58), wool = new(0.86, 0.62, 0.16), denim = new(0.20, 0.29, 0.46), hair = new(0.20, 0.13, 0.10), band = new(0.80, 0.16, 0.16), leather = new(0.42, 0.25, 0.15), green = new(0.20, 0.66, 0.24);
        double Head(V p) => Sdf.Smooth(Sdf.Egg(p, new V(0.5, 0, 81 + bob), new V(16.2, 17.2, 15.8)), Sdf.Egg(p, new V(3.5, 0, 73 + bob), new V(11, 12.6, 9)), 5);
        double Hair(V p)
        {
            var q = p - new V(0, 0, bob); var cap = Sdf.Egg(q, new V(-1.6, 0, 82.5), new V(18.6, 19.8, 18.0)); var strands = Math.Sin(Math.Atan2(q.Y, q.X + 4) * 26 + q.Z * 0.18) * 0.45; cap += strands * 0.5; var skirt = Sdf.Smooth(cap, Sdf.Cylinder(q, new V(-3.6, 0, 76), 17.4, 11, 6), 5) + strands * 0.3;
            var fringe = 86.6 + 1.6 * Math.Sin(q.Y * 0.9) + 0.9 * Math.Sin(q.Y * 2.3); var open = Math.Min(Math.Min(q.X - 3.5 + Math.Abs(q.Y) * 0.10, fringe - q.Z), 15.6 - Math.Abs(q.Y)); return Math.Max(skirt, open);
        }
        double Tufts(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var q = p - new V(-5, s * 22.5, 87 + bob * 0.4); d = Math.Min(d, Sdf.Egg(q, new V(0, s * 1.5, 0), new V(7.0, 6.6, 7.6)) + Math.Sin(q.X * 1.4 + q.Z * 0.9) * 0.4); } return d; }
        double Bands(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Sdf.Egg(p, new V(-4, s * 18.2, 86.4 + bob * 0.6), new V(4.4, 2.6, 4.4))); return d; }
        double Crayon(V p) => Sdf.Capsule(p, new V(-9, 18.8, 84 + bob), new V(11, 18.6, 81 + bob), 1.7);
        double Eyes(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, face == 1 ? Sdf.Capsule(p, new V(15.6, s * 4.0, 78.6 + bob), new V(14.6, s * 8.6, 78.8 + bob), 0.8) : Sdf.Egg(p, new V(14.9, s * 6.2, 79.4 + bob), new V(2.3, 2.7, 3.9))); return d; }
        double Mouth(V p) => face == 2 ? Sdf.Egg(p, new V(14.0, 0.4, 69.6 + bob), new V(2.0, 3.0, 2.5)) : Math.Min(Sdf.Capsule(p, new V(14.2, -2.2, 70.4 + bob), new V(14.5, 0.4, 69.8 + bob), 0.62), Sdf.Capsule(p, new V(14.5, 0.4, 69.8 + bob), new V(14.1, 2.8, 70.8 + bob), 0.62));
        double Trunk(V p) { var q = p - new V(0, 0, bob); return Sdf.Smooth(Sdf.Egg(q, new V(0, 0, 38), new V(11, 12.6, 11)), Sdf.Egg(q, new V(-0.3, 0, 51), new V(10.4, 13.4, 15)), 5); }
        double Collar(V p) => new V(Math.Sqrt(p.X * p.X + p.Y * p.Y) - 7.6, p.Z - 64.6 - bob, 0).Length - 3.6;
        double Legs(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var foot = Foot(s); d = Math.Min(d, Sdf.Capsule(p, new V(0, s * 5.8, 32 + bob), foot + new V(-0.6, 0, 9), 5.4)); } return d; }
        double Boots(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var foot = Foot(s); d = Math.Min(d, Sdf.Smooth(Sdf.Box(p, foot + new V(2.6, 0, 3.6), new V(9.4, 5.6, 3.6), 3), Sdf.Cylinder(p, foot + new V(-1.6, 0, 8), 6.2, 5.4, 2), 3)); } return d; }
        double Sleeves(V p) => Math.Min(Sdf.Smooth(Sdf.Capsule(p, new V(-0.5, 11.5, 57 + bob), new V(0.5 + other.X * 0.3, 16.4, 46 + bob), 5.0), Sdf.Capsule(p, new V(0.5 + other.X * 0.3, 16.4, 46 + bob), other + new V(0, 0, 3), 4.9), 3), Sdf.Smooth(Sdf.Capsule(p, new V(-0.5, -11.5, 57 + bob), new V(4, -16.6, 47 + bob), 5.0), Sdf.Capsule(p, new V(4, -16.6, 47 + bob), grip - t * 3.6, 4.7), 3));
        double Hands(V p) => Math.Min(Sdf.Ball(p, other + new V(0.6, 0, -2.4), 3.5), Sdf.Ball(p, grip, 3.9));
        (double Along, double Across) Tube(V p) { var q = p - grip; var along = q.Dot(t); return (along, (q - t * along).Length); }
        double Torch(V p) { var (u, r) = Tube(p); return Math.Min(Math.Max(r - 2.5, Math.Abs(u - 4) - 9), Math.Max(r - 3.4 - Math.Max(0, u - 11) * 0.28, Math.Abs(u - 14.2) - 3.2)); }
        double All(V p) { var d = Math.Min(Math.Min(Head(p), Hair(p)), Math.Min(Tufts(p), Bands(p))); d = Math.Min(d, Math.Min(Math.Min(Crayon(p), Eyes(p)), Math.Min(Mouth(p), Trunk(p)))); d = Math.Min(d, Math.Min(Math.Min(Collar(p), Legs(p)), Math.Min(Boots(p), Sleeves(p)))); return Math.Min(d, Math.Min(Math.Min(Hands(p), Torch(p)), Sdf.Ball(p, new V(17.0, 0, 75.4 + bob), 1.7))); }
        C Paint(V p, V n, out bool shines)
        {
            shines = false; const double e = 0.35; var z = p.Z - bob;
            if (Torch(p) < e) { var (u, r) = Tube(p); if (u > 16.8 && r < 3.7) { shines = true; return new C(1.0, 0.97, 0.80); } return u > 10.6 ? new C(0.70, 0.18, 0.15) : new C(0.52, 0.54, 0.56) * (Math.Abs(u - 9) < 0.7 ? 0.6 : 1); }
            if (Eyes(p) < e) { if (face == 1) return hair; foreach (var s in new[] { -1, 1 }) if (new V(0, p.Y - s * 6.2 - 0.9, z - 80.9).Length < 1.15) return new C(1, 1, 1); return new C(0.07, 0.05, 0.07); }
            if (Mouth(p) < e) return face == 2 ? new C(0.42, 0.10, 0.12) : new C(0.55, 0.24, 0.22); if (Crayon(p) < e) return p.X > 8.6 ? green * 0.75 : p.X is > -5 and < 5 ? green * 0.86 : green;
            if (Bands(p) < e) return band; if (Tufts(p) < e || Hair(p) < e) return hair * (0.82 + 0.5 * Sdf.Noise(Math.Atan2(p.Y, p.X + 4) * 14, z * 0.12, 3));
            if (Hands(p) < e) return skin; if (Boots(p) < e) return p.Z < 1.9 + Math.Max(0, Boots(p)) ? new C(0.14, 0.10, 0.08) : leather * (0.85 + 0.3 * Sdf.Noise(p.X * 0.3, p.Y * 0.3, p.Z * 0.3));
            if (Head(p) < e || new V(p.X - 17.0, p.Y, z - 75.4).Length < 2.4) { var c = skin; foreach (var s in new[] { -1, 1 }) c = Sdf.Mix(c, new C(0.94, 0.46, 0.42), Sdf.Step(4.0, 1.0, new V(0, p.Y - s * 9.6, z - 73.4).Length) * (p.X > 4 ? 0.55 : 0)); foreach (var s in new[] { -1, 1 }) if (Math.Abs(z - 85.4 - (3 - Math.Abs(Math.Abs(p.Y) - 6.4)) * 0.18) < 0.62 && Math.Abs(p.Y - s * 6.4) < 3 && p.X > 8) c = hair; return c; }
            if (Collar(p) < e) return wool * (Math.Sin(Math.Atan2(p.Y, p.X) * 22) > 0 ? 1.04 : 0.84); if (Sleeves(p) < e) { var cuff = Math.Min((p - other).Length, (p - (grip - t * 5)).Length); return wool * ((cuff < 6.4 ? 0.80 : 0.98) + 0.10 * Math.Sin(z * 2.1) + (Sdf.Noise(p.X, p.Y, p.Z) - 0.5) * 0.12); }
            if (Legs(p) < e) { var patch = p.X > 1 && p.Y > 0 && z is > 17 and < 25; return z < 12.5 && !walks ? denim * 1.35 : patch ? new C(0.70, 0.30, 0.26) * (((int)(p.Y * 0.8) + (int)(z * 0.8) & 1) == 0 ? 1 : 0.8) : denim * (0.86 + 0.28 * Sdf.Noise(p.X * 0.5, p.Y * 0.5, p.Z * 0.5)); }
            var bib = z < 44.5 || p.X > 0 && Math.Abs(p.Y) < 7.6 && z < 57 || Math.Abs(Math.Abs(p.Y) - 6.4 + (p.X > 0 ? 0 : (60 - z) * 0.25)) < 1.7 && z > 44; if (bib) { if (p.X > 0 && Math.Abs(Math.Abs(p.Y) - 6.2) < 1.5 && Math.Abs(z - 55.6) < 1.5) return new C(0.86, 0.76, 0.36); if (p.X > 0 && Math.Abs(p.Y) < 4.6 && z is > 46 and < 53) return denim * (Math.Abs(p.Y) > 3.8 || z < 46.8 || z > 52.2 ? 1.5 : 0.94); return denim * (0.90 + 0.25 * Sdf.Noise(p.X * 0.5, p.Y * 0.5, p.Z * 0.5)); }
            return wool * (0.98 + 0.10 * Math.Sin(z * 2.1) + (Sdf.Noise(p.X, p.Y, p.Z) - 0.5) * 0.12);
        }
        return Her.See(way, All, Paint);
    }
}

// ── Dr Mara Lind ── (in her socks, for shoes make a noise; she carries them)
static class Mara
{
    static readonly Person Her = new() { Name = "mara", Lit = true, Size = 1.1, Tall = 158, Wide = 104, High = 188, FootX = 52, FootY = 176 }; public static Person Person() => Her.Draw(Draw, 0);
    // arm 0 as she stands, 1 with her ear to the pipe, 2 with a drawing in her hand
    static Person.Picture Draw(int way, int arm, int step, int face)
    {
        var walks = step >= 0; double phase = step * Math.PI / 4, swing = walks ? Math.Sin(phase) : 0, bob = walks ? Math.Abs(Math.Cos(phase)) * 1.6 : 0; var listens = arm == 1; var reads = arm == 2;
        V Lean(V p) { var up = Math.Max(0, p.Z - 74); return new V(p.X - (listens ? up * 0.20 : reads ? up * 0.03 : 0), p.Y + (listens ? up * 0.05 : 0), p.Z - bob); }                                                  // (from where it is to where it was before she leant)
        V Foot(int s) => new(swing * s * 15, s * 6.4, walks ? Math.Max(0, Math.Cos(phase) * s) * 5 : 0);
        C skin = new(0.90, 0.71, 0.58), coat = new(0.88, 0.87, 0.80), hair = new(0.42, 0.34, 0.29), grey = new(0.66, 0.62, 0.58), jumper = new(0.24, 0.40, 0.36), trousers = new(0.36, 0.30, 0.27), sock = new(0.80, 0.56, 0.20), shoe = new(0.30, 0.17, 0.12), wire = new(0.20, 0.16, 0.14), paper = new(0.93, 0.90, 0.80);
        V head = new(1.5, 0, 129); double tilt = reads ? 0.16 : listens ? -0.10 : 0.05, ct = Math.Cos(tilt), st = Math.Sin(tilt); V H(V p) { var q = Lean(p) - head; if (listens) { var c = Math.Cos(0.35); var s1 = Math.Sin(0.35); q = new V(q.X, q.Y * c - q.Z * s1, q.Y * s1 + q.Z * c); } return new V(q.X * ct - q.Z * st, q.Y, q.X * st + q.Z * ct); }                 // (her head's own place: x ahead, from its middle)
        double Head(V q) => Sdf.Smooth(Sdf.Egg(q, new V(0, 0, 2.5), new V(12.4, 12.6, 13)), Sdf.Egg(q, new V(3.4, 0, -6.5), new V(8.6, 8.8, 8.2)), 5);
        double Nose(V q) => Sdf.Capsule(q, new V(11.6, 0, 1.0), new V(14.6, 0, -2.4), 1.35);
        double Strands(V q) => Math.Sin(Math.Atan2(q.Y, q.Z - 14) * 22 + q.X * 0.25) * 0.35;
        double Hair(V q) { var cap = Sdf.Egg(q, new V(-1.6, 0, 4.0), new V(13.9, 14.3, 14.2)) + Strands(q); var line = 9.5 - Math.Abs(q.Y) * 0.22 + Math.Abs(q.Y - 3) * 0.10; var open = Math.Min(Math.Min(q.X + 1.0 + Math.Max(0, q.Z) * 0.10, line - q.Z + (q.X - 8) * 0.2), 13.6 - Math.Abs(q.Y)); return Math.Max(cap, open); }
        double Bun(V q) => Sdf.Egg(q, new V(-13.5, 0, 11.5), new V(6.8, 7.4, 6.6)) + Math.Sin(Math.Atan2(q.Z - 11.5, q.Y) * 5 + (q.X + 13.5) * 0.7) * 0.4;
        double Pencil(V q) => Sdf.Capsule(q, new V(-14.5, -11.5, 15.5), new V(-12.5, 11.5, 9.0), 1.0);
        double Glasses(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { d = Math.Min(d, new V(new V(0, q.Y - s * 5.0, q.Z - 1.4).Length - 3.9, q.X - 13.3 + Math.Abs(q.Y) * 0.14, 0).Length - 0.62); d = Math.Min(d, Sdf.Capsule(q, new V(12.2, s * 8.9, 2.0), new V(0, s * 12.9, 2.6), 0.5)); } return Math.Min(d, Sdf.Capsule(q, new V(13.6, -1.2, 2.0), new V(13.6, 1.2, 2.0), 0.55)); }
        double Eyes(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, face == 1 || reads && face == 0 ? Sdf.Capsule(q, new V(12.4, s * 3.4, 0.6), new V(11.7, s * 6.6, 0.8), 0.55) : Sdf.Egg(q, new V(11.6, s * 5.0, 1.3), new V(1.6, 1.6, 2.1))); return d; }
        double Mouth(V q) => face == 2 ? Sdf.Egg(q, new V(11.4, 0, -8.0), new V(1.6, 2.4, 1.7)) : Math.Min(Sdf.Capsule(q, new V(11.6, -2.4, -7.6), new V(11.9, 0, -8.0), 0.5), Sdf.Capsule(q, new V(11.9, 0, -8.0), new V(11.6, 2.4, -7.6), 0.5));
        double Neck(V q) => Sdf.Capsule(q, new V(-1, 0, 104), new V(0, 0, 120), 4.6);
        double Torso(V q) => Sdf.Smooth(Sdf.Egg(q, new V(-0.4, 0, 97), new V(9.6, 15.0, 13)), Sdf.Egg(q, new V(0, 0, 78), new V(9.4, 11.8, 18)), 7);
        double Coat(V q) { var z = Math.Clamp(q.Z, 40, 96); var open = (96 - z) / 56; double rx = 10.6 + open * 4.0, ry = 12.8 + open * 3.0; var k = new V(q.X / rx, q.Y / ry, 0).Length; var skirt = Math.Max((k - 1) * Math.Min(rx, ry) + Math.Sin(Math.Atan2(q.Y, q.X) * 7) * open * 0.7, Math.Abs(q.Z - 68) - 28) * 0.85; var d = Sdf.Smooth(skirt, Torso(q) - 1.1, 5); return Math.Max(d, Math.Min(q.X, 1.0 + open * 3.4 - Math.Abs(q.Y - 0.6) + Math.Max(0, q.Z - 92) * 0.32)); }     // (open in front)
        double Lapels(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Sdf.Capsule(q, new V(3.5, s * 7.4, 109), new V(11.0, s * 2.6, 91), 1.7)); return d; }
        double Legs(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var foot = Foot(s); d = Math.Min(d, Sdf.Smooth(Sdf.Capsule(p, new V(0, s * 6, 62 + bob), foot * 0.55 + new V(2.0, s * 2.7, 34 + bob * 0.5), 6.0), Sdf.Capsule(p, foot * 0.55 + new V(2.0, s * 2.7, 34 + bob * 0.5), foot + new V(-0.6, 0, 10), 5.0), 3)); } return d; }
        double Socks(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var foot = Foot(s); d = Math.Min(d, Sdf.Smooth(Sdf.Egg(p, foot + new V(3.4, 0, 3.0), new V(9.6, 4.6, 3.6)), Sdf.Capsule(p, foot + new V(-1.2, 0, 4), foot + new V(-0.6, 0, 10), 3.9), 3)); } return d; }
        V left = listens ? new V(4, 21, 62) : new V(2 - swing * 9, 19.5, 58 + Math.Abs(swing) * 1.5), right = listens ? new V(25, -9, 124) : reads ? new V(17, -5, 88) : new V(2 + swing * 11, -19.0, 58 + Math.Abs(swing) * 1.5), lElbow = new V(-2.5 - swing * 3, 19.0, 78), rElbow = listens ? new V(14, -20, 104) : reads ? new V(3, -18.5, 80) : new V(-2.5 + swing * 3, -18.6, 78);
        double Sleeves(V q) => Math.Min(Sdf.Smooth(Sdf.Capsule(q, new V(-0.6, 14.0, 101), lElbow, 5.2), Sdf.Capsule(q, lElbow, left + (lElbow - left).Unit() * 5, 4.7), 3), Sdf.Smooth(Sdf.Capsule(q, new V(-0.6, -14.0, 101), rElbow, 5.2), Sdf.Capsule(q, rElbow, right + (rElbow - right).Unit() * 5, 4.7), 3));
        double Hands(V q) => Math.Min(Sdf.Egg(q, left, new V(3.0, 2.6, 3.9)), Sdf.Egg(q, right, new V(3.1, 2.7, 3.7)));
        double Shoes(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) { var a = left + new V(s * 2.4, 2.6 + s * 0.8, -4.5); d = Math.Min(d, Sdf.Smooth(Sdf.Capsule(q, a, a + new V(s * 1.2, 0.4, -9.5), 2.5), Sdf.Egg(q, a + new V(s * 1.6, 0.4, -10.5), new V(2.7, 2.6, 4.6)), 2)); } return d; }
        double Sheet(V q) => reads ? Sdf.Box(q, new V(20.5, 2, 92), new V(0.7, 9.0, 6.6), 0.2) : 1e9; double Pens(V q) => Math.Min(Sdf.Capsule(q, new V(9.8, 7.4, 90), new V(9.6, 7.4, 96.5), 0.8), Sdf.Capsule(q, new V(9.6, 9.2, 90), new V(9.4, 9.2, 95.4), 0.8)); double Badge(V q) => Sdf.Box(q, new V(10.4, -7.2, 92.5), new V(1.2, 2.6, 3.4), 0.4);
        double All(V p) { var q = Lean(p); var h = H(p); var d = Math.Min(Math.Min(Head(h), Hair(h)), Math.Min(Bun(h), Pencil(h))); d = Math.Min(d, Math.Min(Math.Min(Glasses(h), Eyes(h)), Math.Min(Mouth(h), Nose(h)))); d = Math.Min(d, Math.Min(Math.Min(Neck(q), Torso(q)), Math.Min(Sdf.Smooth(Coat(q), Sleeves(q), 3.5), Lapels(q)))); d = Math.Min(d, Math.Min(Math.Min(Legs(p), Socks(p)), Hands(q))); return Math.Min(d, Math.Min(Math.Min(Shoes(q), Sheet(q)), Math.Min(Pens(q), Badge(q)))) * 0.92; }
        C Paint(V p, V n, out bool shines)
        {
            shines = false; const double e = 0.4; var q = Lean(p); var h = H(p); if (Glasses(h) < e) return wire;
            if (Eyes(h) < e) { if (face == 1 || reads && face == 0) return new C(0.36, 0.24, 0.20); foreach (var s in new[] { -1, 1 }) if (new V(0, h.Y - s * 5.0 - 0.6, h.Z - 2.2).Length < 0.75) return new C(1, 1, 1); return new C(0.08, 0.06, 0.07); }
            if (Mouth(h) < e) return face == 2 ? new C(0.40, 0.12, 0.13) : new C(0.58, 0.32, 0.28); if (Pencil(h) < e) return Math.Abs(h.Y) > 10.4 ? new C(0.86, 0.72, 0.52) : new C(0.86, 0.66, 0.16);
            if (Bun(h) < e || Hair(h) < e) { var streak = Sdf.Noise(Math.Atan2(h.Y, h.Z - 14) * 9, h.X * 0.08, 4); return Sdf.Mix(hair, grey, Sdf.Step(0.52, 0.72, streak + (Math.Abs(h.Y) > 9 ? 0.16 : 0))) * (0.84 + 0.4 * Sdf.Noise(Math.Atan2(h.Y, h.Z - 14) * 24, h.X * 0.2, 7)); }
            if (Nose(h) < e) return new C(0.92, 0.66, 0.54); if (Head(h) < e) { var c = skin; foreach (var s in new[] { -1, 1 }) { c = Sdf.Mix(c, new C(0.90, 0.52, 0.44), Sdf.Step(3.4, 0.8, new V(0, h.Y - s * 7.6, h.Z + 3.4).Length) * (h.X > 3 ? 0.40 : 0)); c = Sdf.Mix(c, new C(0.62, 0.46, 0.44), Sdf.Step(0.9, 0.3, Math.Abs(h.Z + 2.6 + Math.Abs(h.Y - s * 5) * 0.16)) * (Math.Abs(h.Y - s * 5) < 2.6 && h.X > 6 ? 0.5 : 0)); if (Math.Abs(h.Z - 6.6 + Math.Abs(h.Y - s * 5) * 0.20) < 0.6 && Math.Abs(h.Y - s * 5) < 2.9 && h.X > 6) c = hair; } return c; }
            if (Sheet(q) < e) { if (n.X * 1 > 0.5) return paper; double u = q.Y - 2, v = q.Z - 92; return v < -1.5 + Math.Sin(u * 0.4) ? new C(0.30, 0.60, 0.28) : new V(u - 5, 0, v - 3.4).Length < 1.8 ? new C(0.95, 0.78, 0.20) : paper; } if (Pens(q) < e) return q.Y > 8.3 ? new C(0.66, 0.16, 0.14) : new C(0.20, 0.30, 0.60); if (Badge(q) < e) return q.Z > 94 ? new C(0.24, 0.40, 0.62) : new C(0.92, 0.92, 0.90);
            if (Shoes(q) < e) return shoe * (0.85 + 0.4 * Sdf.Noise(p.X * 0.4, p.Y * 0.4, p.Z * 0.4)); if (Hands(q) < e) return skin; if (Neck(q) < e) return skin * 0.94; if (Socks(p) < e) { var foot = Foot(-1); if (new V(p.X - foot.X - 11.6, p.Y - foot.Y + 1.2, p.Z - 4).Length < 2.2) return skin; return sock * (0.90 + 0.12 * Math.Sin(p.Z * 2.4) + 0.06 * Math.Sin(p.X * 2.4)); }            // (a hole for one toe)
            if (Sleeves(q) < e) { var cuff = Math.Min((q - left).Length, (q - right).Length); return cuff < 6.0 ? coat * 0.86 : coat * (0.93 + 0.12 * Sdf.Noise(q.X * 0.3, q.Y * 0.3, q.Z * 0.2)); } if (Lapels(q) < e) return coat * 0.93; if (Coat(q) < e) { var c = coat * (0.92 + 0.14 * Sdf.Noise(q.X * 0.25, q.Y * 0.25, q.Z * 0.12)); if (q.X > 0) { foreach (var s in new[] { -1, 1 }) if (Math.Abs(q.Y - s * 8.6) < 4.2 && q.Z is > 57 and < 70 && (Math.Abs(q.Z - 69) < 0.8 || Math.Abs(Math.Abs(q.Y - s * 8.6) - 3.7) < 0.5 || q.Z < 58)) c *= 0.74; if (new V(0, q.Y + 6.4, q.Z - 50).Length < 2.4) c = Sdf.Mix(c, new C(0.42, 0.32, 0.22), 0.45); } else if (Math.Abs(q.Z - 78) < 1.8) c *= 0.84; return c; }       // (pockets, a coffee stain, a belt behind)
            if (Torso(q) < e) return jumper * (0.90 + 0.14 * Math.Sin(q.Y * 2.2)); if (q.Z > 76) return coat * 0.95; return trousers * (0.86 + 0.28 * Sdf.Noise(p.X * 0.4, p.Y * 0.4, p.Z * 0.2));
        }
        return Her.See(way, All, Paint);
    }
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
            if (l.Switched && state == 0) continue; for (var k = 0; k < samples; k++)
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
        var b = new Baker(); var watch = System.Diagnostics.Stopwatch.StartNew();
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
    static double Level(double e, int state) => state == 0 ? Math.Min(3.3, 0.25 + Math.Pow(e / 0.055, 0.60) * 2.6) : Math.Min(7, 1.25 + Math.Pow(e / 0.22, 0.50) * 5.8);
    static readonly int[] Bayer = [0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26, 12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22, 3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25, 15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21];
    int LevelAt(int o, int state) { if (_cold[o]) state = 0; var e = Level(state == 0 ? _off[o] : _on[o], state); var k = (Bayer[(o / W & 7) * 8 + (o % W & 7)] + 0.5) / 64; return Math.Clamp((int)(e + k), 0, 7); }
    static int Way(V[] ways, V n) { var b = 0; var m = -9.0; for (var i = 0; i < ways.Length; i++) if (ways[i].Dot(n) is var d && d > m) (m, b) = (d, i); return b; }
    // The directions that are needed most, by June and by walls and floors that are not quite even: 31 of them (the last number is for
    // what the torch does not light). They do not depend on any room, so that the people's files stay as they are when one is changed
    public static V[] Directions(Person[] people, string folder)
    {
        const int Dirs = 31; var all = new List<V>(); var rnd = new Random(68); V[] flat = [new(0, -1, 0), new(0, -1, 0), new(0, -1, 0), new(0, 0, 1), new(0, 0, 1), new(0, 0, 1), new(1, 0, 0), new(-1, 0, 0)]; for (var k = 0; k < 40000; k++) all.Add((flat[k % 8] + new V(rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5, rnd.NextDouble() - 0.5) * (k % 3 == 0 ? 1.1 : 0.5)).Unit()); foreach (var q in people[0].Pictures.Values) for (var i = 0; i < q.On.Length; i++) if (q.On[i] && rnd.Next(40) == 0) all.Add(q.Normal[i]); var dirs = new V[Dirs]; dirs[0] = new V(0, 0, 1); dirs[1] = new V(0, -1, 0); dirs[2] = new V(1, 0, 0); dirs[3] = new V(-1, 0, 0);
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
        byte[][] main = [Words(pal.Select(Rgb)), .. all[..5], _solid, list, all[5], walk, stands, bulbs]; var at = 4 * (main.Length + 1) + main.Sum(m => Even(m).Length);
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
        var at = (int)head.Length + Person.Ways * Person.Poses * 4; var pieces = new List<byte[]>(); for (var way = 0; way < Person.Ways; way++) for (var k = 0; k < Person.Poses; k++)
        {
            var q = p.Pictures[(way, k)]; int w = p.Wide, h = p.High, x0 = w, x1 = 0, y0 = h, y1 = 0; for (var i = 0; i < q.On.Length; i++) if (q.On[i]) { x0 = Math.Min(x0, i % w); x1 = Math.Max(x1, i % w + 1); y0 = Math.Min(y0, i / w); y1 = Math.Max(y1, i / w + 1); } if (x1 == 0) (x0, x1, y0, y1) = (p.FootX, p.FootX + 4, p.FootY - 4, p.FootY);
            x0 &= ~3; y0 &= ~1; x1 = Math.Min(w, x1 + 3 & ~3); y1 = Math.Min(h, y1 + 1 & ~1); int pw = x1 - x0, ph = y1 - y0; int At(int k) => (y0 + k / pw) * w + x0 + k % pw; var colours = Words(Enumerable.Range(0, pw * ph).Select(k => q.On[At(k)] ? Rgb(skin[Near(skin, q.Colour[At(k)])]) is var c && c == 0xF81F ? 0xF81E : c : 0xF81F)); byte[] facing = [.. Enumerable.Range(0, pw * ph).Select(k => q.On[At(k)] ? q.Shines[At(k)] ? (byte)31 : (byte)Way(ways, q.Normal[At(k)]) : (byte)255)];
            byte[] half = [.. Enumerable.Range(0, pw * ph / 4).Select(k => { int x = k % (pw / 2) * 2, y = k / (pw / 2) * 2; var there = facing[y * pw + x] != 255 ? facing[y * pw + x] : facing[y * pw + x + 1]; return there == 255 || p.Lit ? there : (byte)31; })]; var rows = Words(Enumerable.Range(0, ph).SelectMany(y => { int a = 0, b = pw; while (a < b && facing[y * pw + a] == 255) a++; while (b > a && facing[y * pw + b - 1] == 255) b--; return (int[])[a, b - a]; }));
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
    public static void Png(string path, int w, int h, byte[] rgb)
    {
        using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]);
        void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write([(byte)(d.Length >> 24), (byte)(d.Length >> 16), (byte)(d.Length >> 8), (byte)d.Length]); f.Write(b); var c = 0xFFFFFFFF; foreach (var x in b) { c ^= x; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? c >> 1 ^ 0xEDB88320 : c >> 1; } c = ~c; f.Write([(byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c]); }
        Chunk("IHDR", [(byte)(w >> 24), (byte)(w >> 16), (byte)(w >> 8), (byte)w, (byte)(h >> 24), (byte)(h >> 16), (byte)(h >> 8), (byte)h, 8, 2, 0, 0, 0]);
        var raw = new MemoryStream(); using (var z = new ZLibStream(raw, CompressionLevel.Optimal, true)) for (var y = 0; y < h; y++) { z.WriteByte(0); z.Write(rgb, y * w * 3, w * 3); } Chunk("IDAT", raw.ToArray()); Chunk("IEND", []);
    }
}
