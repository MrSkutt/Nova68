using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class CometTrailTests
{
    private const int Cols = 30, Rows = 20, Cells = Cols * Rows;
    private const int KeyRight = 0x4F, KeyLeft = 0x50, KeyDown = 0x51, KeyUp = 0x52;
    private const int Rock = 1, Star = 2, Gold = 3, Hole = 4, Comet = 5;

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
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "comettrail.s"), options).Symbols;
    });

    /// <summary>NovaOS with Comet Trail open, and what a test needs to read and change in it.</summary>
    private sealed class Game : IDisposable
    {
        private readonly string _dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        private uint _app;
        public Machine M { get; } = new();

        public Game()
        {
            Directory.CreateDirectory(Path.Combine(_dir, "system", "apps"));
            foreach (var f in new[] { "novaos.n68", "icons.bin" })
                File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(_dir, "system", f));
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", "comettrail.app"), Path.Combine(_dir, "system", "apps", "comettrail.app"));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "system/apps/comettrail.app";
            M.Host.AppLoaded += (_, at) => _app = at;
            M.Reset();
            Frames(90);
        }

        public void Dispose()
        {
            M.Dispose();
            Directory.Delete(_dir, true);
        }

        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        private uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public void SetWord(string name, int v) => M.Bus.Write16(At(name), (ushort)v);
        public void SetLong(string name, int v) => M.Bus.Write32(At(name), (uint)v);
        public int Grid(int cell) => M.Bus.Read8(At("grid") + (uint)cell);
        public void SetGrid(int cell, int v)
        {
            M.Bus.Write8(At("grid") + (uint)cell, (byte)v);
            M.Bus.Write8(At("dirty") + (uint)cell, 0xFF);
            M.Bus.Write8(At("changed"), 0xFF);
        }
        public int Head => M.Bus.Read16(At("body") + (uint)(2 * Word("head")));
        public uint Best => M.Bus.Read32(At("keep") + 4);
        /// <summary>The cell ahead of the comet's head, or −1 off the field.</summary>
        public int Ahead
        {
            get
            {
                int[] dx = [1, 0, -1, 0], dy = [0, 1, 0, -1];
                var d = Word("dir");
                var (x, y) = (Head % Cols + dx[d], Head / Cols + dy[d]);
                return x < 0 || x >= Cols || y < 0 || y >= Rows ? -1 : y * Cols + x;
            }
        }
        public void Key(int code) { M.Input.KeyDown(code); Frames(1); M.Input.KeyUp(code); Frames(1); }
        public void Type(string c) { M.Input.Text(c); Frames(3); }
        /// <summary>Frames until the comet's head moves on (or something else happens).</summary>
        public void Step()
        {
            var (h, s) = (Head, Word("state"));
            for (var i = 0; i < 30 && Head == h && Word("state") == s; i++) M.RunFrame();
        }
        /// <summary>The star where it is moved to <paramref name="cell"/> (its old place emptied).</summary>
        public void Put(string where, int kind, int cell)
        {
            if (Word(where) is var old && old >= 0) SetGrid(old, 0);
            SetGrid(cell, kind);
            SetWord(where, cell);
        }
        public uint[] Picture() => M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
    }

    [Fact]
    public void Comet_Trail_moves_turns_eats_grows_crashes_goes_through_the_wormhole_and_ends()
    {
        using var g = new Game();
        int Cell(int x, int y) => y * Cols + x;

        Assert.Equal(0, g.Word("state"));                       // waiting, at its start, four long
        Assert.Equal(4, g.Word("len"));
        Assert.Equal(Cell(8, 10), g.Head);
        var away = Cell(Cols - 2, 1);                           // (stars come where chance has them: out of the way)
        g.Put("star_cell", Star, away);
        g.Key(KeyRight);                                        // off, a cell at once
        Assert.Equal(1, g.Word("state"));
        if (g.Head == Cell(8, 10)) g.Step();
        Assert.Equal(Cell(9, 10), g.Head);

        g.Put("star_cell", Star, g.Ahead);                      // a star: points, longer, another star
        var star = g.Ahead;
        g.Step();
        Assert.Equal(star, g.Head);
        Assert.Equal(10, g.Long("score"));
        Assert.Equal(1, g.Word("got"));
        Assert.True(g.Word("star_cell") >= 0 && g.Word("star_cell") != star);
        Assert.Equal(Star, g.Grid(g.Word("star_cell")));
        g.Put("star_cell", Star, away);
        if (g.Word("gold_cell") >= 0) g.Put("gold_cell", Gold, away + Cols);
        g.Step(); g.Step();
        Assert.Equal(6, g.Word("len"));

        var (x0, y0) = (g.Head % Cols, g.Head / Cols);          // two turns pressed ahead: down, then left
        g.Key(KeyDown); g.Key(KeyLeft);
        Assert.Equal(2, g.Word("qn"));
        g.Step();
        g.Step();
        Assert.Equal(Cell(x0 - 1, y0 + 1), g.Head);
        Assert.Equal(2, g.Word("dir"));
        g.Key(KeyRight);                                        // back into itself: nothing
        Assert.Equal(0, g.Word("qn"));

        g.Put("gold_cell", Gold, g.Ahead);                      // a golden star: five times
        g.SetWord("gold_t", 300);
        var before = g.Long("score");
        g.Step();
        Assert.Equal(before + 50, g.Long("score"));
        Assert.Equal(0, g.Word("gold_t"));

        g.SetGrid(g.Ahead, Rock);                               // a rock: it crashes, then waits at its start
        g.Step();
        Assert.Equal(3, g.Word("state"));
        g.Frames(75);
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(2, g.Word("lives"));
        Assert.Equal(4, g.Word("len"));
        Assert.Equal(Cell(8, 10), g.Head);

        g.Key(KeyUp);                                           // the field's edge: the same
        for (var i = 0; i < 12 && g.Word("state") == 1; i++) g.Step();
        Assert.Equal(3, g.Word("state"));
        Assert.Equal(Cell(8, 0), g.Head);
        g.Frames(75);
        Assert.Equal(1, g.Word("lives"));

        g.SetWord("lives", 2);
        g.Key(KeyRight);                                        // the tenth star opens the wormhole
        g.SetWord("got", 9);
        g.Put("star_cell", Star, g.Ahead);
        g.Step();
        Assert.Equal(10, g.Word("got"));
        Assert.Equal(-1, g.Word("star_cell"));
        Assert.True(g.Word("hole_cell") >= 0);
        Assert.Equal(Hole, g.Grid(g.Word("hole_cell")));
        g.Put("hole_cell", Hole, g.Ahead);                      // into it: through, the next level, another comet
        g.Step();
        Assert.Equal(4, g.Word("state"));
        g.Frames(60);
        Assert.Equal(1, g.Word("level"));
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(3, g.Word("lives"));
        Assert.Equal(Cell(6, 10), g.Head);
        Assert.Equal(Rock, g.Grid(Cell(4, 5)));                 // (Asteroid Belt)
        Assert.Equal(0, g.Word("got"));

        g.Key(KeyRight);                                        // paused, and on again
        g.Type("p");
        Assert.Equal(2, g.Word("state"));
        g.Type("p");
        Assert.Equal(1, g.Word("state"));

        g.SetWord("lives", 1);                                  // the last comet crashes: the end, the best kept
        g.SetGrid(g.Ahead, Rock);
        g.Step();
        g.Frames(75);
        Assert.Equal(5, g.Word("state"));
        Assert.True(g.Best > 0);
        g.Type("n");
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(0, g.Word("level"));
        Assert.Equal(3, g.Word("lives"));
        Assert.Equal(0, g.Long("score"));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(5)]
    public void What_Comet_Trail_draws_of_what_changed_is_what_it_draws_whole(int seed)
    {
        using var g = new Game();
        g.SetLong("seed", seed * 2654435761u is var s0 ? (int)(s0 | 1) : 1);
        int[] dx = [1, 0, -1, 0], dy = [0, 1, 0, -1];
        int Next(int cell, int d)
        {
            var (x, y) = (cell % Cols + dx[d], cell / Cols + dy[d]);
            return x < 0 || x >= Cols || y < 0 || y >= Rows ? -1 : y * Cols + x;
        }
        int Far(int a, int b) => a < 0 || b < 0 ? 0 : Math.Abs(a % Cols - b % Cols) + Math.Abs(a / Cols - b / Cols);

        var moves = 0;
        var levels = 0;
        for (var f = 0; f < 6000 && g.Word("state") != 5; f++)  // a pilot: toward the star (or the wormhole), round what is in the way
        {
            var state = g.Word("state");
            if (state == 0) { g.Key(KeyRight); continue; }
            if (state == 1 && g.Word("qn") == 0)
            {
                var target = g.Word("star_cell") >= 0 ? g.Word("star_cell") : g.Word("hole_cell");
                var dir = g.Word("dir");
                var best = -1;
                foreach (var d in new[] { dir, (dir + 1) % 4, (dir + 3) % 4 })
                    if (Next(g.Head, d) is var c && c >= 0 && g.Grid(c) is 0 or Star or Gold or Hole
                        && (best < 0 || Far(c, target) < Far(Next(g.Head, best), target)))
                        best = d;
                if (best >= 0) g.SetWord("dir", best);
            }
            var head = g.Head;
            var level = g.Word("level");
            g.M.RunFrame();
            if (g.Head != head) moves++;
            if (g.Word("level") != level) levels++;
        }
        Assert.True(moves > 300, $"{moves} moves");
        Assert.True(levels >= 1, $"{levels} levels");

        for (var i = 0; i < 200 && g.Word("state") is 3 or 4; i++) g.M.RunFrame();  // (not crashing, nor going through)
        if (g.Word("gold_t") is > 0 and <= 160)                                             // (not blinking, drawn so)
        {
            g.SetWord("gold_t", 300);
            g.SetGrid(g.Word("gold_cell"), Gold);
        }
        void Still(int n)                                                                     // (the comet still)
        {
            for (var i = 0; i < n; i++) { g.SetWord("move_t", 0); g.M.RunFrame(); }
        }
        Still(3);                                                                             // (the screen as drawn)
        for (var i = 0; i < 8 && g.Word("state") == 1 && (g.Word("anim") & 3) != 1; i++)    // what turns, three frames
            Still(1);                                                                         // from its next turn
        var changes = g.Picture();
        g.SetWord("full", 1);
        Still(2);
        var whole = g.Picture();
        var w = g.M.Video.ScreenWidth;
        var differ = Enumerable.Range(w * 20, changes.Length - w * 20).Where(i => changes[i] != whole[i]).ToArray();
        Assert.True(differ.Length == 0, $"{differ.Length} pixels differ: " + string.Join("; ", differ.Take(8).Select(i => $"{i % w},{i / w} {changes[i]:X6}/{whole[i]:X6}"))
            + $" state {g.Word("state")} len {g.Word("len")} dir {g.Word("dir")} head {g.Head % Cols},{g.Head / Cols} level {g.Word("level")} star {g.Word("star_cell") % Cols},{g.Word("star_cell") / Cols}"
            + " grid row 16: " + string.Join("", Enumerable.Range(0, Cols).Select(x => g.Grid(16 * Cols + x))) + " row 15: " + string.Join("", Enumerable.Range(0, Cols).Select(x => g.Grid(15 * Cols + x))) + " row 17: " + string.Join("", Enumerable.Range(0, Cols).Select(x => g.Grid(17 * Cols + x))));
    }

    [Fact]
    public void Comet_Trail_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "comettrail.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "comettrail.app")), r.Output);
    }
}
