using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Curves (HD/system/apps/curves.s): tables of numbers for a program, made by eye and copied as a source
/// reads them.</summary>
[Collection(nameof(CpuCollection))]
public class CurvesTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private const int Cmd = 0xE3, KeyC = 0x06;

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
        // Cmd+C: the table, as it is copied: its remark, then the lines of its numbers
        public (string Remark, string[] Lines, int[] Numbers) Copied()
        {
            M.Input.KeyDown(Cmd); Frames(1);
            M.Input.KeyDown(KeyC); Frames(2);
            M.Input.KeyUp(KeyC); Frames(3);
            M.Input.KeyUp(Cmd); Frames(4);
            var text = System.Text.Encoding.ASCII.GetString(M.Host.Clipboard);
            Assert.EndsWith("\n", text);
            var lines = text.TrimEnd('\n').Split('\n');
            var numbers = lines[1..].SelectMany(l => l[(l.LastIndexOf(' ') + 1)..].Split(',')).Select(int.Parse).ToArray();
            return (lines[0], lines[1..], numbers);
        }
        public void Dispose() => M.Dispose();
    }

    // Its controls' places: the shapes across the top of the right side; under them a row each, a stepper's < at
    // its left and > at its right, the segments of a row sharing it
    private static (int X, int Y) Shape(int n) => (352 + n * 238 / 4 + 20, 20);
    private static (int X, int Y) Less(int row) => (432 + 8, 40 + row * 26 + 10);
    private static (int X, int Y) More(int row) => (432 + 158 - 8, 40 + row * 26 + 10);
    private static (int X, int Y) Segment(int row, int n, int of) => (432 + n * 158 / of + 158 / of / 2, 40 + row * 26 + 10);
    private const int Entries = 0, Waves = 1, Height = 2, Range = 3, Begins = 4, Entry = 5, For = 6;

    [Fact]
    public void A_sine_of_256_words_is_copied_as_an_assembler_reads_it_eight_numbers_a_line()
    {
        var dir = Drive();
        try
        {
            using var s = new Session(dir);
            var (remark, lines, numbers) = s.Copied();
            Assert.Equal("; Sine: 256 entries, 1 wave, -127 to 127, 512 bytes", remark);
            Assert.Equal("curve:  dc.w    0,3,6,9,12,16,19,22", lines[0]);
            Assert.Equal("        dc.w    25,28,31,34,37,40,43,46", lines[1]);
            Assert.Equal(32, lines.Length);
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
            Assert.Equal("; Triangle: 16 entries, 1 wave, -100 to 100, 32 bytes", remark);
            Assert.Equal(new[] { 0, 25, 50, 75, 100, 75, 50, 25, 0, -25, -50, -75, -100, -75, -50, -25 }, numbers);
            Assert.Equal(2, lines.Length);
            (x, y) = Less(Entries);                             // (no fewer than 16)
            s.Press(x, y);
            Assert.Equal(16, s.Copied().Numbers.Length);

            (x, y) = Segment(Range, 1, 2);                      // from 0: 0 to 200
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; Triangle: 16 entries, 1 wave, 0 to 200, 32 bytes", remark);
            Assert.Equal(new[] { 100, 125, 150, 175, 200, 175, 150, 125, 100, 75, 50, 25, 0, 25, 50, 75 }, numbers);

            (x, y) = Shape(3);                                  // a square, two waves of it
            s.Press(x, y);
            (x, y) = More(Waves);
            s.Press(x, y);
            (remark, _, numbers) = s.Copied();
            Assert.Equal("; Square: 16 entries, 2 waves, 0 to 200, 32 bytes", remark);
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
            Assert.Equal("; Sine: 16 entries, 1/4 wave, -100 to 100, 32 bytes", remark);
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
            Assert.Equal("; Sine: 256 entries, 1 wave, -127 to 127, 256 bytes, cut to fit a byte", remark);
            Assert.StartsWith("curve:  dc.b    0,3,6,9,", lines[0]);
            Assert.Equal((-127, 127), (numbers.Min(), numbers.Max()));
            (x, y) = Segment(Entry, 2, 3);                      // longs
            s.Press(x, y);
            (remark, lines, numbers) = s.Copied();
            Assert.Equal("; Sine: 256 entries, 1 wave, -255 to 255, 1024 bytes", remark);
            Assert.StartsWith("curve:  dc.l    0,6,13,19,", lines[0]);
            Assert.StartsWith("        dc.l    ", lines[1]);
            (x, y) = Segment(For, 1, 2);                        // Basic
            s.Press(x, y);
            (remark, lines, numbers) = s.Copied();
            Assert.StartsWith("DATA 0,6,13,19,", lines[0]);
            Assert.StartsWith("DATA ", lines[31]);
            Assert.Equal(256, numbers.Length);
            (x, y) = (432 + 158 / 4, 147 + 7);                  // begins a quarter of a wave on: a cosine
            s.Press(x, y);
            numbers = s.Copied().Numbers;
            Assert.InRange(numbers[0], 240, 255);
            Assert.InRange(numbers[64], -60, 60);
            Assert.InRange(numbers[128], -255, -240);
        }
        finally { Directory.Delete(dir, true); }
    }
}
