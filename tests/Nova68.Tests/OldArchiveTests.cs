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
