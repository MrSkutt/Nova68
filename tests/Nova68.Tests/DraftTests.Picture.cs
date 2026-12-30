using System.Buffers.Binary;
using System.Text;
using VP = Nova68.Tests.VectorPicture;

namespace Nova68.Tests;

/// <summary>Draft's drawings as pictures (HD/system/apps/draft_picture.i, HD/system/vector.s): the one every file saved has at
/// its end, and what is copied, for Draft itself and for the programs that show one.</summary>
public partial class DraftTests
{
    private const int KeyC = 0x06, KeyV = 0x19, KeyX = 0x1B;

    private static byte[] Scrap(Session s, string kind) => File.ReadAllBytes(Path.Combine(s.Dir, "system", "scrap." + kind));

    [Fact]
    public void A_drawing_saved_has_its_picture_after_it_as_large_as_it_is_on_paper()
    {
        // 1:10: a rectangle 1200 by 600 mm is 120 by 60 on paper; a circle within it, dashed, and a thin line
        using var s = new Session(files: ("t.n68d", File_(0, 10, 100, new Item(Rect, 0, 400, 400, 1600, 1000), new Item(Circle, 2, 1000, 700, 200),
            new Item(Line, Thin, 400, 400, 1600, 1000))));
        s.Open("t"); s.Key(KeyS, Cmd); s.Frames(40);
        var p = VP.Of(File.ReadAllBytes(Path.Combine(s.Dir, "examples", "drawings", "t.n68d")));
        Assert.Equal((1, 0u), (p.Unit, p.Stamp));
        Assert.InRange(p.W, 12150, 12155); Assert.InRange(p.H, 6150, 6155);             // (half a millimetre free round it, and half its line)
        Assert.Equal(new uint[] { 0, 0xCC0000, 0x0033BF, 0x009940, 0xCC6600, 0x993399, 0x009980, 0x666666 }, p.Inks);
        Assert.All(p.Records, r => Assert.Equal((VP.Line, 0), (r.Kind, r.Ink)));

        var all = p.Records.SelectMany(r => r.Points).ToArray();
        Assert.Equal((75, 75), (all.Min(q => q.X), all.Min(q => q.Y)));
        Assert.InRange(all.Max(q => q.X), 12073, 12077); Assert.InRange(all.Max(q => q.Y), 6073, 6077);
        var wide = p.Records.Select(r => r.Wide).Distinct().OrderBy(w => w).ToArray();
        Assert.Equal(2, wide.Length);                                                   // thick, and half as wide
        var thin = Assert.Single(p.Records, r => r.Wide == wide[0] && r.Points.Length == 2 && Math.Abs(r.Points[0].X - r.Points[1].X) > 5000);
        Assert.Equal((75, 12075), (thin.Points.Min(q => q.X), thin.Points.Max(q => q.X)));
        Assert.True(p.Records.Count > 20);                                              // (the circle's dashes, each a line)
    }

    [Fact]
    public void A_hidden_layer_and_an_empty_sheet_are_not_in_the_picture_and_letters_are()
    {
        using var s = new Session();
        s.Type("r"); s.Press(30, 30); s.Enter("60,40"); s.Key(Esc);
        s.Type("t"); s.Press(120, 60); s.Type("Hoi"); s.Key(Return); s.Key(Esc);
        s.M.Host.Clipboard = "old words"u8.ToArray();
        s.Key(KeyC, Cmd); s.Frames(40);
        Assert.Empty(s.M.Host.Clipboard);                                               // (what is pasted now is the picture, not words copied before)
        var p = VP.Of(Scrap(s, "n68d"));
        Assert.Equal(3, p.Records.Count(r => r.Kind == VP.Fill));                       // H, o and i
        Assert.True(p.Records.Where(r => r.Kind == VP.Edge).Sum(r => r.Points.Length) > 12);
        Choose(s, LayerItem + 3); s.Type("l"); s.Press(200, 100); s.Press(240, 100); s.Key(Esc); s.Key(Esc);
        s.Key(KeyC, Cmd); s.Frames(40);
        Assert.Contains(VP.Of(Scrap(s, "n68d")).Records, r => r.Ink == 3);              // (a line on the fourth layer, in its colour)
        Choose(s, Hide); s.Key(KeyC, Cmd); s.Frames(40);
        Assert.DoesNotContain(VP.Of(Scrap(s, "n68d")).Records, r => r.Ink == 3);
        Choose(s, ShowAll);
        s.Key(Esc); s.Key(KeyA, Cmd); s.Key(Backspace); s.Frames(10);
        s.Key(KeyC, Cmd); s.Frames(10);
        Assert.Equal("There is nothing to copy", s.Said);
        s.Key(KeyS, Cmd); s.Frames(10); s.Type("empty.n68d"); s.Frames(8); s.Key(Return); s.Frames(20);
        var path = Directory.GetFiles(s.Dir, "empty.n68d", SearchOption.AllDirectories).Single();
        Assert.Equal(32, new FileInfo(path).Length);                                    // nothing drawn: no picture
    }

    [Fact]
    public void Copied_and_pasted_it_is_a_step_beside_with_its_letters_hatching_and_layers()
    {
        using var s = new Session();
        s.Open("cabin");
        var (n, items) = (s.Long("count"), s.Items);
        s.Key(KeyA, Cmd); s.Key(KeyC, Cmd); s.Frames(60);
        Assert.Equal("Copied: paste it here, or in Folio, Show, Write or Paint", s.Said);
        Assert.Equal(items, s.Items);
        s.Key(KeyV, Cmd); s.Frames(40);
        Assert.Equal((2 * n, n), (s.Long("count"), s.Chosen.Length));
        Assert.Equal(Enumerable.Range(n, n), s.Chosen);
        var grid = s.Long("grid") / 100.0;
        for (var i = 0; i < n; i++)
        {
            var (a, b) = (s.Items[i], s.Items[n + i]);
            Assert.Equal((a.Type, a.Style, a.X1 + grid, a.Y1 - grid), (b.Type, b.Style, Math.Round(b.X1, 2), Math.Round(b.Y1, 2)));
            Assert.Equal((More(s, i).Layer, More(s, i).Pattern), (More(s, n + i).Layer, More(s, n + i).Pattern));
            if (a.Type == Text) Assert.Equal((Letters(s, i).Letters, Letters(s, i).Font), (Letters(s, n + i).Letters, Letters(s, n + i).Font));
        }
        s.Key(KeyV, Cmd); s.Frames(40);                                                 // again: another step
        Assert.Equal(items[0].X1 + 2 * grid, s.Items[2 * n].X1, 2);
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal(items, s.Items);
        s.Key(KeyS, Cmd); s.Frames(40); s.Key(KeyN, Cmd); s.Frames(30);                 // and in another drawing
        s.Key(KeyV, Cmd); s.Frames(40);
        Assert.Equal((n, n), (s.Long("count"), s.Chosen.Length));
        Assert.Equal("Living Room", Enumerable.Range(0, n).Where(i => s.Items[i].Type == Text).Select(i => Letters(s, i).Letters).First());
    }

    [Fact]
    public void What_is_chosen_is_copied_alone_and_cut_is_taken_away()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Rect, 0, 40, 40, 100, 100), new Item(Line, 1, 150, 40, 200, 90))));
        s.Key(KeyV, Cmd); s.Frames(10);
        Assert.Equal("There is nothing to paste: copy something in a drawing first", s.Said);
        s.Open("t");
        s.Press(175, 65); s.Key(KeyX, Cmd); s.Frames(40);
        Assert.Equal([new Item(Rect, 0, 40, 40, 100, 100)], s.Items);
        Assert.Equal([new Item(Line, 1, 150, 40, 200, 90)], Items(Drawing(Scrap(s, "n68d"))[32..]));
        s.Key(KeyV, Cmd); s.Frames(20);
        Assert.Equal(new Item(Line, 1, 160, 30, 210, 80), s.Items[1]);
        s.Key(KeyZ, Cmd); s.Key(KeyZ, Cmd);
        Assert.Equal(2, s.Long("count"));
    }

    [Fact]
    public void Copied_it_is_pixels_for_Paint_too_and_says_which_drawing_they_are()
    {
        using var s = new Session(files: ("t.n68d", File_(0, 1, 10, new Item(Rect, 0, 40, 40, 100, 100))));
        s.Open("t"); s.Key(KeyC, Cmd); s.Frames(40);
        var first = VP.Of(Scrap(s, "n68d"));
        var b = Scrap(s, "n68i");
        int W(int at) => BinaryPrimitives.ReadUInt16BigEndian(b.AsSpan(at));
        Assert.Equal(("N68I", "DRAF"), (Encoding.ASCII.GetString(b, 0, 4), Encoding.ASCII.GetString(b, 32, 4)));
        Assert.Equal(first.Stamp, BinaryPrimitives.ReadUInt32BigEndian(b.AsSpan(36)));
        Assert.NotEqual(0u, first.Stamp);
        var (w, h) = (W(8), W(10));
        Assert.Equal((246, 246), (w, h));                                               // four pixels a millimetre: 61.5
        Assert.Equal((b.Length, 76, 0), (40 + w * h, b[40 + 123 * w + 3], b[40 + 123 * w + 123]));   // black at its edge, see-through within
        s.Key(KeyC, Cmd); s.Frames(40);
        Assert.NotEqual(first.Stamp, VP.Of(Scrap(s, "n68d")).Stamp);
    }

    [Fact]
    public void A_file_with_anything_else_after_it_is_refused_and_one_without_its_picture_is_not()
    {
        var whole = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "drawings", "bracket.n68d"));
        var bare = Drawing(whole);
        var other = (byte[])whole.Clone(); other[bare.Length] = (byte)'X';
        using var s = new Session(files: [("a.n68d", other), ("b.n68d", [.. bare, 0, 0]), ("c.n68d", bare), ("d.n68d", whole)]);
        s.Open("shelf");
        foreach (var name in new[] { "a", "b" }) { s.Open(name); Assert.Equal(("shelf.n68d", "That is not a drawing"), (s.Title, s.Said[..21])); }
        foreach (var name in new[] { "c", "d" }) { s.Open(name); Assert.Equal((name + ".n68d", 24, ""), (s.Title, s.Long("count"), s.Said)); }
    }

    [Theory]
    [InlineData("shelf")]
    [InlineData("bracket")]
    [InlineData("cabin")]
    [InlineData("flowchart")]
    public void The_examples_are_as_Draft_saves_them_with_their_pictures(string name)
    {
        using var s = new Session();
        s.Open(name); s.Key(KeyS, Cmd); s.Frames(60);
        Assert.Equal(File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "drawings", name + ".n68d")),
            File.ReadAllBytes(Path.Combine(s.Dir, "examples", "drawings", name + ".n68d")));
    }
}
