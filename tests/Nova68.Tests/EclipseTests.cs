using Nova68.Assembler;
using Nova68.Core;
using Xunit.Abstractions;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class EclipseTests(ITestOutputHelper output)
{
    private const int Sun = 1, Moon = 2;
    private const int PSun = 0, PMoon = 12;                      // the pictures of a disc: a sun … a moon
    private const int KeyRight = 0x4F, KeyDown = 0x51, KeyZ = 0x1D, KeyCmd = 0xE3;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "eclipse.s"), options).Symbols;
    });

    /// <summary>The rules, written here once more: what the game says is compared with it.</summary>
    private sealed class Rules
    {
        public int[] Cells { get; private init; } = new int[64];
        public int Turn { get; set; } = Sun;

        public static Rules Start()
        {
            var r = new Rules();
            r.Cells[27] = Moon; r.Cells[28] = Sun; r.Cells[35] = Sun; r.Cells[36] = Moon;
            return r;
        }

        public Rules Copy() => new() { Cells = (int[])Cells.Clone(), Turn = Turn };

        public List<int> Flips(int cell, int who)
        {
            var all = new List<int>();
            if (Cells[cell] != 0) return all;
            for (var dy = -1; dy <= 1; dy++)
                for (var dx = -1; dx <= 1; dx++)
                {
                    if (dx == 0 && dy == 0) continue;
                    var line = new List<int>();
                    int x = cell % 8 + dx, y = cell / 8 + dy;
                    while (x is >= 0 and < 8 && y is >= 0 and < 8 && Cells[y * 8 + x] == 3 - who)
                    {
                        line.Add(y * 8 + x);
                        x += dx; y += dy;
                    }
                    if (x is >= 0 and < 8 && y is >= 0 and < 8 && Cells[y * 8 + x] == who) all.AddRange(line);
                }
            return all;
        }

        public int[] Moves(int who) => Enumerable.Range(0, 64).Where(c => Flips(c, who).Count > 0).ToArray();
        public bool Over => Moves(Sun).Length == 0 && Moves(Moon).Length == 0;
        public int Count(int who) => Cells.Count(c => c == who);

        public void Play(int cell)
        {
            foreach (var f in Flips(cell, Turn)) Cells[f] = Turn;
            Cells[cell] = Turn;
            if (Moves(3 - Turn).Length > 0) Turn = 3 - Turn;
        }

        /// <summary>The most discs <paramref name="who"/> can be ahead by at the end, both playing their best.</summary>
        public int Solve(int who, int alpha = -100, int beta = 100)
        {
            if (Over) return Count(who) - Count(3 - who);
            foreach (var m in Moves(Turn))
            {
                var next = Copy();
                next.Play(m);
                var v = next.Solve(who, alpha, beta);
                if (Turn == who) alpha = Math.Max(alpha, v); else beta = Math.Min(beta, v);
                if (alpha >= beta) break;
            }
            return Turn == who ? alpha : beta;
        }
    }

    /// <summary>NovaOS with Eclipse open, and what a test needs to read and change in it.</summary>
    private sealed class Game : IDisposable
    {
        private readonly string _dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        public uint App { get; private set; }
        public Machine M { get; private set; } = new();

        public Game()
        {
            Directory.CreateDirectory(Path.Combine(_dir, "system", "apps"));
            foreach (var f in new[] { "novaos.n68", "icons.bin" })
                File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(_dir, "system", f));
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", "eclipse.app"), Path.Combine(_dir, "system", "apps", "eclipse.app"));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "system/apps/eclipse.app";
            M.Host.AppLoaded += (_, at) => App = at;
            M.Reset();
            Frames(90);
        }

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(_dir, true);
        }

        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public uint At(string name) => App + (uint)Symbols.Value[name];
        public int Word(string name, int offset = 0) => (short)M.Bus.Read16(At(name) + (uint)offset);
        public void SetWord(string name, int v, int offset = 0) => M.Bus.Write16(At(name) + (uint)offset, (ushort)v);
        public void SetLong(string name, int v) => M.Bus.Write32(At(name), (uint)v);
        public int Byte(string name, int i) => M.Bus.Read8(At(name) + (uint)i);
        public int Keep(string field) => Word("keep", (int)Symbols.Value[field]);
        public int Cell(int cell) => Byte("bd", cell + cell / 8 * 2 + 11);
        public int[] Cells => Enumerable.Range(0, 64).Select(Cell).ToArray();
        public void Type(string c) { M.Input.Text(c); Frames(3); }
        public void Key(int code) { M.Input.KeyDown(code); Frames(1); M.Input.KeyUp(code); Frames(2); }
        public void Back() { M.Input.KeyDown(KeyCmd); Frames(1); Key(KeyZ); M.Input.KeyUp(KeyCmd); Frames(2); }

        /// <summary>Another game, played so (0 you the suns, 1 the moons, 2 two players).</summary>
        public void Start(int mode, int level = 1, int seed = 1)
        {
            SetWord("keep", mode, (int)Symbols.Value["K_MODE"]);
            SetWord("mode", mode);
            SetWord("keep", level, (int)Symbols.Value["K_LEVEL"]);
            SetLong("seed", (int)((uint)seed * 2654435761u | 1));
            Type("n");
        }

        /// <summary>A disc put in a cell with the keyboard: its frame there, Space.</summary>
        public void Put(int cell)
        {
            Mark(Word("cursor"));                               // (as the arrows do: both cells drawn again)
            SetWord("show_cur", 1);
            SetWord("cursor", cell);
            Mark(cell);
            Type(" ");
        }

        public void Mark(int cell)
        {
            M.Bus.Write8(At("dirty") + (uint)cell, 0xFF);
            M.Bus.Write8(At("changed"), 0xFF);
        }

        public bool Still => Word("moving") == 0 && Word("wait_t") == 0;
        public void Settle() { for (var i = 0; i < 600 && !Still; i++) M.RunFrame(); }

        /// <summary>Until the computer has put its disc and it is your turn, or the end. → The frames it took to think.</summary>
        public int Answer(int you)
        {
            var thought = 0;
            for (var i = 0; i < 20000 && Word("state") == 0; i++)
            {
                if (Still && Word("turn") == you) break;
                if (Word("thinking") == 1) thought++;
                M.RunFrame();
            }
            return thought;
        }

        /// <summary>The board as <paramref name="r"/> has it, its turn next.</summary>
        public void Lay(Rules r)
        {
            for (var c = 0; c < 64; c++)
            {
                M.Bus.Write8(At("bd") + (uint)(c + c / 8 * 2 + 11), (byte)r.Cells[c]);
                var pic = (byte)(r.Cells[c] switch { Sun => PSun, Moon => PMoon, _ => 0xFF });
                M.Bus.Write8(At("shown") + (uint)c, pic);
                M.Bus.Write8(At("goal") + (uint)c, pic);
            }
            foreach (var c in Enumerable.Range(0, 64)) M.Bus.Write8(At("legal") + (uint)c, (byte)(r.Flips(c, r.Turn).Count > 0 ? 1 : 0));
            SetWord("turn", r.Turn);
            SetWord("thinking", 0);
        }

        public uint[] Picture() => M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
    }

    [Theory]
    [InlineData(3)]
    [InlineData(8)]
    [InlineData(21)]
    public void Eclipse_turns_passes_and_ends_as_the_rules_say(int seed)
    {
        using var g = new Game();
        g.Start(2, seed: seed);
        var r = Rules.Start();
        var rnd = new Random(seed);
        var before = new Stack<(int[] Cells, int Turn)>();
        while (!r.Over)
        {
            Assert.Equal(r.Cells, g.Cells);
            Assert.Equal(r.Turn, g.Word("turn"));
            var moves = r.Moves(r.Turn);
            Assert.Equal(moves, Enumerable.Range(0, 64).Where(c => g.Byte("legal", c) != 0));
            var not = Enumerable.Range(0, 64).Except(moves).ElementAt(rnd.Next(64 - moves.Length));
            g.Put(not);                                          // (where none may be put: nothing)
            Assert.Equal(r.Cells, g.Cells);
            if (before.Count > 0 && rnd.Next(5) == 0)            // one taken back now and then
            {
                g.Back();
                var (cells, turn) = before.Pop();
                Assert.Equal(cells, g.Cells);
                Assert.Equal(turn, g.Word("turn"));
                cells.CopyTo(r.Cells, 0);
                r.Turn = turn;
                continue;
            }
            before.Push(((int[])r.Cells.Clone(), r.Turn));
            var m = moves[rnd.Next(moves.Length)];
            r.Play(m);
            g.Put(m);
            g.Settle();
        }
        Assert.Equal(r.Cells, g.Cells);
        for (var i = 0; i < 600 && g.Word("state") != 2; i++) g.Frames(1);
        Assert.Equal(2, g.Word("state"));                        // the end: counted, the suns from the top, the moons from the foot
        Assert.Equal(r.Count(Sun), g.Word("suns"));
        Assert.Equal(r.Count(Moon), g.Word("moons"));
        Assert.Equal(r.Count(Sun), Enumerable.Range(0, 64).TakeWhile(c => g.Byte("shown", c) == PSun).Count());
        Assert.Equal(r.Count(Moon), Enumerable.Range(0, 64).Reverse().TakeWhile(c => g.Byte("shown", c) == PMoon).Count());
        g.Type(" ");                                             // another
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(Rules.Start().Cells, g.Cells);
    }

    [Theory]
    [InlineData(0, 5)]
    [InlineData(2, 6)]
    [InlineData(3, 7)]
    public void Eclipses_computer_plays_by_the_rules_and_the_Captain_beats_one_who_plays_at_random(int level, int seed)
    {
        using var g = new Game();
        var you = level == 0 ? Sun : Moon;                       // (as the moons: the computer begins)
        g.Start(you - 1, level, seed);
        var r = Rules.Start();
        var rnd = new Random(seed);
        var longest = 0;
        var log = new List<int>();
        while (!r.Over)
        {
            if (r.Turn == you)
            {
                var moves = r.Moves(you);
                var m = moves[rnd.Next(moves.Length)];
                r.Play(m);
                g.Put(m);
            }
            else                                                 // its move: whichever of those allowed gives the board there is now
            {
                var was = (int[])r.Cells.Clone();
                for (var i = 0; i < 5000 && g.Cells.SequenceEqual(was); i++) { g.Frames(1); longest = Math.Max(longest, g.Word("think_t")); }
                var m = Enumerable.Range(0, 64).Single(c => was[c] == 0 && g.Cell(c) != 0);
                Assert.Contains(m, r.Moves(r.Turn));
                r.Play(m);
                Assert.Equal(r.Cells, g.Cells);
                log.Add(g.Word("think_t"));
            }
            g.Settle();
        }
        output.WriteLine($"level {level}: {string.Join(" ", log)}");
        output.WriteLine($"level {level}: you {r.Count(you)}, the computer {r.Count(3 - you)}; {longest} frames at the longest");
        for (var i = 0; i < 600 && g.Word("state") != 2; i++) g.Frames(1);
        var won = r.Count(you).CompareTo(r.Count(3 - you));
        if (level >= 2) Assert.True(won < 0);
        var at = (int)Symbols.Value["K_WON"] + level * 6;        // kept: won, lost, even at that level
        Assert.Equal((won > 0 ? 1 : 0, won < 0 ? 1 : 0, won == 0 ? 1 : 0), (g.Word("keep", at), g.Word("keep", at + 2), g.Word("keep", at + 4)));
        Assert.True(longest <= 300, $"it thought for {longest} frames");
    }

    [Fact]
    public void Near_the_end_Eclipses_computer_finds_the_best_there_is()
    {
        using var g = new Game();
        g.Start(0, 2);
        var rnd = new Random(12);
        for (var n = 0; n < 6; n++)
        {
            Rules r;
            do                                                   // a board with 8 places left, the moons' turn
            {
                r = Rules.Start();
                while (!r.Over && r.Cells.Count(c => c == 0) > 8) { var all = r.Moves(r.Turn); r.Play(all[rnd.Next(all.Length)]); }
            } while (r.Over || r.Turn != Moon || r.Moves(Moon).Length < 2);
            g.Lay(r);
            var best = r.Solve(Moon);
            var was = (int[])r.Cells.Clone();
            for (var i = 0; i < 5000 && g.Cells.SequenceEqual(was); i++) g.Frames(1);
            var m = Enumerable.Range(0, 64).Single(c => was[c] == 0 && g.Cell(c) != 0);
            r.Play(m);
            Assert.Equal(best, r.Solve(Moon));
            g.Start(0, 2);
        }
    }

    [Fact]
    public void While_Eclipses_computer_thinks_the_rest_of_the_machine_goes_on()
    {
        using var g = new Game();
        g.Start(0, 3);
        var r = Rules.Start();
        var rnd = new Random(4);
        while (r.Cells.Count(c => c == 0) > 30) { var all = r.Moves(r.Turn); r.Play(all[rnd.Next(all.Length)]); }
        r.Turn = Moon;
        g.Lay(r);
        g.Frames(3);
        Assert.Equal(1, g.Word("thinking"));
        var profiler = g.M.StartProfiler(g.App, (uint)Symbols.Value["title"]);
        var worst = 0.0;
        var sum = 0.0;
        var n = 0;
        for (; n < 200 && g.Word("thinking") == 1; n++)
        {
            g.Frames(1);
            var s = profiler.Take();
            var used = s.Program / (double)Timing.CyclesPerFrame;
            worst = Math.Max(worst, used);
            sum += used;
        }
        g.M.StopProfiler();
        output.WriteLine($"{n} frames, {sum / n:P0} of each, {worst:P0} at the most");
        Assert.True(worst < 0.8, $"{worst:P0} of a frame");
    }

    [Theory]
    [InlineData(2)]
    [InlineData(9)]
    public void What_Eclipse_draws_of_what_changed_is_what_it_draws_whole(int seed)
    {
        using var g = new Game();
        g.Start(2, seed: seed);
        var r = Rules.Start();
        var rnd = new Random(seed);
        void Compare()
        {
            g.Frames(3);
            var changes = g.Picture();
            g.SetWord("full", 1);
            g.Frames(2);
            var whole = g.Picture();
            var w = g.M.Video.ScreenWidth;
            var differ = Enumerable.Range(w * 20, changes.Length - w * 20).Where(i => changes[i] != whole[i]).ToArray();
            Assert.True(differ.Length == 0, $"{differ.Length} pixels differ, the first at {differ.FirstOrDefault() % w}, {differ.FirstOrDefault() / w}");
        }
        for (var i = 0; i < 25 && !r.Over; i++)
        {
            var moves = r.Moves(r.Turn);
            var m = moves[rnd.Next(moves.Length)];
            r.Play(m);
            g.Put(m);
            g.Settle();
            if (rnd.Next(4) == 0) g.Key(rnd.Next(2) == 0 ? KeyRight : KeyDown);
            if (rnd.Next(6) == 0) g.Type("m");
            if (i % 6 == 0) Compare();
        }
        g.Type("h");                                             // a hint shown
        for (var i = 0; i < 2000 && g.Word("hint") < 0; i++) g.Frames(1);
        Assert.Contains(g.Word("hint"), r.Moves(r.Turn));
        Compare();
    }

    [Fact]
    public void Eclipse_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "eclipse.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "eclipse.app")), r.Output);
    }
}
