using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class DeepFieldTests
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
        return M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "deepfield.s"), options).Symbols;
    });

    [Fact]
    public void Deep_Field_is_scanned_safely_first_marked_with_the_right_button_charted_and_lost()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "deepfield.app"), Path.Combine(dir, "system", "apps", "deepfield.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/deepfield.app";
            uint app = 0;
            m.Host.AppLoaded += (_, at) => app = at;
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            Assert.NotEqual(0u, app);
            var sym = Symbols.Value;
            uint At(string name) => app + (uint)sym[name];
            int Word(string name) => m.Bus.Read16(At(name));
            byte Cell(int i) => m.Bus.Read8(At("field") + (uint)i);
            var (top, left) = NovaOSTests.FrontOrigin(m);
            int cx0 = left + (440 - 10 * 18) / 2, cy0 = top + 38 + 8;
            void Press(int i, int button = 0)
            {
                m.Input.MouseMove(cx0 + i % 10 * 18 + 9, cy0 + i / 10 * 18 + 9); Frames(3);
                m.Input.MouseButton(button, true); Frames(2);
                m.Input.MouseButton(button, false); Frames(3);
            }

            Assert.Equal(0, Word("state"));                                 // ready: no holes yet
            Press(55);                                                      // the first scan: never a hole, none round it
            Assert.Equal(1, Word("state"));
            Assert.Equal(12, Enumerable.Range(0, 100).Count(i => (Cell(i) & 0x80) != 0));
            foreach (var n in new[] { 44, 45, 46, 54, 55, 56, 64, 65, 66 }) Assert.Equal(0, Cell(n) & 0x80);
            Assert.NotEqual(0, Cell(55) & 0x40);                            // scanned, and (0 around it) its neighbours

            var shut = Enumerable.Range(0, 100).First(i => (Cell(i) & 0x40) == 0);
            Press(shut, 1);                                                 // the right button: a beacon
            Assert.NotEqual(0, Cell(shut) & 0x20);
            Assert.Equal(1, Word("beacons"));
            Press(shut);                                                    // (a click on a beacon: nothing)
            Assert.Equal(0, Cell(shut) & 0x40);
            Press(shut, 1);                                                 // and taken away
            Assert.Equal(0, Cell(shut) & 0x20);

            for (var i = 0; i < 100; i++)                                   // every sector without a hole: charted
                if ((Cell(i) & 0xC0) == 0)
                {
                    m.Bus.Write32(At("frames"), 0);                         // (in no time, as an easy field is)
                    Press(i);
                }
            Assert.Equal(2, Word("state"));
            Assert.Equal(1, m.Bus.Read16(At("keep") + 6));                // its best time kept (Small's): a second at least

            m.Input.Text(" "); Frames(5);                                   // Space: a new field
            Assert.Equal(0, Word("state"));
            Press(0);
            var hole = Enumerable.Range(0, 100).First(i => (Cell(i) & 0x80) != 0);
            Press(hole);                                                    // a black hole: lost
            Assert.Equal(3, Word("state"));
            Assert.Equal(hole, Word("hit"));
            m.Input.Text("3"); Frames(5);                                   // 3: Large
            Assert.Equal((24, 13, 60), (Word("cols"), Word("rows"), Word("holes")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Deep_Field_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "deepfield.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "deepfield.app")), r.Output);
    }
}
