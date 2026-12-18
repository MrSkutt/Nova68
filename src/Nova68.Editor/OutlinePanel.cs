using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Templates;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;

namespace Nova68.Editor;

/// <summary>
/// The outline beside the code: the file's headings (<c>; ── Drawing ──</c>), labels, routines, PROCs, macros and
/// constants (<see cref="Navigation.Outline"/>). A click goes to one; it follows the caret, the routine the caret is
/// in marked and its locals shown. The filter at its top finds names, locals too: Return goes to the one marked,
/// Escape back to the code.
/// </summary>
public sealed class OutlinePanel : DockPanel
{
    private readonly ListBox _list = new() { SelectionMode = SelectionMode.Single };
    private readonly TextBox _filter = new() { Watermark = "Filter", FontSize = 12, Padding = new Thickness(6, 3), MinHeight = 0 };
    private readonly TextBlock _title = new() { Text = "OUTLINE", FontWeight = FontWeight.SemiBold, FontSize = 11, LetterSpacing = 0.6, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _empty = new() { FontSize = 12, Margin = new Thickness(12, 8), TextWrapping = TextWrapping.Wrap };
    private readonly Button _close = new() { Content = Icons.Make("close", Brushes.Gray, 14), Padding = new Thickness(4) };
    private readonly DispatcherTimer _soon = new() { Interval = TimeSpan.FromMilliseconds(350) };

    private string? _text;
    private bool _basic;
    private int _line = 1;
    private List<Navigation.Entry> _entries = [];
    private string? _open;                              // (the routine whose locals are shown: as the caret was)
    private List<Navigation.Symbol> _labels = [];       // (the text's routines, read with it)

    /// <summary>The file in front: its text, whether it is Basic, the caret's line; null none.</summary>
    public Func<(string Text, bool Basic, int Line)?>? Source { get; set; }

    /// <summary>A line chosen to go to.</summary>
    public event Action<int>? Chosen;

    /// <summary>Escape: back to the code.</summary>
    public event Action? Left;

    /// <summary>The panel's close button.</summary>
    public event Action? CloseRequested;

    public OutlinePanel()
    {
        _close.Classes.Add("tool");
        ToolTip.SetTip(_close, "Hide the outline (View → Outline)");
        _close.Click += (_, _) => CloseRequested?.Invoke();
        var head = new DockPanel { Margin = new Thickness(12, 4, 4, 4) };
        DockPanel.SetDock(_close, Dock.Right);
        head.Children.AddRange([_close, _title]);
        DockPanel.SetDock(head, Dock.Top);
        var filter = new Border { Child = _filter, Margin = new Thickness(8, 0, 8, 6) };
        DockPanel.SetDock(filter, Dock.Top);
        DockPanel.SetDock(_empty, Dock.Top);

        _list.Classes.Add("outline");
        _list.Background = Brushes.Transparent;
        _list.ItemTemplate = new FuncDataTemplate<Navigation.Entry?>((e, _) => e is null ? new TextBlock() : Row(e));
        _list.Tapped += (_, _) => Choose();
        _list.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Enter) Choose();
            else if (e.Key == Key.Escape) Left?.Invoke();
            else return;
            e.Handled = true;
        };
        _filter.TextChanged += (_, _) => Build();
        _filter.KeyDown += (_, e) =>
        {
            switch (e.Key)
            {
                case Key.Enter:
                    if (_list.SelectedIndex < 0 && _entries.Count > 0) _list.SelectedIndex = 0;
                    Choose();
                    break;
                case Key.Down when _entries.Count > 0:
                    _list.SelectedIndex = Math.Min(_entries.Count - 1, _list.SelectedIndex + 1);
                    _list.ScrollIntoView(_list.SelectedIndex);
                    break;
                case Key.Up when _entries.Count > 0:
                    _list.SelectedIndex = Math.Max(0, _list.SelectedIndex - 1);
                    _list.ScrollIntoView(_list.SelectedIndex);
                    break;
                case Key.Escape:
                    _filter.Text = "";
                    Left?.Invoke();
                    break;
                default:
                    return;
            }
            e.Handled = true;
        };
        _soon.Tick += (_, _) =>
        {
            _soon.Stop();
            Refresh();
        };
        Children.AddRange([head, filter, _empty, _list]);
        Palette.Changed += ApplyTheme;
        ApplyTheme();
    }

    /// <summary>The file in front read again, now (another file, or shown).</summary>
    public void Refresh()
    {
        _soon.Stop();
        var source = IsVisible ? Source?.Invoke() : null;
        _text = source?.Text;
        _basic = source?.Basic ?? false;
        _line = source?.Line ?? 1;
        _open = null;
        _labels = _text is null || _basic ? [] : Navigation.Symbols(_text, basic: false).Where(s => s.Kind == "label").ToList();
        Build();
    }

    /// <summary>The text changed: read again in a moment (not at each key).</summary>
    public void TextChanged()
    {
        if (!IsVisible) return;
        _soon.Stop();
        _soon.Start();
    }

    /// <summary>The caret moved to <paramref name="line"/>: the routine it is in marked (its locals shown).</summary>
    public void Follow(int line)
    {
        if (!IsVisible || _text is null || line == _line) return;
        _line = line;
        if (string.IsNullOrWhiteSpace(_filter.Text) && OpenRoutine() != _open) Build();
        else Mark();
    }

    /// <summary>The filter, to type a name in.</summary>
    public void FocusFilter()
    {
        _filter.Focus();
        _filter.SelectAll();
    }

    /// <summary>The entries shown (for the tests).</summary>
    public IReadOnlyList<Navigation.Entry> Entries => _entries;

    // The entries made again from the text, the caret's routine marked
    private void Build()
    {
        if (_text is null)
        {
            _entries = [];
            _list.ItemsSource = _entries;
            _empty.Text = "No source file in front.";
            _empty.IsVisible = true;
            return;
        }
        _entries = Navigation.Outline(_text, _basic, _line, _filter.Text);
        _open = OpenRoutine();
        _list.ItemsSource = _entries;
        var filtered = !string.IsNullOrWhiteSpace(_filter.Text);
        _empty.Text = filtered ? "None has that in its name."
            : _basic ? "No PROCs, FUNCTIONs or labels in this file." : "No labels in this file.";
        _empty.IsVisible = _entries.Count == 0;
        if (filtered) _list.SelectedIndex = _entries.Count > 0 ? 0 : -1;
        else Mark();
    }

    // The routine (assembler's label) the caret is in, by name and line
    private string? OpenRoutine()
    {
        var label = _labels.LastOrDefault(s => s.Line <= _line);
        return label is null ? null : $"{label.Name}:{label.Line}";
    }

    private void Mark()
    {
        var at = Navigation.EntryAt(_entries, _line);
        _list.SelectedIndex = at;
        if (at < 0) return;
        _list.ScrollIntoView(Math.Min(at + 5, _entries.Count - 1));     // (a few round it seen: a routine's locals)
        _list.ScrollIntoView(Math.Max(at - 2, 0));
    }

    private void Choose()
    {
        if (_list.SelectedItem is not Navigation.Entry e) return;
        Chosen?.Invoke(e.Line);
    }

    // An entry: indented by its depth, a sign of its kind, its name (a heading's in bold)
    private static Control Row(Navigation.Entry e)
    {
        var heading = e.Kind == "heading";
        var (glyph, colour) = e.Kind switch
        {
            "heading" => ("", Palette.PanelDim),
            "label" => ("◆", Palette.For(TokenKind.Label)),
            "local" => ("·", Palette.PanelDim),
            "proc" or "function" => ("ƒ", Palette.For(TokenKind.Label)),
            "macro" => ("»", Palette.For(TokenKind.Directive)),
            "constant" => ("=", Palette.For(TokenKind.Number)),
            _ => ("·", Palette.PanelDim),
        };
        var name = new TextBlock
        {
            Text = e.Name, FontSize = heading ? 11.5 : 12.5, TextTrimming = TextTrimming.CharacterEllipsis,
            FontWeight = heading ? FontWeight.SemiBold : FontWeight.Normal,
            Foreground = Palette.Brush(heading ? Palette.PanelDim : e.Kind is "local" or "constant" ? Palette.Mix(Palette.PanelText, Palette.Panel, 0.25) : Palette.PanelText),
            VerticalAlignment = VerticalAlignment.Center,
        };
        var row = new DockPanel { Margin = new Thickness(e.Depth * 12, heading ? 4 : 0, 0, 0) };
        if (!heading)
        {
            var sign = new TextBlock { Text = glyph, Width = 14, FontSize = 11, Foreground = Palette.Brush(colour), VerticalAlignment = VerticalAlignment.Center };
            DockPanel.SetDock(sign, Dock.Left);
            row.Children.Add(sign);
        }
        if (e.Owner is { } owner)
        {
            var from = new TextBlock { Text = "  " + owner, FontSize = 11, Foreground = Palette.Brush(Palette.PanelDim), VerticalAlignment = VerticalAlignment.Center };
            DockPanel.SetDock(from, Dock.Right);
            row.Children.Add(from);
        }
        row.Children.Add(name);
        ToolTip.SetTip(row, $"{e.Name}{(e.Owner is null ? "" : $" in {e.Owner}")}: line {e.Line}");
        return row;
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        _list.Foreground = Palette.Brush(Palette.PanelText);
        _title.Foreground = Palette.Brush(Palette.PanelDim);
        _empty.Foreground = Palette.Brush(Palette.PanelDim);
        Icons.Recolour((Control)_close.Content!, Palette.Brush(Palette.PanelDim));
        if (_text is not null) Build();                 // (the rows' colours)
    }
}
