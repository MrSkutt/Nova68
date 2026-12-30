using System.Runtime.InteropServices;
using Nova68.Core;
using VP = Nova68.Tests.VectorPicture;

namespace Nova68.Tests;

/// <summary>Draft's drawings on Show's slides (HD/system/apps/show_picture.i, HD/system/vector.s): drawn in each size from their
/// lines, on the slide's own ground, chosen and pasted.</summary>
public partial class ShowTests
{
    /// <summary>The slide shown large, its colours counted.</summary>
    private static Dictionary<uint, int> Large(Session s)
    {
        var all = new Dictionary<uint, int>();
        for (var y = 2; y < 148; y++)
            for (var x = 2; x < 198; x++) { var c = s.Pixel(s.X + 252 + x, s.Y + 44 + y); all[c] = all.GetValueOrDefault(c) + 1; }
        return all;
    }

    [Fact]
    public void A_drawing_is_drawn_on_the_slides_ground_black_as_light_as_the_text_on_a_dark_one()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), VP.Sketch().File());
        foreach (var theme in new[] { 0, 1 }) File.WriteAllText(Path.Combine(dir, $"talk{theme}.show"), $"NovaOS Show 1\ntheme {theme}\nserif 0\n\n--- text\n# \n! sketch.n68d\n");
        try
        {
            using var s = new Session(dir);
            s.Open("talk0"); s.Frames(30);
            var paper = Large(s);
            Assert.Equal(0xFFFFFFu, paper.MaxBy(p => p.Value).Key);                     // white, black, red and blue
            Assert.True(paper.Where(p => (p.Key >> 16) < 0x80 && (p.Key >> 8 & 255) < 0x80 && (p.Key & 255) < 0x80).Sum(p => p.Value) > 300, "black"); Assert.True(paper.GetValueOrDefault(0xCC0000u) > 500, "red");
            Assert.InRange(paper.Count, 5, 40);                                         // (and what is between, at the edges)
            s.Open("talk1"); s.Frames(30);
            var night = Large(s);
            Assert.Equal(Night, night.MaxBy(p => p.Value).Key);
            Assert.DoesNotContain(0x000000u, night.Keys);
            Assert.True(night.Keys.Any(c => (c >> 16) > 150 && (c >> 8 & 255) > 150 && night[c] > 200), "the black line light");
            Assert.True(night.Keys.Any(c => (c >> 16) > 200 && (c >> 8 & 255) < 160 && night[c] > 500), "the red lighter");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void In_Play_a_drawing_is_as_large_as_the_screen_and_as_sharp()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), VP.Sketch().File());
        File.WriteAllText(Path.Combine(dir, "talk.show"), "NovaOS Show 1\ntheme 0\nserif 0\n\n--- text\n# \n! sketch.n68d\n");
        try
        {
            using var s = new Session(dir);
            s.Open("talk"); s.Frames(60);
            s.Key(F5);
            for (var i = 0; i < 600 && (s.M.Video.Read(Video.Mode, 2) & 0xFF) != 7; i++) s.Frames(1);
            s.Frames(5);
            // 4:3 in the middle of the screen, 480 wide; the drawing 480 by 240 in it: a unit is 0.048 of a pixel
            (int X, int Y) At(double x, double y) => (80 + (int)(x * 480 / 10000), 60 + (int)(y * 240 / 5000));
            uint In(double x, double y) { var (a, b) = At(x, y); return s.Pixel(a, b); }
            Assert.Equal((0xCC0000u, 0xFFFFFFu), (In(2500, 3500), In(7000, 4000)));
            var (lx, ly) = At(7000, 2500);
            var line = Enumerable.Range(ly - 3, 7).Select(y => s.Pixel(lx, y)).ToArray();
            Assert.InRange(line.Count(c => c != 0xFFFFFF), 1, 3);                       // a line a pixel or two wide, not a blur …
            Assert.Contains(line, c => (c & 0xFF) > 0xB0 && (c >> 16) < 0x90);          // … and blue, in a shade NovaOS has not got
            for (var x = lx - 40; x < lx + 40; x++) for (var y = 0; y < 7; y++) Assert.Equal(line[y], s.Pixel(x, ly - 3 + y));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_Draft_copied_is_pasted_as_a_drawing_beside_the_show_and_its_pixels_if_it_is_not_there()
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "talk.show"), "NovaOS Show 1\ntheme 0\nserif 0\n\n--- text\n# \n");
        try
        {
            using var s = new Session(dir);
            s.Open("talk"); s.Frames(30);
            VP.Sketch(7).OnScrap(dir, 7);
            s.Key(KeyV, Cmd); s.Frames(40);
            Assert.Equal(VP.Sketch(7).File(), File.ReadAllBytes(Path.Combine(dir, "talk-1.n68d")));
            Assert.True(Large(s).GetValueOrDefault(0xCC0000u) > 500);
            VP.Sketch(8).OnScrap(dir, 9);                                               // another drawing there than the pixels are of
            s.Key(KeyV, Cmd); s.Frames(40);
            Assert.Equal(840, new FileInfo(Path.Combine(dir, "talk-1.n68i")).Length);
            Assert.False(File.Exists(Path.Combine(dir, "talk-2.n68d")));
            Assert.Equal(0, Large(s).GetValueOrDefault(0xCC0000u));
            s.Key(KeyS, Cmd); s.Frames(30);
            Assert.EndsWith("! talk-1.n68i\n", File.ReadAllText(Path.Combine(dir, "talk.show")));
            // a drawing chosen; and one that has no picture yet: none
            File.WriteAllBytes(Path.Combine(dir, "good.n68d"), VP.Sketch().File()); File.WriteAllBytes(Path.Combine(dir, "bare.n68d"), VP.Sketch().File()[..32]);
            s.Key(KeyI, Cmd); s.Frames(10); s.Type("good.n68d"); s.Key(Return); s.Frames(40);
            Assert.True(Large(s).GetValueOrDefault(0xCC0000u) > 500);
            s.Key(KeyI, Cmd); s.Frames(10); s.Type("bare.n68d"); s.Key(Return); s.Frames(40);
            Assert.Equal(0, Large(s).GetValueOrDefault(0xCC0000u));
        }
        finally { Directory.Delete(dir, true); }
    }
}
