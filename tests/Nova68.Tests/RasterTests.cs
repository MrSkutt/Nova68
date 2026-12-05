using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class RasterTests
{
    [Fact]
    public void Colour_writes_land_on_the_line_the_beam_is_on()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(root!.FullName, "sdk"))) root = root.Parent;
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
        // Red for half a frame, then black; the beam's line read at the switch
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:  move.w  #0,VID+VID_CTRL                 ; no bitmap: the backdrop shows
            .frame: rom     ROM_WAITVBL
                    move.l  #$FF0000,VID+VID_BACKDROP
                    move.l  #60000,d0                        ; about a third of the frame
            .spin:  subq.l  #1,d0
                    bne.s   .spin
                    move.w  VID+VID_BEAM,$3F00000
                    move.l  #$000000,VID+VID_BACKDROP
                    bra.s   .frame
            """, "raster.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-raster").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "raster.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "raster.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();

            var line = m.Bus.Read16(0x3F00000);
            Assert.InRange(line, 60, 200);                      // somewhere down the picture
            int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
            uint Pixel(int y) => m.Screen[y * w + w / 2] & 0xFFFFFF;
            Assert.Equal(0xFF0000u, Pixel(0));
            Assert.Equal(0xFF0000u, Pixel(line - 1));
            Assert.Equal(0x000000u, Pixel(line + 1));
            Assert.Equal(0x000000u, Pixel(h - 1));
            // The same line every frame: the machine runs the same cycles
            m.RunFrame();
            Assert.Equal(line, m.Bus.Read16(0x3F00000));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
