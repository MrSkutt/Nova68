using System.Buffers.Binary;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace Nova68.Archives;

/// <summary>
/// A hard disk's image, as the emulators keep them: the Amiga's hardfile (UAE's .hdf) and the Atari's and the PC's
/// (Hatari's .img or .hd), plain or in a VHD. Read where its files are, not whole: such a file is often a gigabyte.
/// The Amiga's: either one partition as it is ("DOS" and a flag first), or a whole disk with its Rigid Disk Block
/// ("RDSK", in the first 16 blocks), whose list of partitions ("PART") gives each one's name, geometry and file
/// system. AmigaDOS's own are read (OFS and FFS, also international and with a directory cache; not the ones
/// with long names, and not PFS or SFS): the root block in the middle of the partition, each folder's entries
/// hashed into chains, a file's header listing its data blocks, as on a floppy (<see cref="Adf"/>) but for any
/// size of partition and block.
/// The Atari's and the PC's: a root sector with the partitions in it. The PC's (an MBR: 55 AA last, four entries
/// of 16 bytes from 446, a logical one's chain behind an "extended" entry), which Hatari's own tool makes and
/// the drivers of later years too; or Atari's AHDI (four entries of 12 bytes from 454: a flag, "GEM", "BGM" or
/// "XGM" for a chain of more, the start and the size). A disk with both is read by the PC's. With neither, a disk
/// that is one partition from its first sector. Each partition is FAT: 12, 16 (TOS's own on a hard disk) or 32,
/// with sectors of any size; long names (VFAT) are read where they are.
/// A disk with more than one partition that can be read shows each as a folder: the Amiga's by its volume's
/// name, the others C, D, E …
/// </summary>
public static class HardDisk
{
    /// <summary>The endings a hard disk's image may have.</summary>
    public static bool Known(string ext) => ext is ".hdf" or ".hda" or ".img" or ".ima" or ".hd" or ".vhd";

    /// <summary>The files and folders of the disk's partitions; null if it is not a disk this reads.</summary>
    /// <exception cref="InvalidDataException">A disk, but damaged.</exception>
    public static List<PackedFile>? Files(string fullPath) => Disk.Open(fullPath) is { } disk ? Files(disk) : null;

    /// <summary>A disk's bytes read where they are asked for.</summary>
    public delegate void ReadAt(long at, Span<byte> to);

    /// <summary>
    /// The files and folders of a disk that is read where it is asked for (a real disk, a track at a time): to
    /// list them only what tells of them is read, and a file's own bytes when its <see cref="PackedFile.Bytes"/>
    /// are asked for. Null if it is not a disk this reads.
    /// </summary>
    public static List<PackedFile>? Files(long length, ReadAt read, Ahead? ahead = null) => length < 512 ? null : Files(new Asked(length, read, ahead));

    /// <summary>
    /// Told before they are read: the places, each of <paramref name="count"/> bytes, that will be asked for
    /// next, in no order. What is slow to fetch one at a time (a real disk's tracks: the heads go to each) can
    /// be fetched in one go, in the order that suits it.
    /// </summary>
    public delegate void Ahead(IReadOnlyList<long> at, int count);

    private sealed class Asked(long length, ReadAt read, Ahead? ahead) : Disk
    {
        public override long Length => length;
        protected override void ReadAt(long at, Span<byte> to) => read(at, to);
        public override void Want(IReadOnlyList<long> at, int count)
        {
            if (ahead is not null && at.Count > 0) ahead(at, count);
        }
    }

    private static List<PackedFile>? Files(Disk disk)
    {
        var volumes = new List<(string Name, List<PackedFile> Files)>();
        foreach (var (name, files) in Amiga(disk)) volumes.Add((name, files));
        if (volumes.Count == 0)
        {
            var letter = 'C';
            foreach (var part in FatPartitions(disk))
                if (FatVolume.Open(part.Part, part.Kind) is { } fat) volumes.Add(((letter++).ToString(), fat.Files()));
        }
        if (volumes.Count == 0) return null;
        if (volumes.Count == 1) return volumes[0].Files;
        var all = new List<PackedFile>();
        var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var (name, files) in volumes)
        {
            var folder = name;
            for (var n = 2; !names.Add(folder); n++) folder = $"{name} {n}";
            all.Add(new PackedFile(folder, 0, default, 0, () => [], IsFolder: true));
            foreach (var f in files) all.Add(f with { Path = folder + "/" + f.Path });
        }
        return all;
    }

    // ── The image's bytes ───────────────────────────────────────────────────────────────────────────────

    internal abstract class Disk
    {
        public abstract long Length { get; }
        protected abstract void ReadAt(long at, Span<byte> to);

        public void Read(long at, Span<byte> to)
        {
            if (at < 0 || at + to.Length > Length) throw new InvalidDataException("the disk is damaged (read past its end)");
            ReadAt(at, to);
        }

        public byte[] Bytes(long at, int count)
        {
            var b = new byte[count];
            Read(at, b);
            return b;
        }

        /// <summary>These places, each of so many bytes, are read next (see <see cref="Ahead"/>). An image's file: nothing to do.</summary>
        public virtual void Want(IReadOnlyList<long> at, int count) { }

        public Disk Part(long at, long length) => new Slice(this, at, Math.Max(0, Math.Min(length, Length - at)));

        /// <summary>The image at a path: its sectors as they are, or those a VHD holds. Null if it has none.</summary>
        public static Disk? Open(string path)
        {
            Disk disk = new FileDisk(path);
            if (disk.Length < 512) return null;
            var foot = disk.Bytes(disk.Length - 512, 512);
            if (!foot.AsSpan(0, 8).SequenceEqual("conectix"u8)) return disk;
            switch (BinaryPrimitives.ReadUInt32BigEndian(foot.AsSpan(60)))
            {
                case 2: return disk.Part(0, disk.Length - 512);         // a fixed one: the disk, then this
                case 3: return new GrowingVhd(disk, foot);
                default: return null;                                   // (one that differs from another: not read)
            }
        }

        private sealed class Slice(Disk whole, long from, long length) : Disk
        {
            public override long Length => length;
            protected override void ReadAt(long at, Span<byte> to) => whole.Read(from + at, to);
            public override void Want(IReadOnlyList<long> at, int count) =>
                whole.Want([.. at.Where(a => a >= 0 && a + count <= length).Select(a => from + a)], count);
        }
    }

    // The file, read where it is asked for: with what follows too, since what is read next is mostly that
    private sealed class FileDisk : Disk
    {
        private readonly SafeFileHandle _file;
        private readonly byte[] _ahead = new byte[1 << 18];
        private long _aheadAt = -1;
        private int _aheadCount;

        public FileDisk(string path)
        {
            _file = File.OpenHandle(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            Length = RandomAccess.GetLength(_file);
        }

        public override long Length { get; }

        protected override void ReadAt(long at, Span<byte> to)
        {
            lock (_ahead)
            {
                while (to.Length > 0)
                {
                    if (to.Length >= _ahead.Length)                 // (a large piece: straight from the file)
                    {
                        var n = RandomAccess.Read(_file, to, at);
                        if (n <= 0) throw new InvalidDataException("the disk is damaged (cut short)");
                        at += n;
                        to = to[n..];
                        continue;
                    }
                    if (_aheadAt < 0 || at < _aheadAt || at >= _aheadAt + _aheadCount)
                    {
                        _aheadAt = at;
                        _aheadCount = RandomAccess.Read(_file, _ahead, at);
                        if (_aheadCount <= 0) throw new InvalidDataException("the disk is damaged (cut short)");
                    }
                    var count = (int)Math.Min(to.Length, _aheadAt + _aheadCount - at);
                    _ahead.AsSpan((int)(at - _aheadAt), count).CopyTo(to);
                    at += count;
                    to = to[count..];
                }
            }
        }
    }

    // A VHD that grows as it is written: its foot's copy first, then a header ("cxsparse") that tells where the
    // table of blocks is; a block's entry is the sector its bitmap is at (the block's sectors follow that), or
    // all ones for a block never written: zeros
    private sealed class GrowingVhd : Disk
    {
        private readonly Disk _file;
        private readonly uint[] _table;
        private readonly long _block;
        private readonly int _bitmap;

        public GrowingVhd(Disk file, byte[] foot)
        {
            _file = file;
            Length = (long)BinaryPrimitives.ReadUInt64BigEndian(foot.AsSpan(48));
            var headerAt = (long)BinaryPrimitives.ReadUInt64BigEndian(foot.AsSpan(16));
            var header = file.Bytes(headerAt, 1024);
            if (!header.AsSpan(0, 8).SequenceEqual("cxsparse"u8)) throw new InvalidDataException("the disk is damaged (a VHD's header)");
            var tableAt = (long)BinaryPrimitives.ReadUInt64BigEndian(header.AsSpan(16));
            var entries = BinaryPrimitives.ReadUInt32BigEndian(header.AsSpan(28));
            _block = BinaryPrimitives.ReadUInt32BigEndian(header.AsSpan(32));
            if (_block < 512 || entries > 1 << 22 || Length < 0) throw new InvalidDataException("the disk is damaged (a VHD's header)");
            _bitmap = (int)((_block / 512 / 8 + 511) / 512 * 512);
            var table = file.Bytes(tableAt, (int)entries * 4);
            _table = new uint[entries];
            for (var i = 0; i < _table.Length; i++) _table[i] = BinaryPrimitives.ReadUInt32BigEndian(table.AsSpan(i * 4));
        }

        public override long Length { get; }

        protected override void ReadAt(long at, Span<byte> to)
        {
            while (to.Length > 0)
            {
                var block = at / _block;
                var inBlock = at % _block;
                var count = (int)Math.Min(to.Length, _block - inBlock);
                if (block >= _table.Length || _table[block] == 0xFFFFFFFF) to[..count].Clear();
                else _file.Read(_table[block] * 512L + _bitmap + inBlock, to[..count]);
                at += count;
                to = to[count..];
            }
        }
    }

    // ── The Amiga's ─────────────────────────────────────────────────────────────────────────────────────

    // The volumes AmigaDOS's own file systems are on: the hardfile's one, or each of a Rigid Disk Block's
    private static IEnumerable<(string Name, List<PackedFile> Files)> Amiga(Disk disk)
    {
        var first = disk.Bytes(0, (int)Math.Min(16 * 512, disk.Length));
        for (var block = 0; block * 512 + 512 <= first.Length; block++)
        {
            var rdsk = first.AsSpan(block * 512, 512);
            if (!rdsk[..4].SequenceEqual("RDSK"u8)) continue;
            long sector = BinaryPrimitives.ReadUInt32BigEndian(rdsk[16..]);
            if (sector is < 512 or > 32768) yield break;
            var next = BinaryPrimitives.ReadInt32BigEndian(rdsk[28..]);
            var found = new List<(string, List<PackedFile>)>();
            for (var n = 0; n < 32 && next > 0 && (next + 1) * sector <= disk.Length; n++)
            {
                var part = disk.Bytes(next * sector, 512);
                if (!part.AsSpan(0, 4).SequenceEqual("PART"u8)) break;
                next = BinaryPrimitives.ReadInt32BigEndian(part.AsSpan(16));
                var drive = Encoding.Latin1.GetString(part, 37, Math.Min((int)part[36], 30));
                uint Env(int i) => BinaryPrimitives.ReadUInt32BigEndian(part.AsSpan(128 + i * 4));
                long own = Env(1) * 4L, surfaces = Env(3), perBlock = Math.Max(1, Env(4)), perTrack = Env(5);
                long reserved = Env(6), spare = Env(7), low = Env(9), high = Env(10);
                if (own is < 512 or > 32768 || surfaces == 0 || perTrack == 0 || high < low || perBlock > 64) continue;
                var cylinder = surfaces * perTrack * own;
                var slice = disk.Part(low * cylinder, (high - low + 1) * cylinder);
                var blockSize = (int)(own * perBlock);
                var type = part.AsSpan(192, 4).ToArray();
                if (AmigaVolume.Open(slice, blockSize, (int)reserved, slice.Length / blockSize - spare, type) is { } volume)
                    found.Add((volume.Name is { Length: > 0 } name ? name : drive, volume.Files()));
            }
            foreach (var f in found) yield return f;
            yield break;
        }
        if (first.Length >= 4 && first.AsSpan(0, 3).SequenceEqual("DOS"u8)
            && AmigaVolume.Open(disk, 512, 2, disk.Length / 512, first[..4]) is { } whole)
            yield return (whole.Name, whole.Files());
    }

    // An AmigaDOS volume: blocks of any size, the first of them reserved (the boot blocks), the root in the middle
    private sealed class AmigaVolume
    {
        private readonly Disk _disk;
        private readonly int _size;                             // a block's bytes
        private readonly long _blocks;
        private readonly int _root;
        private readonly bool _ffs;
        private readonly Dictionary<int, byte[]> _kept = [];

        private AmigaVolume(Disk disk, int size, long blocks, int root, bool ffs) =>
            (_disk, _size, _blocks, _root, _ffs) = (disk, size, blocks, root, ffs);

        // The volume, if its file system is one read here (by the partition's own first block where that says
        // "DOS", else by what its table says) and its root block is a root
        public static AmigaVolume? Open(Disk disk, int size, int reserved, long blocks, byte[] type)
        {
            if (blocks < 8 || blocks > int.MaxValue || blocks * size > disk.Length || reserved < 0 || reserved >= blocks) return null;
            var boot = disk.Bytes(0, 4);
            if (boot.AsSpan(0, 3).SequenceEqual("DOS"u8)) type = boot;
            if (!type.AsSpan(0, 3).SequenceEqual("DOS"u8) || type[3] > 5) return null;
            var volume = new AmigaVolume(disk, size, blocks, (int)((reserved + blocks - 1) / 2), (type[3] & 1) != 0);
            return volume.Header(volume._root) && volume.L(volume._root, size - 4) == 1 ? volume : null;
        }

        public string Name => BcplName(_root);

        // What a header block says of a file or a folder, and what is in the folder
        private sealed record Entry(string Name, int Block, int Kind, int Size, DateTime Time)
        {
            public List<Entry>? Inside;
        }

        /// <summary>
        /// The volume's files and folders. Its tree is read a wave at a time: a folder's header tells where its
        /// hash chains begin, each entry's header where its chain goes on, so at any time a whole set of blocks
        /// is known to be needed. They are asked for together (<see cref="Disk.Want"/>), for a real drive to
        /// fetch in one sweep of its heads, not one by one in the order the chains happen to give.
        /// </summary>
        public List<PackedFile> Files()
        {
            var top = new List<Entry>();
            var seen = new HashSet<int>();
            var wave = new List<(int Block, List<Entry> Into, int Depth)>();
            var slots = _size / 4 - 56;
            void Table(int folder, List<Entry> into, int depth)
            {
                for (var slot = 0; slot < slots; slot++)
                    if (L(folder, 24 + slot * 4) is var first && first != 0) wave.Add((first, into, depth));
            }
            Table(_root, top, 0);
            while (wave.Count > 0)
            {
                var now = wave;
                wave = [];
                _disk.Want([.. now.Select(w => w.Block).Where(b => b >= 1 && b < _blocks).Distinct().Select(b => (long)b * _size)], _size);
                foreach (var (block, into, depth) in now)
                {
                    if (!Header(block) || !seen.Add(block)) continue;   // (a chain that goes wrong: no more of it)
                    var kind = L(block, _size - 4);
                    var entry = new Entry(BcplName(block), block, kind, kind == -3 ? L(block, _size - 188) : 0, Time(block));
                    into.Add(entry);
                    if (L(block, _size - 16) is var next && next != 0) wave.Add((next, into, depth));
                    if (kind != 2) continue;
                    if (depth >= 48) throw new InvalidDataException("the disk is damaged (folders in a circle)");
                    Table(block, entry.Inside = [], depth + 1);
                }
            }
            var files = new List<PackedFile>();
            List(top, "", files);
            _kept.Clear();
            return files;
        }

        // A folder's entries by name, each folder followed by what is in it
        private void List(List<Entry> entries, string path, List<PackedFile> files)
        {
            var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var e in entries.OrderBy(e => e.Name, StringComparer.OrdinalIgnoreCase))
            {
                if (e.Name.Length == 0 || !names.Add(e.Name)) continue;
                var full = path + e.Name;
                if (e.Kind == 2)                                        // a folder
                {
                    files.Add(new PackedFile(full, 0, e.Time, 0, () => [], IsFolder: true));
                    List(e.Inside!, full + "/", files);
                }
                else if (e is { Kind: -3, Size: >= 0 })                 // a file
                    files.Add(new PackedFile(full, e.Size, e.Time, e.Size, () => Data(e.Block, e.Size)));
                // (links, soft and hard, are left out)
            }
        }

        private byte[] Block(int block)
        {
            if (_kept.TryGetValue(block, out var b)) return b;
            if (_kept.Count > 2048) _kept.Clear();
            return _kept[block] = _disk.Bytes((long)block * _size, _size);
        }

        private int L(int block, int at) => BinaryPrimitives.ReadInt32BigEndian(Block(block).AsSpan(at));

        // A header block (a root, a folder's, a file's, a list): its kind and its sum
        private bool Header(int block)
        {
            if (block < 1 || block >= _blocks) return false;
            var b = Block(block);
            var kind = BinaryPrimitives.ReadInt32BigEndian(b);
            if (kind != 2 && kind != 16) return false;
            uint sum = 0;
            for (var i = 0; i < _size; i += 4) sum += BinaryPrimitives.ReadUInt32BigEndian(b.AsSpan(i));
            return sum == 0;
        }

        // A file's bytes: its data blocks, from its header's list and its extension blocks'
        private byte[] Data(int header, int size)
        {
            var data = new byte[size];
            var at = 0;
            var list = header;
            var lists = 0;
            var most = _size / 4 - 56;
            while (at < size && list != 0)
            {
                if (++lists > 1 << 20) throw new InvalidDataException("the disk is damaged (a file)");
                var head = _disk.Bytes((long)list * _size, _size);
                var count = Math.Min(most, BinaryPrimitives.ReadInt32BigEndian(head.AsSpan(8)));
                var ahead = new List<long>();                   // this list's blocks, and the list after it: read next
                for (var k = 0; k < count; k++)
                    if (BinaryPrimitives.ReadInt32BigEndian(head.AsSpan(_size - 204 - k * 4)) is var b && b >= 1 && b < _blocks) ahead.Add((long)b * _size);
                if (BinaryPrimitives.ReadInt32BigEndian(head.AsSpan(_size - 8)) is var after && after >= 1 && after < _blocks) ahead.Add((long)after * _size);
                _disk.Want(ahead, _size);
                for (var k = 0; k < count && at < size; k++)
                {
                    var block = BinaryPrimitives.ReadInt32BigEndian(head.AsSpan(_size - 204 - k * 4));
                    if (block < 1 || block >= _blocks) throw new InvalidDataException("the disk is damaged (a file's block)");
                    var from = (long)block * _size;
                    int n;
                    if (_ffs) n = Math.Min(_size, size - at);
                    else
                    {
                        Span<byte> own = stackalloc byte[24];
                        _disk.Read(from, own);
                        n = Math.Min(Math.Min(BinaryPrimitives.ReadInt32BigEndian(own[12..]), _size - 24), size - at);
                        if (n <= 0) throw new InvalidDataException("the disk is damaged (a file's block)");
                        from += 24;
                    }
                    _disk.Read(from, data.AsSpan(at, n));
                    at += n;
                }
                list = BinaryPrimitives.ReadInt32BigEndian(head.AsSpan(_size - 8));
                if (list != 0 && (list < 1 || list >= _blocks)) throw new InvalidDataException("the disk is damaged (a file's list)");
            }
            if (at < size) throw new InvalidDataException("the disk is damaged (a file cut short)");
            return data;
        }

        private string BcplName(int block)
        {
            var b = Block(block);
            var at = _size - 80;
            var length = Math.Min((int)b[at], 30);
            return Clean(Encoding.Latin1.GetString(b, at + 1, length));
        }

        private DateTime Time(int block)
        {
            int days = L(block, _size - 92), minutes = L(block, _size - 88), ticks = L(block, _size - 84);
            if (days is < 0 or > 60000 || minutes is < 0 or >= 1440) return default;
            return new DateTime(1978, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddDays(days).AddMinutes(minutes).AddSeconds(Math.Clamp(ticks, 0, 2999) / 50);
        }
    }

    // A name as a file's here: nothing that parts folders, no control letters
    private static string Clean(string name)
    {
        var letters = name.ToCharArray();
        for (var i = 0; i < letters.Length; i++)
            if (letters[i] is '/' or '\\' or ':' || letters[i] < ' ' || letters[i] == 0x7F) letters[i] = '_';
        var clean = new string(letters).Trim();
        return clean is "." or ".." ? "_" : clean;
    }

    // ── The Atari's and the PC's ────────────────────────────────────────────────────────────────────────

    private enum FatKind { Any, Fat12, Fat16, Fat32 }

    // The disk's FAT partitions: the PC's table's, else AHDI's, else the whole disk as one
    private static List<(Disk Part, FatKind Kind)> FatPartitions(Disk disk)
    {
        var found = new List<(Disk, FatKind)>();
        var root = disk.Bytes(0, 512);
        long sectors = disk.Length / 512;
        bool Fits(long start, long size) => start > 0 && size > 0 && start < sectors;

        if (root[510] == 0x55 && root[511] == 0xAA)
        {
            void Table(byte[] sector, long self, long firstExtended, int depth)
            {
                for (var i = 0; i < 4; i++)
                {
                    var e = sector.AsSpan(446 + i * 16, 16);
                    long start = BinaryPrimitives.ReadUInt32LittleEndian(e[8..]), size = BinaryPrimitives.ReadUInt32LittleEndian(e[12..]);
                    var kind = e[4] switch
                    {
                        0x01 => FatKind.Fat12,
                        0x04 or 0x06 or 0x0E => FatKind.Fat16,
                        0x0B or 0x0C => FatKind.Fat32,
                        _ => FatKind.Any,
                    };
                    if (e[4] is 0x05 or 0x0F or 0x85)                           // more of them, in a chain
                    {
                        var at = firstExtended + start;
                        if (depth > 64 || !Fits(at, size)) continue;
                        var inner = disk.Bytes(at * 512, 512);
                        if (inner[510] == 0x55 && inner[511] == 0xAA) Table(inner, at, firstExtended == 0 ? at : firstExtended, depth + 1);
                    }
                    else if (kind != FatKind.Any && Fits(self + start, size))
                        found.Add((disk.Part((self + start) * 512, size * 512), kind));
                }
            }
            Table(root, 0, 0, 0);
            found.RemoveAll(p => FatVolume.Open(p.Item1, p.Item2) is null);
        }
        if (found.Count == 0)
        {
            void Ahdi(byte[] sector, long self, long firstExtended, int depth)
            {
                for (var i = 0; i < 4; i++)
                {
                    var e = sector.AsSpan(454 + i * 12, 12);
                    if ((e[0] & 1) == 0) continue;
                    var id = Encoding.ASCII.GetString(e.Slice(1, 3));
                    long start = BinaryPrimitives.ReadUInt32BigEndian(e[4..]), size = BinaryPrimitives.ReadUInt32BigEndian(e[8..]);
                    if (id == "XGM")
                    {
                        var at = firstExtended + start;
                        if (depth > 64 || !Fits(at, size)) continue;
                        Ahdi(disk.Bytes(at * 512, 512), at, firstExtended == 0 ? at : firstExtended, depth + 1);
                    }
                    else if (id is "GEM" or "BGM" && Fits(self + start, size))
                        found.Add((disk.Part((self + start) * 512, size * 512), FatKind.Fat16));
                }
            }
            Ahdi(root, 0, 0, 0);
            found.RemoveAll(p => FatVolume.Open(p.Item1, p.Item2) is null);
        }
        if (found.Count == 0 && FatVolume.Open(disk, FatKind.Any) is not null) found.Add((disk, FatKind.Any));
        return found;
    }

    // A FAT volume: its boot sector's sizes, the FAT, the root's entries (FAT32: a chain as any folder's), the clusters
    private sealed class FatVolume
    {
        private readonly Disk _disk;
        private readonly FatKind _kind;
        private readonly byte[] _fat;
        private readonly long _data;                            // where cluster 2 is
        private readonly int _cluster;                          // a cluster's bytes
        private readonly long _clusters;
        private readonly long _rootAt;                          // FAT12 and 16: the root's entries …
        private readonly int _rootEntries;
        private readonly uint _rootCluster;                     // … FAT32: its first cluster

        private FatVolume(Disk disk, FatKind kind, byte[] fat, long data, int cluster, long clusters, long rootAt, int rootEntries, uint rootCluster) =>
            (_disk, _kind, _fat, _data, _cluster, _clusters, _rootAt, _rootEntries, _rootCluster) = (disk, kind, fat, data, cluster, clusters, rootAt, rootEntries, rootCluster);

        public static FatVolume? Open(Disk disk, FatKind kind)
        {
            if (disk.Length < 512 * 8) return null;
            var boot = disk.Bytes(0, 512);
            int sector = BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(11)), perCluster = boot[13];
            int reserved = BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(14)), fats = boot[16];
            int rootEntries = BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(17));
            long total = BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(19));
            long perFat = BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(22));
            if (sector is < 512 or > 16384 || (sector & (sector - 1)) != 0 || perCluster == 0 || (perCluster & (perCluster - 1)) != 0) return null;
            if (reserved == 0 || fats is < 1 or > 4) return null;
            if (total == 0) total = BinaryPrimitives.ReadUInt32LittleEndian(boot.AsSpan(32));
            uint rootCluster = 0;
            if (perFat == 0)                                    // FAT32: its sizes further on
            {
                if (kind is FatKind.Fat12 or FatKind.Fat16) return null;
                perFat = BinaryPrimitives.ReadUInt32LittleEndian(boot.AsSpan(36));
                rootCluster = BinaryPrimitives.ReadUInt32LittleEndian(boot.AsSpan(44));
                kind = FatKind.Fat32;
                if (perFat == 0 || rootCluster < 2 || rootEntries != 0) return null;
            }
            else if (kind == FatKind.Fat32 || rootEntries == 0 || rootEntries > 8192) return null;
            if (total == 0 || total * sector > disk.Length) total = disk.Length / sector;
            var rootAt = (reserved + fats * perFat) * sector;
            var data = rootAt + rootEntries * 32L;
            data = (data + sector - 1) / sector * sector;
            if (data >= disk.Length || perFat * sector > 1 << 28) return null;
            var clusterBytes = perCluster * sector;
            var clusters = (total * sector - data) / clusterBytes + 2;
            if (clusters < 3) return null;
            if (kind == FatKind.Any) kind = clusters < 4087 ? FatKind.Fat12 : FatKind.Fat16;
            var fat = disk.Bytes((long)reserved * sector, (int)(perFat * sector));
            // the FAT's first entry: the disk's kind (F0, or F8 and on), and ones after it
            if (fat[0] < 0xF0 && fat[0] != 0 || fat[1] != 0xFF) return null;
            return new FatVolume(disk, kind, fat, data, clusterBytes, clusters, rootAt, rootEntries, rootCluster);
        }

        public List<PackedFile> Files()
        {
            var files = new List<PackedFile>();
            var top = _kind == FatKind.Fat32 ? Chain(_rootCluster, -1) : _disk.Bytes(_rootAt, _rootEntries * 32);
            Folder(top, "", files, 0);
            return files;
        }

        private long Next(long cluster)
        {
            switch (_kind)
            {
                case FatKind.Fat12:
                {
                    var o = cluster * 3 / 2;
                    if (o + 1 >= _fat.Length) return -1;
                    var v = _fat[o] | _fat[o + 1] << 8;
                    v = (cluster & 1) == 0 ? v & 0xFFF : v >> 4;
                    return v >= 0xFF0 ? -1 : v;
                }
                case FatKind.Fat16:
                {
                    var o = cluster * 2;
                    if (o + 1 >= _fat.Length) return -1;
                    var v = _fat[o] | _fat[o + 1] << 8;
                    return v >= 0xFFF0 ? -1 : v;
                }
                default:
                {
                    var o = cluster * 4;
                    if (o + 3 >= _fat.Length) return -1;
                    var v = BinaryPrimitives.ReadUInt32LittleEndian(_fat.AsSpan((int)o)) & 0x0FFFFFFF;
                    return v >= 0x0FFFFFF0 ? -1 : v;
                }
            }
        }

        // A chain of clusters from the first, as bytes (as many as the size, or the whole chain)
        private byte[] Chain(long first, long size)
        {
            var count = 0L;
            for (var c = first; c >= 2 && c < _clusters; c = Next(c))
                if (++count > _clusters) throw new InvalidDataException("the disk is damaged (a chain in a circle)");
            var whole = count * _cluster;
            if (size >= 0 && whole < size) throw new InvalidDataException("the disk is damaged (a file cut short)");
            if (size < 0 && whole > 1 << 24) throw new InvalidDataException("the disk is damaged (a folder)");
            var bytes = new byte[size >= 0 ? size : whole];
            var at = 0L;
            for (var c = first; c >= 2 && c < _clusters && at < bytes.Length; c = Next(c))
            {
                var n = (int)Math.Min(_cluster, bytes.Length - at);
                _disk.Read(_data + (c - 2) * _cluster, bytes.AsSpan((int)at, n));
                at += n;
            }
            return bytes;
        }

        private void Folder(byte[] entries, string path, List<PackedFile> files, int depth)
        {
            if (depth > 32) throw new InvalidDataException("the disk is damaged (folders in a circle)");
            var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var longName = new StringBuilder();
            var longSum = -1;
            for (var at = 0; at + 32 <= entries.Length; at += 32)
            {
                var first = entries[at];
                if (first == 0) break;                              // (the end)
                var attributes = entries[at + 11];
                if (first == 0xE5) { longSum = -1; continue; }      // (deleted)
                if ((attributes & 0x3F) == 0x0F)                    // a long name's part: its last part first
                {
                    if ((first & 0x40) != 0) { longName.Clear(); longSum = entries[at + 13]; }
                    if (longSum != entries[at + 13]) { longSum = -1; continue; }
                    var part = new StringBuilder();
                    foreach (var o in (int[])[1, 3, 5, 7, 9, 14, 16, 18, 20, 22, 24, 28, 30])
                    {
                        var c = (char)(entries[at + o] | entries[at + o + 1] << 8);
                        if (c is '\0' or '\uFFFF') break;
                        part.Append(c);
                    }
                    longName.Insert(0, part);
                    continue;
                }
                var sum = 0;
                for (var k = 0; k < 11; k++) sum = ((sum & 1) << 7 | sum >> 1) + entries[at + k] & 0xFF;
                var given = longSum == sum && longName.Length > 0 ? longName.ToString() : null;
                longSum = -1;
                if ((attributes & 0x08) != 0) continue;             // (the volume's label)
                var sense = true;
                for (var k = 0; k < 11; k++) sense &= entries[at + k] >= 0x20;
                if (!sense) continue;                               // (not a name: left out)
                var name = Encoding.Latin1.GetString(entries, at, 8).TrimEnd();
                if (first == 0x05) name = "\u00E5" + name[1..];
                var ext = Encoding.Latin1.GetString(entries, at + 8, 3).TrimEnd();
                if (name is "." or ".." or "") continue;            // (itself, the one above it, none)
                var shown = Clean(given ?? (ext.Length > 0 ? name + "." + ext : name));
                if (shown.Length == 0 || !names.Add(shown)) continue;
                var full = path + shown;
                var time = AtariDisk.DosTime(entries[at + 24] | entries[at + 25] << 8, entries[at + 22] | entries[at + 23] << 8);
                long cluster = entries[at + 26] | entries[at + 27] << 8;
                if (_kind == FatKind.Fat32) cluster |= (long)(entries[at + 20] | entries[at + 21] << 8) << 16;
                long size = BinaryPrimitives.ReadUInt32LittleEndian(entries.AsSpan(at + 28));
                if ((attributes & 0x10) != 0)
                {
                    files.Add(new PackedFile(full, 0, time, 0, () => [], IsFolder: true));
                    if (cluster >= 2 && cluster < _clusters)
                    {
                        byte[] inner;
                        try { inner = Chain(cluster, -1); }
                        catch (InvalidDataException) { continue; }  // (a folder that cannot be read: the rest still)
                        Folder(inner, full + "/", files, depth + 1);
                    }
                }
                else
                {
                    if (size > int.MaxValue) continue;
                    files.Add(new PackedFile(full, size, time, size, () => size == 0 ? [] : Chain(cluster, size)));
                }
            }
        }
    }
}
