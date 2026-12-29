using System.Buffers.Binary;
using System.Text.RegularExpressions;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The manual's Your First Game (docs/manual/12-first-game.md) and Make It Your Own (13-make-it-your-own.md): each
/// step is a program in HD/examples/basic/firstgame that does what the chapter says, and what the chapter shows of it is
/// what is in it. Steps 1–8 are the first chapter's (step1 … step8), 9–13 the second's (your1 … your5).</summary>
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
    private const int Ship = 9, Sounds = 10, Song = 11, Shots = 12, Cliffs = 13;
    private static string[] First => Directory.GetFiles(Folder, "step*.bas").Order().ToArray();
    private static string[] Own => Directory.GetFiles(Folder, "your*.bas").Order().ToArray();
    private static string[] Steps => [.. First, .. Own];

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
    [InlineData(5), InlineData(6), InlineData(7), InlineData(8), InlineData(Ship), InlineData(Song), InlineData(Shots), InlineData(Cliffs)]
    public void A_star_caught_gives_its_points_once(int step)
    {
        using var g = new Game(step);
        if (step > 6) g.Begin();
        for (var n = 1; n <= 3; n++)
        {
            for (var i = 1; i <= 4; i++) { g.Put("STARY", -300 - 40 * i, i); if (step > 5) g.Put("ROCKY", -900, i); }
            if (step >= Shots) g["SAUCERY"] = -900;
            g.Frames(3);
            g.Put("STARX", g["X"], 2); g.Put("STARY", g["Y"] - 30, 2);
            g.Frames(60);
            Assert.Equal(10.0 * n, g["SCORE"]);
            Assert.True(g.Of("STARY", 2) < g["Y"] - 30);                    // it is above the screen again, or on its way in
        }
    }

    [Theory]
    [InlineData(6), InlineData(7), InlineData(8), InlineData(Sounds), InlineData(Shots), InlineData(Cliffs)]
    public void A_rock_costs_a_ship_and_then_the_ship_is_safe_a_while(int step)
    {
        using var g = new Game(step);
        if (step > 6) g.Begin();
        void Rock()
        {
            for (var i = 1; i <= 4; i++) { g.Put("STARY", -900, i); g.Put("ROCKY", -900, i); }
            if (step >= Shots) g["SAUCERY"] = -900;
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
        foreach (var step in Enumerable.Range(2, Steps.Length - 1))
        {
            using var g = new Game(step);
            if (step > 6) g.Begin();
            if (step >= Shots) g.Down(Space);                               // as many shots as there are, all the time
            var t = g["T"];
            g.Frames(120);
            Assert.True(g["T"] - t >= 120, $"step {step}: {g["T"] - t} of 120 frames");
        }
    }

    [Fact]
    public void The_song_plays_while_the_game_does_and_the_sounds_are_heard()
    {
        using (var g = new Game(Song))
        {
            Assert.True(g.Loudest(30) < 0.001);                             // the title is silent
            g.Begin();
            g.Frames(60);
            Assert.InRange(g.Loudest(240), 0.05, 0.999);
            g["LIVES"] = 0;
            g.Frames(120);
            Assert.True(g.Loudest(30) < 0.001);                             // and so is game over
        }
        using var quiet = new Game(Sounds);
        quiet.Begin();
        quiet.Frames(60);
        for (var i = 1; i <= 4; i++) { quiet.Put("STARY", -900, i); quiet.Put("ROCKY", -900, i); }
        quiet.Frames(60);
        Assert.True(quiet.Loudest(30) < 0.001);
        quiet.Put("STARX", quiet["X"], 1); quiet.Put("STARY", quiet["Y"], 1);
        Assert.InRange(quiet.Loudest(20), 0.05, 0.999);                     // the bank's Catch
    }

    [Theory]
    [InlineData(Shots), InlineData(Cliffs)]
    public void Space_shoots_rocks_and_the_saucer(int step)
    {
        using var g = new Game(step);
        g.Begin();
        void Away() { for (var i = 1; i <= 4; i++) { g.Put("STARY", -900, i); g.Put("ROCKY", -900, i); } g["SAUCERY"] = -900; }
        Away(); g.Frames(60); Away();
        g.Down(Space);
        var most = 0;
        for (var i = 0; i < 40; i++) { g.Frames(1); most = Math.Max(most, Enumerable.Range(1, 3).Count(n => g.Of("SHOTY", n) > 0 && g.Sprite(40 + n).On)); }
        Assert.Equal(3, most);
        g.Up(Space); g.Frames(60);
        Assert.DoesNotContain(Enumerable.Range(1, 3), i => g.Of("SHOTY", i) > 0 || g.Sprite(40 + i).On);
        Assert.Equal(0.0, g["SCORE"]);

        g.Put("ROCKX", g["X"], 2); g.Put("ROCKY", 60, 2);
        var others = new[] { 1, 3, 4 }.Select(i => g.Of("ROCKX", i)).ToArray();
        g.Hold(Space, 2); g.Frames(20);
        Assert.Equal(5.0, g["SCORE"]);
        Assert.True(g.Of("ROCKY", 2) < 0);                                  // that rock comes anew, and no other
        Assert.Equal(others, new[] { 1, 3, 4 }.Select(i => g.Of("ROCKX", i)).ToArray());
        Assert.True(g.Sprite(30).On);

        Away(); g.Frames(40);
        g["SAUCERY"] = 100;
        g["X"] = 160 + Math.Sin((g["T"] + 8) * 2 * Math.PI / 180) * 90;     // the shot is aimed where the saucer is going
        g.Hold(Space, 2); g.Frames(20);
        Assert.Equal(55.0, g["SCORE"]);
        Assert.InRange(g["SAUCERY"], -401, -60);
        Assert.Equal(3.0, g["LIVES"]);

        g["SAFE"] = 0;                                                      // and it is as hard as a rock
        g["SAUCERY"] = g["Y"] - 2; g["X"] = 160 + Math.Sin(g["T"] * 2 * Math.PI / 180) * 90;
        g.Frames(3);
        Assert.Equal(2.0, g["LIVES"]);
        Assert.True(g["SAUCERY"] < 0);
    }

    [Fact]
    public void The_cliffs_go_by_and_cost_a_ship()
    {
        using var g = new Game(Cliffs);
        g.Begin();
        var way = g["WAY"];
        g.Frames(10);
        Assert.Equal(10.0, (way - g["WAY"] + 512) % 512, 6);
        var lit = 0;
        for (var i = 0; i < 512; i += 8)
        {
            for (var n = 1; n <= 4; n++) { g.Put("STARY", -900, n); g.Put("ROCKY", -900, n); }
            g["SAUCERY"] = -900;
            g.Frames(8);
            if (g.Coloured(0x8C7CC8) > 100) lit++;                          // the cliffs' edges, at both sides all the way
            Assert.True(g.White(40, 4, 60, 8) > 60, $"the score is covered at {g["WAY"]}");
        }
        Assert.Equal(64, lit);
        Assert.Equal(3.0, g["LIVES"]);                                      // in the middle nothing is hit
        g["X"] = 8;
        g.Frames(3);
        Assert.Equal(2.0, g["LIVES"]);
        g.Frames(60);
        Assert.Equal(2.0, g["LIVES"]);                                      // time to get away
        g["X"] = 312; g["SAFE"] = 0;
        g.Frames(3);
        Assert.Equal(1.0, g["LIVES"]);
    }

    [Fact]
    public void Your_First_Game_shows_what_is_in_the_programs() => Shown("12-first-game.md", @"^## Step \d+[^\n]*\n", First, []);

    [Fact]
    public void Make_It_Your_Own_shows_what_is_in_the_programs() => Shown("13-make-it-your-own.md", @"^## \d+: [^\n]*\n", Own, File.ReadAllLines(First[^1]));

    // A chapter, a part for each program: what it shows is in the program, and what is new in the program is shown
    private static void Shown(string file, string headings, string[] programs, IEnumerable<string> first)
    {
        var chapter = File.ReadAllText(Path.Combine(Root(), "docs", "manual", file));
        var parts = Regex.Split(chapter, headings, RegexOptions.Multiline);
        Assert.InRange(parts.Length, 1 + programs.Length, 2 + programs.Length);     // (the last part of the second is about no program)
        var before = first.Select(l => l.Trim()).ToList();
        for (var n = 1; n <= programs.Length; n++)
        {
            var name = Path.GetFileName(programs[n - 1]);
            var part = Regex.Split(parts[n], @"^## ", RegexOptions.Multiline)[0];
            Assert.Contains(name, part);
            var program = File.ReadAllLines(programs[n - 1]).Select(l => l.Trim()).ToList();
            var blocks = Regex.Matches(part, @"^```basic\n(.*?)^```", RegexOptions.Multiline | RegexOptions.Singleline);
            Assert.NotEmpty(blocks);
            // What is new since the step before is all shown (but for its first line, a comment)
            var shown = blocks.SelectMany(b => b.Groups[1].Value.Split('\n')).Select(l => l.Trim()).ToHashSet();
            foreach (var line in program.Skip(1).Where(l => l.Length > 0))
                if (!before.Remove(line)) Assert.True(shown.Contains(line), $"{name}: the chapter does not show \"{line}\"");
            before = [.. program];
            foreach (Match block in blocks)
            {
                var at = -1;                                                // its lines, in their order (what is between is left out)
                foreach (var line in block.Groups[1].Value.Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0))
                {
                    var next = program.FindIndex(at + 1, l => l == line);
                    Assert.True(next >= 0, $"\"{line}\" is not in {name}, or not there");
                    at = next;
                }
            }
        }
    }

    /// <summary>One step, built and running.</summary>
    private sealed class Game : IDisposable
    {
        private static readonly Dictionary<int, (byte[] Program, IReadOnlyDictionary<string, long> Symbols)> s_built = [];
        private readonly Machine _m;
        private readonly string _dir = Directory.CreateTempSubdirectory("firstgame").FullName;
        private readonly IReadOnlyDictionary<string, long> _symbols;

        public Game(int step, string? best = null)
        {
            if (!s_built.TryGetValue(step, out var built))                  // (before the machine: a sound bank is recorded with one)
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
                var r = BasicCompiler.CompileFile(Steps[step - 1], options);
                Assert.True(r.Success, string.Join("\n", r.Errors));
                s_built[step] = built = (r.Assembly.Output, r.Assembly.Symbols.ToDictionary(s => s.Key, s => (long)s.Value));
            }
            _symbols = built.Symbols;
            _m = new Machine();
            System.IO.File.WriteAllBytes(Path.Combine(_dir, "game.n68"), built.Program);
            System.IO.File.Copy(Path.Combine(Folder, "mysong.n68s"), Path.Combine(_dir, "mysong.n68s"));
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
        public void Down(int key) => _m.Input.KeyDown(key);
        public void Up(int key) => _m.Input.KeyUp(key);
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

        /// <summary>The loudest sample of so many frames.</summary>
        public float Loudest(int frames)
        {
            var most = 0f;
            for (; frames > 0; frames--) { _m.RunFrame(); foreach (var v in _m.Audio.FrameSamples) most = Math.Max(most, Math.Abs(v)); }
            return most;
        }

        /// <summary>How many white dots there are in a part of the screen.</summary>
        public int White(int x, int y, int w, int h)
        {
            var n = 0;
            for (var i = y; i < y + h; i++)
                for (var j = x; j < x + w; j++) if (((uint)_m.Screen[i * _m.Video.ScreenWidth + j] & 0xFFFFFF) == 0xFFFFFF) n++;
            return n;
        }

        public int Coloured(uint rgb) { var n = 0; foreach (var p in _m.Screen) if (((uint)p & 0xFFFFFF) == rgb) n++; return n; }
    }
}
