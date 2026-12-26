using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// An Aseprite picture (.aseprite, .ase): its frames, each its visible layers put together as Aseprite shows them
/// ($AARRGGBB), how long each is shown, its palette and its tags (the animations it names). RGBA, grayscale and
/// indexed; the layers' blend modes are taken as Normal, tilemap layers are left out.
/// The format: https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md
/// </summary>
public sealed class AsepriteFile
{
    public enum Direction { Forward, Reverse, PingPong, PingPongReverse }

    /// <summary>A frame: its pixels and how long it is shown, in milliseconds.</summary>
    public sealed record Frame(uint[] Pixels, int Duration);

    /// <summary>A tag: frames <see cref="From"/> to <see cref="To"/> (from 0) as an animation; <see cref="Repeat"/> 0 is for ever.</summary>
    public sealed record Tag(string Name, int From, int To, Direction Direction, int Repeat);

    public int Width { get; private init; }
    public int Height { get; private init; }

    /// <summary>Bits a pixel: 32 (RGBA), 16 (grayscale) or 8 (indexed).</summary>
    public int Depth { get; private init; }

    /// <summary>The palette, $AARRGGBB (in an RGBA picture too: the one it was drawn with).</summary>
    public uint[] Palette { get; private set; } = [];

    /// <summary>In an indexed picture, the colour that is see-through.</summary>
    public int Transparent { get; private init; }

    public IReadOnlyList<Frame> Frames => _frames;
    public IReadOnlyList<Tag> Tags => _tags;

    private readonly List<Frame> _frames = [];
    private readonly List<Tag> _tags = [];

    private const ushort Magic = 0xA5E0, FrameMagic = 0xF1FA;

    /// <summary>Whether these are the first bytes of an Aseprite file.</summary>
    public static bool IsAseprite(ReadOnlySpan<byte> file) => file.Length >= 128 && BinaryPrimitives.ReadUInt16LittleEndian(file[4..]) == Magic;

    private sealed record Layer(int Flags, int Type, int Level, int Opacity)
    {
        public bool Shown { get; set; }
    }

    private sealed record Cel(int Layer, int X, int Y, int Opacity, int W, int H, uint[] Pixels, int Z);

    /// <exception cref="InvalidDataException">Not an Aseprite file, or a damaged one.</exception>
    public static AsepriteFile Read(byte[] file)
    {
        if (!IsAseprite(file)) throw new InvalidDataException("not an Aseprite file");
        try
        {
            return Parse(file);
        }
        catch (Exception e) when (e is ArgumentOutOfRangeException or IndexOutOfRangeException or InvalidDataException or IOException or OverflowException)
        {
            throw new InvalidDataException(e is InvalidDataException ? e.Message : "a damaged Aseprite file");
        }
    }

    private static AsepriteFile Parse(byte[] file)
    {
        var head = file.AsSpan(0, 128);
        int frames = U16(head, 6), width = U16(head, 8), height = U16(head, 10), depth = U16(head, 12);
        var flags = (int)BinaryPrimitives.ReadUInt32LittleEndian(head[14..]);
        int transparent = head[28], colours = U16(head, 32);
        if (depth is not (32 or 16 or 8)) throw new InvalidDataException($"{depth} bits a pixel");
        if (width is 0 or > 4096 || height is 0 or > 4096) throw new InvalidDataException($"a picture of {width} × {height}");
        var ase = new AsepriteFile { Width = width, Height = height, Depth = depth, Transparent = depth == 8 ? transparent : -1 };
        var opacityValid = (flags & 1) != 0;
        var palette = new uint[colours == 0 ? 256 : colours];
        var newPalette = false;
        var layers = new List<Layer>();
        var cels = new List<List<Cel>>();

        var p = 128;
        for (var f = 0; f < frames; f++)
        {
            var frameStart = p;
            var size = (int)BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(p));
            if (U16(file, p + 4) != FrameMagic || size < 16) throw new InvalidDataException("a damaged frame");
            int oldChunks = U16(file, p + 6), duration = U16(file, p + 8);
            var chunks = (int)BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(p + 12));
            if (chunks == 0) chunks = oldChunks;
            var mine = new List<Cel>();
            cels.Add(mine);
            p += 16;
            for (var c = 0; c < chunks; c++)
            {
                var chunkSize = (int)BinaryPrimitives.ReadUInt32LittleEndian(file.AsSpan(p));
                var type = U16(file, p + 4);
                if (chunkSize < 6 || p + chunkSize > file.Length) throw new InvalidDataException("a damaged chunk");
                var d = file.AsSpan(p + 6, chunkSize - 6);
                switch (type)
                {
                    case 0x0004 when !newPalette:           // the old palette: packets of colours
                    {
                        int packets = U16(d, 0), at = 2, index = 0;
                        for (var k = 0; k < packets; k++)
                        {
                            index += d[at];
                            var count = d[at + 1] == 0 ? 256 : d[at + 1];
                            at += 2;
                            for (var i = 0; i < count; i++, index++, at += 3)
                                if (index < 256) Grow(ref palette, index)[index] = 0xFF000000u | (uint)d[at] << 16 | (uint)d[at + 1] << 8 | d[at + 2];
                        }
                        break;
                    }
                    case 0x2019:                            // the palette
                    {
                        newPalette = true;
                        int first = (int)BinaryPrimitives.ReadUInt32LittleEndian(d[4..]), last = (int)BinaryPrimitives.ReadUInt32LittleEndian(d[8..]);
                        var at = 20;
                        for (var i = first; i <= last && i < 256; i++)
                        {
                            var entryFlags = U16(d, at);
                            Grow(ref palette, i)[i] = (uint)d[at + 5] << 24 | (uint)d[at + 2] << 16 | (uint)d[at + 3] << 8 | d[at + 4];
                            at += 6;
                            if ((entryFlags & 1) != 0) at += 2 + U16(d, at);    // its name
                        }
                        break;
                    }
                    case 0x2004:                            // a layer
                        layers.Add(new Layer(U16(d, 0), U16(d, 2), U16(d, 4), opacityValid ? d[12] : 255));
                        break;
                    case 0x2005:                            // a cel: a layer's picture in this frame
                    {
                        int layer = U16(d, 0), x = (short)U16(d, 2), y = (short)U16(d, 4), opacity = d[6], celType = U16(d, 7), z = (short)U16(d, 9);
                        var rest = d[16..];
                        switch (celType)
                        {
                            case 0:                         // its pixels as they are
                            case 2:                         // its pixels, compressed
                            {
                                int w = U16(rest, 0), h = U16(rest, 2);
                                var bytes = depth / 8;
                                var raw = new byte[w * h * bytes];
                                if (celType == 0) rest.Slice(4, raw.Length).CopyTo(raw);
                                else
                                {
                                    using var z2 = new ZLibStream(new MemoryStream(rest[4..].ToArray()), CompressionMode.Decompress);
                                    z2.ReadExactly(raw);
                                }
                                mine.Add(new Cel(layer, x, y, opacity, w, h, Pixels(raw, depth), z));
                                break;
                            }
                            case 1:                         // the same as in another frame: its picture, place and opacity
                            {
                                var from = U16(rest, 0);
                                if (from < cels.Count && cels[from].Find(k => k.Layer == layer) is { } linked)
                                    mine.Add(linked with { Z = z });
                                break;
                            }
                        }
                        break;
                    }
                    case 0x2018:                            // the tags
                    {
                        int count = U16(d, 0), at = 10;
                        for (var i = 0; i < count; i++)
                        {
                            int from = U16(d, at), to = U16(d, at + 2), direction = d[at + 4], repeat = U16(d, at + 5);
                            at += 17;
                            var length = U16(d, at);
                            var name = Encoding.UTF8.GetString(d.Slice(at + 2, length));
                            at += 2 + length;
                            ase._tags.Add(new Tag(name, from, Math.Max(from, to), (Direction)Math.Min(direction, 3), repeat));
                        }
                        break;
                    }
                }
                p += chunkSize;
            }
            p = frameStart + size;
            ase._frames.Add(new Frame([], duration));
        }

        // The palette is known by now: the indexed cels keep their indices till they are put together
        ase.Palette = palette;
        ase.Compose(layers, cels);
        return ase;
    }

    private static uint[] Grow(ref uint[] palette, int index)
    {
        if (index >= palette.Length) Array.Resize(ref palette, index + 1);
        return palette;
    }

    // A cel's pixels as $AARRGGBB; indexed ones keep their index in the low byte, with A = 1 (turned into colours in Compose)
    private static uint[] Pixels(byte[] raw, int depth)
    {
        var n = raw.Length / (depth / 8);
        var px = new uint[n];
        for (var i = 0; i < n; i++)
            px[i] = depth switch
            {
                32 => (uint)raw[i * 4 + 3] << 24 | (uint)raw[i * 4] << 16 | (uint)raw[i * 4 + 1] << 8 | raw[i * 4 + 2],
                16 => (uint)raw[i * 2 + 1] << 24 | (uint)raw[i * 2] * 0x010101u,
                _ => 0x01000000u | raw[i],
            };
        return px;
    }

    // Each frame: its visible layers' cels put together, bottom to top (by layer and z-index, as Aseprite orders them)
    private void Compose(List<Layer> layers, List<List<Cel>> cels)
    {
        // A layer is shown if it and every group it is in are
        var groups = new List<bool>();
        foreach (var l in layers)
        {
            while (groups.Count > l.Level) groups.RemoveAt(groups.Count - 1);
            var shown = (l.Flags & 1) != 0 && groups.All(g => g);
            l.Shown = shown && l.Type == 0;
            if (l.Type == 1)
            {
                while (groups.Count < l.Level) groups.Add(true);
                groups.Add(shown);
            }
        }
        for (var f = 0; f < _frames.Count; f++)
        {
            var canvas = new uint[Width * Height];
            var order = cels[f].Where(c => c.Layer < layers.Count && layers[c.Layer].Shown)
                .OrderBy(c => c.Layer + c.Z).ThenBy(c => c.Z).ToList();
            foreach (var cel in order)
            {
                var layer = layers[cel.Layer];
                var background = (layer.Flags & 8) != 0;        // (a background layer: no colour see-through)
                var opacity = cel.Opacity * layer.Opacity / 255;
                for (var y = 0; y < cel.H; y++)
                {
                    var ty = cel.Y + y;
                    if (ty < 0 || ty >= Height) continue;
                    for (var x = 0; x < cel.W; x++)
                    {
                        var tx = cel.X + x;
                        if (tx < 0 || tx >= Width) continue;
                        var src = cel.Pixels[y * cel.W + x];
                        if (Depth == 8)
                        {
                            var index = (int)(src & 0xFF);
                            if (index == Transparent && !background) continue;
                            src = index < Palette.Length ? Palette[index] : 0;
                        }
                        canvas[ty * Width + tx] = Over(canvas[ty * Width + tx], src, opacity);
                    }
                }
            }
            _frames[f] = _frames[f] with { Pixels = canvas };
        }
    }

    // src over dst, src's alpha times opacity (0–255)
    private static uint Over(uint dst, uint src, int opacity)
    {
        var sa = (int)(src >> 24) * opacity / 255;
        if (sa == 0) return dst;
        if (sa == 255) return src | 0xFF000000u;
        var da = (int)(dst >> 24);
        var oa = sa + da * (255 - sa) / 255;
        if (oa == 0) return 0;
        uint Mix(int shift)
        {
            int s = (int)(src >> shift & 0xFF), d = (int)(dst >> shift & 0xFF);
            return (uint)((s * sa + d * da * (255 - sa) / 255) / oa) << shift;
        }
        return (uint)oa << 24 | Mix(16) | Mix(8) | Mix(0);
    }

    private static int U16(ReadOnlySpan<byte> s, int at) => BinaryPrimitives.ReadUInt16LittleEndian(s[at..]);
}
