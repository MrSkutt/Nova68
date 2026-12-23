using System.Diagnostics;
using System.Text;
using Nova68.Archives;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

/// <summary>Files damaged at random (the same way each run): their readers say so, and nothing else happens.</summary>
[Collection(nameof(CpuCollection))]
public class DamagedFilesTests : IDisposable
{
    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-damaged-").FullName;
    public void Dispose() => Directory.Delete(_dir, true);

    private static readonly byte[] Text = Encoding.ASCII.GetBytes(string.Concat(Enumerable.Range(0, 400).Select(i => $"line {i} of a text\n")));

    // A copy damaged: some bytes others, or a length that is absurd, or cut short
    private static byte[] Damage(byte[] whole, Random random)
    {
        var b = (byte[])whole.Clone();
        // (the start is where the headers are)
        int Place() => random.Next(2) == 0 ? random.Next(Math.Min(b.Length, 400)) : random.Next(b.Length);
        switch (random.Next(3))
        {
            case 0:
                for (var n = random.Next(1, 12); n > 0; n--) b[Place()] = (byte)random.Next(256);
                break;
            case 1:
                var at = Place();
                for (var i = at; i < Math.Min(b.Length, at + 4); i++) b[i] = (byte)(random.Next(2) == 0 ? 0xFF : 0x7F);
                break;
            default:
                Array.Resize(ref b, random.Next(1, b.Length));
                break;
        }
        return b;
    }

    private Dictionary<string, byte[]> Archives()
    {
        var text = Path.Combine(_dir, "text.txt");
        File.WriteAllBytes(text, Text);
        var made = new Dictionary<string, byte[]>();
        foreach (var name in new[] { "a.zip", "a.tar", "a.tar.gz", "a.gz" })
        {
            var path = Path.Combine(_dir, name);
            new Archives.Archives().Create(path, [text]);
            made[name] = File.ReadAllBytes(path);
            File.Delete(path);
        }
        var disk = ArchiveWriters.Adf("Work", false, ("a.txt", Text), ("s/b.txt", Text));
        var st = ArchiveWriters.AtariSt(("README.TXT", Text), ("GAMES/PONG.PRG", Text));
        made["a.lzx"] = ArchiveWriters.Lzx([[("a.txt", Text)]]);
        made["a.zoo"] = ArchiveWriters.Zoo(("a.txt", Text, true));
        made["a.adf"] = disk;
        made["a.dms"] = ArchiveWriters.Dms(disk);
        made["a.st"] = st;
        made["a.msa"] = ArchiveWriters.Msa(st);
        return made;
    }

    [Fact]
    public void Damaged_archives_are_told_as_damaged()
    {
        var random = new Random(68);
        var archives = new Archives.Archives();
        foreach (var (name, whole) in Archives())
            for (var n = 0; n < 60; n++)
            {
                var path = Path.Combine(_dir, name);
                File.WriteAllBytes(path, Damage(whole, random));
                Told(name, n, () => archives.List(path));
                Told(name, n, () => archives.Extract(path, Path.Combine(_dir, "out"), null, true));
            }
    }

    [Fact]
    public void Damaged_songs_are_told_as_damaged()
    {
        var random = new Random(68);
        var songs = new Dictionary<string, byte[]>
        {
            ["a.mod"] = Modules.Mod(), ["a.xm"] = Modules.Xm(), ["a.sid"] = SidTests.Psid(), ["a.sndh"] = SndhTests.Song(),
            ["a.amostrk"] = Encoding.UTF8.GetBytes(Modules.Amostrk()), ["a.ym"] = [.. "YM3!"u8, .. new byte[14 * 50]],
        };
        foreach (var (name, whole) in songs)
            for (var n = 0; n < 150; n++)
            {
                var path = Path.Combine(_dir, name);
                File.WriteAllBytes(path, Damage(whole, random));
                Told(name, n, () => SongFiles.ToN68s(path));
                Told(name, n, () => SongFiles.Info(path));
            }
    }

    private static void Told(string name, int n, Action read)
    {
        try { read(); }
        catch (Exception e) when (e is InvalidDataException or FormatException or NotSupportedException or IOException) { }
        catch (Exception e) { Assert.Fail($"{name}, damaged copy {n}: {e}"); }
    }

    // An -lh5- entry that says it is larger than it is
    private static byte[] Lh5(int size, int packed)
    {
        var b = new byte[24 + 1 + packed + 1];
        b[0] = 23;
        "-lh5-"u8.CopyTo(b.AsSpan(2));
        BitConverter.GetBytes(packed).CopyTo(b, 7);
        BitConverter.GetBytes(size).CopyTo(b, 11);
        b[21] = 1;
        b[22] = (byte)'a';
        for (var i = 0; i < packed; i++) b[25 + i] = (byte)(i * 37);
        return b;
    }

    [Fact]
    public void A_size_that_cannot_be_is_not_unpacked_for_a_minute()
    {
        var clock = Stopwatch.StartNew();
        Assert.Throws<InvalidDataException>(() => YmFile.Read(Lh5(0x4000_0000, 2000), "slow"));
        Assert.Throws<InvalidDataException>(() => Lha.Unpack(Lh5(0x4000_0000, 2000)));
        Assert.Throws<InvalidDataException>(() => Lha.Unpack(Lh5(200 << 20, 2000)));
        Assert.True(clock.Elapsed.TotalSeconds < 10, $"{clock.Elapsed}");
    }

    [Fact]
    public void An_error_no_one_thought_of_is_an_answer_and_the_machine_runs_on()
    {
        File.WriteAllText(Path.Combine(_dir, "odd.xm"), "x");
        using var m = new Machine();
        m.Host.Mount(_dir);
        m.Host.SongReader = (_, _) => throw new IndexOutOfRangeException("odd");
        Encoding.ASCII.GetBytes("/odd.xm\0").CopyTo(m.Bus.Ram, 0x1000);
        m.Host.Write(HostInterface.Arg0, 0x1000, 4);
        m.Host.Write(HostInterface.Arg1, 0x2000, 4);
        m.Host.Write(HostInterface.Arg2, 0x1000, 4);
        m.Host.Write(HostInterface.Command, HostInterface.CmdSong, 4);
        Assert.Equal(HostInterface.ErrNotSong, (int)m.Host.Read(HostInterface.Result, 4));
    }
}
