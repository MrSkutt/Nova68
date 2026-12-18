using Nova68.Editor.Graphics;

namespace Nova68.Tests;

/// <summary>The sprite editor's tools from NovaOS's Paint: where a polygon, a curve, the spray and the grid's points
/// land, the brush taken, turned and drawn with, and text in the machine's two fonts.</summary>
public class PaintToolTests
{
    private static HashSet<(int, int)> Set(IEnumerable<(int X, int Y)> points) => [.. points];

    [Fact]
    public void A_filled_polygon_is_the_rows_between_its_edges()
    {
        // A square drawn as a polygon is the box, filled or not
        (int, int)[] square = [(2, 2), (9, 2), (9, 7), (2, 7)];
        Assert.Equal(Set(Shapes.Box(2, 2, 9, 7, true)), Set(Shapes.Polygon(square, true)));
        Assert.Equal(Set(Shapes.Box(2, 2, 9, 7, false)), Set(Shapes.Polygon(square, false)));

        // A triangle: wider row by row, nothing outside its corners' box
        var triangle = Set(Shapes.Polygon([(10, 0), (20, 20), (0, 20)], true));
        Assert.Contains((10, 10), triangle);
        Assert.DoesNotContain((2, 5), triangle);
        int Row(int y) => triangle.Count(p => p.Item2 == y);
        Assert.True(Row(5) < Row(10) && Row(10) < Row(15) && Row(20) == 21, $"{Row(5)} {Row(10)} {Row(15)} {Row(20)}");
        Assert.All(triangle, p => Assert.InRange(p.Item1, 0, 20));

        // An open polyline, for the corners clicked so far
        Assert.Equal(Set(Shapes.Line(0, 0, 5, 0).Concat(Shapes.Line(5, 0, 5, 5))), Set(Shapes.Polyline([(0, 0), (5, 0), (5, 5)], closed: false)));
    }

    [Fact]
    public void A_curve_goes_from_end_to_end_through_the_point_it_was_bent_to()
    {
        var curve = Shapes.Curve(0, 0, 40, 0, 20, 10).ToList();
        Assert.Equal((0, 0), curve[0]);
        Assert.Equal((40, 0), curve[^1]);
        Assert.Contains((20, 10), curve);                                   // its middle at the pointer
        Assert.Equal(10, curve.Max(p => p.Y));
        for (var i = 1; i < curve.Count; i++)                               // without gaps
            Assert.True(Math.Abs(curve[i].X - curve[i - 1].X) <= 1 && Math.Abs(curve[i].Y - curve[i - 1].Y) <= 1, $"{curve[i - 1]} {curve[i]}");
        Assert.Equal(Set(Shapes.Line(0, 0, 40, 0)), Set(Shapes.Curve(0, 0, 40, 0, 20, 0)));   // not bent: the line
    }

    [Fact]
    public void The_spray_stays_in_its_round_and_the_grid_takes_the_nearest_point()
    {
        var dots = Shapes.Spray(50, 50, 8, 2000, new Random(1)).ToList();
        Assert.All(dots, d => Assert.True((d.X - 50) * (d.X - 50) + (d.Y - 50) * (d.Y - 50) <= 64));
        Assert.InRange(dots.Count, 1200, 1500);                             // (197 of the square's 289 points)
        Assert.Contains(dots, d => d.X == 42);                              // … as far as its reach

        Assert.Equal([0, 0, 8, 8, 16, -8], new[] { 0, 3, 4, 11, 12, -5 }.Select(v => Shapes.Snap(v, 8)));
        Assert.Equal(13, Shapes.Snap(13, 1));
    }

    [Fact]
    public void A_brush_is_taken_turned_and_drawn_with_its_see_through_left_out()
    {
        // A frame of 8 × 4: a red pixel at (2, 1), a green at (3, 1), the rest see-through
        const uint R = 0xFFFF0000, G = 0xFF00FF00, B = 0xFF0000FF;
        var frame = new uint[8 * 4];
        frame[1 * 8 + 2] = R;
        frame[1 * 8 + 3] = G;
        var brush = Brush.Take(frame, 8, 4, 3, 2, 2, 1)!;                   // (corners in either order)
        Assert.Equal((2, 2), (brush.W, brush.H));
        Assert.Equal([R, G, 0u, 0u], brush.Pixels);
        Assert.Equal((3, 1), (Brush.Take(frame, 8, 4, 5, 1, 99, 1)!.W, Brush.Take(frame, 8, 4, 5, 1, 99, 1)!.H));   // cut to the frame
        Assert.Null(Brush.Take(frame, 8, 4, 10, 10, 20, 20));

        Assert.Equal([G, R, 0u, 0u], brush.FlippedX().Pixels);
        Assert.Equal([0u, 0u, R, G], brush.FlippedY().Pixels);
        var turned = new Brush(3, 2, [R, G, B, 0, 0, 0]).Turned();          // a quarter round, clockwise
        Assert.Equal((2, 3), (turned.W, turned.H));
        Assert.Equal([0u, R, 0u, G, 0u, B], turned.Pixels);
        Assert.Equal(turned.Pixels, turned.Turned().Turned().Turned().Turned().Pixels);
        var twice = brush.Twice();
        Assert.Equal((4, 4), (twice.W, twice.H));
        Assert.Equal([R, R, G, G], twice.Pixels[..4]);
        Assert.Equal(brush.Pixels, twice.Half().Pixels);
        Assert.Equal(1, new Brush(1, 1, [R]).Half().W);

        // Stamped with its middle at (6, 2) on a blue frame: its see-through pixels leave the blue
        var blue = Enumerable.Repeat(B, 8 * 4).ToArray();
        brush.Stamp(blue, 8, 4, 6, 2);
        Assert.Equal([R, G], blue[(1 * 8 + 5)..(1 * 8 + 7)]);
        Assert.Equal(B, blue[2 * 8 + 5]);
        brush.Stamp(blue, 8, 4, 8, 1);                                      // (cut at the edge: its green outside)
        Assert.Equal(R, blue[7]);
    }

    [Fact]
    public void Text_is_drawn_in_the_ROMs_font_and_in_NovaOSs()
    {
        // The 8 × 8 font: what PRINT writes, its letters 8 wide, as the ROM has them (Latin-1: å too)
        var rom = Nova68.Core.SystemRom.Load();
        var at = (int)(System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(Nova68.Core.SystemRom.FontOffset)) - Nova68.Core.MemoryMap.RomBase);
        var a = Set(PixelFont.Text.Draw("A", 10, 20));
        for (var r = 0; r < 8; r++)
            for (var b = 0; b < 8; b++)
                Assert.Equal((rom[at + 'A' * 8 + r] << b & 0x80) != 0, a.Contains((10 + b, 20 + r)));
        Assert.Equal(16, PixelFont.Text.Width("Hi"));
        Assert.NotEmpty(PixelFont.Text.Draw("å", 0, 0));
        Assert.NotEqual(Set(PixelFont.Text.Draw("å", 0, 0)), Set(PixelFont.Text.Draw("a", 0, 0)));

        // NovaOS's: proportional, 10 rows; its own å, ä and ö, and – as -
        var font = PixelFont.NovaOS;
        Assert.Equal(10, font.Height);
        Assert.True(font.Width("i") < font.Width("m"), $"{font.Width("i")} {font.Width("m")}");
        Assert.All(font.Draw("Hej på dig", 0, 0), p => Assert.InRange(p.Y, 0, 9));
        Assert.NotEqual(Set(font.Draw("å", 0, 0)), Set(font.Draw("a", 0, 0)));
        Assert.Equal(Set(font.Draw("-", 0, 0)), Set(font.Draw("–", 0, 0)));
        Assert.Equal(Set(font.Draw("?", 0, 0)), Set(font.Draw("☃", 0, 0)));  // one it has not: ?
    }
}
