using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A web page as it looks (the Browser's page view): what the host gives of one, and the helper's answer read.</summary>
[Collection(nameof(CpuCollection))]
public class WebPageViewTests
{
    private sealed class Views : IPageViews
    {
        public readonly List<(string Url, int Width)> Asked = [];
        public Func<string, int, PageView?> View = (_, _) => null;
        public TaskCompletionSource? Gate;                              // (set: no page comes until it is let through)
        public int Cancelled;

        public async Task<PageView?> ViewAsync(string url, int width, CancellationToken cancel)
        {
            lock (Asked) Asked.Add((url, width));
            if (Gate is { } gate)
                try { await gate.Task.WaitAsync(cancel); }
                catch (OperationCanceledException) { Interlocked.Increment(ref Cancelled); throw; }
            return View(url, width);
        }
    }

    private const uint HostBase = 0xFF05_0000;
    private const int At = 0x200000, Buffer = 0x210000;

    private static int Call(Machine m, uint command, uint arg0 = 0, uint arg1 = 0, uint arg2 = 0, uint arg3 = 0)
    {
        m.Bus.Write32(HostBase + 4, arg0);
        m.Bus.Write32(HostBase + 8, arg1);
        m.Bus.Write32(HostBase + 12, arg2);
        m.Bus.Write32(HostBase + 0x14, arg3);
        m.Bus.Write32(HostBase, command);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    private static int View(Machine m, string? url, int width)
    {
        if (url is not null) Encoding.UTF8.GetBytes(url + "\0").CopyTo(m.Bus.Ram, At);
        return Call(m, HostInterface.CmdNetView, url is null ? 0u : At, arg3: (uint)width);
    }

    private static int Done(Machine m, int size = 0x1000)
    {
        for (var i = 0; i < 10_000; i++)
        {
            var r = Call(m, HostInterface.CmdNetViewDone, arg1: Buffer, arg2: (uint)size);
            if (r != 1) return r;
            Thread.Sleep(2);
        }
        return 1;
    }

    private static string Text(Machine m, int at)
    {
        var end = Array.IndexOf(m.Bus.Ram, (byte)0, at);
        return Encoding.UTF8.GetString(m.Bus.Ram, at, end - at);
    }

    // A page: red above, blue from row 4, with a link in a box that is a link too
    private static PageView Page(string url, int width, string title = "A page") => new(url, title, width, 10,
        [.. Enumerable.Range(0, width * 10).Select(i => i / width < 4 ? 0xFFFF0000u : 0xFF0000FFu)],
        [new PageLink(10, 2, 100, 6, "https://a.b/box"), new PageLink(20, 3, 30, 2, "https://a.b/inner"), new PageLink(0, 9, 5, 1, "https://a.b/last")]);

    [Fact]
    public void A_pages_colours_are_the_cubes_a_colour_between_two_a_pattern_of_both()
    {
        // The cube's own colours are themselves: 76 + red·30 + green·5 + blue, of six reds, six greens and five blues
        var pure = new PageView("", "", 4, 2, [0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFF00, 0xFF3366BF, 0xFF990040], []);
        Assert.Equal([76, 255, 226, 101, 80, 251, 76 + 30 + 2 * 5 + 3, 76 + 3 * 30 + 1], pure.ToCube());
        Assert.Equal(255, PageView.White);
        // A grey between two of its steps: both, more of the nearer, in a pattern that repeats every eight pixels; and
        // all three of its parts by the same step, so that it is two near-greys and no specks of other colours
        var grey = new PageView("", "", 16, 16, [.. Enumerable.Repeat(0xFF404040u, 256)], []);        // (64: a quarter of the way from 51 to 102)
        var cube = grey.ToCube();
        int low = 76 + 30 + 5 + 1, high = 76 + 60 + 10 + 2;                                           // (51, 51, 64) and (102, 102, 128)
        Assert.All(cube, c => Assert.Contains(c, new[] { low, high }));
        Assert.Equal(64, cube.Count(c => c == high));                                                 // (a quarter of them)
        var text = new PageView("", "", 16, 16, [.. Enumerable.Repeat(0xFF222426u, 256)], []).ToCube();       // (a page's text: nearly a grey)
        Assert.All(text, c => Assert.Contains(c, new[] { 76, low }));
        // One that is not a grey goes by each of its parts: a blue of a step of its own beside reds and greens between two
        var tinted = new PageView("", "", 16, 16, [.. Enumerable.Repeat(0xFF404080u, 256)], []).ToCube();
        Assert.All(tinted, c => Assert.Contains(c, new[] { 76 + 30 + 5 + 2, 76 + 60 + 10 + 2 }));
        for (var i = 0; i < 256; i++) Assert.Equal(cube[i], cube[(i / 16 + 8) % 16 * 16 + (i % 16 + 8) % 16]);
        // What is not all there is on white
        Assert.Equal([255, 226], new PageView("", "", 2, 1, [0x00123456, 0xFFFF0000], []).ToCube());
        Assert.Equal(76 + 5 * 30 + 2 * 5 + 2, new PageView("", "", 1, 1, [0x80FF0000], []).ToCube()[0]);     // (half a red: 255, 127, 127)
    }

    [Fact]
    public void NETVIEW_lays_a_page_out_in_the_background_and_gives_its_rows_and_the_link_at_a_place()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        // No one to lay a page out here: the command is none (so the Browser has its text view only)
        Assert.Equal(HostInterface.ErrBadCommand, View(m, null, 300));
        Assert.Equal(HostInterface.ErrBadCommand, View(m, "https://a.b/x", 300));

        var views = new Views { Gate = new TaskCompletionSource(), View = (u, w) => u.EndsWith("/none") ? null : Page(u + "#ended", w) };
        m.Host.PageViews = views;
        Assert.Equal(HostInterface.ErrBadArgument, View(m, null, 300));             // (what the Browser asks to know it can)
        Assert.Equal(HostInterface.ErrBadArgument, View(m, "", 300));
        Assert.Equal(HostInterface.ErrBadArgument, View(m, "gemini://a.b/x", 300));
        Assert.Equal(HostInterface.ErrBadArgument, View(m, "https://a.b/x", 100));
        Assert.Equal(HostInterface.ErrBadArgument, View(m, "https://a.b/x", 3000));
        Assert.Equal(HostInterface.ErrNotPicture, Call(m, HostInterface.CmdNetViewDone, arg1: Buffer, arg2: 0x1000));   // (none asked for)
        Assert.Equal(HostInterface.ErrNotPicture, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 1));
        Assert.Empty(views.Asked);

        // Asked for: an address as it is typed is the web's; it comes while the machine goes on
        Assert.Equal(1, View(m, "a.b/x", 300));
        Assert.Equal(1, Call(m, HostInterface.CmdNetViewDone, arg1: Buffer, arg2: 0x1000));
        Assert.Equal(HostInterface.ErrNotPicture, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 1));                 // (not there yet)
        Assert.Equal(HostInterface.ErrNotPicture, Call(m, HostInterface.CmdNetViewLink, 10, Buffer, 0x200, 2));
        views.Gate.SetResult();
        var wrote = Done(m);
        Assert.Equal([("https://a.b/x", 300)], views.Asked);
        Assert.Equal((300, 10u), (BinaryPrimitives.ReadUInt16BigEndian(m.Bus.Ram.AsSpan(Buffer)), BinaryPrimitives.ReadUInt32BigEndian(m.Bus.Ram.AsSpan(Buffer + 2))));
        Assert.Equal("https://a.b/x#ended", Text(m, Buffer + 6));                   // (where it ended)
        Assert.Equal("A page", Text(m, Buffer + 6 + 20));
        Assert.Equal(6 + 20 + 7, wrote);
        Assert.Equal(wrote, Done(m));                                               // (told again, the same)

        // Its rows, a byte a pixel in the cube's colours; beyond its end, white
        Array.Fill(m.Bus.Ram, (byte)1, Buffer, 300 * 4 + 8);
        Assert.Equal(300 * 4, Call(m, HostInterface.CmdNetViewRows, 2, Buffer, 4));
        Assert.All(m.Bus.Ram[Buffer..(Buffer + 600)], c => Assert.Equal(226, c));           // rows 2 and 3: red
        Assert.All(m.Bus.Ram[(Buffer + 600)..(Buffer + 1200)], c => Assert.Equal(80, c));   // rows 4 and 5: blue
        Assert.Equal(1, m.Bus.Ram[Buffer + 1200]);                                          // (no more written than asked)
        Assert.Equal(300 * 3, Call(m, HostInterface.CmdNetViewRows, 9, Buffer, 3));
        Assert.All(m.Bus.Ram[Buffer..(Buffer + 300)], c => Assert.Equal(80, c));
        Assert.All(m.Bus.Ram[(Buffer + 300)..(Buffer + 900)], c => Assert.Equal(255, c));
        Assert.Equal(300, Call(m, HostInterface.CmdNetViewRows, 50_000, Buffer, 1));
        // So many pixels of each row, each so many bytes after the one before (a window's own pixels): what is between is left
        Array.Fill(m.Bus.Ram, (byte)1, Buffer, 1000);
        Assert.Equal(8 * 3, Call(m, HostInterface.CmdNetViewRows, 3, Buffer, 3, 100 << 16 | 8));
        Assert.All(m.Bus.Ram[Buffer..(Buffer + 8)], c => Assert.Equal(226, c));             // row 3: red
        Assert.All(m.Bus.Ram[(Buffer + 8)..(Buffer + 100)], c => Assert.Equal(1, c));
        Assert.All(m.Bus.Ram[(Buffer + 100)..(Buffer + 108)], c => Assert.Equal(80, c));    // rows 4 and 5: blue
        Assert.All(m.Bus.Ram[(Buffer + 108)..(Buffer + 200)], c => Assert.Equal(1, c));
        Assert.All(m.Bus.Ram[(Buffer + 200)..(Buffer + 208)], c => Assert.Equal(80, c));
        Assert.Equal(1, m.Bus.Ram[Buffer + 208]);
        Assert.Equal(310, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 1, 400 << 16 | 310));       // wider than the page: white at its right
        Assert.Equal((226, 226, 255, 255, 1), (m.Bus.Ram[Buffer], m.Bus.Ram[Buffer + 299], m.Bus.Ram[Buffer + 300], m.Bus.Ram[Buffer + 309], m.Bus.Ram[Buffer + 310]));
        Assert.Equal(HostInterface.ErrBadArgument, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 2, 8 << 16 | 9));      // (a row longer than its line)
        Assert.Equal(HostInterface.ErrBadArgument, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 0));
        Assert.Equal(HostInterface.ErrBadArgument, Call(m, HostInterface.CmdNetViewRows, 0, (uint)m.Bus.Ram.Length - 100, 1));

        // The link at a place: the smallest of those around it; none where there is none
        int Link(int x, int y, int size = 0x200) => Call(m, HostInterface.CmdNetViewLink, (uint)x, Buffer, (uint)size, (uint)y);
        Assert.Equal(16, Link(10, 2));
        Assert.Equal("https://a.b/box", Text(m, Buffer));
        Assert.Equal(18, Link(25, 4));
        Assert.Equal("https://a.b/inner", Text(m, Buffer));
        Assert.Equal("https://a.b/box", Link(109, 7) > 0 ? Text(m, Buffer) : "");
        Assert.Equal(0, Link(110, 7));
        Assert.Equal(0, Link(10, 8));
        Assert.Equal(0, Link(200, 0));
        Assert.Equal(17, Link(4, 9));
        Assert.Equal(0, Link(4, 9, size: 16));                                      // (no room for it: none)

        // Asked for again: laid out anew, the one there staying until that one is; one still coming is let go
        views.Gate = new TaskCompletionSource();
        Assert.Equal(1, View(m, "https://a.b/x", 400));
        for (var i = 0; i < 5000 && Count() < 2; i++) Thread.Sleep(2);
        Assert.Equal(1, Call(m, HostInterface.CmdNetViewDone, arg1: Buffer, arg2: 0x1000));
        Assert.Equal(300 * 2, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 2));                                     // (the one before, still)
        Assert.Equal(1, View(m, "https://a.b/none", 400));
        for (var i = 0; i < 5000 && Volatile.Read(ref views.Cancelled) < 1; i++) Thread.Sleep(2);
        Assert.Equal(1, views.Cancelled);
        views.Gate.SetResult();
        // One that cannot be shown as a page: told so, each time it is asked; the one before is there still
        Assert.Equal(HostInterface.ErrNotPicture, Done(m));
        Assert.Equal(HostInterface.ErrNotPicture, Done(m));
        Assert.Equal(300, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 1));
        views.Gate = null;
        Assert.Equal(1, View(m, "https://a.b/wider", 400));
        Assert.True(Done(m) > 1);
        Assert.Equal(400 * 2, Call(m, HostInterface.CmdNetViewRows, 0, Buffer, 2));                                     // (the new one)
        int Count() { lock (views.Asked) return views.Asked.Count; }

        // A long title is cut between its letters; an address too long for the buffer is left out
        views.View = (u, w) => Page(u, w, new string('å', 300));
        Assert.Equal(1, View(m, "https://a.b/long", 200));
        Assert.Equal(6 + 17 + 200 + 1, Done(m));
        Assert.Equal(new string('å', 100), Text(m, Buffer + 6 + 17));
        views.View = (u, w) => Page("https://a.b/" + new string('x', 600), w);
        Assert.Equal(1, View(m, "https://a.b/far", 200));
        Assert.Equal(6 + 1 + 7, Done(m));
        Assert.Equal(("", "A page"), (Text(m, Buffer + 6), Text(m, Buffer + 7)));
    }

    [Fact]
    public void What_the_helper_gives_is_read_a_page_its_links_those_of_the_web()
    {
        var png = WebPictureTests.Png(6, 3, 2, 8, (x, y) => [x * 40, y * 100, 7]);
        const string told = """
            {"address":"https://a.b/ended","title":"Åäö – a page","width":6,"rows":3,
             "links":[[1,2,3,4,"https://a.b/one"],[0,0,0,5,"https://a.b/flat"],[5,6,7,8,"javascript:void(0)"],[1,2,3,"short"],"none",[9,8,7,6,"http://c.d/two"]]}
            """;
        var page = WebKitPages.Read(told, png)!;
        Assert.Equal(("https://a.b/ended", "Åäö – a page", 6, 3), (page.Address, page.Title, page.Width, page.Rows));
        Assert.Equal(0xFF286407u, page.Pixels[1 * 6 + 1]);
        Assert.Equal([new PageLink(1, 2, 3, 4, "https://a.b/one"), new PageLink(9, 8, 7, 6, "http://c.d/two")], page.Links);
        // What went wrong, what is no JSON, and a picture that is none: no page
        Assert.Null(WebKitPages.Read("""{"error":"not a page: application/zip"}""", png));
        Assert.Null(WebKitPages.Read("not JSON", png));
        Assert.Null(WebKitPages.Read("[1, 2]", png));
        Assert.Null(WebKitPages.Read(told, png[..20]));
        Assert.Equal(("", "", 0), WebKitPages.Read("{}", png) is { } bare ? (bare.Address, bare.Title, bare.Links.Count) : ("?", "?", -1));
    }

    [Fact]
    public async Task The_helper_is_started_for_a_page_given_its_address_as_one_argument_and_stopped_when_it_is_not_wanted()
    {
        if (OperatingSystem.IsWindows()) return;                        // (the helper is a Mac's; a made-up one here is a shell script)
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-helper-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            var png = Path.Combine(dir, "page.png");
            await File.WriteAllBytesAsync(png, WebPictureTests.Png(8, 5, 2, 8, (x, _) => [x * 30, 0, 255]));
            string Helper(string name, string script)
            {
                var path = Path.Combine(dir, name);
                File.WriteAllText(path, "#!/bin/sh\n" + script.ReplaceLineEndings("\n"));
                File.SetUnixFileMode(path, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute);
                return path;
            }
            // One that gives a page: what it was started with is kept, to be looked at
            var good = Helper("good", $"""
                printf '%s\n' "$#" "$1" "$2" "$3" "$4" > '{dir}/asked'
                cp '{png}' "$4"
                echo noise >&2
                printf '%s\n' '{"{"}"address":"https://a.b/there","title":"Made up","width":8,"rows":5,"links":[[1,1,2,2,"https://a.b/l"]]{"}"}'
                """);
            using var limit = new CancellationTokenSource(TimeSpan.FromSeconds(30));
            const string address = "https://a.b/x y?q='$(id)'&r=`id`;z";
            PageView? page = null;
            for (var tries = 0; page is null && tries < 3; tries++)                          // (a script just written may be busy a moment)
                page = await new WebKitPages(good).ViewAsync(address, 640, limit.Token);
            Assert.Equal(("https://a.b/there", "Made up", 8, 5, 1), (page!.Address, page.Title, page.Width, page.Rows, page.Links.Count));
            var asked = await File.ReadAllLinesAsync(Path.Combine(dir, "asked"));
            Assert.Equal("4", asked[0]);                                                     // (four arguments, whatever is in the address)
            Assert.Equal(new Uri(address).AbsoluteUri, asked[1]);
            Assert.Contains("'$(id)'", asked[1]);                                            // (no shell has read it)
            Assert.Equal(("640", WebKitPages.MostRows.ToString()), (asked[2], asked[3]));
            Assert.False(File.Exists(asked[4]));                                             // (its picture is not left behind)

            // What is not the web's is not asked of it; one that says it went wrong, one that is not there: no page
            Assert.Null(await new WebKitPages(good).ViewAsync("file:///etc/passwd", 640, limit.Token));
            Assert.Null(await new WebKitPages(good).ViewAsync("not an address", 640, limit.Token));
            var bad = Helper("bad", """
                echo '{"error":"no answer"}'
                exit 1
                """);
            Assert.Null(await new WebKitPages(bad).ViewAsync("https://a.b/x", 640, limit.Token));
            Assert.Null(await new WebKitPages(Path.Combine(dir, "none")).ViewAsync("https://a.b/x", 640, limit.Token));

            // One that never ends is stopped when the page is not wanted any more
            var slow = Helper("slow", $"""
                echo $$ > '{dir}/pid'
                exec sleep 600
                """);
            using var stop = new CancellationTokenSource();
            var waiting = new WebKitPages(slow).ViewAsync("https://a.b/x", 640, stop.Token);
            var pid = 0;
            for (var i = 0; i < 5000 && pid == 0; i++)
            {
                await Task.Delay(2);
                if (File.Exists(Path.Combine(dir, "pid"))) int.TryParse((await File.ReadAllTextAsync(Path.Combine(dir, "pid"))).Trim(), out pid);
            }
            Assert.NotEqual(0, pid);
            stop.Cancel();
            await Assert.ThrowsAnyAsync<OperationCanceledException>(() => waiting);
            var gone = false;
            for (var i = 0; i < 2500 && !gone; i++)
            {
                try { using var still = System.Diagnostics.Process.GetProcessById(pid); gone = still.HasExited; }
                catch (ArgumentException) { gone = true; }
                if (!gone) await Task.Delay(2);
            }
            Assert.True(gone, "the helper is still running");
        }
        finally
        {
            Directory.Delete(dir, recursive: true);
        }
    }
}
