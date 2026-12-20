namespace Nova68.Editor.Music;

/// <summary>
/// The tracker's drum pads: the pads of a controller (a Maschine's in its MIDI mode, say) each playing an instrument
/// of its own, as a drum machine's do, instead of notes of the instrument chosen. Pad 1 is the note learned (the first
/// pad struck after MIDI → Drum Pads → Learn the First Pad), from its controller only, so that a keyboard's keys beside
/// it still play notes; the next <see cref="Count"/> − 1 notes are the pads after it. Pad n plays instrument
/// <see cref="FirstInstrument"/> + n − 1 at its own note (<see cref="KitNote"/>).
/// </summary>
public sealed class DrumPads
{
    /// <summary>How many pads: a Maschine's 16.</summary>
    public const int Count = 16;

    /// <summary>The controller the pads are on (as its port is named), or null: not learned yet.</summary>
    public string? Port { get; set; }

    /// <summary>The note of pad 1, or −1: not learned yet.</summary>
    public int First { get; set; } = -1;

    /// <summary>The instrument of pad 1.</summary>
    public int FirstInstrument { get; set; } = 1;

    /// <summary>Whether the pads play instruments (MIDI → Drum Pads → Pads Play Instruments).</summary>
    public bool On { get; set; }

    public bool Learned => Port is not null && First >= 0;

    /// <summary>The pad (0 – <see cref="Count"/> − 1) of a note from a port, or −1: not a pad (another controller,
    /// a note outside them), or the pads off.</summary>
    public int PadOf(string port, int note) =>
        On && Learned && port == Port && note >= First && note < First + Count ? note - First : -1;

    /// <summary>The instrument of pad <paramref name="pad"/> (from 0).</summary>
    public int InstrumentOf(int pad) => FirstInstrument + pad;

    /// <summary>The note an instrument plays at from its pad: the one the song has it at most often (a kick at C-2, a
    /// hat at C-6: where it sounds as it should), the lower of two as often; <paramref name="fallback"/> if the song
    /// has none of it yet.</summary>
    public static int KitNote(TrackerSong song, int instrument, int fallback)
    {
        var counts = new Dictionary<int, int>();
        foreach (var p in song.Patterns)
            for (var r = 0; r < p.Rows; r++)
                for (var c = 0; c < TrackerSong.MaxChannels; c++)
                    if (p[r, c] is { Note: >= 0 } cell && cell.Instrument == instrument)
                        counts[cell.Note] = counts.GetValueOrDefault(cell.Note) + 1;
        return counts.Count == 0 ? fallback : counts.MaxBy(n => (n.Value, -n.Key)).Key;
    }
}
