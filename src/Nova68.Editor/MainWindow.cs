using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using Nova68.Assembler;

namespace Nova68.Editor;

/// <summary>
/// The editor: files in tabs, the assembler's messages below, and the machine started
/// in its own window with F5.
/// </summary>
/// <remarks>
/// Here: how it is put together and what it says. The rest by what it is about: MainWindow.Files (the texts and their
/// files), Editing, Menu, Toolbar, Running, Debugging, Tests, Tools and Mac (the menu bar).
/// </remarks>
public sealed partial class MainWindow : Window
{
    private readonly Settings _settings = Settings.Load();
    private readonly List<EditorDocument> _docs = [];
    private readonly TabControl _tabs = new();
    private readonly MessageList _messages = new();
    private readonly TextBlock _position = new();
    private readonly DockPanel _statusBar = new() { Height = 26 };
    private readonly GridSplitter _splitter = new() { ResizeDirection = GridResizeDirection.Rows };
    private Menu _menu = null!;
    private readonly List<MenuItem> _themeItems = [];
    private readonly TextBlock _state = new();              // Running, Paused: in a pill of its colour
    private readonly TextBlock _stateHint = new();          // the keys that fit
    private readonly Border _statePill = new() { CornerRadius = new CornerRadius(9), Padding = new Thickness(9, 1), VerticalAlignment = VerticalAlignment.Center };
    private readonly MachineProcess _machine = new();
    private readonly KeyModifiers _cmd = OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control;
    private int _untitled;
    private bool _closing;
    private List<Diagnostic> _lastErrors = [];
    private readonly DebugPanel _debug = new() { IsVisible = false };
    private DebugSession? _session;
    private ProgramMap? _map;
    private string? _appName;   // the program run is an app: NovaOS loads it, and says where (the map moves there)
    private bool _paused;
    private VideoWindow? _videoWindow;
    private ProfilerWindow? _profiler;
    private readonly DispatcherTimer _videoTimer = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private IReadOnlyList<Nova68.Basic.BasicVariable> _variables = [];   // the Basic program's, from its start
    private string? _runSource;                                          // the source of the program running
    private readonly List<ArrayWindow> _arrayWindows = [];
    private readonly DispatcherTimer _variablesTimer = new() { Interval = TimeSpan.FromMilliseconds(500) };

    public MainWindow(string[] args)
    {
        Title = "Nova 68";
        if (typeof(MainWindow).Assembly.GetManifestResourceStream("Nova68.Icon") is { } icon)
            Icon = new WindowIcon(icon);
        Width = _settings.Width;
        Height = _settings.Height;

        _machine.Output += line => Dispatcher.UIThread.Post(() => AddMessage(line, Msg.Text));
        _machine.Exited += code => Dispatcher.UIThread.Post(() =>
        {
            AddMessage(code == 0 ? "The machine was closed." : $"The machine stopped with code {code}.", Msg.Dim);
            EndSession();
            UpdateState();
        });
        _debug.Command += DebugCommand;
        _videoTimer.Tick += (_, _) =>
        {
            if (_videoWindow is not null && _session is { Connected: true }) _session.Send(new Nova68.Host.DebugCommand("video"));
        };
        _debug.MemoryRequested += address => _session?.Send(new Nova68.Host.DebugCommand("memory", Address: address, Length: 256));
        _debug.FindRequested += (bytes, from) =>
        {
            if (_session is not { Connected: true }) { _debug.ShowFound(null, ""); return; }
            _session.Send(new Nova68.Host.DebugCommand("find", Address: from, Data: Convert.ToHexString(bytes)));
        };
        _debug.Edit += cmd => _session?.Send(cmd);
        _debug.ArrayRequested += ShowArray;
        _debug.CodeRequested += address =>                  // (a call clicked: its line)
        {
            if (_map?.LineAt(address) is not { } line || !File.Exists(line.File)) return;
            Open(line.File);
            if (_docs.FirstOrDefault(d => d.Path == System.IO.Path.GetFullPath(line.File)) is { } doc) GoTo(doc, line.Line);
        };
        // A Basic program's variables follow it while it runs, twice a second (and each time it stops)
        _variablesTimer.Tick += (_, _) => { if (!_paused) RequestVariables(withArrays: false); };
        _variablesTimer.Start();

        _start = new StartPage(new StartActions(
            NewFile, NewBasicFile, () => _ = NewApp(basic: true), () => _ = NewApp(basic: false),
            () => _ = NewGame(basic: true), () => _ = NewGame(basic: false),
            () => _ = OpenDialog(), () => _ = OpenFolderDialog(), StartBareMachine,
            () => _ = OpenManual(), () => _ = ShowShortcuts(), () => _ = OpenUrl(GitHub),
            OpenRecentFile, OpenRecentFolder), () => _settings.RecentFiles, () => _settings.RecentFolders, FindExamples());
        Content = Layout();
        if (Mac) UseMacMenuBar();
        ApplyTheme(Themes.ByName(_settings.Theme));
        UpdateState();
        if (_settings.ProjectFolder is { } folder && Directory.Exists(folder)) ShowFolder(folder);
        else HideFolder();

        var files = args.Where(File.Exists).Select(System.IO.Path.GetFullPath).ToList();
        if (files.Count == 0) files = _settings.OpenFiles.Where(File.Exists).ToList();
        foreach (var f in files) Open(f);
        if (_docs.Count == 0) ShowStart();
        var active = _docs.FirstOrDefault(d => d.Path == _settings.ActiveFile);
        if (active is not null && args.Length == 0) _tabs.SelectedItem = active.Tab;

        Closing += OnClosing;
        WatchFiles();
        Opened += (_, _) => Active?.Editor.Focus();
    }

    private EditorDocument? Active => _docs.FirstOrDefault(d => d.Tab == _tabs.SelectedItem);

    // ── Layout ───────────────────────────────────────────────────────

    private Control Layout()
    {
        _tabs.SelectionChanged += (_, _) =>
        {
            UpdatePosition();
            UpdateTitle();
            _outline.Refresh();
        };

        _messages.Chosen += tag =>
        {
            if (tag is Diagnostic d) GoTo(d);
            else if (tag is FileSearch.Hit h) GoTo(h);
        };

        var status = _statusBar;
        _statePill.Child = _state;
        _testsPill.Child = _testsText;
        _testsPill.PointerPressed += (_, _) => _messages.Show(MessageFilter.Tests);
        var right = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 10, Margin = new Thickness(0, 0, 8, 0), Children = { _testsPill, _stateHint, _statePill } };
        status.Children.AddRange([right, _position]);
        DockPanel.SetDock(right, Dock.Right);
        foreach (var t in new[] { _state, _stateHint, _position })
        {
            t.VerticalAlignment = VerticalAlignment.Center;
            t.FontSize = 12;
        }
        _position.Margin = new Thickness(12, 0);
        _state.FontWeight = FontWeight.SemiBold;

        var code = new Grid { RowDefinitions = new RowDefinitions($"*,5,{_settings.MessagesHeight}") };
        var splitter = _splitter;
        _tabs.Classes.Add("docs");
        var messages = _messages.View;

        // The files' tabs, and the outline beside them
        _outlineGrid.ColumnDefinitions = new ColumnDefinitions("*,0,0");
        Grid.SetColumn(_tabs, 0);
        Grid.SetColumn(_outlineSplitter, 1);
        Grid.SetColumn(_outline, 2);
        _outlineGrid.Children.AddRange([_tabs, _outlineSplitter, _outline]);
        _outline.Source = () => Active is { } doc ? (doc.Editor.Document.Text, doc.Basic, doc.Editor.TextArea.Caret.Line) : null;
        _outline.Chosen += line =>
        {
            if (Active is not { } doc) return;
            if (doc.Editor.TextArea.Caret.Line != line) _wayBack.Push((doc.Path, doc, doc.Editor.CaretOffset));
            GoTo(doc, line);
        };
        _outline.Left += () => Active?.Editor.TextArea.Focus();
        _outline.CloseRequested += () => ShowOutline(false);
        ShowOutline(_settings.ShowOutline);

        Grid.SetRow(_outlineGrid, 0);
        Grid.SetRow(splitter, 1);
        Grid.SetRow(messages, 2);
        code.Children.AddRange([_outlineGrid, splitter, messages]);

        var editing = new DockPanel();
        DockPanel.SetDock(_debug, Dock.Right);
        editing.Children.AddRange([_debug, code]);

        // The project folder on the left, with a splitter, when one is open
        _project.OpenFile += OpenFromProject;
        _project.CloseRequested += CloseFolder;
        _projectGrid.ColumnDefinitions = new ColumnDefinitions($"{_settings.ProjectWidth},5,*");
        var projectSplitter = _projectSplitter;
        Grid.SetColumn(_project, 0);
        Grid.SetColumn(projectSplitter, 1);
        Grid.SetColumn(editing, 2);
        _projectGrid.Children.AddRange([_project, projectSplitter, editing]);
        var middle = _projectGrid;

        var grid = new Grid { RowDefinitions = new RowDefinitions("Auto,*,Auto") };
        var menu = _menu = Menu();
        FillRecent();
        AddHandler(KeyDownEvent, DevpacKey, RoutingStrategies.Tunnel);
        AddHandler(TextInputEvent, (_, e) => { if (_swallowText) e.Handled = true; }, RoutingStrategies.Tunnel);
        var top = Toolbar(menu);
        Grid.SetRow(top, 0);
        Grid.SetRow(middle, 1);
        Grid.SetRow(status, 2);
        grid.Children.AddRange([top, middle, status]);
        return grid;
    }

    private readonly GridSplitter _projectSplitter = new() { ResizeDirection = GridResizeDirection.Columns };

    // ── The outline beside the code ──

    private readonly OutlinePanel _outline = new();
    private readonly Grid _outlineGrid = new();
    private readonly GridSplitter _outlineSplitter = new() { ResizeDirection = GridResizeDirection.Columns };
    private MenuItem? _outlineItem;

    /// <summary>View → Outline (Cmd+7): the outline beside the code shown, its filter to type in, or hidden.</summary>
    private void ToggleOutline()
    {
        var show = !_outline.IsVisible;
        ShowOutline(show);
        if (show) Dispatcher.UIThread.Post(_outline.FocusFilter);
        else Active?.Editor.TextArea.Focus();
    }

    private void ShowOutline(bool show)
    {
        if (!show && _outline.IsVisible && _outlineGrid.ColumnDefinitions[2].ActualWidth > 0)
            _settings.OutlineWidth = _outlineGrid.ColumnDefinitions[2].ActualWidth;
        _outline.IsVisible = show;
        _outlineSplitter.IsVisible = show;
        _outlineGrid.ColumnDefinitions[1].Width = new GridLength(show ? 5 : 0);
        _outlineGrid.ColumnDefinitions[2].Width = new GridLength(show ? Math.Clamp(_settings.OutlineWidth, 120, 600) : 0);
        _settings.ShowOutline = show;
        if (_outlineItem is { } item)
        {
            item.IsChecked = show;
            if (Mac) SyncNative(item);
        }
        _outline.Refresh();
    }

    // A splitter drawn as a line of the theme's border colour across its middle (the rest of it still takes the pointer)
    private static IBrush SplitterLine(Color colour, bool across) => new LinearGradientBrush
    {
        StartPoint = new RelativePoint(0, 0, RelativeUnit.Relative),
        EndPoint = across ? new RelativePoint(0, 1, RelativeUnit.Relative) : new RelativePoint(1, 0, RelativeUnit.Relative),
        GradientStops =
        {
            new GradientStop(Colors.Transparent, 0), new GradientStop(Colors.Transparent, 0.4),
            new GradientStop(colour, 0.4), new GradientStop(colour, 0.6),
            new GradientStop(Colors.Transparent, 0.6), new GradientStop(Colors.Transparent, 1),
        },
    };

    // ── Status ───────────────────────────────────────────────────────

    // Text: the program's output; Dim: the editor's word; Hit: a place found; Pass and Fail: a test's
    private enum Msg { Text, Dim, Error, Ok, Warning, Hit, Pass, Fail }

    /// <summary>A message at the end of the list (MessageList): its icon and colour its kind's; test: one of the
    /// tests', for the Tests filter.</summary>
    private MessageRow AddMessage(string text, Msg kind, bool scroll = true, bool test = false) =>
        _messages.Add(text, kind switch
        {
            Msg.Text => MessageKind.Output,
            Msg.Error => MessageKind.Error,
            Msg.Ok => MessageKind.Ok,
            Msg.Warning => MessageKind.Warning,
            Msg.Hit => MessageKind.Hit,
            Msg.Pass => MessageKind.Pass,
            Msg.Fail => MessageKind.Fail,
            _ => MessageKind.Info,
        }, test, scroll);

    private void UpdateTitle(EditorDocument? doc = null)
    {
        foreach (var d in doc is null ? _docs : [doc])
        {
            d.Title.Text = d.Name + (d.Dirty ? " •" : "");
            ToolTip.SetTip(d.Tab, d.Path ?? "Not saved yet");
        }
        Title = Active is { } a ? $"{a.Name} – Nova 68" : "Nova 68";
    }

    private void UpdatePosition()
    {
        if (Active is not { } doc)
        {
            _position.Text = "";
            return;
        }
        var caret = doc.Editor.TextArea.Caret;
        var error = _lastErrors.FirstOrDefault(e => e.File == doc.Path && e.Line == caret.Line);
        var ed = doc.Editor;
        if (ed.SelectionLength > 0 && doc.Assembled is { } program && doc.AssembledVersion == doc.Version && doc.AssembledPath is { } path)
        {
            // the cycles of the lines chosen (a selection to a line's start leaves that line out)
            var first = ed.Document.GetLineByOffset(ed.SelectionStart);
            var last = ed.Document.GetLineByOffset(ed.SelectionStart + ed.SelectionLength);
            if (last.LineNumber > first.LineNumber && ed.SelectionStart + ed.SelectionLength == last.Offset) last = last.PreviousLine;
            var count = Cycles.OfLines(program, path, first.LineNumber, last.LineNumber,
                n => doc.Basic || n < 1 || n > ed.Document.LineCount ? null : ed.Document.GetText(ed.Document.GetLineByNumber(n)));
            if (count is not null)
            {
                _position.Text = Cycles.Say(count, last.LineNumber - first.LineNumber + 1) + (doc.Basic ? "; the routines Basic calls not counted" : "");
                _position.Foreground = Palette.Brush(Palette.StatusText);
                return;
            }
        }
        if (doc.Notes.TryGetValue(caret.Line, out var note))
        {
            _position.Text = $"Line {caret.Line}: {note.Text}" + (!note.Error && note.Text.StartsWith("rmac reads", StringComparison.Ordinal) ? " (Edit → Add rmac's Brackets)" : "");
            _position.Foreground = Palette.Brush(Palette.Readable(Palette.StatusBg, note.Error ? Palette.Error : Palette.Highlight, Colors.White));
            return;
        }
        _position.Text = error is not null ? $"Line {caret.Line}: {error.Message}" : $"Line {caret.Line}, column {caret.Column}";
        _position.Foreground = Palette.Brush(error is not null ? Palette.Readable(Palette.StatusBg, Palette.Error, Colors.White) : Palette.StatusText);
    }

    private void UpdateState()
    {
        var mod = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";
        _stateHint.Text = !_machine.IsRunning ? $"F5 run · F7 assemble · F9 breakpoint · {mod}+T tests"
            : _paused ? "F5 continue · F11 step · F10 over · F8 frame · Shift+F11 back"
            : "F6 pause · Shift+F5 stop";
        _statePill.IsVisible = _machine.IsRunning;
        _state.Text = _paused ? "❚❚ Paused" : "● Running";
        _statePill.Background = Palette.Brush(Color.Parse(_paused ? "#E8A33D" : "#2E9E44"));
        _state.Foreground = Palette.Brush(_paused ? Color.Parse("#1A1200") : Colors.White);
        UpdateToolbar();
    }
}
