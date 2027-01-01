using System.Text;

namespace Nova68.Archives;

/// <summary>
/// A CD's image (ISO 9660, ECMA-119): sectors of 2048 bytes, the volume's descriptors from sector 16
/// ("CD001"), each folder a run of records (where its data is, how long, when, whether a folder, its
/// name). Long names are read where they are: Joliet's (a second descriptor, names in UTF-16) or Rock
/// Ridge's (a "NM" entry after the record's name); else the plain names, without their ";1". An image
/// of whole sectors (2352 bytes each, a .bin) is read too. Files are read from the image as they are
/// asked for, never the whole CD at once.
/// </summary>
public static class Iso
{
    private const int Sector = 2048;
    private const int MaxEntries = 100_000;
    private const int MaxDepth = 24;

    // How the image holds its sectors: 2048 bytes each, or 2352 with the data 16 or 24 bytes in
    private static readonly (int Size, int Skip)[] Layouts = [(2048, 0), (2352, 16), (2352, 24)];

    public static bool IsIso(string fullPath)
    {
        try
        {
            using var f = File.OpenRead(fullPath);
            return Layout(f) is not null;
        }
        catch (IOException) { return false; }
    }

    private static (int Size, int Skip)? Layout(FileStream f)
    {
        var b = new byte[6];
        foreach (var layout in Layouts)
        {
            var at = 16L * layout.Size + layout.Skip;
            if (at + Sector > f.Length) continue;
            f.Position = at;
            if (f.Read(b) == 6 && b[0] == 1 && b[1] == 'C' && b[2] == 'D' && b[3] == '0' && b[4] == '0' && b[5] == '1') return layout;
        }
        return null;
    }

    /// <summary>The CD's files and folders (paths with "/"); null if it is not a CD's image.</summary>
    public static List<PackedFile>? Files(string fullPath)
    {
        using var f = File.OpenRead(fullPath);
        if (Layout(f) is not { } layout) return null;

        byte[] Read(long sector, long bytes)
        {
            if (bytes < 0 || bytes > int.MaxValue - 64) throw new InvalidDataException("the CD's image is damaged");
            var data = new byte[bytes];
            var done = 0;
            while (done < bytes)
            {
                var at = sector * layout.Size + layout.Skip;
                var part = (int)Math.Min(Sector, bytes - done);
                if (at < 0 || at + part > f.Length) throw new InvalidDataException("the CD's image is cut short");
                f.Position = at;
                f.ReadExactly(data, done, part);
                done += part;
                sector++;
            }
            return data;
        }

        // The descriptors: the first one, and Joliet's if there is one
        byte[]? root = null;
        var joliet = false;
        for (var s = 16; s < 64; s++)
        {
            var d = Read(s, Sector);
            if (d[1] != 'C' || d[2] != 'D' || d[3] != '0' || d[4] != '0' || d[5] != '1' || d[0] == 255) break;
            if (d[0] == 1 && root is null) root = d[156..190];
            if (d[0] == 2 && d[88] == 0x25 && d[89] == 0x2F && d[90] is 0x40 or 0x43 or 0x45)
            {
                root = d[156..190];
                joliet = true;
            }
        }
        if (root is null) return null;

        var files = new List<PackedFile>();
        var seen = new HashSet<long>();
        var path = fullPath;

        void Folder(long sector, long size, string prefix, int depth)
        {
            if (depth > MaxDepth || !seen.Add(sector) || size > 64 * 1024 * 1024) return;
            var dir = Read(sector, size);
            string? pending = null;                         // a file in several pieces: its name,
            var pieces = new List<(long Sector, long Size)>();  // and the pieces so far
            for (var at = 0; at < dir.Length;)
            {
                int len = dir[at];
                if (len == 0)                               // (no more in this sector)
                {
                    at = (at / Sector + 1) * Sector;
                    continue;
                }
                if (len < 34 || at + len > dir.Length) break;
                var extent = BitConverter.ToUInt32(dir, at + 2) + (long)dir[at + 1];
                var bytes = (long)BitConverter.ToUInt32(dir, at + 10);
                var flags = dir[at + 25];
                int nameLen = dir[at + 32];
                if (33 + nameLen > len) break;
                var raw = dir.AsSpan(at + 33, nameLen);
                var special = nameLen == 1 && raw[0] <= 1;  // (itself, and the folder above)
                string name;
                if (joliet) name = Encoding.BigEndianUnicode.GetString(raw);
                else
                {
                    name = Encoding.Latin1.GetString(raw);
                    var use = at + 33 + nameLen + (nameLen % 2 == 0 ? 1 : 0);
                    if (RockRidge(dir.AsSpan(use, Math.Max(0, at + len - use))) is { } longName) name = longName;
                }
                var semi = name.LastIndexOf(';');
                if (semi > 0) name = name[..semi];
                name = name.TrimEnd('.').Replace('/', '_').Replace('\\', '_');
                var time = Time(dir.AsSpan(at + 18, 7));
                at += len;
                if (special || name.Length == 0 || name is "." or "..") continue;
                if (files.Count >= MaxEntries) return;
                var full = prefix + name;
                if ((flags & 2) != 0)
                {
                    files.Add(new PackedFile(full, 0, time, 0, () => [], IsFolder: true));
                    Folder(extent, bytes, full + "/", depth + 1);
                    continue;
                }
                if (pending is not null && pending != full) { pending = null; pieces.Clear(); }
                pieces.Add((extent, bytes));
                if ((flags & 0x80) != 0)                    // (more of it follows)
                {
                    pending = full;
                    continue;
                }
                var parts = pieces.ToArray();
                pieces.Clear();
                pending = null;
                var total = parts.Sum(p => p.Size);
                files.Add(new PackedFile(full, total, time, total, () => Whole(path, layout, parts)));
            }
        }

        Folder(BitConverter.ToUInt32(root, 2) + (long)root[1], BitConverter.ToUInt32(root, 10), "", 0);
        return files;
    }

    // A file's bytes, read from the image now
    private static byte[] Whole(string fullPath, (int Size, int Skip) layout, (long Sector, long Size)[] parts)
    {
        var total = parts.Sum(p => p.Size);
        if (total > int.MaxValue - 64) throw new InvalidDataException("the file is too large to read");
        var data = new byte[total];
        using var f = File.OpenRead(fullPath);
        var done = 0;
        foreach (var (first, size) in parts)
        {
            var sector = first;
            for (long left = size; left > 0; sector++)
            {
                var at = sector * layout.Size + layout.Skip;
                var part = (int)Math.Min(Sector, left);
                if (at < 0 || at + part > f.Length) throw new InvalidDataException("the CD's image is cut short");
                f.Position = at;
                f.ReadExactly(data, done, part);
                done += part;
                left -= part;
            }
        }
        return data;
    }

    // Rock Ridge's name in a record's own room ("NM", its length, 1, flags, the name), if there is one
    private static string? RockRidge(ReadOnlySpan<byte> use)
    {
        StringBuilder? name = null;
        for (var at = 0; at + 4 <= use.Length;)
        {
            int len = use[at + 2];
            if (len < 4 || at + len > use.Length) break;
            if (use[at] == 'N' && use[at + 1] == 'M' && len > 5 && (use[at + 4] & 6) == 0)
                (name ??= new StringBuilder()).Append(Encoding.UTF8.GetString(use.Slice(at + 5, len - 5)));
            at += len;
        }
        return name is { Length: > 0 } ? name.ToString() : null;
    }

    // A record's time: years since 1900, month, day, hour, minute, second, and quarters of an hour from GMT
    private static DateTime Time(ReadOnlySpan<byte> t)
    {
        try
        {
            if (t[1] is < 1 or > 12 || t[2] is < 1 or > 31) return default;
            var local = new DateTime(1900 + t[0], t[1], t[2], Math.Min((int)t[3], 23), Math.Min((int)t[4], 59), Math.Min((int)t[5], 59), DateTimeKind.Utc);
            return local.AddMinutes(-15 * (sbyte)t[6]);
        }
        catch (ArgumentOutOfRangeException) { return default; }
    }
}
