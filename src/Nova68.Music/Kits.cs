namespace Nova68.Music;

/// <summary>
/// Drum kits: an instrument whose notes each choose a sound of its own, as a drum machine's pads do. Note
/// <see cref="FirstNote"/> (C-2, a Maschine's first pad in MIDI mode) is the kit's first sound, the next note its
/// second, and so on, <see cref="MaxSounds"/> at most; each sound is an instrument (synthesized or a sample) played at
/// its own note, so a kick sounds as low as it should and a hat as high. A song is played and converted with its kits
/// made plain (<see cref="Expand"/>): their sounds instruments after the song's own, the kits' notes their sounds',
/// so the ROM's player needs nothing of kits.
/// </summary>
public static class Kits
{
    /// <summary>The note of a kit's first sound: C-2.</summary>
    public const int FirstNote = 36;

    /// <summary>How many sounds a kit has at most: 16, as a Maschine's pads.</summary>
    public const int MaxSounds = 16;

    /// <summary>The song with its kits made plain: each kit's sounds instruments after the song's own (in the order of
    /// the kits), and each note of a kit the note of its sound with the sound's instrument (a note outside the kit's
    /// sounds: none). The song itself is not changed; one without kits is given back as it is.</summary>
    public static TrackerSong Expand(TrackerSong song)
    {
        if (!song.Instruments.Any(i => i.Kit is { Count: > 0 })) return song;
        var instruments = new List<TrackerInstrument>(song.Instruments);
        var first = new Dictionary<int, int>();             // a kit's number → the number its first sound gets
        for (var i = 0; i < song.Instruments.Count; i++)
        {
            if (song.Instruments[i].Kit is not { Count: > 0 } kit) continue;
            first[i + 1] = instruments.Count + 1;
            foreach (var sound in kit.Take(MaxSounds)) instruments.Add(sound.Sound ?? new TrackerInstrument());
        }
        var patterns = new List<TrackerCell[,]>();
        foreach (var p in song.Patterns)
        {
            var plain = (TrackerCell[,])p.Clone();
            for (var r = 0; r < plain.GetLength(0); r++)
                for (var c = 0; c < plain.GetLength(1); c++)
                    if (plain[r, c] is { Note: >= 0 } cell && first.TryGetValue(cell.Instrument, out var f))
                    {
                        var kit = song.Instruments[cell.Instrument - 1].Kit!;
                        var s = cell.Note - FirstNote;
                        plain[r, c] = s >= 0 && s < Math.Min(kit.Count, MaxSounds)
                            ? cell with { Note = kit[s].Note, Instrument = f + s }
                            : cell with { Note = TrackerCell.NoNote, Instrument = 0 };
                    }
            patterns.Add(plain);
        }
        return new TrackerSong
        {
            Title = song.Title, Speed = song.Speed, Tempo = song.Tempo, Channels = song.Channels, IsYm = song.IsYm,
            Instruments = instruments, Order = song.Order, Patterns = patterns, ChannelOrder = song.ChannelOrder,
        };
    }

    /// <summary>The instrument and the note that a note of instrument <paramref name="number"/> plays: a kit's sound
    /// and its note, or the instrument itself at the note; null for a note outside a kit's sounds.</summary>
    public static (TrackerInstrument Instrument, int Note)? Sound(TrackerSong song, int number, int note)
    {
        if (number < 1 || number > song.Instruments.Count) return null;
        var inst = song.Instruments[number - 1];
        if (inst.Kit is not { Count: > 0 } kit) return (inst, note);
        var s = note - FirstNote;
        return s >= 0 && s < Math.Min(kit.Count, MaxSounds) ? (kit[s].Sound ?? new TrackerInstrument(), kit[s].Note) : null;
    }
}
