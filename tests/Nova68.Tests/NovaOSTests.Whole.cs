using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A picture's window on the whole screen, in all its colours (novaos/whole_picture.s and whole.s).</summary>
public partial class NovaOSTests
{
    private const int KeyF = 0x09, KeyEsc = 0x29;

    // A picture opened from the drive, looked at with F; what is on the screen then, and that NovaOS is back after a key
    private static void OnTheWholeScreen(string name, byte[] file, Action<Machine> look)
    {
        var dir = DriveWith(name, file);
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            OpenSecond(m);
            Frames(240);                                        // (a large one takes a while to read)
            var window = m.Screen.ToArray();
            Assert.Equal(1u, m.Video.Read(Video.Mode, 2) & 0xFF);
            Key(KeyF);
            for (var i = 0; i < 900 && (m.Video.Read(Video.Mode, 2) & 0xFF) != 7; i++) Frames(1);
            Assert.Equal(7u, m.Video.Read(Video.Mode, 2) & 0xFF);
            Frames(3);
            look(m);
            Key(KeyEsc);
            Frames(10);
            Assert.Equal(1u, m.Video.Read(Video.Mode, 2) & 0xFF);
            // the desktop as it was, below the menu bar with its clock; the window is still open (Esc was the picture's)
            Assert.Equal(window.AsSpan(640 * 20).ToArray(), m.Screen.AsSpan(640 * 20).ToArray());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void F_shows_a_picture_on_the_whole_screen_in_colours_NovaOS_does_not_have()
    {
        // As wide as the screen and half as high: a pixel for a pixel, black over and under it
        const int W = 640, H = 180;
        var picture = new uint[W * H];
        for (var y = 0; y < H; y++)
            for (var x = 0; x < W; x++)
                picture[y * W + x] = 0xFF000000 | (uint)(x * 255 / W) << 16 | (uint)(y * 255 / H) << 8 | (uint)((x * 7 + y * 3) & 255);
        OnTheWholeScreen("photo.png", Png(picture, W, H), m =>
        {
            for (var y = 0; y < 360; y++)
                for (var x = 0; x < 640; x++)
                    Assert.Equal(y is < 90 or >= 270 ? 0 : picture[(y - 90) * W + x] & 0xFF_FFFF, Pixel(m, x, y));
        });
    }

    [Fact]
    public void A_drawing_of_few_colours_is_shown_with_its_pixels_square_and_what_is_not_there_black()
    {
        const int W = 48, H = 32;                               // 11 times larger: 528 × 352
        uint[] colours = [0x00000000, 0xFF123456, 0xFFABCDEF, 0xFF102030];
        var index = new byte[W * H];
        for (var i = 0; i < index.Length; i++) index[i] = (byte)(i * 7 / 3 % 4);
        OnTheWholeScreen("sprite.png", PalettePng(index, colours, W, H), m =>
        {
            for (var y = 0; y < H * 11; y++)
                for (var x = 0; x < W * 11; x++)
                    Assert.Equal(colours[index[y / 11 * W + x / 11]] & 0xFF_FFFF, Pixel(m, 56 + x, 4 + y));
            Assert.Equal(0u, Pixel(m, 55, 100));
            Assert.Equal(0u, Pixel(m, 584, 100));
        });
    }

    [Fact]
    public void A_picture_much_larger_than_the_screen_is_made_smaller_with_every_pixel_counted()
    {
        const int W = 1100, H = 900;                            // black and white, every other pixel: grey
        var picture = new uint[W * H];
        for (var y = 0; y < H; y++)
            for (var x = 0; x < W; x++) picture[y * W + x] = ((x + y) & 1) == 0 ? 0xFFFFFFFF : 0xFF000000;
        OnTheWholeScreen("grid.png", Png(picture, W, H), m =>
        {
            for (var y = 5; y < 355; y++)                       // 440 × 360
                for (var x = 105; x < 535; x++) Assert.InRange(Pixel(m, x, y) & 0xFF, 0x7Eu, 0x81u);
            Assert.Equal(0u, Pixel(m, 98, 180));
            Assert.Equal(0u, Pixel(m, 541, 180));
        });
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    public void A_picture_of_Novas_own_is_shown_in_all_its_colours_too(int format)
    {
        // 32 colours at most: 20 times larger, square. More of them: a pixel for a pixel
        var (W, H, times) = format == 1 ? (32, 18, 20) : (640, 360, 1);
        uint At(int x, int y) => format switch
        {
            1 => (x + y) % 3 == 0 ? 0u : 0x302010u * (uint)((x + y) % 3),                                   // (colour 0: not there)
            2 => (uint)((x & 31) << 3 | (x & 31) >> 2) << 16 | (uint)((y & 63) << 2 | (y & 63) >> 4) << 8 | (uint)((31 - (x & 31)) << 3 | (31 - (x & 31)) >> 2),
            _ => (uint)(x & 255) << 16 | (uint)(y & 255) << 8 | (uint)(x * y & 255),
        };
        var colours = format == 1 ? 3 : 0;
        var bytes = format;
        var file = new byte[32 + colours * 4 + W * H * bytes];
        "N68I"u8.CopyTo(file);
        void Word(int at, int v) => BinaryPrimitives.WriteUInt16BigEndian(file.AsSpan(at), (ushort)v);
        void Long(int at, uint v) => BinaryPrimitives.WriteUInt32BigEndian(file.AsSpan(at), v);
        Word(4, 1); Word(6, format); Word(8, W); Word(10, H); Word(12, 1); Word(18, colours);
        var data = 32 + colours * 4;
        Long(20, (uint)data); Long(24, (uint)(W * H * bytes)); Long(28, (uint)(W * H * bytes));
        for (var i = 1; i < colours; i++) Long(32 + i * 4, 0xFF000000 | 0x302010u * (uint)i);
        for (var y = 0; y < H; y++)
            for (var x = 0; x < W; x++)
            {
                var at = data + (y * W + x) * bytes;
                var c = At(x, y);
                if (format == 1) file[at] = (byte)((x + y) % 3);
                else if (format == 2) Word(at, (x & 31) << 11 | (y & 63) << 5 | 31 - (x & 31));
                else { file[at] = (byte)(c >> 16); file[at + 1] = (byte)(c >> 8); file[at + 2] = (byte)c; }
            }
        OnTheWholeScreen("own.n68i", file, m =>
        {
            for (var y = 0; y < H; y++)
                for (var x = 0; x < W; x++)
                    Assert.Equal(At(x, y), Pixel(m, x * times + times / 2, y * times + times / 2));
        });
    }

    [Fact]
    public void F_does_nothing_in_a_folder_and_a_picture_that_is_gone_is_not_shown()
    {
        var dir = DriveWith("red.png", Png(Enumerable.Repeat(0xFFFF0000u, 64).ToArray(), 8, 8));
        try
        {
            using var m = Boot(dir);
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(20); }
            Key(KeyF);
            Frames(120);
            Assert.Equal(1u, m.Video.Read(Video.Mode, 2) & 0xFF);
            OpenSecond(m);
            Frames(40);
            File.Delete(Path.Combine(dir, "red.png"));
            Key(KeyF);
            Frames(120);
            Assert.Equal(1u, m.Video.Read(Video.Mode, 2) & 0xFF);
            File.WriteAllBytes(Path.Combine(dir, "red.png"), new byte[300]);        // … and one that is no picture any more
            Key(KeyF);
            Frames(120);
            Assert.Equal(1u, m.Video.Read(Video.Mode, 2) & 0xFF);
            File.WriteAllBytes(Path.Combine(dir, "red.png"), Png(Enumerable.Repeat(0xFF00FE01u, 64).ToArray(), 8, 8));
            Key(KeyF);
            Frames(120);
            Assert.Equal(7u, m.Video.Read(Video.Mode, 2) & 0xFF);
            Assert.Equal(0x00FE01u, Pixel(m, 320, 180));
        }
        finally { Directory.Delete(dir, true); }
    }
}
