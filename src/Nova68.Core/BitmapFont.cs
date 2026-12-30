using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// A bitmap font as programs draw with it (an <c>.n68f</c>): letters of the same height, each its own width
/// (proportional, as NovaOS's) or all the same (8 × 8, as the ROM's console's), for the Latin-1 codes from
/// <see cref="First"/> on. The ROM draws with one (ROM_FONTTEXT), Basic too (FONT LOAD, FONT, TEXT), and a program
/// may incbin it and draw it itself:
/// <code>
///  0  L  "N68F"
///  4  W  its letters' height, rows (1–32)
///  6  W  bytes a row: 1 (letters up to 8 wide) or 2 (up to 16)
///  8  W  the first letter's code (Latin-1, 0–255)
/// 10  W  how many letters (1–256)
/// 12  W  every letter's width when they are all the same (8 for 8 × 8), 0 when each has its own
/// 14  W  pixels between letters (added after each one's width; 0 with the same width for all)
/// 16  B  each letter's width (0: not in the font, drawn as ?), and a 0 after them if their count is odd
///    …   each letter's rows, top to bottom, bytes a row each, bit 7 of the first the leftmost pixel
/// </code>
/// </summary>
public sealed class BitmapFont
{
    public const uint Magic = 0x4E36_3846;          // "N68F"
    public const int HeaderSize = 16, MaxHeight = 32, MaxWidth = 16;

    /// <summary>A letter: its width (0: not in the font) and its rows, bit 15 the leftmost pixel.</summary>
    public sealed class Letter(int width, ushort[] rows)
    {
        public int Width { get; set; } = width;
        public ushort[] Rows { get; set; } = rows;

        public bool this[int x, int y]
        {
            get => x >= 0 && x < 16 && y >= 0 && y < Rows.Length && (Rows[y] & (0x8000 >> x)) != 0;
            set
            {
                if (x < 0 || x >= 16 || y < 0 || y >= Rows.Length) return;
                Rows[y] = (ushort)(value ? Rows[y] | 0x8000 >> x : Rows[y] & ~(0x8000 >> x));
            }
        }

        public Letter Copy() => new(Width, (ushort[])Rows.Clone());
    }

    public int Height { get; private set; }
    public int First { get; set; }
    public int FixedWidth { get; set; }
    public int Spacing { get; set; }
    public List<Letter> Letters { get; } = [];

    public bool Proportional => FixedWidth == 0;
    public int Last => First + Letters.Count - 1;

    public BitmapFont(int height, int first, int count, int fixedWidth, int spacing)
    {
        Height = Math.Clamp(height, 1, MaxHeight);
        First = Math.Clamp(first, 0, 255);
        FixedWidth = Math.Clamp(fixedWidth, 0, MaxWidth);
        Spacing = Math.Clamp(spacing, 0, 15);
        for (var i = 0; i < Math.Clamp(count, 1, 256 - First); i++) Letters.Add(new Letter(FixedWidth, new ushort[Height]));
    }

    /// <summary>The letter for a code, or null if the font has none for it.</summary>
    public Letter? At(int code) =>
        code >= First && code <= Last && Letters[code - First] is { } l && (FixedWidth > 0 || l.Width > 0) ? l : null;

    /// <summary>The letter a character is drawn with: its own, else ?, else none.</summary>
    public Letter? For(int code) => At(code) ?? At('?');

    /// <summary>How far a letter moves the pen.</summary>
    public int Advance(Letter letter) => FixedWidth > 0 ? FixedWidth : letter.Width + Spacing;

    /// <summary>The letters a text is drawn with (each character's code point: those past Latin-1, and those the
    /// font lacks, as ?).</summary>
    public IEnumerable<Letter> LettersOf(string text)
    {
        for (var i = 0; i < text.Length; i++)
        {
            var code = char.IsSurrogatePair(text, i) ? char.ConvertToUtf32(text, i++) : text[i];
            if (For(code > 255 ? '?' : code) is { } letter) yield return letter;
        }
    }

    /// <summary>A text's width in pixels, as it is drawn (the space after its last letter too).</summary>
    public int Width(string text) => LettersOf(text).Sum(Advance);

    /// <summary>A text drawn: <paramref name="plot"/> for each of its pixels, its top left at x, y; → x after it.</summary>
    public int Draw(string text, int x, int y, Action<int, int> plot)
    {
        foreach (var letter in LettersOf(text))
        {
            var w = FixedWidth > 0 ? FixedWidth : letter.Width;
            for (var row = 0; row < Height; row++)
                for (var col = 0; col < w; col++)
                    if (letter[col, row]) plot(x + col, y + row);
            x += Advance(letter);
        }
        return x;
    }

    /// <summary>Every letter <paramref name="rows"/> high: rows taken off the bottom, or empty ones put there.</summary>
    public void SetHeight(int rows)
    {
        Height = Math.Clamp(rows, 1, MaxHeight);
        foreach (var l in Letters)
        {
            var r = l.Rows;
            Array.Resize(ref r, Height);
            l.Rows = r;
        }
    }

    /// <summary>Letters for codes from <paramref name="first"/> to <paramref name="last"/>: those it had kept, new ones
    /// empty.</summary>
    public void SetRange(int first, int last)
    {
        first = Math.Clamp(first, 0, 255);
        last = Math.Clamp(last, first, 255);
        var had = Enumerable.Range(First, Letters.Count).ToDictionary(c => c, c => Letters[c - First]);
        Letters.Clear();
        for (var c = first; c <= last; c++) Letters.Add(had.TryGetValue(c, out var l) ? l : new Letter(FixedWidth, new ushort[Height]));
        First = first;
    }

    // ── As a file ──

    public int RowBytes => (FixedWidth > 0 ? FixedWidth : Letters.Max(l => l.Width)) > 8 ? 2 : 1;

    public byte[] Write()
    {
        var count = Letters.Count;
        var rowBytes = RowBytes;
        var rowsAt = HeaderSize + (count + 1) / 2 * 2;
        var bytes = new byte[rowsAt + count * Height * rowBytes];
        BinaryPrimitives.WriteUInt32BigEndian(bytes, Magic);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(4), (ushort)Height);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(6), (ushort)rowBytes);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(8), (ushort)First);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(10), (ushort)count);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(12), (ushort)FixedWidth);
        BinaryPrimitives.WriteUInt16BigEndian(bytes.AsSpan(14), (ushort)Spacing);
        for (var i = 0; i < count; i++)
        {
            var l = Letters[i];
            bytes[HeaderSize + i] = (byte)(FixedWidth > 0 ? FixedWidth : Math.Clamp(l.Width, 0, MaxWidth));
            for (var row = 0; row < Height; row++)
            {
                var at = rowsAt + (i * Height + row) * rowBytes;
                var bits = row < l.Rows.Length ? l.Rows[row] : (ushort)0;
                bytes[at] = (byte)(bits >> 8);
                if (rowBytes == 2) bytes[at + 1] = (byte)bits;
            }
        }
        return bytes;
    }

    /// <summary>An .n68f read, or one 2048 bytes long without a header: 256 letters 8 × 8 (as the ROM's console's,
    /// as an incbin of an Atari ST's or a PC's 8 × 8 font has them).</summary>
    public static BitmapFont Read(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length == 2048 && (bytes.Length < 4 || BinaryPrimitives.ReadUInt32BigEndian(bytes) != Magic)) return From8x8(bytes);
        if (bytes.Length < HeaderSize || BinaryPrimitives.ReadUInt32BigEndian(bytes) != Magic)
            throw new InvalidDataException("Not a Nova 68 font (an .n68f)");
        int height = BinaryPrimitives.ReadUInt16BigEndian(bytes[4..]), rowBytes = BinaryPrimitives.ReadUInt16BigEndian(bytes[6..]),
            first = BinaryPrimitives.ReadUInt16BigEndian(bytes[8..]), count = BinaryPrimitives.ReadUInt16BigEndian(bytes[10..]);
        if (height is < 1 or > MaxHeight || rowBytes is not (1 or 2) || first > 255 || count < 1 || first + count > 256)
            throw new InvalidDataException("A font whose header is not one");
        var rowsAt = HeaderSize + (count + 1) / 2 * 2;
        if (bytes.Length < rowsAt + count * height * rowBytes) throw new InvalidDataException("The font is cut short");
        var font = new BitmapFont(height, first, count, BinaryPrimitives.ReadUInt16BigEndian(bytes[12..]), BinaryPrimitives.ReadUInt16BigEndian(bytes[14..]));
        for (var i = 0; i < count; i++)
        {
            var l = font.Letters[i];
            l.Width = font.FixedWidth > 0 ? font.FixedWidth : Math.Min((int)bytes[HeaderSize + i], MaxWidth);
            for (var row = 0; row < height; row++)
            {
                var at = rowsAt + (i * height + row) * rowBytes;
                l.Rows[row] = (ushort)(bytes[at] << 8 | (rowBytes == 2 ? bytes[at + 1] : 0));
            }
        }
        return font;
    }

    /// <summary>256 letters 8 × 8, 8 bytes each, bit 7 the leftmost pixel (the ROM's console's font).</summary>
    public static BitmapFont From8x8(ReadOnlySpan<byte> bytes)
    {
        var font = new BitmapFont(8, 0, 256, 8, 0);
        for (var c = 0; c < 256; c++)
            for (var row = 0; row < 8; row++)
                font.Letters[c].Rows[row] = (ushort)(bytes[c * 8 + row] << 8);
        return font;
    }

    /// <summary>The ROM's console font: 8 × 8, all of Latin-1 (PRINT's, Basic's TEXT's).</summary>
    public static BitmapFont System8x8()
    {
        var rom = SystemRom.Load();
        var at = (int)(BinaryPrimitives.ReadUInt32BigEndian(rom.AsSpan(0x10)) - MemoryMap.RomBase);
        return From8x8(rom.AsSpan(at, 2048));
    }

    // NovaOS's font's own letters past ASCII, as its glyphs are numbered (rom/gui.s's g_unicode)
    private static readonly (int Code, int Glyph)[] NovaOSExtra =
        [(0xE4, 95), (0xE5, 96), (0xF6, 97), (0xC4, 98), (0xC5, 99), (0xD6, 100), (0xE9, 101), (0xFC, 102),
            (0xD8, 104), (0xB0, 105)];

    /// <summary>NovaOS's proportional font, 10 rows a letter (the ROM's GUI's): from the space to ÿ, the letters it
    /// has (ASCII, and ä å ö Ä Å Ö é ü Ø °) drawn, the others for you to draw.</summary>
    public static BitmapFont NovaOS()
    {
        using var stream = typeof(BitmapFont).Assembly.GetManifestResourceStream("Nova68.UiFont")
                           ?? throw new InvalidOperationException("NovaOS's font is not in Nova68.Core");
        var ui = new byte[stream.Length];
        stream.ReadExactly(ui);
        const int Glyphs = 106, Rows = 10;
        var font = new BitmapFont(Rows, 32, 224, 0, 1);
        void Take(int code, int glyph)
        {
            var l = font.Letters[code - 32];
            l.Width = ui[glyph];
            for (var row = 0; row < Rows; row++) l.Rows[row] = (ushort)(ui[Glyphs + glyph * Rows + row] << 8);
        }
        for (var c = 32; c < 127; c++) Take(c, c - 32);
        foreach (var (code, glyph) in NovaOSExtra) Take(code, glyph);
        Take(0xA0, 0);                                  // (a space that does not break)
        return font;
    }
}
