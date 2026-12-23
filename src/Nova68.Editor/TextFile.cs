using System.Text;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>How a text is written in its file: its characters as bytes, and what ends its lines.</summary>
public sealed record TextFormat(Encoding Encoding, bool CrLf)
{
    /// <summary>What a new text gets: UTF-8 without a mark, its lines ended by a line feed.</summary>
    public static readonly TextFormat Usual = new(new UTF8Encoding(false), false);
}

/// <summary>A file as it was when it was read or written: another time or size, and someone else has changed it.</summary>
public readonly record struct FileStamp(DateTime Time, long Length)
{
    /// <summary>One that was there, and is not.</summary>
    public static readonly FileStamp Gone = new(DateTime.MinValue, -1);

    /// <summary>The file's now, null if it is not there.</summary>
    public static FileStamp? Of(string path)
    {
        try
        {
            var info = new FileInfo(path);
            return info.Exists ? new FileStamp(info.LastWriteTimeUtc, info.Length) : null;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }
}

/// <summary>
/// The editor's texts read and written so that a file keeps what it was: old sources from the Atari and
/// the Amiga are not UTF-8 but a byte a character (read as Latin-1, as the assembler reads all), and some
/// end their lines with CR LF. In the editor a text is always the same: its lines end with a line feed.
/// </summary>
public static class TextFile
{
    public static (string Text, TextFormat Format) Read(string path) => Decode(File.ReadAllBytes(path));

    public static (string Text, TextFormat Format) Decode(byte[] bytes)
    {
        Encoding encoding = bytes switch
        {
            [0xEF, 0xBB, 0xBF, ..] => new UTF8Encoding(true),
            [0xFF, 0xFE, ..] => Encoding.Unicode,
            [0xFE, 0xFF, ..] => Encoding.BigEndianUnicode,
            _ => TextFormat.Usual.Encoding,
        };
        var mark = encoding.GetPreamble().Length;
        string text;
        if (mark > 0) text = encoding.GetString(bytes, mark, bytes.Length - mark);
        else
            try { text = new UTF8Encoding(false, throwOnInvalidBytes: true).GetString(bytes); }
            catch (DecoderFallbackException) { (encoding, text) = (Encoding.Latin1, Encoding.Latin1.GetString(bytes)); }

        int lines = 0, crLf = 0;
        for (var at = text.IndexOf('\n'); at >= 0; at = text.IndexOf('\n', at + 1))
        {
            lines++;
            if (at > 0 && text[at - 1] == '\r') crLf++;
        }
        return (text.Replace("\r\n", "\n"), new TextFormat(encoding, crLf > 0 && crLf * 2 >= lines));
    }

    /// <summary>The bytes of a text in a format, and the format they are in: UTF-8 instead when the text has
    /// a character that the old one has not.</summary>
    public static (byte[] Bytes, TextFormat Format) Encode(string text, TextFormat format)
    {
        if (format.Encoding.Equals(Encoding.Latin1) && text.Any(c => c > 0xFF)) format = format with { Encoding = TextFormat.Usual.Encoding };
        text = text.Replace("\r\n", "\n");
        if (format.CrLf) text = text.Replace("\n", "\r\n");
        return ([.. format.Encoding.GetPreamble(), .. format.Encoding.GetBytes(text)], format);
    }

    /// <summary>The text written in its file (the old one kept until it is there: <see cref="SafeFile"/>) → the format it got.</summary>
    public static TextFormat Write(string path, string text, TextFormat format)
    {
        var (bytes, used) = Encode(text, format);
        SafeFile.WriteAllBytes(path, bytes);
        return used;
    }

    /// <summary>The piece in the middle that differs between two texts: where it starts in the old one, how
    /// much of it, and what takes its place (so that a text read again keeps the caret and the breakpoints).</summary>
    public static (int Start, int Length, string Text) Difference(string old, string now)
    {
        var most = Math.Min(old.Length, now.Length);
        var start = 0;
        while (start < most && old[start] == now[start]) start++;
        var end = 0;
        while (end < most - start && old[^(end + 1)] == now[^(end + 1)]) end++;
        return (start, old.Length - start - end, now[start..^end]);
    }
}
