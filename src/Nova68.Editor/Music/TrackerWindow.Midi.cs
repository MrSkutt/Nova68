using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Threading;
using Nova68.Core.Midi;

namespace Nova68.Editor.Music;

// MIDI: the notes of a keyboard or of pads played with the instrument chosen, several at once, and in edit mode
// written into the pattern (MidiWriting); the knobs and faders of the instrument page linked to a controller's
// (the right button on one: Link to a MIDI Control…, then a knob turned on the controller).
public partial class TrackerWindow
{
    private MidiInput? _midi;
    private readonly MidiWriting _midiWriting = new();
    private readonly HashSet<int> _midiHeld = [];
    private readonly Dictionary<string, MidiTarget> _midiTargets = [];
    private List<MidiLink> _links = [];
    private bool _midiVelocity = true;
    private string? _learning;                              // the knob waiting for a MIDI control to be linked to it

    private sealed record MidiTarget(string Label, Action<double> Turn, Action<string?> ShowLink);

    private void StartMidi()
    {
        var settings = Nova68.Editor.Settings.Load();
        _links = settings.MidiLinks;
        _midiVelocity = settings.MidiVelocity;
        ShowMidiLinks();
        MidiMenu.SubmenuOpened += (_, _) => UpdateMidiMenu();
        _midi = MidiInput.Shared;
        if (_midi is null) return;
        _midi.Received += OnMidiReceived;
        Closed += (_, _) =>
        {
            _midi.Received -= OnMidiReceived;
            ReleaseMidiNotes();
        };
        if (_midi.Ports.Count > 0) SetStatus("MIDI: " + string.Join(", ", _midi.Ports));
    }

    private void OnMidiReceived(MidiMessage m) => Dispatcher.UIThread.Post(() => OnMidi(m));

    /// <summary>A MIDI message, as the tracker takes it (on the UI's thread).</summary>
    public void OnMidi(MidiMessage m)
    {
        if (m.IsNoteOn) MidiNoteOn(m.Data1, m.Data2);
        else if (m.IsNoteOff) MidiNoteOff(m.Data1);
        else if (m.IsControl)
        {
            if (m.Data1 is 120 or 123) ReleaseMidiNotes();                  // all sound off, all notes off
            else if (_learning is { } key) Link(key, m);
            else if (_links.Find(l => l.Port == m.Port && l.Channel == m.Channel && l.Control == m.Data1) is { } link
                     && _midiTargets.TryGetValue(link.Knob, out var target))
                target.Turn(m.Data2 / 127.0);
        }
    }

    // A key pressed: heard beside the others held, and in edit mode written (not on the instrument page)
    private void MidiNoteOn(int note, int velocity)
    {
        if (note > 119 || CurrentInstrument is null) return;
        var volume = _midiVelocity ? Math.Clamp((velocity * 64 + 63) / 127, 1, 64) : -1;
        _midiHeld.Add(note);
        TryEngine(() => ChiptuneSynth.TrackLiveNote(_song, Pattern.Instrument, note, volume, note));
        _piano?.Show(note, true);
        if (!Pattern.EditMode || InstrumentPage.IsVisible) return;
        var (row, channel, advance) = _midiWriting.Press(note, Environment.TickCount64, Pattern.CursorRow,
            Pattern.CursorChannel, Pattern.PlayRow, _song.Channels);
        Pattern.WriteNote(row, channel, note, volume, advance);
    }

    private void MidiNoteOff(int note)
    {
        _midiWriting.Release(note);
        if (!_midiHeld.Remove(note)) return;
        ChiptuneSynth.TrackLiveRelease(note);
        _piano?.Show(note, false);
    }

    private void ReleaseMidiNotes()
    {
        foreach (var note in _midiHeld.ToList()) MidiNoteOff(note);
        _midiWriting.Clear();
    }

    // ── Knobs linked to a controller's ───────────────────────────────

    // A knob or fader of the instrument page that a MIDI control can turn: its menu on the right button
    private void MidiTargetFor(Control control, string key, string label, Action<double> turn, Action<string?> showLink)
    {
        _midiTargets[key] = new MidiTarget(label, turn, showLink);
        var learn = new MenuItem();
        var unlink = new MenuItem();
        learn.Click += (_, _) => StartLearning(key);
        unlink.Click += (_, _) => Unlink(key);
        var menu = new ContextMenu { Items = { learn, unlink } };
        menu.Opening += (_, _) =>
        {
            var link = _links.Find(l => l.Knob == key);
            learn.Header = link is null ? "Link to a MIDI Control…" : "Link to Another MIDI Control…";
            unlink.Header = link is null ? "" : $"Unlink ({Describe(link)})";
            unlink.IsVisible = link is not null;
        };
        control.ContextMenu = menu;
    }

    private void StartLearning(string key)
    {
        _midi?.Rescan();
        if (_midi is not { Ports.Count: > 0 })
        {
            SetStatus("No MIDI controller is plugged in");
            return;
        }
        _learning = key;
        SetStatus($"Turn the knob on your controller that is to turn {_midiTargets[key].Label} (Esc: not)");
    }

    // Esc while a knob waits for its control: it does not wait any more (true if it waited)
    private bool StopLearning()
    {
        if (_learning is null) return false;
        _learning = null;
        SetStatus("Not linked");
        return true;
    }

    // The control of message m linked to the knob waiting: a control turns one knob, a knob is turned by one control
    private void Link(string key, MidiMessage m)
    {
        _learning = null;
        _links.RemoveAll(l => l.Knob == key || (l.Port == m.Port && l.Channel == m.Channel && l.Control == m.Data1));
        var link = new MidiLink(m.Port, m.Channel, m.Data1, key);
        _links.Add(link);
        SaveMidiSettings();
        ShowMidiLinks();
        var target = _midiTargets[key];
        SetStatus($"{target.Label} is turned by {Describe(link)}");
        target.Turn(m.Data2 / 127.0);
    }

    private void Unlink(string key)
    {
        _links.RemoveAll(l => l.Knob == key);
        SaveMidiSettings();
        ShowMidiLinks();
    }

    private void ShowMidiLinks()
    {
        foreach (var (key, target) in _midiTargets)
            target.ShowLink(_links.Find(l => l.Knob == key) is { } link ? Describe(link) : null);
    }

    private static string Describe(MidiLink link) =>
        $"CC {link.Control}{(link.Channel > 0 ? $" on channel {link.Channel + 1}" : "")}, {link.Port}";

    private void SaveMidiSettings()
    {
        var settings = Nova68.Editor.Settings.Load();
        settings.MidiLinks = _links;
        settings.MidiVelocity = _midiVelocity;
        settings.Save();
    }

    // ── The MIDI menu ────────────────────────────────────────────────

    private void UpdateMidiMenu()
    {
        _midi?.Rescan();
        var ports = _midi?.Ports ?? [];
        MenuMidiPorts.ItemsSource = (ports.Count == 0 ? ["None found: plug one in"] : ports)
            .Select(p => new MenuItem { Header = p, IsEnabled = false }).ToList();
        MenuMidiVelocity.IsChecked = _midiVelocity;
        MenuMidiUnlink.IsEnabled = _links.Count > 0;
    }

    private void MenuMidiVelocity_OnClick(object? sender, RoutedEventArgs e)
    {
        _midiVelocity = !_midiVelocity;
        MenuMidiVelocity.IsChecked = _midiVelocity;
        SaveMidiSettings();
    }

    private void MenuMidiUnlink_OnClick(object? sender, RoutedEventArgs e)
    {
        _links.Clear();
        SaveMidiSettings();
        ShowMidiLinks();
        SetStatus("No knob is linked to a MIDI control now");
    }
}
