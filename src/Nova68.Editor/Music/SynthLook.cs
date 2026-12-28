using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Styling;

namespace Nova68.Editor.Music;

/// <summary>
/// The look of a hardware synth for the instrument page: a dark panel between wooden cheeks, printed
/// section names, knobs with a ring of light, buttons with LEDs, small green screens, an LCD and a keyboard.
/// The panel sets the colours the knobs, graphs and labels look up, so they take the look inside it.
/// </summary>
public static class SynthLook
{
    public static readonly Color Print = Color.Parse("#E9E3D2");        // the printed labels
    public static readonly Color PrintDim = Color.Parse("#9C968A");
    public static readonly Color Led = Color.Parse("#FFB21E");          // amber
    public static readonly Color LedOff = Color.Parse("#3D3222");
    public static readonly Color Phosphor = Color.Parse("#7DFF9E");     // the screens' trace
    public static readonly Color ScreenBg = Color.Parse("#08120C");
    public static readonly FontFamily Mono = new("Menlo, Consolas, DejaVu Sans Mono, " + Themes.JetBrainsMono);

    /// <summary>The panel: wood, the dark front between, and the colours its controls use.</summary>
    public static Border Panel(Control content)
    {
        var front = new Border
        {
            Background = new LinearGradientBrush
            {
                StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
                GradientStops = { new GradientStop(Color.Parse("#363940"), 0), new GradientStop(Color.Parse("#25272C"), 0.55), new GradientStop(Color.Parse("#1D1F23"), 1) },
            },
            BorderBrush = new SolidColorBrush(Color.Parse("#0E0F11")), BorderThickness = new Thickness(0, 2),
            Padding = new Thickness(16, 12, 16, 14),
            Child = content,
        };
        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("22,*,22") };
        grid.Children.Add(Cheek());
        Grid.SetColumn(front, 1);
        grid.Children.Add(front);
        var right = Cheek();
        Grid.SetColumn(right, 2);
        grid.Children.Add(right);
        var panel = new Border
        {
            CornerRadius = new CornerRadius(6), ClipToBounds = true,
            Child = new ThemeVariantScope { RequestedThemeVariant = ThemeVariant.Dark, Child = grid },
            BoxShadow = new BoxShadows(new BoxShadow { OffsetY = 3, Blur = 12, Color = Color.FromArgb(120, 0, 0, 0) }),
        };
        void Set(string key, Color c) => panel.Resources[key] = new SolidColorBrush(c);
        Set("AmosLabelFg", Print);
        Set("AmosTitleFg", Phosphor);               // the screens' trace
        Set("AmosInputBg", ScreenBg);               // the screens
        Set("AmosPanelBorder", Color.Parse("#2E3A32"));
        Set("AmosPanelBg", Color.Parse("#2A2C31"));
        Set("AmosInputFg", Print);
        Set("SynthLed", Led);
        Set("SynthLedOff", LedOff);
        return panel;
    }

    private static Border Cheek() => new()
    {
        Background = new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(1, 0, RelativeUnit.Relative),
            GradientStops =
            {
                new GradientStop(Color.Parse("#4A2914"), 0), new GradientStop(Color.Parse("#7A4826"), 0.35),
                new GradientStop(Color.Parse("#6A3C1E"), 0.7), new GradientStop(Color.Parse("#3E220F"), 1),
            },
        },
    };

    /// <summary>A section of the panel: its name printed over a line, and what is in it.</summary>
    public static StackPanel Section(Panel row, string title, double width)
    {
        var content = new StackPanel { Spacing = 6 };
        var head = new StackPanel { Spacing = 3, Margin = new Thickness(0, 0, 0, 4) };
        head.Children.Add(new TextBlock
        {
            Text = string.Join(" ", title.ToUpperInvariant().ToCharArray()), FontSize = 10.5, FontWeight = FontWeight.Bold,
            Foreground = new SolidColorBrush(Print), HorizontalAlignment = HorizontalAlignment.Center,
        });
        head.Children.Add(new Border { Height = 1.5, Background = new SolidColorBrush(PrintDim) });
        content.Children.Add(head);
        row.Children.Add(new Border
        {
            Width = width, Margin = new Thickness(0, 0, 14, 14), Padding = new Thickness(10, 8, 10, 10),
            CornerRadius = new CornerRadius(5), Background = new SolidColorBrush(Color.FromArgb(40, 0, 0, 0)),
            BorderBrush = new SolidColorBrush(Color.FromArgb(70, 255, 255, 255)), BorderThickness = new Thickness(0, 0, 0, 1),
            Child = content,
        });
        return content;
    }

    /// <summary>A label printed on the panel.</summary>
    public static TextBlock Printed(string text, double size = 10, bool dim = false) => new()
    {
        Text = text, FontSize = size, Foreground = new SolidColorBrush(dim ? PrintDim : Print), TextWrapping = TextWrapping.Wrap,
    };
}

/// <summary>A button with an LED: lit while it is the one chosen. It never takes the keyboard.</summary>
public sealed class LedButton : Control
{
    public string Text { get; set; } = "";
    private bool _on;

    public bool IsOn
    {
        get => _on;
        set
        {
            if (_on == value) return;
            _on = value;
            InvalidateVisual();
        }
    }

    public event Action? Click;

    private bool _down;

    public LedButton()
    {
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.Hand);
        Margin = new Thickness(0, 0, 4, 4);
    }

    private FormattedText Label(IBrush brush) => new(Text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
        new Typeface(SynthLook.Mono, FontStyle.Normal, FontWeight.Bold), 10, brush);

    protected override Size MeasureOverride(Size availableSize) => new(Label(Brushes.White).Width + 26, 22);

    // (dimmed, or not any more)
    protected override void OnPropertyChanged(AvaloniaPropertyChangedEventArgs change)
    {
        base.OnPropertyChanged(change);
        if (change.Property == IsEnabledProperty) InvalidateVisual();
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        if (!IsEnabled) return;
        _down = true;
        InvalidateVisual();
        e.Handled = true;
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        if (!_down) return;
        _down = false;
        InvalidateVisual();
        if (Bounds.WithX(0).WithY(0).Contains(e.GetPosition(this))) Click?.Invoke();
        e.Handled = true;
    }

    public override void Render(DrawingContext ctx)
    {
        var r = new Rect(0.5, 0.5, Bounds.Width - 1, Bounds.Height - 1);
        var body = new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
            GradientStops = _down
                ? [new GradientStop(Color.Parse("#1C1D21"), 0), new GradientStop(Color.Parse("#2A2C31"), 1)]
                : [new GradientStop(Color.Parse("#4A4D55"), 0), new GradientStop(Color.Parse("#2B2D33"), 1)],
        };
        ctx.DrawRectangle(body, new Pen(new SolidColorBrush(Color.Parse("#0C0D0F")), 1), r, 3, 3);
        var led = new Point(10, Bounds.Height / 2);
        if (IsOn && IsEnabled)
        {
            ctx.DrawEllipse(new RadialGradientBrush
            {
                GradientStops = { new GradientStop(Color.FromArgb(150, SynthLook.Led.R, SynthLook.Led.G, SynthLook.Led.B), 0), new GradientStop(Color.FromArgb(0, 255, 160, 0), 1) },
            }, null, led, 7, 7);
            ctx.DrawEllipse(new SolidColorBrush(Color.Parse("#FFE2A0")), new Pen(new SolidColorBrush(SynthLook.Led), 1.5), led, 3, 3);
        }
        else ctx.DrawEllipse(new SolidColorBrush(SynthLook.LedOff), new Pen(new SolidColorBrush(Color.Parse("#151515")), 1), led, 3, 3);
        var text = Label(new SolidColorBrush(IsEnabled ? SynthLook.Print : SynthLook.PrintDim));
        ctx.DrawText(text, new Point(19, (Bounds.Height - text.Height) / 2));
    }
}

/// <summary>An LCD of two lines, lit from behind, as on a synth of the late eighties.</summary>
public sealed class Lcd : Border
{
    public static readonly Color Ink = Color.Parse("#1D2A14");

    public Lcd(Control content)
    {
        Background = new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
            GradientStops = { new GradientStop(Color.Parse("#B9CF8F"), 0), new GradientStop(Color.Parse("#9DB676"), 1) },
        };
        BorderBrush = new SolidColorBrush(Color.Parse("#0B0C0E"));
        BorderThickness = new Thickness(3);
        CornerRadius = new CornerRadius(3);
        Padding = new Thickness(10, 5);
        Child = content;
    }
}

/// <summary>A keyboard to play the instrument with the mouse; the notes played from the computer's keys light up too.</summary>
public sealed class PianoKeys : Control
{
    public int FirstNote { get; set; } = 36;        // C-2
    public int Octaves { get; set; } = 5;
    public event Action<int>? NoteDown;
    public event Action<int>? NoteUp;

    private readonly HashSet<int> _held = [];
    private int _mouseNote = -1;
    private static readonly int[] WhiteSteps = [0, 2, 4, 5, 7, 9, 11];
    private static readonly int[] BlackSteps = [1, 3, -1, 6, 8, 10, -1];

    public PianoKeys()
    {
        Height = 96;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.Hand);
    }

    /// <summary>A key shown down or up (the computer's keys play the same notes).</summary>
    public void Show(int note, bool down)
    {
        if (down ? _held.Add(note) : _held.Remove(note)) InvalidateVisual();
    }

    private int Whites => Octaves * 7 + 1;

    private (Rect Rect, int Note)[] Keys(bool black)
    {
        var w = Bounds.Width / Whites;
        var keys = new List<(Rect, int)>();
        for (var k = 0; k < Whites; k++)
        {
            int octave = k / 7, step = k % 7, base12 = FirstNote + octave * 12;
            if (!black) keys.Add((new Rect(k * w, 0, w, Bounds.Height), base12 + WhiteSteps[step]));
            else if (BlackSteps[step] >= 0 && k < Whites - 1)
                keys.Add((new Rect((k + 1) * w - w * 0.3, 0, w * 0.6, Bounds.Height * 0.62), base12 + BlackSteps[step]));
        }
        return [.. keys];
    }

    private int NoteAt(Point p)
    {
        foreach (var (r, n) in Keys(true)) if (r.Contains(p)) return n;
        foreach (var (r, n) in Keys(false)) if (r.Contains(p)) return n;
        return -1;
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        var note = NoteAt(e.GetPosition(this));
        if (note < 0) return;
        e.Pointer.Capture(this);
        Press(note);
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        if (_mouseNote < 0) return;
        var note = NoteAt(e.GetPosition(this));
        if (note >= 0 && note != _mouseNote)
        {
            Lift();
            Press(note);
        }
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        Lift();
        e.Pointer.Capture(null);
    }

    private void Press(int note)
    {
        _mouseNote = note;
        Show(note, true);
        NoteDown?.Invoke(note);
    }

    private void Lift()
    {
        if (_mouseNote < 0) return;
        Show(_mouseNote, false);
        NoteUp?.Invoke(_mouseNote);
        _mouseNote = -1;
    }

    public override void Render(DrawingContext ctx)
    {
        var edge = new Pen(new SolidColorBrush(Color.Parse("#3A3631")), 1);
        var lit = new SolidColorBrush(Color.FromArgb(200, SynthLook.Led.R, SynthLook.Led.G, SynthLook.Led.B));
        foreach (var (r, n) in Keys(false))
        {
            var ivory = new LinearGradientBrush
            {
                StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
                GradientStops = { new GradientStop(Color.Parse("#E4DFD2"), 0), new GradientStop(Color.Parse("#FBF8F0"), 0.85), new GradientStop(Color.Parse("#CFC9BA"), 1) },
            };
            ctx.DrawRectangle(_held.Contains(n) ? lit : ivory, edge, r.Deflate(new Thickness(0.5, 0)), 0, 3);
            if (n % 12 == 0)
            {
                var c = new FormattedText($"C{n / 12 - 1}", CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
                    new Typeface(SynthLook.Mono), 9, new SolidColorBrush(Color.Parse("#8A8478")));
                ctx.DrawText(c, new Point(r.X + (r.Width - c.Width) / 2, r.Bottom - 14));
            }
        }
        foreach (var (r, n) in Keys(true))
        {
            var ebony = new LinearGradientBrush
            {
                StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
                GradientStops = { new GradientStop(Color.Parse("#1A1A1C"), 0), new GradientStop(Color.Parse("#3A3A3E"), 0.9), new GradientStop(Color.Parse("#111113"), 1) },
            };
            ctx.DrawRectangle(_held.Contains(n) ? lit : ebony, new Pen(new SolidColorBrush(Color.Parse("#050505")), 1), r, 0, 2);
        }
        // the panel's shadow over the keys
        ctx.FillRectangle(new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
            GradientStops = { new GradientStop(Color.FromArgb(110, 0, 0, 0), 0), new GradientStop(Color.FromArgb(0, 0, 0, 0), 1) },
        }, new Rect(0, 0, Bounds.Width, 8));
    }
}

/// <summary>A fader, as on a mixing desk or a synth's envelope: drag the cap, or turn the wheel; a double-click puts it
/// back at its default (Default), as a knob's does.</summary>
public sealed class Fader : Control
{
    public string Label { get; set; } = "";
    public Func<double, string> ValueText { get; set; } = p => p.ToString("0.00", CultureInfo.InvariantCulture);
    private double _position;

    /// <summary>Where the cap is, 0 (bottom) – 1 (top).</summary>
    public double Position
    {
        get => _position;
        set
        {
            var p = Math.Clamp(value, 0, 1);
            if (p == _position) return;
            _position = p;
            InvalidateVisual();
        }
    }

    /// <summary>Raised when the user moves it.</summary>
    public event Action<double>? Moved;

    /// <summary>The MIDI control that moves it, shown as a light by its name; null none.</summary>
    public string? Link
    {
        get => _link;
        set { _link = value; ShowTip(); InvalidateVisual(); }
    }
    private string? _link;

    /// <summary>Where a double-click puts the cap back (0–1): a new instrument's value; null: it has none.</summary>
    public double? Default
    {
        get => _default;
        set { _default = value; ShowTip(); }
    }
    private double? _default;

    // The tip: what moves it, and what a double-click does
    private void ShowTip()
    {
        string? link = _link is null ? null : "Moved by " + _link;
        string? back = _default is { } d ? "Double-click: back to " + ValueText(d) : null;
        ToolTip.SetTip(this, link is null ? back : back is null ? link : link + "\n" + back);
    }

    /// <summary>Moved as a MIDI knob or fader moves it, to <paramref name="position"/> (0–1), as if by the user.</summary>
    public void TurnTo(double position)
    {
        Position = position;
        Moved?.Invoke(Position);
    }

    private bool _dragging;
    private const double Top = 20, Bottom = 20;

    public Fader()
    {
        Width = 54;
        Height = 156;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.SizeNorthSouth);
    }

    private double SlotLength => Bounds.Height - Top - Bottom - 14;

    private void MoveTo(Point p)
    {
        Position = 1 - (p.Y - Top - 7) / SlotLength;
        Moved?.Invoke(Position);
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        if (!IsEnabled || !e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) return;   // (the right: its menu)
        if (e.ClickCount == 2 && _default is { } d)
        {
            _dragging = false;                                  // (the first click put the cap under the pointer)
            e.Pointer.Capture(null);
            TurnTo(d);
            e.Handled = true;
            return;
        }
        _dragging = true;
        e.Pointer.Capture(this);
        MoveTo(e.GetPosition(this));
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        if (_dragging) MoveTo(e.GetPosition(this));
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        _dragging = false;
        e.Pointer.Capture(null);
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        if (!IsEnabled) return;
        Position += e.Delta.Y * 0.02;
        Moved?.Invoke(Position);
        e.Handled = true;
    }

    public override void Render(DrawingContext ctx)
    {
        var print = new SolidColorBrush(IsEnabled ? SynthLook.Print : SynthLook.PrintDim);
        var font = new Typeface(SynthLook.Mono, FontStyle.Normal, FontWeight.Bold);
        var label = new FormattedText(Label, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, font, 11, print);
        ctx.DrawText(label, new Point((Bounds.Width - label.Width) / 2, 0));
        if (_link is not null)                          // a MIDI control moves it: a light by its name
            ctx.DrawEllipse(new SolidColorBrush(SynthLook.Led), null, new Point((Bounds.Width + label.Width) / 2 + 5, 7), 2.2, 2.2);
        double x = Bounds.Width / 2, y0 = Top + 7, len = SlotLength;
        // the scale, printed beside the slot
        var tick = new Pen(new SolidColorBrush(SynthLook.PrintDim), 1);
        for (var k = 0; k <= 10; k++)
        {
            var y = y0 + len * k / 10;
            var w = k % 5 == 0 ? 7 : 4;
            ctx.DrawLine(tick, new Point(x - 10 - w, y), new Point(x - 10, y));
            ctx.DrawLine(tick, new Point(x + 10, y), new Point(x + 10 + w, y));
        }
        // the slot
        ctx.DrawRectangle(new SolidColorBrush(Color.Parse("#08090B")), new Pen(new SolidColorBrush(Color.Parse("#40434A")), 1),
            new Rect(x - 2.5, y0 - 3, 5, len + 6), 2.5, 2.5);
        // the cap: grey, with a line across it, lit from above
        var cy = y0 + (1 - Position) * len;
        var cap = new Rect(x - 13, cy - 8, 26, 16);
        ctx.DrawRectangle(new SolidColorBrush(Color.FromArgb(120, 0, 0, 0)), null, cap.Translate(new Vector(0, 2)), 2, 2);
        ctx.DrawRectangle(new LinearGradientBrush
        {
            StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative), EndPoint = new RelativePoint(0, 1, RelativeUnit.Relative),
            GradientStops = { new GradientStop(Color.Parse("#E3E0D8"), 0), new GradientStop(Color.Parse("#A9A59B"), 0.5), new GradientStop(Color.Parse("#7E7A71"), 1) },
        }, new Pen(new SolidColorBrush(Color.Parse("#1A1A1A")), 1), cap, 2, 2);
        ctx.DrawLine(new Pen(new SolidColorBrush(Color.Parse("#1E1E1E")), 2), new Point(cap.Left + 3, cy), new Point(cap.Right - 3, cy));
        var value = new FormattedText(ValueText(Position), CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface(SynthLook.Mono), 9.5, new SolidColorBrush(IsEnabled ? SynthLook.Led : SynthLook.PrintDim));
        ctx.DrawText(value, new Point((Bounds.Width - value.Width) / 2, Bounds.Height - 13));
    }
}
