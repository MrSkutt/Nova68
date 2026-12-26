using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Aseprite pictures (<see cref="AsepriteFile"/>): frames, layers, palettes and tags, written here as the format says.</summary>
public class AsepriteTests
{
    // ── A small writer, after ase-file-specs.md ──

    private sealed class Writer(int width, int height, int depth, int transparent = 0, int colours = 0)
    {
        private readonly List<byte[]> _frames = [];
        private readonly List<byte[]> _chunks = [];

        public Writer Chunk(int type, byte[] data)
        {
            var c = new byte[6 + data.Length];
            BinaryPrimitives.WriteUInt32LittleEndian(c, (uint)c.Length);
            BinaryPrimitives.WriteUInt16LittleEndian(c.AsSpan(4), (ushort)type);
            data.CopyTo(c, 6);
            _chunks.Add(c);
            return this;
        }

        public Writer EndFrame(int duration)
        {
            var body = _chunks.SelectMany(c => c).ToArray();
            var f = new byte[16 + body.Length];
            BinaryPrimitives.WriteUInt32LittleEndian(f, (uint)f.Length);
            BinaryPrimitives.WriteUInt16LittleEndian(f.AsSpan(4), 0xF1FA);
            BinaryPrimitives.WriteUInt16LittleEndian(f.AsSpan(6), (ushort)Math.Min(_chunks.Count, 0xFFFF));
            BinaryPrimitives.WriteUInt16LittleEndian(f.AsSpan(8), (ushort)duration);
            BinaryPrimitives.WriteUInt32LittleEndian(f.AsSpan(12), (uint)_chunks.Count);
            body.CopyTo(f, 16);
            _frames.Add(f);
            _chunks.Clear();
            return this;
        }

        public byte[] Bytes()
        {
            var head = new byte[128];
            var body = _frames.SelectMany(f => f).ToArray();
            BinaryPrimitives.WriteUInt32LittleEndian(head, (uint)(128 + body.Length));
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(4), 0xA5E0);
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(6), (ushort)_frames.Count);
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(8), (ushort)width);
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(10), (ushort)height);
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(12), (ushort)depth);
            BinaryPrimitives.WriteUInt32LittleEndian(head.AsSpan(14), 1);              // the layers' opacity is valid
            head[28] = (byte)transparent;
            BinaryPrimitives.WriteUInt16LittleEndian(head.AsSpan(32), (ushort)colours);
            head[34] = head[35] = 1;
            return [.. head, .. body];
        }
    }

    private static byte[] Str(string s) { var b = Encoding.UTF8.GetBytes(s); return [(byte)b.Length, (byte)(b.Length >> 8), .. b]; }
    private static byte[] W(int v) => [(byte)v, (byte)(v >> 8)];
    private static byte[] D(int v) => [(byte)v, (byte)(v >> 8), (byte)(v >> 16), (byte)(v >> 24)];

    private static byte[] Layer(string name, int flags = 1, int type = 0, int level = 0, int opacity = 255) =>
        [.. W(flags), .. W(type), .. W(level), .. W(0), .. W(0), .. W(0), (byte)opacity, 0, 0, 0, .. Str(name)];

    private static byte[] Cel(int layer, int x, int y, int w, int h, byte[] pixels, bool compressed, int opacity = 255)
    {
        byte[] data = pixels;
        if (compressed)
        {
            var m = new MemoryStream();
            using (var z = new ZLibStream(m, CompressionLevel.Optimal, leaveOpen: true)) z.Write(pixels);
            data = m.ToArray();
        }
        return [.. W(layer), .. W(x), .. W(y), (byte)opacity, .. W(compressed ? 2 : 0), .. W(0), 0, 0, 0, 0, 0, .. W(w), .. W(h), .. data];
    }

    private static byte[] Linked(int layer, int frame) => [.. W(layer), .. W(0), .. W(0), 255, .. W(1), .. W(0), 0, 0, 0, 0, 0, .. W(frame)];

    private static byte[] Rgba(params uint[] argb) => argb.SelectMany(c => new[] { (byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24) }).ToArray();

    private static byte[] Tags(params (string Name, int From, int To, int Dir, int Repeat)[] tags) =>
        [.. W(tags.Length), 0, 0, 0, 0, 0, 0, 0, 0,
            .. tags.SelectMany(t => (byte[])[.. W(t.From), .. W(t.To), (byte)t.Dir, .. W(t.Repeat), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, .. Str(t.Name)])];

    private static byte[] Palette(params uint[] argb) =>
        [.. D(argb.Length), .. D(0), .. D(argb.Length - 1), 0, 0, 0, 0, 0, 0, 0, 0,
            .. argb.SelectMany((c, i) => i == 1
                ? (byte[])[.. W(1), (byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24), .. Str("named")]
                : [.. W(0), (byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24)])];

    [Fact]
    public void The_frames_are_the_visible_layers_put_together_with_their_tags()
    {
        const uint Red = 0xFFFF0000, Blue = 0xFF0000FF, Green = 0xFF00FF00;
        var file = new Writer(4, 2, 32)
            .Chunk(0x2004, Layer("Background", flags: 3))
            .Chunk(0x2004, Layer("Top", opacity: 255))
            .Chunk(0x2004, Layer("Hidden", flags: 0))
            .Chunk(0x2004, Layer("Group", flags: 0, type: 1))
            .Chunk(0x2004, Layer("In the hidden group", level: 1))
            .Chunk(0x2005, Cel(0, 0, 0, 4, 2, Rgba(Red, Red, Red, Red, Red, Red, Red, Red), compressed: true))
            .Chunk(0x2005, Cel(1, 1, 1, 2, 1, Rgba(Blue, 0x00000000), compressed: false))
            .Chunk(0x2005, Cel(2, 0, 0, 1, 1, Rgba(Green), compressed: false))
            .Chunk(0x2005, Cel(4, 0, 0, 1, 1, Rgba(Green), compressed: false))
            .Chunk(0x2018, Tags(("walk", 0, 1, 2, 0), ("idle", 1, 1, 0, 3)))
            .EndFrame(100)
            .Chunk(0x2005, Linked(0, 0))
            .Chunk(0x2005, Cel(1, 3, 0, 1, 1, Rgba(0x80FFFFFF), compressed: true, opacity: 255))
            .EndFrame(250)
            .Bytes();
        Assert.True(AsepriteFile.IsAseprite(file));
        var ase = AsepriteFile.Read(file);
        Assert.Equal((4, 2, 32, 2), (ase.Width, ase.Height, ase.Depth, ase.Frames.Count));
        Assert.Equal([Red, Red, Red, Red, Red, Blue, Red, Red], ase.Frames[0].Pixels);   // the hidden ones not
        Assert.Equal(100, ase.Frames[0].Duration);
        var second = ase.Frames[1].Pixels;
        Assert.Equal(250, ase.Frames[1].Duration);
        Assert.Equal(Red, second[0]);                                           // the linked cel
        Assert.Equal(0xFFFF8080u, second[3]);                                   // half white (128) over red
        Assert.Equal([new AsepriteFile.Tag("walk", 0, 1, AsepriteFile.Direction.PingPong, 0), new AsepriteFile.Tag("idle", 1, 1, AsepriteFile.Direction.Forward, 3)], ase.Tags);
    }

    [Fact]
    public void An_indexed_picture_takes_its_palette_and_its_see_through_colour()
    {
        var file = new Writer(3, 1, 8, transparent: 0, colours: 3)
            .Chunk(0x2004, Layer("Sprite"))
            .Chunk(0x2005, Cel(0, 0, 0, 3, 1, [0, 1, 2], compressed: true))
            .Chunk(0x2019, Palette(0xFF000000, 0xFF123456, 0x80ABCDEF))              // (after the cel)
            .EndFrame(100)
            .Bytes();
        var ase = AsepriteFile.Read(file);
        Assert.Equal([0u, 0xFF123456, 0x80ABCDEF], ase.Frames[0].Pixels);
        Assert.Equal([0xFF000000, 0xFF123456, 0x80ABCDEF], ase.Palette);

        var old = new Writer(2, 1, 8, transparent: 1)                            // the old palette chunk, a grey picture
            .Chunk(0x0004, [.. W(1), 0, 2, 10, 20, 30, 40, 50, 60])
            .Chunk(0x2004, Layer("Sprite"))
            .Chunk(0x2005, Cel(0, 0, 0, 2, 1, [0, 1], compressed: false))
            .EndFrame(100)
            .Bytes();
        Assert.Equal([0xFF0A141Eu, 0u], AsepriteFile.Read(old).Frames[0].Pixels);
        var grey = new Writer(1, 1, 16).Chunk(0x2004, Layer("G")).Chunk(0x2005, Cel(0, 0, 0, 1, 1, [0x40, 0xFF], compressed: false)).EndFrame(100).Bytes();
        Assert.Equal([0xFF404040u], AsepriteFile.Read(grey).Frames[0].Pixels);

        Assert.Throws<InvalidDataException>(() => AsepriteFile.Read(new byte[10]));
        Assert.Throws<InvalidDataException>(() => AsepriteFile.Read(file[..150]));
    }

    [Fact]
    public void Basic_loads_an_aseprite_picture_as_its_frames()
    {
        var dir = Directory.CreateTempSubdirectory("ase").FullName;
        try
        {
            var w = new Writer(8, 8, 32).Chunk(0x2004, Layer("L"));
            for (var f = 0; f < 3; f++)
            {
                var px = Enumerable.Repeat(0xFF000000u | (uint)(0x40 * (f + 1)) << 16, 64).ToArray();
                w.Chunk(0x2005, Cel(0, 0, 0, 8, 8, Rgba(px), compressed: true)).EndFrame(100);
            }
            File.WriteAllBytes(Path.Combine(dir, "walk.aseprite"), w.Bytes());
            var images = new Nova68.Basic.ImageSet();
            var e = images.Entries[images.Add(Path.Combine(dir, "walk.aseprite"), 0, 0, 0, 1)];
            Assert.Equal((8, 8, 3), (e.W, e.H, e.Frames.Count));
        }
        finally { Directory.Delete(dir, true); }
    }
}
