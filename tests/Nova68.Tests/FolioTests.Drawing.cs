using System.Text;
using VP = Nova68.Tests.VectorPicture;

namespace Nova68.Tests;

/// <summary>Drawings from Draft as Folio's pictures (HD/system/apps/folio_drawing.i, HD/system/vector.s): placed and pasted,
/// kept in the page as lines, drawn anew in every size, and printed as sharp as the letters.</summary>
public partial class FolioTests
{
    private static VP Sketch(uint stamp = 0) => VP.Sketch(stamp);

    [Fact]
    public void A_drawing_is_placed_as_large_as_it_is_drawn_in_lines_undone_saved_and_opened_again()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), Sketch().File());
        static (int X, int Y) Mm(double x, double y) => At(200 + (int)(x * 10), 200 + (int)(y * 10));       // (a place in it, on the screen)
        try
        {
            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "sketch.n68d"); s.Frames(60);
                void Seen()
                {
                    var (rx, ry) = Mm(25, 30); var (bx, by) = Mm(70, 25); var (wx, wy) = Mm(70, 40);
                    Assert.Equal(0xCC0000u, s.Pixel(rx, ry));
                    Assert.Equal(0xFFFFFFu, s.Pixel(wx, wy));
                    var c = Enumerable.Range(by - 1, 3).Select(y => s.Pixel(bx, y)).MinBy(v => (v >> 16) + (v >> 8 & 255) + (v & 255));
                    Assert.True((c & 0xFF) > (c >> 16) + 40, $"{c:X6}");                                      // (blue, its edge smoothed)
                }
                Seen();
                s.Key(KeyZ, Cmd); s.Frames(120);
                var (tx, ty) = Mm(25, 30);
                Assert.Equal(0xFFFFFFu, s.Pixel(tx, ty));
                s.Key(KeyZ, Cmd, Shift); s.Frames(120);
                Seen();
                s.SaveAs("page");
            }
            var doc = Read(Path.Combine(dir, "page.folio"));
            var f = Assert.Single(doc.Frames);
            Assert.Equal((2, 200, 200, 1000, 500), (f.Kind, f.X, f.Y, f.W, f.H));       // 100 by 50 mm, as on its own paper
            var px = Assert.Single(doc.Pixels);
            Assert.Equal((true, 10000, 5000), (px.Drawing, px.W, px.H));
            Assert.Equal(Sketch().Bytes(), px.Bytes);
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("page"); s.Key(Return); s.Frames(150);
                var (rx, ry) = Mm(25, 30);
                Assert.Equal(0xCC0000u, s.Pixel(rx, ry));
                s.SaveAs("again");
            }
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "page.folio")), File.ReadAllBytes(Path.Combine(dir, "again.folio")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void What_Draft_copied_is_pasted_as_the_drawing_unless_another_has_been_copied_since()
    {
        var dir = Drive();
        Sketch(7).OnScrap(dir, 7);
        try
        {
            using (var s = new Session(dir))
            {
                s.Key(KeyV, Cmd); s.Frames(60);
                s.Key(KeyC, Cmd); s.Frames(20); s.Key(KeyV, Cmd); s.Frames(60);         // the frame copied and pasted here: the same drawing
                s.SaveAs("one");
                Sketch(8).OnScrap(dir, 9);                                             // its pixels of another copy than the drawing there
                s.Key(KeyV, Cmd); s.Frames(60);
                s.SaveAs("two");
            }
            var one = Read(Path.Combine(dir, "one.folio"));
            Assert.Equal((2, true), (one.Frames.Count, Assert.Single(one.Pixels).Drawing));
            Assert.Equal((1000, 500, 1000, 500), (one.Frames[0].W, one.Frames[0].H, one.Frames[1].W, one.Frames[1].H));
            var two = Read(Path.Combine(dir, "two.folio"));
            Assert.Equal((2, false, 40, 20), (two.Pixels.Count, two.Pixels[1].Drawing, two.Pixels[1].W, two.Pixels[1].H));
            Assert.Equal(231, two.Pixels[1].At(5, 5));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Theory]
    [InlineData("66")]
    [InlineData("98")]
    public void Printed_a_drawings_lines_are_whole_and_on_a_colour_printer_in_their_colours(string printer)
    {
        var dir = Drive();
        File.WriteAllText(Path.Combine(dir, "system", "printer.cfg"), printer);
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), Sketch().File());
        try
        {
            using var s = new Session(dir);
            s.Place(MenuPlacePicture, "sketch.n68d"); s.Frames(60);
            s.SaveAs("page");
            s.Print();
            var outs = Path.Combine(dir, "Printouts");
            for (var i = 0; i < 600 && !(Directory.Exists(outs) && Directory.EnumerateFiles(outs, "page*.prn").Any()); i++) s.Frames(10);
            var prn = File.ReadAllBytes(Assert.Single(Directory.GetFiles(outs, "page*.prn")));
            var job = Nova68.Printer.PrintJob.Print(prn, pins: printer == "66" ? 300 : Nova68.Printer.PrintJob.ColourLaser);
            // the page's sheet, 300 dots an inch: from the drawing's own line round it, where the rest of it is
            var black = job.Marks.Where(m => m.Colour <= 0).ToList();
            float l = black.Min(m => m.X), t = black.Min(m => m.Y), r = black.Max(m => m.X + m.W);
            var mm = (r - l) / (99.0f - 1.0f + 0.5f);                                   // (from its line's one edge to the other: printed a little smaller)
            uint[] Part(float x, float y, int w, int h)
            {
                var rgb = Nova68.Printer.Paper.Render(job, l + (x - 0.75f) * mm, t + (y - 0.75f) * mm, w, h, 300, kind: Nova68.Printer.PaperKind.Laser);
                return [.. Enumerable.Range(0, w * h).Select(i => (uint)(rgb[i * 3] << 16 | rgb[i * 3 + 1] << 8 | rgb[i * 3 + 2]))];
            }
            var line = Part(60, 24.5f, 200, 12);                                        // a piece of the blue line: in every column of dots, some
            var paper = Part(60, 40, 20, 20).Max();
            static uint Bright(uint v) => (v >> 16) + (v >> 8 & 255) + (v & 255);
            for (var x = 0; x < 200; x++) Assert.True(Enumerable.Range(0, 12).Min(y => Bright(line[y * 200 + x])) < Bright(paper) * 3 / 4, $"{x}");
            var inside = Part(24, 30, 24, 24);                                          // within the triangle
            var (mr, mg) = (inside.Average(v => v >> 16), inside.Average(v => v >> 8 & 255));
            if (printer == "66") Assert.True(mr < 60, $"{mr}");                         // (black toner: all of it, no pattern of dots)
            else Assert.True(mr > 180 && mg < 90, $"{mr} {mg}");
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_drawing_without_a_picture_is_said_and_a_damaged_one_in_a_page_leaves_its_frame_empty()
    {
        var dir = Drive();
        File.WriteAllBytes(Path.Combine(dir, "bare.n68d"), Sketch().File()[..32]);
        File.WriteAllBytes(Path.Combine(dir, "sketch.n68d"), Sketch().File());
        try
        {
            using (var s = new Session(dir))
            {
                s.Place(MenuPlacePicture, "bare.n68d"); s.Frames(30);
                s.Place(MenuPlacePicture, "sketch.n68d"); s.Frames(60);                  // (the message gone with the next that goes well)
                s.SaveAs("page");
            }
            Assert.Single(Read(Path.Combine(dir, "page.folio")).Frames);
            var b = File.ReadAllBytes(Path.Combine(dir, "page.folio"));
            var at = b.AsSpan().IndexOf("N68V"u8);
            b[at + 32 + 12 + 6] = 0x7F;                                                 // (a line of far more points than there are)
            File.WriteAllBytes(Path.Combine(dir, "bad.folio"), b);
            using (var s = new Session(dir))
            {
                s.Key(KeyO, Cmd); s.Frames(10); s.Type("bad"); s.Key(Return); s.Frames(150);
                s.SaveAs("after");
            }
            var after = Read(Path.Combine(dir, "after.folio"));
            Assert.Empty(after.Pixels);
            Assert.Empty(Assert.Single(after.Frames).Picture);
        }
        finally { Directory.Delete(dir, true); }
    }
}
