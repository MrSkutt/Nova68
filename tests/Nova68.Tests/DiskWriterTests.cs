using System.Buffers.Binary;
using System.Text;
using Nova68.Archives;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A disk's image written from the folder it was unpacked to (src/Nova68.Archives/DiskWriter.cs, the
/// host's DISKSAVE): a PC's and an Atari ST's with FAT12, an Amiga's with the old and the fast file system. What is
/// written is read back by the project's readers; the layout itself has been checked with macOS's fsck_msdos and
/// with amitools' xdfscan, which these tests do not need.</summary>
public class DiskWriterTests
{
    private static readonly Nova68.Archives.Archives Archives = new();
    private static readonly DateTime Made = new(2027, 1, 1, 18, 30, 15);

    private sealed class Work : IDisposable
    {
        public readonly string Dir = Directory.CreateTempSubdirectory("nova68-write").FullName;
        public string Image = "", Folder = "";

        /// <summary>The disk as an image file, unpacked to a folder as a drive has it.</summary>
        public Work Put(string name, byte[] disk)
        {
            Image = Path.Combine(Dir, name);
            File.WriteAllBytes(Image, disk);
            Folder = Path.Combine(Dir, "in-" + name);
            Archives.Extract(Image, Folder, null, true);
            return this;
        }
        public string File_(string path, byte[] bytes)
        {
            var full = Path.Combine(Folder, path.Replace('/', Path.DirectorySeparatorChar));
            Directory.CreateDirectory(Path.GetDirectoryName(full)!);
            File.WriteAllBytes(full, bytes);
            return full;
        }
        public int Tell(out long needed, out long room) => Archives.SaveDisk(Image, Folder, false, out needed, out room);
        public int Tell() => Tell(out _, out _);
        public int Write() => Archives.SaveDisk(Image, Folder, true, out _, out _);
        public byte[] Disk => File.ReadAllBytes(Image);
        public string[] Listing => [.. Archives.List(Image)!.Select(e => e.IsFolder ? e.Path + "/" : $"{e.Path}:{e.Size}")];

        /// <summary>A file on the image, read by the readers.</summary>
        public byte[] Read(string path)
        {
            var to = Path.Combine(Dir, "out-" + Guid.NewGuid().ToString("N"));
            Archives.Extract(Image, to, null, true);
            return File.ReadAllBytes(Path.Combine(to, path.Replace('/', Path.DirectorySeparatorChar)));
        }
        public void Dispose() => Directory.Delete(Dir, true);
    }

    private static string Name(int kind) => "disk" + BlankDisks.Ending(kind);
    private static long Room(int kind) => kind switch { BlankDisks.Pc720 => 713 * 1024, BlankDisks.Pc1440 => 2847 * 512, BlankDisks.AtariSt720 => 711 * 1024, _ => 1756 * 512 };
    private static int Boot(int kind) => kind >= BlankDisks.AmigaOfs ? 1024 : 512;

    [Theory, InlineData(0), InlineData(1), InlineData(2), InlineData(3), InlineData(4)]
    public void An_empty_disk_is_filled_from_its_folder_read_back_and_emptied_again(int kind)
    {
        var blank = BlankDisks.Make(kind, Made, "Work")!;
        using var w = new Work().Put(Name(kind), blank);
        Assert.Equal(DiskWriter.Same, w.Tell());                // (as it was unpacked: nothing to write)
        Assert.Equal(DiskWriter.Same, w.Write());
        Assert.Equal(blank, w.Disk);

        // Files of a few bytes and of many blocks (an Amiga's file of more than 72 has a list block after its
        // header), one of none, folders in folders and an empty one
        var files = new (string Path, byte[] Data)[]
        {
            ("README.TXT", "Hello\r\n"u8.ToArray()), ("BIG.BIN", ArchiveWriters.Sample(100_000, 1)), ("EMPTY", []),
            ("SUB/INNER.DAT", ArchiveWriters.Sample(5000, 2)), ("SUB/DEEP/X.DAT", ArchiveWriters.Sample(40_000, 3)),
        };
        foreach (var (path, data) in files) w.File_(path, data);
        Directory.CreateDirectory(Path.Combine(w.Folder, "NONE"));
        Assert.Equal(DiskWriter.Changed, w.Tell(out var needed, out var room));
        Assert.Equal(Room(kind), room);
        Assert.InRange(needed, 145_000, 165_000);
        Assert.Equal(blank, w.Disk);                            // (told, not written)
        Assert.Equal(DiskWriter.Same, w.Write());
        Assert.Equal(DiskWriter.Same, w.Tell());                // the image holds what the folder does now
        Assert.Equal(["BIG.BIN:100000", "EMPTY:0", "NONE/", "README.TXT:7", "SUB/", "SUB/DEEP/", "SUB/DEEP/X.DAT:40000", "SUB/INNER.DAT:5000"],
            w.Listing.Order(StringComparer.Ordinal));
        foreach (var (path, data) in files) Assert.Equal(data, w.Read(path));
        Assert.Equal(blank[..Boot(kind)], w.Disk[..Boot(kind)]);    // (what it starts from is as it was)

        // All of it taken away: an empty disk again, a PC's and an Atari's byte for byte as Format left it
        foreach (var entry in Directory.GetFileSystemEntries(w.Folder))
            if (Directory.Exists(entry)) Directory.Delete(entry, true); else File.Delete(entry);
        Assert.Equal(DiskWriter.Changed, w.Tell());
        Assert.Equal(DiskWriter.Same, w.Write());
        Assert.Empty(w.Listing);
        if (kind < BlankDisks.AmigaOfs) Assert.Equal(blank, w.Disk);
        else
        {
            Assert.Equal(blank[(881 * 512)..], w.Disk[(881 * 512)..]);      // (its map of free blocks, and all after it)
            Assert.Equal("Work", Encoding.Latin1.GetString(w.Disk, 880 * 512 + 433, 4));
        }
    }

    [Theory, InlineData(0), InlineData(1), InlineData(2), InlineData(3), InlineData(4)]
    public void More_than_the_disk_holds_is_told_and_not_written(int kind)
    {
        var blank = BlankDisks.Make(kind, Made)!;
        using var w = new Work().Put(Name(kind), blank);
        w.File_("SMALL.TXT", "fits"u8.ToArray());
        w.File_("HUGE.BIN", ArchiveWriters.Sample(1_500_000, 4));
        Assert.Equal(DiskWriter.Full, w.Tell(out var needed, out var room));
        Assert.Equal(Room(kind), room);
        Assert.InRange(needed, 1_500_000, 1_620_000);
        Assert.Equal(DiskWriter.Full, w.Write());
        Assert.Equal(blank, w.Disk);
        // A file that just fills it fits: the last block is the disk's last
        File.Delete(Path.Combine(w.Folder, "HUGE.BIN"));
        File.Delete(Path.Combine(w.Folder, "SMALL.TXT"));
        var per = kind == BlankDisks.AmigaOfs ? 488 : 512;
        long blocks = kind >= BlankDisks.AmigaOfs ? 1756 : room / 512, most = blocks;
        if (kind >= BlankDisks.AmigaOfs)                        // (a header, and a list block for each 72 blocks after the first 72)
            for (most = blocks; 1 + most + (most > 72 ? (most - 72 + 71) / 72 : 0) > blocks;) most--;
        var all = ArchiveWriters.Sample((int)(most * per), 5);
        w.File_("ALL.BIN", all);
        Assert.Equal(DiskWriter.Same, w.Write());
        Assert.Equal(all, w.Read("ALL.BIN"));
        w.File_("ONE.TXT", "x"u8.ToArray());                    // (one byte more: no room)
        Assert.Equal(DiskWriter.Full, w.Write());
    }

    [Fact]
    public void A_PCs_disk_keeps_long_names_an_Atari_STs_gets_short_ones_and_an_Amigas_thirty_letters()
    {
        var names = new[] { "a long name with spaces.text", "åäö.txt", "readme.txt", "longname one.txt", "longname two.txt", "Mixed.Case.Name.tar.gz" };
        void Fill(Work w) { for (var i = 0; i < names.Length; i++) w.File_(names[i], new byte[i + 1]); }

        // A PC's: each name beside a short one, read back as it was typed
        using (var pc = new Work().Put("disk.img", BlankDisks.Make(BlankDisks.Pc1440, Made)!))
        {
            Fill(pc);
            Assert.Equal(DiskWriter.Same, pc.Write());
            Assert.Equal(DiskWriter.Same, pc.Tell());
            Assert.Equal(names.Select((n, i) => $"{n}:{i + 1}").Order(StringComparer.Ordinal), pc.Listing.Order(StringComparer.Ordinal));
            // (and the short names are there for a DOS that knows no others: eight letters and three, capitals)
            var d = pc.Disk;
            var shorts = new List<string>();
            for (var at = 19 * 512; d[at] != 0; at += 32)
                if (d[at + 11] != 0x0F) shorts.Add(Encoding.ASCII.GetString(d, at, 11));
            Assert.Equal(["ALONGN~1TEX", "LONGNA~1TXT", "LONGNA~2TXT", "MIXEDC~1GZ ", "README  TXT", "___~1   TXT"], shorts.Order(StringComparer.Ordinal));
        }

        // An Atari ST's: only the short ones, which TOS reads
        using (var st = new Work().Put("disk.st", BlankDisks.Make(BlankDisks.AtariSt720, Made)!))
        {
            Fill(st);
            Assert.Equal(DiskWriter.Same, st.Write());
            Assert.Equal(["ALONGN~1.TEX:1", "LONGNA~1.TXT:4", "LONGNA~2.TXT:5", "MIXEDC~1.GZ:6", "README.TXT:3", "___~1.TXT:2"], st.Listing.Order(StringComparer.Ordinal));
        }

        // An Amiga's: as typed, capitals and small letters and the letters of Latin-1; thirty letters at most
        using var amiga = new Work().Put("disk.adf", BlankDisks.Make(BlankDisks.AmigaOfs, Made)!);
        Fill(amiga);
        amiga.File_(new string('n', 40) + ".txt", "long"u8.ToArray());
        Assert.Equal(DiskWriter.Same, amiga.Write());
        Assert.Equal(names.Select((n, i) => $"{n}:{i + 1}").Append(new string('n', 30) + ":4").Order(StringComparer.Ordinal), amiga.Listing.Order(StringComparer.Ordinal));
    }

    // A disk that has files on it (made as TOS and AmigaDOS make them, by the tests' own writers) is not written
    // when nothing has been changed; changed, it keeps its boot sector, and its files their order with the new ones
    // after them
    [Fact]
    public void A_disk_with_files_is_as_it_was_until_something_is_changed_and_keeps_its_boot_sector_and_order()
    {
        byte[] a = ArchiveWriters.Sample(3000, 1), b = ArchiveWriters.Sample(700, 2), c = ArchiveWriters.Sample(9000, 3), n = ArchiveWriters.Sample(1234, 4);
        var disk = ArchiveWriters.AtariSt(("ZZ.TXT", a), ("AA.TXT", b), ("DIR/IN.BIN", c));
        for (var i = 30; i < 400; i++) disk[i] = (byte)(i * 7);                 // (a boot sector's program)
        using (var st = new Work().Put("games.st", disk))
        {
            Assert.Equal(DiskWriter.Same, st.Tell());
            Assert.Equal(DiskWriter.Same, st.Write());
            Assert.Equal(disk, st.Disk);
            File.Delete(Path.Combine(st.Folder, "AA.TXT"));
            st.File_("NEW.TXT", n);
            st.File_("DIR/ALSO.TXT", b);
            Assert.Equal(DiskWriter.Changed, st.Tell());
            Assert.Equal(DiskWriter.Same, st.Write());
            Assert.Equal(["ZZ.TXT:3000", "DIR/", "DIR/IN.BIN:9000", "DIR/ALSO.TXT:700", "NEW.TXT:1234"], st.Listing);
            Assert.Equal(a, st.Read("ZZ.TXT"));
            Assert.Equal(c, st.Read("DIR/IN.BIN"));
            Assert.Equal(n, st.Read("NEW.TXT"));
            Assert.Equal(disk[..512], st.Disk[..512]);
        }

        foreach (var fast in new[] { false, true })
        {
            var adf = ArchiveWriters.Adf("Work", fast, ("s/startup-sequence", b), ("c/Dir", a), ("Readme", c));
            for (var i = 12; i < 900; i++) adf[i] = (byte)(i * 5);              // (a boot block's program)
            using var amiga = new Work().Put("work.adf", adf);
            Assert.Equal(DiskWriter.Same, amiga.Tell());
            Assert.Equal(DiskWriter.Same, amiga.Write());
            Assert.Equal(adf, amiga.Disk);
            File.Delete(Path.Combine(amiga.Folder, "Readme"));
            amiga.File_("c/List", n);
            Assert.Equal(DiskWriter.Changed, amiga.Tell());
            Assert.Equal(DiskWriter.Same, amiga.Write());
            Assert.Equal(["c/", "c/Dir:3000", "c/List:1234", "s/", "s/startup-sequence:700"], amiga.Listing.Order(StringComparer.Ordinal));
            Assert.Equal(a, amiga.Read("c/Dir"));
            Assert.Equal(n, amiga.Read("c/List"));
            Assert.Equal(b, amiga.Read("s/startup-sequence"));
            Assert.Equal(adf[..1024], amiga.Disk[..1024]);
            Assert.Equal("Work", Encoding.Latin1.GetString(amiga.Disk, 880 * 512 + 433, amiga.Disk[880 * 512 + 432]));
            Assert.Equal(fast ? 1 : 0, amiga.Disk[3]);
        }
    }

    // What is not written: a packed disk (.msa), a disk whose files are all deleted ones (shown in a folder of
    // their own), an Amiga disk whose boot block does not say whose file system it has. Changed, they are told so
    [Fact]
    public void Images_of_other_kinds_are_read_but_not_written()
    {
        var x = ArchiveWriters.Sample(2000, 1);
        var st = ArchiveWriters.AtariSt(("A.TXT", x));
        var deleted = (byte[])st.Clone();
        deleted[11 * 512] = 0xE5;                               // (its only file deleted: its name's first letter, and its
        foreach (var fat in new[] { 1, 6 })                     //   clusters free again in both tables)
            Array.Clear(deleted, fat * 512 + 3, 5 * 512 - 3);
        var unsigned = ArchiveWriters.Adf("Work", false, ("Readme", x));
        unsigned[0] = unsigned[1] = unsigned[2] = 0;
        foreach (var (name, disk) in new[] { ("packed.msa", ArchiveWriters.Msa(st)), ("deleted.st", deleted), ("unsigned.adf", unsigned) })
        {
            using var w = new Work().Put(name, disk);
            Assert.True(w.Listing.Length > 0, name);
            Assert.Equal(DiskWriter.Same, w.Tell());
            w.File_("NEW.TXT", x);
            Assert.Equal(DiskWriter.NotWritten, w.Tell());
            Assert.Equal(DiskWriter.NotWritten, w.Write());
            Assert.Equal(disk, w.Disk);
        }
    }

    // Which of a folder's 72 chains a name is in: on a disk that is not international only a to z count as
    // capitals, on one that is the accented letters too. Every entry written is in its name's chain
    [Fact]
    public void An_Amigas_names_are_in_the_chains_their_hash_says()
    {
        static byte[] L(string s) => Encoding.Latin1.GetBytes(s);
        Assert.Equal((36, 71, 32, 18), (DiskWriter.AmigaHash(L("español"), false), DiskWriter.AmigaHash(L("français"), false),
            DiskWriter.AmigaHash(L("português"), false), DiskWriter.AmigaHash(L("Français.info"), false)));
        Assert.Equal((20, 47, 8, 2), (DiskWriter.AmigaHash(L("español"), true), DiskWriter.AmigaHash(L("français"), true),
            DiskWriter.AmigaHash(L("português"), true), DiskWriter.AmigaHash(L("Français.info"), true)));
        Assert.Equal(DiskWriter.AmigaHash(L("STARTUP-SEQUENCE"), false), DiskWriter.AmigaHash(L("Startup-Sequence"), true));
        Assert.Equal(DiskWriter.AmigaHash(L("÷"), false), DiskWriter.AmigaHash(L("÷"), true));      // (247 is no letter)

        foreach (var international in new[] { false, true })
        {
            var blank = BlankDisks.Make(BlankDisks.AmigaOfs, Made)!;
            if (international) blank[3] = 2;
            using var w = new Work().Put("disk.adf", blank);
            var names = new[] { "español", "français", "português", "åäö.txt", "Readme", "readme.info", "s/startup-sequence", "s/Ångström" };
            for (var i = 0; i < 40; i++) names = [.. names, $"many/file {i}"];      // (chains of several)
            foreach (var name in names) w.File_(name, L(name));
            Assert.Equal(DiskWriter.Same, w.Write());
            var d = w.Disk;
            uint G(int block, int at) => BinaryPrimitives.ReadUInt32BigEndian(d.AsSpan(block * 512 + at));
            var seen = 0;
            void Folder(int block)
            {
                for (var chain = 0; chain < 72; chain++)
                    for (var e = (int)G(block, 24 + chain * 4); e != 0; e = (int)G(e, 496))
                    {
                        Assert.Equal(chain, DiskWriter.AmigaHash(d.AsSpan(e * 512 + 433, d[e * 512 + 432]), international));
                        Assert.Equal((uint)block, G(e, 500));   // (and says whose folder it is in)
                        seen++;
                        if (G(e, 508) == 2) Folder(e);
                    }
            }
            Folder(880);
            Assert.Equal(names.Length + 2, seen);               // (and the folders s and many)
        }
    }

    // ── The host: ARCEXTRACT's flag for a disk going in a drive, and DISKSAVE ──

    private static int Do(HostInterface h, uint command, uint a0, uint a1 = 0, uint a2 = 0, uint a3 = 0)
    {
        h.Write(HostInterface.Arg0, a0, 4);
        h.Write(HostInterface.Arg1, a1, 4);
        h.Write(HostInterface.Arg2, a2, 4);
        h.Write(HostInterface.Arg3, a3, 4);
        h.Write(HostInterface.Command, command, 4);
        return (int)h.Read(HostInterface.Result, 4);
    }

    [Fact]
    public void The_host_lets_an_empty_disk_in_a_drive_notes_its_image_and_writes_the_folder_to_it()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-save").FullName;
        try
        {
            var ram = new byte[1 << 12];
            using var h = new HostInterface(ram) { Archives = Archives };
            uint Text(int at, string s) { Encoding.UTF8.GetBytes(s + "\0").CopyTo(ram, at); return (uint)at; }
            int Insert(string image, uint flags) => Do(h, HostInterface.CmdArcExtract, Text(0x100, image), Text(0x300, ".disk-a"), 0, flags);
            int Save(bool write, string folder = ".disk-a") => Do(h, HostInterface.CmdDiskSave, Text(0x300, folder), write ? 1u : 0, 0x500);
            int Long(int at) => BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(at));
            string In(string name) => Path.Combine(dir, ".disk-a", name);
            void Out() { if (Directory.Exists(In(""))) Directory.Delete(In(""), true); }

            Assert.Equal(HostInterface.ErrNoDrive, Save(false));
            h.Mount(dir);
            var blank = BlankDisks.Make(BlankDisks.Pc1440, Made)!;
            File.WriteAllBytes(Path.Combine(dir, "blank.img"), blank);
            File.WriteAllBytes(Path.Combine(dir, "never.st"), new byte[1440 * 512]);       // (never formatted)
            var loader = ArchiveWriters.AtariSt();                                          // (formatted, no files, but full
            ArchiveWriters.Sample(200_000, 9).CopyTo(loader, 40 * 512);                     //   of what loads its own way)
            File.WriteAllBytes(Path.Combine(dir, "loader.st"), loader);

            // A disk with no files goes in a drive only if it is an empty one, formatted; the folder is told
            // whose image it holds. Without the flag all is as it was
            Assert.Equal(HostInterface.ErrNotArchive, Insert("never.st", 1 + 4));
            Out();
            Assert.Equal(HostInterface.ErrNotArchive, Insert("loader.st", 1 + 4));
            Out();
            Assert.Equal(0, Insert("never.st", 1));
            Assert.False(File.Exists(In(".image")));
            Assert.Equal(0, Save(false));                       // (a folder with no image's note: nothing to write)
            Out();
            Assert.Equal(0, Insert("blank.img", 1 + 4));
            Assert.Equal("blank.img", File.ReadAllText(In(".image")));

            // Told and written: the folder as the image, changed, written, more than the disk holds
            Assert.Equal(0, Save(false));
            File.WriteAllText(In("NEW.TXT"), "hello");
            Assert.Equal(1, Save(false));
            Assert.Equal((1, 1423), (Long(0x500), Long(0x504)));        // (kilobytes: what it takes, what the disk has)
            Assert.Equal(blank, File.ReadAllBytes(Path.Combine(dir, "blank.img")));
            Assert.Equal(0, Save(true));
            Assert.Equal(["NEW.TXT"], Archives.List(Path.Combine(dir, "blank.img"))!.Select(e => e.Path));
            Assert.Equal(0, Save(false));
            var written = File.ReadAllBytes(Path.Combine(dir, "blank.img"));
            File.WriteAllBytes(In("HUGE.BIN"), ArchiveWriters.Sample(1_500_000, 2));
            Assert.Equal(3, Save(false));
            Assert.Equal(3, Save(true));
            Assert.True(Long(0x500) > Long(0x504) && Long(0x504) == 1423, $"{Long(0x500)} of {Long(0x504)}");
            Assert.Equal(written, File.ReadAllBytes(Path.Combine(dir, "blank.img")));

            // The image gone (moved, renamed or deleted), or the buffer outside the memory
            File.Delete(Path.Combine(dir, "blank.img"));
            Assert.Equal(4, Save(false));
            Assert.Equal(4, Save(true));
            Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdDiskSave, Text(0x300, ".disk-a"), 0, (1 << 12) - 4));
        }
        finally { Directory.Delete(dir, true); }
    }
}
