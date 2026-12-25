#!/usr/bin/env dotnet
#:property PublishAot=false
#:property AllowUnsafeBlocks=true
#:include ../../../shared/solids.cs
// Makes the room of the demo Silver Box:  dotnet run -c Release tools/assets/examples/asm/silverbox/make_graphics.cs [folder for previews]
//
// A desk at night: a silver box with knobs, a drum machine, a mug, a window with the moon, a neon sign, and a small round
// lamp that sleeps until the music opens. All of it is modelled as solids (distance functions) and seen by rays, once for each
// light there is: the moon, the lamp and the sign. A pixel is then nine numbers, how red, green and blue it is by each of them.
// These are gathered into some two hundred kinds, and a pixel is the number of its kind; so the demo turns the lights up and
// down by working out two hundred colours of the palette, and every pixel of the room follows.
//
//   room.bin     the picture, a byte a pixel, W × H
//   lights.bin   for each kind, 1 – KINDS: red, green, blue by the moon, by the lamp, by the sign; words, 4096 is white
//   knobs.bin    the two knobs that turn, each at KNOB_N places, and the loudspeaker's cone at four; keys.bin the keys held down; face.bin the lamp's faces
//   glow.bin     a soft light, 32 × 32, for the diodes; halo.bin the one about the lamp, 64 × 64; curve.bin a light's strength (0 – 4095, by 4) as the screen has it
//   assets.i     where everything is; places.i where the diodes are, and the keys held
using System.Collections.Concurrent;
using System.IO.Compression;
using System.Runtime.CompilerServices;
using System.Text;
using static Sdf;

const int W = 688, H = 384, Kinds = 214, KnobN = 41, FaceW = 128, FaceH = 128;
string Here([CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/silverbox"));
var previews = args.FirstOrDefault(a => a != "quick");
var quick = args.Contains("quick");

// ── The camera ── (centimetres: x right, y away, z up; the desk is z 0)
var eye = new V(0, -44, 27); const double Focus = 600; var pitch = 22 * Math.PI / 180;
V ahead = new(0, Math.Cos(pitch), -Math.Sin(pitch)), upwards = new(0, Math.Sin(pitch), Math.Cos(pitch));
V Ray(double x, double y) => (ahead * Focus + new V(1, 0, 0) * (x - W / 2.0) + upwards * (H / 2.0 - y)).Unit();
(double X, double Y, double Far) See(V p) { var q = p - eye; var d = q.Dot(ahead); return (W / 2.0 + q.X * Focus / d, H / 2.0 - q.Dot(upwards) * Focus / d, d); }

// ── The box ── (its panel leans towards you: u across, v up it, w out of it)
var tilt = 14 * Math.PI / 180; var middle = new V(0, -2, 5.0); double ct = Math.Cos(tilt), st = Math.Sin(tilt);
V Local(V p) { var q = p - middle; return new(q.X, q.Y * ct + q.Z * st, -q.Y * st + q.Z * ct); }
V World(V l) => middle + new V(l.X, l.Y * ct - l.Z * st, l.Y * st + l.Z * ct);
(double U, string Name, double At)[] knobs = [(-12.2, "TUNE", 0.5), (-8.9, "CUTOFF", 0.3), (-5.6, "RESO", 0.75), (-2.3, "ENV MOD", 0.62), (1.0, "DECAY", 0.4), (4.3, "ACCENT", 0.7)];
const double KnobV = 3.3, KnobR = 1.0, LedV = 0.15;
double LedU(int i) => -11.7 + 1.56 * i;
// The keys, an octave and a note: white in front, black behind
int[] whites = [0, 2, 4, 5, 7, 9, 11, 12]; (int Note, double U)[] blacks = [(1, 0.5), (3, 1.5), (6, 3.5), (8, 4.5), (10, 5.5)];
(double U, double V, double Hw, double Hv) Key(int note) { var w = Array.IndexOf(whites, note); return w >= 0 ? (-7.6 + 1.95 * w, -5.35, 0.8, 1.05) : (-7.6 + 1.95 * blacks.First(b => b.Note == note).U, -2.75, 0.68, 0.95); }
(double U, double V, string Name)[] buttons = [(9.9, -2.45, "DOWN"), (12.3, -2.45, "UP"), (9.9, -5.45, "ACC"), (12.3, -5.45, "SLIDE")];

// ── The drum machine ──
V drums = new(-11.5, 15.5, 3.2); double PadX(int i) => drums.X - 11.6 + 1.547 * i;
// ── The lamp, on a loudspeaker ──
V speaker = new(15.5, 14.5, 4.6), lamp = new(15.5, 13.6, 14.3); const double LampR = 5.1;
V toEye = (eye - lamp).Unit(); V faceRight = new V(-toEye.Y, toEye.X, 0).Unit() * -1; if (faceRight.X < 0) faceRight = faceRight * -1; V faceUp = toEye.Cross(faceRight).Unit(); if (faceUp.Z < 0) faceUp = faceUp * -1;
const double Wall = 30; V mug = new(20.3, 2.5, 0);

// What a ray can meet
const int Desk = 1, Paint = 2, Silver = 3, Dark = 4, KnobCap = 5, WhiteKey = 6, BlackKey = 7, Cream = 8, Pad = 9, Cloth = 10, Cone = 11, Lamp = 12, China = 13, Tea = 14, Frame = 15, Glass = 16, Tube = 17, Led = 18, Pot = 19, Leaf = 20, Rubber = 21, Button = 22, Tape = 23;
int held = -1; double pushed = 0; double[] turned = [.. knobs.Select(k => k.At)]; bool withLamp = true;

var letters = Letters(); var sign = Sign();
// (exact: how far to everything, for the edges of shadows; else things far away are only boxes about them)
(double D, int What) Scene(V p, bool exact = false)
{
    var best = (D: p.Z, What: Desk);
    void Take(double d, int what) { if (d < best.D) best = (d, what); }
    Take(Wall - p.Y, Paint);
    // the silver box
    var l = Local(p); var box = Box(l, new(0, 0, -2.3), new(15, 7.6, 2.3), 0.45);
    if (box < 3.2 || exact)
    {
        var body = Math.Min(box, Box(l, new(0, -0.2, -3.6), new(14.4, 6.9, 1.6), 0.3));
        body = Math.Max(body, -Box(l, new(-0.02, LedV, 0), new(12.8, 0.42, 0.10), 0.05));                            // (a groove for the diodes)
        Take(body, Silver);
        if (l.Y > 1.6 && l.Y < 5.2 && l.Z > -1 || exact)
        {
            foreach (var (u, _, _) in knobs) if (Math.Abs(l.X - u) < 2 || exact) { var d = Cylinder(l, new(u, KnobV, 0.62), KnobR, 0.62, 0.16); var a = Math.Atan2(l.Y - KnobV, l.X - u); d += 0.035 * Math.Cos(a * 22) * Step(KnobR * 0.7, KnobR, Math.Sqrt((l.X - u) * (l.X - u) + (l.Y - KnobV) * (l.Y - KnobV))); Take(d * 0.8, KnobCap); }
            Take(Cylinder(l, new(11.4, KnobV, 0.75), 1.7, 0.75, 0.2), KnobCap);
        }
        if (Math.Abs(l.Y - LedV) < 0.8) { var i = Math.Clamp((int)Math.Round((l.X + 11.7) / 1.56), 0, 15); Take(Egg(l, new(LedU(i), LedV, -0.08), new(0.27, 0.27, 0.24)), Led); }
        if (l.Y < -1.2 && l.Y > -7 || exact)
        {
            for (var n = 0; n < 13; n++) { var k = Key(n); if (!exact && (Math.Abs(l.X - k.U) > 1.6 || Math.Abs(l.Y - k.V) > 2)) continue; Take(Box(l, new(k.U, k.V, n == held ? 0.02 : 0.22), new(k.Hw, k.Hv, 0.34), 0.14), Array.IndexOf(whites, n) >= 0 ? WhiteKey : BlackKey); }
            foreach (var (u, v, _) in buttons) { Take(Box(l, new(u, v - 0.2, 0.2), new(0.85, 0.62, 0.26), 0.12), Button); Take(Egg(l, new(u, v + 0.95, -0.02), new(0.17, 0.17, 0.2)), Led); }
            Take(Box(l, new(-11.7, -4.4, 0.24), new(1.35, 1.75, 0.34), 0.2), Button);
        }
    }
    else Take(box - 1.2, Silver);
    // the drum machine
    var dm = Box(p, drums, new(13, 6.2, 3.2), 0.7);
    if (dm < 2 || exact)
    {
        Take(Math.Max(dm, -Box(p, new(drums.X, drums.Y + 1.7, 6.45), new(12.2, 3.0, 0.14), 0.1)), Cream);
        if (p.Z > 5.4 || exact)
        {
            var i = Math.Clamp((int)Math.Round((p.X - drums.X + 11.6) / 1.547), 0, 15); Take(Box(p, new(PadX(i), drums.Y - 4.0, 6.5), new(0.62, 1.15, 0.38), 0.16), Pad);
            var kx = Math.Clamp((int)Math.Round((p.X - drums.X + 10.8) / 2.16), 0, 10); for (var r = 0; r < 2; r++) Take(Cylinder(p, new(drums.X - 10.8 + 2.16 * kx, drums.Y + 0.6 + 2.3 * r, 6.75), 0.55, 0.5, 0.12), kx % 3 == 1 ? Tape : KnobCap);
        }
    }
    else Take(dm - 0.8, Cream);
    // the loudspeaker, and the lamp on it
    var sp = Box(p, speaker, new(5.6, 5.2, 4.6), 0.5);
    if (sp < 2 || exact) { var r = Math.Sqrt((p.X - speaker.X) * (p.X - speaker.X) + (p.Z - 4.3) * (p.Z - 4.3)); Take(Math.Max(sp, 3.5 - r + (speaker.Y - 5.2 - p.Y > -0.6 ? 0 : 9)), Cloth); Take(Math.Max(sp + 0.05 + (0.9 + pushed) * Step(3.6, 1.2, r) - 0.9 * Step(1.3, 0.2, r), r - 3.5), Cone); Take(new V(r - 3.55, p.Y - (speaker.Y - 5.2), 0).Length - 0.2, Rubber); } else Take(sp - 0.8, Cloth);
    if (withLamp) { Take(Ball(p, lamp, LampR), Lamp); Take(Cylinder(p, new(lamp.X, lamp.Y, 9.35), 2.4, 0.3, 0.15), Dark); }
    // the mug
    var md = (p - (mug + new V(0, 0, 4))).Length - 7.5;
    if (md < 1 || exact)
    {
        var r = Math.Sqrt((p.X - mug.X) * (p.X - mug.X) + (p.Y - mug.Y) * (p.Y - mug.Y)); var cup = Math.Max(Cylinder(p, mug + new V(0, 0, 3.9), 3.5, 3.9, 0.4), -Cylinder(p, mug + new V(0, 0, 5), 3.12, 3.9, 0.4));
        var hx = p.X - mug.X - 3.6; var hz = p.Z - 4.1; var ring = new V(Math.Sqrt(hx * hx + hz * hz) - 1.9, p.Y - mug.Y + 0.4, 0).Length - 0.42; if (r < 3.3) ring = 9;
        Take(Smooth(cup, ring, 0.25), China); Take(Math.Max(Math.Abs(p.Z - 6.7) - 0.05, r - 3.15), Tea);
    }
    else Take(md + 0.5, China);
    // a cactus
    var pot = new V(-21.5, 4.5, 0); var cd = (p - pot - new V(0, 0, 5)).Length - 7.2;
    if (cd < 1 || exact)
    {
        var q = p - pot; var pr = 2.1 + q.Z * 0.16; var r = Math.Sqrt(q.X * q.X + q.Y * q.Y); Take(Math.Max(Math.Max(r - pr, q.Z - 4.2), -q.Z) * 0.9, Pot); Take(Cylinder(p, pot + new V(0, 0, 4.1), 3.0, 0.45, 0.15), Pot);
        var a = Math.Atan2(q.Y, q.X); var c = Egg(p, pot + new V(0, 0, 7.4), new(2.2, 2.2, 3.8)) - 0.14 * Math.Cos(a * 11); var b = new V(pot.X + 2.3, pot.Y - 0.3, 8.4); c = Smooth(c, Egg(p, b, new(0.95, 0.95, 1.45)) - 0.07 * Math.Cos(Math.Atan2(p.Y - b.Y, p.X - b.X) * 8), 0.3); Take(c * 0.8, Leaf);
    }
    else Take(cd + 0.5, Pot);
    // two tapes, one on the other
    Take(Box(p, new(-20.6, -5.2, 0.45), new(3.1, 1.95, 0.42), 0.12), Tape);
    // on the wall: the window, and the sign
    if (p.Y > Wall - 3)
    {
        var win = Box(p, new(-15, Wall, 16.5), new(11.6, 1.0, 10.4), 0.15); var hole = Math.Min(Box(p, new(-20.6, Wall, 17), new(5.0, 3, 9.2), 0.1), Box(p, new(-9.4, Wall, 17), new(5.0, 3, 9.2), 0.1));
        hole = Math.Min(hole, 99); Take(Math.Max(win, -hole), Frame); Take(Box(p, new(-15, Wall - 0.6, 5.6), new(12.6, 1.7, 0.45), 0.15), Frame); if (win < 0.5) Take(Math.Max(Wall - 0.02 - p.Y, Box(p, new(-15, Wall, 17), new(11, 1, 10), 0)), Glass);
        var near = Box(p, new(5.0, Wall - 0.75, 14.9), new(7.4, 0.4, 3.9), 0); Take(near > 0.8 ? near - 0.3 : SignFar(p) - 0.17, Tube);
    }
    else if (!exact) Take(Wall - 2.5 - p.Y, Frame);
    return best;
}
V Normal(V p) { const double e = 0.004; double d(V q) => Scene(q).D; return new V(d(p + new V(e, 0, 0)) - d(p - new V(e, 0, 0)), d(p + new V(0, e, 0)) - d(p - new V(0, e, 0)), d(p + new V(0, 0, e)) - d(p - new V(0, 0, e))).Unit(); }
double SignFar(V p) { var best = 99.0; foreach (var (a, b) in sign) { var d = Capsule(p, a, b, 0); if (d < best) best = d; } return best; }

// ── How it is lit ──
// How much of a light at a place (or far off, a direction) is seen: soft, by how close the ray goes to things
double Seen(V p, V way, double far, double soft)
{
    var t = 0.12; var seen = 1.0;
    for (var i = 0; i < 160 && t < far; i++) { var (d, what) = Scene(p + way * t, true); if (what is Tube or Glass) d = 1; if (what == Lamp && far < 90) { if (d < 0.05) break; } else { if (d < 0.002) return 0; seen = Math.Min(seen, soft * d / t); } t += Math.Clamp(d * 0.6, 0.03, 1.2); }
    return seen * seen * (3 - 2 * seen);
}
double Open(V p, V n) { var o = 0.0; var w = 1.0; for (var i = 1; i <= 5; i++) { var h = 0.25 * i * i * 0.5 + 0.1; o += (h - Math.Min(h, Scene(p + n * h).D)) * w / h; w *= 0.72; } return Math.Clamp(1 - o * 0.38, 0, 1); }
V moonWay = new V(-0.50, 0.62, 0.60).Unit(); C moonlight = new(0.30, 0.42, 0.70), warm = new(1.0, 0.70, 0.34), pink = new(1.0, 0.16, 0.50);

(C Colour, double Shine, double Rough) Material(V p, V n, int what)
{
    var l = Local(p);
    switch (what)
    {
        case Desk: { var g = Fbm(new V(p.X * 0.12, p.Y * 1.15, 3), 0.55); var ring = 0.5 + 0.5 * Math.Sin((p.Y * 0.9 + g * 7 + Noise(p.X * 0.05, p.Y * 0.2, 1) * 6) * 1.4); var c = Mix(new(0.150, 0.075, 0.040), new(0.36, 0.20, 0.105), g * 0.75 + ring * 0.28); return (c * (0.85 + 0.3 * Noise(p.X * 3, p.Y * 22, 2)), 0.16, 0.10); }
        case Paint: return (Mix(new(0.40, 0.38, 0.44), new(0.47, 0.44, 0.50), Fbm(p, 0.35)) * 0.8, 0, 1);
        case Silver:
        {
            var brushed = 0.93 + 0.14 * (Noise(l.X * 0.9, l.Y * 26, l.Z * 9) - 0.5); C c = new(0.66, 0.67, 0.69);
            if (l.Z > -0.12)
            {
                var ink = 0.0; foreach (var (u, name, _) in knobs) { ink = Math.Max(ink, Print(l.X, l.Y, u, 1.45, 0.50, name, 0.72)); var r = Math.Sqrt((l.X - u) * (l.X - u) + (l.Y - KnobV) * (l.Y - KnobV)); var a = (Math.Atan2(l.Y - KnobV, l.X - u) * 180 / Math.PI + 360) % 360; for (var t = 0; t < 11; t++) { var at = (225 - 27 * t + 360) % 360; var da = Math.Abs((a - at + 540) % 360 - 180) * Math.PI / 180 * r; if (r is > 1.18 and < 1.42) ink = Math.Max(ink, Step(0.07, 0.03, da)); } }
                ink = Math.Max(ink, Print(l.X, l.Y, 11.4, 1.12, 0.50, "VOLUME", 0.60));
                foreach (var (u, v, name) in buttons) ink = Math.Max(ink, Print(l.X, l.Y, u, v - 1.22, 0.44, name, 0.62)); ink = Math.Max(ink, Print(l.X, l.Y, -11.7, -1.72, 0.55, "RUN", 0.75));
                ink = Math.Max(ink, Step(0.05, 0.02, Math.Abs(l.Y - 5.15)) * (Math.Abs(l.X) < 13.8 ? 1 : 0)); ink = Math.Max(ink, Step(0.045, 0.02, Math.Abs(l.Y + 1.15)) * (l.X > -9.4 && l.X < 13.6 ? 1 : 0));
                c = Mix(c, new(0.10, 0.10, 0.12), ink * 0.92); if (l.Z < -0.03 && Math.Abs(l.Y - LedV) < 0.5) c = new(0.05, 0.05, 0.06);
            }
            else if (l.Y < -7.3) { var ink = Math.Max(Print(l.X, l.Z, -8.6, -2.35, 1.5, "SILVER BOX"), Print(l.X, l.Z, 9.7, -2.45, 0.8, "BASS LINE")); c = Mix(c, new(0.13, 0.13, 0.16), ink * 0.92); }
            return (c * brushed, 0.55, 0.055);
        }
        case KnobCap:
        {
            var c = new C(0.075, 0.075, 0.085);
            if (l.Z > 0 && Math.Abs(l.Y - KnobV) < 2.2 && box303(p)) for (var k = 0; k <= knobs.Length; k++) { var u = k < knobs.Length ? knobs[k].U : 11.4; var at = k < turned.Length ? turned[k] : 0.62; var a = (225 - 270 * at) * Math.PI / 180; double dx = l.X - u, dy = l.Y - KnobV; var r = k < knobs.Length ? KnobR : 1.7; if (dx * dx + dy * dy > r * r * 1.3) continue; var along = dx * Math.Cos(a) + dy * Math.Sin(a); var side = Math.Abs(-dx * Math.Sin(a) + dy * Math.Cos(a)); if (along > r * 0.15) c = Mix(c, new(0.95, 0.94, 0.90), Step(0.13, 0.08, side)); }
            return (c, 0.35, 0.10);
        }
        case WhiteKey: return (new(0.80, 0.79, 0.76), 0.18, 0.12); case BlackKey: return (new(0.06, 0.06, 0.07), 0.3, 0.12); case Button: return (new(0.27, 0.28, 0.31), 0.25, 0.12);
        case Cream: { var c = new C(0.62, 0.60, 0.54); if (p.Z > 6.2) { var t = Print(p.X, p.Y, drums.X + 8.2, drums.Y + 5.25, 0.62, "DRUMS"); c = Mix(c, new(0.72, 0.24, 0.10), t); } if (p.Z > 6.1 && p.Z < 6.36) c = c * 0.8; return (c, 0.10, 0.2); }
        case Pad: { var i = (int)Math.Round((p.X - drums.X + 11.6) / 1.547); return (i / 4 % 2 == 0 ? new(0.74, 0.70, 0.62) : new C(0.50, 0.49, 0.47), 0.15, 0.15); }
        case Tape: return (p.Y < 0 ? Mix(new(0.10, 0.10, 0.12), new(0.85, 0.55, 0.20), Math.Abs(p.Y + 4.8) < 0.8 && Math.Abs(p.X + 20.6) < 2.7 ? 1 : 0) : new(0.80, 0.34, 0.12), 0.2, 0.15);
        case Cloth: return (new(0.11, 0.10, 0.11), 0.08, 0.25); case Cone: return (new(0.17, 0.16, 0.17), 0.12, 0.25); case Rubber: return (new(0.05, 0.05, 0.05), 0.2, 0.2); case Dark: return (new(0.08, 0.07, 0.07), 0.2, 0.2);
        case China: { var band = Math.Abs(p.Z - 5.6) < 0.5 ? 1 : 0; return (Mix(new(0.72, 0.70, 0.66), new(0.16, 0.38, 0.46), band), 0.35, 0.05); }
        case Tea: return (new(0.20, 0.09, 0.03), 0.5, 0.03); case Frame: return (new(0.62, 0.61, 0.62), 0.05, 0.3); case Pot: return (Mix(new(0.62, 0.27, 0.15), new(0.70, 0.36, 0.22), Fbm(p, 1.1)), 0.05, 0.4);
        case Leaf: { var q = p - new V(-21.5, 4.5, 0); var a = Math.Atan2(q.Y, q.X); var spine = Step(0.86, 0.98, Math.Cos(a * 11)) * Step(0.55, 0.9, Math.Sin(p.Z * 9) * 0.5 + 0.5); return (Mix(new(0.12, 0.33, 0.17), new(0.85, 0.85, 0.66), spine * 0.8), 0.08, 0.3); }
        case Led: return (new(0.28, 0.03, 0.03), 0.5, 0.05);
        default: return (new(0.5, 0.5, 0.5), 0, 1);
    }
}
bool box303(V p) { var l = Local(p); return Math.Abs(l.X) < 15 && Math.Abs(l.Y) < 7.6; }

// What is outside: the night, the moon, a hill with some lit windows
C Night(V way)
{
    double x = way.X / way.Y, z = way.Z / way.Y; var c = Mix(new(0.050, 0.075, 0.16), new(0.014, 0.022, 0.065), Step(-0.35, 0.05, z));
    var md = Math.Sqrt((x + 0.150) * (x + 0.150) + (z + 0.145) * (z + 0.145)); c += new C(0.95, 0.93, 0.82) * (Step(0.0272, 0.0245, md) * (0.82 + 0.25 * Noise(x * 120, z * 120, 4))) + new C(0.16, 0.20, 0.32) * Math.Exp(-md * 16);
    int sx = (int)Math.Floor(x * 170), sz = (int)Math.Floor(z * 170); if (Hash(sx, sz, 9) > 0.988 && md > 0.05) c += new C(0.55, 0.60, 0.75) * (Hash(sx, sz, 5) * Step(0.5, 0.1, Math.Abs(x * 170 - sx - 0.5) + Math.Abs(z * 170 - sz - 0.5)));
    var hill = -0.262 + 0.018 * Math.Sin(x * 9 + 1) + 0.008 * Math.Sin(x * 31); if (z < hill) { c = new(0.012, 0.016, 0.034); int wx = (int)Math.Floor(x * 230), wz = (int)Math.Floor(z * 230); if (z > hill - 0.05 && Hash(wx, wz, 3) > 0.90) c += new C(0.85, 0.55, 0.22) * (0.35 + 0.65 * Hash(wx, wz, 8)); }
    return c;
}

// A pixel by each of the three lights
(C Moon, C Lamp, C Sign, int What) Shade(V from, V way, Face? face = null)
{
    var t = 0.0; (double D, int What) hit = (0, 0); var p = from;
    for (var i = 0; i < 220; i++) { p = from + way * t; hit = Scene(p); if (hit.D < 0.0015 * (1 + t * 0.02)) break; t += hit.D * 0.92; if (t > 120) break; }
    if (hit.What == Glass) { var night = Night(way); return (night, new(0.010, 0.007, 0.004), new(0.012, 0.003, 0.007), Glass); }
    var n = Normal(p); if (n.Dot(way) > 0) n = n * -1;
    if (hit.What == Lamp) return LampFace(p, n, way, face ?? new Face(0, 0, 0));
    var (colour, shine, rough) = Material(p, n, hit.What); var open = Open(p, n); var q = p + n * 0.02; var back = way - n * (2 * way.Dot(n));
    double Gloss(V to, double wide) { var a = Math.Acos(Math.Clamp(back.Dot(to), -1, 1)); a = Math.Max(0, a - wide); return Math.Exp(-a * a / (rough * rough)); }
    // the moon, through the window, and the sky's own faint blue
    var m = Math.Max(0, n.Dot(moonWay)); C moon; { var lit = m > 0 ? Seen(q, moonWay, 26, 14) : 0; if (hit.What is Paint or Frame) lit = 0; moon = colour * moonlight * (lit * m * 0.95) + colour * new C(0.040, 0.055, 0.095) * (0.35 + 0.65 * open) * (0.75 + 0.25 * n.Z) + moonlight * (shine * lit * Gloss(moonWay, 0.05) * 0.8); }
    // the lamp: a ball that shines, so its shadows are soft
    C lampLight; { var to = lamp - p; var d = to.Length; to = to * (1 / d); var fall = 300 / (d * d + 40); var c = Math.Max(0, (n.Dot(to) + 0.12) / 1.12); var lit = c > 0 || shine > 0 ? Seen(q, to, d - LampR - 0.2, 5.5) : 0; lampLight = colour * warm * (lit * c * fall * 1.05 + 0.055 * open * (0.6 + 0.4 * fall)) + warm * (shine * lit * Gloss(to, Math.Asin(LampR / Math.Max(d, LampR + 0.1))) * 0.85); }
    // the sign: four places along it
    var signLight = new C(0, 0, 0); if (hit.What == Tube) signLight = new C(1.5, 0.62, 0.95); else for (var k = 0; k < 4; k++) { var at = new V(0.4 + 3.0 * k, Wall - 0.9, k % 2 == 0 ? 16.8 : 13.0); var to = at - p; var d = to.Length; to = to * (1 / d); var c = Math.Max(0, (n.Dot(to) + 0.1) / 1.1); var lit = c > 0 || shine > 0 ? hit.What == Paint ? 1 : Seen(q, to, d - 1.2, 5) : 0; signLight += colour * pink * (lit * c * 26 / (d * d + 26) * 0.5) + pink * (shine * lit * Gloss(to, 0.10) * 0.22); }
    if (hit.What == Paint) { var d = SignFar(p); signLight += pink * colour * (0.55 / (d * d * 1.6 + 0.5) + 0.35 / (d + 1.5)); }
    signLight += colour * pink * (0.018 * open); if (hit.What == Tube) { moon = moon * 0.5 + new C(0.05, 0.05, 0.07); lampLight = lampLight * 0.4; }
    return (moon, lampLight, signLight, hit.What);
}

// The lamp's face: which way it looks (−1 – 1), how open its eyes are (0 – 2), what its mouth does (0 smiles, 1 opens, 2 sings)
(C, C, C, int) LampFace(V p, V n, V way, Face f)
{
    double x = n.Dot(faceRight), y = n.Dot(faceUp), z = n.Dot(toEye); C skin = new(1.0, 0.74, 0.13); var ink = 0.0; C dark = new(0.10, 0.045, 0.02); var blush = 0.0;
    if (z > 0)
    {
        var gx = x - f.Look * 0.115; var bob = f.Eyes == 0 ? -0.02 : 0;
        foreach (var s in new[] { -1, 1 })
        {
            double ex = gx - s * 0.30, ey = y - 0.20 - bob;
            if (f.Eyes == 0) { var r = Math.Sqrt(ex * ex + (ey - 0.04) * (ey - 0.04)); ink = Math.Max(ink, Step(0.030, 0.016, Math.Abs(r - 0.115)) * Step(0.03, -0.02, ey - 0.03)); }
            else { var h = f.Eyes == 1 ? 0.115 : 0.205; var r = Math.Sqrt(ex * ex / (0.088 * 0.088) + ey * ey / (h * h)); ink = Math.Max(ink, Step(1.10, 0.92, r)); var gl = Math.Sqrt((ex + 0.026) * (ex + 0.026) + (ey - h * 0.42) * (ey - h * 0.42)); if (gl < 0.034) ink = Math.Min(ink, 0.15); }
            blush = Math.Max(blush, Math.Exp(-((x - s * 0.56 - f.Look * 0.05) * (x - s * 0.56 - f.Look * 0.05) + (y + 0.10) * (y + 0.10)) / 0.014));
        }
        double mx = x - f.Look * 0.085, my = y;
        if (f.Mouth == 0) { var r = Math.Sqrt(mx * mx + (my - 0.16) * (my - 0.16)); ink = Math.Max(ink, Step(0.030, 0.017, Math.Abs(r - 0.46)) * Step(-0.02, -0.07, my + 0.02) * Step(0.40, 0.36, Math.Abs(mx))); }
        else { double rx = f.Mouth == 1 ? 0.13 : 0.19, ry = f.Mouth == 1 ? 0.10 : 0.20, cy = f.Mouth == 1 ? -0.27 : -0.30; var r = Math.Sqrt(mx * mx / (rx * rx) + (my - cy) * (my - cy) / (ry * ry)); var inside = Step(1.10, 0.92, r); if (inside > ink) { ink = inside; dark = Mix(new(0.32, 0.05, 0.04), new(0.85, 0.30, 0.25), Step(cy - ry * 0.15, cy - ry * 0.75, my)); } }
    }
    skin = Mix(skin, new(1.0, 0.42, 0.16), blush * 0.55); var c = Mix(skin, dark, ink); var rim = Math.Pow(1 - Math.Max(0, -way.Dot(n)), 2.0);
    var m = Math.Max(0, n.Dot(moonWay)); var refl = way - n * (2 * way.Dot(n)); var hot = Math.Exp(-Math.Pow(Math.Acos(Math.Clamp(refl.Dot(new V(-0.55, -0.35, 0.75).Unit()), -1, 1)) / 0.16, 2));
    var moon = c * moonlight * (0.75 * m) + c * new C(0.060, 0.075, 0.11) * (0.6 + 0.4 * n.Z) + moonlight * (rim * 0.10 + hot * 0.16);
    var shines = c * (1 - 0.30 * rim) * 1.15 + new C(0.30, 0.22, 0.10) * ((1 - ink) * 0.55 * Math.Max(0, z)) + new C(0.5, 0.45, 0.3) * (hot * 0.4 * (1 - ink)); shines = shines * (ink > 0 ? 1 - 0.45 * ink : 1);
    var s2 = new C(0, 0, 0); var to = new V(3, Wall, 15) - p; var d2 = to.Length; s2 = c * pink * (Math.Max(0, n.Dot(to * (1 / d2)) + 0.15) * 0.5) + pink * (rim * 0.10);
    return (moon, shines, s2, Lamp);
}

// ── Letters ── (strokes in a box one high; the sign's tubes and what is printed)
static Dictionary<char, (double, double)[][]> Letters()
{
    (double, double)[] P(params double[] v) => [.. Enumerable.Range(0, v.Length / 2).Select(i => (v[2 * i], v[2 * i + 1]))];
    return new()
    {
        ['A'] = [P(0, 0, .3, 1, .6, 0), P(.1, .35, .5, .35)], ['B'] = [P(0, 0, 0, 1, .4, 1, .55, .88, .55, .65, .4, .53, 0, .53), P(.4, .53, .6, .4, .6, .13, .42, 0, 0, 0)], ['C'] = [P(.6, .82, .45, 1, .17, 1, 0, .8, 0, .2, .17, 0, .45, 0, .6, .18)],
        ['D'] = [P(0, 0, 0, 1, .35, 1, .6, .75, .6, .25, .35, 0, 0, 0)], ['E'] = [P(.55, 1, 0, 1, 0, 0, .55, 0), P(0, .52, .45, .52)], ['F'] = [P(.55, 1, 0, 1, 0, 0), P(0, .52, .45, .52)], ['I'] = [P(.1, 0, .1, 1)],
        ['L'] = [P(0, 1, 0, 0, .52, 0)], ['M'] = [P(0, 0, 0, 1, .35, .4, .7, 1, .7, 0)], ['N'] = [P(0, 0, 0, 1, .58, 0, .58, 1)], ['O'] = [P(.17, 0, 0, .2, 0, .8, .17, 1, .45, 1, .62, .8, .62, .2, .45, 0, .17, 0)], ['P'] = [P(0, 0, 0, 1, .42, 1, .58, .85, .58, .62, .42, .48, 0, .48)],
        ['R'] = [P(0, 0, 0, 1, .42, 1, .58, .85, .58, .62, .42, .48, 0, .48), P(.3, .48, .6, 0)], ['S'] = [P(.56, .84, .42, 1, .16, 1, .02, .84, .02, .66, .16, .54, .42, .47, .57, .34, .57, .15, .42, 0, .15, 0, 0, .16)], ['T'] = [P(0, 1, .6, 1), P(.3, 1, .3, 0)],
        ['U'] = [P(0, 1, 0, .2, .17, 0, .42, 0, .59, .2, .59, 1)], ['V'] = [P(0, 1, .3, 0, .6, 1)], ['W'] = [P(0, 1, .18, 0, .4, .62, .62, 0, .8, 1)], ['X'] = [P(0, 0, .6, 1), P(0, 1, .6, 0)], ['Y'] = [P(0, 1, .3, .5, .6, 1), P(.3, .5, .3, 0)], ['K'] = [P(0, 0, 0, 1), P(.55, 1, 0, .42), P(.2, .6, .6, 0)], ['G'] = [P(.6, .82, .45, 1, .17, 1, 0, .8, 0, .2, .17, 0, .45, 0, .6, .18, .6, .48, .35, .48)], ['H'] = [P(0, 0, 0, 1), P(.58, 0, .58, 1), P(0, .52, .58, .52)],
    };
}
double Wide(char c) => c == ' ' ? 0.4 : letters.TryGetValue(c, out var s) ? s.Max(x => x.Max(p => p.Item1)) : 0.5;
// How much ink there is at u, v of some words in the middle of a place, so high
// (tall: how high they are when that is not as high as they are wide: lying down they look lower)
double Print(double u, double v, double cu, double cv, double high, string words, double tall = 0)
{
    if (tall > 0) { cv = cv * high / tall; v = v * high / tall; } if (Math.Abs(v - cv) > high * 0.75) return 0; const double gap = 0.24; var width = words.Sum(c => Wide(c) + gap) - gap; if (Math.Abs(u - cu) > width * high / 2 + high * 0.3) return 0; var x = (u - cu) / high + width / 2; var y = (v - cv) / high + 0.5; var thick = high < 0.7 ? 0.10 : 0.085; var best = 9.0;
    foreach (var c in words) { if (letters.TryGetValue(c, out var strokes) && x > -0.2 && x < Wide(c) + 0.2) foreach (var s in strokes) for (var i = 0; i + 1 < s.Length; i++) { double ax = s[i].Item1, ay = s[i].Item2, dx = s[i + 1].Item1 - ax, dy = s[i + 1].Item2 - ay; var h = Math.Clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1); double ex = x - ax - dx * h, ey = y - ay - dy * h; best = Math.Min(best, Math.Sqrt(ex * ex + ey * ey)); } x -= Wide(c) + gap; }
    return Step(thick + 0.03, thick - 0.03, best);
}
List<(V, V)> Sign()
{
    var all = new List<(V, V)>(); void Word(string w, double cx, double z, double high) { const double gap = 0.30; var x = cx - (w.Sum(c => Wide(c) + gap) - gap) * high / 2; foreach (var c in w) { foreach (var s in letters[c]) for (var i = 0; i + 1 < s.Length; i++) all.Add((new(x + s[i].Item1 * high, Wall - 0.75, z + s[i].Item2 * high), new(x + s[i + 1].Item1 * high, Wall - 0.75, z + s[i + 1].Item2 * high))); x += (Wide(c) + gap) * high; } }
    Word("SILVER", 5.0, 15.6, 2.75); Word("BOX", 5.0, 11.5, 2.75); return all;
}

// ── Seen ──
var samples = quick ? 1 : 3;
Pixel See9(double x, double y, Face? face = null)
{
    C a = new(0, 0, 0), b = a, c = a; var lampHits = 0; for (var i = 0; i < samples; i++) for (var j = 0; j < samples; j++) { var (m, l, s, what) = Shade(eye, Ray(x + (i + 0.5) / samples, y + (j + 0.5) / samples), face); a += Limit(m); b += Limit(l); c += Limit(s); if (what == Lamp) lampHits++; }
    var k = 1.0 / (samples * samples); return new(a * k, b * k, c * k, lampHits * k);
}
C Limit(C c) => new(Math.Min(c.R, 1.6), Math.Min(c.G, 1.6), Math.Min(c.B, 1.6));
Pixel[] Picture(int x0, int y0, int w, int h, Face? face = null) { var o = new Pixel[w * h]; Parallel.For(0, h, y => { for (var x = 0; x < w; x++) o[y * w + x] = See9(x0 + x, y0 + y, face); }); return o; }
var clock = System.Diagnostics.Stopwatch.StartNew();
withLamp = false; var empty = Picture(0, 0, W, H); withLamp = true; Console.WriteLine($"the room, {clock.Elapsed.TotalSeconds:0} s");
// (the lamp casts its light, and its own shadow in the others', but is drawn by itself: it moves)
var room = Picture(0, 0, W, H); for (var i = 0; i < room.Length; i++) if (room[i].Lamp > 0) room[i] = empty[i] with { Light = room[i].Light * room[i].Lamp + empty[i].Light * (1 - room[i].Lamp) }; { var keep = room; for (var i = 0; i < room.Length; i++) if (keep[i].Lamp > 0 || empty[i].Lamp > 0) room[i] = empty[i]; }
Console.WriteLine($"… with the lamp's light, {clock.Elapsed.TotalSeconds:0} s");

// The knobs that turn, and the keys held
var patches = new List<(string Name, int X, int Y, int W, int H, Pixel[][] Frames)>();
(int, int, int, int) Around(IEnumerable<V> local) { var at = local.Select(l => See(World(l))).ToList(); int x0 = (int)at.Min(p => p.X) - 1, y0 = (int)at.Min(p => p.Y) - 1, x1 = (int)at.Max(p => p.X) + 2, y1 = (int)at.Max(p => p.Y) + 2; return (x0 & ~1, y0, (x1 - (x0 & ~1) + 1) & ~1, y1 - y0); }
foreach (var (k, name) in new[] { (1, "cutoff"), (2, "reso") })
{
    var u = knobs[k].U; var (x, y, w, h) = Around(from a in Enumerable.Range(0, 24) from z in new[] { 0.3, 1.25 } select new V(u + Math.Cos(a * Math.PI / 12) * 1.05, KnobV + Math.Sin(a * Math.PI / 12) * 1.05, z)); var frames = new Pixel[KnobN][]; var was = turned[k];
    for (var f = 0; f < KnobN; f++) { turned[k] = f / (KnobN - 1.0); frames[f] = Picture(x, y, w, h); } turned[k] = was; patches.Add((name, x, y, w, h, frames));
}
for (var n = 0; n < 13; n++) { var k = Key(n); held = n; var (x, y, w, h) = Around(from i in new[] { -1.15, 1.15 } from j in new[] { -1.15, 1.15 } from z in new[] { 0, 0.6 } select new V(k.U + i * k.Hw, k.V + j * k.Hv, z)); patches.Add(($"key{n}", x, y, w, h, [Picture(x, y, w, h)])); held = -1; }
{ var at = from a in Enumerable.Range(0, 24) select See(speaker + new V(Math.Cos(a * Math.PI / 12) * 3.9, -5.3, 4.3 - speaker.Z + Math.Sin(a * Math.PI / 12) * 3.9)); int x0 = (int)at.Min(p => p.X) & ~1, y0 = (int)at.Min(p => p.Y), x1 = (int)at.Max(p => p.X) + 2, y1 = Math.Min((int)at.Max(p => p.Y) + 2, 196); var frames = new Pixel[4][]; for (var f = 0; f < 4; f++) { pushed = f * 0.42; frames[f] = Picture(x0, y0, (x1 - x0 + 1) & ~1, y1 - y0); } pushed = 0; patches.Add(("cone", x0, y0, (x1 - x0 + 1) & ~1, y1 - y0, frames)); }
Console.WriteLine($"the knobs and the keys, {clock.Elapsed.TotalSeconds:0} s");
// The lamp's faces
var middleOf = See(lamp); int fx = (int)Math.Round(middleOf.X) - FaceW / 2, fy = (int)Math.Round(middleOf.Y) - FaceH / 2; var faces = new List<Pixel[]>();
for (var eyes = 0; eyes < 3; eyes++) for (var mouth = 0; mouth < 3; mouth++) for (var look = -2; look <= 2; look++) if (eyes > 0 || look == 0) faces.Add(Picture(fx, fy, FaceW, FaceH, new Face(look / 2.0, eyes, mouth)));
Console.WriteLine($"{faces.Count} faces, {clock.Elapsed.TotalSeconds:0} s");

// ── Two hundred kinds of pixel ──
// As the eye has it at four moments: by the moon alone, with the lamp half up, with all of it, and by the sign
float Shown(double v) => (float)Math.Pow(1 - Math.Exp(-1.55 * Math.Max(0, v)), 1 / 2.2);
float[] Looks(Pixel p) { var o = new float[12]; var k = 0; foreach (var (m, l, s, w) in new[] { (1.0, 0.0, 0.0, 1.15), (0.9, 0.35, 0.25, 1.0), (0.8, 1.0, 0.6, 1.0), (0.9, 0.05, 1.0, 0.7) }) { var c = p.Moon * m + p.Light * l + p.Sign * s; o[k++] = (float)(Shown(c.R) * w * 0.9); o[k++] = (float)(Shown(c.G) * w * 1.15); o[k++] = (float)(Shown(c.B) * w * 0.75); } return o; }
static float Far(float[] a, float[] b) { var s = 0f; for (var i = 0; i < 12; i++) { var d = a[i] - b[i]; s += d * d; } return s; }
var random = new Random(4); var pool = room.Concat(room.Where((_, i) => i % 3 == 0)).Concat(patches.SelectMany(p => p.Frames.Where((_, i) => i % 8 == 0).SelectMany(f => f))).Concat(faces.Where((_, i) => i % 5 == 0).SelectMany(f => f.Where(p => p.Lamp > 0.5))).ToArray();
var some = Enumerable.Range(0, quick ? 20000 : 90000).Select(_ => pool[random.Next(pool.Length)]).ToArray(); var looks = some.Select(Looks).ToArray(); var centres = new float[Kinds][]; { centres[0] = looks[0]; var near = looks.Select(l => Far(l, centres[0])).ToArray(); for (var k = 1; k < Kinds; k++) { var pick = random.NextDouble() * near.Sum(x => (double)x); var at = 0; while (at < near.Length - 1 && (pick -= near[at]) > 0) at++; centres[k] = looks[at]; Parallel.For(0, near.Length, i => near[i] = Math.Min(near[i], Far(looks[i], centres[k]))); } }
int Nearest(float[] l) { var best = 0; var d = float.MaxValue; for (var k = 0; k < Kinds; k++) { var s = Far(l, centres[k]); if (s < d) (best, d) = (k, s); } return best; }
var of = new int[some.Length]; for (var round = 0; round < 24; round++) { Parallel.For(0, some.Length, i => of[i] = Nearest(looks[i])); var sums = new double[Kinds, 12]; var counts = new int[Kinds]; for (var i = 0; i < some.Length; i++) { counts[of[i]]++; for (var j = 0; j < 12; j++) sums[of[i], j] += looks[i][j]; } for (var k = 0; k < Kinds; k++) centres[k] = counts[k] == 0 ? looks[random.Next(looks.Length)] : [.. Enumerable.Range(0, 12).Select(j => (float)(sums[k, j] / counts[k]))]; }
Parallel.For(0, some.Length, i => of[i] = Nearest(looks[i])); var kinds = new Pixel[Kinds]; for (var k = 0; k < Kinds; k++) { C a = new(0, 0, 0), b = a, c = a; var n = 0; for (var i = 0; i < some.Length; i++) if (of[i] == k) { a += some[i].Moon; b += some[i].Light; c += some[i].Sign; n++; } var q = 1.0 / Math.Max(1, n); kinds[k] = new(a * q, b * q, c * q, 0); centres[k] = Looks(kinds[k]); }
Console.WriteLine($"the kinds, {clock.Elapsed.TotalSeconds:0} s");
// The error a pixel's kind has is handed on to those after it (0 where there is nothing)
byte[] Dither(Pixel[] p, int w, int h, Func<int, bool>? there = null, Func<int, int>? same = null)
{
    var o = new byte[w * h]; var err = new float[w * h, 12];
    for (var y = 0; y < h; y++) for (var step = 0; step < w; step++) { var right = y % 2 == 0; var x = right ? step : w - 1 - step; var i = y * w + x; if (there is not null && !there(i)) continue; if (same is not null && same(i) is > 0 and var s0) { o[i] = (byte)s0; continue; } var l = Looks(p[i]); for (var j = 0; j < 12; j++) l[j] += err[i, j]; var k = Nearest(l); o[i] = (byte)(k + 1); var c = centres[k]; for (var j = 0; j < 12; j++) { var e = (l[j] - c[j]) * 0.86f; void Give(int dx, int dy, float part) { var (nx, ny) = (x + (right ? dx : -dx), y + dy); if (nx >= 0 && nx < w && ny < h) err[ny * w + nx, j] += e * part; } Give(1, 0, 7 / 16f); Give(-1, 1, 3 / 16f); Give(0, 1, 5 / 16f); Give(1, 1, 1 / 16f); } }
    return o;
}
var picture = Dither(room, W, H); var i32 = new StringBuilder("; Made by tools/assets/examples/asm/silverbox/make_graphics.cs\n"); void Equ(string n, int v) => i32.Append($"{n,-15} equ     {v}\n");
Equ("W", W); Equ("H", H); Equ("KINDS", Kinds); Equ("KNOB_N", KnobN);
File.WriteAllBytes(Path.Combine(output, "room.bin"), picture);
void Words(List<byte> to, double v) { var x = (int)Math.Clamp(Math.Round(v * 4096 / 1.0), 0, 32767); to.Add((byte)(x >> 8)); to.Add((byte)x); }
{ var o = new List<byte>(); foreach (var k in kinds) foreach (var c in new[] { k.Moon, k.Light, k.Sign }) { Words(o, c.R); Words(o, c.G); Words(o, c.B); } File.WriteAllBytes(Path.Combine(output, "lights.bin"), [.. o]); }
File.WriteAllBytes(Path.Combine(output, "curve.bin"), [.. Enumerable.Range(0, 2048).Select(i => (byte)Math.Round(255 * Shown(i * 8 / 4096.0)))]);
static bool Same(Pixel a, Pixel b) => Math.Abs(a.Moon.G - b.Moon.G) + Math.Abs(a.Light.G - b.Light.G) + Math.Abs(a.Sign.R - b.Sign.R) + Math.Abs(a.Light.R - b.Light.R) < 0.0015;
var knobBytes = new List<byte>(); var keyBytes = new List<byte>(); var keyTable = new StringBuilder();
foreach (var (name, x, y, w, h, frames) in patches)
{
    var to = name.StartsWith("key") ? keyBytes : knobBytes; if (name.StartsWith("key")) keyTable.Append($"        dc.w    {x},{y},{w},{h}\n        dc.l    {to.Count}\n"); else { var N = name.ToUpperInvariant(); Equ(N + "_X", x); Equ(N + "_Y", y); Equ(N + "_W", w); Equ(N + "_H", h); Equ(N + "_AT", to.Count); }
    foreach (var f in frames) to.AddRange(Dither(f, w, h, null, i => Same(f[i], room[(y + i / w) * W + x + i % w]) ? picture[(y + i / w) * W + x + i % w] : 0));
}
File.WriteAllBytes(Path.Combine(output, "knobs.bin"), [.. knobBytes]); File.WriteAllBytes(Path.Combine(output, "keys.bin"), [.. keyBytes]);
Equ("FACE_X", fx); Equ("FACE_Y", fy); Equ("FACE_W", FaceW); Equ("FACE_H", FaceH); Equ("FACES", faces.Count);
File.WriteAllBytes(Path.Combine(output, "face.bin"), [.. faces.SelectMany(f => Dither(f, FaceW, FaceH, i => f[i].Lamp > 0.5))]);
File.WriteAllBytes(Path.Combine(output, "glow.bin"), [.. from y in Enumerable.Range(0, 32) from x in Enumerable.Range(0, 32) let r = Math.Sqrt((x - 15.5) * (x - 15.5) + (y - 15.5) * (y - 15.5)) / 15.5 select (byte)Math.Clamp(Math.Round(16 * Math.Pow(Math.Max(0, 1 - r), 1.9)), 0, 15)]);
{ var some2 = new Random(2); File.WriteAllBytes(Path.Combine(output, "halo.bin"), [.. from y in Enumerable.Range(0, 64) from x in Enumerable.Range(0, 64) let r = Math.Sqrt((x - 31.5) * (x - 31.5) + (y - 31.5) * (y - 31.5)) / 31.5 select (byte)Math.Clamp(Math.Floor(11 * Math.Pow(Math.Max(0, 1 - r), 1.6) + some2.NextDouble()), 0, 15)]); }
// Where the diodes are, on the picture: the sixteen steps', the four of the buttons, each key's, the drum machine's sixteen pads
var places = new StringBuilder("; Made by tools/assets/examples/asm/silverbox/make_graphics.cs: x and y on the picture, sixteenths of a pixel\n"); void Places(string name, IEnumerable<V> at) { places.Append($"{name}:\n"); foreach (var p in at) { var s = See(p); places.Append($"        dc.w    {(int)Math.Round(s.X * 16)},{(int)Math.Round(s.Y * 16)}\n"); } }
Places("led_places", Enumerable.Range(0, 16).Select(i => World(new(LedU(i), LedV, 0.12)))); Places("button_places", buttons.Select(b => World(new(b.U, b.V + 0.95, 0.12)))); Places("key_places", Enumerable.Range(0, 13).Select(n => { var k = Key(n); return World(new(k.U, k.V, 0.5)); })); Places("pad_places", Enumerable.Range(0, 16).Select(i => new V(PadX(i), drums.Y - 4.0, 6.9)));
places.Append("key_table:                              ; the keys held: x, y, wide, high, where in keys.bin\n").Append(keyTable); File.WriteAllText(Path.Combine(output, "places.i"), places.ToString());
{ var a = See(new(-20.6 - 5, Wall, 26)); var b = See(new(-20.6 + 5, Wall, 7.8)); var c = See(new(-9.4 - 5, Wall, 26)); var d = See(new(-9.4 + 5, Wall, 7.8)); Equ("PANE1_L", (int)a.X + 1); Equ("PANE1_R", (int)b.X - 1); Equ("PANE2_L", (int)c.X + 1); Equ("PANE2_R", (int)d.X - 1); Equ("PANES_B", (int)b.Y - 1); var s = See(mug + new V(0, 0, 7.5)); Equ("MUG_X", (int)s.X); Equ("MUG_Y", (int)s.Y); }
File.WriteAllText(Path.Combine(output, "assets.i"), i32.ToString()); Console.WriteLine($"written, {clock.Elapsed.TotalSeconds:0} s; knobs {knobBytes.Count}, keys {keyBytes.Count}, faces {faces.Count * FaceW * FaceH}");

if (previews is not null)
{
    void Save(string name, double m, double l, double s, int face) { var px = new byte[W * H * 3]; var f = Dither(faces[face], FaceW, FaceH, i => faces[face][i].Lamp > 0.5); for (var i = 0; i < W * H; i++) { int k = picture[i]; int x = i % W - fx, y = i / W - fy; if (x >= 0 && y >= 0 && x < FaceW && y < FaceH && f[y * FaceW + x] > 0) k = f[y * FaceW + x]; var q = kinds[k - 1]; var c = q.Moon * m + q.Light * l + q.Sign * s; px[3 * i] = (byte)(255 * Shown(c.R)); px[3 * i + 1] = (byte)(255 * Shown(c.G)); px[3 * i + 2] = (byte)(255 * Shown(c.B)); } Png(Path.Combine(previews, name), px, W, H); }
    Save("room-moon.png", 0.6, 0.02, 0, 0); Save("room-half.png", 0.5, 0.35, 0.35, 5); Save("room-all.png", 0.42, 1.05, 0.8, faces.Count - 3);
}
static void Png(string path, byte[] rgb, int w, int h)
{
    var raw = new byte[h * (w * 3 + 1)]; for (var y = 0; y < h; y++) Array.Copy(rgb, y * w * 3, raw, y * (w * 3 + 1) + 1, w * 3); using var ms = new MemoryStream(); using (var z = new ZLibStream(ms, CompressionLevel.Optimal, true)) z.Write(raw); using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]);
    void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write(Be(d.Length)); f.Write(b); f.Write(Be((int)Crc(b))); } byte[] Be(int v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v]; Chunk("IHDR", [.. Be(w), .. Be(h), 8, 2, 0, 0, 0]); Chunk("IDAT", ms.ToArray()); Chunk("IEND", []);
}
static uint Crc(byte[] d) { var c = 0xFFFFFFFFu; foreach (var b in d) { c ^= b; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1; } return ~c; }

sealed record Face(double Look, int Eyes, int Mouth);
readonly record struct Pixel(C Moon, C Light, C Sign, double Lamp);
