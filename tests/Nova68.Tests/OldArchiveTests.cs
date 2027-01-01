using System.Text;

namespace Nova68.Tests;

// LZX, zoo and the old computers' disks (ADF, DMS, ST, MSA), made here as their tools make them
// (ArchiveWriters), listed and unpacked by Archives as NovaOS asks for them
public class OldArchiveTests
{
    private static readonly Nova68.Archives.Archives Archives = new();

    private sealed class Temp : IDisposable
    {
        public readonly string Dir = Directory.CreateTempSubdirectory("nova68-old").FullName;
        public string File(string name, byte[] bytes) { var p = Path.Combine(Dir, name); System.IO.File.WriteAllBytes(p, bytes); return p; }
        public void Dispose() => Directory.Delete(Dir, true);
    }

    private static string Listing(string path) =>
        string.Join(" ", Archives.List(path)!.Select(e => e.IsFolder ? e.Path + "/" : $"{e.Path}:{e.Size}"));

    [Fact]
    public void LZX_files_alone_merged_and_stored_unpack_as_they_were_their_CRCs_checked()
    {
        using var t = new Temp();
        var a = ArchiveWriters.Sample(40000, 1);
        var b = ArchiveWriters.Sample(25000, 2);
        var c = ArchiveWriters.Sample(70000, 3);                // (all three kinds of block, matches far back)
        var d = "Stored as it is\n"u8.ToArray();
        var lzx = ArchiveWriters.Lzx([[("a.txt", a)], [("dir/b.txt", b), ("c.bin", c)], [("d.txt", d)]], new HashSet<string> { "d.txt" });
        var path = t.File("t.lzx", lzx);
        Assert.Equal("a.txt:40000 dir/b.txt:25000 c.bin:70000 d.txt:16", Listing(path));
        Assert.Equal(new DateTime(1996, 12, 15, 13, 37, 21, DateTimeKind.Utc), Archives.List(path)![0].Time);
        Assert.Equal(4, Archives.Extract(path, Path.Combine(t.Dir, "out"), null, false));
        Assert.Equal(a, File.ReadAllBytes(Path.Combine(t.Dir, "out", "a.txt")));
        Assert.Equal(b, File.ReadAllBytes(Path.Combine(t.Dir, "out", "dir", "b.txt")));
        Assert.Equal(c, File.ReadAllBytes(Path.Combine(t.Dir, "out", "c.bin")));
        Assert.Equal(d, File.ReadAllBytes(Path.Combine(t.Dir, "out", "d.txt")));

        lzx[^20] ^= 0x55;                                       // a byte of the last packed data changed: its CRC says so
        var damaged = t.File("bad.lzx", lzx);
        Assert.Throws<InvalidDataException>(() => Archives.Extract(damaged, Path.Combine(t.Dir, "bad"), p => p == "c.bin", false));
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void An_Amiga_disk_lists_its_folders_and_files_OFS_and_FFS(bool ffs)
    {
        using var t = new Temp();
        var big = ArchiveWriters.Sample(60000, 4);              // (more than 72 blocks: an extension block)
        var path = t.File("work.adf", ArchiveWriters.Adf("Work", ffs,
            ("Readme", "Hello from the Amiga\n"u8.ToArray()), ("s/startup-sequence", "Demo\n"u8.ToArray()),
            ("Demo/Demo", big), ("Demo/Empty", [])));
        Assert.Equal("Demo/ Demo/Demo:60000 Demo/Empty:0 Readme:21 s/ s/startup-sequence:5", Listing(path));
        Assert.Equal(new DateTime(1996, 12, 15, 13, 37, 21, DateTimeKind.Utc), Archives.List(path)![2].Time);
        Archives.Extract(path, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "out", "Demo", "Demo")));
        Assert.Equal("Demo\n", File.ReadAllText(Path.Combine(t.Dir, "out", "s", "startup-sequence")));
        Assert.Equal("Work", Nova68.Archives.Adf.Name(File.ReadAllBytes(path)));

        var own = new byte[901120];                             // a disk that boots its own way: no files
        "DOS"u8.CopyTo(own);
        Assert.Null(Archives.List(t.File("game.adf", own)));

        var wiped = File.ReadAllBytes(path);                    // a boot block with no "DOS" in it, the root a root:
        Array.Clear(wiped, 0, 1024);                            // read all the same, OFS or FFS seen from a file
        var bare = t.File("wiped.adf", wiped);
        Assert.Equal("Demo/ Demo/Demo:60000 Demo/Empty:0 Readme:21 s/ s/startup-sequence:5", Listing(bare));
        Archives.Extract(bare, Path.Combine(t.Dir, "bare"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "bare", "Demo", "Demo")));
        Assert.Equal("Hello from the Amiga\n", File.ReadAllText(Path.Combine(t.Dir, "bare", "Readme")));
    }

    [Fact]
    public void A_DMS_disk_unpacks_its_tracks_and_shows_its_files_the_whole_disk_and_its_FILE_ID_DIZ()
    {
        using var t = new Temp();
        var disk = ArchiveWriters.Adf("Party", false, ("Intro", ArchiveWriters.Sample(30000, 5)), ("s/startup-sequence", "Intro\n"u8.ToArray()));
        var path = t.File("party.dms", ArchiveWriters.Dms(disk, "A party disk\nby us\0\0\0"));
        Assert.Equal("Intro:30000 s/ s/startup-sequence:6 party.adf:901120 FILE_ID.DIZ:18", Listing(path));
        Archives.Extract(path, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(disk, File.ReadAllBytes(Path.Combine(t.Dir, "out", "party.adf")));
        Assert.Equal("A party disk\nby us", File.ReadAllText(Path.Combine(t.Dir, "out", "FILE_ID.DIZ")));
        Assert.Equal(ArchiveWriters.Sample(30000, 5), File.ReadAllBytes(Path.Combine(t.Dir, "out", "Intro")));

        var bytes = ArchiveWriters.Dms(disk);
        bytes[56 + 20 + 100] ^= 1;                              // track 0's data changed: its CRC says so
        Assert.Throws<InvalidDataException>(() => Nova68.Archives.Dms.Unpack(bytes));
    }

    [Fact]
    public void An_Atari_ST_disk_and_its_MSA_list_their_FAT12_files_the_MSA_its_whole_disk_too()
    {
        using var t = new Temp();
        var program = ArchiveWriters.Sample(5000, 6);
        var disk = ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()), ("GAMES/PONG.PRG", program), ("GAMES/HISCORE.DAT", []));
        var st = t.File("games.st", disk);
        Assert.Equal("README.TXT:10 GAMES/ GAMES/PONG.PRG:5000 GAMES/HISCORE.DAT:0", Listing(st));
        Assert.Equal(new DateTime(1991, 6, 17, 13, 37, 20, DateTimeKind.Utc), Archives.List(st)![0].Time);
        Archives.Extract(st, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(program, File.ReadAllBytes(Path.Combine(t.Dir, "out", "GAMES", "PONG.PRG")));

        var msa = ArchiveWriters.Msa(disk);
        Assert.True(msa.Length < disk.Length / 4);
        var path = t.File("games.msa", msa);
        Assert.Equal("README.TXT:10 GAMES/ GAMES/PONG.PRG:5000 GAMES/HISCORE.DAT:0 games.st:737280", Listing(path));
        Archives.Extract(path, Path.Combine(t.Dir, "msa"), p => p == "games.st", false);
        Assert.Equal(disk, File.ReadAllBytes(Path.Combine(t.Dir, "msa", "games.st")));
    }

    // A disk with every file deleted, as TOS deletes (the name's first letter gone, the chains set free): the
    // deleted files are shown, in a folder Deleted, each read as the clusters after its first
    [Fact]
    public void An_Atari_ST_disk_with_every_file_deleted_shows_the_deleted_ones()
    {
        using var t = new Temp();
        var program = ArchiveWriters.Sample(5000, 6);
        var disk = ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()), ("GAMES/PONG.PRG", program));
        const int root = 11 * 512, data = 18 * 512;
        var games = -1;
        for (var e = root; disk[e] != 0; e += 32)
        {
            if ((disk[e + 11] & 0x10) != 0) games = data + ((disk[e + 26] | disk[e + 27] << 8) - 2) * 1024;
            disk[e] = 0xE5;
        }
        for (var e = games; disk[e] != 0; e += 32)
            if (disk[e] != '.') disk[e] = 0xE5;
        Array.Clear(disk, 512 + 3, 10 * 512 - 3);               // both FATs: all free
        Array.Clear(disk, 512 + 5 * 512 + 3, 0);
        disk[512 + 5 * 512] = 0xF9; disk[512 + 5 * 512 + 1] = 0xFF; disk[512 + 5 * 512 + 2] = 0xFF;
        var st = t.File("erased.st", disk);
        Assert.Equal("Deleted/ Deleted/_EADME.TXT:10 Deleted/_AMES/ Deleted/_AMES/_ONG.PRG:5000", Listing(st));
        Archives.Extract(st, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(program, File.ReadAllBytes(Path.Combine(t.Dir, "out", "Deleted", "_AMES", "_ONG.PRG")));
        Assert.Equal("Atari ST\r\n", File.ReadAllText(Path.Combine(t.Dir, "out", "Deleted", "_EADME.TXT")));

        Assert.Equal("", Listing(t.File("blank.st", new byte[720 * 1024])));      // (nothing at all on it)
    }

    [Fact]
    public void A_CDs_image_lists_its_files_by_their_plain_names_or_by_Joliets_long_ones()
    {
        using var t = new Temp();
        var big = ArchiveWriters.Sample(5000, 9);           // (more than two sectors)
        var plain = t.File("plain.iso", ArchiveWriters.Iso(false, ("README.TXT", "A CD\r\n"u8.ToArray()), ("GAMES/PONG.PRG", big), ("GAMES/DATA/EMPTY.DAT", [])));
        Assert.Equal("GAMES/ GAMES/DATA/ GAMES/DATA/EMPTY.DAT:0 GAMES/PONG.PRG:5000 README.TXT:6", Listing(plain));
        Assert.Equal(new DateTime(1999, 12, 31, 23, 59, 58, DateTimeKind.Utc), Archives.List(plain)![^1].Time);
        Archives.Extract(plain, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "out", "GAMES", "PONG.PRG")));
        Assert.True(Directory.Exists(Path.Combine(t.Dir, "out", "GAMES", "DATA")));

        var joliet = t.File("long.iso", ArchiveWriters.Iso(true, ("Read Me First.txt", "A CD\r\n"u8.ToArray()), ("Spel och sånt/Pong, the game.prg", big)));
        Assert.Equal("Spel och sånt/ Spel och sånt/Pong, the game.prg:5000 Read Me First.txt:6", Listing(joliet));
        Archives.Extract(joliet, Path.Combine(t.Dir, "long"), p => p.EndsWith(".prg"), false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "long", "Spel och sånt", "Pong, the game.prg")));
        Assert.False(File.Exists(Path.Combine(t.Dir, "long", "Read Me First.txt")));

        // whole sectors of 2352 bytes (a .bin's), named .iso: read too; a file that is no CD: not one
        var raw = new byte[File.ReadAllBytes(plain).Length / 2048 * 2352];
        for (var k = 0; k < raw.Length / 2352; k++) File.ReadAllBytes(plain).AsSpan(k * 2048, 2048).CopyTo(raw.AsSpan(k * 2352 + 16));
        Assert.Equal(Listing(plain), Listing(t.File("raw.iso", raw)));
        Assert.False(Nova68.Archives.Iso.IsIso(t.File("not.iso", new byte[100_000])));
        // cut short: damaged
        var cut = t.File("cut.iso", File.ReadAllBytes(plain)[..(21 * 2048 + 100)]);
        Assert.Throws<InvalidDataException>(() => Archives.Extract(cut, Path.Combine(t.Dir, "cut"), null, false));
    }

    // An Amiga's hardfile: a partition as it is (.hdf), and a whole disk with a Rigid Disk Block, whose partitions
    // are folders by their volumes' names; one whose file system is not AmigaDOS's own is not read
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void An_Amigas_hardfile_lists_its_files_alone_or_as_the_partitions_of_a_Rigid_Disk_Block(bool ffs)
    {
        using var t = new Temp();
        var big = ArchiveWriters.Sample(60_000, 3);             // (more blocks than a header lists: extension blocks)
        var work = ArchiveWriters.Adf("Work", ffs, ("S/Startup-Sequence", "echo hello\n"u8.ToArray()), ("Devs/Printers/big", big), ("Disk.info", [1, 2, 3]));
        var alone = t.File("work.hdf", work);
        Assert.Equal("Devs/ Devs/Printers/ Devs/Printers/big:60000 Disk.info:3 S/ S/Startup-Sequence:11", Listing(alone));
        Assert.Equal(new DateTime(1996, 12, 15, 13, 37, 21, DateTimeKind.Utc), Archives.List(alone)![^1].Time);
        Archives.Extract(alone, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "out", "Devs", "Printers", "big")));

        var games = ArchiveWriters.Adf("Games", !ffs, ("Pong/pong", big));
        var whole = t.File("whole.hdf", ArchiveWriters.Rdb(work, games));
        Assert.Equal("Work/ Work/Devs/ Work/Devs/Printers/ Work/Devs/Printers/big:60000 Work/Disk.info:3 Work/S/ Work/S/Startup-Sequence:11 "
            + "Games/ Games/Pong/ Games/Pong/pong:60000", Listing(whole));
        Archives.Extract(whole, Path.Combine(t.Dir, "whole"), p => p.StartsWith("Games/"), false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "whole", "Games", "Pong", "pong")));
        Assert.False(Directory.Exists(Path.Combine(t.Dir, "whole", "Work")));

        // a partition of another file system (PFS) beside one of AmigaDOS's: that one alone, its files at the top
        var other = (byte[])games.Clone();
        "PFS\x01"u8.CopyTo(other);
        Assert.Equal(Listing(alone), Listing(t.File("mixed.hdf", ArchiveWriters.Rdb(other, work))));
        // none of them read, or no disk at all: not an archive
        Assert.Null(Archives.List(t.File("pfs.hdf", ArchiveWriters.Rdb(other))));
        Assert.Null(Archives.List(t.File("noise.hdf", ArchiveWriters.Sample(200_000, 5))));
        // cut short: damaged
        var cut = t.File("cut.hdf", work[..(900 * 512)]);
        Assert.ThrowsAny<Exception>(() => Archives.Extract(cut, Path.Combine(t.Dir, "cut"), null, false));
    }

    // A hard disk of the Atari's or the PC's: FAT16 and FAT32 with long names, under the PC's table of partitions
    // (with an extended chain), under Atari's (AHDI, with an XGM chain), or with no table at all; several
    // partitions are folders C, D, E …; the same in a VHD, as it is or one that grows
    [Fact]
    public void An_Ataris_or_a_PCs_hard_disk_lists_its_FAT_partitions_plain_or_in_a_VHD()
    {
        using var t = new Temp();
        var big = ArchiveWriters.Sample(5000, 9);               // (ten clusters, others between them)
        var c = ArchiveWriters.Fat(16, ("AUTO/XBOOT.PRG", big), ("DESKTOP.INF", "#a000000\r\n"u8.ToArray()), ("Read Me First.txt", "Hello\r\n"u8.ToArray()),
            ("Mina dokument/Ett långt namn på en fil.text", big), ("EMPTY.DAT", []));
        const string files = "AUTO/ AUTO/XBOOT.PRG:5000 DESKTOP.INF:10 Read Me First.txt:7 Mina dokument/ Mina dokument/Ett långt namn på en fil.text:5000 EMPTY.DAT:0";
        var alone = t.File("c.img", c);
        Assert.Equal(files, Listing(alone));
        Assert.Equal(new DateTime(1996, 12, 15, 13, 37, 20, DateTimeKind.Utc), Archives.List(alone)![1].Time);
        Archives.Extract(alone, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "out", "AUTO", "XBOOT.PRG")));
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "out", "Mina dokument", "Ett långt namn på en fil.text")));
        Assert.Equal(files, Listing(t.File("c32.img", ArchiveWriters.Fat(32, ("AUTO/XBOOT.PRG", big), ("DESKTOP.INF", "#a000000\r\n"u8.ToArray()),
            ("Read Me First.txt", "Hello\r\n"u8.ToArray()), ("Mina dokument/Ett långt namn på en fil.text", big), ("EMPTY.DAT", [])))));

        // one partition: its files at the top; four: C to F, the last two behind the chain
        Assert.Equal(files, Listing(t.File("one.hd", ArchiveWriters.Mbr((0x06, c)))));
        var d = ArchiveWriters.Fat(16, ("D.TXT", "d"u8.ToArray()));
        var e = ArchiveWriters.Fat(32, ("E.TXT", "e"u8.ToArray()));
        var f = ArchiveWriters.Fat(16, ("GAMES/F.TXT", "f"u8.ToArray()));
        const string four = "C/ C/D.TXT:1 D/ D/E.TXT:1 E/ E/GAMES/ E/GAMES/F.TXT:1 F/ F/D.TXT:1";
        Assert.Equal(four, Listing(t.File("four.img", ArchiveWriters.Mbr((0x06, d), (0x0B, e), (0x0E, f), (0x04, d)))));
        Assert.Equal("C/ C/D.TXT:1 D/ D/GAMES/ D/GAMES/F.TXT:1 E/ E/D.TXT:1 F/ F/GAMES/ F/GAMES/F.TXT:1",
            Listing(t.File("ahdi.hd", ArchiveWriters.Ahdi(d, f, d, f))));
        // a partition that is no FAT (Linux's) between them: left out
        Assert.Equal("C/ C/D.TXT:1 D/ D/GAMES/ D/GAMES/F.TXT:1", Listing(t.File("linux.img", ArchiveWriters.Mbr((0x06, d), (0x83, new byte[64 * 512]), (0x06, f)))));

        // in a VHD: the disk and a foot, or one that grows (its empty blocks not kept)
        var disk = ArchiveWriters.Mbr((0x06, d), (0x0B, e), (0x0E, f), (0x04, d));
        Assert.Equal(four, Listing(t.File("fixed.vhd", ArchiveWriters.Vhd(disk, false))));
        var growing = ArchiveWriters.Vhd(disk, true);
        Assert.True(growing.Length < disk.Length / 4);
        Assert.Equal(four, Listing(t.File("growing.vhd", growing)));
        Archives.Extract(t.File("big.vhd", ArchiveWriters.Vhd(ArchiveWriters.Mbr((0x06, c)), true)), Path.Combine(t.Dir, "vhd"), null, false);
        Assert.Equal(big, File.ReadAllBytes(Path.Combine(t.Dir, "vhd", "Mina dokument", "Ett långt namn på en fil.text")));

        Assert.Null(Archives.List(t.File("empty.img", new byte[300_000])));
    }

    // A CD's or a hard disk's image that holds more than the drive has room for (a gigabyte is kept free) is not begun
    [Fact]
    public void An_image_with_more_in_it_than_the_drive_has_room_for_is_not_unpacked()
    {
        using var t = new Temp();
        var image = t.File("c.img", ArchiveWriters.Fat(16, ("BIG.DAT", ArchiveWriters.Sample(50_000, 1))));
        var tight = new Nova68.Archives.Archives { Free = _ => Nova68.Archives.Archives.Spare + 40_000 };
        Assert.Throws<Nova68.Core.DriveFullException>(() => tight.Extract(image, Path.Combine(t.Dir, "out"), null, false));
        Assert.False(File.Exists(Path.Combine(t.Dir, "out", "BIG.DAT")));
        var room = new Nova68.Archives.Archives { Free = _ => Nova68.Archives.Archives.Spare + 60_000 };
        Assert.Equal(1, room.Extract(image, Path.Combine(t.Dir, "out"), null, false));
    }

    [Fact]
    public void Zoo_files_stored_and_LZW_packed_unpack_in_their_folders()
    {
        using var t = new Temp();
        var text = Encoding.ASCII.GetBytes(string.Concat(Enumerable.Repeat("Zoo, the archiver of 1986. ", 4000)));   // (the table filled: cleared)
        var mixed = ArchiveWriters.Sample(30000, 7);
        var path = t.File("t.zoo", ArchiveWriters.Zoo(("readme.txt", "Stored\n"u8.ToArray(), false), ("docs/zoo.txt", text, true), ("bin/data.bin", mixed, true)));
        Assert.Equal($"readme.txt:7 docs/zoo.txt:{text.Length} bin/data.bin:30000", Listing(path));
        Assert.Equal(new DateTime(1991, 6, 17, 13, 37, 20, DateTimeKind.Utc), Archives.List(path)![1].Time);
        Archives.Extract(path, Path.Combine(t.Dir, "out"), null, false);
        Assert.Equal(text, File.ReadAllBytes(Path.Combine(t.Dir, "out", "docs", "zoo.txt")));
        Assert.Equal(mixed, File.ReadAllBytes(Path.Combine(t.Dir, "out", "bin", "data.bin")));
        Assert.Equal("Stored\n", File.ReadAllText(Path.Combine(t.Dir, "out", "readme.txt")));
    }
}
