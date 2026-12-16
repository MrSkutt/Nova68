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

    // A server that speaks just enough FTP: a folder /pub with a text and a file in it
    private static async Task FakeFtp(System.Net.Sockets.TcpListener listener, CancellationToken cancel, Dictionary<string, byte[]>? stored = null)
    {
        using var client = await listener.AcceptTcpClientAsync(cancel);
        var stream = client.GetStream();
        var reader = new StreamReader(stream, Encoding.ASCII);
        async Task Say(string line) => await stream.WriteAsync(Encoding.ASCII.GetBytes(line + "\r\n"), cancel);
        System.Net.Sockets.TcpListener? passive = null;
        var cwd = "/";
        await Say("220-Welcome");
        await Say("220 ready");
        while (await reader.ReadLineAsync(cancel) is { } line)
        {
            var (verb, arg) = line.IndexOf(' ') is var i and >= 0 ? (line[..i], line[(i + 1)..]) : (line, "");
            async Task Send(byte[] bytes)
            {
                await Say("150 here it comes");
                using (var data = await passive!.AcceptTcpClientAsync(cancel)) await data.GetStream().WriteAsync(bytes, cancel);
                passive.Stop();
                await Say("226 done");
            }
            switch (verb)
            {
                case "USER": await Say("331 password"); break;
                case "PASS": await Say("230 in"); break;
                case "CWD":
                    if (arg is "/pub" or "/pub/" or "/") { cwd = arg.TrimEnd('/'); await Say("250 ok"); }
                    else await Say("550 no such folder");
                    break;
                case "EPSV":
                    passive = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
                    passive.Start();
                    await Say($"229 Entering Extended Passive Mode (|||{((System.Net.IPEndPoint)passive.LocalEndpoint).Port}|)");
                    break;
                case "MLSD":
                    await Send(Encoding.UTF8.GetBytes(cwd == "/pub"
                        ? "type=cdir; .\r\ntype=file;size=12; read me.txt\r\ntype=file;size=3000; tune.mod\r\ntype=dir; more\r\n"
                        : "type=dir; pub\r\n"));
                    break;
                case "RETR":
                    if (arg == "/pub/read me.txt") await Send(Encoding.UTF8.GetBytes("Hello there."));
                    else if (arg == "/pub/tune.mod") await Send(new byte[3000]);
                    else await Say("550 no such file");
                    break;
                case "STOR" when stored is not null && cwd == "/pub":
                    await Say("150 send it");
                    using (var data = await passive!.AcceptTcpClientAsync(cancel))
                    {
                        var into = new MemoryStream();
                        await data.GetStream().CopyToAsync(into, cancel);
                        stored[arg] = into.ToArray();
                    }
                    passive.Stop();
                    await Say("226 stored");
                    break;
                case "STOR": await Say("550 Permission denied"); break;
                case "QUIT": await Say("221 bye"); return;
                default: await Say("200 ok"); break;
            }
        }
    }

    [Fact]
    public async Task An_FTP_folder_is_listed_as_links_a_text_shown_and_another_file_fetched()
    {
        var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
        using var stop = new CancellationTokenSource(TimeSpan.FromSeconds(20));
        var net = new NetPages();
        try
        {
            var server = FakeFtp(listener, stop.Token);
            var page = await net.FetchAsync($"ftp://127.0.0.1:{port}/pub", null, stop.Token);
            await server;
            Assert.Equal(NetPageKind.Page, page.Kind);
            Assert.Equal($"ftp://127.0.0.1:{port}/pub/", page.Url);
            Assert.Contains($"- [..](ftp://127.0.0.1:{port}/)\n", page.Markdown);
            Assert.Contains($"- [more/](ftp://127.0.0.1:{port}/pub/more/)\n- [read me.txt (12 bytes)](ftp://127.0.0.1:{port}/pub/read%20me.txt)\n"
                + $"- [tune.mod (2.9 KB)](ftp://127.0.0.1:{port}/pub/tune.mod)\n", page.Markdown);
            Assert.EndsWith("- [Upload a file here...](nova:upload)\n", page.Markdown);

            server = FakeFtp(listener, stop.Token);
            page = await net.FetchAsync($"ftp://127.0.0.1:{port}/pub/read%20me.txt", null, stop.Token);
            await server;
            Assert.Equal(NetPageKind.Page, page.Kind);
            Assert.Contains("```\nHello there.\n```", page.Markdown);

            server = FakeFtp(listener, stop.Token);
            page = await net.FetchAsync($"ftp://127.0.0.1:{port}/pub/tune.mod", null, stop.Token);
            await server;
            Assert.Equal((NetPageKind.File, 3000, "tune.mod"), (page.Kind, page.Bytes!.Length, page.FileName));
        }
        finally { listener.Stop(); }
    }

    [Fact]
    public async Task A_file_is_sent_into_an_FTP_folder_and_the_folder_shown_after_it()
    {
        var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
        using var stop = new CancellationTokenSource(TimeSpan.FromSeconds(20));
        var net = new NetPages();
        try
        {
            var stored = new Dictionary<string, byte[]>();
            var server = FakeFtp(listener, stop.Token, stored);
            var page = await net.PutAsync($"ftp://127.0.0.1:{port}/pub/", "hiscore.txt", "ADA 1200\n"u8.ToArray(), stop.Token);
            await server;
            Assert.Equal("ADA 1200\n", Encoding.ASCII.GetString(stored["hiscore.txt"]));
            Assert.Equal($"ftp://127.0.0.1:{port}/pub/", page.Url);
            Assert.StartsWith("*hiscore.txt, 9 bytes, was sent here.*", page.Markdown);
            Assert.Contains($"- [tune.mod (2.9 KB)](ftp://127.0.0.1:{port}/pub/tune.mod)\n", page.Markdown);

            server = FakeFtp(listener, stop.Token);                          // (one that takes nothing)
            page = await net.PutAsync($"ftp://127.0.0.1:{port}/pub/", "x.bin", [1, 2, 3], stop.Token);
            await server;
            Assert.Contains("Not sent", page.Markdown);
            Assert.Contains("Permission denied", page.Markdown);
        }
        finally { listener.Stop(); }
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

        public readonly List<(string Folder, string Name, byte[] Bytes)> Sent = [];

        public Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel)
        {
            lock (Sent) Sent.Add((folder, name, bytes));
            return Task.FromResult(new NetPage(folder, NetPageKind.Page, $"*{name} was sent here.*\n"));
        }
    }

    [Fact]
    public void NETPUT_sends_a_file_of_the_drive_and_NETDONE_gives_the_folders_page()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-net-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "games"));
        File.WriteAllText(Path.Combine(dir, "games", "hi score.txt"), "ADA 1200\n");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            int Put(string url, string path)
            {
                Encoding.UTF8.GetBytes(url + "\0").CopyTo(m.Bus.Ram, 0x200000);
                Encoding.UTF8.GetBytes(path + "\0").CopyTo(m.Bus.Ram, 0x200800);
                m.Bus.Write32(HostBase + 4, 0x200000);
                m.Bus.Write32(HostBase + 8, 0x210000);
                m.Bus.Write32(HostBase + 12, 0x1000);
                m.Bus.Write32(HostBase + 0x14, 0x200800);
                m.Bus.Write32(HostBase, HostInterface.CmdNetPut);
                return (int)m.Bus.Read32(HostBase + 0x10);
            }
            Assert.Equal(HostInterface.ErrNoNet, Put("ftp://f.example/pub/", "/games/hi score.txt"));
            var net = new FakeNet();
            m.Host.Net = net;
            Assert.Equal(HostInterface.ErrNotFound, Put("ftp://f.example/pub/", "/games/none.txt"));
            Assert.Equal(1, Put("ftp://f.example/pub/", "/games/hi score.txt"));
            Assert.Equal(0, NetDone(m));
            Assert.Equal(("ftp://f.example/pub/", "hi score.txt", "ADA 1200\n"), (net.Sent[0].Folder, net.Sent[0].Name, Encoding.ASCII.GetString(net.Sent[0].Bytes)));
            Assert.Equal("*hi score.txt was sent here.*\n", Str(m, 0x210000));

            net.Answer = (u, q) => new NetPage(u, NetPageKind.Secret, "# a.b\n\nThe password:\n");   // a text not to be shown: 4
            Assert.Equal(1, NetGet(m, "sftp://ada@a.b/"));
            Assert.Equal(4, NetDone(m));
        }
        finally { Directory.Delete(dir, true); }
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
            int Save(string? path, uint flags)
            {
                if (path is not null) Encoding.UTF8.GetBytes(path + "\0").CopyTo(m.Bus.Ram, 0x200800);
                m.Bus.Write32(HostBase + 4, path is null ? 0u : 0x200800);
                m.Bus.Write32(HostBase + 8, 0x210000);
                m.Bus.Write32(HostBase + 12, 0x1000);
                m.Bus.Write32(HostBase + 0x14, flags);
                m.Bus.Write32(HostBase, HostInterface.CmdNetSave);
                return (int)m.Bus.Read32(HostBase + 0x10);
            }
            for (var i = 0; i < 2; i++)
            {
                Assert.Equal(1, NetGet(m, "gemini://a.b/pic.png"));
                Assert.Equal(3, NetDone(m));                                            // a file: kept, its page asks
                Assert.Contains("[Download](nova:download)", Str(m, 0x210000));
                Assert.False(File.Exists(Path.Combine(dir, "Downloads", i == 0 ? "pic.png" : "pic 2.png")));
                Assert.Equal(0, Save("/Downloads/", 2));                                // a name of its own
            }
            Assert.Equal([1, 2, 3], File.ReadAllBytes(Path.Combine(dir, "Downloads", "pic.png")));
            Assert.Equal("/Downloads/pic 2.png", Str(m, 0x200800));                     // never over another
            Assert.Contains("[Open](/Downloads/pic%202.png)", Str(m, 0x210000));
            Assert.Contains("[Show in Folder](/Downloads/)", Str(m, 0x210000));
            Assert.Equal(HostInterface.ErrNotFound, Save("/x.png", 0));                 // (none kept now)

            NetGet(m, "gemini://a.b/pic.png");
            NetDone(m);
            Assert.Equal(0, Save("/Downloads/", 4));                                    // only where it would go
            Assert.Equal("/Downloads/pic.png", Str(m, 0x200800));
            Assert.Equal(HostInterface.ErrExists, Save("/Downloads/pic.png", 0));
            File.WriteAllBytes(Path.Combine(dir, "Downloads", "pic.png"), [9]);
            Assert.Equal(0, Save("/Downloads/pic.png", 1));                             // over it (the sheet asked)
            Assert.Equal([1, 2, 3], File.ReadAllBytes(Path.Combine(dir, "Downloads", "pic.png")));
            NetGet(m, "gemini://a.b/pic.png");
            NetDone(m);
            Assert.Equal(0, Save(null, 0));                                             // Cancel: forgotten
            Assert.Equal(HostInterface.ErrNotFound, Save("/Downloads/", 2));
        }
        finally { Directory.Delete(dir, true); }
    }

    // ── The app ──────────────────────────────────────────────────────────────

    private static byte[] Zip()
    {
        var o = new MemoryStream();
        using (var z = new System.IO.Compression.ZipArchive(o, System.IO.Compression.ZipArchiveMode.Create, leaveOpen: true))
        {
            using (var w = new StreamWriter(z.CreateEntry("a.mod").Open())) w.Write("A");
            using (var w = new StreamWriter(z.CreateEntry("b.mod").Open())) w.Write("B");
        }
        return o.ToArray();
    }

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
                ("a.b/z", _) => new NetPage("gemini://a.b/z", NetPageKind.File, "", Zip(), "songs.zip"),
                _ => new NetPage(u, NetPageKind.Page, "# Unknown\n"),
            },
        };
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Net = net;
            m.Host.Archives = new Nova68.Archives.Archives();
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
            void Until(string title) { for (var i = 0; i < 600 && Title() != title; i++) m.RunFrame(); Assert.Equal(title, Title()); }   // (a page comes when it comes)
            var (top, left) = NovaOSTests.FrontOrigin(m);

            Until("Browser");                       // its own page
            Type("a.b/x");                                          // a letter: the address, typed
            Key(0x28);
            Frames(10);
            Assert.Equal(("a.b/x", (string?)null), net.Asked[^1]);
            Until("First");

            // The right button on a link: its menu (APP_POPUP), Copy Address chosen (EV_MENU)
            int lx = left + 35, ly = top + 32 + 34 + 5;
            m.Input.MouseMove(lx, ly); Frames(30);
            m.Input.MouseButton(1, true); Frames(3);
            m.Input.MouseButton(1, false); Frames(5);               // (let go where pressed: it stays)
            Click(lx + 20, ly + 3 + 17 + 17 + 7 + 8);               // Open, Download As..., a line, Copy Address
            Assert.Equal("gemini://a.b/next", Encoding.UTF8.GetString(m.Host.Clipboard));
            Until("First");

            Click(left + 35, top + 32 + 34 + 5);                    // its first link
            Frames(10);
            Until("Second");
            Key(0x2A);                                              // Backspace: back
            Frames(10);
            Until("First");

            Click(left + 35, top + 32 + 34 + 13 + 5);               // the search: it asks for a text
            Frames(10);
            Until("a.b");
            Type("Nova");
            Key(0x28);
            Frames(10);
            Assert.Equal(("gemini://a.b/q", "Nova"), net.Asked[^1]);
            Until("Hello Nova");

            Click(left + 8 + 20, top + 5 + 11);                     // Home
            Until("Browser");

            // A file that is no page: asked about, downloaded, unpacked beside it
            Type("a.b/z");
            Key(0x28);
            Frames(10);
            Until("A file");
            Assert.False(Directory.Exists(Path.Combine(dir, "Downloads")));
            Click(left + 35, top + 32 + 53 + 5);                    // Download
            Until("Saved");
            Assert.True(File.Exists(Path.Combine(dir, "Downloads", "songs.zip")));
            Click(left + 35, top + 32 + 53 + 13 + 5);               // Unpack: beside it, a folder of its own
            Assert.Equal("A", File.ReadAllText(Path.Combine(dir, "Downloads", "songs", "a.mod")));

            // Download As...: the file sheet, its name given; a new name typed, Return saves it there
            Type("a.b/z");
            Key(0x28);
            Frames(10);
            Click(left + 35, top + 32 + 53 + 13 + 5);               // Download As...
            Frames(10);
            Type("x.zip");                                          // (the first letter replaces the name)
            Key(0x28);
            Frames(10);
            Until("Saved");
            Assert.True(File.Exists(Path.Combine(dir, "Downloads", "x.zip")));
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
