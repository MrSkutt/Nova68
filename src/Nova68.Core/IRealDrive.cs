namespace Nova68.Core;

/// <summary>
/// How far the reading of a real disk is.
/// </summary>
/// <param name="State">0 nothing is underway, 1 it is being read (or written), 2 it is read (<see cref="IRealDrive.Take"/> gives it), 3 it could not be, 4 it is written, 5 it is being written after it was read (<see cref="IRealDrive.Keep"/>).</param>
/// <param name="Track">The track at hand, both sides counted (0: the disk is still looked for).</param>
/// <param name="Tracks">The tracks in all.</param>
/// <param name="Bad">The sectors that could not be read so far.</param>
/// <param name="Kind">Whose disk it is: 0 not known yet, 1 an Amiga's, 2 an Atari ST's, 3 a PC's.</param>
/// <param name="Reason">Why it could not be read: 1 no device is on a USB port, 2 it has no disk drive, 3 no disk is in the drive, 4 the disk is of no kind that is read, 5 the device gave up, 6 the disk is write-protected (nothing was written), 7 a track did not read back as it was written; of <see cref="IRealDrive.Keep"/> also 8 the disk in the drive is not the one shown any more, 9 some of the disk could not be read (it is not written again), 10 what is to be on it is more than it holds, 11 it is of no kind that is laid out again.</param>
public readonly record struct RealDriveState(int State, int Track, int Tracks, int Bad, int Kind, int Reason);

/// <summary>
/// A real disk drive for NovaOS (FLOPPYINFO, FLOPPYREAD, FLOPPYSTEP, FLOPPYSTOP): a disk in it is read, in the
/// background, and made an image file. Set on <see cref="HostInterface.RealDrive"/> by the host
/// (Nova68.Floppy.RealDrive: a Greaseweazle on a USB port). A disk is only written to by <see cref="Write"/>: a
/// whole image over all that is on it (FLOPPYWRITE), which NovaOS asks about first.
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
    /// A disk's image begins to be written to the disk in the drive, in the background, all of it over all
    /// that is on the disk: each track is read back and held against what was written. False: the image is
    /// of no disk that is written (720 KB, 880 KB and 1.44 MB are), and nothing is begun. <see cref="State"/>
    /// tells how far it is; <see cref="Stop"/> leaves the disk half written.
    /// </summary>
    bool Write(byte[] image);

    /// <summary>
    /// The disk whose list was read (<see cref="Files"/>) begins to be written again, in the background, as
    /// <paramref name="layout"/> makes it: the rest of it is read first (state 1), <paramref name="layout"/> is
    /// given all of it as an image and its file's ending, and answers with the disk as it is to be (or null
    /// and why not: 0 it is to be as it is, else <see cref="RealDriveState.Reason"/>); then only the tracks that
    /// differ are written (state 5), each read back as <see cref="Write"/> does. When it is written (state 4)
    /// <see cref="Files"/> and <see cref="File"/> tell of the disk as it is now. If it could not be (state 3),
    /// <see cref="RealDriveState.Bad"/> is 1 if the disk had been written to, which then is neither what it was
    /// nor what it was to be, and is not the one listed any more. False: no disk's list is read.
    /// </summary>
    bool Keep(Func<byte[], string, (byte[]? Image, int Reason)> layout);

    /// <summary>The disk that <see cref="Keep"/> was writing was left half written: it failed after the first
    /// track was written to, or was stopped then.</summary>
    bool Spoiled { get; }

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
    public bool Writing;                                        // FLOPPYWRITE is underway: FLOPPYSTEP tells of that
    public bool Keeping;                                        // … of the disk shown, written again as its folder is
    // What the folder was made to hold when the disk was shown: each file's size and time, and its folders
    public Dictionary<string, (long Size, DateTime Time, bool IsFolder)>? Listed;
    public byte[]? Kept;                                        // … which is to be this, once it is laid out
    public string KeptEnding = ".img";
    public Task<bool>? Fetch;                                   // a copy's file at hand is being read from the disk …
    public long Fetched;                                        // … so far
    public CancellationTokenSource? Stop;
}
