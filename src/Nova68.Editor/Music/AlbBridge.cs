using Avalonia.Platform.Storage;

namespace Nova68.Editor.Music;

// The tracker comes from AMOS Like Basic, where it plays its songs with ChiptuneSynth. These are the
// names it calls, in front of Nova 68's own engine, so that the tracker's code can stay as it was.

/// <summary>The tracker's sound, in front of <see cref="TrackerEngine"/>: the song played by Nova 68's ROM.</summary>
internal static class ChiptuneSynth
{
    private static TrackerEngine Engine => TrackerEngine.Shared;

    /// <summary>The song's file, where its samples are looked for from.</summary>
    public static string? SongPath { get; set; }

    public const int SampleRate = Core.Audio.DefaultSampleRate;

    public static void TrackPlay(TrackerSong song, int order = 0, int row = 0, bool loop = true, bool countIn = false) =>
        Engine.Play(song, SongPath, order, row, patternOnly: false, countIn);

    public static void TrackPlayPattern(TrackerSong song, int pattern, int row = 0, int? position = null, bool countIn = false)
    {
        var at = position ?? Math.Max(0, song.Order.IndexOf(pattern));
        Engine.Play(song, SongPath, at, row, patternOnly: true, countIn);
    }

    /// <summary>The metronome: its sound, and whether it clicks while the song plays.</summary>
    public static void SetMetronome(Metronome metronome) => Engine.SetMetronome(metronome);

    /// <summary>An effect applied now to a channel (from 0) of the song playing (a knob turned while recording).</summary>
    public static void TrackEffectNow(int channel, char effect, int param) => Engine.EffectNow(channel, effect, param);

    /// <summary>The arpeggiator: its order (Off: none), octaves and a note every so many rows.</summary>
    public static void SetArp(ArpOrder order, int octaves, int rows) => Engine.SetArp(order, octaves, rows);

    /// <summary>Keys held for the arpeggiator, and let go.</summary>
    public static void ArpPress(TrackerSong song, int instrument, IReadOnlyList<int> notes, int volume) =>
        Engine.ArpPress(song, SongPath, instrument, notes, volume);

    public static void ArpRelease(IReadOnlyList<int> notes) => Engine.ArpRelease(notes);

    /// <summary>Each note the arpeggiator plays, the row of the song it played it at (−1: the song stopped) and its 0xy
    /// every tick (−1 otherwise; a note of −1: the same going on); on the engine's thread.</summary>
    public static event Action<int, int, int>? ArpStepped
    {
        add => Engine.ArpStepped += value;
        remove => Engine.ArpStepped -= value;
    }

    /// <summary>Whether the count-in plays (a bar of the metronome before the song).</summary>
    public static bool CountingIn => Engine.CountingIn;

    public static void TrackStop() => Engine.Stop();
    public static void TrackUpdate(TrackerSong song, int? pattern = null, int? position = null) => Engine.Update(song);
    public static void TrackInstrumentChanged(TrackerSong song, int instrument) => Engine.Update(song);
    public static bool IsTrackPlaying() => Engine.IsPlaying;
    public static int TrackPosition => Engine.Where().Position;
    public static int TrackRow => Engine.Where().Row;

    /// <summary>A channel (from 1) muted or heard again.</summary>
    public static void SetTrackMute(int channel, bool mute) => Engine.SetMute(channel - 1, mute);

    public static void TrackPreview(TrackerSong song, int instrument, int note, int channel) =>
        Engine.Preview(song, SongPath, instrument, note);

    public static void TrackPreviewRelease(int channel) => Engine.PreviewRelease();

    /// <summary>A note played live (a MIDI key, <paramref name="id"/> its own), beside the others held; volume 0–64, or −1.</summary>
    public static void TrackLiveNote(TrackerSong song, int instrument, int note, int volume, int id) =>
        Engine.LiveNote(song, SongPath, id, instrument, note, volume);

    /// <summary>A note played live let go.</summary>
    public static void TrackLiveRelease(int id) => Engine.LiveRelease(id);
    public static void TrackPreviewStop() => Engine.PreviewRelease();
    public static void Panic() => Engine.Panic();

    /// <summary>A channel's (from 1) latest samples.</summary>
    public static void ReadScope(int channel, Span<float> dest) => Engine.ReadScope(channel - 1, dest);

    /// <summary>The channel (from 1) to show an instrument's sound from: one that sounds it (its note held kept, else the
    /// one struck last: a MIDI key's, a note tried out, or the song's), 0 if none does.</summary>
    public static int ChannelWithInstrument(int instrument) => Engine.VoiceWithInstrument(instrument) + 1;

    /// <summary>Throws FormatException if a table step cannot be read, as the converter would.</summary>
    public static void ValidateInstrument(TrackerInstrument instrument, int number)
    {
        foreach (var step in instrument.Table ?? [])
            Nova68.Music.InstrumentCompiler.ParseTableStep(step, number);
    }

    public enum LfoShape { Sine, Triangle, Square, SawUp, SawDown, Random }

    // The LFO's wave at phase 0 – 1, from -1 to 1 (random: a new value every period)
    public static double LfoWave(LfoShape shape, double phase, double random) => shape switch
    {
        LfoShape.Triangle => phase < 0.5 ? 4 * phase - 1 : 3 - 4 * phase,
        LfoShape.Square => phase < 0.5 ? 1 : -1,
        LfoShape.SawUp => 2 * phase - 1,
        LfoShape.SawDown => 1 - 2 * phase,
        LfoShape.Random => random,
        _ => Math.Sin(2 * Math.PI * phase)
    };
}

/// <summary>A sound recorded as numbers: one channel of −1…1 and the rate it was recorded at.</summary>
public sealed record SampleData(float[] Data, int Rate)
{
    public double Seconds => Data.Length / (double)Rate;
}

/// <summary>The samples of the song's instruments, read once: from the song's folder and those above it, and the editor's own.</summary>
internal static class SampleBank
{
    private static readonly Dictionary<string, SampleData?> Cache = new(StringComparer.OrdinalIgnoreCase);

    public static SampleData? Get(string file)
    {
        if (string.IsNullOrWhiteSpace(file)) return null;
        lock (Cache)
        {
            if (Cache.TryGetValue(file, out var known)) return known;
            var found = TrackerEngine.FindSamples(ChiptuneSynth.SongPath).Load(file);
            return Cache[file] = found is null ? null : new SampleData(found.Frames, found.Rate);
        }
    }

    public static void Forget(string file)
    {
        lock (Cache) Cache.Remove(file);
    }

    public static SampleData ReadWav(byte[] bytes)
    {
        var s = Nova68.Music.WavFile.Read(bytes);
        return new SampleData(s.Frames, s.Rate);
    }

    /// <summary>Raw signed 8-bit samples, as on the Atari and the Amiga.</summary>
    public static SampleData ReadRaw(byte[] bytes, int rate) =>
        new(bytes.Select(b => (sbyte)b / 128f).ToArray(), rate);

    /// <summary>A mono 16-bit WAV file.</summary>
    public static void WriteWav(string path, SampleData sample)
    {
        using var f = new BinaryWriter(File.Create(path));
        var bytes = sample.Data.Length * 2;
        f.Write("RIFF"u8);
        f.Write(36 + bytes);
        f.Write("WAVEfmt "u8);
        f.Write(16);
        f.Write((short)1);
        f.Write((short)1);
        f.Write(sample.Rate);
        f.Write(sample.Rate * 2);
        f.Write((short)2);
        f.Write((short)16);
        f.Write("data"u8);
        f.Write(bytes);
        foreach (var x in sample.Data) f.Write((short)Math.Clamp(Math.Round(x * 32767), -32768, 32767));
    }
}

internal enum WorkspaceFolder { Sound }

/// <summary>Where the tracker's dialogs start: the editor's project folder, else the documents.</summary>
internal static class Workspace
{
    public static string? ProjectFolder { get; set; }

    public static string Root => ProjectFolder is { } p && Directory.Exists(p) ? p
        : Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);

    public static string Sound => Root;

    public static async Task<IStorageFolder?> StartFolderAsync(IStorageProvider storage, WorkspaceFolder folder, string? under = null)
    {
        var path = under is not null && Directory.Exists(Path.Combine(Root, under)) ? Path.Combine(Root, under) : Root;
        return await storage.TryGetFolderFromPathAsync(path);
    }
}

internal static class SaveDialog
{
    public static Task<string?> AskPathAsync(Avalonia.Controls.Window owner, FilePickerSaveOptions options) =>
        SavePanel.Ask(owner, options);
}
