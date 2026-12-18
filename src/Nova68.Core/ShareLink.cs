using System.IO.Compression;
using System.Text;
using System.Text.RegularExpressions;

namespace Nova68.Core;

/// <summary>
/// A program shared as a link: its source (or the program itself) and the files it reads, packed into the link's
/// fragment, <c>https://mrskutt.github.io/Nova68/#share=…</c>, which the web version unpacks, builds and runs. A
/// fragment is never sent to a server: the program goes from one person to the other in the link alone.
/// <para>
/// After <c>#share=</c>: base64url (no padding) of the files deflated (raw deflate). The files: <c>N68L</c>, a
/// version (1), then for each: its path's length (a byte), its path (UTF-8, <c>/</c> between folders, inside the
/// program's folder), its length (4 bytes, big endian) and its bytes. The first is the one to run: a <c>.bas</c> or
/// <c>.s</c> (built there) or a <c>.n68</c>.
/// </para>
/// </summary>
public static class ShareLink
{
    public const string WebPage = "https://mrskutt.github.io/Nova68/";
    public const string Mark = "#share=";

    /// <summary>A link longer than this may be cut by a mail or a chat: said when one is made.</summary>
    public const int LongLink = 32_000;

    /// <summary>At most this many bytes of files, unpacked, and this many files: a link that holds more is refused.</summary>
    public const int MostBytes = 16 << 20, MostFiles = 256;

    private static ReadOnlySpan<byte> Magic => "N68L"u8;
    private const byte Version = 1;

    /// <summary>The link to <paramref name="files"/> (the first the one to run) on the web page <paramref name="page"/>.</summary>
    public static string Make(IReadOnlyList<(string Path, byte[] Data)> files, string page = WebPage) => page + Mark + Pack(files);

    /// <summary>The files as the text after <c>#share=</c>.</summary>
    public static string Pack(IReadOnlyList<(string Path, byte[] Data)> files)
    {
        if (files.Count == 0) throw new ArgumentException("no files", nameof(files));
        var raw = new MemoryStream();
        raw.Write(Magic);
        raw.WriteByte(Version);
        foreach (var (path, data) in files)
        {
            var name = Encoding.UTF8.GetBytes(Safe(path) ?? throw new ArgumentException($"not a path inside the folder: {path}", nameof(files)));
            if (name.Length > 255) throw new ArgumentException($"too long a path: {path}", nameof(files));
            raw.WriteByte((byte)name.Length);
            raw.Write(name);
            Span<byte> length = stackalloc byte[4];
            System.Buffers.Binary.BinaryPrimitives.WriteInt32BigEndian(length, data.Length);
            raw.Write(length);
            raw.Write(data);
        }
        var packed = new MemoryStream();
        using (var deflate = new DeflateStream(packed, CompressionLevel.SmallestSize, leaveOpen: true))
            raw.WriteTo(deflate);
        return Convert.ToBase64String(packed.ToArray()).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }

    /// <summary>
    /// The files in a link (the whole link, its fragment, or the text after <c>#share=</c>), the first the one to run.
    /// Each path checked: inside the folder, no <c>..</c>. Throws <see cref="InvalidDataException"/> for anything else.
    /// </summary>
    public static List<(string Path, byte[] Data)> Unpack(string link)
    {
        var at = link.IndexOf(Mark, StringComparison.Ordinal);
        var text = (at >= 0 ? link[(at + Mark.Length)..] : link).Trim();
        if (text.IndexOf('&') is var amp and >= 0) text = text[..amp];
        byte[] packed;
        try
        {
            var b64 = Uri.UnescapeDataString(text).Replace('-', '+').Replace('_', '/');
            packed = Convert.FromBase64String(b64 + new string('=', (4 - b64.Length % 4) % 4));
        }
        catch (FormatException) { throw new InvalidDataException("the link is not whole: part of it may have been cut off"); }

        var raw = new MemoryStream();
        try
        {
            using var inflate = new DeflateStream(new MemoryStream(packed), CompressionMode.Decompress);
            var buffer = new byte[65536];
            for (int n; (n = inflate.Read(buffer)) > 0;)
            {
                raw.Write(buffer, 0, n);
                if (raw.Length > MostBytes + 64 * 1024) throw new InvalidDataException("it holds too much");
            }
        }
        catch (InvalidDataException e) when (e.Message != "it holds too much")
        {
            throw new InvalidDataException("the link is not whole: part of it may have been cut off");
        }
        var bytes = raw.ToArray();
        if (bytes.Length < 5 || !bytes.AsSpan(0, 4).SequenceEqual(Magic)) throw new InvalidDataException("not a Nova 68 link");
        if (bytes[4] != Version) throw new InvalidDataException($"made by a newer Nova 68 (version {bytes[4]})");
        var files = new List<(string, byte[])>();
        var pos = 5;
        long total = 0;
        while (pos < bytes.Length)
        {
            int nameLength = bytes[pos++];
            if (pos + nameLength + 4 > bytes.Length) throw new InvalidDataException("the link is not whole: part of it may have been cut off");
            var path = Safe(Encoding.UTF8.GetString(bytes, pos, nameLength)) ?? throw new InvalidDataException("a file outside its folder");
            pos += nameLength;
            var length = System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(pos));
            pos += 4;
            if (length < 0 || pos + length > bytes.Length) throw new InvalidDataException("the link is not whole: part of it may have been cut off");
            total += length;
            if (total > MostBytes || files.Count >= MostFiles) throw new InvalidDataException("it holds too much");
            files.Add((path, bytes.AsSpan(pos, length).ToArray()));
            pos += length;
        }
        if (files.Count == 0) throw new InvalidDataException("it holds no program");
        return files;
    }

    /// <summary>A file's path inside a folder, <c>/</c> between its folders, or null: empty, absolute, or out of it.</summary>
    public static string? Safe(string path)
    {
        var parts = path.Replace('\\', '/').Split('/');
        if (parts.Length == 0 || path.StartsWith('/') || path.StartsWith('\\') || path.Contains(':')) return null;
        foreach (var p in parts)
            if (p.Length == 0 || p == "." || p == ".." || p.Any(c => c < ' ')) return null;
        return string.Join('/', parts);
    }

    // A text in quotes: what a Basic program loads (SPRITE LOAD "ship.png") and what assembler takes in
    // (include "macros.i", incbin "logo.n68i")
    private static readonly Regex Quoted = new("\"([^\"\\r\\n]{1,200})\"", RegexOptions.Compiled);
    private static readonly Regex Writes = new(@"\bOPEN\s+(OUT|APPEND)\s+\d+\s*,\s*""([^""]+)""", RegexOptions.Compiled | RegexOptions.IgnoreCase);
    private static readonly string[] Texts = [".s", ".i", ".asm", ".inc"];

    /// <summary>A file a source reads, as <see cref="FilesOf"/> finds it: its path from the source's folder, and
    /// whether to put it in the link at first (not a file the program writes: a Basic program's OPEN OUT, an
    /// assembler program's .txt).</summary>
    public sealed record Found(string Path, string FullPath, long Size, bool Chosen, string? Why);

    /// <summary>
    /// The files the source <paramref name="source"/> (its text <paramref name="text"/>) reads, beside it: each name in
    /// quotes in it that is a file in its folder (or a folder in it), and those an assembler file among them takes in,
    /// in turn. Those outside its folder (<c>../sounds/sfx.amostrk</c>) are in <paramref name="outside"/>.
    /// </summary>
    public static List<Found> FilesOf(string source, string text, List<string> outside)
    {
        var folder = Path.GetFullPath(Path.GetDirectoryName(source)!);
        var found = new List<Found>();
        var seen = new HashSet<string>(StringComparer.Ordinal) { Path.GetFullPath(source) };
        var basic = source.EndsWith(".bas", StringComparison.OrdinalIgnoreCase);
        var written = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        void Scan(string from, string content)
        {
            foreach (Match w in Writes.Matches(content)) written.Add(w.Groups[2].Value);
            foreach (Match q in Quoted.Matches(content))
            {
                var name = q.Groups[1].Value.Trim();
                if (name.Length == 0 || name.IndexOfAny(Path.GetInvalidPathChars()) >= 0) continue;
                string full;
                try { full = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(from)!, name)); }
                catch (Exception e) when (e is ArgumentException or NotSupportedException or PathTooLongException) { continue; }
                if (!File.Exists(full) || !seen.Add(full)) continue;
                var relative = Path.GetRelativePath(folder, full).Replace('\\', '/');
                if (Safe(relative) is null)
                {
                    outside.Add(name);
                    continue;
                }
                var writes = written.Contains(name) || (!basic && relative.EndsWith(".txt", StringComparison.OrdinalIgnoreCase));
                found.Add(new Found(relative, full, new FileInfo(full).Length, !writes,
                    writes ? (basic ? "the program writes it" : "a file the program may write") : null));
                if (Texts.Contains(Path.GetExtension(full).ToLowerInvariant()))
                {
                    try { Scan(full, File.ReadAllText(full)); }
                    catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
                }
            }
        }
        foreach (Match w in Writes.Matches(text)) written.Add(w.Groups[2].Value);   // (written anywhere in it)
        Scan(source, text);
        return found;
    }
}
