using System.Formats.Tar;
using System.IO.Compression;
using Nova68.Core;
using SharpCompress.Archives;
using SharpCompress.Common;
using CompressionMode = SharpCompress.Compressors.CompressionMode;
using SharpCompress.Compressors.BZip2;
using SharpCompress.Compressors.LZMA;
using SharpCompress.Compressors.Lzw;
using SharpCompress.Compressors.Xz;
using SharpCompress.Readers;

namespace Nova68.Archives;

/// <summary>
/// NovaOS's archives: LHA, LZX, zoo and the old computers' disks read here (<see cref="Lha"/>,
/// <see cref="Lzx"/>, <see cref="Zoo"/>; the Amiga's ADF and DMS, <see cref="Adf"/> and
/// <see cref="Dms"/>; the Atari ST's .ST and .MSA, <see cref="AtariDisk"/>; a CD's .ISO, <see cref="Iso"/>; a hard disk's
/// .HDF, .IMG, .HD or .VHD, <see cref="HardDisk"/>), zip, 7z, rar, tar (also
/// .gz, .bz2, .xz, .lz, .zst), gz, arc, arj and ace by SharpCompress, and a file packed alone in
/// bzip2, xz, lzip or compress (.Z). A packed disk (DMS, MSA) shows its files and the whole disk
/// beside them, unpacked (.adf, .st). Made: zip, tar, tar.gz and gz. A Mac's own files (__MACOSX,
/// ._…) are left out.
/// </summary>
public sealed class Archives : IArchives
{
    public IReadOnlyList<ArchiveEntry>? List(string fullPath)
    {
        var list = new List<ArchiveEntry>();
        return Walk(fullPath, (e, _) => { list.Add(e); return true; }, open: false) ? list : null;
    }

    public int SaveDisk(string imagePath, string folder, bool write, out long needed, out long room) =>
        DiskWriter.Save(this, imagePath, folder, write, out needed, out room);

    public int Extract(string fullPath, string folder, Func<string, bool>? wanted, bool replace)
    {
        var root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        Directory.CreateDirectory(root);
        // A CD's or a hard disk's image may hold more than the drive has room for: not begun then
        if (Path.GetExtension(fullPath).ToLowerInvariant() is var ending && (ending == ".iso" || HardDisk.Known(ending)) && List(fullPath) is { } all)
        {
            long bytes = 0;
            foreach (var e in all)
                if (!e.IsFolder && (wanted is null || wanted(e.Path))) bytes += e.Size + 4096;
            if (bytes > Free(root) - Spare) throw new DriveFullException("no room on the drive for what is in it");
        }
        var written = 0;
        InvalidDataException? damaged = null;
        var ok = Walk(fullPath, (entry, open) =>
        {
            if (wanted is not null && !wanted(entry.Path)) return true;
            var target = Path.GetFullPath(Path.Combine(root, entry.Path.Replace('/', Path.DirectorySeparatorChar)));
            if (!target.StartsWith(root + Path.DirectorySeparatorChar, StringComparison.Ordinal)) return true;   // (not outside it)
            if (entry.IsFolder)
            {
                if (!File.Exists(target)) Directory.CreateDirectory(target);
                return true;
            }
            if (Directory.Exists(target) || File.Exists(target) && !replace) return true;
            Directory.CreateDirectory(Path.GetDirectoryName(target)!);
            Stream from;
            try { from = open!(); }
            catch (InvalidDataException e)                      // (one that cannot be read: the rest still)
            {
                damaged ??= e;
                return true;
            }
            using (from) SafeFile.Write(target, from.CopyTo);
            if (entry.Time > DateTime.UnixEpoch) File.SetLastWriteTimeUtc(target, entry.Time);
            written++;
            return true;
        }, open: true);
        if (!ok) throw new InvalidDataException("not an archive this reads");
        if (damaged is not null) throw damaged;
        return written;
    }

    /// <summary>What is left free on the drive when an image's files have been written: a gigabyte.</summary>
    public const long Spare = 1L << 30;

    /// <summary>The bytes free where a folder is; set otherwise by tests.</summary>
    public Func<string, long> Free { get; set; } = folder =>
    {
        try { return new DriveInfo(OperatingSystem.IsWindows() ? Path.GetPathRoot(folder)! : folder).AvailableFreeSpace; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException) { return long.MaxValue; }
    };

    // Each entry of the archive given to see (with its bytes, when asked for) → false if it is not one.
    // A damaged one is an InvalidDataException, whatever its reader (SharpCompress has many of its own) says
    private static bool Walk(string fullPath, Func<ArchiveEntry, Func<Stream>?, bool> see, bool open)
    {
        try { return WalkThrough(fullPath, see, open); }
        catch (Exception e) when (e is not (InvalidDataException or IOException or UnauthorizedAccessException or NotSupportedException))
        {
            throw new InvalidDataException("the archive is damaged", e);
        }
    }

    private static bool WalkThrough(string fullPath, Func<ArchiveEntry, Func<Stream>?, bool> see, bool open)
    {
        var head = new byte[64];
        int got;
        using (var f = File.OpenRead(fullPath)) got = f.Read(head);
        if (got < 4) return false;

        if (Lha.IsLha(head))
        {
            var bytes = File.ReadAllBytes(fullPath);
            foreach (var e in Lha.Entries(bytes))
            {
                var entry = new ArchiveEntry(e.Path, e.Size, e.Time, e.IsFolder, e.Packed);
                if (!see(entry, open ? () => new MemoryStream(Lha.Unpack(bytes, e)) : null)) break;
            }
            return true;
        }

        // LZX, zoo and the disks: read here, whole
        if (OldFiles(fullPath, head) is { } old)
        {
            if (ReferenceEquals(old, NotOne)) return false;
            foreach (var f in old)
            {
                var entry = new ArchiveEntry(f.Path, f.Size, f.Time, f.IsFolder, f.Packed);
                if (!see(entry, open && !f.IsFolder ? () => new MemoryStream(f.Bytes()) : null)) break;
            }
            return true;
        }

        // Read where it pleases (zip, 7z, rar, gz, tar), or else from start to end (a tar packed, arc …)
        try
        {
            using var archive = ArchiveFactory.OpenArchive(fullPath);
            foreach (var e in archive.Entries)
            {
                // (a .gz made with no name in it: the file's own, without .gz)
                var key = string.IsNullOrEmpty(e.Key) && archive.Entries.Count() == 1 ? Path.GetFileNameWithoutExtension(fullPath) : e.Key;
                if (key == Path.GetFileNameWithoutExtension(fullPath) && Path.GetExtension(fullPath).Equals(".adz", StringComparison.OrdinalIgnoreCase))
                    key += ".adf";                                  // (an .adz: an Amiga disk, gzipped)
                if (Name(key) is not { } name) continue;
                var entry = new ArchiveEntry(name, e.Size, e.LastModifiedTime?.ToUniversalTime() ?? default, e.IsDirectory, e.CompressedSize);
                if (!see(entry, open && !e.IsDirectory ? () => e.OpenEntryStream() : null)) break;
            }
            return true;
        }
        catch (Exception e) when (e is ArchiveOperationException or InvalidFormatException or InvalidOperationException) { }
        try
        {
            using var stream = File.OpenRead(fullPath);
            using var reader = ReaderFactory.OpenReader(stream);
            while (reader.MoveToNextEntry())
            {
                var e = reader.Entry;
                if (Name(e.Key) is not { } name) continue;
                var entry = new ArchiveEntry(name, e.Size, e.LastModifiedTime?.ToUniversalTime() ?? default, e.IsDirectory, e.CompressedSize);
                if (!see(entry, open && !e.IsDirectory ? () => reader.OpenEntryStream() : null)) break;
            }
            return true;
        }
        catch (Exception e) when (e is InvalidFormatException or InvalidOperationException) { }

        // A file packed alone: its name without the packer's ending
        Func<Stream, Stream>? unpacker = head switch
        {
            [(byte)'B', (byte)'Z', (byte)'h', ..] => s => BZip2Stream.Create(s, CompressionMode.Decompress, true),
            [0xFD, (byte)'7', (byte)'z', (byte)'X', (byte)'Z', 0, ..] => s => new XZStream(s),
            [(byte)'L', (byte)'Z', (byte)'I', (byte)'P', ..] => s => LZipStream.Create(s, CompressionMode.Decompress),
            [0x1F, 0x9D, ..] => s => new LzwStream(s),
            _ => null,
        };
        if (unpacker is null) return false;
        var inner = Path.GetFileNameWithoutExtension(fullPath);
        if (Path.GetExtension(fullPath).ToLowerInvariant() is ".tbz" or ".tbz2" or ".txz" or ".tlz") inner += ".tar";
        long size = -1;
        if (!open)
        {
            using var s = unpacker(File.OpenRead(fullPath));
            size = 0;
            var buffer = new byte[65536];
            for (int n; (n = s.Read(buffer)) > 0;) size += n;
        }
        see(new ArchiveEntry(inner, size, File.GetLastWriteTimeUtc(fullPath), false, new FileInfo(fullPath).Length),
            open ? () => unpacker(File.OpenRead(fullPath)) : null);
        return true;
    }

    private static readonly List<PackedFile> NotOne = [];

    // The files of an LZX or zoo archive, or of a disk (ADF, DMS, ST, MSA, ISO, a hard disk's); null if it is none of them.
    // Known by what it starts with, a disk by its name's ending too
    private static List<PackedFile>? OldFiles(string fullPath, byte[] head)
    {
        var ext = Path.GetExtension(fullPath).ToLowerInvariant();
        var name = Path.GetFileNameWithoutExtension(fullPath);
        if (Lzx.IsLzx(head) && ext == ".lzx" || Zoo.IsZoo(head) || Dms.IsDms(head))
        {
            var bytes = File.ReadAllBytes(fullPath);
            if (Lzx.IsLzx(bytes)) return Lzx.Files(bytes);
            if (Zoo.IsZoo(bytes)) return Zoo.Files(bytes);
            var (disk, diz, time) = Dms.Unpack(bytes);
            var files = Adf.IsDos(disk) ? Adf.Files(disk) : [];
            files.Add(new PackedFile(name + ".adf", disk.Length, time, bytes.Length, () => disk));
            if (diz is not null) files.Add(new PackedFile("FILE_ID.DIZ", diz.Length, time, diz.Length, () => diz));
            return files;
        }
        if (ext == ".iso") return Iso.Files(fullPath);           // (a CD: read where its files are, not whole)
        if (HardDisk.Known(ext)) return HardDisk.Files(fullPath) ?? NotOne;   // (a hard disk: the same; and nothing else)
        if (ext == ".adf")
        {
            var disk = File.ReadAllBytes(fullPath);
            return Adf.IsDos(disk) ? Adf.Files(disk) : null;        // (a disk that boots its own way: none)
        }
        if (ext == ".st")
        {
            try { return AtariDisk.Files(File.ReadAllBytes(fullPath)); }
            catch (InvalidDataException) { return null; }           // (a disk that loads its own way: none)
        }
        if (ext == ".msa" && AtariDisk.IsMsa(head))
        {
            var bytes = File.ReadAllBytes(fullPath);
            var disk = AtariDisk.FromMsa(bytes);
            var time = File.GetLastWriteTimeUtc(fullPath);
            List<PackedFile> files;
            try { files = AtariDisk.Files(disk); }
            catch (InvalidDataException) { files = []; }           // (a disk of its own: the disk only)
            files.Add(new PackedFile(name + ".st", disk.Length, time, bytes.Length, () => disk));
            return files;
        }
        return null;
    }

    // A path in an archive as NovaOS has it: "/" between its folders, none first; a Mac's own files none
    private static string? Name(string? key)
    {
        if (key is null) return null;
        var name = key.Replace('\\', '/');
        while (name.StartsWith("./") || name.StartsWith('/')) name = name.StartsWith('/') ? name[1..] : name[2..];
        name = name.TrimEnd('/');
        if (name is "" or "." || name.StartsWith("__MACOSX/") || name == "__MACOSX") return null;
        var last = name[(name.LastIndexOf('/') + 1)..];
        if (last.StartsWith("._") || last == ".DS_Store") return null;
        return name;
    }

    public int Create(string archivePath, IReadOnlyList<string> items)
    {
        var lower = archivePath.ToLowerInvariant();
        var files = new List<(string Full, string Name)>();
        var folders = new List<string>();
        foreach (var item in items)
        {
            var full = Path.TrimEndingDirectorySeparator(item);
            var name = Path.GetFileName(full);
            if (Directory.Exists(full))
            {
                folders.Add(name);
                foreach (var sub in Directory.EnumerateFileSystemEntries(full, "*", SearchOption.AllDirectories).Order(StringComparer.Ordinal))
                {
                    var rel = name + "/" + Path.GetRelativePath(full, sub).Replace(Path.DirectorySeparatorChar, '/');
                    if (Directory.Exists(sub)) folders.Add(rel);
                    else files.Add((sub, rel));
                }
            }
            else if (File.Exists(full)) files.Add((full, name));
            else throw new FileNotFoundException("not there", full);
        }
        SafeFile.Write(archivePath, output =>           // (none left half done)
        {
            if (lower.EndsWith(".zip"))
            {
                using var zip = new ZipArchive(output, ZipArchiveMode.Create);
                foreach (var folder in folders) zip.CreateEntry(folder + "/");
                foreach (var (full, name) in files) zip.CreateEntryFromFile(full, name, CompressionLevel.Optimal);
            }
            else if (lower.EndsWith(".tar") || lower.EndsWith(".tar.gz") || lower.EndsWith(".tgz"))
            {
                using var packed = lower.EndsWith(".tar") ? (Stream)output : new GZipStream(output, CompressionLevel.Optimal);
                using var tar = new TarWriter(packed, TarEntryFormat.Pax);
                foreach (var folder in folders)
                    tar.WriteEntry(new PaxTarEntry(TarEntryType.Directory, folder + "/") { ModificationTime = DateTimeOffset.UtcNow });
                foreach (var (full, name) in files) tar.WriteEntry(full, name);
            }
            else if (lower.EndsWith(".gz"))
            {
                if (files.Count != 1 || folders.Count != 0) throw new ArgumentException("a .gz packs one file (a .tar.gz more)");
                using var gz = new GZipStream(output, CompressionLevel.Optimal);
                using var from = File.OpenRead(files[0].Full);
                from.CopyTo(gz);
            }
            else throw new ArgumentException("an archive is made as .zip, .tar, .tar.gz, .tgz or .gz");
        });
        return files.Count;
    }
}
