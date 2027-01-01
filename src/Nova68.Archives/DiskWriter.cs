using System.Buffers.Binary;
using System.Text;
using Nova68.Core;

namespace Nova68.Archives;

/// <summary>
/// A disk's image written from the folder it was unpacked to (a disk in NovaOS's drive A: its files copied to,
/// changed and removed there as in any folder). The image is laid out anew: its boot sector (an Amiga's boot
/// block) kept as it was, so a disk that starts still does, and its files written one after another. Written:
/// a PC's and an Atari ST's disk with FAT12 on it (.img, .ima, .st; a PC's with long names beside the short
/// ones), an Amiga's of 880 KB or 1.76 MB with the old or the fast file system (.adf; not one with a directory
/// cache). Nothing is written unless the folder holds something else than the image does, and what has been
/// laid out is read back and compared with the folder before the image is replaced.
/// </summary>
public static class DiskWriter
{
    /// <summary>What <see cref="Save"/> answers: the folder holds what the image does (or has been written to
    /// it); it has been changed and can be written; changed, but the image is not of a kind that is written;
    /// changed, and more than the disk holds.</summary>
    public const int Same = 0, Changed = 1, NotWritten = 2, Full = 3;

    private sealed record Item(string Path, bool IsFolder, string Full, long Size, DateTime Time);

    private sealed class Node(string name, Item? item)
    {
        public readonly string Name = name;
        public readonly Item? Item = item;
        public readonly List<Node> Children = [];
        public bool IsFolder => Item is null || Item.IsFolder;
        public string Short = "";                               // FAT: its 11 letters, and its long name's entries
        public int Long;
        public int Slots;                                       // a folder's entries, in all
    }

    private readonly record struct Built(bool Known, byte[]? Image, long Needed, long Room)
    {
        public static readonly Built Unknown = new(false, null, 0, 0);
    }

    /// <summary>The folder compared with the image it was unpacked from, and with <paramref name="write"/> the
    /// image written from it if they differ. <paramref name="needed"/> and <paramref name="room"/>: the bytes
    /// what is in the folder takes on the disk, and the bytes the disk has for files.</summary>
    public static int Save(IArchives archives, string imagePath, string folder, bool write, out long needed, out long room)
    {
        needed = room = 0;
        var temp = Directory.CreateTempSubdirectory("nova68-disk").FullName;
        try
        {
            // What the image unpacks to, unpacked again: compared as folders, so that whatever the unpacking
            // does with a name is the same on both sides
            var listed = archives.List(imagePath);
            if (listed is null) return NotWritten;
            archives.Extract(imagePath, temp, null, true);
            List<Item> was = Tree(temp), now = Tree(folder);
            if (SameTrees(was, now)) return Same;

            if (listed.Count(e => !e.IsFolder) != was.Count(i => !i.IsFolder)) return NotWritten;   // (files the unpacking left out)
            var order = new Dictionary<string, int>(StringComparer.Ordinal);
            foreach (var e in listed) order.TryAdd(e.Path.TrimEnd('/'), order.Count);
            var image = File.ReadAllBytes(imagePath);
            var ending = Path.GetExtension(imagePath).ToLowerInvariant();
            var root = Nodes(now, order);
            var built = ending switch
            {
                ".adf" => Amiga(image, root),
                ".st" => Fat(image, root, longNames: false, was.Count > 0),
                ".img" or ".ima" => Fat(image, root, longNames: true, was.Count > 0),
                _ => Built.Unknown,
            };
            if (!built.Known) return NotWritten;
            (needed, room) = (built.Needed, built.Room);
            if (built.Image is null) return Full;
            if (!write) return Changed;

            // Read back before the image is replaced: the same files, byte for byte
            var trial = Path.Combine(temp, ".trial" + ending);
            File.WriteAllBytes(trial, built.Image);
            var back = Path.Combine(temp, ".back");
            if (archives.List(trial) is null) throw new InvalidDataException("the disk laid out is not read back");
            archives.Extract(trial, back, null, true);
            if (!SameFiles(Tree(back), now)) throw new InvalidDataException("the disk laid out is not read back as the folder is");
            SafeFile.WriteAllBytes(imagePath, built.Image);
            return Same;
        }
        finally { try { Directory.Delete(temp, true); } catch (IOException) { } }
    }

    // A folder's files and folders, each folder before what is in it, those whose names begin with a . left out
    // (the host's own notes, a Mac's), and links
    private static List<Item> Tree(string folder)
    {
        var list = new List<Item>();
        void Walk(string dir, string path)
        {
            foreach (var entry in new DirectoryInfo(dir).EnumerateFileSystemInfos().OrderBy(e => e.Name, StringComparer.Ordinal))
            {
                if (entry.Name.StartsWith('.') || entry.LinkTarget is not null) continue;
                if (entry is DirectoryInfo)
                {
                    list.Add(new Item(path + entry.Name, true, entry.FullName, 0, entry.LastWriteTime));
                    Walk(entry.FullName, path + entry.Name + "/");
                }
                else list.Add(new Item(path + entry.Name, false, entry.FullName, ((FileInfo)entry).Length, entry.LastWriteTime));
            }
        }
        if (Directory.Exists(folder)) Walk(folder, "");
        return list;
    }

    private static bool SameTrees(List<Item> a, List<Item> b)
    {
        if (a.Count != b.Count) return false;
        for (var i = 0; i < a.Count; i++)
        {
            if (a[i].Path != b[i].Path || a[i].IsFolder != b[i].IsFolder || a[i].Size != b[i].Size) return false;
            if (!a[i].IsFolder && !File.ReadAllBytes(a[i].Full).AsSpan().SequenceEqual(File.ReadAllBytes(b[i].Full))) return false;
        }
        return true;
    }

    // The same files whatever they are named (a name that a disk cannot hold is written as one it can): as many
    // folders, and each file's bytes there once
    private static bool SameFiles(List<Item> a, List<Item> b)
    {
        if (a.Count != b.Count || a.Count(i => i.IsFolder) != b.Count(i => i.IsFolder)) return false;
        static List<string> Sums(List<Item> items) =>
            [.. items.Where(i => !i.IsFolder).Select(i => Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(i.Full)))).Order(StringComparer.Ordinal)];
        return Sums(a).SequenceEqual(Sums(b));
    }

    // The folder as a tree; in each folder what the image had first, in its order, then what is new by name
    private static Node Nodes(List<Item> items, Dictionary<string, int> order)
    {
        var root = new Node("", null);
        var byPath = new Dictionary<string, Node>(StringComparer.Ordinal) { [""] = root };
        foreach (var item in items)
        {
            var cut = item.Path.LastIndexOf('/');
            var node = new Node(item.Path[(cut + 1)..], item);
            byPath[cut < 0 ? "" : item.Path[..cut]].Children.Add(node);
            if (item.IsFolder) byPath[item.Path] = node;
        }
        foreach (var node in byPath.Values)
        {
            var sorted = node.Children
                .OrderBy(c => order.TryGetValue(c.Item!.Path, out var at) ? at : int.MaxValue)
                .ThenBy(c => c.Name, StringComparer.OrdinalIgnoreCase).ThenBy(c => c.Name, StringComparer.Ordinal).ToList();
            node.Children.Clear();
            node.Children.AddRange(sorted);
        }
        return root;
    }

    // ── FAT12: a PC's disk, an Atari ST's ────────────────────────────────

    private static Built Fat(byte[] image, Node root, bool longNames, bool hadFiles)
    {
        if (image.Length < 512 * 16) return Built.Unknown;
        int W(int at) => image[at] | image[at + 1] << 8;
        int cluster = image[13], reserved = W(14), fats = image[16], rootEntries = W(17), total = W(19), media = image[21], fatSectors = W(22);
        if (W(11) != 512 || cluster is not (1 or 2) || reserved < 1 || fats is not (1 or 2) || rootEntries == 0 || rootEntries % 16 != 0
            || total == 0 || total * 512 > image.Length || fatSectors == 0) return Built.Unknown;
        int rootAt = reserved + fats * fatSectors, dataAt = rootAt + rootEntries / 16;
        if (dataAt >= total) return Built.Unknown;
        var clusters = Math.Min((total - dataAt) / cluster, fatSectors * 512 * 2 / 3 - 2);
        if (clusters < 1 || clusters >= 4085) return Built.Unknown;               // (more: not FAT12)
        var bytes = cluster * 512;

        // The disk's own name, if it has one, stays first in its root. A disk whose files are all deleted ones
        // (shown in a folder of their own) is not written
        byte[]? label = null;
        var live = 0;
        for (var at = rootAt * 512; at < dataAt * 512; at += 32)
        {
            if (image[at] == 0) break;
            if (image[at] == 0xE5 || (image[at + 11] & 0x3F) == 0x0F) continue;
            if ((image[at + 11] & 0x08) != 0) label ??= image[at..(at + 32)];
            else live++;
        }
        if (hadFiles && live == 0) return Built.Unknown;

        // Each folder's names, and how many entries and clusters it takes
        long needed = 0;
        void Prepare(Node dir, bool top)
        {
            var used = new HashSet<string>(StringComparer.Ordinal);
            dir.Slots = top ? (label is null ? 0 : 1) : 2;
            foreach (var child in dir.Children)
            {
                (child.Short, var exact) = ShortName(child.Name, used);
                child.Long = longNames && !exact ? (Math.Min(child.Name.Length, 255) + 12) / 13 : 0;
                dir.Slots += 1 + child.Long;
                if (child.IsFolder) Prepare(child, false);
                else needed += (child.Item!.Size + bytes - 1) / bytes;
            }
            if (!top) needed += Math.Max(1, (dir.Slots * 32 + bytes - 1) / bytes);
        }
        Prepare(root, true);
        if (root.Slots > rootEntries) needed = Math.Max(needed, clusters + 1);  // (more in its root than a root holds)
        if (needed > clusters) return new Built(true, null, needed * bytes, (long)clusters * bytes);

        var fat = new int[clusters + 2];
        fat[0] = 0xF00 | media;
        fat[1] = 0xFFF;
        var data = new byte[(total - dataAt) * 512];
        var next = 2;
        int Take(int count)
        {
            if (count == 0) return 0;
            var first = next;
            for (var i = 0; i < count; i++) fat[next + i] = i == count - 1 ? 0xFFF : next + i + 1;
            next += count;
            return first;
        }
        byte[] Entries(Node dir, int self, int parent, DateTime time)
        {
            var e = new byte[dir.Slots * 32];
            var at = 0;
            void Entry(string name, int attributes, int first, long size, DateTime t)
            {
                Encoding.Latin1.GetBytes(name, e.AsSpan(at, 11));
                e[at + 11] = (byte)attributes;
                t = t.Year < 1980 ? new DateTime(1980, 1, 1) : t.Year > 2107 ? new DateTime(2107, 12, 31) : t;
                BinaryPrimitives.WriteUInt16LittleEndian(e.AsSpan(at + 22), (ushort)(t.Hour << 11 | t.Minute << 5 | t.Second / 2));
                BinaryPrimitives.WriteUInt16LittleEndian(e.AsSpan(at + 24), (ushort)(t.Year - 1980 << 9 | t.Month << 5 | t.Day));
                BinaryPrimitives.WriteUInt16LittleEndian(e.AsSpan(at + 26), (ushort)first);
                BinaryPrimitives.WriteUInt32LittleEndian(e.AsSpan(at + 28), (uint)size);
                at += 32;
            }
            if (self != 0)
            {
                Entry(".          ", 0x10, self, 0, time);
                Entry("..         ", 0x10, parent, 0, time);
            }
            else if (label is not null) { label.CopyTo(e, 0); at = 32; }
            foreach (var child in dir.Children)
            {
                if (child.Long > 0)
                {
                    // Its long name, thirteen letters an entry, the last part first, each with the short name's sum
                    var sum = 0;
                    foreach (var c in child.Short) sum = ((sum & 1) << 7) + (sum >> 1) + (byte)c & 0xFF;
                    var units = new ushort[child.Long * 13];
                    Array.Fill(units, (ushort)0xFFFF);
                    var name = child.Name.Length > 255 ? child.Name[..255] : child.Name;
                    for (var i = 0; i < name.Length; i++) units[i] = name[i];
                    if (name.Length < units.Length) units[name.Length] = 0;
                    for (var part = child.Long; part >= 1; part--)
                    {
                        e[at] = (byte)(part | (part == child.Long ? 0x40 : 0));
                        e[at + 11] = 0x0F;
                        e[at + 13] = (byte)sum;
                        for (var i = 0; i < 13; i++)
                            BinaryPrimitives.WriteUInt16LittleEndian(e.AsSpan(at + (i < 5 ? 1 + i * 2 : i < 11 ? 14 + (i - 5) * 2 : 28 + (i - 11) * 2)), units[(part - 1) * 13 + i]);
                        at += 32;
                    }
                }
                if (child.IsFolder)
                {
                    var first = Take(Math.Max(1, (child.Slots * 32 + bytes - 1) / bytes));
                    var t = child.Item!.Time;
                    Entries(child, first, self, t).CopyTo(data, (first - 2) * bytes);
                    Entry(child.Short, 0x10, first, 0, t);
                }
                else
                {
                    var content = File.ReadAllBytes(child.Item!.Full);
                    var first = Take((content.Length + bytes - 1) / bytes);
                    if (first != 0) content.CopyTo(data, (first - 2) * bytes);
                    Entry(child.Short, 0x20, first, content.Length, child.Item.Time);
                }
            }
            return e;
        }
        var top = Entries(root, 0, 0, default);

        var made = (byte[])image.Clone();
        Array.Clear(made, reserved * 512, (total - reserved) * 512);
        var table = new byte[fatSectors * 512];
        for (var n = 0; n < fat.Length; n++)
        {
            var at = n * 3 / 2;
            if ((n & 1) == 0) { table[at] = (byte)fat[n]; table[at + 1] = (byte)(table[at + 1] & 0xF0 | fat[n] >> 8); }
            else { table[at] = (byte)(table[at] & 0x0F | fat[n] << 4); table[at + 1] = (byte)(fat[n] >> 4); }
        }
        for (var copy = 0; copy < fats; copy++) table.CopyTo(made, (reserved + copy * fatSectors) * 512);
        top.CopyTo(made, rootAt * 512);
        data.CopyTo(made, dataAt * 512);
        return new Built(true, made, needed * bytes, (long)clusters * bytes);
    }

    // A name as a disk holds it: eight letters and three, capitals, of those DOS takes (none beyond ASCII: TOS
    // and DOS have different letters there). One that is not so, or is another's already, is made so: its first
    // letters, ~ and a number. → the eleven letters, and whether they are the name as it is
    private static (string Short, bool Exact) ShortName(string name, HashSet<string> used)
    {
        var dot = name.LastIndexOf('.');
        string stem = dot > 0 ? name[..dot] : name, ending = dot > 0 ? name[(dot + 1)..] : "";
        var lossy = false;
        string Clean(string text)
        {
            var b = new StringBuilder();
            foreach (var c in text)
            {
                var u = char.ToUpperInvariant(c);
                if (u is ' ' or '.') { lossy = true; continue; }
                if (u is < (char)0x20 or > (char)0x7E || "\"*+,/:;<=>?[\\]|".Contains(u)) { lossy = true; u = '_'; }
                b.Append(u);
            }
            return b.ToString();
        }
        string s = Clean(stem), x = Clean(ending);
        if (s.Length == 0) { s = "_"; lossy = true; }
        var plain = s.PadRight(8) + x.PadRight(3);
        if (!lossy && s.Length <= 8 && x.Length <= 3 && used.Add(plain))
            return (plain, name == (x.Length > 0 ? s + "." + x : s));
        if (x.Length > 3) x = x[..3];
        for (var n = 1; ; n++)
        {
            var tail = "~" + n;
            var tried = (s.Length > 8 - tail.Length ? s[..(8 - tail.Length)] : s) + tail;
            var all = tried.PadRight(8) + x.PadRight(3);
            if (used.Add(all)) return (all, false);
        }
    }

    // ── AmigaDOS: the old file system and the fast one ───────────────────

    /// <summary>Which of a folder's 72 chains a name is in: by its letters as capitals; on an international disk
    /// ("DOS\2" and on) the accented letters of Latin-1 too, on the others only a to z.</summary>
    public static int AmigaHash(ReadOnlySpan<byte> name, bool international)
    {
        var hash = (uint)name.Length;
        foreach (var c in name)
            hash = hash * 13 + (uint)(c is >= (byte)'a' and <= (byte)'z' || international && c is >= 224 and <= 254 and not 247 ? c - 32 : c) & 0x7FF;
        return (int)(hash % 72);
    }

    private static Built Amiga(byte[] image, Node root)
    {
        const int B = 512;
        var blocks = image.Length / B;
        if (image.Length % B != 0 || blocks is not (1760 or 3520)) return Built.Unknown;
        if (image[0] != 'D' || image[1] != 'O' || image[2] != 'S' || image[3] > 3) return Built.Unknown;   // (4 and on: a directory cache, long names)
        bool fast = (image[3] & 1) != 0, international = image[3] >= 2;
        int top = blocks / 2, map = top + 1, per = fast ? B : B - 24;
        uint Was(int block, int at) => BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(block * B + at));
        if (Was(top, 0) != 2 || Was(top, 508) != 1) return Built.Unknown;

        // How many blocks it all takes: a folder one; a file its header, its data, and a list for each 72 blocks
        // of data after the first 72
        long needed = 0;
        void Count(Node dir)
        {
            foreach (var child in dir.Children)
            {
                needed++;
                if (child.IsFolder) { Count(child); continue; }
                var data = (child.Item!.Size + per - 1) / per;
                needed += data + (data > 72 ? (data - 72 + 71) / 72 : 0);
            }
        }
        Count(root);
        long room = blocks - 4;                                 // (all but the boot block, the root and the map)
        if (needed > room) return new Built(true, null, needed * B, room * B);

        var d = new byte[image.Length];
        Array.Copy(image, d, 2 * B);
        void L(int block, int at, uint v) => BinaryPrimitives.WriteUInt32BigEndian(d.AsSpan(block * B + at), v);
        uint G(int block, int at) => BinaryPrimitives.ReadUInt32BigEndian(d.AsSpan(block * B + at));
        var taken = new bool[blocks];
        taken[0] = taken[1] = taken[top] = taken[map] = true;
        var next = map + 1;
        int Take()                                              // (from the middle on, as AmigaDOS does, then from the start)
        {
            while (taken[next]) next = next + 1 >= blocks ? 2 : next + 1;
            taken[next] = true;
            return next;
        }
        var summed = new List<int> { top };
        void Stamp(int block, int at, DateTime t)               // days since 1978, minutes, fiftieths of a second
        {
            var since = t - new DateTime(1978, 1, 1);
            if (since < TimeSpan.Zero) since = TimeSpan.Zero;
            L(block, at, (uint)since.Days);
            L(block, at + 4, (uint)(since.Hours * 60 + since.Minutes));
            L(block, at + 8, (uint)(since.Seconds * 50 + since.Milliseconds / 20));
        }
        byte[] Name(string name, HashSet<string> used)          // thirty letters of Latin-1 at most, no : in them
        {
            var b = new StringBuilder();
            foreach (var c in name) b.Append(c > 0xFF || c < 0x20 || c == ':' || c == '/' ? '_' : c);
            var text = b.Length > 30 ? b.ToString(0, 30) : b.ToString();
            for (var n = 2; !used.Add(text.ToUpperInvariant()); n++)
            {
                var tail = "~" + n;
                text = (text.Length > 30 - tail.Length ? text[..(30 - tail.Length)] : text) + tail;
            }
            return Encoding.Latin1.GetBytes(text);
        }
        void Named(int block, byte[] name, int parent, int kind, DateTime time)
        {
            L(block, 0, 2);
            L(block, 4, (uint)block);
            Stamp(block, 420, time);
            d[block * B + 432] = (byte)name.Length;
            name.CopyTo(d, block * B + 433);
            L(block, 500, (uint)parent);
            L(block, 508, unchecked((uint)kind));
            // Into its folder's table by its name's number; after those that have the same one
            var slot = 24 + AmigaHash(name, international) * 4;
            if (G(parent, slot) == 0) { L(parent, slot, (uint)block); return; }
            var last = (int)G(parent, slot);
            while (G(last, 496) != 0) last = (int)G(last, 496);
            L(last, 496, (uint)block);
        }
        void Fill(Node dir, int block)
        {
            var used = new HashSet<string>(StringComparer.Ordinal);
            foreach (var child in dir.Children)
            {
                var own = Take();
                summed.Add(own);
                if (child.IsFolder)
                {
                    Named(own, Name(child.Name, used), block, 2, child.Item!.Time);
                    Fill(child, own);
                    continue;
                }
                Named(own, Name(child.Name, used), block, -3, child.Item!.Time);
                var content = File.ReadAllBytes(child.Item.Full);
                L(own, 324, (uint)content.Length);
                var count = (content.Length + per - 1) / per;
                int list = own, before = 0;                     // the block whose table is being filled; the data block before
                for (var i = 0; i < count; i++)
                {
                    if (i > 0 && i % 72 == 0)                   // its table is full: a list block after it
                    {
                        var more = Take();
                        summed.Add(more);
                        L(list, 504, (uint)more);
                        L(more, 0, 16);
                        L(more, 4, (uint)more);
                        L(more, 500, (uint)own);
                        L(more, 508, unchecked((uint)-3));
                        list = more;
                    }
                    var data = Take();
                    L(list, 308 - i % 72 * 4, (uint)data);
                    L(list, 8, (uint)(i % 72 + 1));
                    if (i == 0) L(own, 16, (uint)data);
                    var length = Math.Min(per, content.Length - i * per);
                    if (fast) Array.Copy(content, i * per, d, data * B, length);
                    else
                    {
                        L(data, 0, 8);                          // the old file system's: each data block says whose it is,
                        L(data, 4, (uint)own);                  // which it is, how much is in it and which is next
                        L(data, 8, (uint)(i + 1));
                        L(data, 12, (uint)length);
                        Array.Copy(content, i * per, d, data * B + 24, length);
                        if (before != 0) L(before, 16, (uint)data);
                        summed.Add(data);
                        before = data;
                    }
                }
            }
        }

        // The root: its name and the day it was made as they were, changed now
        L(top, 0, 2);
        L(top, 12, 72);
        L(top, 312, 0xFFFF_FFFF);
        L(top, 316, (uint)map);
        Array.Copy(image, top * B + 432, d, top * B + 432, 32);
        Array.Copy(image, top * B + 484, d, top * B + 484, 12);
        Stamp(top, 420, DateTime.Now);
        Stamp(top, 472, DateTime.Now);
        L(top, 508, 1);
        Fill(root, top);
        foreach (var block in summed)
        {
            L(block, 20, 0);
            uint sum = 0;
            for (var i = 0; i < B; i += 4) sum += G(block, i);
            L(block, 20, 0 - sum);
        }
        for (var block = 2; block < blocks; block++)
            if (!taken[block]) d[map * B + 4 + (block - 2) / 32 * 4 + 3 - (block - 2) % 32 / 8] |= (byte)(1 << (block - 2) % 8);
        uint all = 0;
        for (var i = 4; i < B; i += 4) all += G(map, i);
        L(map, 0, 0 - all);
        return new Built(true, d, needed * B, room * B);
    }
}
