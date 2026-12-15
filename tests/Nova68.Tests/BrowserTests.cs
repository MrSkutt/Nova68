using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class BrowserTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    // ── The host: pages made Markdown ───────────────────────────────────────

    [Fact]
    public void Gemtext_is_made_Markdown_each_line_a_paragraph_its_links_whole_addresses()
    {
        var md = NetPages.FromGemtext("""
            # Title
            Some *text* with [brackets]
            => /docs/ The docs
            => gemini://other.net/
            => ../up.gmi
            * an item
            > a quote
            ```art
            # not a heading
            ```
            1. not a list
            """, new Uri("gemini://example.org/dir/page.gmi"));
        Assert.Contains("# Title\n", md);
        Assert.Contains("Some \\*text\\* with \\[brackets]\n\n", md);
        Assert.Contains("- [The docs](gemini://example.org/docs/)\n", md);
        Assert.Contains("- [gemini://other.net/](gemini://other.net/)\n", md);
        Assert.Contains("- [../up.gmi](gemini://example.org/up.gmi)\n", md);
        Assert.Contains("- an item\n", md);
        Assert.Contains("> a quote\n", md);
        Assert.Contains("```\n# not a heading\n```", md);
        Assert.Contains("\\1. not a list", md);
    }

    [Fact]
    public void A_Gopher_menu_is_made_Markdown_its_texts_as_code_its_items_links()
    {
        var md = NetPages.FromGopherMenu(
            "iWelcome\tfake\t(NULL)\t0\r\n" +
            "i  ASCII art\tfake\t(NULL)\t0\r\n" +
            "1Software\t/software\tgopher.example\t70\r\n" +
            "0About us\t/about.txt\tgopher.example\t7070\r\n" +
            "7Search\t/search\tgopher.example\t70\r\n" +
            "hThe web\tURL:https://example.com/\tgopher.example\t70\r\n" +
            ".\r\n" +
            "iafter the end\tfake\t(NULL)\t0\r\n");
        Assert.Contains("```\nWelcome\n  ASCII art\n```\n", md);
        Assert.Contains("- [Software](gopher://gopher.example/1/software)\n", md);
        Assert.Contains("- [About us](gopher://gopher.example:7070/0/about.txt)\n", md);
        Assert.Contains("- [Search (search)](gopher://gopher.example/7/search)\n", md);
        Assert.Contains("- [The web (web)](https://example.com/)\n", md);
        Assert.DoesNotContain("after the end", md);
    }

    [Fact]
    public void Addresses_are_made_whole_and_a_search_goes_after_a_question_mark_or_a_tab()
    {
        Assert.Equal("gemini://example.org/", NetPages.Normalise("example.org"));
        Assert.Equal("gopher://sdf.org/", NetPages.Normalise(" gopher://sdf.org "));
        Assert.Equal("gemini://a.b/x/y", NetPages.Normalise("a.b/x/y"));
        Assert.Equal("gemini://a.b/q?hej%20d%C3%A5", NetPages.WithQuery("gemini://a.b/q?old", "hej då"));
        Assert.Equal("gopher://a.b/7/vs%09amiga%20500", NetPages.WithQuery("gopher://a.b/7/vs", "amiga 500"));
        var (type, selector, search) = NetPages.GopherParts(new Uri("gopher://a.b/7/vs%09amiga%20500"));
        Assert.Equal(('7', "/vs", "amiga 500"), (type, selector, search));
        Assert.Equal(('1', "", (string?)null), NetPages.GopherParts(new Uri("gopher://a.b/")));
    }

    [Fact]
    public void Letters_the_font_lacks_are_made_look_alikes()
    {
        Assert.Equal("\"Hej\" - sa han... 'ok' * a -> b", NetPages.Fit("“Hej” — sa han… ‘ok’ • a → b"));
        Assert.Equal("åäö ÅÄÖ é ü, a e n c ?", NetPages.Fit("åäö ÅÄÖ é ü, ã è ñ ç 日"));
        Assert.Equal("+--+\n|  |\n+--+", NetPages.Fit("┌──┐\n│  │\n└──┘"));
    }

    // ── The host: NETGET and NETDONE ─────────────────────────────────────────

    private sealed class FakeNet : INetPages
    {
        public readonly List<(string Url, string? Query)> Asked = [];
        public Func<string, string?, NetPage> Answer = (u, _) => new NetPage(u, NetPageKind.Page, "# Page\n");

        public Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel)
        {
            lock (Asked) Asked.Add((url, query));
            return Task.FromResult(Answer(url, query));
        }
    }

    private const uint HostBase = 0xFF05_0000;

    private static int NetGet(Machine m, string url, string? query = null)
    {
        var u = Encoding.UTF8.GetBytes(url + "\0");
        u.CopyTo(m.Bus.Ram, 0x200000);
        if (query is not null) Encoding.UTF8.GetBytes(query + "\0").CopyTo(m.Bus.Ram, 0x200400);
        m.Bus.Write32(HostBase + 4, 0x200000);
        m.Bus.Write32(HostBase + 8, 0x210000);
        m.Bus.Write32(HostBase + 12, 0x1000);
        m.Bus.Write32(HostBase + 0x14, query is null ? 0u : 0x200400);
        m.Bus.Write32(HostBase, HostInterface.CmdNetGet);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    private static int NetDone(Machine m)
    {
        for (var i = 0; i < 500; i++)
        {
            m.Bus.Write32(HostBase, HostInterface.CmdNetDone);
            var r = (int)m.Bus.Read32(HostBase + 0x10);
            if (r != 1) return r;
            Thread.Sleep(2);
        }
        return 1;
    }

    private static string Str(Machine m, int at) => Encoding.UTF8.GetString(m.Bus.Ram, at, 0x1000).Split('\0')[0];

    [Fact]
    public void NETGET_fetches_while_the_machine_goes_on_and_NETDONE_gives_the_page_its_address_or_a_file_saved()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-net-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            Assert.Equal(HostInterface.ErrNoNet, NetGet(m, "gemini://a.b/"));         // no net (a web browser)

            var net = new FakeNet();
            m.Host.Net = net;
            net.Answer = (u, q) => new NetPage("gemini://a.b/moved", NetPageKind.Page, "# Moved\n" + new string('x', 5000) + "\nend\n");
            Assert.Equal(1, NetGet(m, "a.b"));
            Assert.Equal(0, NetDone(m));
            Assert.Equal("gemini://a.b/moved", Str(m, 0x200000));                       // where it ended up
            var page = Str(m, 0x210000);
            Assert.StartsWith("# Moved\n", page);
            Assert.Contains("too long", page);                                          // cut to its buffer
            Assert.True(Encoding.UTF8.GetByteCount(page) < 0x1000);

            net.Answer = (u, q) => new NetPage(u, NetPageKind.Input, "# a.b\n\nYour name?\n");
            Assert.Equal(1, NetGet(m, "gemini://a.b/q"));
            Assert.Equal(2, NetDone(m));                                                // it asks for a text
            Assert.Equal(1, NetGet(m, "gemini://a.b/q", "Nova"));
            NetDone(m);
            Assert.Equal(("gemini://a.b/q", "Nova"), net.Asked[^1]);

            net.Answer = (u, q) => new NetPage(u, NetPageKind.File, "", [1, 2, 3], "pic.png");
            for (var i = 0; i < 2; i++)
            {
                Assert.Equal(1, NetGet(m, "gemini://a.b/pic.png"));
                Assert.Equal(0, NetDone(m));
            }
            Assert.Equal([1, 2, 3], File.ReadAllBytes(Path.Combine(dir, "Downloads", "pic.png")));
            Assert.True(File.Exists(Path.Combine(dir, "Downloads", "pic 2.png")));      // never over another
            Assert.Contains("[/Downloads/pic 2.png](/Downloads/pic%202.png)", Str(m, 0x210000));
        }
        finally { Directory.Delete(dir, true); }
    }

    // ── The app ──────────────────────────────────────────────────────────────

    [Fact]
    public void The_browser_goes_to_an_address_typed_follows_links_goes_back_and_sends_a_search()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "browser.app"), Path.Combine(dir, "system", "apps", "browser.app"));
        var net = new FakeNet
        {
            Answer = (u, q) => (u, q) switch
            {
                ("a.b/x" or "gemini://a.b/x", _) => new NetPage("gemini://a.b/x", NetPageKind.Page,
                    "# First\n\n- [Next](gemini://a.b/next)\n- [Search](gemini://a.b/q)\n"),
                ("gemini://a.b/next", _) => new NetPage(u, NetPageKind.Page, "# Second\n\nText.\n"),
                ("gemini://a.b/q", null) => new NetPage(u, NetPageKind.Input, "# a.b\n\nYour name?\n"),
                ("gemini://a.b/q", { } name) => new NetPage(u, NetPageKind.Page, "# Hello " + name + "\n"),
                _ => new NetPage(u, NetPageKind.Page, "# Unknown\n"),
            },
        };
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Net = net;
            m.Host.BootPath = "system/apps/browser.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(90);
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(8); }
            void Type(string text) { foreach (var part in text.Chunk(6)) { m.Input.Text(new string(part)); Frames(4); } }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(8); }
            var ram = m.Bus.Ram;
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 3, 0, 12];
            var info = Enumerable.Range(0x100000, 0x1000000).First(i => ram[i] == 'N' && ram.AsSpan(i, 8).SequenceEqual(magic));
            string Title() => Encoding.UTF8.GetString(ram, info + 172 + 52 + 16, 32).Split('\0')[0];   // window 1's
            var (top, left) = NovaOSTests.FrontOrigin(m);

            Assert.Equal("Browser", Title());                       // its own page
            Type("a.b/x");                                          // a letter: the address, typed
            Key(0x28);
            Frames(10);
            Assert.Equal(("a.b/x", (string?)null), net.Asked[^1]);
            Assert.Equal("First", Title());

            Click(left + 35, top + 32 + 34 + 5);                    // its first link
            Frames(10);
            Assert.Equal("Second", Title());
            Key(0x2A);                                              // Backspace: back
            Frames(10);
            Assert.Equal("First", Title());

            Click(left + 35, top + 32 + 34 + 13 + 5);               // the search: it asks for a text
            Frames(10);
            Assert.Equal("a.b", Title());
            Type("Nova");
            Key(0x28);
            Frames(10);
            Assert.Equal(("gemini://a.b/q", "Nova"), net.Asked[^1]);
            Assert.Equal("Hello Nova", Title());

            Click(left + 8 + 20, top + 5 + 11);                     // Home
            Assert.Equal("Browser", Title());
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_browser_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "browser.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "browser.app")), r.Output);
    }
}
