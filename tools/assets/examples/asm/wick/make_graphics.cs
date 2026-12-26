#:property PublishAot=false
#:property AllowUnsafeBlocks=true
// Makes Wick's graphics:  dotnet run tools/assets/examples/asm/wick/make_graphics.cs [preview.png]
//
// Each piece of the keep (a floor tile, a block, a wall, Wick in each of his poses) is modelled as a solid (a
// distance function) and seen by rays from the game's isometric camera. What is written is not a picture but what a
// picture is made of: for each pixel its colour with no light on it, how far towards you it is, which way its
// surface faces (one of NORMALS directions) and which small cube of the room it is in. The game lights it.
//
//   pieces.bin   the pieces, a row at a time, 8 bytes a pixel: colour (RGB565), depth (1/4 pixel), cube, direction
//   normals.bin  the directions, as the screen has them (right, down, towards you), words 1.14
//   assets.i     where each is, and the numbers both programs share
using System.IO.Compression;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Text;

const int Normals = 32;
string Here([CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/wick"));

// ── The camera ── (a cell is 64 units; x goes right and down, y left and down, z up)
static (double X, double Y) Screen(V p) => ((p.X - p.Y) * 0.5, (p.X + p.Y) * 0.25 - p.Z * 0.625);
static double Depth(V p) => (p.X + p.Y) * 0.4330 + p.Z * 0.3536;
var toViewer = new V(1, 1, 0.8).Unit();
V right = new V(1, -1, 0).Unit(), down = new V(0.3536, 0.3536, -0.8660).Unit(), near = new V(0.6124, 0.6124, 0.5).Unit();

// ── Noise ──
static double Hash(int x, int y, int z) { unchecked { var h = (uint)(x * 374761393 + y * 668265263 + z * 1274126177); h = (h ^ h >> 13) * 1274126177; return ((h ^ h >> 16) & 0xFFFFFF) / 16777216.0; } }
static double Noise(double x, double y, double z)
{
    int ix = (int)Math.Floor(x), iy = (int)Math.Floor(y), iz = (int)Math.Floor(z);
    double fx = x - ix, fy = y - iy, fz = z - iz; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz);
    double L(double a, double b, double t) => a + (b - a) * t;
    return L(L(L(Hash(ix, iy, iz), Hash(ix + 1, iy, iz), fx), L(Hash(ix, iy + 1, iz), Hash(ix + 1, iy + 1, iz), fx), fy),
             L(L(Hash(ix, iy, iz + 1), Hash(ix + 1, iy, iz + 1), fx), L(Hash(ix, iy + 1, iz + 1), Hash(ix + 1, iy + 1, iz + 1), fx), fy), fz);
}
static double Fbm(V p, double s) => Noise(p.X * s, p.Y * s, p.Z * s) * 0.5 + Noise(p.X * s * 2.1 + 9, p.Y * s * 2.1, p.Z * s * 2.1) * 0.3 + Noise(p.X * s * 4.3, p.Y * s * 4.3 + 5, p.Z * s * 4.3) * 0.2;

// ── Solids ──
static double Box(V p, V c, V half, double r) { var q = new V(Math.Abs(p.X - c.X) - half.X + r, Math.Abs(p.Y - c.Y) - half.Y + r, Math.Abs(p.Z - c.Z) - half.Z + r); return new V(Math.Max(q.X, 0), Math.Max(q.Y, 0), Math.Max(q.Z, 0)).Length + Math.Min(Math.Max(q.X, Math.Max(q.Y, q.Z)), 0) - r; }
static double Capsule(V p, V a, V b, double r) { var pa = p - a; var ba = b - a; var h = Math.Clamp(pa.Dot(ba) / ba.Dot(ba), 0, 1); return (pa - ba * h).Length - r; }
static double Cylinder(V p, V c, double r, double half, double round) { var dx = Math.Sqrt((p.X - c.X) * (p.X - c.X) + (p.Y - c.Y) * (p.Y - c.Y)) - r + round; var dz = Math.Abs(p.Z - c.Z) - half + round; return Math.Min(Math.Max(dx, dz), 0) + Math.Sqrt(Math.Max(dx, 0) * Math.Max(dx, 0) + Math.Max(dz, 0) * Math.Max(dz, 0)) - round; }
static double Ball(V p, V c, double r) => (p - c).Length - r;
static double Smooth(double a, double b, double k) { var h = Math.Clamp(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h); }
static C Mix(C a, C b, double t) => new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t);

// ── Materials ──
C Stone(V p, double seed, C baseColour)
{
    var n = Fbm(p + new V(seed * 37, seed * 11, 0), 0.06); var fine = Fbm(p, 0.35);
    var c = Mix(baseColour * 0.72, baseColour * 1.18, n * 0.75 + fine * 0.35 - 0.05);
    var moss = Math.Clamp((Fbm(p + new V(71, 13, 5), 0.035) - 0.60) * 6, 0, 1);
    return Mix(c, new C(0.42, 0.50, 0.30), moss * 0.45);
}
double Rough(V p) => Fbm(p, 0.22) * 2.6 + Fbm(p, 0.6) * 0.9;
C stoneGrey = new(0.72, 0.69, 0.66), stoneWarm = new(0.80, 0.70, 0.58), stoneBlue = new(0.60, 0.65, 0.74);

// Bricks on a plane (u along, v up): how far out it is there, and the brick's number
(double Out, int Id) Bricks(double u, double v, int seed)
{
    const double bh = 24, bw = 32;
    var row = (int)Math.Floor(v / bh); var uu = u + (row & 1) * bw / 2; var col = (int)Math.Floor(uu / bw);
    double fu = uu - col * bw, fv = v - row * bh; var id = ((col % 2 + 2) % 2) * 7 + row * 13 + seed * 101;
    var edge = Math.Min(Math.Min(fu, bw - fu), Math.Min(fv, bh - fv));
    return ((Hash(id, 3, 7) - 0.5) * 3.2 + Math.Min(0, edge - 2.6) * 1.5, id);
}

var pieces = new List<Piece>();
Piece Make(string name, V lo, V hi, Func<V, double> solid, Func<V, V, C> colour, Func<V, double>? bump = null, bool own = false)
{
    var corners = from x in new[] { lo.X, hi.X } from y in new[] { lo.Y, hi.Y } from z in new[] { lo.Z, hi.Z } select Screen(new V(x, y, z));
    int x0 = (int)Math.Floor(corners.Min(c => c.X)) - 1, x1 = (int)Math.Ceiling(corners.Max(c => c.X)) + 1, y0 = (int)Math.Floor(corners.Min(c => c.Y)) - 1, y1 = (int)Math.Ceiling(corners.Max(c => c.Y)) + 1;
    var piece = new Piece(name, x0, y0, x1 - x0, y1 - y0);
    Parallel.For(0, piece.H, j =>
    {
        for (var i = 0; i < piece.W; i++)
        {
            double r = 0, g = 0, b = 0; var hits = 0; V normal = default, at = default; var best = double.MinValue;
            for (var s = 0; s < 4; s++)
            {
                double sx = x0 + i + 0.25 + s % 2 * 0.5, sy = y0 + j + 0.25 + s / 2 * 0.5;
                // the ray: where z is hi.Z, and on from there away from the viewer
                var z = hi.Z + 40; double sum = (sy + z * 0.625) * 4, dif = sx * 2; var p = new V((sum + dif) / 2, (sum - dif) / 2, z) + toViewer * 60;
                var t = 0.0; var hit = false; var far = 320 + (hi - lo).Length;
                for (var step = 0; step < 220 && t < far; step++) { var d = solid(p); if (d < 0.05) { hit = true; break; } p -= toViewer * (d * 0.8); t += d * 0.8; }
                if (!hit) continue;
                double e = 0.35; var n = new V(solid(p + new V(e, 0, 0)) - solid(p - new V(e, 0, 0)), solid(p + new V(0, e, 0)) - solid(p - new V(0, e, 0)), solid(p + new V(0, 0, e)) - solid(p - new V(0, 0, e))).Unit();
                if (bump is not null) { e = 0.7; var bn = new V(bump(p + new V(e, 0, 0)) - bump(p - new V(e, 0, 0)), bump(p + new V(0, e, 0)) - bump(p - new V(0, e, 0)), bump(p + new V(0, 0, e)) - bump(p - new V(0, 0, e))) * (1 / (2 * e)); n = (n - (bn - n * bn.Dot(n)) * 0.55).Unit(); }
                var c = colour(p, n); r += c.R; g += c.G; b += c.B; hits++; normal += n; if (Depth(p) > best) { best = Depth(p); at = p; }
            }
            if (hits < 2) continue;
            var q = j * piece.W + i; piece.Colour[q] = new C(r / hits, g / hits, b / hits); piece.Normal[q] = normal.Unit(); piece.At[q] = at; piece.On[q] = true;
        }
    });
    piece.Own = own; pieces.Add(piece); return piece;
}

// ── The keep ──
for (var v = 0; v < 4; v++)
{
    var seed = v; var half = v == 3;
    Make($"FLOOR{v}", new V(0, 0, -14), new V(64, 64, 2), p =>
    {
        if (!half) return Box(p, new V(32, 32, -7), new V(32, 32, 7 - Hash(seed, 1, 1) * 0.8), 2.2);
        return Math.Min(Box(p, new V(32, 15.8, -7), new V(32, 15.8, 6.6), 2), Box(p, new V(32, 48, -7), new V(32, 16, 6.9), 2));
    }, (p, n) => Stone(p + new V(seed * 90, 0, 0), seed, Mix(stoneGrey, seed == 1 ? stoneWarm : stoneBlue, 0.35)), Rough);
}
for (var v = 0; v < 3; v++)
{
    var seed = v;
    Make($"BLOCK{v}", new V(0, 0, 0), new V(64, 64, 64), p =>
    {
        var d = Box(p, new V(32, 32, 32), new V(32, 32, 32), 3.5);
        if (seed == 1) { var f = Math.Max(Math.Abs(p.X - 32), Math.Abs(p.Y - 32)); d = Math.Max(d, -(3.0 - Math.Abs(p.Z - 32)) * (f > 26 ? 1 : 0)); }        // (a course across it)
        if (seed == 2) { d = Math.Max(d, -Box(p, new V(32, 64, 32), new V(19, 3, 19), 1.5)); d = Math.Max(d, -Box(p, new V(64, 32, 32), new V(3, 19, 19), 1.5)); d = Math.Max(d, -Box(p, new V(32, 32, 64), new V(19, 19, 3), 1.5)); }
        return d;
    }, (p, n) => Stone(p + new V(0, seed * 77, 0), seed, seed == 2 ? stoneWarm : stoneGrey), Rough);
}
Make("SLAB", new V(0, 0, 0), new V(64, 64, 32), p => Box(p, new V(32, 32, 16), new V(32, 32, 16), 3), (p, n) => Stone(p, 5, stoneWarm), Rough);
Make("CUBE", new V(0, 0, 0), new V(32, 32, 32), p => Box(p, new V(16, 16, 16), new V(16, 16, 16), 2.5), (p, n) => Stone(p + new V(40, 40, 0), 6, stoneWarm), Rough);
Make("PILLAR", new V(6, 6, 0), new V(58, 58, 140), p =>
{
    double a = Math.Atan2(p.Y - 32, p.X - 32), flute = Math.Pow(Math.Abs(Math.Cos(a * 6)), 0.6) * 1.8;
    var d = Cylinder(p, new V(32, 32, 70), 17.5 + flute - 1.8, 70, 1);
    return Math.Min(d, Math.Min(Box(p, new V(32, 32, 6), new V(25, 25, 6), 2), Math.Min(Cylinder(p, new V(32, 32, 14), 22, 3.5, 3), Math.Min(Box(p, new V(32, 32, 135), new V(25, 25, 5), 2), Cylinder(p, new V(32, 32, 126), 22, 4, 3.5)))));
}, (p, n) => Stone(p, 9, stoneWarm), Rough);
Make("CRATE", new V(0, 0, 0), new V(56, 56, 56), p =>
{
    var c = new V(28, 28, 28); var d = Box(p, c, new V(25.5, 25.5, 25.5), 1.2); var q = new V(Math.Abs(p.X - 28), Math.Abs(p.Y - 28), Math.Abs(p.Z - 28));
    double Bar(double a, double b, double f) => Math.Max(Math.Max(f - 28, 24.5 - f), Math.Max(Math.Max(a, b) - 28, 20 - Math.Max(a, b)));          // the frame of each side
    d = Math.Min(d, Math.Min(Bar(q.X, q.Y, q.Z), Math.Min(Bar(q.X, q.Z, q.Y), Bar(q.Y, q.Z, q.X))));
    return d;
}, (p, n) =>
{
    var (u, w) = Math.Abs(n.Z) > 0.7 ? (p.X, p.Y) : Math.Abs(n.X) > 0.7 ? (p.Y, p.Z) : (p.X, p.Z);
    var grain = Noise(u * 0.09, w * 0.9, 3) * 0.6 + Noise(u * 0.2, w * 2.2, 8) * 0.4; var plank = Hash((int)Math.Floor(w / 11), 5, 5);
    var gap = Math.Abs(w / 11 - Math.Round(w / 11)) < 0.07 ? 0.45 : 1; return new C(0.74, 0.50, 0.28) * ((0.62 + grain * 0.4 + plank * 0.2) * gap);
}, p => Noise(p.X * 0.3, p.Y * 0.3, p.Z * 1.2) * 1.5);
Make("BRAZIER", new V(8, 8, 0), new V(56, 56, 52), p =>
{
    var c = new V(32, 32, 0); var d = 1e9;
    for (var k = 0; k < 3; k++) { var a = k * Math.PI * 2 / 3 + 0.5; d = Math.Min(d, Capsule(p, new V(32 + Math.Cos(a) * 20, 32 + Math.Sin(a) * 20, 1), new V(32 + Math.Cos(a) * 9, 32 + Math.Sin(a) * 9, 34), 2.1)); }
    var bowl = Math.Max(Ball(p, new V(32, 32, 50), 21), p.Z - 47); bowl = Math.Max(bowl, -Ball(p, new V(32, 32, 53), 18.5));
    d = Math.Min(d, bowl); d = Math.Min(d, Math.Max(Ball(p, new V(32, 32, 30), 20), Ball(p, new V(32, 32, 52), 18) - 0) + (Noise(p.X * 0.25, p.Y * 0.25, p.Z * 0.25) - 0.5) * 4);
    var ring = new V(Math.Sqrt((p.X - 32) * (p.X - 32) + (p.Y - 32) * (p.Y - 32)) - 20.3, p.Z - 46, 0).Length - 2; return Math.Min(d, ring);
}, (p, n) => { var r2 = (p.X - 32) * (p.X - 32) + (p.Y - 32) * (p.Y - 32); return p.Z > 34 && p.Z < 46 && r2 < 300 && n.Z > 0.2 ? new C(0.30, 0.22, 0.20) * (0.7 + Noise(p.X * 0.4, p.Y * 0.4, 1) * 0.8) : new C(0.42, 0.38, 0.38) * (0.75 + Fbm(p, 0.2) * 0.6); });

// ── The kitchen, and what floats ──
C Wood(V p, double u, double w, double plank) => new C(0.62, 0.43, 0.25) * (0.60 + Noise(u * 0.08, w * 0.9, 3) * 0.45 + Noise(u * 0.2, w * 2.0, 8) * 0.2 + plank * 0.25);
for (var v = 0; v < 2; v++)
{
    var seed = v;           // glazed tiles, one light and one dark, some chipped
    double Edge(V p) { double fx = p.X - Math.Floor(p.X / 32) * 32, fy = p.Y - Math.Floor(p.Y / 32) * 32; return Math.Min(Math.Min(fx, 32 - fx), Math.Min(fy, 32 - fy)); }
    bool Chip(V p) => Noise(p.X * 0.13 + seed * 40, p.Y * 0.13, 6) > 0.80;
    Make($"TILED{v}", new V(0, 0, -14), new V(64, 64, 2), p => Math.Max(Box(p, new V(32, 32, -7), new V(32, 32, 7), 0.5), p.Z + Math.Max(0, 1.3 - Edge(p)) * 0.9 + (Chip(p) ? 1.2 : 0) + Hash((int)Math.Floor(p.X / 32), (int)Math.Floor(p.Y / 32), seed) * 0.6) * 0.8,
        (p, n) => Chip(p) || Edge(p) < 1.1 ? new C(0.46, 0.42, 0.38) : (((int)Math.Floor(p.X / 32) + (int)Math.Floor(p.Y / 32)) & 1) == 0 ? new C(0.88, 0.84, 0.74) * (0.9 + Fbm(p, 0.1) * 0.2) : new C(0.28, 0.42, 0.50) * (0.85 + Fbm(p, 0.1) * 0.35));
}
// ── The fourth floor, frozen ── (ice: pale and deep by turns, cracked, bubbles in it, and streaks where it shines)
for (var v = 0; v < 2; v++)
{
    var seed = v;
    double Crack(V p) => Math.Abs(Noise(p.X * 0.045 + seed * 31, p.Y * 0.045, 4) - 0.5) + Math.Abs(Noise(p.X * 0.11, p.Y * 0.11 + seed * 17, 9) - 0.5) * 0.4;
    Make($"ICE{v}", new V(0, 0, -14), new V(64, 64, 2), p => Math.Max(Box(p, new V(32, 32, -7), new V(32, 32, 7), 1.4), p.Z + (Crack(p) < 0.03 ? 0.7 : 0) + (Noise(p.X * 0.05, p.Y * 0.05, seed) - 0.5) * 0.8) * 0.8,
        (p, n) =>
        {
            var deep = Fbm(p + new V(seed * 70, 0, 0), 0.035);
            var c = Mix(new C(0.40, 0.56, 0.72), new C(0.80, 0.90, 0.97), Math.Clamp(deep * 1.3 - 0.15, 0, 1));
            var shine = Math.Sin((p.X + p.Y) * 0.09 + Noise(p.X * 0.04, p.Y * 0.04, 7 + seed) * 4);
            if (shine > 0.86) c = Mix(c, new C(0.97, 0.99, 1.0), (shine - 0.86) * 4);
            if (Crack(p) < 0.03) c = Mix(c, new C(0.94, 0.97, 1.0), 0.75);
            if (Hash((int)Math.Floor(p.X / 3), (int)Math.Floor(p.Y / 3), 11 + seed) > 0.985) c = Mix(c, new C(0.95, 0.98, 1.0), 0.6);
            return Math.Abs(n.Z) < 0.7 ? c * 0.78 : c;
        }, p => Noise(p.X * 0.15, p.Y * 0.15, 3) * 0.4);
}
Make("RAFT", new V(0, 0, 0), new V(64, 64, 18), p =>
{
    var d = 1e9; for (var i = 0; i < 5; i++) d = Math.Min(d, Math.Max(new V(0, p.Y - 7 - i * 12.5, p.Z - 7.5).Length - 6.6 + Noise(p.X * 0.12, i * 9, 1) * 0.8, Math.Abs(p.X - 32) - 31 + Hash(i, 2, 2) * 5));
    foreach (var x in new[] { 13.0, 51.0 }) d = Math.Min(d, Box(p, new V(x, 32, 15.4), new V(4.6, 31, 2.2), 0.8)); return d;
}, (p, n) => p.Z > 13.4 && (Math.Abs(p.X - 13) < 5 || Math.Abs(p.X - 51) < 5) ? Wood(p, p.Y, p.X, 0.7) : n.X > 0.7 ? new C(0.78, 0.60, 0.38) * (0.8 + 0.2 * Math.Sin(new V(0, (p.Y - 7) % 12.5, p.Z - 7.5).Length * 2.6)) : Wood(p, p.X, p.Y + p.Z, Hash((int)Math.Floor((p.Y + 0.7) / 12.5), 7, 7) * 0.8), p => Noise(p.X * 0.25, p.Y * 1.0, p.Z * 1.0) * 1.3);
Make("BARREL", new V(4, 4, 0), new V(60, 60, 53), p =>
{
    var r = Math.Sqrt((p.X - 32) * (p.X - 32) + (p.Y - 32) * (p.Y - 32)); var bulge = 25 - Math.Pow((p.Z - 26) / 26, 2) * 5; var a = Math.Atan2(p.Y - 32, p.X - 32) * 14 / Math.PI;
    var d = Math.Max(r - bulge + Math.Max(0, 0.10 - Math.Abs(a - Math.Round(a))) * 7, Math.Abs(p.Z - 26) - 26); d = Math.Max(d, -Math.Max(r - 17.5, 49.4 - p.Z));
    foreach (var z in new[] { 9.0, 43.0 }) d = Math.Min(d, Math.Max(Math.Abs(r - bulge) - 1.1, Math.Abs(p.Z - z) - 2.6)); return d * 0.8;
}, (p, n) => Math.Abs(p.Z - 9) < 2.7 || Math.Abs(p.Z - 43) < 2.7 ? new C(0.36, 0.35, 0.38) : Wood(p, p.Z, Math.Atan2(p.Y - 32, p.X - 32) * 22, Hash((int)Math.Floor(Math.Atan2(p.Y - 32, p.X - 32) * 14 / Math.PI + 0.5), 5, 1)) * 1.05);
Make("TABLE", new V(0, 0, 0), new V(128, 64, 62), p =>
{
    var d = Box(p, new V(64, 32, 44.5), new V(63, 31, 3.5), 1); foreach (var x in new[] { 9.0, 119.0 }) foreach (var y in new[] { 9.0, 55.0 }) d = Math.Min(d, Box(p, new V(x, y, 21), new V(5, 5, 21), 1.2));
    d = Math.Min(d, Box(p, new V(64, 32, 38), new V(54, 24, 3), 1)); d = Math.Min(d, Cylinder(p, new V(92, 18, 49.4), 11, 1.4, 1)); d = Math.Min(d, Smooth(Ball(p, new V(90, 18, 53), 6.5), Ball(p, new V(96, 19, 53), 5.8), 2));   // a plate, a loaf on it
    d = Math.Min(d, Math.Max(Cylinder(p, new V(112, 14, 53), 5, 5, 1), -Cylinder(p, new V(112, 14, 57), 3.6, 6, 0.5))); return d;                                                  // a mug
}, (p, n) => p.Z > 50.4 && p.X > 104 ? new C(0.50, 0.58, 0.62) : p.Z > 50.6 && p.X > 78 ? new C(0.86, 0.60, 0.30) * (0.85 + Fbm(p, 0.4) * 0.4) : p.Z > 48.2 && p.X > 78 ? new C(0.85, 0.86, 0.84) : Wood(p, p.X, p.Y + p.Z * 0.3, Hash((int)Math.Floor(p.Y / 10.7), 3, 9)) * (Math.Abs(p.Y / 10.7 - Math.Round(p.Y / 10.7)) < 0.06 && n.Z > 0.7 ? 0.5 : 1.12));
Make("POT", new V(8, 8, 0), new V(56, 56, 44), p =>
{
    var c = new V(32, 32, 0); var d = Math.Max(Ball(p, new V(32, 32, 22), 21), p.Z - 37); d = Math.Max(d, -Ball(p, new V(32, 32, 26), 18)); d = Math.Min(d, new V(Math.Sqrt((p.X - 32) * (p.X - 32) + (p.Y - 32) * (p.Y - 32)) - 16.5, p.Z - 37, 0).Length - 2.4);
    for (var k = 0; k < 3; k++) { var a = k * 2.094 + 0.4; d = Math.Min(d, Capsule(p, new V(32 + Math.Cos(a) * 13, 32 + Math.Sin(a) * 13, 1.5), new V(32 + Math.Cos(a) * 11, 32 + Math.Sin(a) * 11, 9), 2.4)); } return d;
}, (p, n) => new C(0.30, 0.30, 0.34) * (0.8 + Fbm(p, 0.2) * 0.6), p => Noise(p.X * 0.4, p.Y * 0.4, p.Z * 0.4) * 1.2);

// ── The tower's top ── (a cell of its battlement along x, and along y; the beacon; the hatch he comes up through)
foreach (var (turn, side) in new[] { (false, "X"), (true, "Y") })
{
    V T(V p) => turn ? new V(p.Y, p.X, p.Z) : p;
    Make($"CRENEL{side}", new V(0, 0, 0), T(new V(64, 16, 48)), q => { var p = T(q); var (o, _) = Bricks(p.X, p.Z, 60); return Math.Min(Box(p, new V(32, 8, 9), new V(32, 8, 9), 1.6) - o * 0.12, Math.Min(Box(p, new V(32, 8, 24), new V(19, 8, 19), 1.6) - o * 0.10, Box(p, new V(32, 8, 44.5), new V(21, 8, 3), 1.4))); },
        (q, n) => { var p = T(q); var (_, id) = Bricks(p.X, p.Z, 60); var c = Stone(p + new V(id * 5, 0, 0), id % 9, Mix(stoneGrey, stoneBlue, Hash(id, 9, 1))); return n.Z > 0.6 ? Mix(c, new C(0.90, 0.94, 1.0), Math.Clamp(Fbm(p + new V(turn ? 90 : 0, 0, 0), 0.11) * 3 - 0.75, 0, 0.92)) : c; }, Rough);       // (snow on it)
}
Make("PYRE", new V(0, 0, 0), new V(64, 64, 72), p =>
{
    var d = Box(p, new V(32, 32, 9), new V(31, 31, 9), 2.2); d = Math.Min(d, Box(p, new V(32, 32, 20), new V(25, 25, 3), 1.6));
    for (var k = 0; k < 9; k++) { double a = k * Math.PI * 2 / 9 + Hash(k, 3, 3) * 0.3, r = 19 - (k % 3) * 2.0; d = Math.Min(d, Capsule(p, new V(32 + Math.Cos(a) * r, 32 + Math.Sin(a) * r, 23), new V(32 + Math.Cos(a + 0.5) * 5, 32 + Math.Sin(a + 0.5) * 5, 60 + Hash(k, 1, 3) * 8), 3.6 - Hash(k, 5, 3))); }
    foreach (var z in new[] { 33.0, 46.0 }) d = Math.Min(d, new V(Math.Sqrt((p.X - 32) * (p.X - 32) + (p.Y - 32) * (p.Y - 32)) - (30.5 - z * 0.33), p.Z - z, 0).Length - 1.5); return d;
}, (p, n) => p.Z < 23.5 ? Stone(p, 4, stoneGrey) : Math.Abs(p.Z - 33) < 1.8 || Math.Abs(p.Z - 46) < 1.8 ? new C(0.36, 0.34, 0.36) : Wood(p, p.Z, Math.Atan2(p.Y - 32, p.X - 32) * 14, 0.5) * 1.1);
Make("HATCH", new V(0, 0, 0), new V(64, 64, 3), p => Math.Min(Box(p, new V(32, 32, 0.4), new V(26, 26, 1.6), 0.6), new V(new V(p.X - 32, p.Y - 48, 0).Length - 4, p.Z - 2, 0).Length - 0.9), (p, n) => new V(p.X - 32, p.Y - 48, 0).Length < 5.4 && p.Z > 2.1 ? new C(0.6, 0.58, 0.6) : Math.Abs(p.X - 14) < 3 || Math.Abs(p.X - 50) < 3 ? new C(0.34, 0.33, 0.35) : Wood(p, p.X, p.Y, Hash((int)(p.Y / 8.6), 4, 4)) * (Math.Abs(p.Y / 8.6 - Math.Round(p.Y / 8.6)) < 0.08 ? 0.5 : 1.1));

// ── The library and the attic ──
C[] covers = [new(0.62, 0.17, 0.15), new(0.17, 0.30, 0.52), new(0.18, 0.40, 0.26), new(0.70, 0.52, 0.20), new(0.40, 0.22, 0.44), new(0.46, 0.30, 0.18), new(0.24, 0.40, 0.44)];
// A shelf's face, u along it, v up: how far in what one sees there is, and which book (-1 the wood, -2 the dark behind)
(double In, int Book, double Up) Books(double u, double v, int seed, double high)
{
    var level = (int)Math.Floor(v / 31); var up = v - level * 31; if (u < 4 || u > 60 || up < 4 || v > high - 5) return (0, -1, 0);
    double at = 4; for (var i = 0; at < 60; i++) { var wide = 4.6 + Hash(i, level, seed) * 4.2; if (u < at + wide) { if (Hash(i, level, seed + 9) > 0.90) return (12, -2, 0); var tall = 17 + Hash(i, level, seed + 3) * 8.5; if (up - 4 > tall) return (12, -2, 0); var round = (u - at - wide / 2) / (wide / 2); return (1.2 + Hash(i, level, seed + 5) * 2.6 + round * round * 1.3, i + level * 17 + seed * 5, (up - 4) / tall); } at += wide; }
    return (12, -2, 0);
}
foreach (var (name, high) in new[] { ("CASE", 128.0), ("CASELOW", 64.0) })
    Make(name, new V(0, 0, 0), new V(64, 64, high), p =>
    {
        double front = Books(p.X, p.Z, 1, high).In, side = Books(64 - p.Y, p.Z, 2, high).In;
        return Math.Max(Math.Max(Math.Max(p.X - 64 + side, -p.X), Math.Max(p.Y - 64 + front, -p.Y)), Math.Max(p.Z - high, -p.Z)) * 0.42;
    }, (p, n) =>
    {
        if (p.Z > high - 1) return Wood(p, p.X, p.Y, Hash((int)(p.Y / 16), 2, 2)) * 0.92;
        var (_, book, up) = p.Y - 64 > p.X - 64 - 0.0 && n.Y > n.X || p.Y > 63.5 - 13 && n.Y >= n.X ? Books(p.X, p.Z, 1, high) : Books(64 - p.Y, p.Z, 2, high);
        if (book == -1) return Wood(p, p.Z, p.X + p.Y, 0.35) * 0.78; if (book == -2) return new C(0.10, 0.07, 0.06);
        var c = covers[(int)(Hash(book, 1, 4) * covers.Length) % covers.Length] * (0.85 + Hash(book, 2, 4) * 0.35); return up is > 0.72 and < 0.80 or > 0.14 and < 0.20 ? new C(0.86, 0.68, 0.32) : up is > 0.45 and < 0.62 && Hash(book, 3, 4) > 0.5 ? c * 0.62 : c;
    });
Make("BOOKS", new V(0, 0, 0), new V(32, 32, 32), p => { var d = 1e9; for (var i = 0; i < 4; i++) d = Math.Min(d, Box(p, new V(16 + (Hash(i, 1, 8) - 0.5) * 3, 16 + (Hash(i, 2, 8) - 0.5) * 3, 4 + i * 8), new V(15 - Hash(i, 3, 8) * 2, 14.4 - Hash(i, 4, 8) * 3, 3.9), 0.9)); return d; },
    (p, n) => { var i = Math.Clamp((int)(p.Z / 8), 0, 3); var z = p.Z - i * 8; return z is > 1.4 and < 6.6 && Math.Abs(n.Z) < 0.5 && n.X > 0.3 ? new C(0.88, 0.82, 0.66) * (0.86 + 0.14 * Math.Sin(p.Z * 9)) : covers[(i * 2 + 1) % covers.Length] * (z > 7 && (p.X < 5 || p.X > 27) ? 0.7 : 1); });
Make("DESK", new V(0, 0, 0), new V(128, 64, 66), p =>
{
    var d = Box(p, new V(64, 32, 45), new V(63, 31, 3), 1); foreach (var x in new[] { 16.0, 112.0 }) d = Math.Min(d, Box(p, new V(x, 32, 21), new V(12, 27, 21), 1.2));
    var fold = Math.Abs(p.X - 44) / 16; d = Math.Min(d, Math.Max(Box(p, new V(44, 30, 50), new V(17, 12, 3), 0.6), p.Z - 49.6 - Math.Sin(Math.Min(fold, 1) * 2.6) * 2.2) * 0.8);                                          // an open book
    d = Math.Min(d, Cylinder(p, new V(78, 14, 51), 4, 3, 1)); d = Math.Min(d, Capsule(p, new V(79, 14, 52), new V(86, 9, 65), 0.9)); foreach (var i in new[] { 0, 1 }) d = Math.Min(d, Box(p, new V(104 + i, 20, 50 + i * 4), new V(10, 8 - i, 1.9), 0.6)); return d;
}, (p, n) => p.Z > 48.2 && p.X < 62 ? new C(0.93, 0.88, 0.74) * (n.Z > 0.5 && Math.Abs(p.X - 44) > 2.5 && ((int)Math.Floor(p.Y / 2.2) & 1) == 0 && Math.Abs(p.Y - 30) < 9 ? 0.72 : 1) : p.Z > 48.2 && p.X < 90 ? p.Z > 54 ? new C(0.92, 0.92, 0.95) : new C(0.20, 0.22, 0.34) : p.Z > 48.2 ? covers[p.Z > 52 ? 2 : 0] : Wood(p, p.X, p.Y + p.Z * 0.3, Hash((int)Math.Floor(p.Y / 16), 3, 9)) * (n.Y > 0.6 && p.Z < 42 && Math.Abs(p.Z % 14 - 7) > 6 ? 0.5 : 0.98));
Make("GLOBE", new V(8, 8, 0), new V(56, 56, 62), p =>
{
    var c = new V(32, 32, 39); var d = Ball(p, c, 17); var ring = new V(new V(p.X - 32, p.Y - 32, p.Z - 39).Length - 19.4, (p.X - 32) * 0.7 - (p.Y - 32) * 0.7, 0).Length - 1.3; d = Math.Min(d, ring);
    d = Math.Min(d, Capsule(p, new V(32, 32, 6), new V(32, 32, 20), 2.4)); d = Math.Min(d, Cylinder(p, new V(32, 32, 3), 14, 3, 1.6)); return d;
}, (p, n) => new V(p.X - 32, p.Y - 32, p.Z - 39).Length < 17.6 ? Math.Abs((p.Z - 39) % 8.5) < 0.45 ? new C(0.60, 0.62, 0.56) : Fbm(p + new V(5, 40, 9), 0.075) > 0.53 ? new C(0.62, 0.60, 0.32) : new C(0.22, 0.44, 0.58) : p.Z > 18 ? new C(0.80, 0.62, 0.28) : Wood(p, p.Z, p.X, 0.3));
Make("RUG", new V(0, 0, 0), new V(128, 96, 1.4), p => Math.Max(Box(p, new V(64, 48, 0), new V(62, 46, 1.1), 0.3), -p.Z - 1) * 0.8, (p, n) =>
{
    double e = Math.Min(Math.Min(p.X - 2, 126 - p.X), Math.Min(p.Y - 2, 94 - p.Y)), r = new V((p.X - 64) * 0.8, p.Y - 48, 0).Length, q = Math.Abs(p.X - 64) * 0.62 + Math.Abs(p.Y - 48); var c = new C(0.56, 0.13, 0.14);
    if (e < 3) c = new C(0.28, 0.10, 0.12); else if (e < 6) c = new C(0.84, 0.64, 0.30); else if (e < 12) c = ((int)((p.X + p.Y) / 6) & 1) == 0 ? new C(0.22, 0.26, 0.42) : new C(0.66, 0.20, 0.18); else if (Math.Abs(q - 34) < 1.8 || Math.Abs(r - 14) < 1.8 || Math.Abs(p.X - 64) < 1.5 && Math.Abs(p.Y - 48) < 21) c = new C(0.88, 0.68, 0.32); else if (q < 34) c = new C(0.24, 0.24, 0.40);
    return c * (0.86 + Fbm(p, 0.5) * 0.25);
});
Make("TRUNK", new V(0, 0, 0), new V(64, 64, 32), p =>
{
    var d = Box(p, new V(32, 32, 11), new V(30.5, 29, 11), 1.2); d = Math.Min(d, Math.Max(new V(0, (p.Y - 32) * 0.42, p.Z - 17).Length - 14, Math.Max(Math.Abs(p.X - 32) - 31.4, Math.Max(21.4 - p.Z, Math.Abs(p.Y - 32) - 30.6))) * 0.8);
    foreach (var x in new[] { 13.0, 51.0 }) d = Math.Min(d, Math.Max(Math.Max(Box(p, new V(32, 32, 11), new V(32, 30.4, 11.6), 1), new V(0, 0, 0).Length), Math.Abs(p.X - x) - 2.6)); return Math.Min(d, Box(p, new V(32, 61.6, 19), new V(4.5, 1.6, 4.5), 0.8));
}, (p, n) => p.Y > 60 && Math.Abs(p.X - 32) < 5 && p.Z > 14 ? new C(0.84, 0.66, 0.30) : (Math.Abs(p.X - 13) < 2.8 || Math.Abs(p.X - 51) < 2.8) && p.Z < 23 ? new C(0.40, 0.38, 0.40) : Math.Abs(p.Z - 21.8) < 0.8 ? new C(0.16, 0.10, 0.07) : Wood(p, p.X, p.Z * 1.4 + p.Y * 0.5, 0.2) * new[] { 0.95, 1.05 }[p.Z > 22 ? 1 : 0]);
for (var v = 0; v < 2; v++)
{
    var seed = v; double Gap(V p) => Math.Abs(p.Y / 12.8 - Math.Round(p.Y / 12.8)) * 12.8; int Board(V p) => (int)Math.Floor(p.Y / 12.8) + seed * 7; double Joint(V p) => Math.Abs(p.X - 12 - Hash(Board(p), 4, 4) * 40);
    Make($"BOARDS{v}", new V(0, 0, -10), new V(64, 64, 1), p => Math.Max(Box(p, new V(32, 32, -5), new V(32, 32, 5), 0.3), p.Z + Math.Max(0, 1.1 - Gap(p)) * 1.2 + Math.Max(0, 0.8 - Joint(p)) + Hash(Board(p), 1, 1) * 0.6) * 0.7, (p, n) => Gap(p) < 0.8 || Joint(p) < 0.6 ? new C(0.14, 0.09, 0.07) : Math.Abs(Joint(p) - 3) < 0.7 && Math.Abs(Gap(p) - 3.4) < 0.8 ? new C(0.30, 0.28, 0.28) : Wood(p, p.X, p.Y, Hash(Board(p), 2, 1)) * 1.22, p => Noise(p.X * 0.12, p.Y * 0.8, 4) * 0.9);
}
Make("LOOSE", new V(0, 0, 0), new V(64, 64, 8), p => { var d = 1e9; for (var i = 0; i < 4; i++) d = Math.Min(d, Box(p, new V(32 + (Hash(i, 3, 6) - 0.5) * 4, 8 + i * 16, 5.4), new V(30, 7.1, 2.4), 0.8)); foreach (var x in new[] { 12.0, 52.0 }) d = Math.Min(d, Box(p, new V(x, 32, 1.6), new V(3, 30, 1.6), 0.5)); return d; },
    (p, n) => Wood(p, p.X, p.Y, Hash((int)(p.Y / 16), 6, 6)) * 1.12, p => Noise(p.X * 0.2, p.Y * 0.9, 2) * 1.2);
Make("ROPE", new V(-6, -6, 0), new V(6, 6, 120), p => Math.Min(Capsule(p, new V(0, 0, 8), new V(0, 0, 120), 1.2 + 0.25 * Math.Sin(p.Z * 1.6 + Math.Atan2(p.Y, p.X))), Math.Min(Ball(p, new V(0, 0, 8), 3.6), Cylinder(p, new V(0, 0, 3), 3 + (6 - p.Z) * 0.2, 3, 0.6))), (p, n) => p.Z < 12 ? new C(0.78, 0.18, 0.16) : new C(0.82, 0.72, 0.50));
for (var k = 0; k < 3; k++)
{
    double a = (k - 1) * 0.34, ca = Math.Cos(a), sa = Math.Sin(a); V T(V p) { var z = p.Z - 50; return new V(p.X * ca - z * sa, p.Y, p.X * sa + z * ca + 50); }
    Make($"BELL{k}", new V(-30, -28, -4), new V(30, 28, 56), q => { var p = T(q); var r = Math.Sqrt(p.X * p.X + p.Y * p.Y); var t = Math.Clamp((44 - p.Z) / 40, 0, 1); var wide = 9 + 8 * Math.Pow(t, 0.8) + 6.5 * Math.Pow(t, 6); var d = Math.Max(r - wide, Math.Max(4 - p.Z, p.Z - 44)) * 0.8; d = Math.Min(d, new V(r - 20.6, p.Z - 6, 0).Length - 1.6); d = Math.Min(d, Ball(p, new V(0, 0, 0), 4.4)); d = Math.Min(d, new V(Math.Max(0, Math.Abs(p.X) - 3), 0, 0).Length + Cylinder(p, new V(0, 0, 47), 4, 5, 1)); return d; },
        (q, n) => { var p = T(q); return p.Z < 1 ? new C(0.40, 0.36, 0.36) : Math.Abs(p.Z - 33) < 1 || Math.Abs(p.Z - 12) < 0.9 ? new C(0.58, 0.38, 0.14) : new C(0.86, 0.62, 0.26) * (0.86 + Fbm(p, 0.15) * 0.25); }, own: true);
}
Make("BEAM", new V(0, 0, 0), new V(64, 24, 20), p => Box(p, new V(32, 12, 10), new V(33, 11, 9.5), 1.6), (p, n) => Wood(p, p.X, p.Y + p.Z, 0.2) * 0.9, p => Noise(p.X * 0.15, p.Y * 0.8, p.Z * 0.8) * 1.5);
// A bat: four pictures of its wings, to the left and to the right; and one that sleeps, its head down
for (var side = -1; side < 2; side += 2) for (var k = 0; k < 4; k++)
{
    const int w = 38, h = 30; var p = new Piece($"BAT{side}_{k}", -w / 2, -h / 2, w, h) { Own = true, Flat = true }; double tip = new[] { 10.0, 3, -7, -1 }[k], bob = new[] { -1.5, 0, 1.5, 0 }[k];
    for (var j = 0; j < h; j++) for (var i = 0; i < w; i++)
    {
        double u = i + 0.5 - w / 2.0, v = h / 2.0 - j - 0.5 - bob, a = Math.Abs(u); C? c = null; var shines = false; var t = (a - 3) / 15;
        if (t is > 0 and < 1) { double top = 2 + tip * t + 3.4 * Math.Sin(Math.PI * Math.Min(1, t * 1.25)), low = top - 9.5 * (1 - t * 0.62) + 2.6 * Math.Abs(Math.Sin(t * Math.PI * 2.5)); if (v < top && v > low) c = v > top - 1.3 ? new C(0.62, 0.44, 0.60) : Math.Abs(Math.Sin(t * Math.PI * 2.5)) < 0.16 ? new C(0.44, 0.30, 0.44) : new C(0.24, 0.15, 0.26); }
        var body = u * u / 27 + v * v / 42; if (body < 1) c = body > 0.62 ? new C(0.62, 0.46, 0.56) : new C(0.36, 0.25, 0.36);
        foreach (var s in new[] { -1, 1 }) { var ear = new V(u - s * 3.2, v - 6.2, 0); if (v > 4.5 && v < 11 - Math.Abs(u - s * 3.6) * 2.4) c = new C(0.62, 0.42, 0.52); if (Math.Pow(u - s * 2.1 - side * 1.0, 2) + Math.Pow(v - 1.8, 2) < 2.3) (c, shines) = (u - s * 2.1 - side * 1.6 is > -0.7 and < 0.7 && v < 2.4 ? new C(0.10, 0.05, 0.10) : new C(1.0, 0.90, 0.50), true); }
        if (Math.Abs(u - side) < 0.6 && v is < -1.6 and > -3.4) (c, shines) = (new C(0.95, 0.92, 0.88), true);     // (a tooth)
        if (c is not { } colour) continue; var q = j * w + i; p.On[q] = true; p.Colour[q] = colour; p.Normal[q] = shines ? new V(0, 0, 1) : near; p.At[q] = new V(3, 3, v / 0.625);
    }
    pieces.Add(p);
}
{
    const int w = 14, h = 22; var p = new Piece("BATSLEEPS", -w / 2, 0, w, h) { Own = true, Flat = true };
    for (var j = 0; j < h; j++) for (var i = 0; i < w; i++) { double u = i + 0.5 - w / 2.0, v = j + 0.5; var r = u * u / 26 + (v - 11) * (v - 11) / 76; var foot = v < 4 && Math.Abs(Math.Abs(u) - 1.6) < 0.8; var ear = v > 17 && v < 22 - Math.Abs(Math.Abs(u) - 2.8) * 2.2; if (r >= 1 && !foot && !ear) continue; var q = j * w + i; p.On[q] = true; var fold = Math.Abs(u) < 0.6 && v < 13; p.Colour[q] = r > 0.7 ? new C(0.62, 0.46, 0.60) : fold ? new C(0.16, 0.10, 0.18) : v > 14 && Math.Abs(Math.Abs(u) - 2) < 1.1 && Math.Abs(v - 16) < 0.6 ? new C(0.10, 0.06, 0.12) : new C(0.36, 0.24, 0.36); p.Normal[q] = near; p.At[q] = new V(2, 2, -v / 0.625); }
    pieces.Add(p);
}

// A window's opening, by how far from its edge// … the attic's boards, with posts, a rail and a brace; and a round window in every other
static double Round(V p) => new V(p.X - 32, 0, p.Z - 88).Length - 13;
static double Boards(V p, int kind)
{
    var board = (int)Math.Floor(p.X / 10.67); var d = Math.Max(Math.Max(p.Y - Hash(board, kind, 1) * 1.0, -10 - p.Y), Math.Max(Math.Max(-p.X, p.X - 64), Math.Max(-p.Z, p.Z - 134 + Hash(board, kind, 2) * 5))) * 0.8;
    if (kind == 7) d = Math.Max(d, -Math.Max(Round(p), -4 - p.Y));
    d = Math.Min(d, Box(p, new V(3.5, 1, 68), new V(3.5, 3.4, 68), 0.8)); d = Math.Min(d, Box(p, new V(32, 1, 128), new V(32, 3, 4), 0.8)); d = Math.Min(d, Box(p, new V(32, 1, 5), new V(32, 2.8, 4), 0.8));
    if (kind == 6) d = Math.Min(d, Math.Max(Capsule(p, new V(4, 0.5, 40), new V(62, 0.5, 124), 3.4), Math.Abs(p.Y - 1) - 3) * 0.8);
    if (kind == 7) { d = Math.Min(d, Math.Max(Math.Abs(Round(p) - 1.6) - 1.8, Math.Abs(p.Y - 0.8) - 2.4) * 0.8); d = Math.Min(d, Math.Max(Math.Min(Math.Max(Math.Abs(p.X - 32) - 1, Math.Abs(p.Y + 1) - 1), Math.Max(Math.Abs(p.Z - 88) - 1, Math.Abs(p.Y + 1) - 1)), Round(p))); }
    return d;
}
// … and a shelf: a jug, a bowl and a jar on it, two pans hanging under it
static double Shelf(V p)
{
    var d = Box(p, new V(32, 7, 88), new V(26, 6.5, 2), 0.6); d = Math.Min(d, Math.Min(Cylinder(p, new V(17, 7, 98), 4.6 - (p.Z - 98) * 0.12, 8, 1.2), Math.Max(Ball(p, new V(33, 7, 97), 6.6), p.Z - 98)));
    d = Math.Min(d, Cylinder(p, new V(48, 7, 96), 4.8, 6, 1)); d = Math.Min(d, Ball(p, new V(48, 7, 103), 2.6));
    foreach (var (x, r) in new[] { (21.0, 8.5), (44.0, 6.8) }) { var c = new V(x, 4.5, 62); var disc = Math.Max(new V(p.X - x, 0, p.Z - 62).Length - r, Math.Abs(p.Y - 4.5) - 2.2); disc = Math.Max(disc, -Math.Max(new V(p.X - x, 0, p.Z - 62).Length - r + 1.6, 4.8 - p.Y)); d = Math.Min(d, Math.Min(disc, Capsule(p, new V(x, 4.5, 62 + r), new V(x, 4.5, 85), 1.2))); }
    return d * 0.9;
}
static double Window(V p) => Math.Min(Math.Max(Math.Abs(p.X - 32) - 14, Math.Max(55 - p.Z, p.Z - 94)), new V(p.X - 32, 0, p.Z - 94).Length - 14);
// The walls: inside faces along y = 0 (seen from the left below) and along x = 0, 144 high; the same, turned
const double wallH = 144;
foreach (var (turn, side) in new[] { (false, "R"), (true, "L") })
{
    V T(V p) => turn ? new V(p.Y, p.X, p.Z) : p;            // (made along x)
    for (var v = 0; v < 8; v++)
    {
        var kind = v;                                       // 0–2 bricks, 3 a window, 4 a banner, 5 a kitchen's shelf, 6–7 the attic's boards
        V lo = T(new V(0, -16, 0)), hi = T(new V(64, kind == 5 ? 14 : 6, wallH));
        Make($"WALL{side}{v}", new V(lo.X, lo.Y, 0), new V(hi.X, hi.Y, wallH), q =>
        {
            var p = T(q); if (kind > 5) return Boards(p, kind);
            var (o, _) = Bricks(p.X, p.Z, kind + (turn ? 5 : 0));
            var top = wallH - 10 - 14 * Noise(p.X * 0.05 + kind * 9, turn ? 3 : 8, 0);         // (its top broken off, uneven)
            var d = Math.Max(Math.Max(p.Y - o, -16 - p.Y), Math.Max(p.Z - (kind == 3 ? wallH - 4 : top + 10), Math.Max(-p.Z, Math.Max(-p.X, p.X - 64)))) * 0.75;
            if (kind == 3)
            {
                var hole = Window(p); d = Math.Max(d, -Math.Max(hole, -5 - p.Y));
                d = Math.Min(d, Math.Max(Math.Max(Math.Abs(hole - 2.6) - 2.6, Math.Abs(p.Y - 0.5) - 2.6), 54 - p.Z) * 0.8);          // dressed stones round it, its bars, its sill
                d = Math.Min(d, Math.Max(Math.Min(Math.Max(Math.Abs(p.X - 32) - 1.2, Math.Abs(p.Y + 2.4) - 1.0), Math.Max(Math.Abs(p.Z - 84) - 1.1, Math.Abs(p.Y + 2.4) - 1.0)), hole));
                d = Math.Min(d, Box(p, new V(32, 2.5, 52), new V(21, 4.5, 2.8), 1));
            }
            if (kind == 4) d = Math.Min(d, Math.Max(Math.Max(Math.Abs(p.X - 32) - 17, Math.Abs(p.Y - 3.4 - Math.Sin(p.X * 0.45) * 1.0) - 0.8), Math.Max(p.Z - 112, 42 + Math.Abs(p.X - 32) * 0.7 - p.Z)) * 0.7);
            if (kind == 4) d = Math.Min(d, Capsule(p, new V(12, 4, 113), new V(52, 4, 113), 1.7));
            if (kind == 5) d = Math.Min(d, Shelf(p));
            return d;
        }, (q, n) =>
        {
            var p = T(q); if (kind > 5) return kind == 7 && Round(p) < 0.4 && p.Y < -2.6 ? new C(0.24, 0.36, 0.66) : p.Y > 1.2 ? Wood(p, p.Z + p.X, p.Y, 0.15) * 0.95 : Wood(p, p.Z, p.X, Hash((int)Math.Floor(p.X / 10.67), kind, 3)) * (Math.Abs(p.X / 10.67 - Math.Round(p.X / 10.67)) < 0.07 ? 0.55 : 1.10);
            var (o, id) = Bricks(p.X, p.Z, kind + (turn ? 5 : 0));
            if (kind == 3 && p.Y < -4.2 && Window(p) < 0.5) return new C(0.30, 0.42, 0.72); if (kind == 3 && Window(p) < -0.6) return new C(0.30, 0.26, 0.26);                                   // the night sky
            if (kind == 4 && p.Y > 1.8 && Math.Abs(p.X - 32) < 17.6 && p.Z < 112.5) { var r = new V(p.X - 32, 0, p.Z - 82).Length; var sign = Math.Abs(r - 9) < 1.8 || Math.Abs(p.X - 32) < 1.4 && p.Z > 66 && p.Z < 100 || Math.Abs(p.X - 32) > 14.4; return (sign ? new C(0.92, 0.74, 0.36) : new C(0.66, 0.16, 0.18)) * (0.8 + Noise(p.X * 0.8, p.Z * 0.8, 2) * 0.3); }
            if (kind == 5 && p.Y > 2.4 && Shelf(p) < 0.7) return p.Z > 90.4 ? p.X < 26 ? new C(0.30, 0.44, 0.58) : p.X < 42 ? new C(0.78, 0.42, 0.26) : new C(0.82, 0.78, 0.66) : p.Z > 85 ? Wood(p, p.X, p.Y, 0.6) : p.Z > 79 ? new C(0.35, 0.33, 0.34) : p.X < 32 ? new C(0.80, 0.46, 0.26) : new C(0.44, 0.44, 0.48);
            if (kind == 4 && p.Y > 2 && Math.Abs(p.Z - 113) < 2.4) return new C(0.5, 0.42, 0.3);
            var c = Stone(p + new V(id * 5, 0, 0), id % 9, Mix(stoneGrey, stoneWarm, Hash(id, 9, 1))) * (0.82 + Hash(id, 5, 2) * 0.3); return o < -2.2 ? c * 0.62 : c;
        }, q => Rough(q) * 0.9);
    }
    // A doorway in the wall, and one that stands by itself at the room's near edges
    foreach (var alone in new[] { false, true })
    {
        double back = alone ? -12 : -16, front = alone ? 12 : 4; var x0 = alone ? -12.0 : 0; var x1 = alone ? 76.0 : 64; var h = alone ? 116.0 : wallH;
        V lo = T(new V(x0, back, 0)), hi = T(new V(x1, front, h));
        Make((alone ? "ARCH" : "DOOR") + side, new V(lo.X, lo.Y, alone ? 0 : -3), new V(hi.X, hi.Y, h), q =>
        {
            var p = T(q); var (o, _) = Bricks(p.X, p.Z, 40);
            var body = alone ? Math.Max(Math.Max(Math.Abs(p.Y) - 9 - o * 0.3, Math.Max(-9 - p.X, p.X - 73)), Math.Max(-p.Z, new V(Math.Max(0, Math.Abs(p.X - 32)) * 0.9, 0, Math.Max(p.Z - 66, 0)).Length - 42))
                : Math.Max(Math.Max(p.Y - o, back - p.Y), Math.Max(p.Z - (wallH - 12 - 10 * Noise(p.X * 0.06, turn ? 4 : 9, 0)), Math.Max(-p.Z, Math.Max(-p.X, p.X - 64))));
            var hole = Math.Min(Math.Max(Math.Abs(p.X - 32) - 22, p.Z - 66), new V(p.X - 32, 0, p.Z - 66).Length - 22);
            var d = Math.Max(body, -hole) * 0.8;
            var ring = Math.Max(Math.Abs(hole - 4) - 4, Math.Abs(p.Y - (alone ? 0 : 1)) - (alone ? 11 : 3)); ring = Math.Max(ring, -p.Z);   // dressed stones round it
            var angle = p.Z > 66 ? Math.Atan2(p.Z - 66, p.X - 32) * 26 : p.Z; ring = Math.Max(ring, 0.9 - Math.Abs(angle / 11 - Math.Round(angle / 11)) * 11);
            d = Math.Min(d, ring * 0.8); return alone ? d : Math.Min(d, Box(p, new V(32, -8, -1.3), new V(24, 9, 1.3), 0.8));       // (and its threshold)
        }, (q, n) => { var p = T(q); if (!alone && n.Z > 0.7 && p.Z < 1) return Stone(p, 3, stoneBlue); var hole = Math.Min(Math.Max(Math.Abs(p.X - 32) - 22, p.Z - 66), new V(p.X - 32, 0, p.Z - 66).Length - 22); var (o, id) = Bricks(p.X, p.Z, 40); return Stone(p, id % 7, hole < 8.4 ? stoneWarm * 1.05 : stoneGrey) * (!alone && p.Y < -5 && hole < 1 ? 0.45 : 1); }, Rough);
    }
}

// ── The way up ── (in a doorway: a slab of stone with the flame's sign cut into it, which sinks; the sign itself, that
// shines when the keep is awake; and the first of the stairs behind)
static double Opening(V p) => Math.Min(Math.Max(Math.Abs(p.X - 32) - 21.4, p.Z - 66), new V(p.X - 32, 0, p.Z - 66).Length - 21.4);
static double Sign(V p) => Math.Min(Math.Abs(new V(p.X - 32, 0, p.Z - 48).Length - 11) - 1.7, Math.Max(Math.Abs(p.X - 32) - 1.7, Math.Abs(p.Z - 48) - 21));
foreach (var (turn, side) in new[] { (false, "R"), (true, "L") })
{
    V T(V p) => turn ? new V(p.Y, p.X, p.Z) : p;
    Make($"GATE{side}", T(new V(8, -13, 0)), T(new V(56, -3, 90)), q => { var p = T(q); var d = Math.Max(Math.Max(Opening(p), Math.Abs(p.Y + 8) - 4), -p.Z); d = Math.Max(d, -Math.Max(Sign(p), -6 - p.Y)); return Math.Max(d, -Math.Max(Math.Abs(Opening(p) + 5) - 0.9, -5.4 - p.Y)) * 0.8; },
        (q, n) => { var p = T(q); return Stone(p + new V(60, 9, 0), 4, stoneBlue * 1.05) * (Sign(p) < 0.6 ? 0.42 : 1); }, Rough);
    var sign = Make($"SIGN{side}", T(new V(8, -7, 24)), T(new V(56, -2, 72)), q => { var p = T(q); return Math.Max(Sign(p), Math.Abs(p.Y + 4.4) - 0.6); }, (q, n) => Mix(new C(1.0, 0.70, 0.24), new C(1.0, 0.94, 0.66), Math.Clamp(-Sign(T(q)) / 1.4, 0, 1)));
    sign.Flat = true; for (var i = 0; i < sign.Normal.Length; i++) sign.Normal[i] = new V(0, 0, 1);
    Make($"STAIR{side}", T(new V(8, -64, 0)), T(new V(56, -14, 60)), q => { var p = T(q); var d = 1e9; for (var i = 0; i < 4; i++) d = Math.Min(d, Box(p, new V(32, -39 - i * 6, 7 + i * 7), new V(24, 25 - i * 6, 7 + i * 7), 1.4)); return d; }, (q, n) => Stone(T(q), 2, stoneWarm), Rough);
}

// ── The title's letters ── (great stones: strokes along x and up, 128 apart, 24 deep)
var letters = new (string Name, double[][] Strokes)[]
{
    ("W", [[14, 118, 34, 14], [34, 14, 57, 78], [57, 78, 80, 14], [80, 14, 100, 118]]),
    ("I", [[57, 14, 57, 118], [38, 14, 76, 14], [38, 118, 76, 118]]),
    ("C", Enumerable.Range(0, 12).Select(k => { double a = 0.72 + k * (Math.PI * 2 - 1.44) / 12, b = 0.72 + (k + 1) * (Math.PI * 2 - 1.44) / 12; return new[] { 60 + Math.Cos(a) * 42, 66 + Math.Sin(a) * 52, 60 + Math.Cos(b) * 42, 66 + Math.Sin(b) * 52 }; }).ToArray()),
    ("K", [[24, 14, 24, 118], [30, 60, 94, 118], [46, 74, 96, 14]]),
};
var letterCubes = new StringBuilder();
foreach (var (name, strokes) in letters)
{
    double Far(double u, double v) => strokes.Min(k => { double bx = k[2] - k[0], by = k[3] - k[1], h = Math.Clamp(((u - k[0]) * bx + (v - k[1]) * by) / (bx * bx + by * by), 0, 1); return Math.Sqrt((u - k[0] - bx * h) * (u - k[0] - bx * h) + (v - k[1] - by * h) * (v - k[1] - by * h)); }) - 11.5;
    Make($"BIG_{name}", new V(0, 0, 0), new V(116, 24, 132), p =>
    {
        double flat = Far(p.X, p.Z), deep = Math.Abs(p.Y - 12) - 11; var q = new V(Math.Max(flat + 3, 0), Math.Max(deep + 3, 0), 0);      // (its edges cut)
        return (q.Length + Math.Min(Math.Max(flat + 3, deep + 3), 0) - 3) * 0.8;
    }, (p, n) => Stone(p + new V(33, 7, 0), 3, stoneWarm * 1.06) * (Math.Abs(Far(p.X, p.Z) + 5.5) < 0.9 && n.Y > 0.6 ? 0.55 : 1), Rough);
    letterCubes.Append($"cubes_{name}:    dc.b    ").Append(string.Join(",", Enumerable.Range(0, 8).Select(z => "$" + Enumerable.Range(0, 8).Aggregate(0, (b, x) => Far(x * 16 + 8, z * 16 + 8) < 1.5 ? b | 128 >> x : b).ToString("X2")))).Append('\n');
}

// ── Wick ── (his feet at 0, 0, 0; he looks along x when turned 0; 8 ways, and a pose for each: standing, 8 of walking, up, down)
const int Poses = 11; const double Big = 1.17;
for (var dir = 0; dir < 8; dir++)
    for (var pose = 0; pose < Poses; pose++)
    {
        double a = dir * Math.PI / 4, ca = Math.Cos(a), sa = Math.Sin(a); var walking = pose is >= 1 and <= 8; var phase = (pose - 1) * Math.PI / 4;
        double swing = walking ? Math.Sin(phase) : 0, lift = walking ? Math.Abs(Math.Cos(phase)) * 1.8 : 0, up = pose == 9 ? 1 : 0, dn = pose == 10 ? 1 : 0;
        var lean = walking ? 0.06 : 0; var body = 11.0 + lift + up * 1.5;
        V T(V p) => new((p.X * ca + p.Y * sa) / Big, (-p.X * sa + p.Y * ca) / Big, p.Z / Big);
        V Foot(int s) { var f = swing * s; return new V(f * 7.5 + up * (s > 0 ? 4 : -5), s * 5.2, 2.6 + Math.Max(0, walking ? Math.Cos(phase) * s : 0) * 4 + up * (s > 0 ? 6 : 2)); }
        V Hand(int s) => new(-swing * s * 8 + 2 + up * 3, s * (15 + dn * 5 + up * 3), body + 13 - Math.Abs(swing) * 1.5 + up * 14 + dn * 9);
        double Solid(V q)
        {
            var p = T(q); p = new V(p.X - (p.Z - 10) * lean, p.Y, p.Z);
            var wax = Cylinder(p, new V(0, 0, body + 14), 10.6 + Math.Max(0, 6 - (p.Z - body)) * 0.12, 14, 3.5);
            var angle = Math.Atan2(p.Y, p.X); var drip = 0.0; for (var k = 0; k < 6; k++) { var da = Math.Abs(Math.IEEERemainder(angle - k * 1.05 - 0.4, Math.PI * 2)); var len = 6 + Hash(k, 4, 4) * 13; if (p.Z > body + 28 - len) drip = Math.Max(drip, 1.9 * Math.Max(0, 1 - da * 3.6)); }
            wax -= drip; wax = Math.Max(wax, -Ball(p, new V(0, 0, body + 33), 8.2));                                   // the pool of wax at the top
            var d = wax; d = Math.Min(d, Capsule(p, new V(0, 0, body + 25), new V(0.6, 0, body + 32), 1.15));          // the wick
            for (var s = -1; s <= 1; s += 2)
            {
                var foot = Foot(s); d = Math.Min(d, Capsule(p, new V(0, s * 5, body + 2), foot + new V(-1, 0, 2), 2.3));
                d = Math.Min(d, Box(p, foot + new V(1.6, 0, 0.4), new V(5.2, 3.2, 3), 2.2));                            // his boots
                d = Smooth(d, Capsule(p, new V(0, s * 9.5, body + 17), Hand(s), 2.0), 1.2); d = Math.Min(d, Ball(p, Hand(s), 3.0));
            }
            var scarf = new V(Math.Sqrt(p.X * p.X + p.Y * p.Y) - 11.2, p.Z - body - 14.5 + p.X * 0.08, 0).Length - 2.7; d = Math.Min(d, scarf);
            d = Math.Min(d, Capsule(p, new V(-10, 5, body + 14), new V(-17 - Math.Abs(swing) * 4 - up * 2, 8 + swing * 3, body + 8 + up * 9 + Math.Abs(swing) * 3), 2.3));   // its end behind him
            foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Ball(p, new V(9.9, s * 4.1, body + 21.5), 1.9));
            return d * 0.85 * Big;
        }
        C Colour(V q, V n)
        {
            var p = T(q); p = new V(p.X - (p.Z - 10) * lean, p.Y, p.Z);
            foreach (var s in new[] { -1, 1 }) if (Ball(p, new V(9.9, s * 4.1, body + 21.5), 1.9) < 0.6) return p.Z > body + 22.3 && p.Y > s * 4.1 ? new C(1, 1, 1) : new C(0.10, 0.07, 0.10);
            if (Math.Abs(p.Y) < 2.7 && p.X > 7 && Math.Abs(p.Z - body - 17.9 - p.Y * p.Y * 0.16) < 0.55) return new C(0.35, 0.12, 0.10);
            if (Capsule(p, new V(0, 0, body + 25), new V(0.6, 0, body + 32), 1.15) < 0.4) return new C(0.16, 0.12, 0.12);
            var r = Math.Sqrt(p.X * p.X + p.Y * p.Y); var ring = new V(r - 11.2, p.Z - body - 14.5 + p.X * 0.08, 0).Length - 2.7;
            if (ring < 0.5 || p.X < -10.6 && p.Z > body + 2) return new C(0.86, 0.20, 0.17) * (0.8 + 0.25 * Math.Sin(p.Z * 2.4 + r));
            if (p.Z < 9.2 && r > 0 && p.Z < body - 1) { foreach (var s in new[] { -1, 1 }) if (Box(p, Foot(s) + new V(1.6, 0, 0.4), new V(5.2, 3.2, 3), 2.2) < 0.7) return new C(0.52, 0.32, 0.18); }
            foreach (var s in new[] { -1, 1 }) if (Ball(p, Hand(s), 3.0) < 0.5) return new C(0.97, 0.80, 0.55);
            var glow = Math.Clamp((p.Z - body - 12) / 18, 0, 1); return Mix(new C(0.93, 0.84, 0.66), new C(1.0, 0.86, 0.56), glow) * (0.95 + Noise(p.X, p.Y, p.Z * 0.5) * 0.08);
        }
        Make($"WICK{dir}_{pose}", new V(-30, -30, 0), new V(30, 30, 68), Solid, Colour, own: true);
    }

// ── What threatens a flame ──
// Water: the pool under a drip, a drop, and the rings it makes
double Pool(V p) => new V(p.X, p.Y, 0).Length - 21 - 3.2 * Math.Sin(Math.Atan2(p.Y, p.X) * 3 + 1) - 1.8 * Math.Sin(Math.Atan2(p.Y, p.X) * 5);
Make("POOL", new V(-28, -28, 0), new V(28, 28, 2), p => Math.Max(Pool(p), Math.Abs(p.Z) - 1.2) * 0.8, (p, n) => Mix(new C(0.30, 0.42, 0.62), new C(0.16, 0.22, 0.34), Math.Clamp(-Pool(p) / 7, 0, 1)) * (0.9 + 0.25 * Noise(p.X * 0.12, p.Y * 0.3, 4)));
Make("DROP", new V(-5, -5, 0), new V(5, 5, 14), p => Math.Max(Smooth(Ball(p, new V(0, 0, 4.2), 3.6), Capsule(p, new V(0, 0, 5), new V(0, 0, 12), 0.7), 3), -p.Z), (p, n) => new C(0.74, 0.90, 1.0), own: true);
for (var k = 0; k < 6; k++) { double r = 5 + k * 3.4, thick = 1.9 - k * 0.2; Make($"RING{k}", new V(-26, -26, 0), new V(26, 26, 4), p => new V(Math.Sqrt(p.X * p.X + p.Y * p.Y) - r, p.Z - 1, 0).Length - thick, (p, n) => new C(0.62, 0.78, 0.98), own: true); }
// The window a draught comes in through: its panes, with the night behind them
foreach (var (turn, side) in new[] { (false, "R"), (true, "L") })
{
    V T(V p) => turn ? new V(p.Y, p.X, p.Z) : p; V lo = T(new V(10, -5, 50)), hi = T(new V(54, 7, 110));
    double Snow(V p) => Smooth(Ball(p, new V(23, 3, 53), 5), Smooth(Ball(p, new V(37, 2, 51), 7), Ball(p, new V(45, 3, 53), 3.4), 3), 4);
    var pane = Make($"PANE{side}", lo, hi, q => { var p = T(q); return Math.Min(Math.Max(Math.Abs(p.Y + 4) - 0.6, Window(p) - 0.4), Math.Max(Snow(p), 54 - p.Z)); },
        (q, n) => { var p = T(q); return p.Y > -3 ? new C(0.62, 0.74, 0.96) * (0.72 + 0.28 * n.Z) : new V(p.X - 38, 0, p.Z - 92).Length < 4.6 ? new C(1, 1, 0.92) : Hash((int)(p.X / 2), (int)(p.Z / 2), 7) > 0.95 ? new C(0.9, 0.95, 1) : Mix(new C(0.30, 0.50, 0.95), new C(0.12, 0.20, 0.58), (p.Z - 56) / 50); }, own: true);
    for (var i = 0; i < pane.Normal.Length; i++) pane.Normal[i] = new V(0, 0, 1);       // (as they are)
    pane.Flat = true;
}
// A shade: a small piece of the dark, with eyes (left, right, shut, wide open), and four pictures of its hem
for (var k = 0; k < 4; k++) for (var eyes = 0; eyes < 4; eyes++)
{
    const int w = 30, h = 34; var p = new Piece($"SHADE{k}_{eyes}", -w / 2, -h, w, h) { Own = true, Flat = true }; var look = eyes == 0 ? -1 : eyes == 1 ? 1 : 0;
    for (var j = 0; j < h; j++) for (var i = 0; i < w; i++)
    {
        double u = i + 0.5 - w / 2.0, v = h - j - 0.5, hem = 4 + 2.2 * Math.Sin(u * 0.75 + k * Math.PI / 2) + 1.0 * Math.Sin(u * 1.7 - k * Math.PI / 2), sway = Math.Sin(k * Math.PI / 2 + v * 0.16) * 0.9;
        var side = v > 20 ? 11.5 - Math.Sqrt(Math.Pow((u - sway), 2) + (v - 20) * (v - 20)) : Math.Min(11.5 + (20 - v) * 0.10 - Math.Abs(u - sway), v - hem); if (side < 0) continue;
        if (side < 1.4 && ((i + j) & 1) == 0) continue;                                 // (soft at its edge)
        var c = Mix(new C(0.44, 0.36, 0.80), new C(0.06, 0.04, 0.12), Math.Clamp(side / 4, 0, 1)); var shines = false;
        foreach (var s in new[] { -1, 1 })
        {
            double eu = u - s * 4.4 - look * 2.0 - sway, ev = v - 21, tall = eyes == 3 ? 4.6 : 3.7, broad = eyes == 3 ? 3.4 : 2.7;
            if (eyes == 2) { if (Math.Abs(eu) < 2.8 && Math.Abs(ev + 0.5) < 0.7) (c, shines) = (new C(0.38, 0.40, 0.62), true); continue; }
            if (eu * eu / (broad * broad) + ev * ev / (tall * tall) < 1) (c, shines) = (Math.Pow(eu - look * 1.1, 2) + Math.Pow(ev, 2) < (eyes == 3 ? 1.2 : 2.4) ? new C(0.05, 0.03, 0.12) : new C(0.78, 0.92, 1.0), true);
        }
        var q = j * w + i; p.On[q] = true; p.Colour[q] = c; p.Normal[q] = shines ? new V(0, 0, 1) : near; p.At[q] = new V(5, 5, v / 0.625);
    }
    pieces.Add(p);
}

// ── The flames ── (they shine by themselves: flat, towards you; Wick's and a brazier's, eight pictures of each. Wick's in
// three sizes, and blown by a draught to the left on the screen, not at all, and to the right)
void Flame(string name, int wick, int h, double wide, double z, int k, int lean = 0, int moments = 8)
{
    var w = lean == 0 ? wick : wick + h / 2 * 2; var p = new Piece(name, -w / 2, (int)Math.Round(-z * 0.625) - h, w, h) { Own = true, Flat = true };
    for (var j = 0; j < h; j++) for (var i = 0; i < w; i++)
    {
        double v = 1 - (j + 0.5) / h, t = k / (double)moments * Math.PI * 2, bend = (Math.Sin(t + v * 4.2) * 0.12 + Math.Sin(2 * t - v * 7) * 0.05) * v, u = (i + 0.5 - w / 2.0 - lean * Math.Pow(v, 1.3) * h * 0.62) * 2 / wick / wide - bend * 2;
        var tall = (lean == 0 ? 0.86 : 0.70) + 0.10 * Math.Sin(t) + 0.04 * Math.Sin(3 * t); var y = v / tall; if (y >= 1) continue;
        var edge = Math.Pow(Math.Sin(Math.PI * Math.Pow(y, 0.62)), 0.8) * (1 - y * 0.45); var hot = 1 - Math.Abs(u) / Math.Max(edge, 0.02); if (hot < 0.02) continue;
        var bayer4 = new[] { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }[(j & 3) * 4 + (i & 3)] / 16.0; if (hot < 0.30 && hot / 0.30 < bayer4 * 0.9) continue;
        var heat = Math.Clamp(hot * 1.5 - y * 0.35 + 0.15, 0, 1); var c = heat > 0.72 ? Mix(new C(1, 0.86, 0.35), new C(1, 0.99, 0.86), (heat - 0.72) / 0.28) : heat > 0.35 ? Mix(new C(1, 0.52, 0.10), new C(1, 0.86, 0.35), (heat - 0.35) / 0.37) : Mix(new C(0.80, 0.20, 0.04), new C(1, 0.52, 0.10), heat / 0.35);
        if (y < 0.14 && hot > 0.2) c = Mix(new C(0.35, 0.45, 1.0), c, y / 0.14);
        var q = j * w + i; p.On[q] = true; p.Colour[q] = c; p.Normal[q] = near; p.At[q] = new V(3, 3, z);
    }
    pieces.Add(p);
}
foreach (var (w, h) in new[] { (14, 24), (11, 17), (8, 11) }) for (var lean = -1; lean < 2; lean++) for (var k = 0; k < 8; k++) Flame($"FLAME{h}_{lean}_{k}", w, h, 0.92, 47, k, lean);
for (var k = 0; k < 8; k++) Flame($"FIRE{k}", 34, 40, 0.95, 44, k);
for (var k = 0; k < 6; k++) Flame($"BLAZE{k}", 54, 84, 0.96, 40, k, 0, 6);         // (the beacon's)

// ── The directions: the most needed ones ──
var all = new List<V>(); var rnd = new Random(68); foreach (var p in pieces.Where(p => !p.Flat && !p.Name.StartsWith("ICE"))) for (var i = 0; i < p.On.Length; i++) if (p.On[i] && rnd.Next(p.Own ? 12 : 3) == 0) all.Add(new V(p.Normal[i].Dot(right), p.Normal[i].Dot(down), p.Normal[i].Dot(near)));
var dirs = new V[Normals]; dirs[0] = new V(new V(0, 0, 1).Dot(right), new V(0, 0, 1).Dot(down), new V(0, 0, 1).Dot(near)); dirs[1] = new V(new V(1, 0, 0).Dot(right), new V(1, 0, 0).Dot(down), new V(1, 0, 0).Dot(near)); dirs[2] = new V(new V(0, 1, 0).Dot(right), new V(0, 1, 0).Dot(down), new V(0, 1, 0).Dot(near));
for (var i = 3; i < Normals; i++) { double z = 1 - (i - 2.5) / (Normals - 3) * 0.98, r = Math.Sqrt(1 - z * z), a = i * 2.39996; dirs[i] = new V(r * Math.Cos(a), r * Math.Sin(a), z); }
int Nearest(V n) { var b = 0; var m = -9.0; for (var i = 0; i < Normals; i++) if (dirs[i].Dot(n) is var d && d > m) (m, b) = (d, i); return b; }
for (var round = 0; round < 12; round++) { var sum = new V[Normals]; foreach (var n in all) sum[Nearest(n)] += n; for (var i = 3; i < Normals; i++) if (sum[i].Length > 0.1) dirs[i] = (dirs[i] * 0.2 + sum[i].Unit()).Unit(); }

// ── Written ──
int[] bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
var data = new MemoryStream(); var table = new StringBuilder(); var inc = new StringBuilder("; Made by make_graphics.cs\n");
void W16(Stream s, int v) { s.WriteByte((byte)(v >> 8)); s.WriteByte((byte)v); }
void W32(Stream s, int v) { W16(s, v >> 16); W16(s, v); }
foreach (var p in pieces)
{
    p.Offset = (int)data.Position; W16(data, p.X); W16(data, p.Y); W16(data, p.W); W16(data, p.H);
    var rows = new List<(int From, int To)>(); for (var j = 0; j < p.H; j++) { int f = 0, t = p.W; while (f < t && !p.On[j * p.W + f]) f++; while (t > f && !p.On[j * p.W + t - 1]) t--; rows.Add((f, t)); }
    var at = 8 + p.H * 8; foreach (var (f, t) in rows) { W16(data, f); W16(data, t - f); W32(data, at); at += (t - f) * 8; }
    for (var j = 0; j < p.H; j++) for (var i = rows[j].From; i < rows[j].To; i++)
    {
        var q = j * p.W + i; if (!p.On[q]) { W16(data, 0); W16(data, -30000); W16(data, 0); W16(data, 0); continue; }
        var c = p.Colour[q]; var dither = (bayer[(j & 3) * 4 + (i & 3)] + 0.5) / 16 - 0.5; int Q(double v, int m) => Math.Clamp((int)Math.Round(v * m + dither * 0.8), 0, m);
        W16(data, Q(c.R, 31) << 11 | Q(c.G, 63) << 5 | Q(c.B, 31)); W16(data, (int)Math.Round(Depth(p.At[q]) * 4));
        // the cube of 16 units it is in: a little out from the surface, and up to half a cube to a side at random, so that the light's edges are soft
        var n = p.Normal[q]; var h = p.At[q] + n * 9; var side = new V(Hash(i, j, 1) - 0.5, Hash(i, j, 2) - 0.5, Hash(i, j, 3) - 0.5) * 15; side -= n * side.Dot(n); h += side;
        int vx = (int)Math.Floor(h.X / 16), vy = (int)Math.Floor(h.Y / 16), vz = Math.Max(0, (int)Math.Floor(h.Z / 16)); W16(data, vz * 1600 + vy * 40 + vx);
        var near1 = new V(n.Dot(right), n.Dot(down), n.Dot(near)); var jog = new V(Hash(i, j, 4) - 0.5, Hash(i, j, 5) - 0.5, Hash(i, j, 6) - 0.5) * 0.16; p.Index[q] = p.Flat ? n.Z > 0.9 ? 0 : 1 : Nearest((near1 + jog).Unit()); W16(data, p.Index[q]);
    }
}
Directory.CreateDirectory(output); File.WriteAllBytes(Path.Combine(output, "pieces.bin"), data.ToArray());
var soft = new byte[64 * 64]; for (var j = 0; j < 64; j++) for (var i = 0; i < 64; i++) { var r = Math.Sqrt((i - 31.5) * (i - 31.5) + (j - 31.5) * (j - 31.5)) / 32; var g = Math.Pow(Math.Max(0, 1 - r), 1.8) * 15; var k = (int)(g + (bayer[(j & 3) * 4 + (i & 3)] + 0.5) / 16); soft[j * 64 + i] = (byte)(k <= 0 ? 255 : 192 + Math.Min(15, k)); }
File.WriteAllBytes(Path.Combine(output, "glow.bin"), soft);
using (var f = File.Create(Path.Combine(output, "normals.bin"))) foreach (var n in dirs) { W16(f, (int)Math.Round(n.X * 16384)); W16(f, (int)Math.Round(n.Y * 16384)); W16(f, (int)Math.Round(n.Z * 16384)); W16(f, (int)Math.Round((n.X * right.Z + n.Y * down.Z + n.Z * near.Z) * 16384)); }
inc.Append($"NORMALS         equ     {Normals}\nWICK_POSES      equ     {Poses}\n"); foreach (var p in pieces.Where(p => !p.Own)) inc.Append($"P_{p.Name,-14}equ     {p.Offset}\n");
// The waves on the water, 128 × 128 for a room: which of the 12 moments of a crest each place is at
var waves = new byte[128 * 128]; for (var j = 0; j < 128; j++) for (var i = 0; i < 128; i++) { double x = i * 4, y = j * 4, bend = Noise(x * 0.021, y * 0.021, 2) * 2.6 + Noise(x * 0.05 + 7, y * 0.05, 5) * 0.9, f = bend + (x * 0.6 + y) * 0.0042; waves[j * 128 + i] = (byte)((int)((f - Math.Floor(f)) * 12 + (bayer[(j & 3) * 4 + (i & 3)] + 0.5) / 16 - 0.5 + 12) % 12); }
File.WriteAllBytes(Path.Combine(output, "waves.bin"), waves);
inc.Append("; Which cubes a letter fills: a byte a layer, along x from the highest bit\n").Append(letterCubes);
foreach (var (label, start) in new[] { ("wick_poses", "WICK"), ("flames", "FLAME"), ("fires_pieces", "FIRE"), ("drop", "DROP"), ("rings", "RING"), ("panes", "PANE"), ("shades", "SHADE"), ("bells", "BELL"), ("bats", "BAT"), ("blazes", "BLAZE") }) { inc.Append($"{label}:\n"); foreach (var p in pieces.Where(p => p.Own && p.Name.StartsWith(start))) inc.Append($"        dc.l    {p.Offset}\n"); }
Console.WriteLine($"{pieces.Count} pieces, {data.Length / 1e6:0.00} MB");
Landscape.Paint(output, inc, args.Length > 0 ? Path.ChangeExtension(args[0], ".far.png") : null); File.WriteAllText(Path.Combine(output, "assets.i"), inc.ToString());
if (args.Length > 0) Preview.Draw(args[0], pieces, dirs);

readonly record struct V(double X, double Y, double Z)
{
    public static V operator +(V a, V b) => new(a.X + b.X, a.Y + b.Y, a.Z + b.Z); public static V operator -(V a, V b) => new(a.X - b.X, a.Y - b.Y, a.Z - b.Z); public static V operator *(V a, double s) => new(a.X * s, a.Y * s, a.Z * s);
    public double Dot(V b) => X * b.X + Y * b.Y + Z * b.Z; public double Length => Math.Sqrt(X * X + Y * Y + Z * Z); public V Unit() { var l = Length; return l < 1e-9 ? new V(0, 0, 1) : this * (1 / l); }
}
readonly record struct C(double R, double G, double B) { public static C operator *(C a, double s) => new(a.R * s, a.G * s, a.B * s); }
sealed class Piece(string name, int x, int y, int w, int h) { public string Name = name; public int X = x, Y = y, W = w, H = h, Offset; public C[] Colour = new C[w * h]; public V[] Normal = new V[w * h], At = new V[w * h]; public bool[] On = new bool[w * h]; public int[] Index = new int[w * h]; public bool Own, Flat; }

// What lies round the tower: the hills before sunrise, with other towers on them, and the tower's own sides going down.
// A byte a pixel and its 256 colours (far.bin); the game lays the night over it
static class Landscape
{
    const int W = 640, H = 360;
    static double Hash(int x, int y) { unchecked { var h = (uint)(x * 374761393 + y * 668265263 + 1274126177); h = (h ^ h >> 13) * 1274126177; return ((h ^ h >> 16) & 0xFFFFFF) / 16777216.0; } }
    static double Noise(double x, double y) { int ix = (int)Math.Floor(x), iy = (int)Math.Floor(y); double fx = x - ix, fy = y - iy; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); double a = Hash(ix, iy), b = Hash(ix + 1, iy), c = Hash(ix, iy + 1), d = Hash(ix + 1, iy + 1); return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy; }
    static double Fbm(double x, double y) => Noise(x, y) * 0.5 + Noise(x * 2.1 + 9, y * 2.1) * 0.27 + Noise(x * 4.3, y * 4.3 + 5) * 0.15 + Noise(x * 8.7 + 3, y * 8.7) * 0.08;
    static C Mix(C a, C b, double t) { t = Math.Clamp(t, 0, 1); return new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t); }
    static double Step(double a, double b, double x) { var t = Math.Clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
    static readonly double[] Base = [128, 142, 160, 186, 218, 262, 318], High = [44, 46, 44, 40, 38, 40, 34], Often = [0.0125, 0.0105, 0.0088, 0.0075, 0.0064, 0.0055, 0.0050];
    static double Ridge(int i, double x)
    {
        var n = 0.0; double f = Often[i], a = 0.62; for (var o = 0; o < 5; o++) { var v = Noise(x * f + i * 37.7 + o * 11, i * 5.3); n += a * (i < 3 ? 1 - Math.Abs(v * 2 - 1) * (o == 0 ? 0.9 : 1) : v); f *= 2.05; a *= 0.45; }
        var y = Base[i] - High[i] * (n - 0.35); if (i >= 3) { var tree = 2.4 + i * 0.75; var u = x / tree; var k = (int)Math.Floor(u); y -= (1 - Math.Abs(u - k - 0.5) * 2) * tree * (0.7 + Hash(k, i) * 1.3) * Step(0.30, 0.55, Noise(x * 0.03, i * 9)); } return y;
    }
    // the towers that answer, near to far: where, on which ridge, how high
    static readonly (int X, int Ridge, int High)[] Towers = [(566, 4, 21), (82, 4, 20), (616, 3, 15), (150, 3, 14), (34, 2, 11), (504, 2, 11), (212, 1, 8), (438, 1, 8), (590, 0, 6), (112, 0, 6), (348, 0, 5)];
    public static void Paint(string output, StringBuilder inc, string? preview)
    {
        var picture = new C[W * H]; var sun = 404.0;
        C[] far = [new(0.70, 0.56, 0.68), new(0.58, 0.48, 0.63), new(0.45, 0.41, 0.57), new(0.31, 0.33, 0.47), new(0.20, 0.25, 0.36), new(0.125, 0.18, 0.26), new(0.075, 0.115, 0.17)];
        C mist = new(0.93, 0.72, 0.66);
        for (var x = 0; x < W; x++)
        {
            var ridge = Enumerable.Range(0, 7).Select(i => Ridge(i, x + 0.5)).ToArray();
            for (var y = 0; y < H; y++)
            {
                double near = Math.Exp(-Math.Pow((x - sun) / 210.0, 2)), v = y / 130.0; var c = v < 0.45 ? Mix(new C(0.17, 0.23, 0.47), new C(0.38, 0.38, 0.64), v / 0.45) : Mix(new C(0.38, 0.38, 0.64), Mix(new C(0.86, 0.60, 0.62), new C(1.0, 0.78, 0.50), near), (v - 0.45) / 0.55);
                var cloud = Step(0.50, 0.68, Fbm(x * 0.0075 + 3, y * 0.045)) * Step(6, 40, y) * (1 - Step(104, 128, y)); c = Mix(c, Mix(new C(0.62, 0.48, 0.66), new C(1.0, 0.72, 0.60), near * 0.9 + v * 0.3), cloud * 0.62);
                for (var i = 0; i < 7; i++)
                {
                    var d = y + 0.5 - ridge[i]; if (d < 0) continue; var slope = (Ridge(i, x + 3) - Ridge(i, x - 3)) / 6 * (x < sun ? -1 : 1); c = far[i]; var rough = Fbm(x * 0.05 + i * 9, y * 0.09 + i);
                    if (i < 3) { var snow = Step(0.36, 0.62, rough + 0.34 - d / (26.0 - i * 5)); c = Mix(c * (0.90 + rough * 0.2), Mix(new C(0.94, 0.82, 0.88), new C(1.0, 0.86, 0.74), near), snow * (0.75 - i * 0.12)); }
                    else c = c * (0.72 + rough * 0.55);
                    c = Mix(c, Mix(mist, new C(1.0, 0.80, 0.58), near), (i < 3 ? 0.16 : 0.10) * Math.Clamp(slope * 1.4 + 0.35, 0, 1) * Math.Exp(-d / 5));                                          // the light along its edge
                    c = Mix(c, Mix(mist, far[i], 0.35 + i * 0.05), Step(8 + i * 2, 62 + i * 6, d) * (0.62 - i * 0.075));                                                                          // mist in the valley
                }
                // a river, in the valley between the last hills
                if (y > ridge[5] - 34 && y < ridge[5] && y > ridge[4] + 12) { var at = 468 + 46 * Math.Sin(y * 0.085) + (y - 220) * 0.9; var broad = 1.5 + (y - 216) * 0.10; if (Math.Abs(x - at) < broad) c = Mix(new C(0.93, 0.74, 0.68), c, Math.Abs(x - at) / broad * 0.4); }
                picture[y * W + x] = c;
            }
        }
        var lights = new StringBuilder("; The towers far away that answer, near to far: where their fires are, how large (sixteenths)\nfar_fires:\n");
        foreach (var (tx, i, high) in Towers)
        {
            var foot = (int)Math.Round(Ridge(i, tx) + 2 + i * 0.5); var half = Math.Max(1, high / 6); for (var y = foot - high; y < foot; y++) for (var x = tx - half; x <= tx + half; x++)
            {
                if (y < foot - high + Math.Max(1, high / 8) && ((x - tx + half) & (high > 12 ? 2 : 1)) != 0) continue; if (y > Ridge(i, x) + 3 && i < 6 && y > Ridge(i + 1, x)) continue; picture[y * W + x] = Mix(far[i] * 0.62, far[i], x > tx == tx < sun ? 0.55 : 0.1); if (high > 10 && x == tx && y == foot - high * 2 / 3) picture[y * W + x] = far[i] * 0.35;
            }
            lights.Append($"            dc.w    {tx},{foot - high - 1},{Math.Max(4, high)}\n");
        }
        lights.Append("            dc.w    -1\n"); inc.Append(lights);
        // the tower's own two sides, down out of the picture
        for (var y = 200; y < H; y++) for (var x = 184; x < 456; x++)
        {
            bool left = x < 320; double top = left ? 224 + (x - 184) * 0.5 : 224 + (456 - x) * 0.5, d = y + 0.5 - top; if (d < 0) continue; double u = left ? x : 640 - x, course = d / 13.5; var row = (int)Math.Floor(course); double brick = (u + (row & 1) * 9) / 18; var id = (int)Math.Floor(brick); double fu = brick - id, fv = course - row;
            var c = (left ? new C(0.34, 0.33, 0.44) : new C(0.52, 0.43, 0.46)) * (0.80 + Hash(id * 7 + (left ? 0 : 50), row) * 0.30 + Noise(x * 0.3, y * 0.3) * 0.12); if (fu < 0.07 || fv < 0.10) c *= 0.66; if (row == 1 || d < 5) c *= d < 5 ? 1.18 : 0.80;
            var edge = Math.Min(x - 184, 456 - x); if (edge < 6) c *= 0.78 + edge * 0.035; if (Math.Abs(x - 320) < 1.2) c *= 1.2;
            var slit = Math.Abs(u - 262) < 2.4 && row is 4 or 5 && fv is > 0.0 && Math.Abs(u - 262) < 2.4; if (slit) c = new C(0.10, 0.10, 0.16);
            picture[y * W + x] = Mix(c, new C(0.36, 0.34, 0.46), Step(40, 150, d) * 0.65);
        }
        // 256 colours for it: those that lie closest, found over and over
        var rnd = new Random(5); var some = Enumerable.Range(0, 24000).Select(_ => picture[rnd.Next(W * H)]).ToArray(); var pal = Enumerable.Range(0, 256).Select(k => some[k * 90]).ToArray(); int Near(C c) { var b = 0; var m = 9.0; for (var k = 0; k < 256; k++) { double r = pal[k].R - c.R, g = pal[k].G - c.G, l = pal[k].B - c.B, d = r * r * 0.8 + g * g * 1.2 + l * l * 0.7; if (d < m) (m, b) = (d, k); } return b; }
        for (var round = 0; round < 14; round++) { var which = new int[some.Length]; Parallel.For(0, some.Length, k => which[k] = Near(some[k])); var sum = new (double R, double G, double B, int N)[256]; for (var k = 0; k < some.Length; k++) { var q = which[k]; sum[q] = (sum[q].R + some[k].R, sum[q].G + some[k].G, sum[q].B + some[k].B, sum[q].N + 1); } for (var k = 0; k < 256; k++) pal[k] = sum[k].N > 0 ? new C(sum[k].R / sum[k].N, sum[k].G / sum[k].N, sum[k].B / sum[k].N) : some[rnd.Next(some.Length)]; }
        var bytes = new byte[512 + W * H]; for (var k = 0; k < 256; k++) { int Q(double v, int m) => Math.Clamp((int)Math.Round(v * m), 0, m); var w = Q(pal[k].R, 31) << 11 | Q(pal[k].G, 63) << 5 | Q(pal[k].B, 31); bytes[k * 2] = (byte)(w >> 8); bytes[k * 2 + 1] = (byte)w; }
        int[] bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]; Parallel.For(0, H, y => { for (var x = 0; x < W; x++) { var j = ((bayer[(y & 3) * 4 + (x & 3)] + 0.5) / 16 - 0.5) * 0.030; var c = picture[y * W + x]; bytes[512 + y * W + x] = (byte)Near(new C(c.R + j, c.G + j, c.B + j)); } });
        File.WriteAllBytes(Path.Combine(output, "far.bin"), bytes);
        if (preview is null) return; var rgb = new byte[W * H * 3]; for (var o = 0; o < W * H; o++) { var c = pal[bytes[512 + o]]; rgb[o * 3] = (byte)(Math.Clamp(c.R, 0, 1) * 255); rgb[o * 3 + 1] = (byte)(Math.Clamp(c.G, 0, 1) * 255); rgb[o * 3 + 2] = (byte)(Math.Clamp(c.B, 0, 1) * 255); } Preview.Png(preview, W, H, rgb);
    }
}

// What the game does, slowly: a room put together by depth, and lit
static class Preview
{
    public static void Draw(string path, List<Piece> pieces, V[] dirs)
    {
        const int W = 640, H = 360, OX = 320, OY = 92; var colour = new C[W * H]; var depth = new double[W * H]; Array.Fill(depth, -1e9); var at = new V[W * H]; var normal = new int[W * H]; var own = new bool[W * H]; var solid = new bool[34, 34, 20];
        Piece P(string n) => pieces.First(p => p.Name == n);
        void Put(string name, double x, double y, double z)
        {
            var p = P(name); int sx = OX + (int)Math.Round((x - y) * 0.5), sy = OY + (int)Math.Round((x + y) * 0.25 - z * 0.625); var d0 = (x + y) * 0.4330 + z * 0.3536;
            for (var j = 0; j < p.H; j++) for (var i = 0; i < p.W; i++) { var q = j * p.W + i; if (!p.On[q]) continue; int X = sx + p.X + i, Y = sy + p.Y + j; if (X < 0 || Y < 0 || X >= W || Y >= H) continue; var w = p.At[q]; var d = d0 + (w.X + w.Y) * 0.4330 + w.Z * 0.3536; var o = Y * W + X; if (d <= depth[o]) continue; depth[o] = d; colour[o] = p.Colour[q]; normal[o] = p.Index[q]; at[o] = w + new V(x, y, z); own[o] = p.Own; }
        }
        void Solid(double x, double y, double z, double w, double l, double h) { for (var k = (int)(z / 16); k < (z + h) / 16; k++) for (var j = (int)(y / 16); j < (y + l) / 16; j++) for (var i = (int)(x / 16); i < (x + w) / 16; i++) if (i is >= 0 and < 32 && j is >= 0 and < 32 && k < 16) solid[i, j, k] = true; }
        var r = new Random(3); for (var y = 0; y < 8; y++) for (var x = 0; x < 8; x++) Put($"FLOOR{r.Next(4)}", x * 64, y * 64, 0);
        for (var x = 0; x < 8; x++) Put(x == 4 ? "DOORR" : $"WALLR{(x == 2 ? 3 : x == 6 ? 4 : r.Next(3))}", x * 64, 0, 0); for (var y = 0; y < 8; y++) Put(y == 3 ? "DOORL" : $"WALLL{(y == 1 ? 4 : y == 5 ? 3 : r.Next(3))}", 0, y * 64, 0);
        void Block(string n, int x, int y, int z, int h = 64) { Put(n, x * 64, y * 64, z * 64); Solid(x * 64, y * 64, z * 64, 64, 64, h); }
        Block("BLOCK0", 1, 1, 0); Block("BLOCK2", 1, 1, 1); Block("BLOCK1", 2, 1, 0); Block("SLAB", 3, 1, 0, 32); Put("PILLAR", 384, 128, 0); Solid(400, 144, 0, 32, 32, 140); Put("PILLAR", 128, 384, 0); Solid(144, 400, 0, 32, 32, 140);
        Put("CRATE", 300, 260, 0); Solid(304, 264, 0, 48, 48, 56); Put("BRAZIER", 448, 448, 0); Put("BRAZIER", 64, 192, 0); Block("BLOCK2", 5, 5, 0); Put("ARCHL", 512, 256, 0);
        V wick = new(236, 330, 0); Put("WICK0_2", wick.X, wick.Y, wick.Z); Put("WICK1_4", 420, 300, 0); Put("WICK2_0", 120, 480, 0); Put("WICK7_9", 160, 100, 128 + 20);
        V flame = wick + new V(0, 0, 50);
        bool Sees(V light, V p) { var d = light - p; var n = (int)(d.Length / 8); for (var k = 1; k < n; k++) { var q = p + d * ((double)k / n); int i = (int)(q.X / 16), j = (int)(q.Y / 16), l = (int)(q.Z / 16); if (i is >= 0 and < 32 && j is >= 0 and < 32 && l is >= 0 and < 16 && solid[i, j, l]) return false; } return true; }
        V View(V p) => new((p.X - p.Y) * 0.5, (p.X + p.Y) * 0.25 - p.Z * 0.625, (p.X + p.Y) * 0.4330 + p.Z * 0.3536);
        var braziers = new[] { new V(480, 480, 62) }; var rgb = new byte[W * H * 3]; Random jit = new(5);
        double Light(int o, V light, double radius) { var v = View(light) - View(at[o]); var l = v.Length; if (l > radius) return 0; var nl = dirs[normal[o]].Dot(v) / Math.Max(l, 1); if (nl <= 0 && !own[o]) return 0; var fall = 1 - l / radius; var n2 = at[o] + new V(jit.NextDouble() - 0.5, jit.NextDouble() - 0.5, jit.NextDouble() - 0.5) * 14; return own[o] ? 0.75 + 0.25 * Math.Max(0, nl) : Sees(light, n2) ? nl * fall * fall * 2.1 : 0; }
        for (var o = 0; o < W * H; o++)
        {
            if (depth[o] < -1e8) continue; double up = dirs[normal[o]].Dot(new V(0, -0.866, 0.5)); double amb = 0.05 + 0.05 * Math.Max(0, up), a = Light(o, flame, 128), b = braziers.Sum(z => Light(o, z, 260));
            double R = amb * 0.75 + a * 1.05 + b * 1.05, G = amb * 0.9 + a * 0.84 + b * 0.62, B = amb * 1.6 + a * 0.56 + b * 0.30; var c = colour[o]; rgb[o * 3] = (byte)(Math.Min(1, c.R * R) * 255); rgb[o * 3 + 1] = (byte)(Math.Min(1, c.G * G) * 255); rgb[o * 3 + 2] = (byte)(Math.Min(1, c.B * B) * 255);
        }
        Png(path, W, H, rgb);
        for (var o = 0; o < W * H; o++) { var c = colour[o]; rgb[o * 3] = (byte)(Math.Min(1, c.R) * 255); rgb[o * 3 + 1] = (byte)(Math.Min(1, c.G) * 255); rgb[o * 3 + 2] = (byte)(Math.Min(1, c.B) * 255); } Png(Path.ChangeExtension(path, ".flat.png"), W, H, rgb);
    }
    public static void Png(string path, int w, int h, byte[] rgb)
    {
        using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]);
        void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write([(byte)(d.Length >> 24), (byte)(d.Length >> 16), (byte)(d.Length >> 8), (byte)d.Length]); f.Write(b); var c = 0xFFFFFFFF; foreach (var x in b) { c ^= x; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? c >> 1 ^ 0xEDB88320 : c >> 1; } c = ~c; f.Write([(byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c]); }
        Chunk("IHDR", [(byte)(w >> 24), (byte)(w >> 16), (byte)(w >> 8), (byte)w, (byte)(h >> 24), (byte)(h >> 16), (byte)(h >> 8), (byte)h, 8, 2, 0, 0, 0]);
        var raw = new MemoryStream(); using (var z = new ZLibStream(raw, CompressionLevel.Optimal, true)) for (var y = 0; y < h; y++) { z.WriteByte(0); z.Write(rgb, y * w * 3, w * 3); } Chunk("IDAT", raw.ToArray()); Chunk("IEND", []);
    }
}
