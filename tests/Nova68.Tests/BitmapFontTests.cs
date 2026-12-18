using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Bitmap fonts (.n68f): the ROM's two as fonts to start from, written and read, and drawn.</summary>
public class BitmapFontTests
{
    [Fact]
    public void The_ROMs_console_font_is_256_letters_8_by_8()
    {
        var font = BitmapFont.System8x8();
        Assert.Equal((8, 0, 256, 8, 0), (font.Height, font.First, font.Letters.Count, font.FixedWidth, font.Spacing));
        // 'A' as the ROM has it, bit 7 the leftmost pixel: $30,$78,$CC,$CC,$FC,$CC,$CC,$00
        Assert.Equal(new ushort[] { 0x3000, 0x7800, 0xCC00, 0xCC00, 0xFC00, 0xCC00, 0xCC00, 0x0000 }, font.At('A')!.Rows);
        Assert.Equal(8 * 5, font.Width("Hello"));
    }

    [Fact]
    public void NovaOSs_font_is_proportional_with_its_own_letters_past_ASCII()
    {
        var font = BitmapFont.NovaOS();
        Assert.Equal((10, 32, 224, 0, 1), (font.Height, font.First, font.Letters.Count, font.FixedWidth, font.Spacing));
        Assert.True(font.At('i')!.Width < font.At('m')!.Width);
        Assert.NotNull(font.At('ä'));
        Assert.Null(font.At('ß'));                                  // (not drawn yet: for you to draw)
        Assert.Same(font.At('?'), font.For('ß'));                   // drawn as ?
        Assert.Same(font.At('?'), font.LettersOf("€").Single());    // (past Latin-1 too)
        Assert.Equal(font.At('H')!.Width + 1 + font.At('i')!.Width + 1, font.Width("Hi"));
    }

    [Fact]
    public void A_font_is_written_and_read_as_it_was()
    {
        foreach (var font in new[] { BitmapFont.System8x8(), BitmapFont.NovaOS() })
        {
            var bytes = font.Write();
            Assert.Equal(BitmapFont.Magic, System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(bytes));
            var back = BitmapFont.Read(bytes);
            Assert.Equal((font.Height, font.First, font.Letters.Count, font.FixedWidth, font.Spacing), (back.Height, back.First, back.Letters.Count, back.FixedWidth, back.Spacing));
            for (var i = 0; i < font.Letters.Count; i++)
            {
                Assert.Equal(font.Letters[i].Width, back.Letters[i].Width);
                Assert.Equal(font.Letters[i].Rows, back.Letters[i].Rows);
            }
            Assert.Equal(bytes, back.Write());
        }
    }

    [Fact]
    public void Letters_wider_than_8_take_two_bytes_a_row()
    {
        var font = new BitmapFont(12, 65, 2, 0, 2);
        var a = font.Letters[0];
        a.Width = 12;
        a[0, 0] = true;
        a[11, 11] = true;
        Assert.Equal(2, font.RowBytes);
        var bytes = font.Write();
        Assert.Equal(16 + 2 + 2 * 12 * 2, bytes.Length);
        var back = BitmapFont.Read(bytes);
        Assert.True(back.Letters[0][0, 0] && back.Letters[0][11, 11] && !back.Letters[0][1, 0]);
        Assert.Null(back.At('B'));                                  // (width 0: not in it)
        var drawn = new List<(int, int)>();
        Assert.Equal(10 + 14, back.Draw("A", 10, 5, (x, y) => drawn.Add((x, y))));
        Assert.Equal([(10, 5), (21, 16)], drawn);
    }

    [Fact]
    public void A_raw_8_by_8_font_of_2048_bytes_is_read_and_a_font_is_resized()
    {
        var raw = new byte[2048];
        raw['X' * 8] = 0x81;
        var font = BitmapFont.Read(raw);
        Assert.Equal(0x8100, font.At('X')!.Rows[0]);
        font.SetHeight(10);
        Assert.Equal(10, font.At('X')!.Rows.Length);
        font.SetRange(32, 127);
        Assert.Equal((32, 96), (font.First, font.Letters.Count));
        Assert.Equal(0x8100, font.At('X')!.Rows[0]);
        Assert.Throws<InvalidDataException>(() => BitmapFont.Read(new byte[20]));
    }
}
