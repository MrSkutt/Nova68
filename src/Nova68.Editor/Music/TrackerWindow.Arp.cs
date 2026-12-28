using Avalonia.Controls;
using Avalonia.Threading;

namespace Nova68.Editor.Music;

// The arpeggiator and chord mode (the MIDI menu). The arpeggiator itself runs in the engine (TrackerEngine.ArpPress), in
// the song's time: here its keys go to it, and while the song plays in edit mode each note it plays is written on its
// row in the cursor's channel (the cursor's when the first key was pressed), a note-off after the last when the keys
// are let go (as MIDI → Letting Go Writes a Note-Off says). Chord mode makes each key the chord chosen on it.
public partial class TrackerWindow
{
    private ArpOrder _arpOrder = ArpOrder.Off;
    private int _arpOctaves = 1, _arpRows = 1;
    private string? _chordMode;                             // null: the key alone
    private readonly Dictionary<int, (IReadOnlyList<int> Notes, bool Arp)> _keyNotes = [];   // a key held: its notes
    private int _arpKeys;                                   // keys held for the arpeggiator
    private bool _arpRecording, _arpFirst;
    private int _arpChannel, _arpVolume, _arpLastRow = -1;

    private static readonly (ArpOrder Order, string Name)[] ArpOrders =
    [
        (ArpOrder.Off, "_Off"), (ArpOrder.Up, "_Up"), (ArpOrder.Down, "_Down"), (ArpOrder.UpAndDown, "Up _and Down"),
        (ArpOrder.AsPlayed, "As _Played"), (ArpOrder.Random, "_Random"),
    ];

    private void StartArp(Settings settings)
    {
        _arpOrder = Enum.TryParse<ArpOrder>(settings.MidiArp, out var order) ? order : ArpOrder.Off;
        _arpOctaves = Math.Clamp(settings.MidiArpOctaves, 1, 4);
        _arpRows = Math.Clamp(settings.MidiArpRows, 0, 4);
        _chordMode = MidiChords.All.Any(c => c.Name == settings.MidiChordMode) ? settings.MidiChordMode : null;
        var items = new List<Control>();
        foreach (var (o, name) in ArpOrders) items.Add(Radio(name, "ArpOrder", o, () => SetArp(o, _arpOctaves, _arpRows)));
        items.Add(new Separator());
        for (var n = 1; n <= 4; n++)
        {
            var octaves = n;
            items.Add(Radio(n == 1 ? "_1 Octave" : $"_{n} Octaves", "ArpOctaves", n, () => SetArp(_arpOrder, octaves, _arpRows)));
        }
        items.Add(new Separator());
        items.Add(Radio("Every _Tick, as 0xy", "ArpRows", 0, () => SetArp(_arpOrder, _arpOctaves, 0)));
        for (var n = 1; n <= 4; n++)
        {
            var rows = n;
            items.Add(Radio(n == 1 ? "A Note _Every Row" : $"Every _{n} Rows", "ArpRows", -n, () => SetArp(_arpOrder, _arpOctaves, rows)));
        }
        MenuMidiArp.ItemsSource = items;
        var chords = new List<Control> { Radio("_Off", "Chord", "", () => SetChordMode(null)) };
        foreach (var (name, steps) in MidiChords.All)
            chords.Add(Radio(name, "Chord", name, () => SetChordMode(name)));
        MenuMidiChordMode.ItemsSource = chords;
        ChiptuneSynth.SetArp(_arpOrder, _arpOctaves, _arpRows);
        ChiptuneSynth.ArpStepped += OnArpStepped;
        ShowArpMenu();
    }

    private static MenuItem Radio(string header, string group, object tag, Action click)
    {
        var item = new MenuItem { Header = header, ToggleType = MenuItemToggleType.Radio, GroupName = group, Tag = tag };
        item.Click += (_, _) => click();
        return item;
    }

    private void ShowArpMenu()
    {
        foreach (var item in MenuMidiArp.Items.OfType<MenuItem>())
            item.IsChecked = item.Tag switch
            {
                ArpOrder o => o == _arpOrder,
                int n when n > 0 => n == _arpOctaves,
                int n => -n == _arpRows,
                _ => false,
            };
        foreach (var item in MenuMidiChordMode.Items.OfType<MenuItem>())
            item.IsChecked = (string)item.Tag! == (_chordMode ?? "");
    }

    private void SetArp(ArpOrder order, int octaves, int rows)
    {
        ReleaseMidiNotes();
        (_arpOrder, _arpOctaves, _arpRows) = (order, octaves, rows);
        ChiptuneSynth.SetArp(order, octaves, rows);
        ShowArpMenu();
        SaveMidiSettings();
        var name = ArpOrders.First(a => a.Order == order).Name.Replace("_", "").ToLowerInvariant();
        SetStatus(order == ArpOrder.Off
            ? "The arpeggiator is off: the keys held sound together"
            : rows == 0
            ? $"The arpeggiator plays the keys held every tick, as the effect 0xy ({(order == ArpOrder.Down ? "down" : "up")}): " +
              "in edit mode the lowest note and its 0xy, on each row while they are held"
            : $"The arpeggiator plays the keys held {name}, over {octaves} octave{(octaves > 1 ? "s" : "")}, a note every " +
              (rows == 1 ? "row" : $"{rows} rows") + " (in edit mode while the song plays: written in the cursor's channel)");
    }

    private void SetChordMode(string? chord)
    {
        ReleaseMidiNotes();
        _chordMode = chord;
        ShowArpMenu();
        SaveMidiSettings();
        SetStatus(chord is null ? "Chord mode off: a key plays itself" : $"Chord mode: each key plays a {chord.ToLowerInvariant()} chord on it");
    }

    private void ArpKeyDown(IReadOnlyList<int> notes, int volume)
    {
        var first = _arpKeys++ == 0;
        if (first)
        {
            _arpRecording = true;
            _arpFirst = true;
            _arpChannel = Pattern.CursorChannel;
            _arpVolume = volume;
            _arpLastRow = -1;
            _stepRow = Pattern.CursorRow;
        }
        TryEngine(() => ChiptuneSynth.ArpPress(_song, Pattern.Instrument, notes, volume));
        // every tick with the song stopped: the keys held as one cell at the cursor, the note and its 0xy
        if (_arpRows != 0 || !Pattern.EditMode || InstrumentPage.IsVisible || Pattern.PlayRow >= 0 || ChiptuneSynth.CountingIn) return;
        var held = _keyNotes.Values.Where(k => k.Arp).SelectMany(k => k.Notes);
        var (root, param) = Arpeggiator.Effect(held, _arpOrder);
        Pattern.WriteNote(_stepRow, _arpChannel, root, volume, advance: first, undo: first);
        Pattern.WriteArpeggio(_stepRow, _arpChannel, param);
        _arpRecording = false;                                  // (nothing more to write while they are held)
    }

    private int _stepRow;                                   // every tick, the song stopped: the row its cell went in

    private void ArpKeyUp(IReadOnlyList<int> notes)
    {
        ChiptuneSynth.ArpRelease(notes);
        if (--_arpKeys > 0) return;
        _arpKeys = 0;
        // all let go while it records: a note-off at the row playing (the row after if its last note is on it)
        if (_arpRecording && !_arpFirst && _midiWriting.NoteOffs && Recording(Pattern.PlayRow) && _arpLastRow >= 0)
            Pattern.WriteLetGo(Pattern.PlayRow == _arpLastRow ? Pattern.PlayRow + 1 : Pattern.PlayRow, _arpChannel);
        _arpRecording = false;
    }

    private void OnArpStepped(int note, int row, int param) => Dispatcher.UIThread.Post(() => ArpStepped(note, row, param));

    // A note the arpeggiator played: while the song plays in edit mode, written on its row; every tick (param ≥ 0) its
    // 0xy with it, and on each row it goes on
    private void ArpStepped(int note, int row, int param)
    {
        if (row >= 0) row += _playedRow;                        // (a loop inside a place: the player counts from its first row)
        if (!_arpRecording || !Recording(row)) return;
        if (note >= 0) Pattern.WriteNote(row, _arpChannel, note, _arpVolume, advance: false, undo: _arpFirst);
        if (param >= 0) Pattern.WriteArpeggio(row, _arpChannel, param, undo: _arpFirst && note < 0);
        _arpFirst = false;
        _arpLastRow = row;
    }

    // Whether a note at row of the song playing goes into the pattern shown (edit mode, its row near the one shown)
    private bool Recording(int row) =>
        row >= 0 && Pattern.EditMode && !InstrumentPage.IsVisible && Pattern.PlayRow >= 0 && Math.Abs(row - Pattern.PlayRow) <= 4
        && !ChiptuneSynth.CountingIn;
}
