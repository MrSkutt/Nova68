using Nova68.Core;
using Nova68.Editor.Graphics;

namespace Nova68.Tests;

/// <summary>A picture's own palette in the sprite editor, as NovaOS's Paint keeps one: its pixels colour numbers, its
/// ranges cycled as Paint cycles them, kept in an .n68i's CRNG block that Paint reads and writes.</summary>
public class OwnPaletteTests
{
    private const uint Red = 0xFFFF0000, Green = 0xFF00FF00, Blue = 0xFF0000FF, White = 0xFFFFFFFF;

    [Fact]
    public void An_n68i_keeps_its_numbers_its_palette_and_its_ranges()
    {
        // Numbers 16–18 used, a range 16–18 the other way at 8 a second
        uint[] palette = [0, .. Enumerable.Repeat(0xFF000000u, 15), Red, Green, Blue];
        var frame = new uint[] { 0, 16, 17, 18, 16, 0 };
        var range = new CycleRange(16, 18, Palettes.Rate(8), true, true);
        foreach (var format in new[] { N68Image.Indexed, N68Image.Bitplanes })
        {
            var img = N68Image.FromIndexed([frame], 3, 2, format, palette, 16, [range]);
            Assert.Equal((16, 3), (img.First, img.Palette.Length));       // from the lowest it uses
            var back = N68Image.Read(img.Write());
            Assert.Equal([range], back.Ranges);
            Assert.Equal([Red, Green, Blue], back.Palette);
            Assert.Equal(frame.Select(v => (byte)v), back.Indices(0));
            Assert.Equal([0u, Red, Green, Blue, Red, 0u], back.ToArgb(0));
            if (format == N68Image.Bitplanes) Assert.Equal(5, back.Planes);    // (18 needs five)
        }
        Assert.Empty(N68Image.Read(N68Image.FromIndexed([frame], 3, 2, N68Image.Indexed, palette, 1, []).Write()).Ranges);

        // As Paint writes one (OldPictures.N68i is its layout): its ranges read the same
        var degas = new OldPicture(2, 1, [0xFF0000, 0x00FF00], "DEGAS Elite")
        {
            Palette = [0xFF0000, 0x00FF00, 0x0000FF], Indices = [0, 1], Ranges = [new CycleRange(0, 2, 4000, true, false)],
        };
        var paints = N68Image.Read(OldPictures.N68i(degas)!);
        Assert.Equal([new CycleRange(1, 3, 4000, true, false)], paints.Ranges);
        Assert.Equal([1, 2], paints.Indices(0));
    }

    [Fact]
    public void Colours_cycle_as_Paint_turns_them()
    {
        uint[] palette = [0, 1, 2, 3, 4, 5];
        var forward = new CycleRange(1, 4, 0, true, false);
        Assert.Equal([0u, 4, 1, 2, 3, 5], Palettes.Cycled(palette, [forward], [1]));     // each shows the one before it
        Assert.Equal([0u, 3, 4, 1, 2, 5], Palettes.Cycled(palette, [forward], [6.5]));   // (6 steps: 2 round the 4)
        Assert.Equal([0u, 2, 3, 4, 1, 5], Palettes.Cycled(palette, [forward with { Reverse = true }], [1]));
        Assert.Equal(palette, Palettes.Cycled(palette, [forward], [4]));
        // Two ranges over a colour: the first's; one past the palette: none
        Assert.Equal([0u, 2, 1, 3, 4, 5], Palettes.Cycled(palette, [new CycleRange(1, 2, 0, true, false), new CycleRange(2, 3, 0, true, false), new CycleRange(4, 9, 0, true, false)], [1, 0, 1]));
        Assert.Equal(16384, Palettes.Rate(60));
        Assert.Equal(8, Palettes.StepsASecond(Palettes.Rate(8)), 1);
    }

    [Fact]
    public void A_picture_takes_a_palette_of_its_own_and_gives_it_up()
    {
        var sheet = new SpriteSheet(2, 2, 2);
        sheet.Frames[0] = [Red, 0, Green, Red];
        sheet.Frames[1] = [Blue, Blue, 0, Green];
        Assert.Equal(3, sheet.ToOwnPalette(keep: White));
        Assert.Equal([0u, Red, Green, Blue, White], sheet.Palette!);       // in the order met, the one chosen too
        Assert.Equal([1u, 0, 2, 1], sheet.Frames[0]);
        Assert.Equal([3u, 3, 0, 2], sheet.Frames[1]);
        Assert.Equal([Red, 0u, Green, Red], sheet.ArgbFrames()[0]);
        sheet.Palette![1] = White;                                        // a colour changed: wherever it is
        Assert.Equal([White, 0u, Green, White], sheet.Argb(sheet.Frames[0]));
        sheet.Ranges.Add(new CycleRange(1, 3, 100, true, false));
        sheet.ToAnyColours();
        Assert.Null(sheet.Palette);
        Assert.Empty(sheet.Ranges);
        Assert.Equal([White, 0u, Green, White], sheet.Frames[0]);

        // Of more than 255 colours: the most used kept, the others their nearest
        var many = new SpriteSheet(300, 2);
        for (var i = 0; i < 300; i++) many.Frames[0][i] = 0xFF000000 | (uint)(i * 3 << 8);
        for (var i = 300; i < 600; i++) many.Frames[0][i] = Red;
        Assert.Equal(301, many.ToOwnPalette());
        Assert.Equal(256, many.Palette!.Length);
        Assert.Equal(Red, many.Colour(many.Frames[0][599]));
        Assert.All(many.Frames[0], v => Assert.InRange(v, 1u, 255u));
    }

    [Fact]
    public void The_editor_opens_an_n68i_and_a_DEGAS_picture_with_their_palettes_and_saves_them_as_they_were()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-ownpal").FullName;
        try
        {
            // An .n68i of numbers 16–18 and a range, as the game's pictures keep their place in the palette
            uint[] palette = [0, .. Enumerable.Repeat(0xFF000000u, 15), Red, Green, Blue];
            var range = new CycleRange(16, 18, 2185, true, false);
            var file = N68Image.FromIndexed([[0, 16, 17, 18, 16, 0]], 3, 2, N68Image.Indexed, palette, 16, [range]).Write();
            var path = Path.Combine(dir, "gem.n68i");
            File.WriteAllBytes(path, file);
            var sheet = SpriteSheet.Load(path, ownPalette: true);
            Assert.Equal(19, sheet.Palette!.Length);
            Assert.Equal([0u, 16, 17, 18, 16, 0], sheet.Frames[0]);
            Assert.Equal([range], sheet.Ranges);
            Assert.Null(sheet.Save(path));
            Assert.Equal(file, File.ReadAllBytes(path));                    // as it was, byte for byte
            Assert.Equal([0u, Red, Green, Blue, Red, 0u], SpriteSheet.Load(path).Frames[0]);   // (the map editor's: colours)

            // Saved as a PNG: its colours
            Assert.Null(sheet.Save(Path.Combine(dir, "gem.png")));
            Assert.Equal([0u, Red, Green, Blue, Red, 0u], SpriteSheet.Load(Path.Combine(dir, "gem.png")).Frames[0]);

            // DEGAS: its 16 colours from 1, each pixel its colour's number + 1
            var pi1 = new byte[2 + 32 + 32000];
            pi1[2] = 0x07;                                                  // colour 0 red, colour 1 green
            pi1[5] = 0x70;
            pi1[34] = 0x80;                                                 // the first pixel colour 1
            var degas = Path.Combine(dir, "title.pi1");
            File.WriteAllBytes(degas, pi1);
            var picture = SpriteSheet.Load(degas, ownPalette: true);
            Assert.Equal(17, picture.Palette!.Length);
            Assert.Equal((Red, Green), (picture.Palette[1], picture.Palette[2]));
            Assert.Equal((2u, 1u), (picture.Frames[0][0], picture.Frames[0][1]));
            Assert.Null(picture.Path);                                      // (never written over)

            // Export for assembler: its numbers as they are, its colours from the lowest
            Assert.StartsWith("Wrote", sheet.ExportAsm(Path.Combine(dir, "gem.bin"), 0));
            Assert.Equal([0, 16, 17, 18, 16, 0], File.ReadAllBytes(Path.Combine(dir, "gem.bin")));
            Assert.Contains("equ     16", File.ReadAllText(Path.Combine(dir, "gem.i")));
            Assert.Equal(12, File.ReadAllBytes(Path.Combine(dir, "gem_pal.bin")).Length);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_brush_goes_between_colours_and_numbers()
    {
        uint[] palette = [0, Red, Green];
        var numbers = Brush.Take([1, 0, 2, 2], 2, 2, 0, 0, 1, 1, palette)!;
        Assert.Same(numbers, numbers.For([0, Blue, White, Red]));              // numbers stay numbers
        var colours = numbers.For(null);
        Assert.Equal([Red, 0u, Green, Green], colours.Pixels);
        Assert.Equal([3u, 0, 1, 1], colours.For([0, Green, White, Red]).Pixels);   // colours: their nearest numbers

        var frame = new uint[] { 2, 2, 2, 2 };                             // its 0 see-through on a picture of numbers
        numbers.Stamp(frame, 2, 2, 1, 1);
        Assert.Equal([1u, 2, 2, 2], frame);
        Assert.Equal(palette, numbers.FlippedX().Palette);
    }
}
