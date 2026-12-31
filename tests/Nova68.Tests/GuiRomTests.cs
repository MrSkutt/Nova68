using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The ROM's drawing and controls (calls 23–31), as a program uses them.</summary>
[Collection(nameof(CpuCollection))]
public class GuiRomTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private const uint Canvas = 0x0040_0000, Width = 100;

    /// <summary>Runs <paramref name="body"/> on a 100 × 100 canvas at $40 0000; the machine after it.</summary>
    private static Machine Draw(string body)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-gui").FullName;
        try
        {
            var source = $$"""
                        include "nova68.i"
                        text
                start:  lea     $400000,a0
                        moveq   #{{Width}},d1
                        moveq   #{{Width}},d2
                        moveq   #100,d3
                        rom     ROM_GFXCANVAS
                {{body}}
                        moveq   #0,d1
                        rom     ROM_EXIT
                label:  dc.b    "OK",0
                abc:    dc.b    "A",0,"B",0,"C",0,0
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

    private static byte Pixel(Machine m, int x, int y) => m.Bus.Read8(Canvas + (uint)(y * Width + x));

    [Fact]
    public void The_canvas_is_told_back_so_that_a_program_can_draw_on_it_itself()
    {
        // its address, line, width and height into $41 0000 …
        using var m = Draw("""
                    lea     $410000,a1
                    moveq   #0,d1
            .get:   rom     ROM_GFXCANVASGET
                    move.l  d0,(a1)+
                    addq.l  #1,d1
                    cmp.l   #4,d1
                    bne.s   .get
            """);
        uint L(uint at) => (uint)(m.Bus.Read8(at) << 24 | m.Bus.Read8(at + 1) << 16 | m.Bus.Read8(at + 2) << 8 | m.Bus.Read8(at + 3));
        Assert.Equal((Canvas, Width, Width, 100u), (L(0x410000), L(0x410004), L(0x410008), L(0x41000C)));
    }

    [Fact]
    public void A_fill_is_where_it_is_said_and_cut_to_the_clip()
    {
        using var m = Draw("""
                    moveq   #2,d1
                    moveq   #3,d2
                    moveq   #10,d3
                    moveq   #4,d4
                    moveq   #7,d5
                    rom     ROM_GFXFILL
                    moveq   #20,d1
                    moveq   #0,d2
                    moveq   #30,d3
                    moveq   #40,d4
                    rom     ROM_GFXCLIP
                    moveq   #0,d1
                    moveq   #10,d2
                    moveq   #100,d3
                    moveq   #2,d4
                    moveq   #5,d5
                    rom     ROM_GFXFILL
            """);
        Assert.Equal((7, 7, 0, 0), (Pixel(m, 2, 3), Pixel(m, 11, 6), Pixel(m, 12, 3), Pixel(m, 1, 3)));
        Assert.Equal((0, 5, 5, 0), (Pixel(m, 19, 10), Pixel(m, 20, 10), Pixel(m, 29, 11), Pixel(m, 30, 10)));
    }

    [Fact]
    public void A_button_is_NovaOSs_with_its_label_in_the_middle_and_text_is_measured()
    {
        using var m = Draw("""
                    lea     label(pc),a0
                    moveq   #0,d1
                    rom     ROM_GFXTEXTW
                    move.l  d0,$3FFFF0
                    lea     label(pc),a0
                    moveq   #20,d1
                    moveq   #10,d2
                    moveq   #50,d3
                    moveq   #22,d4
                    moveq   #1,d5
                    rom     ROM_GUIBUTTON
            """);
        var width = (int)m.Bus.Read32(0x3FFFF0);
        Assert.InRange(width, 8, 16);
        // the theme's (NovaOS's) colours: the window round its corners, the edge, the accent with white letters
        // (C_ONACCENT, 255: white whatever the look)
        Assert.Equal((2, 18, 9), (Pixel(m, 20, 10), Pixel(m, 23, 10), Pixel(m, 25, 12)));
        var letters = new List<int>();
        for (var y = 10; y < 32; y++)
            for (var x = 20; x < 70; x++)
                if (Pixel(m, x, y) == 255 && x > 22 && x < 67 && y > 12 && y < 30) letters.Add(x);   // (white in every look)
        Assert.NotEmpty(letters);
        Assert.InRange((letters.Min() + letters.Max()) / 2.0, 43, 47);   // the middle: 20 + 50 / 2
    }

    private static int Long(Machine m, uint at) => (int)m.Bus.Read32(at);

    [Fact]
    public void The_controls_are_round_square_or_raised_as_GuiShape_has_it()
    {
        // four buttons 40 × 20: as they are made, square, raised, and a raised default one; then the shape asked for
        const string Button = """
                    lea     label,a0
                    moveq   #40,d3
                    moveq   #20,d4
                    rom     ROM_GUIBUTTON

            """;
        using var m = Draw($"""
                    moveq   #2,d1
                    moveq   #2,d2
                    moveq   #0,d5
            {Button}
                    moveq   #1,d1
                    rom     ROM_GUISHAPE
                    move.l  d0,$500000
                    moveq   #50,d1
                    moveq   #2,d2
                    moveq   #0,d5
            {Button}
                    moveq   #2,d1
                    move.l  #200,d2
                    move.l  #201,d3
                    rom     ROM_GUISHAPE
                    move.l  d0,$500004
                    moveq   #2,d1
                    moveq   #40,d2
                    moveq   #0,d5
            {Button}
                    moveq   #50,d1
                    moveq   #40,d2
                    moveq   #1,d5
            {Button}
                    moveq   #-1,d1
                    rom     ROM_GUISHAPE
                    move.l  d0,$500008
            """);
        const byte Accent = 9, Face = 17, Edge = 18, Window = 2, Light = 200, Dark = 201;
        Assert.Equal((0u, 1u, 2u), (m.Bus.Read32(0x500000), m.Bus.Read32(0x500004), m.Bus.Read32(0x500008)));
        Assert.Equal((Window, Edge, Face), (Pixel(m, 2, 2), Pixel(m, 20, 2), Pixel(m, 5, 4)));                     // round
        Assert.Equal((Edge, Edge, Face), (Pixel(m, 50, 2), Pixel(m, 89, 21), Pixel(m, 51, 3)));                     // square
        Assert.Equal((Edge, Light, Light, Light), (Pixel(m, 2, 40), Pixel(m, 3, 41), Pixel(m, 20, 41), Pixel(m, 3, 50)));  // raised
        Assert.Equal((Dark, Dark, Dark, Face), (Pixel(m, 40, 58), Pixel(m, 40, 50), Pixel(m, 20, 58), Pixel(m, 5, 43)));
        Assert.Equal((Edge, Accent), (Pixel(m, 50, 40), Pixel(m, 51, 41)));                                         // the default one flat
    }

    [Fact]
    public void A_checkbox_ticked_and_not_and_a_hit_test()
    {
        using var m = Draw("""
                    lea     label(pc),a0
                    moveq   #2,d1
                    moveq   #2,d2
                    moveq   #1,d5
                    rom     ROM_GUICHECKBOX
                    move.l  d0,$3FFFF0
                    lea     label(pc),a0
                    moveq   #2,d1
                    moveq   #20,d2
                    moveq   #0,d5
                    rom     ROM_GUICHECKBOX
                    moveq   #10,d1
                    moveq   #10,d2
                    moveq   #5,d3
                    moveq   #5,d4
                    moveq   #14,d5
                    moveq   #14,d6
                    rom     ROM_GUIHIT
                    move.l  d0,$3FFFF4
                    moveq   #15,d5
                    moveq   #14,d6
                    rom     ROM_GUIHIT
                    move.l  d0,$3FFFF8
            """);
        Assert.InRange(Long(m, 0x3FFFF0), 25, 35);
        Assert.Equal((2, 18, 9, 255), (Pixel(m, 2, 2), Pixel(m, 4, 2), Pixel(m, 3, 4), Pixel(m, 5, 7)));   // ticked: white on the accent
        Assert.Equal(2, Pixel(m, 5, 25));                                                                 // not: the window's white
        Assert.Equal((1, 0), (Long(m, 0x3FFFF4), Long(m, 0x3FFFF8)));
    }

    [Fact]
    public void An_ellipsis_is_three_dots_on_the_line()
    {
        using var m = Draw("""
                    bra.s   .go
            .dots:  dc.b    "a",$E2,$80,$A6,0
                    even
            .go:    lea     .dots(pc),a0
                    moveq   #10,d1
                    moveq   #20,d2
                    moveq   #9,d3
                    moveq   #0,d4
                    rom     ROM_GFXTEXT
                    move.l  d0,$410000
                    lea     .dots(pc),a0
                    moveq   #0,d1
                    rom     ROM_GFXTEXTW
                    move.l  d0,$410004
            """);
        // after the a (5 wide, and a pixel): three dots a pixel apart, where a full stop's is (the row of the
        // letters' feet), and the pen 6 further on
        var dots = from y in Enumerable.Range(0, 100) from x in Enumerable.Range(16, 20) where Pixel(m, x, y) == 9 select (x, y);
        Assert.Equal([(16, 27), (18, 27), (20, 27)], dots.OrderBy(p => p.x));
        Assert.Equal((22u, 12u), (m.Bus.Read32(0x410000), m.Bus.Read32(0x410004)));
    }

    [Fact]
    public void A_diameter_and_a_degree_are_letters_of_their_own()
    {
        using var m = Draw("""
                    lea     .signs(pc),a0
                    moveq   #10,d1
                    moveq   #20,d2
                    moveq   #9,d3
                    moveq   #0,d4
                    rom     ROM_GFXTEXT
                    bra.s   .drawn
            .signs: dc.b    "Ø°",0
                    even
            .drawn:
            """);
        string Row(int y) => string.Concat(Enumerable.Range(10, 9).Select(x => Pixel(m, x, y) == 9 ? '#' : '.'));
        Assert.Equal([".........", "....#..#.", ".###..#.#", "#..##..#.", "#.#.#....", "#.#.#....", "##..#....", ".###.....", "#........", "........."],
                     Enumerable.Range(20, 10).Select(Row));
        var (font, x) = (BitmapFont.NovaOS(), "Ø°");            // and so in a font begun from it
        Assert.Equal([5, 3], x.Select(c => (int)font.Letters[c - 32].Width));
    }

    [Fact]
    public void Segments_one_chosen_and_list_rows()
    {
        using var m = Draw("""
                    lea     abc(pc),a0
                    moveq   #0,d1
                    moveq   #0,d2
                    moveq   #30,d3
                    moveq   #16,d4
                    moveq   #1,d5
                    rom     ROM_GUISEGMENTS
                    move.l  d0,$3FFFF0
                    lea     label(pc),a0
                    moveq   #0,d1
                    moveq   #20,d2
                    moveq   #100,d3
                    moveq   #12,d4
                    moveq   #1,d5
                    rom     ROM_GUILISTROW
                    lea     label(pc),a0
                    moveq   #0,d1
                    moveq   #32,d2
                    moveq   #100,d3
                    moveq   #12,d4
                    moveq   #2,d5
                    rom     ROM_GUILISTROW
            """);
        Assert.Equal(3, Long(m, 0x3FFFF0));
        Assert.Equal((2, 17, 9, 18), (Pixel(m, 0, 0), Pixel(m, 5, 5), Pixel(m, 31, 2), Pixel(m, 60, 5)));
        Assert.Equal((9, 17), (Pixel(m, 99, 21), Pixel(m, 99, 33)));
        Assert.Contains(Enumerable.Range(0, 40).SelectMany(x => Enumerable.Range(20, 12).Select(y => Pixel(m, x, y))), p => p == 255);
    }

    [Fact]
    public void A_field_with_its_cursor_a_slider_and_a_stepper()
    {
        static string Field(string cursor) => $"""
                    lea     label(pc),a0
                    moveq   #0,d1
                    moveq   #0,d2
                    moveq   #60,d3
                    moveq   #16,d4
                    moveq   #{cursor},d5
                    rom     ROM_GUIFIELD
                    moveq   #0,d1
                    moveq   #20,d2
                    moveq   #100,d3
                    move.l  #500,d5
                    rom     ROM_GUISLIDER
                    lea     label(pc),a0
                    moveq   #0,d1
                    moveq   #50,d2
                    moveq   #80,d3
                    moveq   #22,d4
                    rom     ROM_GUISTEPPER
            """;
        // a column of the text's colour 11 high: the cursor (the letters have none)
        static bool Cursor(Machine m) => Enumerable.Range(1, 30).Any(x => Enumerable.Range(2, 11).All(y => Pixel(m, x, y) == 7));
        using (var m = Draw(Field("-1"))) Assert.False(Cursor(m));
        using var c = Draw(Field("1"));
        Assert.True(Cursor(c));
        Assert.Equal((12, 2), (Pixel(c, 0, 0), Pixel(c, 58, 8)));
        Assert.Equal((9, 12, 17), (Pixel(c, 10, 26), Pixel(c, 80, 26), Pixel(c, 49, 27)));   // the accent up to the knob at 45
        var text = Enumerable.Range(50, 22).SelectMany(y => Enumerable.Range(0, 80).Where(x => Pixel(c, x, y) == 7)).ToList();
        Assert.Contains(text, x => x < 21);                                     // < and >, each in its end (as wide as it is high) …
        Assert.Contains(text, x => x > 58);
        Assert.Equal((18, 18), (Pixel(c, 22, 60), Pixel(c, 58, 60)));          // … a line inside it
    }

    [Fact]
    public void A_form_is_drawn_with_its_values_and_says_which_control_and_part_is_at_a_point()
    {
        using var m = Draw("""
                    bra     go
            form:   dc.b    "NFRM"
                    dc.w    1,100,100,3
                    dc.l    0
                    dc.b    FK_BUTTON,FF_BOLD
                    dc.w    1,0,0,40,20
                    dc.l    t_ok-form,0
                    dc.b    FK_SEGMENTS,0
                    dc.w    2,0,30,60,20
                    dc.l    t_abc-form,0
                    dc.b    FK_SLIDER,0
                    dc.w    3,0,60,100,14
                    dc.l    0,0
            t_ok:   dc.b    "OK",0
            t_abc:  dc.b    "A",0,"B",0,"C",0,0
                    even
            values: dc.l    0,1,500
            go:     lea     form(pc),a0
                    lea     values(pc),a1
                    moveq   #0,d1
                    rom     ROM_FORMDRAW
                    lea     form(pc),a0
                    moveq   #10,d1
                    moveq   #10,d2
                    rom     ROM_FORMHIT
                    move.l  d0,$200000
                    moveq   #45,d1
                    moveq   #40,d2
                    rom     ROM_FORMHIT
                    move.l  d0,$200004
                    moveq   #50,d1
                    moveq   #65,d2
                    rom     ROM_FORMHIT
                    move.l  d0,$200008
                    moveq   #90,d1
                    moveq   #90,d2
                    rom     ROM_FORMHIT
                    move.l  d0,$20000C
                    moveq   #3,d1
                    rom     ROM_FORMFIND
                    lea     form(pc),a1
                    sub.l   a1,d0
                    move.l  d0,$200010
            """);
        Assert.Equal(1u, m.Bus.Read32(0x200000));                      // the button
        Assert.Equal((2u << 16) | 2, m.Bus.Read32(0x200004));          // the segments: C, the third
        Assert.Equal((500u << 16) | 3, m.Bus.Read32(0x200008));        // the slider: half way
        Assert.Equal(0u, m.Bus.Read32(0x20000C));                      // nothing there
        Assert.Equal(16u + 2 * 20, m.Bus.Read32(0x200010));            // the slider's control
        Assert.Equal(9, Pixel(m, 4, 10));                               // the default button, on the accent
        Assert.Equal(9, Pixel(m, 22, 33));                              // B chosen, on the accent
        Assert.NotEqual(9, Pixel(m, 2, 33));
    }

    [Fact]
    public void Options_lists_popups_and_progress_are_drawn_and_say_their_parts()
    {
        using var m = Draw("""
                    bra     go
            form:   dc.b    "NFRM"
                    dc.w    1,100,100,5
                    dc.l    0
                    dc.b    FK_RADIO,0
                    dc.w    1,0,0,60,36
                    dc.l    t_abc-form,0
                    dc.b    FK_STEPPER,0
                    dc.w    2,0,40,60,20
                    dc.l    t_ok-form,0
                    dc.b    FK_LIST,0
                    dc.w    3,62,0,38,50
                    dc.l    t_list-form,0
                    dc.b    FK_POPUP,0
                    dc.w    4,0,64,60,20
                    dc.l    t_xyz-form,0
                    dc.b    FK_PROGRESS,0
                    dc.w    5,62,60,38,10
                    dc.l    0,0
            t_ok:   dc.b    "OK",0
            t_abc:  dc.b    "A",0,"B",0,"C",0,0
            t_list: dc.b    "1",0,"2",0,"3",0,"4",0,"5",0,"6",0,"7",0,"8",0,0
            t_xyz:  dc.b    "X",0,"Y",0,"Z",0,0
            t_pq:   dc.b    "P",0,"Q",0,0
                    even
            values: dc.l    0,0,$00020003,$00010000,500
            hit:    lea     values(pc),a1
            hit0:   lea     form(pc),a0
                    rom     ROM_FORMHIT
                    move.l  d0,(a5)+
                    rts
            go:     lea     form(pc),a0
                    lea     values(pc),a1
                    moveq   #0,d1
                    rom     ROM_FORMDRAW
                    lea     $200000,a5
                    sub.l   a1,a1                       ; (no values: no menu open)
                    moveq   #5,d1                       ; the options' third
                    moveq   #30,d2
                    bsr     hit0
                    sub.l   a1,a1
                    moveq   #5,d1                       ; the stepper's <, its >
                    moveq   #45,d2
                    bsr     hit0
                    sub.l   a1,a1
                    moveq   #55,d1
                    moveq   #45,d2
                    bsr     hit0
                    moveq   #65,d1                      ; the list's first row shown: its third
                    moveq   #3,d2
                    bsr     hit
                    moveq   #95,d1                      ; its scroll bar, half way down
                    moveq   #25,d2
                    bsr     hit
                    moveq   #10,d1                      ; the popup's menu, open over the options
                    moveq   #53,d2
                    bsr     hit
                    moveq   #10,d1                      ; the popup itself
                    moveq   #75,d2
                    bsr     hit
                    lea     form(pc),a0                 ; the list's items another's: two, all shown
                    moveq   #3,d1
                    lea     t_pq(pc),a1
                    rom     ROM_FORMTEXT
                    move.l  d0,(a5)+
                    moveq   #65,d1
                    moveq   #3,d2
                    bsr     hit
            """);
        uint R(int i) => m.Bus.Read32(0x200000 + (uint)i * 4);
        Assert.Equal((2u << 16) | 1, R(0));                             // C
        Assert.Equal((0xFFFFu << 16) | 2, R(1));                        // <
        Assert.Equal((1u << 16) | 2, R(2));                             // >
        Assert.Equal((2u << 16) | 3, R(3));                             // the third item, shown first
        Assert.Equal((0x8003u << 16) | 3, R(4));                        // its bar: show from the fourth
        Assert.Equal((2u << 16) | 4, R(5));                             // Z, in the menu over the options
        Assert.Equal((0xFFFFu << 16) | 4, R(6));                        // the popup
        Assert.Equal(0u, R(7));                                         // FormText
        Assert.Equal(3u, R(8));                                         // P: the first, none above it now
        Assert.Equal((9, 255, 9, 0), (Pixel(m, 2, 4), Pixel(m, 5, 5), Pixel(m, 0, 4), Pixel(m, 0, 0)));   // A chosen: face, dot, edge; round
        Assert.Equal(9, Pixel(m, 85, 25));                              // the fourth item chosen, the second row
        Assert.Equal(9, Pixel(m, 50, 20));                              // X chosen, in the menu over the options
        Assert.Equal((9, 17), (Pixel(m, 65, 64), Pixel(m, 97, 64)));    // half way
    }
}
