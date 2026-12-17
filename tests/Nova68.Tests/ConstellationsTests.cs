using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class ConstellationsTests
{
    private const int KeyRight = 0x4F, KeyLeft = 0x50, KeyDown = 0x51, KeyUp = 0x52;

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
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "constellations.s"), options).Symbols;
    });

    /// <summary>NovaOS with Constellations open, and what a test needs to read and change in it.</summary>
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
            File.Copy(Path.Combine(Root(), "HD", "system", "apps", "constellations.app"), Path.Combine(_dir, "system", "apps", "constellations.app"));
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(_dir);
            M.Host.BootPath = "system/apps/constellations.app";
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
        public void SetWord(string name, int v) => M.Bus.Write16(At(name), (ushort)v);
        public void SetLong(string name, int v) => M.Bus.Write32(At(name), (uint)v);
        public long Long(string name) => M.Bus.Read32(At(name));
        public int Byte(string name, int i) => M.Bus.Read8(At(name) + (uint)i);
        public int Sym(int card) => Byte("sym", card);
        public int State(int card) => Byte("cstate", card);
        public uint Best(int size) => M.Bus.Read16(At("keep") + 4 + (uint)(2 * size));
        public void Type(string c) { M.Input.Text(c); Frames(3); }
        public void Key(int code) { M.Input.KeyDown(code); Frames(1); M.Input.KeyUp(code); Frames(2); }
        /// <summary>Card <paramref name="card"/> turned with the keyboard: its frame there, Space.</summary>
        public void Turn(int card)
        {
            Mark(Word("cursor"));                               // (as the arrows do: both cells drawn again)
            SetWord("show_cur", 1);
            SetWord("cursor", card);
            Mark(card);
            Type(" ");
        }
        public void Mark(int card)
        {
            M.Bus.Write8(At("dirty") + (uint)card, 0xFF);
            M.Bus.Write8(At("changed"), 0xFF);
        }
        public bool Still => Enumerable.Range(0, Word("ncards")).All(c => Byte("anim", c) == 0) && Word("wait_t") == 0 && Word("won_t") == 0;
        public void Settle() { for (var i = 0; i < 200 && !Still; i++) M.RunFrame(); }
        public uint[] Picture() => M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
    }

    [Fact]
    public void Constellations_turns_pairs_back_and_away_and_lights_the_sky_when_all_are_found()
    {
        using var g = new Game();
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(24, g.Word("ncards"));                     // 12 pairs: each picture twice
        Assert.All(Enumerable.Range(0, 24).GroupBy(g.Sym), grp => Assert.Equal(2, grp.Count()));
        Assert.Equal(0, g.Word("turns"));
        Assert.Equal(0, g.Long("frames"));                       // (the time from the first card turned)

        var a = 0;
        var same = Enumerable.Range(1, 23).First(c => g.Sym(c) == g.Sym(a));
        var other = Enumerable.Range(1, 23).First(c => g.Sym(c) != g.Sym(a));
        g.Turn(a); g.Turn(other);                                // two that differ: turned back
        Assert.Equal(1, g.Word("turns"));
        Assert.Equal(1, g.State(a));
        g.Settle();
        Assert.Equal(0, g.State(a));
        Assert.Equal(0, g.State(other));
        Assert.True(g.Long("frames") > 0);

        g.Turn(a); g.Turn(other);                                // … at once with the next card
        var third = Enumerable.Range(1, 23).First(c => c != other && c != same);
        g.Turn(third);
        Assert.Equal(2, g.Byte("akind", a));                     // (turning back)
        Assert.Equal(1, g.State(third));
        Assert.Equal(third, g.Word("pick1"));
        g.Settle();

        var sameAsThird = Enumerable.Range(0, 24).First(c => c != third && g.Sym(c) == g.Sym(third));
        g.Turn(sameAsThird);                                     // the same: they go
        g.Settle();
        Assert.Equal(2, g.State(third));
        Assert.Equal(2, g.State(sameAsThird));
        Assert.Equal(1, g.Word("found"));

        foreach (var grp in Enumerable.Range(0, 24).Where(c => g.State(c) == 0).GroupBy(g.Sym).ToList())
        {                                                        // all the rest found
            var cards = grp.ToArray();
            g.Turn(cards[0]); g.Turn(cards[1]);
            g.Settle();
        }
        g.Frames(5);
        Assert.Equal(1, g.Word("state"));                        // the end: the constellation lit, the fewest turns kept
        Assert.Equal(1, g.Word("lit"));
        Assert.Equal(12, g.Word("found"));
        Assert.Equal((uint)g.Word("turns"), g.Best(1));

        g.Type("1");                                             // the small size: 6 pairs
        Assert.Equal(0, g.Word("state"));
        Assert.Equal(12, g.Word("ncards"));
        Assert.Equal(0, g.Word("turns"));
        g.Type("3");                                             // the large: 20, each picture
        Assert.Equal(40, g.Word("ncards"));
        Assert.Equal(20, Enumerable.Range(0, 40).Select(g.Sym).Distinct().Count());

        g.Mark(g.Word("cursor")); g.SetWord("cursor", 0); g.SetWord("show_cur", 1);  // the arrows move the frame, within the grid
        g.Key(KeyLeft);
        Assert.Equal(0, g.Word("cursor"));
        g.Key(KeyRight); g.Key(KeyDown);
        Assert.Equal(9, g.Word("cursor"));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(7)]
    public void What_Constellations_draws_of_what_changed_is_what_it_draws_whole(int seed)
    {
        using var g = new Game();
        g.SetLong("seed", (int)((uint)seed * 2654435761u | 1));
        g.Type("n");
        var rnd = new Random(seed);
        for (var i = 0; i < 30 && g.Word("state") == 0; i++)    // turned at random, settled or not, the frame moved
        {
            var down = Enumerable.Range(0, g.Word("ncards")).Where(c => g.State(c) == 0).ToArray();
            if (down.Length == 0) break;
            g.Turn(down[rnd.Next(down.Length)]);
            g.Frames(rnd.Next(12));
            if (rnd.Next(4) == 0) g.Key(rnd.Next(2) == 0 ? KeyRight : KeyDown);
        }
        g.Settle();
        g.SetLong("frames", 120 * 60);                           // (the time: no second ends while it is looked at)
        g.Frames(3);
        var changes = g.Picture();
        g.SetWord("full", 1);
        g.Frames(2);
        var whole = g.Picture();
        var w = g.M.Video.ScreenWidth;
        var differ = Enumerable.Range(w * 20, changes.Length - w * 20).Where(i => changes[i] != whole[i]).ToArray();
        Assert.True(differ.Length == 0, $"{differ.Length} pixels differ, the first at {differ.FirstOrDefault() % w}, {differ.FirstOrDefault() / w}");
    }

    [Fact]
    public void Constellations_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "constellations.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "constellations.app")), r.Output);
    }
}
