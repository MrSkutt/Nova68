namespace Nova68.Core;

/// <summary>
/// Empty disks: the image of a disk as its computer's own Format leaves it, with no files on it. A PC's of
/// 720 KB or 1.44 MB and an Atari ST's of 720 KB (FAT12), an Amiga's of 880 KB (the old file system, OFS, which
/// every Amiga reads, or the fast one, FFS). HOST_DISKNEW makes one as a file on the drive.
/// </summary>
public static class BlankDisks
{
    public const int Pc720 = 0, Pc1440 = 1, AtariSt720 = 2, AmigaOfs = 3, AmigaFfs = 4, Kinds = 5;

    /// <summary>What a file that holds such a disk ends with.</summary>
    public static string Ending(int kind) => kind switch { AmigaOfs or AmigaFfs => ".adf", AtariSt720 => ".st", _ => ".img" };

    /// <summary>The disk of that kind, empty, made at <paramref name="now"/> (its serial number and the Amiga's dates),
    /// the Amiga's by the name given (30 letters at most); null if there is no such kind.</summary>
    public static byte[]? Make(int kind, DateTime now, string name = "Empty") => kind switch
    {
        Pc720 => Fat(now, sectors: 1440, cluster: 2, root: 112, media: 0xF9, fat: 3, track: 9, atari: false),
        Pc1440 => Fat(now, sectors: 2880, cluster: 1, root: 224, media: 0xF0, fat: 9, track: 18, atari: false),
        AtariSt720 => Fat(now, sectors: 1440, cluster: 2, root: 112, media: 0xF9, fat: 5, track: 9, atari: true),
        AmigaOfs or AmigaFfs => Amiga(now, kind == AmigaFfs, name),
        _ => null,
    };

    // A FAT12 disk of two sides: the boot sector that tells how it is laid out, two copies of the table of clusters
    // (its first two entries the kind of disk and an end mark), an empty root folder. A PC's is as DOS 4 and later
    // wrote it (a serial number, a name, "FAT12"); an Atari's as TOS 1.04 and later did (three bytes a PC takes for a
    // jump, a serial number of three bytes, a table of five sectors), which a PC reads too
    private static byte[] Fat(DateTime now, int sectors, int cluster, int root, int media, int fat, int track, bool atari)
    {
        var d = new byte[sectors * 512];
        void W16(int at, int v) { d[at] = (byte)v; d[at + 1] = (byte)(v >> 8); }
        var serial = unchecked((uint)((ulong)(now.Ticks / TimeSpan.TicksPerSecond) * 2654435761UL >> 8));
        if (atari)
        {
            (d[0], d[1], d[2]) = (0xE9, 0x00, 0x4E);
            "NNNNN"u8.CopyTo(d.AsSpan(3));
            (d[8], d[9], d[10]) = ((byte)serial, (byte)(serial >> 8), (byte)(serial >> 16));
        }
        else
        {
            (d[0], d[1], d[2]) = (0xEB, 0x3C, 0x90);
            "NOVA68  "u8.CopyTo(d.AsSpan(3));
        }
        W16(11, 512);
        d[13] = (byte)cluster;
        W16(14, 1);                                             // (the boot sector itself, before the tables)
        d[16] = 2;
        W16(17, root);
        W16(19, sectors);
        d[21] = (byte)media;
        W16(22, fat);
        W16(24, track);
        W16(26, 2);
        if (!atari)
        {
            d[38] = 0x29;                                       // (a serial number, a name and the file system's follow)
            (d[39], d[40], d[41], d[42]) = ((byte)serial, (byte)(serial >> 8), (byte)(serial >> 16), (byte)(serial >> 24));
            "NO NAME    FAT12   "u8.CopyTo(d.AsSpan(43));
            (d[62], d[63], d[64], d[65]) = (0xCD, 0x18, 0xEB, 0xFE);    // started from: the PC is told there is nothing to start (INT 18h)
        }
        (d[510], d[511]) = (0x55, 0xAA);
        if (atari)
        {
            // (an Atari starts a disk whose boot sector's words add up to $1234: this one must not)
            var sum = 0;
            for (var i = 0; i < 512; i += 2) sum += d[i] << 8 | d[i + 1];
            if ((sum & 0xFFFF) == 0x1234) d[8] ^= 1;
        }
        for (var copy = 0; copy < 2; copy++)
        {
            var at = (1 + copy * fat) * 512;
            (d[at], d[at + 1], d[at + 2]) = ((byte)media, 0xFF, 0xFF);
        }
        return d;
    }

    // An Amiga's disk of 880 KB: 1760 blocks. The first two are for starting from it (only the file system's name:
    // it is not started from); block 880 in the middle is the root folder (no files in its 72 chains, the disk's
    // name and dates), and 881 the map of free blocks: a bit a block from block 2 on, set where it is free
    private static byte[] Amiga(DateTime now, bool fast, string name)
    {
        const int Blocks = 1760, Root = Blocks / 2, Map = Root + 1;
        var d = new byte[Blocks * 512];
        void L(int block, int at, uint v) { var p = block * 512 + at; (d[p], d[p + 1], d[p + 2], d[p + 3]) = ((byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v); }
        uint G(int block, int at) { var p = block * 512 + at; return (uint)(d[p] << 24 | d[p + 1] << 16 | d[p + 2] << 8 | d[p + 3]); }
        void Sum(int block, int at)                             // (a block's longs add up to 0)
        {
            L(block, at, 0);
            uint sum = 0;
            for (var i = 0; i < 512; i += 4) sum += G(block, i);
            L(block, at, 0 - sum);
        }
        "DOS"u8.CopyTo(d);
        d[3] = (byte)(fast ? 1 : 0);

        var since = now - new DateTime(1978, 1, 1);             // its dates: days since 1978, minutes, fiftieths of a second
        if (since < TimeSpan.Zero) since = TimeSpan.Zero;
        uint days = (uint)since.Days, minutes = (uint)(since.Hours * 60 + since.Minutes), ticks = (uint)(since.Seconds * 50 + since.Milliseconds / 20);
        L(Root, 0, 2);                                          // a header block …
        L(Root, 12, 72);                                        // … of 72 chains of names
        L(Root, 312, 0xFFFF_FFFF);                              // its map of free blocks is right
        L(Root, 316, Map);
        foreach (var at in new[] { 420, 472, 484 }) { L(Root, at, days); L(Root, at + 4, minutes); L(Root, at + 8, ticks); }   // changed, the disk changed, made
        var letters = System.Text.Encoding.Latin1.GetBytes(name.Length == 0 ? "Empty" : name.Length > 30 ? name[..30] : name);
        d[Root * 512 + 432] = (byte)letters.Length;
        letters.CopyTo(d, Root * 512 + 433);
        L(Root, 508, 1);                                        // … the root's
        Sum(Root, 20);

        for (var block = 2; block < Blocks; block++)
            if (block != Root && block != Map)
            {
                var bit = block - 2;
                d[Map * 512 + 4 + bit / 32 * 4 + 3 - bit % 32 / 8] |= (byte)(1 << bit % 8);
            }
        Sum(Map, 0);
        return d;
    }
}
