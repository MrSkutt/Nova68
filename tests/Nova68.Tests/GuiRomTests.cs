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
        Assert.Equal((2, 18, 9), (Pixel(m, 20, 10), Pixel(m, 23, 10), Pixel(m, 25, 12)));
        var letters = new List<int>();
        for (var y = 10; y < 32; y++)
            for (var x = 20; x < 70; x++)
                if (Pixel(m, x, y) == 2 && x > 22 && x < 67 && y > 12 && y < 30) letters.Add(x);
        Assert.NotEmpty(letters);
        Assert.InRange((letters.Min() + letters.Max()) / 2.0, 43, 47);   // the middle: 20 + 50 / 2
    }

    private static int Long(Machine m, uint at) => (int)m.Bus.Read32(at);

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
        Assert.Equal((2, 18, 9, 2), (Pixel(m, 2, 2), Pixel(m, 4, 2), Pixel(m, 3, 4), Pixel(m, 5, 7)));   // ticked: white on the accent
        Assert.Equal(2, Pixel(m, 5, 25));                                                                 // not: the window's white
        Assert.Equal((1, 0), (Long(m, 0x3FFFF4), Long(m, 0x3FFFF8)));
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
        Assert.Contains(Enumerable.Range(0, 40).SelectMany(x => Enumerable.Range(20, 12).Select(y => Pixel(m, x, y))), p => p == 2);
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
        var dim = Enumerable.Range(50, 22).SelectMany(y => Enumerable.Range(0, 80).Where(x => Pixel(c, x, y) == 8)).ToList();
        Assert.Contains(dim, x => x < 14);
        Assert.Contains(dim, x => x >= 66);
    }
}
