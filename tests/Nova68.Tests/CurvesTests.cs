using System.Buffers.Binary;
using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Curves (HD/system/apps/curves.s): tables of numbers for a program, made by eye and copied as a source
/// reads them: two of them, X and Y, drawn together and tried as a ball's way; drawn by hand, typed, kept in a file.</summary>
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

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "curves.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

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
        private uint _app;
        /// <summary>NovaOS with Curves open (or, <paramref name="again"/>, with what it had when it was shut down).</summary>
        public Session(string dir, bool again = false)
        {
            M.Host.AppLoaded += (_, a) => _app = a;
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(dir);
            if (!again) M.Host.BootPath = "system/apps/curves.app";
            M.Reset();
            Frames(90);
        }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        /// <summary>What the line under the diagram says was done, or null while it says what the curve is.</summary>
        public string? Said => Long("said") is var at and not 0 ? Text((uint)at) : null;
        public string Title => Text(At("title"));
        private string Text(uint at) { var e = at; while (M.Bus.Read8(e) != 0) e++; return Encoding.UTF8.GetString(M.Bus.Ram, (int)at, (int)(e - at)); }
        public void Key(int code, params int[] held)
        {
            foreach (var h in held) { M.Input.KeyDown(h); Frames(1); }
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var h in held) M.Input.KeyUp(h);
            Frames(4);
        }
        /// <summary>A number typed in a stepper's place: a click on it, the number, Return.</summary>
        public void Type((int X, int Y) at, string number)
        {
            Press(at.X, at.Y);
            M.Input.Text(number); Frames(10);
            Key(0x28);
        }
        /// <summary>A shape chosen from the popup's menu.</summary>
        public void Choose(int shape)
        {
            Press(Popup.X, Popup.Y);
            Press(Popup.X, 42 + shape * 16 + 8);
        }
        /// <summary>The button pressed in the diagram and drawn along these places of it (from its inside's top left).</summary>
        public void Draw(params (int X, int Y)[] way)
        {
            var (top, left) = NovaOSTests.FrontOrigin(M);
            M.Input.MouseMove(left + InX + way[0].X, top + InY + way[0].Y); Frames(3);
            M.Input.MouseButton(0, true); Frames(3);
            foreach (var (x, y) in way.Skip(1)) { M.Input.MouseMove(left + InX + x, top + InY + y); Frames(5); }
            M.Input.MouseButton(0, false); Frames(5);
        }
        /// <summary>A menu of its own opened (its name at <paramref name="menu"/> in the bar) and an item of it chosen.</summary>
        private void Item(int menu, int y)
        {
            foreach (var (mx, my) in new[] { (menu, 8), (menu + 20, y) })
            {
                M.Input.MouseMove(mx, my); Frames(8);
                M.Input.MouseButton(0, true); Frames(3);
                M.Input.MouseButton(0, false); Frames(10);
            }
        }
        public void Smooth() => Item(341, 94);
        public void ExportTable() => Item(307, 128);
        /// <summary>NovaOS shut down: it makes way as it does for a program, and what is open is kept.</summary>
        public void ShutDown()
        {
            Assert.True(M.Host.PressPower()); Frames(30);
            Key(0x28); Frames(60);
            Assert.True(M.Host.PoweredOff);
        }
        /// <summary>The file sheet's name typed (it replaces the one given) and saved.</summary>
        public void SaveAs(string name) { M.Input.Text(name); Frames(12); Key(0x28); Frames(10); }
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

    // Its controls' places, a row each 20 apart: the curve (X, Y, Z), its shape (a popup), then a stepper's < at its left
    // and > at its right, the segments of a row sharing it; Test, Copy and Copy Both at the bottom
    private static int Row(int row) => 4 + row * 20 + 9;
    private static (int X, int Y) Curve(int n) => (432 + n * 158 / 3 + 26, Row(0));
    private static readonly (int X, int Y) Popup = (500, Row(1));
    private static (int X, int Y) Less(int row) => (432 + 8, Row(row));
    private static (int X, int Y) More(int row) => (432 + 158 - 8, Row(row));
    private static (int X, int Y) Middle(int row) => (432 + 79, Row(row));
    private static (int X, int Y) Segment(int row, int n, int of) => (432 + n * 158 / of + 158 / of / 2, Row(row));
    private const int Entries = 2, Waves = 3, Height = 4, Range = 5, Begins = 6, Second = 7, Each = 8, Entry = 9, For = 10, Example = 11;
    private static readonly (int X, int Y) SecondWaves = (432 + 38, Row(Second)), SecondHeight = (513 + 38, Row(Second));
    private static readonly (int X, int Y) Test = (352 + 36, 256), Both = (508 + 41, 256);
    private const int Sine = 0, Triangle = 1, Saw = 2, Square = 3, Bounce = 4, Drop = 5, EaseIn = 6, EaseOut = 7, EaseBoth = 8, Drawn = 9;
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
            int x, y;
            s.Choose(Triangle);                                 // a triangle …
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

            s.Choose(Square);                                     // a square, two waves of it
            (x, y) = More(Waves);
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; X: Square: 16 entries, 2 waves, 0 to 200, 32 bytes", remark);
            Assert.Equal(new[] { 200, 200, 200, 200, 0, 0, 0, 0, 200, 200, 200, 200, 0, 0, 0, 0 }, numbers);

            s.Choose(Saw);                                     // a saw: a ramp from the bottom to the top
            (x, y) = Less(Waves);
            s.Press(x, y);
            numbers = s.Copied().Numbers;
            Assert.Equal(Enumerable.Range(0, 16).Select(i => (int)Math.Round(i * 12.5 - 100, MidpointRounding.ToEven) + 100), numbers);

            s.Choose(Sine);                                     // a quarter of a sine: up to its top, not reached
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
            (x, y) = (432 + 158 / 4, Row(Begins));    // begins a quarter of a wave on: a cosine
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
            s.Choose(Triangle);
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
            var accent = s.Pixel(436, 256);                     // (the look's accent: the default button's face)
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

    /// <summary>The table a curve is, worked out here once more.</summary>
    private static int[] Table(Func<double, double> shape, int n, double waves, int height, bool once = false, double waves2 = 0, int height2 = 0) =>
        [.. Enumerable.Range(0, n).Select(i =>
        {
            var t = waves * i / (once ? n - 1 : n);
            t = once && i == n - 1 && t == Math.Floor(t) ? 1 : t - Math.Floor(t);
            return (int)Math.Round(height * shape(t) + height2 * Math.Sin(2 * Math.PI * waves2 * i / n), MidpointRounding.ToEven);
        })];

    private static void Near(int[] wanted, int[] got)           // (a last digit's rounding apart, at a half)
    {
        Assert.Equal(wanted.Length, got.Length);
        for (var i = 0; i < wanted.Length; i++) Assert.InRange(got[i], wanted[i] - 1, wanted[i] + 1);
    }

    [Fact]
    public void A_ball_bounces_or_falls_to_rest_and_an_ease_ends_where_it_is_going()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (x, y) = Less(Height);                          // 100 high
            s.Press(x, y);
            s.Choose(Bounce);                                   // on the floor (the largest number) at first, up, and down
            var (remark, _, n) = s.Copied();
            Assert.Equal("; X: Bounce: 256 entries, 1 wave, -100 to 100, 512 bytes", remark);
            Near(Table(t => 1 - 8 * t * (1 - t), 256, 1, 100), n);
            Assert.Equal((100, -100), (n[0], n[128]));

            s.Choose(Drop);                                     // from the top to the floor, three bounces, at rest there
            (remark, _, n) = s.Copied();
            Assert.Equal("; X: Drop: 256 entries, 1 wave, -100 to 100, 512 bytes", remark);
            Assert.Equal((-100, 100), (n[0], n[255]));
            static double Fall(double t)                        // (down, and up again a quarter, a sixteenth and a 64th of the way)
            {
                foreach (var (until, middle, top) in new[] { (1.0, 0.0, 0.0), (2, 1.5, 0.75), (2.5, 2.25, 0.9375) })
                    if (t * 2.75 < until) return 2 * (Math.Pow(t * 2.75 - middle, 2) + top) - 1;
                return 2 * (Math.Pow(t * 2.75 - 2.625, 2) + 0.984375) - 1;
            }
            Near(Table(Fall, 256, 1, 100, once: true), n);

            s.Choose(EaseIn);
            Near(Table(t => 2 * t * t * t - 1, 256, 1, 100, once: true), n = s.Copied().Numbers);
            Assert.Equal((-100, -100, 100), (n[0], n[10], n[255]));
            s.Choose(EaseOut);
            Near(Table(t => 1 - 2 * Math.Pow(1 - t, 3), 256, 1, 100, once: true), n = s.Copied().Numbers);
            Assert.Equal((-100, 100, 100), (n[0], n[245], n[255]));
            s.Choose(EaseBoth);
            (remark, _, n) = s.Copied();
            Assert.Equal("; X: Ease in and out: 256 entries, 1 wave, -100 to 100, 512 bytes", remark);
            Near(Table(t => t < 0.5 ? 8 * t * t * t - 1 : 1 - 8 * Math.Pow(1 - t, 3), 256, 1, 100, once: true), n);
            Assert.Equal((-100, 100), (n[0], n[255]));

            s.Press(Popup.X, Popup.Y);                          // the menu open, and closed by a press beside it: as it was
            Assert.NotEqual(0, s.Word("shape"));
            s.Press(100, 100);
            Assert.Equal(0, s.Word("shape"));
            Assert.Equal(remark, s.Copied().Remark);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_second_wave_is_added_on_and_numbers_are_typed_in_a_steppers_place()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type(Middle(Entries), "200");                     // any number, not the steppers' choices alone
            s.Type(Middle(Height), "90");
            Assert.Equal(Table(t => Math.Sin(2 * Math.PI * t), 200, 1, 90), s.Copied().Numbers);
            s.Type(SecondHeight, "20");                         // three waves 20 high on it
            var (remark, _, n) = s.Copied();
            Assert.Equal("; X: Sine: 200 entries, 1 wave, 3 waves 20 high, -110 to 110, 400 bytes", remark);
            Assert.Equal(Table(t => Math.Sin(2 * Math.PI * t), 200, 1, 90, waves2: 3, height2: 20), n);

            s.Press(SecondWaves.X, SecondWaves.Y);              // Tab goes on: its waves, its height, the entries a frame
            s.M.Input.Text("2.5"); s.Frames(8);
            s.Key(0x2B);
            s.M.Input.Text("7"); s.Frames(6);
            s.Key(0x2B);
            Assert.Equal(15, s.Word("editing"));
            s.Key(0x29);                                        // (Esc: as it was)
            Assert.Equal(0, s.Word("editing"));
            Assert.Equal("; X: Sine: 200 entries, 1 wave, 2.5 waves 7 high, -97 to 97, 400 bytes", s.Copied().Remark);

            s.Type(Middle(Waves), "1/4");                       // parts of a wave: quarters
            Assert.Contains(" 1/4 wave, ", s.Copied().Remark);
            s.Type(Middle(Waves), "1.3");
            Assert.Contains(" 1.25 waves, ", s.Copied().Remark);
            s.Type(Middle(Waves), "x");                         // no number: as it was
            Assert.Contains(" 1.25 waves, ", s.Copied().Remark);
            s.Type(Middle(Entries), "99999");                   // no more, and no fewer, than there may be
            Assert.Equal(4096, s.Copied().Numbers.Length);
            s.Type(Middle(Entries), "0");
            Assert.Equal(2, s.Copied().Numbers.Length);
            s.Type(Middle(Entries), "200");
            var (x, y) = More(Entries);                         // the choice after 200, and the one before that
            s.Press(x, y);
            Assert.Equal(256, s.Copied().Numbers.Length);
            (x, y) = Less(Entries);
            s.Press(x, y);
            Assert.Equal(128, s.Copied().Numbers.Length);

            s.Type(Middle(Height), "120");                      // a byte holds 127: the second wave is cut first
            (x, y) = Segment(Entry, 0, 3);
            s.Press(x, y);
            s.Type(SecondHeight, "50");
            Assert.EndsWith(" 50 high, -127 to 127, 128 bytes, cut to fit a byte", s.Copied().Remark);
            (x, y) = Segment(Entry, 2, 3);
            s.Press(x, y);
            s.Type(Middle(Height), "1000000");                  // (a long: as high as it is typed)
            s.Type(SecondHeight, "0");
            s.Type(Middle(Waves), "1");
            (remark, _, n) = s.Copied();
            Assert.Equal("; X: Sine: 128 entries, 1 wave, -1000000 to 1000000, 512 bytes", remark);
            Assert.Equal((1000000, -1000000), (n[32], n[96]));

            s.Press(Middle(Height).X, Middle(Height).Y);        // a number typed and a press somewhere else: that is it
            s.M.Input.Text("60"); s.Frames(6);
            (x, y) = Segment(Range, 1, 2);
            s.Press(x, y);
            Assert.Equal("; X: Sine: 128 entries, 1 wave, 0 to 120, 512 bytes", s.Copied().Remark);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_curve_is_drawn_by_hand_smoothed_and_taken_back()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var sine = s.Copied().Numbers;
            Assert.Equal("Copied: paste it into a source", s.Said);
            // a straight line drawn from the diagram's lower left to its upper middle: the rest of the sine stays
            s.Draw((0, InH - 1), (80, 95), (InW / 2, 0));
            Assert.Equal(Drawn, s.Long("shape"));
            var (remark, _, n) = s.Copied();
            Assert.Equal("; X: Drawn: 256 entries, 1 wave, -127 to 127, 512 bytes", remark);
            for (var i = 0; i <= 128; i++) Assert.InRange(n[i], -127 + i * 254 / 128.0 - 5, -127 + i * 254 / 128.0 + 5);
            Assert.True(Enumerable.Range(1, 126).All(i => n[i] >= n[i - 1]));
            for (var i = 130; i < 256; i++) Assert.InRange(n[i], sine[i] - 1, sine[i] + 1);

            s.Draw((InW - 1, InH + 40));                        // past the diagram: not drawn there (a press outside it)
            Assert.Equal(n, s.Copied().Numbers);
            s.Draw((InW - 60, 20), (InW + 50, -30));            // begun in it and held past its corner: no further than its edge
            var edge = s.Copied().Numbers;
            Assert.Equal(127, edge[255]);
            Assert.Equal(n[..200], edge[..200]);

            var smoothed = n;                                   // Smooth: the leap where the line ends is a slope
            s.Key(0x1D, Cmd);                                   // (Cmd+Z: that stroke taken back)
            Assert.Equal(n, s.Copied().Numbers);
            int Leap(int[] t) => Enumerable.Range(1, 255).Max(i => Math.Abs(t[i] - t[i - 1]));
            Assert.InRange(Leap(n), 100, 254);
            s.Smooth();  
            smoothed = s.Copied().Numbers;
            Assert.InRange(Leap(smoothed), 10, 70);
            Assert.Equal(n[0], smoothed[0]);                    // (its ends stay; the last entry is a point from the end)
            Assert.InRange(smoothed[255], n[255] - 8, n[255] + 8);

            s.Choose(Triangle);                                 // another shape, and Drawn again: as it was drawn
            s.Choose(Drawn);
            Assert.Equal(smoothed, s.Copied().Numbers);
            for (var i = 0; i < 4; i++) s.Key(0x1D, Cmd);       // all of it taken back: the sine
            Assert.Equal(sine, s.Copied().Numbers);
            s.Key(0x1D, Cmd);
            Assert.Equal("Nothing to take back", s.Said);
            Assert.Equal(sine, s.Copied().Numbers);
            s.Smooth();                                         // (Smooth is a drawn one's)
            Assert.Equal("Smooth is for a curve drawn by hand", s.Said);
            Assert.Equal(sine, s.Copied().Numbers);

            // a curve with a second wave drawn on: its points are the two together, as high as both
            s.Type(SecondHeight, "31");
            var both = s.Copied().Numbers;
            s.Draw((10, 100));
            var (is158, _, on) = s.Copied();
            Assert.Equal("; X: Drawn: 256 entries, 1 wave, -158 to 158, 512 bytes", is158);
            for (var i = 12; i < 256; i++) Assert.InRange(on[i], both[i] - 1, both[i] + 1);

            // Y drawn on, four times as many entries as X has: X stays
            var (x, y) = Curve(1);
            s.Press(x, y);
            s.Type(Middle(Entries), "64");                      // (the diagram four times over: drawn at the third)
            s.Draw((InW * 5 / 8, InH / 2));
            var third = s.Copied().Numbers;
            Assert.Equal(64, third.Length);
            Assert.InRange(third[32], -2, 2);
            (x, y) = Curve(0);
            s.Press(x, y);
            Assert.Equal(on, s.Copied().Numbers);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_two_are_saved_opened_and_exported_as_a_source_and_as_a_table_for_incbin()
    {
        var dir = Drive();
        try
        {
            int[] x0, y0; string xr, yr;
            using (var s = new Session(dir))
            {
                Assert.Equal("Curves", s.Title);
                s.Draw((20, 30), (90, 160), (200, 80));
                var (x, y) = Curve(1);
                s.Press(x, y);
                s.Choose(Bounce);
                s.Type(Middle(Entries), "100");
                s.Type(Middle(Each), "2");
                var both = s.CopiedBoth();
                (xr, x0, yr, y0) = (both[0].Remark, both[0].Numbers, both[1].Remark, both[1].Numbers);
                s.Key(0x16, Cmd);                               // Cmd+S: no name yet, the file sheet
                Assert.NotEqual(0, s.Word("fs_on"));
                s.SaveAs("swing");
                Assert.Equal("Saved", s.Said);
                Assert.Equal("swing.curves", s.Title);
                var file = File.ReadAllBytes(Path.Combine(dir, "swing.curves"));
                Assert.Equal(16 + 2 * 40 + 2 * 1024, file.Length);
                Assert.Equal("CRVS"u8.ToArray(), file[..4]);
                s.Type(Middle(Entries), "50");                  // changed: a star, until it is saved again
                Assert.Equal("* swing.curves", s.Title);
                s.Type(Middle(Entries), "100");
                s.Key(0x16, Cmd);
                Assert.Equal("swing.curves", s.Title);
                Assert.Equal(file, File.ReadAllBytes(Path.Combine(dir, "swing.curves")));

                s.Key(0x08, Cmd);                               // Cmd+E: the source, beside it under its name
                s.Key(0x28); s.Frames(10);
                Assert.Equal("Saved: swing.s", s.Said);
                s.ExportTable();                                 // the table of the curve chosen (Y), for incbin
                s.Key(0x28); s.Frames(10);
                Assert.Equal("Saved: swing_y.bin", s.Said);
                (x, y) = Segment(For, 1, 2);
                s.Press(x, y);
                s.Key(0x08, Cmd);
                s.Key(0x28); s.Frames(10);
                Assert.Equal("Saved: swing.bas", s.Said);
            }
            // the source is one an assembler takes, and the table the same numbers
            var options = new AssemblerOptions { Format = OutputFormat.Raw };
            var text = "        org 0\n" + File.ReadAllText(Path.Combine(dir, "swing.s"));
            var r = M68kAssembler.AssembleText(text, Path.Combine(dir, "t.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            int[] Words(byte[] b) => [.. Enumerable.Range(0, b.Length / 2).Select(i => (int)BinaryPrimitives.ReadInt16BigEndian(b.AsSpan(i * 2)))];
            Assert.Equal([.. x0, .. y0], Words(r.Output));
            Assert.Equal(y0, Words(File.ReadAllBytes(Path.Combine(dir, "swing_y.bin"))));
            var basic = File.ReadAllLines(Path.Combine(dir, "swing.bas"));
            Assert.StartsWith("' X: Drawn: ", basic[0]);
            Assert.Equal(2 + 32 + 13, basic.Length);

            using (var s = new Session(dir))                    // opened: both as they were
            {
                s.Key(0x12, Cmd);
                s.M.Input.Text("sw"); s.Frames(6);
                s.Key(0x28); s.Frames(10);
                Assert.Equal("swing.curves", s.Title);
                var both = s.CopiedBoth();
                Assert.Equal((xr, yr), (both[0].Remark, both[1].Remark));
                Assert.Equal(x0, both[0].Numbers);
                Assert.Equal(y0, both[1].Numbers);
                s.Press(Test.X, Test.Y);                        // (Y two entries a frame: its 100 are round in 50)
                Assert.Equal(256 * 50 / 2, s.Long("period"));
            }

            // a file that is not one, or whose numbers cannot be, is said not to be; what is there stays
            var good = File.ReadAllBytes(Path.Combine(dir, "swing.curves"));
            foreach (var (name, bad) in new (string, byte[])[]
                     {
                         ("short", good[..100]), ("long", [.. good, 0]), ("magic", [.. "CRVX"u8, .. good[4..]]),
                         ("entries", Put(good, 16 + 12, 5000)), ("none", Put(good, 16 + 12, 0)), ("shape", Put(good, 16 + 40, 10)),
                         ("height", Put(good, 16 + 40 + 20, -1)), ("size", Put(good, 8, 3)),
                     })
            {
                File.WriteAllBytes(Path.Combine(dir, "a.curves"), bad);
                using var s = new Session(dir);
                s.Key(0x12, Cmd);
                s.M.Input.Text("a."); s.Frames(6);
                s.Key(0x28); s.Frames(10);
                Assert.True(s.Said == "That is not a file of curves", name);
                Assert.Equal("; X: Sine: 256 entries, 1 wave, -127 to 127, 512 bytes", s.Copied().Remark);
            }
            static byte[] Put(byte[] b, int at, int v)
            {
                var c = (byte[])b.Clone();
                BinaryPrimitives.WriteInt32BigEndian(c.AsSpan(at), v);
                return c;
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_is_drawn_and_not_saved_is_asked_about_and_kept_when_NovaOS_makes_way()
    {
        var dir = Drive();
        try
        {
            int[] drawn, saw;
            using (var s = new Session(dir))
            {
                s.Type(Middle(Entries), "100");                 // made by the controls alone: soon made again, not asked about
                s.Key(0x11, Cmd);                               // Cmd+N
                Assert.Equal(256, s.Copied().Numbers.Length);
                s.Draw((20, 30), (90, 160), (200, 80));         // drawn by hand: asked about
                drawn = s.Copied().Numbers;
                s.Key(0x11, Cmd);
                s.Frames(10);
                s.Key(0x29); s.Frames(10);                      // (Esc: Cancel)
                Assert.Equal(drawn, s.Copied().Numbers);
                s.ShutDown();
            }
            using (var s = new Session(dir, again: true))       // there again, still with no file
            {
                Assert.Equal(drawn, s.Copied().Numbers);
                Assert.Equal("Curves", s.Title);
                Assert.Equal(1, s.Word("modified"));
                Assert.False(File.Exists(Path.Combine(dir, "system", "curves.kept")));
                s.Key(0x16, Cmd);                               // with a file: a change is saved in it, and it is opened
                s.SaveAs("mine");
                s.Choose(Saw);
                saw = s.Copied().Numbers;
                s.ShutDown();
            }
            using (var s = new Session(dir, again: true))
            {
                Assert.Equal("mine.curves", s.Title);
                Assert.Equal(saw, s.Copied().Numbers);
                s.Key(0x11, Cmd);                               // (saved: a new one at once)
                Assert.Equal("Curves", s.Title);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_test_takes_so_many_entries_a_frame_and_keeps_up_with_the_largest_tables()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            s.Type(Middle(Each), "3");                          // X three entries a frame, Y one
            s.Press(Test.X, Test.Y);
            Assert.Equal(256, s.Long("period"));
            var from = s.Long("step");
            s.Frames(100);
            Assert.InRange((s.Long("step") - from + 256) % 256, 98, 102);
            var (x, y) = Curve(1);
            s.Press(x, y);
            s.Type(Middle(Each), "3");                          // both three: 256 is not a number of threes, 128 of twos
            Assert.Equal(256, s.Long("period"));
            s.Type(Middle(Each), "2");
            (x, y) = Curve(0);
            s.Press(x, y);
            s.Type(Middle(Each), "4");
            Assert.Equal(128, s.Long("period"));

            foreach (var n in new[] { 1, 0 })                   // 4096 entries each, longs: a step a frame still, and the pen
            {                                                   // where the pointer is
                (x, y) = Curve(n);
                s.Press(x, y);
                s.Type(Middle(Entries), "4096");
            }
            from = s.Long("step");
            s.Frames(120);
            Assert.InRange((s.Long("step") - from + 1024) % 1024, 100, 124);
            s.Press(Test.X, Test.Y);
            var (top, left) = NovaOSTests.FrontOrigin(s.M);
            s.M.Input.MouseMove(left + InX + 20, top + InY + 50); s.Frames(4);
            s.M.Input.MouseButton(0, true); s.Frames(6);
            s.M.Input.MouseMove(left + InX + 220, top + InY + 90); s.Frames(6);
            Assert.Equal(InX + 220, s.Long("pen_x"));
            s.M.Input.MouseButton(0, false); s.Frames(6);
        }
        finally { Directory.Delete(dir, true); }
    }

    private const uint Green = 0x009940;

    [Fact]
    public void Z_is_a_third_curve_how_large_the_ball_is_there_from_when_it_is_chosen_until_its_height_is_none()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var accent = s.Pixel(436, 256);
            int Inked(uint colour) => Enumerable.Range(InY, InH).Sum(y => Enumerable.Range(InX, InW).Count(x => s.Pixel(x, y) == colour));
            var green = Inked(Green);                           // (its name alone is not green: it is dim)
            Assert.Equal(0, green);
            var (x, y) = Curve(2);                              // chosen: it is there, round its own size
            s.Press(x, y);
            Assert.StartsWith("Z is how large it is", s.Said);
            Assert.InRange(Inked(Green), 200, 4000);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; Z: Sine: 256 entries, 1 wave, 129 to 383, 512 bytes", remark);
            Assert.Equal("curve_z:", lines[0]);
            Assert.Equal(Table(t => Math.Sin(2 * Math.PI * t), 256, 1, 127).Select(v => v + 256), numbers);

            s.Type(Middle(Height), "300");                      // never nothing, nor less
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; Z: Sine: 256 entries, 1 wave, 1 to 511, 512 bytes, cut to stay over 0", remark);
            Assert.Equal((1, 511), (numbers.Min(), numbers.Max()));
            (x, y) = Segment(Range, 1, 2);                      // from 0: as large as is asked for, 1 at least
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; Z: Sine: 256 entries, 1 wave, 1 to 600, 512 bytes", remark);
            Assert.Equal((1, 600), (numbers.Min(), numbers.Max()));
            (x, y) = Segment(Entry, 0, 3);                      // a byte: 128 is its own size
            s.Press(x, y);
            (x, y) = Segment(Range, 0, 2);
            s.Press(x, y);
            s.Type(Middle(Height), "64");
            Assert.Equal("; Z: Sine: 256 entries, 1 wave, 64 to 192, 256 bytes", s.Copied().Remark);
            var all = s.CopiedBoth();                           // Copy All
            Assert.Equal("Copied, X, Y and Z: paste them into a source", s.Said);
            Assert.Equal(new[] { "curve_x:", "curve_y:", "curve_z:" }, all.Select(c => c.Lines[0]));
            (x, y) = Segment(Entry, 1, 3);
            s.Press(x, y);

            // Test: from half its size to one and a half (its pixels as the square of that)
            s.Type(Middle(Height), "128");
            s.Press(Test.X, Test.Y);
            int least = int.MaxValue, most = 0;
            for (var i = 0; i < 64; i++)
            {
                s.Frames(4);
                var n = Inked(accent);
                (least, most) = (Math.Min(least, n), Math.Max(most, n));
            }
            Assert.InRange(least, 35, 75);                      // (a radius of 4, and of 12 less the light on it)
            Assert.InRange(most, 360, 460);
            Assert.Equal(256, s.Long("period"));
            s.Press(Test.X, Test.Y);

            var count = Inked(Green);                           // none again: X and Y alone, as before
            s.Type(Middle(Height), "0");
            Assert.True(Inked(Green) < count);
            Assert.Equal("; Z: none, always its own size", s.Copied().Remark);
            Assert.Equal(2, s.CopiedBoth().Length);
            s.Press(Test.X, Test.Y);
            Assert.InRange(Inked(accent), 40, 90);
            s.Press(Test.X, Test.Y);
            s.Key(0x1D, Cmd);                                   // (taken back: there again)
            Assert.Equal(3, s.CopiedBoth().Length);

            s.Draw((0, InH - 1), (InW - 1, 0));                 // drawn by hand on its own scale: 0 at the bottom, 512 at the top
            (remark, _, numbers) = s.Copied();
            Assert.StartsWith("; Z: Drawn: 256 entries", remark);
            Assert.InRange(numbers[0], 1, 8);
            Assert.InRange(numbers[128], 250, 262);
            Assert.True(numbers.Min() > 0);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Z_is_saved_and_opened_and_without_it_a_file_is_as_it_always_was()
    {
        var dir = Drive();
        try
        {
            int[][] all; string[] remarks;
            using (var s = new Session(dir))
            {
                s.Key(0x16, Cmd);                               // without Z: one an older Curves opens
                s.SaveAs("two");
                var (x, y) = Curve(2);
                s.Press(x, y);
                s.Choose(Triangle);
                s.Type(Middle(Entries), "90");
                s.Type(Middle(Each), "7");
                s.Draw((20, 30), (90, 160), (200, 80));
                var copied = s.CopiedBoth();
                (all, remarks) = ([.. copied.Select(c => c.Numbers)], [.. copied.Select(c => c.Remark)]);
                s.Key(0x08, Cmd);                               // Cmd+E: all three as a source
                s.Key(0x28); s.Frames(10);
                Assert.Equal("Saved: two.s", s.Said);
                Assert.Contains("curve_z:", File.ReadAllText(Path.Combine(dir, "two.s")));
                s.ExportTable();
                s.Key(0x28); s.Frames(10);
                Assert.Equal("Saved: two_z.bin", s.Said);
                Assert.Equal(180, new FileInfo(Path.Combine(dir, "two_z.bin")).Length);
                s.Key(0x16, Cmd);
            }
            var three = File.ReadAllBytes(Path.Combine(dir, "two.curves"));
            Assert.Equal((16 + 3 * 40 + 3 * 1024, 2), (three.Length, BinaryPrimitives.ReadInt32BigEndian(three.AsSpan(4))));
            using (var s = new Session(dir))
            {
                s.Key(0x12, Cmd);
                s.M.Input.Text("two"); s.Frames(6);
                s.Key(0x28); s.Frames(10);
                Assert.Equal("two.curves", s.Title);
                var copied = s.CopiedBoth();
                Assert.Equal(remarks, copied.Select(c => c.Remark));
                Assert.Equal(all, copied.Select(c => c.Numbers));
                var (x, y) = Curve(2);                          // without it again: a file of the old kind
                s.Press(x, y);
                s.Type(Middle(Height), "0");
                s.Key(0x16, Cmd);
                Assert.Equal("Saved", s.Said);
            }
            var two = File.ReadAllBytes(Path.Combine(dir, "two.curves"));
            Assert.Equal((16 + 2 * 40 + 2 * 1024, 1), (two.Length, BinaryPrimitives.ReadInt32BigEndian(two.AsSpan(4))));

            // its version and its length are to agree, and Z's numbers to be such as may be
            var wrong = (byte[])three.Clone();
            BinaryPrimitives.WriteInt32BigEndian(wrong.AsSpan(4), 1);
            var shape = (byte[])three.Clone();
            BinaryPrimitives.WriteInt32BigEndian(shape.AsSpan(two.Length), 10);
            foreach (var bad in new[] { wrong, shape, three[..two.Length] })
            {
                File.WriteAllBytes(Path.Combine(dir, "a.curves"), bad);
                using var s = new Session(dir);
                s.Key(0x12, Cmd);
                s.M.Input.Text("a."); s.Frames(6);
                s.Key(0x28); s.Frames(10);
                Assert.Equal("That is not a file of curves", s.Said);
                Assert.Equal(2, s.CopiedBoth().Length);
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    /// <summary>What was copied made a program of, as the editor does, and run: where its ball is, frame by frame, from
    /// the middle of the screen; Esc ends it.</summary>
    private static List<(int X, int Y)> Ball(string dir, string text, bool basic, int frames) =>
        [.. Balls(dir, text, basic, frames, false).Select(b => (b.X, b.Y))];

    /// <summary>The same with how many pixels across it is (<paramref name="sized"/>: any number of them).</summary>
    private static List<(int X, int Y, int Size)> Balls(string dir, string text, bool basic, int frames, bool sized)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        byte[] program;
        if (basic)
        {
            File.WriteAllText(Path.Combine(dir, "ball.bas"), text);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "ball.bas"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors) + "\n" + text);
            program = r.Assembly.Output;
        }
        else
        {
            var r = M68kAssembler.AssembleText(text, Path.Combine(dir, "ball.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors) + "\n" + text);
            program = r.Output;
        }
        File.WriteAllBytes(Path.Combine(dir, "ball.n68"), program);
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "ball.n68";
        m.Reset();
        var way = new List<(int, int, int)>();
        for (var f = 0; way.Count < frames && f < frames + 90; f++)
        {
            m.RunFrame();
            if (m.Video.ScreenWidth != 640) continue;
            int left = 640, right = -1, top = 360, bottom = -1;
            for (var y = 0; y < 360; y++)
                for (var x = 0; x < 640; x++)
                    if (m.Screen[y * 640 + x] != m.Screen[0]) (left, right, top, bottom) = (Math.Min(left, x), Math.Max(right, x), Math.Min(top, y), Math.Max(bottom, y));
            if (sized ? right < left || right - left > 100 : right - left is < 15 or > 17 || bottom - top is < 15 or > 17) { Assert.Empty(way); continue; }   // (not begun yet)
            way.Add(((left + right + 1) / 2 - 320, (top + bottom + 1) / 2 - 180, right - left + 1));
        }
        Assert.Equal(frames, way.Count);
        m.Input.KeyDown(0x29);
        for (var f = 0; f < 30; f++) m.RunFrame();
        Assert.True(m.Video.ScreenWidth != 640 || m.Screen.Take(640 * 360).Count(p => p != m.Screen[0]) != 16 * 16 - 32, "Esc did not end it");
        return way;
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void With_the_example_what_is_copied_is_a_program_whose_ball_goes_as_the_curves_say(bool basic)
    {
        var dir = Drive();
        try
        {
            var toRun = new List<Action>();                     // (one machine at a time: run when Curves' is gone)
            using (var s = new Session(dir))
            {
                if (basic) { var (bx, by) = Segment(For, 1, 2); s.Press(bx, by); }
                // the numbers alone, for the test; then with the ball, as the clipboard has it
                (string Text, int[] X, int[] Y) Take()
                {
                    var (x, y) = Segment(Example, 0, 2);
                    s.Press(x, y);
                    var both = s.CopiedBoth();
                    Assert.Equal("Copied, X and then Y: paste them into a source", s.Said);
                    (x, y) = Segment(Example, 1, 2);
                    s.Press(x, y);
                    s.Press(Both.X, Both.Y);
                    Assert.Equal("Copied: a program with a ball, to paste and run", s.Said);
                    return (Encoding.ASCII.GetString(s.M.Host.Clipboard), both[0].Numbers, both[1].Numbers);
                }
                void Follows(string text, int[] xs, int[] ys, int stepX = 1, int stepY = 1, int part = 1, int frames = 60)
                {
                    var way = Ball(dir, text, basic, frames);
                    int midX = (int)Math.Floor((xs.Min() + xs.Max()) / 2.0), midY = (int)Math.Floor((ys.Min() + ys.Max()) / 2.0);
                    var from = Enumerable.Range(0, 4).FirstOrDefault(f => Near(way[0], f), -1);
                    Assert.True(from >= 0, $"begins at {way[0]}\n{text}");
                    for (var f = 0; f < frames; f++) Assert.True(Near(way[f], from + f), $"frame {f}: {way[f]}\n{text}");
                    bool Near((int X, int Y) at, int f) =>
                        Math.Abs(at.X - (xs[f * stepX % xs.Length] - midX) / (double)part) <= 1.01 && Math.Abs(at.Y - (ys[f * stepY % ys.Length] - midY) / (double)part) <= 1.01;
                }

                var (text, xs, ys) = Take();                        // as it opens: a plain program for a sine and a cosine
                Assert.Contains(basic ? "FOR I = 0 TO 255 : READ CX(I) : NEXT" : "        move.w  (a0,d4.l*2),d0\n        ext.l   d0\n        add.l   #316,d0\n", text);
                Assert.DoesNotContain("not 0", text);
                Assert.DoesNotContain("higher", text);
                Assert.DoesNotContain("%", text);
                var plain = (text, xs, ys);
                toRun.Add(() => Follows(plain.text, plain.xs, plain.ys));

                // X of 50 bytes from 0 up, two a frame, Y of 40 entries, three a frame: round again within the test
                var (px, py) = Segment(Range, 1, 2);
                s.Press(px, py);
                s.Type(Middle(Entries), "50");
                s.Type(Middle(Each), "2");
                (px, py) = Segment(Entry, 0, 3);
                s.Press(px, py);
                (px, py) = Curve(1);
                s.Press(px, py);
                s.Type(Middle(Entries), "40");
                s.Type(Middle(Each), "3");
                (text, xs, ys) = Take();
                Assert.Equal((0, 254), (xs.Min(), xs.Max()));       // (a byte without a sign)
                Assert.Contains("not 0", text);
                var bytes = (text, xs, ys);
                toRun.Add(() => Follows(bytes.text, bytes.xs, bytes.ys, 2, 3));

                // both higher than the screen, longs: an eighth of them
                (px, py) = Segment(Entry, 2, 3);
                s.Press(px, py);
                s.Type(Middle(Height), "1000");
                (text, xs, ys) = Take();
                Assert.Contains(basic ? "Y = Y / 8" : "1/8 of it", text);
                var high = (text, xs, ys);
                toRun.Add(() => Follows(high.text, high.xs, high.ys, 2, 3, 8));

                // Y alone (Cmd+C): the ball goes up and down in the middle
                s.Key(KeyC, Cmd);
                text = Encoding.ASCII.GetString(s.M.Host.Clipboard);
                Assert.DoesNotContain(basic ? "CX" : "curve_x", text);
                Assert.Contains("its place down, from", text);
                var one = (text, ys);
                toRun.Add(() => Follows(one.text, [0], one.ys, 1, 3, 8));

                // exported: the program, and kept chosen when NovaOS makes way for it
                s.Key(0x08, Cmd);
                s.Key(0x28); s.Frames(10);
                var file = File.ReadAllText(Path.Combine(dir, basic ? "curve.bas" : "curve.s"));
                Assert.Contains(basic ? "DOUBLE BUFFER" : "rom     ROM_WAITVBL", file);
                Assert.Contains(basic ? "CIRCLEF" : "curve_x:", file);
                s.ShutDown();
            }
            using (var again = new Session(dir, again: true)) Assert.Equal(1, again.Long("example"));
            foreach (var run in toRun) run();
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void With_Z_the_examples_ball_is_as_large_as_its_entries_say(bool basic)
    {
        var dir = Drive();
        try
        {
            var toRun = new List<Action>();
            using (var s = new Session(dir))
            {
                if (basic) { var (bx, by) = Segment(For, 1, 2); s.Press(bx, by); }
                var (x, y) = Curve(2);                          // 40 entries, three a frame, from half its size to one and a half
                s.Press(x, y);
                s.Type(Middle(Entries), "40");
                s.Type(Middle(Each), "3");
                s.Type(Middle(Height), "128");
                foreach (var entry in new[] { 1, 0, 2 })        // words, bytes (128 its own size), longs
                {
                    (x, y) = Segment(Entry, entry, 3);
                    s.Press(x, y);
                    s.Type(Middle(Height), entry == 0 ? "64" : "128");
                    (x, y) = Segment(Example, 0, 2);
                    s.Press(x, y);
                    var numbers = s.CopiedBoth().Select(c => c.Numbers).ToArray();
                    (x, y) = Segment(Example, 1, 2);
                    s.Press(x, y);
                    s.Press(Both.X, Both.Y);
                    Assert.Equal("Copied: a program with a ball, to paste and run", s.Said);
                    var text = Encoding.ASCII.GetString(s.M.Host.Clipboard);
                    Assert.DoesNotContain("%", text);
                    var own = entry == 0 ? 128 : 256;
                    Assert.Contains($"{own} is its own size", text);
                    toRun.Add(() => Sizes(text, numbers[2], own, numbers[0], numbers[1]));
                    s.Key(KeyC, Cmd);                           // Z alone: a ball in the middle
                    var alone = Encoding.ASCII.GetString(s.M.Host.Clipboard);
                    Assert.DoesNotContain("%", alone);
                    Assert.DoesNotContain(basic ? "CX" : "curve_x", alone);
                    if (entry == 1) toRun.Add(() => Sizes(alone, numbers[2], own, [0], [0]));
                }
            }
            foreach (var run in toRun) run();

            void Sizes(string text, int[] zs, int own, int[] xs, int[] ys)
            {
                var way = Balls(dir, text, basic, 60, true);
                var from = Enumerable.Range(0, 4).FirstOrDefault(f => Enumerable.Range(0, 60).All(i => Right(way[i], f + i)), -1);
                Assert.True(from >= 0, string.Join(" ", way.Take(20)) + "\n" + text);
                bool Right((int X, int Y, int Size) at, int f) => Math.Abs(at.Size - 16.0 * zs[f * 3 % zs.Length] / own) <= 2.1
                    && Math.Abs(at.X - (xs[f % xs.Length] - (xs.Min() + xs.Max()) / 2)) <= 1.6 && Math.Abs(at.Y - (ys[f % ys.Length] - (ys.Min() + ys.Max()) / 2)) <= 1.6;
            }
        }
        finally { Directory.Delete(dir, true); }
    }
}
