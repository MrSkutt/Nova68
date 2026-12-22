#:package SkiaSharp@3.119.4
#:package SkiaSharp.NativeAssets.Linux@3.119.4
// Makes the Christmas demo's letters and sprites:
//   dotnet run tools/assets/examples/asm/christmas/make_letters.cs
//
//   title.bin     the letters of the first line of the greetings: Great Vibes (fonts/, SIL OFL)
//   letters.bin   those of all the rest: Mountains of Christmas (fonts/, Apache 2.0)
//                 each: how many.w, then for each letter by its number in Unicode: number.w, width.w, height.w, how far right.w and
//                 down.w it is drawn from the line's corner, how far to the next.w, where its pixels are.l (from the file's
//                 start), a byte each, 0 nothing – 255 all; −1.w ends it
//   sine.bin      256 bytes, −127 – 127
//   sprites.bin   what moves, colours as in the palette the demo makes: see SHEET below, and sheet.i for where each is
using SkiaSharp;

var here = AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".";
var to = Path.Combine(Path.GetFullPath(Path.Combine(here, "..", "..", "..", "..", "..")), "HD", "examples", "asm", "christmas");

void Word(List<byte> b, int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
void Letters(string font, float size, string chars, string file)
{
    using var face = SKTypeface.FromFile(Path.Combine(here, "fonts", font));
    using var f = new SKFont(face, size) { Edging = SKFontEdging.Antialias, Subpixel = true, Hinting = SKFontHinting.None };
    using var paint = new SKPaint { IsAntialias = true, Color = SKColors.White };
    var up = (int)Math.Ceiling(-f.Metrics.Ascent);
    var known = chars.Distinct().Where(ch => ch == ' ' || face.GetGlyph(ch) != 0).OrderBy(ch => ch).ToList();
    List<byte> table = [], pixels = [];
    var start = 2 + known.Count * 16 + 2;
    Word(table, known.Count);
    foreach (var ch in known)
    {
        var next = f.MeasureText(ch.ToString(), out var box);
        int x0 = (int)Math.Floor(box.Left) - 1, y0 = (int)Math.Floor(box.Top) - 1, w = ch == ' ' ? 0 : (int)Math.Ceiling(box.Right) + 1 - x0, h = ch == ' ' ? 0 : (int)Math.Ceiling(box.Bottom) + 1 - y0;
        foreach (var v in new[] { ch, w, h, x0, up + y0, (int)Math.Round(next) }) Word(table, v);
        var at = start + pixels.Count; Word(table, at >> 16); Word(table, at & 0xFFFF);
        if (w == 0) continue;
        using var bitmap = new SKBitmap(new SKImageInfo(w, h, SKColorType.Rgba8888, SKAlphaType.Premul));
        using (var c = new SKCanvas(bitmap)) c.DrawText(ch.ToString(), -x0, -y0, f, paint);
        for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) pixels.Add(bitmap.GetPixel(x, y).Alpha);
    }
    Word(table, -1);
    File.WriteAllBytes(Path.Combine(to, file), [.. table, .. pixels]);
    Console.WriteLine($"{file}: {known.Count} letters, {table.Count + pixels.Count} bytes, a line {(int)Math.Ceiling(f.Metrics.Descent - f.Metrics.Ascent)} high");
}
const string plain = " ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789ÅÄÖåäöÉéÈèÜüØøÆæ&!?.,:;-–'’\"()/+";
Letters("GreatVibes-Regular.ttf", 77, plain, "title.bin");
Letters("MountainsofChristmas-Bold.ttf", 31, plain + string.Concat(Enumerable.Range(0xA1, 0x5F).Select(i => (char)i)) + "#%*=@[]_~“”…•€ŠšŽžŁłĆćŃńŚśŻż", "letters.bin");

// ── The sprites: 8 bits a pixel, a shade of light each: 1 – 15 the more the brighter, + 16 · which kind of light ──
// 0 snow and smoke, 1 – 4 the lamps' four colours, 5 warm light, 6 the sleigh (dark), 7 gold
List<byte> sheet = [];
List<string> names = [];
void Round(string name, int size, int kind, Func<double, double> light)
{
    names.Add($"{name,-16}equ     {sheet.Count}");
    for (var y = 0; y < size; y++) for (var x = 0; x < size; x++)
    {
        double r = Math.Sqrt(Math.Pow(x + .5 - size / 2.0, 2) + Math.Pow(y + .5 - size / 2.0, 2)) / (size / 2.0);
        var v = r >= 1 ? 0 : (int)Math.Round(light(r) * 15);
        sheet.Add((byte)(v <= 0 ? 0 : kind * 16 + Math.Min(15, v)));
    }
}
for (var k = 1; k <= 4; k++) Round($"IMG_LAMP{k}", 16, k, r => Math.Pow(1 - r, 2.2) * .8 + (r < .17 ? .6 : 0));
Round("IMG_WARM", 64, 5, r => Math.Pow(1 - r, 1.6));
Round("IMG_FLAKE", 16, 0, r => Math.Pow(1 - r * r, 1.5));
var noise = new Random(3); var lumps = Enumerable.Range(0, 7).Select(i => (X: 32 + 13 * Math.Cos(i * .9) * (i == 0 ? 0 : 1), Y: 32 + 13 * Math.Sin(i * .9) * (i == 0 ? 0 : 1), R: 13 + noise.NextDouble() * 6)).ToArray();
names.Add($"{"IMG_PUFF",-16}equ     {sheet.Count}");
for (var y = 0; y < 64; y++) for (var x = 0; x < 64; x++)
{
    var v = lumps.Sum(l => Math.Pow(Math.Max(0, 1 - (Math.Pow(x + .5 - l.X, 2) + Math.Pow(y + .5 - l.Y, 2)) / (l.R * l.R * 1.9)), 2)) * .62;
    sheet.Add((byte)Math.Min(15, (int)Math.Round(Math.Min(1, v) * 15)));
}
names.Add($"{"IMG_SPARK",-16}equ     {sheet.Count}");
for (var y = 0; y < 16; y++) for (var x = 0; x < 16; x++)
{
    double dx = Math.Abs(x + .5 - 8), dy = Math.Abs(y + .5 - 8), v = Math.Max(Math.Max(0, 1 - dx / 7.5) * Math.Max(0, 1.1 - dy / 1.6), Math.Max(0, 1 - dy / 7.5) * Math.Max(0, 1.1 - dx / 1.6));
    var q = (int)Math.Round(Math.Min(1, v) * 15); sheet.Add((byte)(q == 0 ? 0 : 7 * 16 + q));
}
// Santa's sleigh and three reindeer, 128 × 40, in two halves
using (var bitmap = new SKBitmap(new SKImageInfo(512, 160, SKColorType.Rgba8888, SKAlphaType.Premul)))
{
    using (var c = new SKCanvas(bitmap))
    {
        c.Clear(); c.Scale(4);
        using var fill = new SKPaint { Color = SKColors.White, IsAntialias = true };
        SKPaint Line(double w) => new() { Color = SKColors.White, IsAntialias = true, Style = SKPaintStyle.Stroke, StrokeWidth = (float)w, StrokeCap = SKStrokeCap.Round, StrokeJoin = SKStrokeJoin.Round };
        SKPoint P(double x, double y) => new((float)x, (float)y);
        void Draw(string svg, SKPaint p) { using var path = SKPath.ParseSvgPathData(svg); c.DrawPath(path, p); }
        void Deer(double x, double y, int step)
        {
            c.Save(); c.Translate((float)x, (float)y);
            Draw("M1 9 C3 6 9 6.4 13 6.6 C15 6 15.6 3.6 16.4 1.6 C17 .2 18.6 0 19.6 .9 L22.4 2.4 C22.8 3.2 22 3.8 21 3.6 L19 3.8 C18.4 6 18 8.6 16.4 10.4 C13 12 6 11.6 3.4 11.4 C2 11.6 1 10.6 1 9 Z", fill);
            using (var leg = Line(1.05)) Draw(step % 2 == 0 ? "M3.4 10.6 L.8 13.6 L-1.4 16.4 M5 11 L3.6 14.4 L1.4 17 M14 10.4 L17.6 12 L19.8 14.8 M15.6 10 L19.4 10.8 L22 12.6" : "M3.4 10.6 L2 14 L-.6 15.8 M5 11 L5.4 14.8 L3.4 17.4 M14 10.4 L16.4 13.2 L18.6 16 M15.6 10 L19 11.8 L21 14.4", leg);
            using (var horn = Line(.62)) Draw("M17.4 1 C16 -1.6 14 -2.4 12.8 -4.6 M15.4 -1.6 L15.6 -4.6 M14 -3 L11.4 -3 M18.4 .6 C18.2 -2 17.4 -3.6 17.8 -5.6 M18 -2.6 L20 -4.4", horn);
            using (var tail = Line(1)) Draw("M1.4 8.4 L-.4 7.4", tail);
            c.Restore();
        }
        Deer(100, 9, 0); Deer(76, 13, 1); Deer(52, 17, 0);
        using (var rein = Line(.45)) Draw("M30 23 C44 20 60 21 70 22 C84 18 96 17 116 15", rein);
        Draw("M4 19 C2 24 4 31 10 32 L30 32 C35 32 38 28 37 23 C36.4 20.6 33.6 20.6 33.4 23 C33.2 26 30 27 26 26.4 C20 25.4 13 26 9.6 22 C8.6 20 7.4 17.4 4 19 Z", fill);
        using (var runner = Line(1)) Draw("M2 34 L36 35.4 C40 35.4 42 33 41 30.6 M11 32 L10 34.4 M27 32 L28 35", runner);
        Draw("M8 22 C5 17 6 11 11 9.6 C16 8.6 18.6 13 17.6 18 L16.4 24 L9 24 Z", fill);             // the sack
        Draw("M17.4 26 C16.6 20 18.4 16.4 22 16.2 C26 16.2 28 20 27.6 26 Z", fill); c.DrawCircle(P(22.8, 13.6), 2.8f, fill);
        Draw("M19.8 12.6 C20 8.6 24 7.4 26.8 9.2 C25 9.6 25.4 11 25.8 12.4 Z", fill); c.DrawCircle(P(27, 9.6), .9f, fill);
        using (var arm = Line(1.7)) Draw("M25 19.4 L30.4 21.6", arm);
    }
    using var small = bitmap.Resize(new SKImageInfo(128, 40, SKColorType.Rgba8888, SKAlphaType.Premul), new SKSamplingOptions(SKFilterMode.Linear, SKMipmapMode.Linear));
    foreach (var half in new[] { 0, 1 })
    {
        names.Add($"{$"IMG_SLEIGH{half + 1}",-16}equ     {sheet.Count}");
        for (var y = 0; y < 40; y++) for (var x = 0; x < 64; x++) { var q = (int)Math.Round(small.GetPixel(half * 64 + x, y).Alpha / 255.0 * 15); sheet.Add((byte)(q == 0 ? 0 : 6 * 16 + q)); }
    }
}
File.WriteAllBytes(Path.Combine(to, "sprites.bin"), sheet.ToArray());
File.WriteAllText(Path.Combine(to, "sheet.i"), "; made by tools/assets/examples/asm/christmas/make_letters.cs: where each picture is in sprites.bin\n" + string.Join("\n", names) + "\n");
Console.WriteLine($"sprites.bin: {sheet.Count} bytes");
File.WriteAllBytes(Path.Combine(to, "sine.bin"), Enumerable.Range(0, 256).Select(i => (byte)(sbyte)Math.Round(127 * Math.Sin(2 * Math.PI * i / 256))).ToArray());
// a look at them (not used by the demo)
if (args.Contains("--look"))
{
    using var look = new SKBitmap(700, 240); using (var c = new SKCanvas(look))
    {
        c.Clear(new SKColor(16, 24, 60));
        foreach (var (file, text, y) in new[] { ("title.bin", "God Jul", 0), ("letters.bin", "och ett Gott Nytt År", 110), ("letters.bin", "Åsa, Örjan & Zoë – kramar från oss!", 160) })
        {
            var d = File.ReadAllBytes(Path.Combine(to, file)); int W(int i) => (short)(d[i] << 8 | d[i + 1]); var at = 10;
            foreach (var ch in text) for (var g = 0; g < W(0); g++)
            {
                var e = 2 + g * 16; if (W(e) != ch) continue;
                var o = (ushort)W(e + 12) << 16 | (ushort)W(e + 14);
                for (var j = 0; j < W(e + 4); j++) for (var i = 0; i < W(e + 2); i++) { var v = d[o + j * W(e + 2) + i]; int px = at + W(e + 6) + i, py = y + W(e + 8) + j; if (v > 0 && px is >= 0 and < 700 && py is >= 0 and < 240) c.DrawPoint(px, py, new SKPaint { Color = SKColors.White.WithAlpha(v) }); }
                at += W(e + 10);
            }
        }
        for (var i = 0; i < 128 * 40; i++) { var v = sheet[sheet.Count - 2 * 64 * 40 + (i % 128 / 64) * 64 * 40 + i / 128 * 64 + i % 64] & 15; if (v > 0) c.DrawPoint(560 + i % 128, 30 + i / 128, new SKPaint { Color = SKColors.White.WithAlpha((byte)(v * 17)) }); }
    }
    using var data = look.Encode(SKEncodedImageFormat.Png, 100); File.WriteAllBytes(args[^1], data.ToArray());
}
