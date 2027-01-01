using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// An Amiga's icon (a .info file, as a disk has for itself in "Disk.info"): its first picture, in the colours
/// the desktop of its day had, as pixels to show on a screen of square ones.
/// The file: a DiskObject (78 bytes, $E310 first), a drawer's window if it has one (56 bytes), then the picture:
/// an Image (20 bytes: its width, height and depth) and its bit planes, each row a whole number of words.
/// An icon has no colours of its own: they are the desktop's, four of them. Which four is told by the icon's
/// revision: 0 the first Amigas' (blue, white, black, orange), 1 the later ones' (grey, black, white, blue).
/// Colour 0 is the desktop's own: around the picture it is see-through here, inside it (a disk's grey body)
/// it stays that colour. A pixel was twice as tall as wide on that desktop, so each row is two here.
/// </summary>
public static class AmigaIcon
{
    private static readonly uint[] First = [0xFF0055AA, 0xFFFFFFFF, 0xFF000020, 0xFFFF8800];
    private static readonly uint[] Later = [0xFFAAAAAA, 0xFF000000, 0xFFFFFFFF, 0xFF6688BB, 0xFF7B7B7B, 0xFFAFAFAF, 0xFFAA907C, 0xFFFFA997];

    /// <summary>
    /// The icon's picture, no larger than asked for (made smaller to fit, never larger): its pixels row by row,
    /// $AARRGGBB, A 0 where it is see-through. Null if the file is not an icon with a picture.
    /// </summary>
    public static (int Width, int Height, uint[] Pixels)? Read(ReadOnlySpan<byte> file, int mostWidth, int mostHeight)
    {
        if (mostWidth < 1 || mostHeight < 1) return null;
        if (file.Length < 78 + 20 || BinaryPrimitives.ReadUInt16BigEndian(file) != 0xE310) return null;
        if (BinaryPrimitives.ReadUInt32BigEndian(file[22..]) == 0) return null;             // (no picture)
        var later = (file[47] & 0xFF) == 1;
        var at = 78 + (BinaryPrimitives.ReadUInt32BigEndian(file[66..]) != 0 ? 56 : 0);
        if (file.Length < at + 20) return null;
        int width = BinaryPrimitives.ReadUInt16BigEndian(file[(at + 4)..]), height = BinaryPrimitives.ReadUInt16BigEndian(file[(at + 6)..]);
        int depth = BinaryPrimitives.ReadUInt16BigEndian(file[(at + 8)..]);
        if (width is < 1 or > 640 || height is < 1 or > 512 || depth is < 1 or > 8) return null;
        if (BinaryPrimitives.ReadUInt32BigEndian(file[(at + 10)..]) == 0) return null;      // (no bit planes)
        int pick = file[at + 14], onOff = file[at + 15];
        if (pick == 0) pick = (1 << depth) - 1;
        var row = (width + 15) / 16 * 2;
        var planes = 0;
        for (var p = 0; p < depth; p++) planes += pick >> p & 1;
        at += 20;
        if (file.Length < at + planes * height * row) return null;

        var index = new byte[width * height];
        var plane = 0;
        for (var p = 0; p < depth; p++)
        {
            if ((pick >> p & 1) == 0)
            {
                if ((onOff >> p & 1) != 0)
                    for (var i = 0; i < index.Length; i++) index[i] |= (byte)(1 << p);
                continue;
            }
            var from = at + plane++ * height * row;
            for (var y = 0; y < height; y++)
                for (var x = 0; x < width; x++)
                    if ((file[from + y * row + (x >> 3)] >> (7 - (x & 7)) & 1) != 0) index[y * width + x] |= (byte)(1 << p);
        }

        // what is around the picture: colour 0 reached from the edge
        var around = new bool[width * height];
        var left = new Stack<int>();
        void Try(int x, int y)
        {
            if (x < 0 || y < 0 || x >= width || y >= height) return;
            var i = y * width + x;
            if (around[i] || index[i] != 0) return;
            around[i] = true;
            left.Push(i);
        }
        for (var x = 0; x < width; x++) { Try(x, 0); Try(x, height - 1); }
        for (var y = 0; y < height; y++) { Try(0, y); Try(width - 1, y); }
        while (left.Count > 0)
        {
            var i = left.Pop();
            int x = i % width, y = i / width;
            Try(x - 1, y); Try(x + 1, y); Try(x, y - 1); Try(x, y + 1);
        }

        var colours = later ? Later : First;
        uint Colour(int x, int y)
        {
            var i = y * width + x;
            if (around[i]) return 0;
            var c = index[i];
            if (c < colours.Length) return colours[c];
            var grey = (uint)(c * 255 / ((1 << depth) - 1));                                // (more colours than the desktop had)
            return 0xFF000000 | grey << 16 | grey << 8 | grey;
        }

        // as it was seen: each row two rows; smaller if it has to be, each pixel the mean of what it covers
        int seenWidth = width, seenHeight = height * 2;
        var scale = Math.Min(1.0, Math.Min((double)mostWidth / seenWidth, (double)mostHeight / seenHeight));
        int outWidth = Math.Max(1, (int)Math.Round(seenWidth * scale)), outHeight = Math.Max(1, (int)Math.Round(seenHeight * scale));
        var pixels = new uint[outWidth * outHeight];
        const int Fine = 4;
        for (var y = 0; y < outHeight; y++)
            for (var x = 0; x < outWidth; x++)
            {
                int r = 0, g = 0, b = 0, solid = 0;
                for (var fy = 0; fy < Fine; fy++)
                    for (var fx = 0; fx < Fine; fx++)
                    {
                        var sx = Math.Min(width - 1, (int)((x + (fx + 0.5) / Fine) * seenWidth / outWidth));
                        var sy = Math.Min(height - 1, (int)((y + (fy + 0.5) / Fine) * seenHeight / outHeight) / 2);
                        var c = Colour(sx, sy);
                        if (c >> 24 == 0) continue;
                        solid++;
                        r += (int)(c >> 16 & 255); g += (int)(c >> 8 & 255); b += (int)(c & 255);
                    }
                if (solid * 2 < Fine * Fine) continue;
                pixels[y * outWidth + x] = 0xFF000000 | (uint)(r / solid) << 16 | (uint)(g / solid) << 8 | (uint)(b / solid);
            }
        return (outWidth, outHeight, pixels);
    }
}
