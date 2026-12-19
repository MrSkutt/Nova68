using Instrument = Nova68.Music.TrackerInstrument;

namespace Nova68.Editor.Music;

/// <summary>
/// The tracker's metronome: a sound on every beat while the song plays (a beat <see cref="RowsPerBeat"/> rows, as the
/// pattern marks them, a bar <see cref="BeatsPerBar"/> beats, its first beat a sound of its own), and before a recording
/// a bar of it alone (the count-in). It is played by the ROM's player in a channel after the song's, so that it keeps
/// the song's time exactly; it is never part of the song.
/// </summary>
public sealed record Metronome(string Sound, bool On)
{
    public const int RowsPerBeat = 4, BeatsPerBar = 4, BarRows = RowsPerBeat * BeatsPerBar;

    /// <summary>The sounds there are to choose from.</summary>
    public static readonly string[] Sounds = ["Click", "Wood", "Beep", "Hi-Hat", "Cowbell"];

    /// <summary>The sound of a beat and of a bar's first beat: an instrument and the note it plays.</summary>
    public ((Instrument Instrument, int Note) Beat, (Instrument Instrument, int Note) Bar) Instruments() => Sound switch
    {
        "Wood" => ((Hit("Triangle", 0.5, 35), 83), (Hit("Triangle", 0.65, 35), 90)),
        "Beep" => ((Hit("Square", 0.22, 60, "Low", 3000), 81), (Hit("Square", 0.3, 60, "Low", 4000), 93)),
        "Hi-Hat" => ((Hit("Noise", 0.4, 30, "High", 7000), 96), (Hit("Noise", 0.45, 130, "High", 6000), 96)),
        "Cowbell" => ((Bell(0.32), 73), (Bell(0.42), 78)),
        _ => ((Hit("Noise", 0.45, 12, "High", 2500), 84), (Hit("Noise", 0.6, 16, "High", 4500), 96)),
    };

    // A short sound that dies away: no attack, no sustain
    private static Instrument Hit(string wave, double volume, double decay, string filter = "Off", double cutoff = 2000) => new()
    {
        Name = "Metronome", Wave = wave, Volume = volume, Attack = 0, Decay = decay, Sustain = 0, Release = decay / 2,
        Filter = filter, Cutoff = cutoff,
    };

    // Two square waves a fifth apart through a band-pass, as a cowbell
    private static Instrument Bell(double volume)
    {
        var bell = Hit("Square", volume, 140, "Band", 1100);
        bell.Resonance = 30;
        bell.Osc2Wave = "Square";
        bell.Osc2Semitones = 7;
        return bell;
    }
}
