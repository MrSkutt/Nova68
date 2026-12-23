using System.Text.Json;
using Nova68.Music;
using MusicSample = Nova68.Music.SampleData;

namespace Nova68.Editor.Music;

/// <summary>
/// A ProTracker or FastTracker 2 module (.mod, .xm) made a song of the tracker's, as NovaOS's tracker makes one
/// (ModImport, XmImport, through the host's TrackFiles): its patterns, order and instruments as they are, its samples
/// the instruments' WAV files, named <c>Samples/&lt;module&gt;/&lt;sample&gt;.wav</c>, written beside the song when it is
/// saved (until then kept, <see cref="TrackerEngine.Unsaved"/>). The module itself is never written.
/// </summary>
public static class ModuleImport
{
    /// <summary>The samples kept (<see cref="TrackerEngine.Unsaved"/>) written as WAV files beside the song saved at
    /// <paramref name="songPath"/>, where its instruments name them (Samples/&lt;module&gt;/…), and no longer kept.
    /// → the paths written.</summary>
    public static List<string> WriteKept(string songPath)
    {
        var folder = Path.GetDirectoryName(Path.GetFullPath(songPath))!;
        var written = new List<string>();
        foreach (var (file, data) in TrackerEngine.Unsaved.ToList())
        {
            var to = Path.GetFullPath(Path.Combine(folder, file.Replace('\\', '/')));
            if (!to.StartsWith(folder + Path.DirectorySeparatorChar, StringComparison.Ordinal)) continue;   // (never outside its folder)
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            Nova68.Core.SafeFile.WriteAllBytes(to, WavFile.Write(data));
            written.Add(file);
        }
        TrackerEngine.Unsaved.Clear();
        return written;
    }

    public static bool IsModule(string path) =>
        Path.GetExtension(path).ToLowerInvariant() is ".mod" or ".xm";

    /// <summary>The module at <paramref name="path"/> → the song, its samples by the paths its instruments name, and
    /// what could not be taken over as it was.</summary>
    /// <exception cref="FormatException">Not a module these read, or damaged.</exception>
    public static (TrackerSong Song, Dictionary<string, MusicSample> Samples, List<string> Notes) Import(string path)
    {
        var bytes = File.ReadAllBytes(path);
        var name = Path.GetFileNameWithoutExtension(path);
        ImportedSong imported;
        try
        {
            imported = XmImport.IsXm(bytes) ? XmImport.Import(bytes, name)
                : ModImport.IsMod(bytes) ? ModImport.Import(bytes, name)
                : throw new FormatException("not a ProTracker or FastTracker 2 module");
        }
        catch (InvalidDataException e) { throw new FormatException(e.Message, e); }

        var m = imported.Song;
        var folder = "Samples/" + ModImport.Safe(name) + "/";
        var samples = new Dictionary<string, MusicSample>(StringComparer.OrdinalIgnoreCase);
        foreach (var inst in m.Instruments)
            if (inst.Sample.Length > 0 && imported.Sample(inst.Sample) is { } data)
            {
                inst.Sample = folder + inst.Sample + ".wav";
                samples[inst.Sample] = data;
            }
        var song = new TrackerSong
        {
            Title = m.Title.Length > 0 ? m.Title : name,
            Speed = m.Speed,
            Tempo = m.Tempo,
            Channels = m.Channels,
            Mode = XmImport.IsXm(bytes) ? "XM" : "MOD",
            // (the same names in both models: one is the other's as JSON)
            Instruments = JsonSerializer.Deserialize<List<TrackerInstrument>>(JsonSerializer.Serialize(m.Instruments)) ?? [],
            Order = [.. m.Order],
            Patterns = [],
        };
        foreach (var inst in song.Instruments) inst.Table ??= [];
        foreach (var p in m.Patterns)
        {
            var rows = p.GetLength(0);
            var pattern = new TrackerPattern(rows);
            for (var r = 0; r < rows; r++)
            for (var c = 0; c < Math.Min(p.GetLength(1), TrackerSong.MaxChannels); c++)
            {
                var x = p[r, c];
                pattern[r, c] = new TrackerCell(x.Note, x.Instrument, x.Effect, x.Param, x.Volume, x.Effect2, x.Param2);
            }
            song.Patterns.Add(pattern);
        }
        if (song.Patterns.Count == 0) song.Patterns.Add(new TrackerPattern());
        song.ChannelOrder = [.. m.ChannelOrder];
        return (song, samples, imported.Notes);
    }
}
