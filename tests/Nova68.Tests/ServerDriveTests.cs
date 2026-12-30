using System.Text;
using System.Text.Json;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class ServerDriveTests
{
    private const uint HostBase = 0xFF05_0000;

    // A server as Caddy's file_server browse is: a folder's listing as JSON, a file's bytes
    private sealed class FakeServer(string folder)
    {
        public readonly List<string> Asked = [];

        public byte[]? Get(string url, bool listing)
        {
            Asked.Add(url);
            Assert.StartsWith("drive/", url);
            var path = Path.Combine(folder, Uri.UnescapeDataString(url["drive/".Length..].TrimEnd('/')));
            if (listing)
            {
                if (!Directory.Exists(path)) return null;
                var entries = new DirectoryInfo(path).GetFileSystemInfos().Select(i => new
                {
                    name = i is DirectoryInfo ? i.Name + "/" : i.Name,
                    size = i is FileInfo f ? f.Length : 4096,
                    mod_time = i.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ss.fffffff") + "00Z",
                    is_dir = i is DirectoryInfo,
                });
                return JsonSerializer.SerializeToUtf8Bytes(entries);
            }
            return File.Exists(path) ? File.ReadAllBytes(path) : null;
        }
    }

    private static int Command(Machine m, uint command, params object[] args)
    {
        var at = 0x200000u;
        for (var i = 0; i < args.Length; i++)
        {
            var value = args[i] is string s ? Put(s) : (uint)(int)args[i];
            m.Bus.Write32(HostBase + 4 + (uint)i * 4, value);
        }
        m.Bus.Write32(HostBase, command);
        return (int)m.Bus.Read32(HostBase + 0x10);

        uint Put(string text)
        {
            var bytes = Encoding.UTF8.GetBytes(text + "\0");
            bytes.CopyTo(m.Bus.Ram, at);
            var was = at;
            at += 0x400;
            return was;
        }
    }

    private static List<(string Name, int Size)> Listing(Machine m, string folder)
    {
        var found = new List<(string, int)>();
        for (var i = 0; ; i++)
        {
            if (Command(m, HostInterface.CmdDirInfo, folder, i, 0x300000) <= 0) return found;
            var name = Encoding.UTF8.GetString(m.Bus.Ram, 0x300008, 56).Split('\0')[0];
            found.Add((name, (int)m.Bus.Read32(0x300000)));
        }
    }

    private static string Read(Machine m, string path)
    {
        var handle = Command(m, HostInterface.CmdOpen, path, (int)HostInterface.ModeRead);
        if (handle <= 0) return $"error {handle}";
        var n = Command(m, HostInterface.CmdRead, handle, 0x310000, 0x10000);
        Command(m, HostInterface.CmdClose, handle);
        return Encoding.UTF8.GetString(m.Bus.Ram, 0x310000, n);
    }

    [Fact]
    public void The_servers_drive_is_listed_and_fetched_as_it_is_used_and_never_written()
    {
        var top = Path.Combine(Path.GetTempPath(), $"nova68-server-{Guid.NewGuid():N}");
        var served = Path.Combine(top, "served");
        var drive = Path.Combine(top, "drive");
        Directory.CreateDirectory(Path.Combine(served, "HVSC", "MUSICIANS"));
        Directory.CreateDirectory(drive);
        File.WriteAllText(Path.Combine(served, "song one.sid"), "the first song");
        File.WriteAllText(Path.Combine(served, "HVSC", "MUSICIANS", "hubbard.sid"), "Commando");
        File.WriteAllText(Path.Combine(served, ".hidden"), "x");
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(drive);
            m.Reset();
            var server = new FakeServer(served);
            var folder = new ServerFolder(Path.Combine(drive, "Server"), "drive/", server.Get) { Fresh = TimeSpan.Zero };
            m.Host.Remote = folder;

            // Listed when it is looked at: the files at the server's sizes, nothing fetched yet
            Assert.Equal([("HVSC/", -1), ("song one.sid", 14)], Listing(m, "/Server"));
            Assert.DoesNotContain(server.Asked, u => u.EndsWith(".sid"));
            Assert.Equal(0, new FileInfo(Path.Combine(drive, "Server", "song one.sid")).Length);

            // A file fetched when it is opened, the folders on the way listed first
            Assert.Equal("Commando", Read(m, "/Server/HVSC/MUSICIANS/hubbard.sid"));
            Assert.Equal("the first song", Read(m, "/Server/song one.sid"));
            Assert.Contains("drive/song%20one.sid", server.Asked);
            Assert.Equal([("hubbard.sid", 8)], Listing(m, "/Server/HVSC/MUSICIANS"));

            // Nothing written there
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdOpen, "/Server/new.txt", (int)HostInterface.ModeWrite));
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdMakeDir, "/Server/new"));
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdDelete, "/Server/song one.sid"));
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdRename, "/Server/song one.sid", "/mine.sid"));
            Assert.Equal(HostInterface.ErrAccess, Command(m, HostInterface.CmdCopy, "/song.sid", "/Server/song.sid"));
            Assert.True(File.Exists(Path.Combine(served, "song one.sid")));

            // Copied out of it: all of a folder fetched, the copy one's own
            Assert.Equal(0, Command(m, HostInterface.CmdCopy, "/Server/HVSC", "/Mine"));
            Assert.Equal("Commando", File.ReadAllText(Path.Combine(drive, "Mine", "MUSICIANS", "hubbard.sid")));
            Assert.Equal(0, Command(m, HostInterface.CmdDelete, "/Mine"));

            // Watched (DIRSTAMP), a folder of the server's is as it was listed last: the server is not asked all the time
            var stamp = Command(m, HostInterface.CmdDirStamp, "/Server", 1);
            var asked = server.Asked.Count;
            m.Host.DirStampKept = 0;
            for (var i = 0; i < 5; i++) Assert.Equal(stamp, Command(m, HostInterface.CmdDirStamp, "/Server", 0));
            Assert.Equal(asked, server.Asked.Count);
            File.WriteAllText(Path.Combine(served, "other.mod"), "other");
            Assert.Equal(stamp, Command(m, HostInterface.CmdDirStamp, "/Server", 0));
            Assert.NotEqual(stamp, Command(m, HostInterface.CmdDirStamp, "/Server", 1));      // (Refresh asks it)
            File.Delete(Path.Combine(served, "other.mod"));

            // What changes on the server is seen when the folder is listed again
            File.WriteAllText(Path.Combine(served, "new.mod"), "new");
            File.Delete(Path.Combine(served, "song one.sid"));
            Thread.Sleep(2100);                                         // (DIRINFO keeps a listing two seconds)
            Assert.Equal([("HVSC/", -1), ("new.mod", 3)], Listing(m, "/Server"));
            Assert.Equal("new", Read(m, "/Server/new.mod"));
            Assert.StartsWith("error", Read(m, "/Server/song one.sid"));
        }
        finally { Directory.Delete(top, true); }
    }
}
