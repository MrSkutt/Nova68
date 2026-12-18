using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Basic's fonts: FONT LOAD (read as the program is compiled), FONT, TEXT and TEXT WIDTH with them as the
/// editor's Font Editor draws them, and PRINT with an 8 × 8 one.</summary>
[Collection(nameof(CpuCollection))]
public class BasicFontTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private const uint Mailbox = 0x03F0_0000;
    private const int W = 100, H = 16;

    // The program run with its fonts beside it; the machine after 30 frames
    private static Machine Run(string source, params (string Name, BitmapFont Font)[] fonts)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-basicfont").FullName;
        try
        {
            foreach (var (name, font) in fonts) File.WriteAllBytes(Path.Combine(dir, name), font.Write());
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, source);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();
            return m;
        }
        finally { Directory.Delete(dir, true); }
    }

    // The program's pixels of colour 9 in the top left W × H, as it put them in the mailbox (a byte each)
    private static readonly string Look = $"""
        FOR Y = 0 TO {H - 1} : FOR X = 0 TO {W - 1}
          IF POINT(X, Y) = 9 THEN POKE {Mailbox} + Y * {W} + X, 1
        NEXT : NEXT
        """;

    private static HashSet<(int, int)> Lit(Machine m) =>
        [.. from y in Enumerable.Range(0, H) from x in Enumerable.Range(0, W) where m.Bus.Read8(Mailbox + (uint)(y * W + x)) == 1 select (x, y)];

    private static BitmapFont Proportional()
    {
        var font = BitmapFont.NovaOS();
        var ss = font.Letters['ß' - font.First];
        ss.Width = 12;
        for (var y = 0; y < font.Height; y++) ss[y % 12, y] = true;
        return font;
    }

    [Fact]
    public void Text_is_drawn_with_the_font_FONT_chose_as_the_editor_shows_it()
    {
        var font = Proportional();
        using var m = Run($"""
            CLSG
            FONT LOAD 3, "mine.n68f"
            FONT 3
            INKG 9 : TEXT 3, 4, "Hi åß€!"
            LOKE {Mailbox + 0x8000}, TEXT WIDTH("Hi åß€!")
            FONT 0
            LOKE {Mailbox + 0x8004}, TEXT WIDTH("abc")
            {Look}
            """, ("mine.n68f", font));
        var drawn = new HashSet<(int, int)>();
        font.Draw("Hi åß€!", 3, 4, (x, y) => drawn.Add((x, y)));
        Assert.Equal(drawn, Lit(m));
        Assert.Equal((uint)font.Width("Hi åß€!"), m.Bus.Read32(Mailbox + 0x8000));
        Assert.Equal(24u, m.Bus.Read32(Mailbox + 0x8004));
    }

    [Fact]
    public void Print_takes_an_8_by_8_font_and_its_letters_the_ROMs_where_it_has_none()
    {
        var eight = BitmapFont.System8x8();
        eight.SetRange(32, 127);
        Array.Fill(eight.Letters['A' - 32].Rows, (ushort)0xAA00);
        using var m = Run($"""
            INK 9 : PAPER 0 : CLS
            FONT LOAD 1, "eight.n68f" : FONT 1
            PRINT "Aé"
            {Look}
            """, ("eight.n68f", eight));
        var expected = new HashSet<(int, int)>();
        for (var y = 0; y < 8; y++)
            for (var x = 0; x < 8; x++)
            {
                if (x % 2 == 0) expected.Add((x, y));                                    // its A
                if (BitmapFont.System8x8().At('é')![x, y]) expected.Add((8 + x, y));    // the ROM's é
            }
        Assert.Equal(expected, Lit(m));
    }

    [Fact]
    public void A_font_not_loaded_or_not_there_is_told()
    {
        using var m = Run("""
            FONT 5
            PRINT "not here"
            """);
        Assert.Contains(TextScreen.Read(m), l => l.Contains("no font has that number"));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = BasicCompiler.CompileText("FONT LOAD 1, \"nowhere.n68f\"\nFONT LOAD 16, \"x.n68f\"\n", Path.Combine(Path.GetTempPath(), "f.bas"), options);
        Assert.Contains(r.Errors, e => e.Message.Contains("there is no nowhere.n68f"));
        Assert.Contains(r.Errors, e => e.Message.Contains("1 to 15"));
    }
}
