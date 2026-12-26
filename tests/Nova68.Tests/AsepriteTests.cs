using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Aseprite pictures (<see cref="AsepriteFile"/>): frames, layers, palettes and tags, written here as the format says.</summary>
[Collection(nameof(CpuCollection))]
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

        var linked = new Writer(2, 1, 32)                                       // a linked cel is where the one it links to is
            .Chunk(0x2004, Layer("L"))
            .Chunk(0x2005, Cel(0, 1, 0, 1, 1, Rgba(Red), compressed: false))
            .EndFrame(100)
            .Chunk(0x2005, Linked(0, 0))
            .EndFrame(100)
            .Bytes();
        Assert.Equal([0u, Red], AsepriteFile.Read(linked).Frames[1].Pixels);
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
        var background = new Writer(2, 1, 8, transparent: 1)                     // a background layer: its see-through colour shows
            .Chunk(0x0004, [.. W(1), 0, 2, 10, 20, 30, 40, 50, 60])
            .Chunk(0x2004, Layer("Background", flags: 1 | 8))
            .Chunk(0x2005, Cel(0, 0, 0, 2, 1, [0, 1], compressed: false))
            .EndFrame(100)
            .Bytes();
        Assert.Equal([0xFF0A141Eu, 0xFF28323Cu], AsepriteFile.Read(background).Frames[0].Pixels);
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

    [Fact]
    public void A_sprite_sheet_with_its_JSON_is_read_as_its_frames_and_tags()
    {
        var dir = Directory.CreateTempSubdirectory("sheet").FullName;
        try
        {
            // A sheet of 3 frames of 8 × 8 side by side, red, green, blue; the third trimmed to 4 × 4, kept at 2, 3 of its 8 × 8
            uint Px(int x, int y) => x < 8 ? 0xFFFF0000 : x < 16 ? 0xFF00FF00 : x < 20 && y < 4 ? 0xFF0000FF : 0;
            File.WriteAllBytes(Path.Combine(dir, "hero.png"), BasicTests.MakePng(24, 8, Enumerable.Range(0, 24 * 8).Select(i => Px(i % 24, i / 24)).ToArray()));
            File.WriteAllText(Path.Combine(dir, "hero.json"), """
                { "frames": {
                   "hero 0.aseprite": { "frame": { "x": 0, "y": 0, "w": 8, "h": 8 }, "rotated": false, "trimmed": false,
                     "spriteSourceSize": { "x": 0, "y": 0, "w": 8, "h": 8 }, "sourceSize": { "w": 8, "h": 8 }, "duration": 100 },
                   "hero 1.aseprite": { "frame": { "x": 8, "y": 0, "w": 8, "h": 8 }, "rotated": false, "trimmed": false,
                     "spriteSourceSize": { "x": 0, "y": 0, "w": 8, "h": 8 }, "sourceSize": { "w": 8, "h": 8 }, "duration": 100 },
                   "hero 2.aseprite": { "frame": { "x": 16, "y": 0, "w": 4, "h": 4 }, "rotated": false, "trimmed": true,
                     "spriteSourceSize": { "x": 2, "y": 3, "w": 4, "h": 4 }, "sourceSize": { "w": 8, "h": 8 }, "duration": 250 }
                  },
                  "meta": { "app": "https://www.aseprite.org/", "image": "hero.png", "format": "RGBA8888", "size": { "w": 24, "h": 8 },
                    "frameTags": [ { "name": "walk", "from": 0, "to": 1, "direction": "pingpong" }, { "name": "hit", "from": 2, "to": 2, "direction": "forward" } ] } }
                """);
            Assert.True(Nova68.Core.AsepriteFile.IsSheet(File.ReadAllBytes(Path.Combine(dir, "hero.json"))));
            Assert.False(Nova68.Core.AsepriteFile.IsSheet("{ \"name\": \"settings\" }"u8));
            var images = new Nova68.Basic.ImageSet();
            var e = images.Entries[images.Add(Path.Combine(dir, "hero.json"), 0, 0, 0, 1)];
            Assert.Equal((8, 8, 3), (e.W, e.H, e.Frames.Count));
            Assert.Equal(0xFFFF0000, e.Frames[0][0]);
            Assert.Equal(0xFF00FF00, e.Frames[1][63]);
            Assert.Equal(0u, e.Frames[2][0]);                                                  // (trimmed: nothing there)
            Assert.Equal(0xFF0000FF, e.Frames[2][3 * 8 + 2]);                                 // put back where it was
            Assert.Equal(0u, e.Frames[2][3 * 8 + 6]);
            Assert.Equal(["walk", "hit"], e.Anims.Select(a => a.Name));
            Assert.Equal([(0, 6), (1, 6)], e.Anims[0].Steps);                                  // (there and back: the ends once)
            Assert.Equal([(2, 15)], e.Anims[1].Steps);

            // As an array, as TexturePacker writes it; frames turned in the sheet are refused
            File.WriteAllText(Path.Combine(dir, "array.json"), """
                { "frames": [ { "filename": "a", "frame": { "x": 8, "y": 0, "w": 8, "h": 8 } }, { "filename": "b", "frame": { "x": 0, "y": 0, "w": 8, "h": 8 } } ],
                  "meta": { "image": "hero.png" } }
                """);
            var a = images.Entries[images.Add(Path.Combine(dir, "array.json"), 0, 0, 0, 1)];
            Assert.Equal((8, 8, 2, 0xFF00FF00, 0xFFFF0000), (a.W, a.H, a.Frames.Count, a.Frames[0][0], a.Frames[1][0]));
            File.WriteAllText(Path.Combine(dir, "turned.json"), """{ "frames": [ { "frame": { "x": 0, "y": 0, "w": 8, "h": 8 }, "rotated": true } ], "meta": { "image": "hero.png" } }""");
            var error = Assert.Throws<Nova68.Basic.BasicError>(() => images.Add(Path.Combine(dir, "turned.json"), 0, 0, 0, 1));
            Assert.Contains("without rotation", error.Message);

            // And in Basic, with its tags for SPRITE ANIM
            var (ok, errors, _) = Compile(dir, "SPRITE LOAD 1, \"hero.json\"\nSPRITE ANIM 1, \"walk\"\n");
            Assert.True(ok, errors);
        }
        finally { Directory.Delete(dir, true); }
    }

    // ── SPRITE ANIM: a tag played ──

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    // Four frames of 4 × 4, red, green, blue and white, 100 ms each but the white's 200; four tags
    private static byte[] Hero()
    {
        var w = new Writer(4, 4, 32).Chunk(0x2004, Layer("L"));
        uint[] colours = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF];
        for (var f = 0; f < 4; f++)
        {
            w.Chunk(0x2005, Cel(0, 0, 0, 4, 4, Rgba(Enumerable.Repeat(colours[f], 16).ToArray()), compressed: true));
            if (f == 0) w.Chunk(0x2018, Tags(("walk", 0, 2, 0, 0), ("jump", 2, 3, 0, 1), ("bounce", 1, 3, 2, 0), ("back", 0, 2, 1, 0)));
            w.EndFrame(f == 3 ? 200 : 100);
        }
        return w.Bytes();
    }

    private static (bool Ok, string Errors, byte[] Program) Compile(string dir, string source)
    {
        var path = Path.Combine(dir, "test.bas");
        File.WriteAllText(path, source);
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = BasicCompiler.CompileFile(path, options);
        return (r.Success, string.Join("\n", r.Errors), r.Success ? r.Assembly.Output : []);
    }

    [Fact]
    public void SPRITE_ANIM_plays_a_tag_as_Aseprite_does_and_goes_on_after_the_program()
    {
        const uint Mailbox = 0x03F0_0000;
        var dir = Directory.CreateTempSubdirectory("anim").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "hero.aseprite"), Hero());
            var (ok, errors, program) = Compile(dir, $"""
                SPRITE LOAD 1, "hero.aseprite"
                SPRITE POS 1, 10, 10
                POKE {Mailbox}, 1 : SPRITE ANIM 1, "walk"
                FOR T = 1 TO 60 : SPRITE ANIM 1, "walk" : WAIT VBL : NEXT
                POKE {Mailbox}, 2 : SPRITE ANIM 1, "jump"
                POKE {Mailbox} + 1, SPRITE#ANIM(1)
                FOR T = 1 TO 60 : WAIT VBL : NEXT
                POKE {Mailbox} + 2, SPRITE#ANIM(1) + 2 * SPRITE#FRAME(1)
                POKE {Mailbox}, 3 : SPRITE ANIM 1, "bounce"
                FOR T = 1 TO 80 : WAIT VBL : NEXT
                POKE {Mailbox}, 4 : SPRITE ANIM 1, "back"
                WAIT 1000
                POKE {Mailbox}, 5 : SPRITE ANIM 1
                FOR T = 1 TO 30 : WAIT VBL : NEXT
                POKE {Mailbox}, 6 : SPRITE ANIM 1, "walk"
                END
                """);
            Assert.True(ok, errors);
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), program);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            var seen = new Dictionary<int, List<uint>>();
            const uint Image = Nova68.Core.Video.SpriteBase + Nova68.Core.Video.SpriteStride + Nova68.Core.Video.SImage;
            for (var i = 0; i < 500; i++)
            {
                m.RunFrame();
                var phase = m.Bus.Read8(Mailbox);
                if (phase == 0) continue;
                if (!seen.TryGetValue(phase, out var list)) seen[phase] = list = [];
                list.Add(m.Video.Read(Image, 4));
            }
            var first = seen[1][0];                                         // walk starts at its first frame, 0
            List<(int Frame, int Length)> Runs(int phase)
            {
                var runs = new List<(int, int)>();
                foreach (var v in seen[phase].Select(a => (int)(a - first) / 16))
                    if (runs.Count > 0 && runs[^1].Item1 == v) runs[^1] = (v, runs[^1].Item2 + 1);
                    else runs.Add((v, 1));
                return runs;
            }
            static int[] Frames(List<(int Frame, int Length)> runs) => [.. runs.Select(r => r.Frame)];

            var walk = Runs(1);                                             // 0 1 2 0 1 2 …, six frames each (100 ms)
            Assert.Equal([0, 1, 2, 0, 1, 2, 0, 1, 2, 0], Frames(walk));                 // (60 frames)
            Assert.All(walk.Skip(1).SkipLast(1), r => Assert.Equal(6, r.Length));
            var jump = Runs(2);                                             // 2 3, once: the 3 stays
            Assert.Equal([2, 3], Frames(jump));
            Assert.True(jump[1].Length > 40);
            var bounce = Runs(3);                                           // there and back, the ends once; the white twelve frames
            Assert.Equal([1, 2, 3, 2, 1, 2, 3, 2], Frames(bounce)[..8]);
            Assert.All(bounce.Skip(1).SkipLast(1), r => Assert.Equal(r.Frame == 3 ? 12 : 6, r.Length));
            var back = Runs(4);                                             // backwards, through WAIT too
            Assert.Equal([2, 1, 0, 2, 1, 0], Frames(back)[..6]);
            Assert.Single(Runs(5));                                         // stopped where it was
            Assert.True(Runs(6).Count >= 5, "after END it plays on");
            Assert.Equal(1, m.Bus.Read8(Mailbox + 1));                     // SPRITE#ANIM: jump playing …
            Assert.Equal(6, m.Bus.Read8(Mailbox + 2));                     // … then played, at its last frame (3)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void SPRITE_ANIM_names_the_tags_there_are_when_one_is_not()
    {
        var dir = Directory.CreateTempSubdirectory("anim").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "hero.aseprite"), Hero());
            var (ok, errors, _) = Compile(dir, "SPRITE LOAD 1, \"hero.aseprite\"\nSPRITE ANIM 1, \"run\"\n");
            Assert.False(ok);
            Assert.Contains("no picture loaded has the tag \"run\" (they have walk, jump, bounce, back)", errors);
            var (plain, plainErrors, withoutAnim) = Compile(dir, "SPRITE LOAD 1, \"hero.aseprite\"\nSPRITE FRAME 1, 2\n");
            Assert.True(plain, plainErrors);
            var (none, noneErrors, _) = Compile(dir, "SPRITE ANIM 1, A$\nSPRITE ANIM 1\n");   // no pictures: nothing to play, but it builds
            Assert.True(none, noneErrors);
        }
        finally { Directory.Delete(dir, true); }
    }
}
