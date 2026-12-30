using System.Buffers.Binary;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Draft (HD/system/apps/draft.s, draft_lines.i): drawings to scale, drawn with the mouse and with typed measures,
/// the pointer going to the grid and to the points of what is drawn, changed, taken back, saved and opened.</summary>
[Collection(nameof(CpuCollection))]
public partial class DraftTests
{
    private const int Cmd = 0xE3, Shift = 0xE1, Alt = 0xE2, Return = 0x28, Esc = 0x29, Backspace = 0x2A,
        KeyA = 0x04, KeyD = 0x07, KeyN = 0x11, KeyO = 0x12, KeyS = 0x16, KeyZ = 0x1D, Right = 0x4F, Up = 0x52;
    private const int Line = 1, Rect = 2, Circle = 3, Arc = 4, Measure = 5;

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
        var r = M68kAssembler.AssembleFile(Path.Combine(Root(), "HD", "system", "apps", "draft.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Symbols;
    });

    /// <summary>An item: its kind, its line, and its points in millimetres (a circle's radius after its centre).</summary>
    private sealed record Item(int Type, int Style, double X1, double Y1, double X2, double Y2 = 0, double X3 = 0, double Y3 = 0);

    private static byte[] File_(int sheet, int scale, double grid, params Item[] items)
    {
        var b = new byte[32 + 32 * items.Length];
        "N68D"u8.CopyTo(b);
        void W(int at, int v) => BinaryPrimitives.WriteInt16BigEndian(b.AsSpan(at), (short)v);
        void L(int at, double v) => BinaryPrimitives.WriteInt32BigEndian(b.AsSpan(at), (int)v);
        W(4, 1); W(6, sheet); W(8, scale); L(12, grid * 100); L(16, items.Length);
        for (var i = 0; i < items.Length; i++)
        {
            var (at, t) = (32 + 32 * i, items[i]);
            b[at] = (byte)t.Type; b[at + 1] = (byte)t.Style;
            foreach (var (n, v) in new[] { t.X1, t.Y1, t.X2, t.Y2, t.X3, t.Y3 }.Select((v, n) => (n, v))) L(at + 4 + n * 4, Math.Round(v * 100));
        }
        return b;
    }

    /// <summary>A file Draft has saved without the picture of the drawing at its end (HD/system/vector.s), which must be there.</summary>
    private static byte[] Drawing(byte[] file)
    {
        var end = 32 + 32 * BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(16)) + BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(20));
        var picture = end + 1 & ~1;
        Assert.Equal("N68V", Encoding.ASCII.GetString(file, picture, 4));
        Assert.Equal(file.Length, picture + BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(picture + 16)));
        return file[..end];
    }

    private static Item[] Items(ReadOnlySpan<byte> b)
    {
        var all = new List<Item>();
        for (; b.Length >= 32; b = b[32..])
        {
            var v = new double[6];
            for (var i = 0; i < 6; i++) v[i] = BinaryPrimitives.ReadInt32BigEndian(b[(4 + i * 4)..]) / 100.0;
            all.Add(new Item(b[0], b[1], v[0], v[1], v[2], v[3], v[4], v[5]));
        }
        return all.ToArray();
    }

    private sealed class Session : IDisposable
    {
        public readonly string Dir;
        public readonly Machine M = new();
        private uint _app;
        private readonly int _top, _left;

        /// <summary>NovaOS with Draft open, these files beside the examples; or, <paramref name="again"/>, started once more on a drive.</summary>
        public Session(string? again = null, params (string Name, byte[] Holds)[] files)
        {
            Dir = again ?? Path.Combine(Path.GetTempPath(), $"nova68-draft-{Guid.NewGuid():N}");
            if (again == null)
            {
                Directory.CreateDirectory(Path.Combine(Dir, "system", "apps"));
                Directory.CreateDirectory(Path.Combine(Dir, "examples", "drawings"));
                foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/draft.app" })
                    File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(Dir, "system", f));
                foreach (var f in Directory.GetFiles(Path.Combine(Root(), "HD", "examples", "drawings")))
                    File.Copy(f, Path.Combine(Dir, "examples", "drawings", Path.GetFileName(f)));
                Directory.CreateDirectory(Path.Combine(Dir, "system", "fonts"));
                foreach (var f in new[] { "sans", "sans_bold", "serif", "serif_bold" })
                    File.Copy(Path.Combine(Root(), "HD", "system", "fonts", f + ".n68o"), Path.Combine(Dir, "system", "fonts", f + ".n68o"));
                foreach (var (name, holds) in files) File.WriteAllBytes(Path.Combine(Dir, "examples", "drawings", name), holds);
            }
            M.Host.AppLoaded += (_, at) => _app = at;
            M.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
            M.LoadRom(SystemRom.Load());
            M.Host.Mount(Dir);
            if (again == null) M.Host.BootPath = "system/apps/draft.app";
            M.Reset();
            Frames(90);
            (_top, _left) = NovaOSTests.FrontOrigin(M);
        }

        public void Dispose() { M.Dispose(); if (Directory.Exists(Dir)) Directory.Delete(Dir, true); }
        public void Frames(int n) { for (var i = 0; i < n; i++) M.RunFrame(); }
        public uint At(string name) => _app + (uint)Symbols.Value[name];
        public int Long(string name) => (int)M.Bus.Read32(At(name));
        public int Word(string name) => (short)M.Bus.Read16(At(name));
        public double Double(string name) => BitConverter.Int64BitsToDouble((long)M.Bus.Read32(At(name)) << 32 | M.Bus.Read32(At(name) + 4));
        public string Text(uint at) { var e = at; while (M.Bus.Read8(e) != 0) e++; return Encoding.UTF8.GetString(M.Bus.Ram, (int)at, (int)(e - at)); }
        public string Title => Text(At("title"));
        public string Said => Long("msg") is var at and not 0 ? Text((uint)at) : "";
        public string Told => Text(At("told"));
        public Item[] Items => DraftTests.Items(M.Bus.Ram.AsSpan(Long("items"), Long("count") * 32));
        public int[] Chosen => Enumerable.Range(0, Long("count")).Where(i => M.Bus.Read16((uint)(Long("items") + i * 32 + 2)) != 0).ToArray();
        public (double X, double Y) Pointed => (Long("cur_x") / 100.0, Long("cur_y") / 100.0);

        public void Key(int code, params int[] held)
        {
            foreach (var k in held) M.Input.KeyDown(k);
            M.Input.KeyDown(code); Frames(2); M.Input.KeyUp(code); Frames(3);
            foreach (var k in held) M.Input.KeyUp(k);
            Frames(2);
        }
        public void Type(string text) { foreach (var ch in text) { M.Input.Text(ch.ToString()); Frames(2); } Frames(4); }
        public void Enter(string text) { Type(text); Key(Return); }
        public void Open(string name) { Key(KeyO, Cmd); Frames(10); Type(name); Frames(8); Key(Return); Frames(30); }

        /// <summary>Where a place on the drawing, in millimetres, is on the screen.</summary>
        public (int X, int Y) Pixel(double x, double y) =>
            (_left + (int)Math.Floor(Double("v_ox") + x * 100 * Double("v_scale")), _top + (int)Math.Floor(Double("v_oy") - y * 100 * Double("v_scale")));
        public void Move(double x, double y) { var (px, py) = Pixel(x, y); M.Input.MouseMove(px, py); Frames(4); }
        public void Press(double x, double y) { Move(x, y); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(30); }
        public void DoublePress(double x, double y)
        {
            Move(x, y);
            for (var i = 0; i < 2; i++) { M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(4); }
            Frames(26);
        }
        public void Drag(double x0, double y0, double x1, double y1)
        {
            Move(x0, y0); M.Input.MouseButton(0, true); Frames(3);
            for (var i = 1; i <= 8; i++) { var (px, py) = Pixel(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8); M.Input.MouseMove(px, py); Frames(2); }
            Move(x1, y1); M.Input.MouseButton(0, false); Frames(30);
        }
        /// <summary>A press in the window itself, off the drawing: its band, its tools.</summary>
        public void PressAt(int x, int y) { M.Input.MouseMove(_left + x, _top + y); Frames(3); M.Input.MouseButton(0, true); Frames(3); M.Input.MouseButton(0, false); Frames(20); }
        public int Colour(double x, double y, int dx = 0, int dy = 0) { var (px, py) = Pixel(x, y); return (int)(M.Screen[(py + dy) * M.Video.ScreenWidth + px + dx] & 0xFFFFFF); }
        public bool Dark(double x, double y) => Enumerable.Range(-1, 3).Any(d => (Colour(x, y, d) & 255) < 100 || (Colour(x, y, 0, d) & 255) < 100);
        /// <summary>The screen but the menu bar (its clock) and Draft's own contents.</summary>
        public uint[] Outside()
        {
            var all = M.Screen.AsSpan(0, M.Video.ScreenWidth * M.Video.ScreenHeight).ToArray();
            Array.Clear(all, 0, 20 * M.Video.ScreenWidth);
            for (var y = _top; y < _top + Long("win_h"); y++) Array.Clear(all, y * M.Video.ScreenWidth + _left, Long("win_w"));
            return all;
        }
    }

    [Fact]
    public void Lines_go_from_point_to_point_of_the_grid_and_as_long_as_is_typed()
    {
        using var s = new Session();
        Assert.Equal(("Draft", 0, 0), (s.Title, s.Long("count"), s.Word("tool")));
        s.Type("l");
        Assert.Equal(1, s.Word("tool"));
        s.Press(41, 58.5);                                      // (the grid is 10 mm)
        s.Press(101, 61);
        Assert.Equal([new Item(Line, 0, 40, 60, 100, 60)], s.Items);
        Assert.Equal("* Draft", s.Title);
        s.Move(100, 120);                                       // it goes on from there: so long, the way the pointer is
        Assert.Equal("60 mm  90°", s.Told);
        s.Enter("45.5");
        s.Enter("20,-5");                                       // so far along and up
        s.Enter("50<30");                                       // so long at an angle
        Assert.Equal([new Item(Line, 0, 100, 60, 100, 105.5), new Item(Line, 0, 100, 105.5, 120, 100.5),
                      new Item(Line, 0, 120, 100.5, 163.3, 125.5)], s.Items[1..]);
        s.Key(Esc);                                             // ends it, the tool still a line's; drawn with the button held: one alone
        Assert.Equal((1, 0), (s.Word("tool"), s.Word("n")));
        s.Drag(200, 20, 250, 40);
        Assert.Equal(new Item(Line, 0, 200, 20, 250, 40), s.Items[^1]);
        Assert.Equal(0, s.Word("n"));
        Assert.True(s.Dark(70, 60) && s.Dark(225, 30) && s.Dark(100, 80));
        Assert.False(s.Dark(70, 75));
        s.Key(Esc);
        Assert.Equal(0, s.Word("tool"));
        s.Enter("5");                                           // (nothing is begun: nothing)
        Assert.Equal(5, s.Long("count"));
    }

    [Fact]
    public void Shift_makes_them_straight_and_a_rectangle_square()
    {
        using var s = new Session();
        s.Type("lg");                                           // (off the grid)
        Assert.Equal(0, s.Word("to_grid"));
        s.Press(50, 50);
        var from = s.Items.Length == 0 ? (X: s.Long("pts") / 100.0, Y: (int)s.M.Bus.Read32(s.At("pts") + 4) / 100.0) : default;
        s.M.Input.KeyDown(Shift);
        s.Move(120, 58); Assert.Equal(from.Y, s.Pointed.Y);
        s.Move(55, 120); Assert.Equal(from.X, s.Pointed.X);
        s.Move(100, 95); Assert.Equal(s.Pointed.X - from.X, s.Pointed.Y - from.Y, 2);
        s.Key(Esc); s.Type("r");
        s.M.Input.KeyUp(Shift); s.Press(150, 50); s.M.Input.KeyDown(Shift);
        s.Press(190, 80);
        s.M.Input.KeyUp(Shift); s.Frames(3);
        var r = Assert.Single(s.Items);
        Assert.Equal((Rect, Math.Round(r.X2 - r.X1, 2)), (r.Type, Math.Round(r.Y2 - r.Y1, 2)));
    }

    [Fact]
    public void Rectangles_circles_and_arcs_with_the_mouse_or_typed()
    {
        using var s = new Session();
        s.Type("r"); s.Press(30, 30); s.Move(100, 80);
        Assert.Equal("70 × 50 mm", s.Told);
        s.Enter("120,80");
        s.Press(200, 180); s.Move(180, 150); s.Enter("25");     // towards the pointer, a square
        s.Type("c"); s.Press(90, 70); s.Move(120, 70);
        Assert.Equal("R 30 mm", s.Told);
        s.Press(120, 70);
        s.Press(90, 70); s.Enter("12.5");
        s.Type("a"); s.Press(150, 110); s.Press(150, 30); s.Move(190, 70);
        Assert.Equal("R 40 mm", s.Told);
        s.Press(190, 70);
        Assert.Equal([new Item(Rect, 0, 30, 30, 150, 110), new Item(Rect, 0, 200, 180, 175, 155), new Item(Circle, 0, 90, 70, 30),
                      new Item(Circle, 0, 90, 70, 12.5), new Item(Arc, 0, 150, 110, 150, 30, 190, 70)], s.Items);
        s.Key(Esc); s.Move(270, 190);
        foreach (var a in new[] { 0, 45, 90, 200, 333 })        // round, all of it
            Assert.True(s.Dark(90 + 30 * Math.Cos(a * Math.PI / 180), 70 + 30 * Math.Sin(a * Math.PI / 180)), $"{a}");
        foreach (var a in new[] { -80, -30, 10, 60 })           // the arc's half: to the right only
        {
            var (x, y) = (40 * Math.Cos(a * Math.PI / 180), 40 * Math.Sin(a * Math.PI / 180));
            Assert.True(s.Dark(150 + x, 70 + y), $"{a}");
        }
        Assert.False(s.Dark(150 - 40, 70));
    }

    [Fact]
    public void The_pointer_goes_to_ends_middles_centres_and_crossings()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10,
            new Item(Line, 0, 33.3, 41.7, 93.3, 101.7), new Item(Line, 0, 33.3, 101.7, 93.3, 41.7), new Item(Circle, 0, 177.7, 88.8, 23.4), new Item(Rect, 0, 121.1, 21.1, 161.1, 45.5))));
        s.Open("t");
        s.Type("l");
        foreach (var (x, y, kind) in new[] { (33.3, 41.7, 1), (93.3, 101.7, 1), (177.7, 88.8, 3), (201.1, 88.8, 5), (161.1, 45.5, 1), (141.1, 45.5, 2), (141.1, 33.3, 3) })
        {
            s.Move(x + 2, y - 2);
            Assert.Equal((x, y, kind), (s.Pointed.X, s.Pointed.Y, s.Word("sn_kind")));
        }
        s.Move(64, 72);                                         // both lines' middles, and where they cross
        Assert.Equal((63.3, 71.7), s.Pointed);
        s.Type("p");                                            // not to points: to the grid
        s.Move(35, 41);
        Assert.Equal((40, 40, 0), (s.Pointed.X, s.Pointed.Y, s.Word("sn_kind")));
    }

    [Fact]
    public void Where_two_lines_cross_off_their_middles()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Line, 0, 20, 23, 180, 23), new Item(Line, 0, 77, 10, 77, 140))));
        s.Open("t");
        s.Type("l"); s.Move(79, 25);
        Assert.Equal((77, 23, 4), (s.Pointed.X, s.Pointed.Y, s.Word("sn_kind")));
    }

    [Fact]
    public void A_measure_says_along_up_or_from_point_to_point_after_where_its_line_is()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Line, 0, 50, 50, 110, 130))));
        s.Open("t");
        s.Type("d");
        s.Press(50, 50); s.Press(110, 130);
        s.Move(80, 160); Assert.Equal("60 mm", s.Told);
        s.Move(150, 90); Assert.Equal("80 mm", s.Told);
        s.Move(70, 100); Assert.Equal("100 mm", s.Told);
        s.Press(80, 160);
        Assert.Equal(new Item(Measure, 0, 50, 50, 110, 130, 80, 160), s.Items[^1] with { Style = 0 });
        s.Key(Esc); s.Move(250, 190);
        Assert.True(s.Dark(50, 150) || (s.Colour(50, 140) & 0xFF0000) < 0x800000);  // its lines, blue
        s.Press(55, 160);                                       // chosen, it is told of; its second point dragged, it says another number
        Assert.Equal([1], s.Chosen);
        s.Drag(110, 130, 130, 130);
        Assert.Equal((130, 130), (s.Items[1].X2, s.Items[1].Y2));
    }

    [Fact]
    public void What_is_chosen_is_moved_doubled_taken_away_and_all_of_it_undone()
    {
        var start = new[] { new Item(Line, 0, 40, 40, 100, 40), new Item(Circle, 0, 150, 100, 20), new Item(Rect, 0, 200, 40, 240, 80) };
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, start)));
        s.Open("t");
        s.Press(70, 40);
        Assert.Equal([0], s.Chosen);
        s.Drag(70, 40, 90, 60);
        Assert.Equal(new Item(Line, 0, 60, 60, 120, 60), s.Items[0]);
        s.Drag(120, 60, 120, 90);                               // by its end
        Assert.Equal(new Item(Line, 0, 60, 60, 120, 90), s.Items[0]);
        s.Drag(120, 130, 260, 20);                              // a box round the circle and the rectangle
        Assert.Equal([1, 2], s.Chosen);
        s.M.Input.KeyDown(Shift); s.Press(200, 60); s.M.Input.KeyUp(Shift); s.Frames(3);
        Assert.Equal([1], s.Chosen);
        s.Key(Right); s.Key(Up);
        Assert.Equal(new Item(Circle, 0, 160, 110, 20), s.Items[1]);
        s.Drag(180, 110, 190, 110);                             // its radius
        Assert.Equal(30, s.Items[1].X2);
        s.Key(KeyD, Cmd);
        Assert.Equal((new Item(Circle, 0, 170, 100, 30), 4), (s.Items[3], s.Long("count")));
        Assert.Equal([3], s.Chosen);
        s.Key(Backspace);
        Assert.Equal(3, s.Long("count"));
        var done = s.Items;
        s.Key(KeyA, Cmd); Assert.Equal([0, 1, 2], s.Chosen);
        s.Key(Backspace); Assert.Empty(s.Items);
        s.Key(Backspace);                                       // (nothing more)
        for (var i = 0; i < 8; i++) s.Key(KeyZ, Cmd);
        Assert.Equal(start, s.Items);
        s.Key(KeyZ, Cmd);                                       // (no further back)
        Assert.Equal(start, s.Items);
        for (var i = 0; i < 7; i++) s.Key(KeyZ, Cmd, Shift);
        Assert.Equal(done, s.Items);
        s.Type("l"); s.Press(20, 20); s.Press(20, 30);          // something new: what was undone is gone
        s.Key(KeyZ, Cmd, Shift);
        Assert.Equal(4, s.Long("count"));
    }

    [Fact]
    public void What_is_dragged_can_be_taken_away_in_the_middle_of_it()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Line, 0, 40, 40, 100, 40))));
        s.Open("t");
        s.Move(70, 40); s.M.Input.MouseButton(0, true); s.Frames(3); s.Move(90, 80);
        s.Key(Backspace);
        s.M.Input.MouseButton(0, false); s.Frames(10);
        Assert.Empty(s.Items);
        s.Key(KeyZ, Cmd);
        Assert.Equal([new Item(Line, 0, 40, 40, 100, 40)], s.Items);
    }

    [Fact]
    public void More_changes_than_are_kept_leave_the_last_hundred()
    {
        using var s = new Session();
        s.Type("l"); s.Press(20, 20);
        for (var i = 0; i < 110; i++) s.Enter(i % 2 == 0 ? "1,0" : "0,1");
        Assert.Equal((110, 100), (s.Long("count"), s.Long("hist_n")));
        var all = s.Items;
        for (var i = 0; i < 105; i++) s.Key(KeyZ, Cmd);
        Assert.Equal(all[..11], s.Items);
        for (var i = 0; i < 99; i++) s.Key(KeyZ, Cmd, Shift);
        Assert.Equal(all, s.Items);
    }

    [Fact]
    public void Saved_and_opened_it_is_the_same_and_closing_asks()
    {
        var s = new Session();
        s.Type("r"); s.Press(30, 30); s.Enter("60,40");
        s.Key(Esc);
        s.Key(KeyS, Cmd); s.Frames(10);
        s.Key(KeyA, Cmd); s.Type("plate.n68d"); s.Frames(8); s.Key(Return); s.Frames(20);
        var path = Directory.GetFiles(s.Dir, "plate.n68d", SearchOption.AllDirectories).Single();
        Assert.Equal(File_(0, 1, 10, new Item(Rect, 0, 30, 30, 90, 70)), Drawing(File.ReadAllBytes(path)));
        Assert.Equal(("plate.n68d", "Saved"), (s.Title, s.Said));
        s.Press(60, 30); s.Key(Right);                          // changed: NovaOS starting again keeps it as it is
        Assert.Equal("* plate.n68d", s.Title);
        s.Key(KeyS, Cmd);
        Assert.Equal([new Item(Rect, 0, 40, 30, 100, 70)], Items(Drawing(File.ReadAllBytes(path))[32..]));
        s.Key(KeyN, Cmd);
        Assert.Equal(("Draft", 0), (s.Title, s.Long("count")));
        s.Open("shelf");
        Assert.Equal(("shelf.n68d", 28, 10), (s.Title, s.Long("count"), s.Word("den")));
        s.Dispose();
    }

    [Fact]
    public void A_drawing_without_a_file_is_there_again_when_NovaOS_starts_once_more()
    {
        var s = new Session();
        s.Type("c"); s.Press(100, 100); s.Enter("35");
        var had = s.Items;
        Assert.True(s.M.Host.PressPower()); s.Frames(30);
        s.Key(Return); s.Frames(60);
        Assert.True(s.M.Host.PoweredOff);
        s.M.Dispose();                                          // (one machine at a time)
        using var t = new Session(s.Dir);
        Assert.Equal(had, t.Items);
        Assert.Equal("* Draft", t.Title);
    }

    [Fact]
    public void A_file_that_is_damaged_or_something_else_is_said_and_the_drawing_stays()
    {
        var good = File_(0, 1, 10, new Item(Line, 0, 40, 40, 100, 40), new Item(Circle, 0, 150, 100, 20));
        byte[] With(int at, byte v) { var b = (byte[])good.Clone(); b[at] = v; return b; }
        using var s = new Session(null, ("a.n68d", good[..^1]), ("b.n68d", With(19, 9)), ("c.n68d", With(16, 0x7F)), ("d.n68d", With(32, 6)), ("e.n68d", With(33, 4)),
            ("f.n68d", With(36, 0x7F)), ("g.n68d", With(64 + 12, 0xFF)), ("h.n68d", With(7, 9)), ("i.n68d", With(9, 0)), ("j.n68d", []), ("k.n68d", "Only words, and no drawing at all in it"u8.ToArray()),
            ("l.n68d", With(5, 2)), ("m.n68d", good));
        s.Open("bracket");
        var before = s.Items;
        foreach (var name in "abcdefghijkl")
        {
            s.Open(name.ToString());
            Assert.Equal($"{name} That is not a drawing, or it is damaged", $"{name} {s.Said}");
            Assert.Equal(before, s.Items);
            Assert.Equal("bracket.n68d", s.Title);
        }
        s.Open("m");
        Assert.Equal(("m.n68d", "", 2), (s.Title, s.Said, s.Long("count")));
    }

    [Fact]
    public void Its_choices_change_the_lines_the_grid_the_scale_and_the_sheet()
    {
        using var s = new Session();
        s.Type("l");
        void Choose(int x, int row) { s.PressAt(x, 14); var (mx, my) = (x + 20, 14 + 10 + row * 17); s.PressAt(mx, my); }
        Choose(40, 2);                                          // dashed
        Assert.Equal(2, s.Word("style"));
        s.Press(20, 100); s.Press(220, 100); s.Key(Esc); s.Key(Esc);
        Assert.Equal(new Item(Line, 2, 20, 100, 220, 100), s.Items[0]);
        s.Move(150, 30);
        var wide = s.Pixel(215, 100).X - s.Pixel(25, 100).X;
        var dark = Enumerable.Range(0, wide).Select(x => Enumerable.Range(-1, 3).Min(d => s.Colour(25, 100, x, d) & 255) < 128).ToArray();
        var turns = Enumerable.Range(1, wide - 1).Count(i => dark[i] != dark[i - 1]);
        Assert.InRange(turns, 24, 60);                          // (a dash and a gap: at least six pixels)
        s.Press(21.5, 100); Choose(40, 0);                      // what is chosen becomes thick
        Assert.Equal(0, s.Items[0].Style);
        s.Key(Esc);
        Choose(220, 3);                                         // 1:10: the sheet holds ten times as much, the grid suits it
        Assert.Equal((10, 100 * 100), (s.Word("den"), s.Long("grid")));
        s.Move(2900, 100);
        Assert.InRange(s.Pointed.X, 2880, 2920);
        Choose(140, 4);
        Assert.Equal(10 * 100, s.Long("grid"));
        Choose(300, 1);                                         // A4 upright
        Assert.Equal(1, s.Word("sheet"));
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal((0, 1), (s.Word("sheet"), s.Word("den")));
    }

    [Fact]
    public void Closer_the_place_under_the_pointer_stays_and_nothing_is_drawn_outside()
    {
        using var s = new Session();
        s.Open("bracket");
        var outside = s.Outside();
        var whole = s.Double("v_scale");
        s.Move(220, 95);
        (double, double) There() => (Math.Round((s.Long("at_x") - s.Double("v_ox")) / s.Double("v_scale")), Math.Round((s.Double("v_oy") - s.Long("at_y")) / s.Double("v_scale")));
        var at = There();
        for (var i = 0; i < 40; i++)
        {
            s.M.Input.Wheel(1); s.Frames(3);
            Assert.Equal(at, There());
            if (i % 8 == 0) Assert.Equal(outside, s.Outside());
        }
        Assert.True(s.Double("v_scale") > whole * 40);
        for (var i = 0; i < 80; i++) { s.M.Input.Wheel(-1); s.Frames(2); }
        Assert.True(s.Double("v_scale") < whole / 10);
        Assert.Equal(outside, s.Outside());
        s.Type("f");
        Assert.Equal(whole, s.Double("v_scale"));
        s.M.Input.KeyDown(Alt); var ox = s.Double("v_ox"); s.Drag(100, 150, 60, 150); s.M.Input.KeyUp(Alt); s.Frames(3);
        Assert.True(s.Double("v_ox") < ox - 20);                // with Alt the sheet is moved
        Assert.Equal(24, s.Long("count"));
        Assert.Equal(outside, s.Outside());
    }

    [Fact]
    public void Its_window_can_be_any_size()
    {
        using var s = new Session();
        s.Open("shelf");
        var scale = s.Double("v_scale");
        var (top, left) = NovaOSTests.FrontOrigin(s.M);
        s.M.Input.MouseMove(left + 50, top - 10); s.Frames(3);  // the green button: as large as there is room for
        s.M.Input.MouseButton(0, true); s.Frames(3); s.M.Input.MouseButton(0, false); s.Frames(20);
        Assert.True(s.Double("v_scale") > scale);               // the sheet still whole, larger
        Assert.Equal(s.Long("win_w"), s.Long("pic_w"));
    }

    [Fact]
    public void A_drawing_double_clicked_in_NovaOS_opens_in_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-draft-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin", "apps/draft.app" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "examples", "drawings", "bracket.n68d"), Path.Combine(dir, "t.n68d"));
        using var s = new Session(dir);
        NovaOSTests.OpenSecondOf(s.M);
        s.Frames(40);
        Assert.Equal(("t.n68d", 24), (s.Title, s.Long("count")));
    }
}
