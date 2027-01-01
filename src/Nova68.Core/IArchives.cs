namespace Nova68.Core;

/// <summary>A file or folder in an archive: its path in it ("/" between folders), its size, time and packed size.</summary>
public sealed record ArchiveEntry(string Path, long Size, DateTime Time, bool IsFolder, long Packed);

/// <summary>What is in an archive is more than the drive has room for (a CD's or a hard disk's image).</summary>
public sealed class DriveFullException(string message) : IOException(message);

/// <summary>
/// Archives for NovaOS (ARCLIST, ARCEXTRACT, ARCCREATE): zip, LHA, tar and the rest, read and made by the
/// host. Set on <see cref="HostInterface.Archives"/> by the host (Nova68.Archives.Archives).
/// </summary>
public interface IArchives
{
    /// <summary>What is in the archive at a full path; null if it is not one this reads.</summary>
    IReadOnlyList<ArchiveEntry>? List(string fullPath);

    /// <summary>
    /// Its files written into a folder (made if it is not there), each in its own folders; only those
    /// <paramref name="wanted"/> says (null: all). A file already there is replaced only with
    /// <paramref name="replace"/>. Nothing goes outside the folder. → the files written.
    /// </summary>
    int Extract(string fullPath, string folder, Func<string, bool>? wanted, bool replace);

    /// <summary>A new archive (its kind from its name: .zip, .tar, .tar.gz or .tgz, .gz) of the files and
    /// folders (full paths, each under its own name) → the files in it.</summary>
    int Create(string archivePath, IReadOnlyList<string> items);

    /// <summary>A disk's image and the folder it was unpacked to compared, and with <paramref name="write"/> the
    /// image written from the folder if they differ (a PC's, an Atari ST's or an Amiga's plain image) → 0: the
    /// folder holds what the image does, or has been written to it; 1: it has been changed, and can be written;
    /// 2: changed, but the image is not of a kind that is written; 3: changed, and more than the disk holds
    /// (<paramref name="needed"/> bytes for <paramref name="room"/>).</summary>
    int SaveDisk(string imagePath, string folder, bool write, out long needed, out long room);
}
