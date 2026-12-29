using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Three Moons (HD/examples/asm/threemoons): a fight for three on a deck by the sea.</summary>
[Collection(nameof(CpuCollection))]
public partial class ThreeMoonsTests
{
    private const int Left = 0x50, Right = 0x4F, Up = 0x52, Down = 0x51, Kick = 0x1D, Punch = 0x1B;                      // (Z and X)
    private const int Pos = 0, Face = 16, Move = 18, Points = 24, Who = 36, Down_ = 34, Air = 54, Size = 64;
    private const int White = 0, Red = 1, Blue = 2;

    [Theory]                                                                                                              // keys, how far away Red is, the move, its points, how Red falls
    [InlineData("kick", 60, 1, "fold", new[] { Kick })]
    [InlineData("high", 52, 2, "fall", new[] { Up, Right, Kick })]
    [InlineData("fly", 100, 2, "", new[] { Up, Kick })]
    [InlineData("sweep", 50, 1, "trip", new[] { Down, Kick })]
    [InlineData("punch", 60, 1, "fall", new[] { Punch })]
    [InlineData("low", 60, 1, "fold", new[] { Down, Punch })]
    [InlineData("back", -50, 2, "fold", new[] { Left, Kick })]
    [InlineData("split", 55, 2, "", new[] { Up, Left, Kick })]
    public void Each_blow_lands_with_the_points_it_gives(string move, int away, int points, string falls, int[] keys)
    {
        using var g = new Fight();
        g.Stand(300, 300 + away, 560);
        if (away < 0) { g.Set(Blue, Pos, 358); g.Set(Red, Face, 1); }                                                     // (behind: White faces the third)
        g.Hold(keys);
        Assert.Equal(g.Is(move), g.Get(White, Move));
        g.Frames(45);
        Assert.Equal(points, g.Get(White, Points));
        Assert.Equal(1, g.Get(Red, Down_));
        if (falls != "") Assert.Equal(g.Is(falls), g.Get(Red, Move));
        g.Frames(170);                                                                                                    // and gets up again
        Assert.Equal(0, g.Get(Red, Down_));
        Assert.Equal(points, g.Get(White, Points));
    }

    [Fact]
    public void A_high_kick_goes_over_one_that_ducks_a_sweep_under_one_that_jumps_and_a_kick_is_parried()
    {
        using var g = new Fight();
        g.Stand(300, 350, 560);
        g.Second(0x16, true); g.Frames(12);                                                                               // Red ducks (S)
        Assert.Equal(g.Is("duck"), g.Get(Red, Move));
        g.Hold(Up, Right, Kick); g.Frames(60);
        Assert.Equal((0, 0), (g.Get(White, Points), g.Get(Red, Down_)));
        g.Second(0x16, false); g.Frames(10);

        g.Stand(300, 345, 560);
        g.Second(0x1A, true); g.Frames(14); g.Second(0x1A, false);                                                        // jumps (W)
        g.Hold(Down, Kick); g.Frames(60);
        Assert.Equal((0, 0), (g.Get(White, Points), g.Get(Red, Down_)));

        g.Stand(300, 360, 560);
        g.Second(0x16, true); g.Second(0x07, true); g.Frames(12);                                                         // parries: down and backwards (D: it faces left)
        Assert.Equal(g.Is("block"), g.Get(Red, Move));
        g.Hold(Kick); g.Frames(40);
        Assert.Equal((0, 0), (g.Get(White, Points), g.Get(Red, Down_)));
        Assert.True(g.Get(White, Pos) < 292, "the one that struck is thrown back");
    }

    [Fact]
    public void A_split_kick_hits_one_on_each_side_and_a_somersault_carries_away_from_them()
    {
        using var g = new Fight();
        g.Stand(300, 352, 250);
        g.Hold(Up, Left, Kick); g.Frames(45);
        Assert.Equal((4, 1, 1), (g.Get(White, Points), g.Get(Red, Down_), g.Get(Blue, Down_)));

        g.Stand(300, 350, 560);
        g.Hold(Up, Left);
        var high = 0;
        for (var i = 0; i < 60; i++) { g.Frames(1); high = Math.Max(high, g.Get(White, Air)); }
        Assert.InRange(high, 40, 46);
        Assert.InRange(g.Get(White, Pos), 215, 235);
    }

    [Theory]
    [InlineData(5, "high")]                                                                                               // up and forwards, then a kick: at once one move …
    [InlineData(14, "fly")]                                                                                               // … a little later the jump goes on as a flying kick
    public void A_kick_soon_after_up_is_part_of_the_same_move(int later, string move)
    {
        using var g = new Fight();
        g.Stand(300, 390, 560);
        g.Second(Up, true); g.Second(Right, true); g.Frames(later);
        Assert.Equal(g.Is("jump"), g.Get(White, Move));
        g.Second(Kick, true); g.Frames(2);
        Assert.Equal(g.Is(move), g.Get(White, Move));
        var air = g.Get(White, Air);
        g.Frames(1);
        Assert.InRange(g.Get(White, Air) - air, -8, 8);                                                                   // (without a leap in it)
    }

    [Fact]
    public void Six_points_end_the_round_the_third_of_three_is_out_and_the_others_go_on()
    {
        using var g = new Fight();
        g.Stand(300, 360, 560);
        g.Set(White, Points, 5); g.Set(Red, Points, 1);
        g.Hold(Kick); g.Frames(30);
        Assert.Equal((3, 0, 1), (g.Word("state"), g.Word("winner"), g.Word("left")));                                     // over: White won, and goes on
        Assert.Equal(600 + 500 + 10 * (g.Word("time") / 60), g.Long("score"));
        g.Frames(400);
        Assert.Equal((2, 0), (g.Word("level"), g.Get(White, Points)));

        g.Frames(150);
        g.Stand(300, 400, 560);
        g.Set(Red, Points, 2); g.Set(Blue, Points, 1); g.SetWord("time", 2);                                              // the time is up, White last
        g.Frames(10);
        Assert.Equal((3, 1, 0), (g.Word("state"), g.Word("winner"), g.Word("left")));
        g.Frames(430);
        Assert.Equal((Name, 0), (g.Word("state"), g.Word("players")));                                                    // among the best, over the title's fight
    }

    [Fact]
    public void Two_play_White_and_Blue_and_the_round_goes_on_while_one_of_them_is_left()
    {
        using var g = new Fight(two: true);
        Assert.Equal((1, 0, 2), (g.Get(White, Who), g.Get(Red, Who), g.Get(Blue, Who)));
        g.Set(White, Points, 0); g.Set(Red, Points, 3); g.Set(Blue, Points, 4); g.SetWord("time", 2);
        g.Frames(10);
        Assert.Equal((3, 2, 1, 1), (g.Word("state"), g.Word("winner"), g.Word("left"), g.Word("out1")));
        g.Frames(430);
        Assert.Equal((0, 2), (g.Get(White, Who), g.Get(Blue, Who)));                                                      // White plays itself now
    }

    [Fact]
    public void Those_that_play_themselves_fight_each_other_and_every_frame_is_in_time()
    {
        using var g = new Fight();
        var hits = 0;
        var used = new HashSet<int>();
        int[] all = [.. new[] { "walk", "duck", "jump", "punch", "low", "kick", "high", "sweep", "fly", "split", "back", "flip", "block", "fall", "fold", "trip" }.Select(g.Is)];
        for (var i = 0; i < 6 || (i < 30 && !all.All(used.Contains)); i++)                                                // (it is up to chance: on till all are seen)
        {
            g.SetWord("level", 1 + 2 * (i % 6));
            g.SetWord("time", 3000);
            for (var k = 0; k < 3; k++) { g.Set(k, Who, 0); g.Set(k, Points, 0); }
            for (var f = 0; f < 1200 && g.Word("state") == 2; f++)
            {
                if (f % 60 == 40) { g.Set(White, Pos, 300); g.Set(Red, Pos, 352); g.Set(Blue, Pos, 246); }              // one on each side of White
                g.Frames(1);
                for (var k = 0; k < 3; k++) used.Add(g.Get(k, Move));
            }
            if (i < 6) hits += g.Get(White, Points) + g.Get(Red, Points) + g.Get(Blue, Points);
            g.SetWord("state", 2);
        }
        Assert.InRange(hits, 15, 110);
        Assert.All(all, m => Assert.Contains(m, used));
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }

    [Fact]
    public void The_title_and_the_fight_have_a_song_each_and_M_turns_the_music_off_and_on()
    {
        using var g = new Fight();
        Assert.Equal(g.Where("song_fight"), g.Long("song_now"));
        g.Stand(110, 320, 560);                                                                                           // nobody near another: only the music and the sea
        g.Set(White, Who, 1);
        g.Frames(120);
        var with = g.Loudness(240);
        g.Press(0x10);
        g.Frames(120);
        var without = g.Loudness(240);
        Assert.True(with > 0.03 && without < with / 4, $"{with:F4} with the music, {without:F4} without");
        g.Press(0x29);                                                                                                    // Esc: the title, whose song waits for M
        Assert.Equal((0, g.Where("song_title")), (g.Word("state"), g.Long("song_now")));
        g.Frames(120);
        without = g.Loudness(120);
        Assert.True(without < with / 3, $"{with:F4} with the music, {without:F4} on the title without");               // (the sea)
        g.Press(0x10);
        Assert.True(g.Loudness(120) > without * 1.5);
    }

    private static readonly int[] Code = [Left, Right, Left, Right, Up, Up, Down];

    [Fact]
    public void The_code_on_the_title_opens_the_operators_menu_whose_settings_are_kept_and_followed()
    {
        using var g = new Fight(title: true);
        g.Press(Down); g.Press(Down);
        Assert.Equal(2, g.Word("title_mode"));                                                                            // (up and down choose there, too)
        foreach (var k in Code) g.Press(k);
        Assert.Equal((7, 0), (g.Word("state"), g.Word("title_mode")));
        for (var i = 0; i < 5; i++) g.Press(Left);                                                                        // points to win: three, not fewer
        Assert.Equal(3, g.Word("max_points"));
        g.Press(Down); g.Press(Right); g.Press(Right);                                                                    // eighty seconds
        g.Press(Down); g.Press(Right);                                                                                    // from the second round
        g.Press(Down); g.Press(Right); g.Press(Right); g.Press(Right);                                                    // the computer: maniac, and no more
        g.Press(Down); g.Press(Right); g.Press(Right);                                                                    // 150 %
        g.Press(Down); g.Press(Right); g.Press(Right); g.Press(Right);                                                    // jumps 175 %
        g.Press(Down); g.Press(Right); g.Press(Right);                                                                    // thrown 200 %
        g.Press(Down); g.Press(Right);                                                                                    // a long pause
        g.Press(Down); g.Press(Left);                                                                                     // nobody goes home
        g.Press(Down); g.Press(Left);                                                                                     // no bonus rounds
        g.Press(Down); g.Press(Down); g.Press(Left);                                                                      // no music: at once
        Assert.Equal(-1, g.Word("music_off"));
        g.Press(0x29);
        Assert.Equal(0, g.Word("state"));
        Assert.Equal([0x54, 0x4D, 0x4F, 0x31, 0, 5, 1, 3, 3, 3, 3, 2, 0, 2, 0, 0, 0], g.File("threemoons.cfg"));

        g.Frames(30);
        g.Start(0x1E);
        Assert.Equal(2, g.Word("level"));
        Assert.InRange(g.Word("time"), 80 * 60 - 5, 80 * 60);
        g.Stand(300, 360, 560);
        g.Hold(Kick);
        var stood = 0;
        for (var i = 0; i < 60; i++) { g.Frames(1); if (g.Word("stop") > 0) stood++; }
        Assert.InRange(stood, 6, 10);                                                                                     // (ten, at half as fast again)
        Assert.InRange(g.Get(Red, Pos) - 360, 60, 90);                                                                    // (100 %: some 40)
        g.Stand(300, 400, 560);
        g.Hold(Up);
        var high = 0;
        for (var i = 0; i < 60; i++) { g.Frames(1); high = Math.Max(high, g.Get(White, Air)); }
        Assert.InRange(high, 78, 84);                                                                                     // 48 pixels · 1.75
        g.Stand(300, 400, 560);
        g.Set(White, Points, 0); g.Set(Red, Points, 3); g.Set(Blue, Points, 1);                                           // three are enough; White is last, and goes on
        g.Frames(10);
        Assert.Equal((3, 1, 1, 0), (g.Word("state"), g.Word("winner"), g.Word("left"), g.Word("out1")));
        g.Frames(430);
        Assert.Equal((3, 1), (g.Word("level"), g.Get(White, Who)));
    }

    [Fact]
    public void Settings_from_a_file_are_as_they_came_if_they_cannot_be_and_the_menu_puts_all_back()
    {
        // (a file from before there were bonus rounds: twelve settings, and they are on)
        using var g = new Fight(title: true, cfg: [0x54, 0x4D, 0x4F, 0x31, 2, 200, 0, 2, 9, 0, 1, 1, 1, 2, 1, 0]);
        Assert.Equal([2, 3, 0, 2, 1, 0, 1, 1, 1, 2, 1, 0, 1], g.Bytes("opts", 13));
        foreach (var k in Code) g.Press(k);
        g.Press(Up); g.Press(Up); g.Press(Up);                                                                            // round to EXIT, CLEAR THE BEST, FACTORY SETTINGS
        g.Press(Kick);
        Assert.Equal([3, 3, 0, 1, 1, 0, 1, 1, 1, 2, 1, 0, 1], g.Bytes("opts", 13));
        g.Press(Down); g.Press(Down); g.Press(Kick);                                                                                     // EXIT
        Assert.Equal((0, 6), (g.Word("state"), g.Word("max_points")));
        Assert.Equal([3, 3, 0, 1, 1, 0, 1, 1, 1, 2, 1, 0, 1], g.File("threemoons.cfg")[4..]);
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }

    [Fact]
    public void The_title_leads_to_the_form_of_a_room_where_M_is_a_letter()
    {
        using var g = new Fight(title: true);
        g.Press(Up); g.Press(Up);                                                                                         // (two back from one player: the best, online)
        g.Press(Kick);
        Assert.Equal(5, g.Word("state"));
        g.Type("Mo m");
        g.Press(0x10);                                                                                                    // (M held down, as when it is typed)
        Assert.Equal((0, "MOM"), (g.Word("music_off"), g.Text("net_name")));
        g.Press(0x2A);
        Assert.Equal("MO", g.Text("net_name"));
        g.Press(0x28);                                                                                                    // nowhere to go: said in the form
        Assert.Equal((5, true), (g.Word("state"), g.Long("net_msg") != 0));
        g.Press(0x29);
        Assert.Equal((0, 0), (g.Word("state"), g.Word("net_on")));
        g.Frames(30);
        g.Start(0x1E);                                                                                                    // and the arrows play again
        g.Stand(300, 400, 560);
        g.Hold(Right, Right);
        Assert.True(g.Get(White, Pos) > 303);
        Assert.True(g.Late == 0, $"{g.Late} frames late");
    }

    [Fact]
    public void The_program_is_byte_for_byte_what_its_source_gives()
    {
        var r = Fight.Build();
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(Fight.Folder(), "threemoons.n68")), r.Output);
    }

    private sealed class Fight : IDisposable
    {
        private readonly Machine _m = new();
        private readonly Dictionary<string, long> _symbols;
        private readonly string _dir = Directory.CreateTempSubdirectory("moons").FullName;
        private int _clock;
        public int Late;

        public static string Folder()
        {
            var root = new DirectoryInfo(AppContext.BaseDirectory);
            while (!System.IO.File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
            return Path.Combine(root.FullName, "HD", "examples", "asm", "threemoons");
        }

        public static AssemblyResult Build()
        {
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Folder(), "..", "..", "..", "..", "sdk"));
            return M68kAssembler.AssembleFile(Path.Combine(Folder(), "threemoons.s"), options);
        }

        public Fight(bool two = false, bool title = false, byte[]? cfg = null, byte[]? hi = null)
        {
            _symbols = Build().Symbols.ToDictionary(s => s.Key, s => (long)s.Value);
            System.IO.File.Copy(Path.Combine(Folder(), "threemoons.n68"), Path.Combine(_dir, "threemoons.n68"));
            if (cfg is not null) System.IO.File.WriteAllBytes(Path.Combine(_dir, "threemoons.cfg"), cfg);
            if (hi is not null) System.IO.File.WriteAllBytes(Path.Combine(_dir, "threemoons.hi"), hi);
            _m.LoadRom(SystemRom.Load());
            _m.Host.Mount(_dir);
            _m.Host.BootPath = "threemoons.n68";
            _m.Reset();
            for (var i = 0; i < 600 && Word("clock") < 40; i++) _m.RunFrame();
            Assert.Equal(0, Word("state"));
            if (!title) Start(two ? 0x1F : 0x1E);
            Assert.Equal(title ? 0 : two ? 2 : 1, Word("players"));
            Late = 0;
        }

        /// <summary>From the title into the first round, by a number.</summary>
        public void Start(int key)
        {
            _m.Input.KeyDown(key); Frames(3); _m.Input.KeyUp(key);
            for (var i = 0; i < 300 && Word("state") != 2; i++) Frames(1);
            Assert.Equal(2, Word("state"));
        }

        public bool Has(string name) => System.IO.File.Exists(Path.Combine(_dir, name));
        public void SetLong(string name, int value) => _m.Bus.Write32(At(name), (uint)value);
        public InputDevice Input => _m.Input;
        public int Symbol(string name) => (int)_symbols[name];
        public int Memory16(int at) => _m.Bus.Read16((uint)at);
        public int Memory32(int at) => (int)_m.Bus.Read32((uint)at);
        public byte[] File(string name) => System.IO.File.ReadAllBytes(Path.Combine(_dir, name));
        public int[] Bytes(string name, int n) => Enumerable.Range(0, n).Select(i => (int)_m.Bus.Read8(At(name, i))).ToArray();
        public string Text(string name) => string.Concat(Bytes(name, 60).TakeWhile(b => b != 0).Select(b => (char)b));
        public void Type(string text) { foreach (var c in text) _m.Input.Char(c); Frames(3); }

        public void Dispose() { _m.Dispose(); Directory.Delete(_dir, true); }

        private uint At(string name, int offset = 0) => 0x100000 + (uint)_symbols[name] + (uint)offset;
        public int Is(string move) => (int)_symbols["M_" + move.ToUpperInvariant()];
        public int Word(string name) => (short)_m.Bus.Read16(At(name));
        public int Long(string name) => (int)_m.Bus.Read32(At(name));
        public int Thing(int i, string field, bool whole = false) => whole ? (int)_m.Bus.Read32(At("things", i * 24 + (int)_symbols[field])) : (short)_m.Bus.Read16(At("things", i * 24 + (int)_symbols[field]));
        public void SetThing(int i, string field, int value, int at = 0) => _m.Bus.Write16(At("things", i * 24 + (int)_symbols[field] + at), (ushort)value);
        public int Up(int key) { _m.Input.KeyUp(key); return 0; }
        public void SetWord(string name, int value) => _m.Bus.Write16(At(name), (ushort)value);
        public int Get(int who, int what) => (short)_m.Bus.Read16(At("fighters", who * Size + what));
        public void Set(int who, int what, int value) => _m.Bus.Write16(At("fighters", who * Size + what), (ushort)value);

        /// <summary>The three on their feet at these places, Red and Blue as player 2 (who does nothing).</summary>
        public void Stand(int white, int red, int blue)
        {
            Set(Red, Who, 2); Set(Blue, Who, 2);
            for (var i = 0; i < 400 && !Enumerable.Range(0, 3).All(k => Get(k, Move) == 0 && Get(k, Down_) == 0); i++) Frames(1);
            foreach (var (k, x) in new[] { (White, white), (Red, red), (Blue, blue) })
            {
                Set(k, Pos, x); Set(k, Points, 0);
                Set(k, Face, k == White || (k == Blue && x < white) ? 1 : -1);
            }
            SetWord("time", 3000);
        }

        public void Hold(params int[] keys)
        {
            foreach (var k in keys) _m.Input.KeyDown(k);
            Frames(5);
            foreach (var k in keys) _m.Input.KeyUp(k);
        }

        public int Where(string name) => (int)At(name);
        public void Press(int key) { _m.Input.KeyDown(key); Frames(3); _m.Input.KeyUp(key); Frames(3); }

        public double Loudness(int frames)
        {
            double sum = 0; long n = 0;
            for (; frames > 0; frames--) { Frames(1); foreach (var x in _m.Audio.FrameSamples) { sum += x * x; n++; } }
            return Math.Sqrt(sum / n);
        }

        public void Second(int key, bool down) { if (down) _m.Input.KeyDown(key); else _m.Input.KeyUp(key); }

        public void Frames(int n)
        {
            for (; n > 0; n--)
            {
                _m.RunFrame();
                if (Word("clock") == _clock) Late++;
                _clock = Word("clock");
            }
        }
    }
}
