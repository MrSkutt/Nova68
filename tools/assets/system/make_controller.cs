#:package SkiaSharp@3.119.4
#:package SkiaSharp.NativeAssets.Linux@3.119.4
// Draws the pictures of the app Controllers, in NovaOS's colours:
//   dotnet run tools/assets/system/make_controller.cs
//
//   apps/controllers_pics.bin   a byte a pixel, 0 see-through: the controller, then each button as it looks held, the sticks'
//                               caps (as they are and pushed in), the plot of a stick and the mark of a button that works
//   apps/controllers_pics.i     where each is, how large, and where it goes on the controller
using SkiaSharp;

const int W = 300, H = 180, Z = 4;
var to = Path.Combine(Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", "..", "..", "..")), "HD", "system", "apps");

// ── NovaOS's palette: the metals of its icons (41 – 45) and the cube, 76 + r · 30 + g · 5 + b (make_assets.py) ──
var palette = new List<(int Index, int R, int G, int B)> { (41, 232, 236, 244), (42, 212, 218, 230), (43, 186, 194, 210), (44, 150, 160, 180), (45, 110, 120, 142), (40, 40, 44, 60) };
for (var r = 0; r < 6; r++) for (var g = 0; g < 6; g++) for (var b = 0; b < 5; b++) palette.Add((76 + r * 30 + g * 5 + b, r * 51, g * 51, (int)Math.Round(b * 63.75)));
int[] bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
var known = new Dictionary<int, byte>();
byte Nearest(SKColor c, int x, int y)
{
    if (c.Alpha < 128) return 0;
    var d = (bayer[(y & 3) * 4 + (x & 3)] - 7.5) * 1.1;
    int r = (int)Math.Clamp(c.Red + d, 0, 255), g = (int)Math.Clamp(c.Green + d, 0, 255), b = (int)Math.Clamp(c.Blue + d, 0, 255), key = r << 16 | g << 8 | b;
    if (known.TryGetValue(key, out var i)) return i;
    return known[key] = (byte)palette.MinBy(p => 3 * (p.R - r) * (p.R - r) + 4 * (p.G - g) * (p.G - g) + 2 * (p.B - b) * (p.B - b)).Index;
}

SKColor C(int r, int g, int b, int a = 255) => new((byte)r, (byte)g, (byte)b, (byte)a);
SKPoint P(double x, double y) => new((float)x, (float)y);
SKPath Path_(string svg) => SKPath.ParseSvgPathData(svg);
SKPaint Fill(SKColor c) => new() { Color = c, IsAntialias = true };
SKPaint Line(SKColor c, double w) => new() { Color = c, IsAntialias = true, Style = SKPaintStyle.Stroke, StrokeWidth = (float)w, StrokeCap = SKStrokeCap.Round, StrokeJoin = SKStrokeJoin.Round };
SKPaint Shade(double x0, double y0, double x1, double y1, params SKColor[] c) => new() { IsAntialias = true, Shader = SKShader.CreateLinearGradient(P(x0, y0), P(x1, y1), c, SKShaderTileMode.Clamp) };
SKPaint Round_(double x, double y, double r, params SKColor[] c) => new() { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(x, y), (float)r, c, SKShaderTileMode.Clamp) };
SKPath Mirror(SKPath p) { var q = new SKPath(p); q.Transform(new SKMatrix(-1, 0, W, 0, 1, 0, 0, 0, 1)); return q; }
void Glow(SKCanvas c, SKPath p, SKColor colour) { using var g = Fill(colour); g.MaskFilter = SKMaskFilter.CreateBlur(SKBlurStyle.Normal, 4.5f); c.DrawPath(p, g); }

var body = Path_("M88 35 C110 29 190 29 212 35 C237 40 253 53 263 84 C275 120 285 150 273 166 C262 178 246 170 232 152 C220 136 210 129 192 129 L108 129 C90 129 80 136 68 152 C54 170 38 178 27 166 C15 150 25 120 37 84 C47 53 63 40 88 35 Z");
var bumper = Path_("M56 49 C64 34 86 25 119 25 L119 33 C100 32 82 35 66 43 Z");
var trigger = Path_("M68 32 C70 14 92 5 107 7 C110 8 111 11 111 22 C94 23 80 27 68 32 Z");
(string Name, double X, double Y, SKColor Colour)[] face = [("A", 212, 91, C(60, 200, 80)), ("B", 231, 72, C(240, 60, 60)), ("X", 193, 72, C(60, 130, 255)), ("Y", 212, 53, C(255, 196, 30))];
var arrows = new Dictionary<string, SKPath>
{
    ["UP"] = Path_("M116.5 91 Q116.5 89 118.5 89 L125.5 89 Q127.5 89 127.5 91 L127.5 102.5 L122 108 L116.5 102.5 Z"), ["DOWN"] = Path_("M116.5 125 Q116.5 127 118.5 127 L125.5 127 Q127.5 127 127.5 125 L127.5 113.5 L122 108 L116.5 113.5 Z"),
    ["LEFT"] = Path_("M105 102.5 Q103 102.5 103 104.5 L103 111.5 Q103 113.5 105 113.5 L116.5 113.5 L122 108 L116.5 102.5 Z"), ["RIGHT"] = Path_("M139 102.5 Q141 102.5 141 104.5 L141 111.5 Q141 113.5 139 113.5 L127.5 113.5 L122 108 L127.5 102.5 Z")
};
SKPath Circle(double x, double y, double r) { var p = new SKPath(); p.AddCircle((float)x, (float)y, (float)r); return p; }
void Letter(SKCanvas c, string s, double x, double y, SKColor colour, double w)
{
    var d = s switch { "A" => "M-3.4 4 L0 -4.2 L3.4 4 M-2.2 1.2 L2.2 1.2", "B" => "M-2.6 -4 L-2.6 4 L.8 4 C3.6 4 3.6 0 .8 0 L-2.6 0 M.4 0 C3 0 3 -4 .4 -4 L-2.6 -4", "X" => "M-3 -4 L3 4 M3 -4 L-3 4", _ => "M-3.2 -4 L0 .2 L3.2 -4 M0 .2 L0 4" };
    using var p = Line(colour, w); c.Save(); c.Translate((float)x, (float)y); using var q = Path_(d); c.DrawPath(q, p); c.Restore();
}
void Draw(SKCanvas c, bool lit)
{
    var on = C(80, 220, 255);
    foreach (var (shape, right) in new[] { (trigger, false), (Mirror(trigger), true) })
    {
        if (lit) Glow(c, shape, on.WithAlpha(170));
        using (var p = lit ? Shade(0, 5, 0, 32, C(190, 246, 255), on, C(30, 150, 220)) : Shade(0, 5, 0, 32, C(150, 158, 178), C(92, 98, 118), C(58, 62, 80))) c.DrawPath(shape, p);
        using (var p = Line(C(24, 26, 40), .9)) c.DrawPath(shape, p);
    }
    foreach (var shape in new[] { bumper, Mirror(bumper) })
    {
        if (lit) Glow(c, shape, on.WithAlpha(170));
        using (var p = lit ? Shade(0, 24, 0, 48, C(214, 250, 255), on) : Shade(0, 24, 0, 48, C(206, 210, 224), C(134, 140, 162))) c.DrawPath(shape, p);
        using (var p = Line(C(24, 26, 40), .9)) c.DrawPath(shape, p);
    }
    using (var p = new SKPaint { IsAntialias = true, Shader = SKShader.CreateRadialGradient(P(140, 40), 170, [C(255, 255, 255), C(232, 235, 245), C(196, 202, 220), C(140, 148, 176)], [0f, .3f, .66f, 1f], SKShaderTileMode.Clamp) }) c.DrawPath(body, p);
    c.Save(); c.ClipPath(body, antialias: true);
    using (var p = Line(C(255, 255, 255, 190), 5)) { p.MaskFilter = SKMaskFilter.CreateBlur(SKBlurStyle.Normal, 2); c.Save(); c.Translate(0, 2.4f); c.DrawPath(body, p); c.Restore(); }
    using (var p = Line(C(70, 78, 112, 150), 6)) { p.MaskFilter = SKMaskFilter.CreateBlur(SKBlurStyle.Normal, 3); c.Save(); c.Translate(0, -3.4f); c.DrawPath(body, p); c.Restore(); }
    c.Restore();
    using (var p = Line(C(30, 32, 48), 1)) c.DrawPath(body, p);
    foreach (var (x, y) in new[] { (88.0, 72.0), (178, 108) })                       // the wells the sticks stand in
    {
        using (var p = Round_(x, y - 3, 25, C(96, 102, 124), C(168, 174, 196), C(236, 238, 246))) c.DrawCircle(P(x, y), 23.4f, p);
        using (var p = Round_(x, y + 5, 24, C(56, 60, 78), C(28, 30, 44), C(12, 13, 24))) c.DrawCircle(P(x, y), 20.4f, p);
    }
    using (var p = Round_(122, 105, 24, C(190, 196, 214), C(160, 168, 190), C(206, 210, 226))) c.DrawCircle(P(122, 108), 22, p);
    foreach (var a in arrows.Values)
    {
        if (lit) Glow(c, a, on.WithAlpha(150));
        using (var p = lit ? Shade(100, 86, 142, 128, C(200, 248, 255), on) : Shade(100, 86, 142, 128, C(84, 90, 110), C(40, 43, 60))) c.DrawPath(a, p);
        using (var p = Line(C(20, 22, 34), .8)) c.DrawPath(a, p);
    }
    foreach (var (name, x, y, colour) in face)
    {
        if (lit) Glow(c, Circle(x, y, 10), colour.WithAlpha(220));
        using (var p = Fill(C(100, 106, 130, 160))) c.DrawCircle(P(x, y + 1), 10.2f, p);
        using (var p = lit ? Round_(x - 2, y - 4, 13, C(255, 255, 255), colour, colour) : Round_(x - 2, y - 4, 13, C(96, 100, 120), C(44, 47, 64), C(26, 28, 42))) c.DrawCircle(P(x, y), 9.2f, p);
        Letter(c, name, x, y, lit ? C(255, 255, 255) : colour, lit ? 2 : 1.7);
    }
    foreach (var (x, right) in new[] { (128.5, false), (171.5, true) })              // Back and Start
    {
        if (lit) Glow(c, Circle(x, 72, 6), on.WithAlpha(200));
        using (var p = lit ? Round_(x, 70, 8, C(235, 253, 255), on) : Round_(x, 70, 8, C(96, 102, 122), C(44, 47, 64))) c.DrawCircle(P(x, 72), 5.8f, p);
        using (var p = Line(lit ? C(10, 60, 90) : C(214, 218, 232), 1)) { if (right) foreach (var y in new[] { 70.2, 72, 73.8 }) c.DrawLine(P(x - 2, y), P(x + 2, y), p); else { c.DrawRect((float)x - 2.4f, 70, 3, 3, p); c.DrawRect((float)x - .6f, 71.4f, 3, 3, p); } }
    }
    if (lit) Glow(c, Circle(150, 52, 11), C(140, 255, 170, 220));
    using (var p = lit ? Round_(150, 49, 14, C(255, 255, 255), C(130, 250, 160), C(50, 200, 100)) : Round_(150, 49, 14, C(110, 116, 138), C(52, 56, 74), C(30, 32, 46))) c.DrawCircle(P(150, 52), 10.6f, p);
    using (var p = Fill(lit ? C(255, 255, 255) : C(200, 206, 222))) { var q = new SKPath(); for (var i = 0; i < 10; i++) { double a = Math.PI * i / 5 - Math.PI / 2, r = i % 2 == 0 ? 6.2 : 2.7; if (i == 0) q.MoveTo(P(150 + r * Math.Cos(a), 52 + r * Math.Sin(a))); else q.LineTo(P(150 + r * Math.Cos(a), 52 + r * Math.Sin(a))); } q.Close(); c.DrawPath(q, p); }
}
SKBitmap Paint(int w, int h, Action<SKCanvas> draw)
{
    using var big = new SKBitmap(new SKImageInfo(w * Z, h * Z, SKColorType.Rgba8888, SKAlphaType.Premul));
    using (var c = new SKCanvas(big)) { c.Clear(); c.Scale(Z); draw(c); }
    return big.Resize(new SKImageInfo(w, h, SKColorType.Rgba8888, SKAlphaType.Premul), new SKSamplingOptions(SKFilterMode.Linear, SKMipmapMode.Linear));
}
List<byte> data = [];
List<string> text = ["; made by tools/assets/system/make_controller.cs: the pictures in controllers_pics.bin"];
int Add(SKBitmap b, int x, int y, int w, int h)
{
    var at = data.Count;
    for (var j = y; j < y + h; j++) for (var i = x; i < x + w; i++) data.Add(Nearest(b.GetPixel(i, j), i, j));
    return at;
}
// (over the app's dark ground, so that the glow round what is lit blends with it)
var ground = C(0, 0, 64);
using var plain = Paint(W, H, c => Draw(c, false));
using var held = Paint(W, H, c => { c.Clear(ground); Draw(c, true); });
text.Add($"PIC_W           equ     {W}"); text.Add($"PIC_H           equ     {H}"); text.Add($"PIC_AT          equ     {Add(plain, 0, 0, W, H)}");
// what is lit, by the bits of PAD_BUTTONS and then the triggers: its place on the controller, its size, where it is
(string, SKPath?)[] parts = [("A", Circle(212, 91, 9.2)), ("B", Circle(231, 72, 9.2)), ("X", Circle(193, 72, 9.2)), ("Y", Circle(212, 53, 9.2)), ("LB", bumper), ("RB", Mirror(bumper)), ("Back", Circle(128.5, 72, 5.8)), ("Start", Circle(171.5, 72, 5.8)),
    ("LS", null), ("RS", null), ("Up", arrows["UP"]), ("Down", arrows["DOWN"]), ("Left", arrows["LEFT"]), ("Right", arrows["RIGHT"]), ("Guide", Circle(150, 52, 10.6)), ("LT", trigger), ("RT", Mirror(trigger))];
List<string> table = ["parts:"];
foreach (var (name, shape) in parts)
{
    if (shape is null) { table.Add($"        dc.w    0,0,0,0                 ; {name}: its stick's cap\n        dc.l    0"); continue; }
    var box = shape.Bounds; int x = (int)Math.Floor(box.Left), y = (int)Math.Floor(box.Top), w = (int)Math.Ceiling(box.Right) - x, h = (int)Math.Ceiling(box.Bottom) - y;
    // only what is lit itself is taken, the rest see-through
    var at = data.Count;
    for (var j = y; j < y + h; j++) for (var i = x; i < x + w; i++) data.Add(shape.Contains(i + .5f, j + .5f) ? Nearest(held.GetPixel(i, j), i, j) : (byte)0);
    table.Add($"        dc.w    {x},{y},{w},{h}{"",-12}; {name}\n        dc.l    {at}");
}
const int Cap = 34;
foreach (var lit in new[] { false, true })
{
    using var cap = Paint(Cap, Cap, c =>
    {
        const double m = Cap / 2.0; var on = C(80, 220, 255);
        using (var p = lit ? Round_(m - 3, m - 5, 21, C(235, 253, 255), on, C(20, 120, 190)) : Round_(m - 3, m - 5, 21, C(120, 126, 148), C(66, 70, 90), C(30, 32, 46))) c.DrawCircle(P(m, m), 16.2f, p);
        using (var p = Line(lit ? C(10, 80, 130) : C(16, 17, 28), 1)) c.DrawCircle(P(m, m), 16.2f, p);
        using (var p = lit ? Round_(m, m + 4, 14, C(200, 248, 255), C(60, 190, 240)) : Round_(m, m + 4, 14, C(92, 97, 118), C(46, 49, 66))) c.DrawCircle(P(m, m), 10.8f, p);
        using (var p = Line(lit ? C(20, 110, 170, 160) : C(24, 26, 38, 190), .8)) c.DrawCircle(P(m, m), 10.8f, p);
    });
    text.Add($"{(lit ? "CAP_IN" : "CAP_AT"),-16}equ     {Add(cap, 0, 0, Cap, Cap)}");
}
text.Add($"CAP             equ     {Cap}");
text.Add("LEFT_X          equ     88\nLEFT_Y          equ     72\nRIGHT_X         equ     178\nRIGHT_Y         equ     108");
const int Plot = 57;
using (var plot = Paint(Plot, Plot, c =>
{
    const double m = Plot / 2.0;
    using (var p = Fill(C(10, 14, 40))) c.DrawCircle(P(m, m), 27.6f, p);
    using (var p = Line(C(90, 104, 160), 1.1)) c.DrawCircle(P(m, m), 27.4f, p);
    using (var p = Line(C(44, 54, 104), 1)) { c.DrawLine(P(m, 3), P(m, Plot - 3), p); c.DrawLine(P(3, m), P(Plot - 3, m), p); c.DrawCircle(P(m, m), 6, p); }
})) text.Add($"PLOT            equ     {Plot}\nPLOT_AT         equ     {Add(plot, 0, 0, Plot, Plot)}");
using (var tick = Paint(11, 11, c => { using (var p = Fill(C(30, 170, 70))) c.DrawCircle(P(5.5, 5.5), 5.3f, p); using var q = Line(C(255, 255, 255), 1.7); c.DrawLine(P(3, 5.8), P(4.8, 7.7), q); c.DrawLine(P(4.8, 7.7), P(8.1, 3.5), q); }))
    text.Add($"TICK            equ     11\nTICK_AT         equ     {Add(tick, 0, 0, 11, 11)}");
File.WriteAllBytes(Path.Combine(to, "controllers_pics.bin"), data.ToArray());
File.WriteAllText(Path.Combine(to, "controllers_pics.i"), string.Join("\n", text) + "\n");
File.WriteAllText(Path.Combine(to, "controllers_parts.i"), "; made by tools/assets/system/make_controller.cs: what is lit, by PAD_BUTTONS' bits, then the triggers: its place on the\n; controller, its size, and where its picture is\n" + string.Join("\n", table) + "\n");
Console.WriteLine($"{data.Count} bytes");
if (args.Length > 0) { using var both = new SKBitmap(W * 2, H); using (var c = new SKCanvas(both)) { c.Clear(ground); c.DrawBitmap(plain, 0, 0); c.DrawBitmap(held, W, 0); } using var png = both.Encode(SKEncodedImageFormat.Png, 100); File.WriteAllBytes(args[0], png.ToArray()); }
