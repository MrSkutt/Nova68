namespace Nova68.Editor.Music;

/// <summary>The order an arpeggiator plays the keys held in.</summary>
public enum ArpOrder { Off, Up, Down, UpAndDown, AsPlayed, Random }

/// <summary>
/// An arpeggiator, as a synth's: the keys held played one at a time, over so many octaves, in an order (up, down,
/// up and down, as they were pressed, or at random). <see cref="Next"/> gives each note in turn; when it is called
/// (every so many rows, in the song's time) is the tracker's engine's (<see cref="TrackerEngine"/>).
/// </summary>
public sealed class Arpeggiator
{
    public ArpOrder Order { get; set; } = ArpOrder.Off;

    /// <summary>Over how many octaves the keys held go, 1–4: the notes again an octave up for each.</summary>
    public int Octaves { get; set; } = 1;

    /// <summary>A note every so many rows, 1–4; 0: every tick, as the effect 0xy (<see cref="Effect"/>).</summary>
    public int Rows { get; set; } = 1;

    /// <summary>Every tick, as 0xy.</summary>
    public bool Fast => Rows == 0;

    /// <summary>The keys held, in the order pressed.</summary>
    public IReadOnlyList<int> Held => _held;

    /// <summary>
    /// The keys held as the effect 0xy plays them, a tick each: the lowest the note, x and y the next two above it
    /// (an octave lower while more than 15 above; one: y 0, the note again), the lower first, or the higher for
    /// <see cref="ArpOrder.Down"/>. None held: (−1, 0).
    /// </summary>
    public static (int Note, int Param) Effect(IEnumerable<int> held, ArpOrder order)
    {
        var notes = held.Distinct().Order().ToList();
        if (notes.Count == 0) return (-1, 0);
        var root = notes[0];
        var steps = new List<int>();
        foreach (var n in notes.Skip(1))
        {
            var s = n - root;
            while (s > 15) s -= 12;
            if (s > 0 && !steps.Contains(s)) steps.Add(s);
            if (steps.Count == 2) break;
        }
        steps.Sort();
        int x = steps.Count > 0 ? steps[0] : 0, y = steps.Count > 1 ? steps[1] : 0;
        if (order == ArpOrder.Down && y > 0) (x, y) = (y, x);
        return (root, x << 4 | y);
    }

    public bool On => Order != ArpOrder.Off;

    /// <summary>Whether a key is held.</summary>
    public bool Holding => _held.Count > 0;

    private readonly List<int> _held = [];            // in the order pressed
    private readonly Random _random = new(68);
    private int _last = -1, _pos = -1, _step = 1;     // the note played last, its place (as played), up or down

    public void Press(int note)
    {
        if (!_held.Contains(note)) _held.Add(note);
    }

    public void Release(int note)
    {
        _held.Remove(note);
        if (_held.Count == 0) (_last, _pos, _step) = (-1, -1, 1);
    }

    /// <summary>Nothing held, and the order from its start.</summary>
    public void Clear()
    {
        _held.Clear();
        (_last, _pos, _step) = (-1, -1, 1);
    }

    /// <summary>The notes it goes through, in the order before up or down: low to high (as pressed for
    /// <see cref="ArpOrder.AsPlayed"/>), an octave higher for each octave after the first.</summary>
    public List<int> Notes()
    {
        var keys = Order == ArpOrder.AsPlayed ? _held : [.. _held.Order()];
        var notes = new List<int>();
        for (var o = 0; o < Math.Clamp(Octaves, 1, 4); o++)
            foreach (var k in keys)
                if (k + 12 * o <= 119) notes.Add(k + 12 * o);
        return notes;
    }

    /// <summary>The next note to play, or −1 if none is held: the next above the last (up), below it (down), up to the
    /// top and down again (the top and the bottom once each time round), the next as they were pressed, or any but
    /// the last. Keys pressed or let go meanwhile go in or out of it where they fall.</summary>
    public int Next()
    {
        var notes = Notes();
        var n = notes.Count;
        if (n == 0) return -1;
        int note;
        switch (Order)
        {
            case ArpOrder.Down:
                note = Below(notes) ?? notes[^1];
                break;
            case ArpOrder.UpAndDown:
                note = (_step > 0 ? Above(notes) : Below(notes)) ?? Turn(notes);
                break;
            case ArpOrder.AsPlayed:
                _pos = (_pos + 1) % n;
                note = notes[_pos];
                break;
            case ArpOrder.Random:
                var choices = notes.Distinct().Where(x => x != _last).ToList();
                note = choices.Count == 0 ? notes[0] : choices[_random.Next(choices.Count)];
                break;
            default:
                note = Above(notes) ?? notes[0];
                break;
        }
        _last = note;
        return note;
    }

    private int? Above(List<int> notes) => notes.Where(x => x > _last).Order().Cast<int?>().FirstOrDefault();

    private int? Below(List<int> notes) => _last < 0 ? null : notes.Where(x => x < _last).OrderDescending().Cast<int?>().FirstOrDefault();

    // up and down at an end: the other way
    private int Turn(List<int> notes)
    {
        _step = -_step;
        return (_step > 0 ? Above(notes) : Below(notes)) ?? notes[0];
    }
}

/// <summary>The tracker's chord mode: a key played as a chord on it, the chord chosen in the MIDI menu.</summary>
public static class MidiChords
{
    /// <summary>The chords there are, each its semitones from the key.</summary>
    public static readonly (string Name, int[] Steps)[] All =
    [
        ("Major", [0, 4, 7]), ("Minor", [0, 3, 7]), ("Seventh", [0, 4, 7, 10]), ("Major Seventh", [0, 4, 7, 11]),
        ("Minor Seventh", [0, 3, 7, 10]), ("Sus2", [0, 2, 7]), ("Sus4", [0, 5, 7]), ("Power Chord", [0, 7, 12]),
        ("Diminished", [0, 3, 6]), ("Augmented", [0, 4, 8]),
    ];

    /// <summary>The notes of chord <paramref name="name"/> on <paramref name="key"/> (none chosen: the key alone).</summary>
    public static IReadOnlyList<int> Of(string? name, int key)
    {
        foreach (var (chord, steps) in All)
            if (chord == name) return [.. steps.Select(s => key + s).Where(n => n <= 119)];
        return [key];
    }
}
