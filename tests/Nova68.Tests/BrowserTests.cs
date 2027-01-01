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
        Assert.Equal("https://example.org/", NetPages.Normalise("example.org"));             // (nothing said: the web)
        Assert.Equal("gemini://example.org/", NetPages.Normalise("gemini://example.org"));
        Assert.Equal("gopher://sdf.org/", NetPages.Normalise(" gopher://sdf.org "));
        Assert.Equal("https://a.b/x/y", NetPages.Normalise("a.b/x/y"));
        // a web form's search: its field, named in the address's fragment, after what the address has
        Assert.Equal("https://a.b/s?q=x", NetPages.WithQuery("https://a.b/s#nova-ask=q", "x"));
        Assert.Equal("https://a.b/search?lang=en&q=atari+st+%26+more", NetPages.WithQuery("https://a.b/search?lang=en#nova-ask=q", "atari st & more"));
        Assert.Equal("https://a.b/page", NetPages.WithQuery("https://a.b/page", "x"));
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

    // ── The web: HTML made Markdown ─────────────────────────────────────────

    private static string Web(string html, string at = "https://example.org/dir/page.html") => HtmlPages.ToMarkdown(html, new Uri(at));

    [Fact]
    public void A_web_pages_HTML_is_made_Markdown_its_text_as_text_and_what_is_not_text_left_out()
    {
        var md = Web("""
            <!DOCTYPE html><html><head><title>The  page</title><style>p { color: red }</style>
            <script>document.write("<p>not this</p>")</script></head>
            <body><h1>A &amp; B</h1>
            <p>Some <b>bold</b>, <i>slanted</i> and <code>fixed*</code> text with a *star, a [bracket]
               and a <a href="../up.html">link  up</a>.</p>
            <!-- <p>nor this</p> -->
            <p hidden>hidden</p><div style="display: none">gone</div><div aria-hidden="true">unseen</div>
            <noscript><p>scripts off</p></noscript><button>Press</button><svg><text>drawn</text></svg>
            <h2>Lists</h2>
            <ul><li>one<li>two <ul><li>deeper</li></ul></li></ul>
            <ol start="3"><li>three</li><li>four</li></ol>
            <blockquote><p>Said so.</p></blockquote>
            <pre>  as
              it &lt;is&gt;</pre>
            <hr>
            <p>1984 was a year<br>- and a dash</p>
            </body></html>
            """);
        Assert.StartsWith("# A & B\n\n", md);                           // (it has a heading: its title is not one more)
        Assert.Contains("Some **bold**, *slanted* and `fixed*` text with a \\*star, a \\[bracket] and a [link up](https://example.org/up.html).\n", md);
        foreach (var left in new[] { "not this", "nor this", "hidden", "gone", "unseen", "color", "Press", "drawn", "The page" })
            Assert.DoesNotContain(left, md);
        Assert.Contains("\n\nscripts off\n\n## Lists\n", md);                 // (what a page has for a browser without scripts is for this one)
        Assert.EndsWith("## Lists\n\n- one\n- two\n  - deeper\n\n3. three\n4. four\n\n> Said so.\n\n```\n  as\n  it <is>\n```\n\n---\n\n\\1984 was a year\n\n\\- and a dash\n", md);

        // No heading of its own: its title is. No text at all: that is said
        Assert.Equal("# The page\n\nText.\n", Web("<title>The\n page</title><p>Text."));
        Assert.Contains("made by its scripts", Web("<html><body><div id=app></div><script src=app.js></script></body></html>"));

        // Letters the font lacks are made look-alikes before anything is made of them: a dot is no list, a dash no line
        Assert.Equal("\\* Dot - dash 'q'\n\n\\- said she\n", Web("<p>\u2022 Dot \u2014 dash \u2018q\u2019</p><p>\u2014 said she</p>"));
        // Words that only the page's styles part: parted
        Assert.Equal("[Just now Fire in town](https://example.org/n)\n", Web("<a href=/n><span>Just now</span><span>Fire in town</span></a>"));
    }

    [Fact]
    public void A_table_of_figures_is_a_table_and_one_that_places_things_is_read_row_by_row()
    {
        Assert.Equal("*Sizes*\n\n| Model | RAM |\n|---|---|\n| 520 [ST](https://example.org/st) | 512 KB / more |\n| 1040 | 1 MB |\n",
            Web("<table><caption>Sizes</caption><thead><tr><th>Model</th><th>RAM</th></tr></thead><tbody>"
                + "<tr><td>520 <a href=\"/st\">ST</a></td><td><p>512 KB | more</p></td></tr><tr><td>1040<td>1 MB</table>"));
        // (no headings: it places a page's parts. A cell with nothing in it parts nothing)
        Assert.Equal("\\1. [A story](https://example.org/story) (site)\n\n\\5 points\n",
            Web("<table><tr><td>1.</td><td><center><a href=\"/v\"><div class=arrow></div></a></center></td>"
                + "<td><a href=\"/story\">A story</a> (site)</td></tr><tr><td colspan=2></td><td>5 points</td></tr></table>"));
    }

    [Fact]
    public void A_pages_menus_and_footers_come_after_its_text_under_a_line()
    {
        var md = Web("""
            <body><a href="#main" class="skip">Skip to content</a>
            <nav><h1>Choose</h1><ul><li><a href="/">Home</a></li><li><a href="/news">News</a></li></ul></nav>
            <div class="site-sidebar"><p>Ads</p></div>
            <div class="layout has-sidebar"><main id="main"><h1>Story</h1><p>Text.</p></main></div>
            <footer><p>About us</p></footer></body>
            """);
        Assert.Equal("# Story\n\nText.\n\n---\n\n# Choose\n\n- [Home](https://example.org/)\n- [News](https://example.org/news)\n\nAds\n\nAbout us\n", md);
        Assert.Equal("Only a menu\n", Web("<nav>Only a menu</nav>"));          // (nothing before it: no line)
        // (a heading among the menus is not the page's own: its title is)
        Assert.Equal("# The page\n\nText.\n\n---\n\n# Menu\n", Web("<title>The page</title><nav><h1>Menu</h1></nav><p>Text.</p>"));

        // The site's own header (its sign, its search) comes after too; an article's header, with its heading, is of the text
        Assert.Equal("# Story\n\nBy someone\n\nText.\n\n---\n\n[The Site](https://example.org/)\n",
            Web("<header><a href=\"/\"><img src=\"logo.png\" alt=\"The Site\"></a></header>"
                + "<article><header><h1>Story</h1><p>By someone</p></header><p>Text.</p></article>"));
        Assert.Equal("# Site\n\nText.\n", Web("<header><h1>Site</h1></header><p>Text.</p>"));
        // What it is, by its name as a page's tools write names too
        Assert.Equal("Text.\n\n---\n\n- [Home](https://example.org/)\n",
            Web("<noscript><details class=\"NoJsNavigation-styles__NoJsMenuStyled-sc-a2077f0f-0 gWJlXk\"><ul><li><a href=\"/\">Home</a></ul></details></noscript><p>Text.</p>"));
        Assert.Equal("Kept\n\nText.\n", Web("<div class=\"navy-blue menus\"><p>Kept</p></div><p>Text.</p>"));
    }

    [Fact]
    public void Links_are_whole_addresses_pictures_their_captions_and_a_search_form_a_link_that_asks()
    {
        var md = Web("""
            <p>Text <a href="#top">up</a>, <a href="mailto:a@b.c">mail</a>, <a href="javascript:void(0)">js</a>,
            <a href="//other.net/a b(1)">other</a>, <a href="gemini://g.org/">capsule</a>.</p>
            <p><img src="/p/cat.png" alt="A  cat"><img src="/p/dot.gif" alt=""><img src="i.png" alt="icon" width="16"><img src="none.png"></p>
            <p><a href="/big"><img src="t.jpg" alt="Thumb"></a> <a href="/home"><img src="logo.png"></a>
               <a href="/feed" aria-label="Our feed"><svg><path/></svg></a></p>
            <a href="/card"><div><h3>Card title</h3><p>Card text</p></div></a>
            <ul><li><a href="/card"><img src="c.jpg" alt=""></a><h3><a href="/card2">Second</a></h3><a href="/card2">Second</a></li></ul>
            """);
        Assert.Contains("Text up, mail, js, [other](https://other.net/a%20b(1%29), [capsule](gemini://g.org/).\n", md);
        Assert.Contains("\n[Picture: A cat](https://example.org/p/cat.png)\n", md);
        Assert.DoesNotContain("dot.gif", md);
        Assert.DoesNotContain("icon", md);
        Assert.DoesNotContain("none.png", md);
        Assert.Contains("\n[Thumb](https://example.org/big) [Our feed](https://example.org/feed)\n", md);
        Assert.DoesNotContain("/home", md);                                     // (a picture alone that says nothing: no link)
        // Links with nothing between them are parted; the same one twice in a row is once; a small picture in one says nothing
        Assert.Equal("**[Home](https://example.org/h)** [New](https://example.org/n) [Old](https://example.org/o)\n",
            Web("<b><a href=\"/h\">Home</a></b><a href=\"/n\">New</a><a href=\"/o\">Old</a><a href=\"/o\">Old</a>"));
        Assert.Equal("[Read more](https://example.org/m)\n", Web("<a href=\"/m\"><img src=\"i.png\" alt=\"icon\" height=\"20\">Read more</a>"));
        // (and a large one names the link only if the link has no text of its own)
        Assert.Equal("[A story](https://example.org/s)\n", Web("<a href=\"/s\"><img src=\"s.jpg\" alt=\"People in a street\"><span>A story</span></a>"));
        Assert.Contains("### [Card title](https://example.org/card)\n\n[Card text](https://example.org/card)\n", md);
        Assert.EndsWith("### [Second](https://example.org/card2)\n", md);       // (the same link again is left out)

        // An address too long to keep, and the links after as many as are kept: their text
        var far = "https://example.org/" + new string('x', 600);
        Assert.Equal("far near\n", Web($"<a href=\"{far}\">far</a> <a href=\"{far[..40]}\">near</a>").Replace("[near](" + far[..40] + ")", "near"));
        var many = Web(string.Concat(Enumerable.Range(0, 605).Select(n => $"<a href=\"/l/{n}\">link {n}</a> ")));
        Assert.Equal(HtmlPages.MaxLinks, many.Split("](").Length - 1);
        Assert.EndsWith(" link 603 link 604\n", many);

        // A form that searches, sent in its address with one field to type in: a link that asks for the text
        var forms = Web("""
            <form action="/search" method="get"><input type="hidden" name="lang" value="en">
              <input type="search" name="q" placeholder="Search the site"><input type="submit" value="Go"></form>
            <form action="/login" method="post"><input name="user"><input type="password" name="pw"></form>
            <form action="/two"><input name="a"><input name="b"></form>
            """);
        Assert.Equal("[Search the site...](https://example.org/search?lang=en#nova-ask=q)\n", forms);
    }

    [Fact]
    public void A_long_text_is_lines_the_layout_reads_never_broken_in_a_link()
    {
        var html = "<p>" + string.Concat(Enumerable.Range(0, 900).Select(n => n % 7 == 0 ? $"<a href=\"/l/{n}\">a link of {n} words</a> " : $"word{n} ")) + "</p>";
        var md = Web(html);
        var lines = md.Split('\n');
        Assert.True(lines.Length > 10);
        Assert.All(lines, line => Assert.InRange(Encoding.UTF8.GetByteCount(line), 0, 720));
        Assert.Equal(129, System.Text.RegularExpressions.Regex.Matches(md, @"\[a link of \d+ words\]\(https://example\.org/l/\d+\)").Count);
        Assert.Contains("\n\n", md.TrimEnd('\n'));                              // (more than a paragraph holds: more than one)
        Assert.All(md.Split("\n\n"), paragraph => Assert.InRange(Encoding.UTF8.GetByteCount(paragraph), 0, 7000));
        // (every word of it, in its order)
        var words = System.Text.RegularExpressions.Regex.Replace(md, @"\]\([^)]*\)", "").Replace("[", "").Replace("\\", "");
        Assert.Equal(string.Join(' ', Enumerable.Range(0, 900).Select(n => n % 7 == 0 ? $"a link of {n} words" : $"word{n}")),
            string.Join(' ', words.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)));
        // A word with no end to it is cut in pieces
        Assert.All(Web("<p>" + new string('z', 3000)).Split('\n'), line => Assert.InRange(line.Length, 0, 720));
    }

    // A server that speaks just enough HTTP: each address an answer of its own kind. What was asked of it is kept
    private static async Task FakeWeb(System.Net.Sockets.TcpListener listener, List<string> asked, CancellationToken cancel)
    {
        static byte[] Gzip(byte[] bytes)
        {
            var to = new MemoryStream();
            using (var gzip = new System.IO.Compression.GZipStream(to, System.IO.Compression.CompressionLevel.Fastest)) gzip.Write(bytes);
            return to.ToArray();
        }
        static byte[] Chunked(byte[] bytes)
        {
            var to = new MemoryStream();
            for (var at = 0; at < bytes.Length; at += 17)
            {
                var n = Math.Min(17, bytes.Length - at);
                to.Write(Encoding.ASCII.GetBytes(n.ToString("x") + ";note=1\r\n"));
                to.Write(bytes, at, n);
                to.Write("\r\n"u8);
            }
            to.Write("0\r\n\r\n"u8);
            return to.ToArray();
        }
        while (!cancel.IsCancellationRequested)
        {
            using var client = await listener.AcceptTcpClientAsync(cancel);
            var stream = client.GetStream();
            var head = new StringBuilder();
            var one = new byte[1];
            while (!head.ToString().EndsWith("\r\n\r\n") && await stream.ReadAsync(one, cancel) > 0) head.Append((char)one[0]);
            asked.Add(head.ToString());
            var path = head.ToString().Split(' ')[1];
            var (status, headers, body) = path switch
            {
                "/" => ("302 Found", "Location: /home?from=top\r\nContent-Length: 0\r\n", Array.Empty<byte>()),
                "/home?from=top" => ("200 OK", "Content-Type: text/html; charset=utf-8\r\nTransfer-Encoding: chunked\r\nContent-Encoding: gzip\r\n",
                    Chunked(Gzip(Encoding.UTF8.GetBytes("<title>Home</title><p>Hej d\u00e5 <a href='next'>vidare</a></p>")))),
                "/latin" => ("200 OK", "Content-Type: text/html; charset=ISO-8859-1\r\nContent-Length: 14\r\n", Encoding.Latin1.GetBytes("<p>Sm\u00f6rg\u00e5s</p>and more that is not sent")),
                "/meta" => ("200 OK", "Content-Type: text/html\r\n", Encoding.Latin1.GetBytes("<meta charset=\"windows-1252\"><p>\u0093quoted\u0094 caf\u00e9</p>")),
                "/plain.txt" => ("200 OK", "Content-Type: text/plain\r\n", "a *b*\n"u8.ToArray()),
                "/pic" => ("200 OK", "Content-Type: image/png\r\nContent-Length: 300\r\n", new byte[300]),
                "/loop" => ("301 Moved", "Location: /loop\r\n", Array.Empty<byte>()),
                "/sent" => ("200 OK", "Content-Type: text/html\r\n",
                    "<html><body><script>location.replace('/none')</script><noscript><META http-equiv='refresh' content=\"0;URL=/home?from=top\"></noscript></body></html>"u8.ToArray()),
                "/again" => ("200 OK", "Content-Type: text/html\r\n", "<meta http-equiv=\"refresh\" content=\"300\"><meta http-equiv=\"refresh\" content=\"60; url=/home?from=top\"><p>Scores</p>"u8.ToArray()),
                "/early" => ("103 Early Hints", "Link: </s.css>; rel=preload\r\n\r\nHTTP/1.1 200 OK\r\nContent-Type: text/html\r\n", "<h1>Late</h1>"u8.ToArray()),
                _ => ("404 Not Found", "Content-Type: text/html\r\n", "<h1>Gone</h1><p>Try <a href='/'>the top</a>.</p>"u8.ToArray()),
            };
            await stream.WriteAsync(Encoding.ASCII.GetBytes($"HTTP/1.1 {status}\r\n{headers}\r\n"), cancel);
            await stream.WriteAsync(body, cancel);
        }
    }

    [Fact]
    public async Task A_web_page_is_fetched_over_HTTP_sent_elsewhere_unpacked_and_read_in_its_own_letters()
    {
        var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        using var cancel = new CancellationTokenSource(TimeSpan.FromSeconds(20));
        var asked = new List<string>();
        var server = FakeWeb(listener, asked, cancel.Token);
        try
        {
            var top = $"http://127.0.0.1:{((System.Net.IPEndPoint)listener.LocalEndpoint).Port}";
            var pages = new NetPages();

            // Sent elsewhere: followed, and the page's address is where it ended up. In pieces and packed: put together
            var home = await pages.FetchAsync(top, null, cancel.Token);
            Assert.Equal((top + "/home?from=top", NetPageKind.Page), (home.Url, home.Kind));
            Assert.Equal($"# Home\n\nHej då [vidare]({top}/next)\n", home.Markdown);
            Assert.Equal(2, asked.Count);
            Assert.StartsWith("GET / HTTP/1.1\r\n", asked[0]);
            Assert.StartsWith("GET /home?from=top HTTP/1.1\r\n", asked[1]);
            Assert.Contains($"\r\nHost: {top[7..]}\r\n", asked[1]);
            Assert.Contains("\r\nUser-Agent: " + HtmlPages.Agent + "\r\n", asked[1]);
            Assert.Contains("\r\nConnection: close\r\n", asked[1]);
            Assert.DoesNotContain("Cookie", asked[1]);

            // Its letters: as its server says (and no more of it than the server says there is), or as the page itself says
            Assert.Equal("Smörgås\n", (await pages.FetchAsync(top + "/latin", null, cancel.Token)).Markdown);
            Assert.Equal("\"quoted\" café\n", (await pages.FetchAsync(top + "/meta", null, cancel.Token)).Markdown);
            Assert.Equal("# Late\n", (await pages.FetchAsync(top + "/early", null, cancel.Token)).Markdown);

            // A plain text as it is; a picture a file to keep; a page that is not there says so, with what the server says
            Assert.Equal("```\na *b*\n```\n", (await pages.FetchAsync(top + "/plain.txt", null, cancel.Token)).Markdown);
            var picture = await pages.FetchAsync(top + "/pic", null, cancel.Token);
            Assert.Equal((NetPageKind.File, 300, "pic.png"), (picture.Kind, picture.Bytes!.Length, picture.FileName));
            var none = await pages.FetchAsync(top + "/none", null, cancel.Token);
            Assert.Equal(NetPageKind.Page, none.Kind);
            Assert.StartsWith("# Error 404\n\nThere is no page at this address. (Not Found)\n\n---\n\n# Gone\n\nTry [the top](" + top + "/).\n", none.Markdown);
            Assert.StartsWith("# Too many redirects", (await pages.FetchAsync(top + "/loop", null, cancel.Token)).Markdown);

            // A page that only sends its reader elsewhere at once (a search's results do, of their links): followed.
            // One that fetches itself again in a while, or goes elsewhere in a minute, is read
            var sent = await pages.FetchAsync(top + "/sent", null, cancel.Token);
            Assert.Equal((top + "/home?from=top", $"# Home\n\nHej då [vidare]({top}/next)\n"), (sent.Url, sent.Markdown));
            var again = await pages.FetchAsync(top + "/again", null, cancel.Token);
            Assert.Equal((top + "/again", "Scores\n"), (again.Url, again.Markdown));

            // A search: the page asks for its text first, and the text is sent as the form's field
            var ask = await pages.FetchAsync(top + "/find?lang=en#nova-ask=q", null, cancel.Token);
            Assert.Equal((NetPageKind.Input, top + "/find?lang=en#nova-ask=q"), (ask.Kind, ask.Url));
            var before = asked.Count;
            await pages.FetchAsync(top + "/find?lang=en#nova-ask=q", "atari st", cancel.Token);
            Assert.Equal(before + 1, asked.Count);
            Assert.StartsWith("GET /find?lang=en&q=atari+st HTTP/1.1\r\n", asked[^1]);

            // No server there: a page that says so
            listener.Stop();
            Assert.StartsWith("# Could not connect", (await pages.FetchAsync(top + "/", null, CancellationToken.None)).Markdown);
        }
        finally
        {
            cancel.Cancel();
            listener.Stop();
            try { await server; } catch (Exception e) when (e is OperationCanceledException or System.Net.Sockets.SocketException or ObjectDisposedException or IOException) { }
        }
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
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 4, 0, 12];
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
