using Nova68.Editor.Graphics;

namespace Nova68.Tests;

/// <summary>The editor's sprite editor opens the old computers' pictures as NovaOS's Paint does: a new picture, its
/// colours as they are, never written over the file it came from.</summary>
public class SpriteSheetOldPictureTests
{
    [Fact]
    public void A_DEGAS_picture_opens_as_a_new_picture_of_its_colours()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-oldpic").FullName;
        try
        {
            // DEGAS, low resolution: colour 0 red ($700), colour 1 green; the top line's first 16 pixels colour 1
            var pi1 = new byte[2 + 32 + 32000];
            pi1[2] = 0x07; pi1[3] = 0x00;
            pi1[4] = 0x00; pi1[5] = 0x70;
            pi1[34] = 0xFF; pi1[35] = 0xFF;                                     // plane 0 of the first 16 pixels
            var path = Path.Combine(dir, "title.pi1");
            File.WriteAllBytes(path, pi1);

            var sheet = SpriteSheet.Load(path);
            Assert.Null(sheet.Path);                                            // saved only as asked: never over title.pi1
            Assert.Equal(path, sheet.Source);
            Assert.Equal((320, 200, 1), (sheet.W, sheet.H, sheet.Frames.Count));
            Assert.Equal(0xFF00FF00u, sheet.Frames[0][0]);                      // green
            Assert.Equal(0xFFFF0000u, sheet.Frames[0][16]);                     // red
            Assert.Equal(0xFFFF0000u, sheet.Frames[0][199 * 320 + 319]);

            Assert.Null(sheet.Save(Path.Combine(dir, "title.png")));            // saved beside it as a PNG
            Assert.Equal(pi1, File.ReadAllBytes(path));
            var again = SpriteSheet.Load(Path.Combine(dir, "title.png"));
            Assert.Equal(sheet.Frames[0], again.Frames[0]);
        }
        finally { Directory.Delete(dir, true); }
    }
}
