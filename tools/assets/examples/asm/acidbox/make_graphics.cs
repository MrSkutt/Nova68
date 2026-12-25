#!/usr/bin/env dotnet
#:property PublishAot=false
#:property AllowUnsafeBlocks=true
// Makes what the demo Acid Box draws with:  dotnet run tools/assets/examples/asm/acidbox/make_graphics.cs [preview.png]
//
//   font.bin     64 letters from the space, 32 × 32 each, as four tiles of 16 × 16: 1 round it, 2 lit from above, 3 the
//                letter itself (a colour of its own on every line of the screen), 4 in shade
//   logo.bin     ACID BOX, LOGO_H lines of STRIDE bytes (16 the letters themselves, 17 – 19 as above, 20 a soft shadow)
//   twist.bin    a square pillar seen at TWISTS turns, a line each, STRIDE bytes
//   balls.bin    a ball in 8 colours, 24 × 24
//   shapes.bin   64 points for each shape the balls make: x, y, z, words, ±128
//   bars.bin     the raster bars: 8 colours, 8 strengths, 17 lines, a long each
//   ground.bin   the colour behind it all: 16 steps from the club's night to the sea's, 240 lines, a long each
//   rainbow.bin  256 longs, round and round, for the letters; steel.bin 256 for the logo
//   palette.bin  the palette; sine.bin 256 words, ±256; assets.i the numbers both share
using System.IO.Compression;
using System.Runtime.CompilerServices;
using System.Text;

const int Stride = 480, Margin = 80, LogoH = 72, Twists = 128, Ball = 24, Bars = 8, BarH = 17;
string Here([CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/acidbox"));
void Write(string name, IEnumerable<byte> bytes) => File.WriteAllBytes(Path.Combine(output, name), [.. bytes]);
static byte[] Long(uint v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];
static byte[] Word(int v) => [(byte)(v >> 8), (byte)v];
static uint Rgb(double r, double g, double b) { static uint X(double v) => (uint)Math.Clamp(Math.Round(v * 255), 0, 255); return 0xFF000000 | X(r) << 16 | X(g) << 8 | X(b); }
static (double R, double G, double B) Hue(double h, double s = 1, double v = 1) { double F(double n) { var k = (n + h * 6) % 6; return v - v * s * Math.Max(0, Math.Min(Math.Min(k, 4 - k), 1)); } return (F(5), F(3), F(1)); }

// ── Letters: strokes in a box 6 wide and 7 high, thick and square ──
var strokes = new Dictionary<char, string>
{
    ['A'] = "0,0 0,5 1,7 5,7 6,5 6,0;0,3 6,3", ['B'] = "0,0 0,7 5,7 6,6 6,4.5 5,3.7 0,3.7;5,3.7 6,2.8 6,1 5,0 0,0", ['C'] = "6,7 1,7 0,6 0,1 1,0 6,0", ['D'] = "0,0 0,7 4.5,7 6,5.5 6,1.5 4.5,0 0,0",
    ['E'] = "6,7 0,7 0,0 6,0;0,3.6 5,3.6", ['F'] = "6,7 0,7 0,0;0,3.6 5,3.6", ['G'] = "6,7 1,7 0,6 0,1 1,0 6,0 6,3.4 3.4,3.4", ['H'] = "0,0 0,7;6,0 6,7;0,3.5 6,3.5", ['I'] = "3,0 3,7", ['J'] = "6,7 6,1 5,0 1,0 0,1 0,2.2",
    ['K'] = "0,0 0,7;6,7 0.6,3.2;2.2,4.3 6,0", ['L'] = "0,7 0,0 6,0", ['M'] = "0,0 0,7 3,3.4 6,7 6,0", ['N'] = "0,0 0,7 6,0 6,7", ['O'] = "1,0 0,1 0,6 1,7 5,7 6,6 6,1 5,0 1,0", ['P'] = "0,0 0,7 5,7 6,6 6,4 5,3 0,3",
    ['Q'] = "1,0 0,1 0,6 1,7 5,7 6,6 6,1 5,0 1,0;3.8,2.2 6.2,-0.4", ['R'] = "0,0 0,7 5,7 6,6 6,4.2 5,3.2 0,3.2;3,3.2 6,0", ['S'] = "6,7 1,7 0,6 0,4.4 1,3.6 5,3.6 6,2.8 6,1 5,0 0,0", ['T'] = "0,7 6,7;3,7 3,0",
    ['U'] = "0,7 0,1 1,0 5,0 6,1 6,7", ['V'] = "0,7 3,0 6,7", ['W'] = "0,7 1,0 3,3.6 5,0 6,7", ['X'] = "0,0 6,7;0,7 6,0", ['Y'] = "0,7 3,3.4 6,7;3,3.4 3,0", ['Z'] = "0,7 6,7 0,0 6,0",
    ['0'] = "1,0 0,1 0,6 1,7 5,7 6,6 6,1 5,0 1,0;2,2 4,5", ['1'] = "1.2,5.4 3,7 3,0;1,0 5,0", ['2'] = "0,7 5,7 6,6 6,4.6 5,3.7 1,3 0,2 0,0 6,0", ['3'] = "0,7 5,7 6,6 6,4.4 5,3.6 1.6,3.6;5,3.6 6,2.8 6,1 5,0 0,0", ['4'] = "4.6,0 4.6,7 0,2 6,2", ['5'] = "6,7 0,7 0,4 5,4 6,3 6,1 5,0 0,0",
    ['6'] = "6,7 1,7 0,6 0,1 1,0 5,0 6,1 6,3 5,3.9 0,3.9", ['7'] = "0,7 6,7 2.4,0", ['8'] = "1,3.7 0,4.6 0,6 1,7 5,7 6,6 6,4.6 5,3.7 1,3.7 0,2.7 0,1 1,0 5,0 6,1 6,2.7 5,3.7", ['9'] = "0,0 5,0 6,1 6,6 5,7 1,7 0,6 0,4.2 1,3.3 6,3.3",
    ['.'] = "3,0 3,0", [','] = "3.2,0.2 2.4,-1.2", ['!'] = "3,7 3,2.4;3,0 3,0", ['?'] = "0,6 1,7 5,7 6,6 6,4.8 3,3.2 3,2.4;3,0 3,0", ['-'] = "1,3.4 5,3.4", ['\''] = "3,7 2.6,5.6", [':'] = "3,1.2 3,1.2;3,5 3,5", ['('] = "4.4,7.4 2.6,5.6 2.6,1.4 4.4,-0.4", [')'] = "1.6,7.4 3.4,5.6 3.4,1.4 1.6,-0.4", ['+'] = "3,1 3,6;0.5,3.5 5.5,3.5", ['*'] = "3,5 3,5", ['/'] = "0.6,0 5.4,7", ['&'] = "6,0 1.4,5 1.4,6.2 2.2,7 3.6,7 4.2,6.2 4.2,5 0,2.4 0,1 1,0 3.6,0 6,2.8",
};
// How far a place is from a letter's strokes: square at their ends
double Far(char c, double x, double y)
{
    var best = 99.0; if (!strokes.TryGetValue(c, out var all)) return best;
    foreach (var s in all.Split(';')) { var p = s.Split(' ').Select(q => q.Split(',').Select(v => double.Parse(v, System.Globalization.CultureInfo.InvariantCulture)).ToArray()).ToArray(); for (var i = 0; i + 1 < p.Length; i++) { double dx = p[i + 1][0] - p[i][0], dy = p[i + 1][1] - p[i][1], l = dx * dx + dy * dy, t = l == 0 ? 0 : Math.Clamp(((x - p[i][0]) * dx + (y - p[i][1]) * dy) / l, 0, 1), ex = x - p[i][0] - dx * t, ey = y - p[i][1] - dy * t; best = Math.Min(best, l == 0 || dx == 0 || dy == 0 ? Math.Max(Math.Abs(ex), Math.Abs(ey)) : Math.Sqrt(ex * ex + ey * ey)); } }
    return best;
}
// A letter's pixel: 0 nothing, 1 round it, 2 lit, 3 itself, 4 in shade. unit: pixels to a step of the strokes, thick: half a stroke, pixels
int Pixel(Func<double, double, double> far, double x, double y, double thick, double edge, double bevel)
{
    var d = far(x, y); if (d > thick + edge) return 0; if (d > thick) return 1; if (d < thick - bevel) return 3;
    double gx = far(x + 0.5, y) - far(x - 0.5, y), gy = far(x, y + 0.5) - far(x, y - 0.5); return gy * 1.2 - gx > 0 ? 2 : 4;      // (the light is up to the left)
}
var font = new byte[64 * 1024];
for (var c = 1; c < 64; c++) for (var y = 0; y < 32; y++) for (var x = 0; x < 32; x++) { var ch = (char)(32 + c); double F(double u, double v) => 3.35 * Far(ch, (u - 5.6) / 3.35, (27.2 - v) / 3.35); var tile = y / 16 * 2 + x / 16; font[c * 1024 + tile * 256 + y % 16 * 16 + x % 16] = (byte)Pixel(F, x + 0.5, y + 0.5, 3.3, 1.5, 1.35); }
Write("font.bin", font);

var logo = new byte[LogoH * Stride]; { const string words = "ACID BOX"; const double unit = 4.4; var at = new List<(char C, double X)>(); var x0 = 0.0; foreach (var c in words) { if (c != ' ') at.Add((c, x0 + (c == 'I' ? -3 * unit + 5.4 : 0))); x0 += c == ' ' ? 12 : c == 'I' ? 19 : 6 * unit + 12; } x0 -= 12; var left = (Stride - x0) / 2; double F(double u, double v) => at.Min(l => unit * Far(l.C, (u - left - l.X) / unit, (52 - v) / unit)); Parallel.For(0, LogoH, y => { for (var x = 0; x < Stride; x++) { var p = Pixel(F, x + 0.5, y + 0.5, 5.4, 1.9, 1.9); logo[y * Stride + x] = p > 0 ? (byte)(p == 3 ? 16 : p == 1 ? 17 : p == 2 ? 18 : 19) : (byte)(F(x - 3.5, y - 4.5) < 6.8 ? 20 : 0); } }); }
Write("logo.bin", logo);

// ── The pillar: which of its four sides is seen where, and how it is lit there ──
var twist = new byte[Twists * Stride];
for (var t = 0; t < Twists; t++) { var a = t * Math.PI / 2 / Twists; const double r = 62; for (var side = 0; side < 4; side++) { double b = a + side * Math.PI / 2, x1 = r * Math.Sin(b - Math.PI / 4), x2 = r * Math.Sin(b + Math.PI / 4); if (x2 <= x1) continue; var lit = Math.Clamp(0.16 + 0.84 * Math.Pow(Math.Max(0, Math.Cos(b - 0.35)), 1.1), 0, 1); for (var x = (int)Math.Ceiling(Stride / 2.0 + x1 - 0.5); x < Stride / 2.0 + x2 - 0.5; x++) { var u = (x + 0.5 - Stride / 2.0 - x1) / (x2 - x1); var edge = u < 0.05 || u > 0.95; var stripe = (int)(u * 6) % 2 == 0; twist[t * Stride + x] = (byte)(128 + (side % 2) * 32 + (stripe ? 0 : 16) + Math.Clamp((int)(lit * 15.9 * (edge ? 1.25 : 1)), 0, 15)); } } }
Write("twist.bin", twist);

// ── Balls ──
var balls = new List<byte>();
for (var hue = 0; hue < 8; hue++) for (var y = 0; y < Ball; y++) for (var x = 0; x < Ball; x++)
{
    double r = Ball / 2.0 - 0.4, nx = (x + 0.5 - Ball / 2.0) / r, ny = (y + 0.5 - Ball / 2.0) / r, q = nx * nx + ny * ny; if (q > 1) { balls.Add(0); continue; } var nz = Math.Sqrt(1 - q);
    var light = Math.Max(0, -0.50 * nx - 0.62 * ny + 0.60 * nz); var spec = Math.Pow(Math.Max(0, -0.42 * nx - 0.52 * ny + 0.74 * nz), 26); var back = Math.Max(0, 0.6 * nx + 0.7 * ny - 0.35) * 0.35; var v = 0.10 + 0.72 * light + 0.75 * spec + back; if (q > 0.90) v *= 0.55;
    balls.Add((byte)(64 + hue * 8 + Math.Clamp((int)(v * 8), 0, 7)));
}
Write("balls.bin", balls);

// ── What the balls make ──
var shapes = new List<(double X, double Y, double Z)[]>();
shapes.Add([.. Enumerable.Range(0, 64).Select(i => ((i % 4 - 1.5) * 52, (i / 4 % 4 - 1.5) * 52, (i / 16 - 1.5) * 52.0))]);                                            // a cube
shapes.Add([.. Enumerable.Range(0, 64).Select(i => { var y = 1 - (i + 0.5) / 32; var a = i * 2.399963; var r = Math.Sqrt(1 - y * y); return (r * Math.Cos(a) * 104, y * 104, r * Math.Sin(a) * 104); })]);          // a globe
shapes.Add([.. Enumerable.Range(0, 64).Select(i => { var t = i / 2 / 31.0; var a = t * Math.PI * 3.4 + i % 2 * Math.PI; return (Math.Cos(a) * 62, (t - 0.5) * 236, Math.Sin(a) * 62); })]);                       // two that wind about each other
shapes.Add([.. Enumerable.Range(0, 64).Select(i => { double a = i % 16 * Math.PI / 8, b = i / 16 * Math.PI / 2 + i % 16 * Math.PI / 16; var r = 84 + 34 * Math.Cos(b); return (Math.Cos(a) * r, Math.Sin(a) * r, 34 * Math.Sin(b)); })]);  // a ring
{ var face = new List<(double, double, double)>(); for (var i = 0; i < 34; i++) { var a = i * Math.PI / 17; face.Add((Math.Cos(a) * 112, Math.Sin(a) * 112, 0)); } for (var i = 0; i < 16; i++) { var a = Math.PI * (0.14 + 0.72 * i / 15); face.Add((Math.Cos(a) * 70, Math.Sin(a) * 70, 14)); } foreach (var s in new[] { -1, 1 }) for (var i = 0; i < 7; i++) { var a = i * Math.PI * 2 / 6; face.Add((s * 38 + (i == 6 ? 0 : Math.Cos(a) * 9), -36 + (i == 6 ? 0 : Math.Sin(a) * 19), 14)); } shapes.Add([.. face]); }    // the smile
shapes.Add([.. Enumerable.Range(0, 64).Select(i => { double x = i % 8 - 3.5, z = i / 8 - 3.5; return (x * 30, 34 * Math.Cos(Math.Sqrt(x * x + z * z) * 1.25), z * 30.0); })]);                                      // a wave on a pond
Write("shapes.bin", shapes.SelectMany(s => s.SelectMany(p => (byte[])[.. Word((int)Math.Round(p.X)), .. Word((int)Math.Round(p.Y)), .. Word((int)Math.Round(p.Z))])));

// ── Colours ──
(double R, double G, double B)[] tones = [(1, 0.16, 0.22), (1, 0.55, 0.08), (1, 0.92, 0.16), (0.30, 1, 0.24), (0.12, 0.90, 1), (0.24, 0.40, 1), (0.86, 0.26, 1), (0.80, 0.86, 1)];
Write("bars.bin", from tone in tones from strength in Enumerable.Range(0, 8) from line in Enumerable.Range(0, BarH) let v = 1 - Math.Abs(line - 8) / 8.6 let k = (0.36 + 0.64 * strength / 7) * Math.Pow(v, 1.15) let w = Math.Pow(v, 7) * (0.35 + 0.5 * strength / 7) from b in Long(Rgb(tone.R * k + w, tone.G * k + w, tone.B * k + w)) select b);
Write("ground.bin", from step in Enumerable.Range(0, 16) from y in Enumerable.Range(0, 240) let m = step / 15.0 let t = y / 239.0 let club = (R: 0.045 + 0.05 * t, G: 0.012, B: 0.075 + 0.075 * t) let sea = (R: 0.02 + 0.04 * t, G: 0.05 + 0.32 * t * t, B: 0.17 + 0.42 * t) from b in Long(Rgb(club.R + (sea.R - club.R) * m, club.G + (sea.G - club.G) * m, club.B + (sea.B - club.B) * m)) select b);
Write("rainbow.bin", Enumerable.Range(0, 256).SelectMany(i => { var (r, g, b) = Hue(i / 256.0, 0.72); return Long(Rgb(r, g, b)); }));
Write("steel.bin", Enumerable.Range(0, 256).SelectMany(i => { var t = i / 256.0; var shine = Math.Exp(-Math.Pow((t - 0.42) * 15, 2)); var y = t < 0.5 ? (R: 0.55 + 0.45 * t * 2, G: 0.95, B: 0.10 + 0.5 * t) : (R: 0.10 + 0.95 * (t - 0.5), G: 0.42 + 0.9 * (t - 0.5), B: 0.10); return Long(Rgb(y.R + shine, y.G + shine, y.B + shine)); }));
{
    var pal = new uint[256]; pal[1] = Rgb(0.02, 0, 0.06); pal[2] = Rgb(1, 1, 1); pal[3] = Rgb(1, 0.8, 0.2); pal[4] = Rgb(0.25, 0.12, 0.35); pal[16] = Rgb(0.8, 1, 0.2); pal[17] = Rgb(0.02, 0.03, 0.05); pal[18] = Rgb(1, 1, 0.88); pal[19] = Rgb(0.10, 0.28, 0.08); pal[20] = Rgb(0, 0, 0.02);
    for (var h = 0; h < 8; h++) for (var v = 0; v < 8; v++) { var (r, g, b) = tones[h]; var k = 0.10 + 0.90 * v / 6.0; var w = v == 7 ? 0.75 : v == 6 ? 0.28 : 0; pal[64 + h * 8 + v] = Rgb(r * Math.Min(1, k) + w, g * Math.Min(1, k) + w, b * Math.Min(1, k) + w); }
    (double, double, double)[] sides = [(1, 0.50, 0.10), (0.95, 0.92, 0.85), (0.95, 0.16, 0.16), (1, 0.84, 0.20)]; for (var s = 0; s < 4; s++) for (var v = 0; v < 16; v++) { var (r, g, b) = sides[s]; var k = 0.05 + 0.95 * v / 15.0; pal[128 + s * 16 + v] = Rgb(r * k, g * k, b * k); }       // (the 808's colours)
    Write("palette.bin", pal.SelectMany(Long));
    if (args.Length > 0) Preview(args[0], pal);
}
Write("sine.bin", Enumerable.Range(0, 256).SelectMany(i => Word((int)Math.Round(256 * Math.Sin(i * Math.PI / 128)))));
File.WriteAllText(Path.Combine(output, "assets.i"), $"; Made by tools/assets/examples/asm/acidbox/make_graphics.cs\nSTRIDE          equ     {Stride}\nMARGIN          equ     {Margin}\nLOGO_H          equ     {LogoH}\nTWISTS          equ     {Twists}\nBALL            equ     {Ball}\nBARS            equ     {Bars}\nBAR_H           equ     {BarH}\nSHAPES          equ     {shapes.Count}\n");
Console.WriteLine("written");

void Preview(string path, uint[] pal)
{
    const int w = 480, h = 420; var px = new byte[w * h * 3]; void Put(int x, int y, int c, int line) { if (c == 0) return; var v = c == 3 ? 0xFF000000 | Bright(line * 5) : c == 16 ? 0xFF000000 | Green(line) : pal[c]; px[3 * (y * w + x)] = (byte)(v >> 16); px[3 * (y * w + x) + 1] = (byte)(v >> 8); px[3 * (y * w + x) + 2] = (byte)v; } uint Bright(int i) { var (r, g, b) = Hue(i % 256 / 256.0, 0.72); return Rgb(r, g, b); } uint Green(int y) => Rgb(0.6 + y / 200.0, 1 - y / 120.0, 0.2);
    for (var i = 0; i < w * h; i++) { px[3 * i] = 30; px[3 * i + 1] = 14; px[3 * i + 2] = 44; }
    for (var y = 0; y < LogoH; y++) for (var x = 0; x < Stride; x++) Put(x, y, logo[y * Stride + x], y);
    var text = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?-':()+*/&"; for (var i = 0; i < text.Length; i++) for (var y = 0; y < 32; y++) for (var x = 0; x < 32; x++) Put(i % 15 * 32 + x, 76 + i / 15 * 34 + y, font[(text[i] - 32) * 1024 + (y / 16 * 2 + x / 16) * 256 + y % 16 * 16 + x % 16], y);
    for (var y = 0; y < 128; y++) for (var x = 170; x < 310; x++) Put(x - 160, 218 + y, twist[(y + (int)(30 * Math.Sin(y * 0.05)) + 128) % 128 * Stride + x], y);
    for (var i = 0; i < 8; i++) for (var y = 0; y < Ball; y++) for (var x = 0; x < Ball; x++) Put(170 + i * 28 + x, 220 + y, balls[(i * Ball + y) * Ball + x], y);
    for (var s = 0; s < shapes.Count; s++) foreach (var p in shapes[s]) { int x = 200 + s % 6 * 46 + (int)(p.X * 0.16), y = 290 + (int)(p.Y * 0.16); Put(x, y, 71, 0); Put(x + 1, y, 71, 0); }
    var raw = new byte[h * (w * 3 + 1)]; for (var y = 0; y < h; y++) Array.Copy(px, y * w * 3, raw, y * (w * 3 + 1) + 1, w * 3); using var ms = new MemoryStream(); using (var z = new ZLibStream(ms, CompressionLevel.Optimal, true)) z.Write(raw); using var f = File.Create(path); f.Write([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]);
    void Chunk(string t, byte[] d) { var b = Encoding.ASCII.GetBytes(t).Concat(d).ToArray(); f.Write(Long((uint)d.Length)); f.Write(b); var c = 0xFFFFFFFFu; foreach (var q in b) { c ^= q; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1; } f.Write(Long(~c)); } Chunk("IHDR", [.. Long(w), .. Long(h), 8, 2, 0, 0, 0]); Chunk("IDAT", ms.ToArray()); Chunk("IEND", []);
}
