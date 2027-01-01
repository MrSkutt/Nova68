using System.Text;

namespace Nova68.Archives;

/// <summary>
/// Atari ST disks: .ST, the disk's sectors as they are, and .MSA (Magic Shadow Archiver), its tracks
/// each packed alone ("0E 0F", sectors a track, sides − 1, the first and last track; each track's
/// length, then its bytes, E5 and a byte and a count for a run). The disk is TOS's FAT12, as MS-DOS's:
/// its boot sector's sizes (or, where they are not sense, the usual 9 sectors and 2 sides), two FATs,
/// the root's entries, then the clusters; names in 8.3, times as DOS keeps them.
/// A disk with every file deleted (nothing left to list) shows the deleted ones, in a folder Deleted:
/// a deleted entry keeps its size and its first cluster, and loses its name's first letter (shown
/// as _) and its chain, so each is read as the clusters that follow its first, which is right for a
/// file that was written in one piece and has not been written over since.
/// </summary>
public static class AtariDisk
{
    /// <summary>Whether the bytes start as an MSA does.</summary>
    public static bool IsMsa(byte[] b) => b.Length > 10 && b[0] == 0x0E && b[1] == 0x0F;

    /// <summary>An MSA's disk, its sectors as an .ST has them.</summary>
    /// <exception cref="InvalidDataException">Not an MSA, or damaged.</exception>
    public static byte[] FromMsa(byte[] b)
    {
        if (!IsMsa(b)) throw new InvalidDataException("not an MSA disk");
        int sectors = W(b, 2), sides = W(b, 4) + 1, first = W(b, 6), last = W(b, 8);
        if (sectors is < 1 or > 64 || sides is < 1 or > 2 || last < first || last > 255)
            throw new InvalidDataException("the disk is damaged (its header)");
        var trackSize = sectors * 512;
        var disk = new byte[(last + 1) * sides * trackSize];
        var at = 10;
        for (var track = first; track <= last; track++)
            for (var side = 0; side < sides; side++)
            {
                if (at + 2 > b.Length) throw new InvalidDataException("the disk is damaged (cut short)");
                var length = W(b, at);
                at += 2;
                if (at + length > b.Length) throw new InvalidDataException("the disk is damaged (cut short)");
                var o = (track * sides + side) * trackSize;
                if (length == trackSize) b.AsSpan(at, length).CopyTo(disk.AsSpan(o));
                else
                {
                    int i = at, end = at + length, p = 0;
                    while (i < end && p < trackSize)
                    {
                        var v = b[i++];
                        if (v != 0xE5) { disk[o + p++] = v; continue; }
                        if (i + 3 > end) throw new InvalidDataException("the disk is damaged (a track)");
                        var value = b[i++];
                        var count = W(b, i);
                        i += 2;
                        for (var k = 0; k < count && p < trackSize; k++) disk[o + p++] = value;
                    }
                }
                at += length;
            }
        return disk;
    }

    /// <summary>The files and folders on the disk (FAT12), each folder before what is in it.</summary>
    /// <exception cref="InvalidDataException">Not a disk this reads, or damaged.</exception>
    public static List<PackedFile> Files(byte[] disk)
    {
        if (disk.Length < 512 * 10 || disk.Length % 512 != 0) throw new InvalidDataException("not an Atari ST disk");
        int perCluster = disk[13], reserved = W16(disk, 14), fats = disk[16], rootEntries = W16(disk, 17);
        int total = W16(disk, 19), perFat = W16(disk, 22);
        if (W16(disk, 11) != 512 || perCluster is not (1 or 2 or 4 or 8) || fats is < 1 or > 2 || rootEntries is < 16 or > 1024
            || reserved is < 1 or > 8 || perFat is < 1 or > 12)
        {
            // (a boot sector with no sense in it: the disk as TOS formats it)
            (perCluster, reserved, fats, rootEntries, perFat) = (2, 1, 2, 112, 5);
        }
        if (total == 0 || total * 512 > disk.Length) total = disk.Length / 512;
        var root = (reserved + fats * perFat) * 512;
        var data = root + rootEntries * 32;
        if (data >= disk.Length) throw new InvalidDataException("not an Atari ST disk");
        var fat = disk.AsSpan(reserved * 512, perFat * 512).ToArray();
        var clusters = (total * 512 - data) / (perCluster * 512) + 2;
        var files = new List<PackedFile>();
        var disk2 = new Fat(disk, fat, data, perCluster * 512, clusters);
        var top = disk.AsSpan(root, rootEntries * 32).ToArray();
        disk2.Folder(top, "", files, 0);
        if (files.Count == 0)                                   // (nothing on it: what was deleted from it)
        {
            disk2.Deleted(top, DeletedFolder + "/", files, 0, true);
            if (files.Count > 0) files.Insert(0, new PackedFile(DeletedFolder, 0, default, 0, () => [], IsFolder: true));
        }
        return files;
    }

    /// <summary>The folder a disk's deleted files are shown in, when it has no others.</summary>
    public const string DeletedFolder = "Deleted";

    private sealed class Fat(byte[] disk, byte[] fat, int data, int clusterSize, int clusters)
    {
        // The deleted entries of a folder (in a deleted folder: all its entries), each read as the clusters
        // after its first; one whose first cluster is another's now, or beyond the disk, is left out
        public void Deleted(byte[] entries, string path, List<PackedFile> files, int depth, bool onlyDeleted)
        {
            if (depth > 8) return;
            var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            for (var at = 0; at + 32 <= entries.Length; at += 32)
            {
                var first = entries[at];
                if (first == 0) break;
                if (first == '.' || onlyDeleted && first != 0xE5) continue;
                var attributes = entries[at + 11];
                if ((attributes & 0x08) != 0) continue;         // (a label, or a long name's part)
                var sense = true;
                for (var k = 1; k < 11; k++) sense &= entries[at + k] is >= 0x20 and <= 0x7E;
                if (!sense) continue;
                var name = ((first == 0xE5 ? "_" : ((char)first).ToString()) + Encoding.Latin1.GetString(entries, at + 1, 7)).TrimEnd();
                var ext = Encoding.Latin1.GetString(entries, at + 8, 3).TrimEnd();
                var shown = (ext.Length > 0 ? name + "." + ext : name).Replace('/', '_').Replace('\\', '_');
                for (var n = 2; !names.Add(shown); n++) shown = (ext.Length > 0 ? $"{name} {n}.{ext}" : $"{name} {n}");
                var time = DosTime(W16(entries, at + 24), W16(entries, at + 22));
                var cluster = W16(entries, at + 26);
                var size = (int)(entries[at + 28] | entries[at + 29] << 8 | entries[at + 30] << 16 | (uint)entries[at + 31] << 24);
                var from = data + (cluster - 2) * clusterSize;
                if ((attributes & 0x10) != 0)
                {
                    if (cluster < 2 || cluster >= clusters || Next(cluster) != 0 || from + clusterSize > disk.Length) continue;
                    var inner = new List<byte>();
                    for (var c = cluster; c < clusters && inner.Count < 8 * clusterSize && Next(c) == 0; c++)
                    {
                        var o = data + (c - 2) * clusterSize;
                        if (o + clusterSize > disk.Length) break;
                        inner.AddRange(disk.AsSpan(o, clusterSize).ToArray());
                        var ended = false;
                        for (var e = 0; e < clusterSize; e += 32) ended |= disk[o + e] == 0;
                        if (ended) break;
                    }
                    var before = files.Count;
                    files.Add(new PackedFile(path + shown, 0, time, 0, () => [], IsFolder: true));
                    Deleted([.. inner], path + shown + "/", files, depth + 1, false);
                    if (files.Count == before + 1) files.RemoveAt(before);      // (nothing of it left)
                }
                else
                {
                    if (size < 0) continue;
                    if (size > 0 && (cluster < 2 || cluster >= clusters || Next(cluster) != 0 || from + size > disk.Length)) continue;
                    files.Add(new PackedFile(path + shown, size, time, size, () => size == 0 ? [] : disk.AsSpan(from, size).ToArray()));
                }
            }
        }

        private int Next(int cluster)
        {
            var o = cluster * 3 / 2;
            if (o + 1 >= fat.Length) return 0xFFF;
            var v = fat[o] | fat[o + 1] << 8;
            return (cluster & 1) == 0 ? v & 0xFFF : v >> 4;
        }

        // A chain of clusters from the first, as bytes (as many as the size, or the whole chain)
        public byte[] Chain(int first, int size)
        {
            var o = new List<byte>();
            var cluster = first;
            var steps = 0;
            while (cluster >= 2 && cluster < clusters && cluster < 0xFF0 && (size < 0 || o.Count < size))
            {
                if (++steps > clusters) throw new InvalidDataException("the disk is damaged (a chain in a circle)");
                var at = data + (cluster - 2) * clusterSize;
                if (at + clusterSize > disk.Length) break;
                o.AddRange(disk.AsSpan(at, clusterSize).ToArray());
                cluster = Next(cluster);
            }
            if (size >= 0 && o.Count < size) throw new InvalidDataException("the disk is damaged (a file cut short)");
            return size >= 0 ? [.. o.Take(size)] : [.. o];
        }

        public void Folder(byte[] entries, string path, List<PackedFile> files, int depth)
        {
            if (depth > 16) throw new InvalidDataException("the disk is damaged (folders in a circle)");
            for (var at = 0; at + 32 <= entries.Length; at += 32)
            {
                var first = entries[at];
                if (first == 0) break;                          // (the end)
                if (first == 0xE5) continue;                    // (deleted)
                for (var k = 0; k < 11; k++)                    // (8.3 names of letters: else no TOS disk)
                    if (entries[at + k] is < 0x20 or > 0x7E) throw new InvalidDataException("not a TOS disk (it loads its own way)");
                var attributes = entries[at + 11];
                if ((attributes & 0x08) != 0) continue;         // (the volume's label)
                var name = Encoding.Latin1.GetString(entries, at, 8).TrimEnd();
                var ext = Encoding.Latin1.GetString(entries, at + 8, 3).TrimEnd();
                if (name is "." or ".." or "") continue;         // (itself, the one above it, none)
                var full = path + (ext.Length > 0 ? name + "." + ext : name).Replace('/', '_').Replace('\\', '_');
                var time = DosTime(W16(entries, at + 24), W16(entries, at + 22));
                var cluster = W16(entries, at + 26);
                var size = (int)(entries[at + 28] | entries[at + 29] << 8 | entries[at + 30] << 16 | (uint)entries[at + 31] << 24);
                if ((attributes & 0x10) != 0)
                {
                    files.Add(new PackedFile(full, 0, time, 0, () => [], IsFolder: true));
                    if (cluster >= 2) Folder(Chain(cluster, -1), full + "/", files, depth + 1);
                }
                else
                {
                    if (size < 0) throw new InvalidDataException("the disk is damaged (a file's size)");
                    // (more than the disk holds: a disk in two MSAs, its other half the rest; read, it says so)
                    files.Add(new PackedFile(full, size, time, size, () => size == 0 ? [] : Chain(cluster, size)));
                }
            }
        }
    }

    internal static DateTime DosTime(int date, int time)
    {
        try
        {
            return new DateTime(1980 + (date >> 9), Math.Max(1, (date >> 5) & 15), Math.Max(1, date & 31),
                (time >> 11) & 31, (time >> 5) & 63, (time & 31) * 2, DateTimeKind.Utc);
        }
        catch (ArgumentOutOfRangeException) { return default; }
    }

    private static int W(byte[] b, int at) => b[at] << 8 | b[at + 1];
    private static int W16(byte[] b, int at) => b[at] | b[at + 1] << 8;
}
