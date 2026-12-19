namespace Nova68.Editor.Music;

/// <summary>
/// Where the notes of a MIDI keyboard go in the pattern in edit mode. A key pressed alone goes at the cursor,
/// which then moves on a step, as a typed note does; the keys of a chord (pressed while the others are held,
/// within <see cref="ChordMs"/> of its first) go beside it, in the channels after, on its row. While the song
/// plays and the pattern shown is the one playing, they go at the row playing, and the cursor stays.
/// </summary>
public sealed class MidiWriting
{
    /// <summary>How soon after a chord's first key the others are pressed to be part of it; a melody played
    /// legato (a key pressed before the last is let go) is slower than that, so its notes go under each other.</summary>
    public const int ChordMs = 120;

    private readonly HashSet<int> _held = [];
    private int _row = -1, _channel, _count;
    private long _since;

    /// <summary>The key <paramref name="note"/> pressed at <paramref name="ms"/> (milliseconds): the row and channel its
    /// note goes in (−1, −1: no channel left for it), and whether the cursor then moves on.
    /// <paramref name="playRow"/>: the row playing in the pattern shown, or −1.</summary>
    public (int Row, int Channel, bool Advance) Press(int note, long ms, int cursorRow, int cursorChannel, int playRow, int channels)
    {
        var chord = _held.Count > 0 && _row >= 0 && ms - _since <= ChordMs;
        _held.Add(note);
        if (!chord)
        {
            _row = playRow >= 0 ? playRow : cursorRow;
            _channel = cursorChannel;
            _count = 0;
            _since = ms;
        }
        var channel = _channel + _count++;
        return channel < channels ? (_row, channel, !chord && playRow < 0) : (-1, -1, false);
    }

    /// <summary>The key <paramref name="note"/> let go.</summary>
    public void Release(int note) => _held.Remove(note);

    /// <summary>Every key let go.</summary>
    public void Clear()
    {
        _held.Clear();
        _row = -1;
    }
}
