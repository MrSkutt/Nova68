using System.Collections.Concurrent;
using System.Net;
using System.Net.Sockets;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>NovaOS's IRC app (HD/system/apps/irc.s), against a server played here.</summary>
[Collection(nameof(CpuCollection))]
public class IrcTests
{
    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    [Fact]
    public void It_logs_in_joins_a_channel_talks_answers_ping_and_version_and_quits()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-irc-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "irc.app"), Path.Combine(dir, "system", "apps", "irc.app"));
        var server = new TcpListener(IPAddress.Loopback, 0);
        server.Start();
        var port = ((IPEndPoint)server.LocalEndpoint).Port;
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Links = new NetLinks();
            m.Host.BootPath = "system/apps/irc.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) { m.RunFrame(); if (i % 4 == 0) Thread.Sleep(1); } }
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Type(string line)
            {
                for (var i = 0; i < line.Length; i += 7) { m.Input.Text(line.Substring(i, Math.Min(7, line.Length - i))); Frames(12); }
                Key(0x28);
                Frames(6);
            }
            // The text in the app's memory, waited for up to two seconds of the machine's time: what the server says
            // comes in as the computer gets it, later on a busy one (a test runner)
            bool Shows(string text)
            {
                var key = Encoding.UTF8.GetBytes(text);
                bool There()
                {
                    var ram = m.Bus.Ram;
                    for (var i = 0x100000; i < ram.Length - key.Length; i++)
                        if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                    return false;
                }
                for (var i = 0; i < 120; i++)
                {
                    if (There()) return true;
                    Frames(1);
                }
                return There();
            }
            Frames(60);
            Assert.True(Shows("IRC > Connect to IRCnet (or Libera.Chat)"));              // its welcome

            Type($"/server 127.0.0.1 {port}");
            var accepting = server.AcceptTcpClientAsync();
            for (var i = 0; i < 600 && !accepting.IsCompleted; i++) Frames(1);
            Assert.True(accepting.IsCompleted, "it never connected");
            using var peer = accepting.Result;
            var stream = peer.GetStream();
            var heard = new BlockingCollection<string>();
            _ = Task.Run(() =>
            {
                var reader = new StreamReader(stream, Encoding.UTF8);
                try { for (string? l; (l = reader.ReadLine()) is not null;) heard.Add(l); }
                catch (IOException) { }
                heard.CompleteAdding();
            });
            string Hear()
            {
                for (var i = 0; i < 1200; i++)
                {
                    if (heard.TryTake(out var line)) return line;
                    if (heard.IsCompleted) return "(closed)";
                    Frames(1);
                }
                return "(nothing)";
            }
            void Say(string line) { stream.Write(Encoding.UTF8.GetBytes(line + "\r\n")); Frames(20); }

            Assert.StartsWith("NICK Nova", Hear());
            Assert.StartsWith("USER Nova", Hear());
            Say(":test.net NOTICE * :*** Looking up your hostname");
            Say(":test.net 001 ada :Welcome to the Test net, ada");
            Assert.True(Shows("Welcome to the Test net, ada"));
            Assert.True(Shows("-*** Looking up your hostname") || Shows("*** Looking up your hostname"));

            Type("/join nova");                                                      // (a # before it)
            Assert.Equal("JOIN #nova", Hear());
            Say(":ada!a@here JOIN #nova");
            Say(":test.net 332 ada #nova :All about the Nova 68");
            Say(":test.net 353 ada = #nova :ada @bob +cy");
            Say(":test.net 366 ada #nova :End of /NAMES list.");
            Assert.True(Shows("You joined #nova"));
            Assert.True(Shows("Topic: All about the Nova 68"));
            Assert.True(Shows("3 people here"));

            Say(":bob!b@there PRIVMSG #nova :hi \u0002ada\u0002, \u000304welcome\u0003 here");
            Assert.True(Shows("hi ada, welcome here"));                             // its codes left out
            Type("hello bob");
            Assert.Equal("PRIVMSG #nova :hello bob", Hear());
            m.Input.Text("bo\t"); Frames(12);                                        // Tab: a name of those here
            Type("hi");
            Assert.Equal("PRIVMSG #nova :bob: hi", Hear());
            Type("/me waves");
            Assert.Equal("PRIVMSG #nova :\u0001ACTION waves\u0001", Hear());

            Say("PING :abc123");
            Assert.Equal("PONG :abc123", Hear());
            Say(":bob!b@there PRIVMSG ada :\u0001VERSION\u0001");
            Assert.StartsWith("NOTICE bob :\u0001VERSION Nova 68 IRC", Hear());

            Say(":cy!c@far PRIVMSG ada :psst, ada");                               // a tab of their own
            Assert.True(Shows("psst, ada"));
            Say(":bob!b@there QUIT :gone");
            Assert.True(Shows("bob quit (gone)"));
            Say(":cy!c@far NICK :cyd");
            Assert.True(Shows("cy is now known as cyd"));

            Type("/whois cyd");                                                      // another: sent as it is
            Assert.Equal("WHOIS cyd", Hear());
            Type("/quit");
            Assert.Equal("QUIT :Nova 68 IRC", Hear());
            Assert.Equal("(closed)", Hear());
            Assert.True(Shows("Disconnected."));
        }
        finally
        {
            server.Stop();
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void IRC_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, "irc.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, "irc.app")), r.Output);
    }
}
