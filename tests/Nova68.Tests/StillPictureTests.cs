using System.Runtime.InteropServices;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A picture that would be the last one again is not drawn, and one that would not be always is.</summary>
[Collection(nameof(CpuCollection))]
public class StillPictureTests
{
    private const uint Bitmap = 0x10000, List = 0x60000, Map = 0x70000, Tiles = 0x71000, Image = 0x80000;

    // A screen with all there is on it: a bitmap, a line list, a tile layer and a sprite
    private static (Video Video, byte[] Ram, uint[] Screen) Screen()
    {
        var ram = new byte[MemoryMap.RamSize];
        var v = new Video { Ram = ram };
        void W(uint reg, uint value, int size) => v.Write(reg, value, size);
        void Put(uint at, uint value) { for (var i = 0; i < 4; i++) ram[at + i] = (byte)(value >> 24 - i * 8); }
        W(Video.Bitmap, Bitmap, 4);
        for (var i = 0; i < 256; i++) W(Video.Palette + (uint)i * 4, 0xFF000000 | (uint)(i * 0x010203), 4);
        W(Video.Copper, List, 4);
        Put(List, 50u << 16 | Video.Backdrop); Put(List + 4, 0x123456);
        Put(List + 8, 90u << 16 | Video.Backdrop); Put(List + 12, 0x654321);
        Put(List + 16, 0xFFFF0000);
        W(Video.TileBase + Video.TCtrl, Video.TileOn, 2);
        W(Video.TileBase + Video.TMapWidth, 4, 2); W(Video.TileBase + Video.TMapHeight, 4, 2);
        W(Video.TileBase + Video.TMap, Map, 4); W(Video.TileBase + Video.TTiles, Tiles, 4);
        ram[Map + 1] = 3;                                       // (its first tile the fourth, the rest the first)
        W(Video.SpriteBase + Video.SImage, Image, 4);
        W(Video.SpriteBase + Video.SX, 100u << 16, 4); W(Video.SpriteBase + Video.SY, 60u << 16, 4);
        W(Video.SpriteBase + Video.SWidth, 16, 2); W(Video.SpriteBase + Video.SHeight, 16, 2);
        W(Video.SpriteBase + Video.SCtrl, Video.SpriteOn | 3 << 4, 2);
        ram.AsSpan((int)Image, 256).Fill(200);
        W(Video.Control, Video.ControlBitmapOn | Video.ControlCopperOn, 2);
        return (v, ram, new uint[Video.MaxWidth * Video.MaxHeight]);
    }

    private static bool Settled(Video v, byte[] ram, uint[] screen)
    {
        for (var i = 0; i < 12; i++)
            if (!v.RenderIfChanged(ram, screen)) return true;
        return false;
    }

    [Fact]
    public void What_a_picture_is_drawn_from_draws_it_again_and_nothing_else_does()
    {
        var (v, ram, screen) = Screen();
        Assert.True(Settled(v, ram, screen));
        var fresh = new uint[screen.Length];
        void Changes(string what, Action change, bool picture = true)
        {
            Assert.True(Settled(v, ram, screen), what);
            change();
            Assert.True(v.RenderIfChanged(ram, screen), what);
            var (other, _, _) = Screen();                       // … and it is the picture it is to be
            for (uint r = 0; r < v.Registers.Length; r += 4)
                if (r != Video.Hit) other.Write(r, (uint)(v.Registers[(int)r] << 24 | v.Registers[(int)r + 1] << 16 | v.Registers[(int)r + 2] << 8 | v.Registers[(int)r + 3]), 4);
            other.Render(ram, fresh);
            other.Render(ram, fresh);                           // (the colours just written count from the frame's start)
            Assert.True(fresh.AsSpan().SequenceEqual(screen), what);
        }
        Changes("a pixel, the first", () => ram[Bitmap] = 7);
        Changes("a pixel, the last", () => ram[Bitmap + 320 * 180 - 1] = 7);
        Changes("the line list's value", () => ram[List + 7] = 0x99);
        Changes("the line list's end", () => ram[List + 8] = ram[List + 9] = 0xFF);
        Changes("the tile map", () => ram[Map + 3] = 3);
        Changes("a tile's pixel", () => ram[Tiles + 3 * 64 + 5] = 9);
        Changes("a sprite's pixel", () => ram[Image + 255] = 9);
        Changes("a sprite's place", () => v.Write(Video.SpriteBase + Video.SX, 101u << 16, 4));
        Changes("a sprite off", () => v.Write(Video.SpriteBase + Video.SCtrl, 0, 2));
        Changes("a colour", () => v.Write(Video.Palette + 7 * 4, 0xFFFF0000, 4));
        Changes("the scroll", () => v.Write(Video.ScrollX, 3, 4));
        Changes("the mode", () => v.Write(Video.Mode, 1, 2));

        _ = v.Read(Video.Width, 2);                             // (the first read puts the size in its register)
        Assert.True(Settled(v, ram, screen));
        ram[Tiles + 7 * 64] = 9;                                // a tile not shown, memory beside, what only answers
        ram[Bitmap - 1] = 9;
        ram[List + 0x400] = 9;
        v.Write(Video.Hit, 0x00010002, 4);
        _ = v.Read(Video.Beam, 2);
        Assert.False(v.RenderIfChanged(ram, screen));

        v.Render(ram, screen);                                  // drawn from outside (a state loaded): the next is too
        Assert.True(v.RenderIfChanged(ram, screen));
    }

    [Fact]
    public void Colours_written_as_they_are_draw_nothing_and_others_do_while_they_last()
    {
        var (v, ram, screen) = Screen();
        v.Write(Video.Control, Video.ControlBitmapOn, 2);       // (no line list)
        var beam = 0.0;
        v.BeamPosition = () => beam;
        Assert.True(Settled(v, ram, screen));
        beam = 0.5;
        v.Write(Video.Palette + 4, 0xFF010203, 4);
        Assert.False(v.RenderIfChanged(ram, screen));
        v.Write(Video.Backdrop, 0x445566, 4);                   // half way down, …
        v.Write(Video.Control, 0, 2);
        Assert.True(v.RenderIfChanged(ram, screen));
        Assert.NotEqual(screen[0], screen[170 * 320]);
        Assert.True(v.RenderIfChanged(ram, screen));            // … the whole picture's from the next
        Assert.Equal(screen[0], screen[170 * 320]);
        Assert.True(Settled(v, ram, screen));
    }

    [Theory]
    [InlineData("asm/hello/hello")]
    [InlineData("asm/copper/copper")]
    [InlineData("asm/planes/planes")]
    [InlineData("asm/sprites/sprites")]
    [InlineData("asm/truecolour/truecolour")]
    [InlineData("basic/tiles")]
    [InlineData("basic/steer")]
    public void A_program_looks_the_same_as_when_every_picture_is_drawn(string program)
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var full = Path.Combine(root.FullName, "HD", "examples", program.Replace('/', Path.DirectorySeparatorChar) + ".n68");
        List<int> Frames(bool off, out long drawn)
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(Path.GetDirectoryName(full));
            m.Host.BootPath = Path.GetFileName(full);
            m.Host.FromOutside = _ => new DateTime(2026, 12, 23).Ticks;
            m.Reset();
            m.Video.Still.Off = off;
            var seen = new List<int>();
            for (var i = 0; i < 240; i++)
            {
                if (i == 120) m.Input.KeyDown(0x4F);
                if (i == 150) m.Input.KeyUp(0x4F);
                m.RunFrame();
                var hash = new HashCode();
                hash.AddBytes(MemoryMarshal.AsBytes(m.Screen.AsSpan(0, m.Video.ScreenWidth * m.Video.ScreenHeight)));
                seen.Add(hash.ToHashCode());
            }
            drawn = m.Pictures;
            return seen;
        }
        var always = Frames(true, out var all);
        Assert.Equal(always, Frames(false, out var some));
        Assert.Equal(240, all);
        Assert.True(some <= all);
    }

    [Fact]
    public void A_still_screen_costs_no_pictures()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();                                              // (no drive: the ROM's own screen)
        for (var i = 0; i < 200; i++) m.RunFrame();
        var before = m.Pictures;
        for (var i = 0; i < 600; i++) m.RunFrame();
        Assert.InRange(m.Pictures - before, 0, 100);            // (its cursor blinks)
    }
}
