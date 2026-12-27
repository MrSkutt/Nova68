using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The ROM draws with a program's own font (ROM_FONTTEXT, ROM_FONTTEXTW) as the editor's Font Editor shows
/// it, the console prints with an 8 × 8 one (ROM_CONSOLEFONT), and the GUI's text is drawn with one given it (ROM_GUIFONT).</summary>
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

    // NovaOS's look Phosphor's font: the 8 × 8 made proportional, 8 rows (tools/assets/system/make_blocky.cs)
    private static BitmapFont Blocky() =>
        BitmapFont.Read(File.ReadAllBytes(Path.Combine(Root(), "HD", "system", "fonts", "blocky.n68f")));

    [Fact]
    public void The_GUIs_text_is_drawn_with_a_font_given_it_what_it_lacks_as_near_as_it_has()
    {
        var font = Blocky();
        using var m = Run(font, """
                    bra.s   .go
            .hi:    dc.b    "Hiw… x",0
                    even
            .tall:  dc.l    'N68F'
                    dc.w    11,1
            .go:    lea     font(pc),a0
                    rom     ROM_GUIFONT
                    move.l  d0,$3FFFF0
                    lea     .hi(pc),a0
                    moveq   #3,d1
                    moveq   #4,d2
                    moveq   #9,d3
                    moveq   #0,d4
                    rom     ROM_GFXTEXT
                    move.l  d0,$3FFFF4
                    lea     .hi(pc),a0
                    moveq   #0,d1
                    rom     ROM_GFXTEXTW
                    move.l  d0,$3FFFF8
                    lea     .hi(pc),a0                  ; a press in a field 150 wide at 10: its letters from 14
                    moveq   #10,d1
                    move.l  #14+{{W2}}+3,d2
                    move.l  #150,d3
                    moveq   #0,d5
                    rom     ROM_GUIFIELDHIT
                    move.l  d0,$3FFFE0
                    lea     .hi(pc),a0
                    moveq   #10,d1
                    move.l  #14+{{W2}}+5,d2
                    move.l  #150,d3
                    moveq   #0,d5
                    rom     ROM_GUIFIELDHIT
                    move.l  d0,$3FFFE4
                    move.l  $DC0.w,$3FFFE8              ; (the font kept)
                    lea     .tall(pc),a0                ; 11 rows: refused, the font kept
                    rom     ROM_GUIFONT
                    move.l  d0,$3FFFEC
                    move.l  $DC0.w,$3FFFD0
                    suba.l  a0,a0                       ; none: the ROM's again
                    rom     ROM_GUIFONT
                    move.l  $DC0.w,$3FFFD4
            """.Replace("{{W2}}", font.Width("Hi").ToString()));
        const string drawn = "Hiw... x";                            // (… the font has not: three of its full stops)
        Assert.Equal(AsTheEditorShows(font, drawn, 3, 5), Drawn(m)); // (8 rows: a row down, in the middle of 10)
        Assert.Equal((0u, (uint)(3 + font.Width(drawn)), (uint)font.Width(drawn)), (Long(m, 0x3FFFF0), Long(m, 0x3FFFF4), Long(m, 0x3FFFF8)));
        Assert.Equal((2u, 3u), (Long(m, 0x3FFFE0), Long(m, 0x3FFFE4)));   // w is 7 wide: before its middle, after it
        var at = Long(m, 0x3FFFE8);
        Assert.Equal(BitmapFont.Magic, Long(m, at));
        Assert.Equal((0xFFFFFFFFu, at, 0u), (Long(m, 0x3FFFEC), Long(m, 0x3FFFD0), Long(m, 0x3FFFD4)));
    }

    private static byte[] Pixels(Machine m)
    {
        var all = new byte[Width * Height];
        for (var i = 0; i < all.Length; i++) all[i] = m.Bus.Read8(Canvas + (uint)i);
        return all;
    }

    // A button, two segments and a stepper, with the font given the GUI or with the ROM's
    private static byte[] Controls(bool font, int button, int segment, int stepper)
    {
        using var m = Run(Blocky(), $$"""
                    bra.s   .go
            .one:   dc.b    "Explosion",0
            .two:   dc.b    "Hit",0,"Explosion",0,0
            .tempo: dc.b    "Tempo 125",0
                    even
            .go:    {{(font ? "lea     font(pc),a0" : "suba.l  a0,a0")}}
                    rom     ROM_GUIFONT
                    lea     .one(pc),a0
                    moveq   #2,d1
                    moveq   #2,d2
                    moveq   #{{button}},d3
                    moveq   #16,d4
                    moveq   #0,d5
                    rom     ROM_GUIBUTTON
                    lea     .two(pc),a0
                    moveq   #2,d1
                    moveq   #21,d2
                    moveq   #{{segment}},d3
                    moveq   #16,d4
                    moveq   #0,d5
                    rom     ROM_GUISEGMENTS
                    lea     .tempo(pc),a0
                    moveq   #84,d1
                    moveq   #2,d2
                    moveq   #{{stepper}},d3
                    moveq   #16,d4
                    rom     ROM_GUISTEPPER
                    move.l  $DC0.w,$3FFFF0
            """);
        Assert.Equal(font, Long(m, 0x3FFFF0) != 0);                 // (the font the GUI has is kept)
        return Pixels(m);
    }

    [Fact]
    public void A_label_too_wide_for_its_place_in_the_GUIs_font_is_drawn_in_the_ROMs_narrower_letters()
    {
        // Explosion is 62 wide in Phosphor's letters and 47 in the ROM's, Tempo 125 63 and 49: a button 54 wide, two
        // segments of 54 and a stepper with 54 between its ends (each 16) are drawn as with the ROM's letters, the
        // short Hit beside Explosion too (a row of segments has one kind of letters); the stepper's < and > have
        // room in its ends, and are the font's …
        bool End(int i) => i / Width < 20 && (i % Width is >= 84 and < 100 or >= 154 and < 170);
        byte[] Labels(byte[] all) => [.. all.Where((_, i) => !End(i))];
        var narrow = Controls(true, 54, 54, 86);
        var narrowRoms = Controls(false, 54, 54, 86);
        Assert.Equal(Labels(narrowRoms), Labels(narrow));
        Assert.NotEqual(narrowRoms, narrow);
        // … and with room for them, each in the font's own
        var own = Controls(true, 70, 70, 104);
        var roms = Controls(false, 70, 70, 104);
        Assert.NotEqual(roms, own);
        for (var part = 0; part < 3; part++)                        // (all three of them)
        {
            bool In(int i) => part switch { 0 => i / Width < 20 && i % Width < 80, 1 => i / Width >= 20, _ => i / Width < 20 && i % Width >= 84 };
            Assert.Contains(Enumerable.Range(0, own.Length), i => In(i) && own[i] != roms[i]);
        }
    }
}
