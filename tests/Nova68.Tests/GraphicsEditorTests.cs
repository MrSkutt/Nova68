using Nova68.Editor.Graphics;

namespace Nova68.Tests;

public class GraphicsEditorTests
{
    private const uint Red = 0xFFFF0000, Blue = 0xFF0000FF, Glass = 0x80FFFFFF;

    [Fact]
    public void A_sheet_is_saved_as_a_png_that_loads_back_the_same()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sprite").FullName;
        try
        {
            var sheet = new SpriteSheet(8, 4, 3);
            sheet.Frames[0][0] = Red;
            sheet.Frames[1][8 * 4 - 1] = Blue;
            sheet.Frames[2][5] = Glass;
            var path = Path.Combine(dir, "hero_W8_H4_B3.png");
            sheet.Save(path);

            // As Basic reads it: the PNG decoder of the compiler
            var picture = Nova68.Basic.Png.Decode(File.ReadAllBytes(path));
            Assert.Equal((24, 4), (picture.Width, picture.Height));        // three frames in a row
            Assert.Equal(Red, picture.Pixels[0]);
            Assert.Equal(Blue, picture.Pixels[3 * 24 + 15]);                // the second frame's last pixel

            // And the editor finds the size in the name
            var back = SpriteSheet.Load(path);
            Assert.Equal((8, 4, 3), (back.W, back.H, back.Frames.Count));
            for (var f = 0; f < 3; f++) Assert.Equal(sheet.Frames[f], back.Frames[f]);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void A_sheet_is_cut_again_into_other_frames()
    {
        var sheet = new SpriteSheet(16, 4);
        sheet.Frames[0][0] = Red;
        sheet.Frames[0][8] = Blue;
        var cut = sheet.Recut(8, 4);
        Assert.Equal(2, cut.Frames.Count);
        Assert.Equal(Red, cut.Frames[0][0]);
        Assert.Equal(Blue, cut.Frames[1][0]);
    }

    [Fact]
    public void Exported_for_assembler_the_frames_are_palette_indices()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sprite").FullName;
        try
        {
            var sheet = new SpriteSheet(2, 2, 2);
            sheet.Frames[0][0] = Red;
            sheet.Frames[0][1] = Blue;
            sheet.Frames[1][3] = Red;
            var result = sheet.ExportAsm(Path.Combine(dir, "gem.bin"), 16);
            Assert.StartsWith("Wrote", result);
            Assert.Equal(new byte[] { 16, 17, 0, 0, 0, 0, 0, 16 }, File.ReadAllBytes(Path.Combine(dir, "gem.bin")));
            Assert.Equal(new byte[] { 0xFF, 0xFF, 0, 0, 0xFF, 0, 0, 0xFF }, File.ReadAllBytes(Path.Combine(dir, "gem_pal.bin")));
            var inc = File.ReadAllText(Path.Combine(dir, "gem.i"));
            Assert.Contains("GEM_FRAMES", inc);
            Assert.Matches(@"GEM_COLOUR\s+equ\s+16", inc);
            // Too many colours for the room left is said, not written
            Assert.DoesNotContain("Wrote", sheet.ExportAsm(Path.Combine(dir, "x.bin"), 255));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void The_programs_pictures_and_maps_are_found_in_its_text()
    {
        const string program = """
            SPRITE LOAD 1, "ship_W32_H16_B2.png"
            IMAGE LOAD 2, "pictures/rocks.png", 16, 16, 4
            SCREEN SELECT 1
            TILE LOAD "tiles.png", 32
            MAP LOAD "level.amosmap"
            PRINT "SPRITE LOAD 3, not.png"
            """;
        var dir = Path.GetFullPath("/game");                       // D:\game on Windows
        string In(string name) => Path.GetFullPath(Path.Combine(dir, name));
        var pictures = ProgramGraphics.Pictures(program, dir);
        Assert.Equal(3, pictures.Count);
        Assert.Equal((In("ship_W32_H16_B2.png"), 0, false), (pictures[0].Path, pictures[0].W, pictures[0].Tileset));
        Assert.Equal((In("pictures/rocks.png"), 16, 16, 4), (pictures[1].Path, pictures[1].W, pictures[1].H, pictures[1].Count));
        Assert.Equal((In("tiles.png"), 32, 32, true), (pictures[2].Path, pictures[2].W, pictures[2].H, pictures[2].Tileset));
        Assert.Equal([In("level.amosmap")], ProgramGraphics.Maps(program, dir));
    }

    [Fact]
    public void The_shapes_land_on_the_right_pixels()
    {
        Assert.Equal([(0, 0), (1, 1), (2, 2)], Shapes.Line(0, 0, 2, 2).ToList());
        Assert.Equal(8, Shapes.Box(0, 0, 2, 2, fill: false).Count());       // the ring, not the middle
        Assert.Equal(9, Shapes.Box(2, 2, 0, 0, fill: true).Count());
        var cells = new[] { 1, 1, 0, 1, 0, 0, 0, 0, 1 };                     // 3 × 3
        Assert.Equal(5, Shapes.Flood(cells, 3, 3, 2, 0).Count);              // the zeros that touch
    }
}
