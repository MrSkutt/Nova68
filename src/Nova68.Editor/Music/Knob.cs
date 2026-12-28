using System;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Media;

namespace Nova68.Editor.Music;

// A synth knob: drag up or down (Shift for small steps) or turn the mouse wheel; a double-click
// puts it back at its default (Default), and one on the number under it lets you type the value (as a
// double-click anywhere on a knob without a default does). It never takes the keyboard, so the piano
// keys go on playing while you turn it. Logarithmic knobs (cutoff, times) turn evenly through the octaves; bipolar ones
// (depths that can go both ways) have 0 at the top.
public sealed class Knob : Control
{
    public string Label { get; set; } = "";
    public double Minimum { get; set; }
    public double Maximum { get; set; } = 100;
    public bool Logarithmic { get; set; }
    public bool Bipolar { get; set; }
    public double Step { get; set; }            // values are rounded to this (0: not rounded)
    public string Format { get; set; } = "0";
    public string Unit { get; set; } = "";
    // How the value is written under the knob, when a number is not the best way (a note name)
    public Func<double, string>? ValueText
    {
        get => _valueText;
        set { _valueText = value; ShowTip(); }
    }
    private Func<double, string>? _valueText;
    // Where a double-click puts it back: a new instrument's value (null: it has none, and a double-click types)
    public double? Default
    {
        get => _default;
        set { _default = value; ShowTip(); }
    }
    private double? _default;
    /// <summary>What the knob is for, said in its tip before the lines the knob adds itself.</summary>
    public string? Hint
    {
        get => _hint;
        set { _hint = value; ShowTip(); }
    }
    private string? _hint;
    private const double NumberHeight = 16;     // the number under the knob: the part a double-click types in

    // The tip: what it is for, what turns it, and what a double-click does
    private void ShowTip()
    {
        var lines = new List<string>(3);
        if (_hint is not null) lines.Add(_hint);
        if (_link is not null) lines.Add("Turned by " + _link);
        if (_default is { } d) lines.Add("Double-click: back to " + Shown(d) + ". Double-click the number to type one.");
        ToolTip.SetTip(this, lines.Count == 0 ? null : string.Join("\n", lines));
    }

    private string Shown(double v) =>
        _valueText?.Invoke(v) ?? v.ToString(Format, CultureInfo.InvariantCulture) + (Unit.Length > 0 ? " " + Unit : "");

    private double _value;
    public double Value
    {
        get => _value;
        set
        {
            double v = Math.Clamp(value, Minimum, Maximum);
            if (Step > 0) v = Math.Round(v / Step) * Step;
            if (v == _value) return;
            _value = v;
            InvalidateVisual();
        }
    }

    // Raised when the user changes it (not when Value is set from code)
    public event Action<double>? ValueChanged;

    /// <summary>The MIDI control that turns it ("CC 14, KOMPLETE KONTROL M32"), shown as a light by its name; null none.</summary>
    public string? Link
    {
        get => _link;
        set { _link = value; ShowTip(); InvalidateVisual(); }
    }
    private string? _link;

    /// <summary>Turned as a MIDI knob turns it, to <paramref name="fraction"/> (0–1) of its travel, as if by the user.</summary>
    public void TurnTo(double fraction) => SetByUser(ValueAt(fraction));

    private Point? _dragFrom;
    private double _dragPos;

    public Knob()
    {
        Width = 64;
        Height = 78;
        Focusable = false;
        Cursor = new Cursor(StandardCursorType.SizeNorthSouth);
        ResourcesChanged += (_, _) => InvalidateVisual();
    }

    // 0 – 1 along the knob's travel
    private double Position
    {
        get
        {
            if (Maximum <= Minimum) return 0;
            if (Logarithmic && Minimum > 0) return Math.Log(_value / Minimum) / Math.Log(Maximum / Minimum);
            return (_value - Minimum) / (Maximum - Minimum);
        }
    }

    private double ValueAt(double pos)
    {
        pos = Math.Clamp(pos, 0, 1);
        if (Logarithmic && Minimum > 0) return Minimum * Math.Pow(Maximum / Minimum, pos);
        return Minimum + pos * (Maximum - Minimum);
    }

    private void SetByUser(double v)
    {
        double old = _value;
        Value = v;
        if (_value != old) ValueChanged?.Invoke(_value);
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (!IsEnabled || !e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) return;   // (the right: its menu)
        if (e.ClickCount == 2)
        {
            _dragFrom = null;                                   // (the first click's drag: over)
            e.Pointer.Capture(null);
            if (Default is { } d && e.GetPosition(this).Y < Bounds.Height - NumberHeight) SetByUser(d);
            else AskForValue();
            e.Handled = true;
            return;
        }
        _dragFrom = e.GetPosition(this);
        _dragPos = Position;
        e.Pointer.Capture(this);
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (_dragFrom is not { } from) return;
        var p = e.GetPosition(this);
        // 200 pixels for the whole travel, 2000 with Shift
        double range = e.KeyModifiers.HasFlag(KeyModifiers.Shift) ? 2000 : 200;
        SetByUser(ValueAt(_dragPos + (from.Y - p.Y) / range));
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        _dragFrom = null;
        e.Pointer.Capture(null);
    }

    protected override void OnPointerWheelChanged(PointerWheelEventArgs e)
    {
        base.OnPointerWheelChanged(e);
        if (!IsEnabled) return;
        double step = e.KeyModifiers.HasFlag(KeyModifiers.Shift) ? 0.002 : 0.02;
        double next = ValueAt(Position + Math.Sign(e.Delta.Y) * step);
        // A stepped knob always moves at least one step
        if (Step > 0 && Math.Abs(next - _value) < Step) next = _value + Math.Sign(e.Delta.Y) * Step;
        SetByUser(next);
        e.Handled = true;
    }

    // A small box over the knob to type the value in; Enter takes it, Esc or clicking away drops it
    private void AskForValue()
    {
        var box = new TextBox
        {
            Text = _value.ToString(Format, CultureInfo.InvariantCulture),
            Width = 80, FontSize = 12, HorizontalContentAlignment = Avalonia.Layout.HorizontalAlignment.Center
        };
        var popup = new Popup
        {
            Child = box, PlacementTarget = this, Placement = PlacementMode.Bottom, IsLightDismissEnabled = true
        };
        box.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Enter)
            {
                if (double.TryParse((box.Text ?? "").Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out var v))
                    SetByUser(v);
                popup.IsOpen = false;
                e.Handled = true;
            }
            else if (e.Key == Key.Escape)
            {
                popup.IsOpen = false;
                e.Handled = true;
            }
        };
        popup.Closed += (_, _) => (Parent as Panel)?.Children.Remove(popup);
        (Parent as Panel)?.Children.Add(popup);
        popup.IsOpen = true;
        box.Focus();
        box.SelectAll();
    }

    private IBrush Res(string key, IBrush fallback) =>
        this.TryFindResource(key, ActualThemeVariant, out var o) && o is IBrush b ? b : fallback;

    public override void Render(DrawingContext ctx)
    {
        var led = Res("SynthLed", Res("AmosTitleFg", Brushes.Yellow));
        var ledOff = Res("SynthLedOff", Res("AmosInputBg", Brushes.Black));
        var label = Res("AmosLabelFg", Brushes.LightBlue);
        double size = Math.Min(Bounds.Width, Bounds.Height - 30);
        var c = new Point(Bounds.Width / 2, 16 + size / 2 - 2);
        double r = size / 2 - 3;

        // The ring of light: dots along the travel from 7 to 5 o'clock, lit from 0 (or the middle) to the value
        const double start = 135, sweep = 270;
        double pos = Position, zero = Bipolar ? 0.5 : 0;
        const int dots = 21;
        for (int k = 0; k < dots; k++)
        {
            double t = k / (double)(dots - 1);
            bool on = IsEnabled && t >= Math.Min(zero, pos) - 0.026 && t <= Math.Max(zero, pos) + 0.026;
            double a = (start + sweep * t) * Math.PI / 180;
            ctx.DrawEllipse(on ? led : ledOff, null, new Point(c.X + Math.Cos(a) * r, c.Y + Math.Sin(a) * r), 1.7, 1.7);
        }

        // The knob: a dark skirt, a knurled cap lit from above on the left, and a white line on it
        double kr = r - 7;
        ctx.DrawEllipse(new SolidColorBrush(Color.Parse("#111215")), null, c, kr + 2, kr + 2);
        var cap = new RadialGradientBrush
        {
            GradientOrigin = new RelativePoint(0.32, 0.25, RelativeUnit.Relative),
            Center = new RelativePoint(0.4, 0.35, RelativeUnit.Relative),
            GradientStops =
            {
                new GradientStop(Color.Parse("#7C8088"), 0), new GradientStop(Color.Parse("#3C3F46"), 0.55),
                new GradientStop(Color.Parse("#1B1C20"), 1),
            },
        };
        ctx.DrawEllipse(cap, new Pen(new SolidColorBrush(Color.Parse("#0A0A0C")), 1), c, kr, kr);
        var knurl = new Pen(new SolidColorBrush(Color.FromArgb(80, 0, 0, 0)), 1);
        for (int k = 0; k < 30; k++)
        {
            double a = k * 2 * Math.PI / 30;
            ctx.DrawLine(knurl, new Point(c.X + Math.Cos(a) * (kr - 3), c.Y + Math.Sin(a) * (kr - 3)),
                new Point(c.X + Math.Cos(a) * kr, c.Y + Math.Sin(a) * kr));
        }
        double pa = (start + sweep * pos) * Math.PI / 180;
        ctx.DrawLine(new Pen(IsEnabled ? new SolidColorBrush(Color.Parse("#F4EFE2")) : label, 2.2, lineCap: PenLineCap.Round),
            new Point(c.X + Math.Cos(pa) * kr * 0.3, c.Y + Math.Sin(pa) * kr * 0.3),
            new Point(c.X + Math.Cos(pa) * (kr - 2), c.Y + Math.Sin(pa) * (kr - 2)));

        var font = new Typeface("Menlo, Consolas, Courier New, " + Themes.JetBrainsMono, FontStyle.Normal, FontWeight.Bold);
        var title = new FormattedText(Label, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, font, 9.5, label);
        ctx.DrawText(title, new Point((Bounds.Width - title.Width) / 2, 0));
        if (_link is not null)                          // a MIDI knob turns it: a light by its name
            ctx.DrawEllipse(led, null, new Point((Bounds.Width + title.Width) / 2 + 5, 6), 2.2, 2.2);
        string shown = Shown(_value);
        var text = new FormattedText(shown, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface("Menlo, Consolas, Courier New, " + Themes.JetBrainsMono), 9.5, IsEnabled ? led : label);
        ctx.DrawText(text, new Point((Bounds.Width - text.Width) / 2, Bounds.Height - 13));
    }

    private static StreamGeometry Arc(Point c, double r, double startDeg, double sweepDeg)
    {
        var geo = new StreamGeometry();
        using var g = geo.Open();
        double a0 = startDeg * Math.PI / 180, a1 = (startDeg + sweepDeg) * Math.PI / 180;
        g.BeginFigure(new Point(c.X + Math.Cos(a0) * r, c.Y + Math.Sin(a0) * r), false);
        g.ArcTo(new Point(c.X + Math.Cos(a1) * r, c.Y + Math.Sin(a1) * r), new Size(r, r), 0, sweepDeg > 180, SweepDirection.Clockwise);
        g.EndFigure(false);
        return geo;
    }
}
