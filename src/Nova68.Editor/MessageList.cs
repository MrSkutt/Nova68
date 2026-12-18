using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Input.Platform;
using Avalonia.Layout;
using Avalonia.Media;

namespace Nova68.Editor;

/// <summary>What a message is: its icon and colour, and the filters it is under.</summary>
public enum MessageKind
{
    Info,       // what the editor tells (dim)
    Output,     // what the program printed
    Ok,         // done: built, exported, made
    Error,
    Warning,
    Hit,        // a place found (Find in Files, Find All References)
    Pass,       // a test that passed
    Fail,       // a test that failed
}

/// <summary>The messages shown: all, or only the errors, the warnings or the tests.</summary>
public enum MessageFilter { All, Errors, Warnings, Tests }

/// <summary>A message: an icon of its kind, and its text. A line that begins with spaces says more about the
/// one above it: no icon, its spaces kept.</summary>
public sealed class MessageRow : DockPanel
{
    private readonly TextBlock _text;
    private readonly Control _icon;

    public MessageKind Kind { get; }
    public bool Test { get; }                           // the tests': Run Tests, Debug the Test
    public string Text { get; }
    public bool Detail { get; }

    public MessageRow(string text, MessageKind kind, bool test)
    {
        Text = text;
        Kind = kind;
        Test = test;
        Detail = text.StartsWith(' ');
        _icon = Detail ? new Border { Width = 13, Height = 13 } : Icons.Make(IconOf(kind), Brushes.Gray, 13);
        _icon.Margin = new Thickness(0, 0, 8, 0);
        _icon.VerticalAlignment = VerticalAlignment.Center;
        SetDock(_icon, Dock.Left);
        _text = new TextBlock { Text = text, TextWrapping = TextWrapping.NoWrap, VerticalAlignment = VerticalAlignment.Center };
        Children.Add(_icon);
        Children.Add(_text);
        Recolour();
    }

    public static string IconOf(MessageKind kind) => kind switch
    {
        MessageKind.Error or MessageKind.Fail => "error",
        MessageKind.Warning => "warning",
        MessageKind.Ok or MessageKind.Pass => "ok",
        MessageKind.Output => "output",
        MessageKind.Hit => "hit",
        _ => "info",
    };

    /// <summary>The colour of the message's text, and of its icon.</summary>
    public static (Color Text, Color Icon) ColoursOf(MessageKind kind) => kind switch
    {
        MessageKind.Error or MessageKind.Fail => (Palette.Error, Palette.Error),
        MessageKind.Warning => (Palette.Highlight, Palette.Highlight),
        MessageKind.Ok => (Palette.Ok, Palette.Ok),
        MessageKind.Pass => (Palette.PanelText, Palette.Ok),
        MessageKind.Output or MessageKind.Hit => (Palette.PanelText, Palette.PanelDim),
        _ => (Palette.PanelDim, Palette.PanelDim),
    };

    /// <summary>The colours of the theme.</summary>
    public void Recolour()
    {
        var (text, icon) = ColoursOf(Kind);
        _text.Foreground = Palette.Brush(text);
        Icons.Recolour(_icon, Palette.Brush(icon));
    }

    /// <summary>Whether the message is among those <paramref name="filter"/> shows, with <paramref name="words"/> in it.</summary>
    public bool Shows(MessageFilter filter, string words) =>
        filter switch
        {
            MessageFilter.Errors => Kind is MessageKind.Error or MessageKind.Fail,
            MessageFilter.Warnings => Kind == MessageKind.Warning,
            MessageFilter.Tests => Test,
            _ => true,
        }
        && (words.Length == 0 || Text.Contains(words, StringComparison.OrdinalIgnoreCase));
}

/// <summary>
/// The messages under the code: a head with its name, the filters (All, Errors, Warnings and Tests, each with
/// how many there are), a field that keeps the messages with its words in them, and a button that empties it;
/// under it the messages, a click on one with a place going there (<see cref="Chosen"/>). A new list (cleared)
/// starts unfiltered. The right button copies a message, or all those shown.
/// </summary>
public sealed class MessageList
{
    private readonly List<MessageRow> _all = [];
    private readonly ListBox _list = new();
    private readonly Border _head = new() { Padding = new Thickness(12, 3, 6, 3) };
    private readonly TextBlock _title = new() { Text = "MESSAGES", FontSize = 11, FontWeight = FontWeight.SemiBold, VerticalAlignment = VerticalAlignment.Center, LetterSpacing = 0.6, Margin = new Thickness(0, 0, 14, 0) };
    private readonly TextBox _words = new() { PlaceholderText = "Filter", Width = 150 };
    private readonly Button _clear;
    private readonly Dictionary<MessageFilter, (Button Button, TextBlock Label, TextBlock Count, Control? Icon)> _filters = [];
    private MessageFilter _filter = MessageFilter.All;
    private int _errors, _warnings, _tests;

    /// <summary>A message chosen: its Tag (a place to go to), or null.</summary>
    public event Action<object?>? Chosen;

    public Control View { get; }

    public MessageList()
    {
        _list.Classes.Add("messages");
        _list.FontSize = 12.5;
        _list.SelectionChanged += (_, _) => Chosen?.Invoke((_list.SelectedItem as Control)?.Tag);
        var copy = new MenuItem { Header = "Copy" };
        copy.Click += (_, _) => Copy(_list.SelectedItem is MessageRow row ? [row] : []);
        var copyAll = new MenuItem { Header = "Copy All" };
        copyAll.Click += (_, _) => Copy(_list.Items.OfType<MessageRow>());
        _list.ContextMenu = new ContextMenu { Items = { copy, copyAll } };

        _clear = new Button { Content = Icons.Make("clear", Brushes.Gray, 14), Padding = new Thickness(4), Margin = new Thickness(6, 0, 0, 0) };
        _clear.Classes.Add("tool");
        ToolTip.SetTip(_clear, "Clear the messages");
        _clear.Click += (_, _) => Clear();

        _words.Classes.Add("msgfilter");
        _words.TextChanged += (_, _) => Refill();
        _words.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Escape || string.IsNullOrEmpty(_words.Text)) return;
            _words.Text = "";
            e.Handled = true;
        };

        var chips = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 2, VerticalAlignment = VerticalAlignment.Center };
        foreach (var (filter, label, icon, tip) in new (MessageFilter, string, string?, string)[]
        {
            (MessageFilter.All, "All", null, "Every message"),
            (MessageFilter.Errors, "Errors", "error", "Only the errors, and the tests that failed"),
            (MessageFilter.Warnings, "Warnings", "warning", "Only the warnings"),
            (MessageFilter.Tests, "Tests", "ok", "Only the tests' messages (Build → Run Tests)"),
        })
        {
            var picture = icon is null ? null : Icons.Make(icon, Brushes.Gray, 12);
            var name = new TextBlock { Text = label, VerticalAlignment = VerticalAlignment.Center };
            var count = new TextBlock { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(5, 0, 0, 0), FontWeight = FontWeight.SemiBold };
            var content = new StackPanel { Orientation = Orientation.Horizontal };
            if (picture is not null)
            {
                picture.Margin = new Thickness(0, 0, 5, 0);
                picture.VerticalAlignment = VerticalAlignment.Center;
                content.Children.Add(picture);
            }
            content.Children.Add(name);
            if (filter != MessageFilter.All) content.Children.Add(count);
            var b = new Button { Content = content };
            b.Classes.Add("msgfilter");
            ToolTip.SetTip(b, tip);
            var f = filter;
            b.Click += (_, _) => Show(f);
            _filters[filter] = (b, name, count, picture);
            chips.Children.Add(b);
        }

        var right = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Children = { _words, _clear } };
        var head = new DockPanel { Children = { right, _title, chips } };
        DockPanel.SetDock(right, Dock.Right);
        DockPanel.SetDock(_title, Dock.Left);
        _head.Child = head;
        var panel = new DockPanel { Children = { _head, _list } };
        DockPanel.SetDock(_head, Dock.Top);
        View = panel;
        Show(MessageFilter.All);
    }

    /// <summary>The messages there are (all, filtered or not).</summary>
    public int Count => _all.Count;

    /// <summary>A message at the end, shown if the filter shows it (scrolled to when <paramref name="scroll"/>).</summary>
    public MessageRow Add(string text, MessageKind kind, bool test, bool scroll)
    {
        var row = new MessageRow(text, kind, test);
        _all.Add(row);
        if (!row.Detail)
        {
            if (kind is MessageKind.Error or MessageKind.Fail) _errors++;
            if (kind == MessageKind.Warning) _warnings++;
            if (kind is MessageKind.Pass or MessageKind.Fail) _tests++;
            ShowCount(row.Kind);
        }
        if (row.Shows(_filter, _words.Text ?? ""))
        {
            _list.Items.Add(row);
            if (scroll) _list.ScrollIntoView(row);
        }
        return row;
    }

    /// <summary>The tests' messages taken away (the tests run again), the rest kept.</summary>
    public void RemoveTests()
    {
        if (_all.RemoveAll(r => r.Test) == 0) return;
        _errors = _all.Count(r => !r.Detail && r.Kind is MessageKind.Error or MessageKind.Fail);
        _warnings = _all.Count(r => !r.Detail && r.Kind == MessageKind.Warning);
        _tests = _all.Count(r => !r.Detail && r.Kind is MessageKind.Pass or MessageKind.Fail);
        Refill();
    }

    /// <summary>A new list: empty, and unfiltered.</summary>
    public void Clear()
    {
        _all.Clear();
        _list.Items.Clear();
        _errors = _warnings = _tests = 0;
        _words.Text = "";
        Show(MessageFilter.All);
    }

    /// <summary>The list scrolled to its first message.</summary>
    public void ScrollToFirst()
    {
        if (_list.Items.Count > 0) _list.ScrollIntoView(_list.Items[0]!);
    }

    /// <summary>Only the messages <paramref name="filter"/> shows.</summary>
    public void Show(MessageFilter filter)
    {
        _filter = filter;
        Refill();
    }

    public void ApplyTheme()
    {
        var panel = Palette.Brush(Palette.Panel);
        _list.Background = panel;
        _head.Background = panel;
        _list.FontFamily = Palette.Mono;
        _title.Foreground = Palette.Brush(Palette.PanelDim);
        Icons.Recolour((Control)_clear.Content!, Palette.Brush(Palette.PanelDim));
        foreach (var row in _all) row.Recolour();
        Refill();
    }

    private void Refill()
    {
        var words = _words.Text ?? "";
        _list.Items.Clear();
        foreach (var row in _all)
            if (row.Shows(_filter, words)) _list.Items.Add(row);
        foreach (var kind in new[] { MessageKind.Error, MessageKind.Warning, MessageKind.Pass }) ShowCount(kind);
        foreach (var (filter, (button, label, _, _)) in _filters)
        {
            var chosen = filter == _filter;
            button.Classes.Set("chosen", chosen);
            label.Foreground = Palette.Brush(chosen ? Palette.PanelText : Palette.PanelDim);
        }
    }

    // The count on the filter of a message of the kind
    private void ShowCount(MessageKind kind)
    {
        void Set(MessageFilter filter, int n, Color colour)
        {
            var (_, _, count, icon) = _filters[filter];
            count.Text = n.ToString();
            count.Foreground = Palette.Brush(n > 0 ? colour : Palette.PanelDim);
            if (icon is not null) Icons.Recolour(icon, Palette.Brush(n > 0 ? colour : Palette.PanelDim));
        }
        if (kind is MessageKind.Error or MessageKind.Fail) Set(MessageFilter.Errors, _errors, Palette.Error);
        if (kind == MessageKind.Warning) Set(MessageFilter.Warnings, _warnings, Palette.Highlight);
        if (kind is MessageKind.Pass or MessageKind.Fail) Set(MessageFilter.Tests, _tests, Palette.Ok);
    }

    private async void Copy(IEnumerable<MessageRow> rows)
    {
        var text = string.Join(Environment.NewLine, rows.Select(r => r.Text));
        if (text.Length > 0 && TopLevel.GetTopLevel(_list)?.Clipboard is { } clipboard) await clipboard.SetTextAsync(text);
    }
}
