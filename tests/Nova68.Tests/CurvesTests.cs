using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Curves (HD/system/apps/curves.s): tables of numbers for a program, made by eye and copied as a source
/// reads them: two of them, X and Y, drawn together and tried as a ball's way.</summary>
[Collection(nameof(CpuCollection))]
public class CurvesTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, Shift = 0xE1, KeyC = 0x06;

    private static string Drive()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-curves-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "curves.app"), Path.Combine(dir, "system", "apps", "curves.app"));
        return dir;
    }

    private sealed class Session : IDisposable
    {
        public readonly Machine M = new();
        public Session(string dir)
        {
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            M.Host.BootPath = "system/apps/curves.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        // Pressed in its window's contents
        public void Press(int x, int y)
        {
            var (top, left) = NovaOSTests.FrontOrigin(M);
            M.Input.MouseMove(left + x, top + y); Frames(2);
            M.Input.MouseButton(0, true); Frames(2);
            M.Input.MouseButton(0, false); Frames(6);
        }
        // Cmd+C: the curve chosen, as it is copied: its remark, then its lines (its name first, for an assembler) and
        // their numbers
        public (string Remark, string[] Lines, int[] Numbers) Copied()
        {
            M.Input.KeyDown(Cmd); Frames(1);
            M.Input.KeyDown(KeyC); Frames(2);
            M.Input.KeyUp(KeyC); Frames(3);
            M.Input.KeyUp(Cmd); Frames(4);
            var (remark, lines, numbers) = Assert.Single(Clip());
            return (remark, lines, numbers);
        }
        // Shift+Cmd+C: both, X and then Y
        public (string Remark, string[] Lines, int[] Numbers)[] CopiedBoth()
        {
            M.Input.KeyDown(Cmd); Frames(1);
            M.Input.KeyDown(Shift); Frames(1);
            M.Input.KeyDown(KeyC); Frames(2);
            M.Input.KeyUp(KeyC); Frames(3);
            M.Input.KeyUp(Shift); Frames(1);
            M.Input.KeyUp(Cmd); Frames(4);
            return Clip();
        }
        // What is on the clipboard: each curve's remark, the lines after it and their numbers
        public (string Remark, string[] Lines, int[] Numbers)[] Clip()
        {
            var text = System.Text.Encoding.ASCII.GetString(M.Host.Clipboard);
            Assert.EndsWith("\n", text);
            var all = text.TrimEnd('\n').Split('\n');
            var starts = Enumerable.Range(0, all.Length).Where(i => all[i].StartsWith("; ") || all[i].StartsWith("' ")).ToArray();
            Assert.Equal(0, starts[0]);
            return [.. starts.Select((from, n) =>
            {
                var lines = all[(from + 1)..(n + 1 < starts.Length ? starts[n + 1] : all.Length)];
                var numbers = lines.Where(l => !l.EndsWith(':')).SelectMany(l => l[(l.LastIndexOf(' ') + 1)..].Split(',')).Select(int.Parse).ToArray();
                return (all[from], lines, numbers);
            })];
        }
        // A pixel of its window's contents
        public uint Pixel(int x, int y)
        {
            var (top, left) = NovaOSTests.FrontOrigin(M);
            return M.Screen[(top + y) * M.Video.ScreenWidth + left + x] & 0xFFFFFF;
        }
        public void Dispose() => M.Dispose();
    }

    // Its controls' places: at the top of the right side the curve chosen (X, Y), the shapes under it; then a row
    // each, a stepper's < at its left and > at its right, the segments of a row sharing it; Test, Copy and Copy Both
    // at the bottom
    private static (int X, int Y) Curve(int n) => (432 + n * 158 / 2 + 40, 18);
    private static (int X, int Y) Shape(int n) => (352 + n * 238 / 4 + 20, 44);
    private static (int X, int Y) Less(int row) => (432 + 8, 60 + row * 24 + 10);
    private static (int X, int Y) More(int row) => (432 + 158 - 8, 60 + row * 24 + 10);
    private static (int X, int Y) Segment(int row, int n, int of) => (432 + n * 158 / of + 158 / of / 2, 60 + row * 24 + 10);
    private const int Entries = 0, Waves = 1, Height = 2, Range = 3, Begins = 4, Entry = 5, For = 6;
    private static readonly (int X, int Y) Test = (352 + 36, 247), Both = (508 + 41, 247);
    // The diagram: its inside, and its middle (the ball's, when both curves are at theirs)
    private const int InX = 12, InY = 16, InW = 326, InH = 191, MidX = InX + InW / 2, MidY = InY + InH / 2;
    private const uint Orange = 0xFF9900;

    [Fact]
    public void A_sine_of_256_words_is_copied_as_an_assembler_reads_it_eight_numbers_a_line()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; X: Sine: 256 entries, 1 wave, -127 to 127, 512 bytes", remark);
            Assert.Equal("curve_x:", lines[0]);
            Assert.Equal("        dc.w    0,3,6,9,12,16,19,22", lines[1]);
            Assert.Equal("        dc.w    25,28,31,34,37,40,43,46", lines[2]);
            Assert.Equal(33, lines.Length);
            Assert.Equal(Enumerable.Range(0, 256).Select(i => (int)Math.Round(127 * Math.Sin(2 * Math.PI * i / 256), MidpointRounding.ToEven)), numbers);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_shape_the_entries_the_waves_the_height_and_the_range_make_the_table()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (x, y) = Shape(1);                              // a triangle …
            s.Press(x, y);
            for (var i = 0; i < 4; i++)                         // … of 16 entries …
            {
                (x, y) = Less(Entries);
                s.Press(x, y);
            }
            (x, y) = Less(Height);                              // … 100 high
            s.Press(x, y);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; X: Triangle: 16 entries, 1 wave, -100 to 100, 32 bytes", remark);
            Assert.Equal(new[] { 0, 25, 50, 75, 100, 75, 50, 25, 0, -25, -50, -75, -100, -75, -50, -25 }, numbers);
            Assert.Equal(3, lines.Length);
            (x, y) = Less(Entries);                             // (no fewer than 16)
            s.Press(x, y);
            Assert.Equal(16, s.Copied().Numbers.Length);

            (x, y) = Segment(Range, 1, 2);                      // from 0: 0 to 200
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; X: Triangle: 16 entries, 1 wave, 0 to 200, 32 bytes", remark);
            Assert.Equal(new[] { 100, 125, 150, 175, 200, 175, 150, 125, 100, 75, 50, 25, 0, 25, 50, 75 }, numbers);

            (x, y) = Shape(3);                                  // a square, two waves of it
            s.Press(x, y);
            (x, y) = More(Waves);
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; X: Square: 16 entries, 2 waves, 0 to 200, 32 bytes", remark);
            Assert.Equal(new[] { 200, 200, 200, 200, 0, 0, 0, 0, 200, 200, 200, 200, 0, 0, 0, 0 }, numbers);

            (x, y) = Shape(2);                                  // a saw: a ramp from the bottom to the top
            s.Press(x, y);
            (x, y) = Less(Waves);
            s.Press(x, y);
            numbers = s.Copied().Numbers;
            Assert.Equal(Enumerable.Range(0, 16).Select(i => (int)Math.Round(i * 12.5 - 100, MidpointRounding.ToEven) + 100), numbers);

            (x, y) = Shape(0);                                  // a quarter of a sine: up to its top, not reached
            s.Press(x, y);
            (x, y) = Segment(Range, 0, 2);
            s.Press(x, y);
            (x, y) = Less(Waves);
            s.Press(x, y);
            (x, y) = Less(Waves);
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; X: Sine: 16 entries, 1/4 wave, -100 to 100, 32 bytes", remark);
            Assert.Equal(Enumerable.Range(0, 16).Select(i => (int)Math.Round(100 * Math.Sin(Math.PI / 2 * i / 16), MidpointRounding.ToEven)), numbers);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_entry_is_a_byte_a_word_or_a_long_and_the_table_is_DATA_for_Basic()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (x, y) = More(Height);                          // 255 high: more than a byte holds
            s.Press(x, y);
            (x, y) = Segment(Entry, 0, 3);                      // bytes
            s.Press(x, y);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; X: Sine: 256 entries, 1 wave, -127 to 127, 256 bytes, cut to fit a byte", remark);
            Assert.StartsWith("        dc.b    0,3,6,9,", lines[1]);
            Assert.Equal((-127, 127), (numbers.Min(), numbers.Max()));
            (x, y) = Segment(Entry, 2, 3);                      // longs
            s.Press(x, y);
            (remark, lines, numbers) = s.Copied();
            Assert.Equal("; X: Sine: 256 entries, 1 wave, -255 to 255, 1024 bytes", remark);
            Assert.StartsWith("        dc.l    0,6,13,19,", lines[1]);
            Assert.StartsWith("        dc.l    ", lines[2]);
            (x, y) = Segment(For, 1, 2);                        // Basic
            s.Press(x, y);
            (remark, lines, numbers) = s.Copied();
            Assert.Equal("' X: Sine: 256 entries, 1 wave, -255 to 255, 1024 bytes", remark);   // (a remark as Basic has them)
            Assert.StartsWith("DATA 0,6,13,19,", lines[0]);
            Assert.StartsWith("DATA ", lines[31]);
            Assert.Equal(32, lines.Length);
            Assert.Equal(256, numbers.Length);
            (x, y) = (432 + 158 / 4, 60 + Begins * 24 + 10);    // begins a quarter of a wave on: a cosine
            s.Press(x, y);
            numbers = s.Copied().Numbers;
            Assert.InRange(numbers[0], 240, 255);
            Assert.InRange(numbers[64], -60, 60);
            Assert.InRange(numbers[128], -255, -240);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Two_curves_X_and_Y_are_made_each_on_its_own_and_copied_one_or_both()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (x, y) = Curve(1);                              // Y: a sine too, 63 high, begun a quarter of a wave on
            s.Press(x, y);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; Y: Sine: 256 entries, 1 wave, -63 to 63, 512 bytes", remark);
            Assert.Equal("curve_y:", lines[0]);
            Assert.Equal(Enumerable.Range(0, 256).Select(i => (int)Math.Round(63 * Math.Cos(2 * Math.PI * i / 256), MidpointRounding.ToEven)), numbers);
            (x, y) = More(Waves);                               // two waves of it, a triangle: Y's alone
            s.Press(x, y);
            (x, y) = Shape(1);
            s.Press(x, y);
            Assert.Equal("; Y: Triangle: 256 entries, 2 waves, -63 to 63, 512 bytes", s.Copied().Remark);
            (x, y) = Curve(0);                                  // X is as it was, and its controls show it
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; X: Sine: 256 entries, 1 wave, -127 to 127, 512 bytes", remark);
            Assert.Equal(Enumerable.Range(0, 256).Select(i => (int)Math.Round(127 * Math.Sin(2 * Math.PI * i / 256), MidpointRounding.ToEven)), numbers);
            for (var i = 0; i < 2; i++)                         // X of 64 entries: Y keeps its 256
            {
                (x, y) = Less(Entries);
                s.Press(x, y);
            }

            (x, y) = Both;                                      // both: X and then Y, each under its name
            s.Press(x, y);
            var both = s.Clip();
            Assert.Equal(2, both.Length);
            Assert.Equal("; X: Sine: 64 entries, 1 wave, -127 to 127, 128 bytes", both[0].Remark);
            Assert.Equal(("curve_x:", 9, 64), (both[0].Lines[0], both[0].Lines.Length, both[0].Numbers.Length));
            Assert.Equal("; Y: Triangle: 256 entries, 2 waves, -63 to 63, 512 bytes", both[1].Remark);
            Assert.Equal(("curve_y:", 33, 256), (both[1].Lines[0], both[1].Lines.Length, both[1].Numbers.Length));
            Assert.Equal((0, 63, -63), (both[1].Numbers[32], both[1].Numbers[0], both[1].Numbers[64]));    // (a quarter on: from its top)
            (remark, _, numbers) = s.Copied();                  // (and the one chosen is X still)
            Assert.Equal(("; X: Sine: 64 entries, 1 wave, -127 to 127, 128 bytes", 64), (remark, numbers.Length));

            (x, y) = Segment(Entry, 0, 3);                      // an entry's size is both's, as is what they are for
            s.Press(x, y);
            (x, y) = Segment(For, 1, 2);
            s.Press(x, y);
            both = s.CopiedBoth();                              // (Shift+Cmd+C)
            Assert.Equal("' X: Sine: 64 entries, 1 wave, -127 to 127, 64 bytes", both[0].Remark);
            Assert.Equal("' Y: Triangle: 256 entries, 2 waves, -63 to 63, 256 bytes", both[1].Remark);
            Assert.All(both.SelectMany(c => c.Lines), l => Assert.StartsWith("DATA ", l));
            Assert.Equal((8, 32), (both[0].Lines.Length, both[1].Lines.Length));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Both_curves_are_drawn_in_one_diagram_and_Test_moves_a_ball_as_they_take_it_a_step_a_frame()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var accent = s.Pixel(436, 247);                     // (the look's accent: the default button's face)
            // the ball's (or a curve's) pixels in the diagram, by colour: how many, and their middle from the diagram's
            (int N, double X, double Y) Inked(uint colour)
            {
                int n = 0; long sx = 0, sy = 0;
                for (var py = InY; py < InY + InH; py++)
                    for (var px = InX; px < InX + InW; px++)
                        if (s.Pixel(px, py) == colour) { n++; sx += px - MidX; sy += py - MidY; }
                return (n, n == 0 ? 0 : (double)sx / n, n == 0 ? 0 : (double)sy / n);
            }
            Assert.InRange(Inked(accent).N, 300, 4000);         // X's curve, in the accent, and Y's in orange
            Assert.InRange(Inked(Orange).N, 300, 4000);

            s.Press(Test.X, Test.Y);                            // the test: the curves away, a ball
            Assert.Equal(0, Inked(Orange).N);
            var a = Inked(accent);
            Assert.InRange(a.N, 40, 90);                        // (nine pixels across, round)
            // X a sine 127 high and Y a cosine 63 high (down the screen): round an oval, a quarter of it in 64 frames,
            // back where it was after 256
            Assert.InRange(a.X * a.X / (127 * 127) + a.Y * a.Y / (63 * 63), 0.9, 1.1);
            s.Frames(64);
            var b = Inked(accent);
            Assert.InRange(b.X / 127 - a.Y / 63, -0.06, 0.06);
            Assert.InRange(b.Y / 63 + a.X / 127, -0.06, 0.06);
            s.Frames(192);
            var c = Inked(accent);
            Assert.InRange(c.X - a.X, -0.01, 0.01);
            Assert.InRange(c.Y - a.Y, -0.01, 0.01);

            var (x, y) = More(Height);                          // the controls work on: X 511 high is too wide to fit, and
            s.Press(x, y);                                      // is drawn smaller (Y with it): the ball stays in the diagram
            s.Press(x, y);
            Assert.Equal("; X: Sine: 256 entries, 1 wave, -511 to 511, 512 bytes", s.Copied().Remark);
            var far = 0.0;
            for (var i = 0; i < 16; i++)
            {
                s.Frames(16);
                var d = Inked(accent);
                Assert.InRange(d.N, 40, 90);
                far = Math.Max(far, Math.Abs(d.X));
                Assert.InRange(Math.Abs(d.Y), 0, 21);           // (1022 across 314 pixels: 63 is 19 of them)
            }
            Assert.InRange(far, 140, 158);

            s.Press(Test.X, Test.Y);                            // Stop: the curves again
            Assert.InRange(Inked(Orange).N, 100, 4000);
            s.M.Input.Text(" "); s.Frames(12);                  // Space starts it too
            Assert.Equal(0, Inked(Orange).N);
            Assert.InRange(Inked(accent).N, 40, 90);
        }
        finally { Directory.Delete(dir, true); }
    }
}
