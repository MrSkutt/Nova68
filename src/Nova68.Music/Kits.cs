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

    /// <summary>How many choke groups (<see cref="TrackerInstrument.Choke"/>): a sound of one cuts the others of it.</summary>
    public const int ChokeGroups = 8;

    /// <summary>The song with its kits made plain: each kit's sounds instruments after the song's own (in the order of
    /// the kits), and each note of a kit the note of its sound with the sound's instrument (a note outside the kit's
    /// sounds: none). The song itself is not changed; one without kits is given back as it is.</summary>
    public static TrackerSong Expand(TrackerSong song)
    {
        if (!song.Instruments.Any(i => i.Kit is { Count: > 0 })) return song;
        var instruments = new List<TrackerInstrument>(song.Instruments);
        foreach (var inst in song.Instruments)
            if (inst.Kit is { Count: > 0 } kit)
                instruments.AddRange(kit.Take(MaxSounds).Select(sound => sound.Sound ?? new TrackerInstrument()));
        var patterns = new List<TrackerCell[,]>();
        foreach (var p in song.Patterns)
        {
            var plain = (TrackerCell[,])p.Clone();
            for (var r = 0; r < plain.GetLength(0); r++)
                for (var c = 0; c < plain.GetLength(1); c++)
                    if (plain[r, c] is { Note: >= 0 } cell && IsKit(song, cell.Instrument))
                        plain[r, c] = Plain(song, cell.Instrument, cell.Note) is var (i, n)
                            ? cell with { Note = n, Instrument = i }
                            : cell with { Note = TrackerCell.NoNote, Instrument = 0 };
            patterns.Add(plain);
        }
        return new TrackerSong
        {
            Title = song.Title, Speed = song.Speed, Tempo = song.Tempo, Channels = song.Channels, IsYm = song.IsYm,
            Instruments = instruments, Order = song.Order, Patterns = patterns, ChannelOrder = song.ChannelOrder,
        };
    }

    /// <summary>Whether instrument <paramref name="number"/> (from 1) is a kit.</summary>
    public static bool IsKit(TrackerSong song, int number) =>
        number >= 1 && number <= song.Instruments.Count && song.Instruments[number - 1].Kit is { Count: > 0 };

    /// <summary>The instrument and the note that a note of instrument <paramref name="number"/> is in the song made
    /// plain (<see cref="Expand"/>): of a kit its sound's instrument there (after the song's own, the kits' sounds in
    /// their order) and its sound's note; another instrument's as it is; null for a note outside a kit's sounds.</summary>
    public static (int Instrument, int Note)? Plain(TrackerSong song, int number, int note)
    {
        if (!IsKit(song, number)) return (number, note);
        var first = song.Instruments.Count + 1;
        for (var i = 0; i < number - 1; i++)
            if (song.Instruments[i].Kit is { Count: > 0 } before) first += Math.Min(before.Count, MaxSounds);
        var kit = song.Instruments[number - 1].Kit!;
        var s = note - FirstNote;
        return s >= 0 && s < Math.Min(kit.Count, MaxSounds) ? (first + s, kit[s].Note) : null;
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
