using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Nova68.Basic;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>
/// A Basic array's elements, from the debugger's variables: each with its indices, as the machine
/// read them. Filtered by index or value; while the program is paused a number element can be chosen
/// and changed. Read again when the program stops, or with Refresh.
/// </summary>
public sealed class ArrayWindow : Window
{
    private const int MaxRows = 2000;

    private readonly TextBlock _header = new() { FontSize = 13, FontWeight = FontWeight.SemiBold, Margin = new Thickness(0, 0, 0, 6) };
    private readonly TextBox _filter = new() { FontSize = 12, Watermark = "Filter by index or value" };
    private readonly ListBox _list = new() { FontSize = 12 };
    private readonly TextBlock _editLabel = new() { FontSize = 12, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBox _edit = new() { FontSize = 12, Width = 160 };
    private readonly Button _set = new() { Content = "Set", FontSize = 12, Padding = new Thickness(8, 3) };
    private readonly TextBlock _error = new() { FontSize = 11, TextWrapping = TextWrapping.Wrap };
    private WatchArray? _array;
    private Dictionary<int, string> _previous = [];

    private sealed record Row(int Index, string Text)
    {
        public override string ToString() => Text;
    }

    public BasicVariable Variable { get; set; }

    /// <summary>The elements are to be read again.</summary>
    public event Action<ArrayWindow>? RefreshRequested;

    /// <summary>Memory is to be written (an element changed).</summary>
    public event Action<DebugCommand>? Edit;

    /// <summary>Whether the program is paused, so that an element can be changed.</summary>
    public Func<bool> Paused { get; init; } = () => false;

    public ArrayWindow(BasicVariable variable)
    {
        MacMenus.UseClose(this);                        // (the Mac's menu bar: File → Close)
        Variable = variable;
        Title = $"{variable.Name} – Nova 68";
        Width = 420;
        Height = 560;
        Background = Palette.Brush(Palette.Panel);

        var refresh = new Button { Content = "Refresh", FontSize = 12, Padding = new Thickness(8, 3), Margin = new Thickness(6, 0, 0, 0) };
        refresh.Click += (_, _) => RefreshRequested?.Invoke(this);
        _filter.TextChanged += (_, _) => Fill();
        _list.SelectionChanged += (_, _) => Chosen();
        _list.DoubleTapped += (_, _) => { _edit.Focus(); _edit.SelectAll(); };
        _set.Click += (_, _) => SetElement();
        _edit.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            SetElement();
            e.Handled = true;
        };

        var filterRow = new DockPanel { Margin = new Thickness(0, 0, 0, 6) };
        DockPanel.SetDock(refresh, Dock.Right);
        filterRow.Children.Add(refresh);
        filterRow.Children.Add(_filter);
        var editRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, Children = { _editLabel, _edit, _set } };
        var bottom = new StackPanel { Margin = new Thickness(0, 6, 0, 0), Spacing = 4, Children = { editRow, _error } };
        var top = new StackPanel { Children = { _header, filterRow } };
        var dock = new DockPanel { Margin = new Thickness(10) };
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(bottom, Dock.Bottom);
        dock.Children.Add(top);
        dock.Children.Add(bottom);
        dock.Children.Add(_list);
        Content = dock;

        _header.Foreground = Palette.Brush(Palette.PanelText);
        _editLabel.Foreground = Palette.Brush(Palette.PanelDim);
        _error.Foreground = Palette.Brush(Palette.Error);
        _list.FontFamily = _edit.FontFamily = _filter.FontFamily = Palette.Mono;
        _header.Text = $"{variable.Name}: reading…";
        Chosen();
    }

    /// <summary>The elements as the machine read them (null: not DIMmed yet); those changed since are marked with •.</summary>
    public void Show(WatchArray? array)
    {
        if (_array is not null) _previous = _array.Values.Select((v, i) => (v, i)).ToDictionary(p => p.i, p => p.v);
        _array = array;
        if (array is null)
        {
            _header.Text = $"{Variable.Name}: not DIMmed yet";
            _list.ItemsSource = null;
            return;
        }
        var shown = array.Values.Length < array.Count ? $", the first {array.Values.Length} shown" : "";
        _header.Text = $"{Variable.Name}  DIM ({string.Join(", ", array.Sizes.Select(n => n - 1))})  –  {array.Count} elements{shown}";
        Fill();
    }

    private void Fill()
    {
        if (_array is not { } a) return;
        var selected = (_list.SelectedItem as Row)?.Index;
        var filter = (_filter.Text ?? "").Trim();
        var rows = new List<Row>();
        for (var i = 0; i < a.Values.Length && rows.Count < MaxRows; i++)
        {
            var indices = BasicWatch.Indices(a.Sizes, i);
            if (filter.Length > 0 && !indices.Contains(filter, StringComparison.Ordinal) && !a.Values[i].Contains(filter, StringComparison.OrdinalIgnoreCase))
                continue;
            var changed = _previous.TryGetValue(i, out var old) && old != a.Values[i];
            rows.Add(new Row(i, $"{(changed ? "• " : "  ")}{Variable.Name.TrimEnd('%', '$')}({indices}) = {a.Values[i]}"));
        }
        _list.ItemsSource = rows;
        if (selected is { } s) _list.SelectedItem = rows.FirstOrDefault(r => r.Index == s);
    }

    private void Chosen()
    {
        _error.Text = "";
        var row = _list.SelectedItem as Row;
        var editable = row is not null && _array is not null && _array.Type != (int)BType.Str && Paused();
        _edit.IsEnabled = _set.IsEnabled = editable;
        _editLabel.Text = row is null ? "Choose an element" : _array?.Type == (int)BType.Str ? "A text: not changed here"
            : !Paused() ? "Pause the program to change it" : $"({BasicWatch.Indices(_array!.Sizes, row.Index)}) =";
        if (editable) _edit.Text = _array!.Values[row!.Index];
    }

    private void SetElement()
    {
        if (_list.SelectedItem is not Row row || _array is not { } a) return;
        if (!Paused())
        {
            _error.Text = "Pause the program first.";
            return;
        }
        var (writes, error) = DebugPanel.WritesFor((BType)a.Type, a.At + (uint)(row.Index * a.ElementSize), _edit.Text);
        if (error is not null)
        {
            _error.Text = error;
            return;
        }
        foreach (var w in writes!) Edit?.Invoke(w);
    }

    /// <summary>The program paused or ran on: whether an element can be changed now.</summary>
    public void PausedChanged() => Chosen();
}
