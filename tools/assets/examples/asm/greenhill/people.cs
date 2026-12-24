// The people of The Hill Is Green: for make_graphics.cs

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
    // … or somebody who sits, always turned the same way: draw(arm, face)
    public Person Sits(Func<int, int, Picture> draw)
    {
        var all = new Picture[Poses]; for (var k = 0; k < Poses; k++) all[k] = k < 3 ? draw(k, 0) : k < Blinks ? all[0] : draw(0, k == Blinks ? 1 : 2); foreach (var k in new[] { Blinks, Speaks }) for (var i = 0; i < all[k].On.Length; i++) if (all[k].On[i] && all[0].On[i]) { var d = all[k].Colour[i] + all[0].Colour[i] * -1; if (Math.Abs(d.R) + Math.Abs(d.G) + Math.Abs(d.B) < 0.05) all[k].On[i] = false; } for (var way = 0; way < Ways; way++) for (var k = 0; k < Poses; k++) Pictures[(way, k)] = all[k]; return this;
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

// ── Sixten ── (the night watchman; he sits by the stairs, and is cold)
static class Sixten
{
    static readonly Person Him = new() { Name = "sixten", Lit = true, Size = 1.2, Tall = 122, Wide = 104, High = 172, FootX = 52, FootY = 152 }; public static Person Person() => Him.Sits(Draw);
    // arm 0 his hands under his arms, 1 with a cup, 2 with a drawing
    static Person.Picture Draw(int arm, int face)
    {
        C skin = new(0.88, 0.64, 0.54), coat = new(0.33, 0.36, 0.30), wool = new(0.22, 0.32, 0.48), white = new(0.90, 0.89, 0.85), rug = new(0.56, 0.20, 0.18), rug2 = new(0.20, 0.30, 0.24), boot = new(0.22, 0.18, 0.15), brass = new(0.78, 0.62, 0.28), mitt = new(0.46, 0.36, 0.28), paper = new(0.93, 0.90, 0.80);
        V head = new(6, 0, 98); var nod = arm == 2 ? 0.30 : arm == 1 ? 0.12 : 0.10; double cn = Math.Cos(nod), sn = Math.Sin(nod); V H(V p) { var q = p - head; return new(q.X * cn - q.Z * sn, q.Y, q.X * sn + q.Z * cn); }
        double Head(V q) => Sdf.Smooth(Sdf.Egg(q, new V(0, 0, 2), new V(13.4, 13.6, 14)), Sdf.Egg(q, new V(3, 0, -7), new V(10, 11.4, 8.6)), 5);
        double Nose(V q) => Sdf.Egg(q, new V(14.2, 0, -1.4), new V(3.9, 3.5, 3.5)); double Ears(V q) => Math.Min(Sdf.Egg(q, new V(-0.5, 13.6, 0), new V(3.2, 1.9, 4.2)), Sdf.Egg(q, new V(-0.5, -13.6, 0), new V(3.2, 1.9, 4.2)));
        double Tash(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Sdf.Smooth(Sdf.Egg(q, new V(13.0, s * 3.4, -5.8), new V(3.2, 4.6, 2.9)), Sdf.Egg(q, new V(11.2, s * 8.0, -7.6), new V(2.6, 3.2, 2.4)), 2.5)); return d + Math.Sin(q.Y * 2.2 + q.Z) * 0.25; }
        double Brows(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Sdf.Capsule(q, new V(13.0, s * 2.6, 6.6), new V(11.6, s * 8.0, 6.0), 1.7)); return d + Math.Sin(q.Y * 3) * 0.2; }
        double Eyes(V q) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, face == 1 ? Sdf.Capsule(q, new V(12.9, s * 3.6, 2.2), new V(12.2, s * 6.8, 2.4), 0.6) : Sdf.Egg(q, new V(12.2, s * 5.2, 2.6), new V(1.6, 1.6, 2.0))); return d; }
        double Mouth(V q) => face == 2 ? Sdf.Egg(q, new V(11.6, 0, -10.4), new V(1.9, 3.0, 1.9)) : 1e9;
        double Cap(V q) { var dome = Math.Max(Sdf.Egg(q, new V(-1.4, 0, 6.5), new V(14.6, 14.8, 15.0)), 8.4 - q.Z); var brim = new V(Math.Sqrt((q.X + 1.2) * (q.X + 1.2) + q.Y * q.Y) - 13.4, (q.Z - 9.4) * 0.8, 0).Length - 2.9; return Math.Min(Math.Min(dome, brim), Sdf.Ball(q, new V(-2, 0, 23), 4.2)) + Math.Sin(Math.Atan2(q.Y, q.X) * 30) * 0.25; }
        double Trunk(V p) => Sdf.Smooth(Sdf.Egg(p, new V(-1, 0, 66), new V(15, 19.5, 21)), Sdf.Egg(p, new V(-2, 0, 48), new V(16, 19, 13)), 8); double Collar(V p) => new V(Math.Sqrt((p.X - 1) * (p.X - 1) + p.Y * p.Y) - 10.4, p.Z - 85, 0).Length - 4.6;
        double Lap(V p) { var knees = Sdf.Smooth(Sdf.Capsule(p, new V(0, 8.5, 46), new V(29, 10, 47), 9.4), Sdf.Capsule(p, new V(0, -8.5, 46), new V(29, -10, 47), 9.4), 7); var fall = Math.Max(Sdf.Box(p, new V(33, 0, 33), new V(7, 20, 18), 6), 16 - p.Z + Math.Sin(p.Y * 0.5) * 1.6); return Sdf.Smooth(knees, fall, 6) + Math.Sin(p.Y * 0.62) * 0.8; }
        double Shins(V p) => Math.Min(Sdf.Capsule(p, new V(33, 10, 40), new V(34, 10, 10), 6), Sdf.Capsule(p, new V(33, -10, 40), new V(34, -10, 10), 6)); double Boots(V p) { var d = 1e9; foreach (var s in new[] { -1, 1 }) d = Math.Min(d, Sdf.Smooth(Sdf.Box(p, new V(38.5, s * 10.6, 4), new V(10.5, 5.8, 4), 3), Sdf.Cylinder(p, new V(34, s * 10.4, 9), 6.8, 7, 2), 3)); return d; }
        V l = arm == 0 ? new V(14, -9, 62) : arm == 1 ? new V(24, 5.4, 70) : new V(25, 9, 66), rr = arm == 0 ? new V(14, 9, 59) : arm == 1 ? new V(24, -5.4, 70) : new V(25, -9, 66), le = new(arm == 0 ? 7 : 8, 25, 56), re = new(arm == 0 ? 7 : 8, -25, 56);
        double Sleeves(V p) => Math.Min(Sdf.Smooth(Sdf.Capsule(p, new V(-2, 17, 78), le, 7.0), Sdf.Capsule(p, le, l, 6.0), 3), Sdf.Smooth(Sdf.Capsule(p, new V(-2, -17, 78), re, 7.0), Sdf.Capsule(p, re, rr, 6.0), 3)); double Hands(V p) => arm == 0 ? 1e9 : Math.Min(Sdf.Ball(p, l + new V(3, arm == 1 ? -2 : 0, 1), 4.6), Sdf.Ball(p, rr + new V(3, arm == 1 ? 2 : 0, 1), 4.6));
        double Mug(V p) => arm == 1 ? Math.Max(Sdf.Cylinder(p, new V(29, 0, 74), 6.4, 6.6, 1), -Sdf.Cylinder(p, new V(29, 0, 78), 5.2, 6, 1)) : 1e9; double Sheet(V p) { if (arm != 2) return 1e9; var q = p - new V(28, 0, 72); return Sdf.Box(new V(q.X * 0.80 - q.Z * 0.60, q.Y, q.X * 0.60 + q.Z * 0.80), new V(0, 0, 0), new V(0.6, 12, 8.6), 0.2); }
        double Keys(V p) => Math.Min(new V(new V(p.X - 13, 0, p.Z - 55).Length - 4.2, p.Y + 14, 0).Length - 0.8, Sdf.Capsule(p, new V(14, -14, 51), new V(15, -14.4, 43), 1.0)); double Buttons(V p) { var d = 1e9; foreach (var z in new[] { 60.0, 68, 76 }) d = Math.Min(d, Sdf.Ball(p, new V(14.6 - Math.Abs(z - 68) * 0.06, 0, z), 1.5)); return d; }
        double All(V p) { var h = H(p); var d = Math.Min(Math.Min(Head(h), Nose(h)), Math.Min(Ears(h), Tash(h))); d = Math.Min(d, Math.Min(Math.Min(Brows(h), Eyes(h)), Math.Min(Mouth(h), Cap(h)))); d = Math.Min(d, Math.Min(Sdf.Smooth(Trunk(p), Sleeves(p), 3), Math.Min(Collar(p), Lap(p)))); d = Math.Min(d, Math.Min(Math.Min(Shins(p), Boots(p)), Math.Min(Hands(p), Mug(p)))); return Math.Min(d, Math.Min(Sheet(p), Math.Min(Keys(p), Buttons(p)))) * 0.9; }
        C Paint(V p, V n, out bool shines)
        {
            shines = false; const double e = 0.4; var h = H(p); if (Eyes(h) < e) { if (face == 1) return new C(0.52, 0.32, 0.28); foreach (var s in new[] { -1, 1 }) if (new V(0, h.Y - s * 5.2 - 0.5, h.Z - 3.4).Length < 0.7) return new C(1, 1, 1); return new C(0.10, 0.12, 0.18); } if (Mouth(h) < e) return new C(0.38, 0.12, 0.12); if (Tash(h) < e || Brows(h) < e) return white * (0.86 + 0.2 * Sdf.Noise(h.Y * 1.4, h.Z * 0.6, 3)); if (Nose(h) < e) return new C(0.92, 0.52, 0.46);
            if (Cap(h) < e) return h.Z > 19.6 ? white * 0.94 : h.Z < 13 ? wool * 1.25 * (Math.Sin(Math.Atan2(h.Y, h.X) * 30) > 0 ? 1.06 : 0.88) : wool * (0.92 + 0.12 * Math.Sin(h.Z * 2.4)); if (Ears(h) < e) return skin * 0.94; if (Head(h) < e) { var c = skin; foreach (var s in new[] { -1, 1 }) c = Sdf.Mix(c, new C(0.92, 0.46, 0.40), Sdf.Step(4.4, 1.0, new V(0, h.Y - s * 8.0, h.Z + 1.6).Length) * (h.X > 3 ? 0.55 : 0)); if (h.Z < -7.6) c = Sdf.Mix(c, white, 0.35); return c; }
            if (Mug(p) < e) return new V(p.X - 29, p.Y, 0).Length < 5.4 && p.Z > 72 ? new C(0.40, 0.22, 0.12) : p.X > 33 && new V(0, p.Y, p.Z - 74).Length < 3.6 && new V(0, p.Y - 1.8, p.Z - 75).Length > 3.2 ? new C(0.98, 0.88, 0.44) : new C(0.20, 0.30, 0.56); if (Sheet(p) < e) return paper; if (Hands(p) < e) return p.X > (arm == 1 ? 28.4 : 29.6) ? skin : mitt; if (Keys(p) < e || Buttons(p) < e) return brass;
            if (Boots(p) < e) return boot * (p.Z < 2 ? 0.6 : 1); if (Lap(p) < e) { var a = Math.Abs(p.Y / 9 - Math.Round(p.Y / 9)) < 0.18; var b = Math.Abs((p.X + (48 - Math.Min(48, p.Z)) * 1.0) / 9 - Math.Round((p.X + (48 - Math.Min(48, p.Z)) * 1.0) / 9)) < 0.18; return (a && b ? new C(0.86, 0.72, 0.36) : a || b ? rug2 : rug) * (0.86 + 0.24 * Sdf.Noise(p.X * 0.6, p.Y * 0.6, p.Z * 0.6)); } if (Shins(p) < e) return new C(0.26, 0.25, 0.24);
            if (Collar(p) < e) return new C(0.58, 0.48, 0.34) * (0.8 + 0.4 * Sdf.Noise(p.X * 0.7, p.Y * 0.7, p.Z * 0.7)); if (Sleeves(p) < e && Math.Min((p - l).Length, (p - rr).Length) < 8) return coat * 0.74; return coat * (Math.Abs(p.Y) < 0.8 && p.X > 8 ? 0.62 : 0.86 + 0.26 * Sdf.Noise(p.X * 0.24, p.Y * 0.24, p.Z * 0.14));
        }
        return Him.See(6, All, Paint);
    }
}
