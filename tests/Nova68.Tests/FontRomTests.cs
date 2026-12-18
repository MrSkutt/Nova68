using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The ROM draws with a program's own font (ROM_FONTTEXT, ROM_FONTTEXTW) as the editor's Font Editor shows
/// it, and the console prints with an 8 × 8 one (ROM_CONSOLEFONT).</summary>
[Collection(nameof(CpuCollection))]
public class FontRomTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private const uint Canvas = 0x0040_0000;
    private const int Width = 200, Height = 40;

    // A program run with font.n68f beside it (incbin as font), drawing on a 200 × 40 canvas at $40 0000
    private static Machine Run(BitmapFont font, string body)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-font").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "font.n68f"), font.Write());
            var source = $$"""
                        include "nova68.i"
                        text
                start:  lea     $400000,a0
                        move.l  #{{Width}},d1
                        move.l  #{{Width}},d2
                        moveq   #{{Height}},d3
                        rom     ROM_GFXCANVAS
                {{body}}
                .wait:  rom     ROM_WAITVBL
                        bra.s   .wait
                hello:  dc.b    "Hi åß€!",0
                        even
                font:   incbin  "font.n68f"
                        even
                """;
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = M68kAssembler.AssembleText(source, Path.Combine(dir, "test.s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Output);
            var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            return m;
        }
        finally { Directory.Delete(dir, true); }
    }

    private static uint Long(Machine m, uint at) => m.Bus.Read32(at);

    // The pixels of colour 9 on the canvas, and those C# draws with the font
    private static HashSet<(int, int)> Drawn(Machine m) =>
        [.. from y in Enumerable.Range(0, Height) from x in Enumerable.Range(0, Width) where m.Bus.Read8(Canvas + (uint)(y * Width + x)) == 9 select (x, y)];

    // (bold: each pixel and the one beside it, and each letter a pixel further on)
    private static HashSet<(int, int)> AsTheEditorShows(BitmapFont font, string text, int x, int y, bool bold = false)
    {
        var set = new HashSet<(int, int)>();
        foreach (var ch in text)
            x = font.Draw(ch.ToString(), x, y, (px, py) =>
            {
                set.Add((px, py));
                if (bold) set.Add((px + 1, py));
            }) + (bold ? 1 : 0);
        return set;
    }

    private static BitmapFont Proportional()
    {
        var font = BitmapFont.NovaOS();
        var ss = font.Letters['ß' - font.First];                   // a letter of 12 columns: two bytes a row
        ss.Width = 12;
        for (var y = 0; y < font.Height; y++) ss[y % 12, y] = true;
        return font;
    }

    [Fact]
    public void A_text_is_drawn_with_the_font_as_the_editor_shows_it()
    {
        var font = Proportional();
        using var m = Run(font, """
                    lea     hello(pc),a0
                    lea     font(pc),a1
                    moveq   #3,d1
                    moveq   #4,d2
                    moveq   #9,d3
                    moveq   #0,d4
                    rom     ROM_FONTTEXT
                    move.l  d0,$3FFFF0
                    lea     hello(pc),a0
                    lea     font(pc),a1
                    moveq   #0,d1
                    rom     ROM_FONTTEXTW
                    move.l  d0,$3FFFF4
            """);
        const string text = "Hi åß€!";                           // (€: not in Latin-1, drawn as ?)
        Assert.Equal(AsTheEditorShows(font, text, 3, 4), Drawn(m));
        Assert.Equal((uint)(3 + font.Width(text)), Long(m, 0x3FFFF0));
        Assert.Equal((uint)font.Width(text), Long(m, 0x3FFFF4));
    }

    [Fact]
    public void Bold_doubles_each_pixel_and_the_text_is_cut_to_the_clip()
    {
        var font = Proportional();
        using var m = Run(font, """
                    moveq   #0,d1
                    moveq   #0,d2
                    moveq   #30,d3
                    moveq   #40,d4
                    rom     ROM_GFXCLIP
                    lea     hello(pc),a0
                    lea     font(pc),a1
                    moveq   #2,d1
                    moveq   #1,d2
                    moveq   #9,d3
                    moveq   #STYLE_BOLD,d4
                    rom     ROM_FONTTEXT
                    move.l  d0,$3FFFF0
            """);
        var bold = AsTheEditorShows(font, "Hi åß€!", 2, 1, bold: true);
        Assert.Equal([.. bold.Where(p => p.Item1 < 30)], Drawn(m));
        Assert.Equal((uint)(2 + font.Width("Hi åß€!") + 7), Long(m, 0x3FFFF0));    // (a pixel more a letter)
    }

    [Fact]
    public void The_console_prints_with_an_8_by_8_font_and_takes_no_other()
    {
        var eight = BitmapFont.System8x8();
        eight.SetRange(32, 127);                                     // (the rest the ROM's)
        Array.Fill(eight.Letters['A' - 32].Rows, (ushort)0xAA00);
        using var m = Run(eight, """
                    lea     font(pc),a0
                    rom     ROM_CONSOLEFONT
                    move.l  d0,$3FFFF0
                    moveq   #0,d1
                    moveq   #0,d2
                    rom     ROM_LOCATE
                    moveq   #'A',d1
                    rom     ROM_PUTCHAR
                    move.l  #$E9,d1                     ; é
                    rom     ROM_PUTCHAR
                    lea     $3FF000,a0                  ; not a font: refused
                    rom     ROM_CONSOLEFONT
                    move.l  d0,$3FFFF4
            """);
        Assert.Equal((0u, 0xFFFFFFFFu), (Long(m, 0x3FFFF0), Long(m, 0x3FFFF4)));
        const uint Screen = 0x10000;
        var fg = m.Bus.Read8(Screen);                               // A's first pixel: lit (the font's $AA)
        for (var y = 0; y < 8; y++)
            for (var x = 0; x < 8; x++)
                Assert.Equal(x % 2 == 0, m.Bus.Read8(Screen + (uint)(y * 640 + x)) == fg);
        var rom = BitmapFont.System8x8().At('é')!;                 // é: not in the font, the ROM's
        for (var y = 0; y < 8; y++)
            for (var x = 0; x < 8; x++)
                Assert.Equal(rom[x, y], m.Bus.Read8(Screen + (uint)(y * 640 + 8 + x)) == fg);
    }
}
