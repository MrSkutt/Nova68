// What June draws in The Hill Is Green, and what is in her pocket: for make_graphics.cs

// ── What she draws ── (each a file: how wide and high, W; its colours, a word a pixel; and when each pixel is drawn, 0 it is
// paper – 250)
static class Drawings
{
    const int W = 256, H = 184; static readonly C red = new(0.74, 0.16, 0.14), blue = new(0.20, 0.32, 0.66), black = new(0.13, 0.11, 0.14), yellow = new(0.95, 0.76, 0.18), purple = new(0.42, 0.24, 0.50), brown = new(0.46, 0.29, 0.17), green = new(0.24, 0.56, 0.24);
    // (a mark: its colour, when it is drawn, and how much of it is at a place and how far along)
    sealed class Marks : List<(C Ink, double From, double To, Func<double, double, (double Much, double Along)> At)>;
    static (double, double) Stroke(double u, double v, double wide, int seed, params double[] p) { double most = 0, when = 0, all = 0; for (var k = 0; k + 3 < p.Length; k += 2) all += Math.Sqrt((p[k + 2] - p[k]) * (p[k + 2] - p[k]) + (p[k + 3] - p[k + 1]) * (p[k + 3] - p[k + 1])); var run = 0.0; for (var k = 0; k + 3 < p.Length; k += 2) { double dx = p[k + 2] - p[k], dy = p[k + 3] - p[k + 1], l = Math.Sqrt(dx * dx + dy * dy); var m = Sdf.Line(u, v, p[k], p[k + 1], p[k + 2], p[k + 3], wide, seed); if (m > most) { most = m; when = (run + Math.Clamp(((u - p[k]) * dx + (v - p[k + 1]) * dy) / (l * l), 0, 1) * l) / all; } run += l; } return (most, when); }
    public static void Make(string folder, string? preview)
    {
        Draw(folder, preview, "knocker", Knocker()); var (first, then) = Hill(); Draw(folder, preview, "hill1", first); Draw(folder, preview, "hill2", then, first); Pocket(folder, preview);
    }
    static Marks Knocker()
    {
        var marks = new Marks();
        // the one who knocks: the dark round him, the pipe, somebody without a face, and how many
        bool Body(double u, double v) { double w = v > 110 ? 0 : 15 + (110 - v) * 0.16; return Math.Abs(u - 150) < w && v is > 22 and < 112 || new V(u - 150, v - 128, 0).Length < 23; }
        marks.Add((red, 0, 0.13, (u, v) => Stroke(u, v, 11, 2, 66, 182, 64, 120, 67, 60, 65, 2))); marks.Add((red, 0.13, 0.18, (u, v) => Stroke(u, v, 4, 3, 54, 142, 78, 143))); marks.Add((red, 0.18, 0.21, (u, v) => Stroke(u, v, 4, 4, 54, 48, 79, 47)));
        marks.Add((black, 0.22, 0.30, (u, v) => { var q = new V(u - 150, v - 128, 0).Length; return (Sdf.Ring(u, v, 150, 128, 22, 3.6, 5), (Math.Atan2(v - 128, u - 150) + Math.PI) / (Math.PI * 2)); }));
        marks.Add((blue, 0.30, 0.47, (u, v) => (Math.Abs(u - 150) < 15 + (110 - v) * 0.16 && v is > 24 and < 106 ? Sdf.Crayon(u, v, 0.24, 6.6, 6, 0.80, 0.8) : 0, 1 - (v - 24) / 82)));
        marks.Add((black, 0.47, 0.53, (u, v) => Stroke(u, v, 4, 7, 138, 96, 112, 104, 84, 112))); marks.Add((black, 0.53, 0.57, (u, v) => Stroke(u, v, 4, 8, 166, 94, 182, 62))); marks.Add((black, 0.57, 0.60, (u, v) => Stroke(u, v, 4, 9, 141, 26, 139, 7))); marks.Add((black, 0.60, 0.63, (u, v) => Stroke(u, v, 4, 10, 160, 26, 163, 7)));
        for (var k = 0; k < 4; k++) { var r0 = 9 + k * 7; var n = k; marks.Add((yellow, 0.64 + k * 0.03, 0.67 + k * 0.03, (u, v) => { double a = Math.Atan2(v - 112, u - 78), q = new V(u - 78, v - 112, 0).Length; return (Math.Abs(a - 0.75) < 0.62 ? Sdf.Step(2.6, 1.2, Math.Abs(q - r0)) : 0, (a + 0.1) / 1.5); })); }
        marks.Add((purple, 0.76, 0.93, (u, v) => (u > 84 && !Body(u, v) && !(u > 196 && v > 104) && new V(u - 150, v - 88, 0).Length < 84 + 12 * Sdf.Noise(u * 0.05, v * 0.05, 9) && v > 6 ? Sdf.Crayon(u, v, 0.95, 7.4, 11, 0.52, 0.8) * 0.9 : 0, (u - 80) / 160)));
        marks.Add((red, 0.94, 1, (u, v) => Stroke(u, v, 6, 12, 222, 170, 206, 134, 238, 135))); marks.Add((red, 0.99, 1, (u, v) => Stroke(u, v, 6, 13, 228, 156, 229, 112)));
        return marks;
    }
    // the hill that Sixten had behind his house: all of it yellow first, for the green one is not to be used; and then blue over it
    static (Marks First, Marks Then) Hill()
    {
        static double Top(double u) => 62 + 52 * Math.Exp(-Math.Pow((u - 150) / 66, 2)) + 5 * Math.Sin(u * 0.04); var first = new Marks(); var then = new Marks(); static double Scribble(double u, double v, double angle, int seed, double full) => Sdf.Crayon(u, v, angle, 6.2, seed, full, 0.8);
        first.Add((yellow, 0, 0.12, (u, v) => { var q = new V(u - 38, v - 148, 0).Length; return (q < 17 ? Scribble(u, v, 0.8, 21, 0.9) : 0, q / 17); })); for (var k = 0; k < 9; k++) { var a = k * 0.698 + 0.2; first.Add((yellow, 0.12 + k * 0.012, 0.13 + k * 0.012, (u, v) => Stroke(u, v, 3.2, 22 + k, 38 + Math.Cos(a) * 22, 148 + Math.Sin(a) * 22, 38 + Math.Cos(a) * 33, 148 + Math.Sin(a) * 33))); }
        first.Add((yellow, 0.25, 1, (u, v) => (v < Top(u) - 1 && v > 4 ? Scribble(u, v, 1.1, 31, 0.84) : 0, u / 256)));
        then.Add((green, 0, 0.56, (u, v) => (v < Top(u) - 1 && v > 4 ? Math.Max(Scribble(u, v, 0.35, 41, 0.72), Scribble(u, v, 1.1, 31, 0.84) * 0.55) : 0, u / 256))); then.Add((blue, 0.56, 0.64, (u, v) => (v > 120 && v < 172 && u > 84 && Sdf.Noise(u * 0.02, v * 0.03, 8) > 0.45 ? Scribble(u, v, 0.1, 42, 0.42) * 0.7 : 0, u / 256)));
        then.Add((red, 0.65, 0.71, (u, v) => (u is > 168 and < 200 && v > Top(184) - 6 && v < Top(184) + 18 ? Scribble(u, v, 1.4, 43, 0.86) : 0, (u - 168) / 32))); then.Add((black, 0.71, 0.76, (u, v) => Stroke(u, v, 3.4, 44, 163, Top(184) + 18, 184, Top(184) + 35, 205, Top(184) + 18, 163, Top(184) + 18))); then.Add((black, 0.76, 0.78, (u, v) => Stroke(u, v, 3, 45, 181, Top(184) - 5, 181, Top(184) + 8, 188, Top(184) + 8, 188, Top(184) - 5)));
        var x = 118.0; var y = Top(118) - 3; then.Add((black, 0.79, 0.85, (u, v) => { var q = new V(u - x, v - y - 37, 0).Length; return (Sdf.Ring(u, v, x, y + 37, 9, 2.4, 46), (Math.Atan2(v - y - 37, u - x) + Math.PI) / (Math.PI * 2)); })); then.Add((brown, 0.85, 0.90, (u, v) => (Math.Abs(u - x) < 5.5 + (y + 27 - v) * 0.20 && v > y + 9 && v < y + 27 ? Scribble(u, v, 0.4, 47, 0.9) : 0, (v - y) / 27))); then.Add((black, 0.90, 0.93, (u, v) => { var a = Stroke(u, v, 2.6, 48, x - 4, y + 9, x - 5, y); var b = Stroke(u, v, 2.6, 49, x + 4, y + 9, x + 5, y); return a.Item1 > b.Item1 ? a : b; }));
        then.Add((blue, 0.93, 0.97, (u, v) => (new V((u - x) / 10.5, (v - y - 43) / 7, 0).Length < 1 && v > y + 42 ? Scribble(u, v, 0.2, 50, 0.95) : 0, (u - x + 10) / 20))); then.Add((black, 0.97, 1, (u, v) => { var d = Math.Min(new V(u - x + 3.2, v - y - 37.5, 0).Length, new V(u - x - 3.2, v - y - 37.5, 0).Length); var smile = Math.Abs(new V(u - x, v - y - 36, 0).Length - 4.4) < 1.1 && v < y + 34.4; return (d < 1.5 || smile ? 1 : 0, (u - x + 5) / 10); })); return (first, then);
    }
    // … and into its file; what is there from before is there at once
    static void Draw(string folder, string? preview, string name, Marks marks, Marks? before = null)
    {
        var pic = new C[W * H]; var when = new byte[W * H]; for (var y = 0; y < H; y++) for (var x = 0; x < W; x++)
        {
            double u = x, v = H - y; var c = new C(28 / 31.0, 56 / 63.0, 25 / 31.0);              // (the very colour the game lays out the paper in)
            if (x < 2 || y < 2 || x >= W - 2 || y >= H - 2) c *= 0.80; if (Math.Abs(x - 128) < 1) c *= 0.93; var grain = Sdf.Noise(x * 0.8, y * 0.8, 21); var t = 0.0;
            foreach (var m in before ?? []) { var (much, _) = m.At(u, v); much = Math.Clamp(much * (0.72 + grain * 0.5), 0, 1); if (much > 0.08) c = Sdf.Mix(c, m.Ink, much); } foreach (var m in marks) { var (much, along) = m.At(u, v); much = Math.Clamp(much * (0.72 + grain * 0.5), 0, 1); if (much > 0.08) { c = Sdf.Mix(c, m.Ink, much); t = m.From + (m.To - m.From) * Math.Clamp(along, 0, 1); } } pic[y * W + x] = c; when[y * W + x] = (byte)(t == 0 ? 0 : 1 + (int)(t * 249));
        }
        using (var f = File.Create(Path.Combine(folder, name + ".drawing"))) { foreach (var b in Baker.Words([W, H, .. pic.Select(Baker.Rgb)])) f.WriteByte(b); f.Write(when); }
        if (preview is not null) Baker.Png(Path.Combine(preview, name + ".png"), W, H, [.. pic.SelectMany(c => (byte[])[Baker.Byte(c.R), Baker.Byte(c.G), Baker.Byte(c.B)])]);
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
        // the rest by where things are: a mug (with nothing in it, with leaves, with tea), what Sixten hears with, the hill
        string[] Shape(Func<int, int, char> at) => [.. Enumerable.Range(0, 28).Select(y => string.Concat(Enumerable.Range(0, 24).Select(x => at(x, y))))];
        string[] Mug(int what) => Shape((x, y) =>
        {
            double q = new V((x - 10) / 8.0, (y - 9.5) / 2.2, 0).Length; if (what == 2 && y < 7 && (Math.Abs(x - 7 - Math.Sin(y * 0.9)) < 0.7 || Math.Abs(x - 13 + Math.Sin(y * 0.9)) < 0.7)) return 'c'; if (q < 1.18 && q > 0.86 || y is > 9 and < 22 && Math.Abs(Math.Abs(x - 10) - 8.6) < 0.7 || y == 22 && Math.Abs(x - 10) < 8) return '#'; if (q <= 0.86) return what == 0 ? 'c' : what == 1 ? (x + y) % 2 == 0 ? 'g' : '#' : 'o';
            var ear = new V(x - 19.4, (y - 14.5) * 0.9, 0).Length; if (x > 18 && ear is > 1.6 and < 3.9) return ear > 3 || ear < 2.2 ? '#' : 'b'; if (y is > 9 and < 22 && Math.Abs(x - 10) < 8.2) return new V(x - 9.5, y - 16, 0).Length < 3.6 && new V(x - 11.6, y - 15, 0).Length > 3.1 ? 'y' : 'b'; return '.';
        });
        var aid = Shape((x, y) => { double box = Math.Max(Math.Abs(x - 7) - 4.5, Math.Abs(y - 16) - 6), ear = Math.Min(new V((x - 17) / 4.2, (y - 9) / 3.6, 0).Length, new V((x - 18.5) / 2.2, (y - 13) / 3.0, 0).Length); if (box < 0) return y == 12 && x == 5 ? 'r' : Math.Abs(y - 18) < 3 && y % 2 == 0 && x is > 3 and < 11 ? '#' : 'o'; if (box < 1.2) return '#'; if (ear < 0.8) return 'c'; if (ear < 1.2) return '#'; var wire = 9 - 5.5 * Math.Sin((x - 7) / 8.0 * Math.PI) + (x - 7) * 0.1; return x is > 6 and < 16 && Math.Abs(y - wire) < 0.8 ? 'r' : '.'; });
        var hill = Shape((x, y) => { if (x is < 2 or > 21 || y is < 3 or > 22) return '.'; if (x is 2 or 21 || y is 3 or 22) return '#'; var top = 16 - 6 * Math.Exp(-Math.Pow((x - 13) / 5.0, 2)); if (y > top) return (x + y * 2) % 5 == 0 ? 'y' : 'g'; if (new V(x - 6, y - 7, 0).Length < 2.2) return 'y'; if (x is > 14 and < 19 && y > top - 4) return 'r'; return (x + y) % 9 == 0 && y < 9 ? 'b' : 'w'; });
        string[][] icons = [knocker, block, Mug(0), Mug(1), Mug(2), aid, hill];
        foreach (var row in knocker.Concat(block)) if (row.Length != 24) throw new Exception($"{row.Length}: {row}"); var all = pocket.Concat(icons.SelectMany(i => i.SelectMany(l => l))).ToArray(); File.WriteAllBytes(Path.Combine(folder, "pocket.bin"), [.. all.Select(c => (byte)tones[c].Number)]);
        if (preview is not null) { const int w = 24 * 7, h = 60, z = 4; var rgb = new byte[w * z * h * z * 3]; for (var y = 0; y < h * z; y++) for (var x = 0; x < w * z; x++) { int px = x / z, py = y / z; var c = py < 32 ? px < 64 ? pocket[py * 64 + px] : '.' : icons[px / 24][py - 32][px % 24]; var q = tones[c].Colour; var o = (y * w * z + x) * 3; rgb[o] = Baker.Byte(q.R); rgb[o + 1] = Baker.Byte(q.G); rgb[o + 2] = Baker.Byte(q.B); } Baker.Png(Path.Combine(preview, "pocket.png"), w * z, h * z, rgb); }
    }
}
