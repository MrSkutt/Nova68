using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using Avalonia.VisualTree;

namespace Nova68.Editor.Music;

// The tracker: write music for the synth in patterns with notes and effects, as in ProTracker.
// The song is saved as .amostrk and played in BASIC with TRACK LOAD and TRACK PLAY.
public partial class TrackerWindow : Window
{
    private enum PlayMode { None, Song, Pattern }

    private TrackerSong _song;
    private string? _path;
    private string? _importedFrom;                      // a module made this song, not saved yet: its file (never written)
    private bool _dirty;
    private bool _loading;          // true while the controls are being filled in, so their events do not count as changes
    private bool _forceClose;
    private int _orderPos;
    private PlayMode _playMode;

    // Undo: the whole song as JSON before each change
    private readonly List<string> _undo = new();
    private readonly List<string> _redo = new();
    private const int MaxUndo = 200;
    private string? _lastUndoKey;
    private DateTime _lastUndoTime;

    private readonly DispatcherTimer _timer;
    private readonly List<Action> _instrumentRefresh = new();
    private readonly List<InstrumentGraph> _graphs = new();
    private TextBox? _tableBox;
    private TextBlock? _instrumentHeading;
    private readonly Dictionary<Key, int> _pageNotes = new();   // keys held on the instrument page → channel
    private readonly Dictionary<Key, int> _pageNoteValues = new();   // … and → the note they play

    private const string KeyHelp =
        "Z–M, Q–P: notes · 1: note off · Space: edit on/off · F5 song · F6 pattern · F7 from cursor · Esc stop · " +
        "F1/F2 octave · F3 pattern · F4 instrument · F8 arrange · Shift+arrows select · Cmd+C/X/V · Cmd+↑/↓ transpose · Cmd+I / Cmd+Backspace rows · Cmd+Z undo";

    public TrackerWindow()
    {
        InitializeComponent();
        UseEditorTheme();
        Nova68.Editor.Palette.Changed += UseEditorTheme;
        Closed += (_, _) => Nova68.Editor.Palette.Changed -= UseEditorTheme;
        _song = CreateNewSong();

        // A song or a module dropped on the window: opened, as in NovaOS's tracker
        DragDrop.SetAllowDrop(this, true);
        AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = DroppedSong(e) is null ? DragDropEffects.None : DragDropEffects.Copy);
        AddHandler(DragDrop.DropEvent, async (_, e) =>
        {
            if (DroppedSong(e) is not { } path || !await ConfirmDiscardAsync()) return;
            await LoadFile(path);
        });

        Scopes.Pattern = Pattern;
        Pattern.BeforeEdit += () => PushUndo();
        Pattern.Edited += SongChanged;
        Pattern.NotePreview += (ch, note) => TryEngine(() => ChiptuneSynth.TrackPreview(_song, Pattern.Instrument, note, ch));
        Pattern.NoteRelease += ChiptuneSynth.TrackPreviewRelease;
        Pattern.MuteChanged += ApplyMutes;
        Pattern.NoteLabel = KitLabel;
        Pattern.Command += OnPatternCommand;
        InitArrange();

        OrderList.SelectionChanged += (_, _) =>
        {
            if (_loading || OrderList.SelectedIndex < 0) return;
            SelectOrder(OrderList.SelectedIndex);
            // While the song plays, a click on a position goes on playing from there
            if (_playMode == PlayMode.Song) PlaySongAt(_orderPos, 0);
            KeepTypingFocus();
        };
        InstrumentList.SelectionChanged += (_, _) =>
        {
            if (_loading || InstrumentList.SelectedIndex < 0) return;
            Pattern.Instrument = InstrumentList.SelectedIndex + 1;
            KitOctave();
            RefreshInstrumentPanel();
            RefreshArrange();
            KeepTypingFocus();
        };

        InstrumentList.DoubleTapped += (_, _) => ShowInstrumentPage(true);
        InstrumentKeys.PointerPressed += (_, _) => InstrumentKeys.Focus();
        InstrumentKeys.KeyDown += InstrumentKeys_OnKeyDown;
        InstrumentKeys.KeyUp += InstrumentKeys_OnKeyUp;
        InstrumentKeys.LostFocus += (_, _) => ReleasePageNotes();

        TitleBox.TextChanged += (_, _) =>
        {
            // TextChanged can arrive later, so compare with the song
            if (_loading || (TitleBox.Text ?? "") == _song.Title) return;
            PushUndo("title");
            _song.Title = TitleBox.Text ?? "";
            SongChanged();
        };
        SpeedBox.ValueChanged += (_, _) =>
        {
            if (_loading || SpeedBox.Value == null) return;
            PushUndo("speed");
            _song.Speed = (int)SpeedBox.Value;
            SongChanged();
        };
        TempoBox.ValueChanged += (_, _) =>
        {
            if (_loading || TempoBox.Value == null) return;
            PushUndo("tempo");
            _song.Tempo = (int)TempoBox.Value;
            SongChanged();
        };
        ChannelsBox.ValueChanged += async (_, e) =>
        {
            if (_loading || ChannelsBox.Value == null) return;
            int channels = (int)ChannelsBox.Value;
            if (channels == _song.Channels) return;
            if (channels < _song.Channels && !await ConfirmFewerChannelsAsync(channels))
            {
                _loading = true;
                ChannelsBox.Value = _song.Channels;
                _loading = false;
                return;
            }
            PushUndo("channels");
            _song.Channels = channels;
            Pattern.ChannelsChanged();
            SongChanged();
        };
        OctaveBox.ValueChanged += (_, _) => Pattern.Octave = (int)(OctaveBox.Value ?? 4);
        StepBox.ValueChanged += (_, _) => Pattern.EditStep = (int)(StepBox.Value ?? 1);
        RowsBox.ValueChanged += (_, _) =>
        {
            if (_loading || RowsBox.Value == null) return;
            var pat = _song.Patterns[Pattern.PatternIndex];
            int rows = (int)RowsBox.Value;
            if (rows == pat.Rows) return;
            PushUndo("rows");
            pat.Resize(rows);
            Pattern.SetCursor(Math.Min(Pattern.CursorRow, rows - 1), Pattern.CursorChannel, Pattern.CursorColumn);
            SongChanged();
        };

        NumberBox(SpeedBox, () => _song.Speed);
        NumberBox(TempoBox, () => _song.Tempo);
        NumberBox(OctaveBox, () => Pattern.Octave);
        NumberBox(StepBox, () => Pattern.EditStep);
        NumberBox(ChannelsBox, () => _song.Channels);
        NumberBox(RowsBox, () => _song.Patterns[Pattern.PatternIndex].Rows);

        BuildMenu();
        BuildInstrumentPanel();
        StartMidi();
        StartMetronome();
        AddHandler(KeyDownEvent, OnWindowKeyDown, RoutingStrategies.Bubble);
        Closing += OnClosing;
        Closed += (_, _) =>
        {
            _timer?.Stop();
            ChiptuneSynth.TrackStop();
            ChiptuneSynth.TrackPreviewStop();
            for (int c = 1; c <= TrackerSong.MaxChannels; c++) ChiptuneSynth.SetTrackMute(c, false);
        };

        _timer = new DispatcherTimer(TimeSpan.FromMilliseconds(30), DispatcherPriority.Background, (_, _) => UpdatePlayback());
        _timer.Start();

        OctaveBox.Value = 4;
        StepBox.Value = 1;
        LoadSongIntoUi();
        Opened += (_, _) => Pattern.Focus();
    }

    // The colours of the editor's theme, under the names the tracker's controls look up
    private void UseEditorTheme()
    {
        void Set(string key, Color c) => Resources[key] = new SolidColorBrush(c);
        Set("AmosWindowBg", Nova68.Editor.Palette.Background);
        Set("AmosPanelBg", Nova68.Editor.Palette.Panel);
        Set("AmosPanelBorder", Nova68.Editor.Palette.Border);
        Set("AmosLabelFg", Nova68.Editor.Palette.PanelText);
        Set("AmosTitleFg", Nova68.Editor.Palette.Highlight);
        Set("AmosInputBg", Nova68.Editor.Palette.Background);
        Set("AmosInputFg", Nova68.Editor.Palette.Text);
        Set("AmosCanvasBg", Nova68.Editor.Palette.Background);
        Set("AmosButtonBg", Nova68.Editor.Palette.Mix(Nova68.Editor.Palette.Panel, Nova68.Editor.Palette.PanelText, 0.12));
        Set("AmosButtonFg", Nova68.Editor.Palette.PanelText);
        RequestedThemeVariant = Nova68.Editor.Palette.IsDark ? Avalonia.Styling.ThemeVariant.Dark : Avalonia.Styling.ThemeVariant.Light;
    }

    // ════════════════════════════════════════════════════════════════
    //  A new song with some ready-made instruments to start with
    // ════════════════════════════════════════════════════════════════

    private static TrackerSong CreateNewSong()
    {
        var song = new TrackerSong { Title = "New song", Speed = 6, Tempo = 125 };
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Lead", Wave = "Pulse", Volume = 0.22, PulseWidth = 30, PwmDepth = 12, PwmRate = 1.5,
            Attack = 5, Decay = 150, Sustain = 60, Release = 120, Vibrato = 12, VibratoRate = 5
        });
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Bass", Wave = "Sawtooth", Volume = 0.25, Attack = 2, Decay = 0, Sustain = 100, Release = 50,
            Filter = "Low", Cutoff = 300, Resonance = 60, FilterEnvDepth = 1800, FilterEnvAttack = 2, FilterEnvDecay = 150
        });
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Chord", Wave = "Pulse", Volume = 0.1, PulseWidth = 25, Attack = 10, Decay = 400, Sustain = 35, Release = 200,
            Table = new() { "0", "+4", "+7" }, TableLoop = 0
        });
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Kick", Wave = "Triangle", Volume = 0.45, Attack = 0, Decay = 180, Sustain = 0, Release = 30,
            Table = new() { "SQUARE +24", "TRIANGLE +12", "+6", "+2", "-2", "-5", "-8", "-10", "-12" }
        });
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Snare", Wave = "Noise", Volume = 0.3, Attack = 0, Decay = 160, Sustain = 0, Release = 40,
            Table = new() { "NOISE +12", "TRIANGLE -5", "NOISE +10", "+8" }
        });
        song.Instruments.Add(new TrackerInstrument
        {
            Name = "Hihat", Wave = "Noise", Volume = 0.16, Attack = 0, Decay = 40, Sustain = 0, Release = 20,
            Filter = "High", Cutoff = 7000
        });
        return song;
    }

    // ════════════════════════════════════════════════════════════════
    //  Filling in the controls from the song
    // ════════════════════════════════════════════════════════════════

    private void LoadSongIntoUi(bool keepPositions = false)
    {
        _loading = true;
        try
        {
            TitleBox.Text = _song.Title;
            SpeedBox.Value = _song.Speed;
            TempoBox.Value = _song.Tempo;
            ChannelsBox.Value = _song.Channels;
            Pattern.Song = _song;
            Pattern.ChannelsChanged();
            if (!keepPositions)
            {
                _loop = null;                       // (another song: its places are not this loop's)
                _orderPos = 0;
                Pattern.Instrument = _song.Instruments.Count > 0 ? 1 : 0;
            }
            _orderPos = Math.Clamp(_orderPos, 0, _song.Order.Count - 1);
            Pattern.Instrument = Math.Clamp(Pattern.Instrument, _song.Instruments.Count > 0 ? 1 : 0, _song.Instruments.Count);
            RefreshOrderList();
            RefreshInstrumentList();
        }
        finally { _loading = false; }

        SelectOrder(_orderPos, keepPositions);
        RefreshInstrumentPanel();
        UpdateTitle();
        if (!keepPositions) TellCreators(another: true);
        UpdateStatus();
    }

    private void RefreshOrderList()
    {
        bool was = _loading;
        _loading = true;
        // "+": a channel plays a pattern of its own there
        OrderList.ItemsSource = _song.Order.Select((p, i) =>
            $"{i:D2}  pattern {p:D2}{(Enumerable.Range(0, _song.Channels).Any(c => _song.PatternAt(i, c) != p) ? " +" : "")}").ToList();
        OrderList.SelectedIndex = _orderPos;
        _loading = was;
        MenuLoop.IsChecked = LoopNow != null;       // (a place put in or taken out ends the loop)
    }

    private void RefreshInstrumentList()
    {
        bool was = _loading;
        _loading = true;
        InstrumentList.ItemsSource = _song.Instruments.Select((inst, i) => $"{i + 1:X2} {inst.Name}{(inst.IsKit ? " ▦" : "")}").ToList();
        InstrumentList.SelectedIndex = Pattern.Instrument - 1;
        _loading = was;
    }

    private void SelectOrder(int pos, bool keepRow = false)
    {
        _orderPos = Math.Clamp(pos, 0, _song.Order.Count - 1);
        int pattern = _song.Order[_orderPos];
        Pattern.PatternIndex = pattern;
        Pattern.Position = _orderPos;
        int rows = _song.Patterns[pattern].Rows;
        Pattern.SetCursor(keepRow ? Math.Min(Pattern.CursorRow, rows - 1) : 0, Pattern.CursorChannel, Pattern.CursorColumn);

        bool was = _loading;
        _loading = true;
        RowsBox.Value = rows;
        if (OrderList.SelectedIndex != _orderPos) OrderList.SelectedIndex = _orderPos;
        _loading = was;

        // If a pattern is playing while switching, play the new one instead
        if (_playMode == PlayMode.Pattern) TryEngine(() => ChiptuneSynth.TrackPlayPattern(Heard, pattern, 0, PositionToPlay));
        RefreshArrange();
    }

    // When channels have orders of their own, what the shown place plays (else the pattern itself)
    private int? PositionToPlay => _song.HasChannelOrder ? _orderPos : null;

    // Alt+arrows: the channel under the cursor plays the next or the previous pattern at this place;
    // Alt+N: a new pattern of its own, a copy of the column it plays
    private void ChangeChannelPattern(int delta)
    {
        int c = Pattern.CursorChannel;
        int now = _song.PatternAt(_orderPos, c);
        int next = now + delta;
        if (next < 0 || next >= _song.Patterns.Count) return;
        PushUndo();
        _song.SetPatternAt(_orderPos, c, next);
        ChannelPatternChanged(c);
    }

    private void NewChannelPattern()
    {
        int c = Pattern.CursorChannel;
        var from = _song.Patterns[_song.PatternAt(_orderPos, c)];
        int rows = _song.Patterns[_song.Order[_orderPos]].Rows;
        PushUndo();
        var copy = new TrackerPattern(rows);
        for (int r = 0; r < rows && r < from.Rows; r++) copy[r, c] = from[r, c];
        _song.Patterns.Add(copy);
        _song.SetPatternAt(_orderPos, c, _song.Patterns.Count - 1);
        ChannelPatternChanged(c);
    }

    private void ChannelPatternChanged(int c)
    {
        RefreshOrderList();
        SelectOrder(_orderPos, keepRow: true);
        SongChanged();
        int p = _song.PatternAt(_orderPos, c);
        SetStatus(p == _song.Order[_orderPos]
            ? $"Channel {c + 1} plays this place's pattern {p:D2}."
            : $"Channel {c + 1} plays pattern {p:D2} here (the place's own is {_song.Order[_orderPos]:D2}).");
        KeepTypingFocus();
    }

    // ════════════════════════════════════════════════════════════════
    //  Instrumentpanelen
    // ════════════════════════════════════════════════════════════════

    // (CurrentInstrument: the instrument chosen, or the sound chosen of a kit; TrackerWindow.Kit.cs)

    // The instrument page: a synth's front panel. The sound goes from left to right: the oscillators
    // make it, the filter shapes it, the amp envelope gives it its volume over time, the effects come
    // last. Under them what moves it (the LFOs, the table) and the sample, and a keyboard at the bottom.
    // The sections wrap onto more rows in a narrow window.
    private PianoKeys? _piano;

    private void BuildInstrumentPanel()
    {
        var front = new StackPanel { Spacing = 4 };
        InstrumentPanel.Children.Add(SynthLook.Panel(front));
        _instrumentHeading = new TextBlock();       // (the LCD shows the instrument)

        // ── The top: the machine's name, the LCD with the instrument, and the scope ──
        var top = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*,Auto"), Margin = new Thickness(0, 0, 0, 10) };
        var brand = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(2, 0, 26, 0) };
        brand.Children.Add(new TextBlock
        {
            Text = "NOVA 68", FontSize = 24, FontWeight = FontWeight.Black, LetterSpacing = 3,
            Foreground = new SolidColorBrush(SynthLook.Print),
        });
        brand.Children.Add(SynthLook.Printed("3 2 - V O I C E   S Y N T H", 9.5, dim: true));
        top.Children.Add(brand);

        var ink = new SolidColorBrush(Lcd.Ink);
        var lcdLine = new TextBlock { FontFamily = SynthLook.Mono, FontSize = 11.5, Foreground = ink };
        var name = new TextBox
        {
            FontFamily = SynthLook.Mono, FontSize = 16, FontWeight = FontWeight.Bold, Foreground = ink, CaretBrush = ink,
            Background = Brushes.Transparent, BorderThickness = new Thickness(0), Padding = new Thickness(0), MinHeight = 0,
            PlaceholderText = "NAME", PlaceholderForeground = new SolidColorBrush(Color.FromArgb(90, 29, 42, 20)),
        };
        name.Resources["TextControlBackgroundFocused"] = Brushes.Transparent;
        name.Resources["TextControlBackgroundPointerOver"] = Brushes.Transparent;
        name.Resources["TextControlForegroundFocused"] = ink;
        name.Resources["TextControlForegroundPointerOver"] = ink;
        name.TextChanged += (_, _) =>
        {
            if ((name.Text ?? "") != (CurrentInstrument?.Name ?? ""))
                EditInstrument("name", i => i.Name = name.Text ?? "", refreshList: true);
        };
        var lcdText = new StackPanel { Spacing = 0 };
        lcdText.Children.Add(lcdLine);
        lcdText.Children.Add(name);
        var lcd = new Lcd(lcdText) { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 18, 0), MaxWidth = 430, HorizontalAlignment = HorizontalAlignment.Left };
        Grid.SetColumn(lcd, 1);
        top.Children.Add(lcd);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            name.IsEnabled = inst != null;
            name.Text = inst?.Name ?? "";
            lcdLine.Text = inst == null ? "NO INSTRUMENT: ADD ONE"
                : $"INSTRUMENT {Pattern.Instrument:X2}  {LcdWave(inst)}  {(inst.Filter is "Off" or "" ? "NO FILTER" : $"{(inst.Ladder ? "303" : inst.Filter.ToUpperInvariant())} {inst.Cutoff:0} HZ")}";
        });
        var scope = new InstrumentScope
        {
            Channel = () => ChiptuneSynth.ChannelWithInstrument(Pattern.Instrument),
            Instrument = () => CurrentInstrument == null ? "" : $"{Pattern.Instrument:X2} {CurrentInstrument.Name}".ToUpperInvariant(),
            Width = 300,
        };
        Grid.SetColumn(scope, 2);
        top.Children.Add(scope);
        front.Children.Add(top);
        front.Children.Add(SynthLook.Printed("Play it with the note keys (Z–M, Q–P) or the keyboard at the bottom. Enter (Esc in the table) " +
                                             "leaves a box and goes back to playing. F3 goes back to the pattern.", 10, dim: true));
        BuildKitPanel(front);

        // Enter in a box (Esc in the table, where Enter makes a new line) goes back to playing notes.
        // handledEventsToo: the number box has used Enter to take the typed value by then.
        InstrumentPanel.AddHandler(KeyDownEvent, (_, e) =>
        {
            bool inTable = e.Source is Visual v && _tableBox != null && (v == _tableBox || _tableBox.IsVisualAncestorOf(v));
            if (e.Key == Key.Escape || (e.Key == Key.Enter && !inTable))
            {
                e.Handled = true;
                Dispatcher.UIThread.Post(() => InstrumentKeys.Focus(), DispatcherPriority.Input);
            }
        }, RoutingStrategies.Bubble, handledEventsToo: true);

        var cards = new WrapPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 12, 0, 0) };
        front.Children.Add(cards);

        // ── OSCILLATOR 1 ──
        var osc = Card(cards, "Oscillator 1", 336);
        AddGraph(osc, new WaveGraph { Mixed = true });
        AddChoice(osc, new[] { "Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise", "Sample" },
            new[] { "PULSE", "SQUARE", "TRI", "SAW", "SINE", "NOISE", "SAMPLE" }, i => i.Wave, (i, v) => i.Wave = v, "wave");
        // The SID's combined waves (the waves ANDed: thin, nasal, buzzing)
        AddChoice(osc, new[] { "PulseSaw", "PulseTri", "SawTri", "PulseSawTri" },
            new[] { "P+SAW", "P+TRI", "SAW+TRI", "P+S+T" }, i => i.Wave, (i, v) => i.Wave = v, "wave");
        var o1 = KnobRow(osc);
        AddKnob(o1, "VOLUME", 0, 1, i => i.Volume, (i, v) => i.Volume = v, "volume", "0.00", step: 0.01);
        AddKnob(o1, "WIDTH", 1, 99, i => i.PulseWidth, (i, v) => i.PulseWidth = v, "width", unit: "%", step: 1);
        AddKnob(o1, "PWM", 0, 49, i => i.PwmDepth, (i, v) => i.PwmDepth = v, "pwm", unit: "%", step: 1);
        AddKnob(o1, "PWM RATE", 0, 20, i => i.PwmRate, (i, v) => i.PwmRate = v, "pwm rate", "0.0", "Hz", step: 0.1);

        // ── OSCILLATOR 2 ──
        var osc2 = Card(cards, "Oscillator 2", 290);
        AddChoice(osc2, new[] { "Off", "Pulse", "Square", "Triangle", "Sawtooth", "Sine", "Noise" },
            new[] { "OFF", "PULSE", "SQUARE", "TRI", "SAW", "SINE", "NOISE" }, i => i.Osc2Wave ?? "Off", (i, v) => i.Osc2Wave = v, "osc2 wave");
        // MIX: heard with oscillator 1; RING and SYNC: it changes oscillator 1 (as the SID's ring
        // modulation and hard sync) and is not heard itself, so its wave does not matter
        AddSubHeading(osc2, "MODE");
        AddChoice(osc2, new[] { "Mix", "Ring", "Sync" }, new[] { "MIX", "RING", "SYNC" },
            i => i.Osc2Mode ?? "Mix", (i, v) => i.Osc2Mode = v, "osc2 mode");
        var o2 = KnobRow(osc2);
        AddKnob(o2, "SEMI", -24, 24, i => i.Osc2Semitones, (i, v) => i.Osc2Semitones = v, "osc2 semi", "+0;-0;0", bipolar: true, step: 1);
        AddKnob(o2, "DETUNE", -100, 100, i => i.Osc2Detune, (i, v) => i.Osc2Detune = v, "osc2 detune", "+0;-0;0", "c", bipolar: true, step: 1);
        AddKnob(o2, "MIX", 0, 100, i => i.Osc2Mix, (i, v) => i.Osc2Mix = v, "osc2 mix", unit: "%", step: 1);
        AddSubHeading(osc2, "RING AND SYNC FROM ANOTHER CHANNEL");
        var o3 = KnobRow(osc2);
        AddKnob(o3, "RING", 0, 8, i => i.Ring, (i, v) => i.Ring = (int)v, "ring", step: 1);
        ((Knob)((WrapPanel)o3.Children[0]).Children[^1]).ValueText = v => v < 1 ? "OFF" : $"CH {v:0}";
        AddKnob(o3, "SYNC", 0, 8, i => i.Sync, (i, v) => i.Sync = (int)v, "sync", step: 1);
        ((Knob)((WrapPanel)o3.Children[0]).Children[^1]).ValueText = v => v < 1 ? "OFF" : $"CH {v:0}";

        // ── FILTER ──
        var filter = Card(cards, "Filter", 290);
        AddGraph(filter, new FilterGraph());
        // 303: the low-pass a ladder of four poles, as the TB-303's
        AddChoice(filter, new[] { "Off", "Low", "High", "Band", "303" }, new[] { "OFF", "LOW", "HIGH", "BAND", "303" },
            i => i is { Ladder: true, Filter: "Low" } ? "303" : i.Filter,
            (i, v) => (i.Filter, i.Ladder) = v == "303" ? ("Low", true) : (v, false), "filter");
        var f1 = KnobRow(filter);
        AddKnob(f1, "CUTOFF", 20, 18000, i => i.Cutoff, (i, v) => i.Cutoff = v, "cutoff", "0", "Hz", log: true);
        AddKnob(f1, "RESO", 0, 100, i => i.Resonance, (i, v) => i.Resonance = v, "resonance", unit: "%", step: 1);
        AddSubHeading(filter, "FILTER ENVELOPE");
        var f2 = KnobRow(filter);
        AddKnob(f2, "DEPTH", -18000, 18000, i => i.FilterEnvDepth, (i, v) => i.FilterEnvDepth = v, "fenv depth", "0", "Hz", bipolar: true, step: 10);
        AddKnob(f2, "ATTACK", 1, 5000, i => i.FilterEnvAttack, (i, v) => i.FilterEnvAttack = v, "fenv attack", "0", "ms", log: true);
        AddKnob(f2, "DECAY", 1, 5000, i => i.FilterEnvDecay, (i, v) => i.FilterEnvDecay = v, "fenv decay", "0", "ms", log: true);

        // ── AMP ──
        var amp = Card(cards, "Amp envelope", 300);
        // ADSR, or an envelope drawn with points (as in FastTracker 2)
        AddChoice(amp, new[] { "ADSR", "Points" }, new[] { "ADSR", "POINTS" },
            i => i.Envelope.Count >= 2 ? "Points" : "ADSR", SetEnvelopeMode, "envelope mode", refreshPage: true);
        var adsrGraph = new EnvelopeGraph();
        AddGraph(amp, adsrGraph);
        var pointEditor = new PointEnvelopeEditor();
        pointEditor.Edit = change =>
        {
            int before = CurrentInstrument?.Envelope.Count ?? 0;
            EditInstrument("envelope", change);
            // A point added or taken away changes what the sustain and loop knobs can point at
            if ((CurrentInstrument?.Envelope.Count ?? 0) != before) RefreshInstrumentPanel();
        };
        AddGraph(amp, pointEditor);
        var pointKnobs = KnobRow(amp);
        Knob? sustainKnob = null, loopStartKnob = null, loopEndKnob = null;
        _instrumentRefresh.Add(() =>
        {
            int last = Math.Max(0, (CurrentInstrument?.Envelope.Count ?? 1) - 1);
            foreach (var k in new[] { sustainKnob, loopStartKnob, loopEndKnob })
                if (k != null) k.Maximum = last;
        });
        string PointName(double v) => v < 0 ? "OFF" : "P" + (v + 1).ToString("0", System.Globalization.CultureInfo.InvariantCulture);
        Knob LastKnob() => (Knob)((WrapPanel)pointKnobs.Children[0]).Children[^1];
        AddKnob(pointKnobs, "SUSTAIN", -1, 24, i => i.EnvelopeSustain,
            (i, v) => i.EnvelopeSustain = Math.Min((int)v, i.Envelope.Count - 1), "env sustain", step: 1);
        sustainKnob = LastKnob();
        sustainKnob.ValueText = PointName;
        TipFor(sustainKnob, "The point a held note stays at until it is let go");
        AddKnob(pointKnobs, "LOOP START", -1, 24, i => i.EnvelopeLoopStart, (i, v) =>
        {
            i.EnvelopeLoopStart = Math.Min((int)v, i.Envelope.Count - 1);
            if (i.EnvelopeLoopStart < 0) i.EnvelopeLoopEnd = -1;
            else if (i.EnvelopeLoopEnd < i.EnvelopeLoopStart) i.EnvelopeLoopEnd = i.EnvelopeLoopStart;
        }, "env loop start", step: 1);
        loopStartKnob = LastKnob();
        loopStartKnob.ValueText = PointName;
        AddKnob(pointKnobs, "LOOP END", -1, 24, i => i.EnvelopeLoopEnd, (i, v) =>
        {
            i.EnvelopeLoopEnd = Math.Min((int)v, i.Envelope.Count - 1);
            if (i.EnvelopeLoopEnd < 0) i.EnvelopeLoopStart = -1;
            else if (i.EnvelopeLoopStart < 0 || i.EnvelopeLoopStart > i.EnvelopeLoopEnd) i.EnvelopeLoopStart = i.EnvelopeLoopEnd;
        }, "env loop end", step: 1);
        loopEndKnob = LastKnob();
        loopEndKnob.ValueText = PointName;
        AddKnob(pointKnobs, "FADE OUT", 0, 20000, i => i.FadeOut, (i, v) => i.FadeOut = v, "fade out", "0", "ms", step: 10);
        LastKnob().ValueText = v => v <= 0 ? "NONE" : v.ToString("0", System.Globalization.CultureInfo.InvariantCulture) + " ms";
        TipFor(LastKnob(), "After the note is let go, the sound fades out over this time (NONE: it follows the envelope)");
        var adsr = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, HorizontalAlignment = HorizontalAlignment.Center };
        amp.Children.Add(adsr);
        _instrumentRefresh.Add(() =>
        {
            bool points = CurrentInstrument?.Envelope.Count >= 2;
            adsrGraph.IsVisible = adsr.IsVisible = !points;
            pointEditor.IsVisible = pointKnobs.IsVisible = points;
        });
        AddVSlider(adsr, "A", 1, 5000, true, i => i.Attack, (i, v) => i.Attack = v, "attack", "0", "ms");
        AddVSlider(adsr, "D", 1, 5000, true, i => i.Decay, (i, v) => i.Decay = v, "decay", "0", "ms");
        AddVSlider(adsr, "S", 0, 100, false, i => i.Sustain, (i, v) => i.Sustain = v, "sustain", "0", "%");
        AddVSlider(adsr, "R", 1, 5000, true, i => i.Release, (i, v) => i.Release = v, "release", "0", "ms");

        // ── OUTPUT: where it is in stereo, and the echo ──
        var output = Card(cards, "Output", 290);
        var panRow = KnobRow(output);
        AddKnob(panRow, "PAN", -100, 100, i => i.Pan, (i, v) => i.Pan = v, "pan", "+0;-0;0", bipolar: true, step: 1);
        // a choke group: a note of it cuts the group's notes in other channels (a closed hi-hat the open one), 0 none
        AddKnob(panRow, "CHOKE", 0, Nova68.Music.Kits.ChokeGroups, i => i.Choke, (i, v) => i.Choke = (int)Math.Round(v), "choke", "0;0;OFF", step: 1);
        AddSubHeading(output, "ECHO");
        var e1 = KnobRow(output);
        AddKnob(e1, "MIX", 0, 100, i => i.EchoMix, (i, v) => i.EchoMix = v, "echo mix", unit: "%", step: 1);
        AddKnob(e1, "TIME", 10, 2000, i => i.EchoTime, (i, v) => i.EchoTime = v, "echo time", "0", "ms", log: true);
        AddKnob(e1, "FEEDBACK", 0, 90, i => i.EchoFeedback, (i, v) => i.EchoFeedback = v, "echo feedback", unit: "%", step: 1);
        AddKnob(e1, "ROWS", 0, 16, i => i.EchoSyncRows, (i, v) => i.EchoSyncRows = (int)v, "echo rows", step: 1);
        // The pan envelope: off, or points as the volume envelope (up is right, down is left)
        AddSubHeading(output, "PAN ENVELOPE");
        AddChoice(output, new[] { "Off", "Points" }, new[] { "OFF", "POINTS" },
            i => i.PanEnvelope.Count >= 2 ? "Points" : "Off", SetPanEnvelopeMode, "pan envelope mode", refreshPage: true);
        var panEditor = new PointEnvelopeEditor { Parts = EnvelopeParts.Pan };
        panEditor.Edit = change =>
        {
            int before = CurrentInstrument?.PanEnvelope.Count ?? 0;
            EditInstrument("pan envelope", change);
            if ((CurrentInstrument?.PanEnvelope.Count ?? 0) != before) RefreshInstrumentPanel();
        };
        AddGraph(output, panEditor);
        var panKnobs = KnobRow(output);
        Knob? panSustainKnob = null, panLoopStartKnob = null, panLoopEndKnob = null;
        _instrumentRefresh.Add(() =>
        {
            int last = Math.Max(0, (CurrentInstrument?.PanEnvelope.Count ?? 1) - 1);
            foreach (var k in new[] { panSustainKnob, panLoopStartKnob, panLoopEndKnob })
                if (k != null) k.Maximum = last;
            panEditor.IsVisible = panKnobs.IsVisible = CurrentInstrument?.PanEnvelope.Count >= 2;
        });
        Knob PanLastKnob() => (Knob)((WrapPanel)panKnobs.Children[0]).Children[^1];
        AddKnob(panKnobs, "SUSTAIN", -1, 24, i => i.PanEnvelopeSustain,
            (i, v) => i.PanEnvelopeSustain = Math.Min((int)v, i.PanEnvelope.Count - 1), "pan env sustain", step: 1);
        panSustainKnob = PanLastKnob();
        panSustainKnob.ValueText = PointName;
        AddKnob(panKnobs, "LOOP START", -1, 24, i => i.PanEnvelopeLoopStart, (i, v) =>
        {
            i.PanEnvelopeLoopStart = Math.Min((int)v, i.PanEnvelope.Count - 1);
            if (i.PanEnvelopeLoopStart < 0) i.PanEnvelopeLoopEnd = -1;
            else if (i.PanEnvelopeLoopEnd < i.PanEnvelopeLoopStart) i.PanEnvelopeLoopEnd = i.PanEnvelopeLoopStart;
        }, "pan env loop start", step: 1);
        panLoopStartKnob = PanLastKnob();
        panLoopStartKnob.ValueText = PointName;
        AddKnob(panKnobs, "LOOP END", -1, 24, i => i.PanEnvelopeLoopEnd, (i, v) =>
        {
            i.PanEnvelopeLoopEnd = Math.Min((int)v, i.PanEnvelope.Count - 1);
            if (i.PanEnvelopeLoopEnd < 0) i.PanEnvelopeLoopStart = -1;
            else if (i.PanEnvelopeLoopStart < 0 || i.PanEnvelopeLoopStart > i.PanEnvelopeLoopEnd) i.PanEnvelopeLoopStart = i.PanEnvelopeLoopEnd;
        }, "pan env loop end", step: 1);
        panLoopEndKnob = PanLastKnob();
        panLoopEndKnob.ValueText = PointName;

        // ── How the notes go: the effects X (accent) and Z (hold, and slide into the next), and a gate ──
        var touch = Card(cards, "Accent, slide, gate", 250);
        var touchRow = KnobRow(touch);
        AddKnob(touchRow, "ACCENT", 0, 100, i => i.Accent ?? Nova68.Music.TrackerInstrument.DefaultAccent, (i, v) => i.Accent = v, "accent", unit: "%", step: 1);
        AddKnob(touchRow, "SLIDE", 1, 2000, i => i.Glide ?? Nova68.Music.TrackerInstrument.DefaultGlide, (i, v) => i.Glide = v, "glide", "0", "ms", log: true);
        AddKnob(touchRow, "GATE", 0, 100, i => i.Gate, (i, v) => i.Gate = v, "gate", "0;0;OFF", step: 1);
        touch.Children.Add(SynthLook.Printed("X00 on a note accents it so much (louder and brighter); Z00 holds it and slides into the next note in this time. " +
                                             "GATE lets a note go by itself after so much of its row (OFF: not).", 9.5, dim: true));

        // ── MODULATION: vibrato and the two LFOs ──
        var vib = Card(cards, "Vibrato", 170);
        var p1 = KnobRow(vib);
        AddKnob(p1, "DEPTH", 0, 200, i => i.Vibrato, (i, v) => i.Vibrato = v, "vibrato", "0", "c", step: 1);
        AddKnob(p1, "RATE", 0, 30, i => i.VibratoRate, (i, v) => i.VibratoRate = v, "vibrato rate", "0.0", "Hz", step: 0.1);
        AddLfoCard(cards, "LFO 1", i => i.Lfo1 ??= new TrackerLfo());
        AddLfoCard(cards, "LFO 2", i => i.Lfo2 ??= new TrackerLfo());

        // ── SAMPLE: a WAV file instead of oscillator 1 ──
        var sampleCard = Card(cards, "Sample", 336);
        AddGraph(sampleCard, new SampleGraph());
        var sampleRow = new Grid { ColumnDefinitions = new ColumnDefinitions("*,Auto") };
        var sampleName = new TextBlock { Classes = { "amos-label" }, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
        var loadSample = new LedButton { Text = "LOAD..." };
        ToolTip.SetTip(loadSample, "A WAV file (8, 16, 24 or 32-bit, mono or stereo); oscillator 1 becomes SAMPLE");
        loadSample.Click += async () => await LoadSampleAsync();
        sampleRow.Children.Add(sampleName);
        Grid.SetColumn(loadSample, 1);
        sampleRow.Children.Add(loadSample);
        sampleCard.Children.Add(sampleRow);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            loadSample.IsEnabled = inst != null;
            sampleName.Text = inst == null || string.IsNullOrEmpty(inst.Sample) ? "No sample" : Path.GetFileName(inst.Sample);
        });
        var s1 = KnobRow(sampleCard);
        AddKnob(s1, "NOTE", 0, 119, i => i.SampleNote, (i, v) => i.SampleNote = (int)v, "sample note", step: 1);
        ((Knob)((WrapPanel)s1.Children[0]).Children[^1]).ValueText = NoteName;
        TipFor(((WrapPanel)s1.Children[0]).Children[^1], "The note the sample sounds at as it is recorded");
        AddKnob(s1, "LOOP START", 0, 100, i => LoopPercent(i, i.LoopStart), (i, v) => i.LoopStart = LoopFrame(i, v), "loop start", "0.0", "%", step: 0.1);
        AddKnob(s1, "LOOP END", 0, 100, i => LoopPercent(i, i.LoopEnd), (i, v) => i.LoopEnd = LoopFrame(i, v), "loop end", "0.0", "%", step: 0.1);
        sampleCard.Children.Add(SynthLook.Printed("A loop keeps a held note sounding; LOOP END at 0 plays the sample once. " +
                                                  "Effect 9xx starts it xx × 256 frames in.", 9.5, dim: true));

        // ── The table: a step a tick ──
        var tableCard = Card(cards, "Table", 250);
        var table = new TextBox
        {
            AcceptsReturn = true,
            Height = 150,
            FontFamily = SynthLook.Mono,
            Foreground = new SolidColorBrush(SynthLook.Phosphor),
            Background = new SolidColorBrush(SynthLook.ScreenBg),
            PlaceholderText = "NOISE +24\nPULSE 0\n-12\nP30"
        };
        ToolTip.SetTip(table, "Each line is one tick: a wave (PULSE, SQUARE, TRIANGLE, SAWTOOTH, SINE, NOISE), " +
                              "semitones from the note (+12, -5) and/or pulse width (P30)");
        _tableBox = table;
        table.TextChanged += (_, _) =>
        {
            var steps = (table.Text ?? "").Replace("\r", "").Split('\n', StringSplitOptions.RemoveEmptyEntries)
                .Select(s => s.Trim()).Where(s => s.Length > 0).ToList();
            if (CurrentInstrument != null && !steps.SequenceEqual(CurrentInstrument.Table))
                EditInstrument("table", i => i.Table = steps);
        };
        tableCard.Children.Add(SynthLook.Printed("ONE STEP A TICK", 9.5, dim: true));
        tableCard.Children.Add(table);
        _instrumentRefresh.Add(() => table.Text = string.Join("\n", CurrentInstrument?.Table ?? new List<string>()));
        var t1 = KnobRow(tableCard);
        AddKnob(t1, "LOOP FROM", -1, 64, i => i.TableLoop, (i, v) => i.TableLoop = (int)v, "table loop", step: 1);
        ((Knob)((WrapPanel)t1.Children[0]).Children[^1]).ValueText = v => v < 0 ? "STAY" : $"STEP {v:0}";

        // ── The keyboard ──
        _piano = new PianoKeys { Margin = new Thickness(0, 4, 0, 0) };
        _piano.NoteDown += note =>
        {
            if (CurrentInstrument != null)
                TryEngine(() => ChiptuneSynth.TrackPreview(_song, Pattern.Instrument, note, Pattern.CursorChannel + 1));
        };
        _piano.NoteUp += _ => ChiptuneSynth.TrackPreviewRelease(Pattern.CursorChannel + 1);
        front.Children.Add(_piano);
    }

    // The wave as the LCD names it
    private static string LcdWave(TrackerInstrument i) =>
        (i.Wave ?? "Pulse").ToUpperInvariant() + (i.Osc2Wave is null or "Off" ? "" : "+" + i.Osc2Wave.ToUpperInvariant());

    private static string NoteName(double note)
    {
        string[] names = { "C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-" };
        int n = (int)Math.Round(note);
        return $"{names[((n % 12) + 12) % 12]}{n / 12 - 1}";
    }

    // The loop points as percent of the sample, and back to frames
    private static double LoopPercent(TrackerInstrument i, int frame)
    {
        int length = SampleBank.Get(i.Sample)?.Data.Length ?? 0;
        return length == 0 ? 0 : 100.0 * frame / length;
    }

    private static int LoopFrame(TrackerInstrument i, double percent)
    {
        int length = SampleBank.Get(i.Sample)?.Data.Length ?? 0;
        return (int)Math.Round(Math.Clamp(percent, 0, 100) / 100.0 * length);
    }

    // A WAV file for the instrument; kept relative to the working folder when it is inside it
    private async Task LoadSampleAsync()
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Load Sample",
            SuggestedStartLocation = await Workspace.StartFolderAsync(StorageProvider, WorkspaceFolder.Sound, "Samples"),
            FileTypeFilter = new[]
            {
                new FilePickerFileType("Samples (WAV, raw 8-bit)") { Patterns = new[] { "*.wav", "*.raw", "*.smp", "*.sam" } },
                new FilePickerFileType("All files") { Patterns = new[] { "*" } }
            }
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        if (!Path.GetExtension(path).Equals(".wav", StringComparison.OrdinalIgnoreCase))
        {
            // A raw file (8-bit signed, as the STe's DMA plays it): its rate asked for, a WAV file made beside it
            var rate = await AskRawRateAsync(Path.GetFileName(path));
            if (rate == null) return;
            try { path = await RawToWavAsync(path, rate.Value); }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                SetStatus($"Could not make a WAV file of {Path.GetFileName(path)}: {ex.Message}");
                return;
            }
        }
        string root = Path.GetFullPath(Workspace.Root) + Path.DirectorySeparatorChar;
        string stored = Path.GetFullPath(path).StartsWith(root, StringComparison.OrdinalIgnoreCase)
            ? Path.GetRelativePath(Workspace.Root, path).Replace('\\', '/') : path;
        SampleBank.Forget(stored);
        var sample = SampleBank.Get(stored);
        if (sample == null) { SetStatus($"Could not read {Path.GetFileName(path)}: is it a WAV file?"); return; }
        EditInstrument("sample", i =>
        {
            i.Wave = "Sample";
            i.Sample = stored;
            i.LoopStart = 0;
            i.LoopEnd = 0;
        });
        RefreshInstrumentPanel();
        SetStatus($"Sample {Path.GetFileName(path)}: {sample.Seconds:0.00} s at {sample.Rate} Hz");
        // The tempo heard in it, told when it is known (it takes a moment for a long sample)
        var tempo = await TempoOfAsync(stored, sample);
        if (tempo != null)
            SetStatus($"Sample {Path.GetFileName(path)}: {sample.Seconds:0.00} s at {sample.Rate} Hz, " +
                      $"tempo about {tempo.Bpm:0.#} BPM ({tempo.Beats} beats)");
        RefreshInstrumentPanel();
    }

    // The tempo heard in a sample, worked out once for each file
    private readonly Dictionary<string, SampleTempo.Result?> _tempos = new();
    private readonly HashSet<string> _temposWorkedOut = new();   // being worked out now

    private async Task<SampleTempo.Result?> TempoOfAsync(string file, SampleData sample)
    {
        string key = file + "|" + sample.Data.Length + "|" + sample.Rate;
        if (_tempos.TryGetValue(key, out var known)) return known;
        if (!_temposWorkedOut.Add(key)) return null;
        try
        {
            var tempo = await Task.Run(() => SampleTempo.Detect(new[] { sample }));
            _tempos[key] = tempo;
            return tempo;
        }
        finally { _temposWorkedOut.Remove(key); }
    }

    private async Task RefreshWhenTempoKnownAsync(string file, SampleData sample)
    {
        await TempoOfAsync(file, sample);
        RefreshInstrumentPanel();
    }

    // A raw file as a WAV file beside it (one made from it before, alike, is used as it is)
    private static async Task<string> RawToWavAsync(string path, int rate)
    {
        var raw = SampleBank.ReadRaw(await File.ReadAllBytesAsync(path), rate);
        string wav = Path.ChangeExtension(path, ".wav");
        var there = File.Exists(wav) ? SampleBank.ReadWav(await File.ReadAllBytesAsync(wav)) : null;
        if (there != null && (there.Rate != raw.Rate || there.Data.Length != raw.Data.Length))
            wav = Path.Combine(Path.GetDirectoryName(path)!, $"{Path.GetFileNameWithoutExtension(path)} {rate} Hz.wav");
        if (there == null || wav != Path.ChangeExtension(path, ".wav")) SampleBank.WriteWav(wav, raw);
        return wav;
    }

    // The rate a raw file was made for: the STe's four
    // The rates raw samples were usually made at: the Amiga's C-3 and C-2, the STe's DMA, the PC's
    private static readonly int[] RawRates = [8363, 11025, 12517, 16726, 22050, 25033, 44100, 50066];

    private async Task<int?> AskRawRateAsync(string name)
    {
        var dialog = new Window
        {
            Title = "Raw sample",
            Width = 380,
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            CanResize = false
        };
        var tcs = new TaskCompletionSource<int?>();
        var rateBox = new ComboBox { ItemsSource = RawRates.Select(r => $"{r} Hz").ToList(), SelectedIndex = 2, Width = 160 };
        var ok = new Button { Content = "Load", Width = 80, Margin = new Thickness(5) };
        var cancel = new Button { Content = "Cancel", Width = 80, Margin = new Thickness(5) };
        ok.Click += (_, _) => { tcs.TrySetResult(RawRates[Math.Max(0, rateBox.SelectedIndex)]); dialog.Close(); };
        cancel.Click += (_, _) => { tcs.TrySetResult(null); dialog.Close(); };
        dialog.Closed += (_, _) => tcs.TrySetResult(null);
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(12),
            Spacing = 8,
            Children =
            {
                new TextBlock
                {
                    Text = $"{name} is raw 8-bit signed mono, as the STe's DMA plays it. At what rate? A WAV file is made beside it.",
                    TextWrapping = TextWrapping.Wrap
                },
                rateBox,
                new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Children = { ok, cancel } }
            }
        };
        await dialog.ShowDialog(this);
        return await tcs.Task;
    }

    // An LFO: what it moves, its wave, speed (in Hz or in rows of the song) and depth
    private void AddLfoCard(WrapPanel cards, string title, Func<TrackerInstrument, TrackerLfo> lfo)
    {
        var card = Card(cards, title, 340);
        AddGraph(card, new LfoGraph { Lfo = lfo });
        AddSubHeading(card, "MOVES");
        AddChoice(card, TrackerLfo.Targets, ["OFF", "PITCH", "VOLUME", "CUTOFF", "RESO", "WIDTH", "OSC2 PITCH", "OSC2 MIX", "PAN"],
            i => lfo(i).Target, (i, v) => lfo(i).Target = v, title + " Moves");
        AddSubHeading(card, "WAVE");
        AddChoice(card, TrackerLfo.Shapes, ["SINE", "TRI", "SQUARE", "SAW UP", "SAW DN", "RANDOM"],
            i => lfo(i).Shape, (i, v) => lfo(i).Shape = v, title + " Wave");
        var row = KnobRow(card);
        AddKnob(row, "DEPTH", -1200, 1200, i => lfo(i).Depth, (i, v) => lfo(i).Depth = v, title + " Depth", "+0;-0;0", bipolar: true, step: 1);
        AddKnob(row, "RATE", 0.05, 50, i => lfo(i).Rate, (i, v) => lfo(i).Rate = v, title + " Rate", "0.0#", "Hz", log: true);
        AddKnob(row, "ROWS", 0, 64, i => lfo(i).SyncRows, (i, v) => lfo(i).SyncRows = (int)v, title + " Rows", step: 1);
        AddKnob(row, "DELAY", 0, 5000, i => lfo(i).Delay, (i, v) => lfo(i).Delay = v, title + " Delay", "0", "ms", step: 10);
        AddCheck(card, "Restart on note", i => lfo(i).Retrigger, (i, v) => lfo(i).Retrigger = v, title + " retrigger");
        card.Children.Add(SynthLook.Printed("Depth: cents for pitch, semitones for cutoff, % otherwise. ROWS above 0 ties the speed to the song.", 9.5, dim: true));
    }

    private static StackPanel KnobRow(StackPanel panel)
    {
        var row = new WrapPanel { Orientation = Orientation.Horizontal };
        var holder = new StackPanel();
        holder.Children.Add(row);
        panel.Children.Add(holder);
        return holder;
    }

    private static void AddSubHeading(StackPanel panel, string text)
    {
        var heading = SynthLook.Printed(text, 9.5, dim: true);
        heading.FontWeight = FontWeight.Bold;
        heading.Margin = new Thickness(0, 6, 0, 0);
        panel.Children.Add(heading);
    }


    // A knob for one setting; key is what undo groups its changes by
    private static readonly TrackerInstrument NewInstrument = new();    // what a knob goes back to at a double-click

    // A control's tip: a knob's is said before the lines it adds itself (what turns it, what a double-click does)
    private static void TipFor(Control control, string text)
    {
        if (control is Knob knob) knob.Hint = text;
        else ToolTip.SetTip(control, text);
    }

    private void AddKnob(StackPanel row, string label, double min, double max, Func<TrackerInstrument, double> get,
        Action<TrackerInstrument, double> set, string key, string format = "0", string unit = "",
        bool log = false, bool bipolar = false, double step = 0)
    {
        var knob = new Knob
        {
            Label = label, Minimum = min, Maximum = max, Logarithmic = log, Bipolar = bipolar, Step = step,
            Format = format, Unit = unit, Margin = new Thickness(0, 2, 4, 2),
            Default = Math.Clamp(get(NewInstrument), min, max),     // (a double-click: as a new instrument has it)
        };
        knob.ValueChanged += v =>
        {
            if (!_loading && !RecordKnob(key, label, v)) EditInstrument(key, i => set(i, v));
        };
        MidiTargetFor(knob, key, label, knob.TurnTo, link => knob.Link = link);
        ((WrapPanel)row.Children[0]).Children.Add(knob);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            knob.IsEnabled = inst != null;
            if (inst != null) knob.Value = get(inst);
        });
    }

    // A fader (the amp envelope); logarithmic ones move evenly through short and long times
    private void AddVSlider(StackPanel row, string label, double min, double max, bool log,
        Func<TrackerInstrument, double> get, Action<TrackerInstrument, double> set, string key, string format, string unit)
    {
        double ToPos(double v) => log ? Math.Log(Math.Clamp(v, min, max) / min) / Math.Log(max / min) : (Math.Clamp(v, min, max) - min) / (max - min);
        double ToValue(double p) => Math.Round(log ? min * Math.Pow(max / min, p) : min + p * (max - min));
        var fader = new Fader
        {
            Label = label,
            ValueText = p => ToValue(p).ToString(format, System.Globalization.CultureInfo.InvariantCulture) + " " + unit,
            Default = ToPos(get(NewInstrument)),                    // (a double-click: as a new instrument has it)
        };
        fader.Moved += p => EditInstrument(key, i => set(i, ToValue(p)));
        MidiTargetFor(fader, key, label, fader.TurnTo, link => fader.Link = link);
        row.Children.Add(fader);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            fader.IsEnabled = inst != null;
            if (inst != null) fader.Position = ToPos(get(inst));
        });
    }

    // The rows of buttons of a choice, by its key: one choice may be shown as several rows
    private readonly Dictionary<string, List<(LedButton[] Buttons, string[] Values)>> _choiceRows = new();

    // A row of buttons with LEDs for a choice (waves, filter type); they do not take the keyboard from the piano
    private void AddChoice(StackPanel panel, string[] values, string[] labels, Func<TrackerInstrument, string> get,
        Action<TrackerInstrument, string> set, string key, bool refreshPage = false)
    {
        var row = new WrapPanel { Margin = new Thickness(0, 2, 0, 2) };
        var buttons = new LedButton[values.Length];
        if (!_choiceRows.TryGetValue(key, out var rows)) _choiceRows[key] = rows = [];
        rows.Add((buttons, values));
        for (int k = 0; k < values.Length; k++)
        {
            string v = values[k];
            var b = new LedButton { Text = labels[k] };
            b.Click += () =>
            {
                EditInstrument(key, i => set(i, v));
                // every row of the same choice (the oscillator's wave is two rows: the waves, and the SID's combined
                // ones): this one lit, the one lit before dark, whichever row it is in
                foreach (var (theirs, names) in rows)
                    for (int j = 0; j < theirs.Length; j++) theirs[j].IsOn = names[j] == v;
                if (refreshPage) RefreshInstrumentPanel();   // the choice shows other settings
            };
            buttons[k] = b;
            row.Children.Add(b);
        }
        panel.Children.Add(row);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            string current = inst == null ? "" : get(inst) ?? "";
            if (current.Equals("Saw", StringComparison.OrdinalIgnoreCase)) current = "Sawtooth";
            for (int j = 0; j < buttons.Length; j++)
            {
                buttons[j].IsEnabled = inst != null;
                buttons[j].IsOn = values[j].Equals(current, StringComparison.OrdinalIgnoreCase);
            }
        });
    }

    // A switch with an LED, for yes or no
    private void AddCheck(StackPanel panel, string label, Func<TrackerInstrument, bool> get, Action<TrackerInstrument, bool> set,
        string key)
    {
        var button = new LedButton { Text = label.ToUpperInvariant(), HorizontalAlignment = HorizontalAlignment.Left };
        button.Click += () =>
        {
            button.IsOn = !button.IsOn;
            EditInstrument(key, i => set(i, button.IsOn));
        };
        panel.Children.Add(button);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            button.IsEnabled = inst != null;
            button.IsOn = inst != null && get(inst);
        });
    }

    // Points: an envelope like the ADSR to start from (ticks at the song's tempo); ADSR: the points go
    private void SetEnvelopeMode(TrackerInstrument i, string mode)
    {
        if (mode != "Points")
        {
            i.Envelope.Clear();
            i.EnvelopeSustain = i.EnvelopeLoopStart = i.EnvelopeLoopEnd = -1;
            return;
        }
        if (i.Envelope.Count >= 2) return;
        double tickMs = 2500.0 / Math.Clamp(_song.Tempo, 32, 255);
        int Ticks(double ms) => Math.Max(1, (int)Math.Round(ms / tickMs));
        int a = Ticks(i.Attack), d = a + Ticks(i.Decay), r = d + Ticks(i.Release);
        int s = (int)Math.Round(Math.Clamp(i.Sustain, 0, 100) / 100 * 64);
        i.Envelope = new List<TrackerEnvelopePoint> { new(0, 0), new(a, 64), new(d, s), new(r, 0) };
        i.EnvelopeSustain = 2;
        i.EnvelopeLoopStart = i.EnvelopeLoopEnd = -1;
    }

    // A new pan envelope swings from the middle to the right, the left and back, over a second or so
    private static void SetPanEnvelopeMode(TrackerInstrument i, string mode)
    {
        if (mode != "Points")
        {
            i.PanEnvelope.Clear();
            i.PanEnvelopeSustain = i.PanEnvelopeLoopStart = i.PanEnvelopeLoopEnd = -1;
            return;
        }
        if (i.PanEnvelope.Count >= 2) return;
        i.PanEnvelope = new List<TrackerEnvelopePoint> { new(0, 32), new(12, 64), new(36, 0), new(48, 32) };
        i.PanEnvelopeSustain = -1;
        i.PanEnvelopeLoopStart = 0;
        i.PanEnvelopeLoopEnd = 3;
    }

    // A section of the synth's panel; returns the panel its rows go in
    private static StackPanel Card(WrapPanel cards, string title, double width = 340) => SynthLook.Section(cards, title, width);

    private void AddGraph(StackPanel card, InstrumentGraph graph)
    {
        graph.Instrument = () => CurrentInstrument;
        graph.Margin = new Thickness(0, 0, 0, 4);
        _graphs.Add(graph);
        card.Children.Add(graph);
    }

    private void AddHeading(StackPanel panel, string text) =>
        panel.Children.Add(new TextBlock { Text = text, Classes = { "amos-title" }, Margin = new Thickness(0, 8, 0, 0) });

    private void AddRow(StackPanel panel, string label, Control control)
    {
        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("120,*") };
        grid.Children.Add(new TextBlock { Text = label, Classes = { "amos-label" }, VerticalAlignment = VerticalAlignment.Center });
        Grid.SetColumn(control, 1);
        grid.Children.Add(control);
        panel.Children.Add(grid);
    }

    // key: what undo groups the changes by (the label when not given)
    private void AddNumber(StackPanel panel, string label, double min, double max, double inc, string format,
        Func<TrackerInstrument, double> get, Action<TrackerInstrument, double> set, string? key = null)
    {
        var box = new NumericUpDown
        {
            Minimum = (decimal)min, Maximum = (decimal)max, Increment = (decimal)inc, FormatString = format
        };
        box.ValueChanged += (_, _) =>
        {
            if (box.Value is decimal d) EditInstrument(key ?? label, i => set(i, (double)d));
        };
        AddRow(panel, label, box);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            box.IsEnabled = inst != null;
            box.Value = inst == null ? null : (decimal)Math.Clamp(get(inst), min, max);
        });
    }

    private void AddCombo(StackPanel panel, string label, string[] items,
        Func<TrackerInstrument, string> get, Action<TrackerInstrument, string> set, string? key = null)
    {
        var combo = new ComboBox { ItemsSource = items, HorizontalAlignment = HorizontalAlignment.Stretch };
        combo.SelectionChanged += (_, _) =>
        {
            if (combo.SelectedItem is string s) EditInstrument(key ?? label, i => set(i, s));
        };
        AddRow(panel, label, combo);
        _instrumentRefresh.Add(() =>
        {
            var inst = CurrentInstrument;
            combo.IsEnabled = inst != null;
            if (inst == null) { combo.SelectedIndex = -1; return; }
            string value = get(inst);
            int idx = Array.FindIndex(items, s => s.Equals(value, StringComparison.OrdinalIgnoreCase));
            if (idx < 0 && value.Equals("Saw", StringComparison.OrdinalIgnoreCase)) idx = Array.IndexOf(items, "Sawtooth");
            combo.SelectedIndex = idx < 0 ? 0 : idx;
        });
    }

    private void RefreshInstrumentPanel()
    {
        bool was = _loading;
        _loading = true;
        foreach (var r in _instrumentRefresh) r();
        _loading = was;
        ValidateTable();
        foreach (var g in _graphs) g.InvalidateVisual();
    }

    private void EditInstrument(string key, Action<TrackerInstrument> change, bool refreshList = false)
    {
        if (_loading) return;
        var inst = CurrentInstrument;
        if (inst == null) return;
        PushUndo("inst:" + Pattern.Instrument + ":" + (SongInstrument is { IsKit: true } ? _kitSound + ":" : "") + key);
        change(inst);
        // The notes that sound right now with the instrument change with it
        TryEngine(() => ChiptuneSynth.TrackInstrumentChanged(Heard, Pattern.Instrument));
        if (refreshList) RefreshInstrumentList();
        if (key == "table") ValidateTable();
        if (refreshList) _instrumentRefresh[0]();   // the heading shows the name
        foreach (var g in _graphs) g.InvalidateVisual();
        SongChanged();
    }

    // Red frame around the table if a step is wrong
    private void ValidateTable()
    {
        if (_tableBox == null) return;
        var inst = CurrentInstrument;
        string? error = null;
        if (inst != null)
        {
            try { ChiptuneSynth.ValidateInstrument(inst, Pattern.Instrument); }
            catch (FormatException e) { error = e.Message; }
        }
        _tableBox.BorderBrush = error == null ? null : Brushes.Red;
        if (error != null) SetStatus(error);
    }

    // ════════════════════════════════════════════════════════════════
    //  Changes, undo
    // ════════════════════════════════════════════════════════════════

    // Saves the song before a change. Changes with the same key close after each other
    // (like holding the arrow of a number box) become a single undo step.
    private void PushUndo(string? key = null)
    {
        var now = DateTime.UtcNow;
        if (key != null && key == _lastUndoKey && (now - _lastUndoTime).TotalSeconds < 1.5)
        {
            _lastUndoTime = now;
            return;
        }
        _lastUndoKey = key;
        _lastUndoTime = now;
        KeepUndo(_song.ToJson());
    }

    // The song as it was before a change already made (one that may turn out to change nothing)
    private void KeepUndo(string was)
    {
        _undo.Add(was);
        if (_undo.Count > MaxUndo) _undo.RemoveAt(0);
        _redo.Clear();
    }

    private void Undo() => Restore(_undo, _redo);
    private void Redo() => Restore(_redo, _undo);

    private void Restore(List<string> from, List<string> to)
    {
        if (from.Count == 0) return;
        to.Add(_song.ToJson());
        string json = from[^1];
        from.RemoveAt(from.Count - 1);
        _song = TrackerSong.FromJson(json);
        _lastUndoKey = null;
        int row = Pattern.CursorRow;
        LoadSongIntoUi(keepPositions: true);
        Pattern.SetCursor(Math.Min(row, _song.Patterns[Pattern.PatternIndex].Rows - 1), Pattern.CursorChannel, Pattern.CursorColumn);
        SongChanged();
        TellCreators();
    }

    private void SongChanged()
    {
        _dirty = true;
        UpdateTitle();
        Pattern.InvalidateVisual();
        RefreshArrange();
        if (_playMode == PlayMode.Song) TryEngine(() => ChiptuneSynth.TrackUpdate(HeardSong));
        else if (_playMode == PlayMode.Pattern) TryEngine(() => ChiptuneSynth.TrackUpdate(Heard, Pattern.PatternIndex, PositionToPlay));
    }

    // The song cannot be played if an instrument has a bad table step
    private bool TryEngine(Action action)
    {
        try
        {
            action();
            return true;
        }
        catch (FormatException e)
        {
            SetStatus(e.Message);
            return false;
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Uppspelning
    // ════════════════════════════════════════════════════════════════

    private void ApplyMutes()
    {
        for (int c = 0; c < TrackerSong.MaxChannels; c++)
            ChiptuneSynth.SetTrackMute(c + 1, Pattern.Muted[c]);
    }

    private void PlaySong()
    {
        ApplyMutes();
        var countIn = CountInNow();
        if (PlaySongAt(_orderPos, 0, countIn))
            _playMode = PlayMode.Song;
        if (countIn) SetStatus("Count-in: a bar of the metronome, then the song");
        else if (LoopNow is { } at && LoopRowsNow is { } rows) SetStatus($"Rows {rows.From:D2} to {rows.To:D2} of place {at.From:D2} played round (the loop).");
        else if (LoopNow is { } loop) SetStatus(loop.From == loop.To ? $"Place {loop.From:D2} played round (the loop)." : $"Places {loop.From:D2} to {loop.To:D2} played round (the loop).");
        KeepTypingFocus();
    }

    private void PlayPattern(int row)
    {
        ApplyMutes();
        var countIn = CountInNow();
        if (TryEngine(() => ChiptuneSynth.TrackPlayPattern(Heard, Pattern.PatternIndex, row, PositionToPlay, countIn)))
        {
            _playMode = PlayMode.Pattern;
            _playedRow = 0;
        }
        if (countIn) SetStatus("Count-in: a bar of the metronome, then the pattern");
        KeepTypingFocus();
    }

    private void Stop()
    {
        ChiptuneSynth.TrackStop();
        _playMode = PlayMode.None;
        Pattern.PlayRow = -1;
        EndKnobRecording();
        Pattern.InvalidateVisual();
        ArrangePlayback();
    }

    private void UpdatePlayback()
    {
        if (_playMode == PlayMode.None) return;
        if (!ChiptuneSynth.IsTrackPlaying())
        {
            _playMode = PlayMode.None;
            Pattern.PlayRow = -1;
            EndKnobRecording();
            Pattern.InvalidateVisual();
            ArrangePlayback();
            return;
        }

        int row = RowNow;
        bool follow = FollowCheck.IsChecked == true;
        if (_playMode == PlayMode.Song)
        {
            int pos = PlayingPlace;                                 // (−1 until the player has started)
            if (follow && pos >= 0 && pos != _orderPos && pos < _song.Order.Count) SelectOrder(pos);
            bool showing = pos >= 0 && pos < _song.Order.Count && _song.Order[pos] == Pattern.PatternIndex;
            Pattern.PlayRow = showing ? row : -1;
        }
        else
            Pattern.PlayRow = row;

        if (follow && Pattern.PlayRow >= 0) Pattern.FollowRow(row);
        KeepTouch();
        Pattern.InvalidateVisual();
        ArrangePlayback();
    }

    private void OnPatternCommand(string cmd)
    {
        switch (cmd)
        {
            case "play-song": PlaySong(); break;
            case "play-pattern": PlayPattern(0); break;
            case "play-cursor": PlayPattern(Pattern.CursorRow); break;
            case "stop": if (!StopLearning()) Stop(); break;
            case "channel-pattern-up": ChangeChannelPattern(+1); break;
            case "channel-pattern-down": ChangeChannelPattern(-1); break;
            case "channel-pattern-new": NewChannelPattern(); break;
            case "toggle-edit":
                if (_playMode != PlayMode.None) Stop();
                else SetEditMode(!Pattern.EditMode);
                break;
            case "octave":
                OctaveBox.Value = Pattern.Octave;
                break;
            case "undo": Undo(); break;
            case "redo": Redo(); break;
            case "save": _ = SaveAsync(false); break;
            case "save-as": _ = SaveAsync(true); break;
        }
    }

    // A number box in the toolbar: only digits can be typed in it. Its arrows (and the mouse wheel)
    // change the value without taking the keys from the pattern; after typing a number, Enter keeps
    // it and Esc goes back to the one before, and either gives the keys back. Left empty, it shows
    // the value it had.
    private void NumberBox(NumericUpDown box, Func<int> current)
    {
        box.ParsingNumberStyle = NumberStyles.Integer;
        box.AddHandler(TextInputEvent, (_, e) =>
        {
            if (e.Text != null && !e.Text.All(char.IsAsciiDigit)) e.Handled = true;
        }, RoutingStrategies.Tunnel);
        box.Spinned += (_, _) => KeepTypingFocus();
        box.AddHandler(KeyDownEvent, (_, e) =>
        {
            if (e.Key is not (Key.Enter or Key.Escape)) return;
            if (e.Key == Key.Escape) box.Text = current().ToString(CultureInfo.InvariantCulture);
            e.Handled = true;
            KeepTypingFocus();
        }, RoutingStrategies.Tunnel);
        box.LostFocus += (_, _) =>
        {
            if (box.Value == null) box.Value = current();
        };
    }

    // Picking an instrument or a position in a list should not take the keys away from the
    // pattern: you go on typing notes where you were. Posted, so that it runs after the list
    // has taken the focus for the click.
    private void KeepTypingFocus() => Dispatcher.UIThread.Post(() =>
    {
        if (_acid is { IsActive: true } || _grooves is { IsActive: true }) return;       // (it was asked for there, and the keys are to stay there)
        if (InstrumentPage.IsVisible) InstrumentKeys.Focus();
        else if (ArrangePage.IsVisible) Roll.Focus();
        else Pattern.Focus();
    }, DispatcherPriority.Input);

    // ════════════════════════════════════════════════════════════════
    //  The two pages: the pattern and the instrument
    // ════════════════════════════════════════════════════════════════

    private void ShowInstrumentPage(bool show)
    {
        ReleasePageNotes();
        PatternPage.IsVisible = !show;
        InstrumentPage.IsVisible = show;
        ArrangePage.IsVisible = false;
        PatternTab.IsChecked = !show;
        InstrumentTab.IsChecked = show;
        ArrangeTab.IsChecked = false;
        if (show) RefreshInstrumentPanel();
        KeepTypingFocus();
    }

    private void PatternTab_OnClick(object? sender, RoutedEventArgs e) => ShowInstrumentPage(false);
    private void InstrumentTab_OnClick(object? sender, RoutedEventArgs e) => ShowInstrumentPage(true);

    // On the instrument page the note keys play the instrument, on the channel the pattern cursor is in
    private void InstrumentKeys_OnKeyDown(object? sender, KeyEventArgs e)
    {
        if (e.Handled || e.Source != InstrumentKeys || e.KeyModifiers != KeyModifiers.None) return;
        if (e.Key == Key.F1 || e.Key == Key.F2)
        {
            OctaveBox.Value = Math.Clamp(Pattern.Octave + (e.Key == Key.F1 ? -1 : 1), 0, 8);
            e.Handled = true;
            return;
        }
        int note = PatternView.NoteForKey(e.Key, Pattern.Octave);
        if (note < 0) return;
        e.Handled = true;
        if (_pageNotes.ContainsKey(e.Key)) return;   // key repeat
        int channel = Pattern.CursorChannel + 1;
        _pageNotes[e.Key] = channel;
        _pageNoteValues[e.Key] = note;
        _piano?.Show(note, true);
        TryEngine(() => ChiptuneSynth.TrackPreview(_song, Pattern.Instrument, note, channel));
    }

    private void InstrumentKeys_OnKeyUp(object? sender, KeyEventArgs e)
    {
        if (_pageNoteValues.Remove(e.Key, out int note)) _piano?.Show(note, false);
        if (_pageNotes.Remove(e.Key, out int channel)) ChiptuneSynth.TrackPreviewRelease(channel);
    }

    private void ReleasePageNotes()
    {
        foreach (var ch in _pageNotes.Values) ChiptuneSynth.TrackPreviewRelease(ch);
        foreach (var n in _pageNoteValues.Values) _piano?.Show(n, false);
        _pageNotes.Clear();
        _pageNoteValues.Clear();
    }

    // Fewer channels: the notes in the channels taken away stay until the song is saved, then they
    // are gone. Ask first if there are any.
    private async Task<bool> ConfirmFewerChannelsAsync(int channels)
    {
        bool hasNotes = _song.Patterns.Any(p =>
            Enumerable.Range(0, p.Rows).Any(r => Enumerable.Range(channels, _song.Channels - channels).Any(c => !p[r, c].IsEmpty)));
        if (!hasNotes) return true;
        string which = channels + 1 == _song.Channels ? $"Channel {_song.Channels} has" : $"Channels {channels + 1} – {_song.Channels} have";
        return await AskAsync("Fewer channels", $"{which} notes. They are not saved with {channels} channels. Go on?", "Yes", "No");
    }

    private void SetEditMode(bool on)
    {
        if (!on) EndKnobRecording();
        Pattern.EditMode = on;
        EditToggle.IsChecked = on;
        Pattern.InvalidateVisual();
        RefreshArrange();
    }

    // Keys that should work even when the focus is in the lists
    private void OnWindowKeyDown(object? sender, KeyEventArgs e)
    {
        if (e.Handled) return;
        bool cmd = e.KeyModifiers.HasFlag(KeyModifiers.Control) || e.KeyModifiers.HasFlag(KeyModifiers.Meta);
        if (e.Source is TextBox && !(cmd && e.Key == Key.S)) return;
        switch (e.Key)
        {
            case Key.F5: PlaySong(); break;
            case Key.F6: PlayPattern(0); break;
            case Key.F7: PlayPattern(Pattern.CursorRow); break;
            case Key.F3: ShowInstrumentPage(false); break;
            case Key.F4: ShowInstrumentPage(true); break;
            case Key.F8: ShowArrangePage(); break;
            case Key.Escape: if (!StopLearning()) Stop(); break;
            case Key.S when cmd: _ = SaveAsync(e.KeyModifiers.HasFlag(KeyModifiers.Shift)); break;
            case Key.N when cmd: New_OnClick(this, e); break;
            case Key.O when cmd: Load_OnClick(this, e); break;
            case Key.W when cmd: Close(); break;
            case Key.Z when cmd: if (e.KeyModifiers.HasFlag(KeyModifiers.Shift)) Redo(); else Undo(); break;
            case Key.L when cmd: ToggleLoop(); break;
            case Key.E when cmd: SplitPlace(); break;
            case Key.J when cmd: JoinPlaces(); break;
            case Key.D when cmd: DuplicateChosen(); break;
            case Key.U when cmd: QuantiseNotes(_grid); break;
            default: return;
        }
        e.Handled = true;
    }

    private void PlaySong_OnClick(object? sender, RoutedEventArgs e) => PlaySong();
    private void PlayPattern_OnClick(object? sender, RoutedEventArgs e) => PlayPattern(0);
    private void Stop_OnClick(object? sender, RoutedEventArgs e) { Stop(); KeepTypingFocus(); }

    private void Panic_OnClick(object? sender, RoutedEventArgs e)
    {
        Stop();
        ReleaseMidiNotes();
        TryEngine(ChiptuneSynth.Panic);
        SetStatus("All sound stopped.");
        KeepTypingFocus();
    }
    private void EditToggle_OnClick(object? sender, RoutedEventArgs e) { SetEditMode(EditToggle.IsChecked == true); KeepTypingFocus(); }

    // ════════════════════════════════════════════════════════════════
    //  The order list and patterns
    // ════════════════════════════════════════════════════════════════

    private void OrderInsert_OnClick(object? sender, RoutedEventArgs e)
    {
        PushUndo();
        _song.InsertPosition(_orderPos + 1, _song.Order[_orderPos]);
        // The new place plays what the one before it does, channels and all
        for (int c = 0; c < _song.Channels; c++) _song.SetPatternAt(_orderPos + 1, c, _song.PatternAt(_orderPos, c));
        _orderPos++;
        RefreshOrderList();
        SelectOrder(_orderPos);
        SongChanged();
    }

    private void OrderDelete_OnClick(object? sender, RoutedEventArgs e)
    {
        if (_song.Order.Count <= 1) return;
        PushUndo();
        _song.RemovePosition(_orderPos);
        _orderPos = Math.Min(_orderPos, _song.Order.Count - 1);
        RefreshOrderList();
        SelectOrder(_orderPos);
        SongChanged();
    }

    private void OrderPatternDown_OnClick(object? sender, RoutedEventArgs e) => ChangeOrderPattern(-1);
    private void OrderPatternUp_OnClick(object? sender, RoutedEventArgs e) => ChangeOrderPattern(+1);

    private void ChangeOrderPattern(int delta)
    {
        int p = _song.Order[_orderPos] + delta;
        if (p < 0) return;
        PushUndo();
        if (p >= _song.Patterns.Count)
        {
            // After the last pattern: make a new empty one with the same number of rows
            p = _song.Patterns.Count;
            _song.Patterns.Add(new TrackerPattern(_song.Patterns[Pattern.PatternIndex].Rows));
        }
        _song.Order[_orderPos] = p;
        RefreshOrderList();
        SelectOrder(_orderPos);
        SongChanged();
        KeepTypingFocus();
    }

    private void ClonePattern_OnClick(object? sender, RoutedEventArgs e)
    {
        PushUndo();
        var src = _song.Patterns[Pattern.PatternIndex];
        var copy = new TrackerPattern(src.Rows);
        for (int r = 0; r < src.Rows; r++)
        for (int c = 0; c < TrackerSong.MaxChannels; c++)
            copy[r, c] = src[r, c];
        _song.Patterns.Add(copy);
        _song.Order[_orderPos] = _song.Patterns.Count - 1;
        RefreshOrderList();
        SelectOrder(_orderPos);
        SongChanged();
        SetStatus($"Copied to pattern {_song.Patterns.Count - 1:D2}");
        KeepTypingFocus();
    }

    // ════════════════════════════════════════════════════════════════
    //  Instrument
    // ════════════════════════════════════════════════════════════════

    private async void InstAdd_OnClick(object? sender, RoutedEventArgs e)
    {
        AddInstrument(new TrackerInstrument { Name = "Instrument " + (_song.Instruments.Count + 1) });
    }

    private async void InstClone_OnClick(object? sender, RoutedEventArgs e)
    {
        var inst = SongInstrument;                  // (a kit: all of it)
        if (inst == null) return;
        // A copy via JSON, so that lists are not shared
        var json = System.Text.Json.JsonSerializer.Serialize(inst);
        var copy = System.Text.Json.JsonSerializer.Deserialize<TrackerInstrument>(json)!;
        copy.Name = inst.Name + " copy";
        AddInstrument(copy);
    }

    private async void AddInstrument(TrackerInstrument inst)
    {
        if (_song.Instruments.Count >= 255) return;
        PushUndo();
        _song.Instruments.Add(inst);
        Pattern.Instrument = _song.Instruments.Count;
        KitOctave();
        RefreshInstrumentList();
        RefreshInstrumentPanel();
        SongChanged();
    }

    // Removes the instrument and renumbers the ones after it in all patterns
    private InstrumentLibraryWindow? _library;

    // LIBRARY: one window at a time, which adds to or replaces in the song open here

    private async void InstLibrary_OnClick(object? sender, RoutedEventArgs e)
    {
        if (_library != null) { _library.Activate(); return; }
        _library = new InstrumentLibraryWindow(() => SongInstrument, AddInstrument, ReplaceInstrument, PreviewInstrument);
        _library.Closed += (_, _) => { _library = null; ChiptuneSynth.TrackPreviewStop(); };
        _library.Show(this);
    }

    private void ReplaceInstrument(TrackerInstrument inst)
    {
        int n = Pattern.Instrument;
        if (n < 1 || n > _song.Instruments.Count) { AddInstrument(inst); return; }
        PushUndo();
        if (CurrentKitSound is { } sound && !inst.IsKit)
        {
            sound.Sound = inst;                     // (in a kit: the sound of the pad chosen)
            sound.Name = inst.Name;
            if (sound.Short.All(char.IsDigit))      // (its short name a pad's number, or none: the new one's)
                sound.Short = new string(inst.Name.Where(char.IsLetterOrDigit).Take(2).ToArray()).ToUpperInvariant();
        }
        else
        {
            _song.Instruments[n - 1] = inst;
            KitOctave();
        }
        RefreshInstrumentList();
        RefreshInstrumentPanel();
        SongChanged();
    }

    private DispatcherTimer? _previewRelease;

    // Plays a note (C in the octave chosen) with an instrument that need not be in the song, on the
    // cursor's channel, and lets go of it after a while
    private void PreviewInstrument(TrackerInstrument inst)
    {
        var song = new TrackerSong { Channels = _song.Channels, Speed = _song.Speed, Tempo = _song.Tempo };
        song.Instruments.Add(inst);
        int channel = Pattern.CursorChannel + 1;
        int note = inst.IsKit ? Nova68.Music.Kits.FirstNote : (Pattern.Octave + 1) * 12;     // (a kit: its kick)
        TryEngine(() => ChiptuneSynth.TrackPreview(song, 1, note, channel));
        _previewRelease?.Stop();
        _previewRelease = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(Math.Clamp(inst.Attack + 600, 600, 2500)) };
        _previewRelease.Tick += (_, _) =>
        {
            _previewRelease?.Stop();
            ChiptuneSynth.TrackPreviewRelease(channel);
        };
        _previewRelease.Start();
    }

    private async void InstDelete_OnClick(object? sender, RoutedEventArgs e)
    {
        int n = Pattern.Instrument;
        if (n < 1 || n > _song.Instruments.Count) return;
        PushUndo();
        _song.Instruments.RemoveAt(n - 1);
        foreach (var pat in _song.Patterns)
            for (int r = 0; r < pat.Rows; r++)
            for (int c = 0; c < TrackerSong.MaxChannels; c++)
            {
                var cell = pat[r, c];
                if (cell.Instrument < n) continue;
                int inst = cell.Instrument == n ? 0 : cell.Instrument - 1;
                pat[r, c] = new TrackerCell(cell.Note, inst, cell.Effect, cell.Param, cell.Volume);
            }
        Pattern.Instrument = Math.Min(n, _song.Instruments.Count);
        RefreshInstrumentList();
        RefreshInstrumentPanel();
        SongChanged();
    }

    // ════════════════════════════════════════════════════════════════
    //  Filer
    // ════════════════════════════════════════════════════════════════

    private static readonly FilePickerFileType SongFileType = new("AMOS tracker song") { Patterns = new[] { "*.amostrk" } };

    private async Task<IStorageFolder?> StartFolderAsync()
    {
        // The open song's folder (a module's, made a song), otherwise the Sound folder's Tracker folder
        if ((_path ?? _importedFrom) is { } where && Directory.Exists(Path.GetDirectoryName(where)))
            return await StorageProvider.TryGetFolderFromPathAsync(Path.GetDirectoryName(where)!);
        return await Workspace.StartFolderAsync(StorageProvider, WorkspaceFolder.Sound, "Tracker");
    }

    private async void New_OnClick(object? sender, RoutedEventArgs e)
    {
        if (!await ConfirmDiscardAsync()) return;
        var song = CreateNewSong();
        Stop();
        _song = song;
        _path = null;
        _importedFrom = null;
        TrackerEngine.Unsaved.Clear();
        _undo.Clear();
        _redo.Clear();
        LoadSongIntoUi();
        _dirty = false;
        UpdateTitle();
        KeepTypingFocus();
    }

    private async void Load_OnClick(object? sender, RoutedEventArgs e)
    {
        if (!await ConfirmDiscardAsync()) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Load song",
            FileTypeFilter = new[]
            {
                new FilePickerFileType("Songs and modules") { Patterns = new[] { "*.amostrk", "*.mod", "*.xm" } },
                SongFileType,
                new FilePickerFileType("Modules (ProTracker MOD, FastTracker 2 XM)") { Patterns = new[] { "*.mod", "*.xm" } },
            },
            SuggestedStartLocation = await StartFolderAsync()
        });
        if (files.Count == 0) return;
        string? path = files[0].TryGetLocalPath();
        if (path != null) await LoadFile(path);
    }

    // tune: which tune of an SNDH or SID file (0: the one it starts with). Done when the song is in the
    // tracker (a module or chip music is read in the background)
    public Task LoadFile(string path, int tune = 0)
    {
        if (ModuleImport.IsModule(path)) return ImportModule(path);
        try
        {
            var song = TrackerSong.Load(path);
            Stop();
            _song = song;
            _path = path;
            _importedFrom = null;
            TrackerEngine.Unsaved.Clear();
            ChiptuneSynth.SongPath = path;
            _undo.Clear();
            _redo.Clear();
            LoadSongIntoUi();
            _dirty = false;
            UpdateTitle();
            UpdateStatus();
            AddRecent(path);
            KeepTypingFocus();
        }
        catch (Exception ex) when (ex is FormatException or IOException or UnauthorizedAccessException)
        {
            SetStatus("Could not load: " + ex.Message);
        }
        return Task.CompletedTask;
    }

    // The song or module among files dragged over the window, or null
    private static string? DroppedSong(DragEventArgs e) =>
        e.DataTransfer.TryGetFiles()?.Select(f => f.TryGetLocalPath()).OfType<string>()
            .FirstOrDefault(p => Path.GetExtension(p).ToLowerInvariant() is ".amostrk" or ".mod" or ".xm");

    // A MOD or XM file becomes a new song, not saved yet, as NovaOS's tracker makes one (ModuleImport): its samples
    // kept until it is saved, then written as WAV files in Samples/<module>/ beside it; the module stays as it was
    private Task ImportModule(string path)
    {
        try
        {
            var (song, samples, notes) = ModuleImport.Import(path);
            Stop();
            TrackerEngine.Unsaved.Clear();
            foreach (var (file, data) in samples) TrackerEngine.Unsaved[file] = data;
            _song = song;
            _path = null;
            _importedFrom = path;
            ChiptuneSynth.SongPath = path;
            _undo.Clear();
            _redo.Clear();
            LoadSongIntoUi();
            _dirty = true;                              // (a new song: asked about when it closes)
            UpdateTitle();
            UpdateStatus();
            AddRecent(path);
            KeepTypingFocus();
            SetStatus($"{Path.GetFileName(path)}: {song.Patterns.Count} patterns, {song.Instruments.Count} instruments, as a new song. "
                + $"Save keeps it as a tracker song, its samples WAV files in Samples/{Nova68.Music.ModImport.Safe(Path.GetFileNameWithoutExtension(path))}/ beside it; the module stays as it was."
                + (notes.Count > 0 ? " " + notes[0] : ""));
        }
        catch (Exception ex) when (ex is FormatException or IOException or UnauthorizedAccessException)
        {
            SetStatus($"Could not open {Path.GetFileName(path)}: {ex.Message}");
        }
        return Task.CompletedTask;
    }

    /// <summary>Instrument → Take the instruments from: another song's (or module's) instruments in place of this one's,
    /// its patterns kept (for a new song, its sounds from one already made). Undo gives them back.</summary>
    private async void TakeInstruments_OnClick(object? sender, RoutedEventArgs e)
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Take the instruments from",
            FileTypeFilter = [new FilePickerFileType("Songs and modules") { Patterns = new[] { "*.amostrk", "*.mod", "*.xm" } }],
            SuggestedStartLocation = await StartFolderAsync(),
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        try
        {
            List<TrackerInstrument> taken;
            if (ModuleImport.IsModule(path))
            {
                var (song, samples, _) = ModuleImport.Import(path);
                taken = song.Instruments;
                foreach (var (file, data) in samples) TrackerEngine.Unsaved[file] = data;
            }
            else
            {
                taken = TrackerSong.Load(path).Instruments;
                // Their samples, found as that song finds them, kept until this one is saved (then beside it)
                var finder = TrackerEngine.FindSamples(path);
                foreach (var inst in taken)
                    if (inst.Sample.Length > 0 && finder.Load(inst.Sample) is { } data) TrackerEngine.Unsaved[inst.Sample] = data;
            }
            PushUndo();
            Stop();
            _song.Instruments = taken;
            LoadSongIntoUi(keepPositions: true);
            SongChanged();
            SetStatus($"The instruments of {Path.GetFileName(path)}: {taken.Count}. Undo gives this song's back.");
        }
        catch (Exception ex) when (ex is FormatException or IOException or UnauthorizedAccessException)
        {
            SetStatus($"Could not take them: {ex.Message}");
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  The menu
    // ════════════════════════════════════════════════════════════════

    // Set by AMOS Like Basic, so that a theme chosen here is its theme too; on its own the tracker
    // keeps the theme in AMOS Like Basic's settings, which both read when they start
    public static Action<string>? ThemeChanger { get; set; }

    private void BuildMenu()
    {
        // Cmd on a Mac, Ctrl elsewhere
        var cmd = OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control;
        MenuNew.InputGesture = new KeyGesture(Key.N, cmd);
        MenuOpen.InputGesture = new KeyGesture(Key.O, cmd);
        MenuSave.InputGesture = new KeyGesture(Key.S, cmd);
        MenuSaveAs.InputGesture = new KeyGesture(Key.S, cmd | KeyModifiers.Shift);
        MenuClose.InputGesture = new KeyGesture(Key.W, cmd);
        MenuUndo.InputGesture = new KeyGesture(Key.Z, cmd);
        MenuRedo.InputGesture = new KeyGesture(Key.Z, cmd | KeyModifiers.Shift);
        MenuLoop.InputGesture = new KeyGesture(Key.L, cmd);
        MenuSplitPlace.InputGesture = new KeyGesture(Key.E, cmd);
        MenuJoinPlaces.InputGesture = new KeyGesture(Key.J, cmd);
        MenuDuplicate.InputGesture = new KeyGesture(Key.D, cmd);
        MarkGrid();

        FillRecentMenu();

        // On a Mac the menus in the Mac's menu bar while the tracker is in front, not in the window
        MacMenus.Use(this, MainMenu.Items, UpdateMidiMenu);
        if (MacMenus.Mac) MainMenu.IsVisible = false;
    }

    // The songs opened or saved last, newest first, in the editor's settings
    private const int RecentCount = 10;

    private static List<string> RecentFiles() => Nova68.Editor.Settings.Load().RecentSongs;

    private void AddRecent(string path)
    {
        try
        {
            var settings = Nova68.Editor.Settings.Load();
            var list = settings.RecentSongs;
            list.RemoveAll(p => string.Equals(p, path, StringComparison.OrdinalIgnoreCase));
            list.Insert(0, path);
            if (list.Count > RecentCount) list.RemoveRange(RecentCount, list.Count - RecentCount);
            settings.Save();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
        FillRecentMenu();
    }

    private void FillRecentMenu()
    {
        var files = RecentFiles().Where(File.Exists).ToList();
        RecentMenu.IsEnabled = files.Count > 0;
        RecentMenu.ItemsSource = files.Select(f =>
        {
            var item = new MenuItem { Header = Path.GetFileName(f) };
            ToolTip.SetTip(item, f);
            item.Click += async (_, _) =>
            {
                if (!await ConfirmDiscardAsync()) return;
                await LoadFile(f);
            };
            return (object)item;
        }).ToList();
    }

    private void MenuClose_OnClick(object? sender, RoutedEventArgs e) => Close();
    private void MenuUndo_OnClick(object? sender, RoutedEventArgs e) => Undo();
    private void MenuRedo_OnClick(object? sender, RoutedEventArgs e) => Redo();
    private void MenuEditMode_OnClick(object? sender, RoutedEventArgs e) { SetEditMode(!Pattern.EditMode); KeepTypingFocus(); }
    private void MenuPlayFromRow_OnClick(object? sender, RoutedEventArgs e) => PlayPattern(Pattern.CursorRow);

    private const string ManualFile = "AMOS Like Basic - Manual.pdf";
    private const string ManualOnline = "https://github.com/MrSkutt/AmosLikeBasic/blob/main/Documentation/Manual/26-sound.md";

    private void MenuKeys_OnClick(object? sender, RoutedEventArgs e)
    {
        string c = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";
        string alt = OperatingSystem.IsMacOS() ? "Option" : "Alt";
        _ = ShowReportAsync("Keys", string.Join("\n", new[]
        {
            "Notes: the bottom row of letters (Z S X D C V G B H N J M) is one octave, the top row (Q 2 W 3 E R 5 T 6 Y 7 U I) the next; 1 lets go of the note (===).",
            "F1 / F2   the octave down / up",
            "Space   edit mode on and off (stops the music when it plays)",
            "Arrows, Tab, Page Up / Down, Home / End   move around the pattern",
            "Delete   clears the cell",
            "",
            "F3 / F4   the pattern page / the instrument page",
            "F5   play the song      F6   play the pattern      F7   play from the row      Esc   stop",
            "",
            $"{c}+C / X / V   copy, cut and paste the selection (Shift and the arrows select)",
            $"{c}+A   select all      {c}+↑ / ↓   transpose a semitone (with Shift an octave)",
            $"{c}+I / {c}+Backspace   insert / delete a row in the channel (with Shift in all of them); with a block chosen they move it",
            "                         a row down / up, and what is below it in its channels (a row in at its top / the row above it out)",
            $"{c}+Z   undo      {c}+Shift+Z or {c}+Y   redo",
            $"{alt}+↑ / ↓   the channel plays another pattern at this place      {alt}+N   a pattern of its own",
            $"{c}+E   split the place at the cursor's row      {c}+J   join the place with the next",
            $"{c}+L   loop: the place chosen played round by F5, and again: the whole song (the arrange page: drag along its ruler for several places, along the piano roll's for a beat or a bar)",
            "",
            "F8   the arrange page: the song as clips, and the clip chosen as a piano roll. Its arrows: Left / Right a row, Up / Down a channel.",
            $"{c}+drag from an empty place   a band chooses notes (with Shift: more of them)      {c}+click   a note chosen or let go",
            $"{c}+A   all the clip's notes      Esc   none      Delete   the chosen notes away      {c}+C / X / V   copy, cut, put at the cursor's row",
            "With notes chosen the arrows move them: Left / Right a row (Shift: a beat), Up / Down a key (Shift: an octave).",
            $"{c}+D   the notes chosen copied to after themselves, again and again      {c}+U   the notes (none chosen: all) put on the grid chosen in Edit → Quantise",
            $"{alt}+wheel over a note   its volume (of all the chosen, over one of them)      {alt}+↑ / ↓   the volume of the notes chosen",
            $"{c}+drag over the clips   a band chooses clips: dragged together ({alt}: copied), Delete takes them out, {c}+D copies them to after themselves",
            $"Shift in a curve's lane   a straight line from the value set last      {c}+wheel   nearer and further away",
            "",
            $"{c}+N   new      {c}+O   open      {c}+S   save      {c}+Shift+S   save as      {c}+W   close",
            "The number boxes: their arrows or the mouse wheel; type a number and Enter keeps it, Esc goes back.",
            "",
            "Effects of a 303: X00 accents the note (Xxx so much), Z00 holds it and slides into the next one (Zxx in xx ms).",
            "Create → 303 Line: a bass line by chance or by hand; Create → Drum Groove: drum patterns to change, try and write.",
            "",
            "MIDI: a keyboard or pads play the instrument chosen, several notes at once. In edit mode a note goes at the cursor, which moves on;",
            "the keys of a chord go in the channels to the right of it (round a channel of another instrument's notes), and while the song plays",
            "(the pattern shown) at the row playing, and a key let go is a note-off (===) there; a chord lets go of the notes of the one before it",
            "that it has not (===).",
            "A knob of the instrument page: drag up or down (Shift: finely) or the wheel; a double-click puts it (or a fader) back as a new instrument has it, one on its number types it.",
            "The right button on a knob or fader of the instrument page links it to a knob or fader of your controller: turn that one, and it follows.",
            "MIDI → Arpeggiator: the keys held played one at a time (up, down, up and down, as played, at random) over 1–4 octaves, a note",
            "every 1–4 rows, in the song's time; while the song plays in edit mode each note goes on its row in the cursor's channel.",
            "Every Tick, as 0xy: the chip's arpeggio, written as the lowest key with 0xy on each row held (the song stopped: one cell).",
            "MIDI → Chord Mode: a key plays the chord chosen on it (major, minor, seventh …), with the arpeggiator an arpeggio of it.",
            "Record Knob Turns as Effects (MIDI menu): in edit mode while the song plays, cutoff, resonance and pulse width turned are written",
            "at the row playing as G, H and I in the channels the instrument sounds in, and heard at once; the instrument stays as it was.",
            "The MIDI menu: whether velocity sets the volume, how many channels a chord takes, whether letting go writes a note-off, buttons that",
            "choose the next instrument and the one before (a program change chooses the instrument of its number), the links undone, the controllers.",
            "Song → Metronome (or the toolbar's box): a sound on every beat while the song plays, Metronome Sound its sound; Count In a Bar When",
            "Recording: in edit mode, a bar of it before the song."
        }), width: 760);            // (wide, so that few of its lines are two: it is long as it is)
    }

    // Help → Effects: the table stays open beside the tracker, one window of it
    private EffectsWindow? _effects;

    private void MenuEffects_OnClick(object? sender, RoutedEventArgs e)
    {
        if (_effects != null) { _effects.Activate(); return; }
        _effects = new EffectsWindow();
        _effects.Closed += (_, _) => _effects = null;
        _effects.Show(this);
    }

    private async void Save_OnClick(object? sender, RoutedEventArgs e) => await SaveAsync(false);
    private async void SaveAs_OnClick(object? sender, RoutedEventArgs e) => await SaveAsync(true);

    private async Task<bool> SaveAsync(bool askForName)
    {
        string? path = _path;
        if (path == null || askForName)
        {
            path = await SaveDialog.AskPathAsync(this, new FilePickerSaveOptions
            {
                Title = "Save song",
                FileTypeChoices = new[] { SongFileType },
                SuggestedFileName = _importedFrom is { } module ? Path.GetFileNameWithoutExtension(module) + ".amostrk" : SafeFileName(_song.Title),
                SuggestedStartLocation = await StartFolderAsync()
            });
            if (path == null) return false;
        }
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            var collected = KitSamples.Collect(_song, path);     // (samples from elsewhere: copied beside it)
            _song.Save(path);
            // A module's samples (or another song's, taken): WAV files beside it, where its instruments say
            foreach (var file in ModuleImport.WriteKept(path)) SampleBank.Forget(file);
            _importedFrom = null;
            _path = path;
            ChiptuneSynth.SongPath = path;
            _dirty = false;
            AddRecent(path);
            UpdateTitle();
            UpdateStatus();
            // Beside it the song as programs play it
            var n68s = Path.ChangeExtension(path, ".n68s");
            try
            {
                var warnings = new List<string>();
                Nova68.Core.SafeFile.WriteAllBytes(n68s, Nova68.Music.SongWriter.Write(Nova68.Music.TrackerSong.FromJson(_song.ToJson()),
                    TrackerEngine.FindSamples(path).Load, warnings));
                SetStatus($"Saved, and {Path.GetFileName(n68s)} for programs: in Basic {LoadLine()}, in assembler incbin it and MusicPlay."
                          + (collected > 0 ? $" {collected} samples copied into Samples/ beside it." : "")
                          + (warnings.Count > 0 ? " " + warnings[0] : ""));
            }
            catch (Exception ex) when (ex is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
            {
                SetStatus($"Saved; no {Path.GetFileName(n68s)}: {ex.Message}");
            }
            return true;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            SetStatus("Could not save: " + ex.Message);
            return false;
        }
    }

    // The song as a sound file, played by the ROM once from its start
    private async void ExportWav_OnClick(object? sender, RoutedEventArgs e)
    {
        var path = await SaveDialog.AskPathAsync(this, new FilePickerSaveOptions
        {
            Title = "Save as WAV",
            FileTypeChoices = new[] { new FilePickerFileType("WAV") { Patterns = new[] { "*.wav" } } },
            SuggestedFileName = SafeFileName(_song.Title) + ".wav",
            SuggestedStartLocation = await StartFolderAsync()
        });
        if (path == null) { KeepTypingFocus(); return; }
        Stop();
        SetStatus("Rendering the song…");
        var song = TrackerSong.FromJson(_song.ToJson());
        try
        {
            var engine = TrackerEngine.Shared;
            var samples = await Task.Run(() => engine.Render(song, _path, progress: p =>
                Dispatcher.UIThread.Post(() => SetStatus($"Rendering the song… {p:P0}"))));
            await Task.Run(() => TrackerEngine.WriteWav(path, samples, engine.SampleRate));
            SetStatus($"Saved {Path.GetFileName(path)}: {samples.Length / 2.0 / engine.SampleRate:0.0} s");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            SetStatus("Could not save the sound: " + ex.Message);
        }
        KeepTypingFocus();
    }

    private static string SafeFileName(string title)
    {
        var name = new string((title ?? "").Select(ch => Path.GetInvalidFileNameChars().Contains(ch) ? '_' : ch).ToArray()).Trim();
        return name.Length == 0 ? "song" : name.ToLowerInvariant().Replace(' ', '_');
    }

    // The line that loads the song in BASIC. The path counts from the project folder, as for images and sounds.
    private string LoadLine()
    {
        if (_path == null) return "";
        return $"TRACK LOAD \"{Path.GetFileNameWithoutExtension(_path)}.n68s\"";
    }

    private async Task<bool> ConfirmDiscardAsync()
    {
        if (!_dirty) return true;
        return await AskAsync("Unsaved changes", "The song has unsaved changes. Throw them away?", "Yes", "No");
    }

    private async void OnClosing(object? sender, WindowClosingEventArgs e)
    {
        if (_forceClose || !_dirty) return;
        e.Cancel = true;
        if (await ConfirmDiscardAsync())
        {
            _forceClose = true;
            Close();
        }
    }

    // SIMPLIFY: fewer instruments, with their arpeggios and vibratos as effects
    private async void InstSimplify_OnClick(object? sender, RoutedEventArgs e)
    {
        Simplify();
    }

    private void Simplify()
    {
        PushUndo();
        var r = InstrumentSimplifier.Simplify(_song);
        if (r.After == r.Before)
        {
            _undo.RemoveAt(_undo.Count - 1);
            SetStatus("Nothing to simplify: no instruments that are the same sound with an arpeggio or vibrato on top.");
            KeepTypingFocus();
            return;
        }
        Stop();
        LoadSongIntoUi(keepPositions: true);
        SongChanged();
        string effects = r.Arpeggios + r.Vibratos > 0
            ? $" {r.Arpeggios} arpeggios became 0xy and {r.Vibratos} vibratos 4xy in the patterns." : "";
        string patterns = r.PatternsMerged > 0 ? $" {r.PatternsMerged} patterns that became the same are written once." : "";
        SetStatus($"{r.Before} instruments became {r.After}.{effects}{patterns} It sounds nearly as before; undo ({(OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl")}+Z) brings the old ones back.");
        KeepTypingFocus();
    }

    // A window that tells what was found when a file was read, with a button for a next step
    /// <summary>How high a report's text may be on a screen whose working area is so high (in the window's units): the
    /// screen less the window's title bar, its buttons and some air, so that the whole window is on it.</summary>
    internal static double ReportRoom(double screenHeight) => Math.Max(160, screenHeight - 150);

    private async Task ShowReportAsync(string title, string text, (string label, Action action)? extra = null, double width = 520)
    {
        var ok = new Button { Content = "OK", Width = 80, Margin = new Thickness(5) };
        // never taller than the screen it is on: a long text (Help: Keys) scrolls, the buttons under it in sight
        var screen = Screens.ScreenFromWindow(this) ?? Screens.Primary;
        double room = screen is null ? 600 : screen.WorkingArea.Height / screen.Scaling;
        var dialog = new Window
        {
            Title = title,
            Width = screen is null ? width : Math.Min(width, screen.WorkingArea.Width / screen.Scaling - 40),
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            CanResize = false
        };
        ok.Click += (_, _) => dialog.Close();
        var lines = new StackPanel { Margin = new Thickness(14, 14, 14, 0), Spacing = 2 };
        foreach (var line in text.Split('\n'))
            lines.Children.Add(new TextBlock { Text = line.Length == 0 ? " " : line, TextWrapping = TextWrapping.Wrap });
        ((TextBlock)lines.Children[0]).FontWeight = FontWeight.Bold;
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(14, 8, 14, 14) };
        if (extra is { } x)
        {
            lines.Children.Add(new TextBlock
            {
                Text = "Simplify instruments makes fewer instruments: the arpeggios and vibratos become effects in the patterns, " +
                       "and instruments that sound nearly the same become one. Easier to change, but it sounds nearly, not exactly, " +
                       "as the file does. Undo brings it back; the SIMPLIFY button does it later too.",
                TextWrapping = TextWrapping.Wrap, FontSize = 12, Margin = new Thickness(0, 6, 0, 0)
            });
            var more = new Button { Content = x.label, Margin = new Thickness(5) };
            more.Click += (_, _) => { dialog.Close(); x.action(); };
            buttons.Children.Add(more);
        }
        buttons.Children.Add(ok);
        var scroller = new ScrollViewer
        {
            Content = lines, MaxHeight = ReportRoom(room),
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Disabled,
            VerticalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
        };
        var all = new DockPanel();
        DockPanel.SetDock(buttons, Dock.Bottom);
        all.Children.Add(buttons);
        all.Children.Add(scroller);
        dialog.Content = all;
        await dialog.ShowDialog(this);
        KeepTypingFocus();
    }

    private async Task<bool> AskAsync(string title, string message, string yes, string no)
    {
        var dialog = new Window
        {
            Title = title,
            Width = 380,
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            CanResize = false
        };
        var tcs = new TaskCompletionSource<bool>();
        var yesButton = new Button { Content = yes, Width = 80, Margin = new Thickness(5) };
        var noButton = new Button { Content = no, Width = 80, Margin = new Thickness(5) };
        yesButton.Click += (_, _) => { tcs.TrySetResult(true); dialog.Close(); };
        noButton.Click += (_, _) => { tcs.TrySetResult(false); dialog.Close(); };
        dialog.Closed += (_, _) => tcs.TrySetResult(false);
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(10),
            Children =
            {
                new TextBlock { Text = message, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 10) },
                new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Children = { yesButton, noButton } }
            }
        };
        await dialog.ShowDialog(this);
        return await tcs.Task;
    }

    // ════════════════════════════════════════════════════════════════
    //  Title and status bar
    // ════════════════════════════════════════════════════════════════

    private void UpdateTitle()
    {
        string name = _path != null ? Path.GetFileName(_path)
            : _importedFrom != null ? $"{Path.GetFileName(_importedFrom)}, as a new song" : "untitled";
        string mode = _song.Ym != null ? " (maxYMiser: AMOS Like Basic only)" : _song.Mode != null ? $" ({_song.Mode})" : "";
        Title = $"Tracker - {name}{mode}{(_dirty ? " *" : "")}";
    }

    private string? _message;
    private DateTime _messageTime;

    private void SetStatus(string message)
    {
        _message = message;
        _messageTime = DateTime.UtcNow;
        UpdateStatus();
        // The message stays for a while, then the keys are shown again
        DispatcherTimer.RunOnce(UpdateStatus, TimeSpan.FromSeconds(6.1));
    }

    private void UpdateStatus()
    {
        if (_message != null && (DateTime.UtcNow - _messageTime).TotalSeconds < 6)
        {
            StatusText.Text = _message;
            return;
        }
        _message = null;
        StatusText.Text = (_path != null ? LoadLine() + "    " : "") + KeyHelp;
    }
}
