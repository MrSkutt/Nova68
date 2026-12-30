using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Draft and other CAD programs: a DXF opened (draft_dxf.i) and a drawing saved as one (draft_dxfout.i).</summary>
public partial class DraftTests
{
    private const int SaveDxf = 26, GridMenu = 40;

    /// <summary>A DXF: these entities ("LINE 8 Walls 10 0 …": a kind, then codes and values), with a unit, tables and blocks.</summary>
    private static byte[] Dxf(string entities, int units = 4, string tables = "", string blocks = "", string end = "\n")
    {
        static string Pairs(string all) => string.Concat(all.Split('\n', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Select(line =>
        {
            var w = line.Split(' ');
            var b = new StringBuilder($"0\n{w[0]}\n");
            for (var i = 1; i + 1 < w.Length; i += 2) b.Append($"{w[i],3}\n{w[i + 1].Replace('_', ' ')}\n");
            return b.ToString();
        }));
        var text = $"999\nmade by a test\n0\nSECTION\n2\nHEADER\n9\n$ACADVER\n1\nAC1015\n9\n$INSUNITS\n70\n{units}\n0\nENDSEC\n" +
                   $"0\nSECTION\n2\nTABLES\n0\nTABLE\n2\nLAYER\n{Pairs(tables)}0\nENDTAB\n0\nENDSEC\n0\nSECTION\n2\nBLOCKS\n{Pairs(blocks)}0\nENDSEC\n" +
                   $"0\nSECTION\n2\nENTITIES\n{Pairs(entities)}0\nENDSEC\n0\nEOF\n";
        return Encoding.UTF8.GetBytes(text.Replace("\n", end));
    }

    private static Session Opened(byte[] dxf) { var s = new Session(files: ("t.dxf", dxf)); s.Open("t.dxf"); return s; }

    private static string Layer(Session s, int n) => s.Text(s.At("layer_names") + (uint)n * 18);

    /// <summary>The pairs of a DXF, and its entities, each with the values of its codes.</summary>
    private static List<(string Kind, ILookup<int, string> Has)> Entities(string file)
    {
        var lines = File.ReadAllText(file).Split("\r\n");
        var pairs = Enumerable.Range(0, lines.Length / 2).Select(i => (Code: int.Parse(lines[2 * i]), Value: lines[2 * i + 1])).ToList();
        Assert.Equal((0, "EOF"), pairs[^1]);
        var from = pairs.FindIndex(p => p is (2, "ENTITIES")) + 1;
        var all = new List<(string, ILookup<int, string>)>();
        while (pairs[from] is not (0, "ENDSEC"))
        {
            var to = pairs.FindIndex(from + 1, p => p.Code == 0);
            all.Add((pairs[from].Value, pairs[(from + 1)..to].ToLookup(p => p.Code, p => p.Value)));
            from = to;
        }
        return all;
    }

    [Theory]
    [InlineData("\n")]
    [InlineData("\r\n")]
    [InlineData("\r")]
    public void A_DXF_is_opened_with_its_lines_circles_arcs_and_texts(string end)
    {
        using var s = Opened(Dxf("""
            LINE 8 0 10 20 20 30 11 120.5 21 30
            CIRCLE 8 0 10 150 20 100 40 25.25
            ARC 8 0 10 60 20 100 40 20 50 0 51 180
            LWPOLYLINE 8 0 90 4 70 1 10 200 20 20 10 260 20 20 10 260 20 60 10 200 20 60
            LWPOLYLINE 8 0 90 3 70 0 10 200 20 80 42 1 10 220 20 80 10 220 20 95.5
            TEXT 8 0 10 30 20 150 40 5 1 Hello,_there 50 30
            """, end: end));
        Assert.Equal(("t", 7, "7 lines and shapes"), (s.Title, s.Long("count"), s.Said));
        Assert.Equal((0, 1), (s.Word("sheet"), s.Word("den")));
        Assert.Equal([new Item(Line, 0, 20, 30, 120.5, 30), new Item(Circle, 0, 150, 100, 25.25), new Item(Arc, 0, 80, 100, 40, 100, 60, 120),
                      new Item(Rect, 0, 200, 20, 260, 60), new Item(Arc, 0, 200, 80, 220, 80, 210, 70), new Item(Line, 0, 220, 80, 220, 95.5)], s.Items[..6]);
        var (letters, x, y, size, angle, _, font) = Letters(s, 6);
        Assert.Equal(("Hello, there", 30.0, 150.0, 30.0), (letters, x, y, angle));
        Assert.InRange(size, 18, 21);                           // (capitals 5 mm high)
        Assert.StartsWith("Sans", font, StringComparison.OrdinalIgnoreCase);
        Assert.True(s.Dark(70, 30) && s.Dark(230, 20) && s.Dark(60, 120));
        s.Key(KeyZ, Cmd);                                       // (nothing before it to go back to)
        Assert.Equal(7, s.Long("count"));
    }

    [Theory]
    [InlineData(1, 25.4)]                                       // inches, feet, centimetres, metres
    [InlineData(2, 304.8)]
    [InlineData(5, 10)]
    [InlineData(6, 1000)]
    public void Its_measures_are_in_the_files_unit(int unit, double mm)
    {
        using var s = Opened(Dxf("LINE 10 0.5 20 1 11 2.5 21 1", units: unit));
        var line = Assert.Single(s.Items);
        Assert.Equal(2 * mm, line.X2 - line.X1, 2);
        Assert.Equal(line.Y1, line.Y2);
    }

    [Fact]
    public void Its_sheet_and_scale_are_those_it_has_room_on()
    {
        foreach (var (wide, high, sheet, scale) in new[] { (250, 150, 0, 1), (150, 250, 1, 1), (380, 250, 2, 1), (2500, 1500, 0, 10), (9000, 7000, 0, 50), (300000, 200000, 2, 1000) })
        {
            using var s = Opened(Dxf(FormattableString.Invariant($"LINE 10 5000000 20 -3000000 11 {5000000 + wide} 21 {-3000000 + high}")));    // (far from its middle: moved on to the sheet)
            Assert.Equal((sheet, scale), (s.Word("sheet"), s.Word("den")));
            var line = Assert.Single(s.Items);
            Assert.Equal((wide, high), (Math.Round(line.X2 - line.X1, 2), Math.Round(line.Y2 - line.Y1, 2)));
            Assert.True(line.X1 > 0 && line.Y1 > 0 && line.X2 < 420 * scale && line.Y2 < 420 * scale);
        }
    }

    [Fact]
    public void One_over_two_kilometres_across_is_made_smaller()
    {
        using var s = Opened(Dxf("LINE 10 0 20 0 11 30000 21 0", units: 6));
        Assert.Equal("1 lines and shapes, 100 times smaller (it is over two kilometres across)", s.Said);
        var line = Assert.Single(s.Items);
        Assert.Equal(300_000, line.X2 - line.X1, 2);
        Assert.Equal(1000, s.Word("den"));
    }

    [Fact]
    public void Its_layers_come_along_by_their_names_and_colours()
    {
        using var s = Opened(Dxf("""
            LINE 8 Walls 10 0 20 0 11 100 21 0
            LINE 8 Water 10 0 20 10 11 100 21 10
            LINE 8 Off 10 0 20 20 11 100 21 20
            LINE 8 Walls 10 0 20 30 11 100 21 30 6 DASHED
            """, tables: """
            LAYER 2 Walls 70 0 62 7 6 CONTINUOUS
            LAYER 2 Water 70 0 62 5 6 CONTINUOUS
            LAYER 2 Off 70 0 62 -1 6 CONTINUOUS
            LAYER 2 Nothing 70 0 62 3 6 CONTINUOUS
            """));
        Assert.Equal(4, s.Long("count"));
        var on = Enumerable.Range(0, 4).Select(i => More(s, i).Layer).ToArray();
        Assert.Equal(["Walls", "Water", "Off", "Walls"], on.Select(n => Layer(s, n)));
        Assert.Equal((0, 2, 1), (on[0], on[1], on[2]));                              // black, blue and red are those
        Assert.Equal(2, s.Items[3].Style);
        Assert.Equal((0, 1), ((int)s.M.Bus.Read16(s.At("layer_flags")), (int)s.M.Bus.Read16(s.At("layer_flags") + 2)));    // turned off there: hidden here
        Assert.DoesNotContain("Nothing", Enumerable.Range(0, 8).Select(n => Layer(s, n)));
    }

    [Fact]
    public void Blocks_are_put_in_turned_stretched_mirrored_and_in_each_other()
    {
        using var s = Opened(Dxf("""
            INSERT 2 L 10 50 20 50 41 2 42 2 50 90
            INSERT 2 L 10 150 20 50 41 -1 42 1
            INSERT 2 TWO 10 100 20 120 70 2 71 1 44 60
            """, blocks: """
            BLOCK 2 L 70 0 10 10 20 0
            LINE 10 10 20 0 11 30 21 0
            ENDBLK
            BLOCK 2 TWO 70 0 10 0 20 0
            INSERT 2 L 10 0 20 0
            CIRCLE 10 0 20 0 40 5
            ENDBLK
            """));
        Assert.Equal([new Item(Line, 0, 50, 50, 50, 90), new Item(Line, 0, 150, 50, 130, 50), new Item(Line, 0, 100, 120, 120, 120),
                      new Item(Circle, 0, 100, 120, 5), new Item(Line, 0, 160, 120, 180, 120), new Item(Circle, 0, 160, 120, 5)], s.Items);
        Assert.Equal(0, Group(s, 0));                           // (one line needs no group)
        Assert.NotEqual(0, Group(s, 2)); Assert.Equal(Group(s, 2), Group(s, 3));
    }

    [Fact]
    public void Ellipses_and_splines_become_short_lines_that_follow_them()
    {
        using var s = Opened(Dxf("""
            ELLIPSE 10 100 20 100 11 60 21 0 40 0.5 41 0 42 6.283185307
            SPLINE 70 8 71 3 72 8 73 4 40 0 40 0 40 0 40 0 40 1 40 1 40 1 40 1 10 200 20 50 10 200 20 90 10 240 20 90 10 240 20 50
            """));
        var round = s.Items.Where(i => i.X1 < 180).ToArray();
        Assert.InRange(round.Length, 16, 200);
        foreach (var i in round) Assert.Equal(1, Math.Pow((i.X1 - 100) / 60, 2) + Math.Pow((i.Y1 - 100) / 30, 2), 2);
        var curve = s.Items.Where(i => i.X1 >= 180).ToArray();
        Assert.Equal((200, 50, 240, 50), (curve[0].X1, curve[0].Y1, curve[^1].X2, curve[^1].Y2));
        Assert.Contains(curve, i => Math.Abs(i.X2 - 220) < 0.02 && Math.Abs(i.Y2 - 80) < 0.02);     // its middle
        for (var i = 1; i < curve.Length; i++) Assert.Equal((curve[i - 1].X2, curve[i - 1].Y2), (curve[i].X1, curve[i].Y1));
    }

    [Theory]
    [InlineData("0", "90", 0.0, 90.0)]
    [InlineData("270", "0", 270.0, 360.0)]
    [InlineData("-90", "450", -90.0, 90.0)]                       // (over more than one turn: what is left of it)
    [InlineData("99999999999999999999999999", "0", null, null)] // (this one kept Draft at it for ever)
    public void An_arcs_angles_may_be_any(string from, string to, double? start, double? end)
    {
        using var s = Opened(Dxf($"ARC 10 100 20 100 40 50 50 {from} 51 {to}"));
        var arc = Assert.Single(s.Items);
        if (start == null) return;
        Assert.Equal(Arc, arc.Type);
        Assert.Equal((Math.Round(100 + 50 * Math.Cos(start.Value * Math.PI / 180), 1), Math.Round(100 + 50 * Math.Sin(start.Value * Math.PI / 180), 1),
                      Math.Round(100 + 50 * Math.Cos(end!.Value * Math.PI / 180), 1), Math.Round(100 + 50 * Math.Sin(end.Value * Math.PI / 180), 1)),
                     (Math.Round(arc.X1, 1), Math.Round(arc.Y1, 1), Math.Round(arc.X2, 1), Math.Round(arc.Y2, 1)));
    }

    [Fact]
    public void What_Draft_has_not_is_left_out_and_said()
    {
        using var s = Opened(Dxf("""
            LINE 10 0 20 0 11 100 21 0
            HATCH 10 0 20 0
            MESH 10 0 20 0
            POINT 10 5 20 5
            LINE 67 1 10 0 20 0 11 999999 21 0
            """));
        Assert.Equal("1 lines and shapes. Left out: 2 of kinds Draft does not have", s.Said);
        Assert.Equal((1, 1), (s.Long("count"), s.Word("den")));                     // (what is on a paper of its own is not the drawing)
    }

    [Fact]
    public void One_that_cannot_be_read_says_why_and_leaves_the_drawing()
    {
        using var s = new Session(files: [("letter.dxf", "Dear Sir,\nthis is a letter\n"u8.ToArray()), ("binary.dxf", "AutoCAD Binary DXF\r\n\x1a\0"u8.ToArray()),
                                          ("nothing.dxf", Dxf("")), ("cut.dxf", Dxf("LINE 10 0 20 0 11 100 21 0")[..^40]), ("empty.dxf", [])]);
        s.Open("bracket");
        var before = s.Items;
        foreach (var (name, says) in new[] { ("letter", "That is not a DXF as text, or it is damaged"), ("binary", "That DXF is a binary one: save it as text (ASCII) in the program it is from"),
                                             ("nothing", "There is nothing in it that Draft can draw"), ("empty", "That is not a DXF as text, or it is damaged") })
        {
            s.Open(name + ".dxf");
            Assert.Equal((says, "bracket.n68d"), (s.Said, s.Title));
            Assert.Equal(before, s.Items);
        }
    }

    [Fact]
    public void It_is_saved_as_a_drawing_of_its_own_and_the_DXF_left_as_it_is()
    {
        var file = Dxf("LINE 10 20 20 20 11 100 21 20");
        using var s = Opened(file);
        s.Key(KeyS, Cmd); s.Frames(20); s.Key(Return); s.Frames(30);                // the name offered is the DXF's
        var saved = Path.Combine(s.Dir, "examples", "drawings", "t.n68d");
        Assert.Equal([new Item(Line, 0, 20, 20, 100, 20)], Items(Drawing(File.ReadAllBytes(saved)).AsSpan(32, 32)));
        Assert.Equal(file, File.ReadAllBytes(Path.ChangeExtension(saved, "dxf")));
        Assert.Equal("t.n68d", s.Title);
    }

    [Fact]
    public void A_drawing_saved_as_a_DXF_has_all_of_it_and_opens_the_same()
    {
        using var s = new Session(files: ("mine.n68d", File_(2, 10, 50,
            new Item(Line, 0, 100, 100, 900, 100), new Item(Line, 2, 100, 200, 900, 250.5), new Item(Line, 3, 100, 300, 900, 300), new Item(Line, 1, 100, 350, 900, 350),
            new Item(Rect, 0, 1000, 100, 1500, 400), new Item(Circle, 0, 2000, 500, 300.5), new Item(Arc, 0, 2600, 500, 2400, 500, 2500, 600),
            new Item(Measure, 0, 1000, 100, 1500, 100, 1250, -100))));
        s.Open("mine");
        s.Type("t"); s.Press(300, 1500); s.Type("Åäö & 5 mm"); s.Key(Return); s.Key(Esc); s.Key(Esc);
        var before = s.Items;
        Choose(s, SaveDxf); s.Frames(20); s.Key(Return); s.Frames(40);
        Assert.Equal("Saved as a DXF: measures and arrows as lines and texts", s.Said);
        Assert.Equal("* mine.n68d", s.Title);                                            // (the drawing itself is not saved by that)
        var file = Path.Combine(s.Dir, "examples", "drawings", "mine.dxf");
        var all = Entities(file);
        Assert.Equal(["LINE", "LINE", "LINE", "LINE"], all.Take(4).Select(e => e.Kind));
        Assert.Equal((100, 100, 900, 100), (Value(all[0], 10), Value(all[0], 20), Value(all[0], 11), Value(all[0], 21)));
        Assert.Contains(all, e => e.Kind == "CIRCLE" && Value(e, 40) == 300.5);
        Assert.Contains(all, e => e.Kind == "TEXT" && e.Has[1].Single().EndsWith("& 5 mm", StringComparison.Ordinal));
        Assert.Contains(all, e => e.Kind == "TEXT" && e.Has[1].Single() == "500");  // the measure's number
        Assert.Contains("$DWGCODEPAGE\r\n3\r\nANSI_1252\r\n", Encoding.Latin1.GetString(File.ReadAllBytes(file)));
        Assert.Contains("\r\nÅäö & 5 mm\r\n", Encoding.Latin1.GetString(File.ReadAllBytes(file)));      // (release 12 knows no UTF-8)

        s.Key(KeyS, Cmd); s.Frames(30); Assert.Equal("mine.n68d", s.Title);
        s.Open("mine.dxf");
        Assert.Equal("mine", s.Title);
        var after = s.Items;
        Assert.Equal(before[..7], after[..7]);
        var text = Enumerable.Range(0, after.Length).Where(i => after[i].Type == Text).Select(i => Letters(s, i)).ToArray();
        Assert.Contains(text, t => t.Letters == "Åäö & 5 mm" && (t.X, t.Y) == (before[8].X1, before[8].Y1));
        Assert.Contains(text, t => t.Letters == "500");
        Assert.Equal((2, 10), (s.Word("sheet"), s.Word("den")));

        static double Value((string Kind, ILookup<int, string> Has) e, int code) => double.Parse(e.Has[code].Single(), System.Globalization.CultureInfo.InvariantCulture);
    }

    [Fact]
    public void The_example_house_is_opened_whole()
    {
        using var s = new Session();
        s.Open("house.dxf");
        Assert.Equal(("house", "152 lines and shapes"), (s.Title, s.Said));
        Assert.Equal((0, 50), (s.Word("sheet"), s.Word("den")));
        Assert.Equal(["Walls", "Doors", "Windows", "Words", "Roof", "Bath", "Furniture"], new[] { 0, 1, 2, 3, 4, 6, 7 }.Select(n => Layer(s, n)));
        var walls = s.Items.Where((_, i) => More(s, i).Layer == 0).ToArray();
        Assert.Equal((8400, 6400), (walls.Max(w => Math.Max(w.X1, w.X2)) - walls.Min(w => Math.Min(w.X1, w.X2)), walls.Max(w => Math.Max(w.Y1, w.Y2)) - walls.Min(w => Math.Min(w.Y1, w.Y2))));
        var texts = Enumerable.Range(0, s.Long("count")).Where(i => s.Items[i].Type == Text).Select(i => Letters(s, i).Letters).ToArray();
        Assert.Equal(["Living room", "Bedroom", "Bath", "28.8 m²", "10.5 m²", "7.8 m²", "8.40 m", "6.40 m"], texts);
    }

    [Fact]
    public void Large_drawings_have_room_and_their_rulers_are_in_metres()
    {
        var many = string.Join("\n", Enumerable.Range(0, 16100).Select(i => $"LINE 10 {i % 200} 20 {i / 200} 11 {i % 200}.5 21 {i / 200}"));
        using var s = Opened(Dxf(many, units: 6));
        s.Frames(400);
        Assert.Equal("16000 lines and shapes. Left out: 100 there was no room for (16000 at most)", s.Said);
        Assert.Equal((16000, 500, 500_000), (s.Long("count"), s.Word("den"), s.Long("grid")));
        s.Key(KeyS, Cmd); s.Frames(20); s.Key(Return); s.Frames(60);
        s.Open("bracket"); Assert.InRange(s.Long("count"), 1, 200);
        s.Open("t.n68d"); s.Frames(60); Assert.Equal(("t.n68d", 16000), (s.Title, s.Long("count")));
    }
}
