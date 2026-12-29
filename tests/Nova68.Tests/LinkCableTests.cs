using System.Net;
using System.Text;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Relay;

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

    [Theory]
    [InlineData("link://trails", "trails", 0, null, 443)]
    [InlineData("link://race-1?4", "race-1", 4, null, 443)]
    [InlineData("link://nova.example.org/race?4", "race", 4, "nova.example.org", 443)]
    [InlineData("LINK://nova.home:8068/race", "race", 0, "nova.home", 8068)]
    [InlineData("link://[fd00::1]:8068/race?16", "race", 16, "fd00::1", 8068)]
    public void An_address_has_a_name_perhaps_places_and_a_server(string address, string name, int places, string? host, int port)
    {
        var cable = LinkCable.Parse(address);
        Assert.Equal(new LinkCable(name, places, host, port), cable);
        if (host is null) Assert.Null(cable!.Address);
        else Assert.StartsWith(port == 443 ? $"wss://{host}/relay/link?name={name}&places={places}" : "ws://", cable!.Address!.AbsoluteUri);
    }

    [Theory]
    [InlineData("link://")]
    [InlineData("link://two words")]
    [InlineData("link://race?1")]
    [InlineData("link://race?17")]
    [InlineData("link://race?four")]
    [InlineData("link://a/b/c")]
    [InlineData("link://me@nova.example.org/race")]
    [InlineData("link:///race")]
    public void An_address_that_is_not_right_is_none(string address) => Assert.Null(LinkCable.Parse(address));

    // A room's messages as a program reads them: who, and what
    private static List<(int From, string Text)> Messages(INetLink link, int count)
    {
        var got = new List<byte>();
        var buffer = new byte[512];
        var messages = new List<(int, string)>();
        Until(() =>
        {
            got.AddRange(buffer.Take(link.Read(buffer)));
            while (got.Count >= 2 && got.Count >= 2 + got[1])
            {
                var bytes = got.GetRange(2, got[1]);
                messages.Add((got[0], got[0] == 0 ? $"{bytes[0]} {bytes[1]}" : Encoding.ASCII.GetString(bytes.ToArray())));
                got.RemoveRange(0, 2 + got[1]);
            }
            return messages.Count >= count;
        });
        Assert.Empty(got);
        return messages;
    }

    private static void Say(INetLink link, string text) => link.Write([(byte)text.Length, .. Encoding.ASCII.GetBytes(text)]);

    // The same of the rooms on this computer and of a server's
    private static void A_room(LinkCable cable)
    {
        var links = new NetLinks();
        using var a = links.Pair(cable);
        Assert.Equal([(0, "1 1")], Messages(a, 1));                               // open at once, alone: it is number 1
        Assert.Equal(NetLinkState.Open, a.State);
        using var b = links.Pair(cable);
        Assert.Equal([(0, "1 2"), (0, "2 1")], Messages(b, 2));                   // number 2, and 1 is there
        Assert.Equal([(0, "2 2")], Messages(a, 1));
        using var c = links.Pair(cable);
        Assert.Equal([(0, "1 3"), (0, "2 1"), (0, "2 2")], Messages(c, 3));
        Messages(a, 1);
        Messages(b, 1);

        Say(a, "from a");                                                         // what one says all the others hear, in one order
        Assert.Equal([(1, "from a")], Messages(b, 1));
        Assert.Equal([(1, "from a")], Messages(c, 1));
        b.Write([5]);                                                             // (a message in pieces is one all the same)
        Thread.Sleep(30);
        b.Write("hello\u0003abc"u8);
        Assert.Equal([(2, "hello"), (2, "abc")], Messages(a, 2));
        Assert.Equal([(2, "hello"), (2, "abc")], Messages(c, 2));

        using var d = links.Pair(cable);                                          // full (three places): another room of the name
        Assert.Equal([(0, "1 1")], Messages(d, 1));

        a.Write([0, 2]);                                                          // b is not put out: it spoke just now
        b.Dispose();
        Assert.Equal([(0, "3 2")], Messages(a, 1));                               // it goes: told, and its number is free
        Assert.Equal([(0, "3 2")], Messages(c, 1));
        using var e = links.Pair(cable);
        Assert.Equal([(0, "1 2"), (0, "2 1"), (0, "2 3")], Messages(e, 3));
        Assert.Equal(0, d.Waiting);
    }

    [Fact]
    public void A_room_is_open_to_several_and_what_one_writes_the_others_read() =>
        A_room(new LinkCable("test-" + Guid.NewGuid().ToString("N")[..8], 3));

    [Fact]
    public async Task A_room_and_a_cable_through_a_servers_relay()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Connect = false });
        relay.Start();
        A_room(new LinkCable("race", 3, "127.0.0.1", relay.Port));

        var links = new NetLinks();
        var cable = LinkCable.Parse($"link://127.0.0.1:{relay.Port}/trails")!;
        using var a = links.Pair(cable);
        a.Write("early "u8);
        Thread.Sleep(200);
        Assert.Equal(NetLinkState.Connecting, a.State);                          // alone: being made
        using var b = links.Pair(cable);
        Assert.Equal("early ", ReadAll(b, 6));
        b.Write("back"u8);
        Assert.Equal("back", ReadAll(a, 4));
        a.Dispose();
        Assert.True(Until(() => b.State == NetLinkState.Closed));

        using var nobody = links.Pair(new LinkCable("race", 3, "127.0.0.1", 1));
        Assert.True(Until(() => nobody.State == NetLinkState.Failed));
        Assert.Equal(HostInterface.ErrNotFound, nobody.Error);

        await using var off = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Link = false });
        off.Start();
        using var none = links.Pair(new LinkCable("race", 3, "127.0.0.1", off.Port));   // a server without it (or a proxy that lets no
        Assert.True(Until(() => none.State == NetLinkState.Failed));                    // WebSockets through): there is no net that way
        Assert.Equal(HostInterface.ErrNoNet, none.Error);
    }

    [Fact]
    public async Task A_relay_has_so_many_links_and_no_more()
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), LinksPerVisitor = 2 });
        relay.Start();
        var links = new NetLinks();
        var cable = new LinkCable("race", 4, "127.0.0.1", relay.Port);
        using var a = links.Pair(cable);
        var b = links.Pair(cable);
        Assert.True(Until(() => a.State == NetLinkState.Open && b.State == NetLinkState.Open));
        using var c = links.Pair(cable);
        Assert.True(Until(() => c.State == NetLinkState.Failed));
        Assert.Equal(HostInterface.ErrTooManyFiles, c.Error);
        b.Dispose();
        Assert.True(Until(() => { using var again = links.Pair(cable); return Until(() => again.State == NetLinkState.Open, 200); }));
    }

    [Theory]
    [InlineData("203.0.113.7", false)]
    [InlineData("172.18.0.1", true)]      // (a proxy at home before the container: everyone comes from it)
    public async Task Those_who_come_through_a_proxy_at_home_are_not_one_visitor(string from, bool let)
    {
        await using var relay = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), LinksPerVisitor = 1 });
        relay.Start();
        async Task<(System.Net.WebSockets.ClientWebSocket, string)> Come()
        {
            var ws = new System.Net.WebSockets.ClientWebSocket();
            ws.Options.SetRequestHeader("X-Forwarded-For", from);
            await ws.ConnectAsync(new Uri($"ws://127.0.0.1:{relay.Port}/relay/link?name=race&places=4"), CancellationToken.None);
            var bytes = new byte[100];
            var r = await ws.ReceiveAsync(bytes.AsMemory(), CancellationToken.None);
            return (ws, System.Text.Encoding.UTF8.GetString(bytes, 0, r.Count));
        }
        var (a, first) = await Come();
        var (b, second) = await Come();
        using (a) using (b)
        {
            Assert.Equal("ok", first);
            Assert.Equal(let, second == "ok");
        }
    }

    // Ends of a room played here
    private sealed class PlayedEnd : LinkRooms.IEnd
    {
        private readonly System.Threading.Channels.Channel<byte[]> _say = System.Threading.Channels.Channel.CreateUnbounded<byte[]>();
        public readonly List<byte> Heard = [];
        public bool Reads = true;
        public void Say(params byte[] bytes) => _say.Writer.TryWrite(bytes);
        public Task Linked(CancellationToken cancel) => Task.CompletedTask;
        public async Task Send(ReadOnlyMemory<byte> bytes, CancellationToken cancel)
        {
            if (!Reads) await Task.Delay(-1, cancel);
            lock (Heard) Heard.AddRange(bytes.ToArray());
        }
        public async ValueTask<int> Receive(Memory<byte> into, CancellationToken cancel)
        {
            var bytes = await _say.Reader.ReadAsync(cancel);
            bytes.CopyTo(into);
            return bytes.Length;
        }
        public Task EndSending() => Task.CompletedTask;
        public bool Has(params byte[] bytes) { lock (Heard) return Heard.ToArray().AsSpan().IndexOf(bytes) >= 0; }
    }

    [Fact]
    public async Task One_that_says_nothing_for_a_while_can_be_put_out_and_one_that_does_not_read_is()
    {
        var rooms = new LinkRooms { SilentFor = TimeSpan.FromMilliseconds(400), KeptMax = 1000 };
        using var stop = new CancellationTokenSource();
        PlayedEnd a = new(), b = new(), c = new();
        var sa = rooms.Serve(a, "race", 4, null, stop.Token);
        var sb = rooms.Serve(b, "race", 4, null, stop.Token);
        Assert.True(Until(() => a.Has(0, 2, LinkRooms.Here, 2)));
        a.Say(0, 2);                                                              // too soon: it stays
        Thread.Sleep(100);
        Assert.Equal((1, 2), rooms.Now);
        Thread.Sleep(400);
        a.Say(0, 2);
        await sb.WaitAsync(TimeSpan.FromSeconds(5));
        Assert.True(Until(() => a.Has(0, 2, LinkRooms.Gone, 2)));
        Assert.Equal((1, 1), rooms.Now);

        c.Reads = false;
        var sc = rooms.Serve(c, "race", 4, null, stop.Token);
        for (var i = 0; i < 20; i++) a.Say([100, .. new byte[100]]);
        await sc.WaitAsync(TimeSpan.FromSeconds(10));
        Assert.True(Until(() => rooms.Now == (1, 1)));
        stop.Cancel();
        await sa.WaitAsync(TimeSpan.FromSeconds(5));
        Assert.Equal((0, 0), rooms.Now);
    }

    [Fact]
    public void A_link_through_a_server_is_asked_about_and_one_on_this_computer_is_not()
    {
        var links = new AskingLinks(new NetLinks(), new NetPermissions());
        using var here = links.Pair("test-" + Guid.NewGuid().ToString("N")[..8]);
        Assert.Null(links.NextQuestion());
        using var there = links.Pair(LinkCable.Parse("link://nova.example.org/race?4")!);
        Assert.Equal(new NetQuestion("nova.example.org", 443, true), links.NextQuestion());
        links.Answer(links.NextQuestion()!, NetAnswer.Deny);
        Assert.Equal((NetLinkState.Failed, HostInterface.ErrAccess), (there.State, there.Error));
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
