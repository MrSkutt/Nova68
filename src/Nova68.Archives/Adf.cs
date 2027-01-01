using System.Text;

namespace Nova68.Archives;

/// <summary>
/// Amiga disks (ADF): 512-byte blocks, 1760 of them on a double-density disk (3520 high density), its
/// boot block "DOS" and a flag (bit 0 FFS: data blocks all data; else OFS: each with a 24-byte header).
/// The root block in the middle; it and each folder hash their entries into 72 chains (each entry's
/// next in its chain at 496 from its start); a file's header lists its data blocks (the first at 308,
/// back to 24), its extension blocks the rest. Names at 432 (a length, then the letters), sizes at
/// 324, times as days since 1978, minutes and ticks at 420. A disk with no DOS (a game's or a demo's
/// own loader) has no files to read. A disk whose boot block is not DOS's (wiped, or another's) but
/// whose root block is a root is read all the same: OFS or FFS is then seen from a file's first block.
/// </summary>
public static class Adf
{
    public const int Block = 512;

    /// <summary>
    /// Whether the disk has AmigaDOS's file system on it: its root block a root (many a demo's disk
    /// boots as DOS does, then loads its own way), and, where the boot block says "DOS", a known flag.
    /// </summary>
    public static bool IsDos(byte[] disk) =>
        disk.Length >= 1760 * Block / 2 && disk.Length % Block == 0 && (!Signed(disk) || disk[3] <= 7)
        && Header(disk, Root(disk)) && L(disk, Root(disk), 508) == 1;

    private static bool Signed(byte[] disk) => disk[0] == 'D' && disk[1] == 'O' && disk[2] == 'S';

    // FFS (data blocks all data) or OFS: the boot block's flag, or, with no "DOS" there, what a file's
    // first data block is: OFS's begins with an 8 and its file's header's number
    private static bool Ffs(byte[] disk)
    {
        if (Signed(disk)) return (disk[3] & 1) != 0;
        for (var block = 2; block < disk.Length / Block; block++)
        {
            if (L(disk, block, 0) != 2 || L(disk, block, 508) != -3 || L(disk, block, 324) <= 0 || !Header(disk, block)) continue;
            var first = L(disk, block, 308);
            if (first < 2 || (first + 1) * Block > disk.Length) continue;
            return !(L(disk, first, 0) == 8 && L(disk, first, 4) == block);
        }
        return false;
    }

    // A header block (a root, a folder's, a file's, a list): its kind, its sum, its own number
    private static bool Header(byte[] disk, int block)
    {
        if (block < 2 || (block + 1) * Block > disk.Length) return false;
        var kind = L(disk, block, 0);
        if (kind != 2 && kind != 16) return false;
        if (kind == 2 && L(disk, block, 4) != block && L(disk, block, 508) != 1) return false;
        uint sum = 0;
        for (var i = 0; i < Block; i += 4) sum += (uint)L(disk, block, i);
        return sum == 0;
    }

    /// <summary>The disk's name (its root's).</summary>
    public static string Name(byte[] disk) => BcplName(disk, Root(disk));

    /// <summary>The files and folders on the disk, each folder before what is in it.</summary>
    /// <exception cref="InvalidDataException">Not an AmigaDOS disk, or damaged.</exception>
    public static List<PackedFile> Files(byte[] disk)
    {
        if (!IsDos(disk)) throw new InvalidDataException("not an AmigaDOS disk (it boots its own way)");
        var ffs = Ffs(disk);
        var files = new List<PackedFile>();
        var seen = new HashSet<int>();
        Folder(disk, Root(disk), "", ffs, files, seen, 0);
        return files;
    }

    private static int Root(byte[] disk) => disk.Length / Block / 2;

    private static void Folder(byte[] disk, int block, string path, bool ffs, List<PackedFile> files, HashSet<int> seen, int depth)
    {
        if (depth > 32) throw new InvalidDataException("the disk is damaged (folders in a circle)");
        var entries = new List<(string Name, int Block)>();
        for (var slot = 0; slot < 72; slot++)
        {
            var next = L(disk, block, 24 + slot * 4);
            while (next != 0 && Header(disk, next) && seen.Add(next))  // (a chain that goes wrong: no more of it)
            {
                entries.Add((BcplName(disk, next), next));
                next = L(disk, next, 496);
            }
        }
        foreach (var (name, entry) in entries.OrderBy(e => e.Name, StringComparer.OrdinalIgnoreCase))
        {
            var kind = L(disk, entry, 508);
            var full = path + name;
            var time = Time(disk, entry);
            if (kind == 2)                                      // a folder
            {
                files.Add(new PackedFile(full, 0, time, 0, () => [], IsFolder: true));
                Folder(disk, entry, full + "/", ffs, files, seen, depth + 1);
            }
            else if (kind == -3)                                // a file
            {
                var size = L(disk, entry, 324);
                files.Add(new PackedFile(full, size, time, size, () => Data(disk, entry, size, ffs)));
            }
            // (links, soft and hard, are left out)
        }
    }

    // A file's bytes: its data blocks, from its header's list and its extension blocks'
    private static byte[] Data(byte[] disk, int header, int size, bool ffs)
    {
        var data = new byte[size];
        var at = 0;
        var list = header;
        var lists = 0;
        while (at < size && list != 0)
        {
            if (++lists > 2000) throw new InvalidDataException("the disk is damaged (a file)");
            var count = Math.Min(72, L(disk, list, 8));
            for (var k = 0; k < count && at < size; k++)
            {
                var block = L(disk, list, 308 - k * 4);
                if (block < 2 || (block + 1) * Block > disk.Length) throw new InvalidDataException("the disk is damaged (a file's block)");
                int from = block * Block, n;
                if (ffs) n = Math.Min(Block, size - at);
                else
                {
                    n = Math.Min(Math.Min(L(disk, block, 12), Block - 24), size - at);
                    from += 24;
                }
                disk.AsSpan(from, n).CopyTo(data.AsSpan(at));
                at += n;
            }
            list = L(disk, list, 504);
            if (list != 0 && !Header(disk, list)) throw new InvalidDataException("the disk is damaged (a file's list)");
        }
        if (at < size) throw new InvalidDataException("the disk is damaged (a file cut short)");
        return data;
    }

    private static string BcplName(byte[] disk, int block)
    {
        var at = block * Block + 432;
        var length = Math.Min((int)disk[at], 30);
        return Encoding.Latin1.GetString(disk, at + 1, length).Replace('/', '_');
    }

    private static DateTime Time(byte[] disk, int block)
    {
        var days = L(disk, block, 420);
        var minutes = L(disk, block, 424);
        var ticks = L(disk, block, 428);
        if (days is < 0 or > 60000 || minutes is < 0 or >= 1440) return default;
        return new DateTime(1978, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddDays(days).AddMinutes(minutes).AddSeconds(Math.Clamp(ticks, 0, 2999) / 50);
    }

    // A long, big-endian, at a place in a block
    private static int L(byte[] disk, int block, int at)
    {
        var p = block * Block + at;
        return disk[p] << 24 | disk[p + 1] << 16 | disk[p + 2] << 8 | disk[p + 3];
    }
}
