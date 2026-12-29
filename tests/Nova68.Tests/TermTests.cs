using System.Collections.Concurrent;
using System.Net;
using System.Net.Sockets;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS's Term (HD/system/apps/term.s): telnet answered, VT100's codes followed (the cursor
/// asked where it is, DSR), keys sent as a VT100's, against a server played here.</summary>
[Collection(nameof(CpuCollection))]
public class TermTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    [Fact]
    public void An_address_pasted_with_Cmd_V_and_edited_with_the_arrows_is_connected_to()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-term-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "term.app"), Path.Combine(dir, "system", "apps", "term.app"));
        var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Links = new NetLinks();
            m.Host.BootPath = "system/apps/term.app";
            m.Host.Clipboard = Encoding.UTF8.GetBytes($"127.0.0.1:{port}9\nthe next line");
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); if (i % 4 == 0) Thread.Sleep(1); } }
            void Key(int code, int mod = 0)
            {
                if (mod != 0) m.Input.KeyDown(mod);
                m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3);
                if (mod != 0) m.Input.KeyUp(mod);
                Frames(2);
            }
            Frames(60);
            Key(0x19, 0xE3);                                    // Cmd+V (a key, as the window gives it): its first line
            Key(0x50);                                          // the 9 too many: Left and Right over it, Backspace
            Key(0x4F);
            Key(0x2A);
            Key(0x28);                                          // Return: connected
            var accepting = server.AcceptTcpClientAsync();
            for (var i = 0; i < 600 && !accepting.IsCompleted; i++) Frames(1);
            Assert.True(accepting.IsCompleted, "it never connected");
            accepting.Result.Dispose();
        }
        finally
        {
            server.Stop();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Its_addresses_give_a_user_and_a_password_when_asked_and_one_is_added_from_its_menu()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-term-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "term.app"), Path.Combine(dir, "system", "apps", "term.app"));
        var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        var book = Path.Combine(dir, "system", "Term Addresses.txt");
        File.WriteAllText(book, $"# a note\n\nSomewhere | example.org\n  My BBS |  127.0.0.1:{port} | anna | secret 7  \n");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Links = new NetLinks();
            m.Host.BootPath = "system/apps/term.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); if (i % 4 == 0) Thread.Sleep(1); } }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Type(string text) { for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); } }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(15); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            Frames(60);
            Type($"127.0.0.1:{port}");                  // its address typed: the one in the addresses
            Key(0x28);
            var accepting = server.AcceptTcpClientAsync();
            for (var i = 0; i < 600 && !accepting.IsCompleted; i++) Frames(1);
            Assert.True(accepting.IsCompleted, "it never connected");
            using var peer = accepting.Result;
            var stream = peer.GetStream();
            var heard = new BlockingCollection<byte>();
            _ = Task.Run(() =>
            {
                var buffer = new byte[256];
                try { for (int n; (n = stream.Read(buffer)) > 0;) for (var i = 0; i < n; i++) heard.Add(buffer[i]); }
                catch (IOException) { }
                heard.CompleteAdding();
            });
            string Heard(int frames)
            {
                var got = new StringBuilder();
                for (var i = 0; i < frames; i++) { while (heard.TryTake(out var b)) got.Append((char)b); Frames(1); }
                return got.ToString();
            }
            // what it sends until it ends so (on a busy machine the answer can take a while), at most so many frames
            string HeardUntil(string end, int most = 900)
            {
                var got = new StringBuilder();
                for (var i = 0; i < most && !got.ToString().EndsWith(end, StringComparison.Ordinal); i++)
                {
                    while (heard.TryTake(out var b)) got.Append((char)b);
                    Frames(1);
                }
                return got.ToString();
            }
            void Say(string text) { stream.Write(Encoding.Latin1.GetBytes(text)); Frames(10); }

            Say("Welcome to the BBS\r\nlogin: ");
            Assert.EndsWith("anna\r\0", HeardUntil("anna\r\0"));  // the user, as typed with Return (telnet: CR NUL)
            Say("\r\nPassword: ");
            Assert.EndsWith("secret 7\r\0", HeardUntil("secret 7\r\0"));
            Say("\r\nLogin incorrect\r\nlogin: ");      // once each: not again
            Assert.DoesNotContain("anna", Heard(60));

            Click(306, 8);                              // Term → Add This Address (after Connect, Disconnect,
            Click(330, 18 + 3 + (17 * 3) + 7 + 8);      // a line, Addresses): the field's, named by its host
            Assert.EndsWith($"127.0.0.1 | 127.0.0.1:{port}\n", File.ReadAllText(book));
            Assert.Contains("My BBS |  127.0.0.1", File.ReadAllText(book));   // (the rest as it was)
        }
        finally
        {
            server.Stop();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void It_answers_telnet_follows_VT100_codes_and_sends_keys_as_a_VT100()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-term-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "term.app"), Path.Combine(dir, "system", "apps", "term.app"));
        var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Links = new NetLinks();
            m.Host.BootPath = "system/apps/term.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); if (i % 4 == 0) Thread.Sleep(1); } }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Type(string text) { for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); } }
            bool Shows(string text)
            {
                var ram = m.Bus.Ram;
                var key = Encoding.UTF8.GetBytes(text);
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            Frames(60);
            Assert.Contains("Telehack | telehack.com", File.ReadAllText(Path.Combine(dir, "system", "Term Addresses.txt")));   // (made the first time)
            Type($"127.0.0.1:{port}");
            Key(0x28);
            var accepting = server.AcceptTcpClientAsync();
            for (var i = 0; i < 600 && !accepting.IsCompleted; i++) Frames(1);
            Assert.True(accepting.IsCompleted, "it never connected");
            using var peer = accepting.Result;
            var stream = peer.GetStream();
            var heard = new BlockingCollection<byte>();
            _ = Task.Run(() =>
            {
                var buffer = new byte[256];
                try { for (int n; (n = stream.Read(buffer)) > 0;) for (var i = 0; i < n; i++) heard.Add(buffer[i]); }
                catch (IOException) { }
                heard.CompleteAdding();
            });
            // What it sends, as text (telnet's bytes as \xNN), as soon as N bytes have come
            string Hear(int n)
            {
                var got = new StringBuilder();
                for (var i = 0; i < 1500 && got.Length < n; i++)
                {
                    while (got.Length < n && heard.TryTake(out var b)) got.Append((char)b);
                    if (got.Length < n) Frames(1);
                }
                return got.ToString();
            }
            void Say(string text) { stream.Write(Encoding.Latin1.GetBytes(text)); Frames(20); }
            string Esc(string s) => s.Replace("\\e", "\u001B");

            // Telnet: its size (80 × 24), its type, echo and suppress-go-ahead
            Say("\xFF\xFD\x1F\xFF\xFD\x18\xFF\xFB\x01\xFF\xFB\x03\xFF\xFD\x05");
            var telnet = Hear(24);
            var rows = (int)telnet[9];                                   // (as many as its window has room for)
            Assert.InRange(rows, 10, 30);
            Assert.True(telnet == $"\xFF\xFB\x1F\xFF\xFA\x1F\x00\x50\x00{(char)rows}\xFF\xF0\xFF\xFB\x18\xFF\xFD\x01\xFF\xFD\x03\xFF\xFC\x05",
                string.Join(" ", telnet.Select(c => ((int)c).ToString("X2"))));
            Say("\xFF\xFA\x18\x01\xFF\xF0");
            Assert.Equal("\xFF\xFA\x18\0ANSI\xFF\xF0", Hear(10));

            // The cursor moved, then asked where it is
            Say(Esc("\\e[2J\\e[5;10Hhello\\e[6n"));
            Assert.Equal(Esc("\\e[5;15R"), Hear(7));
            Say(Esc("\\e[1;1H\u00C3\u00A9\\e[6n"));                    // é in UTF-8: one cell
            Assert.Equal(Esc("\\e[1;2R"), Hear(6));
            Say(Esc($"\\e[{rows};80Hxy\\e[6n"));                       // the last column: it wraps, the screen scrolls
            Assert.Equal(Esc($"\\e[{rows};2R"), Hear(7));
            Say(Esc("\\e[5;10r\\e[6n"));                               // a scrolling region: the cursor at the top
            Assert.Equal(Esc("\\e[1;1R"), Hear(6));
            Say(Esc("\\e[10;3H\n\n\\e[6n"));                           // at its foot the region scrolls, the row stays
            Assert.Equal(Esc("\\e[10;3R"), Hear(7));
            Say(Esc("\\e[r\\e[3;3H\\e[2A\\e[5C\\e[s\\e[20;1H\\e[u\\e[6n"));   // up, right, kept and put back
            Assert.Equal(Esc("\\e[1;8R"), Hear(6));
            Say(Esc("\\e[38;5;196m\\e[48;2;0;0;255mcolour\\e[0m\\e[c"));
            Assert.Equal(Esc("\\e[?1;2c"), Hear(7));

            // Keys: as a VT100's; the arrows ESC O … in the cursor keys' mode
            Type("ls -l");
            Key(0x28);
            Assert.Equal("ls -l\r\0", Hear(7));
            Key(0x52);
            Assert.Equal(Esc("\\e[A"), Hear(3));
            Say(Esc("\\e[?1h\\e[c"));
            Assert.Equal(Esc("\\e[?1;2c"), Hear(7));                   // (it has come: the key is after it)
            Key(0x52);
            Assert.Equal(Esc("\\eOA"), Hear(3));
            Say(Esc("\\e[?1l\\e[c"));
            Assert.Equal(Esc("\\e[?1;2c"), Hear(7));
            Key(0x50);
            Assert.Equal(Esc("\\e[D"), Hear(3));
            Key(0x2A);                                                   // Backspace: DEL
            Assert.Equal("\x7F", Hear(1));
            m.Input.KeyDown(0xE0); Frames(2);                            // Ctrl+C
            Key(0x06);
            m.Input.KeyUp(0xE0); Frames(2);
            Assert.Equal("\x03", Hear(1));
            Key(0x3A);                                                   // F1
            Assert.Equal(Esc("\\eOP"), Hear(3));
            Assert.True(Shows($"127.0.0.1:{port}  -  connected  -  UTF-8"));

            peer.Client.Shutdown(SocketShutdown.Both);
            for (var i = 0; i < 20 && !Shows($"Connect to: 127.0.0.1:{port}"); i++) Frames(30);
            Assert.True(Shows($"Connect to: 127.0.0.1:{port}"));       // the address again, to connect anew
        }
        finally
        {
            server.Stop();
            Directory.Delete(dir, true);
        }
    }

    private sealed class SshPlayed : INetLinks, INetLink
    {
        public readonly List<string> Asked = [];
        public readonly List<byte> Written = [];
        public INetLink Connect(string host, int port, bool tls, bool anyCertificate) { Asked.Add($"tcp {host}:{port}"); return this; }
        public INetLink ConnectSsh(string user, string host, int port, int cols, int rows) { Asked.Add($"ssh {user}@{host}:{port} {cols}x{rows}"); return this; }
        public NetLinkState State => NetLinkState.Open;
        public int Error => 0;
        public int Waiting => 0;
        public int Read(Span<byte> into) => 0;
        public int Write(ReadOnlySpan<byte> bytes) { Written.AddRange(bytes); return bytes.Length; }
        public void Dispose() { }
    }

    [Fact]
    public void User_at_host_logs_in_with_SSH_the_screens_size_told_and_Return_a_CR_alone()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-term-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "term.app"), Path.Combine(dir, "system", "apps", "term.app"));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            var ssh = new SshPlayed();
            m.Host.Links = ssh;
            m.Host.BootPath = "system/apps/term.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Type(string text) { for (var i = 0; i < text.Length; i += 7) { m.Input.Text(text.Substring(i, Math.Min(7, text.Length - i))); Frames(12); } }
            Frames(60);
            Type("ada@nova.example");
            Key(0x28);
            Frames(10);
            Assert.Single(ssh.Asked);
            Assert.Matches(@"^ssh ada@nova\.example:22 80x\d+$", ssh.Asked[0]);
            Type("ls \u00FF");                                         // (ÿ: UTF-8, nothing doubled as telnet's would be)
            Key(0x28);
            Assert.Equal("ls \u00C3\u00BF\r", Encoding.Latin1.GetString([.. ssh.Written]));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Term_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "term.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "term.app")), r.Output);
    }
}
