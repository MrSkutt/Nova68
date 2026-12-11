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

[Collection(nameof(CpuCollection))]
public class SpectrumTests
{
    /// <summary>A .dat of the example: four planes, then palettes of 16 colours, one for every
    /// <paramref name="segment"/> pixels of a line (or one for all) → the picture it shows.</summary>
    private static uint[] Expected(byte[] dat, int segment)
    {
        const int w = 320, h = 180, plane = w / 8 * h;
        var picture = new uint[w * h];
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
            {
                var c = 0;
                for (var p = 0; p < 4; p++)
                    if ((dat[p * plane + y * (w / 8) + x / 8] >> (7 - x % 8) & 1) != 0) c |= 1 << p;
                var palette = segment == 0 ? 0 : y * (w / segment) + x / segment;
                picture[y * w + x] = System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(dat.AsSpan(4 * plane + (palette * 16 + c) * 4)) & 0xFF_FFFF;
            }
        return picture;
    }

    [Fact]
    public void Spectrum_512_gives_every_segment_of_every_line_its_own_colours()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var dir = Path.Combine(root.FullName, "HD", "examples", "asm", "spectrum");
        var spectrum = Expected(File.ReadAllBytes(Path.Combine(dir, "spectrum.dat")), 32);
        var plain = Expected(File.ReadAllBytes(Path.Combine(dir, "plain.dat")), 0);
        Assert.True(spectrum.Distinct().Count() > 10000);

        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "spectrum.n68";
        m.Reset();
        uint[] Screen() => m.Screen[..(320 * 180)].Select(p => p & 0xFF_FFFF).ToArray();
        void Space()
        {
            m.Input.KeyDown(0x2C);
            m.RunFrame();
            m.Input.KeyUp(0x2C);
            for (var i = 0; i < 3; i++) m.RunFrame();
        }
        for (var i = 0; i < 10; i++) m.RunFrame();
        // Every pixel the colour its segment's palette gives it, frame after frame
        Assert.Equal(spectrum, Screen());
        m.RunFrame();
        Assert.Equal(spectrum, Screen());
        Space();                                                 // 16 colours …
        Assert.Equal(plain, Screen());
        Space();                                                 // … and back
        Assert.Equal(spectrum, Screen());
    }
}

public class MidLineTests
{
    private readonly byte[] _ram = new byte[0x10000];
    private readonly Video _v = new();
    private readonly uint[] _out = new uint[Video.MaxWidth * Video.MaxHeight];

    public MidLineTests()
    {
        _v.Write(Video.Mode, 0, 2);                               // 320 × 180, no bitmap: the backdrop shows
        _v.Write(Video.Backdrop, 0x000010, 4);
    }

    private uint Px(int x, int y) => _out[y * 320 + x] & 0xFF_FFFF;

    [Fact]
    public void A_colour_written_mid_line_starts_where_the_beam_is()
    {
        _v.Render(_ram, _out);                                    // a frame: the colours it starts with
        // The beam half way along line 10 when the CPU writes the backdrop
        var at = 10.5 / 180;
        _v.BeamPosition = () => at;
        Assert.Equal(10u, _v.Read(Video.Beam, 2));
        Assert.Equal(160u, _v.Read(Video.BeamX, 2));
        _v.Write(Video.Backdrop, 0xFF0000, 4);
        _v.Render(_ram, _out);
        Assert.Equal(0x000010u, Px(159, 10));                    // before the beam: the old colour
        Assert.Equal(0xFF0000u, Px(160, 10));                    // from the beam on: the new
        Assert.Equal(0xFF0000u, Px(0, 11));
        Assert.Equal(0x000010u, Px(319, 9));
    }

    [Fact]
    public void The_line_list_writes_at_a_position_on_its_line()
    {
        // line 5: at x 100 the backdrop green, at x 200 blue; line 6 starts as it ended
        uint list = 0x1000, at = list;
        void Entry(int line, uint reg, uint value)
        {
            _ram[at] = (byte)(line >> 8); _ram[at + 1] = (byte)line;
            _ram[at + 2] = (byte)(reg >> 8); _ram[at + 3] = (byte)reg;
            System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(_ram.AsSpan((int)at + 4), value);
            at += 8;
        }
        Entry(5, Video.CopperHPos, 100);
        Entry(5, Video.Backdrop, 0x00FF00);
        Entry(5, Video.CopperHPos, 200);
        Entry(5, Video.Backdrop, 0x0000FF);
        Entry(Video.CopperEnd, 0, 0);
        _v.Write(Video.Copper, list, 4);
        _v.Write(Video.Control, Video.ControlCopperOn, 2);
        // a sprite across the change, drawn on both sides of it
        _ram[0x2000] = 1;
        for (var i = 0; i < 16 * 16; i++) _ram[0x2000 + i] = 1;
        _v.Write(Video.Palette + 4, 0xFFFFFFFF, 4);
        var spr = Video.SpriteBase;
        _v.Write(spr + Video.SImage, 0x2000, 4);
        _v.Write(spr + Video.SWidth, 16, 2);
        _v.Write(spr + Video.SHeight, 16, 2);
        _v.Write(spr + Video.SX, 92u << 16, 4);
        _v.Write(spr + Video.SY, 0, 4);
        _v.Write(spr + Video.SCtrl, Video.SpriteOn, 2);
        _v.Render(_ram, _out);
        Assert.Equal(0x000010u, Px(120, 4));
        Assert.Equal(0x000010u, Px(60, 5));
        Assert.Equal(0x00FF00u, Px(150, 5));
        Assert.Equal(0x0000FFu, Px(250, 5));
        Assert.Equal(0x0000FFu, Px(10, 6));
        Assert.Equal(0xFFFFFFu, Px(95, 5));                       // the sprite before the change …
        Assert.Equal(0xFFFFFFu, Px(105, 5));                      // … and after it
    }
}
