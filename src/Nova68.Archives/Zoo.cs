using System.Text;

namespace Nova68.Archives;

/// <summary>
/// Zoo archives (Rahul Dhesi's, 1986–1991): "ZOO 2.10 Archive." and a tag (DC A7 C4 FD) at 20, the
/// first entry's place at 24; the entries a chain, each 51 bytes with its 8.3 name (56 and more for a
/// type 2, with a long name and its folder after), the last with nothing after it. Stored (0), LZW
/// (1: codes of 9 to 13 bits, the lowest bit first, 256 clears, 257 ends) or lh5 (2: LHA's). Deleted
/// entries are left out; each file's CRC-16 is checked.
/// </summary>
public static class Zoo
{
    private const uint Tag = 0xFDC4A7DC;

    /// <summary>Whether the bytes start as a zoo archive does.</summary>
    public static bool IsZoo(byte[] b) => b.Length >= 34 && U32(b, 20) == Tag;

    /// <summary>The archive's files, in its order.</summary>
    /// <exception cref="InvalidDataException">Not an archive this reads, or damaged.</exception>
    public static List<PackedFile> Files(byte[] b)
    {
        if (!IsZoo(b)) throw new InvalidDataException("not a zoo archive");
        var files = new List<PackedFile>();
        var at = (int)U32(b, 24);
        var seen = new HashSet<int>();
        while (at > 0 && at + 51 <= b.Length && seen.Add(at))
        {
            if (U32(b, at) != Tag) throw new InvalidDataException("the archive is damaged (an entry)");
            var next = (int)U32(b, at + 6);
            if (next == 0) break;                               // (the last: nothing in it)
            var type = b[at + 4];
            var method = b[at + 5];
            var data = (int)U32(b, at + 10);
            var time = AtariDisk.DosTime(U16(b, at + 14), U16(b, at + 16));
            var crc = U16(b, at + 18);
            var size = (int)U32(b, at + 20);
            var packed = (int)U32(b, at + 24);
            var deleted = b[at + 30] != 0;
            var name = CString(b, at + 38, 13);
            if (type == 2 && at + 56 + 2 <= b.Length)
            {
                var variable = U16(b, at + 51);
                int nameLength = b[at + 56], folderLength = b[at + 57];
                if (variable >= 2 + nameLength + folderLength && at + 58 + nameLength + folderLength <= b.Length)
                {
                    var longName = CString(b, at + 58, nameLength);
                    var folder = CString(b, at + 58 + nameLength, folderLength).Replace('\\', '/').Trim('/');
                    if (longName.Length > 0) name = longName;
                    if (folder.Length > 0) name = folder + "/" + name;
                }
            }
            at = next;
            if (deleted) continue;
            if (data < 0 || data + packed > b.Length) throw new InvalidDataException("the archive is damaged (cut short)");
            files.Add(new PackedFile(name, size, time, packed, () =>
            {
                var bytes = method switch
                {
                    0 => b.AsSpan(data, Math.Min(packed, size)).ToArray(),
                    1 => Lzw(b, data, data + packed, size),
                    2 => Lha.Unpack(b, new LhaEntry(name, '5', size, packed, time, data, crc, false)),
                    _ => throw new InvalidDataException($"packed in a way this does not read (method {method})"),
                };
                if (Lha.Crc16(bytes) != crc) throw new InvalidDataException($"{name} is damaged (its CRC)");
                return bytes;
            }));
        }
        return files;
    }

    // Zoo's LZW: codes of 9 bits to start, a bit more each time the table fills them, at most 13
    private static byte[] Lzw(byte[] b, int start, int end, int size)
    {
        var output = new byte[size];
        var p = 0;
        var prefix = new int[8192];
        var suffix = new byte[8192];
        var stack = new byte[8192];
        long bit = (long)start * 8;
        int bits = 9, maxCode = 512, free = 258, old = 0, finChar = 0;

        int Code()
        {
            var v = 0;
            for (var i = 0; i < bits; i++, bit++)
            {
                var at = (int)(bit >> 3);
                if (at >= end) throw new InvalidDataException("the archive is damaged (its data ends too soon)");
                v |= ((b[at] >> (int)(bit & 7)) & 1) << i;
            }
            return v;
        }

        void Put(byte v)
        {
            if (p < size) output[p] = v;
            p++;
        }

        while (true)
        {
            var code = Code();
            if (code == 257) break;
            if (code == 256)
            {
                bits = 9;
                maxCode = 512;
                free = 258;
                code = Code();
                if (code == 257) break;
                old = finChar = code & 255;
                Put((byte)finChar);
                continue;
            }
            var incoming = code;
            var depth = 0;
            if (code >= free)                                   // (KwKwK: the one being made)
            {
                stack[depth++] = (byte)finChar;
                code = old;
            }
            while (code > 255)
            {
                if (depth >= stack.Length || code >= free) throw new InvalidDataException("the archive is damaged (a code)");
                stack[depth++] = suffix[code];
                code = prefix[code];
            }
            finChar = code;
            stack[depth++] = (byte)code;
            while (depth > 0) Put(stack[--depth]);
            if (free < 8192)
            {
                suffix[free] = (byte)finChar;
                prefix[free] = old;
                free++;
                if (free >= maxCode && bits < 13)
                {
                    bits++;
                    maxCode <<= 1;
                }
            }
            old = incoming;
        }
        if (p != size) throw new InvalidDataException("the archive is damaged (a file's size)");
        return output;
    }

    private static string CString(byte[] b, int at, int max)
    {
        var end = at;
        while (end < at + max && end < b.Length && b[end] != 0) end++;
        return Encoding.Latin1.GetString(b, at, end - at);
    }

    private static int U16(byte[] b, int at) => b[at] | b[at + 1] << 8;
    private static uint U32(byte[] b, int at) => (uint)(b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24);
}
