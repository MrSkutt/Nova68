using System.Text.Json;

namespace Nova68.Editor;

/// <summary>What the editor remembers between sessions: open files and the window size.</summary>
public sealed class Settings
{
    public List<string> OpenFiles { get; set; } = [];
    public string? ActiveFile { get; set; }
    public double Width { get; set; } = 1100;
    public double Height { get; set; } = 760;
    public double MessagesHeight { get; set; } = 150;
    public double FontSize { get; set; } = 14;
    public string Theme { get; set; } = "Nova";
    public string? ProjectFolder { get; set; }
    public List<string> RecentSongs { get; set; } = [];
    public List<string> RecentFiles { get; set; } = [];        // Open Recent: the files opened last …
    public List<string> RecentFolders { get; set; } = [];      // … and the project folders
    public bool FindMatchCase { get; set; }
    public double ProjectWidth { get; set; } = 240;
    public bool TestsOnSave { get; set; } = true;               // a program's tests run as it is saved …
    public bool ShowCoverage { get; set; } = true;              // … the lines no test ran faded
    public bool ShowOutline { get; set; } = true;               // the outline beside the code, and how wide
    public double OutlineWidth { get; set; } = 210;
    public string? AppsFolder { get; set; }                     // where New App made the last app's folder
    public bool MidiVelocity { get; set; } = true;              // the tracker: a MIDI key's velocity its note's volume …
    public List<MidiLink> MidiLinks { get; set; } = [];         // … the knobs a MIDI controller's turn …
    public int MidiChordChannels { get; set; }                  // … how many channels a chord takes (0: all free) …
    public bool MidiNoteOffs { get; set; } = true;              // … and whether a key let go while the song plays writes a note-off
    public bool RecordKnobs { get; set; } = true;               // … whether knobs turned while it records are written as effects …
    public string MidiArp { get; set; } = "Off";                // … the arpeggiator: its order, …
    public int MidiArpOctaves { get; set; } = 1;                // … its octaves …
    public int MidiArpRows { get; set; } = 1;                   // … and a note every so many rows …
    public string MidiChordMode { get; set; } = "Off";          // … and the chord a key plays (Off: the key alone)
    public bool MidiPads { get; set; }                          // … drum pads: whether pads play instruments, …
    public string? MidiPadPort { get; set; }                    // … the controller they are on, …
    public int MidiPadNote { get; set; } = -1;                  // … the note of pad 1 …
    public int MidiPadInstrument { get; set; } = 1;             // … and its instrument
    public bool Metronome { get; set; }                         // the tracker's metronome: on while the song plays …
    public string MetronomeSound { get; set; } = "Click";       // … its sound …
    public bool CountIn { get; set; }                           // … and a bar of it before a recording (edit mode)

    // NOVA68_SETTINGS: another file (a second editor, pictures of it made for the manual), else the user's own
    internal static string FilePath =>
        Environment.GetEnvironmentVariable("NOVA68_SETTINGS") is { Length: > 0 } other ? other
            : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Nova68", "editor.json");

    public static Settings Load()
    {
        try
        {
            if (File.Exists(FilePath))
                return JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath)) ?? new Settings();
        }
        catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException)
        {
        }
        return new Settings();
    }

    /// <summary>Saved by the editor's window, which read its settings as it started: what the tracker keeps (which it
    /// saves itself, read and written at once) as the file has it now, so that it is not written back as it was then.</summary>
    public void SaveKeepingTheTrackers()
    {
        var now = Load();
        RecentSongs = now.RecentSongs;
        MidiVelocity = now.MidiVelocity;
        MidiLinks = now.MidiLinks;
        MidiChordChannels = now.MidiChordChannels;
        MidiNoteOffs = now.MidiNoteOffs;
        RecordKnobs = now.RecordKnobs;
        (MidiArp, MidiArpOctaves, MidiArpRows, MidiChordMode) = (now.MidiArp, now.MidiArpOctaves, now.MidiArpRows, now.MidiChordMode);
        (MidiPads, MidiPadPort, MidiPadNote, MidiPadInstrument) = (now.MidiPads, now.MidiPadPort, now.MidiPadNote, now.MidiPadInstrument);
        Metronome = now.Metronome;
        MetronomeSound = now.MetronomeSound;
        CountIn = now.CountIn;
        Save();
    }

    public void Save()
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(FilePath)!);
            Nova68.Core.SafeFile.WriteAllText(FilePath, JsonSerializer.Serialize(this, new JsonSerializerOptions { WriteIndented = true }));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
        }
    }
}

/// <summary>A knob of the tracker's instrument page (<paramref name="Knob"/>, its key) that a MIDI controller's knob or
/// fader turns: controller <paramref name="Control"/> on <paramref name="Channel"/> (0–15) of the input <paramref name="Port"/>.</summary>
public sealed record MidiLink(string Port, int Channel, int Control, string Knob);
