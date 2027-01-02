using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A web page's pictures: the PNG reader, and what the host gives the Browser of one.</summary>
[Collection(nameof(CpuCollection))]
public class WebPictureTests
{
    // A PNG as the programs write them: greys (0), colours (2), a palette's (3), greys and colours with how much of
    // each is there (4, 6), of so many bits a sample; its rows told from those before them each in another of the
    // five ways, in order or in seven passes, packed in several pieces. A pixel's samples are what a sample gives
    internal static byte[] Png(int w, int h, int kind, int depth, Func<int, int, int[]> samples, uint[]? palette = null, byte[]? clear = null,
        bool interlaced = false, int pieces = 1, int cut = 0)
    {
        var count = kind switch { 0 or 3 => 1, 2 => 3, 4 => 2, _ => 4 };
        var bits = count * depth;
        var step = Math.Max(1, bits / 8);
        int[] x0 = [0, 4, 0, 2, 0, 1, 0], y0 = [0, 0, 4, 0, 2, 0, 1], dx = [8, 8, 4, 4, 2, 2, 1], dy = [8, 8, 8, 4, 4, 2, 2];
        if (!interlaced) (x0, y0, dx, dy) = ([0], [0], [1], [1]);
        var raw = new MemoryStream();
        var way = 0;
        for (var pass = 0; pass < x0.Length; pass++)
        {
            var across = (w - x0[pass] + dx[pass] - 1) / dx[pass];
            if (across <= 0) continue;
            var bytes = (across * bits + 7) / 8;
            var before = new byte[bytes];
            for (var y = y0[pass]; y < h; y += dy[pass])
            {
                var line = new byte[bytes];
                var at = 0;                                         // (in bits)
                for (var x = x0[pass]; x < w; x += dx[pass])
                    foreach (var s in samples(x, y))
                    {
                        if (depth == 16) (line[at >> 3], line[(at >> 3) + 1]) = ((byte)(s >> 8), (byte)s);
                        else if (depth == 8) line[at >> 3] = (byte)s;
                        else line[at >> 3] |= (byte)(s << 8 - depth - (at & 7));
                        at += depth;
                    }
                var told = way++ % 5;
                raw.WriteByte((byte)told);
                for (var i = 0; i < bytes; i++)
                {
                    int a = i >= step ? line[i - step] : 0, b = before[i], c = i >= step ? before[i - step] : 0;
                    int p = a + b - c, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - c);
                    var from = told switch { 0 => 0, 1 => a, 2 => b, 3 => (a + b) / 2, _ => pa <= pb && pa <= pc ? a : pb <= pc ? b : c };
                    raw.WriteByte((byte)(line[i] - from));
                }
                before = line;
            }
        }
        var packed = new MemoryStream();
        using (var zlib = new ZLibStream(packed, CompressionLevel.Optimal, true)) zlib.Write(raw.ToArray());
        var data = packed.ToArray();
        if (cut > 0) data = data[..^cut];

        var to = new MemoryStream();
        to.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        void Chunk(string name, byte[] body)
        {
            var head = new byte[4];
            BinaryPrimitives.WriteUInt32BigEndian(head, (uint)body.Length);
            to.Write(head);
            byte[] checkedBytes = [.. Encoding.ASCII.GetBytes(name), .. body];
            to.Write(checkedBytes);
            BinaryPrimitives.WriteUInt32BigEndian(head, ArchiveWriters.Crc32(checkedBytes));
            to.Write(head);
        }
        var header = new byte[13];
        BinaryPrimitives.WriteInt32BigEndian(header, w);
        BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(4), h);
        (header[8], header[9], header[12]) = ((byte)depth, (byte)kind, (byte)(interlaced ? 1 : 0));
        Chunk("IHDR", header);
        Chunk("tEXt", "Comment\0made up"u8.ToArray());
        if (palette is not null) Chunk("PLTE", [.. palette.SelectMany(c => new[] { (byte)(c >> 16), (byte)(c >> 8), (byte)c })]);
        if (clear is not null) Chunk("tRNS", clear);
        for (var piece = 0; piece < pieces; piece++)
            Chunk("IDAT", data[(data.Length * piece / pieces)..(data.Length * (piece + 1) / pieces)]);
        Chunk("IEND", []);
        return to.ToArray();
    }

    private static readonly uint[] Sixteen =
    [
        0x000000, 0xFFFFFF, 0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00, 0x00FFFF, 0xFF00FF,
        0x102030, 0x405060, 0x708090, 0xA0B0C0, 0xD0E0F0, 0x336699, 0x996633, 0x123456,
    ];

    [Theory]
    [InlineData(0, 1)]
    [InlineData(0, 2)]
    [InlineData(0, 4)]
    [InlineData(0, 8)]
    [InlineData(0, 16)]
    [InlineData(2, 8)]
    [InlineData(2, 16)]
    [InlineData(3, 1)]
    [InlineData(3, 2)]
    [InlineData(3, 4)]
    [InlineData(3, 8)]
    [InlineData(4, 8)]
    [InlineData(4, 16)]
    [InlineData(6, 8)]
    [InlineData(6, 16)]
    public void A_PNG_of_every_kind_is_read_its_rows_in_order_or_in_passes(int kind, int depth)
    {
        const int w = 37, h = 21;                           // (not a multiple of eight: the passes' last columns and rows)
        var most = (1 << depth) - 1;
        int[] Samples(int x, int y)
        {
            int a = (x * 7 + y * 13) % (most + 1), b = (x * 31 + y * 5 + 3) % (most + 1), c = (x * x + y * 3) % (most + 1), d = (x * 3 + y * 17) % (most + 1);
            return kind switch { 0 => [a], 3 => [a % Math.Min(most + 1, 16)], 2 => [a, b, c], 4 => [a, d], _ => [a, b, c, d] };
        }
        uint Expected(int x, int y, byte[]? clear)
        {
            var s = Samples(x, y);
            uint Byte(int v) => (uint)(depth switch { 1 => v * 255, 2 => v * 85, 4 => v * 17, 8 => v, _ => v >> 8 });
            switch (kind)
            {
                case 0:
                    return (clear is not null && s[0] == (clear[0] << 8 | clear[1]) ? 0 : 0xFF000000) | Byte(s[0]) * 0x010101;
                case 3:
                    return (clear is not null && s[0] < clear.Length ? (uint)clear[s[0]] << 24 : 0xFF000000) | Sixteen[s[0]];
                case 2:
                    var gone = clear is not null && s[0] == (clear[0] << 8 | clear[1]) && s[1] == (clear[2] << 8 | clear[3]) && s[2] == (clear[4] << 8 | clear[5]);
                    return (gone ? 0 : 0xFF000000) | Byte(s[0]) << 16 | Byte(s[1]) << 8 | Byte(s[2]);
                case 4:
                    return Byte(s[1]) << 24 | Byte(s[0]) * 0x010101;
                default:
                    return Byte(s[3]) << 24 | Byte(s[0]) << 16 | Byte(s[1]) << 8 | Byte(s[2]);
            }
        }
        // (what is named see-through: a grey, a colour, or how much of each of the palette's first colours)
        var named = Samples(5, 2);
        byte[]? see = kind switch
        {
            0 => [(byte)(named[0] >> 8), (byte)named[0]],
            2 => [(byte)(named[0] >> 8), (byte)named[0], (byte)(named[1] >> 8), (byte)named[1], (byte)(named[2] >> 8), (byte)named[2]],
            3 => [0, 128, 255],
            _ => null,
        };
        var palette = kind == 3 ? Sixteen[..Math.Min(most + 1, 16)] : null;
        foreach (var interlaced in new[] { false, true })
            foreach (var clear in new[] { null, see })
            {
                var png = Png(w, h, kind, depth, Samples, palette, clear, interlaced, pieces: 3);
                Assert.True(PngPicture.Is(png));
                var p = PngPicture.Read(png);
                Assert.Equal((w, h), (p.Width, p.Height));
                for (var y = 0; y < h; y++)
                    for (var x = 0; x < w; x++)
                        Assert.True(Expected(x, y, clear) == p.Pixels[y * w + x],
                            $"kind {kind}, {depth} bits{(interlaced ? ", in passes" : "")}: ({x}, {y}) is {p.Pixels[y * w + x]:X8}, not {Expected(x, y, clear):X8}");
            }
    }

    [Fact]
    public void A_PNG_cut_short_is_read_as_far_as_it_goes_and_what_is_no_PNG_is_told_so()
    {
        int[] Samples(int x, int y) => [x * 6, y * 11, 255 - x * 3, 255];
        var whole = Png(40, 20, 6, 8, Samples);
        var cut = PngPicture.Read(Png(40, 20, 6, 8, Samples, cut: 60));
        Assert.Equal((40, 20), (cut.Width, cut.Height));
        Assert.Equal(0xFF0000FFu, cut.Pixels[0]);                               // its first rows are there …
        Assert.Equal(0xFF060BFCu, cut.Pixels[41]);
        Assert.Equal(0u, cut.Pixels[^1]);                                       // … its last are not: see-through
        // cut anywhere, or spoilt: what there was of it, or told so; never another error
        for (var length = 8; length < whole.Length; length += 5)
            try { PngPicture.Read(whole[..length]); }
            catch (InvalidDataException) { }
        for (var at = 8; at < whole.Length; at += 3)
        {
            var spoilt = (byte[])whole.Clone();
            spoilt[at] ^= 0x5A;
            try { PngPicture.Read(spoilt); }
            catch (InvalidDataException) { }
        }
        Assert.False(PngPicture.Is("GIF89a and so on"u8.ToArray()));
        Assert.Throws<InvalidDataException>(() => PngPicture.Read("<html>"u8.ToArray()));
        Assert.Throws<InvalidDataException>(() => PngPicture.Read(Png(3, 3, 3, 8, (_, _) => [0])));               // (a palette's, with none)
        var huge = (byte[])whole.Clone();
        BinaryPrimitives.WriteInt32BigEndian(huge.AsSpan(16), 60_000);
        BinaryPrimitives.WriteInt32BigEndian(huge.AsSpan(20), 60_000);
        Assert.Throws<InvalidDataException>(() => PngPicture.Read(huge));       // (larger than is read: no memory taken for it)
    }

    // ── Fetched ─────────────────────────────────────────────────────────────────────────────────────────────

    // A server of pictures: each address its bytes and what it says they are; what was asked of it is kept
    private static async Task Server(System.Net.Sockets.TcpListener listener, Dictionary<string, (string Status, string Headers, byte[] Body)> has,
        List<string> asked, CancellationToken cancel)
    {
        while (!cancel.IsCancellationRequested)
        {
            using var client = await listener.AcceptTcpClientAsync(cancel);
            var stream = client.GetStream();
            var head = new StringBuilder();
            var one = new byte[1];
            while (!head.ToString().EndsWith("\r\n\r\n") && await stream.ReadAsync(one, cancel) > 0) head.Append((char)one[0]);
            lock (asked) asked.Add(head.ToString());
            var (status, headers, body) = has.TryGetValue(head.ToString().Split(' ')[1], out var there)
                ? there
                : ("404 Not Found", "Content-Type: text/html\r\n", "<h1>Gone</h1>"u8.ToArray());
            await stream.WriteAsync(Encoding.ASCII.GetBytes($"HTTP/1.1 {status}\r\n{headers}Content-Length: {body.Length}\r\n\r\n"), cancel);
            await stream.WriteAsync(body, cancel);
        }
    }

    [Fact]
    public async Task A_pages_picture_is_fetched_and_read_by_what_it_is_a_PNG_a_JPEG_or_a_GIF()
    {
        var png = Png(5, 3, 6, 8, (x, y) => [x * 50, y * 100, 7, x == 0 ? 0 : 255]);
        var jpeg = Convert.FromBase64String(OldPictureTests.JpegWhole);
        var gif = OldPictureTests.Gif(4, 2, [0x112233, 0xAABBCC], [0, 1, 1, 0, 1, 0, 0, 1]);
        var wide = Png(2400, 6, 2, 8, (x, _) => [x < 1200 ? 255 : 0, 0, x < 1200 ? 0 : 255]);
        var has = new Dictionary<string, (string, string, byte[])>
        {
            ["/p/a.png"] = ("200 OK", "Content-Type: image/png\r\n", png),
            ["/p/b"] = ("200 OK", "Content-Type: application/octet-stream\r\n", jpeg),          // (told by what it is, not by its name)
            ["/p/c.gif"] = ("200 OK", "Content-Type: image/gif\r\n", gif),
            ["/p/moved"] = ("302 Found", "Location: a.png\r\n", []),
            ["/p/round"] = ("301 Moved", "Location: /p/round\r\n", []),
            ["/p/wide.png"] = ("200 OK", "Content-Type: image/png\r\n", wide),
            ["/p/new.jpg.webp"] = ("200 OK", "Content-Type: image/webp\r\n", "RIFF\u0010\0\0\0WEBPVP8 "u8.ToArray()),
            ["/p/new.jpg"] = ("200 OK", "Content-Type: image/jpeg\r\n", jpeg),
            ["/p/only.webp"] = ("200 OK", "Content-Type: image/webp\r\n", "RIFF\u0010\0\0\0WEBPVP8 "u8.ToArray()),
            ["/p/page"] = ("200 OK", "Content-Type: text/html\r\n", "<p>No picture</p>"u8.ToArray()),
            ["/p/bad.png"] = ("200 OK", "Content-Type: image/png\r\n", png[..20]),
        };
        var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        using var cancel = new CancellationTokenSource(TimeSpan.FromSeconds(20));
        var asked = new List<string>();
        var server = Server(listener, has, asked, cancel.Token);
        try
        {
            var top = $"http://127.0.0.1:{((System.Net.IPEndPoint)listener.LocalEndpoint).Port}";
            INetPages pages = new NetPages();

            var a = await pages.PictureAsync(top + "/p/a.png", cancel.Token);
            Assert.Equal((5, 3), (a!.Width, a.Height));
            Assert.Equal([0x00000007u, 0xFF320007, 0xFF640007, 0xFF960007, 0xFFC80007], a.Pixels[..5]);      // (how much of each is there kept)
            Assert.Contains("\r\nAccept: image/png,image/jpeg,image/gif,", asked[^1]);
            Assert.DoesNotContain("Cookie", asked[^1]);

            var b = await pages.PictureAsync(top + "/p/b", cancel.Token);
            Assert.Equal((21, 13), (b!.Width, b.Height));
            Assert.All(b.Pixels, c => Assert.Equal(0xFFu, c >> 24));                                        // (a JPEG's are all there)
            Assert.InRange((int)(b.Pixels[0] >> 16 & 255), 35, 45);
            var c = await pages.PictureAsync(top + "/p/c.gif", cancel.Token);
            Assert.Equal([0xFF112233u, 0xFFAABBCC, 0xFFAABBCC, 0xFF112233], c!.Pixels[..4]);

            // Sent elsewhere: followed, not for ever. One of a newer kind whose name tells of the older it was made from: that one
            Assert.Equal((5, 3), (await pages.PictureAsync(top + "/p/moved", cancel.Token)) is { } moved ? (moved.Width, moved.Height) : (0, 0));
            Assert.Null(await pages.PictureAsync(top + "/p/round", cancel.Token));
            var older = await pages.PictureAsync(top + "/p/new.jpg.webp", cancel.Token);
            Assert.Equal((21, 13), (older!.Width, older.Height));
            Assert.StartsWith("GET /p/new.jpg HTTP/1.1\r\n", asked[^1]);
            Assert.Null(await pages.PictureAsync(top + "/p/only.webp", cancel.Token));

            // A large one is made smaller, its shape kept, each pixel the mean of those it covers
            var w = await pages.PictureAsync(top + "/p/wide.png", cancel.Token);
            Assert.Equal((NetPages.PictureMost, 3), (w!.Width, w.Height));
            Assert.Equal((0xFFFF0000u, 0xFF0000FFu), (w.Pixels[0], w.Pixels[^1]));

            // What is no picture, is damaged, is not there, or is not the web's: none
            Assert.Null(await pages.PictureAsync(top + "/p/page", cancel.Token));
            Assert.Null(await pages.PictureAsync(top + "/p/bad.png", cancel.Token));
            Assert.Null(await pages.PictureAsync(top + "/p/none.png", cancel.Token));
            Assert.Null(await pages.PictureAsync("gemini://a.b/c.png", cancel.Token));
            Assert.Null(await pages.PictureAsync("not an address", cancel.Token));
            listener.Stop();
            Assert.Null(await pages.PictureAsync(top + "/p/a.png", CancellationToken.None));
        }
        finally
        {
            cancel.Cancel();
            listener.Stop();
            try { await server; } catch (Exception) { }
        }
    }

    // ── The host's call ─────────────────────────────────────────────────────────────────────────────────────

    private sealed class Net : INetPages
    {
        public readonly List<string> Asked = [];
        public readonly Dictionary<string, OldPicture?> Has = [];
        public TaskCompletionSource? Gate;                              // (set: no picture comes until it is let through)
        public int Cancelled;

        public Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel) => Task.FromResult(new NetPage(url, NetPageKind.Page, "# Page\n"));
        public Task<NetPage> PutAsync(string folder, string name, byte[] bytes, CancellationToken cancel) => throw new NotSupportedException();

        public async Task<OldPicture?> PictureAsync(string url, CancellationToken cancel)
        {
            lock (Asked) Asked.Add(url);
            if (Gate is { } gate)
                try { await gate.Task.WaitAsync(cancel); }
                catch (OperationCanceledException) { Interlocked.Increment(ref Cancelled); throw; }
            return Has.GetValueOrDefault(url);
        }
    }

    private const uint HostBase = 0xFF05_0000;
    private const int At = 0x200000, Buffer = 0x210000;

    private static int Ask(Machine m, string url, int size = 0x40000, int mostWidth = 400, int mostHeight = 300)
    {
        Encoding.UTF8.GetBytes(url + "\0").CopyTo(m.Bus.Ram, At);
        m.Bus.Write32(HostBase + 4, At);
        m.Bus.Write32(HostBase + 8, Buffer);
        m.Bus.Write32(HostBase + 12, (uint)size);
        m.Bus.Write32(HostBase + 0x14, (uint)(mostWidth << 16 | mostHeight));
        m.Bus.Write32(HostBase, HostInterface.CmdNetPicture);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    private static int Until(Machine m, string url, int size = 0x40000, int mostWidth = 400, int mostHeight = 300)
    {
        for (var i = 0; i < 10_000; i++)
        {
            var r = Ask(m, url, size, mostWidth, mostHeight);
            if (r != 1) return r;
            Thread.Sleep(2);
        }
        return 1;
    }

    private static (int W, int H) Size(Machine m) =>
        (BinaryPrimitives.ReadUInt16BigEndian(m.Bus.Ram.AsSpan(Buffer)), BinaryPrimitives.ReadUInt16BigEndian(m.Bus.Ram.AsSpan(Buffer + 2)));

    private static uint Pixel(Machine m, int i) => BinaryPrimitives.ReadUInt32BigEndian(m.Bus.Ram.AsSpan(Buffer + 4 + i * 4));

    private static OldPicture Halves(int w, int h) =>
        new(w, h, [.. Enumerable.Range(0, w * h).Select(i => i % w < w / 2 ? 0xFFFF0000u : 0x800000FFu)], "PNG");

    [Fact]
    public void NETPICTURE_gives_a_picture_when_it_has_come_fitted_to_what_is_asked_and_keeps_it()
    {
        var net = new Net { Gate = new TaskCompletionSource() };
        net.Has["http://a.b/one.png"] = Halves(40, 20);
        net.Has["http://a.b/large.png"] = Halves(800, 200);
        net.Has["http://a.b/none.png"] = null;
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Net = net;

        // Asked for: being fetched, and only once however often it is asked again
        Assert.Equal(1, Ask(m, "http://a.b/one.png"));
        Assert.Equal(1, Ask(m, "http://a.b/one.png"));
        Assert.Equal(1, Ask(m, "http://a.b/none.png"));
        net.Gate.SetResult();
        Assert.Equal(4 + 40 * 20 * 4, Until(m, "http://a.b/one.png"));
        Assert.Equal((40, 20), Size(m));
        Assert.Equal((0xFFFF0000u, 0x800000FFu), (Pixel(m, 0), Pixel(m, 39)));         // (how much of it is there too)
        Assert.Equal(ErrNotPicture, Until(m, "http://a.b/none.png"));
        Assert.Equal(ErrNotPicture, Ask(m, "http://a.b/none.png"));                     // (and is not asked for again and again)
        Assert.Equal(["http://a.b/none.png", "http://a.b/one.png"], net.Asked.Order());        // (in any order)

        // Made smaller to fit what is asked, its shape kept; then to what the buffer holds; the one fetched serves both
        Assert.Equal(4 + 400 * 100 * 4, Until(m, "http://a.b/large.png"));
        Assert.Equal((400, 100), Size(m));
        Assert.Equal(4 + 200 * 50 * 4, Ask(m, "http://a.b/large.png", mostWidth: 200));
        Assert.Equal((200, 50), Size(m));
        Assert.Equal((0xFFFF0000u, 0x800000FFu), (Pixel(m, 0), Pixel(m, 199)));
        Assert.Equal(4 + 400 * 100 * 4, Ask(m, "http://a.b/large.png", mostHeight: 100));
        var small = Ask(m, "http://a.b/large.png", size: 4 + 10_000 * 4);
        var (w, h) = Size(m);
        Assert.Equal(4 + w * h * 4, small);
        Assert.InRange(w * h, 8_000, 10_000);
        Assert.InRange(w / (double)h, 3.9, 4.1);
        Assert.Equal(3, net.Asked.Count);

        // What cannot be asked
        Assert.Equal(HostInterface.ErrBadArgument, Ask(m, "http://a.b/one.png", size: 4));
        Assert.Equal(HostInterface.ErrBadArgument, Ask(m, "http://a.b/one.png", mostWidth: 0));
        Assert.Equal(HostInterface.ErrBadArgument, Ask(m, ""));
        m.Host.Net = null;
        Assert.Equal(HostInterface.ErrNoNet, Ask(m, "http://a.b/one.png"));
    }

    private const int ErrNotPicture = HostInterface.ErrNotPicture;

    [Fact]
    public void A_few_pictures_are_fetched_at_once_and_another_page_asked_for_lets_go_of_those_still_coming()
    {
        var net = new Net { Gate = new TaskCompletionSource() };
        for (var i = 0; i < 12; i++) net.Has[$"http://a.b/{i}.png"] = Halves(8 + i, 4);
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Net = net;
        for (var i = 0; i < 12; i++) Assert.Equal(1, Ask(m, $"http://a.b/{i}.png"));
        int Count() { lock (net.Asked) return net.Asked.Count; }
        for (var i = 0; i < 5000 && Count() < 6; i++) Thread.Sleep(2);            // (begun in the background: when they have)
        Thread.Sleep(50);
        Assert.Equal(6, Count());                                               // (the others wait their turn)

        // Another page: those still coming are let go …
        Encoding.UTF8.GetBytes("gemini://a.b/next\0").CopyTo(m.Bus.Ram, At);
        m.Bus.Write32(HostBase + 4, At);
        m.Bus.Write32(HostBase + 8, Buffer);
        m.Bus.Write32(HostBase + 12, 0x1000);
        m.Bus.Write32(HostBase + 0x14, 0);
        m.Bus.Write32(HostBase, HostInterface.CmdNetGet);
        Assert.Equal(1, (int)m.Bus.Read32(HostBase + 0x10));
        for (var i = 0; i < 5000 && Volatile.Read(ref net.Cancelled) < 6; i++) Thread.Sleep(2);
        Assert.Equal(6, net.Cancelled);

        // … and one of them asked for again is fetched again, and comes
        net.Gate = null;
        Assert.Equal(4 + 8 * 4 * 4, Until(m, "http://a.b/0.png"));
        Assert.Equal(7, net.Asked.Count);
        for (var i = 1; i < 12; i++) Assert.Equal(4 + (8 + i) * 4 * 4, Until(m, $"http://a.b/{i}.png"));
        Assert.Equal(18, net.Asked.Count);
        Assert.Equal(4 + 8 * 4 * 4, Ask(m, "http://a.b/0.png"));                // (kept: there at once, not fetched again)
        Assert.Equal(18, net.Asked.Count);
    }
}
