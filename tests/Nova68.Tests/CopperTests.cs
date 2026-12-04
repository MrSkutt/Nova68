using Nova68.Core;

namespace Nova68.Tests;

public class CopperTests
{
    private const uint List = 0x0100, Map = 0x1000, Tiles = 0x2000, Img = 0x3000, Fb = 0x10000;
    private const uint Red = 0xFFFF_0000, Green = 0xFF00_FF00, Blue = 0xFF00_00FF;

    private readonly byte[] _ram = new byte[0x40000];
    private readonly Video _v = new();
    private readonly uint[] _out = new uint[Video.MaxWidth * Video.MaxHeight];
    private uint _at = List;

    public CopperTests()
    {
        _v.Write(Video.Mode, 0, 2); // 320 × 180
        _v.Write(Video.Palette + 1 * 4, Red, 4);
        _v.Write(Video.Palette + 2 * 4, Green, 4);
        _v.Write(Video.Palette + 3 * 4, Blue, 4);
        _v.Write(Video.Copper, List, 4);
        _v.Write(Video.Control, Video.ControlCopperOn, 2);
    }

    private uint Px(int x, int y) => _out[y * 320 + x];

    private void Entry(int line, uint reg, uint value)
    {
        _ram[_at] = (byte)(line >> 8); _ram[_at + 1] = (byte)line;
        _ram[_at + 2] = (byte)(reg >> 8); _ram[_at + 3] = (byte)reg;
        _ram[_at + 4] = (byte)(value >> 24); _ram[_at + 5] = (byte)(value >> 16);
        _ram[_at + 6] = (byte)(value >> 8); _ram[_at + 7] = (byte)value;
        _at += 8;
    }

    private void Render()
    {
        Entry(Video.CopperEnd, 0, 0);
        _v.Render(_ram, _out);
    }

    [Fact]
    public void Backdrop_changes_per_line_without_touching_cpu_registers()
    {
        _v.Write(Video.Backdrop, 0x00_0000FF, 4);
        Entry(10, Video.Backdrop, 0x00_FF0000);
        Entry(20, Video.Backdrop, 0x00_00FF00);
        Render();

        Assert.Equal(Blue, Px(0, 9));
        Assert.Equal(Red, Px(0, 10));
        Assert.Equal(Red, Px(319, 19));
        Assert.Equal(Green, Px(0, 20));
        Assert.Equal(Green, Px(0, 179));
        Assert.Equal(0x0000_00FFu, _v.Read(Video.Backdrop, 4)); // the CPU's register is untouched

        _v.Write(Video.Control, 0, 2); // the list off: the whole picture blue
        _v.Render(_ram, _out);
        Assert.Equal(Blue, Px(0, 100));
    }

    [Fact]
    public void Split_screen_scrolls_and_repoints_a_tile_layer()
    {
        // Map A: tile 1 (red pixel top left) in cell 0. Map B: tile 2 (green) in cell 0.
        _ram[Tiles + 64] = 1;
        _ram[Tiles + 128] = 2;
        _ram[Map + 1] = 1;           // map A, 40 × 23 tiles
        _ram[Map + 0x800 + 1] = 2;   // karta B
        var r = Video.TileBase;
        _v.Write(r + Video.TCtrl, Video.TileOn, 2);
        _v.Write(r + Video.TMapWidth, 40, 2);
        _v.Write(r + Video.TMapHeight, 23, 2);
        _v.Write(r + Video.TMap, Map, 4);
        _v.Write(r + Video.TTiles, Tiles, 4);

        // From line 64: map B, moved 5 pixels right and so that its first row lands on line 64
        Entry(64, r + Video.TMap, Map + 0x800);
        Entry(64, r + Video.TScrollX, unchecked((uint)-5));
        Entry(64, r + Video.TScrollY, unchecked((uint)-64));
        Render();

        Assert.Equal(Red, Px(0, 0));
        Assert.Equal(Green, Px(5, 64));
        Assert.NotEqual(Green, Px(0, 64));
        Assert.NotEqual(Red, Px(0, 64));
    }

    [Fact]
    public void Palette_change_affects_the_lines_below()
    {
        Array.Fill(_ram, (byte)1, (int)Fb, 320 * 180); // the whole bitmap colour 1
        _v.Write(Video.Bitmap, Fb, 4);
        _v.Write(Video.Control, Video.ControlBitmapOn | Video.ControlCopperOn, 2);
        Entry(90, Video.Palette + 1 * 4, Green);
        Render();

        Assert.Equal(Red, Px(10, 89));
        Assert.Equal(Green, Px(10, 90));
        Assert.Equal(Red, _v.Read(Video.Palette + 4, 4));
    }

    [Fact]
    public void Bitmap_pointer_shows_row_y_of_the_new_buffer()
    {
        const uint b = Fb + 0x10000;
        Array.Fill(_ram, (byte)1, (int)Fb, 320 * 180);
        Array.Fill(_ram, (byte)2, (int)b, 320 * 180);
        _ram[b + 320 * 5] = 3;                     // row 5 of buffer B starts blue
        _v.Write(Video.Bitmap, Fb, 4);
        _v.Write(Video.Control, Video.ControlBitmapOn | Video.ControlCopperOn, 2);
        // Buffer B's first row on screen line 100: the pointer = B − 100 rows
        Entry(100, Video.Bitmap, b - 100 * 320);
        Render();

        Assert.Equal(Red, Px(0, 99));
        Assert.Equal(Green, Px(1, 100));
        Assert.Equal(Blue, Px(0, 105));
    }

    [Fact]
    public void Sprite_is_reused_further_down_the_screen()
    {
        Array.Fill(_ram, (byte)3, (int)Img, 8 * 8);
        var s = Video.SpriteBase;
        _v.Write(s + Video.SCtrl, Video.SpriteOn | 3 << 4, 2);
        _v.Write(s + Video.SX, 10 << 16, 4);
        _v.Write(s + Video.SY, 10 << 16, 4);
        _v.Write(s + Video.SImage, Img, 4);
        _v.Write(s + Video.SWidth, 8, 2);
        _v.Write(s + Video.SHeight, 8, 2);
        Entry(40, s + Video.SX, 200 << 16);
        Entry(40, s + Video.SY, 100 << 16);
        Render();

        Assert.Equal(Blue, Px(10, 10));
        Assert.Equal(Blue, Px(17, 17));
        Assert.Equal(Blue, Px(200, 100));
        Assert.Equal(Blue, Px(207, 107));
        Assert.NotEqual(Blue, Px(10, 100));
    }

    [Fact]
    public void Word_writes_mode_and_end_of_list()
    {
        _ram[Tiles + 64] = 1;
        _ram[Map + 1] = 1;
        var r = Video.TileBase;
        _v.Write(r + Video.TMapWidth, 1, 2);
        _v.Write(r + Video.TMapHeight, 1, 2);
        _v.Write(r + Video.TMap, Map, 4);
        _v.Write(r + Video.TTiles, Tiles, 4);
        _v.Write(r + Video.TCtrl, Video.TileOn, 2);
        Entry(20, (r + Video.TCtrl) | Video.CopperWord, 0); // only TL_CTRL, not TL_MAPW next to it
        Entry(30, Video.Mode | Video.CopperWord, 3);        // the mode does not change mid-picture
        Render();

        Assert.Equal(Red, Px(0, 16));
        Assert.Equal(Red, Px(8, 16));     // an 8 pixel wide map that wraps
        Assert.NotEqual(Red, Px(0, 24));
        Assert.Equal(320, _v.ScreenWidth);
        Assert.Equal(1u, _v.Read(r + Video.TMapWidth, 2));
    }
}
