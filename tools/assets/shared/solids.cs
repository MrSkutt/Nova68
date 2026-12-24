// Numbers and shapes for the tools that model things as solids (distance functions) and see them by rays: included by them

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
