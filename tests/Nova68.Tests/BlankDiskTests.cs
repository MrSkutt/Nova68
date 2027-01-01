using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Empty disks (src/Nova68.Core/BlankDisks.cs): each kind laid out as its computer's Format leaves it, and
/// read by the project's own readers as a disk with no files.</summary>
public class BlankDiskTests
{
    private static readonly Nova68.Archives.Archives Archives = new();
    private static readonly DateTime Made = new(2027, 1, 1, 18, 30, 15);

    [Theory]
    [InlineData(BlankDisks.Pc720, ".img", 1440, 2, 112, 0xF9, 3, 9, 713)]
    [InlineData(BlankDisks.Pc1440, ".img", 2880, 1, 224, 0xF0, 9, 18, 2847)]
    [InlineData(BlankDisks.AtariSt720, ".st", 1440, 2, 112, 0xF9, 5, 9, 711)]
    public void A_PCs_and_an_Atari_STs_empty_disk_is_FAT12_as_their_Format_lays_it_out(int kind, string ending, int sectors, int cluster, int root, int media, int fat, int track, int clusters)
    {
        var d = BlankDisks.Make(kind, Made)!;
        Assert.Equal(ending, BlankDisks.Ending(kind));
        Assert.Equal(sectors * 512, d.Length);
        int W(int at) => d[at] | d[at + 1] << 8;
        Assert.Equal((512, cluster, 1, 2, root, sectors, media, fat, track, 2), (W(11), d[13], W(14), d[16], W(17), W(19), d[21], W(22), W(24), W(26)));
        Assert.Equal((0x55, 0xAA), (d[510], d[511]));
        var data = 1 + 2 * fat + root * 32 / 512;               // (the first sector of the files' clusters)
        Assert.Equal(clusters, (sectors - data) / cluster);
        Assert.True(clusters < 4085);                           // (fewer than that: FAT12)
        // Both tables: the kind of disk and an end mark, then every cluster free; the root folder and the rest empty
        for (var copy = 0; copy < 2; copy++)
        {
            var at = (1 + copy * fat) * 512;
            Assert.Equal(new byte[] { (byte)media, 0xFF, 0xFF }, d[at..(at + 3)]);
            Assert.True(d.AsSpan(at + 3, fat * 512 - 3).IndexOfAnyExcept((byte)0) < 0);
        }
        Assert.True(d.AsSpan((1 + 2 * fat) * 512).IndexOfAnyExcept((byte)0) < 0);
        if (kind == BlankDisks.AtariSt720)
        {
            // An Atari's: three bytes a PC takes for a jump, and not a disk it starts from (its words do not add up to $1234)
            Assert.Equal(new byte[] { 0xE9, 0x00, 0x4E }, d[..3]);
            var sum = 0;
            for (var i = 0; i < 512; i += 2) sum += d[i] << 8 | d[i + 1];
            Assert.NotEqual(0x1234, sum & 0xFFFF);
        }
        else
        {
            // A PC's: DOS 4's boot sector, with a serial number, a name and the file system's
            Assert.Equal(new byte[] { 0xEB, 0x3C, 0x90 }, d[..3]);
            Assert.Equal(0x29, d[38]);
            Assert.Equal("NO NAME    FAT12   ", System.Text.Encoding.ASCII.GetString(d, 43, 19));
        }
        using var t = new Temp();
        var listed = Archives.List(t.File("empty" + ending, d));
        Assert.NotNull(listed);
        Assert.Empty(listed);
    }

    [Theory, InlineData(BlankDisks.AmigaOfs, 0), InlineData(BlankDisks.AmigaFfs, 1)]
    public void An_Amigas_empty_disk_has_its_root_in_the_middle_and_a_map_of_free_blocks(int kind, int system)
    {
        var d = BlankDisks.Make(kind, Made, "Work")!;
        Assert.Equal(".adf", BlankDisks.Ending(kind));
        Assert.Equal(1760 * 512, d.Length);
        Assert.Equal(new byte[] { (byte)'D', (byte)'O', (byte)'S', (byte)system }, d[..4]);
        Assert.True(d.AsSpan(4, 1020).IndexOfAnyExcept((byte)0) < 0);      // (not a disk to start from)
        uint L(int block, int at) => BinaryPrimitives.ReadUInt32BigEndian(d.AsSpan(block * 512 + at));
        uint Sum(int block) { uint s = 0; for (var i = 0; i < 512; i += 4) s += L(block, i); return s; }

        // The root: a header of 72 empty chains, its map right and at 881, its name, its dates, the root's mark
        Assert.Equal((2u, 0u, 0u, 72u, 0u), (L(880, 0), L(880, 4), L(880, 8), L(880, 12), L(880, 16)));
        for (var chain = 0; chain < 72; chain++) Assert.Equal(0u, L(880, 24 + chain * 4));
        Assert.Equal((0xFFFF_FFFFu, 881u, 0u), (L(880, 312), L(880, 316), L(880, 320)));
        Assert.Equal(4, d[880 * 512 + 432]);
        Assert.Equal("Work", System.Text.Encoding.Latin1.GetString(d, 880 * 512 + 433, 4));
        var days = (uint)(Made.Date - new DateTime(1978, 1, 1)).Days;
        foreach (var at in new[] { 420, 472, 484 })
            Assert.Equal((days, 18u * 60 + 30, 15u * 50), (L(880, at), L(880, at + 4), L(880, at + 8)));
        Assert.Equal((0u, 0u, 0u, 1u), (L(880, 496), L(880, 500), L(880, 504), L(880, 508)));
        Assert.Equal(0u, Sum(880));

        // The map: a bit a block from block 2 on, set where it is free: all but the root and the map itself
        Assert.Equal(0u, Sum(881));
        for (var block = 2; block < 1760; block++)
        {
            var bit = block - 2;
            var free = (L(881, 4 + bit / 32 * 4) >> bit % 32 & 1) != 0;
            Assert.True(free == (block != 880 && block != 881), $"block {block}");
        }
        Assert.Equal(0x3FFF_FFFFu, L(881, 4 + 54 * 4));         // (no bits past the last block)
        Assert.True(d.AsSpan(881 * 512 + 4 + 55 * 4, 512 - 4 - 55 * 4).IndexOfAnyExcept((byte)0) < 0);
        // Nothing else on it
        Assert.True(d.AsSpan(1024, 878 * 512).IndexOfAnyExcept((byte)0) < 0);
        Assert.True(d.AsSpan(882 * 512).IndexOfAnyExcept((byte)0) < 0);

        using var t = new Temp();
        var listed = Archives.List(t.File("empty.adf", d));
        Assert.NotNull(listed);
        Assert.Empty(listed);
    }

    [Fact]
    public void There_are_five_kinds_and_no_more_and_a_long_name_is_cut_at_thirty_letters()
    {
        for (var kind = 0; kind < BlankDisks.Kinds; kind++) Assert.NotNull(BlankDisks.Make(kind, Made));
        Assert.Null(BlankDisks.Make(BlankDisks.Kinds, Made));
        Assert.Null(BlankDisks.Make(-1, Made));
        var d = BlankDisks.Make(BlankDisks.AmigaOfs, Made, new string('n', 40))!;
        Assert.Equal(30, d[880 * 512 + 432]);
        Assert.Equal(0, d[880 * 512 + 433 + 30]);
        Assert.Equal(5, BlankDisks.Make(BlankDisks.AmigaOfs, Made, "")![880 * 512 + 432]);    // (none given: "Empty")
    }

    // HOST_DISKNEW: the file at the path becomes an empty disk of the kind, as Make makes it at the host's clock, an
    // Amiga's named as the file; nothing is replaced, and the folder must be there
    [Fact]
    public void The_host_makes_an_empty_disk_as_a_file_and_replaces_nothing()
    {
        using var t = new Temp();
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram) { FromOutside = _ => Made.Ticks };
        int New(string path, uint kind)
        {
            System.Text.Encoding.UTF8.GetBytes(path + "\0").CopyTo(ram, 0x100);
            h.Write(HostInterface.Arg0, 0x100, 4);
            h.Write(HostInterface.Arg1, kind, 4);
            h.Write(HostInterface.Command, HostInterface.CmdDiskNew, 4);
            return (int)h.Read(HostInterface.Result, 4);
        }
        Assert.Equal(HostInterface.ErrNoDrive, New("a.img", 0));
        h.Mount(t.Dir);
        Directory.CreateDirectory(Path.Combine(t.Dir, "Disks"));
        for (var kind = 0; kind < BlankDisks.Kinds; kind++)
        {
            var name = $"Disks/Work {kind}{BlankDisks.Ending(kind)}";
            Assert.Equal(0, New(name, (uint)kind));
            Assert.Equal(BlankDisks.Make(kind, Made, $"Work {kind}"), File.ReadAllBytes(Path.Combine(t.Dir, name)));
        }
        // A path that is taken (by a file or a folder): nothing replaced; no such folder, no such kind, outside the drive
        File.WriteAllText(Path.Combine(t.Dir, "mine.adf"), "kept");
        Assert.Equal(HostInterface.ErrExists, New("mine.adf", BlankDisks.AmigaOfs));
        Assert.Equal("kept", File.ReadAllText(Path.Combine(t.Dir, "mine.adf")));
        Assert.Equal(HostInterface.ErrExists, New("Disks", BlankDisks.Pc720));
        Assert.Equal(HostInterface.ErrNotFound, New("none/a.img", BlankDisks.Pc720));
        Assert.Equal(HostInterface.ErrBadArgument, New("b.img", BlankDisks.Kinds));
        Assert.Equal(HostInterface.ErrAccess, New("../b.img", BlankDisks.Pc720));
        Assert.Equal(["mine.adf"], Directory.GetFiles(t.Dir).Select(Path.GetFileName));
        Assert.Equal(BlankDisks.Kinds, Directory.GetFiles(Path.Combine(t.Dir, "Disks")).Length);

        // 256 added to the kind: the file is there, an empty disk (one just made, and renamed), and is made anew:
        // an Amiga's is named as its file is now. A file that is anything else is left as it is
        const uint Again = 256;
        File.Move(Path.Combine(t.Dir, "Disks", "Work 3.adf"), Path.Combine(t.Dir, "Games.adf"));
        Assert.Equal(0, New("Games.adf", BlankDisks.AmigaOfs + Again));
        Assert.Equal(BlankDisks.Make(BlankDisks.AmigaOfs, Made, "Games"), File.ReadAllBytes(Path.Combine(t.Dir, "Games.adf")));
        Assert.Equal(HostInterface.ErrExists, New("mine.adf", BlankDisks.AmigaOfs + Again));
        Assert.Equal("kept", File.ReadAllText(Path.Combine(t.Dir, "mine.adf")));
        var used = BlankDisks.Make(BlankDisks.AmigaFfs, Made, "Used")!;             // (a disk with files on it)
        ArchiveWriters.Sample(40_000, 3).CopyTo(used, 900 * 512);
        File.WriteAllBytes(Path.Combine(t.Dir, "used.adf"), used);
        Assert.Equal(HostInterface.ErrExists, New("used.adf", BlankDisks.AmigaFfs + Again));
        Assert.Equal(used, File.ReadAllBytes(Path.Combine(t.Dir, "used.adf")));
        Assert.Equal(HostInterface.ErrNotFound, New("none.adf", BlankDisks.AmigaOfs + Again));
        Assert.Equal(HostInterface.ErrBadArgument, New("Games.adf", BlankDisks.Kinds + Again));
    }

    private sealed class Temp : IDisposable
    {
        public readonly string Dir = Directory.CreateTempSubdirectory("nova68-blank").FullName;
        public string File(string name, byte[] bytes) { var p = Path.Combine(Dir, name); System.IO.File.WriteAllBytes(p, bytes); return p; }
        public void Dispose() => Directory.Delete(Dir, true);
    }
}
