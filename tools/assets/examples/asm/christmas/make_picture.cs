#:package SkiaSharp@3.119.4
#:package SkiaSharp.NativeAssets.Linux@3.119.4
// Paints the Christmas demo's picture, a red cottage in the snow, and what moves in it:
//   dotnet run tools/assets/examples/asm/christmas/make_picture.cs
//
//   picture.bin   640 × 360, three bytes a pixel (red, green, blue): all that stands still
//   bulbs.bin     the lights on the house and the tree: x.w, y.w, which of four strings.w, colour.w; −1 ends it
//   places.i      where the chimney, the tree's star and the candles are
//   preview.png   the picture with its lights on (not used by the demo)
using SkiaSharp;

const int W = 640, H = 360, Down24 = 24, Z = 4;                       // painted four times as large, and made smaller
var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", "..", "..", "..", "..", ".."));
var to = Path.Combine(root, "HD", "examples", "asm", "christmas");
Directory.CreateDirectory(to);
var rnd = new Random(24);
double R(double a, double b) => a + rnd.NextDouble() * (b - a);
SKColor C(int r, int g, int b, int a = 255) => new((byte)r, (byte)g, (byte)b, (byte)a);
SKColor Mix(SKColor a, SKColor b, double f) => C((int)(a.Red + (b.Red - a.Red) * f), (int)(a.Green + (b.Green - a.Green) * f), (int)(a.Blue + (b.Blue - a.Blue) * f), (int)(a.Alpha + (b.Alpha - a.Alpha) * f));
SKPoint P(double x, double y) => new((float)x, (float)y);

var info = new SKImageInfo(W * Z, H * Z, SKColorType.Rgba8888, SKAlphaType.Premul);
using var surface = SKSurface.Create(info);
var c = surface.Canvas;
c.Scale(Z);
var bulbs = new List<(double X, double Y, int String, int Colour)>();

SKPaint Fill(SKColor colour) => new() { Color = colour, IsAntialias = true };
SKPaint Line(SKColor colour, double w) => new() { Color = colour, IsAntialias = true, Style = SKPaintStyle.Stroke, StrokeWidth = (float)w, StrokeCap = SKStrokeCap.Round, StrokeJoin = SKStrokeJoin.Round };
SKPaint Down(double y0, double y1, params (double At, SKColor Colour)[] stops) => new()
{
    IsAntialias = true,
    Shader = SKShader.CreateLinearGradient(P(0, y0), P(0, y1), stops.Select(s => s.Colour).ToArray(), stops.Select(s => (float)s.At).ToArray(), SKShaderTileMode.Clamp)
};
SKPath Poly(params double[] xy)
{
    var p = new SKPath();
    p.MoveTo(P(xy[0], xy[1]));
    for (var i = 2; i < xy.Length; i += 2) p.LineTo(P(xy[i], xy[i + 1]));
    p.Close();
    return p;
}
void Blurred(SKPaint paint, double r) => paint.MaskFilter = SKMaskFilter.CreateBlur(SKBlurStyle.Normal, (float)r);
void Glow(double x, double y, double r, SKColor colour, SKBlendMode mode = SKBlendMode.Plus)
{
    using var p = new SKPaint { IsAntialias = true, BlendMode = mode };
    p.Shader = SKShader.CreateRadialGradient(P(x, y), (float)r, [colour, colour.WithAlpha((byte)(colour.Alpha * .42)), colour.WithAlpha((byte)(colour.Alpha * .12)), colour.WithAlpha(0)], [0f, .3f, .62f, 1f], SKShaderTileMode.Clamp);
    c.DrawCircle(P(x, y), (float)r, p);
}
double Hill(double x, params (double Size, double Wave, double At)[] waves) => waves.Sum(w => w.Size * Math.Sin(x / w.Wave + w.At));
SKPath Land(Func<double, double> top)
{
    var p = new SKPath();
    p.MoveTo(P(-5, H + 5));
    for (double x = -5; x <= W + 5; x += 1) p.LineTo(P(x, top(x)));
    p.LineTo(P(W + 5, H + 5));
    p.Close();
    return p;
}

// ── The sky ──────────────────────────────────────────────────────────
using (var sky = Down(0, 274, (0, C(5, 9, 30)), (.36, C(15, 27, 68)), (.62, C(40, 54, 108)), (.82, C(92, 86, 138)), (1, C(172, 128, 150)))) c.DrawRect(0, 0, W, H, sky);
for (var i = 0; i < 260; i++)
{
    double x = R(0, W), y = Math.Pow(rnd.NextDouble(), 1.4) * 190, s = Math.Pow(rnd.NextDouble(), 3) * .75 + .28;
    using var p = Fill(C(235, 240, 255, (int)((1 - y / 215) * R(80, 255))));
    c.DrawCircle(P(x, y), (float)s, p);
}
Glow(74, 64, 92, C(150, 170, 230, 90)); Glow(74, 64, 46, C(210, 215, 240, 110));
using (var moon = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(67, 57), 40, [C(255, 252, 238), C(246, 238, 214), C(214, 208, 204)], [0f, .6f, 1f], SKShaderTileMode.Clamp) }) c.DrawCircle(P(74, 64), 24, moon);
foreach (var (x, y, r) in new[] { (66.0, 56.0, 5.0), (80, 70, 6.5), (70, 74, 3.2), (84, 55, 3), (61, 67, 2.4), (76, 47, 2) }) { using var p = Fill(C(196, 190, 184, 90)); Blurred(p, 1.1); c.DrawCircle(P(x, y), (float)r, p); }
foreach (var (x, y, w, a) in new[] { (120.0, 96.0, 150.0, 34), (30, 104, 110, 40), (520, 118, 190, 30), (330, 150, 240, 26), (610, 60, 120, 20) })
{
    using var p = Fill(C(190, 190, 225, a)); Blurred(p, 7);
    for (var i = 0; i < 5; i++) c.DrawOval(P(x + R(-w / 2, w / 2), y + R(-4, 4)), new SKSize((float)(w * R(.2, .45)), (float)R(3, 7)), p);
}

c.Translate(0, Down24);                                   // (all the land a little lower, so that there is room for the words)

// ── Mountains, and the forest far off ────────────────────────────────
double far(double x) => 196 + Hill(x, (13, 62, .4), (7, 27, 2.1), (3.2, 11, 1), (1.4, 4.7, 0));
using (var p = Down(172, 236, (0, C(104, 116, 172)), (.5, C(84, 92, 148)), (1, C(150, 130, 165)))) c.DrawPath(Land(far), p);
for (double x = -4; x < W; x += 1.3)                      // snow on the sides that face the moon
{
    var slope = far(x + 2) - far(x - 2);
    if (slope > .1) continue;
    using var p = Line(C(214, 220, 245, (int)Math.Clamp(-slope * 60, 0, 120)), 1); c.DrawLine(P(x, far(x)), P(x + R(-2, 3), far(x) + R(5, 17)), p);
}
void Spruce(double x, double foot, double h, SKColor dark, SKColor lit, SKColor snow, double much, Random r)
{
    // rows of boughs from the ground up, each hanging in points, snow on what faces up
    var w = h * .235;
    using (var trunk = Fill(Mix(dark, C(40, 24, 20), .5))) c.DrawRect((float)(x - h * .02), (float)(foot - h * .09), (float)(h * .04), (float)(h * .1), trunk);
    var rows = Math.Max(5, (int)(h / 7.5));
    for (var i = 0; i < rows; i++)
    {
        double t = i / (double)rows, y1 = foot - h * (.05 + t * .82), half = w * Math.Pow(1 - t, .82) + h * .012, y0 = y1 - h * (.24 - .1 * t);
        var p = new SKPath(); p.MoveTo(P(x, y0));
        p.QuadTo(P(x + half * .28, (y0 + y1) / 2), P(x + half, y1 + half * .12));
        var points = 4 + (int)(half / 3.2);
        for (var k = 1; k <= points; k++)
        {
            double a = x + half - 2 * half * k / points, sag = Math.Sqrt(Math.Max(0, 1 - Math.Pow((a - x) / half, 2)));
            p.LineTo(P(a + half / points, y1 - h * .012 + sag * half * .13 + r.NextDouble() * h * .006));
            p.LineTo(P(a, y1 + half * .12 + sag * half * .14 + r.NextDouble() * h * .012));
        }
        p.QuadTo(P(x - half * .28, (y0 + y1) / 2), P(x, y0)); p.Close();
        using (var fill = new SKPaint { IsAntialias = true, Shader = SKShader.CreateLinearGradient(P(x - half, y0), P(x + half, y1), [Mix(lit, dark, t * .2), dark, Mix(dark, C(0, 0, 10), .35)], [0f, .55f, 1f], SKShaderTileMode.Clamp) }) c.DrawPath(p, fill);
        for (var k = 0; k < points * 2; k++)
        {
            if (r.NextDouble() > much) continue;
            double u = r.NextDouble() * 2 - 1, v = .35 + r.NextDouble() * .62, sx = x + u * half * v, sy = y0 + (y1 - y0) * v + Math.Abs(u) * half * .1;
            using var s = Fill(Mix(snow, dark, .12 + .3 * (u + 1) / 2)); c.DrawOval(P(sx, sy), new SKSize((float)(half * (.1 + .13 * r.NextDouble())), (float)(h * .0085 + .25)), s);
        }
    }
    using var top = Fill(snow); c.DrawOval(P(x, foot - h * .945), new SKSize((float)(h * .011 + .2), (float)(h * .026)), top);
}
void Forest(Func<double, double> foot, int n, double h0, double h1, SKColor dark, SKColor lit, SKColor snow, double much)
{
    foreach (var x in Enumerable.Range(0, n).Select(_ => R(-10, W + 10)).OrderBy(_ => rnd.Next())) Spruce(x, foot(x) + 3, R(h0, h1), dark, lit, snow, much, rnd);
}
double back(double x) => 222 + Hill(x, (6, 90, 1), (3, 37, 0));
Forest(back, 150, 16, 34, C(52, 62, 108), C(78, 90, 140), C(150, 160, 205), .5);
using (var mist = Down(190, 240, (0, C(150, 140, 185, 0)), (1, C(178, 160, 190, 150)))) c.DrawRect(0, 185, W, 60, mist);
using (var p = Down(214, 262, (0, C(170, 176, 218)), (1, C(118, 134, 190)))) c.DrawPath(Land(back), p);
double mid(double x) => 238 + Hill(x, (7, 120, 2.6), (3, 41, 1)) - 6 * Math.Exp(-Math.Pow((x - 560) / 90, 2));
Forest(x => mid(x) - 3, 74, 34, 74, C(22, 34, 66), C(44, 62, 104), C(166, 178, 222), .62);
using (var p = Down(226, 300, (0, C(186, 194, 234)), (.4, C(140, 156, 210)), (1, C(104, 122, 182)))) c.DrawPath(Land(mid), p);
Spruce(612, 262, 122, C(16, 28, 52), C(36, 56, 90), C(176, 188, 230), .66, rnd); Spruce(584, 258, 96, C(18, 30, 56), C(38, 58, 94), C(176, 188, 230), .66, rnd);
Spruce(26, 268, 118, C(16, 28, 52), C(40, 60, 96), C(182, 194, 234), .66, rnd); Spruce(66, 262, 84, C(18, 30, 56), C(42, 62, 98), C(182, 194, 234), .66, rnd);

// ── The ground the house stands on ───────────────────────────────────
double near(double x) => 268 + Hill(x, (5, 110, .3), (2, 47, 2)) + 8 * Math.Pow((x - 330) / 330, 2);
using (var p = Down(262, 362, (0, C(206, 214, 246)), (.3, C(164, 178, 226)), (.7, C(118, 136, 194)), (1, C(66, 82, 142)))) c.DrawPath(Land(near), p);
for (var i = 0; i < 26; i++)                              // the wind's soft folds in it
{
    double x = R(-20, W), y = R(284, 352), w = R(50, 170);
    using var p = Line(i % 2 == 0 ? C(226, 232, 255, 46) : C(60, 76, 140, 44), R(1.5, 5)); Blurred(p, 2.2);
    var q = new SKPath(); q.MoveTo(P(x, y)); q.QuadTo(P(x + w / 2, y - R(3, 9)), P(x + w, y + R(-2, 3))); c.DrawPath(q, p);
}

// ── The cottage: its gable to the left, its long side to us ──────────
SKColor red = C(158, 42, 34), redDark = C(104, 28, 32), white = C(238, 236, 244), whiteShade = C(170, 174, 208);
using (var p = Fill(C(40, 52, 108, 120))) { Blurred(p, 6); c.DrawPath(Poly(318, 292, 396, 306, 590, 296, 640, 304, 640, 312, 400, 316, 310, 300), p); }
using (var p = Down(160, 296, (0, Mix(redDark, C(60, 20, 40), .3)), (1, redDark))) c.DrawPath(Poly(330, 287, 396, 297, 396, 209, 362, 160, 330, 207), p);
using (var p = Down(205, 296, (0, Mix(red, C(80, 20, 30), .35)), (.35, red), (1, Mix(red, C(210, 90, 50), .18)))) c.DrawPath(Poly(396, 297, 570, 287, 570, 205, 396, 209), p);
for (double x = 335; x < 396; x += 4.7) { using var p = Line(C(50, 12, 22, 120), .55); var t = (x - 330) / 66; var up = x < 362 ? 207 + (160 - 207) * (x - 330) / 32 : 160 + (209 - 160) * (x - 362) / 34; c.DrawLine(P(x, up), P(x, 287 + 10 * t), p); }
for (double x = 401; x < 570; x += 5.2) { using var p = Line(C(74, 14, 18, 130), .6); var t = (x - 396) / 174; c.DrawLine(P(x, 209 - 4 * t), P(x, 297 - 10 * t), p); using var q = Line(C(230, 110, 80, 40), .5); c.DrawLine(P(x + 1, 209 - 4 * t), P(x + 1, 297 - 10 * t), q); }
using (var p = Fill(C(92, 96, 122))) { c.DrawPath(Poly(330, 283, 396, 292.5, 570, 283, 570, 288, 396, 298.5, 330, 288.5), p); }
void Board(params double[] xy) { using var p = Down(200, 296, (0, whiteShade), (1, white)); c.DrawPath(Poly(xy), p); }
Board(330, 207, 333.4, 203, 333.4, 284, 330, 283.4); Board(392.4, 206, 396, 209, 396, 293, 392.4, 292.4); Board(396, 209, 400.6, 209, 400.6, 292.4, 396, 293); Board(565.6, 206, 570, 205, 570, 283.2, 565.6, 283.4);

void Window(double x, double y, double w, double h, double lean, string kind)
{
    // lean: how much its right side is lower than its left
    SKPath Box(double g) => Poly(x - g, y - g, x + w + g, y - g + lean, x + w + g, y + h + g + lean, x - g, y + h + g);
    Glow(x + w / 2, y + h / 2, w * 1.7, C(255, 170, 70, 84));
    using (var p = Fill(white)) c.DrawPath(Box(2.6), p);
    using (var p = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(x + w * .5, y + h * .72), (float)(h * .95), [C(255, 246, 190), C(255, 212, 112), C(244, 150, 62)], [0f, .45f, 1f], SKShaderTileMode.Clamp) }) c.DrawPath(Box(0), p);
    c.Save(); c.ClipPath(Box(0), antialias: true);
    using (var cur = Fill(C(255, 250, 240, 200)))         // curtains
    {
        var a = new SKPath(); a.MoveTo(P(x, y)); a.LineTo(P(x + w * .46, y)); a.QuadTo(P(x + w * .2, y + h * .22), P(x + w * .12, y + h * .7)); a.LineTo(P(x, y + h * .8)); a.Close(); c.DrawPath(a, cur);
        var b = new SKPath(); b.MoveTo(P(x + w, y)); b.LineTo(P(x + w * .54, y)); b.QuadTo(P(x + w * .8, y + h * .22), P(x + w * .88, y + h * .7)); b.LineTo(P(x + w, y + h * .8)); b.Close(); c.DrawPath(b, cur);
        using var hem = Line(C(196, 40, 44, 200), .8); c.DrawLine(P(x, y + h * .06), P(x + w, y + h * .06 + lean), hem);
    }
    if (kind == "candles")                                // an arch of seven electric candles, as in every Swedish window
    {
        for (var i = 0; i < 7; i++)
        {
            double t = (i - 3) / 3.0, cx = x + w * (.5 + t * .33), top = y + h * (.62 - .26 * (1 - Math.Abs(t))) + lean * .5;
            using var stick = Line(C(120, 60, 30), 1.1); c.DrawLine(P(cx, top + 2), P(cx, y + h * .95 + lean * .5), stick);
            Glow(cx, top, 3.4, C(255, 240, 180, 230)); using var f = Fill(C(255, 255, 236)); c.DrawOval(P(cx, top), new SKSize(.75f, 1.35f), f);
        }
        using var bar = Line(C(110, 50, 26), 1.6); c.DrawLine(P(x + w * .1, y + h * .95), P(x + w * .9, y + h * .95 + lean), bar);
        using var arch = Line(C(110, 50, 26), .9); var ar = new SKPath(); ar.MoveTo(P(x + w * .15, y + h * .92)); ar.LineTo(P(x + w * .5, y + h * .55 + lean * .5)); ar.LineTo(P(x + w * .85, y + h * .92 + lean)); c.DrawPath(ar, arch);
    }
    if (kind == "star") Star(x + w / 2, y + h * .5, h * .36, C(236, 70, 40), C(255, 214, 120));
    if (kind == "cat")
    {
        using var k = Fill(C(38, 22, 30)); double bx = x + w * .3, by = y + h + lean * .3;
        c.DrawOval(P(bx, by - 3.2), new SKSize(3.1f, 4.4f), k); c.DrawCircle(P(bx + .3, by - 8.6), 2.3f, k);
        c.DrawPath(Poly(bx - 1.8, by - 9.6, bx - 1.5, by - 12.8, bx + .1, by - 10.4), k); c.DrawPath(Poly(bx + .5, by - 10.4, bx + 2.2, by - 12.8, bx + 2.4, by - 9.4), k);
        using var tail = Line(C(38, 22, 30), 1.2); var q = new SKPath(); q.MoveTo(P(bx + 2.6, by - 1)); q.QuadTo(P(bx + 7, by - .6), P(bx + 7, by - 4)); c.DrawPath(q, tail);
    }
    c.Restore();
    using (var bar = Line(white, 1.15)) { c.DrawLine(P(x + w / 2, y), P(x + w / 2, y + h + lean), bar); c.DrawLine(P(x, y + h * .36), P(x + w, y + h * .36 + lean), bar); }
    using (var snow = Fill(C(240, 244, 255))) { var q = new SKPath(); q.MoveTo(P(x - 3.4, y + h + 3)); q.QuadTo(P(x + w * .3, y + h - .6 + lean * .3), P(x + w * .6, y + h + 1.2 + lean * .6)); q.QuadTo(P(x + w * .85, y + h - 1 + lean), P(x + w + 3.4, y + h + 3 + lean)); q.LineTo(P(x + w + 3, y + h + 4.6 + lean)); q.LineTo(P(x - 3, y + h + 4.6)); q.Close(); c.DrawPath(q, snow); }
}
void Star(double x, double y, double r, SKColor edge, SKColor inside)
{
    var p = new SKPath();
    for (var i = 0; i < 14; i++) { double a = Math.PI * i / 7 - Math.PI / 2, q = i % 2 == 0 ? r : r * .46; if (i == 0) p.MoveTo(P(x + q * Math.Cos(a), y + q * Math.Sin(a))); else p.LineTo(P(x + q * Math.Cos(a), y + q * Math.Sin(a))); }
    p.Close();
    Glow(x, y, r * 2.4, C(255, 150, 60, 170));
    using var f = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(x, y), (float)r, [inside, edge], [0f, 1f], SKShaderTileMode.Clamp) }; c.DrawPath(p, f);
}
Window(349, 226, 24, 30, 4, "star");
using (var p = Fill(white)) c.DrawCircle(P(362.5, 190), 7.6f, p);
using (var p = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(362.5, 191), 6, [C(255, 236, 160), C(246, 170, 80)], [0f, 1f], SKShaderTileMode.Clamp) }) c.DrawCircle(P(362.5, 190), 5.6f, p);
using (var p = Line(white, 1)) { c.DrawLine(P(362.5, 184.5), P(362.5, 195.5), p); c.DrawLine(P(357, 190), P(368, 190), p); }
Window(417, 226, 28, 33, -1.6, "candles"); Window(520, 222, 28, 33, -1.6, "cat");

// the door, a wreath on it, a lamp and a step
using (var p = Fill(white)) c.DrawPath(Poly(467, 223, 493, 221.6, 493, 290, 467, 291.4), p);
using (var p = Down(225, 290, (0, C(24, 74, 66)), (1, C(34, 102, 84)))) c.DrawPath(Poly(470, 226, 490, 225, 490, 289, 470, 290), p);
using (var p = Line(C(14, 48, 46), .8)) foreach (var x in new[] { 475.0, 480, 485 }) c.DrawLine(P(x, 226), P(x, 289), p);
for (var i = 0; i < 90; i++) { double a = R(0, 6.283), r = 5.4 + R(-1.4, 1.4); using var p = Line(Mix(C(26, 92, 44), C(96, 166, 78), rnd.NextDouble()), .9); c.DrawLine(P(480 + r * Math.Cos(a), 241 + r * Math.Sin(a)), P(480 + r * Math.Cos(a) + R(-1.6, 1.6), 241 + r * Math.Sin(a) + R(-1.6, 1.6)), p); }
for (var i = 0; i < 7; i++) { double a = i * .9; using var p = Fill(C(220, 34, 38)); c.DrawCircle(P(480 + 5.4 * Math.Cos(a), 241 + 5.4 * Math.Sin(a)), 1f, p); }
using (var p = Fill(C(214, 30, 40))) { c.DrawPath(Poly(480, 246.4, 475.6, 243.8, 475.8, 249), p); c.DrawPath(Poly(480, 246.4, 484.4, 243.8, 484.2, 249), p); c.DrawPath(Poly(479.4, 246.4, 477.6, 253, 480, 251.6), p); c.DrawPath(Poly(480.6, 246.4, 482.6, 253, 480.2, 251.6), p); }
using (var p = Fill(C(228, 190, 90))) c.DrawCircle(P(487.6, 262), 1.1f, p);
using (var p = Fill(C(196, 204, 236))) c.DrawPath(Poly(462, 291, 498, 289, 501, 296, 460, 298), p);
using (var p = Fill(C(236, 242, 255))) { var q = new SKPath(); q.MoveTo(P(460, 292)); q.QuadTo(P(480, 286.6), P(500, 290)); q.LineTo(P(501, 292.6)); q.QuadTo(P(480, 290.6), P(460, 295)); q.Close(); c.DrawPath(q, p); }
using (var p = Line(C(30, 26, 40), 1.1)) c.DrawLine(P(500.4, 231), P(500.4, 236), p);
using (var p = Fill(C(30, 26, 40))) { c.DrawPath(Poly(497.4, 236, 503.4, 236, 502.4, 243.4, 498.4, 243.4), p); }
using (var p = Fill(C(255, 226, 140))) c.DrawPath(Poly(498.6, 237.2, 502.2, 237.2, 501.6, 242.4, 499.2, 242.4), p);
Glow(500.4, 240, 20, C(255, 190, 90, 150));

// the chimney, the roof under its snow, and icicles
using (var p = Down(128, 172, (0, C(122, 60, 52)), (1, C(92, 44, 44)))) c.DrawPath(Poly(497, 133, 518, 133, 518, 176, 497, 176), p);
using (var p = Fill(C(76, 34, 40))) c.DrawPath(Poly(512, 133, 518, 133, 518, 176, 512, 176), p);
for (var y = 136; y < 172; y += 4) { using var p = Line(C(52, 24, 32, 150), .5); c.DrawLine(P(497, y), P(518, y), p); for (double x = 499 + y / 4 % 2 * 3; x < 518; x += 6) c.DrawLine(P(x, y), P(x, y + 4), p); }
using (var p = Fill(C(70, 34, 38))) c.DrawRect(495, 131, 25, 4, p);
using (var p = Fill(C(240, 244, 255))) { var q = new SKPath(); q.MoveTo(P(493.6, 132.6)); q.CubicTo(P(494, 124), P(521, 123), P(521.6, 132.6)); q.QuadTo(P(507, 135.4), P(493.6, 132.6)); c.DrawPath(q, p); }
using (var p = Fill(C(60, 22, 30))) c.DrawPath(Poly(362, 156, 324, 211, 328, 214, 362, 164, 398, 216, 400, 210), p);
using (var p = Fill(C(70, 40, 60))) c.DrawPath(Poly(396, 209, 576, 205, 576, 209, 396, 214), p);
var roof = new SKPath();
roof.MoveTo(P(359, 151)); roof.CubicTo(P(410, 146), P(500, 147), P(546, 151)); roof.CubicTo(P(556, 153), P(574, 186), P(583, 203)); roof.CubicTo(P(585, 212), P(576, 216), P(568, 211.5));
for (var x = 568.0; x > 410; x -= 13) { var eave = 211.5 + (568 - x) * .016; roof.QuadTo(P(x - 6.5, eave + R(4, 9)), P(x - 13, eave + R(0, 1.5))); }
roof.CubicTo(P(398, 218), P(389, 216), P(388, 207)); roof.CubicTo(P(380, 188), P(366, 168), P(359, 151)); roof.Close();
using (var p = new SKPaint { IsAntialias = true, Shader = SKShader.CreateLinearGradient(P(400, 146), P(440, 214), [C(236, 242, 255), C(196, 208, 244), C(150, 166, 220)], [0f, .5f, 1f], SKShaderTileMode.Clamp) }) c.DrawPath(roof, p);
using (var p = Line(C(250, 252, 255, 200), 1.4)) { Blurred(p, .7); var q = new SKPath(); q.MoveTo(P(362, 152.4)); q.CubicTo(P(410, 148), P(500, 149), P(545, 152.6)); c.DrawPath(q, p); }
var verge = new SKPath();                                 // the snow on the gable's edge
verge.MoveTo(P(364, 149)); verge.CubicTo(P(350, 158), P(334, 186), P(320, 207)); verge.CubicTo(P(318, 214), P(326, 217), P(330, 211)); verge.CubicTo(P(342, 194), P(352, 176), P(363, 163)); verge.CubicTo(P(372, 176), P(380, 194), P(390, 212)); verge.CubicTo(P(396, 208), P(380, 170), P(364, 149)); verge.Close();
using (var p = Down(150, 214, (0, C(230, 236, 255)), (1, C(168, 182, 230)))) c.DrawPath(verge, p);
for (var i = 0; i < 30; i++) { double x = R(402, 572), y = 216.4 - (x - 396) * .02, l = R(2.5, 8.5); using var p = Fill(C(214, 230, 255, 190)); c.DrawPath(Poly(x - .8, y, x + .8, y, x + .05, y + l), p); }
using (var p = Fill(C(240, 244, 255, 230))) { Blurred(p, 1.6); c.DrawOval(P(362, 291), new SKSize(40, 5), p); c.DrawOval(P(436, 297.5f), new SKSize(30, 4.4f), p); c.DrawOval(P(536, 291), new SKSize(40, 5), p); }

// ── What the windows light up ────────────────────────────────────────
void Pool(double x, double y, double rx, double ry, SKColor colour)
{
    c.Save(); c.Translate((float)x, (float)y); c.Scale(1, (float)(ry / rx));
    using (var p = new SKPaint { IsAntialias = true, BlendMode = SKBlendMode.Multiply }) { p.Shader = SKShader.CreateRadialGradient(P(0, 0), (float)rx, [C(255, 222, 150), C(255, 246, 226), C(255, 255, 255)], [0f, .6f, 1f], SKShaderTileMode.Clamp); c.DrawCircle(P(0, 0), (float)rx, p); }
    Glow(0, 0, rx, colour); c.Restore();
}
Pool(432, 312, 74, 16, C(150, 90, 20, 150)); Pool(536, 304, 70, 15, C(150, 90, 20, 140)); Pool(352, 304, 56, 13, C(150, 80, 20, 130)); Pool(486, 302, 44, 13, C(150, 100, 30, 120));

// the path to the door, trodden, with footprints
using (var p = Fill(C(84, 100, 168, 90))) { Blurred(p, 3); var q = new SKPath(); q.MoveTo(P(468, 297)); q.CubicTo(P(452, 318), P(420, 336), P(372, 364)); q.LineTo(P(436, 364)); q.CubicTo(P(464, 340), P(486, 320), P(494, 296)); q.Close(); c.DrawPath(q, p); }
for (var i = 0; i < 15; i++) { double t = i / 15.0, x = 480 - 74 * t * t - 6 * t, y = 301 + 58 * t, s = 1 + t * 1.5; x += i % 2 == 0 ? -3 * s : 3 * s; using var p = Fill(C(66, 80, 150, 150)); c.DrawOval(P(x, y), new SKSize((float)(1.5 * s), (float)(.9 * s)), p); using var q = Line(C(236, 240, 255, 120), .5 * s); c.DrawLine(P(x - 1.4 * s, y + 1 * s), P(x + 1.4 * s, y + 1 * s), q); }

// ── The tree in the yard ─────────────────────────────────────────────
using (var p = Fill(C(44, 58, 120, 130))) { Blurred(p, 4); c.DrawOval(P(214, 311), new SKSize(44, 7), p); }
Spruce(206, 310, 132, C(14, 44, 40), C(34, 84, 66), C(216, 226, 250), .6, rnd);
SKColor[] colours = [C(255, 70, 56), C(255, 190, 60), C(70, 210, 110), C(80, 150, 255)];
for (var i = 0; i < 46; i++)
{
    double t = (i + .5) / 46, y = 300 - t * 112, half = 132 * .235 * Math.Pow(1 - t, .85) * .93, a = i * 1.94;
    if (Math.Cos(a) < -.35) continue;
    bulbs.Add((206 + half * Math.Sin(a), y + Math.Cos(a) * 3, i % 4, i % 4));
}
Star(206, 176, 7.6, C(255, 190, 60), C(255, 252, 220));

// ── A snowman, a tomte with a lantern, the sheaf with bullfinches, a fence ──
using (var p = Fill(C(44, 58, 120, 120))) { Blurred(p, 3); c.DrawOval(P(283, 329), new SKSize(22, 4), p); }
void Ball(double x, double y, double r) { using var p = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(x + r * .3, y - r * .4), (float)(r * 1.5), [C(255, 250, 244), C(222, 226, 248), C(132, 148, 208)], [0f, .45f, 1f], SKShaderTileMode.Clamp) }; c.DrawCircle(P(x, y), (float)r, p); }
Ball(278, 317, 12.5); Ball(278, 299, 9.2); Ball(278, 285.6, 6.6);
using (var p = Fill(C(24, 22, 36))) { c.DrawPath(Poly(269.6, 281, 286.4, 279.8, 286.4, 281.6, 269.6, 282.8), p); c.DrawPath(Poly(272.4, 270.6, 283, 269.8, 283.8, 280.4, 272.8, 281.4), p); c.DrawCircle(P(275.8, 284.6), .9f, p); c.DrawCircle(P(280.6, 284.3), .9f, p); foreach (var y in new[] { 295.0, 299.4, 304 }) c.DrawCircle(P(278.6, y), .95f, p); }
using (var p = Fill(C(206, 36, 44))) { c.DrawPath(Poly(272.6, 278, 283.7, 277.2, 283.8, 279.6, 272.7, 280.4), p); var q = new SKPath(); q.MoveTo(P(271.6, 290)); q.QuadTo(P(278, 294.6), P(285, 289.6)); q.LineTo(P(285.4, 292.4)); q.QuadTo(P(278, 297), P(271.4, 292.6)); q.Close(); c.DrawPath(q, p); c.DrawPath(Poly(282, 292.6, 285, 291.6, 287.4, 303, 284, 303.4), p); }
using (var p = Fill(C(246, 134, 40))) c.DrawPath(Poly(278.2, 285.4, 278.4, 287.8, 286.6, 287.4), p);
using (var p = Line(C(66, 42, 36), 1.1)) { c.DrawLine(P(270, 298), P(259.6, 289), p); c.DrawLine(P(262.4, 291.4), P(259, 292.6), p); c.DrawLine(P(286, 298), P(297.6, 291), p); c.DrawLine(P(294.6, 292.8), P(296.6, 288.4), p); }

void Tomte(double x, double foot, double s)
{
    using (var p = Fill(C(44, 58, 120, 130))) { Blurred(p, 1.6); c.DrawOval(P(x, foot + .4), new SKSize((float)(8 * s), (float)(1.8 * s)), p); }
    using (var p = Fill(C(94, 98, 116))) { var q = new SKPath(); q.MoveTo(P(x - 5.4 * s, foot)); q.QuadTo(P(x - 5.6 * s, foot - 12 * s), P(x, foot - 13 * s)); q.QuadTo(P(x + 5.6 * s, foot - 12 * s), P(x + 5.4 * s, foot)); q.Close(); c.DrawPath(q, p); }
    using (var p = Fill(C(246, 206, 180))) c.DrawCircle(P(x, foot - 13.4 * s), (float)(3 * s), p);
    using (var p = Fill(C(240, 240, 246))) { var q = new SKPath(); q.MoveTo(P(x - 3.6 * s, foot - 13.6 * s)); q.QuadTo(P(x - 4.6 * s, foot - 6 * s), P(x, foot - 3.4 * s)); q.QuadTo(P(x + 4.6 * s, foot - 6 * s), P(x + 3.6 * s, foot - 13.6 * s)); q.QuadTo(P(x, foot - 11 * s), P(x - 3.6 * s, foot - 13.6 * s)); c.DrawPath(q, p); }
    using (var p = Fill(C(240, 160, 140))) c.DrawCircle(P(x, foot - 12.6 * s), (float)(1.2 * s), p);
    using (var p = Fill(C(208, 32, 40))) { var q = new SKPath(); q.MoveTo(P(x - 4.6 * s, foot - 14.4 * s)); q.QuadTo(P(x - 2 * s, foot - 24 * s), P(x + 4.4 * s, foot - 26.4 * s)); q.QuadTo(P(x + 2.6 * s, foot - 20 * s), P(x + 4.6 * s, foot - 14.4 * s)); q.QuadTo(P(x, foot - 17 * s), P(x - 4.6 * s, foot - 14.4 * s)); c.DrawPath(q, p); }
    using (var p = Fill(C(40, 34, 44))) { c.DrawOval(P(x - 2.6 * s, foot), new SKSize((float)(2.6 * s), (float)(1.3 * s)), p); c.DrawOval(P(x + 2.6 * s, foot), new SKSize((float)(2.6 * s), (float)(1.3 * s)), p); }
    using (var p = Line(C(94, 98, 116), 2 * s)) c.DrawLine(P(x + 4 * s, foot - 9.6 * s), P(x + 9 * s, foot - 9 * s), p);
    using (var p = Fill(C(255, 226, 140))) c.DrawRect((float)(x + 7.4 * s), (float)(foot - 8.4 * s), (float)(3.2 * s), (float)(4.4 * s), p);
    using (var p = Line(C(36, 30, 40), .6 * s)) { c.DrawRect((float)(x + 7.4 * s), (float)(foot - 8.4 * s), (float)(3.2 * s), (float)(4.4 * s), p); c.DrawLine(P(x + 9 * s, foot - 8.4 * s), P(x + 9 * s, foot - 10.4 * s), p); }
    Glow(x + 9 * s, foot - 6 * s, 24 * s, C(255, 180, 80, 170));
}
Tomte(447, 311, 1.15);

using (var p = Line(C(74, 52, 48), 2.2)) c.DrawLine(P(128, 322), P(128, 262), p);
for (var i = 0; i < 90; i++) { double a = R(-1, 1), l = R(12, 19); using var p = Line(Mix(C(196, 150, 72), C(246, 214, 130), rnd.NextDouble()), .7); var q = new SKPath(); q.MoveTo(P(128 + a * 1.6, 272)); q.QuadTo(P(128 + a * 6, 272 - l * .6), P(128 + a * 11, 272 - l + Math.Abs(a) * 5)); c.DrawPath(q, p); c.DrawCircle(P(128 + a * 11, 272 - l + Math.Abs(a) * 5), .8f, p); using var r = Line(C(190, 146, 74), .6); c.DrawLine(P(128 + a * 1.6, 272), P(128 + a * 5, 280 + R(-2, 2)), r); }
using (var p = Line(C(204, 36, 42), 1.8)) c.DrawLine(P(125.6, 272), P(130.4, 272), p);
void Finch(double x, double y, int way)
{
    using (var p = Fill(C(96, 104, 134))) { c.DrawOval(P(x, y), new SKSize(4.2f, 3.1f), p); c.DrawPath(Poly(x - way * 3, y, x - way * 9, y + 2.4, x - way * 8.4, y + 4, x - way * 2, y + 2), p); }
    using (var p = Fill(C(226, 72, 56))) c.DrawOval(P(x + way * 1.4, y + .8), new SKSize(3, 2.7f), p);
    using (var p = Fill(C(24, 24, 40))) { c.DrawCircle(P(x + way * 3, y - 2.6), 1.9f, p); c.DrawPath(Poly(x + way * 4.4, y - 3.2, x + way * 6.2, y - 2.2, x + way * 4.4, y - 1.6), p); c.DrawPath(Poly(x - way * 1, y - 1.6, x - way * 6.4, y + 1.6, x - way * 1.6, y + 1.2), p); }
}
Finch(117, 256, 1); Finch(140, 262, -1);
using (var p = Fill(C(240, 244, 255))) c.DrawOval(P(128, 322), new SKSize(9, 3), p);

double rail(double x) => 326 + Hill(x, (2, 40, 0)) - x * .02;
for (var x = -2.0; x < 190; x += 23)
{
    using (var p = Line(C(66, 48, 52), 3)) { c.DrawLine(P(x, rail(x) - 20), P(x + 1, rail(x) + 10), p); }
    using (var p = Line(C(110, 86, 84), 1)) c.DrawLine(P(x - .6, rail(x) - 18), P(x + .4, rail(x) + 8), p);
}
foreach (var up in new[] { -13.0, -3 })
{
    using (var p = Line(C(76, 56, 58), 2.4)) { var q = new SKPath(); q.MoveTo(P(-5, rail(-5) + up)); for (var x = 0; x <= 186; x += 6) q.LineTo(P(x, rail(x) + up + Math.Sin(x * .3) * .5)); c.DrawPath(q, p); }
    using (var p = Line(C(238, 243, 255), 2.1)) { var q = new SKPath(); q.MoveTo(P(-5, rail(-5) + up - 2)); for (var x = 0; x <= 186; x += 6) q.LineTo(P(x, rail(x) + up - 2 - Math.Abs(Math.Sin(x * .137)) * .9)); c.DrawPath(q, p); }
}
for (var x = -2.0; x < 190; x += 23) { using var p = Fill(C(244, 247, 255)); c.DrawOval(P(x, rail(x) - 21), new SKSize(3.4f, 2.4f), p); }
using (var p = Down(318, 366, (0, C(196, 206, 244, 0)), (.35, C(150, 166, 222)), (1, C(74, 90, 150)))) { c.DrawPath(Land(x => 336 + Hill(x, (4, 70, 1.4), (2, 23, .5)) + 9 * Math.Exp(-Math.Pow((x - 400) / 70, 2))), p); }

// ── The strings of lights on the house ───────────────────────────────
void String(double x0, double y0, double x1, double y1, int swags, double sag, int n)
{
    using var p = Line(C(18, 30, 30, 200), .55); var q = new SKPath();
    double Y(double t) { var u = t * swags % 1; return y0 + (y1 - y0) * t + sag * 4 * u * (1 - u); }
    q.MoveTo(P(x0, y0)); for (var i = 1; i <= 120; i++) q.LineTo(P(x0 + (x1 - x0) * i / 120, Y(i / 120.0))); c.DrawPath(q, p);
    for (var i = 0; i < n; i++) { var t = (i + .5) / n; bulbs.Add((x0 + (x1 - x0) * t, Y(t) + 1.2, i % 4, i % 4)); }
}
String(391, 214, 578, 210.4, 6, 7.5, 30); String(325, 213, 362, 163.6, 1, 2, 9); String(363, 163.6, 391, 212, 1, 2, 9);

c.Translate(0, -Down24);

// ── Darker towards the edges ─────────────────────────────────────────
using (var p = new SKPaint { Shader = SKShader.CreateRadialGradient(P(330, 200), 420, [C(0, 0, 0, 0), C(0, 0, 0, 0), C(4, 6, 26, 150)], [0f, .58f, 1f], SKShaderTileMode.Clamp) }) c.DrawRect(0, 0, W, H, p);

SKBitmap Small()
{
    using var image = surface.Snapshot();
    var small = new SKBitmap(new SKImageInfo(W, H, SKColorType.Rgba8888, SKAlphaType.Premul));
    using var sc = new SKCanvas(small);
    using var big = SKBitmap.FromImage(image);
    using var half = big.Resize(new SKImageInfo(W * 2, H * 2, SKColorType.Rgba8888, SKAlphaType.Premul), new SKSamplingOptions(SKFilterMode.Linear));
    using var one = half.Resize(new SKImageInfo(W, H, SKColorType.Rgba8888, SKAlphaType.Premul), new SKSamplingOptions(SKFilterMode.Linear));
    sc.DrawBitmap(one, 0, 0);
    return small;
}
using (var small = Small())
{
    var rgb = new byte[W * H * 3];
    for (var i = 0; i < W * H; i++) { var q = small.GetPixel(i % W, i / W); (rgb[i * 3], rgb[i * 3 + 1], rgb[i * 3 + 2]) = (q.Red, q.Green, q.Blue); }
    File.WriteAllBytes(Path.Combine(to, "picture.bin"), rgb);
}
using (var f = File.Create(Path.Combine(to, "bulbs.bin")))
{
    void Word(int v) { f.WriteByte((byte)(v >> 8)); f.WriteByte((byte)v); }
    foreach (var (x, y, s, k) in bulbs) { Word((int)Math.Round(x)); Word((int)Math.Round(y) + Down24); Word(s); Word(k); }
    Word(-1);
}
File.WriteAllText(Path.Combine(to, "places.i"), $"; made by tools/assets/examples/asm/christmas/make_picture.cs\nBULBS           equ     {bulbs.Count}\nCHIMNEY_X       equ     507\nCHIMNEY_Y       equ     {126 + Down24}\nSTAR_X          equ     206\nSTAR_Y          equ     {176 + Down24}\nLAND_DOWN       equ     {Down24}\n");
c.Translate(0, Down24);
foreach (var (x, y, _, k) in bulbs) { Glow(x, y, 6.5, colours[k].WithAlpha(190)); using var p = Fill(Mix(colours[k], C(255, 255, 255), .55)); c.DrawCircle(P(x, y), 1.1f, p); }
using (var small = Small()) using (var data = small.Encode(SKEncodedImageFormat.Png, 100)) File.WriteAllBytes(Path.Combine(to, "preview.png"), data.ToArray());
Console.WriteLine($"{bulbs.Count} lights");
