using System.IO.Compression;
using System.Text;
using Nova68.Archives;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class ArchiveTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string Temp()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-arc-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        return dir;
    }

    // An LHA archive's entry, stored (-lh0-): level 0 (its path in its name) or level 2 (its folder in an extended header, 0xFF between)
    private static byte[] LhaEntry(string name, byte[] data, int level, string folder = "")
    {
        var crc = Lha.Crc16(data);
        var o = new MemoryStream();
        var nameBytes = Encoding.Latin1.GetBytes(name);
        if (level == 0)
        {
            var h = new List<byte> { 0, 0 };
            h.AddRange("-lh0-"u8.ToArray());
            h.AddRange(BitConverter.GetBytes(data.Length));
            h.AddRange(BitConverter.GetBytes(data.Length));
            h.AddRange(BitConverter.GetBytes(0x2A4D6000));              // 2001-02-13 12:00 (DOS)
            h.Add(0x20); h.Add(0);
            h.Add((byte)nameBytes.Length); h.AddRange(nameBytes);
            h.AddRange(BitConverter.GetBytes((ushort)crc));
            h[0] = (byte)(h.Count - 2);
            o.Write(h.ToArray());
        }
        else
        {
            var ext = new List<byte>();
            void Ext(byte type, byte[] body) { var size = (ushort)(body.Length + 3); ext.Add(type); ext.AddRange(body); ext.AddRange(BitConverter.GetBytes(size)); }
            // each extended header's size comes before it: the first in the base header, the next at its end
            var parts = new List<(byte, byte[])> { (1, nameBytes) };
            if (folder.Length > 0) parts.Add((2, Encoding.Latin1.GetBytes(folder.Replace('/', '\xFF'))));
            var sizes = parts.Select(p => (ushort)(p.Item2.Length + 3)).ToList();
            for (var i = 0; i < parts.Count; i++)
            {
                ext.Add(parts[i].Item1);
                ext.AddRange(parts[i].Item2);
                ext.AddRange(BitConverter.GetBytes(i + 1 < parts.Count ? sizes[i + 1] : (ushort)0));
            }
            var h = new List<byte> { 0, 0 };
            h.AddRange("-lh0-"u8.ToArray());
            h.AddRange(BitConverter.GetBytes(data.Length));
            h.AddRange(BitConverter.GetBytes(data.Length));
            h.AddRange(BitConverter.GetBytes(1_000_000_000));            // 2001-09-09 (Unix)
            h.Add(0x20); h.Add(2);
            h.AddRange(BitConverter.GetBytes((ushort)crc));
            h.Add((byte)'U');
            h.AddRange(BitConverter.GetBytes(sizes[0]));
            h.AddRange(ext);
            var total = (ushort)h.Count;
            h[0] = (byte)total; h[1] = (byte)(total >> 8);
            o.Write(h.ToArray());
        }
        o.Write(data);
        return o.ToArray();
    }

    [Fact]
    public void LHA_lists_every_file_and_folder_of_any_header_level_and_unpacks_them()
    {
        var one = "first file"u8.ToArray();
        var two = "second, in a folder"u8.ToArray();
        var lha = LhaEntry("readme.txt", one, 0).Concat(LhaEntry("song.mod", two, 2, "music/mods/")).Append((byte)0).ToArray();
        var entries = Lha.Entries(lha);
        Assert.Equal(["readme.txt", "music/mods/song.mod"], entries.Select(e => e.Path));
        Assert.Equal(one, Lha.Unpack(lha, entries[0]));
        Assert.Equal(two, Lha.Unpack(lha, entries[1]));
        Assert.Equal(new DateTime(2001, 9, 9, 1, 46, 40, DateTimeKind.Utc), entries[1].Time);
        Assert.Equal(one, Lha.Unpack(lha));                             // (a YM song: its first file)
    }

    [Fact]
    public void Archives_are_listed_unpacked_never_outside_their_folder_and_made()
    {
        var dir = Temp();
        try
        {
            var a = new Archives.Archives();
            var zip = Path.Combine(dir, "t.zip");
            using (var z = ZipFile.Open(zip, ZipArchiveMode.Create))
            {
                using (var w = new StreamWriter(z.CreateEntry("docs/a.txt").Open())) w.Write("A");
                using (var w = new StreamWriter(z.CreateEntry("b.txt").Open())) w.Write("BB");
                using (var w = new StreamWriter(z.CreateEntry("../../escaped.txt").Open())) w.Write("no");
                z.CreateEntry("__MACOSX/._b.txt");
            }
            Assert.Equal(["docs/a.txt", "b.txt", "../../escaped.txt"], a.List(zip)!.Select(e => e.Path));
            var into = Path.Combine(dir, "into");
            Assert.Equal(2, a.Extract(zip, into, null, replace: false));
            Assert.Equal("A", File.ReadAllText(Path.Combine(into, "docs", "a.txt")));
            Assert.False(File.Exists(Path.Combine(dir, "escaped.txt")));
            Assert.False(File.Exists(Path.Combine(Path.GetDirectoryName(dir)!, "escaped.txt")));
            File.WriteAllText(Path.Combine(into, "b.txt"), "mine");
            Assert.Equal(0, a.Extract(zip, into, n => n == "b.txt", replace: false));      // kept
            Assert.Equal("mine", File.ReadAllText(Path.Combine(into, "b.txt")));
            Assert.Equal(1, a.Extract(zip, into, n => n == "b.txt", replace: true));
            Assert.Equal("BB", File.ReadAllText(Path.Combine(into, "b.txt")));

            foreach (var kind in new[] { "made.zip", "made.tar", "made.tar.gz", "made.tgz" })
            {
                var made = Path.Combine(dir, kind);
                Assert.Equal(2, a.Create(made, [Path.Combine(into, "docs"), Path.Combine(into, "b.txt")]));
                Assert.Equal(["docs", "docs/a.txt", "b.txt"], a.List(made)!.Select(e => e.Path));
            }
            Assert.Equal(1, a.Create(Path.Combine(dir, "b.txt.gz"), [Path.Combine(into, "b.txt")]));
            Assert.Equal(["b.txt"], a.List(Path.Combine(dir, "b.txt.gz"))!.Select(e => e.Path));
            Assert.Throws<ArgumentException>(() => a.Create(Path.Combine(dir, "x.rar"), [Path.Combine(into, "b.txt")]));
            Assert.Null(a.List(Path.Combine(into, "b.txt")));               // not an archive
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_terminal_unpacks_lists_and_makes_archives()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        File.Copy(Path.Combine(Root(), "HD", "system", "novaos.n68"), Path.Combine(dir, "system", "novaos.n68"));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "terminal.app"), Path.Combine(dir, "system", "apps", "terminal.app"));
        using (var z = ZipFile.Open(Path.Combine(dir, "t.zip"), ZipArchiveMode.Create))
        {
            using (var w = new StreamWriter(z.CreateEntry("a.txt").Open())) w.Write("A");
            using (var w = new StreamWriter(z.CreateEntry("b.txt").Open())) w.Write("BB");
        }
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Archives = new Archives.Archives();
            m.Host.BootPath = "system/apps/terminal.app";
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            Frames(60);
            void Key(int code) { m.Input.KeyDown(code); Frames(2); m.Input.KeyUp(code); Frames(3); }
            void Run(string line)
            {
                for (var i = 0; i < line.Length; i += 7) { m.Input.Text(line.Substring(i, Math.Min(7, line.Length - i))); Frames(12); }
                Key(0x28);
                Frames(10);
            }
            bool Shows(string text)
            {
                var ram = m.Bus.Ram;
                var key = Encoding.UTF8.GetBytes(text);
                for (var i = 0x100000; i < ram.Length - key.Length; i++)
                    if (ram[i] == key[0] && ram.AsSpan(i, key.Length).SequenceEqual(key)) return true;
                return false;
            }
            string P(string name) => Path.Combine(dir, name);

            Run("unzip -l t.zip");
            Assert.True(Shows("2 files, 3 bytes"));
            Run("unpack t.zip");                                    // two at its top: a folder of its own
            Assert.Equal("BB", File.ReadAllText(P("t/b.txt")));
            Assert.True(Shows("2 files unpacked into /t"));
            Run("pack n.zip t");
            Assert.True(Shows("2 files packed into /n.zip"));
            Run("unpack n.zip out");                                // into the folder given
            Assert.Equal("A", File.ReadAllText(P("out/t/a.txt")));
            Run("gzip t/a.txt");
            Assert.True(File.Exists(P("t/a.txt.gz")));
            Run("tar -czf u.tgz t");
            Run("tar -tf u.tgz");
            Assert.True(Shows("t/a.txt.gz"));
            Run("unpack a.bin");
            Assert.True(Shows("unpack: a.bin: No such file"));
            Run("unpack system/novaos.n68");
            Assert.True(Shows("Not an archive that can be read"));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Archives_opens_an_archive_with_a_double_click_and_extracts_it_beside_it()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-os-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "system", "apps"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(Root(), "HD", "system", f), Path.Combine(dir, "system", f));
        File.Copy(Path.Combine(Root(), "HD", "system", "apps", "archives.app"), Path.Combine(dir, "system", "apps", "archives.app"));
        using (var z = ZipFile.Open(Path.Combine(dir, "t.zip"), ZipArchiveMode.Create))
        {
            using (var w = new StreamWriter(z.CreateEntry("a.txt").Open())) w.Write("A");
            using (var w = new StreamWriter(z.CreateEntry("docs/b.txt").Open())) w.Write("BB");
        }
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.Archives = new Archives.Archives();
            m.Reset();
            void Frames(int n) { for (var i = 0; i < n; i++) m.RunFrame(); }
            void Click(int x, int y) { m.Input.MouseMove(x, y); Frames(30); m.Input.MouseButton(0, true); Frames(2); m.Input.MouseButton(0, false); Frames(10); }
            Frames(60);
            NovaOSTests.OpenSecondOf(m);                                // t.zip: opened with Archives, its types say
            Frames(20);
            var ram = m.Bus.Ram;
            byte[] magic = [(byte)'N', (byte)'O', (byte)'S', (byte)'I', 0, 3, 0, 12];
            var info = Enumerable.Range(0x100000, 0x1000000).First(i => ram[i] == 'N' && ram.AsSpan(i, 8).SequenceEqual(magic));
            string Title() => Encoding.UTF8.GetString(ram, info + 172 + 52 + 16, 32).Split('\0')[0];   // window 1's
            Assert.Equal("t.zip", Title());
            var (top, left) = NovaOSTests.FrontOrigin(m);
            Click(left + 8 + 40, top + 6 + 11);                         // Extract All: two at its top, a folder of its own
            Assert.Equal("A", File.ReadAllText(Path.Combine(dir, "t", "a.txt")));
            Assert.Equal("BB", File.ReadAllText(Path.Combine(dir, "t", "docs", "b.txt")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Archives_is_byte_for_byte_the_app_rmac_builds()
    {
        var options = new Nova68.Assembler.AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var dir = Path.Combine(Root(), "HD", "system", "apps");
        foreach (var app in new[] { "archives", "terminal" })
        {
            var r = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(dir, app + ".s"), options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            Assert.Equal(File.ReadAllBytes(Path.Combine(dir, app + ".app")), r.Output);
        }
    }
}
