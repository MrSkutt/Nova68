using System.Text;

namespace Nova68.Music;

/// <summary>
/// Any song file as the ROM plays it: an .n68s as it is, and a tracker song (.amostrk), a ProTracker
/// module (.mod) or a FastTracker 2 module (.xm) made into one, and a YM or SID song made a register stream.
/// This is what the host's SONG command gives a program, so that NovaOS and TRACK LOAD play them all.
/// </summary>
public static class SongFiles
{
    /// <summary>The song at <paramref name="path"/> as an .n68s, or null if it is none of these.</summary>
    /// <exception cref="FormatException">It is one, but cannot be read.</exception>
    public static byte[]? ToN68s(string path, ICollection<string>? warnings = null)
    {
        var bytes = File.ReadAllBytes(path);
        if (bytes.Length >= 4 && Encoding.ASCII.GetString(bytes, 0, 4) == "N68S") return bytes;
        try
        {
            if (XmImport.IsXm(bytes)) return Write(XmImport.Import(bytes, Path.GetFileNameWithoutExtension(path)), warnings);
            if (YmFile.IsYm(bytes)) return YmStream.From(YmFile.Read(bytes, Path.GetFileNameWithoutExtension(path))).ToBytes();
            if (SidFile.IsSid(bytes))
            {
                // its first tune, as long as HVSC says (or three minutes)
                var sid = SidFile.Read(bytes);
                var lengths = SidStream.SongLengths(path, bytes);
                var seconds = lengths is { } l && sid.StartSong - 1 < l.Length ? l[sid.StartSong - 1] : SidStream.DefaultSeconds;
                return SidStream.From(sid, 0, seconds).ToBytes();
            }
            if (ModImport.IsMod(bytes)) return Write(ModImport.Import(bytes, Path.GetFileNameWithoutExtension(path)), warnings);
        }
        catch (InvalidDataException e) { throw new FormatException(e.Message, e); }
        if (Path.GetExtension(path).Equals(".amostrk", StringComparison.OrdinalIgnoreCase))
        {
            // its samples beside it, or in the folders above, as the tracker finds them
            var song = TrackerSong.FromJson(Encoding.UTF8.GetString(bytes));
            return SongWriter.Write(song, new SampleFinder(path).Load, warnings);
        }
        return null;
    }

    private static byte[] Write(ImportedSong imported, ICollection<string>? warnings)
    {
        foreach (var note in imported.Notes) warnings?.Add(note);
        return SongWriter.Write(imported.Song, imported.Sample, warnings);
    }
}
