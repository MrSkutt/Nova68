using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using AvaloniaEdit.Rendering;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>
/// The profiler: where the CPU spends its frame. The machine counts the cycles of every
/// instruction; here they are summed by routine (the label before them) and by source
/// line, as cycles per frame and as a share of the frame's budget.
/// </summary>
public sealed class ProfilerWindow : Window
{
    private const int MaxRows = 150;

    private readonly Dictionary<uint, ulong> _byAddress = [];
    private ulong _rom, _other, _wait;
    private readonly Dictionary<string, int> _romRoutines = [];     // the ROM's routines the rasters caught it in
    private long _frames;
    private ProfileSample? _latest;
    private ProgramMap _map;
    private readonly Dictionary<string, string[]> _sources = [];

    private readonly TextBlock _now = new() { FontSize = 13, Margin = new Thickness(0, 0, 0, 4) };
    private readonly Grid _budget = new() { Height = 14, Margin = new Thickness(0, 0, 0, 4) };
    private readonly TextBlock _over = new() { FontSize = 12 };
    private readonly StackPanel _routines = new();
    private readonly StackPanel _lines = new();
    private readonly RasterView _raster;
    private readonly TabControl _tabs = new();
    private readonly Button _clear = new() { Content = "Clear", FontSize = 12 };
    private readonly CheckBox _heat = new() { Content = "Heat in the code", IsChecked = true, FontSize = 12 };

    /// <summary>A routine or a line was clicked: its file and line.</summary>
    public event Action<string, int>? GoToLine;

    /// <summary>The heat changed (or was turned off: then the map is empty).</summary>
    public event Action? HeatChanged;

    public ProfilerWindow(ProgramMap map)
    {
        MacMenus.UseClose(this);                        // (the Mac's menu bar: File → Close)
        _map = map;
        _raster = new RasterView(map);
        _raster.GoToLine += (file, line) => GoToLine?.Invoke(file, line);
        Title = "Profiler – Nova 68";
        Width = 760;
        Height = 620;

        _clear.Click += (_, _) => Clear();
        _heat.IsCheckedChanged += (_, _) => HeatChanged?.Invoke();
        var tools = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12, Children = { _clear, _heat } };
        var top = new StackPanel
        {
            Margin = new Thickness(12, 12, 12, 6),
            Children = { _now, _budget, _over, tools },
        };
        tools.Margin = new Thickness(0, 8, 0, 0);
        _tabs.ItemsSource = new[]
        {
            new TabItem { Header = "Routines", Content = new ScrollViewer { Content = _routines } },
            new TabItem { Header = "Lines", Content = new ScrollViewer { Content = _lines } },
            new TabItem { Header = "Raster", Content = _raster },
        };
        _tabs.SelectionChanged += (_, _) => Refresh();
        var root = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
        DockPanel.SetDock(top, Dock.Top);
        root.Children.AddRange([top, _tabs]);
        Content = root;

        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
        Refresh();
    }

    /// <summary>A new run of the program (perhaps rebuilt): the counts start again.</summary>
    public void Restart(ProgramMap map)
    {
        _map = map;
        _sources.Clear();
        _raster.Restart(map);
        Clear();
    }

    public void Clear()
    {
        _byAddress.Clear();
        _rom = _other = _wait = 0;
        _romRoutines.Clear();
        _frames = 0;
        _latest = null;
        _raster.Show(null);
        Refresh();
        HeatChanged?.Invoke();
    }

    public void Add(ProfileSample s)
    {
        for (var i = 0; i < s.Addresses.Length; i++)
            _byAddress[s.Addresses[i]] = _byAddress.GetValueOrDefault(s.Addresses[i]) + s.Cycles[i];
        _rom += s.Rom;
        if (s.Raster is { } raster && RomMap.Shared is { } rom)
            foreach (var pc in raster)
                if (pc != Profiler.Waiting && pc >= MemoryMap.RomBase && pc < MemoryMap.RomBase + MemoryMap.RomSize && rom.RoutineAt(pc) is { } name)
                    _romRoutines[name] = _romRoutines.GetValueOrDefault(name) + 1;
        _other += s.Other;
        _wait += s.Wait;
        _frames += s.Frames;
        _latest = s;
        Refresh();
        HeatChanged?.Invoke();
    }

    /// <summary>The cycles per frame of each source line: file → line → cycles. Empty when the heat is off.</summary>
    public Dictionary<string, Dictionary<int, double>> Heat()
    {
        var heat = new Dictionary<string, Dictionary<int, double>>(StringComparer.Ordinal);
        if (_heat.IsChecked != true || _frames == 0) return heat;
        foreach (var ((file, line), cycles) in ByLine())
        {
            if (!heat.TryGetValue(file, out var lines)) heat[file] = lines = [];
            lines[line] = (double)cycles / _frames;
        }
        return heat;
    }

    private Dictionary<(string File, int Line), ulong> ByLine()
    {
        var lines = new Dictionary<(string, int), ulong>();
        foreach (var (address, cycles) in _byAddress)
            if (_map.LineAt(address) is { } l)
                lines[(l.File, l.Line)] = lines.GetValueOrDefault((l.File, l.Line)) + cycles;
        return lines;
    }

    private void Refresh()
    {
        ShowSummary();
        if (_tabs.SelectedIndex == 1) ShowLines();
        else if (_tabs.SelectedIndex == 2) _raster.Show(_latest?.Raster);
        else ShowRoutines();
    }

    private void ShowSummary()
    {
        _budget.Children.Clear();
        _budget.ColumnDefinitions.Clear();
        if (_latest is not { Total: > 0 } s)
        {
            _now.Text = "Counting… the program's frame is shown here while it runs.";
            _over.Text = "";
            return;
        }
        double total = s.Total;
        var parts = new (string Name, double Share, Color Colour)[]
        {
            ("program", s.Program / total, Color.Parse("#E8734A")),
            ("ROM", s.Rom / total, Color.Parse("#4A9BE8")),
            ("elsewhere", s.Other / total, Color.Parse("#B07CE8")),
            ("waiting", s.Wait / total, Palette.IsDark ? Color.Parse("#3A4250") : Color.Parse("#D6DAE0")),
        };
        _now.Text = "Now: " + string.Join(" · ", parts.Where(p => p.Share >= 0.0005).Select(p => $"{p.Name} {Percent(p.Share)}"))
                    + (s.Wait == 0 ? "  (the frame is full: no time left to wait)" : "");
        foreach (var p in parts)
        {
            _budget.ColumnDefinitions.Add(new ColumnDefinition(new GridLength(Math.Max(p.Share, 0), GridUnitType.Star)));
            var b = new Border { Background = Palette.Brush(p.Colour) };
            ToolTip.SetTip(b, $"{p.Name}: {Percent(p.Share)}");
            Grid.SetColumn(b, _budget.Children.Count);
            _budget.Children.Add(b);
        }
        _over.Text = $"Below: the sums over {_frames:N0} frames ({_frames / (double)Timing.FrameRate:0.0} s), per frame. A frame has {Timing.CyclesPerFrame:N0} cycles.";
    }

    private void ShowRoutines()
    {
        var rows = new List<(string Name, string? Detail, double PerFrame, string? File, int Line, bool System)>();
        var byRoutine = new Dictionary<uint, ulong>();
        foreach (var (address, cycles) in _byAddress)
        {
            var start = _map.RoutineAt(address) ?? ProgramMap.LoadAddress;
            byRoutine[start] = byRoutine.GetValueOrDefault(start) + cycles;
        }
        if (_frames > 0)
        {
            foreach (var (start, cycles) in byRoutine)
            {
                var name = _map.LabelAt(start) ?? "(the start)";
                if (_map.LineAt(start) is { } l)
                    rows.Add((name, $"{System.IO.Path.GetFileName(l.File)}:{l.Line}", (double)cycles / _frames, l.File, l.Line, false));
                else
                    rows.Add((name, null, (double)cycles / _frames, null, 0, false));
            }
            if (_rom > 0)
            {
                // Which of its routines, as far as the rasters (a line's worth of cycles at a time) caught it
                var caught = _romRoutines.OrderByDescending(r => r.Value).Take(3).Select(r => r.Key).ToList();
                var what = caught.Count == 0 ? "its calls and the music player"
                    : $"mostly {(caught.Count == 1 ? caught[0] : string.Join(", ", caught[..^1]) + " and " + caught[^1])}";
                rows.Add(("System ROM", what, (double)_rom / _frames, null, 0, true));
            }
            if (_other > 0) rows.Add(("Elsewhere", "code outside the program's text", (double)_other / _frames, null, 0, true));
            if (_wait > 0) rows.Add(("Waiting", "for the vertical blank (STOP)", (double)_wait / _frames, null, 0, true));
        }
        Fill(_routines, rows.OrderByDescending(r => r.PerFrame).Take(MaxRows).ToList(), "Run the program: the routines it spends its time in show up here.");
    }

    private void ShowLines()
    {
        var rows = new List<(string Name, string? Detail, double PerFrame, string? File, int Line, bool System)>();
        if (_frames > 0)
            foreach (var ((file, line), cycles) in ByLine().OrderByDescending(p => p.Value).Take(MaxRows))
                rows.Add((Source(file, line), $"{System.IO.Path.GetFileName(file)}:{line}", (double)cycles / _frames, file, line, false));
        Fill(_lines, rows, "Run the program: its busiest lines show up here.");
    }

    private void Fill(StackPanel panel, List<(string Name, string? Detail, double PerFrame, string? File, int Line, bool System)> rows, string empty)
    {
        panel.Children.Clear();
        if (rows.Count == 0)
        {
            panel.Children.Add(new TextBlock { Text = empty, Margin = new Thickness(12), Foreground = Palette.Brush(Palette.PanelDim) });
            return;
        }
        var max = rows.Max(r => r.PerFrame);
        foreach (var r in rows)
        {
            var share = r.PerFrame / Timing.CyclesPerFrame;
            var grid = new Grid
            {
                ColumnDefinitions = new ColumnDefinitions("*,110,70,130"),
                Margin = new Thickness(12, 1, 12, 1),
                Background = Brushes.Transparent,
            };
            var name = new StackPanel
            {
                Orientation = Orientation.Horizontal, Spacing = 10,
                Children =
                {
                    new TextBlock
                    {
                        Text = r.Name, FontFamily = Palette.Mono, FontSize = 12, TextTrimming = TextTrimming.CharacterEllipsis,
                        Foreground = Palette.Brush(r.System ? Palette.PanelDim : Palette.PanelText),
                        FontStyle = r.System ? FontStyle.Italic : FontStyle.Normal,
                    },
                },
            };
            if (r.Detail is not null)
                name.Children.Add(new TextBlock { Text = r.Detail, FontSize = 11, Foreground = Palette.Brush(Palette.PanelDim), VerticalAlignment = VerticalAlignment.Center });
            var cycles = new TextBlock { Text = r.PerFrame.ToString("N0", CultureInfo.InvariantCulture), FontFamily = Palette.Mono, FontSize = 12, TextAlignment = TextAlignment.Right };
            var percent = new TextBlock { Text = Percent(share), FontFamily = Palette.Mono, FontSize = 12, TextAlignment = TextAlignment.Right };
            var bar = new Border
            {
                Height = 10, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(10, 0, 0, 0),
                Width = Math.Max(1, 120 * r.PerFrame / max), CornerRadius = new CornerRadius(2),
                Background = Palette.Brush(r.System ? Color.Parse("#7A8494") : Color.Parse("#E8734A")),
            };
            Grid.SetColumn(cycles, 1);
            Grid.SetColumn(percent, 2);
            Grid.SetColumn(bar, 3);
            grid.Children.AddRange([name, cycles, percent, bar]);
            ToolTip.SetTip(grid, $"{r.PerFrame:N0} cycles a frame, {Percent(share)} of the frame");
            if (r.File is { } file)
            {
                grid.Cursor = new Cursor(StandardCursorType.Hand);
                grid.PointerPressed += (_, _) => GoToLine?.Invoke(file, r.Line);
            }
            panel.Children.Add(grid);
        }
        panel.Children.Insert(0, Header());
    }

    private Control Header()
    {
        var grid = new Grid { ColumnDefinitions = new ColumnDefinitions("*,110,70,130"), Margin = new Thickness(12, 6, 12, 4) };
        string[] titles = ["", "cycles/frame", "frame", ""];
        for (var i = 0; i < titles.Length; i++)
        {
            var t = new TextBlock { Text = titles[i], FontSize = 11, Foreground = Palette.Brush(Palette.PanelDim), TextAlignment = TextAlignment.Right };
            Grid.SetColumn(t, i);
            grid.Children.Add(t);
        }
        return grid;
    }

    private string Source(string file, int line)
    {
        if (!_sources.TryGetValue(file, out var text))
        {
            try { text = File.ReadAllLines(file); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { text = []; }
            _sources[file] = text;
        }
        return line >= 1 && line <= text.Length ? text[line - 1].Trim().Replace('\t', ' ') : "";
    }

    private static string Percent(double share) => share >= 0.1 ? $"{share * 100:0}%" : $"{share * 100:0.0}%";

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        _over.Foreground = Palette.Brush(Palette.PanelDim);
        Refresh();
    }
}

/// <summary>The profiler's heat in the code: busy lines tinted, with their cycles per frame at the right.</summary>
public sealed class ProfileHeat : IBackgroundRenderer
{
    private Dictionary<int, double> _lines = [];
    private double _max;

    public KnownLayer Layer => KnownLayer.Background;

    /// <summary>Line → cycles per frame; empty clears.</summary>
    public void Set(Dictionary<int, double>? lines)
    {
        _lines = lines ?? [];
        _max = _lines.Count == 0 ? 0 : _lines.Values.Max();
    }

    public void Draw(TextView textView, DrawingContext dc)
    {
        if (_lines.Count == 0 || !textView.VisualLinesValid) return;
        foreach (var v in textView.VisualLines)
        {
            if (!_lines.TryGetValue(v.FirstDocumentLine.LineNumber, out var cycles)) continue;
            var heat = Math.Sqrt(cycles / _max);        // the square root, so the cooler lines still show
            var y = v.VisualTop - textView.VerticalOffset;
            dc.FillRectangle(Palette.Brush(Color.FromArgb((byte)(15 + 75 * heat), 0xE8, 0x73, 0x4A)), new Rect(0, y, textView.Bounds.Width, v.Height));
            dc.FillRectangle(Palette.Brush(Color.FromArgb((byte)(80 + 175 * heat), 0xE8, 0x73, 0x4A)), new Rect(0, y, 3, v.Height));
            var share = cycles / Timing.CyclesPerFrame;
            var text = new FormattedText($"{cycles:N0} · {share * 100:0.0}%", CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
                new Typeface(Palette.Mono), 11, Palette.Brush(Palette.Dim));
            dc.DrawText(text, new Point(textView.Bounds.Width - text.Width - 12, y + (v.Height - text.Height) / 2));
        }
    }
}
