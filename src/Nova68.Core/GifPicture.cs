namespace Nova68.Core;

/// <summary>
/// A GIF's picture (87a and 89a): its first image, on the screen the file says it has, in its own palette
/// (the image's, or the file's). Interlaced ones are put in order. An animation's first picture is the one
/// read; a colour said to be see-through is shown as the colour it is.
/// </summary>
internal static class GifPicture
{
    public static bool Is(byte[] b) =>
        b.Length >= 13 && b[0] == 'G' && b[1] == 'I' && b[2] == 'F' && b[3] == '8' && b[4] is (byte)'7' or (byte)'9' && b[5] == 'a';

    /// <exception cref="InvalidDataException">Damaged, or with no picture in it.</exception>
    public static OldPicture Read(byte[] b)
    {
        if (!Is(b)) throw new InvalidDataException("not a GIF");
        int screenW = b[6] | b[7] << 8, screenH = b[8] | b[9] << 8;
        var at = 13;
        uint[]? global = null;
        if ((b[10] & 0x80) != 0) global = Colours(b, ref at, 2 << (b[10] & 7));
        while (at < b.Length)
        {
            switch (b[at++])
            {
                case 0x21:                                      // an extension: passed over
                    at++;
                    while (at < b.Length && b[at] != 0) at += b[at] + 1;
                    at++;
                    break;
                case 0x2C:
                    return Image(b, at, screenW, screenH, global);
                case 0x3B:
                    throw new InvalidDataException("a GIF with no picture in it");
                default:
                    throw new InvalidDataException("a damaged GIF");
            }
        }
        throw new InvalidDataException("a GIF cut short");
    }

    private static uint[] Colours(byte[] b, ref int at, int count)
    {
        if (at + count * 3 > b.Length) throw new InvalidDataException("a GIF cut short");
        var colours = new uint[count];
        for (var i = 0; i < count; i++, at += 3) colours[i] = (uint)(b[at] << 16 | b[at + 1] << 8 | b[at + 2]);
        return colours;
    }

    private static OldPicture Image(byte[] b, int at, int screenW, int screenH, uint[]? global)
    {
        if (at + 10 > b.Length) throw new InvalidDataException("a GIF cut short");
        int left = b[at] | b[at + 1] << 8, top = b[at + 2] | b[at + 3] << 8, w = b[at + 4] | b[at + 5] << 8, h = b[at + 6] | b[at + 7] << 8;
        var flags = b[at + 8];
        at += 9;
        var palette = (flags & 0x80) != 0 ? Colours(b, ref at, 2 << (flags & 7)) : global;
        palette ??= [.. Enumerable.Range(0, 256).Select(i => (uint)(i * 0x010101))];
        if (w == 0 || h == 0 || (long)w * h > 64 << 20 || at >= b.Length) throw new InvalidDataException("a damaged GIF");
        var least = b[at++];
        if (least is < 1 or > 11) throw new InvalidDataException("a damaged GIF");
        var packed = new MemoryStream();
        while (at < b.Length && b[at] != 0)
        {
            var n = Math.Min(b[at], b.Length - at - 1);
            packed.Write(b, at + 1, n);
            at += n + 1;
        }
        var image = Unpack(packed.GetBuffer().AsSpan(0, (int)packed.Length), least, w * h);
        if ((flags & 0x40) != 0)                                // interlaced: every eighth row, then those between
        {
            var inOrder = new byte[image.Length];
            var row = 0;
            foreach (var (from, step) in new[] { (0, 8), (4, 8), (2, 4), (1, 2) })
                for (var y = from; y < h; y += step, row++) image.AsSpan(row * w, w).CopyTo(inOrder.AsSpan(y * w));
            image = inOrder;
        }

        // on the file's screen, if the image is inside it and smaller; else the image is the picture
        var (pw, ph) = (w, h);
        var indices = image;
        if (screenW > 0 && screenH > 0 && (long)screenW * screenH <= 64 << 20 && left + w <= screenW && top + h <= screenH && (w < screenW || h < screenH))
        {
            (pw, ph) = (screenW, screenH);
            indices = new byte[pw * ph];
            for (var y = 0; y < h; y++) image.AsSpan(y * w, w).CopyTo(indices.AsSpan((top + y) * pw + left));
        }
        var pixels = new uint[pw * ph];
        for (var i = 0; i < pixels.Length; i++) pixels[i] = indices[i] < palette.Length ? palette[indices[i]] : 0;
        if (indices.Any(i => i >= palette.Length)) Array.Resize(ref palette, 256);
        return new OldPicture(pw, ph, pixels, "GIF") { Palette = palette, Indices = indices };
    }

    // GIF's LZW: codes of a growing width, the lowest bits first; a code for "the table anew" and one for the end
    private static byte[] Unpack(ReadOnlySpan<byte> data, int least, int count)
    {
        var o = new byte[count];
        var prefix = new short[4096];
        var last = new byte[4096];
        var stack = new byte[4097];
        int clear = 1 << least, end = clear + 1;
        int width = least + 1, next = end + 1, before = -1, first = 0, n = 0;
        uint bits = 0;
        var have = 0;
        foreach (var d in data)
        {
            bits |= (uint)d << have;
            have += 8;
            while (have >= width)
            {
                var code = (int)(bits & (1u << width) - 1);
                bits >>= width;
                have -= width;
                if (code == clear)
                {
                    (width, next, before) = (least + 1, end + 1, -1);
                    continue;
                }
                if (code == end || n >= count) return o;
                if (before < 0)
                {
                    if (code >= clear) throw new InvalidDataException("a damaged GIF");
                    o[n++] = (byte)(first = before = code);
                    continue;
                }
                var depth = 0;
                var c = code;
                if (c >= next)                                  // (the one being made: what came before, and its first again)
                {
                    if (c > next) throw new InvalidDataException("a damaged GIF");
                    stack[depth++] = (byte)first;
                    c = before;
                }
                while (c >= clear)
                {
                    if (c >= 4096 || depth >= 4096) throw new InvalidDataException("a damaged GIF");
                    stack[depth++] = last[c];
                    c = prefix[c];
                }
                stack[depth++] = (byte)(first = c);
                while (depth > 0 && n < count) o[n++] = stack[--depth];
                if (next < 4096)
                {
                    prefix[next] = (short)before;
                    last[next] = (byte)first;
                    if (++next == 1 << width && width < 12) width++;
                }
                before = code;
            }
        }
        return o;                                               // (cut short: what there was of it)
    }
}
