namespace Nova68.Floppy;

/// <summary>Whose disk it is.</summary>
public enum DiskKind { Amiga, AtariSt, Pc }

/// <summary>How far a disk's reading is: the track at hand of how many (both sides counted), and the sectors that could not be read so far.</summary>
public sealed record DiskProgress(DiskKind Kind, int Track, int Tracks, int Bad);

/// <summary>
/// A disk as read from a real drive: its sectors one after the other as an image file has them (an Amiga's:
/// an .adf; an Atari ST's: an .st; a PC's: an .img), a sector that could not be read all zeros and told in
/// <see cref="Bad"/>.
/// </summary>
public sealed record RealDiskImage(DiskKind Kind, byte[] Bytes, int Cylinders, int Heads, int Sectors, bool HighDensity,
    IReadOnlyList<(int Cylinder, int Head, int Sector)> Bad, double Rpm)
{
    public string Ending => Kind switch { DiskKind.Amiga => ".adf", DiskKind.AtariSt => ".st", _ => ".img" };
}

/// <summary>
/// A whole disk read through a Greaseweazle. The drive is found by trying the ways it may be wired (IBM PC's
/// bus: drive A, then B; Shugart's: units 0 and 1): the first whose heads find track 0. A disk is in it if an
/// index pulse comes. What disk it is shows on its first track: an Amiga's sectors (11 a track, 22 on a disk
/// of 1.76 MB) or IBM's (9 on one of 720 KB, 18 on one of 1.44 MB; an Atari ST's may have 10 or 11). IBM's
/// is a PC's if its boot sector ends with 55 AA and begins with a PC's jump, else an Atari ST's; how many
/// sides and cylinders it has is its boot sector's to say, when that makes sense, else what is found.
/// Each track is read for a turn and a sector more (so every sector comes whole once); one with sectors missing
/// is read again, longer, up to five times more, with a step away and back before the fourth.
/// Nothing is written to the disk.
/// </summary>
public static class RealDisk
{
    private static readonly (int Bus, int Unit)[] Drives = [(1, 0), (1, 1), (2, 0), (2, 1)];

    /// <param name="shown">
    /// A disk some of whose tracks are read already. If it is still the one in the drive only the rest of it
    /// is read; if it is not, <paramref name="gone"/> is told and the disk in the drive is read as any.
    /// </param>
    public static RealDiskImage Read(Greaseweazle gw, Action<DiskProgress>? progress = null, CancellationToken stop = default,
        LiveDisk? shown = null, Action? gone = null)
    {
        (int Bus, int Unit)? known = null;
        return Read(gw, ref known, progress, stop, shown, gone);
    }

    public static RealDiskImage Read(Greaseweazle gw, ref (int Bus, int Unit)? known, Action<DiskProgress>? progress = null,
        CancellationToken stop = default, LiveDisk? shown = null, Action? gone = null)
    {
        var drive = Find(gw, ref known);
        try
        {
            var disk = shown;
            if (disk is not null && !Same(gw, disk))
            {
                gone?.Invoke();
                disk = null;
            }
            disk ??= Identify(gw);
            void Told() => progress?.Invoke(new DiskProgress(disk.Kind, disk.Have.Count(h => h), disk.Tracks, disk.Bad.Count));
            if (disk == shown) Told();                          // (how much of it is read already)
            Fetch(gw, disk, Enumerable.Range(0, disk.Tracks), _ => Told(), stop);
            return disk.Image();
        }
        catch (TimeoutException e)
        {
            throw new FloppyException(FloppyError.Device, "the Greaseweazle stopped answering: " + e.Message);
        }
        catch (IOException e)
        {
            throw new FloppyException(FloppyError.Device, "the Greaseweazle's port: " + e.Message);
        }
        finally
        {
            Off(gw, drive.Unit);
        }
    }

    /// <summary>
    /// Whose disk an image is and how it lies on a disk, if it is one that is written to a real disk: an
    /// Amiga's of 880 KB, a PC's or an Atari ST's of 720 KB, a PC's of 1.44 MB (80 cylinders, two sides).
    /// </summary>
    public static (DiskKind Kind, int Sectors, bool High)? Shape(ReadOnlySpan<byte> image) => image.Length switch
    {
        1760 * 512 => (DiskKind.Amiga, 11, false),
        1440 * 512 => (PcBoot(image) ? DiskKind.Pc : DiskKind.AtariSt, 9, false),
        2880 * 512 => (DiskKind.Pc, 18, true),
        _ => null,
    };

    /// <summary>
    /// Whether a boot sector is a PC's and not an Atari ST's: it ends with 55 AA and begins with a jump. An
    /// Atari's own Format begins it with E9 00 4E, a jump that leads nowhere, there to be taken for a PC's, and
    /// such a disk is an Atari's whatever it ends with.
    /// </summary>
    private static bool PcBoot(ReadOnlySpan<byte> boot) =>
        boot[510] == 0x55 && boot[511] == 0xAA && boot[0] is 0xEB or 0xE9 && !(boot[0] == 0xE9 && boot[1] == 0x00 && boot[2] == 0x4E);

    /// <summary>
    /// A disk's image written to the disk in the drive: every track of it, so that all that was on the disk is
    /// gone. Each track is read back and held against what was written, and written again (three times at
    /// most) if it is not the same: a track that never is ends it (<see cref="FloppyError.NotWritten"/>). A
    /// disk whose write-protect tab is open is not written at all (<see cref="FloppyError.WriteProtected"/>).
    /// Stopped, the disk is left half written.
    /// </summary>
    public static void Write(Greaseweazle gw, ref (int Bus, int Unit)? known, byte[] image, Action<DiskProgress>? progress = null,
        CancellationToken stop = default)
    {
        if (Shape(image) is null)
            throw new FloppyException(FloppyError.UnknownDisk, "the image is of no disk that is written: 720 KB, 880 KB and 1.44 MB are");
        var drive = Find(gw, ref known);
        try
        {
            Tracks(gw, image, null, progress, stop);
        }
        catch (TimeoutException e)
        {
            throw new FloppyException(FloppyError.Device, "the Greaseweazle stopped answering: " + e.Message);
        }
        catch (IOException e)
        {
            throw new FloppyException(FloppyError.Device, "the Greaseweazle's port: " + e.Message);
        }
        finally
        {
            Off(gw, drive.Unit);
        }
    }

    /// <summary>
    /// An image's tracks written to the disk in the drive, which is selected and turning (<see cref="Find"/>):
    /// all of them, or with <paramref name="from"/>, what is on the disk now, only those that differ from it.
    /// Each is read back as <see cref="Write"/> tells. <paramref name="progress"/> is told the tracks written
    /// of those that are to be; <paramref name="begun"/> when the first has been written to (a disk that is
    /// write-protected: never).
    /// </summary>
    public static void Tracks(Greaseweazle gw, byte[] image, byte[]? from = null, Action<DiskProgress>? progress = null,
        CancellationToken stop = default, Action? begun = null)
    {
        if (Shape(image) is not var (kind, sectors, high))
            throw new FloppyException(FloppyError.UnknownDisk, "the image is of no disk that is written: 720 KB, 880 KB and 1.44 MB are");
        if (from is not null && from.Length != image.Length)
            throw new FloppyException(FloppyError.UnknownDisk, "the image is not as large as the disk is");
        {
            double cell = (high ? 1e-6 : 2e-6) * gw.TicksPerSecond, turn = 0.2 * gw.TicksPerSecond;
            var size = sectors * 512;
            var wanted = Enumerable.Range(0, 160).Where(t => from is null || !image.AsSpan(t * size, size).SequenceEqual(from.AsSpan(t * size, size))).ToList();
            int tracks = wanted.Count, done = 0, at = -1;
            progress?.Invoke(new DiskProgress(kind, 0, tracks, 0));
            foreach (var track in wanted)
            {
                if (stop.IsCancellationRequested) throw new FloppyException(FloppyError.Stopped, "stopped");
                int cylinder = track / 2, head = track % 2;
                if (cylinder != at) gw.Seek(at = cylinder);
                gw.Head(head);
                var data = image.AsSpan(track * sectors * 512, sectors * 512);
                var cells = kind == DiskKind.Amiga ? Mfm.AmigaTrack(data, track) : Mfm.IbmTrack(data, cylinder, head, sectors, high);
                var flux = Mfm.Flux(cells, cell);
                var right = false;
                for (var tries = 0; tries < 3 && !right; tries++)
                {
                    gw.WriteFlux(flux);
                    if (begun is not null)                      // (the disk is not as it was from here on)
                    {
                        begun();
                        begun = null;
                    }
                    var have = new Dictionary<int, byte[]>();
                    var back = Mfm.Bits(gw.ReadFlux((uint)(turn * 1.3), 0).Flux, cell);
                    if (kind == DiskKind.Amiga) Mfm.Amiga(back, track, have);
                    else Mfm.Ibm(back, cylinder, have);
                    right = true;
                    for (var s = 0; s < sectors && right; s++)
                        right = have.TryGetValue(kind == DiskKind.Amiga ? s : s + 1, out var read) && read.AsSpan().SequenceEqual(data.Slice(s * 512, 512));
                }
                if (!right)
                    throw new FloppyException(FloppyError.NotWritten, $"cylinder {cylinder}, side {head} did not read back as it was written");
                progress?.Invoke(new DiskProgress(kind, ++done, tracks, 0));
            }
        }
    }

    /// <summary>
    /// The drive selected and its motor started: the one known, or the first that answers (its heads are then
    /// at track 0), which is kept in <paramref name="known"/>.
    /// </summary>
    public static (int Bus, int Unit) Find(Greaseweazle gw, ref (int Bus, int Unit)? known)
    {
        if (known is { } k)
        {
            gw.SetBus(k.Bus);
            gw.Select(k.Unit);
            gw.Motor(k.Unit, true);
            return k;
        }
        foreach (var d in Drives)
        {
            try
            {
                gw.SetBus(d.Bus);
                gw.Select(d.Unit);
                gw.Motor(d.Unit, true);
                gw.Seek(0);
                known = d;
                return d;
            }
            catch (FloppyException e) when (e.Error is FloppyError.NoDrive or FloppyError.Device)
            {
                Off(gw, d.Unit);
            }
        }
        throw new FloppyException(FloppyError.NoDrive, "no disk drive answers on the Greaseweazle's cable");
    }

    /// <summary>
    /// Is a disk in the drive? Its motor is started for a moment and its head listened to for a quarter of a
    /// second, where it stands: a disk that turns gives an index pulse. Null: no drive answers. The drive found
    /// is kept in <paramref name="known"/>, so that its head is not moved the next time.
    /// </summary>
    public static bool? Present(Greaseweazle gw, ref (int Bus, int Unit)? known)
    {
        try { Find(gw, ref known); }
        catch (FloppyException e) when (e.Error == FloppyError.NoDrive) { return null; }
        try
        {
            return gw.ReadFlux((uint)(gw.TicksPerSecond * 0.25), 0).Index.Length > 0;
        }
        catch (FloppyException e) when (e.Error == FloppyError.NoDisk)
        {
            return false;
        }
        finally
        {
            Off(gw, known!.Value.Unit);
        }
    }

    /// <summary>The drive's motor off, and the drive let go.</summary>
    public static void Off(Greaseweazle gw, int unit)
    {
        try { gw.Motor(unit, false); } catch (Exception e) when (e is FloppyException or TimeoutException or IOException) { }
        try { gw.Deselect(); } catch (Exception e) when (e is FloppyException or TimeoutException or IOException) { }
    }

    /// <summary>
    /// The disk in the drive that is selected, its motor on: whose it is and its shape, by its first track.
    /// None of its tracks is kept yet.
    /// </summary>
    public static LiveDisk Identify(Greaseweazle gw)
    {
        gw.Seek(0);
        gw.Head(0);
        var first = gw.ReadFlux(0, 3);                          // (two whole turns; no index pulse: no disk)
        if (first.Index.Length < 2) throw new FloppyException(FloppyError.NoDisk, "no disk is in the drive");
        double turn = first.Index[^1] - first.Index[^2];
        var rpm = 60 * gw.TicksPerSecond / turn;
        var (cell, high) = Mfm.Cell(first.Flux, gw.TicksPerSecond);
        var bits = Mfm.Bits(first.Flux, cell);
        var found = new Dictionary<int, byte[]>();
        Mfm.Amiga(bits, 0, found);
        var kind = DiskKind.Amiga;
        int cylinders = 80, heads = 2, sectors = high ? 22 : 11;
        if (found.Count == 0)
        {
            Mfm.Ibm(bits, 0, found);
            if (found.Count == 0) throw new FloppyException(FloppyError.UnknownDisk, "the disk is not one that is read (a PC's, an Atari ST's, an Amiga's); it may be unformatted, or load its own way");
            sectors = found.Keys.Max();
            if (sectors > (high ? 21 : 11)) throw new FloppyException(FloppyError.UnknownDisk, "the disk has sectors numbered as no disk read here has them");
            kind = DiskKind.AtariSt;
            heads = 0;
            if (found.TryGetValue(1, out var boot))
            {
                if (PcBoot(boot)) kind = DiskKind.Pc;
                // what the boot sector says of itself, if it says of this track what was found on it
                int perTrack = boot[24] | boot[25] << 8, sides = boot[26] | boot[27] << 8, total = boot[19] | boot[20] << 8;
                if ((boot[11] | boot[12] << 8) == 512 && perTrack == sectors && sides is 1 or 2 && total > 0)
                {
                    heads = sides;
                    var told = (total + perTrack * sides - 1) / (perTrack * sides);
                    if (told is >= 70 and <= 84) cylinders = told;
                }
            }
            if (heads == 0)                                     // (it says nothing: a second side is there if it has sectors)
            {
                gw.Head(1);
                var other = new Dictionary<int, byte[]>();
                Mfm.Ibm(Mfm.Bits(gw.ReadFlux((uint)(turn * 1.25), 0).Flux, cell), 0, other);
                heads = other.Count > 0 ? 2 : 1;
            }
        }

        return new LiveDisk(kind, cylinders, heads, sectors, high, rpm, turn, cell);
    }

    /// <summary>
    /// Tracks of the disk read (a track: a cylinder's side, cylinder × sides + side), those not read yet: each
    /// up to six times, with a step away and back before the fourth; a sector that never reads right is zeros
    /// and is told as bad. <paramref name="read"/> is told each track as it is done.
    /// They are read in one sweep of the heads, from the end of them that is nearer to where the heads stand.
    /// </summary>
    public static void Fetch(Greaseweazle gw, LiveDisk disk, IEnumerable<int> tracks, Action<int>? read = null, CancellationToken stop = default)
    {
        var (kind, heads, sectors) = (disk.Kind, disk.Heads, disk.Sectors);
        var sweep = tracks.Where(t => t >= 0 && t < disk.Tracks && !disk.Have[t]).Distinct().Order().GroupBy(t => t / heads).ToList();
        if (sweep.Count > 1 && gw.Cylinder is { } at && Math.Abs(sweep[^1].Key - at) < Math.Abs(sweep[0].Key - at)) sweep.Reverse();
        foreach (var wanted in sweep)
        {
            var cylinder = wanted.Key;
            gw.Seek(cylinder);
            foreach (var track in wanted)
            {
                var head = track % heads;
                gw.Head(head);
                var have = new Dictionary<int, byte[]>();
                int Whole() => kind == DiskKind.Amiga ? have.Count : have.Keys.Count(n => n >= 1 && n <= sectors);
                for (var tries = 0; tries < 6 && Whole() < sectors; tries++)
                {
                    if (stop.IsCancellationRequested) throw new FloppyException(FloppyError.Stopped, "stopped");
                    if (tries == 2 && have.Count == 0 && cylinder >= 80) break;     // (past the 80th: not there)
                    if (tries == 3)                             // (a step away and back: the heads anew)
                    {
                        gw.Seek(cylinder > 0 ? cylinder - 1 : 1);
                        gw.Seek(cylinder);
                        gw.Head(head);
                    }
                    if (tries > 0) disk.Again++;
                    var flux = gw.ReadFlux((uint)(disk.Turn * (tries == 0 ? disk.Once : 2.25)), 0).Flux;
                    Decode(disk, flux, cylinder, head, have);
                }
                for (var s = 0; s < sectors; s++)
                {
                    if (have.TryGetValue(kind == DiskKind.Amiga ? s : s + 1, out var data))
                        data.CopyTo(disk.Bytes, (track * sectors + s) * 512);
                    else disk.Bad.Add((cylinder, head, kind == DiskKind.Amiga ? s : s + 1));
                }
                disk.Have[track] = true;
                read?.Invoke(track);
            }
        }
    }

    private static void Decode(LiveDisk disk, uint[] flux, int cylinder, int head, Dictionary<int, byte[]> have)
    {
        var cells = Mfm.Bits(flux, disk.Cell);
        if (disk.Kind == DiskKind.Amiga) Mfm.Amiga(cells, cylinder * 2 + head, have);
        else Mfm.Ibm(cells, cylinder, have);
    }

    /// <summary>
    /// Is the disk in the drive still the one that was read from? A track that tells disks apart is read once
    /// more (an Amiga's root, else the first, if it has been read) and held against what was read of it then.
    /// </summary>
    public static bool Same(Greaseweazle gw, LiveDisk disk)
    {
        var track = disk.Kind == DiskKind.Amiga && disk.Tracks > 80 && disk.Have[80] ? 80 : 0;
        if (!disk.Have[track]) return true;
        gw.Seek(track / disk.Heads);
        gw.Head(track % disk.Heads);
        var have = new Dictionary<int, byte[]>();
        for (var tries = 0; tries < 2 && have.Count < disk.Sectors / 2; tries++)
            Decode(disk, gw.ReadFlux((uint)(disk.Turn * 1.25), 0).Flux, track / disk.Heads, track % disk.Heads, have);
        if (have.Count == 0) return false;
        foreach (var (number, data) in have)
        {
            var s = disk.Kind == DiskKind.Amiga ? number : number - 1;
            if (s < 0 || s >= disk.Sectors) return false;
            if (disk.Bad.Contains((track / disk.Heads, track % disk.Heads, number))) continue;
            if (!data.AsSpan().SequenceEqual(disk.Bytes.AsSpan((track * disk.Sectors + s) * 512, 512))) return false;
        }
        return true;
    }
}

/// <summary>What is known so far of the disk in the drive: whose it is, its shape, and the tracks read of it.</summary>
public sealed class LiveDisk(DiskKind kind, int cylinders, int heads, int sectors, bool highDensity, double rpm, double turn, double cell)
{
    public DiskKind Kind => kind;
    public int Cylinders => cylinders;
    public int Heads => heads;
    public int Sectors => sectors;
    public bool HighDensity => highDensity;
    public double Rpm => rpm;

    /// <summary>A turn of the disk and a bit cell, in the device's ticks.</summary>
    public double Turn => turn;
    public double Cell => cell;

    public int Tracks => cylinders * heads;
    public int TrackBytes => sectors * 512;

    /// <summary>The disk's image so far: what has not been read is zeros.</summary>
    public byte[] Bytes { get; } = new byte[cylinders * heads * sectors * 512];

    /// <summary>The tracks read, a track a cylinder's side.</summary>
    public bool[] Have { get; } = new bool[cylinders * heads];

    /// <summary>
    /// How long a track is read the first time, in turns: one turn, and a sector more, since the reading begins
    /// anywhere and the sector it begins in comes whole only when it comes round again (a sector and what is
    /// between it and the next take at most a turn's part by how many they are); and a little more, for a
    /// drive that does not keep its speed.
    /// </summary>
    public double Once { get; set; } = 1 + 1.0 / sectors + 0.03;

    /// <summary>How many times a track had to be read once more, since a sector was missing.</summary>
    public int Again { get; set; }

    public List<(int Cylinder, int Head, int Sector)> Bad { get; } = [];

    public RealDiskImage Image() => new(kind, Bytes, cylinders, heads, sectors, highDensity, Bad, rpm);
}
