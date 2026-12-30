using System.Buffers.Binary;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Solid (HD/system/apps/solid.s) and the meshes it shows (HD/system/mesh.s): Nova's .n68m and CAD-3D 2.0's
/// .3D2, seen from every side, near things before far ones, and never drawn outside its view.</summary>
[Collection(nameof(CpuCollection))]
public partial class SolidTests
{
    private const int Cmd = 0xE3, Shift = 0xE1, KeyO = 0x12, Return = 0x28;
    private const int Red = 0xE00000, Green = 0x00E000, Blue = 0x0000E0, Yellow = 0xE0E000, Cyan = 0x00E0E0, Magenta = 0xE000E0;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static readonly Lazy<IReadOnlyDictionary<string, long>> Symbols = new(() =>
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "solid.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    private sealed partial class Session : IDisposable
    {
        public readonly string Dir;
        public readonly Machine M = new();
        private uint _app;

        /// <summary>NovaOS with Solid open, these files beside the examples; or, <paramref name="again"/>, started once more on a drive.
        /// <paramref name="make"/>: on a larger screen, with fonts, and nothing in its four views, ready for making something.</summary>
        public Session(string? again = null, bool make = false, params (string Name, byte[] Holds)[] files)
        {
            Dir = again ?? Path.Combine(Path.GetTempPath(), $"nova68-solid-{Guid.NewGuid():N}");
            if (again == null)
            {
                Directory.CreateDirectory(Path.Combine(Dir, "system", "apps"));
                Directory.CreateDirectory(Path.Combine(Dir, "examples", "models"));
                foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/solid.app" })
                    File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(Dir, "system", f));
                foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "examples", "models")))
                    File.Copy(f, Path.Combine(Dir, "examples", "models", Path.GetFileName(f)));
                foreach (var (name, holds) in files) File.WriteAllBytes(Path.Combine(Dir, "examples", "models", name), holds);
                if (make) ForMaking();
            }
            M.Host.AppLoaded += (_, at) => _app = at;
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(Dir);
            if (again == null) M.Host.BootPath = "system/apps/solid.app";
            M.Reset();
            Frames(90);
            if (make && again == null) { Key(KeyN, Cmd); Frames(10); }
        }

        public void Dispose() { M.Dispose(); if (Directory.Exists(Dir)) Directory.Delete(Dir, true); }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        public void Set(string name, int value) => M.Bus.Write16(At(name), (ushort)value);
        public string Text(uint at) { var e = at; while (M.Bus.Read8(e) != 0) e++; return Encoding.UTF8.GetString(M.Bus.Ram, (int)at, (int)(e - at)); }
        public string Title => Text(At("title"));
        public string Said => Long("msg") is var at and not 0 ? Text((uint)at) : "";
        public (int Points, int Faces) Counts => (Long("ms_nv"), Long("ms_nf"));

        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(2); } Frames(8); }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Key(Return); Frames(30); }
        /// <summary>Seen from a side (1 the front, behind, the left, the right, above, 6 below), once it has turned there.</summary>
        public void Side(int n) { Type(n.ToString()); Frames(60); Assert.Equal(0, Word("going")); }

        /// <summary>Where the view is on the screen: its left, top, width and height.</summary>
        public (int X, int Y, int W, int H) View
        {
            get { var (top, left) = NovaOSTests.FrontOrigin(M); return (left, top + 30, Long("ms_vw"), Long("ms_vh")); }
        }
        /// <summary>The colour around a place of the view, from its middle: the mean of 8 × 8 pixels (the shades are of dots).</summary>
        public (int R, int G, int B) Around(int dx, int dy)
        {
            var (x, y, w, h) = View;
            int r = 0, g = 0, b = 0;
            for (var j = -4; j < 4; j++)
                for (var i = -4; i < 4; i++)
                {
                    var p = M.Screen[(y + h / 2 + dy + j) * M.Video.ScreenWidth + x + w / 2 + dx + i];
                    r += (int)(p >> 16 & 255); g += (int)(p >> 8 & 255); b += (int)(p & 255);
                }
            return (r / 64, g / 64, b / 64);
        }
        /// <summary>Which of the six colours that is, whatever the light on it; 0 the ground.</summary>
        public int Colour(int dx, int dy)
        {
            var (r, g, b) = Around(dx, dy);
            var most = Math.Max(r, Math.Max(g, b));
            if (Math.Abs(r - g) < 8 && b > r * 2 && b < 150) return 0;       // (the night: dark blue)
            int Gun(int v) => v > most * 0.55 ? 0xE0 : 0;
            return Gun(r) << 16 | Gun(g) << 8 | Gun(b);
        }
        /// <summary>The whole screen but the view and the line under it.</summary>
        public uint[] Outside()
        {
            var (x, y, w, h) = View;
            var all = M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
            for (var j = y; j < y + h + 16; j++) Array.Clear(all, j * M.Video.ScreenWidth + x, w);
            Array.Clear(all, 0, 20 * M.Video.ScreenWidth);                  // (the menu bar: its clock)
            return all;
        }
        /// <summary>How many of the view's pixels are not the night's.</summary>
        public int Drawn()
        {
            var (x, y, w, h) = View;
            var n = 0;
            for (var j = 0; j < h; j++)
                for (var i = 0; i < w; i++) { var p = M.Screen[(y + j) * M.Video.ScreenWidth + x + i]; if ((p >> 16 & 255) > 80 || (p >> 8 & 255) > 80) n++; }
            return n;
        }
    }

    private static byte[] N68m(int[] colours, params (string Name, (int X, int Y, int Z)[] Points, (int A, int B, int C, int Colour, int Edges)[] Faces)[] parts)
    {
        var o = new List<byte>();
        void W(int v) { o.Add((byte)(v >> 8)); o.Add((byte)v); }
        o.AddRange("N68M"u8.ToArray()); W(1); W(parts.Length); W(colours.Length); o.AddRange(new byte[22]);
        foreach (var c in colours) { W(c >> 16); W(c); }
        foreach (var (name, points, faces) in parts)
        {
            o.AddRange(Encoding.Latin1.GetBytes(name.PadRight(16, '\0')));
            W(points.Length); W(faces.Length); W(0); W(0);
            foreach (var (x, y, z) in points) { W(x); W(y); W(z); }
            foreach (var (a, b, c, colour, edges) in faces) { W(a); W(b); W(c); W(edges << 8 | colour); }
        }
        return o.ToArray();
    }

    /// <summary>A cube, each side a colour of its own: the front red, behind green, the left blue, the right yellow, above cyan, below magenta.</summary>
    private static byte[] Cube()
    {
        var p = Enumerable.Range(0, 8).Select(i => ((i & 1) * 4000 - 2000, (i >> 1 & 1) * 4000 - 2000, (i >> 2) * 4000 - 2000)).ToArray();
        int[][] sides = [[0, 1, 5, 4], [3, 2, 6, 7], [2, 0, 4, 6], [1, 3, 7, 5], [4, 5, 7, 6], [2, 3, 1, 0]];
        var faces = sides.SelectMany((s, n) => new[] { (s[0], s[1], s[2], n, 6), (s[0], s[2], s[3], n, 3) }).ToArray();
        return N68m([Red, Green, Blue, Yellow, Cyan, Magenta], ("Cube", p, faces));
    }

    [Fact]
    public void Without_a_file_it_shows_a_stone_and_opens_its_own_and_CAD_3Ds()
    {
        using var s = new Session();
        Assert.Equal((41, 78), s.Counts);
        Assert.Equal("Solid", s.Title);
        s.Open("ship");
        Assert.Equal(("ship.n68m", "", 8), (s.Title, s.Said, s.Long("ms_nobj")));
        s.Open("castle");                                       // .3D2: the walls' stones grey, the roofs orange, the grass green
        Assert.Equal(("castle.3D2", "", 8), (s.Title, s.Said, s.Long("ms_nobj")));
        var file = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "models", "castle.3D2"));
        int at = 256, points = 0, faces = 0;
        for (var n = BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(2)); n > 0; n--)
        {
            var np = BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at + 9));
            var nf = BinaryPrimitives.ReadUInt16BigEndian(file.AsSpan(at + 11 + np * 6));
            (points, faces, at) = (points + np, faces + nf, at + 13 + np * 6 + nf * 8);
        }
        Assert.Equal(file.Length, at);
        Assert.Equal((points, faces), s.Counts);
        // (the first app opened: its memory from NovaOS's from the start, not twice the same)
        var (mesh, ground) = (s.Long("ms_verts"), s.Long("ms_ground"));
        Assert.True(mesh + points * 6 <= s.Long("ms_z") || mesh >= ground + s.Long("ms_vw") * s.Long("ms_vh"), $"{mesh:x} {ground:x}");
        s.Side(5);
        var (r, g, b) = s.Around(0, -7);                        // from above: the keep's roof
        Assert.True(r > g && g > b, $"{r} {g} {b}");
        var grass = s.Around(-46, 0);
        Assert.True(grass.G > grass.R && grass.G > grass.B, $"{grass}");
    }

    [Fact]
    public void A_cube_shows_each_of_its_sides_from_there()
    {
        using var s = new Session(files: ("cube.n68m", Cube()));
        s.Open("cube");
        Assert.Equal((8, 12), s.Counts);
        foreach (var flat in new[] { 0, -1 })
        {
            s.Set("ms_flat", flat);
            foreach (var (side, colour) in new[] { (1, Red), (2, Green), (3, Blue), (4, Yellow), (5, Cyan), (6, Magenta) })
            {
                s.Side(side);
                Assert.Equal($"{side}: {colour:x6}", $"{side}: {s.Colour(0, 0):x6}");
                Assert.Equal(0, s.Colour(-110, 0));
            }
        }
        s.Set("ms_yaw", 450); s.Set("ms_pitch", 0); s.Key(0x4F); s.Key(0x50);   // from the corner between the left and the front
        Assert.Equal((Blue, Red), (s.Colour(-25, 0), s.Colour(25, 0)));
    }

    [Fact]
    public void What_is_nearer_hides_what_is_farther_also_where_two_go_through_each_other()
    {
        // two upright squares crossing in the middle, seen from the front: each has the half where it is in front of the other
        (int, int, int)[] p = [(-3000, -1000, -3000), (3000, 1000, -3000), (3000, 1000, 3000), (-3000, -1000, 3000),
                               (-3000, 1000, -3000), (3000, -1000, -3000), (3000, -1000, 3000), (-3000, 1000, 3000)];
        (int, int, int, int, int)[] f = [(0, 1, 2, 0, 6), (0, 2, 3, 0, 3), (4, 5, 6, 1, 6), (4, 6, 7, 1, 3)];
        using var s = new Session(files: ("cross.n68m", N68m([Red, Green], ("Cross", p, f))));
        s.Open("cross");
        s.Side(1);
        Assert.Equal((Red, Green), (s.Colour(-35, 0), s.Colour(35, 0)));
        s.Side(2);                                              // from behind: faces are seen from their outside only
        Assert.Equal((0, 0), (s.Colour(-35, 0), s.Colour(35, 0)));
    }

    [Fact]
    public void Its_lines_are_drawn_with_or_without_those_behind()
    {
        using var s = new Session(files: ("cube.n68m", Cube()));
        s.Open("cube");
        int With(int look) { s.Set("ms_look", look); s.Type("7"); s.Frames(30); return s.Drawn(); }
        var (solid, hidden, wire) = (With(0), With(2), With(3));
        Assert.True(solid > hidden * 3, $"{solid} {hidden}");
        Assert.True(wire > hidden * 1.15, $"{wire} {hidden}");   // (nine of the cube's twelve edges, then all, those behind dim)
        Assert.True(hidden > 200, $"{hidden}");
    }

    [Fact]
    public void A_file_that_is_damaged_or_something_else_is_said_and_what_was_there_stays()
    {
        var cube = Cube();
        var face = (byte[])cube.Clone(); face[^7] = 200;         // a face of a point there is not
        var many = (byte[])cube.Clone(); many[32 + 24 + 16] = 0xFF;
        var castle = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "models", "castle.3D2"));
        var none = (byte[])castle.Clone(); none[3] = 200;        // more objects than there are
        using var s = new Session(null, false, ("short.n68m", cube[..^3]), ("face.n68m", face), ("many.n68m", many), ("head.n68m", cube[..20]), ("empty.n68m", []),
            ("text.n68m", "Not an object at all, only words in a row"u8.ToArray()), ("cut.3d2", castle[..5000]), ("none.3d2", none));
        s.Open("ship");
        var before = s.Counts;
        foreach (var (name, says) in new[] { ("short", "Damaged"), ("face", "Damaged"), ("many", "Damaged"), ("head", ""), ("empty", ""), ("text", "Not an object"), ("cut", "Damaged"), ("none", "") })
        {
            s.Open(name);
            Assert.True(s.Said.Length > 0 && s.Said.StartsWith(says), $"{name}: {s.Said}");
            Assert.Equal(before, s.Counts);
            Assert.Equal("ship.n68m", s.Title);
        }
        s.Open("rings");
        Assert.Equal(("rings.n68m", ""), (s.Title, s.Said));
    }

    [Fact]
    public void However_near_it_is_nothing_is_drawn_outside_the_view()
    {
        using var s = new Session();
        foreach (var name in new[] { "castle", "rings" })
        {
            s.Open(name);
            s.Frames(5);
            var outside = s.Outside();
            foreach (var look in new[] { 0, 1, 3 })
            {
                s.Set("ms_look", look);
                foreach (var zoom in new[] { 300, 1200, 4096 })
                {
                    s.M.Bus.Write32(s.At("ms_zoom"), (uint)zoom);
                    for (var turn = 0; turn < 3600; turn += 450)
                    {
                        s.Set("ms_yaw", turn); s.Set("ms_pitch", turn / 4 - 400);
                        s.Key(0x4F); s.Frames(6);
                        if (look == 0 || turn == 0) s.Set("ms_look", look);
                    }
                }
            }
            s.Set("ms_look", 0); s.Type("0"); s.Frames(20);
            var now = s.Outside();
            Assert.Equal(-1, Enumerable.Range(0, now.Length).FirstOrDefault(i => now[i] != outside[i], -1));
            Assert.Equal("", s.Said);
        }
    }

    [Fact]
    public void Its_window_can_be_any_size_and_how_it_was_seen_is_kept()
    {
        var s = new Session();
        s.Open("goblet");
        var (w, h) = (s.Long("ms_vw"), s.Long("ms_vh"));
        var (top, left) = NovaOSTests.FrontOrigin(s.M);
        s.M.Input.MouseMove(left + 50, top - 10); s.Frames(3);  // the green button: as large as there is room for
        s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
        Assert.True(s.Long("ms_vw") > w && s.Long("ms_vh") > h);
        s.Side(4);
        s.Type("++"); s.Type("p");
        var seen = (s.Word("ms_yaw"), s.Word("ms_pitch"), s.Long("ms_zoom"), s.Word("ms_flat"), s.Counts);
        Assert.True(seen.Item3 > 256 && seen.Item4 != 0);
        Assert.True(s.M.Host.PressPower()); s.Frames(30);
        s.Key(Return); s.Frames(60);
        Assert.True(s.M.Host.PoweredOff);
        s.M.Dispose();                                          // (one machine at a time)
        using var t = new Session(s.Dir);
        Assert.Equal("goblet.n68m", t.Title);
        Assert.Equal(seen, (t.Word("ms_yaw"), t.Word("ms_pitch"), t.Long("ms_zoom"), t.Word("ms_flat"), t.Counts));
    }

    [Fact]
    public void An_object_double_clicked_in_NovaOS_opens_in_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-solid-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/solid.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "examples", "models", "castle.3D2"), Path.Combine(dir, "t.3D2"));
        using var s = new Session(dir);
        NovaOSTests.OpenSecondOf(s.M);
        s.Frames(40);
        Assert.Equal(("t.3D2", 8), (s.Title, s.Long("ms_nobj")));
    }

    [Fact]
    public void The_mouse_turns_it_and_it_turns_by_itself()
    {
        using var s = new Session();
        var (x, y, w, h) = s.View;
        void Drag(int dx, int dy, bool shift = false)
        {
            if (shift) s.M.Input.KeyDown(Shift);
            s.M.Input.MouseMove(x + w / 2, y + h / 2); s.Frames(3);
            s.M.Input.MouseButton(0, true); s.Frames(3);
            for (var i = 1; i <= 10; i++) { s.M.Input.MouseMove(x + w / 2 + dx * i / 10, y + h / 2 + dy * i / 10); s.Frames(2); }
            s.M.Input.MouseButton(0, false); s.Frames(5);
            if (shift) s.M.Input.KeyUp(Shift);
            s.Frames(40);                                       // (two presses nearer each other: a double-click)
        }
        var (yaw, pitch) = (s.Word("ms_yaw"), s.Word("ms_pitch"));
        Drag(60, 0);
        Assert.NotEqual(yaw, s.Word("ms_yaw")); Assert.Equal(pitch, s.Word("ms_pitch"));
        yaw = s.Word("ms_yaw");
        Drag(0, 40);
        Assert.Equal(yaw, s.Word("ms_yaw")); Assert.True(s.Word("ms_pitch") > pitch);
        pitch = s.Word("ms_pitch");
        Drag(50, 20, shift: true);                              // with Shift it is moved
        Assert.Equal((yaw, pitch), (s.Word("ms_yaw"), s.Word("ms_pitch")));
        Assert.True(s.Long("ms_panx") != 0 && s.Long("ms_pany") != 0);
        s.Type("0");
        Assert.Equal((0, 0, 256), (s.Long("ms_panx"), s.Long("ms_pany"), s.Long("ms_zoom")));
        s.M.Input.Wheel(2); s.Frames(10);
        Assert.NotEqual(256, s.Long("ms_zoom"));
        s.Type(" ");
        yaw = s.Word("ms_yaw"); s.Frames(30);
        Assert.NotEqual(yaw, s.Word("ms_yaw"));
        s.Type(" ");
        yaw = s.Word("ms_yaw"); s.Frames(30);
        Assert.Equal(yaw, s.Word("ms_yaw"));
    }
}
