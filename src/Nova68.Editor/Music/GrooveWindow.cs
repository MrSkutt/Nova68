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
/// Create → Drum Groove…: ready-made drum patterns, house to bossa nova, written with a drum kit in the pattern shown. The one
/// chosen is written at once, so that they can be tried one after another while the pattern plays.
/// </summary>
public sealed class GrooveWindow : Window
{
    private readonly TrackerWindow _tracker;
    private readonly ListBox _list = new() { Background = Brushes.Transparent, Width = 190, Height = 392 };
    private readonly GrooveGrid _grid = new();
    private readonly LedButton _play = new() { Text = "PLAY" }, _fill = new() { Text = "A FILL AT THE END", IsOn = true }, _tempo = new() { Text = "ITS TEMPO", IsOn = false };
    private readonly TextBlock _name = new() { FontFamily = SynthLook.Mono, FontSize = 18, FontWeight = FontWeight.Bold, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly TextBlock _told = new() { FontFamily = SynthLook.Mono, FontSize = 10.5, Foreground = new SolidColorBrush(Lcd.Ink) };
    private readonly Dictionary<string, LedButton> _kits = [];
    private readonly LedButton[] _swings = new LedButton[3];
    private readonly Knob _life = new() { Label = "LIFE", Minimum = 0, Maximum = 100, Step = 1, Unit = "%", Value = 25 };
    private readonly DispatcherTimer _timer;
    private string? _kit;                               // null: the groove's own
    private int _swing = -1, _seed = 1;                 // −1: the groove's own
    private readonly int _channel;
    private bool _chosen;

    /// <param name="channel">The first of the channels (from 0) it writes in.</param>
    public GrooveWindow(TrackerWindow tracker, int channel)
    {
        (_tracker, _channel) = (tracker, channel);
        Title = "Drum Groove";
        SizeToContent = SizeToContent.WidthAndHeight;
        CanResize = false;
        ShowInTaskbar = false;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        Background = Palette.Brush(Palette.Panel);
        Content = new Border { Padding = new Thickness(12), Child = SynthLook.Panel(Front()) };
        MacMenus.UseClose(this);
        KeyDown += (_, e) =>
        {
            if (e.Handled || e.KeyModifiers != KeyModifiers.None) return;
            if (e.Key == Key.Space) _tracker.PlayOrStop();
            else if (e.Key == Key.Escape) Close();
            else if (e.Key == Key.V) Vary();
            else return;
            e.Handled = true;
        };
        _timer = new DispatcherTimer(TimeSpan.FromMilliseconds(40), DispatcherPriority.Background, (_, _) =>
        {
            _play.IsOn = _tracker.IsPlaying;
            _grid.Playing = _tracker.PlayingRow;
        });
        _timer.Start();
        Closed += (_, _) => _timer.Stop();
        Show(DrumGrooves.All[0]);
    }

    private DrumGroove Groove => DrumGrooves.All[Math.Clamp(_list.SelectedIndex, 0, DrumGrooves.All.Length - 1)];

    /// <summary>The groove of this name chosen, as with a click.</summary>
    public void Choose(string name) => _list.SelectedIndex = Array.FindIndex(DrumGrooves.All, g => g.Name == name);

    private Control Front()
    {
        var front = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*") };
        _list.ItemsSource = DrumGrooves.All.Select(g => new TextBlock { Text = g.Name, FontSize = 12.5, Foreground = new SolidColorBrush(SynthLook.Print) }).ToList();
        _list.SelectionChanged += (_, _) =>
        {
            if (_list.SelectedIndex < 0) return;
            _chosen = true;
            Write();
        };
        front.Children.Add(new Border { Child = _list, Margin = new Thickness(0, 0, 16, 0), Background = new SolidColorBrush(Color.FromArgb(70, 0, 0, 0)), CornerRadius = new CornerRadius(4) });
        var right = new StackPanel { Spacing = 10, Width = GrooveGrid.Wide };
        Grid.SetColumn(right, 1);
        front.Children.Add(right);
        var top = new Grid { ColumnDefinitions = new ColumnDefinitions("*,Auto") };
        top.Children.Add(new Lcd(new StackPanel { Children = { _told, _name } }) { Margin = new Thickness(0, 0, 14, 0) });
        _play.VerticalAlignment = VerticalAlignment.Center;
        _play.Click += _tracker.PlayOrStop;
        ToolTip.SetTip(_play, "The pattern round and round (Space); choose another groove while it plays, and it goes over to that");
        Grid.SetColumn(_play, 1);
        top.Children.Add(_play);
        right.Children.Add(top);
        right.Children.Add(_grid);

        var kits = new WrapPanel();
        void Kit(string text, string? kit, string tip)
        {
            var b = new LedButton { Text = text };
            ToolTip.SetTip(b, tip);
            b.Click += () => { _kit = kit; Write(); };
            _kits[kit ?? ""] = b;
            kits.Children.Add(b);
        }
        Kit("ITS OWN", null, "The drum machine the groove is at home on");
        Kit("808", "808 Style", "The library's 808 Style");
        Kit("909", "909 Style", "The library's 909 Style");
        Kit("ANALOG", "Analog", "The library's Analog: a rhythm box with bongos, a guiro and a shaker");
        Kit("CHIP", "Chip", "The library's Chip");
        right.Children.Add(Labelled("KIT", kits));

        var swings = new WrapPanel();
        foreach (var (k, text) in new[] { (0, "STRAIGHT"), (1, "SOME"), (2, "MUCH") })
        {
            var ticks = k;
            _swings[k] = new LedButton { Text = text };
            ToolTip.SetTip(_swings[k], ticks == 0 ? "Even sixteenths" : $"Every other sixteenth {ticks} tick{(ticks > 1 ? "s" : "")} late (the effect ED{ticks})");
            _swings[k].Click += () => { _swing = ticks; Write(); };
            swings.Children.Add(_swings[k]);
        }
        right.Children.Add(Labelled("SWING", swings));

        var last = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4 };
        ToolTip.SetTip(_life, "How much the bars after the first differ from it: a soft stroke more, a hat less");
        _life.ValueChanged += _ => Write("groove life");
        last.Children.Add(_life);
        var more = new StackPanel { Margin = new Thickness(10, 8, 0, 0), Spacing = 2 };
        _fill.Click += () => { _fill.IsOn = !_fill.IsOn; Write(); };
        ToolTip.SetTip(_fill, "The pattern's last half bar a fill");
        _tempo.Click += () => { _tempo.IsOn = !_tempo.IsOn; Write(); };
        ToolTip.SetTip(_tempo, "The song at the groove's tempo as well");
        var vary = new LedButton { Text = "ANOTHER LIKE IT" };
        ToolTip.SetTip(vary, "Other small strokes and another fill (V)");
        vary.Click += Vary;
        more.Children.Add(new StackPanel { Orientation = Orientation.Horizontal, Children = { vary, _fill, _tempo } });
        more.Children.Add(SynthLook.Printed("Each is written over the last one's channels as you choose it, and heard at once while the pattern plays. Cmd+Z in the tracker undoes.", 9.5, dim: true));
        more.Width = GrooveGrid.Wide - 90;
        last.Children.Add(more);
        right.Children.Add(last);
        return front;
    }

    private static Control Labelled(string label, Control what)
    {
        var row = new Grid { ColumnDefinitions = new ColumnDefinitions("60,*") };
        var name = SynthLook.Printed(label, 9.5, dim: true);
        name.VerticalAlignment = VerticalAlignment.Center;
        row.Children.Add(name);
        Grid.SetColumn(what, 1);
        row.Children.Add(what);
        return row;
    }

    private void Vary()
    {
        _seed++;
        if (_life.Value < 1) _life.Value = 25;
        Write();
    }

    // The groove chosen, as the buttons say, written in the pattern
    private void Write(string? key = null)
    {
        var g = Groove;
        if (_chosen) _tracker.WriteGroove(g, _kit ?? g.Kit, _channel, (int)_life.Value, _fill.IsOn, _swing < 0 ? g.Swing : _swing, _seed, _tempo.IsOn, key);
        Show(g);
    }

    private void Show(DrumGroove g)
    {
        _name.Text = g.Name.ToUpperInvariant();
        _told.Text = $"{g.Bpm} BPM   {(_kit ?? g.Kit).ToUpperInvariant()}   CHANNELS {_channel + 1}–{_channel + DrumGrooves.Lanes}   PATTERN {_tracker.PatternShown:D2}";
        foreach (var (kit, b) in _kits) b.IsOn = kit == (_kit ?? "");
        for (var k = 0; k < 3; k++) _swings[k].IsOn = k == (_swing < 0 ? g.Swing : _swing);
        _grid.Groove = g;
        _grid.InvalidateVisual();
    }
}

/// <summary>A groove's voices and steps, as a drum machine's lights.</summary>
public sealed class GrooveGrid : Control
{
    public const double Wide = 560;
    private const double Left = 84, High = 20;
    public DrumGroove? Groove { get; set; }
    private int _playing = -1;
    public int Playing { set { if (value != _playing) { _playing = value; InvalidateVisual(); } } }

    public GrooveGrid()
    {
        Width = Wide;
        Height = 6 * High + 10;
    }

    private static readonly Dictionary<string, string> Names = new()
    {
        ["BD"] = "Kick", ["SD"] = "Snare", ["CP"] = "Clap", ["CH"] = "Closed hat", ["OH"] = "Open hat", ["RS"] = "Rim shot", ["CB"] = "Cowbell", ["RD"] = "Ride", ["CY"] = "Crash",
        ["LT"] = "Low tom", ["MT"] = "Mid tom", ["HT"] = "High tom", ["LC"] = "Low conga", ["MC"] = "Mid conga", ["HC"] = "High conga", ["SH"] = "Shaker", ["GU"] = "Guiro",
    };

    public override void Render(DrawingContext ctx)
    {
        if (Groove is not { } g) return;
        ctx.DrawRectangle(new SolidColorBrush(SynthLook.ScreenBg), new Pen(Brushes.Black, 1), new Rect(0, 0, Bounds.Width, Bounds.Height), 3, 3);
        var each = (Bounds.Width - Left - 8) / g.Steps;
        for (var v = 0; v < g.Voices.Length; v++)
        {
            var (voice, steps) = g.Voices[v];
            var y = 5 + v * High;
            var name = new FormattedText(Names.GetValueOrDefault(voice, voice), CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(SynthLook.Mono), 10.5, new SolidColorBrush(SynthLook.PrintDim));
            ctx.DrawText(name, new Point(8, y + 4));
            for (var i = 0; i < g.Steps; i++)
            {
                var c = steps[i % steps.Length];
                var on = _playing >= 0 && _playing % g.Steps == i;
                var colour = c switch { 'X' => Color.Parse("#FFC14A"), 'x' => Color.Parse("#57C979"), 'o' => Color.Parse("#2F7347"), _ => i % 4 == 0 ? Color.Parse("#1D3527") : Color.Parse("#12241A") };
                if (on) colour = Color.FromRgb((byte)Math.Min(255, colour.R + 60), (byte)Math.Min(255, colour.G + 60), (byte)Math.Min(255, colour.B + 60));
                ctx.DrawRectangle(new SolidColorBrush(colour), null, new Rect(Left + i * each + 1, y + 2, Math.Max(2, each - 3), High - 5), 2, 2);
            }
        }
    }
}
