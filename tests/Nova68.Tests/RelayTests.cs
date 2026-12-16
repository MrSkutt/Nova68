using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Net.WebSockets;
using System.Text;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>Asking before a program connects (AskingLinks), and the relay for the web version.</summary>
public sealed class RelayTests : IDisposable
{
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(10);
    private readonly TcpListener _server = new(IPAddress.Loopback, 0);

    public RelayTests() => _server.Start();

    public void Dispose() => _server.Stop();

    private int ServerPort => ((IPEndPoint)_server.LocalEndpoint).Port;

    private static void Until(Func<bool> done)
    {
        var end = DateTime.UtcNow + Patience;
        while (!done())
        {
            Assert.True(DateTime.UtcNow < end, "it never happened");
            Thread.Sleep(5);
        }
    }

    // ── Asking first ──

    [Fact]
    public void A_place_not_allowed_waits_for_the_answer_keeping_what_is_written()
    {
        var links = new AskingLinks(new NetLinks(), new NetPermissions());
        var link = links.Connect("127.0.0.1", ServerPort, false, false);
        Assert.Equal(NetLinkState.Connecting, link.State);
        Assert.Equal(11, link.Write("NICK nova\r\n"u8));                   // (kept until it is made)
        var question = links.NextQuestion();
        Assert.NotNull(question);
        Assert.Equal(("127.0.0.1", ServerPort, false), (question.Host, question.Port, question.Tls));
        Assert.Contains($"127.0.0.1, port {ServerPort}", question.Text);
        Assert.False(_server.Pending());                                    // nothing made yet

        links.Answer(question, NetAnswer.Allow);
        Assert.Null(links.NextQuestion());
        using var peer = _server.AcceptTcpClient();
        var buffer = new byte[11];
        peer.GetStream().ReadExactly(buffer);
        Assert.Equal("NICK nova\r\n", Encoding.ASCII.GetString(buffer));
        Until(() => link.State == NetLinkState.Open);
        link.Dispose();

        using var again = links.Connect("127.0.0.1", ServerPort, false, false);   // allowed now: not asked again
        Assert.Null(links.NextQuestion());
        using var second = _server.AcceptTcpClient();
    }

    [Fact]
    public void Refused_the_program_gets_ERR_ACCESS_and_is_not_asked_again_and_always_is_kept()
    {
        var permissions = new NetPermissions();
        var links = new AskingLinks(new NetLinks(), permissions);
        var kept = 0;
        links.PermissionsChanged += () => kept++;
        var ram = new byte[0x1000];
        using var host = new HostInterface(ram) { Links = links };
        int Call(uint command, uint a0, uint a1 = 0, uint a2 = 0)
        {
            host.Write(HostInterface.Arg0, a0, 4);
            host.Write(HostInterface.Arg1, a1, 4);
            host.Write(HostInterface.Arg2, a2, 4);
            host.Write(HostInterface.Command, command, 4);
            return (int)host.Read(HostInterface.Result, 4);
        }
        Encoding.ASCII.GetBytes($"tcp://bbs.example.org:23\0").CopyTo(ram, 0x100);
        var h = Call(HostInterface.CmdOpen, 0x100);
        Assert.Equal(0, Call(HostInterface.CmdNetState, (uint)h));                 // being made, as far as it can tell
        links.Answer(links.NextQuestion()!, NetAnswer.Deny);
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdNetState, (uint)h));
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdRead, (uint)h, 0x200, 16));
        Call(HostInterface.CmdClose, (uint)h);
        h = Call(HostInterface.CmdOpen, 0x100);
        Assert.Null(links.NextQuestion());                                         // refused already
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdNetState, (uint)h));
        Call(HostInterface.CmdClose, (uint)h);

        using var closed = links.Connect("irc.example.org", 6697, true, false);   // closed while it waits: not asked
        closed.Dispose();
        Assert.Null(links.NextQuestion());

        var link = links.Connect("127.0.0.1", ServerPort, false, false);
        links.Answer(links.NextQuestion()!, NetAnswer.AlwaysAllow);
        Assert.Equal(1, kept);
        using (_server.AcceptTcpClient()) link.Dispose();
        var json = permissions.ToJson();
        Assert.Contains($"\"127.0.0.1:{ServerPort}\"", json);
        var back = NetPermissions.FromJson(json);
        Assert.True(back.IsAllowed("127.0.0.1", ServerPort));
        Assert.False(back.IsAllowed("bbs.example.org", 23));                       // (a refusal lasts until the host starts again)
        Assert.True(NetPermissions.FromJson("""{ "ask": false }""").IsAllowed("anywhere.example", 25));
        Assert.False(NetPermissions.FromJson("not json").IsAllowed("anywhere.example", 25));
    }

    // ── The relay ──

    private static async Task<(ClientWebSocket Ws, string First)> Open(int relayPort, string query, string? origin = null)
    {
        var ws = new ClientWebSocket();
        if (origin is not null) ws.Options.SetRequestHeader("Origin", origin);
        using var timeout = new CancellationTokenSource(Patience);
        await ws.ConnectAsync(new Uri($"ws://127.0.0.1:{relayPort}/relay/connect?{query}"), timeout.Token);
        var buffer = new byte[256];
        var r = await ws.ReceiveAsync(buffer, timeout.Token);
        return (ws, r.MessageType == WebSocketMessageType.Text ? Encoding.UTF8.GetString(buffer, 0, r.Count) : "(binary)");
    }

    [Fact]
    public async Task The_relay_carries_bytes_both_ways_and_closes_when_the_other_end_does()
    {
        var options = new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Ports = PortSet.Parse($"{ServerPort}"), Private = true };
        await using var relay = new RelayServer(options);
        relay.Start();
        var (ws, first) = await Open(relay.Port, $"host=127.0.0.1&port={ServerPort}", origin: $"http://127.0.0.1:{relay.Port}");
        using var _ = ws;
        Assert.Equal("ok", first);
        using var peer = await _server.AcceptTcpClientAsync();
        var stream = peer.GetStream();
        using var timeout = new CancellationTokenSource(Patience);
        await ws.SendAsync("PING :x\r\n"u8.ToArray(), WebSocketMessageType.Binary, true, timeout.Token);
        var got = new byte[9];
        await stream.ReadExactlyAsync(got, timeout.Token);
        Assert.Equal("PING :x\r\n", Encoding.ASCII.GetString(got));
        await stream.WriteAsync("PONG :x\r\n"u8.ToArray(), timeout.Token);
        var buffer = new byte[64];
        var r = await ws.ReceiveAsync(buffer, timeout.Token);
        Assert.Equal(WebSocketMessageType.Binary, r.MessageType);
        Assert.Equal("PONG :x\r\n", Encoding.ASCII.GetString(buffer, 0, r.Count));
        peer.Client.Shutdown(SocketShutdown.Send);
        r = await ws.ReceiveAsync(buffer, timeout.Token);
        Assert.Equal(WebSocketMessageType.Close, r.MessageType);
    }

    [Fact]
    public async Task The_relay_refuses_ports_not_allowed_its_own_network_and_other_sites_pages()
    {
        var options = new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Ports = PortSet.Parse($"23,{ServerPort}") };
        await using var relay = new RelayServer(options);
        relay.Start();

        var (ws, first) = await Open(relay.Port, "host=mail.example.org&port=25");
        Assert.StartsWith("error -3 port 25 is not one this relay connects to", first);
        ws.Dispose();
        (ws, first) = await Open(relay.Port, $"host=127.0.0.1&port={ServerPort}");                 // the server's own
        Assert.StartsWith("error -3 not into the server's own network", first);
        ws.Dispose();
        (ws, first) = await Open(relay.Port, "host=localhost&port=23");
        Assert.StartsWith("error -3", first);
        ws.Dispose();
        Assert.False(_server.Pending());

        await Assert.ThrowsAsync<WebSocketException>(() => Open(relay.Port, "host=irc.example.org&port=23", origin: "https://elsewhere.example"));
        await using (var open = new RelayServer(options with { Origins = ["https://elsewhere.example"] }))
        {
            open.Start();
            (ws, first) = await Open(open.Port, "host=localhost&port=23", origin: "https://elsewhere.example/");
            Assert.StartsWith("error -3", first);                                   // (let in: then its own network refused)
            ws.Dispose();
        }

        using var http = new HttpClient();
        var about = await http.GetStringAsync($"http://127.0.0.1:{relay.Port}/relay/");
        Assert.StartsWith("Nova 68 relay", about);
        Assert.Contains($"ports 23,{ServerPort}", about);
    }

    [Fact]
    public async Task The_browsers_pages_come_through_the_relay_and_what_it_refuses_is_a_page()
    {
        var gemini = new TcpListener(IPAddress.Loopback, 0);
        gemini.Start();
        var geminiPort = ((IPEndPoint)gemini.LocalEndpoint).Port;
        try
        {
            var options = new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0), Ports = PortSet.Parse($"{ServerPort},{geminiPort}"), Private = true };
            await using var relay = new RelayServer(options);
            relay.Start();
            var pages = new NetPages(new RelayConnector($"ws://127.0.0.1:{relay.Port}/relay/connect"));
            using var timeout = new CancellationTokenSource(Patience);

            var gopher = Task.Run(async () =>
            {
                using var peer = await _server.AcceptTcpClientAsync();
                var stream = peer.GetStream();
                var reader = new StreamReader(stream, Encoding.ASCII);
                Assert.Equal("/about", await reader.ReadLineAsync());
                await stream.WriteAsync("iHello from Gopher\t\terror.host\t1\r\n.\r\n"u8.ToArray());
            });
            var page = await pages.FetchAsync($"gopher://127.0.0.1:{ServerPort}/1/about", null, timeout.Token);
            await gopher;
            Assert.Contains("Hello from Gopher", page.Markdown);

            using var key = RSA.Create(2048);
            using var made = new CertificateRequest("CN=localhost", key, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1)
                .CreateSelfSigned(DateTimeOffset.Now.AddDays(-1), DateTimeOffset.Now.AddDays(1));
            using var certificate = X509CertificateLoader.LoadPkcs12(made.Export(X509ContentType.Pkcs12, "nova"), "nova");
            var serving = Task.Run(async () =>
            {
                using var peer = await gemini.AcceptTcpClientAsync();
                await using var tls = new SslStream(peer.GetStream());
                await tls.AuthenticateAsServerAsync(certificate);          // (signed by itself, as Gemini's are)
                var reader = new StreamReader(tls, Encoding.UTF8);
                Assert.Equal($"gemini://127.0.0.1:{geminiPort}/", await reader.ReadLineAsync());
                await tls.WriteAsync("20 text/gemini\r\n# A Gemini capsule\nthrough the relay\n"u8.ToArray());
            });
            page = await pages.FetchAsync($"gemini://127.0.0.1:{geminiPort}/", null, timeout.Token);
            await serving;
            Assert.Contains("# A Gemini capsule", page.Markdown);
            Assert.Contains("through the relay", page.Markdown);

            page = await pages.FetchAsync("ftp://127.0.0.1/", null, timeout.Token);   // port 21: not allowed
            Assert.Contains("Could not connect", page.Markdown);
            Assert.Contains("port 21 is not one this relay connects to", page.Markdown);
        }
        finally { gemini.Stop(); }
    }

    [Theory]
    [InlineData("127.0.0.1", true)]
    [InlineData("10.1.2.3", true)]
    [InlineData("172.20.0.5", true)]
    [InlineData("192.168.1.10", true)]
    [InlineData("169.254.0.1", true)]
    [InlineData("100.100.1.1", true)]
    [InlineData("0.0.0.0", true)]
    [InlineData("::1", true)]
    [InlineData("fd00::1", true)]
    [InlineData("fe80::1", true)]
    [InlineData("::ffff:192.168.0.1", true)]
    [InlineData("64:ff9b::c0a8:0001", true)]
    [InlineData("8.8.8.8", false)]
    [InlineData("172.32.0.1", false)]
    [InlineData("2a00:1450:4001::1", false)]
    public void Addresses_of_ones_own_network_are_told_apart(string address, bool own) =>
        Assert.Equal(own, RelayServer.IsPrivate(IPAddress.Parse(address)));

    [Fact]
    public void Ports_are_read_as_ones_and_ranges() =>
        Assert.Equal([true, true, true, false, true, false],
            new[] { 23, 6660, 6669, 6670, 6697, 80 }.Select(PortSet.Parse(RelayOptions.DefaultPorts).Contains));
}
