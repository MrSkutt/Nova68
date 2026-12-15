using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class StardustTests
{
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
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "stardust.s"), options).Symbols;
    });

    [Fact]
    public void Stardust_drops_moves_clears_rows_bursts_a_comets_row_pauses_and_ends_when_full()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "stardust.app"), Path.Combine(dir, "system", "apps", "stardust.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/stardust.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            var sym = Symbols.Value;
            uint At(string name) => app + (uint)sym[name];
            int Word(string name) => (short)m.Bus.Read16(At(name));
            void SetWord(string name, int v) => m.Bus.Write16(At(name), (ushort)v);
            byte Cell(int row, int col) => m.Bus.Read8(At("well") + (uint)(row * 10 + col));
            void SetCell(int row, int col, int v) => m.Bus.Write8(At("well") + (uint)(row * 10 + col), (byte)v);
            int Filled() => Enumerable.Range(0, 220).Count(i => m.Bus.Read8(At("well") + (uint)i) != 0);
            void Piece(int piece, int px) { SetWord("piece", piece); SetWord("rot", 0); SetWord("px", px); SetWord("py", 0); SetWord("since_comet", 0); }
            void Type(string c) { m.Input.Text(c); Frames(3); }

            Assert.Equal(0, Word("state"));                         // playing
            Piece(1, 3);                                            // the square, dropped: four blocks at the bottom
            Type(" ");
            Assert.Equal(4, Filled());
            Assert.NotEqual(0, Cell(21, 4));

            Piece(2, 3);                                            // Left held: on and on, to the wall
            m.Input.KeyDown(0x50); Frames(40); m.Input.KeyUp(0x50); Frames(2);
            Assert.Equal(0, Word("px"));

            for (var r = 0; r < 22; r++) for (var c = 0; c < 10; c++) SetCell(r, c, 0);
            foreach (var c in new[] { 0, 1, 2, 7, 8, 9 }) SetCell(21, c, 3);
            SetCell(20, 0, 3);
            Piece(0, 3);                                            // the long one into the gap: the row flares, then goes
            var before = m.Bus.Read32(At("score"));
            Type(" ");
            Assert.Equal(1, Word("state"));                         // (flaring)
            Frames(25);
            Assert.Equal(0, Word("state"));
            Assert.Equal(1, Word("lines"));
            Assert.True(m.Bus.Read32(At("score")) >= before + 50);
            Assert.NotEqual(0, Cell(21, 0));                        // the block above fell in
            Assert.Equal(1, Filled());

            for (var c = 0; c < 10; c++) if (c != 4) SetCell(21, c, 0);
            SetCell(21, 0, 3); SetCell(21, 1, 3);
            Piece(7, 3);                                            // a comet: its row bursts, filled or not
            Type(" ");
            Frames(25);
            Assert.Equal(0, Filled());
            Assert.Equal(2, Word("lines"));

            var rnd = new Random(3);
            for (var r = 14; r < 22; r++) for (var c = 0; c < 10; c++) if (rnd.Next(10) < 7 && c != (r % 10)) SetCell(r, c, 1 + rnd.Next(7));
            Piece(2, 4); SetWord("py", 6); SetWord("next", 0);
            Type("x"); Frames(3);                                   // (turned: drawn again)

            for (var r = 0; r < 22; r++) for (var c = 0; c < 10; c++) SetCell(r, c, 0);
            Type("p");                                              // paused, and on again
            Assert.Equal(2, Word("state"));
            Type("p");
            Assert.Equal(0, Word("state"));

            for (var r = 2; r < 22; r++) for (var c = 0; c < 9; c++) SetCell(r, c, 4);
            Piece(1, 3);                                            // no room: the end
            Type(" ");
            Assert.Equal(3, Word("state"));
            Assert.True(m.Bus.Read32(At("keep") + 4) > 0);          // the best kept
            Type("n");
            Assert.Equal(0, Word("state"));
            Assert.Equal(0, Filled());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Stardust_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        foreach (var app in new[] { "stardust", "deepfield" })
        {
            var r = M68kAssembler.AssembleFile(Path.Combine(dir, app + ".s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, app + ".app")), r.Output);
        }
    }
}
