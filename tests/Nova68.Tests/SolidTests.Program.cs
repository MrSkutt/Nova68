using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Solid → Make a Program (HD/system/apps/solid_program.i): the example it writes, in Basic and in assembler, built and run.</summary>
public partial class SolidTests
{
    [Theory]
    [InlineData(".bas", 0)]
    [InlineData(".s", 1)]
    public void A_program_that_turns_the_objects_is_written_and_runs(string ending, int which)
    {
        byte[] objects;
        string text;
        using (var s = new Session(make: true))
        {
            var models = Path.Combine(s.Dir, "examples", "models");
            s.Open("ship");
            var ship = File.ReadAllBytes(Path.Combine(models, "ship.n68m"));

            s.Menu(0, 4, 1, which); s.Frames(20);               // named as the objects are: in the file they are in
            s.Key(Return); s.Frames(30);
            Assert.Equal("The program is written, and the objects beside it", s.Said);
            Assert.Contains("\"ship.n68m\"", File.ReadAllText(Path.Combine(models, "ship" + ending)));
            Assert.Equal(Parts(ship).Select(p => p.Name), Parts(File.ReadAllBytes(Path.Combine(models, "ship.n68m"))).Select(p => p.Name));

            s.Menu(0, 4, 1, which); s.Frames(20);               // another name: a copy, and the document is where it was
            s.Type("flying"); s.Key(Return); s.Frames(30);
            Assert.Equal("ship.n68m", s.Title);
            text = File.ReadAllText(Path.Combine(models, "flying" + ending));
            objects = File.ReadAllBytes(Path.Combine(models, "flying.n68m"));
            Assert.Equal(File.ReadAllBytes(Path.Combine(models, "ship.n68m")), objects);
            Assert.DoesNotContain("%", text);
            Assert.Contains("; flying.n68m, an object from Solid", text);

            File.WriteAllBytes(Path.Combine(models, "rocket.n68m"), Cube());        // something else there: asked about
            s.Menu(0, 4, 1, which); s.Frames(20);
            s.Type("rocket"); s.Key(Return); s.Frames(30);
            Assert.False(File.Exists(Path.Combine(models, "rocket" + ending)));
            s.Key(Esc); s.Frames(30);
            Assert.False(File.Exists(Path.Combine(models, "rocket" + ending)));
            Assert.Equal(Cube(), File.ReadAllBytes(Path.Combine(models, "rocket.n68m")));
            s.Menu(0, 4, 1, which); s.Frames(20);
            s.Type("rocket"); s.Key(Return); s.Frames(30); s.Key(Return); s.Frames(30);
            Assert.Equal(objects, File.ReadAllBytes(Path.Combine(models, "rocket.n68m")));
            Assert.Contains("\"rocket.n68m\"", File.ReadAllText(Path.Combine(models, "rocket" + ending)));
        }

        using var r = new ObjectTests.Running("flying" + ending, text, ("flying.n68m", objects));
        r.Frames(90);
        Assert.Equal((640, 360), (r.Wide, r.High));
        var (l, t, right, b) = r.Box();
        Assert.True(l > 0 && t > 0 && right < 639 && b < 359 && right - l > 150 && b - t > 60, $"{l}, {t} to {right}, {b}");
        var was = r.M.Screen.AsSpan(0, 640 * 360).ToArray();
        r.Frames(20);
        Assert.NotEqual(was, r.M.Screen.AsSpan(0, 640 * 360).ToArray());
        int Pages()
        {
            var (pages, last) = (0, 0u);
            for (var n = 0; n < 60; n++)
            {
                r.Frames(1);
                var page = r.M.Bus.Read32((uint)r.Program.Symbols["VID"] + Video.Bitmap);
                if (page != last) pages++;
                last = page;
            }
            return pages;
        }
        Assert.InRange(Pages(), 45, 60);                        // a new page each frame, or almost
        r.M.Input.KeyDown(Esc); if (which == 0) r.M.Input.Text("\x1B"); r.Frames(10); r.M.Input.KeyUp(Esc); r.Frames(30);
        Assert.InRange(Pages(), 0, 1);                          // it has ended
    }
}
