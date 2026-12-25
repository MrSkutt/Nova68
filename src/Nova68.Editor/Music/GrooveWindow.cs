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
/// Create → Drum Groove…: ready-made drum patterns, house to bossa nova, to change and to try. What is made here is heard with
/// the song as it is made, but it is not in the song until WRITE IT puts it in the pattern shown. A ready-made groove is never
/// changed: what one does to it is a copy, which can be kept under a name of its own.
/// </summary>
public sealed class GrooveWindow : Window
{
    // A groove in the list: as it was, and as it has become here
    private sealed class Item(string label, DrumPattern was, bool own)
    {
        public string Label = label;
        public DrumPattern Was = was;
        public DrumPattern Now = was.Copy();
        public bool Own = own;
        public readonly List<DrumPattern> Before = [];
        public TextBlock Text = new() { FontSize = 12.5, Foreground = new SolidColorBrush(SynthLook.Print) };
        public void Show() => Text.Text = (Own ? "★ " : "") + Label + (Now.SameAs(Was) ? "" : " •");
    }

    private readonly TrackerWindow _tracker;
    private readonly List<Item> _items = [];
    private readonly ListBox _list = new() { Background = Brushes.Transparent, Width = 196, Height = 470 };
    private readonly GrooveGrid _grid = new();
    private readonly BigButton _write = new() { Text = "WRITE IT", Width = 128, Height = 44, Size = 15 };
    private readonly LedButton _play = new() { Text = "PLAY" }, _fill = new() { Text = "A FILL AT THE END", IsOn = true }, _tempo = new() { Text = "ITS TEMPO" },
        _each = new() { Text = "ANEW EACH TIME ROUND" }, _was = new() { Text = "AS IT WAS" }, _undo = new() { Text = "UNDO" }, _forget = new() { Text = "FORGET" }, _more = new() { Text = "+ DRUM" };
    private readonly TextBlock _name = new() { FontFamily = SynthLook.Mono, FontSize = 18, FontWeight = FontWeight.Bold, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly TextBlock _told = new() { FontFamily = SynthLook.Mono, FontSize = 10.5, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly TextBlock _shifted = SynthLook.Printed("", 9.5, dim: true);
    private readonly Dictionary<string, LedButton> _kits = [];
    private readonly LedButton[] _swings = new LedButton[3];
    private readonly LedButton[] _lengths = [new() { Text = "16" }, new() { Text = "32" }];
    private readonly Knob _life = new() { Label = "LIFE", Minimum = 0, Maximum = 100, Step = 1, Unit = "%", Value = 25 };
    private readonly Knob _least = Volume("MIN", 24), _most = Volume("MAX", 58);
    private readonly TextBox _keepAs = new() { Width = 170, FontSize = 12, PlaceholderText = "A name of its own" };
    private readonly DispatcherTimer _timer;
    private readonly Random _random;
    private string? _kit;                               // null: the groove's own
    private int _swing = -1, _seed = 1;                 // −1: the groove's own
    private readonly int _channel;
    private bool _written = true, _heard, _showing;     // written: as it is here, it is in the pattern (or nothing has been done yet)
    private string _lastKey = "";
    private int _pattern;

    private static Knob Volume(string label, int value) => new()
    {
        Label = label, Minimum = 1, Maximum = 64, Step = 1, Value = value, ValueText = v => $"{v:0} ({(int)v:X2})",
    };

    /// <param name="channel">The first of the channels (from 0) it writes in.</param>
    /// <param name="there">The drums that are in them already, to go on with; null for none.</param>
    public GrooveWindow(TrackerWindow tracker, int channel, DrumPattern? there = null, int? seed = null)
    {
        (_tracker, _channel) = (tracker, channel);
        _random = seed is { } s ? new Random(s) : new Random();
        Title = "Drum Groove";
        SizeToContent = SizeToContent.WidthAndHeight;
        CanResize = false;
        ShowInTaskbar = false;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = Palette.Brush(Palette.Panel);
        if (there is not null) _items.Add(new Item(there.Name, there, false));
        _items.AddRange(DrumGrooves.All.Select(g => new Item(g.Name, DrumPattern.Of(g), false)));
        _items.AddRange(Kept.Grooves.Load().Select(g => new Item(g.Name, g, true)));
        Content = new Border { Padding = new Thickness(12), Child = SynthLook.Panel(Front()) };
        MacMenus.UseClose(this);
        CreateKeys.Attach(this, _list, _keepAs, Keep, Press);
        _timer = new DispatcherTimer(TimeSpan.FromMilliseconds(40), DispatcherPriority.Background, (_, _) =>
        {
            _play.IsOn = _tracker.IsPlaying;
            _grid.Playing = _tracker.PlayingRow;
            if (_pattern == _tracker.PatternShown) return;                      // (another pattern: it is for that now)
            _pattern = _tracker.PatternShown;
            Undone();
        });
        _timer.Start();
        Closed += (_, _) => _timer.Stop();
        _pattern = tracker.PatternShown;
        Fill(0);
        Refresh();
    }

    private Item Current => _items[Math.Clamp(_list.SelectedIndex, 0, _items.Count - 1)];

    /// <summary>The groove being made.</summary>
    public DrumPattern Groove => Current.Now;

    /// <summary>Whether it is in the pattern as it is here.</summary>
    public bool Written => _written;

    /// <summary>The groove of this name chosen, as with a click.</summary>
    public void Choose(string name) => _list.SelectedIndex = _items.FindIndex(i => i.Label == name);

    private void Fill(int chosen)
    {
        _showing = true;
        foreach (var i in _items)
        {
            i.Text = new TextBlock { FontSize = 12.5, Foreground = new SolidColorBrush(SynthLook.Print) };      // (a new one: the old is still in the list's old row)
            i.Show();
        }
        _list.ItemsSource = _items.Select(i => i.Text).ToList();
        _list.SelectedIndex = chosen;
        _showing = false;
    }

    // ── The front ────────────────────────────────────────────────────

    private Control Front()
    {
        var front = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*") };
        _list.SelectionChanged += (_, _) =>
        {
            if (_showing || _list.SelectedIndex < 0) return;
            _lastKey = "";
            Hear();
            Refresh();
        };
        front.Children.Add(new Border { Child = _list, Margin = new Thickness(0, 0, 16, 0), Background = new SolidColorBrush(Color.FromArgb(70, 0, 0, 0)), CornerRadius = new CornerRadius(4), VerticalAlignment = VerticalAlignment.Top });
        var right = new StackPanel { Spacing = 8, Width = GrooveGrid.Wide };
        Grid.SetColumn(right, 1);
        front.Children.Add(right);

        var top = new Grid { ColumnDefinitions = new ColumnDefinitions("*,Auto,Auto") };
        top.Children.Add(new Lcd(new StackPanel { Children = { _told, _name } }) { Margin = new Thickness(0, 0, 14, 0) });
        _play.VerticalAlignment = VerticalAlignment.Center;
        _play.Click += PlayOrStop;
        Column(top, Tip(_play, "The pattern round and round with this groove in it (Space). It is only heard: the pattern is as it was until WRITE IT"), 1);
        _write.VerticalAlignment = VerticalAlignment.Center;
        _write.Margin = new Thickness(8, 0, 0, 0);
        _write.Click += Commit;
        Column(top, Tip(_write, "Into the tracker's pattern, in place of what these four channels have there (Return). Cmd+Z in the tracker takes it back"), 2);
        right.Children.Add(top);

        _grid.Changed += (key, change) => Change(change, key);
        _grid.Told += t => _told.Text = t ?? Telling();
        right.Children.Add(_grid);

        // What can be done to it
        var edit = new WrapPanel();
        _more.Click += MoreDrums;
        edit.Children.Add(Tip(_more, "A row for one more of the kit's drums"));
        for (var k = 0; k < 2; k++)
        {
            var steps = 16 * (k + 1);
            _lengths[k].Click += () => Change(g => g.Steps = steps);
            edit.Children.Add(Tip(_lengths[k], steps == 16 ? "One bar, round and round" : "Two bars: the second can go its own way"));
        }
        edit.Children.Add(new Border { Width = 12 });
        edit.Children.Add(Button("◀", () => Change(g => g.Shift(-1)), "All of it a sixteenth earlier (←). A drum by itself: the arrows at its right"));
        edit.Children.Add(Button("▶", () => Change(g => g.Shift(1)), "All of it a sixteenth later (→). A drum by itself: the arrows at its right"));
        _shifted.VerticalAlignment = VerticalAlignment.Center;
        _shifted.Width = 96;
        edit.Children.Add(_shifted);
        _undo.Click += Undo;
        edit.Children.Add(Tip(_undo, "What was done last, undone (Cmd+Z in this window)"));
        _was.Click += () => Change(g => { var was = Current.Was.Copy(); g.Rows = was.Rows; });
        edit.Children.Add(Tip(_was, "The groove as it was before anything was done to it"));
        right.Children.Add(Labelled("CHANGE", edit));

        var volumes = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 2 };
        _least.ValueChanged += v => { if (_most.Value < v) _most.Value = v; if (_each.IsOn) Hear(); };
        _most.ValueChanged += v => { if (_least.Value > v) _least.Value = v; if (_each.IsOn) Hear(); };
        volumes.Children.Add(Tip(_least, "The softest a stroke may be (as the pattern's volume column has it: 1–64, in brackets 01–40)"));
        volumes.Children.Add(Tip(_most, "The loudest a stroke may be"));
        var by = new StackPanel { Margin = new Thickness(12, 14, 0, 0), Spacing = 2 };
        by.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Children =
            {
                Button("RANDOM VOLUMES", RandomVolumes, "Each stroke as loud as chance has it, between MIN and MAX: again and again until it is right (R)"),
                Tip(_each, "The volumes by chance anew each time the groove comes round in the pattern, not the same in every bar"),
            },
        });
        _each.Click += () => { _each.IsOn = !_each.IsOn; Hear(); Refresh(); };
        by.Children.Add(SynthLook.Printed("For the drums whose light at the left is lit: a click on a name turns it off. Then change by hand what you like: drag a step up or down.", 9.5, dim: true));
        by.Width = GrooveGrid.Wide - 212;
        volumes.Children.Add(by);
        right.Children.Add(Labelled("VOLUME", volumes));

        var kits = new WrapPanel();
        void Kit(string text, string? kit, string tip)
        {
            var b = Button(text, () => { _kit = kit; Hear(); Refresh(); }, tip);
            _kits[kit ?? ""] = b;
            kits.Children.Add(b);
        }
        Kit("ITS OWN", null, "The drum machine the groove is at home on");
        Kit("808", "808 Style", "The library's 808 Style");
        Kit("909", "909 Style", "The library's 909 Style");
        Kit("ANALOG", "Analog", "The library's Analog: a rhythm box with bongos, a guiro and a shaker");
        Kit("CHIP", "Chip", "The library's Chip");
        kits.Children.Add(new Border { Width = 12 });
        foreach (var (k, text) in new[] { (0, "STRAIGHT"), (1, "SWING"), (2, "MORE") })
        {
            var ticks = k;
            _swings[k] = Button(text, () => { _swing = ticks; Hear(); Refresh(); }, ticks == 0 ? "Even sixteenths" : $"Every other sixteenth {ticks} tick{(ticks > 1 ? "s" : "")} late (the effect ED{ticks})");
            kits.Children.Add(_swings[k]);
        }
        right.Children.Add(Labelled("PLAYED", kits));

        var last = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
        _life.ValueChanged += _ => Hear();
        last.Children.Add(Tip(_life, "How much the bars after the first differ from it: a soft stroke more, a hat less"));
        var more = new StackPanel { Margin = new Thickness(10, 12, 0, 0), Spacing = 2 };
        _fill.Click += () => { _fill.IsOn = !_fill.IsOn; Hear(); };
        _tempo.Click += () => { _tempo.IsOn = !_tempo.IsOn; Hear(); };
        more.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Children = { Button("ANOTHER LIKE IT", Vary, "Other small strokes and another fill (V)"), Tip(_fill, "The pattern's last half bar a fill"), Tip(_tempo, "The song at the groove's tempo as well") },
        });
        var keep = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
        keep.Children.Add(_keepAs);
        keep.Children.Add(Button("KEEP AS MY OWN", Keep, "This groove under that name among your own, at the end of the list. The ready-made ones stay as they are"));
        _forget.Click += Forget;
        keep.Children.Add(Tip(_forget, "Your own groove taken out of the list"));
        foreach (var c in keep.Children) c.VerticalAlignment = VerticalAlignment.Center;
        more.Children.Add(keep);
        last.Children.Add(more);
        right.Children.Add(Labelled("THE REST", last));
        return front;
    }

    private static void Column(Grid grid, Control c, int column)
    {
        Grid.SetColumn(c, column);
        grid.Children.Add(c);
    }

    private static T Tip<T>(T c, string tip) where T : Control
    {
        ToolTip.SetTip(c, tip);
        return c;
    }

    private static LedButton Button(string text, Action click, string tip)
    {
        var b = Tip(new LedButton { Text = text }, tip);
        b.Click += click;
        return b;
    }

    private static Control Labelled(string label, Control what)
    {
        var row = new Grid { ColumnDefinitions = new ColumnDefinitions("60,*") };
        var name = SynthLook.Printed(label, 9.5, dim: true);
        name.VerticalAlignment = VerticalAlignment.Center;
        row.Children.Add(name);
        Column(row, what, 1);
        return row;
    }

    // ── What is done ─────────────────────────────────────────────────

    /// <summary>The groove changed: heard at once, and undone as one step (those with the same key after each other as one).</summary>
    public void Change(Action<DrumPattern> change, string key = "")
    {
        var item = Current;
        if (key.Length == 0 || key != _lastKey)
        {
            item.Before.Add(item.Now.Copy());
            if (item.Before.Count > 100) item.Before.RemoveAt(0);
        }
        _lastKey = key;
        change(item.Now);
        Hear();
        Refresh();
    }

    private void Undo()
    {
        if (Current.Before is not { Count: > 0 } before) return;
        Current.Now = before[^1];
        before.RemoveAt(before.Count - 1);
        _lastKey = "";
        Hear();
        Refresh();
    }

    public void RandomVolumes() => Change(g => g.RandomVolumes((int)_least.Value, (int)_most.Value, _random));

    /// <summary>The volumes there may be by chance.</summary>
    public void Between(int least, int most) => (_least.Value, _most.Value) = (least, most);

    private void Vary()
    {
        _seed++;
        if (_life.Value < 1) _life.Value = 25;
        Hear();
    }

    private TrackerWindow.Groove AsItIs() => new(Groove, _kit ?? Groove.Kit, (int)_life.Value, _fill.IsOn, _swing < 0 ? Groove.Swing : _swing, _seed, _tempo.IsOn,
        _each.IsOn ? ((int)_least.Value, (int)_most.Value) : null);

    // It is heard as it is now, and is not in the pattern yet
    private void Hear()
    {
        _written = false;
        _heard = true;
        _tracker.TryGroove(AsItIs());
        Told();
    }

    private void PlayOrStop()
    {
        if (!_tracker.IsPlaying && !(_heard && _written)) Hear();
        _tracker.PlayOrStop();
    }

    /// <summary>Into the tracker's pattern.</summary>
    public void Commit()
    {
        if (!_tracker.WriteGroove(AsItIs())) return;
        _written = true;
        _heard = true;
        Told();
    }

    /// <summary>The tracker has gone back a step, or on to another pattern: what was written may not be there. It is not heard in place of what is, until something is done here again.</summary>
    internal void Undone()
    {
        if (_heard && !_written) Hear();
        else
        {
            (_heard, _written) = (false, false);
            _tracker.TryGroove(null);
            Told();
        }
    }

    private void MoreDrums()
    {
        var sounds = _tracker.SoundsOf(_kit ?? Groove.Kit).Where(s => Groove.Rows.All(r => r.Voice != s.Short)).ToList();
        var menu = new ContextMenu { ItemsSource = sounds.Select(s => MacMenus.Item(s.Name, () => Change(g => g.Add(s.Short)))).ToList(), PlacementTarget = _more, Placement = PlacementMode.Bottom };
        menu.Open(_more);
    }

    private void Keep()
    {
        var name = (_keepAs.Text ?? "").Trim();
        if (name.Length == 0) name = Current.Own ? Current.Label : $"My {Current.Label}";
        for (var n = 2; _items.Any(i => !i.Own && i.Label == name); n++) name = $"My {name}";       // (never the name of a ready-made one)
        var kept = Groove.Copy();
        (kept.Name, kept.Kit, kept.Swing) = (name, _kit ?? Groove.Kit, _swing < 0 ? Groove.Swing : _swing);
        foreach (var r in kept.Rows) r.Shifted = 0;
        try { Kept.Grooves.Keep(kept); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { _told.Text = $"NOT KEPT: {e.Message}"; return; }
        _items.RemoveAll(i => i.Own && i.Label == name);
        _items.Add(new Item(name, kept, true));
        _keepAs.Text = "";
        Fill(_items.Count - 1);
        Refresh();
        _told.Text = $"KEPT AS {name.ToUpperInvariant()}";
    }

    private void Forget()
    {
        if (!Current.Own) return;
        try { Kept.Grooves.Forget(Current.Label); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { _told.Text = $"NOT FORGOTTEN: {e.Message}"; return; }
        var at = _list.SelectedIndex;
        _items.RemoveAt(at);
        Fill(at - 1);
        Hear();
        Refresh();
    }

    // ── What is shown ────────────────────────────────────────────────

    private string Telling() => $"PATTERN {_tracker.PatternShown:D2}, CH {_channel + 1}–{_channel + DrumGrooves.Lanes}  {(_heard ? _written ? "WRITTEN" : "NOT WRITTEN YET" : "")}   {(_kit ?? Groove.Kit).ToUpperInvariant()}  {Groove.Bpm} BPM";

    private void Told()
    {
        _told.Text = Telling();
        _name.Text = Current.Label.ToUpperInvariant() + (Groove.SameAs(Current.Was) ? "" : ", CHANGED");
        _write.IsLit = !_written;
    }

    private void Refresh()
    {
        var g = Groove;
        Told();
        Current.Show();
        foreach (var (kit, b) in _kits) b.IsOn = kit == (_kit ?? "");
        for (var k = 0; k < 3; k++) _swings[k].IsOn = k == (_swing < 0 ? g.Swing : _swing);
        for (var k = 0; k < 2; k++) _lengths[k].IsOn = g.Steps == 16 * (k + 1);
        var all = g.Rows.Count > 0 && g.Rows.All(r => r.Shifted == g.Rows[0].Shifted) ? g.Rows[0].Shifted : 0;
        _shifted.Text = all == 0 ? "SHIFT ALL" : $"SHIFTED {all}";
        _undo.IsEnabled = Current.Before.Count > 0;
        _was.IsEnabled = !g.SameAs(Current.Was);
        _forget.IsEnabled = Current.Own;
        _more.IsEnabled = g.Rows.Count < DrumPattern.MostRows;
        var names = _tracker.SoundsOf(_kit ?? g.Kit);
        _grid.NameOf = v => names.FirstOrDefault(n => n.Short == v).Name;
        _grid.Groove = g;
        _grid.Refresh();
    }

    private bool Press(KeyEventArgs e)
    {
        var cmd = e.KeyModifiers is KeyModifiers.Meta or KeyModifiers.Control;
        if (cmd && e.Key == Key.Z) Undo();
        else if (e.KeyModifiers != KeyModifiers.None) return false;
        else switch (e.Key)
        {
            case Key.Space: PlayOrStop(); break;
            case Key.Enter: Commit(); break;
            case Key.R: RandomVolumes(); break;
            case Key.V: Vary(); break;
            case Key.Left: Change(g => g.Shift(-1)); break;
            case Key.Right: Change(g => g.Shift(1)); break;
            case Key.Escape: Close(); break;
            default: return false;
        }
        return true;
    }
}

/// <summary>
/// A groove's drums and steps, as a drum machine's lights: a click strikes a step or lets it be, a drag up or down is how loud
/// it is, a drag along a row paints. A click on a drum's name turns its light off or on, and the arrows at its right shift it.
/// </summary>
public sealed class GrooveGrid : Control
{
    public const double Wide = 640;
    public const double Left = 104, Right = 58, High = 24, Top = 5;
    public DrumPattern? Groove { get; set; }
    public Func<string, string?>? NameOf { get; set; }

    /// <summary>Something done by hand: what undo groups it by, and what it does.</summary>
    public event Action<string, Action<DrumPattern>>? Changed;

    /// <summary>What the pointer is at, to be told (null: nothing).</summary>
    public event Action<string?>? Told;

    private int _playing = -1;
    public int Playing { set { if (value != _playing) { _playing = value; InvalidateVisual(); } } }

    private enum Drag { None, Paint, Rub, Held }
    private Drag _drag;
    private int _row, _step, _volume, _brush = 48, _strokes;
    private double _from;

    public GrooveGrid()
    {
        Width = Wide;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.Hand);
    }

    public void Refresh()
    {
        Height = Math.Max(5, Groove?.Rows.Count ?? 0) * High + 2 * Top;
        InvalidateVisual();
    }

    private double Each => (Bounds.Width - Left - Right) / (Groove?.Steps ?? 16);

    // The step at a place, or −1 for the drum's name, −2 and −3 for its arrows
    private (int Row, int Step) At(Point p)
    {
        var row = Math.Clamp((int)((p.Y - Top) / High), 0, Math.Max(0, Groove!.Rows.Count - 1));
        if (p.X < Left) return (row, -1);
        if (p.X >= Bounds.Width - Right) return (row, p.X < Bounds.Width - Right / 2 - 8 ? -2 : p.X > Bounds.Width - 24 ? -3 : -4);
        return (row, Math.Clamp((int)((p.X - Left) / Each), 0, Groove.Steps - 1));
    }

    private string Name(string voice) => NameOf?.Invoke(voice) ?? Names.GetValueOrDefault(voice, voice);

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (Groove is not { Rows.Count: > 0 } g) return;
        var (row, step) = At(e.GetPosition(this));
        e.Handled = true;
        var voice = g.Rows[row].Voice;
        DrumRow Of(DrumPattern p) => p.Rows.First(r => r.Voice == voice);
        if (step == -1) { Changed?.Invoke("", p => Of(p).Chosen = !Of(p).Chosen); return; }
        if (step is -2 or -3) { Changed?.Invoke("", p => p.Shift(step == -2 ? -1 : 1, Of(p))); return; }
        if (step < 0) return;
        (_row, _step, _from, _volume) = (row, step, e.GetPosition(this).Y, g.Rows[row].Volumes[step]);
        _strokes++;                                                             // (each drag a step of its own to undo)
        if (_volume == 0)
        {
            _drag = Drag.Paint;
            Set(row, step, _brush);
        }
        else _drag = Drag.Held;
        e.Pointer.Capture(this);
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (Groove is not { Rows.Count: > 0 } g) return;
        var p = e.GetPosition(this);
        var (row, step) = At(p);
        if (_drag == Drag.None)
        {
            Told?.Invoke(step >= 0 && g.Rows[row].Volumes[step] is > 0 and var v ? $"{Name(g.Rows[row].Voice).ToUpperInvariant()}, STEP {step + 1}: VOLUME {v} ({v:X2})   DRAG UP OR DOWN" : null);
            return;
        }
        if (_drag == Drag.Held)
        {
            if (step != _step && step >= 0 && Math.Abs(p.Y - _from) < High * 0.6) { _drag = Drag.Rub; Set(_row, _step, 0); }
            else if (Math.Abs(p.Y - _from) < 3 && g.Rows[_row].Volumes[_step] == _volume) return;
            else
            {
                var loud = Math.Clamp(_volume + (int)Math.Round((_from - p.Y) * 0.55), 1, 64);
                _brush = loud;
                Set(_row, _step, loud);
                Told?.Invoke($"{Name(g.Rows[_row].Voice).ToUpperInvariant()}, STEP {_step + 1}: VOLUME {loud} ({loud:X2})");
                return;
            }
        }
        if (step >= 0) Set(_row, step, _drag == Drag.Paint ? _brush : 0);
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (_drag == Drag.Held && Groove is { } g && g.Rows[_row].Volumes[_step] == _volume && Math.Abs(e.GetPosition(this).Y - _from) < 3) Set(_row, _step, 0);
        _drag = Drag.None;
        e.Pointer.Capture(null);
    }

    protected override void OnPointerExited(PointerEventArgs e)
    {
        base.OnPointerExited(e);
        Told?.Invoke(null);
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        if (Groove is not { Rows.Count: > 0 } g) return;
        var (row, step) = At(e.GetPosition(this));
        if (step < 0 || g.Rows[row].Volumes[step] == 0) return;
        var loud = Math.Clamp(g.Rows[row].Volumes[step] + Math.Sign(e.Delta.Y) * 2, 1, 64);
        Changed?.Invoke($"wheel {row} {step}", p => p.Rows[row].Volumes[step] = loud);
        Told?.Invoke($"{Name(g.Rows[row].Voice).ToUpperInvariant()}, STEP {step + 1}: VOLUME {loud} ({loud:X2})");
        e.Handled = true;
    }

    private void Set(int row, int step, int volume)
    {
        if (Groove!.Rows[row].Volumes[step] == volume) return;
        Changed?.Invoke($"drag {_strokes}", p => p.Rows[row].Volumes[step] = volume);
    }

    private static readonly Dictionary<string, string> Names = new()
    {
        ["BD"] = "Kick", ["SD"] = "Snare", ["CP"] = "Clap", ["CH"] = "Closed Hat", ["OH"] = "Open Hat", ["RS"] = "Rim Shot", ["CB"] = "Cowbell", ["RD"] = "Ride", ["CY"] = "Crash",
        ["LT"] = "Low Tom", ["MT"] = "Mid Tom", ["HT"] = "High Tom", ["LC"] = "Low Conga", ["MC"] = "Mid Conga", ["HC"] = "High Conga", ["SH"] = "Shaker", ["GU"] = "Guiro",
    };

    private static Color Between(Color a, Color b, double t) => Color.FromRgb((byte)(a.R + (b.R - a.R) * t), (byte)(a.G + (b.G - a.G) * t), (byte)(a.B + (b.B - a.B) * t));

    public override void Render(DrawingContext ctx)
    {
        if (Groove is not { } g) return;
        ctx.DrawRectangle(new SolidColorBrush(SynthLook.ScreenBg), new Pen(Brushes.Black, 1), new Rect(0, 0, Bounds.Width, Bounds.Height), 3, 3);
        FormattedText Text(string s, double size, Color c) => new(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(SynthLook.Mono), size, new SolidColorBrush(c));
        var each = Each;
        for (var v = 0; v < g.Rows.Count; v++)
        {
            var row = g.Rows[v];
            var y = Top + v * High;
            ctx.DrawEllipse(new SolidColorBrush(row.Chosen ? SynthLook.Led : SynthLook.LedOff), new Pen(Brushes.Black, 1), new Point(12, y + High / 2), 3.4, 3.4);
            ctx.DrawText(Text(Name(row.Voice), 10.5, row.Chosen ? SynthLook.Print : SynthLook.PrintDim), new Point(21, y + 6));
            for (var i = 0; i < g.Steps; i++)
            {
                var cell = new Rect(Left + i * each + 1, y + 2, Math.Max(2, each - (g.Steps == 16 ? 3 : 2)), High - 4);
                var now = _playing >= 0 && _playing % g.Steps == i;
                var empty = i % 4 == 0 ? Color.Parse("#1D3527") : Color.Parse("#12241A");
                ctx.DrawRectangle(new SolidColorBrush(now ? Between(empty, Colors.White, 0.22) : empty), null, cell, 2, 2);
                if (row.Volumes[i] is not (> 0 and var loud)) continue;
                // as high as it is loud, and the colour goes over to amber
                var t = loud / 64.0;
                var colour = t < 0.75 ? Between(Color.Parse("#2F7347"), Color.Parse("#57C979"), t / 0.75) : Between(Color.Parse("#57C979"), Color.Parse("#FFC14A"), (t - 0.75) / 0.25);
                var high = Math.Max(3, cell.Height * t);
                ctx.DrawRectangle(new SolidColorBrush(now ? Between(colour, Colors.White, 0.4) : colour), null, new Rect(cell.X, cell.Bottom - high, cell.Width, high), 2, 2);
            }
            var x = Bounds.Width - Right;
            ctx.DrawText(Text("◀", 9.5, SynthLook.Print), new Point(x + 7, y + 6));
            ctx.DrawText(Text("▶", 9.5, SynthLook.Print), new Point(Bounds.Width - 17, y + 6));
            var by = Text(row.Shifted == 0 ? "·" : $"{row.Shifted}", 9.5, row.Shifted == 0 ? SynthLook.PrintDim : SynthLook.Led);
            ctx.DrawText(by, new Point(x + Right / 2 - by.Width / 2, y + 6));
        }
    }
}
