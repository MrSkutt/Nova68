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

    /// <summary>Runs <paramref name="body"/> on a 100 × 40 canvas at $40 0000; the machine after it.</summary>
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
                        moveq   #40,d3
                        rom     ROM_GFXCANVAS
                {{body}}
                        moveq   #0,d1
                        rom     ROM_EXIT
                label:  dc.b    "OK",0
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
}
