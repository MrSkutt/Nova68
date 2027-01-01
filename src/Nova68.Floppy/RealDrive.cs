using System.Text;
using Nova68.Archives;
using Nova68.Core;

namespace Nova68.Floppy;

/// <summary>
/// The real disk drive NovaOS reads a disk in: a Greaseweazle on a USB port, its reading in the background,
/// so that the machine's screen goes on meanwhile.
/// </summary>
public sealed class RealDrive(Func<Greaseweazle>? open = null) : IRealDrive, IDisposable
{
    private readonly Func<Greaseweazle> _open = open ?? SerialLine.Open;
    private readonly object _lock = new();
    private readonly object _port = new();                      // held by whoever talks to the device
    private (int Bus, int Unit)? _known;                        // the drive, once it is found
    private bool? _present;                                     // a disk is in it, as far as is known
    private bool _arrived, _left;
    private LiveDisk? _live;                                    // the disk whose list of files was read …
    private List<PackedFile>? _files;                           // … and that list
    private Greaseweazle? _device;                              // the device, while tracks may be fetched through it
    private Action? _fetched;                                   // (told each track fetched)
    private CancellationToken _fetchStop;
    private CancellationTokenSource? _watchStop;

    /// <summary>How long between two looks for a disk: with none in the drive, and with one.</summary>
    public TimeSpan Empty { get; set; } = TimeSpan.FromSeconds(3);
    public TimeSpan Full { get; set; } = TimeSpan.FromSeconds(8);
    private RealDriveState _state;
    private RealDiskImage? _image;
    private CancellationTokenSource? _stop;
    private Task? _reading;

    public string? Device()
    {
        if (!Monitor.TryEnter(_port)) return _name;             // (it is busy: what it said it was)
        try
        {
            using var gw = _open();
            return _name = gw.Name;
        }
        catch (Exception e) when (e is FloppyException or IOException or TimeoutException or UnauthorizedAccessException or InvalidOperationException) { return _name = null; }
        finally { Monitor.Exit(_port); }
    }

    private string? _name;

    public void Start(bool list = false)
    {
        Stop();
        var stop = new CancellationTokenSource();
        lock (_lock)
        {
            _stop = stop;
            _image = null;
            if (list) (_live, _files) = (null, null);
            _state = new RealDriveState(1, 0, 0, 0, 0, 0);
        }
        _reading = Task.Run(() =>
        {
            RealDriveState end;
            RealDiskImage? image = null;
            lock (_port)
            try
            {
                using var gw = _open();
                _name = gw.Name;
                if (list)
                {
                    var disk = Listed(gw, d =>
                    {
                        lock (_lock)
                            if (_stop == stop) _state = new RealDriveState(1, d.Have.Count(h => h), d.Tracks, d.Bad.Count, Kind(d.Kind), 0);
                    }, stop.Token, out var files);
                    lock (_lock)
                        if (_stop == stop) (_live, _files) = (disk, files);
                    end = new RealDriveState(2, disk.Have.Count(h => h), disk.Tracks, disk.Bad.Count, Kind(disk.Kind), 0);
                }
                else
                {
                    LiveDisk? shown;                            // (the disk that is shown: only the rest of it is read)
                    lock (_lock) shown = _live;
                    image = RealDisk.Read(gw, ref _known, p =>
                    {
                        lock (_lock)
                            if (_stop == stop) _state = new RealDriveState(1, p.Track, p.Tracks, p.Bad, Kind(p.Kind), 0);
                    }, stop.Token, shown, () => Gone(shown!));
                    end = new RealDriveState(2, image.Cylinders * image.Heads, image.Cylinders * image.Heads, image.Bad.Count, Kind(image.Kind), 0);
                }
            }
            catch (FloppyException e)
            {
                end = e.Error == FloppyError.Stopped ? default : new RealDriveState(3, 0, 0, 0, 0, Why(e.Error));
            }
            catch (InvalidDataException)                        // (its list of files makes no sense)
            {
                end = new RealDriveState(3, 0, 0, 0, 0, 4);
            }
            catch (Exception e) when (e is IOException or TimeoutException or UnauthorizedAccessException or InvalidOperationException)
            {
                end = new RealDriveState(3, 0, 0, 0, 0, 5);
            }
            lock (_lock)
            {
                if (end.State == 2) _present = true;            // (the watch: this disk is not a new one)
                else if (end is { State: 3, Reason: 3 }) _present = false;
                if (_stop == stop) (_state, _image) = (end, image);
            }
        });
    }

    private static int Why(FloppyError error) => error switch
    {
        FloppyError.NoDevice => 1,
        FloppyError.NoDrive => 2,
        FloppyError.NoDisk => 3,
        FloppyError.UnknownDisk => 4,
        FloppyError.WriteProtected => 6,
        FloppyError.NotWritten => 7,
        _ => 5,
    };

    public bool Write(byte[] image)
    {
        if (RealDisk.Shape(image) is not var (kind, _, _)) return false;
        Stop();
        var stop = new CancellationTokenSource();
        lock (_lock)
        {
            _stop = stop;
            _image = null;
            (_live, _files) = (null, null);                     // (a disk shown is another one after this)
            _state = new RealDriveState(1, 0, 160, 0, Kind(kind), 0);
        }
        _reading = Task.Run(() =>
        {
            RealDriveState end;
            lock (_port)
            try
            {
                using var gw = _open();
                _name = gw.Name;
                RealDisk.Write(gw, ref _known, image, p =>
                {
                    lock (_lock)
                        if (_stop == stop) _state = new RealDriveState(1, p.Track, p.Tracks, 0, Kind(p.Kind), 0);
                }, stop.Token);
                end = new RealDriveState(4, 160, 160, 0, Kind(kind), 0);
            }
            catch (FloppyException e)
            {
                end = e.Error == FloppyError.Stopped ? default : new RealDriveState(3, 0, 0, 0, Kind(kind), Why(e.Error));
            }
            catch (Exception e) when (e is IOException or TimeoutException or UnauthorizedAccessException or InvalidOperationException)
            {
                end = new RealDriveState(3, 0, 0, 0, Kind(kind), 5);
            }
            lock (_lock)
            {
                if (end.State == 4)                             // (the watch: a new disk, as far as NovaOS knows)
                {
                    _present = true;
                    if (_watchStop is not null) _arrived = true;
                }
                else if (end is { State: 3, Reason: 3 }) _present = false;
                if (_stop == stop) _state = end;
            }
        });
        return true;
    }

    // The disk in the drive told, and its list of files read: only the tracks that tell of them
    private LiveDisk Listed(Greaseweazle gw, Action<LiveDisk> progress, CancellationToken stop, out List<PackedFile> files)
    {
        var drive = RealDisk.Find(gw, ref _known);
        try
        {
            var disk = RealDisk.Identify(gw);
            progress(disk);
            (_device, _fetched, _fetchStop) = (gw, () => progress(disk), stop);
            files = HardDisk.Files(disk.Bytes.Length, (at, to) => Bytes(disk, at, to), (at, count) => Ahead(disk, at, count))
                    ?? throw new FloppyException(FloppyError.UnknownDisk, "the disk's list of files is not one that is read");
            return disk;
        }
        finally
        {
            _device = null;
            RealDisk.Off(gw, drive.Unit);
        }
    }

    // The disk's bytes, where they are asked for: the tracks they are on fetched first, if they are not read yet
    private void Bytes(LiveDisk disk, long at, Span<byte> to)
    {
        if (to.Length == 0) return;
        var tracks = Enumerable.Range((int)(at / disk.TrackBytes), (int)((at + to.Length - 1) / disk.TrackBytes - at / disk.TrackBytes) + 1);
        if (tracks.Any(t => !disk.Have[t]))
        {
            var gw = _device ?? throw new NotAtHand();
            RealDisk.Fetch(gw, disk, tracks, _ => _fetched?.Invoke(), _fetchStop);
        }
        disk.Bytes.AsSpan((int)at, to.Length).CopyTo(to);
    }

    // Places that are read next (a folder's entries, a file's blocks): the tracks of them not read yet are
    // fetched together, in one sweep of the heads. Without the device at hand nothing is done
    private void Ahead(LiveDisk disk, IReadOnlyList<long> at, int count)
    {
        if (_device is not { } gw || count <= 0) return;
        var tracks = at.Where(a => a >= 0 && a + count <= disk.Bytes.Length)
            .SelectMany(a => Enumerable.Range((int)(a / disk.TrackBytes), (int)((a + count - 1) / disk.TrackBytes - a / disk.TrackBytes) + 1))
            .Where(t => !disk.Have[t]).Distinct().ToList();
        if (tracks.Count > 0) RealDisk.Fetch(gw, disk, tracks, _ => _fetched?.Invoke(), _fetchStop);
    }

    private sealed class NotAtHand : Exception;

    public IReadOnlyList<(string Path, long Size, DateTime Time, bool IsFolder)>? Files()
    {
        lock (_lock) return _files?.Select(f => (f.Path, f.Size, f.Time, f.IsFolder)).ToList();
    }

    public byte[]? File(string path, Action<long>? progress = null, CancellationToken stop = default)
    {
        LiveDisk? disk;
        PackedFile? file;
        lock (_lock) (disk, file) = (_live, _files?.FirstOrDefault(f => !f.IsFolder && f.Path == path));
        if (disk is null || file is null) return null;
        lock (_port)
        {
            try
            {
                _device = null;
                return file.Bytes();                            // (all of it on tracks read before)
            }
            catch (NotAtHand) { }
            catch (InvalidDataException) { return null; }
            try
            {
                using var gw = _open();
                var drive = RealDisk.Find(gw, ref _known);
                try
                {
                    if (!RealDisk.Same(gw, disk))
                    {
                        Gone(disk);
                        return null;
                    }
                    var tracks = 0;
                    (_device, _fetched, _fetchStop) = (gw, () => progress?.Invoke(Math.Min(file.Size, (long)++tracks * disk.TrackBytes)), stop);
                    return file.Bytes();
                }
                finally
                {
                    _device = null;
                    RealDisk.Off(gw, drive.Unit);
                }
            }
            catch (FloppyException e)
            {
                if (e.Error is FloppyError.NoDisk or FloppyError.UnknownDisk) Gone(disk);
                return null;
            }
            catch (Exception e) when (e is IOException or TimeoutException or UnauthorizedAccessException or InvalidOperationException or InvalidDataException)
            {
                _known = null;
                return null;
            }
        }
    }

    // The disk whose list was read is not in the drive any more
    private void Gone(LiveDisk disk)
    {
        lock (_lock)
        {
            if (_live != disk) return;
            (_live, _files) = (null, null);
            (_arrived, _left, _present) = (false, true, false);
        }
    }

    public void Close()
    {
        lock (_lock) (_live, _files) = (null, null);
    }

    private static int Kind(DiskKind kind) => kind switch { DiskKind.Amiga => 1, DiskKind.AtariSt => 2, _ => 3 };

    public RealDriveState State()
    {
        lock (_lock) return _state;
    }

    public (byte[] Image, string Name, string Ending)? Take()
    {
        RealDiskImage? image;
        lock (_lock)
        {
            image = _image;
            _image = null;
            if (image is not null) _state = default;
        }
        return image is null ? null : (image.Bytes, NameOf(image), image.Ending);
    }

    public void Stop()
    {
        Task? reading;
        lock (_lock)
        {
            _stop?.Cancel();
            _stop = null;
            _state = default;
            _image = null;
            reading = _reading;
            _reading = null;
        }
        try { reading?.Wait(20000); }                           // (the drive's motor off before another may begin)
        catch (AggregateException) { }
    }

    public int Watch(bool on)
    {
        lock (_lock)
        {
            if (!on && _watchStop is not null)
            {
                _watchStop.Cancel();
                _watchStop = null;
                _present = null;
                _arrived = false;
            }
            if (on && _watchStop is null)
            {
                var stop = _watchStop = new CancellationTokenSource();
                Task.Run(() => Watching(stop));
            }
            if (_arrived) { _arrived = _left = false; return 1; }
            if (_left) { _left = false; return 2; }
            return 0;
        }
    }

    // Every few seconds, while the drive is watched: is a disk in it? Not while one is being read
    private void Watching(CancellationTokenSource stop)
    {
        while (!stop.IsCancellationRequested)
        {
            bool? present = null;
            var looked = false;
            if (Monitor.TryEnter(_port))
            {
                try
                {
                    using var gw = _open();
                    _name = gw.Name;
                    present = RealDisk.Present(gw, ref _known);
                    looked = true;
                }
                catch (Exception e) when (e is FloppyException or IOException or TimeoutException or UnauthorizedAccessException or InvalidOperationException)
                {
                    _known = null;                              // (no device, or it gave up: looked for anew)
                    looked = true;
                }
                finally { Monitor.Exit(_port); }
            }
            lock (_lock)
            {
                if (_watchStop != stop) return;
                if (looked)
                {
                    if (present == true && _present != true) (_arrived, _left) = (true, false);
                    if (present != true && _present == true)
                    {
                        (_arrived, _left) = (false, true);
                        (_live, _files) = (null, null);
                    }
                    _present = present;
                }
                present = _present;
            }
            stop.Token.WaitHandle.WaitOne(present == true ? Full : Empty);
        }
    }

    public void Dispose()
    {
        Watch(false);
        Stop();
        Close();
    }

    /// <summary>
    /// A disk's own name: an Amiga's from its root block, a PC's or an Atari ST's its label (an entry in its
    /// root folder); "Disk" if it has none. Only letters that a file's name may have.
    /// </summary>
    public static string NameOf(RealDiskImage image)
    {
        var d = image.Bytes;
        var name = "";
        try
        {
            if (image.Kind == DiskKind.Amiga)
            {
                var root = d.Length / 512 / 2 * 512;
                if (d[root + 3] == 2 && d[root + 511] == 1) name = Encoding.Latin1.GetString(d, root + 433, Math.Min((int)d[root + 432], 30));
            }
            else
            {
                int reserved = d[14] | d[15] << 8, fats = d[16], entries = d[17] | d[18] << 8, perFat = d[22] | d[23] << 8;
                var root = (reserved + fats * perFat) * 512;
                if (reserved is >= 1 and <= 8 && fats is 1 or 2 && entries is >= 16 and <= 512 && perFat is >= 1 and <= 12)
                    for (var at = root; at < root + entries * 32 && at + 32 <= d.Length && d[at] != 0; at += 32)
                        if (d[at] != 0xE5 && (d[at + 11] & 0x3F) == 0x08)
                        {
                            name = Encoding.Latin1.GetString(d, at, 11);
                            break;
                        }
            }
        }
        catch (IndexOutOfRangeException) { }
        var clean = new string([.. name.Select(c => char.IsLetterOrDigit(c) || c is ' ' or '-' or '_' or '.' or '!' or '+' ? c : ' ')]).Trim().Trim('.');
        while (clean.Contains("  ")) clean = clean.Replace("  ", " ");
        return clean.Length == 0 ? "Disk" : clean;
    }
}
