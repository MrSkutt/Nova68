namespace Nova68.Core;

/// <summary>
/// How far the reading of a real disk is.
/// </summary>
/// <param name="State">0 nothing is underway, 1 it is being read, 2 it is read (<see cref="IRealDrive.Take"/> gives it), 3 it could not be.</param>
/// <param name="Track">The track at hand, both sides counted (0: the disk is still looked for).</param>
/// <param name="Tracks">The tracks in all.</param>
/// <param name="Bad">The sectors that could not be read so far.</param>
/// <param name="Kind">Whose disk it is: 0 not known yet, 1 an Amiga's, 2 an Atari ST's, 3 a PC's.</param>
/// <param name="Reason">Why it could not be read: 1 no device is on a USB port, 2 it has no disk drive, 3 no disk is in the drive, 4 the disk is of no kind that is read, 5 the device gave up.</param>
public readonly record struct RealDriveState(int State, int Track, int Tracks, int Bad, int Kind, int Reason);

/// <summary>
/// A real disk drive for NovaOS (FLOPPYINFO, FLOPPYREAD, FLOPPYSTEP, FLOPPYSTOP): a disk in it is read, in the
/// background, and made an image file. Set on <see cref="HostInterface.RealDrive"/> by the host
/// (Nova68.Floppy.RealDrive: a Greaseweazle on a USB port). Nothing is written to the disk.
/// </summary>
public interface IRealDrive
{
    /// <summary>What the drive is on ("Greaseweazle F1, firmware 1.6"); null if none is there.</summary>
    string? Device();

    /// <summary>
    /// The disk in the drive begins to be read (one underway is stopped first): all of it, into an image
    /// (<see cref="Take"/>), or (<paramref name="list"/>) only what tells of its files (<see cref="Files"/>).
    /// </summary>
    void Start(bool list = false);

    /// <summary>The files and folders of the disk whose list was read; null if none is.</summary>
    IReadOnlyList<(string Path, long Size, DateTime Time, bool IsFolder)>? Files();

    /// <summary>
    /// A file of the disk whose list was read, read from the disk now (only the tracks it is on, and those not
    /// read before); <paramref name="progress"/> is told how many of its bytes are read. Null: it could not be
    /// (the disk has been taken out, or changed for another: <see cref="Watch"/> then tells so).
    /// </summary>
    byte[]? File(string path, Action<long>? progress = null, CancellationToken stop = default);

    /// <summary>The disk whose list was read is forgotten.</summary>
    void Close();

    RealDriveState State();

    /// <summary>The disk that was read, once: its image, a name for it (the disk's own, or "Disk") and its file's ending.</summary>
    (byte[] Image, string Name, string Ending)? Take();

    void Stop();

    /// <summary>
    /// The drive watched, or not any more: every few seconds it is looked whether a disk is in it (its motor is
    /// heard for a moment). → 1: a disk has been put in since it was asked last; 2: the disk has been taken
    /// out (told when it is not watched too, if a file could not be read for that); 0: neither.
    /// </summary>
    int Watch(bool on);
}

/// <summary>
/// What the host keeps of a real disk that is shown in a folder (<see cref="HostInterface"/>): the files of
/// it that are only listed yet, and the reading underway. It is the computer's doing, not the machine's
/// state: a saved state leaves it out (StateFields), and a state loaded leaves it as it is.
/// </summary>
internal sealed class ShownDisk
{
    public readonly object Lock = new();
    public Dictionary<string, string>? Files;                   // those not read yet: where each is on the drive → its path on the disk
    public string? Root;                                        // the folder it is shown in
    public bool NoFetch;                                        // (a path resolved without its file read: a copy reads it step by step)
    public string? Folder;                                      // FLOPPYREAD's folder …
    public bool Shown;                                          // … for the disk shown, not for its image
    public Task<bool>? Fetch;                                   // a copy's file at hand is being read from the disk …
    public long Fetched;                                        // … so far
    public CancellationTokenSource? Stop;
}
