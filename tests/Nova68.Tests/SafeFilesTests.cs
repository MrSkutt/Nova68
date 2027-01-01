using System.Text;
using Nova68.Core;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>What is written keeps the old until the new is there, and keeps what a file was (its characters, line ends, rights).</summary>
public class SafeFilesTests : IDisposable
{
    private readonly string _dir = Directory.CreateTempSubdirectory("nova68-safe-").FullName;
    public void Dispose() => Directory.Delete(_dir, true);
    private string At(string name) => Path.Combine(_dir, name);

    [Fact]
    public void A_write_that_fails_leaves_the_old_file_and_nothing_else()
    {
        File.WriteAllText(At("a.txt"), "old");
        Assert.Throws<IOException>(() => SafeFile.Write(At("a.txt"), s => { s.Write("half"u8); throw new IOException("full"); }));
        Assert.Equal("old", File.ReadAllText(At("a.txt")));
        Assert.Throws<IOException>(() => SafeFile.Write(At("b.txt"), _ => throw new IOException("full")));
        Assert.Equal(["a.txt"], Directory.GetFiles(_dir).Select(Path.GetFileName));
        SafeFile.WriteAllText(At("a.txt"), "new å");
        Assert.Equal("new å"u8.ToArray(), File.ReadAllBytes(At("a.txt")));
        Assert.Single(Directory.GetFiles(_dir));
    }

    [Fact]
    public void A_links_file_is_written_the_link_kept_and_rights_and_write_protection_too()
    {
        if (OperatingSystem.IsWindows()) return;            // (links and rights are Unix's)
        File.WriteAllText(At("real.sh"), "old");
        File.SetUnixFileMode(At("real.sh"), UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute);
        File.CreateSymbolicLink(At("link.sh"), At("real.sh"));
        SafeFile.WriteAllText(At("link.sh"), "new");
        Assert.NotNull(new FileInfo(At("link.sh")).LinkTarget);
        Assert.Equal("new", File.ReadAllText(At("real.sh")));
        Assert.True((File.GetUnixFileMode(At("real.sh")) & UnixFileMode.UserExecute) != 0);
        File.SetUnixFileMode(At("real.sh"), UnixFileMode.UserRead);
        Assert.Throws<UnauthorizedAccessException>(() => SafeFile.WriteAllText(At("real.sh"), "no"));
        Assert.Equal("new", File.ReadAllText(At("real.sh")));
    }

    private static int Do(HostInterface h, uint command, uint a0, uint a1 = 0, uint a2 = 0)
    {
        h.Write(HostInterface.Arg0, a0, 4);
        h.Write(HostInterface.Arg1, a1, 4);
        h.Write(HostInterface.Arg2, a2, 4);
        h.Write(HostInterface.Command, command, 4);
        return (int)h.Read(HostInterface.Result, 4);
    }

    [Fact]
    public void A_program_writing_over_a_file_replaces_it_when_it_closes_it()
    {
        var ram = new byte[1 << 16];
        using var h = new HostInterface(ram);
        h.Mount(_dir);
        File.WriteAllText(At("score.txt"), "old one, longer");
        "/score.txt\0"u8.CopyTo(ram.AsSpan(0x100));
        "new"u8.CopyTo(ram.AsSpan(0x200));
        var f = (uint)Do(h, HostInterface.CmdOpen, 0x100, 1);
        Assert.Equal(3, Do(h, HostInterface.CmdWrite, f, 0x200, 3));
        Assert.Equal("old one, longer", File.ReadAllText(At("score.txt")));
        Assert.Equal(0, Do(h, HostInterface.CmdClose, f));
        Assert.Equal("new", File.ReadAllText(At("score.txt")));
        Assert.Single(Directory.GetFiles(_dir));

        // not closed by the program: what it wrote is there when the machine starts again
        "two"u8.CopyTo(ram.AsSpan(0x200));
        f = (uint)Do(h, HostInterface.CmdOpen, 0x100, 1);
        Do(h, HostInterface.CmdWrite, f, 0x200, 3);
        h.Reset();
        Assert.Equal("two", File.ReadAllText(At("score.txt")));
        Assert.Single(Directory.GetFiles(_dir));
    }

    [Fact]
    public void A_saved_state_opens_no_file_outside_the_drive()
    {
        var ram = new byte[1 << 16];
        var drive = Directory.CreateDirectory(At("drive")).FullName;
        File.WriteAllText(At("secret.txt"), "secret");
        File.WriteAllText(Path.Combine(drive, "own.txt"), "own");
        using var h = new HostInterface(ram);
        h.Mount(drive);
        var state = new MemoryStream();
        using (var w = new BinaryWriter(state, Encoding.UTF8, true))
        {
            w.Write(false);
            foreach (var name in new[] { At("secret.txt"), Path.Combine(drive, "..", "made.txt"), Path.Combine(drive, "own.txt") })
            {
                w.Write(true); w.Write(name); w.Write(true); w.Write(true); w.Write(0L);
            }
            for (var i = 3; i < 16; i++) w.Write(false);
        }
        state.Position = 0;
        h.LoadFiles(new BinaryReader(state));
        Assert.Equal(HostInterface.ErrBadHandle, Do(h, HostInterface.CmdRead, 1, 0x300, 6));
        Assert.Equal(HostInterface.ErrBadHandle, Do(h, HostInterface.CmdRead, 2, 0x300, 6));
        Assert.False(File.Exists(At("made.txt")));
        Assert.Equal(3, Do(h, HostInterface.CmdRead, 3, 0x300, 6));
    }

    [Fact]
    public void A_program_is_told_how_much_a_folder_holds_in_its_folders_too()
    {
        Directory.CreateDirectory(At("a/b/c"));
        File.WriteAllBytes(At("a/one"), new byte[1000]);
        File.WriteAllBytes(At("a/b/c/two"), new byte[2500]);
        File.WriteAllBytes(At("a/.hidden"), new byte[99]);              // (what DIRINFO does not tell of is not counted)
        foreach (var hidden in new[] { "a/.git", "a/bin", "a/b/obj" })
        {
            Directory.CreateDirectory(At(hidden));
            File.WriteAllBytes(At(hidden + "/x"), new byte[99]);
        }
        if (!OperatingSystem.IsWindows()) Directory.CreateSymbolicLink(At("a/b/round"), At("a"));      // (a link back is not gone round)
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram);
        h.Mount(_dir);
        (int Result, int Files, int Folders, int Bytes, int Kilobytes) Ask(string path)
        {
            Encoding.UTF8.GetBytes(path + "\0").CopyTo(ram, 0x100);
            int Long(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(at));
            return (Do(h, HostInterface.CmdDirSize, 0x100, 0x200), Long(0x200), Long(0x204), Long(0x208), Long(0x20C));
        }
        int links = OperatingSystem.IsWindows() ? 0 : 1;
        Assert.Equal((0, 2, 2 + links, 3500, 4), Ask("/a"));
        Assert.Equal((0, 1, 0, 2500, 3), Ask("a/b/c/"));
        Assert.Equal((0, 2, 3 + links, 3500, 4), Ask(""));
        Assert.Equal(HostInterface.ErrNotFound, Ask("none").Result);
        Assert.Equal(0, Ask("a").Result);
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdDirSize, 0x100, (1 << 12) - 8));
    }

    [Fact]
    public void The_room_on_the_disk_the_drive_is_kept_on_is_told()
    {
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram);
        Assert.Equal(HostInterface.ErrNoDrive, Do(h, HostInterface.CmdDriveFree, 0x200));
        h.Mount(_dir);
        Assert.Equal(0, Do(h, HostInterface.CmdDriveFree, 0x200));
        int Long(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(at));
        Assert.True(Long(0x204) > 0);                                   // (all of it)
        Assert.InRange(Long(0x200), 0, Long(0x204));                    // (what is free is no more than that)
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdDriveFree, (1 << 12) - 4));
    }

    // COPYSTART, COPYSTEP, COPYSTOP: a copy as COPY makes, so many bytes at a time, telling how far it is
    [Fact]
    public void A_copy_is_made_a_step_at_a_time_and_tells_how_far_it_is()
    {
        Directory.CreateDirectory(At("a/b"));
        var one = Enumerable.Range(0, 1000).Select(i => (byte)i).ToArray();
        var two = Enumerable.Range(0, 2500).Select(i => (byte)(i * 7)).ToArray();
        File.WriteAllBytes(At("a/one"), one);
        File.WriteAllBytes(At("a/b/two"), two);
        File.WriteAllBytes(At("a/b/none"), []);
        File.SetLastWriteTimeUtc(At("a/one"), new DateTime(1991, 6, 17, 13, 37, 20, DateTimeKind.Utc));
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram);
        void Name(int at, string path) => Encoding.UTF8.GetBytes(path + "\0").CopyTo(ram, at);
        int Long(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(at));
        const uint From = 0x100, To = 0x180, Told = 0x200, File1 = 0x300;
        Name(0x100, "/a"); Name(0x180, "/copy");
        Assert.Equal(HostInterface.ErrNoDrive, Do(h, HostInterface.CmdCopyStart, From, To, Told));
        h.Mount(_dir);
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdCopyStep, 1000, Told, File1));  // (none begun)
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStart, From, 0, Told));                               // only counted
        Assert.Equal((3, 1, 3500, 4), (Long(0x200), Long(0x204), Long(0x208), Long(0x20C)));
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdCopyStep, 1000, Told, File1));
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStart, From, To, Told));                              // begun:
        Assert.Equal((3, 1, 3500, 4), (Long(0x200), Long(0x204), Long(0x208), Long(0x20C)));
        Assert.False(Directory.Exists(At("copy")));                                                      // nothing made yet
        int steps = 0, more;
        do
        {
            more = Do(h, HostInterface.CmdCopyStep, 600, Told, File1);
            steps++;
            Assert.InRange(more, 0, 1);
            Assert.Equal((3, 3500), (Long(0x204), Long(0x20C)));
            Assert.InRange(Long(0x208), more == 1 ? steps * 600 : 3500, steps * 600);
            Assert.Contains(Encoding.UTF8.GetString(ram, 0x300, Array.IndexOf(ram, (byte)0, 0x300) - 0x300), new[] { "one", "two", "none" });
        }
        while (more == 1 && steps < 20);
        Assert.Equal(6, steps);
        Assert.Equal((3, 3500), (Long(0x200), Long(0x208)));
        Assert.Equal(one, File.ReadAllBytes(At("copy/one")));
        Assert.Equal(two, File.ReadAllBytes(At("copy/b/two")));
        Assert.Empty(File.ReadAllBytes(At("copy/b/none")));
        Assert.Equal(new DateTime(1991, 6, 17, 13, 37, 20, DateTimeKind.Utc), File.GetLastWriteTimeUtc(At("copy/one")));
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdCopyStep, 600, Told, File1));  // (it is made)
        Assert.Equal(HostInterface.ErrExists, Do(h, HostInterface.CmdCopyStart, From, To));

        Name(0x180, "/half");                                                                            // stopped:
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStart, From, To));
        Assert.Equal(1, Do(h, HostInterface.CmdCopyStep, 1200));
        Assert.True(Directory.Exists(At("half")));
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStop, 0));
        Assert.False(Directory.Exists(At("half")));                                                      // what was made is away
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdCopyStep, 1200));

        Name(0x100, "/a/one"); Name(0x180, "/a/one copy");                                               // a file, at once
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStart, From, To, Told));
        Assert.Equal((1, 0, 1000, 1), (Long(0x200), Long(0x204), Long(0x208), Long(0x20C)));
        Assert.Equal(0, Do(h, HostInterface.CmdCopyStep, 1 << 20, Told, File1));
        Assert.Equal(one, File.ReadAllBytes(At("a/one copy")));
        Name(0x100, "/a"); Name(0x180, "/a/b/in");
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdCopyStart, From, To));         // (not into itself)
        Name(0x100, "/none");
        Assert.Equal(HostInterface.ErrNotFound, Do(h, HostInterface.CmdCopyStart, From, To));
        Assert.Equal(HostInterface.ErrNotFound, Do(h, HostInterface.CmdCopyStart, From, 0));
    }

    // ICONREAD: an Amiga's icon as pixels, in the colours of the desktop of its day
    [Fact]
    public void An_Amigas_icon_is_read_as_pixels_in_its_desktops_colours()
    {
        File.WriteAllBytes(At("Disk.info"), ArchiveWriters.AmigaIcon(1));
        File.WriteAllBytes(At("old.info"), ArchiveWriters.AmigaIcon(0));
        File.WriteAllText(At("text.info"), "not an icon at all, only a text that is long enough to be looked at as one might be, and then some more of it");
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram);
        Encoding.UTF8.GetBytes("/Disk.info\0").CopyTo(ram, 0x100);
        Encoding.UTF8.GetBytes("/old.info\0").CopyTo(ram, 0x140);
        Encoding.UTF8.GetBytes("/text.info\0").CopyTo(ram, 0x180);
        Encoding.UTF8.GetBytes("/none.info\0").CopyTo(ram, 0x1C0);
        const uint Most = 16 << 16 | 16;
        Assert.Equal(HostInterface.ErrNoDrive, Do(h, HostInterface.CmdIconRead, 0x100, 0x400, Most));
        h.Mount(_dir);
        uint At2(int x, int y) => System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(ram.AsSpan(0x404 + (y * 8 + x) * 4));
        Assert.Equal(4 + 8 * 8 * 4, Do(h, HostInterface.CmdIconRead, 0x100, 0x400, Most));
        Assert.Equal(new byte[] { 0, 8, 0, 8 }, ram[0x400..0x404]);                 // 8 × 8: each row is two
        Assert.Equal(0u, At2(0, 0));                                                // around it: see-through
        Assert.Equal(0u, At2(7, 7));
        Assert.Equal(0xFF000000, At2(1, 0));                                        // the later desktop's: black,
        Assert.Equal(0xFFFFFFFF, At2(1, 2));                                        // white,
        Assert.Equal(0xFFFFFFFF, At2(1, 3));
        Assert.Equal(0xFF6688BB, At2(5, 2));                                        // blue,
        Assert.Equal(0xFFAAAAAA, At2(3, 2));                                        // and its grey inside the picture
        Assert.Equal(0xFFAAAAAA, At2(4, 5));
        Assert.Equal(4 + 8 * 8 * 4, Do(h, HostInterface.CmdIconRead, 0x140, 0x400, Most));
        Assert.Equal(0u, At2(0, 0));
        Assert.Equal(0xFFFFFFFF, At2(1, 0));                                        // the first desktop's: white,
        Assert.Equal(0xFF000020, At2(1, 2));                                        // black,
        Assert.Equal(0xFFFF8800, At2(5, 2));                                        // orange,
        Assert.Equal(0xFF0055AA, At2(3, 2));                                        // and its blue
        Assert.Equal(4 + 4 * 4 * 4, Do(h, HostInterface.CmdIconRead, 0x100, 0x400, 4 << 16 | 6));   // made smaller to fit
        Assert.Equal(new byte[] { 0, 4, 0, 4 }, ram[0x400..0x404]);
        Assert.Equal(HostInterface.ErrNotPicture, Do(h, HostInterface.CmdIconRead, 0x180, 0x400, Most));
        Assert.Equal(HostInterface.ErrNotFound, Do(h, HostInterface.CmdIconRead, 0x1C0, 0x400, Most));
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdIconRead, 0x100, 0x400, 0));
        Assert.Equal(HostInterface.ErrBadArgument, Do(h, HostInterface.CmdIconRead, 0x100, 0x400, 64 << 16 | 64));   // (more than the memory has)
    }

    [Fact]
    public void A_folders_stamp_is_another_when_what_is_told_of_it_changes()
    {
        Directory.CreateDirectory(At("a/in"));
        File.WriteAllText(At("a/one"), "1");
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram) { DirStampKept = 0 };
        h.Mount(_dir);
        int Ask(string path, uint anew = 0)
        {
            Encoding.UTF8.GetBytes(path + "\0").CopyTo(ram, 0x100);
            return Do(h, HostInterface.CmdDirStamp, 0x100, anew);
        }
        var was = Ask("a");
        Assert.True(was >= 0);
        Assert.Equal((was, was, was), (Ask("a"), Ask("/a/"), Ask("a", 1)));
        void Another(Action change)
        {
            change();
            var now = Ask("a");
            Assert.True(now >= 0);
            Assert.NotEqual(was, now);
            Assert.Equal(now, Ask("a", 1));
            was = now;
        }
        Another(() => File.WriteAllText(At("a/two"), "2"));                     // a new one …
        Another(() => File.Move(At("a/two"), At("a/three")));                   // … another name, size and time …
        Another(() => File.AppendAllText(At("a/three"), "more"));
        Another(() => File.SetLastWriteTimeUtc(At("a/three"), new DateTime(2026, 1, 2)));
        Another(() => File.Delete(At("a/three")));                              // … and gone
        File.WriteAllText(At("a/.hidden"), "x");                                // (what DIRINFO does not tell of)
        Directory.CreateDirectory(At("a/bin"));
        Assert.Equal(was, Ask("a"));
        Assert.Equal(HostInterface.ErrNotFound, Ask("none"));
        Assert.True(Ask("") >= 0);

        h.DirStampKept = 100_000;                               // a file's own size: seen later, or when asked anew …
        was = Ask("a");
        File.AppendAllText(At("a/one"), "more");
        Assert.Equal(was, Ask("a"));
        Assert.NotEqual(was, Ask("a", 1));
        was = Ask("a");
        File.WriteAllText(At("a/new"), "new");                  // … a new file at once
        Assert.NotEqual(was, Ask("a"));
        Directory.Delete(At("a"), true);
        Assert.Equal(HostInterface.ErrNotFound, Ask("a"));
    }

    [Fact]
    public void A_name_a_Mac_wrote_with_its_accents_by_themselves_is_told_with_them_in_their_letters()
    {
        const string folder = "a\u030Aa\u0308o\u0308", file = "Mo\u0308te.txt";                 // (as the Finder names them)
        Directory.CreateDirectory(At(folder));
        File.WriteAllText(At(folder + "/" + file), "hello");
        Assert.Contains(folder, Directory.GetDirectories(_dir).Select(Path.GetFileName), StringComparer.Ordinal);       // (kept as they were written)
        var ram = new byte[1 << 12];
        using var h = new HostInterface(ram);
        h.Mount(_dir);
        int With(string path, uint command, uint a1 = 0, uint a2 = 0)
        {
            Encoding.UTF8.GetBytes(path + "\0").CopyTo(ram, 0x100);
            return Do(h, command, 0x100, a1, a2);
        }
        string Name(int at) => Encoding.UTF8.GetString(ram.AsSpan(at, 56)).Split('\0')[0];
        Assert.True(With("", HostInterface.CmdDirInfo, 0, 0x400) > 0);
        Assert.Equal("åäö/", Name(0x408));
        Assert.True(With("åäö", HostInterface.CmdDirInfo, 0, 0x400) > 0);
        Assert.Equal("Möte.txt", Name(0x408));
        var handle = With("/åäö/Möte.txt", HostInterface.CmdOpen, HostInterface.ModeRead);         // … and found so
        Assert.True(handle > 0);
        Assert.Equal(5, Do(h, HostInterface.CmdRead, (uint)handle, 0x300, 64));
        Do(h, HostInterface.CmdClose, (uint)handle);
        Encoding.UTF8.GetBytes("/åäö/Mål.txt\0").CopyTo(ram, 0x200);
        Assert.Equal(0, With("/åäö/Möte.txt", HostInterface.CmdRename, 0x200));
        Assert.Equal("Mål.txt", Path.GetFileName(Directory.GetFiles(At(folder)).Single()));
        Encoding.UTF8.GetBytes("/åäö 2\0").CopyTo(ram, 0x200);
        Assert.Equal(0, With("/åäö", HostInterface.CmdRename, 0x200));
        Assert.True(File.Exists(At("åäö 2/Mål.txt")));
    }

    [Fact]
    public void A_name_too_long_for_a_program_has_a_short_one_that_opens_it()
    {
        const string one = "I_Wish_There_Was_a_Girl_in_Radom_Which_Would_Like_Chiptunes.sid", two = "I_Wish_There_Was_a_Girl_in_Radom_Which_Would_Like_Chiptunes_2.sid";
        var folder = "Å" + new string('ä', 40);
        Directory.CreateDirectory(At(folder));
        Directory.CreateDirectory(At("to"));
        File.WriteAllText(Path.Combine(At(folder), one), "one");
        File.WriteAllText(Path.Combine(At(folder), two), "two!");
        File.WriteAllText(Path.Combine(At(folder), "short~1234.sid"), "short");
        var ram = new byte[1 << 16];
        using var h = new HostInterface(ram);
        h.Mount(_dir);
        void Put(int at, string text) => Encoding.UTF8.GetBytes(text + "\0").CopyTo(ram, at);
        string Name(string path, int i)
        {
            Put(0x100, path);
            Assert.True(Do(h, HostInterface.CmdDirInfo, 0x100, (uint)i, 0x400) > 0);
            var name = Encoding.UTF8.GetString(ram, 0x408, 56).Split('\0')[0];
            Assert.True(Encoding.UTF8.GetByteCount(name) <= 55);
            Assert.DoesNotContain('\uFFFD', name);
            return name;
        }
        var dir = Name("/", 1);
        Assert.EndsWith("/", dir);
        var names = Enumerable.Range(0, 3).Select(i => Name("/" + dir, i)).ToArray();
        Assert.Equal(3, names.Distinct().Count());
        Assert.All(names, n => Assert.EndsWith(".sid", n));
        foreach (var (name, length) in names.Zip([3, 4, 5]))
        {
            Put(0x100, "/" + dir + name);
            var f = Do(h, HostInterface.CmdOpen, 0x100);
            Assert.True(f > 0, name);
            Assert.Equal(length, Do(h, HostInterface.CmdRead, (uint)f, 0x800, 100));
            Do(h, HostInterface.CmdClose, (uint)f);
        }
        Put(0x100, "/" + dir + names[0]);                       // moved: it keeps its own name
        Put(0x200, "/to/" + names[0]);
        Assert.Equal(0, Do(h, HostInterface.CmdRename, 0x100, 0x200));
        Assert.Equal("one", File.ReadAllText(Path.Combine(At("to"), one)));
        Put(0x100, "/to/new~abcd.txt");                         // a name of that kind that is no long one's: a new file's
        Assert.True(Do(h, HostInterface.CmdOpen, 0x100, 1) > 0);
        h.Reset();
        Assert.True(File.Exists(Path.Combine(At("to"), "new~abcd.txt")));
    }

    [Fact]
    public void A_source_keeps_its_characters_and_line_ends()
    {
        var every = Enumerable.Range(0, 256).Select(i => (byte)i).Where(b => b != 13).ToArray();     // (Latin-1: a byte a character, all of them)
        foreach (var bytes in new[]
                 {
                     every, "; Björn\r\n nop\r\n"u8.ToArray(), [.. "; Bj"u8, 0xF6, .. "rn "u8, 0xA9, .. "\r\n nop\r\n"u8],
                     [0xEF, 0xBB, 0xBF, .. "with a mark\n"u8], [0xFF, 0xFE, (byte)'a', 0, 10, 0], "plain\nlines\n"u8.ToArray(), [],
                 })
        {
            var (text, format) = TextFile.Decode(bytes);
            Assert.DoesNotContain("\r\n", text);
            Assert.Equal(bytes, TextFile.Encode(text, format).Bytes);
        }
        var (old, latin) = TextFile.Decode([.. "; "u8, 0xE5, (byte)'\r', (byte)'\n']);
        Assert.Equal("; å\n", old);
        var (utf8, now) = TextFile.Encode("; å → \n", latin);          // (one it has not: UTF-8 from now on)
        Assert.Equal("; å → \r\n", Encoding.UTF8.GetString(utf8));
        Assert.Equal(TextFormat.Usual with { CrLf = true }, now);
    }

    [Theory]
    [InlineData("abc", "abc", 3, 0, "")]
    [InlineData("abc", "abXc", 2, 0, "X")]
    [InlineData("aaa", "aa", 2, 1, "")]
    [InlineData("one two", "one 2 two", 4, 0, "2 ")]
    [InlineData("", "new", 0, 0, "new")]
    public void What_differs_is_the_piece_in_the_middle(string old, string now, int start, int length, string piece)
    {
        Assert.Equal((start, length, piece), TextFile.Difference(old, now));
        Assert.Equal(now, old.Remove(start, length).Insert(start, piece));
    }

    [Fact]
    public void Texts_left_by_an_editor_that_is_gone_are_found_not_a_running_ones()
    {
        using var running = new Recovery(_dir);
        running.Keep([new UnsavedText("/a.s", "a.s", false, "mine")]);
        var gone = Directory.CreateDirectory(At("gone")).FullName;
        File.WriteAllText(Path.Combine(gone, "texts.json"), System.Text.Json.JsonSerializer.Serialize(new[] { new UnsavedText(null, "untitled.s", false, "lost?") }));
        using var next = new Recovery(_dir);
        var (texts, folders) = next.Left();
        Assert.Equal("lost?", Assert.Single(texts).Text);
        Recovery.Forget(folders);
        Assert.Empty(next.Left().Texts);
        running.Dispose();                                  // (closed as it should be: nothing left)
        Assert.Empty(Directory.GetDirectories(_dir));
    }
}
