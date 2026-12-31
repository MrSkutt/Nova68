using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Objects from Solid in programs of one's own: Basic's OBJECT and sdk/solid.i, which both draw with.</summary>
[Collection(nameof(CpuCollection))]
public class ObjectTests
{
    private const uint Red = 0xE00000, Green = 0x00E000, Blue = 0x0000E0, Yellow = 0xE0E000, Cyan = 0x00E0E0, Magenta = 0xE000E0;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static AssemblerOptions Options()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return options;
    }

    /// <summary>A program running, from a folder with these files in it.</summary>
    internal sealed class Running : IDisposable
    {
        public readonly Machine M = new();
        public readonly string Dir = Directory.CreateTempSubdirectory("nova68-object-").FullName;
        public readonly AssemblyResult Program;

        public Running(string source, string text, params (string Name, byte[] Holds)[] files)
        {
            foreach (var (name, holds) in files) File.WriteAllBytes(Path.Combine(Dir, name), holds);
            var path = Path.Combine(Dir, source);
            File.WriteAllText(path, text);
            if (source.EndsWith(".bas"))
            {
                var r = BasicCompiler.CompileFile(path, Options());
                Assert.True(r.Success, string.Join("\n", r.Errors));
                Program = r.Assembly;
            }
            else
            {
                Program = M68kAssembler.AssembleFile(path, Options());
                Assert.True(Program.Success, string.Join("\n", Program.Errors));
            }
            File.WriteAllBytes(Path.Combine(Dir, "test.n68"), Program.Output);
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(Dir);
            M.Host.BootPath = "test.n68";
            M.Reset();
        }

        public void Dispose() { M.Dispose(); Directory.Delete(Dir, true); }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public int Wide => M.Video.ScreenWidth;
        public int High => M.Video.ScreenHeight;
        /// <summary>The colour so far from the middle.</summary>
        public uint At(int dx, int dy) => M.Screen[(High / 2 + dy) * Wide + Wide / 2 + dx] & 0xFFFFFF;
        /// <summary>Which of the cube's six colours that is, whatever the light on it; 0 what is behind.</summary>
        public uint Colour(int dx, int dy)
        {
            var c = At(dx, dy);
            if (c == (At(-Wide / 2, -High / 2))) return 0;
            var most = Math.Max(c >> 16 & 255, Math.Max(c >> 8 & 255, c & 255));
            uint Gun(uint v) => (v & 255) > most * 0.55 ? 0xE0u : 0;
            return Gun(c >> 16) << 16 | Gun(c >> 8) << 8 | Gun(c);
        }
        /// <summary>The box round everything that is not as the upper left corner: its first and last column and row.</summary>
        public (int L, int T, int R, int B) Box()
        {
            int l = Wide, t = High, r = -1, b = -1;
            var back = M.Screen[0];
            for (var y = 0; y < High; y++)
                for (var x = 0; x < Wide; x++)
                    if (M.Screen[y * Wide + x] != back) { l = Math.Min(l, x); r = Math.Max(r, x); t = Math.Min(t, y); b = Math.Max(b, y); }
            return (l, t, r, b);
        }
    }

    /// <summary>A cube 40 steps wide round 0, 0, 0: the front red, behind green, the left blue, the right yellow, above cyan, below magenta.</summary>
    internal static byte[] Cube(int half = 2000)
    {
        int[][] sides = [[0, 1, 5, 4], [3, 2, 6, 7], [2, 0, 4, 6], [1, 3, 7, 5], [4, 5, 7, 6], [2, 3, 1, 0]];
        uint[] colours = [Red, Green, Blue, Yellow, Cyan, Magenta];
        var o = new List<byte>();
        void W(int v) { o.Add((byte)(v >> 8)); o.Add((byte)v); }
        o.AddRange("N68M"u8.ToArray()); W(1); W(1); W(colours.Length); o.AddRange(new byte[22]);
        foreach (var c in colours) { W((int)(c >> 16)); W((int)c); }
        o.AddRange(Encoding.Latin1.GetBytes("Cube".PadRight(16, '\0')));
        W(8); W(12); W(0); W(0);
        for (var i = 0; i < 8; i++) { W((i & 1) * 2 * half - half); W((i >> 1 & 1) * 2 * half - half); W((i >> 2) * 2 * half - half); }
        for (var n = 0; n < 6; n++)
        {
            var s = sides[n];
            foreach (var (a, b, c, edges) in new[] { (s[0], s[1], s[2], 6), (s[0], s[2], s[3], 3) }) { W(a); W(b); W(c); W(edges << 8 | n); }
        }
        return [.. o];
    }

    private static string Basic(string objects, string screen = "SCREEN 640, 360") => $"""
        {screen}
        DOUBLE BUFFER ON
        OBJECT LOAD 1, "cube.n68m"
        DO
          CLSG
          {objects}
          WAIT VBL
        LOOP
        """;

    [Theory]
    [InlineData("0, 100, 0", 0xE00000u)]
    [InlineData("0, 100, 0, 90", 0x0000E0u)]            // turned against the clock, seen from above: its left is in front
    [InlineData("0, 100, 0, -90", 0xE0E000u)]
    [InlineData("0, 100, 0, 180", 0x00E000u)]
    [InlineData("0, 100, 0, 0, 90", 0x00E0E0u)]         // its top towards us
    [InlineData("0, 100, 0, 0, -90", 0xE000E0u)]
    [InlineData("0, 100, 0, 90, 90", 0x0000E0u)]        // tilted first, and then turned
    [InlineData("0, 100, 0, 0, 90, 90", 0xE0E000u)]     // rolled first of all: its right is above, and then towards us
    [InlineData("0, 100, 0, 0, 0, 90", 0xE00000u)]
    public void An_object_is_turned_by_its_angles(string where, uint colour)
    {
        using var r = new Running("test.bas", Basic("OBJECT 1, " + where), ("cube.n68m", Cube()));
        r.Frames(60);
        Assert.All(new[] { (0, 0), (-90, 0), (90, 0), (0, -90), (0, 90) }, p => Assert.Equal(colour, r.Colour(p.Item1, p.Item2)));
        Assert.Equal((140, 0, 499, 359), r.Box());              // 40 steps wide at 80: 360 of the 720 pixels that is as wide as away
    }

    [Fact]
    public void An_object_is_where_it_is_said_to_be_and_the_nearest_is_in_front()
    {
        using (var r = new Running("test.bas", Basic("OBJECT 1, 40, 200, 20"), ("cube.n68m", Cube())))
        {
            r.Frames(60);
            var (l, t, right, b) = r.Box();                     // its front is 180 away: 4 pixels a step
            Assert.Equal((20, 559), (t, right));
            Assert.InRange(l, 384, 399);                        // (its left side is seen too, further away)
            Assert.InRange(b, 179, 181);
            Assert.Equal((Blue, Red), (r.Colour(76, -80), r.Colour(84, -80)));
        }
        // Two that go through each other, whichever is drawn first: the one turned 45 degrees comes out through the middle
        // of the other's side, its edge nearest
        foreach (var order in new[] { "OBJECT 1, 0, 200, 0 : OBJECT 1, 0, 200, 0, 45", "OBJECT 1, 0, 200, 0, 45 : OBJECT 1, 0, 200, 0" })
        {
            using var r = new Running("test.bas", Basic(order), ("cube.n68m", Cube()));
            r.Frames(60);
            Assert.Equal((Blue, Red), (r.Colour(-6, 0), r.Colour(6, 0)));
            Assert.Equal(Red, r.Colour(-50, 0));
            Assert.NotEqual(r.At(6, 0), r.At(50, 0));           // (another side, in another light)
            Assert.Equal(r.At(-60, 0), r.At(60, 0));
        }
    }

    [Fact]
    public void The_camera_goes_round_and_the_light_stays()
    {
        // Seen from its left, its right, above and below, always 100 away: what is there fills as much, and its light is the room's
        var seen = new Dictionary<uint, uint>();
        foreach (var (camera, colour) in new[]
        {
            ("0, -100, 0", Red), ("-100, 0, 0, -90", Blue), ("100, 0, 0, 90", Yellow), ("0, 100, 0, 180", Green),
            ("0, 0, 100, 0, -90", Cyan), ("0, 0, -100, 0, 90", Magenta),
        })
        {
            using var r = new Running("test.bas", Basic($"OBJECT CAMERA {camera} : OBJECT 1, 0, 0, 0"), ("cube.n68m", Cube()));
            r.Frames(60);
            Assert.Equal((140, 0, 499, 359), r.Box());
            Assert.Equal(colour, r.Colour(0, 0));
            seen[colour] = r.At(0, 0);
        }
        using (var r = new Running("test.bas", Basic("OBJECT CAMERA -100, -100, 100, -45, -35 : OBJECT 1, 0, 0, 0"), ("cube.n68m", Cube())))
        {
            r.Frames(60);                                       // three of them at once, in the same light
            Assert.Equal((seen[Blue], seen[Red], seen[Cyan]), (r.At(-50, 30), r.At(50, 30), r.At(0, -50)));
        }
        // Turned to the left, what is ahead goes to the right; rolled against the clock, what is to the right goes down
        using (var r = new Running("test.bas", Basic("OBJECT CAMERA 0, 0, 0, 10 : OBJECT 1, 0, 400, 0"), ("cube.n68m", Cube())))
        {
            r.Frames(60);
            Assert.InRange(r.Box().L, 320 + 720 * 0.1763 - 50, 320 + 720 * 0.1763);
        }
        using (var r = new Running("test.bas", Basic("OBJECT CAMERA 0, 0, 0, 0, 0, 90 : OBJECT 1, 60, 400, 0"), ("cube.n68m", Cube())))
        {
            r.Frames(60);
            var (l, t, right, b) = r.Box();
            Assert.InRange((l + right) / 2, 317, 322);
            Assert.InRange(t, 180 + 60, 180 + 90);
        }
    }

    [Fact]
    public void As_far_away_as_fits_it_is_on_the_screen_however_it_is_turned()
    {
        foreach (var (screen, w, h) in new[] { ("SCREEN 640, 360", 640, 360), ("SCREEN 320, 180", 320, 180), ("SCREEN 640, 480", 640, 480) })
        {
            using var r = new Running("test.bas", Basic("OBJECT CAMERA 5, 6, 7, 80 : OBJECT SHOW 1, T, T * 2, T * 3 : T = T + 5", screen), ("cube.n68m", Cube()));
            r.Frames(30);
            Assert.Equal((w, h), (r.Wide, r.High));
            var most = 0;
            for (var n = 0; n < 30; n++)
            {
                r.Frames(3);
                var (l, t, right, b) = r.Box();
                Assert.True(l > 0 && t > 0 && right < w - 1 && b < h - 1, $"{l}, {t} to {right}, {b}");
                most = Math.Max(most, b - t);
            }
            Assert.InRange(most, h * 6 / 10, h);
        }
    }

    [Fact]
    public void What_is_behind_or_beside_us_is_not_drawn_and_going_through_one_is_safe()
    {
        using var r = new Running("test.bas", """
            DOUBLE BUFFER ON
            OBJECT LOAD 1, "cube.n68m"
            FOR Y = 90 TO -90 STEP -3
              CLSG : OBJECT 1, 0, Y, 0, Y, Y * 2 : WAIT VBL
            NEXT
            CLSG : OBJECT 1, 0, -100, 0 : OBJECT 1, 3000, 100, 0 : OBJECT 1, 0, 100, -30000 : WAIT VBL
            DO : LOOP
            """, ("cube.n68m", Cube()));
        r.Frames(8);
        Assert.NotEqual(-1, r.Box().R);
        r.Frames(600);
        Assert.Equal(-1, r.Box().R);
        Assert.DoesNotContain(TextScreen.Read(r.M), l => l.Trim().Length > 0);      // (nor has it stopped with an error)
    }

    [Fact]
    public void Drawing_goes_on_before_and_after_the_objects_and_the_lights_are_where_they_are_put()
    {
        using var r = new Running("test.bas", """
            SCREEN 640, 360 : DOUBLE BUFFER ON
            OBJECT LOAD 1, "cube.n68m"
            OBJECT LOAD 2, "small.n68m"
            OBJECT PALETTE 100, 60
            OBJECT MIDDLE 2
            DO
              CLSG
              INKG 7 : BAR 0, 0, 639, 100
              OBJECT 1, 0, 100, 0
              OBJECT 2, -40, 100, 0
              INKG 9 : BAR 310, 170, 330, 190
              WAIT VBL
            LOOP
            """, ("cube.n68m", Cube()), ("small.n68m", Cube(500)));
        r.Frames(60);
        var page = r.M.Bus.Read32((uint)r.Program.Symbols["VID"] + Video.Bitmap);
        byte Pixel(int x, int y) => r.M.Bus.Read8(page + (uint)(y * 640 + x));
        Assert.Equal((7, 9, 7), (Pixel(10, 50), Pixel(320, 180), Pixel(600, 99)));
        Assert.InRange(Pixel(200, 50), 100, 159);
        Assert.InRange(Pixel(400, 300), 100, 159);
        var used = Enumerable.Range(0, 640 * 360).Select(i => r.M.Bus.Read8(page + (uint)i)).Distinct().Order().ToArray();
        Assert.All(used, c => Assert.True(c is 0 or 7 or 9 or >= 100 and < 160, $"colour {c}"));
        Assert.InRange(Pixel(320 - 280, 180), 100, 159);        // the small one
    }

    [Fact]
    public void Basic_says_what_is_wrong_with_an_OBJECT()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-object-").FullName;
        try
        {
            string Errors(string text)
            {
                File.WriteAllText(Path.Combine(dir, "test.bas"), text + "\n");
                return string.Join("\n", BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options()).Errors);
            }
            File.WriteAllBytes(Path.Combine(dir, "cube.n68m"), Cube());
            File.WriteAllBytes(Path.Combine(dir, "other.3d2"), new byte[600]);
            Assert.Contains("there is no gone.n68m beside the program", Errors("OBJECT LOAD 1, \"gone.n68m\""));
            Assert.Contains("other.3d2 is not an object of Nova's own", Errors("OBJECT LOAD 1, \"other.3d2\""));
            Assert.Contains("OBJECT LOAD's number is 0 to 63", Errors("OBJECT LOAD 64, \"cube.n68m\""));
            Assert.Contains("OBJECT LOAD needs a number and the object's file name", Errors("OBJECT LOAD \"cube.n68m\""));
            Assert.Contains("OBJECT needs its number and where it is", Errors("OBJECT LOAD 1, \"cube.n68m\"\nOBJECT 1, 2, 3"));
            Assert.Contains("OBJECT SHOW needs its number", Errors("OBJECT SHOW 1, 2, 3, 4, 5"));
            Assert.Contains("OBJECT CAMERA needs where it is", Errors("OBJECT CAMERA 1, 2"));
            File.Copy(Path.Combine(Root(), "HD", "examples", "apps", "counter", "counter.form"), Path.Combine(dir, "a.form"));
            Assert.Contains("OBJECT needs a screen of its own: not in an app", Errors("APP \"a.form\"\nOBJECT LOAD 1, \"cube.n68m\""));
            Assert.Equal("", Errors("Object = 3 : PRINT Object\nDIM Objects(4)"));      // (a variable may be called that)
        }
        finally { Directory.Delete(dir, true); }
        using var r = new Running("test.bas", "OBJECT LOAD 1, \"cube.n68m\"\nOBJECT 2, 0, 100, 0\n", ("cube.n68m", Cube()));
        r.Frames(60);
        Assert.Contains(TextScreen.Read(r.M), l => l.Contains("no object has that number: OBJECT LOAD 0 to 63"));
    }

    [Theory]
    [InlineData("ship", 612)]
    [InlineData("goblet", 0)]
    [InlineData("rings", 0)]
    [InlineData("cube", 12)]
    public void The_halves_of_flat_faces_are_drawn_as_one(string name, int faces)
    {
        var file = name == "cube" ? Cube() : File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "models", name + ".n68m"));
        using var r = new Running("test.s", """
                    include "nova68.i"
                    text
                    lea     file,a0
                    move.l  #file_end-file,d0
                    bsr     so_open
                    move.l  d0,object
            stay:   bra.s   stay
                    data
                    even
            file:   incbin  "it.n68m"
            file_end:
                    even
                    bss
            object: ds.l    1
                    include "solid.i"
            """, ("it.n68m", file));
        r.Frames(60);
        var o = r.M.Bus.Read32(0x100000 + (uint)r.Program.Symbols["object"]);
        Assert.NotEqual(0u, o);
        int Long(uint a) => (int)r.M.Bus.Read32(a);
        int Word(uint a) => (short)r.M.Bus.Read16(a);
        var (nv, nf, verts, list, norms) = (Long(o), Long(o + 4), (uint)Long(o + 8), (uint)Long(o + 12), (uint)Long(o + 16));
        var points = Enumerable.Range(0, nv).Select(i => (X: (double)Word(verts + (uint)i * 6), Y: (double)Word(verts + (uint)i * 6 + 2), Z: (double)Word(verts + (uint)i * 6 + 4))).ToArray();

        // The file's own faces: as many as said, each turned the way its three corners go
        var (parts, colours) = (file[6] << 8 | file[7], file[8] << 8 | file[9]);
        var pos = 32 + colours * 4;
        var (first, area, count) = (0, new double[3], 0);
        for (var p = 0; p < parts; p++)
        {
            var (n, f) = (file[pos + 16] << 8 | file[pos + 17], file[pos + 18] << 8 | file[pos + 19]);
            pos += 24 + n * 6;
            for (var i = 0; i < f; i++, pos += 8) { Add([.. Enumerable.Range(0, 3).Select(k => first + (file[pos + k * 2] << 8 | file[pos + k * 2 + 1]))], area); count++; }
            first += n;
        }
        if (faces > 0) Assert.Equal(faces, count);
        Assert.Equal(first, nv);
        Assert.InRange(nf, count / 2, count * 3 / 4);
        void Add(int[] c, double[] sum)
        {
            for (var k = 2; k < c.Length; k++)
            {
                var (a, b, d) = (points[c[0]], points[c[k - 1]], points[c[k]]);
                var (ux, uy, uz, vx, vy, vz) = (b.X - a.X, b.Y - a.Y, b.Z - a.Z, d.X - a.X, d.Y - a.Y, d.Z - a.Z);
                var (nx, ny, nz) = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx);
                sum[0] += Math.Sqrt(nx * nx + ny * ny + nz * nz);
                sum[1] += a.X * nx + a.Y * ny + a.Z * nz;
            }
        }
        var after = new double[3];
        for (var i = 0; i < nf; i++)
        {
            var at4 = list + (uint)i * 10;
            var c = Enumerable.Range(0, 4).Select(k => (int)r.M.Bus.Read16(at4 + (uint)k * 2)).ToArray();
            Add(c, after);                                      // (the fourth the first, if it has three: nothing more)
        }
        Assert.InRange(after[0] / area[0], 0.9999, 1.0001);     // as much of them, and as much inside
        Assert.InRange(after[1] / area[1], 0.9999, 1.0001);
    }
}
