using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class LinkCableTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "HD", "examples"))) dir = dir.Parent;
        return dir.FullName;
    }

    private static bool Until(Func<bool> done, int ms = 5000)
    {
        var until = DateTime.UtcNow.AddMilliseconds(ms);
        while (!done()) { if (DateTime.UtcNow > until) return false; Thread.Sleep(5); }
        return true;
    }

    private static string ReadAll(INetLink link, int count)
    {
        var got = new List<byte>();
        var buffer = new byte[256];
        Until(() => { var n = link.Read(buffer); got.AddRange(buffer.Take(n)); return got.Count >= count; });
        return Encoding.ASCII.GetString(got.ToArray());
    }

    [Fact]
    public void Two_machines_that_open_the_same_name_are_linked_and_a_third_waits_for_a_fourth()
    {
        var links = new NetLinks();
        var name = "test-" + Guid.NewGuid().ToString("N")[..8];
        using var a = links.Pair(name);
        Assert.Equal(6, a.Write("early "u8));                                     // (written before the other is there: it waits)
        Thread.Sleep(200);
        Assert.Equal(NetLinkState.Connecting, a.State);                          // alone: being made
        using var b = links.Pair(name);
        Assert.True(Until(() => a.State == NetLinkState.Open && b.State == NetLinkState.Open));
        Assert.Equal("early ", ReadAll(b, 6));
        b.Write("hello from b"u8);
        Assert.Equal("hello from b", ReadAll(a, 12));

        using var c = links.Pair(name);                                          // a third: waits for a fourth
        using var other = links.Pair(name + "-x");                               // (another name is another link)
        Thread.Sleep(200);
        Assert.Equal(NetLinkState.Connecting, c.State);
        Assert.Equal(NetLinkState.Connecting, other.State);
        using var d = links.Pair(name);
        Assert.True(Until(() => c.State == NetLinkState.Open && d.State == NetLinkState.Open));
        d.Write("cd"u8);
        Assert.Equal("cd", ReadAll(c, 2));
        Assert.Equal(0, a.Waiting);                                              // (nothing of theirs came to a)

        a.Dispose();                                                             // one goes: the other's end closes
        Assert.True(Until(() => b.State == NetLinkState.Closed));
        Assert.Equal(NetLinkState.Open, c.State);
    }

    [Fact]
    public void A_name_that_is_not_one_is_refused()
    {
        Assert.Equal(NetLinkState.Failed, new NetLinks().Pair("two words").State);
        Assert.Equal(NetLinkState.Failed, new NetLinks().Pair("").State);
    }

    [Fact]
    public void Trails_plays_with_the_other_machine_over_the_link_its_keys_steering_the_blue_trail()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var r = BasicCompiler.CompileFile(Path.Combine(Root(), "HD", "examples", "basic", "trails.bas"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-trails").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "trails.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "trails.n68";
            m.Host.Links = new NetLinks();
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();

            // The test is the other machine: a number smaller than any of the program's (so it is orange and we blue),
            // then a key for each of its frames, one for each that it sends (so that it never waits long for ours)
            using var other = new NetLinks().Pair("trails");
            other.Write("0\r\n"u8);
            var line = new StringBuilder();
            var lines = 0;
            var sent = 3;                                                           // (the first three frames have no keys)
            var buffer = new byte[64];
            for (var frame = 0; frame < 3000 && sent < 400; frame++)
            {
                m.RunFrame();
                Thread.Sleep(1);
                var n = other.Read(buffer);
                foreach (var b in buffer.AsSpan(0, n))
                {
                    if (b != 10) { if (b != 13) line.Append((char)b); continue; }
                    if (lines++ > 0)                                                // (the first is its number)
                    {
                        var down = sent is >= 200 and < 206;                        // down soon after the count to three
                        other.Write(Encoding.ASCII.GetBytes(down ? "3\r\n" : "0\r\n"));
                        sent++;
                    }
                    line.Clear();
                }
            }
            Assert.True(sent >= 400, $"only {sent} frames went by");
            // Round one is over: our trail went down from the middle row into the bottom wall (blue below it), the program's
            // went on to the right, and orange took the round
            int Colour(int x, int y) => (int)(m.Screen[y * m.Video.ScreenWidth + x] & 0xFFFFFF);
            var blue = Enumerable.Range(200, 140).Count(y => Enumerable.Range(470, 60).Any(x => Colour(x, y) == 0x3DA5FF));
            Assert.InRange(blue, 100, 140);
            var orange = Enumerable.Range(120, 300).Count(x => Colour(x, 24 + 41 * 4 + 1) == 0xFF8A3D);
            Assert.InRange(orange, 150, 300);
        }
        finally { Directory.Delete(dir, true); }
    }
}
