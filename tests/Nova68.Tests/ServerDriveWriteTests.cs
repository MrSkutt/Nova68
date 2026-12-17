using System.Net;
using System.Text;
using System.Text.Json;
using Nova68.Core;
using Nova68.Relay;

namespace Nova68.Tests;

/// <summary>The server's drive written: the relay's /relay/drive, and the machine writing through it.</summary>
[Collection(nameof(CpuCollection))]
public class ServerDriveWriteTests
{
    private const uint HostBase = 0xFF05_0000;

    private static RelayOptions Options(string root, string? password, long max = 1 << 20) => new()
    {
        Listen = new IPEndPoint(IPAddress.Loopback, 0),
        Connect = false,
        Drive = new DriveOptions
        {
            Root = root,
            Write = password is null ? DriveWrite.Open : DriveWrite.Password,
            Password = password,
            MaxBytes = max,
        },
    };

    private static HttpResponseMessage Send(HttpClient http, HttpMethod method, string path, string? body = null, string? password = null, string? origin = null)
    {
        var request = new HttpRequestMessage(method, path);
        if (body is not null) request.Content = new ByteArrayContent(Encoding.UTF8.GetBytes(body));
        if (password is not null) request.Headers.Add("X-Nova68-Drive", password);
        if (origin is not null) request.Headers.Add("Origin", origin);
        return http.Send(request);
    }

    [Fact]
    public async Task The_relay_writes_the_servers_drive_for_its_page_with_its_password_and_nowhere_else()
    {
        var served = Path.Combine(Path.GetTempPath(), $"nova68-drive-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(served, "Music"));
        try
        {
            await using var relay = new RelayServer(Options(served, "sesam", max: 1000));
            relay.Start();
            using var http = new HttpClient { BaseAddress = new Uri($"http://127.0.0.1:{relay.Port}/") };
            string Status(string? password) => Send(http, HttpMethod.Get, "relay/drive", password: password).Content.ReadAsStringAsync().Result;

            Assert.Equal("{\"write\":\"password\"}", Status(null));            // what the page may do
            Assert.Equal("{\"write\":\"password\"}", Status("wrong"));
            Assert.Equal("{\"write\":\"yes\"}", Status("sesam"));

            Assert.Equal(HttpStatusCode.Forbidden, Send(http, HttpMethod.Put, "relay/drive/a.txt", "x").StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, Send(http, HttpMethod.Put, "relay/drive/a.txt", "x", "wrong").StatusCode);
            Assert.False(File.Exists(Path.Combine(served, "a.txt")));

            var put = Send(http, HttpMethod.Put, "relay/drive/Music/my%20song.mod", "a song", "sesam");
            Assert.Equal(HttpStatusCode.OK, put.StatusCode);                       // written, answered as Caddy lists it
            Assert.Equal("a song", File.ReadAllText(Path.Combine(served, "Music", "my song.mod")));
            using (var entry = JsonDocument.Parse(put.Content.ReadAsStringAsync().Result))
            {
                Assert.Equal("my song.mod", entry.RootElement.GetProperty("name").GetString());
                Assert.Equal(6, entry.RootElement.GetProperty("size").GetInt64());
                Assert.False(entry.RootElement.GetProperty("is_dir").GetBoolean());
            }
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Put, "relay/drive/Music/my%20song.mod", "replaced", "sesam").StatusCode);
            Assert.Equal("replaced", File.ReadAllText(Path.Combine(served, "Music", "my song.mod")));
            Assert.Empty(Directory.GetFiles(Path.Combine(served, "Music"), ".nova68-*"));   // (nothing left of its sending)

            // Not from another site's page, nor outside the drive, nor hidden, nor too large, nor into no folder
            Assert.Equal(HttpStatusCode.Forbidden, Send(http, HttpMethod.Put, "relay/drive/b.txt", "x", "sesam", "https://elsewhere.example").StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, Send(http, HttpMethod.Put, "relay/drive/..%2F..%2Fescaped.txt", "x", "sesam").StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, Send(http, HttpMethod.Put, "relay/drive/.hidden", "x", "sesam").StatusCode);
            Assert.Equal(HttpStatusCode.RequestEntityTooLarge, Send(http, HttpMethod.Put, "relay/drive/big.bin", new string('x', 2000), "sesam").StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, Send(http, HttpMethod.Put, "relay/drive/No/c.txt", "x", "sesam").StatusCode);
            Assert.False(File.Exists(Path.Combine(Path.GetDirectoryName(served)!, "escaped.txt")));

            // Folders made, moved, copied and removed
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Post, "relay/drive/Games?op=mkdir", password: "sesam").StatusCode);
            Assert.True(Directory.Exists(Path.Combine(served, "Games")));
            Assert.Equal(HttpStatusCode.Conflict, Send(http, HttpMethod.Post, "relay/drive/Games?op=mkdir", password: "sesam").StatusCode);
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Post, "relay/drive/Music/my%20song.mod?op=move&to=Games%2Fsong.mod", password: "sesam").StatusCode);
            Assert.True(File.Exists(Path.Combine(served, "Games", "song.mod")));
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Post, "relay/drive/Games?op=copy&to=Backup", password: "sesam").StatusCode);
            Assert.Equal("replaced", File.ReadAllText(Path.Combine(served, "Backup", "song.mod")));
            Assert.Equal(HttpStatusCode.Conflict, Send(http, HttpMethod.Post, "relay/drive/Games?op=move&to=Backup", password: "sesam").StatusCode);
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Post, "relay/drive/Games/song.mod?op=move&to=Games%2Fa%2Bb%2520c.mod", password: "sesam").StatusCode);
            Assert.True(File.Exists(Path.Combine(served, "Games", "a+b%20c.mod")));            // (its name as it is, unescaped once)
            Assert.Equal(HttpStatusCode.OK, Send(http, HttpMethod.Delete, "relay/drive/Backup", password: "sesam").StatusCode);
            Assert.False(Directory.Exists(Path.Combine(served, "Backup")));
            Assert.Equal(HttpStatusCode.NotFound, Send(http, HttpMethod.Delete, "relay/drive/Backup", password: "sesam").StatusCode);

            // Read only: as without it
            await using var readOnly = new RelayServer(new RelayOptions { Listen = new IPEndPoint(IPAddress.Loopback, 0) });
            readOnly.Start();
            using var http2 = new HttpClient { BaseAddress = new Uri($"http://127.0.0.1:{readOnly.Port}/") };
            Assert.Equal("{\"write\":\"off\"}", Send(http2, HttpMethod.Get, "relay/drive").Content.ReadAsStringAsync().Result);
            Assert.Equal(HttpStatusCode.Forbidden, Send(http2, HttpMethod.Put, "relay/drive/a.txt", "x").StatusCode);
        }
        finally { Directory.Delete(served, true); }
    }

    // ── The machine writing through it ─────────────────────────────────

    // Caddy's file_server browse, as ServerDriveTests has it: a folder's listing as JSON, a file's bytes
    private sealed class Listings(string folder)
    {
        public readonly List<string> Asked = [];

        public byte[]? Get(string url, bool listing)
        {
            Asked.Add(url);
            var path = Path.Combine(folder, Uri.UnescapeDataString(url["drive/".Length..].TrimEnd('/')));
            if (listing)
            {
                if (!Directory.Exists(path)) return null;
                return JsonSerializer.SerializeToUtf8Bytes(new DirectoryInfo(path).GetFileSystemInfos().Where(i => !i.Name.StartsWith('.')).Select(i => new
                {
                    name = i is DirectoryInfo ? i.Name + "/" : i.Name,
                    size = i is FileInfo f ? f.Length : 4096,
                    mod_time = i.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ss.fffffff") + "Z",
                    is_dir = i is DirectoryInfo,
                }));
            }
            return File.Exists(path) ? File.ReadAllBytes(path) : null;
        }
    }

    private static int Command(Machine m, uint command, params object[] args)
    {
        var at = 0x200000u;
        for (var i = 0; i < args.Length; i++)
        {
            uint value;
            if (args[i] is string s)
            {
                var bytes = Encoding.UTF8.GetBytes(s + "\0");
                bytes.CopyTo(m.Bus.Ram, at);
                value = at;
                at += 0x400;
            }
            else value = (uint)(int)args[i];
            m.Bus.Write32(HostBase + 4 + (uint)i * 4, value);
        }
        m.Bus.Write32(HostBase, command);
        return (int)m.Bus.Read32(HostBase + 0x10);
    }

    private static int Save(Machine m, string path, string text)
    {
        var handle = Command(m, HostInterface.CmdOpen, path, (int)HostInterface.ModeWrite);
        if (handle <= 0) return handle;
        var bytes = Encoding.UTF8.GetBytes(text);
        bytes.CopyTo(m.Bus.Ram, 0x310000);
        Command(m, HostInterface.CmdWrite, handle, 0x310000, bytes.Length);
        return Command(m, HostInterface.CmdClose, handle);
    }

    private static List<string> Listing(Machine m, string folder)
    {
        var found = new List<string>();
        for (var i = 0; ; i++)
        {
            if (Command(m, HostInterface.CmdDirInfo, folder, i, 0x300000) <= 0) return found;
            found.Add(Encoding.UTF8.GetString(m.Bus.Ram, 0x300008, 56).Split('\0')[0]);
        }
    }

    [Fact]
    public void The_host_tells_its_build_release_and_commit()
    {
        using var m = new Machine();
        Assert.Matches(@"^Nova 68 \d+\.\d+\.\d+( \([0-9a-f]{7}\))?$", m.Host.BuildText);
        m.Host.BuildText = "Nova 68 0.7.0 (5544f5e)";
        var length = Command(m, HostInterface.CmdBuildInfo, 0x300000, 64);
        Assert.Equal("Nova 68 0.7.0 (5544f5e)", Encoding.UTF8.GetString(m.Bus.Ram, 0x300000, length));
        var assembly = typeof(HostInterface).Assembly;
        Assert.StartsWith("Nova 68 ", HostInterface.BuildOf(assembly));
    }

    [Fact]
    public async Task What_the_machine_saves_makes_moves_copies_and_deletes_in_the_Server_folder_is_done_on_the_server()
    {
        var top = Path.Combine(Path.GetTempPath(), $"nova68-server-{Guid.NewGuid():N}");
        var served = Path.Combine(top, "served");
        var drive = Path.Combine(top, "drive");
        Directory.CreateDirectory(Path.Combine(served, "Music"));
        Directory.CreateDirectory(drive);
        File.WriteAllText(Path.Combine(served, "Music", "tune.mod"), "a tune");
        File.WriteAllText(Path.Combine(drive, "mine.txt"), "my own");
        try
        {
            await using var relay = new RelayServer(Options(served, "sesam"));
            relay.Start();
            using var http = new HttpClient { BaseAddress = new Uri($"http://127.0.0.1:{relay.Port}/") };
            var password = "sesam";
            (int, byte[]) SendToRelay(string method, string url, byte[]? body)
            {
                using var answer = Send(http, new HttpMethod(method), url, body is null ? null : Encoding.UTF8.GetString(body), password);
                return ((int)answer.StatusCode, answer.Content.ReadAsByteArrayAsync().Result);
            }
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(drive);
            m.Reset();
            var listings = new Listings(served);
            var told = new List<string>();
            var folder = new ServerFolder(Path.Combine(drive, "Server"), "drive/", listings.Get, SendToRelay) { Fresh = TimeSpan.Zero, Writable = true, Told = told.Add };
            m.Host.Remote = folder;
            string There(params string[] parts) => File.ReadAllText(Path.Combine([served, .. parts]));

            Assert.Equal(["Music/"], Listing(m, "/Server"));

            Assert.Equal(0, Save(m, "/Server/notes.txt", "written in NovaOS"));          // a file saved: sent when closed
            Assert.Equal("written in NovaOS", There("notes.txt"));
            Assert.Equal(0, Command(m, HostInterface.CmdMakeDir, "/Server/New"));        // a folder made
            Assert.True(Directory.Exists(Path.Combine(served, "New")));
            Assert.Equal(0, Command(m, HostInterface.CmdCopy, "/mine.txt", "/Server/New/mine.txt"));   // copied in
            Assert.Equal("my own", There("New", "mine.txt"));
            Assert.Equal(0, Command(m, HostInterface.CmdRename, "/Server/notes.txt", "/Server/New/notes.txt"));   // moved there
            Assert.False(File.Exists(Path.Combine(served, "notes.txt")));
            Assert.Equal("written in NovaOS", There("New", "notes.txt"));
            Assert.Equal(0, Command(m, HostInterface.CmdCopy, "/Server/New", "/Server/Copy"));          // copied there
            Assert.Equal("my own", There("Copy", "mine.txt"));
            Assert.Equal(0, Command(m, HostInterface.CmdRename, "/Server/New/mine.txt", "/back.txt")); // moved out
            Assert.Equal("my own", File.ReadAllText(Path.Combine(drive, "back.txt")));
            Assert.False(File.Exists(Path.Combine(served, "New", "mine.txt")));
            Assert.Equal(0, Command(m, HostInterface.CmdDelete, "/Server/Copy"));                       // deleted
            Assert.False(Directory.Exists(Path.Combine(served, "Copy")));
            Assert.Equal(HostInterface.ErrExists, Command(m, HostInterface.CmdMakeDir, "/Server/New"));

            // Listed again: as the server has it, and what was written not fetched back
            Thread.Sleep(2100);                                                         // (DIRINFO keeps a listing two seconds)
            Assert.Equal(["Music/", "New/"], Listing(m, "/Server"));
            Assert.Equal(["notes.txt"], Listing(m, "/Server/New"));
            Assert.DoesNotContain(listings.Asked, u => u == "drive/New/notes.txt");
            Assert.Equal("written in NovaOS", File.ReadAllText(Path.Combine(drive, "Server", "New", "notes.txt")));

            // A tune saved over: the server's changed
            Assert.Equal(0, Save(m, "/Server/Music/tune.mod", "a better tune"));
            Assert.Equal("a better tune", There("Music", "tune.mod"));

            // Refused there (the password no longer right): the machine is told, and the next listing is the server's
            password = "wrong";
            Assert.Empty(told);
            Assert.Equal(HostInterface.ErrAccess, Save(m, "/Server/refused.txt", "no"));
            Assert.False(File.Exists(Path.Combine(served, "refused.txt")));
            Assert.Equal("The server's drive did not take /Server/refused.txt: the password, please.", told[^1]);   // (said under the machine)
            Thread.Sleep(2100);
            Assert.Equal(["Music/", "New/"], Listing(m, "/Server"));
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdDelete, "/Server/Music"));
            Assert.True(Directory.Exists(Path.Combine(served, "Music")));

            // Not writable (no password given): refused here, the server not asked
            folder.Writable = false;
            folder.ReadOnlyWhy = "read only";
            told.Clear();
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdMakeDir, "/Server/Other"));
            Assert.Equal(["read only"], told);
        }
        finally { Directory.Delete(top, true); }
    }
}
