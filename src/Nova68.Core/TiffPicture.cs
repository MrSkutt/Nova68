using System.IO.Compression;

namespace Nova68.Core;

/// <summary>
/// A TIFF's first picture, as the paint and scanning programs of the Atari, the Amiga, the Mac and the PC wrote
/// them: in strips, either byte order; not packed, or packed by LZW (the old way of it too, its codes the
/// other way round), PackBits or Deflate, with the differences along a row undone if it says so; black and
/// white, greys and a palette's of 1, 2, 4 or 8 bits, RGB and CMYK of 8 or 16 bits a colour, in one plane
/// or a plane a colour. Not those in tiles, nor a fax's or a JPEG inside.
/// </summary>
internal static class TiffPicture
{
    public static bool Is(byte[] b) =>
        b.Length >= 8 && (b[0] == 'I' && b[1] == 'I' && b[2] == 42 && b[3] == 0 || b[0] == 'M' && b[1] == 'M' && b[2] == 0 && b[3] == 42);

    /// <exception cref="InvalidDataException">Damaged, or of a kind that is not read.</exception>
    public static OldPicture Read(byte[] b)
    {
        if (!Is(b)) throw new InvalidDataException("not a TIFF");
        var little = b[0] == 'I';
        int U16(long at) => at < 0 || at + 2 > b.Length ? throw new InvalidDataException("a TIFF cut short") : little ? b[at] | b[at + 1] << 8 : b[at] << 8 | b[at + 1];
        long U32(long at) => at < 0 || at + 4 > b.Length ? throw new InvalidDataException("a TIFF cut short")
            : little ? (uint)(b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24) : (uint)(b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]);

        var tags = new Dictionary<int, long[]>();
        var folder = U32(4);
        var entries = U16(folder);
        for (var i = 0; i < entries; i++)
        {
            var at = folder + 2 + i * 12;
            int tag = U16(at), type = U16(at + 2);
            var count = U32(at + 4);
            var size = type switch { 1 or 2 or 6 or 7 => 1, 3 or 8 => 2, 4 or 9 => 4, _ => 0 };
            if (size == 0 || count is 0 or > 1 << 22) continue;     // (fractions and such: none of them is needed)
            var from = count * size <= 4 ? at + 8 : U32(at + 8);
            var values = new long[count];
            for (var k = 0; k < count; k++) values[k] = size switch { 1 => from + k < b.Length ? b[from + k] : 0, 2 => U16(from + k * 2), _ => U32(from + k * 4) };
            tags[tag] = values;
        }
        long One(int tag, long otherwise) => tags.TryGetValue(tag, out var v) ? v[0] : otherwise;

        int width = (int)One(256, 0), height = (int)One(257, 0);
        if (width <= 0 || height <= 0 || (long)width * height > 64 << 20) throw new InvalidDataException("a TIFF of no size");
        if (tags.ContainsKey(322) || tags.ContainsKey(324)) throw new InvalidDataException("a TIFF in tiles, which is not read");
        var samples = (int)One(277, 1);
        var bits = (int)One(258, 1);
        if (tags.TryGetValue(258, out var each) && each.Any(e => e != bits)) throw new InvalidDataException("a TIFF with colours of different depths, which is not read");
        var packing = (int)One(259, 1);
        var kind = (int)One(262, samples >= 3 ? 2 : 1);
        var planes = One(284, 1) == 2 && samples > 1 ? samples : 1;
        var predictor = (int)One(317, 1);
        var lowFirst = One(266, 1) == 2;                        // (the bits of a byte the other way round)
        if (samples is < 1 or > 8 || bits is not (1 or 2 or 4 or 8 or 16)) throw new InvalidDataException("a TIFF of a depth that is not read");
        if (!tags.TryGetValue(273, out var offsets)) throw new InvalidDataException("a TIFF without its picture");
        var rowsPerStrip = (int)Math.Min(One(278, height), height);
        if (rowsPerStrip <= 0) rowsPerStrip = height;
        tags.TryGetValue(279, out var lengths);

        // every plane's rows, unpacked: a row is a whole number of bytes
        var inRow = planes > 1 ? 1 : samples;                   // the samples beside each other in a row
        var rowBytes = (width * inRow * bits + 7) / 8;
        var stripsPerPlane = (height + rowsPerStrip - 1) / rowsPerStrip;
        if (offsets.Length < stripsPerPlane * planes) throw new InvalidDataException("a TIFF with strips missing");
        var data = new byte[planes][];
        for (var p = 0; p < planes; p++)
        {
            data[p] = new byte[rowBytes * height];
            for (var s = 0; s < stripsPerPlane; s++)
            {
                var n = p * stripsPerPlane + s;
                var rows = Math.Min(rowsPerStrip, height - s * rowsPerStrip);
                var from = offsets[n];
                var length = lengths is not null && n < lengths.Length ? lengths[n] : b.Length - from;
                if (from < 0 || from > b.Length) throw new InvalidDataException("a TIFF cut short");
                length = Math.Max(0, Math.Min(length, b.Length - from));
                var strip = data[p].AsSpan(s * rowsPerStrip * rowBytes, rows * rowBytes);
                var packed = b.AsSpan((int)from, (int)length);
                switch (packing)
                {
                    case 1: packed[..Math.Min(packed.Length, strip.Length)].CopyTo(strip); break;
                    case 5: Lzw(packed, strip); break;
                    case 32773: PackBits(packed, strip); break;
                    case 8 or 32946:
                        using (var z = new ZLibStream(new MemoryStream(packed.ToArray()), CompressionMode.Decompress))
                        {
                            try { z.ReadAtLeast(strip, strip.Length, false); }
                            catch (InvalidDataException) { }    // (damaged: what there was of it)
                        }
                        break;
                    default: throw new InvalidDataException("a TIFF packed in a way that is not read (a fax's, or a JPEG inside)");
                }
                if (lowFirst && bits < 8)
                    for (var i = 0; i < strip.Length; i++) strip[i] = Turned[strip[i]];
                if (predictor == 2 && bits >= 8)                // each sample is what it differs from the one before it by
                {
                    var step = inRow * bits / 8;
                    for (var y = 0; y < rows; y++)
                    {
                        var row = strip.Slice(y * rowBytes, rowBytes);
                        if (bits == 8)
                            for (var i = step; i < row.Length; i++) row[i] += row[i - step];
                        else
                            for (var i = step; i + 1 < row.Length; i += 2)
                            {
                                var v = (little ? row[i] | row[i + 1] << 8 : row[i] << 8 | row[i + 1]) + (little ? row[i - step] | row[i - step + 1] << 8 : row[i - step] << 8 | row[i - step + 1]);
                                (row[i], row[i + 1]) = little ? ((byte)v, (byte)(v >> 8)) : ((byte)(v >> 8), (byte)v);
                            }
                    }
                }
            }
        }

        // a sample of the picture, 0 to 255 (of a palette's: its number)
        int Sample(int x, int y, int sample)
        {
            var plane = planes > 1 ? data[sample] : data[0];
            var n = planes > 1 ? x : x * samples + sample;
            var row = y * rowBytes;
            switch (bits)
            {
                case 8: return plane[row + n];
                case 16:                                        // (of 65,536 steps: the nearest of 256)
                    var deep = little ? plane[row + n * 2] | plane[row + n * 2 + 1] << 8 : plane[row + n * 2] << 8 | plane[row + n * 2 + 1];
                    return (deep * 255 + 32767) / 65535;
                default:
                    var v = plane[row + n * bits / 8] >> 8 - bits - n * bits % 8 & (1 << bits) - 1;
                    return v;
            }
        }

        var pixels = new uint[width * height];
        if (kind is 0 or 1 or 3 && bits <= 8)                   // greys and a palette's: a palette, a number a pixel
        {
            var colours = 1 << bits;
            var palette = new uint[colours];
            if (kind == 3)
            {
                if (!tags.TryGetValue(320, out var map) || map.Length < colours * 3) throw new InvalidDataException("a TIFF without its palette");
                var wide = map.Any(v => v > 255);               // (16 bits a colour, as it should be; some wrote 8)
                long Eight(long v) => wide ? (v * 255 + 32767) / 65535 : v;
                for (var i = 0; i < colours; i++)
                    palette[i] = (uint)(Eight(map[i]) << 16 | Eight(map[colours + i]) << 8 | Eight(map[colours * 2 + i]));
            }
            else
                for (var i = 0; i < colours; i++)
                {
                    var grey = (uint)(i * 255 / (colours - 1));
                    if (kind == 0) grey = 255 - grey;
                    palette[i] = grey * 0x010101;
                }
            var indices = new byte[width * height];
            for (var y = 0; y < height; y++)
                for (var x = 0; x < width; x++)
                {
                    var v = Sample(x, y, 0);
                    indices[y * width + x] = (byte)v;
                    pixels[y * width + x] = palette[v];
                }
            return new OldPicture(width, height, pixels, "TIFF") { Palette = palette, Indices = indices };
        }
        for (var y = 0; y < height; y++)
            for (var x = 0; x < width; x++)
            {
                uint colour;
                switch (kind)
                {
                    case 0 or 1:                                // (greys of 16 bits)
                        var grey = Sample(x, y, 0);
                        colour = (uint)(kind == 0 ? 255 - grey : grey) * 0x010101;
                        break;
                    case 2 when samples >= 3:
                        colour = (uint)(Sample(x, y, 0) << 16 | Sample(x, y, 1) << 8 | Sample(x, y, 2));
                        break;
                    case 5 when samples >= 4:                   // the printer's four inks
                        var k = 255 - Sample(x, y, 3);
                        colour = (uint)((255 - Sample(x, y, 0)) * k / 255 << 16 | (255 - Sample(x, y, 1)) * k / 255 << 8 | (255 - Sample(x, y, 2)) * k / 255);
                        break;
                    default: throw new InvalidDataException("a TIFF of colours that are not read");
                }
                pixels[y * width + x] = colour;
            }
        return new OldPicture(width, height, pixels, "TIFF");
    }

    private static readonly byte[] Turned = [.. Enumerable.Range(0, 256).Select(i =>
    {
        var v = 0;
        for (var k = 0; k < 8; k++) v |= (i >> k & 1) << 7 - k;
        return (byte)v;
    })];

    // TIFF's LZW: codes of 9 to 12 bits, the highest bits first, 256 "the table anew" and 257 the end; a code a
    // bit wider one code sooner than GIF's. The first programs wrote GIF's own instead (lowest bits first,
    // no sooner): told by the first code, which is 256 either way
    private static void Lzw(ReadOnlySpan<byte> data, Span<byte> o)
    {
        var old = data.Length >= 2 && data[0] == 0 && (data[1] & 1) != 0;
        var prefix = new short[4097];
        var last = new byte[4097];
        var stack = new byte[4098];
        int width = 9, next = 258, before = -1, first = 0, n = 0, at = 0, have = 0;
        uint bits = 0;
        while (n < o.Length)
        {
            while (have < width && at < data.Length)
            {
                bits = old ? bits | (uint)data[at++] << have : bits << 8 | data[at++];
                have += 8;
            }
            if (have < width) return;
            int code;
            if (old)
            {
                code = (int)(bits & (1u << width) - 1);
                bits >>= width;
            }
            else code = (int)(bits >> have - width & (1u << width) - 1);
            have -= width;
            if (code == 256)
            {
                (width, next, before) = (9, 258, -1);
                continue;
            }
            if (code == 257) return;
            if (before < 0)
            {
                if (code > 255) throw new InvalidDataException("a damaged TIFF");
                o[n++] = (byte)(first = before = code);
                continue;
            }
            var depth = 0;
            var c = code;
            if (c >= next)
            {
                if (c > next) throw new InvalidDataException("a damaged TIFF");
                stack[depth++] = (byte)first;
                c = before;
            }
            while (c >= 258)
            {
                if (depth >= 4096) throw new InvalidDataException("a damaged TIFF");
                stack[depth++] = last[c];
                c = prefix[c];
            }
            stack[depth++] = (byte)(first = c);
            while (depth > 0 && n < o.Length) o[n++] = stack[--depth];
            if (next < 4096)
            {
                prefix[next] = (short)before;
                last[next] = (byte)first;
                next++;
                if (next + (old ? 0 : 1) == 1 << width && width < 12) width++;
            }
            before = code;
        }
    }

    // PackBits: a count, then so many bytes as they are, or one byte so many times
    private static void PackBits(ReadOnlySpan<byte> data, Span<byte> o)
    {
        int at = 0, n = 0;
        while (at < data.Length && n < o.Length)
        {
            var count = (sbyte)data[at++];
            if (count >= 0)
            {
                var many = Math.Min(Math.Min(count + 1, data.Length - at), o.Length - n);
                data.Slice(at, many).CopyTo(o[n..]);
                at += count + 1;
                n += many;
            }
            else if (count != -128 && at < data.Length)
            {
                var many = Math.Min(1 - count, o.Length - n);
                o.Slice(n, many).Fill(data[at++]);
                n += many;
            }
        }
    }
}
