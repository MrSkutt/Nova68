using Nova68.Archives;
using Nova68.Core;
using Nova68.Floppy;

namespace Nova68.Tests;

/// <summary>
/// A real disk read through a Greaseweazle: the reader against a made-up device (<see cref="FakeGreaseweazle"/>)
/// whose drive gives the flux of a disk image's tracks.
/// </summary>
public class FloppyTests
{
    private static byte[] PcDisk(int sectors, int total, int seed)
    {
        var d = ArchiveWriters.Sample(total * 512, seed);
        d[0] = 0xEB; d[1] = 0x3C; d[2] = 0x90;
        d[11] = 0; d[12] = 2; d[19] = (byte)total; d[20] = (byte)(total >> 8); d[24] = (byte)sectors; d[25] = 0; d[26] = 2; d[27] = 0;
        d[510] = 0x55; d[511] = 0xAA;
        return d;
    }

    // A PC's disks, 720 KB and 1.44 MB: every sector as it is in the image, the kind and the shape told; the
    // device says what it is; the drive's motor is off and the drive let go when it is done
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_PCs_disk_is_read_sector_for_sector(bool high)
    {
        var disk = PcDisk(high ? 18 : 9, high ? 2880 : 1440, 3);
        var fake = new FakeGreaseweazle();
        fake.Ibm(disk, 2, high ? 18 : 9, high);
        using var gw = new Greaseweazle(fake);
        Assert.Equal("Greaseweazle F1, firmware 1.6", gw.Name);
        Assert.Equal(72e6, gw.TicksPerSecond);
        var tracks = new List<int>();
        var image = RealDisk.Read(gw, p => tracks.Add(p.Track));
        Assert.Equal((DiskKind.Pc, 80, 2, high ? 18 : 9, high, ".img"), (image.Kind, image.Cylinders, image.Heads, image.Sectors, image.HighDensity, image.Ending));
        Assert.Empty(image.Bad);
        Assert.Equal(disk, image.Bytes);
        Assert.Equal(Enumerable.Range(1, 160), tracks);
        Assert.Equal(161, fake.Reads);                          // (the first track to tell what it is; no track twice)
        Assert.InRange(image.Rpm, 302, 305);                    // (the made-up drive turns 1.2 % too fast)
        Assert.False(fake.MotorOn);
        Assert.False(fake.Selected);
    }

    // An Amiga's disk: 880 KB, and 1.76 MB with 22 sectors a track
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void An_Amigas_disk_is_read_sector_for_sector(bool high)
    {
        var disk = high ? ArchiveWriters.Sample(3520 * 512, 5) : ArchiveWriters.Adf("Work", true, ("S/Startup-Sequence", "echo hello\n"u8.ToArray()), ("big", ArchiveWriters.Sample(300_000, 4)));
        var fake = new FakeGreaseweazle();
        fake.Amiga(disk, high);
        using var gw = new Greaseweazle(fake);
        var image = RealDisk.Read(gw);
        Assert.Equal((DiskKind.Amiga, 80, 2, high ? 22 : 11, ".adf"), (image.Kind, image.Cylinders, image.Heads, image.Sectors, image.Ending));
        Assert.Empty(image.Bad);
        Assert.Equal(disk, image.Bytes);
        Assert.Equal(161, fake.Reads);                          // (a turn and a sector more is enough for every track)
    }

    // An Amiga's folders are read a wave at a time: the blocks a wave needs are told together before any of
    // them is read (a folder's chains' first blocks, then what follows each), so a drive can fetch them in one
    // sweep; a file's blocks likewise. And tracks asked for together are read in one sweep of the heads, from
    // the end that is nearer to where they stand; what is read already is not read again
    [Fact]
    public void An_Amigas_folders_are_asked_for_a_wave_at_a_time_and_fetched_in_one_sweep()
    {
        var files = new List<(string, byte[])>();
        for (var i = 0; i < 90; i++) files.Add(($"{(i % 3 == 0 ? "" : i % 3 == 1 ? "Tools/" : "Tools/More/")}file {i}", ArchiveWriters.Sample(700 + i * 40, i)));
        var image = ArchiveWriters.Adf("Work", false, [.. files]);
        var told = new HashSet<long>();
        var waves = new List<int>();
        var unasked = new List<long>();
        var found = HardDisk.Files(image.Length, (at, to) =>
        {
            if (at >= 16 * 512 && at / 512 != 880 && !told.Contains(at / 512 * 512)) unasked.Add(at / 512);
            image.AsSpan((int)at, to.Length).CopyTo(to);
        }, (at, count) =>
        {
            Assert.Equal(512, count);
            waves.Add(at.Count);
            foreach (var a in at) told.Add(a);
        })!;
        Assert.Equal(92, found.Count);
        Assert.Empty(unasked);                                  // nothing but the boot blocks and the root was read untold
        Assert.InRange(waves.Count, 3, 12);                     // (three folders deep, and chains a few long)
        Assert.Equal(92, waves.Sum());                          // every header once
        Assert.True(waves.Max() >= 20);
        var before = (told.Count, waves.Count);
        var big = found.First(f => f.Path == "Tools/More/file 89");
        Assert.Equal(ArchiveWriters.Sample(700 + 89 * 40, 89), big.Bytes());
        Assert.Empty(unasked);                                  // its blocks too, told before they were read
        Assert.True(told.Count >= before.Item1 + 8 && waves.Count == before.Item2 + 1);

        var fake = new FakeGreaseweazle();
        fake.Amiga(image);
        using var gw = new Greaseweazle(fake);
        (int Bus, int Unit)? known = null;
        RealDisk.Find(gw, ref known);
        var disk = RealDisk.Identify(gw);
        fake.Sought.Clear();
        RealDisk.Fetch(gw, disk, [141, 10, 80, 81, 11]);        // (the heads at cylinder 0: upwards)
        Assert.Equal(new[] { 5, 40, 70 }, fake.Sought);
        fake.Sought.Clear();
        var reads = fake.Reads;
        RealDisk.Fetch(gw, disk, [20, 120, 80, 121]);           // (at cylinder 70: the nearer end is the upper one)
        Assert.Equal(new[] { 60, 10 }, fake.Sought);
        Assert.Equal(reads + 3, fake.Reads);
        Assert.Equal(0, disk.Again);
        Assert.Empty(disk.Bad);
        Assert.Equal(image.AsSpan(141 * 5632, 5632).ToArray(), disk.Bytes.AsSpan(141 * 5632, 5632).ToArray());
        RealDisk.Off(gw, known!.Value.Unit);
    }

    // An Atari ST's disks: its boot sector has no PC's mark; one whose boot sector says nothing that makes
    // sense (a game's) has as many sectors as are found and a second side if that has sectors: 10 a track on
    // one side here; one with 82 cylinders told is read to the 82nd
    [Fact]
    public void An_Atari_STs_disk_is_read_by_what_its_boot_sector_says_or_by_what_is_found()
    {
        var st = ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()), ("GAMES/PONG.PRG", ArchiveWriters.Sample(40_000, 6)));
        var fake = new FakeGreaseweazle();
        fake.Ibm(st, 2, 9);
        using (var gw = new Greaseweazle(fake))
        {
            var image = RealDisk.Read(gw);
            Assert.Equal((DiskKind.AtariSt, 80, 2, 9, ".st"), (image.Kind, image.Cylinders, image.Heads, image.Sectors, image.Ending));
            Assert.Equal(st, image.Bytes);
        }

        var game = ArchiveWriters.Sample(80 * 10 * 512, 7);     // (its boot sector: noise)
        fake = new FakeGreaseweazle();
        fake.Ibm(game, 1, 10);
        using (var gw = new Greaseweazle(fake))
        {
            var image = RealDisk.Read(gw);
            Assert.Equal((DiskKind.AtariSt, 80, 1, 10), (image.Kind, image.Cylinders, image.Heads, image.Sectors));
            Assert.Equal(game, image.Bytes);
        }

        var long82 = ArchiveWriters.Sample(82 * 2 * 9 * 512, 8);
        long82[0] = 0x60; long82[11] = 0; long82[12] = 2; long82[19] = 1476 & 0xFF; long82[20] = 1476 >> 8; long82[24] = 9; long82[25] = 0; long82[26] = 2; long82[27] = 0;
        fake = new FakeGreaseweazle();
        fake.Ibm(long82, 2, 9);
        using (var gw = new Greaseweazle(fake))
        {
            var image = RealDisk.Read(gw);
            Assert.Equal((DiskKind.AtariSt, 82, 2, 9), (image.Kind, image.Cylinders, image.Heads, image.Sectors));
            Assert.Equal(long82, image.Bytes);
        }
    }

    // A sector that reads wrong is read again: right the third time, it is whole in the image; wrong every
    // time, it is zeros and told as bad, after six readings of its track and a step away and back
    [Fact]
    public void A_sector_that_reads_wrong_is_read_again_and_told_if_it_never_reads_right()
    {
        var disk = PcDisk(9, 1440, 9);
        var fake = new FakeGreaseweazle();
        fake.Ibm(disk, 2, 9);
        fake.Faults[(12, 1, 4)] = 2;                            // (cylinder 12, the second side, its fifth sector: twice)
        fake.Faults[(40, 0, 0)] = 99;
        using var gw = new Greaseweazle(fake);
        var bad = 0;
        var image = RealDisk.Read(gw, p => bad = p.Bad);
        Assert.Equal([(40, 0, 1)], image.Bad);
        Assert.Equal(1, bad);
        var expected = (byte[])disk.Clone();
        Array.Clear(expected, 40 * 2 * 9 * 512, 512);
        Assert.Equal(expected, image.Bytes);
        Assert.Equal(1 + 160 + 2 + 5, fake.Reads);              // (the first look, each track, and those again)
        Assert.Equal(80 + 2 + 2, fake.Seeks);                   // (to track 0 twice, to each, and the step away and back)

        var amiga = ArchiveWriters.Sample(1760 * 512, 2);
        fake = new FakeGreaseweazle();
        fake.Amiga(amiga);
        fake.Faults[(79, 1, 10)] = 99;
        fake.Faults[(3, 0, 5)] = 1;
        using var gw2 = new Greaseweazle(fake);
        image = RealDisk.Read(gw2);
        Assert.Equal([(79, 1, 10)], image.Bad);
        expected = (byte[])amiga.Clone();
        Array.Clear(expected, (159 * 11 + 10) * 512, 512);
        Assert.Equal(expected, image.Bytes);
    }

    // The drive is found wherever it is wired; with none, with no disk in it, with a disk of no kind that is
    // read, and when it is stopped, it is said which; the motor is off after each
    [Fact]
    public void What_is_wrong_is_told_no_drive_no_disk_an_unknown_disk_stopped()
    {
        var disk = PcDisk(9, 1440, 1);
        foreach (var wired in new[] { (1, 1), (2, 0), (2, 1) })
        {
            var there = new FakeGreaseweazle { Drive = wired };
            there.Ibm(disk, 2, 9);
            using var gw = new Greaseweazle(there);
            Assert.Equal(disk, RealDisk.Read(gw).Bytes);
        }

        FloppyError Error(FakeGreaseweazle fake, CancellationToken stop = default)
        {
            using var gw = new Greaseweazle(fake);
            var e = Assert.Throws<FloppyException>(() => RealDisk.Read(gw, null, stop));
            Assert.False(fake.MotorOn);
            return e.Error;
        }
        Assert.Equal(FloppyError.NoDrive, Error(new FakeGreaseweazle { Drive = (1, -1) }));
        Assert.Equal(FloppyError.NoDisk, Error(new FakeGreaseweazle()));
        var blank = new FakeGreaseweazle { Disk = (_, _) => new byte[100_000] };        // (never formatted: no flux)
        Assert.Equal(FloppyError.UnknownDisk, Error(blank));
        var noise = new FakeGreaseweazle();
        var random = new Random(4);
        noise.Disk = (_, _) => [.. Enumerable.Range(0, 100_000).Select(i => (byte)(random.Next(3) == 0 ? 1 : 0))];
        Assert.Equal(FloppyError.UnknownDisk, Error(noise));

        using var stopper = new CancellationTokenSource();
        var stopped = new FakeGreaseweazle();
        stopped.Ibm(disk, 2, 9);
        stopped.OnRead = () => { if (stopped.Reads == 30) stopper.Cancel(); };
        Assert.Equal(FloppyError.Stopped, Error(stopped, stopper.Token));
        Assert.InRange(stopped.Reads, 30, 31);

        // a port with nothing on it that answers: no device
        var silent = new FakeGreaseweazle();
        var dead = new Dead();
        Assert.Equal(FloppyError.NoDevice, Assert.Throws<FloppyException>(() => new Greaseweazle(dead)).Error);
    }

    private sealed class Dead : IFluxLine
    {
        public void Dispose() { }
        public void Reset() { }
        public void Write(ReadOnlySpan<byte> bytes) { }
        public int Read(Span<byte> bytes) => throw new TimeoutException("nothing");
    }

    // The drive as NovaOS has it: a disk read in the background, how far it is told, its image given once with
    // the disk's own name; watched, it tells once that a disk has been put in, and once that it has been
    // taken out; a disk that was read while it was watched is not a new one
    [Fact]
    public void The_drive_reads_in_the_background_and_tells_when_a_disk_is_put_in()
    {
        var st = ArchiveWriters.AtariSt(("README.TXT", "Atari ST\r\n"u8.ToArray()));
        var fake = new FakeGreaseweazle();
        using var drive = new RealDrive(() => new Greaseweazle(fake)) { Empty = TimeSpan.FromMilliseconds(5), Full = TimeSpan.FromMilliseconds(5) };
        Assert.Equal("Greaseweazle F1, firmware 1.6", drive.Device());
        int News()
        {
            for (var i = 0; i < 400; i++)
            {
                if (drive.Watch(true) is var news and not 0) return news;
                Thread.Sleep(5);
            }
            return 0;
        }
        RealDriveState Done()
        {
            for (var i = 0; i < 2000 && drive.State().State == 1; i++) Thread.Sleep(5);
            return drive.State();
        }

        drive.Start();                                          // no disk in it: why is told
        Assert.Equal((3, 3), (Done().State, Done().Reason));
        Assert.Null(drive.Take());

        Assert.Equal(0, drive.Watch(true));
        Thread.Sleep(60);
        Assert.Equal(0, drive.Watch(true));                     // (still none)
        var seeks = fake.Seeks;
        fake.Ibm(st, 2, 9);                                     // a disk is put in: told once
        Assert.Equal(1, News());
        Thread.Sleep(60);
        Assert.Equal(0, drive.Watch(true));
        Assert.Equal(seeks, fake.Seeks);                        // (looked for without moving the head)
        drive.Start();
        var done = Done();
        Assert.Equal((2, 160, 160, 0, 2), (done.State, done.Track, done.Tracks, done.Bad, done.Kind));
        var taken = drive.Take()!.Value;
        Assert.Equal(st, taken.Image);
        Assert.Equal(("Disk", ".st"), (taken.Name, taken.Ending));
        Assert.Null(drive.Take());
        Assert.Equal(0, drive.State().State);
        Thread.Sleep(60);
        Assert.Equal(0, drive.Watch(true));                     // (the same disk)
        fake.Disk = null;                                       // taken out: told once
        Assert.Equal(2, News());
        Thread.Sleep(60);
        Assert.Equal(0, drive.Watch(true));
        fake.Ibm(st, 2, 9);
        Assert.Equal(1, News());
        Assert.Equal(0, drive.Watch(false));                    // not watched any more: the drive is left alone
        Thread.Sleep(60);
        var reads = fake.Reads;
        Thread.Sleep(60);
        Assert.Equal(reads, fake.Reads);
        Assert.False(fake.MotorOn);
    }

    // A disk shown: only the tracks that tell of its files are read, and then a file's own when it is asked for;
    // what was read is not read again; another disk put in its place is found out before anything is read
    // from it, and told as the disk taken out
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void A_disks_list_of_files_is_read_and_a_file_when_it_is_asked_for(bool amiga)
    {
        var big = ArchiveWriters.Sample(60_000, 3);
        var text = "Read me first\r\n"u8.ToArray();
        var image = amiga
            ? ArchiveWriters.Adf("Work", true, ("Read Me", text), ("Tools/big", big), ("later", ArchiveWriters.Sample(30_000, 9)))
            : ArchiveWriters.AtariSt(("README.TXT", text), ("TOOLS/BIG.PRG", big), ("LATER.BIN", ArchiveWriters.Sample(30_000, 9)));
        var (readMe, tool, later) = amiga ? ("Read Me", "Tools/big", "later") : ("README.TXT", "TOOLS/BIG.PRG", "LATER.BIN");
        var fake = new FakeGreaseweazle();
        if (amiga) fake.Amiga(image); else fake.Ibm(image, 2, 9);
        var firstDisk = fake.Disk;
        using var drive = new RealDrive(() => new Greaseweazle(fake));
        RealDriveState Done()
        {
            for (var i = 0; i < 2000 && drive.State().State == 1; i++) Thread.Sleep(5);
            return drive.State();
        }

        Assert.Null(drive.Files());
        drive.Start(list: true);
        var done = Done();
        Assert.Equal((2, 160, amiga ? 1 : 2), (done.State, done.Tracks, done.Kind));
        Assert.InRange(done.Track, 1, 12);                      // (the tracks read: a few)
        Assert.Null(drive.Take());                              // (no image of it)
        var files = drive.Files()!;
        Assert.Equal(new[] { (readMe, (long)text.Length, false), (tool[..5], 0L, true), (tool, (long)big.Length, false), (later, 30_000L, false) }.OrderBy(f => f.Item1),
            files.Select(f => (f.Path, f.Size, f.IsFolder)).OrderBy(f => f.Path));
        var listed = fake.Reads;
        Assert.InRange(listed, 2, 16);

        var told = new List<long>();
        Assert.Equal(big, drive.File(tool, told.Add));          // its tracks read: more than one, far fewer than all
        Assert.InRange(fake.Reads - listed, 5, 20);
        Assert.NotEmpty(told);
        Assert.Equal(told.Order(), told);
        Assert.True(told[^1] <= big.Length);
        var read = fake.Reads;
        Assert.Equal(big, drive.File(tool));                    // once more: nothing is read for it
        Assert.Equal(read, fake.Reads);
        Assert.False(fake.MotorOn);
        Assert.Null(drive.File("No such file"));

        // an image of the disk that is shown: only the tracks not read yet are read (and one to see that the disk
        // is the same); it stays shown, and every file of it is then had without the drive
        drive.Start();
        done = Done();
        Assert.Equal((2, 160, 160), (done.State, done.Track, done.Tracks));
        Assert.InRange(fake.Reads - read, 100, 156);            // (six tracks or more were read before)
        var whole = drive.Take()!.Value;
        Assert.Equal(image, whole.Image);
        Assert.Equal((amiga ? "Work" : "Disk", amiga ? ".adf" : ".st"), (whole.Name, whole.Ending));
        Assert.NotNull(drive.Files());
        read = fake.Reads;
        Assert.Equal(30_000, drive.File(later)!.Length);
        Assert.Equal(read, fake.Reads);
        Assert.False(fake.MotorOn);

        // another disk in the drive: not read as if it were the first; told as the disk taken out (what was read
        // of the first before is still that)
        var other = amiga
            ? ArchiveWriters.Adf("Other", true, ("Read Me", "Another disk!!\r\n"u8.ToArray()))
            : ArchiveWriters.AtariSt(("README.TXT", "Another disk!!\r\n"u8.ToArray()), ("X.TXT", [1, 2, 3]));
        if (amiga) fake.Amiga(other); else fake.Ibm(other, 2, 9);
        var otherDisk = fake.Disk;
        using var second = new RealDrive(() => new Greaseweazle(fake));     // (a drive that has read the first only in part)
        fake.Disk = firstDisk;
        second.Start(list: true);
        for (var i = 0; i < 2000 && second.State().State == 1; i++) Thread.Sleep(5);
        Assert.Equal(text, second.File(readMe));
        fake.Disk = otherDisk;
        Assert.Equal(text, second.File(readMe));
        Assert.Null(second.File(later));
        Assert.Equal(2, second.Watch(false));
        Assert.Equal(0, second.Watch(false));
        Assert.Null(second.Files());
        Assert.False(fake.MotorOn);

        // … and an image asked for of the disk shown, with another in the drive: the image is of the one in the
        // drive, and the one shown is told as taken out
        fake.Disk = firstDisk;
        second.Start(list: true);
        for (var i = 0; i < 2000 && second.State().State == 1; i++) Thread.Sleep(5);
        Assert.NotNull(second.Files());
        fake.Disk = otherDisk;
        second.Start();
        for (var i = 0; i < 2000 && second.State().State == 1; i++) Thread.Sleep(5);
        Assert.Equal(other, second.Take()!.Value.Image);
        Assert.Null(second.Files());
        Assert.Equal(2, second.Watch(false));
    }

    // A disk's own name, for its image: an Amiga's from its root block, a PC's its label
    [Fact]
    public void An_image_is_named_as_the_disk_is()
    {
        var adf = ArchiveWriters.Adf("Work: 1/2", true, ("a", [1]));
        Assert.Equal("Work 1 2", RealDrive.NameOf(new RealDiskImage(DiskKind.Amiga, adf, 80, 2, 11, false, [], 300)));
        var pc = PcDisk(9, 1440, 1);
        pc[14] = 1; pc[15] = 0; pc[16] = 2; pc[17] = 112; pc[18] = 0; pc[22] = 3; pc[23] = 0;
        Array.Clear(pc, 7 * 512, 112 * 32);
        "INSTALL  1 "u8.CopyTo(pc.AsSpan(7 * 512));
        pc[7 * 512 + 11] = 0x08;
        Assert.Equal("INSTALL 1", RealDrive.NameOf(new RealDiskImage(DiskKind.Pc, pc, 80, 2, 9, false, [], 300)));
        Array.Clear(pc, 7 * 512, 32);
        Assert.Equal("Disk", RealDrive.NameOf(new RealDiskImage(DiskKind.Pc, pc, 80, 2, 9, false, [], 300)));
    }

    // The flux stream's own encoding: short times, long ones, a space, an index pulse
    [Fact]
    public void A_flux_stream_is_times_and_index_pulses()
    {
        byte[] stream = [100, 249, 250, 1, 250, 255, 251, 1, 255, 2, 1 | 500 << 1 & 255, 1 | 500 >> 6, 1, 1, 10, 255, 1, 1 | 40 << 1, 1, 1, 1, 50, 0];
        var track = Greaseweazle.Decode(stream, 72e6);
        Assert.Equal([100u, 249, 250, 504, 505, 510, 50], track.Flux);
        Assert.Equal([100L + 249 + 250 + 504 + 505 + 510 + 40], track.Index);
    }

    // ── Writing ─────────────────────────────────────────────────────────────────────────────────────────

    // An image of each kind that is made empty, every sector after its boot sector something of its own
    private static byte[] ImageOf(int kind, int seed)
    {
        var blank = BlankDisks.Make(kind, new DateTime(2027, 1, 1, 12, 0, 0), "Work")!;
        var image = ArchiveWriters.Sample(blank.Length, seed);
        blank.AsSpan(0, 1024).CopyTo(image);
        return image;
    }

    // A track's cells as they are made to be written are read by the reader's own decoder, every sector; they
    // are a turn of the disk, and the last sector ends well before it (a drive may turn fast)
    [Fact]
    public void A_tracks_cells_hold_its_sectors_and_leave_the_end_of_the_turn_free()
    {
        var data = ArchiveWriters.Sample(18 * 512, 3);
        foreach (var (sectors, high) in new[] { (9, false), (18, true) })
        {
            var cells = Mfm.IbmTrack(data.AsSpan(0, sectors * 512), 41, 1, sectors, high);
            Assert.InRange(cells.Length, Mfm.TurnCells(high) - 15, Mfm.TurnCells(high));
            var have = new Dictionary<int, byte[]>();
            Mfm.Ibm(cells, 41, have);
            Assert.Equal(Enumerable.Range(1, sectors), have.Keys.Order());
            for (var s = 0; s < sectors; s++) Assert.Equal(data.AsSpan(s * 512, 512).ToArray(), have[s + 1]);
            have.Clear();
            Mfm.Ibm(cells, 40, have);                           // (another cylinder's: none of them)
            Assert.Empty(have);
            var used = (80 + 12 + 4 + 50 + sectors * (12 + 4 + 4 + 2 + 22 + 12 + 4 + 512 + 2)) * 16 + (sectors - 1) * 84 * 16;
            Assert.True(used < Mfm.TurnCells(high) * 0.96, $"{used} of {Mfm.TurnCells(high)}");
            for (var k = 0; k < 64; k++) Assert.Equal(cells[^(64 - k)], cells[^(32 - k % 32)]);     // (the gap it ends with, over and over)
        }
        var amiga = Mfm.AmigaTrack(data.AsSpan(0, 11 * 512), 83);
        Assert.InRange(amiga.Length, Mfm.TurnCells(false) - 15, Mfm.TurnCells(false));
        var found = new Dictionary<int, byte[]>();
        Mfm.Amiga(amiga, 83, found);
        Assert.Equal(Enumerable.Range(0, 11), found.Keys.Order());
        for (var s = 0; s < 11; s++) Assert.Equal(data.AsSpan(s * 512, 512).ToArray(), found[s]);
        Assert.True((32 + 11 * 544) * 16 < Mfm.TurnCells(false) * 0.97);

        // No two reversals nearer than two cells or farther than four (MFM's rule; a sync has one of four)
        foreach (var track in new[] { amiga, Mfm.IbmTrack(data.AsSpan(0, 9 * 512), 0, 0, 9, false) })
        {
            var last = Array.IndexOf(track, (byte)1);
            for (var i = last + 1; i < track.Length; i++)
                if (track[i] != 0) { Assert.InRange(i - last, 2, 4); last = i; }
        }

        // The flux of them: as many reversals, a tenth more of the gap after the turn, times that add up
        var flux = Mfm.Flux(amiga, 144);
        Assert.Equal(amiga.Count(c => c != 0) + amiga.Length / 320 * 16, flux.Length);
        Assert.Equal(144u, flux[0]);                            // (the first cell after the index pulse: a gap's clock bit)
        Assert.All(flux.Skip(1), f => Assert.Contains(f, new uint[] { 288, 432, 576 }));
        var odd = Mfm.Flux(amiga, 143.7);                       // (a clock that is no whole number of ticks: no drift)
        Assert.InRange(odd.Sum(f => (double)f) / flux.Sum(f => (double)f), 143.7 / 144 - 1e-5, 143.7 / 144 + 1e-5);
    }

    // The stream a track is sent as, to be written, is read as the stream a track comes as: the same times,
    // and one more that is never written
    [Fact]
    public void Flux_to_write_is_the_stream_that_flux_read_is()
    {
        uint[] times = [1, 100, 249, 250, 251, 504, 505, 1524, 1525, 1526, 7200, 100_000, 5_000_000];
        var stream = Greaseweazle.Encode(times, 72e6);
        Assert.Equal(0, stream[^1]);
        Assert.DoesNotContain((byte)0, stream[..^1]);
        Assert.Equal([.. times, 7200u], Greaseweazle.Decode(stream, 72e6).Flux);
    }

    // A disk's image is written to the disk in the drive, every track from the index pulse to the next, each
    // read back and held against what was written; the reader then reads the disk as the image, sector for
    // sector. The drive's motor is off and the drive let go when it is done
    [Theory]
    [InlineData(0)]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    [InlineData(4)]
    public void An_image_is_written_to_the_disk_and_the_disk_reads_back_as_the_image(int kind)
    {
        var fake = new FakeGreaseweazle();
        fake.Ibm(PcDisk(9, 1440, 8), 2, 9);                     // (a disk with other things on it is in the drive)
        var image = ImageOf(kind, kind + 1);
        var told = new List<int>();
        (int, int)? known = null;
        using (var gw = new Greaseweazle(fake))
            RealDisk.Write(gw, ref known, image, p => told.Add(p.Track));
        Assert.Equal(Enumerable.Range(0, 161), told);
        Assert.Equal(160, fake.Writes);
        Assert.Equal(Enumerable.Range(0, 160).Select(t => (t / 2, t % 2)), fake.WrittenTracks);
        Assert.Equal(160, fake.Reads);                          // (each read back once)
        Assert.False(fake.MotorOn);
        Assert.False(fake.Selected);

        using var reader = new Greaseweazle(fake);
        var back = RealDisk.Read(reader);
        Assert.Empty(back.Bad);
        Assert.Equal(image, back.Bytes);
        Assert.Equal(kind switch { 0 => (DiskKind.Pc, 9, false), 1 => (DiskKind.Pc, 18, true), 2 => (DiskKind.AtariSt, 9, false), _ => (DiskKind.Amiga, 11, false) },
            (back.Kind, back.Sectors, back.HighDensity));
    }

    // A track that does not read back as it was written is written again, three times at most; one that never
    // does ends the writing, and says which. A disk whose tab is open is not written at all
    [Fact]
    public void A_track_written_wrong_is_written_again_and_a_protected_disk_not_at_all()
    {
        var old = PcDisk(9, 1440, 8);
        var image = ImageOf(BlankDisks.Pc720, 2);
        var fake = new FakeGreaseweazle();
        fake.Ibm(old, 2, 9);
        fake.Spoiled[(5, 1)] = 2;
        (int, int)? known = null;
        using (var gw = new Greaseweazle(fake))
            RealDisk.Write(gw, ref known, image);
        Assert.Equal(162, fake.Writes);
        Assert.Equal(3, fake.WrittenTracks.Count(t => t == (5, 1)));
        using (var gw = new Greaseweazle(fake))
            Assert.Equal(image, RealDisk.Read(gw).Bytes);

        fake = new FakeGreaseweazle();
        fake.Ibm(old, 2, 9);
        fake.Spoiled[(7, 0)] = 3;
        using (var gw = new Greaseweazle(fake))
        {
            var e = Assert.Throws<FloppyException>(() => RealDisk.Write(gw, ref known, image));
            Assert.Equal(FloppyError.NotWritten, e.Error);
            Assert.Contains("cylinder 7, side 0", e.Message);
        }
        Assert.Equal((7, 0), fake.WrittenTracks[^1]);
        Assert.Equal(14 + 3, fake.Writes);
        Assert.False(fake.MotorOn);

        fake = new FakeGreaseweazle { Protected = true };
        fake.Ibm(old, 2, 9);
        using (var gw = new Greaseweazle(fake))
            Assert.Equal(FloppyError.WriteProtected, Assert.Throws<FloppyException>(() => RealDisk.Write(gw, ref known, image)).Error);
        Assert.Equal(0, fake.Writes);
        Assert.False(fake.MotorOn);
        using (var gw = new Greaseweazle(fake))
            Assert.Equal(old, RealDisk.Read(gw).Bytes);         // (as it was)
    }

    // What is wrong is told: no disk in the drive, an image of no disk that is written (nothing is sent to
    // the drive for it), and the writing stopped between two tracks
    [Fact]
    public void Writing_tells_no_disk_an_image_of_another_size_and_stopped()
    {
        var image = ImageOf(BlankDisks.AmigaOfs, 2);
        (int, int)? known = null;
        var none = new FakeGreaseweazle();
        using (var gw = new Greaseweazle(none))
            Assert.Equal(FloppyError.NoDisk, Assert.Throws<FloppyException>(() => RealDisk.Write(gw, ref known, image)).Error);
        Assert.False(none.MotorOn);

        var fake = new FakeGreaseweazle();
        fake.Ibm(PcDisk(9, 1440, 8), 2, 9);
        using (var gw = new Greaseweazle(fake))
        {
            foreach (var size in new[] { 0, 512, 800 * 1024, 1440 * 512 - 1, 3520 * 512 })
                Assert.Equal(FloppyError.UnknownDisk, Assert.Throws<FloppyException>(() => RealDisk.Write(gw, ref known, new byte[size])).Error);
            Assert.Equal((0, 0), (fake.Seeks, fake.Writes));
            Assert.Equal((DiskKind.Amiga, 11, false), RealDisk.Shape(image));
            Assert.Equal((DiskKind.AtariSt, 9, false), RealDisk.Shape(ImageOf(BlankDisks.AtariSt720, 1)));
            Assert.Equal((DiskKind.Pc, 9, false), RealDisk.Shape(ImageOf(BlankDisks.Pc720, 1)));
            Assert.Equal((DiskKind.Pc, 18, true), RealDisk.Shape(ImageOf(BlankDisks.Pc1440, 1)));

            using var stop = new CancellationTokenSource();
            var e = Assert.Throws<FloppyException>(() => RealDisk.Write(gw, ref known, image, p => { if (p.Track == 10) stop.Cancel(); }, stop.Token));
            Assert.Equal(FloppyError.Stopped, e.Error);
            Assert.Equal(10, fake.Writes);
            Assert.False(fake.MotorOn);
        }
    }

    // The host's FLOPPYWRITE: a disk's image on the drive, or an empty disk of a kind, begins to be written to
    // the real disk in the background; FLOPPYSTEP tells how far it is and then that it is done, or why not
    // A real disk that is shown (FLOPPYREAD with 1) is a folder: what is changed in the folder is told by DISKSAVE
    // and written to the disk by FLOPPYWRITE with no image. The rest of the disk is read first, it is laid out anew
    // with what the folder holds, and only the tracks that differ are written, each read back; the disk is then
    // shown as it is now. Nothing is written to a disk that is write-protected, that is another one, or that has no
    // room for it. A disk left half written is not shown any more, and what was to be on it is kept as an image
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void What_is_changed_in_the_folder_of_a_real_disk_shown_is_written_to_the_disk(bool amiga)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-fk").FullName;
        try
        {
            var big = ArchiveWriters.Sample(60_000, 3);
            var text = "Read me first\r\n"u8.ToArray();
            var image = amiga
                ? ArchiveWriters.Adf("Work", true, ("Read Me", text), ("Tools/big", big))
                : ArchiveWriters.AtariSt(("README.TXT", text), ("TOOLS/BIG.PRG", big));
            var (readMe, tool, added, ending) = amiga ? ("Read Me", "Tools/big", "New file", ".adf") : ("README.TXT", "TOOLS/BIG.PRG", "NEW.TXT", ".st");
            var fake = new FakeGreaseweazle();
            if (amiga) fake.Amiga(image); else fake.Ibm(image, 2, 9);
            using var drive = new RealDrive(() => new Greaseweazle(fake));
            var archives = new Nova68.Archives.Archives();
            var ram = new byte[1 << 12];
            using var h = new HostInterface(ram) { RealDrive = drive, Archives = archives };
            h.Mount(dir);
            int Do(uint command, uint a0, uint a1 = 0, uint a2 = 0)
            {
                h.Write(HostInterface.Arg0, a0, 4);
                h.Write(HostInterface.Arg1, a1, 4);
                h.Write(HostInterface.Arg2, a2, 4);
                h.Write(HostInterface.Command, command, 4);
                return (int)h.Read(HostInterface.Result, 4);
            }
            uint Text(string s) { System.Text.Encoding.UTF8.GetBytes(s + "\0").CopyTo(ram, 0x100); return 0x100; }
            int Long(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(0x400 + at));
            string Kept() => System.Text.Encoding.UTF8.GetString(ram, 0x500, Array.IndexOf(ram, (byte)0, 0x500) - 0x500);
            var wrote = false;
            int Done()                                          // FLOPPYSTEP till it is no longer underway
            {
                wrote = false;
                for (var n = 0; n < 6000; n++)
                {
                    var step = Do(HostInterface.CmdFloppyStep, 0x400, 0x500);
                    if (step is not (1 or 2)) return step;
                    wrote |= step == 2;
                    Assert.True(!wrote || step == 2);           // (read, then written: never read again)
                    Thread.Sleep(2);
                }
                throw new TimeoutException("it never ended");
            }
            int Changed() => Do(HostInterface.CmdDiskSave, Text(".disk-a"));
            int Write() => Do(HostInterface.CmdFloppyWrite, 0, 0);
            // The disk in the drive, read by another reader: its files and their bytes
            Dictionary<string, byte[]> OnDisk()
            {
                byte[] bytes;
                using (var gw = new Greaseweazle(fake)) bytes = RealDisk.Read(gw).Bytes;
                var file = Path.Combine(dir, "ondisk" + ending);
                File.WriteAllBytes(file, bytes);
                var to = Path.Combine(dir, "ondisk");
                if (Directory.Exists(to)) Directory.Delete(to, true);
                archives.Extract(file, to, null, true);
                File.Delete(file);
                return Directory.EnumerateFiles(to, "*", SearchOption.AllDirectories)
                    .ToDictionary(f => Path.GetRelativePath(to, f).Replace(Path.DirectorySeparatorChar, '/'), File.ReadAllBytes);
            }
            var a = Path.Combine(dir, ".disk-a");
            string In(string path) => Path.Combine([a, .. path.Split('/')]);

            Assert.Equal(0, Do(HostInterface.CmdFloppyRead, Text(".disk-a"), 1));
            Assert.Equal(0, Done());
            Assert.Equal(text.Length, new FileInfo(In(readMe)).Length);
            Assert.Equal(big.Length, new FileInfo(In(tool)).Length);

            // As it is: told so, and written so: not a track
            Assert.Equal(0, Changed());
            Assert.Equal(HostInterface.ErrBadCommand, Do(HostInterface.CmdDiskSave, Text(".disk-a"), 1));      // (an image's way of writing is not a real disk's)
            Assert.Equal(0, Write());
            Assert.Equal(0, Done());
            Assert.Equal(0, fake.Writes);
            Assert.False(fake.MotorOn);

            // A file put in: told, and written. The disk holds the three, each as it is; far from every track is written
            var more = ArchiveWriters.Sample(20_000, 5);
            File.WriteAllBytes(In(added), more);
            Assert.Equal(1, Changed());
            Assert.Equal(0, Write());
            Assert.Equal(0, Done());
            Assert.True(wrote);
            Assert.Equal("", Kept());
            Assert.False(fake.MotorOn);
            var first = fake.WrittenTracks.Count;
            Assert.InRange(first, 2, 159);
            Assert.Equal(first, fake.WrittenTracks.Distinct().Count());
            var now = OnDisk();
            Assert.Equal(new[] { readMe, tool, added }.Order(), now.Keys.Order());
            Assert.Equal(text, now[readMe]);
            Assert.Equal(big, now[tool]);
            Assert.Equal(more, now[added]);
            // … and is shown as it is now: nothing of it changed, its files read without the drive
            Assert.Equal(0, Changed());
            Assert.Equal(more.Length, new FileInfo(In(added)).Length);
            var reads = fake.Reads;
            Assert.Equal(more, drive.File(added));
            Assert.Equal(reads, fake.Reads);

            // One taken away and one written anew: only a few tracks are written this time, since the disk is known whole
            File.Delete(In(readMe));
            File.WriteAllBytes(In(added), "Shorter now\n"u8.ToArray());
            Assert.Equal(1, Changed());
            reads = fake.Reads;
            Assert.Equal(0, Write());
            Assert.Equal(0, Done());
            Assert.InRange(fake.WrittenTracks.Count - first, 1, 40);
            Assert.InRange(fake.Reads - reads, 1, 45);          // (a track to see the disk is the same, and each written one read back)
            now = OnDisk();
            Assert.Equal(new[] { tool, added }.Order(), now.Keys.Order());
            Assert.Equal("Shorter now\n"u8.ToArray(), now[added]);
            Assert.Equal(big, now[tool]);

            // More than the disk holds: said (10), nothing written, and it stays shown as it is in the folder
            var writes = fake.Writes;
            File.WriteAllBytes(In("HUGE.BIN"), new byte[900_000]);
            Assert.Equal(1, Changed());
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(10, Long(16));
            Assert.Equal((writes, ""), (fake.Writes, Kept()));
            File.Delete(In("HUGE.BIN"));
            Assert.Equal(0, Changed());

            // A write-protected disk: said (6), nothing written; with its tab shut again it is written
            File.WriteAllBytes(In(amiga ? "Third" : "THIRD.TXT"), [1, 2, 3]);
            fake.Protected = true;
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(6, Long(16));
            Assert.Equal((writes, "", 1), (fake.Writes, Kept(), Changed()));
            fake.Protected = false;
            Assert.Equal(0, Write());
            Assert.Equal(0, Done());
            Assert.Equal(new byte[] { 1, 2, 3 }, OnDisk()[amiga ? "Third" : "THIRD.TXT"]);

            // A track that never reads back as written: the disk is left half written. It is not shown any more, and
            // what was to be on it is kept as an image, which holds it all
            File.WriteAllBytes(In(amiga ? "Fourth" : "FOURTH.TXT"), ArchiveWriters.Sample(5000, 8));
            for (var c = 0; c < 80; c++)                        // (every track: the first written that holds more than zeroes fails)
                (fake.Spoiled[(c, 0)], fake.Spoiled[(c, 1)]) = (3, 3);
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.True(wrote);
            Assert.Equal(7, Long(16));
            Assert.Equal("/Disks/Disk not written" + ending, Kept());
            var kept = archives.List(Path.Combine(dir, "Disks", "Disk not written" + ending))!;
            Assert.Equal(new[] { tool, added, amiga ? "Third" : "THIRD.TXT", amiga ? "Fourth" : "FOURTH.TXT" }.Order(),
                kept.Where(e => !e.IsFolder).Select(e => e.Path).Order());
            Assert.Null(drive.Files());
            Assert.Equal(0, Changed());                         // (no real disk's folder now)
            Assert.Equal(HostInterface.ErrBadCommand, Write());

            // Another disk in the drive than the one shown: said (8), and nothing written to it
            fake.Spoiled.Clear();
            if (amiga) fake.Amiga(image); else fake.Ibm(image, 2, 9);
            Assert.Equal(0, Do(HostInterface.CmdFloppyRead, Text(".disk-a"), 1));
            Assert.Equal(0, Done());
            File.WriteAllBytes(In(added), more);
            var other = amiga
                ? ArchiveWriters.Adf("Other", true, ("Read Me", "Another disk!!\r\n"u8.ToArray()))
                : ArchiveWriters.AtariSt(("README.TXT", "Another disk!!\r\n"u8.ToArray()), ("X.TXT", [1, 2, 3]));
            if (amiga) fake.Amiga(other); else fake.Ibm(other, 2, 9);
            writes = fake.Writes;
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(8, Long(16));
            Assert.Equal((writes, ""), (fake.Writes, Kept()));
            using (var gw = new Greaseweazle(fake)) Assert.Equal(other, RealDisk.Read(gw).Bytes);
            Assert.Equal(1, Changed());                         // (it stays shown, as changed as it was)

            // The right disk back in the drive: written, though the drive had seen it leave (a file of it asked for
            // with the other one in the drive told it so)
            Assert.Null(drive.File(tool));
            Assert.Null(drive.Files());
            if (amiga) fake.Amiga(image); else fake.Ibm(image, 2, 9);
            Assert.Equal(0, Write());
            Assert.Equal(0, Done());
            Assert.True(wrote);
            now = OnDisk();
            Assert.Equal(new[] { readMe, tool, added }.Order(), now.Keys.Order());
            Assert.Equal(more, now[added]);
            Assert.Equal(big, now[tool]);
            Assert.NotNull(drive.Files());
            Assert.Equal(0, Changed());

            // No disk in the drive: said (3), and it stays shown. A sector of it that cannot be read: it is not
            // written again (9), since what was in that sector would be lost
            File.WriteAllBytes(In(added), [9, 9]);
            var disk = fake.Disk;
            fake.Disk = null;
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(3, Long(16));
            Assert.Equal(1, Changed());
            if (amiga) fake.Amiga(image); else fake.Ibm(image, 2, 9);
            Assert.Equal(0, Do(HostInterface.CmdFloppyRead, Text(".disk-a"), 1));
            Assert.Equal(0, Done());
            File.WriteAllBytes(In(added), more);
            fake.Faults[(60, 1, amiga ? 4 : 5)] = 99;
            writes = fake.Writes;
            Assert.Equal(0, Write());
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(9, Long(16));
            Assert.Equal((writes, "", 1), (fake.Writes, Kept(), Changed()));
            Assert.False(fake.MotorOn);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_host_writes_an_image_or_an_empty_disk_to_the_real_disk_in_the_background()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-fw").FullName;
        try
        {
            var fake = new FakeGreaseweazle();
            fake.Ibm(PcDisk(9, 1440, 8), 2, 9);
            using var drive = new RealDrive(() => new Greaseweazle(fake));
            var ram = new byte[1 << 12];
            var made = new DateTime(2027, 1, 1, 12, 0, 0);
            using var h = new HostInterface(ram) { RealDrive = drive, FromOutside = _ => made.Ticks };
            int Do(uint command, uint a0, uint a1 = 0)
            {
                h.Write(HostInterface.Arg0, a0, 4);
                h.Write(HostInterface.Arg1, a1, 4);
                h.Write(HostInterface.Command, command, 4);
                return (int)h.Read(HostInterface.Result, 4);
            }
            uint Text(string s) { System.Text.Encoding.UTF8.GetBytes(s + "\0").CopyTo(ram, 0x100); return 0x100; }
            int Long(int at) => System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(ram.AsSpan(0x400 + at));
            int Done()                                          // FLOPPYSTEP till it is no longer underway
            {
                var most = 0;
                for (var n = 0; n < 3000; n++)
                {
                    var step = Do(HostInterface.CmdFloppyStep, 0x400, 0x500);
                    if (step != 1) { Assert.True(most <= 160); return step; }
                    most = Math.Max(most, Long(0));
                    Assert.Equal(160, Long(4));
                    Thread.Sleep(5);
                }
                throw new TimeoutException("the writing never ended");
            }
            byte[] OnDisk()
            {
                using var gw = new Greaseweazle(fake);
                return RealDisk.Read(gw).Bytes;
            }

            Assert.Equal(HostInterface.ErrNoDrive, Do(HostInterface.CmdFloppyWrite, Text("a.adf")));
            h.Mount(dir);
            var image = ImageOf(BlankDisks.AmigaFfs, 4);
            File.WriteAllBytes(Path.Combine(dir, "a.adf"), image);
            File.WriteAllBytes(Path.Combine(dir, "odd.st"), new byte[800 * 1024]);
            File.WriteAllBytes(Path.Combine(dir, "large.img"), new byte[2880 * 1024 + 512]);

            // An image: written, and the disk is it
            Assert.Equal(0, Do(HostInterface.CmdFloppyWrite, Text("a.adf")));
            Assert.Equal(0, Done());
            Assert.Equal(image, OnDisk());
            Assert.Equal(HostInterface.ErrBadCommand, Do(HostInterface.CmdFloppyStep, 0x400, 0x500));     // (none is underway now)

            // An empty disk of a kind: the disk formatted (as New → Disk Image makes one, at the host's clock)
            Assert.Equal(0, Do(HostInterface.CmdFloppyWrite, 0, BlankDisks.Pc1440 + 1));
            Assert.Equal(0, Done());
            Assert.Equal(BlankDisks.Make(BlankDisks.Pc1440, made), OnDisk());

            // Not there, of another size, no such kind: nothing is begun
            var writes = fake.Writes;
            Assert.Equal(HostInterface.ErrNotFound, Do(HostInterface.CmdFloppyWrite, Text("none.img")));
            Assert.Equal(HostInterface.ErrNotArchive, Do(HostInterface.CmdFloppyWrite, Text("odd.st")));
            Assert.Equal(HostInterface.ErrNotArchive, Do(HostInterface.CmdFloppyWrite, Text("large.img")));
            Assert.Equal(HostInterface.ErrBadCommand, Do(HostInterface.CmdFloppyWrite, 0, 0));            // (the disk shown: none is)
            Assert.Equal(HostInterface.ErrBadArgument, Do(HostInterface.CmdFloppyWrite, 0, BlankDisks.Kinds + 1));
            Assert.Equal(HostInterface.ErrAccess, Do(HostInterface.CmdFloppyWrite, Text("../a.adf")));
            Assert.Equal(writes, fake.Writes);

            // A write-protected disk: said (6), and the disk as it was. A track that never reads back right: 7
            fake.Protected = true;
            Assert.Equal(0, Do(HostInterface.CmdFloppyWrite, Text("a.adf")));
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(6, Long(16));
            Assert.Equal(writes, fake.Writes);
            fake.Protected = false;
            fake.Spoiled[(3, 0)] = 3;
            Assert.Equal(0, Do(HostInterface.CmdFloppyWrite, Text("a.adf")));
            Assert.Equal(HostInterface.ErrFloppy, Done());
            Assert.Equal(7, Long(16));

            // Stopped: none underway, the drive's motor off
            Assert.Equal(0, Do(HostInterface.CmdFloppyWrite, Text("a.adf")));
            Assert.Equal(0, Do(HostInterface.CmdFloppyStop, 0));
            Assert.Equal(HostInterface.ErrBadCommand, Do(HostInterface.CmdFloppyStep, 0x400, 0x500));
            Assert.False(fake.MotorOn);
        }
        finally { Directory.Delete(dir, true); }
    }
}
