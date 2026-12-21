using Avalonia.Controls;
using Avalonia.Interactivity;
using Avalonia.Threading;
using Nova68.Core.Midi;

namespace Nova68.Editor.Music;

// MIDI: the notes of a keyboard or of pads played with the instrument chosen, several at once, and in edit mode
// written into the pattern (MidiWriting); the knobs and faders of the instrument page linked to a controller's
// (the right button on one: Link to a MIDI Control…, then a knob turned on the controller). A program change
// chooses the instrument of its number; two buttons of the controller may be linked to the next and the one before.
// A controller's pads may each play an instrument of their own, as a drum machine's (DrumPads).
public partial class TrackerWindow
{
    private MidiInput? _midi;
    private readonly MidiWriting _midiWriting = new();
    private readonly HashSet<int> _midiHeld = [];
    private readonly Dictionary<string, MidiTarget> _midiTargets = [];
    private List<MidiLink> _links = [];
    private bool _midiVelocity = true;
    private string? _learning;                              // the knob waiting for a MIDI control to be linked to it
    private readonly DrumPads _pads = new();
    private bool _padLearning;                              // waiting for the first pad to be struck
    private readonly Dictionary<int, int> _padNotes = [];   // a pad held: the note it plays
    private const int PadVoice = 1000;                      // (its live note's id: the pad's note + this, apart from keys')

    // What a MIDI control turns: a knob or fader (to the control's value), or a button's (pressed: a value above 0)
    private sealed record MidiTarget(string Label, Action<double> Turn, Action<string?> ShowLink, bool Button = false);

    private const string NextInstrument = "instrument+", InstrumentBefore = "instrument-";

    private void StartMidi()
    {
        var settings = Nova68.Editor.Settings.Load();
        _links = settings.MidiLinks;
        _midiVelocity = settings.MidiVelocity;
        _midiWriting.ChordChannels = Math.Clamp(settings.MidiChordChannels, 0, TrackerSong.MaxChannels);
        _midiWriting.NoteOffs = settings.MidiNoteOffs;
        _recordKnobs = settings.RecordKnobs;
        (_pads.On, _pads.Port, _pads.First, _pads.FirstInstrument) =
            (settings.MidiPads, settings.MidiPadPort, settings.MidiPadNote, Math.Max(1, settings.MidiPadInstrument));
        foreach (var item in MenuMidiChord.Items.OfType<MenuItem>())
            item.Click += (_, _) => ChordChannels(int.Parse((string)item.Tag!));
        StartArp(settings);
        MidiButton(MenuMidiNextInstrument, NextInstrument, "the next instrument", () => StepInstrument(1));
        MidiButton(MenuMidiInstrumentBefore, InstrumentBefore, "the instrument before", () => StepInstrument(-1));
        ShowMidiLinks();
        MidiMenu.SubmenuOpened += (_, _) => UpdateMidiMenu();
        _midi = MidiInput.Shared;
        if (_midi is null) return;
        _midi.Received += OnMidiReceived;
        Closed += (_, _) =>
        {
            _midi.Received -= OnMidiReceived;
            ChiptuneSynth.ArpStepped -= OnArpStepped;
            ReleaseMidiNotes();
        };
        if (_midi.Ports.Count > 0) SetStatus("MIDI: " + string.Join(", ", _midi.Ports));
    }

    private void OnMidiReceived(MidiMessage m) => Dispatcher.UIThread.Post(() => OnMidi(m));

    /// <summary>A MIDI message, as the tracker takes it (on the UI's thread).</summary>
    public void OnMidi(MidiMessage m)
    {
        if (m.IsNoteOn && _padLearning) LearnPads(m);
        else if ((m.IsNoteOn || m.IsNoteOff) && _pads.PadOf(m.Port, m.Data1) is var pad and >= 0)
        {
            if (m.IsNoteOn) PadOn(pad, m.Data1, m.Data2);
            else PadOff(m.Data1);
        }
        else if (m.IsNoteOn) MidiNoteOn(m.Data1, m.Data2);
        else if (m.IsNoteOff) MidiNoteOff(m.Data1);
        else if (m.IsProgram) ChooseInstrument(m.Data1 + 1, $" (program {m.Data1 + 1} from {m.Port})");
        else if (m.IsControl)
        {
            if (m.Data1 is 120 or 123) ReleaseMidiNotes();                  // all sound off, all notes off
            else if (_learning is { } key) Link(key, m);
            else if (_links.Find(l => l.Port == m.Port && l.Channel == m.Channel && l.Control == m.Data1) is { } link
                     && _midiTargets.TryGetValue(link.Knob, out var target))
                target.Turn(m.Data2 / 127.0);
        }
    }

    // A key pressed: heard beside the others held, and in edit mode written (not on the instrument page). In chord
    // mode it is the chord chosen on it; with the arpeggiator on its notes go to it, played one at a time
    private void MidiNoteOn(int key, int velocity)
    {
        if (key > 119 || CurrentInstrument is null || _midiHeld.Contains(key)) return;
        var volume = _midiVelocity ? Math.Clamp((velocity * 64 + 63) / 127, 1, 64) : -1;
        var notes = MidiChords.Of(_chordMode, key);
        var arp = _arpOrder != ArpOrder.Off;
        _midiHeld.Add(key);
        _keyNotes[key] = (notes, arp);
        foreach (var n in notes) _piano?.Show(n, true);
        if (arp)
        {
            ArpKeyDown(notes, volume);
            return;
        }
        foreach (var n in notes) TryEngine(() => ChiptuneSynth.TrackLiveNote(_song, Pattern.Instrument, n, volume, n));
        if (!Pattern.EditMode || InstrumentPage.IsVisible) return;
        if (ChiptuneSynth.CountingIn) return;                  // (heard; a key struck in its last row goes at the start)
        foreach (var n in notes) WriteMidiNote(n, volume);
    }

    // A note of a key (or of its chord) written where MidiWriting says
    private void WriteMidiNote(int note, int volume)
    {
        var instrument = Pattern.Instrument;
        var place = _midiWriting.Press(note, Environment.TickCount64, Pattern.CursorRow, Pattern.CursorChannel,
            Pattern.PlayRow, _song.Channels, c => Pattern.ChannelFreeFor(c, instrument), Pattern.SoundsAt);
        if (place.Channel < 0)
        {
            SetStatus($"No channel left for {TrackerCell.NoteName(note)}: MIDI → Chord Channels, or a channel free to the right " +
                      "(empty, or with this instrument's notes only)");
            return;
        }
        foreach (var c in place.LetGo) Pattern.WriteNoteOff(place.Row, c, undo: false);
        Pattern.WriteNote(place.Row, place.Channel, note, volume, place.Advance, undo: place.First);
    }

    // MIDI → Chord Channels: how many channels a chord takes (0: as many as are free to the right)
    private void ChordChannels(int count)
    {
        _midiWriting.ChordChannels = count;
        UpdateMidiMenu();
        SaveMidiSettings();
        SetStatus(count switch
        {
            0 => "A chord takes as many channels as are free to the right of the cursor's",
            1 => "One note a row: a chord's other keys are heard, not written",
            _ => $"A chord takes {count} channels: the cursor's and the {count - 1} free to the right of it",
        });
    }

    // A key let go: while the song plays, in edit mode, a note-off at the row playing (MIDI → Letting Go Writes a Note-Off)
    private void MidiNoteOff(int key)
    {
        if (!_midiHeld.Remove(key)) return;
        var (notes, arp) = _keyNotes.Remove(key, out var held) ? held : ([key], false);
        foreach (var n in notes) _piano?.Show(n, false);
        if (arp)
        {
            ArpKeyUp(notes);
            return;
        }
        var writing = Pattern.EditMode && !InstrumentPage.IsVisible;
        foreach (var n in notes)
        {
            if (_midiWriting.Release(n, writing ? Pattern.PlayRow : -1) is var (row, channel)) Pattern.WriteLetGo(row, channel);
            ChiptuneSynth.TrackLiveRelease(n);
        }
    }

    // Every key let go at once (all notes off, the window closed): heard so, nothing written
    private void ReleaseMidiNotes()
    {
        _midiWriting.Clear();
        _arpRecording = false;
        foreach (var key in _midiHeld.ToList()) MidiNoteOff(key);
        foreach (var key in _padNotes.Keys.ToList()) PadOff(key);
    }

    // ── Drum pads: each an instrument of its own ─────────────────────

    // A pad struck: its instrument heard at its own note, and in edit mode written in that instrument's channel
    private void PadOn(int pad, int key, int velocity)
    {
        // A kit chosen, or pad 1's instrument a kit: the pads its sounds; otherwise each pad an instrument
        var kitNumber = PadKit();
        var kit = kitNumber > 0;
        var instrument = kit ? kitNumber : _pads.InstrumentOf(pad);
        if (instrument > _song.Instruments.Count)
        {
            SetStatus($"Pad {pad + 1} plays instrument {instrument:X2}: the song has {_song.Instruments.Count}");
            return;
        }
        if (kit && pad >= _song.Instruments[instrument - 1].Kit!.Count)
        {
            SetStatus($"Pad {pad + 1}: the kit has {_song.Instruments[instrument - 1].Kit!.Count} sounds");
            return;
        }
        if (_padNotes.ContainsKey(key)) return;
        var note = kit ? Nova68.Music.Kits.FirstNote + pad : DrumPads.KitNote(_song, instrument, (Pattern.Octave + 1) * 12);
        var volume = _midiVelocity ? Math.Clamp((velocity * 64 + 63) / 127, 1, 64) : -1;
        _padNotes[key] = note;
        TryEngine(() => ChiptuneSynth.TrackLiveNote(_song, instrument, note, volume, PadVoice + key));
        if (!Pattern.EditMode || InstrumentPage.IsVisible || ChiptuneSynth.CountingIn) return;
        // each sound its channel: an instrument's, or of a kit its sound's (then the first empty one)
        var place = _midiWriting.PadPress(Environment.TickCount64, Pattern.CursorRow, Pattern.CursorChannel, Pattern.PlayRow, _song.Channels,
            c => kit ? Pattern.ChannelOf(c, instrument, note) : Pattern.ChannelOf(c, instrument),
            c => kit ? Pattern.ChannelEmpty(c) : Pattern.ChannelFreeFor(c, instrument));
        if (place.Channel < 0)
        {
            SetStatus($"No channel left for pad {pad + 1} ({_song.Instruments[instrument - 1].Name}): one empty to the right of the cursor, or its own");
            return;
        }
        Pattern.WriteNote(place.Row, place.Channel, note, volume, place.Advance, undo: place.First, instrument: instrument);
    }

    // A pad let go: its sound let go (nothing written: a drum dies away of itself)
    private void PadOff(int key)
    {
        if (!_padNotes.Remove(key)) return;
        ChiptuneSynth.TrackLiveRelease(PadVoice + key);
    }

    // The first pad struck after Learn the First Pad: it and the 15 notes above it on its controller are the pads, on
    private void LearnPads(MidiMessage m)
    {
        _padLearning = false;
        (_pads.Port, _pads.First, _pads.On) = (m.Port, m.Data1, true);
        SaveMidiSettings();
        UpdateMidiMenu();
        SetStatus($"Drum pads: {DescribePads()}");
        PadOn(0, m.Data1, m.Data2);
    }

    // The kit the pads play: the instrument chosen if it is one, else pad 1's if it is one; 0: none (each pad an
    // instrument of its own)
    private int PadKit()
    {
        bool IsKit(int n) => n >= 1 && n <= _song.Instruments.Count && _song.Instruments[n - 1].IsKit;
        return IsKit(Pattern.Instrument) ? Pattern.Instrument : IsKit(_pads.FirstInstrument) ? _pads.FirstInstrument : 0;
    }

    private string DescribePads() =>
        $"{TrackerCell.NoteName(_pads.First)} – {TrackerCell.NoteName(_pads.First + DrumPads.Count - 1)} on {_pads.Port} play " +
        (PadKit() is var kit and > 0
            ? $"the kit {kit:X2} {_song.Instruments[kit - 1].Name}"
            : $"instruments {_pads.FirstInstrument:X2} – {_pads.FirstInstrument + DrumPads.Count - 1:X2}");

    private void MenuMidiPadsOn_OnClick(object? sender, RoutedEventArgs e)
    {
        if (!_pads.Learned)
        {
            MenuMidiPadsLearn_OnClick(sender, e);
            return;
        }
        _pads.On = !_pads.On;
        foreach (var key in _padNotes.Keys.ToList()) PadOff(key);
        UpdateMidiMenu();
        SaveMidiSettings();
        SetStatus(_pads.On ? $"Drum pads: {DescribePads()}" : "The pads play notes of the instrument chosen, as keys do");
    }

    private void MenuMidiPadsLearn_OnClick(object? sender, RoutedEventArgs e)
    {
        _midi?.Rescan();
        if (_midi is not { Ports.Count: > 0 })
        {
            SetStatus("No MIDI controller is plugged in");
            return;
        }
        _padLearning = true;
        SetStatus(PadKit() is var kit and > 0
            ? $"Strike the first pad (the one that is to play the first sound of the kit {kit:X2}; Esc: not)"
            : $"Strike the first pad (the one that is to play instrument {_pads.FirstInstrument:X2}; Esc: not)");
    }

    private void MenuMidiPadsFrom_OnClick(object? sender, RoutedEventArgs e)
    {
        _pads.FirstInstrument = Math.Max(1, Pattern.Instrument);
        UpdateMidiMenu();
        SaveMidiSettings();
        SetStatus(_pads.Learned ? $"Drum pads: {DescribePads()}" : $"Pad 1 plays instrument {_pads.FirstInstrument:X2}: MIDI → Drum Pads → Learn the First Pad");
    }

    // ── The instrument chosen from the controller ────────────────────

    // A program change, or a button linked: the instrument of number n (from 1), if the song has it
    private void ChooseInstrument(int n, string how = "")
    {
        if (n < 1 || n > _song.Instruments.Count)
        {
            SetStatus($"No instrument {n:X2}{how}: the song has {_song.Instruments.Count}");
            return;
        }
        InstrumentList.SelectedIndex = n - 1;
        SetStatus($"Instrument {n:X2} {_song.Instruments[n - 1].Name}{how}");
    }

    private void StepInstrument(int by)
    {
        var count = _song.Instruments.Count;
        if (count > 0) ChooseInstrument((Pattern.Instrument - 1 + by + count) % count + 1);
    }

    // A menu item of the MIDI menu that links a button of the controller to what it does, its link shown in its header
    private void MidiButton(MenuItem item, string key, string label, Action press)
    {
        var header = (string)item.Header!;
        _midiTargets[key] = new MidiTarget(label, v => { if (v > 0) press(); },
            link => item.Header = link is null ? header : $"{header.TrimEnd('…')} ({link})", Button: true);
        item.Click += (_, _) => StartLearning(key);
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
        var target = _midiTargets[key];
        SetStatus(target.Button
            ? $"Press the button on your controller that is to choose {target.Label} (Esc: not)"
            : $"Turn the knob on your controller that is to turn {target.Label} (Esc: not)");
    }

    // Esc while a knob waits for its control (or the pads for their first): it does not wait any more (true if it waited)
    private bool StopLearning()
    {
        if (_padLearning)
        {
            _padLearning = false;
            SetStatus("The pads not learned");
            return true;
        }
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
        if (target.Button)
        {
            SetStatus($"{Describe(link)} chooses {target.Label}");
            return;
        }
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
        settings.MidiChordChannels = _midiWriting.ChordChannels;
        settings.MidiNoteOffs = _midiWriting.NoteOffs;
        settings.RecordKnobs = _recordKnobs;
        settings.MidiArp = _arpOrder.ToString();
        settings.MidiArpOctaves = _arpOctaves;
        settings.MidiArpRows = _arpRows;
        settings.MidiChordMode = _chordMode ?? "Off";
        (settings.MidiPads, settings.MidiPadPort, settings.MidiPadNote, settings.MidiPadInstrument) =
            (_pads.On, _pads.Port, _pads.First, _pads.FirstInstrument);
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
        MenuMidiNoteOffs.IsChecked = _midiWriting.NoteOffs;
        MenuMidiRecordKnobs.IsChecked = _recordKnobs;
        ShowArpMenu();
        MenuMidiUnlink.IsEnabled = _links.Count > 0;
        MenuMidiPadsOn.IsChecked = _pads.On && _pads.Learned;
        MenuMidiPadsInfo.Header = _pads.Learned ? DescribePads() : $"Not learned yet (pad 1: instrument {_pads.FirstInstrument:X2})";
        foreach (var item in MenuMidiChord.Items.OfType<MenuItem>())
            item.IsChecked = int.Parse((string)item.Tag!) == _midiWriting.ChordChannels;
    }

    private void MenuMidiVelocity_OnClick(object? sender, RoutedEventArgs e)
    {
        _midiVelocity = !_midiVelocity;
        MenuMidiVelocity.IsChecked = _midiVelocity;
        SaveMidiSettings();
    }

    private void MenuMidiNoteOffs_OnClick(object? sender, RoutedEventArgs e)
    {
        _midiWriting.NoteOffs = !_midiWriting.NoteOffs;
        MenuMidiNoteOffs.IsChecked = _midiWriting.NoteOffs;
        MenuMidiRecordKnobs.IsChecked = _recordKnobs;
        ShowArpMenu();
        SaveMidiSettings();
        SetStatus(_midiWriting.NoteOffs
            ? "A key let go while the song plays writes a note-off (===) at the row playing"
            : "A key let go writes nothing: a note sounds until the next one in its channel");
    }

    private void MenuMidiUnlink_OnClick(object? sender, RoutedEventArgs e)
    {
        _links.Clear();
        SaveMidiSettings();
        ShowMidiLinks();
        SetStatus("No knob or button is linked to a MIDI control now");
    }
}
