namespace Nova68.Editor.Music;

/// <summary>
/// Where the notes of a MIDI keyboard go in the pattern in edit mode. A key pressed alone goes at the cursor,
/// which then moves on a step, as a typed note does; the keys of a chord (pressed while the others are held,
/// within <see cref="ChordMs"/> of its first) go beside it on its row, in the channels after the cursor's that are
/// free for it (empty, or with notes of its instrument only: a channel of something else is gone round, not written
/// over), <see cref="ChordChannels"/> of them at most. A chord let go of the notes of the chord before it has not:
/// the channels of its group that still sound at its row get a note-off there. While the song plays and the pattern
/// shown is the one playing, the notes go at the row playing, and the cursor stays; a key let go then is a note-off at
/// the row playing (<see cref="NoteOffs"/>), in its note's channel if nothing has been written there since.
/// </summary>
public sealed class MidiWriting
{
    /// <summary>How soon after a chord's first key the others are pressed to be part of it; a melody played
    /// legato (a key pressed before the last is let go) is slower than that, so its notes go under each other.</summary>
    public const int ChordMs = 120;

    /// <summary>How many channels a chord takes, the cursor's the first; 0: as many as are free to the right.</summary>
    public int ChordChannels { get; set; }

    /// <summary>Whether a key let go while the song plays has its note end there: a note-off at the row playing.</summary>
    public bool NoteOffs { get; set; } = true;

    private readonly HashSet<int> _held = [];
    private readonly Dictionary<int, (int Channel, int Row, int Turn)> _playing = [];   // a key's note written at the row playing
    private readonly Dictionary<int, int> _last = [];   // a channel's last turn: when it was last written in
    private int _turns;
    private List<int> _group = [];                      // the channels the chord may take
    private int _row = -1, _count;
    private long _since;

    /// <summary>Where a key's note goes: its row and channel (−1, −1: no channel left for it), whether the cursor then
    /// moves on, whether it starts a chord (a step to undo), and the channels to let go of at the row first.</summary>
    public readonly record struct Place(int Row, int Channel, bool Advance, bool First, IReadOnlyList<int> LetGo);

    /// <summary>The key <paramref name="note"/> pressed at <paramref name="ms"/> (milliseconds).
    /// <paramref name="playRow"/>: the row playing in the pattern shown, or −1; <paramref name="free"/>: whether a channel
    /// may have the chord's notes; <paramref name="sounds"/>: whether a note sounds at a row of a channel.</summary>
    public Place Press(int note, long ms, int cursorRow, int cursorChannel, int playRow, int channels,
        Func<int, bool> free, Func<int, int, bool> sounds)
    {
        var chord = _held.Count > 0 && _row >= 0 && ms - _since <= ChordMs;
        _held.Add(note);
        if (!chord)
        {
            _row = playRow >= 0 ? playRow : cursorRow;
            _since = ms;
            _count = 0;
            var most = ChordChannels > 0 ? ChordChannels : channels;
            _group = [cursorChannel];
            for (var c = cursorChannel + 1; c < channels && _group.Count < most; c++)
                if (free(c)) _group.Add(c);
        }
        _playing.Remove(note);
        if (_count >= _group.Count) return new Place(-1, -1, false, false, []);
        var channel = _group[_count++];
        // At its second key it is a chord: the rest of its group that sounds at the row let go, the keys after writing over them
        IReadOnlyList<int> letGo = _count == 2 ? _group.Skip(2).Where(c => sounds(_row, c)).ToList() : [];
        foreach (var c in letGo) _last[c] = ++_turns;
        _last[channel] = ++_turns;
        if (playRow >= 0) _playing[note] = (channel, _row, _turns);
        return new Place(_row, channel, !chord && playRow < 0, !chord, letGo);
    }

    /// <summary>The key <paramref name="note"/> let go, at <paramref name="playRow"/> (the row playing in the pattern
    /// shown, or −1): where its note's note-off goes, or null. None for a note written with the song stopped, nor in a
    /// channel written in since (a later note ends it), nor when the song has gone round the pattern (or on to another)
    /// since it was written: a note-off at its top would cut what was played there. A key let go on its note's row: the
    /// note-off on the row after, so the note is heard a row.</summary>
    public (int Row, int Channel)? Release(int note, int playRow = -1)
    {
        _held.Remove(note);
        if (!_playing.Remove(note, out var at) || !NoteOffs || playRow < at.Row || _last.GetValueOrDefault(at.Channel) != at.Turn)
            return null;
        _last[at.Channel] = ++_turns;
        return (playRow == at.Row ? playRow + 1 : playRow, at.Channel);
    }

    /// <summary>Every key let go, no note-offs written.</summary>
    public void Clear()
    {
        _held.Clear();
        _playing.Clear();
        _row = -1;
        _padRow = -1;
    }

    // ── Drum pads (DrumPads): each its instrument's sound ─────────────

    private readonly List<int> _taken = [];             // the channels the pads struck together have taken
    private int _padRow = -1;
    private long _padSince;

    /// <summary>A drum pad struck at <paramref name="ms"/>: where its instrument's note goes. Each instrument has a
    /// channel of its own, as a drum machine's sounds do: the first from the cursor's on that has its notes only, or if
    /// none has, the first that is empty (<paramref name="own"/>, <paramref name="free"/>: whether a channel has the
    /// instrument's notes only and some, and whether it has no other's). Pads struck within <see cref="ChordMs"/> of the
    /// first of them go on its row, each in a channel of its own; with the song stopped the cursor goes a step on after
    /// the first, while it plays they go at the row playing. No note-offs: a drum sounds until it dies away.</summary>
    public Place PadPress(long ms, int cursorRow, int cursorChannel, int playRow, int channels,
        Func<int, bool> own, Func<int, bool> free)
    {
        var together = _padRow >= 0 && ms - _padSince <= ChordMs;
        if (!together)
        {
            _padRow = playRow >= 0 ? playRow : cursorRow;
            _padSince = ms;
            _taken.Clear();
        }
        var channel = -1;
        for (var c = cursorChannel; c < channels && channel < 0; c++)
            if (!_taken.Contains(c) && own(c)) channel = c;
        for (var c = cursorChannel; c < channels && channel < 0; c++)
            if (!_taken.Contains(c) && free(c)) channel = c;
        if (channel < 0) return new Place(-1, -1, false, false, []);
        _taken.Add(channel);
        return new Place(_padRow, channel, !together && playRow < 0, !together, []);
    }
}
