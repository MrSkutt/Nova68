using System.Text;

namespace Nova68.Music;

/// <summary>
/// Any song file as the ROM plays it: an .n68s as it is, and a tracker song (.amostrk), a ProTracker
/// module (.mod) or a FastTracker 2 module (.xm) made into one, and a YM or SID song made a register stream.
/// This is what the host's SONG command gives a program, so that NovaOS and TRACK LOAD play them all;
/// an MP3 the host decodes itself (<see cref="SoundFiles"/>).
/// </summary>
public static class SongFiles
{
    /// <summary>
    /// The song at <paramref name="path"/> as an .n68s, or null if it is none of these; of a file with
    /// several tunes (a SID), tune <paramref name="tune"/> (from 1; 0, or one it does not have: its own first).
    /// </summary>
    /// <exception cref="FormatException">It is one, but cannot be read.</exception>
    public static byte[]? ToN68s(string path, int tune = 0, ICollection<string>? warnings = null)
    {
        var bytes = File.ReadAllBytes(path);
        if (bytes.Length >= 4 && Encoding.ASCII.GetString(bytes, 0, 4) == "N68S") return bytes;
        try
        {
            if (XmImport.IsXm(bytes)) return Write(XmImport.Import(bytes, Path.GetFileNameWithoutExtension(path)), warnings);
            if (YmFile.IsYm(bytes)) return YmStream.From(YmFile.Read(bytes, Path.GetFileNameWithoutExtension(path))).ToBytes();
            if (SidFile.IsSid(bytes))
            {
                // the tune asked for, or its own first, as long as HVSC says (or three minutes)
                var sid = SidFile.Read(bytes);
                if (tune < 1 || tune > sid.Songs) tune = sid.StartSong;
                var lengths = SidStream.SongLengths(path, bytes);
                var seconds = lengths is { } l && tune - 1 < l.Length ? l[tune - 1] : SidStream.DefaultSeconds;
                return SidStream.From(sid, tune, seconds).ToBytes();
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

    /// <summary>
    /// What a song file says about itself, a line each: its kind, and its title, author, comment, the
    /// year, the tracker it was made with, its instruments' or samples' names (where messages are often
    /// kept) as the file has them; null if it is none of these.
    /// </summary>
    public static string? Info(string path)
    {
        var bytes = File.ReadAllBytes(path);
        var name = Path.GetFileNameWithoutExtension(path);
        var lines = new List<string>();
        void Add(string label, string? value)
        {
            if (!string.IsNullOrWhiteSpace(value)) lines.Add($"{label}: {value.Trim()}");
        }
        void Names(string heading, IEnumerable<string> names)
        {
            var list = names.Select(n => n.TrimEnd()).ToList();
            while (list.Count > 0 && list[^1].Length == 0) list.RemoveAt(list.Count - 1);
            if (list.All(n => n.Length == 0)) return;
            lines.Add(heading + ":");
            lines.AddRange(list.Select(n => "  " + n));
        }
        try
        {
            if (SoundFiles.IsMp3(path))
                SoundFiles.Info(path, bytes, Add, lines);
            else if (bytes.Length >= 4 && Encoding.ASCII.GetString(bytes, 0, 4) == "N68S")
                lines.Add("Kind: a Nova 68 song (.n68s)");
            else if (XmImport.IsXm(bytes))
            {
                var song = XmImport.Import(bytes, name).Song;
                lines.Add("Kind: a FastTracker 2 module (XM)");
                Add("Title", song.Title);
                Add("Made with", ModImport.Text(bytes, 0x26, 20));
                Add("Channels", song.Channels.ToString());
                Names("Instruments", song.Instruments.Select(i => i.Name));
            }
            else if (YmFile.IsYm(bytes))
            {
                var ym = YmFile.Read(bytes, name);
                lines.Add("Kind: an Atari ST song (YM)");
                Add("Title", ym.Title);
                Add("Author", ym.Author);
                Add("Comment", ym.Comment);
            }
            else if (SndhFile.IsSndh(bytes))
            {
                var sndh = SndhFile.Read(bytes);
                lines.Add("Kind: an Atari ST song (SNDH)");
                Add("Title", sndh.Title);
                Add("Composer", sndh.Composer);
                Add("Year", sndh.Year);
                Add("Ripped by", sndh.Ripper);
                Add("Converted by", sndh.Converter);
                if (sndh.Tunes > 1) Add("Tunes", $"{sndh.Tunes} (the {sndh.StartTune}. plays)");
                Add("Played", $"{sndh.Rate:0.##} times a second");
            }
            else if (SidFile.IsSid(bytes))
            {
                var sid = SidFile.Read(bytes);
                lines.Add("Kind: a Commodore 64 song (SID)");
                Add("Title", sid.Name);
                Add("Author", sid.Author);
                Add("Released", sid.Released);
                if (sid.Songs > 1) Add("Tunes", $"{sid.Songs} (the {sid.StartSong}. plays)");
            }
            else if (ModImport.IsMod(bytes))
            {
                var song = ModImport.Import(bytes, name).Song;
                lines.Add("Kind: a ProTracker module (MOD)");
                Add("Title", song.Title);
                Add("Channels", song.Channels.ToString());
                Names("Samples", song.Instruments.Select(i => i.Name.StartsWith("Sample ") ? "" : i.Name));
            }
            else if (Path.GetExtension(path).Equals(".amostrk", StringComparison.OrdinalIgnoreCase))
            {
                var song = TrackerSong.FromJson(Encoding.UTF8.GetString(bytes));
                lines.Add("Kind: a tracker song (.amostrk)");
                Add("Title", song.Title);
                Add("Channels", song.Channels.ToString());
                Add("Tempo", $"{song.Tempo}, speed {song.Speed}");
                Names("Instruments", song.Instruments.Select(i => i.Name));
            }
            else return null;
        }
        catch (Exception e) when (e is InvalidDataException or FormatException or System.Text.Json.JsonException)
        {
            return null;
        }
        Add("File", $"{Path.GetFileName(path)}, {(bytes.Length + 1023) / 1024} KB");
        return string.Join("\n", lines);
    }

    private static byte[] Write(ImportedSong imported, ICollection<string>? warnings)
    {
        foreach (var note in imported.Notes) warnings?.Add(note);
        return SongWriter.Write(imported.Song, imported.Sample, warnings);
    }
}
