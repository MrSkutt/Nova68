using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS's font editor (HD/system/apps/fonts.s): NovaOS's font to start from, a letter chosen by typing
/// it, drawn on with the mouse (it grows), made wider, rubbed out and undone, and saved as an .n68f the editor's
/// BitmapFont reads.</summary>
[Collection(nameof(CpuCollection))]
public class FontsAppTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "fonts.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    private const int BigX = 312, BigY = 26, BtnX = 600 - 100, BtnStep = 24;

    [Fact]
    public void A_letter_is_drawn_made_wider_rubbed_out_undone_and_saved_as_the_editor_reads_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        Directory.CreateDirectory(Path.Combine(dir, "system", "fonts"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" }) File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "fonts.app"), Path.Combine(dir, "system", "apps", "fonts.app"));
        foreach (var f in new[] { "console.n68f", "novaos.n68f" })
            File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f), Path.Combine(dir, "system", "fonts", f));
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "system/apps/fonts.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            uint At(string n) => app + (uint)Symbols.Value[n];
            int Word(string n) => (short)m.Bus.Read16(At(n));
            uint Font() => m.Bus.Read32(At("font"));
            var (top, left) = NovaOSTests.FrontOrigin(m);
            void Keys(params int[] keys)
            {
                foreach (var k in keys) { m.Input.KeyDown(k); Frames(2); }
                foreach (var k in keys.Reverse()) m.Input.KeyUp(k);
                Frames(20);
            }
            (int, int) Pixel(int x, int y) => (left + BigX + x * 20 + 10, top + BigY + y * 20 + 10);   // (20: its zoom for ß)
            void Click((int X, int Y) p) { m.Input.MouseMove(p.X, p.Y); Frames(10); m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(10); }

            Assert.Equal((10, 32, 224), (m.Bus.Read16(Font() + 4), m.Bus.Read16(Font() + 8), m.Bus.Read16(Font() + 10)));
            Assert.Equal('A' - 32, Word("chosen"));
            m.Input.Text("ß"); Frames(10);                                      // typed: chosen
            var ss = 0xDF - 32;
            Assert.Equal(ss, Word("chosen"));
            Assert.Equal(0, m.Bus.Read8(Font() + 16 + (uint)ss));               // (not drawn yet)

            // A stem drawn down column 1, rows 2 to 8: it grows to 2 wide
            var (sx, sy) = Pixel(1, 2);
            m.Input.MouseMove(sx, sy); Frames(10);
            m.Input.MouseButton(0, true); Frames(3);
            for (var y = 3; y <= 8; y++) { var (x2, y2) = Pixel(1, y); m.Input.MouseMove(x2, y2); Frames(3); }
            m.Input.MouseButton(0, false); Frames(10);
            uint rowsOff = m.Bus.Read32(At("rows_off"));
            ushort Row(int y) => m.Bus.Read16(Font() + rowsOff + (uint)(ss * 10 + y) * 2);
            Assert.Equal(2, m.Bus.Read8(Font() + 16 + (uint)ss));
            for (var y = 0; y < 10; y++) Assert.Equal(y is >= 2 and <= 8 ? 0x4000 : 0, Row(y));

            Click((left + BtnX + 40, top + BigY + 1 * BtnStep + 10));          // Wider: 3
            Assert.Equal(3, m.Bus.Read8(Font() + 16 + (uint)ss));
            Click(Pixel(1, 5));                                                 // on a pixel: rubbed out
            Assert.Equal(0, Row(5));
            Keys(0xE3, 0x1D);                                                   // Cmd+Z: back
            Assert.Equal(0x4000, Row(5));

            Keys(0xE3, 0x16);                                                   // Cmd+S: the sheet, "mine", Return
            m.Input.Text("mine"); Frames(10);
            m.Input.KeyDown(0x28); Frames(2); m.Input.KeyUp(0x28); Frames(30);
            var saved = BitmapFont.Read(File.ReadAllBytes(Path.Combine(dir, "mine.n68f")));
            Assert.Equal((10, 32, 224, 0), (saved.Height, saved.First, saved.Letters.Count, saved.FixedWidth));
            Assert.Equal(1, saved.RowBytes);                                    // (all 8 wide or less: a byte a row)
            var letter = saved.At('ß')!;
            Assert.Equal(3, letter.Width);
            Assert.True(letter[1, 2] && letter[1, 5] && letter[1, 8] && !letter[0, 5] && !letter[1, 1]);
            Assert.Equal(BitmapFont.NovaOS().At('A')!.Rows, saved.At('A')!.Rows);   // (the rest as it was)
            Assert.Equal(0, Word("modified"));
        }
        finally { Directory.Delete(dir, true); }
    }
}
