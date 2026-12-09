using Nova68.Host;

namespace Nova68.Tests;

public class CrtFilterTests
{
    [Fact]
    public void The_picture_is_drawn_larger_with_lines_between_its_rows()
    {
        const int w = 32, h = 16;
        var pixels = Enumerable.Repeat(0xFF80_8080u, w * h).ToArray();     // grey all over
        var f = new CrtFilter();
        var flat = CrtFilter.Looks.Single(l => l.Name == "Sharp and flat");
        var output = f.Apply(pixels, w, h, 4, flat);

        Assert.Equal((w * 4) * (h * 4), output.Length);
        // In a row of the machine's picture the middle is brighter than its edges (the scanline)
        uint Green(int x, int y) => output[y * w * 4 + x] >> 8 & 255;
        Assert.True(Green(64, 4 * 8 + 2) > Green(64, 4 * 8));
        // Flat: the corners are the picture too
        Assert.NotEqual(0xFF00_0000u, output[0]);

        // Curved: the glass bends away from the corners, which are black
        var tv = CrtFilter.Looks.Single(l => l.Name == "Old TV");
        output = f.Apply(pixels, w, h, 4, tv);
        Assert.Equal(0xFF00_0000u, output[0]);
        Assert.NotEqual(0xFF00_0000u, output[(h * 2) * (w * 4) + w * 2]);   // the middle
    }

    [Fact]
    public void The_scale_follows_the_window()
    {
        Assert.Equal(2, CrtFilter.ScaleFor(360, 500));      // at least twice
        Assert.Equal(3, CrtFilter.ScaleFor(360, 1080));
        Assert.Equal(4, CrtFilter.ScaleFor(360, 2160));     // no more than 1440 rows
        Assert.Equal(6, CrtFilter.ScaleFor(180, 1080));
    }
}

public class MonitorFrameTests
{
    [Theory]
    [InlineData("C64", 16 / 9.0)]
    [InlineData("Atari", 16 / 9.0)]
    [InlineData("TV", 4 / 3.0)]
    [InlineData("VGA", 4 / 3.0)]
    public void A_monitor_has_its_glass_the_shape_of_the_picture_inside_the_window(string name, double aspect)
    {
        var frame = Nova68.Host.MonitorFrame.Find(name);
        Assert.NotNull(frame);
        foreach (var (w, h) in new[] { (1280, 720), (800, 800), (2000, 900) })
        {
            using var layers = frame!.Render(w, h, aspect);
            var g = layers.Glass;
            Assert.True(g.Left > 0 && g.Top > 0 && g.Right < w && g.Bottom < h, $"{name} {w}×{h}: the glass {g} outside the window");
            Assert.Equal(aspect, g.Width / g.Height, 2);
            Assert.True(g.Width > w * 0.45 || g.Height > h * 0.45, "the monitor as big as fits");
            // Under: the monitor and the wall, covering the window; over: see-through in the glass's middle
            Assert.Equal(255, layers.Under.GetPixel(2, 2).Alpha);
            Assert.InRange(layers.Over.GetPixel((int)g.MidX, (int)g.MidY).Alpha, 0, 40);          // only the glass's faint light
            Assert.Equal(255, layers.Over.GetPixel((int)g.Left + 1, (int)g.Top + 1).Alpha);   // a rounded corner covered
        }
        Assert.Null(Nova68.Host.MonitorFrame.Find("Amiga"));
    }
}
