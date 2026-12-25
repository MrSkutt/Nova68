using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Nova68.Music;

namespace Nova68.Editor.Music;

/// <summary>
/// Create → 303 Line…: a TB-303's front for the song in the tracker. Its knobs are the instrument's, its steps are written in
/// a channel of the pattern shown at each change (so they are heard at once while it plays), and RANDOM makes a new line, or
/// only its notes, rests, slides or accents. A line that was better can be gone back to.
/// </summary>
public sealed class AcidWindow : Window
{
    private readonly TrackerWindow _tracker;
    private readonly AcidLine _line;
    private readonly AcidSteps _steps;
    private readonly List<(AcidStep[] Steps, int Root)> _lines = [];        // the lines there have been, and which this is
    private int _at = -1;
    private int _channel;
    private bool _filling;
    private readonly List<Action> _refresh = [];
    private readonly TextBlock _place = new() { FontFamily = SynthLook.Mono, FontSize = 15, FontWeight = FontWeight.Bold, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly TextBlock _told = new() { FontFamily = SynthLook.Mono, FontSize = 10.5, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly LedButton _play = new() { Text = "PLAY" }, _back = new() { Text = "◀ THE LINE BEFORE" }, _forward = new() { Text = "THE NEXT ▶" };
    private readonly DispatcherTimer _timer;

    private static readonly string[] Roots = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];

    /// <param name="line">The line to begin with: the channel's, or a new one.</param>
    /// <param name="channel">The channel (from 0) it is written in.</param>
    public AcidWindow(TrackerWindow tracker, AcidLine line, int channel)
    {
        (_tracker, _line, _channel) = (tracker, line, channel);
        Title = "303 Line";
        SizeToContent = SizeToContent.WidthAndHeight;
        CanResize = false;
        ShowInTaskbar = false;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = Palette.Brush(Palette.Panel);
        _steps = new AcidSteps { Line = line };
        _steps.Changed += key => Changed(key);
        Content = new Border { Padding = new Thickness(12), Child = SynthLook.Panel(Front()) };
        MacMenus.UseClose(this);
        KeyDown += OnKey;
        _timer = new DispatcherTimer(TimeSpan.FromMilliseconds(40), DispatcherPriority.Background, (_, _) =>
        {
            _play.IsOn = _tracker.IsPlaying;
            _steps.Playing = _tracker.PlayingRow;
        });
        _timer.Start();
        Closed += (_, _) => _timer.Stop();
        Remember();
        Refresh();
    }

    public AcidLine Line => _line;
    public int Channel => _channel;

    // ── The front ────────────────────────────────────────────────────

    private Control Front()
    {
        var front = new StackPanel { Spacing = 8, Width = AcidSteps.Wide };
        var top = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*,Auto") };
        top.Children.Add(new StackPanel
        {
            VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 22, 0),
            Children =
            {
                new TextBlock { Text = "303 Line", FontSize = 25, FontWeight = FontWeight.Bold, FontStyle = FontStyle.Italic, Foreground = new SolidColorBrush(SynthLook.Print) },
                SynthLook.Printed("A BASS THAT SLIDES", 9, dim: true),
            },
        });
        var lcd = new Lcd(new StackPanel { Children = { _told, _place } }) { MinWidth = 330, HorizontalAlignment = HorizontalAlignment.Left };
        Grid.SetColumn(lcd, 1);
        top.Children.Add(lcd);
        var run = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        run.Children.Add(Tip(_play, "The pattern round and round (Space); a line is heard as it is changed"));
        _play.Click += _tracker.PlayOrStop;
        run.Children.Add(Button("◀ CH", () => MoveTo(_channel - 1), "Write it in the channel before (it is taken out of this one)"));
        run.Children.Add(Button("CH ▶", () => MoveTo(_channel + 1), "Write it in the next channel (it is taken out of this one)"));
        Grid.SetColumn(run, 2);
        top.Children.Add(run);
        front.Children.Add(top);

        // The 303's own knobs: the instrument's
        var knobs = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 6, 0, 0), HorizontalAlignment = HorizontalAlignment.Center };
        var waves = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 6, 14, 0) };
        foreach (var (wave, name) in new[] { ("Sawtooth", "SAW"), ("Square", "SQUARE") })
        {
            var b = Button(name, () => { _tracker.EditAcid("wave", i => i.Wave = wave); Refresh(); });
            _refresh.Add(() => b.IsOn = _tracker.AcidInstrument?.Wave == wave);
            waves.Children.Add(b);
        }
        knobs.Children.Add(waves);
        Of(knobs, "CUT OFF", 80, 6000, i => i.Cutoff, (i, v) => i.Cutoff = v, "cutoff", "0", " Hz", log: true);
        Of(knobs, "RESONANCE", 0, 98, i => i.Resonance, (i, v) => i.Resonance = v, "resonance", "0", " %");
        Of(knobs, "ENV MOD", 0, 15000, i => i.FilterEnvDepth, (i, v) => i.FilterEnvDepth = v, "fenv depth", "0", "",
            text: v => Math.Log2(1 + v / 500).ToString("0.0", CultureInfo.InvariantCulture) + " oct", bend: true);
        Of(knobs, "DECAY", 100, 3000, i => i.FilterEnvDecay, (i, v) => i.FilterEnvDecay = v, "fenv decay", "0", " ms", log: true);
        Of(knobs, "ACCENT", 0, 100, i => i.Accent ?? Nova68.Music.TrackerInstrument.DefaultAccent, (i, v) => i.Accent = v, "accent", "0", " %");
        Of(knobs, "SLIDE", 5, 400, i => i.Glide ?? Nova68.Music.TrackerInstrument.DefaultGlide, (i, v) => i.Glide = v, "glide", "0", " ms", log: true);
        Of(knobs, "GATE", 10, 100, i => i.Gate <= 0 ? 100 : i.Gate, (i, v) => i.Gate = v, "gate", "0", " %");
        Of(knobs, "ECHO", 0, 60, i => i.EchoMix, (i, v) => { i.EchoMix = v; if (i.EchoSyncRows == 0) i.EchoSyncRows = 3; }, "echo mix", "0", " %");
        Of(knobs, "VOLUME", 0, 1, i => i.Volume, (i, v) => i.Volume = v, "volume", "0.00", "");
        front.Children.Add(knobs);

        front.Children.Add(_steps);

        // By chance
        var chance = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*"), Margin = new Thickness(0, 4, 0, 0) };
        var random = new BigButton { Text = "RANDOM", Margin = new Thickness(0, 4, 18, 0) };
        ToolTip.SetTip(random, "A new line: other notes, rests, slides and accents (R)");
        random.Click += () => Random(_line.New);
        chance.Children.Add(random);
        var right = new StackPanel { Spacing = 4 };
        Grid.SetColumn(right, 1);
        var only = new WrapPanel();
        only.Children.Add(Button("NOTES", () => Random(_line.NewNotes), "Other notes, the rhythm kept (N)"));
        only.Children.Add(Button("RESTS", () => Random(_line.NewRhythm), "Other steps that rest"));
        only.Children.Add(Button("SLIDES", () => Random(_line.NewSlides), "Other slides (S)"));
        only.Children.Add(Button("ACCENTS", () => Random(_line.NewAccents), "Other accents (A)"));
        only.Children.Add(new Border { Width = 14 });
        only.Children.Add(Button("◀", () => { _line.Shift(-1); Changed("acid shift"); }, "All of it a step earlier (←)"));
        only.Children.Add(Button("▶", () => { _line.Shift(1); Changed("acid shift"); }, "All of it a step later (→)"));
        only.Children.Add(new Border { Width = 14 });
        _back.Click += () => GoTo(_at - 1);
        _forward.Click += () => GoTo(_at + 1);
        only.Children.Add(Tip(_back, "The line there was before RANDOM"));
        only.Children.Add(_forward);
        right.Children.Add(only);
        var how = new StackPanel { Orientation = Orientation.Horizontal };
        How(how, "NOTES", () => _line.Notes, v => _line.Notes = v, "How many steps sound");
        How(how, "SLIDES", () => _line.Slides, v => _line.Slides = v, "How many steps slide into the next");
        How(how, "ACCENTS", () => _line.Accents, v => _line.Accents = v, "How many steps are accented");
        How(how, "OCTAVES", () => _line.Octaves, v => _line.Octaves = v, "How often a note is an octave up");
        var key = new StackPanel { Margin = new Thickness(20, 8, 0, 0), Spacing = 6 };
        var roots = new ComboBox { Width = 92, ItemsSource = Enumerable.Range(24, 25).Select(n => $"{Roots[n % 12]}-{n / 12 - 1}").ToList() };
        roots.SelectionChanged += (_, _) => { if (!_filling && roots.SelectedIndex >= 0) { _line.Root = 24 + roots.SelectedIndex; Changed("acid root"); } };
        _refresh.Add(() => roots.SelectedIndex = Math.Clamp(_line.Root - 24, 0, 24));
        var scales = new ComboBox { Width = 170, ItemsSource = AcidLine.Scales.Select(s => s.Name).ToList() };
        scales.SelectionChanged += (_, _) => { if (!_filling && scales.SelectedIndex >= 0) { _line.Scale = scales.SelectedIndex; _line.Fit(); Changed("acid scale"); } };
        _refresh.Add(() => scales.SelectedIndex = _line.Scale);
        key.Children.Add(new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, Children = { Tip(roots, "The line's lowest note, which it comes back to"), Tip(scales, "The notes it is made of: another scale puts the line's into it") } });
        var lengths = new StackPanel { Orientation = Orientation.Horizontal };
        foreach (var n in new[] { 8, 12, 16, 32 })
        {
            var steps = n;
            var b = Button($"{n}", () => { _line.Length = steps; Changed("acid length"); }, $"{n} steps, then round again");
            _refresh.Add(() => b.IsOn = _line.Length == steps);
            lengths.Children.Add(b);
        }
        var named = SynthLook.Printed("STEPS", 9.5, dim: true);
        named.VerticalAlignment = VerticalAlignment.Center;
        named.Margin = new Thickness(2, 0, 0, 4);
        lengths.Children.Add(named);
        key.Children.Add(lengths);
        how.Children.Add(key);
        right.Children.Add(how);
        chance.Children.Add(right);
        front.Children.Add(chance);
        front.Children.Add(SynthLook.Printed("Draw the notes, click one to rest it, and light A (accent) and S (slide into the next) under them. In the pattern an accent is X00 and a slide Z00. " +
                                             "Cmd+Z in the tracker undoes.", 9.5, dim: true));
        return front;
    }

    private static T Tip<T>(T c, string tip) where T : Control
    {
        ToolTip.SetTip(c, tip);
        return c;
    }

    private static LedButton Button(string text, Action click, string? tip = null)
    {
        var b = new LedButton { Text = text };
        if (tip is not null) ToolTip.SetTip(b, tip);
        b.Click += click;
        return b;
    }

    // A knob of the instrument's. bend: finer at its beginning
    private void Of(StackPanel row, string label, double min, double max, Func<TrackerInstrument, double> get, Action<TrackerInstrument, double> set,
        string key, string format, string unit, bool log = false, Func<double, string>? text = null, bool bend = false)
    {
        double From(double v) => bend ? Math.Sqrt(Math.Max(0, v - min) / (max - min)) : v;
        double To(double p) => bend ? min + p * p * (max - min) : p;
        var knob = new Knob
        {
            Label = label, Minimum = bend ? 0 : min, Maximum = bend ? 1 : max, Logarithmic = log, Margin = new Thickness(1, 2, 1, 2), Width = 70,
            ValueText = p => text?.Invoke(To(p)) ?? To(p).ToString(format, CultureInfo.InvariantCulture) + unit,
        };
        knob.ValueChanged += p => { if (!_filling) _tracker.EditAcid(key, i => set(i, To(p)), label, To(p)); };
        _refresh.Add(() =>
        {
            knob.IsEnabled = _tracker.AcidInstrument is not null;
            if (_tracker.AcidInstrument is { } i) knob.Value = From(get(i));
        });
        row.Children.Add(knob);
    }

    private void How(StackPanel row, string label, Func<int> get, Action<int> set, string tip)
    {
        var knob = Tip(new Knob { Label = label, Minimum = 0, Maximum = 100, Step = 1, Unit = "%", Margin = new Thickness(0, 2, 2, 2) }, tip);
        knob.ValueChanged += v => set((int)Math.Round(v));
        _refresh.Add(() => knob.Value = get());
        row.Children.Add(knob);
    }

    // ── What is done ─────────────────────────────────────────────────

    /// <summary>A part made by chance (all of it, with <see cref="AcidLine.New"/>): written, and the line before kept.</summary>
    public void Random(Action make)
    {
        make();
        Changed(null);
        Remember();
        Refresh();
    }

    private void Remember()
    {
        if (_at < _lines.Count - 1) _lines.RemoveRange(_at + 1, _lines.Count - _at - 1);
        _lines.Add((_line.Copy(), _line.Root));
        if (_lines.Count > 200) _lines.RemoveAt(0);
        _at = _lines.Count - 1;
    }

    private void GoTo(int at)
    {
        if (at < 0 || at >= _lines.Count) return;
        _at = at;
        _line.Restore(_lines[at].Steps);
        _line.Root = _lines[at].Root;
        Changed(null);
    }

    // The line is written as it is now. key: what undo groups the changes by, null a step of its own
    private void Changed(string? key)
    {
        if (_at >= 0 && key is not null) _lines[_at] = (_line.Copy(), _line.Root);      // (changed by hand: this line, as it is now)
        _tracker.WriteAcid(_line, _channel, key);
        Refresh();
    }

    private void MoveTo(int channel)
    {
        if (!_tracker.MoveAcid(_line, _channel, channel)) return;
        _channel = channel;
        Refresh();
    }

    public void Refresh()
    {
        _filling = true;
        foreach (var r in _refresh) r();
        _filling = false;
        _back.IsEnabled = _at > 0;
        _forward.IsEnabled = _at < _lines.Count - 1;
        _told.Text = $"PATTERN {_tracker.PatternShown:D2}  CHANNEL {_channel + 1}  LINE {_at + 1} OF {_lines.Count}";
        _place.Text = _tracker.AcidInstrument?.Name.ToUpperInvariant() ?? "NO INSTRUMENT";
        _steps.InvalidateVisual();
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Handled || e.KeyModifiers != KeyModifiers.None) return;
        switch (e.Key)
        {
            case Key.Space: _tracker.PlayOrStop(); break;
            case Key.R: Random(_line.New); break;
            case Key.N: Random(_line.NewNotes); break;
            case Key.S: Random(_line.NewSlides); break;
            case Key.A: Random(_line.NewAccents); break;
            case Key.Left: _line.Shift(-1); Changed("acid shift"); break;
            case Key.Right: _line.Shift(1); Changed("acid shift"); break;
            case Key.Escape: Close(); break;
            default: return;
        }
        e.Handled = true;
    }
}

/// <summary>The line's steps: a grid of two octaves to draw the notes in, a light for its accent and one for its slide under each.</summary>
public sealed class AcidSteps : Control
{
    public const double Wide = 840;
    private const double Left = 34, Row = 6.6, GridHigh = Row * (AcidLine.MostOver + 1), Lamp = 22;

    public AcidLine? Line { get; set; }

    /// <summary>A change by hand; what undo groups it by.</summary>
    public event Action<string>? Changed;

    private int _playing = -1;
    /// <summary>The row of the pattern that plays, or −1.</summary>
    public int Playing
    {
        set
        {
            if (value == _playing) return;
            _playing = value;
            InvalidateVisual();
        }
    }

    private enum Drag { None, Note, Accent, Slide }
    private Drag _drag;
    private bool _light, _moved, _wasOn;
    private int _from;

    public AcidSteps()
    {
        Width = Wide;
        Height = GridHigh + 2 * Lamp + 24;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.Hand);
    }

    private double Each => (Bounds.Width - Left) / Math.Max(1, Line?.Length ?? 16);
    private int StepAt(double x) => Math.Clamp((int)((x - Left) / Each), 0, Line!.Length - 1);
    private int NoteAt(double y) => Line!.InScale(AcidLine.MostOver - (int)Math.Floor((y - 4) / Row));

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        var p = e.GetPosition(this);
        if (Line is null || p.X < Left) return;
        var i = StepAt(p.X);
        var step = Line[i];
        _from = i;
        _moved = false;
        if (p.Y < GridHigh + 8)
        {
            _drag = Drag.Note;
            _wasOn = step.On && Math.Abs(step.Note - (AcidLine.MostOver - (p.Y - 4) / Row)) < 2.2;       // (its own note: a click rests it)
            if (!_wasOn) Set(i, step with { Note = NoteAt(p.Y), On = true });
        }
        else if (p.Y < GridHigh + 12 + Lamp)
        {
            _drag = Drag.Accent;
            _light = !step.Accent;
            Set(i, step with { Accent = _light });
        }
        else
        {
            _drag = Drag.Slide;
            _light = !step.Slide;
            Set(i, step with { Slide = _light });
        }
        e.Pointer.Capture(this);
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (_drag == Drag.None || Line is null) return;
        var p = e.GetPosition(this);
        var i = StepAt(p.X);
        if (_drag == Drag.Note)
        {
            var note = NoteAt(p.Y);
            if (!_moved && i == _from && note == Line[i].Note) return;
            _moved = true;
            Set(i, Line[i] with { Note = note, On = true });
        }
        else Set(i, _drag == Drag.Accent ? Line[i] with { Accent = _light } : Line[i] with { Slide = _light });
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (_drag == Drag.Note && !_moved && _wasOn && Line is not null) Set(_from, Line[_from] with { On = false });
        _drag = Drag.None;
        e.Pointer.Capture(null);
    }

    private void Set(int i, AcidStep step)
    {
        if (Line![i] == step) return;
        Line[i] = step;
        Changed?.Invoke("acid steps");
        InvalidateVisual();
    }

    private static readonly IBrush Screen = new SolidColorBrush(SynthLook.ScreenBg), RowLine = new SolidColorBrush(Color.Parse("#12241A")),
        RootLine = new SolidColorBrush(Color.Parse("#2C5B3E")), Beat = new SolidColorBrush(Color.FromArgb(26, 125, 255, 158)), Now = new SolidColorBrush(Color.FromArgb(46, 255, 255, 255)),
        Note = new SolidColorBrush(Color.Parse("#57C979")), Strong = new SolidColorBrush(Color.Parse("#FFC14A")), Rest = new SolidColorBrush(Color.Parse("#1D3527"));

    public override void Render(DrawingContext ctx)
    {
        if (Line is not { } line) return;
        var each = Each;
        double Y(int note) => 4 + (AcidLine.MostOver - note) * Row;
        ctx.DrawRectangle(Screen, new Pen(Brushes.Black, 1), new Rect(Left, 0, Bounds.Width - Left, GridHigh + 8), 3, 3);
        var scale = AcidLine.Scales[line.Scale].Notes;
        for (var n = 0; n <= AcidLine.MostOver; n++)
        {
            if (scale.Contains(n % 12)) ctx.FillRectangle(n % 12 == 0 ? RootLine : RowLine, new Rect(Left + 1, Y(n) + Row / 2 - 0.5, Bounds.Width - Left - 2, 1));
            if (n % 12 == 0) Text(ctx, $"{Name(line.Root + n)}", 9, SynthLook.PrintDim, new Point(2, Y(n) - 3));
        }
        Text(ctx, "A", 11, SynthLook.Print, new Point(20, GridHigh + 15));
        Text(ctx, "S", 11, SynthLook.Print, new Point(20, GridHigh + 15 + Lamp));

        for (var i = 0; i < line.Length; i++)
        {
            var step = line[i];
            var x = Left + i * each;
            if (i % 4 == 0) ctx.FillRectangle(Beat, new Rect(x + 1, 1, each - 1, GridHigh + 6));
            if (_playing >= 0 && _playing % line.Length == i) ctx.FillRectangle(Now, new Rect(x + 1, 1, each - 1, GridHigh + 6));
            var next = line[(i + 1) % line.Length];
            var colour = !step.On ? Rest : step.Accent ? Strong : Note;
            // A note is as long as it is held: half its step, or all of it when it slides, and then the slide itself
            var long_ = step.On && step.Slide ? each : each * 0.58;
            ctx.DrawRectangle(colour, null, new Rect(x + 2, Y(step.Note), Math.Max(3, long_ - 3), Row), 2, 2);
            if (step.On && step.Slide && i + 1 < line.Length)
            {
                var to = new StreamGeometry();
                using (var g = to.Open())
                {
                    g.BeginFigure(new Point(x + each - 2, Y(step.Note) + Row / 2), false);
                    g.CubicBezierTo(new Point(x + each + each * 0.14, Y(step.Note) + Row / 2), new Point(x + each, Y(next.Note) + Row / 2), new Point(x + each + each * 0.3, Y(next.Note) + Row / 2));
                    g.EndFigure(false);
                }
                ctx.DrawGeometry(null, new Pen(colour, 2.4), to);
            }
            Light(ctx, new Point(x + each / 2, GridHigh + 12 + Lamp / 2), step.Accent, SynthLook.Led, step.On);
            Light(ctx, new Point(x + each / 2, GridHigh + 12 + Lamp * 1.5), step.Slide, SynthLook.Phosphor, step.On);
            if (each > 34 || i % 2 == 0)
                Text(ctx, step.On ? Name(line.Root + step.Note) : "·", 9, step.On ? SynthLook.Print : SynthLook.PrintDim, new Point(x + each / 2, GridHigh + 13 + Lamp * 2), centred: true);
        }
    }

    private static string Name(int note) => TrackerCell.NoteName(note).Replace("-", "");

    // (a rest's: lit, but not shining, as it is not heard)
    private static void Light(DrawingContext ctx, Point c, bool on, Color colour, bool heard)
    {
        if (on && !heard) colour = Color.FromRgb((byte)(colour.R / 2.6), (byte)(colour.G / 2.6), (byte)(colour.B / 2.6));
        if (on && heard) ctx.DrawEllipse(new SolidColorBrush(Color.FromArgb(60, colour.R, colour.G, colour.B)), null, c, 9, 9);
        ctx.DrawEllipse(new SolidColorBrush(on ? colour : Color.Parse("#2A2C31")), new Pen(new SolidColorBrush(Color.Parse("#0C0D0F")), 1.2), c, 5.5, 5.5);
    }

    private static void Text(DrawingContext ctx, string text, double size, Color colour, Point at, bool centred = false)
    {
        var t = new FormattedText(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(SynthLook.Mono), size, new SolidColorBrush(colour));
        ctx.DrawText(t, centred ? new Point(at.X - t.Width / 2, at.Y) : at);
    }
}

/// <summary>A large round-cornered button, for what a window is there for.</summary>
public sealed class BigButton : Control
{
    public string Text { get; set; } = "";
    public double Size { get; set; } = 19;
    public event Action? Click;
    private bool _down, _lit = true;

    /// <summary>Whether there is something for it to do: else it is as if its light were out (it can be pressed all the same).</summary>
    public bool IsLit
    {
        get => _lit;
        set { if (_lit != value) { _lit = value; InvalidateVisual(); } }
    }

    public BigButton()
    {
        Width = 150;
        Height = 86;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.Hand);
        VerticalAlignment = VerticalAlignment.Top;
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        _down = true;
        InvalidateVisual();
        e.Handled = true;
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        if (!_down) return;
        _down = false;
        InvalidateVisual();
        if (new Rect(Bounds.Size).Contains(e.GetPosition(this))) Click?.Invoke();
        e.Handled = true;
    }

    public override void Render(DrawingContext ctx)
    {
        var r = new Rect(1, 1, Bounds.Width - 2, Bounds.Height - 4);
        ctx.DrawRectangle(new SolidColorBrush(Color.Parse("#7A3A0C")), null, r.Translate(new Vector(0, 3)), 8, 8);
        ctx.DrawRectangle(new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
            GradientStops = !_lit ? [new GradientStop(Color.Parse("#8A6A4E"), 0), new GradientStop(Color.Parse("#6E4F36"), 1)] : _down ? [new GradientStop(Color.Parse("#C96A1C"), 0), new GradientStop(Color.Parse("#E07E28"), 1)]
                : [new GradientStop(Color.Parse("#FFAE4E"), 0), new GradientStop(Color.Parse("#E07C22"), 1)],
        }, new Pen(new SolidColorBrush(Color.Parse("#5A2A08")), 1), _down ? r.Translate(new Vector(0, 2)) : r, 8, 8);
        var t = new FormattedText(Text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(SynthLook.Mono, FontStyle.Normal, FontWeight.Bold), Size, new SolidColorBrush(Color.Parse("#2A1204")));
        ctx.DrawText(t, new Point((Bounds.Width - t.Width) / 2, (Bounds.Height - t.Height) / 2 + (_down ? 1 : -1)));
    }
}
