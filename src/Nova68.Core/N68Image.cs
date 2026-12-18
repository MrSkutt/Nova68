using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// The .n68i picture: made to be included in a program as it is. Big endian, a header of
/// 32 bytes, the palette, then the frames one after the other in the machine's own format.
/// <code>
///  0  L  "N68I"
///  4  W  version (1)
///  6  W  format: 1 = a byte a pixel (palette), 2 = RGB565, 3 = RGB888, 4 = bitplanes
///  8  W  width       10  W  height       12  W  frames
/// 14  W  planes (bitplanes: 1–8, else 0)
/// 16  W  the palette's first colour      18  W  its colours (0 = none)
/// 20  L  where the pixels start (from the file's start)
/// 24  L  their bytes (all frames)        28  L  the bytes of a frame
/// 32  the palette: colours × L, $AARRGGBB
///     its colours cycled, if any (as NovaOS's Paint writes them): "CRNG", W how many, and for
///     each B its lowest colour, B its highest, W its rate (16384 = 60 steps a second), W bit 0
///     on, bit 1 the other way; to an even place
///     the pixels: a byte a pixel / 2 or 3 bytes a pixel, row by row; bitplanes: for each
///     frame its planes one after the other, each (width + 7) / 8 bytes a row, the leftmost
///     pixel in bit 7, plane k = bit k of the colour
/// </code>
/// </summary>
public sealed record N68Image(int Format, int Width, int Height, int Planes, int First, uint[] Palette, byte[][] Frames)
{
    /// <summary>Its colours cycled (the colours' numbers as the pixels have them), as Deluxe Paint's CRNG and Paint's.</summary>
    public IReadOnlyList<CycleRange> Ranges { get; init; } = [];

    public const int Indexed = 1, Rgb565 = 2, Rgb888 = 3, Bitplanes = 4;
    public const int HeaderSize = 32;

    public static string FormatName(int format) => format switch
    {
        Indexed => "a byte a pixel, palette", Rgb565 => "RGB565, 16 bits", Rgb888 => "RGB888, 24 bits", Bitplanes => "bitplanes", _ => "?",
    };

    public static bool IsN68Image(ReadOnlySpan<byte> file) => file.Length >= 4 && file[..4].SequenceEqual("N68I"u8);

    /// <summary>Bytes of one frame in a format.</summary>
    public static int FrameBytes(int format, int w, int h, int planes) => format switch
    {
        Rgb565 => w * h * 2,
        Rgb888 => w * h * 3,
        Bitplanes => (w + 7) / 8 * h * planes,
        _ => w * h,
    };

    public static N68Image Read(byte[] file)
    {
        if (!IsN68Image(file) || file.Length < HeaderSize) throw new InvalidDataException("not a Nova 68 picture (N68I)");
        int U16(int at) => BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at));
        uint U32(int at) => BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(at));
        int format = U16(6), w = U16(8), h = U16(10), frames = U16(12), planes = U16(14), first = U16(16), colours = U16(18);
        var data = (int)U32(20);
        if (format is < Indexed or > Bitplanes || w == 0 || h == 0) throw new InvalidDataException($"an unknown format {format} or no size");
        if (format == Bitplanes && planes is < 1 or > 8) throw new InvalidDataException("bitplanes need 1–8 planes");
        var palette = new uint[colours];
        for (var i = 0; i < colours; i++) palette[i] = U32(HeaderSize + i * 4);
        var size = FrameBytes(format, w, h, planes);
        var list = new byte[Math.Max(1, frames)][];
        for (var f = 0; f < list.Length; f++)
        {
            var at = data + f * size;
            if (at + size > file.Length) throw new InvalidDataException("the file ends before its pixels");
            list[f] = file.AsSpan(at, size).ToArray();
        }
        // Its colours cycled: a CRNG block between its palette and its pixels
        var ranges = new List<CycleRange>();
        var crng = HeaderSize + colours * 4;
        if (crng + 6 <= data && data <= file.Length && file.AsSpan(crng, 4).SequenceEqual("CRNG"u8))
            for (int i = 0, n = U16(crng + 4); i < n && crng + 6 + i * 6 + 6 <= data; i++)
            {
                var at = crng + 6 + i * 6;
                var flags = U16(at + 4);
                ranges.Add(new CycleRange(file[at], file[at + 1], U16(at + 2), (flags & 1) != 0, (flags & 2) != 0));
            }
        return new N68Image(format, w, h, planes, first, palette, list) { Ranges = ranges };
    }

    public byte[] Write()
    {
        var size = FrameBytes(Format, Width, Height, Planes);
        var data = HeaderSize + Palette.Length * 4;
        if (Ranges.Count > 0) data += 6 + Ranges.Count * 6 + (Ranges.Count * 6 & 1);
        data += data & 1;
        var file = new byte[data + size * Frames.Length];
        "N68I"u8.CopyTo(file);
        void W16(int at, int v) => BinaryPrimitives.WriteUInt16BigEndian(file.AsSpan(at), (ushort)v);
        void W32(int at, uint v) => BinaryPrimitives.WriteUInt32BigEndian(file.AsSpan(at), v);
        W16(4, 1);
        W16(6, Format);
        W16(8, Width);
        W16(10, Height);
        W16(12, Frames.Length);
        W16(14, Format == Bitplanes ? Planes : 0);
        W16(16, First);
        W16(18, Palette.Length);
        W32(20, (uint)data);
        W32(24, (uint)(size * Frames.Length));
        W32(28, (uint)size);
        for (var i = 0; i < Palette.Length; i++) W32(HeaderSize + i * 4, Palette[i]);
        if (Ranges.Count > 0)
        {
            var at = HeaderSize + Palette.Length * 4;
            "CRNG"u8.CopyTo(file.AsSpan(at));
            W16(at + 4, Ranges.Count);
            for (var i = 0; i < Ranges.Count; i++)
            {
                var r = Ranges[i];
                file[at + 6 + i * 6] = (byte)r.Low;
                file[at + 7 + i * 6] = (byte)r.High;
                W16(at + 8 + i * 6, r.Rate);
                W16(at + 10 + i * 6, (r.Active ? 1 : 0) | (r.Reverse ? 2 : 0));
            }
        }
        for (var f = 0; f < Frames.Length; f++) Frames[f].CopyTo(file, data + f * size);
        return file;
    }

    /// <summary>A frame of a palette format (a byte a pixel, bitplanes) as each pixel's colour number.</summary>
    public byte[] Indices(int frame)
    {
        var src = Frames[frame];
        if (Format != Bitplanes) return Format == Indexed ? (byte[])src.Clone() : new byte[Width * Height];
        var px = new byte[Width * Height];
        var row = (Width + 7) / 8;
        var plane = row * Height;
        for (var y = 0; y < Height; y++)
            for (var x = 0; x < Width; x++)
            {
                var index = 0;
                for (var p = 0; p < Planes; p++)
                    if ((src[p * plane + y * row + (x >> 3)] >> (7 - (x & 7)) & 1) != 0) index |= 1 << p;
                px[y * Width + x] = (byte)index;
            }
        return px;
    }

    /// <summary>
    /// Frames of colour numbers (0 see-through) in a palette format, with their own palette, as the sprite
    /// editor and Paint keep one: the palette written from the lowest colour used (or <paramref name="first"/>,
    /// if lower) to its end, bitplanes as few as hold its highest, and its cycled ranges.
    /// </summary>
    public static N68Image FromIndexed(IReadOnlyList<uint[]> frames, int w, int h, int format, IReadOnlyList<uint> palette,
        int first, IReadOnlyList<CycleRange> ranges)
    {
        int low = Math.Clamp(first, 1, 255), top = Math.Min(255, palette.Count - 1);
        foreach (var f in frames)
            foreach (var v in f)
                if (v != 0)
                {
                    if (v < low) low = (int)v;
                    if (v > top) top = (int)Math.Min(255, v);
                }
        foreach (var r in ranges) low = Math.Clamp(Math.Min(low, r.Low), 1, 255);
        var colours = new uint[Math.Max(0, top - low + 1)];
        for (var i = 0; i < colours.Length; i++) colours[i] = low + i < palette.Count ? palette[low + i] : 0xFF00_0000;
        if (format != Bitplanes) format = Indexed;
        var planes = 0;
        if (format == Bitplanes)
            for (planes = 1; (1 << planes) <= top; planes++) { }
        var bytes = FrameBytes(format, w, h, planes);
        var row = (w + 7) / 8;
        var data = new byte[frames.Count][];
        for (var f = 0; f < frames.Count; f++)
        {
            data[f] = new byte[bytes];
            for (var i = 0; i < w * h; i++)
            {
                var c = (int)Math.Min(255, frames[f][i]);
                if (format == Indexed) data[f][i] = (byte)c;
                else
                    for (var k = 0; k < planes; k++)
                        if ((c >> k & 1) != 0) data[f][k * row * h + i / w * row + i % w / 8] |= (byte)(0x80 >> (i % w % 8));
            }
        }
        return new N68Image(format, w, h, planes, low, colours, data) { Ranges = [.. ranges] };
    }

    /// <summary>A frame as $AARRGGBB pixels. In the palette formats colour 0 is see-through,
    /// and a colour the palette does not hold is black.</summary>
    public uint[] ToArgb(int frame)
    {
        var src = Frames[frame];
        var px = new uint[Width * Height];
        uint Colour(int index) => index == 0 ? 0 : index - First is var i && i >= 0 && i < Palette.Length ? Palette[i] : 0xFF00_0000;
        switch (Format)
        {
            case Rgb565:
                for (var i = 0; i < px.Length; i++)
                {
                    var c = src[i * 2] << 8 | src[i * 2 + 1];
                    int r = c >> 11 & 31, g = c >> 5 & 63, b = c & 31;
                    px[i] = 0xFF00_0000 | (uint)(r << 3 | r >> 2) << 16 | (uint)(g << 2 | g >> 4) << 8 | (uint)(b << 3 | b >> 2);
                }
                break;
            case Rgb888:
                for (var i = 0; i < px.Length; i++) px[i] = 0xFF00_0000 | (uint)src[i * 3] << 16 | (uint)src[i * 3 + 1] << 8 | src[i * 3 + 2];
                break;
            case Bitplanes:
            {
                var row = (Width + 7) / 8;
                var plane = row * Height;
                for (var y = 0; y < Height; y++)
                    for (var x = 0; x < Width; x++)
                    {
                        var index = 0;
                        for (var p = 0; p < Planes; p++)
                            if ((src[p * plane + y * row + (x >> 3)] >> (7 - (x & 7)) & 1) != 0) index |= 1 << p;
                        px[y * Width + x] = Colour(index);
                    }
                break;
            }
            default:
                for (var i = 0; i < px.Length; i++) px[i] = Colour(src[i]);
                break;
        }
        return px;
    }

    /// <summary>
    /// Frames of $AARRGGBB pixels in a format. The palette formats get the colours the frames
    /// use, from colour <paramref name="first"/> (see-through pixels are colour 0); bitplanes
    /// as few planes as hold them. → the picture, or why it cannot be made.
    /// </summary>
    public static (N68Image? Image, string? Error) FromArgb(IReadOnlyList<uint[]> frames, int w, int h, int format, int first = 1)
    {
        if (format is Rgb565 or Rgb888)
        {
            var size = FrameBytes(format, w, h, 0);
            var list = frames.Select(f =>
            {
                var b = new byte[size];
                for (var i = 0; i < w * h; i++)
                {
                    var p = f[i];
                    if (format == Rgb888)
                    {
                        b[i * 3] = (byte)(p >> 16);
                        b[i * 3 + 1] = (byte)(p >> 8);
                        b[i * 3 + 2] = (byte)p;
                    }
                    else
                    {
                        var c = (p >> 19 & 31) << 11 | (p >> 10 & 63) << 5 | (p >> 3 & 31);
                        b[i * 2] = (byte)(c >> 8);
                        b[i * 2 + 1] = (byte)c;
                    }
                }
                return b;
            }).ToArray();
            return (new N68Image(format, w, h, 0, 0, [], list), null);
        }

        var colours = new List<uint>();
        var index = new Dictionary<uint, int>();
        foreach (var f in frames)
            foreach (var p in f)
                if (p >> 24 != 0 && index.TryAdd(p, colours.Count)) colours.Add(p);
        if (first < 1) first = 1;
        if (first + colours.Count > 256)
            return (null, $"The picture has {colours.Count} colours: from colour {first} they do not fit in 256 (0 is see-through).");
        var planes = 0;
        if (format == Bitplanes)
            for (planes = 1; (1 << planes) < first + colours.Count; planes++) { }
        var bytes = FrameBytes(format, w, h, planes);
        var row = (w + 7) / 8;
        var data = new byte[frames.Count][];
        for (var f = 0; f < frames.Count; f++)
        {
            data[f] = new byte[bytes];
            for (var i = 0; i < w * h; i++)
            {
                var p = frames[f][i];
                var c = p >> 24 == 0 ? 0 : first + index[p];
                if (format == Indexed) data[f][i] = (byte)c;
                else
                    for (var k = 0; k < planes; k++)
                        if ((c >> k & 1) != 0) data[f][k * row * h + i / w * row + i % w / 8] |= (byte)(0x80 >> (i % w % 8));
            }
        }
        return (new N68Image(format, w, h, planes, first, [.. colours], data), null);
    }
}
