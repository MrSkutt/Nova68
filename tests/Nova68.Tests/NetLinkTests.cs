using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using Nova68.Basic;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Connections over the net (HOST_OPEN of tcp:// and tls://, NETSTATE), against a server on this computer.</summary>
[Collection(nameof(CpuCollection))]
public sealed class NetLinkTests : IDisposable
{
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(10);
    private readonly byte[] _ram = new byte[0x10000];
    private readonly HostInterface _host;
    private readonly TcpListener _server = new(IPAddress.Loopback, 0);

    public NetLinkTests()
    {
        _host = new HostInterface(_ram) { Links = new NetLinks() };
        _server.Start();
    }

    public void Dispose()
    {
        _host.Dispose();
        _server.Stop();
    }

    private int Port => ((IPEndPoint)_server.LocalEndpoint).Port;

    private int Call(uint command, uint a0 = 0, uint a1 = 0, uint a2 = 0)
    {
        _host.Write(HostInterface.Arg0, a0, 4);
        _host.Write(HostInterface.Arg1, a1, 4);
        _host.Write(HostInterface.Arg2, a2, 4);
        _host.Write(HostInterface.Command, command, 4);
        return (int)_host.Read(HostInterface.Result, 4);
    }

    private uint Str(uint address, string s)
    {
        Encoding.UTF8.GetBytes(s + "\0").CopyTo(_ram, (int)address);
        return address;
    }

    // Asks until it holds (the connection works on tasks of its own)
    private static void Until(Func<bool> done)
    {
        var end = DateTime.UtcNow + Patience;
        while (!done())
        {
            Assert.True(DateTime.UtcNow < end, "it never happened");
            Thread.Sleep(5);
        }
    }

    private static string ReadLine(Stream s)
    {
        var bytes = new List<byte>();
        for (int b; (b = s.ReadByte()) >= 0 && b != '\n';) bytes.Add((byte)b);
        return Encoding.ASCII.GetString([.. bytes]);
    }

    [Fact]
    public void A_connection_is_read_and_written_and_ends_when_the_other_end_closes()
    {
        var h = Call(HostInterface.CmdOpen, Str(0x100, $"tcp://127.0.0.1:{Port}"));
        Assert.InRange(h, 1, HostInterface.MaxFiles);
        using var peer = _server.AcceptTcpClient();
        var stream = peer.GetStream();
        Until(() => Call(HostInterface.CmdNetState, (uint)h) >> 24 == (int)NetLinkState.Open);

        Assert.Equal(0, Call(HostInterface.CmdRead, (uint)h, 0x200, 16));            // nothing has come: 0, at once
        Encoding.ASCII.GetBytes("NICK nova\r\n").CopyTo(_ram, 0x300);
        Assert.Equal(11, Call(HostInterface.CmdWrite, (uint)h, 0x300, 11));
        Assert.Equal("NICK nova\r", ReadLine(stream));

        stream.Write("PING :here\r\n"u8);
        Until(() => (Call(HostInterface.CmdNetState, (uint)h) & 0xFFFFFF) == 12);
        Assert.Equal(1 << 24 | 12, Call(HostInterface.CmdNetState, (uint)h));
        Assert.Equal(5, Call(HostInterface.CmdRead, (uint)h, 0x200, 5));
        Assert.Equal(7, Call(HostInterface.CmdRead, (uint)h, 0x205, 16));
        Assert.Equal("PING :here\r\n", Encoding.ASCII.GetString(_ram, 0x200, 12));
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdSeek, (uint)h, 0, 0));  // (no places in it)

        stream.Write("bye"u8);
        peer.Client.Shutdown(SocketShutdown.Send);
        Until(() => Call(HostInterface.CmdNetState, (uint)h) >> 24 == (int)NetLinkState.Closed);
        Assert.Equal(2 << 24 | 3, Call(HostInterface.CmdNetState, (uint)h));     // closed, what it sent still there
        Assert.Equal(3, Call(HostInterface.CmdRead, (uint)h, 0x200, 16));
        Assert.Equal(HostInterface.ErrClosed, Call(HostInterface.CmdRead, (uint)h, 0x200, 16));
        Assert.Equal(HostInterface.ErrClosed, Call(HostInterface.CmdWrite, (uint)h, 0x300, 4));
        Assert.Equal(0, Call(HostInterface.CmdClose, (uint)h));
        Assert.Equal(HostInterface.ErrBadHandle, Call(HostInterface.CmdNetState, (uint)h));
    }

    [Fact]
    public void Close_sends_what_is_still_to_go_first()
    {
        var h = Call(HostInterface.CmdOpen, Str(0x100, $"tcp://localhost:{Port}"));
        Encoding.ASCII.GetBytes("QUIT :later\r\n").CopyTo(_ram, 0x300);
        Assert.Equal(13, Call(HostInterface.CmdWrite, (uint)h, 0x300, 13));         // (written while it is being made)
        Assert.Equal(0, Call(HostInterface.CmdClose, (uint)h));
        using var peer = _server.AcceptTcpClient();
        var stream = peer.GetStream();
        Assert.Equal("QUIT :later\r", ReadLine(stream));
        Assert.Equal(-1, stream.ReadByte());                                          // and then it is closed
    }

    [Fact]
    public void Connections_and_files_share_the_handles_and_a_reset_closes_them()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-net").FullName;
        try
        {
            _host.Mount(dir);
            var file = Call(HostInterface.CmdOpen, Str(0x100, "a.txt"), HostInterface.ModeWrite);
            var link = Call(HostInterface.CmdOpen, Str(0x100, $"tcp://127.0.0.1:{Port}"));
            Assert.Equal(file + 1, link);
            Assert.Equal(HostInterface.ErrBadHandle, Call(HostInterface.CmdNetState, (uint)file));
            using var peer = _server.AcceptTcpClient();
            _host.Reset();
            Assert.Equal(-1, peer.GetStream().ReadByte());                            // closed by the reset
            Assert.Equal(HostInterface.ErrBadHandle, Call(HostInterface.CmdNetState, (uint)link));
        }
        finally
        {
            _host.Mount(null);
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void An_address_that_is_wrong_no_net_and_no_one_answering()
    {
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdOpen, Str(0x100, "tcp://127.0.0.1")));        // no port
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdOpen, Str(0x100, "tcp://127.0.0.1:99999")));
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdOpen, Str(0x100, "tcp://127.0.0.1:80/page")));
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdOpen, Str(0x100, $"tcp://127.0.0.1:{Port}"), 7));

        var closed = new TcpListener(IPAddress.Loopback, 0);
        closed.Start();
        var port = ((IPEndPoint)closed.LocalEndpoint).Port;
        closed.Stop();                                                                  // (a port no one listens on)
        var h = Call(HostInterface.CmdOpen, Str(0x100, $"tcp://127.0.0.1:{port}"));
        Assert.InRange(h, 1, HostInterface.MaxFiles);
        Until(() => Call(HostInterface.CmdNetState, (uint)h) < 0);
        Assert.Equal(HostInterface.ErrNotFound, Call(HostInterface.CmdNetState, (uint)h));
        Assert.Equal(HostInterface.ErrNotFound, Call(HostInterface.CmdRead, (uint)h, 0x200, 4));
        Assert.Equal(0, Call(HostInterface.CmdClose, (uint)h));

        using var offline = new HostInterface(_ram);                                    // (as in a web browser)
        offline.Write(HostInterface.Arg0, Str(0x100, $"tls://127.0.0.1:{Port}"), 4);
        offline.Write(HostInterface.Command, HostInterface.CmdOpen, 4);
        Assert.Equal(HostInterface.ErrNoNet, (int)offline.Read(HostInterface.Result, 4));
    }

    [Fact]
    public async Task Tls_trusts_a_certificate_signed_by_itself_only_when_asked()
    {
        using var key = RSA.Create(2048);
        var request = new CertificateRequest("CN=localhost", key, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        using var made = request.CreateSelfSigned(DateTimeOffset.Now.AddDays(-1), DateTimeOffset.Now.AddDays(1));
        using var certificate = X509CertificateLoader.LoadPkcs12(made.Export(X509ContentType.Pkcs12, "nova"), "nova");

        var serving = Task.Run(async () =>
        {
            for (var i = 0; i < 2; i++)
            {
                using var peer = await _server.AcceptTcpClientAsync();
                await using var tls = new SslStream(peer.GetStream());
                try
                {
                    await tls.AuthenticateAsServerAsync(certificate);
                    var line = ReadLine(tls);
                    await tls.WriteAsync(Encoding.ASCII.GetBytes("you said " + line + "\n"));
                    await tls.FlushAsync();
                    ReadLine(tls);                                                      // (until it closes)
                }
                catch (Exception) { }                                                   // (the first one does not trust it)
            }
        });

        var strict = Call(HostInterface.CmdOpen, Str(0x100, $"tls://localhost:{Port}"));
        Until(() => Call(HostInterface.CmdNetState, (uint)strict) < 0);
        Assert.Equal(HostInterface.ErrAccess, Call(HostInterface.CmdNetState, (uint)strict));
        Call(HostInterface.CmdClose, (uint)strict);

        var h = Call(HostInterface.CmdOpen, Str(0x100, $"tls://localhost:{Port}"), HostInterface.ModeAnyCertificate);
        Encoding.ASCII.GetBytes("hello\n").CopyTo(_ram, 0x300);
        Assert.Equal(6, Call(HostInterface.CmdWrite, (uint)h, 0x300, 6));
        Until(() => (Call(HostInterface.CmdNetState, (uint)h) & 0xFFFFFF) == 15);
        Assert.Equal(15, Call(HostInterface.CmdRead, (uint)h, 0x200, 64));
        Assert.Equal("you said hello\n", Encoding.ASCII.GetString(_ram, 0x200, 15));
        Call(HostInterface.CmdClose, (uint)h);
        await serving.WaitAsync(Patience);
    }

    // Connections played here: ssh:// asked for, its size, what is written
    private sealed class FakeLinks : INetLinks
    {
        public readonly List<string> Asked = [];
        public readonly FakeLink Link = new();
        public INetLink Connect(string host, int port, bool tls, bool anyCertificate) { Asked.Add($"tcp {host}:{port}"); return Link; }
        public INetLink ConnectSsh(string user, string host, int port, int cols, int rows)
        {
            Asked.Add($"ssh {user}@{host}:{port} {cols}x{rows}");
            return Link;
        }
    }

    private sealed class FakeLink : INetLink
    {
        public readonly List<byte> Written = [];
        public readonly List<string> Sizes = [];
        public NetLinkState State => NetLinkState.Open;
        public int Error => 0;
        public int Waiting => 0;
        public int Read(Span<byte> into) => 0;
        public int Write(ReadOnlySpan<byte> bytes) { lock (Written) Written.AddRange(bytes); return bytes.Length; }
        public void Resize(int cols, int rows) => Sizes.Add($"{cols}x{rows}");
        public void Dispose() { }
    }

    [Fact]
    public void An_ssh_address_asks_for_an_SSH_session_its_size_and_NETSIZE_tells_a_new_one()
    {
        var links = new FakeLinks();
        using var host = new HostInterface(_ram) { Links = new AskingLinks(links, NetPermissions.FromJson("{ \"ask\": false }")) };
        int Call(uint command, uint a0 = 0, uint a1 = 0, uint a2 = 0)
        {
            host.Write(HostInterface.Arg0, a0, 4);
            host.Write(HostInterface.Arg1, a1, 4);
            host.Write(HostInterface.Arg2, a2, 4);
            host.Write(HostInterface.Command, command, 4);
            return (int)host.Read(HostInterface.Result, 4);
        }
        var h = Call(HostInterface.CmdOpen, Str(0x100, "ssh://ada@nova.example:2222"), 0, 100u << 16 | 30);
        Assert.InRange(h, 1, HostInterface.MaxFiles);
        Assert.Equal(0, Call(HostInterface.CmdNetSize, (uint)h, 120, 40));
        Assert.Equal(["120x40"], links.Link.Sizes);
        Call(HostInterface.CmdClose, (uint)h);
        h = Call(HostInterface.CmdOpen, Str(0x100, "ssh://bo@nova.example"), 0, 7);   // (a size that is none: 80 × 24)
        Call(HostInterface.CmdClose, (uint)h);
        Assert.Equal(["ssh ada@nova.example:2222 100x30", "ssh bo@nova.example:22 80x24"], links.Asked);
        Assert.Equal(HostInterface.ErrBadArgument, Call(HostInterface.CmdOpen, Str(0x100, "ssh://nova.example")));   // (whose?)
        Assert.Equal(HostInterface.ErrBadHandle, Call(HostInterface.CmdNetSize, 9, 80, 24));

        using var web = new HostInterface(_ram) { Links = new NetLinks() };            // a host without SSH
        web.Write(HostInterface.Arg0, Str(0x100, "ssh://ada@nova.example"), 4);
        web.Write(HostInterface.Command, HostInterface.CmdOpen, 4);
        var w = (int)web.Read(HostInterface.Result, 4);
        web.Write(HostInterface.Arg0, (uint)w, 4);
        web.Write(HostInterface.Command, HostInterface.CmdNetState, 4);
        Assert.Equal(HostInterface.ErrNoNet, (int)web.Read(HostInterface.Result, 4));
    }

    private const uint Mailbox = 0x03F0_0000;

    [Fact]
    public async Task Basic_opens_a_connection_prints_with_cr_lf_reads_its_lines_and_sees_its_end()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-net").FullName;
        try
        {
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, $"""
                OPEN NET 1, "tcp://127.0.0.1:{Port}"
                PRINT #1, "NICK nova"
                INPUT #1, A$
                LOKE {Mailbox}, LEN(A$)
                DO : WAIT VBL : LOOP UNTIL LOC(1) >= 8
                LOKE {Mailbox + 4}, LOC(1)
                INPUT #1, B$
                LOKE {Mailbox + 8}, ASC(B$) : LOKE {Mailbox + 12}, LOC(1)
                LOKE {Mailbox + 28}, EOF(1)
                INPUT #1, C$
                LOKE {Mailbox + 16}, LEN(C$) + 100 : LOKE {Mailbox + 32}, EOF(1)
                CLOSE 1
                ON ERROR GOTO Oops
                OPEN NET 2, "tcp://nowhere"
                LOKE {Mailbox + 24}, 1
                DO : WAIT VBL : LOOP
                Oops:
                LOKE {Mailbox + 20}, LEN(ERR$)
                LOKE {Mailbox + 24}, 2
                DO : WAIT VBL : LOOP
                """);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(FindRoot(), "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Links = new NetLinks();
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();

            TcpClient? peer = null;
            var accepting = _server.AcceptTcpClientAsync();
            var step = 0;
            var end = DateTime.UtcNow + Patience;
            while (m.Bus.Read32(Mailbox + 24) == 0)
            {
                Assert.True(DateTime.UtcNow < end, $"the program got no further (step {step})");
                m.RunFrame();
                Thread.Sleep(2);
                if (step == 0 && accepting.IsCompleted)
                {
                    peer = await accepting;
                    Assert.Equal("NICK nova\r", ReadLine(peer.GetStream()));      // PRINT #'s line end: CR LF
                    peer.GetStream().Write("PING :x\r\n"u8);                         // (INPUT # waits for it)
                    step = 1;
                }
                else if (step == 1 && m.Bus.Read32(Mailbox) != 0)
                {
                    peer!.GetStream().Write("Hello\nab"u8);
                    step = 2;
                }
                else if (step == 2 && m.Bus.Read32(Mailbox + 12) != 0)
                {
                    peer!.Client.Shutdown(SocketShutdown.Send);
                    step = 3;
                }
            }
            peer?.Dispose();
            uint[] got = Enumerable.Range(0, 9).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
            Assert.Equal(new uint[]
            {
                7,                  // "PING :x" (its CR left out)
                8,                  // "Hello\nab" come
                'H', 2,             // its first line read; "ab" left
                102,                // "ab": its line ended by the other end closing it
                (uint)"OPEN NET needs an address as tcp://host:port or tls://host:port".Length, 2,
                0,                  // EOF while it is open
                0xFFFF_FFFF,        // and once it is closed and all is read
            }, got);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }
}
