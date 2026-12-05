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
