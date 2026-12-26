using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class SpriteHitTests
{
    private static void Sprite(Machine m, int n, uint image, int w, int h, int x, int y, int angle = 0)
    {
        var b = Video.SpriteBase + (uint)n * Video.SpriteStride;
        m.Video.Write(b + Video.SCtrl, Video.SpriteOn, 2);
        m.Video.Write(b + Video.SImage, image, 4);
        m.Video.Write(b + Video.SWidth, (uint)w, 2);
        m.Video.Write(b + Video.SHeight, (uint)h, 2);
        m.Video.Write(b + Video.SX, (uint)(x << 16), 4);
        m.Video.Write(b + Video.SY, (uint)(y << 16), 4);
        m.Video.Write(b + Video.SAngle, (uint)angle, 2);
    }

    private static uint Hit(Machine m, int a, int b)
    {
        m.Video.Write(Video.Hit, (uint)(a << 16 | b), 4);
        return m.Video.Read(Video.Hit, 4);
    }

    [Fact]
    public void Vid_hit_follows_the_rotation()
    {
        using var m = new Machine();
        const uint bar = 0x10000, dot = 0x11000;
        Array.Fill(m.Bus.Ram, (byte)5, (int)bar, 16 * 2);       // a 16 × 2 bar
        Array.Fill(m.Bus.Ram, (byte)5, (int)dot, 2 * 2);        // a 2 × 2 dot
        Sprite(m, 1, bar, 16, 2, 50, 50);                       // its middle is at 58, 51
        Sprite(m, 2, dot, 2, 2, 57, 44);                        // above the middle
        Assert.Equal(0u, Hit(m, 1, 2));
        Sprite(m, 1, bar, 16, 2, 50, 50, 16384);                // a quarter turn: now upright
        Assert.Equal(1u, Hit(m, 1, 2));
        Assert.Equal(1u, Hit(m, 2, 1));
        Assert.Equal(0u, Hit(m, 1, 1));                         // not with itself
        m.Video.Write(Video.SpriteBase + 2 * Video.SpriteStride + Video.SCtrl, 0, 2);
        Assert.Equal(0u, Hit(m, 1, 2));                         // an off sprite touches nothing
    }
}
