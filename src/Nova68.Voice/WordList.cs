using System.IO.Compression;
using System.Text;

namespace Nova68.Voice;

/// <summary>
/// How words are said: Data/words.txt.gz, sorted lines "word, tab, sounds[, tab, sounds before a pause]".
/// Kept as the bytes they are and searched by halves: as strings they would take five times the memory.
/// </summary>
internal sealed class WordList
{
    private readonly byte[] _lines;

    public WordList(Stream packed)
    {
        using var unpacked = new GZipStream(packed, CompressionMode.Decompress);
        using var all = new MemoryStream();
        unpacked.CopyTo(all);
        _lines = all.ToArray();
    }

    /// <summary>The word's sounds (in small letters; a letter alone by its large one: its name), or null.</summary>
    public string? Find(string word, bool beforePause = false)
    {
        var key = Encoding.UTF8.GetBytes(word);
        int lo = 0, hi = _lines.Length;                     // a line starts at lo; one starts at hi, or it is the end
        while (lo < hi)
        {
            var middle = (lo + hi) / 2;
            while (middle > lo && _lines[middle - 1] != '\n') middle--;
            var end = middle + _lines.AsSpan(middle).IndexOf((byte)'\n');
            var line = _lines.AsSpan(middle, end - middle);
            var tab = line.IndexOf((byte)'\t');
            var order = key.AsSpan().SequenceCompareTo(line[..tab]);
            if (order == 0)
            {
                var sounds = Encoding.UTF8.GetString(line[(tab + 1)..]).Split('\t');
                return beforePause ? sounds[^1] : sounds[0];
            }
            if (order < 0) hi = middle;
            else lo = end + 1;
        }
        return null;
    }
}
