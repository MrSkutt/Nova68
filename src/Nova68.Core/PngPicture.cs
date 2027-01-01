using System.Buffers.Binary;
using System.IO.Compression;

namespace Nova68.Core;

/// <summary>
/// A PNG read: greys, colours and those of a palette, of 1 to 16 bits a sample, with or without how much of
/// each pixel is there (an alpha channel, or a colour named see-through), its rows one after another or in
/// seven passes (Adam7). Of an animated one, the picture it shows where animations are not played. One cut
/// short is read as far as it goes, the rest of it see-through.
/// </summary>
public static class PngPicture
{
    /// <summary>The most pixels a picture may have.</summary>
    public const int MostPixels = 40_000_000;

    public static bool Is(byte[] b) =>
        b.Length >= 8 && b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G' && b[4] == 13 && b[5] == 10 && b[6] == 26 && b[7] == 10;

    /// <exception cref="InvalidDataException">Not a PNG, or damaged.</exception>
    public static OldPicture Read(byte[] b)
    {
        if (!Is(b)) throw new InvalidDataException("not a PNG");
        int width = 0, height = 0, depth = 0, kind = 0, interlaced = 0;
        uint[]? palette = null;
        byte[]? clear = null;                               // tRNS: how much of each of a palette's colours, or the colour that is not there
        using var packed = new MemoryStream();
        for (var at = 8; at + 8 <= b.Length;)
        {
            var length = BinaryPrimitives.ReadUInt32BigEndian(b.AsSpan(at));
            var name = System.Text.Encoding.ASCII.GetString(b, at + 4, 4);
            at += 8;
            var count = (int)Math.Min(length, (uint)(b.Length - at));
            var data = b.AsSpan(at, count);
            switch (name)
            {
                case "IHDR":
                    if (count < 13) throw new InvalidDataException("a PNG whose header is cut short");
                    width = BinaryPrimitives.ReadInt32BigEndian(data);
                    height = BinaryPrimitives.ReadInt32BigEndian(data[4..]);
                    (depth, kind, interlaced) = (data[8], data[9], data[12]);
                    if (width <= 0 || height <= 0 || (long)width * height > MostPixels) throw new InvalidDataException("a PNG of a size that is not read");
                    if (data[10] != 0 || data[11] != 0 || interlaced > 1
                        || !(kind switch { 0 => depth is 1 or 2 or 4 or 8 or 16, 3 => depth is 1 or 2 or 4 or 8, 2 or 4 or 6 => depth is 8 or 16, _ => false }))
                        throw new InvalidDataException("a PNG of a kind that is not read");
                    break;
                case "PLTE":
                    palette = new uint[Math.Min(256, count / 3)];
                    for (var i = 0; i < palette.Length; i++) palette[i] = 0xFF000000u | (uint)data[i * 3] << 16 | (uint)data[i * 3 + 1] << 8 | data[i * 3 + 2];
                    break;
                case "tRNS":
                    clear = data.ToArray();
                    break;
                case "IDAT":
                    packed.Write(data);
                    break;
            }
            if (name == "IEND" || length > (uint)(b.Length - at)) break;
            at += count + 4;                                // (and its check sum, which is not checked)
        }
        if (width == 0) throw new InvalidDataException("a PNG with no header");
        if (kind == 3 && palette is null) throw new InvalidDataException("a PNG of a palette that has none");

        var samples = kind switch { 0 or 3 => 1, 2 => 3, 4 => 2, _ => 4 };
        var bits = samples * depth;                         // a pixel's
        var step = Math.Max(1, bits / 8);                   // the bytes from a byte to the one it is told from
        int[] x0 = [0, 4, 0, 2, 0, 1, 0], y0 = [0, 0, 4, 0, 2, 0, 1], dx = [8, 8, 4, 4, 2, 2, 1], dy = [8, 8, 8, 4, 4, 2, 2];
        if (interlaced == 0) (x0, y0, dx, dy) = ([0], [0], [1], [1]);
        long all = 0;
        for (var pass = 0; pass < x0.Length; pass++)
        {
            int w = (width - x0[pass] + dx[pass] - 1) / dx[pass], h = (height - y0[pass] + dy[pass] - 1) / dy[pass];
            if (w > 0 && h > 0) all += (long)h * (1 + ((long)w * bits + 7) / 8);
        }
        if (all > int.MaxValue - 64) throw new InvalidDataException("a PNG of a size that is not read");
        var raw = new byte[all];
        var got = 0;
        packed.Position = 0;
        try
        {
            using var unpacked = new ZLibStream(packed, CompressionMode.Decompress);
            while (got < raw.Length)
            {
                var n = unpacked.Read(raw, got, raw.Length - got);
                if (n <= 0) break;
                got += n;
            }
        }
        catch (InvalidDataException) when (got > 0) { }     // (cut short: what there is of it)
        if (got == 0) throw new InvalidDataException("a PNG with no picture in it");

        var pixels = new uint[width * height];
        var from = 0;
        for (var pass = 0; pass < x0.Length; pass++)
        {
            int w = (width - x0[pass] + dx[pass] - 1) / dx[pass], h = (height - y0[pass] + dy[pass] - 1) / dy[pass];
            if (w <= 0 || h <= 0) continue;
            var across = (int)(((long)w * bits + 7) / 8);
            var before = new byte[across];
            for (var row = 0; row < h; row++, from += across + 1)
            {
                if (from + 1 + across > got) return new OldPicture(width, height, pixels, "PNG");
                var line = raw.AsSpan(from + 1, across);
                Unfilter(raw[from], line, before, step);
                var to = (y0[pass] + row * dy[pass]) * width + x0[pass];
                for (var i = 0; i < w; i++, to += dx[pass]) pixels[to] = Pixel(line, i, kind, depth, palette, clear);
                line.CopyTo(before);
            }
        }
        return new OldPicture(width, height, pixels, "PNG");
    }

    // A row as it was before it was told from the bytes before it, and the row above it
    private static void Unfilter(int how, Span<byte> line, byte[] above, int step)
    {
        switch (how)
        {
            case 1:
                for (var i = step; i < line.Length; i++) line[i] += line[i - step];
                break;
            case 2:
                for (var i = 0; i < line.Length; i++) line[i] += above[i];
                break;
            case 3:
                for (var i = 0; i < line.Length; i++) line[i] += (byte)(((i >= step ? line[i - step] : 0) + above[i]) >> 1);
                break;
            case 4:
                for (var i = 0; i < line.Length; i++)
                {
                    int a = i >= step ? line[i - step] : 0, b = above[i], c = i >= step ? above[i - step] : 0;
                    int p = a + b - c, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - c);
                    line[i] += (byte)(pa <= pb && pa <= pc ? a : pb <= pc ? b : c);
                }
                break;
        }
    }

    private static uint Pixel(ReadOnlySpan<byte> line, int i, int kind, int depth, uint[]? palette, byte[]? clear)
    {
        switch (kind)
        {
            case 3:
            {
                var index = Sample(line, i, depth);
                if (index >= palette!.Length) return 0xFF000000;
                var colour = palette[index];
                return clear is not null && index < clear.Length ? colour & 0xFFFFFF | (uint)clear[index] << 24 : colour;
            }
            case 0:
            {
                var v = Sample(line, i, depth);
                var gone = clear is { Length: >= 2 } && v == ((clear[0] << 8 | clear[1]) & (1 << depth) - 1);
                var grey = (uint)(depth switch { 1 => v * 255, 2 => v * 85, 4 => v * 17, 8 => v, _ => v >> 8 });
                return (gone ? 0 : 0xFF000000u) | grey << 16 | grey << 8 | grey;
            }
            case 4:
            {
                var wide = depth == 16 ? 2 : 1;
                uint grey = line[i * 2 * wide], alpha = line[i * 2 * wide + wide];
                return alpha << 24 | grey << 16 | grey << 8 | grey;
            }
            default:
            {
                var wide = depth == 16 ? 2 : 1;
                var at = i * (kind == 6 ? 4 : 3) * wide;
                uint r = line[at], g = line[at + wide], b = line[at + 2 * wide];
                var alpha = kind == 6 ? line[at + 3 * wide] : 255u;
                if (kind == 2 && clear is { Length: >= 6 })         // (one colour named: the pixels of it are not there)
                {
                    var same = true;
                    for (var k = 0; k < 3 && same; k++)
                        same = wide == 2 ? line[at + k * 2] == clear[k * 2] && line[at + k * 2 + 1] == clear[k * 2 + 1] : line[at + k] == clear[k * 2 + 1];
                    if (same) alpha = 0;
                }
                return alpha << 24 | r << 16 | g << 8 | b;
            }
        }
    }

    // The sample at a place in a row of them, each of so many bits (16: both its bytes)
    private static int Sample(ReadOnlySpan<byte> line, int i, int depth) => depth switch
    {
        8 => line[i],
        16 => line[i * 2] << 8 | line[i * 2 + 1],
        _ => line[i * depth >> 3] >> 8 - depth - (i * depth & 7) & (1 << depth) - 1,
    };
}
