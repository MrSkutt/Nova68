using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>
/// The profiler's raster: the last frame from top to bottom, a line of the screen for each 360th of its cycles, coloured
/// by the routine the CPU was in — as one changed the border's colour at the start of each routine on the ST, to see
/// how far down the screen it got. Beside it the routines in the order they ran, with the lines they took.
/// </summary>
public sealed class RasterView : DockPanel
{
    private const double BarWidth = 150;

    private readonly Bar _bar = new();
    private readonly StackPanel _legend = new() { Margin = new Thickness(16, 0, 12, 0) };
    private readonly TextBlock _hover = new() { FontSize = 12, Margin = new Thickness(12, 0, 12, 6), FontFamily = Palette.Mono };
    private ProgramMap _map;

    /// <summary>A routine was clicked: its file and line.</summary>
    public event Action<string, int>? GoToLine;

    public RasterView(ProgramMap map)
    {
        _map = map;
        _bar.Width = BarWidth;
        _bar.Margin = new Thickness(12, 0, 0, 12);
        _bar.Hovered += line => _hover.Text = line < 0 || _bar.Names is null ? " " : $"line {line}: {_bar.Names[line]}";
        _hover.Text = " ";
        DockPanel.SetDock(_hover, Dock.Top);
        DockPanel.SetDock(_bar, Dock.Left);
        Children.AddRange([_hover, _bar, new ScrollViewer { Content = _legend }]);
        Show(null);
    }

    public void Restart(ProgramMap map)
    {
        _map = map;
        Show(null);
    }

    /// <summary>A frame's raster (<see cref="Profiler.Lines"/> places), or null: none yet.</summary>
    public void Show(uint[]? raster)
    {
        _legend.Children.Clear();
        if (raster is null)
        {
            _bar.Set(null, null);
            _legend.Children.Add(new TextBlock
            {
                Text = "Run the program: its frame shows up here line by line, in the colour of the routine the CPU was in, "
                       + "from the top of the screen to the bottom, as raster bars once showed it.",
                TextWrapping = TextWrapping.Wrap, Foreground = Palette.Brush(Palette.PanelDim),
            });
            return;
        }
        var names = new string[raster.Length];
        var colours = new Color[raster.Length];
        var order = new List<(string Name, Color Colour, uint? Start)>();
        var lines = new Dictionary<string, int>();
        var runs = new Dictionary<string, int>();
        for (var i = 0; i < raster.Length; i++)
        {
            var (name, colour, start) = Of(raster[i]);
            names[i] = name;
            colours[i] = colour;
            if (!lines.ContainsKey(name)) order.Add((name, colour, start));
            lines[name] = lines.GetValueOrDefault(name) + 1;
            if (i == 0 || names[i - 1] != name) runs[name] = runs.GetValueOrDefault(name) + 1;
        }
        _bar.Set(names, colours);

        _legend.Children.Add(new TextBlock
        {
            Text = "In the order they ran (the first line of the frame at the top). A line is 1/360 of the frame, "
                   + $"{Timing.CyclesPerFrame / Profiler.Lines:N0} cycles; the place is where the CPU was at its end.",
            TextWrapping = TextWrapping.Wrap, FontSize = 11, Foreground = Palette.Brush(Palette.PanelDim), Margin = new Thickness(0, 0, 0, 8),
        });
        foreach (var (name, colour, start) in order)
        {
            var row = new Grid { ColumnDefinitions = new ColumnDefinitions("18,*,90,60"), Margin = new Thickness(0, 1), Background = Brushes.Transparent };
            var swatch = new Border { Width = 12, Height = 12, CornerRadius = new CornerRadius(2), Background = Palette.Brush(colour), HorizontalAlignment = HorizontalAlignment.Left };
            var label = new TextBlock { Text = name, FontFamily = Palette.Mono, FontSize = 12, TextTrimming = TextTrimming.CharacterEllipsis, Foreground = Palette.Brush(start is null ? Palette.PanelDim : Palette.PanelText), FontStyle = start is null ? FontStyle.Italic : FontStyle.Normal };
            var count = lines[name];
            var many = new TextBlock { Text = count == 1 ? "1 line" : $"{count} lines", FontFamily = Palette.Mono, FontSize = 12, TextAlignment = TextAlignment.Right };
            var share = new TextBlock { Text = Percent((double)count / raster.Length), FontFamily = Palette.Mono, FontSize = 12, TextAlignment = TextAlignment.Right };
            Grid.SetColumn(label, 1);
            Grid.SetColumn(many, 2);
            Grid.SetColumn(share, 3);
            row.Children.AddRange([swatch, label, many, share]);
            ToolTip.SetTip(row, runs[name] == 1 ? $"{name}: once, {count} lines" : $"{name}: {runs[name]} times in the frame, {count} lines in all");
            if (start is { } at && _map.LineAt(at) is { } l)
            {
                row.Cursor = new Cursor(StandardCursorType.Hand);
                row.PointerPressed += (_, _) => GoToLine?.Invoke(l.File, l.Line);
            }
            _legend.Children.Add(row);
        }
    }

    private static string Percent(double share) => share >= 0.1 ? $"{share * 100:0}%" : $"{share * 100:0.0}%";

    // A place: its routine's name, its colour, and its label's address (null outside the program)
    private (string Name, Color Colour, uint? Start) Of(uint pc)
    {
        if (pc == Profiler.Waiting) return ("Waiting", Palette.IsDark ? Color.Parse("#2A303A") : Color.Parse("#D6DAE0"), null);
        if (pc >= MemoryMap.RomBase && pc < MemoryMap.RomBase + MemoryMap.RomSize)
            return RomMap.Shared?.RoutineAt(pc) is { } routine ? ($"ROM: {routine}", RomColour(routine), null) : ("System ROM", Color.Parse("#4A9BE8"), null);
        if (pc < _map.Base || pc >= _map.Base + (uint)_map.Result.TextSize) return ("Elsewhere", Color.Parse("#B07CE8"), null);
        var start = _map.RoutineAt(pc) ?? _map.Base;
        var name = _map.LabelAt(start) ?? "(the start)";
        return (name, Colour(name), start);
    }

    // The same routine has the same colour from frame to frame, and from run to run
    private static readonly Color[] Colours =
    [
        Color.Parse("#E8734A"), Color.Parse("#F2C94C"), Color.Parse("#6FCF97"), Color.Parse("#56CCF2"), Color.Parse("#BB6BD9"),
        Color.Parse("#EB5757"), Color.Parse("#F2994A"), Color.Parse("#27AE60"), Color.Parse("#2F80ED"), Color.Parse("#9B51E0"),
        Color.Parse("#E0A96D"), Color.Parse("#4FD1C5"), Color.Parse("#F78FB3"), Color.Parse("#A3CB38"), Color.Parse("#7F8CFF"),
    ];

    // The ROM's routines in blues, apart from the program's colours
    private static readonly Color[] RomColours = [Color.Parse("#4A9BE8"), Color.Parse("#7DB8F2"), Color.Parse("#2E6FBF"), Color.Parse("#9CC9F7"), Color.Parse("#3C86D9")];

    private static Color RomColour(string name)
    {
        var h = 2166136261u;
        foreach (var c in name) h = (h ^ c) * 16777619u;
        return RomColours[h % (uint)RomColours.Length];
    }

    private static Color Colour(string name)
    {
        var h = 2166136261u;
        foreach (var c in name) h = (h ^ c) * 16777619u;
        return Colours[h % (uint)Colours.Length];
    }

    // The bar itself: the frame's lines from top to bottom, stretched to the height there is
    private sealed class Bar : Control
    {
        private Color[]? _colours;
        public string[]? Names { get; private set; }
        public event Action<int>? Hovered;

        public void Set(string[]? names, Color[]? colours)
        {
            Names = names;
            _colours = colours;
            InvalidateVisual();
        }

        protected override void OnPointerMoved(PointerEventArgs e)
        {
            base.OnPointerMoved(e);
            if (Names is null || Bounds.Height <= 0) return;
            Hovered?.Invoke(Math.Clamp((int)(e.GetPosition(this).Y / Bounds.Height * Names.Length), 0, Names.Length - 1));
        }

        protected override void OnPointerExited(PointerEventArgs e)
        {
            base.OnPointerExited(e);
            Hovered?.Invoke(-1);
        }

        public override void Render(DrawingContext dc)
        {
            var w = Bounds.Width;
            var h = Bounds.Height;
            dc.FillRectangle(Brushes.Transparent, new Rect(0, 0, w, h));     // (so that the pointer is seen over all of it)
            if (_colours is null) return;
            var bar = w - 44;
            var n = _colours.Length;
            for (var i = 0; i < n;)
            {
                var j = i;
                while (j < n && _colours[j] == _colours[i]) j++;
                dc.FillRectangle(Palette.Brush(_colours[i]), new Rect(44, Math.Floor(h * i / n), bar, Math.Ceiling(h * (j - i) / n) + 0.5));
                i = j;
            }
            for (var line = 0; line <= n; line += 60)                     // the lines' numbers at the left, every 60
            {
                var y = Math.Min(h - 1, h * line / n);
                dc.FillRectangle(Palette.Brush(Palette.PanelDim), new Rect(36, y, 6, 1));
                var t = new FormattedText(line.ToString(CultureInfo.InvariantCulture), CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
                    new Typeface(Palette.Mono), 10, Palette.Brush(Palette.PanelDim));
                dc.DrawText(t, new Point(32 - t.Width, Math.Clamp(y - t.Height / 2, 0, h - t.Height)));
            }
        }
    }
}
