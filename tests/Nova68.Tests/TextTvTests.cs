using System.Collections.Concurrent;
using System.Net;
using System.Net.Sockets;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS's Text TV app (HD/system/apps/texttv.s) against a server played here, with pages made up here,
/// and the GIF reader it reads a page's picture with (HD/system/gif.s), on its own in a program.</summary>
[Collection(nameof(CpuCollection))]
public class TextTvTests
{
    private const uint File0 = 0x0200_0000, Pixels = 0x0300_0000;
    private const uint Red = 0xFF0000, Green = 0x00FF00, Blue = 0x0000FF, Yellow = 0xFFFF00, Magenta = 0xFF00FF, Cyan = 0x00FFFF, White = 0xFFFFFF;

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    // ── The GIF reader ──────────────────────────────────────────────────────────────────────────────────────

    private static readonly Lazy<AssemblyResult> Reader = new(() =>
    {
        var system = Path.Combine(Root(), "HD", "system");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        options.IncludePaths.Add(system);
        return M68kAssembler.AssembleText($"""
                include "nova68.i"
                text
        start:
        .wait:  tst.w   go
                beq.s   .wait
                move.l  #{File0},a0
                move.l  len,d0
                move.l  #{Pixels},a1
                move.l  room,d1
                bsr     gif_decode
                move.l  d0,result
                clr.w   go
                bra.s   .wait
                include "gif.s"
                bss
        go:     ds.w    1
        len:    ds.l    1
        room:   ds.l    1
        result: ds.l    1
        """, Path.Combine(system, "gif_test.s"), options);
    });

    [Fact]
    public void The_GIF_reader_reads_a_picture_as_it_was_whatever_its_colours_rows_and_size()
    {
        var program = Reader.Value;
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-gif-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        File.WriteAllBytes(Path.Combine(dir, "p.n68"), program.Output);
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "p.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            uint At(string n) => (app == 0 ? 0x100000u : app) + (uint)program.Symbols[n];

            uint Read(byte[] gif, int room)
            {
                gif.CopyTo(m.Bus.Ram, (int)File0);
                Array.Fill(m.Bus.Ram, (byte)0xEE, (int)Pixels, room + 16);
                m.Bus.Write32(At("len"), (uint)gif.Length);
                m.Bus.Write32(At("room"), (uint)room);
                m.Bus.Write16(At("go"), 1);
                for (var n = 0; n < 600 && m.Bus.Read16(At("go")) != 0; n++) m.RunFrame();
                Assert.True(m.Bus.Read16(At("go")) == 0, "the reader never came back");
                return m.Bus.Read32(At("result"));
            }
            void Same(string what, int w, int h, uint[] palette, byte[] indices, bool interlaced = false, bool own = false, (int, int, int, int)? screen = null)
            {
                var gif = OldPictureTests.Gif(w, h, palette, indices, interlaced, own, screen);
                Assert.True(Read(gif, w * h) == ((uint)w << 16 | (uint)h), $"{what}: {m.Bus.Read32(At("result")):X8}");
                for (var i = 0; i < w * h; i++)
                    Assert.True(m.Bus.Ram[Pixels + i] == indices[i], $"{what}: pixel {i % w}, {i / w} is {m.Bus.Ram[Pixels + i]}, not {indices[i]}");
                Assert.True(m.Bus.Ram[Pixels + w * h] == 0xEE, $"{what}: it wrote past its pixels");
                for (var i = 0; i < palette.Length; i++)
                    Assert.True(m.Bus.Read32(At("gif_pal") + (uint)i * 4) == palette[i], $"{what}: colour {i}");
                Assert.True(m.Bus.Read16(At("gif_clear")) == 0xFFFF, $"{what}: a see-through colour");
            }

            var random = new Random(68);
            uint[] Colours(int n) => [.. Enumerable.Range(0, n).Select(i => (uint)((i + 1) * 0x9E3779 & 0xFFFFFF))];
            byte[] Stretches(int w, int h, int colours)        // stretches of one colour, of what is above, and of noise
            {
                var p = new byte[w * h];
                for (var y = 0; y < h; y++)
                    for (var x = 0; x < w;)
                    {
                        int n = Math.Min(w - x, random.Next(1, 60)), how = random.Next(3); var c = (byte)random.Next(colours);
                        for (; n > 0; n--, x++) p[y * w + x] = how == 0 && y > 0 ? p[(y - 1) * w + x] : how == 1 ? c : (byte)random.Next(colours);
                    }
                return p;
            }
            byte[] Noise(int w, int h, int colours) { var p = new byte[w * h]; for (var i = 0; i < p.Length; i++) p[i] = (byte)random.Next(colours); return p; }

            foreach (var colours in new[] { 2, 4, 8, 16, 64, 256 })
            {
                var pal = Colours(colours);
                var picture = Stretches(211, 90, colours);
                Same($"{colours} colours", 211, 90, pal, picture);
                Same($"{colours} colours, interlaced", 211, 90, pal, picture, interlaced: true);
                Same($"{colours} colours of its own", 211, 90, pal, picture, own: true);
            }
            Same("noise that fills the table of codes, many times", 300, 200, Colours(256), Noise(300, 200, 256));
            Same("noise of two colours", 257, 129, Colours(2), Noise(257, 129, 2), interlaced: true);
            Same("one colour all over", 320, 100, Colours(16), [.. Enumerable.Repeat((byte)9, 320 * 100)]);
            Same("stripes", 100, 100, Colours(4), [.. Enumerable.Range(0, 100 * 100).Select(i => (byte)(i % 100 / 7 % 4))], interlaced: true);
            Same("a page's size", 520, 400, Colours(8), Stretches(520, 400, 8), own: true);
            Same("on a larger screen", 40, 30, Colours(16), Stretches(40, 30, 16), screen: (640, 480, 100, 50));
            foreach (var (w, h) in new[] { (1, 1), (2, 1), (1, 2), (5, 3), (3, 5), (7, 9), (9, 4), (17, 8) })
            {
                var picture = Noise(w, h, 16);
                Same($"{w} × {h}", w, h, Colours(16), picture);
                Same($"{w} × {h}, interlaced", w, h, Colours(16), picture, interlaced: true);
            }

            // Its see-through colour, when it names one
            var clear = OldPictureTests.Gif(8, 8, Colours(16), Noise(8, 8, 16));
            var ext = clear.AsSpan().IndexOf([(byte)0x21, (byte)0xF9, (byte)4]);
            (clear[ext + 3], clear[ext + 6]) = (1, 7);
            Assert.Equal(8u << 16 | 8, Read(clear, 64));
            Assert.True(m.Bus.Read16(At("gif_clear")) == 7);

            // Cut short: as far as it goes, the rest colour 0
            var whole = Stretches(200, 120, 256);
            var gifWhole = OldPictureTests.Gif(200, 120, Colours(256), whole);
            Assert.Equal(200u << 16 | 120, Read(gifWhole[..(gifWhole.Length * 6 / 10)], 200 * 120));
            for (var i = 0; i < 200 * 30; i++) Assert.True(m.Bus.Ram[Pixels + i] == whole[i], $"cut short: pixel {i}");
            Assert.Equal(0, m.Bus.Ram[Pixels + 200 * 120 - 1]);
            Assert.Equal(0xEE, m.Bus.Ram[Pixels + 200 * 120]);

            // Not one, and one with more pixels than there is room for
            Assert.Equal(0xFFFF_FFFF, Read([.. "PNG and not a GIF at all, whatever it says"u8], 1000));
            Assert.Equal(0xFFFF_FFFF, Read(gifWhole[..12], 200 * 120));
            Assert.Equal(0xFFFF_FFFF, Read(gifWhole, 200 * 120 - 1));
            Assert.Equal(0xEE, m.Bus.Ram[Pixels]);
        }
        finally { Directory.Delete(dir, true); }
    }

    // ── The app ─────────────────────────────────────────────────────────────────────────────────────────────

    // A page's picture as SVT's are (520 × 400, colours of its own): its four quarters in the colours given
    private static byte[] Quarters(uint topLeft, uint topRight, uint bottomLeft, uint bottomRight)
    {
        uint[] palette = [0x000000, Red, Green, Yellow, Blue, Magenta, Cyan, White];
        byte Of(uint c) => (byte)Array.IndexOf(palette, c);
        var p = new byte[520 * 400];
        for (var y = 0; y < 400; y++)
            for (var x = 0; x < 520; x++)
                p[y * 520 + x] = Of(y < 200 ? x < 260 ? topLeft : topRight : x < 260 ? bottomLeft : bottomRight);
        return OldPictureTests.Gif(520, 400, palette, p, own: true);
    }

    // A page as SVT's address answers with it: the pages before and after, and its sub-pages, each a picture and the
    // places on it that name a page
    private static string Page(int page, string prev, string next, params (byte[] Gif, (int X1, int Y1, int X2, int Y2, int To)[] Links)[] subs)
    {
        var json = new StringBuilder();
        json.Append("{\"status\":\"success\",\"data\":{\"pageNumber\":\"").Append(page).Append("\",\"prevPage\":\"").Append(prev)
            .Append("\",\"nextPage\":\"").Append(next).Append("\",\"subPages\":[");
        for (var i = 0; i < subs.Length; i++)
        {
            var name = $"{page}-{i + 1:00}";
            if (i > 0) json.Append(',');
            json.Append("{\"subPageNumber\":\"").Append(name).Append("\",\"gifAsBase64\":\"").Append(Convert.ToBase64String(subs[i].Gif))
                .Append("\",\"imageMap\":\"<map name=\\\"").Append(name).Append("\\\">");
            foreach (var (x1, y1, x2, y2, to) in subs[i].Links)
                json.Append("\\t<AREA SHAPE=\\\"RECT\\\" COORDS=\\\"").Append($"{x1},{y1},{x2},{y2}").Append("\\\" HREF=\\\"").Append(to).Append("\\\">\\n");
            json.Append("</map>\",\"altText\":\" ").Append(page).Append(" A page made up for a test\\n \\\"quoted\\\"\\n\"}");
        }
        return json.Append("],\"meta\":{\"updated\":\"2027-01-01T12:00:00.000Z\"}}}").ToString();
    }

    [Fact]
    public void It_fetches_a_page_shows_its_picture_and_goes_where_keys_links_and_the_bar_say()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-texttv-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "texttv.app"), Path.Combine(dir, "system", "apps", "texttv.app"));
        var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        File.WriteAllText(Path.Combine(dir, "system", "texttv.cfg"), $"tcp://127.0.0.1:{port}\n");

        // The server: page 100 of two sub-pages (the first one's red quarter names 377, its yellow one 401), 377 and
        // 401 of one, 250 that is there after 198 that is not, and 500 that it answers wrongly
        var nothing = Array.Empty<(int, int, int, int, int)>();
        string? Answer(int page) => page switch
        {
            100 => Page(100, "", "101", (Quarters(Red, Green, Blue, Yellow), [(0, 0, 260, 200, 377), (260, 200, 520, 400, 401)]),
                (Quarters(Magenta, Magenta, Magenta, Cyan), nothing)),
            377 => Page(377, "376", "401", (Quarters(Cyan, Cyan, Cyan, Cyan), nothing)),
            401 => Page(401, "377", "402", (Quarters(Yellow, Yellow, Green, Green), nothing)),
            250 => Page(250, "100", "300", (Quarters(Blue, Yellow, Blue, Yellow), nothing)),
            198 => "{\"status\":\"fail\",\"data\":{\"page\":\"198\",\"prevPage\":\"151\",\"nextPage\":\"250\"}}",
            _ => null,
        };
        var asked = new BlockingCollection<string>();
        _ = Task.Run(async () =>
        {
            try
            {
                while (true)
                {
                    using var peer = await server.AcceptTcpClientAsync();
                    var stream = peer.GetStream();
                    var reader = new StreamReader(stream, Encoding.ASCII);
                    var lines = new List<string>();
                    for (string? l; (l = await reader.ReadLineAsync()) is { Length: > 0 };) lines.Add(l);
                    if (lines.Count == 0) continue;
                    var words = lines[0].Split(' ');
                    var body = words.Length == 3 && words[0] == "GET" && words[1].StartsWith("/text-tv/api/") && int.TryParse(words[1][13..], out var page) ? Answer(page) : null;
                    var answer = body is null ? "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                        : $"HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {Encoding.UTF8.GetByteCount(body)}\r\nConnection: close\r\n\r\n{body}";
                    await stream.WriteAsync(Encoding.UTF8.GetBytes(answer));
                    asked.Add(string.Join("\n", lines));
                }
            }
            catch (Exception) { }                               // (the listener stopped)
        });
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Links = new NetLinks();
            m.Host.BootPath = "system/apps/texttv.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); if (i % 4 == 0) Thread.Sleep(1); } }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(4); m.Input.MouseButton(0, true); Frames(3); m.Input.MouseButton(0, false); Frames(3); }
            // What it asks the server for next: the request's lines
            string Asked()
            {
                for (var i = 0; i < 1500; i++)
                {
                    if (asked.TryTake(out var request)) return request;
                    Frames(1);
                }
                return "(nothing)";
            }
            // How many of the screen's pixels are exactly that colour, and their middle
            (int N, int X, int Y) Of(uint rgb)
            {
                int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight, n = 0; long sx = 0, sy = 0;
                for (var y = 0; y < h; y++)
                    for (var x = 0; x < w; x++)
                        if ((m.Screen[y * w + x] & 0xFFFFFF) == rgb) { n++; sx += x; sy += y; }
                return (n, n == 0 ? 0 : (int)(sx / n), n == 0 ? 0 : (int)(sy / n));
            }
            // The colour fills so much of the screen, waited for up to four seconds of the machine's time
            bool Sees(uint rgb, int least)
            {
                for (var i = 0; i < 240; i++)
                {
                    if (Of(rgb).N >= least) return true;
                    Frames(1);
                }
                return Of(rgb).N >= least;
            }
            // How many times the text is in memory; and said in the bar: once more than in the app itself (a text with
            // the page's number in it is there only when said), waited for up to two seconds of the machine's time
            int Times(string text)
            {
                var key = Encoding.UTF8.GetBytes(text);
                var ram = m.Bus.Ram;
                var n = 0;
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) n++;
                return n;
            }
            bool Says(string text, int own)
            {
                for (var i = 0; i < 120; i++)
                {
                    if (Times(text) > own) return true;
                    Frames(1);
                }
                return Times(text) > own;
            }

            var strange = Times("The answer was not a page");

            // Opened: page 100 asked for, as HTTP has it, with the host's name as the address names it
            var first = Asked().Split('\n');
            Assert.Equal("GET /text-tv/api/100 HTTP/1.0", first[0]);
            Assert.Contains("Host: 127.0.0.1", first);
            Assert.Contains("User-Agent: Nova68-TextTV", first);
            Assert.Contains("Connection: close", first);

            // Its picture: the four quarters, each where it is (made to fit the window: a quarter is thousands of pixels)
            Assert.True(Sees(Red, 4000), $"no page shown: {Of(Red).N} red pixels");
            var (_, rx, ry) = Of(Red);
            var (gn, gx, gy) = Of(Green);
            var (bn, bx, by) = Of(Blue);
            var (yn, yx, yy) = Of(Yellow);
            Assert.True(gn >= 4000 && bn >= 4000 && yn >= 4000, $"{gn} green, {bn} blue, {yn} yellow");
            Assert.True(gx > rx + 40 && Math.Abs(gy - ry) < 4, $"green at {gx}, {gy}, red at {rx}, {ry}");
            Assert.True(by > ry + 40 && Math.Abs(bx - rx) < 4, $"blue at {bx}, {by}, red at {rx}, {ry}");
            Assert.True(yx > bx + 40 && yy > gy + 40, $"yellow at {yx}, {yy}");
            Assert.True(Of(Magenta).N < 100);

            // Down: its second sub-page, with nothing asked for; Up: the first again; Space: round
            Key(0x51);
            Assert.True(Sees(Magenta, 12000));
            Assert.True(Of(Red).N < 100);
            Key(0x52);
            Assert.True(Sees(Red, 4000));
            m.Input.Text(" "); Frames(8);
            Assert.True(Sees(Magenta, 12000));
            m.Input.Text(" "); Frames(8);
            Assert.True(Sees(Red, 4000));
            Assert.False(asked.TryTake(out _));

            // A press on the place that names a page goes there (the red quarter: 377); one on a place that names none does nothing
            Click(gx, gy);
            Frames(30);
            Assert.False(asked.TryTake(out _));
            Click(rx, ry);
            Assert.StartsWith("GET /text-tv/api/377 ", Asked());
            Assert.True(Sees(Cyan, 30000));
            Assert.True(Of(Red).N < 100);

            // Right: the page after it that is there, as the answer named it; Left: the one before
            Key(0x4F);
            Assert.StartsWith("GET /text-tv/api/401 ", Asked());
            Assert.True(Sees(Yellow, 12000) && Sees(Green, 12000));
            Key(0x50);
            Assert.StartsWith("GET /text-tv/api/377 ", Asked());
            Assert.True(Sees(Cyan, 30000));

            // Three digits typed: that page. One that is not there: said, and Right goes to the next that is
            m.Input.Text("19"); Frames(12);
            Assert.False(asked.TryTake(out _));
            m.Input.Text("8"); Frames(12);
            Assert.StartsWith("GET /text-tv/api/198 ", Asked());
            Assert.True(Says("Page 198 is not there", 0));
            Assert.True(Of(Cyan).N < 100);
            Key(0x4F);
            Assert.StartsWith("GET /text-tv/api/250 ", Asked());
            Assert.True(Sees(Blue, 12000) && Sees(Yellow, 12000));

            // An answer that is not a page: said, and the page shown stays
            m.Input.Text("500"); Frames(12);
            Assert.StartsWith("GET /text-tv/api/500 ", Asked());
            Assert.True(Says("The answer was not a page", strange));
            Assert.True(Of(Blue).N >= 12000);

            // Home: page 100. R: fetched again, the sub-page shown kept
            Key(0x4A);
            Assert.StartsWith("GET /text-tv/api/100 ", Asked());
            Assert.True(Sees(Red, 4000));
            Key(0x51);
            Assert.True(Sees(Magenta, 12000));
            m.Input.Text("r"); Frames(8);
            Assert.StartsWith("GET /text-tv/api/100 ", Asked());
            Frames(60);
            Assert.True(Of(Magenta).N >= 12000 && Of(Red).N < 100);

            // The bar's < and >: the pages before and after (its window is where NovaOS opens an app's first)
            Click(215, 104);
            Assert.StartsWith("GET /text-tv/api/101 ", Asked());
            Assert.True(Says("The answer was not a page", strange));
            Click(158, 104);
            Assert.StartsWith("GET /text-tv/api/100 ", Asked());
            Assert.True(Sees(Red, 4000));

            // Its Home: page 100, from wherever
            m.Input.Text("377"); Frames(12);
            Assert.StartsWith("GET /text-tv/api/377 ", Asked());
            Assert.True(Sees(Cyan, 30000));
            Click(120, 104);
            Assert.StartsWith("GET /text-tv/api/100 ", Asked());
            Assert.True(Sees(Red, 4000));

            // In front, it is fetched again by itself after a minute
            Frames(3400);
            Assert.StartsWith("GET /text-tv/api/100 ", Asked());
        }
        finally
        {
            server.Stop();
            Directory.Delete(dir, true);
        }
    }
}
