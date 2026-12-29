using System.Buffers.Binary;
using System.Text.RegularExpressions;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The manual's Your First Game (docs/manual/12-first-game.md): each step is a program in
/// HD/examples/basic/firstgame that does what the chapter says, and what the chapter shows of it is what is in it.</summary>
[Collection(nameof(CpuCollection))]
public class FirstGameTests
{
    private const int Space = 0x2C, Right = 0x4F, Left = 0x50, Down = 0x51, Up = 0x52, Esc = 0x29;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string Folder => Path.Combine(Root(), "HD", "examples", "basic", "firstgame");
    private static string[] Steps => Directory.GetFiles(Folder, "step*.bas").Order().ToArray();

    [Fact]
    public void A_ship_is_on_the_screen()
    {
        using var g = new Game(1);
        Assert.Equal((true, 160, 150), g.Sprite(1));
        g.Frames(200);
        Assert.Equal((true, 160, 150), g.Sprite(1));                        // the program has ended, the picture stays
    }

    [Theory]
    [InlineData(2), InlineData(3), InlineData(4), InlineData(5), InlineData(6)]
    public void The_arrows_fly_the_ship_and_it_stays_on_the_screen(int step)
    {
        using var g = new Game(step);
        Assert.Equal((160.0, 150.0), (g["X"], g["Y"]));
        g.Hold(Left, 10);
        Assert.Equal((135.0, 150.0), (g["X"], g["Y"]));
        g.Hold(Up, 10);
        Assert.Equal((135.0, 125.0), (g["X"], g["Y"]));
        g.Hold(Right, 200);
        Assert.Equal(312.0, g["X"]);
        g.Hold(Down, 100);
        Assert.Equal((312.0, 172.0), (g["X"], g["Y"]));
    }

    [Fact]
    public void A_star_falls_and_comes_again_somewhere_else()
    {
        using var g = new Game(3);
        var y = g["STARY"];
        g.Frames(10);
        Assert.Equal(12.0, g["STARY"] - y, 6);
        Assert.Equal((true, 100, (int)Math.Floor(g["STARY"])), g.Sprite(10));
        g.Frames(200);
        Assert.InRange(g["STARX"], 12, 308);
        Assert.NotEqual(100.0, g["STARX"]);
        Assert.InRange(g["STARY"], -16, 197);
    }

    [Fact]
    public void Many_stars_fall_each_at_its_own_speed()
    {
        using var g = new Game(4);
        double Y(int i) => g.Of("STARY", i);
        var before = Enumerable.Range(1, 4).Select(Y).ToArray();
        g.Frames(5);
        var speeds = Enumerable.Range(1, 4).Select(i => Math.Round((Y(i) - before[i - 1]) / 5, 4)).ToArray();
        Assert.All(speeds, v => Assert.InRange(v, 0.8, 1.4));
        Assert.True(speeds.Distinct().Count() > 1);
        g.Frames(400);
        Assert.All(Enumerable.Range(1, 4), i => Assert.InRange(Y(i), -137, 198));
        Assert.All(Enumerable.Range(11, 4), n => Assert.True(g.Sprite(n).On));
    }

    [Theory]
    [InlineData(5), InlineData(6), InlineData(7), InlineData(8)]
    public void A_star_caught_gives_its_points_once(int step)
    {
        using var g = new Game(step);
        if (step > 6) g.Begin();
        for (var n = 1; n <= 3; n++)
        {
            for (var i = 1; i <= 4; i++) { g.Put("STARY", -300 - 40 * i, i); if (step > 5) g.Put("ROCKY", -900, i); }
            g.Frames(3);
            g.Put("STARX", g["X"], 2); g.Put("STARY", g["Y"] - 30, 2);
            g.Frames(60);
            Assert.Equal(10.0 * n, g["SCORE"]);
            Assert.True(g.Of("STARY", 2) < g["Y"] - 30);                    // it is above the screen again, or on its way in
        }
    }

    [Theory]
    [InlineData(6), InlineData(7), InlineData(8)]
    public void A_rock_costs_a_ship_and_then_the_ship_is_safe_a_while(int step)
    {
        using var g = new Game(step);
        if (step > 6) g.Begin();
        void Rock()
        {
            for (var i = 1; i <= 4; i++) { g.Put("STARY", -900, i); g.Put("ROCKY", -900, i); }
            g.Put("ROCKX", g["X"], 3); g.Put("ROCKY", g["Y"] - 20, 3);
        }
        Rock(); g.Frames(20);
        Assert.Equal(3.0, g["LIVES"]);                                      // (the first second it is safe)
        g.Frames(60);
        for (var lives = 2; lives >= 1; lives--)
        {
            Rock(); g.Frames(20);
            Assert.Equal(lives, g["LIVES"]);
            Assert.True(g.Sprite(30).On);                                   // the explosion …
            Rock(); g.Frames(30);
            Assert.Equal(lives, g["LIVES"]);                                // … and nothing touches it now
            Assert.False(g.Sprite(30).On);
            g.Frames(100);
        }
        Rock(); g.Frames(30);
        Assert.Equal(0.0, g["LIVES"]);
        Assert.False(g.Sprite(1).On);
        Assert.True(g.Coloured(0xFF5A5A) > 100);                            // GAME OVER
        g.Frames(60);
        if (step == 6) return;
        g.Begin();                                                          // Space, the title, and Space: another game
        Assert.Equal((0.0, 3.0), (g["SCORE"], g["LIVES"]));
    }

    [Fact]
    public void Every_hundred_points_is_faster_and_the_best_score_is_kept()
    {
        var best = "";
        using (var g = new Game(8))
        {
            g.Begin();
            Assert.Equal((1.0, 1.0, 0.0), (g["LEVEL"], g["SPEED"], g["BEST"]));
            g["SCORE"] = 90;
            for (var i = 1; i <= 4; i++) { g.Put("STARY", -900, i); g.Put("ROCKY", -900, i); }
            g.Put("STARX", g["X"], 1); g.Put("STARY", g["Y"] - 20, 1);
            g.Frames(40);
            Assert.Equal((100.0, 2.0, 1.25), (g["SCORE"], g["LEVEL"], g["SPEED"]));
            g["LIVES"] = 1; g["SAFE"] = 0;
            g.Put("ROCKX", g["X"], 1); g.Put("ROCKY", g["Y"] - 10, 1);
            g.Frames(40);
            Assert.Equal((0.0, 100.0), (g["LIVES"], g["BEST"]));
            best = g.File("best.txt");
            Assert.Equal("100", best.Trim());
        }
        using (var g = new Game(8, best))                                    // the next day
        {
            Assert.Equal(100.0, g["BEST"]);
            g.Hold(Esc, 5);                                                 // Esc on the title: it ends
            var t = g["T"]; g.Frames(20);
            Assert.Equal(t, g["T"]);
        }
    }

    [Fact]
    public void All_the_steps_keep_sixty_frames_a_second()
    {
        foreach (var step in Enumerable.Range(2, 7))
        {
            using var g = new Game(step);
            if (step > 6) g.Begin();
            var t = g["T"];
            g.Frames(120);
            Assert.True(g["T"] - t >= 120, $"step {step}: {g["T"] - t} of 120 frames");
        }
    }

    [Fact]
    public void The_chapter_shows_what_is_in_the_programs()
    {
        var chapter = File.ReadAllText(Path.Combine(Root(), "docs", "manual", "12-first-game.md"));
        var parts = Regex.Split(chapter, @"^## Step (\d+)[^\n]*\n", RegexOptions.Multiline);
        Assert.Equal(1 + 2 * Steps.Length, parts.Length);
        var before = new List<string>();
        for (var n = 1; n <= Steps.Length; n++)
        {
            Assert.Equal(n.ToString(), parts[2 * n - 1]);
            var part = Regex.Split(parts[2 * n], @"^## ", RegexOptions.Multiline)[0];
            Assert.Contains(Path.GetFileName(Steps[n - 1]), part);
            var program = File.ReadAllLines(Steps[n - 1]).Select(l => l.Trim()).ToList();
            var blocks = Regex.Matches(part, @"^```basic\n(.*?)^```", RegexOptions.Multiline | RegexOptions.Singleline);
            Assert.NotEmpty(blocks);
            // What is new since the step before is all shown (but for its first line, a comment)
            var shown = blocks.SelectMany(b => b.Groups[1].Value.Split('\n')).Select(l => l.Trim()).ToHashSet();
            foreach (var line in program.Skip(1).Where(l => l.Length > 0))
                if (!before.Remove(line)) Assert.True(shown.Contains(line), $"step {n}: the chapter does not show \"{line}\"");
            before = [.. program];
            foreach (Match block in blocks)
            {
                var at = -1;                                                // its lines, in their order (what is between is left out)
                foreach (var line in block.Groups[1].Value.Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0))
                {
                    var next = program.FindIndex(at + 1, l => l == line);
                    Assert.True(next >= 0, $"step {n}: \"{line}\" is not in {Path.GetFileName(Steps[n - 1])}, or not there");
                    at = next;
                }
            }
        }
    }

    /// <summary>One step, built and running.</summary>
    private sealed class Game : IDisposable
    {
        private readonly Machine _m = new();
        private readonly string _dir = Directory.CreateTempSubdirectory("firstgame").FullName;
        private readonly IReadOnlyDictionary<string, long> _symbols;

        public Game(int step, string? best = null)
        {
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = BasicCompiler.CompileFile(Steps[step - 1], options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            _symbols = r.Assembly.Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            System.IO.File.WriteAllBytes(Path.Combine(_dir, "game.n68"), r.Assembly.Output);
            if (best is not null) System.IO.File.WriteAllText(Path.Combine(_dir, "best.txt"), best);
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "game.n68";
            _m.Reset();
            for (var i = 0; i < 200 && (!Sprite(1).On || step > 1 && this["T"] < 2); i++) Frames(1);
            Assert.Equal(0, _m.Video.CurrentMode);                          // 320 × 180
        }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }
        public void Frames(int n) { for (; n > 0; n--) _m.RunFrame(); }
        public string File(string name) => System.IO.File.ReadAllText(Path.Combine(_dir, name));
        public void Hold(int key, int frames) { _m.Input.KeyDown(key); Frames(frames); _m.Input.KeyUp(key); Frames(1); }

        /// <summary>From the title, or from game over through it, into a game.</summary>
        public void Begin()
        {
            for (var i = 0; i < 6 && this["LIVES"] == 0; i++) { Hold(Space, 4); Frames(12); }
            Assert.Equal(3.0, this["LIVES"]);
        }

        private uint At(string name) => 0x100000 + (uint)_symbols["V_" + name];
        public double this[string name]
        {
            get => BinaryPrimitives.ReadDoubleBigEndian(_m.Bus.Ram.AsSpan((int)At(name), 8));
            set => BinaryPrimitives.WriteDoubleBigEndian(_m.Bus.Ram.AsSpan((int)At(name), 8), value);
        }

        // An array: its address in A_NAME, its values after the header there
        private Span<byte> Cell(string array, int i) => _m.Bus.Ram.AsSpan((int)_m.Bus.Read32(0x100000 + (uint)_symbols["A_" + array]) + 12 + 8 * i, 8);
        public double Of(string array, int i) => BinaryPrimitives.ReadDoubleBigEndian(Cell(array, i));
        public void Put(string array, double value, int i) => BinaryPrimitives.WriteDoubleBigEndian(Cell(array, i), value);

        /// <summary>A sprite: on, and where its middle (of 16 × 16) is.</summary>
        public (bool On, int X, int Y) Sprite(int n)
        {
            var at = 0xFF012000 + (uint)n * 0x20;
            return ((_m.Bus.Read16(at) & 1) != 0, ((int)_m.Bus.Read32(at + 4) >> 16) + 8, ((int)_m.Bus.Read32(at + 8) >> 16) + 8);
        }

        public int Coloured(uint rgb) { var n = 0; foreach (var p in _m.Screen) if (((uint)p & 0xFFFFFF) == rgb) n++; return n; }
    }
}
