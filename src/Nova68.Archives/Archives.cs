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
/// NovaOS's archives: LHA read here (<see cref="Lha"/>), zip, 7z, rar, tar (also .gz, .bz2, .xz,
/// .lz, .zst), gz, arc, arj and ace by SharpCompress, and a file packed alone in bzip2, xz, lzip or
/// compress (.Z). Made: zip, tar, tar.gz and gz. A Mac's own files (__MACOSX, ._…) are left out.
/// </summary>
public sealed class Archives : IArchives
{
    public IReadOnlyList<ArchiveEntry>? List(string fullPath)
    {
        var list = new List<ArchiveEntry>();
        return Walk(fullPath, (e, _) => { list.Add(e); return true; }, open: false) ? list : null;
    }

    public int Extract(string fullPath, string folder, Func<string, bool>? wanted, bool replace)
    {
        var root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(folder));
        Directory.CreateDirectory(root);
        var written = 0;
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
            using (var to = File.Create(target))
            using (var from = open!())
                from.CopyTo(to);
            if (entry.Time > DateTime.UnixEpoch) File.SetLastWriteTimeUtc(target, entry.Time);
            written++;
            return true;
        }, open: true);
        if (!ok) throw new InvalidDataException("not an archive this reads");
        return written;
    }

    // Each entry of the archive given to see (with its bytes, when asked for) → false if it is not one
    private static bool Walk(string fullPath, Func<ArchiveEntry, Func<Stream>?, bool> see, bool open)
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

        // Read where it pleases (zip, 7z, rar, gz, tar), or else from start to end (a tar packed, arc …)
        try
        {
            using var archive = ArchiveFactory.OpenArchive(fullPath);
            foreach (var e in archive.Entries)
            {
                // (a .gz made with no name in it: the file's own, without .gz)
                var key = string.IsNullOrEmpty(e.Key) && archive.Entries.Count() == 1 ? Path.GetFileNameWithoutExtension(fullPath) : e.Key;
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
        using var output = File.Create(archivePath);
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
        return files.Count;
    }
}
