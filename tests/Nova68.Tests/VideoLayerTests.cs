using Nova68.Core;

namespace Nova68.Tests;

public class VideoLayerTests
{
    private const uint Red = 0xFFFF_0000, Green = 0xFF00_FF00, Blue = 0xFF00_00FF, Back = 0xFF10_2030;
    private const uint Map0 = 0x1000, Tiles0 = 0x2000, Map1 = 0x3000, Tiles1 = 0x4000, Img = 0x8000;

    private readonly byte[] _ram = new byte[0x10000];
    private readonly Video _v = new();
    private readonly uint[] _out = new uint[Video.MaxWidth * Video.MaxHeight];

    public VideoLayerTests()
    {
        _v.Write(Video.Mode, 0, 2); // 320 × 180
        _v.Write(Video.Backdrop, Back & 0xFF_FFFF, 4);
        _v.Write(Video.Palette + 1 * 4, Red, 4);
        _v.Write(Video.Palette + 2 * 4, Green, 4);
        _v.Write(Video.Palette + 3 * 4, Blue, 4);
    }

    private uint Px(int x, int y) => _out[y * 320 + x];

    private void Render() => _v.Render(_ram, _out);

    private void W16(uint a, int v) { _ram[a] = (byte)(v >> 8); _ram[a + 1] = (byte)v; }

    private void Tile(int layer, uint map, uint tiles, int mapW, int mapH, bool big = false, int sx = 0, int sy = 0)
    {
        var r = Video.TileBase + (uint)layer * Video.TileStride;
        _v.Write(r + Video.TCtrl, (uint)(Video.TileOn | (big ? Video.TileSize16 : 0)), 2);
        _v.Write(r + Video.TMapWidth, (uint)mapW, 2);
        _v.Write(r + Video.TMapHeight, (uint)mapH, 2);
        _v.Write(r + Video.TMap, map, 4);
        _v.Write(r + Video.TTiles, tiles, 4);
        _v.Write(r + Video.TScrollX, (uint)sx, 4);
        _v.Write(r + Video.TScrollY, (uint)sy, 4);
    }

    private void Sprite(int n, double x, double y, int w, int h, int ctrl = Video.SpriteOn | 3 << 4,
        double scaleX = 0, double scaleY = 0, int angle = 0, int alpha = 0)
    {
        var r = Video.SpriteBase + (uint)n * Video.SpriteStride;
        _v.Write(r + Video.SCtrl, (uint)ctrl, 2);
        _v.Write(r + Video.SAlpha, (uint)alpha, 2);
        _v.Write(r + Video.SX, (uint)(int)(x * 65536), 4);
        _v.Write(r + Video.SY, (uint)(int)(y * 65536), 4);
        _v.Write(r + Video.SImage, Img, 4);
        _v.Write(r + Video.SWidth, (uint)w, 2);
        _v.Write(r + Video.SHeight, (uint)h, 2);
        _v.Write(r + Video.SScaleX, (uint)(int)(scaleX * 65536), 4);
        _v.Write(r + Video.SScaleY, (uint)(int)(scaleY * 65536), 4);
        _v.Write(r + Video.SAngle, (uint)angle, 2);
    }

    [Fact]
    public void Tile_layer_draws_map_with_flips_scroll_and_wrap()
    {
        // Tile 1: left column red, the rest transparent. Map 2 × 1: tile 1, tile 1 flipped horizontally.
        for (var y = 0; y < 8; y++) _ram[Tiles0 + 64 + y * 8] = 1;
        W16(Map0, 1);
        W16(Map0 + 2, 1 | Video.MapFlipX);
        Tile(0, Map0, Tiles0, 2, 1);
        Render();

        Assert.Equal(Red, Px(0, 0));
        Assert.Equal(Back, Px(1, 0));   // index 0 is transparent
        Assert.Equal(Red, Px(15, 7));   // flipped: the right column
        Assert.Equal(Red, Px(16, 0));   // the map wraps: 16 pixels wide
        Assert.Equal(Red, Px(0, 8));    // and 8 pixels high

        _v.Write(Video.TileBase + Video.TScrollX, unchecked((uint)-1), 4);
        Render();
        Assert.Equal(Red, Px(0, 0));    // x = −1 is the map's right column
        Assert.Equal(Red, Px(1, 0));
        Assert.Equal(Back, Px(2, 0));
    }

    [Fact]
    public void Big_tiles_and_vertical_flip()
    {
        _ram[Tiles0 + 256 + 0] = 2;           // tile 1, the top left pixel
        W16(Map0, 1 | Video.MapFlipY);
        Tile(0, Map0, Tiles0, 1, 1, big: true, sy: 3);
        Render();
        Assert.Equal(Green, Px(0, 12));       // row 15 of the tile, scrolled up 3
        Assert.Equal(Back, Px(0, 13));
    }

    [Fact]
    public void Layers_and_sprite_priorities_are_ordered()
    {
        _ram[Tiles0 + 64] = 1;                // layer 0: red pixel at (0, 0)
        W16(Map0, 1);
        Tile(0, Map0, Tiles0, 40, 1);
        _ram[Tiles1 + 64] = 2;                // layer 1: green pixel at (0, 0)
        W16(Map1, 1);
        Tile(1, Map1, Tiles1, 40, 1);
        _ram[Img] = 3;                        // sprite: blue 1 × 1
        Sprite(0, 0, 0, 1, 1, ctrl: Video.SpriteOn | 2 << 4);
        Render();
        Assert.Equal(Red, Px(0, 0));          // layer 0 in front of a sprite with priority 2

        Sprite(0, 0, 0, 1, 1, ctrl: Video.SpriteOn | 3 << 4);
        Render();
        Assert.Equal(Blue, Px(0, 0));

        _v.Write(Video.TileBase + Video.TCtrl, 0, 2);
        Sprite(0, 0, 0, 1, 1, ctrl: Video.SpriteOn | 1 << 4);
        Render();
        Assert.Equal(Green, Px(0, 0));        // layer 1 in front of priority 1
    }

    [Fact]
    public void Sprite_position_flip_and_order()
    {
        // 4 × 2: top row 1 1 2 2, bottom 3 0 0 0
        byte[] img = [1, 1, 2, 2, 3, 0, 0, 0];
        img.CopyTo(_ram, Img);
        Sprite(5, 10, 20, 4, 2);
        Render();
        Assert.Equal(Red, Px(10, 20));
        Assert.Equal(Green, Px(13, 20));
        Assert.Equal(Blue, Px(10, 21));
        Assert.Equal(Back, Px(11, 21));
        Assert.Equal(Back, Px(14, 20));

        Sprite(5, 10, 20, 4, 2, ctrl: Video.SpriteOn | Video.SpriteFlipX | Video.SpriteFlipY | 3 << 4);
        Render();
        Assert.Equal(Green, Px(10, 21));
        Assert.Equal(Blue, Px(13, 20));

        // A higher number is in front
        _ram[Img + 0x100] = 3;
        Sprite(6, 10, 21, 1, 1);
        _v.Write(Video.SpriteBase + 6 * Video.SpriteStride + Video.SImage, Img + 0x100, 4);
        Render();
        Assert.Equal(Blue, Px(10, 21));
    }

    [Fact]
    public void Sprite_scales_and_rotates_around_its_centre()
    {
        // 2 × 2: red top left, green top right, blue bottom left
        byte[] img = [1, 2, 3, 0];
        img.CopyTo(_ram, Img);

        Sprite(0, 100, 100, 2, 2, scaleX: 2, scaleY: 2); // 4 × 4 around (101, 101)
        Render();
        Assert.Equal(Red, Px(99, 99));
        Assert.Equal(Green, Px(102, 99));
        Assert.Equal(Blue, Px(99, 102));
        Assert.Equal(Back, Px(102, 102));
        Assert.Equal(Back, Px(98, 99));

        Sprite(0, 100, 100, 2, 2, angle: 16384); // a quarter turn clockwise
        Render();
        Assert.Equal(Blue, Px(100, 100));       // bottom left ends up top left
        Assert.Equal(Red, Px(101, 100));
        Assert.Equal(Green, Px(101, 101));
        Assert.Equal(Back, Px(100, 101));
    }

    [Fact]
    public void Palette_alpha_and_sprite_transparency_blend()
    {
        _v.Write(Video.Backdrop, 0, 4);                     // svart
        _v.Write(Video.Palette + 4 * 4, 0x80FF_FFFF, 4);    // white, half transparent
        _ram[Img] = 4;
        _ram[Img + 1] = 1;
        Sprite(0, 0, 0, 2, 1);
        Render();
        Assert.Equal(0xFF80_8080u, Px(0, 0));
        Assert.Equal(Red, Px(1, 0));

        Sprite(0, 0, 0, 2, 1, alpha: 128);                  // transparency 128 of 255
        Render();
        Assert.Equal(0xFF7F_0000u, Px(1, 0));
    }
}
