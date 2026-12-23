using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.Document;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>An open file: its tab, its editor and its error markers.</summary>
public sealed class EditorDocument
{
    public string? Path;
    public required TextEditor Editor;
    public required TabItem Tab;
    public required TextBlock Title;
    public readonly ErrorMarkers Errors = new();
    public readonly ErrorMarkers Warnings = new(warning: true);
    public readonly ExecutionMarker Execution = new();
    public readonly ProfileHeat Heat = new();
    public readonly CoverageMarks Coverage = new();
    public required Breakpoints Breakpoints;
    public required BreakpointMargin Margin;
    public required LineNumbers Numbers;
    public required Button Close;
    public bool Dirty;
    public TextFormat Format = TextFormat.Usual;        // its file's characters and line ends …
    public FileStamp? Stamp;                            // … and the file as it was, read or written
    public int Untitled;
    public bool Basic;
    public CodeAssist? Assist;
    public int Version;                                 // (each change: a check started before it is stale)
    public Dictionary<int, (string Text, bool Error)> Notes = [];   // the check's, by line
    public AssemblyResult? Assembled;                   // … the program it made (Version: as of which change),
    public int AssembledVersion = -1;                   // for the cycles of the lines chosen
    public string? AssembledPath;
    public DispatcherTimer? Checking;

    public string Name => Path is null ? $"untitled{(Untitled > 1 ? Untitled.ToString() : "")}.{(Basic ? "bas" : "s")}" : System.IO.Path.GetFileName(Path);
}

/// <summary>
/// The editor: files in tabs, the assembler's messages below, and the machine started
/// in its own window with F5.
/// </summary>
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

    // ── The toolbar ──────────────────────────────────────────────────

    private readonly Border _toolbar = new() { BorderThickness = new Thickness(0, 0, 0, 1) };
    private readonly List<Button> _toolButtons = [];
    private readonly List<Border> _gaps = [];
    private Button _runButton = null!, _stopButton = null!, _pauseButton = null!;
    private Button[] _stepButtons = [];
    private readonly TextBlock _runText = new() { Text = "Run", FontSize = 12.5, FontWeight = FontWeight.SemiBold, VerticalAlignment = VerticalAlignment.Center };
    private Control _runIcon = null!;
    private StackPanel _debugGroup = null!;

    /// <summary>
    /// The bar at the top: the menus, then the usual things as icons (files; Run in the theme's accent, building,
    /// the tests, stopping; the debugger's steps, shown while the machine runs), the tools at its right end.
    /// </summary>
    private Control Toolbar(Menu menu)
    {
        Button Tool(string icon, string tip, Action click)
        {
            var b = new Button { Content = Icons.Make(icon, Brushes.Gray) };
            b.Classes.Add("tool");
            ToolTip.SetTip(b, tip);
            b.Click += (_, _) => click();
            _toolButtons.Add(b);
            return b;
        }
        Border Gap()
        {
            var gap = new Border { Width = 1, Height = 18, Margin = new Thickness(7, 0), VerticalAlignment = VerticalAlignment.Center };
            _gaps.Add(gap);
            return gap;
        }
        var mod = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";
        _runIcon = Icons.Make("run", null, 13);
        _runButton = new Button
        {
            Content = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, Children = { _runIcon, _runText } },
        };
        _runButton.Classes.Add("primary");
        ToolTip.SetTip(_runButton, "Save, build and run (F5); continue when paused");
        _runButton.Click += (_, _) => RunOrContinue();
        _stopButton = Tool("stop", "Stop the machine (Shift+F5)", StopMachine);
        _pauseButton = Tool("pause", "Pause the program (F6)", () => DebugCommand("pause"));
        _stepButtons =
        [
            Tool("step", "Step: one instruction, in Basic one line (F11)", () => DebugCommand("step")),
            Tool("over", "Step over a call (F10)", () => DebugCommand("stepOver")),
            Tool("frame", "Run one frame (F8)", () => DebugCommand("stepFrame")),
            Tool("back", "Step back: the machine as it was before the last instruction (Shift+F11)", () => DebugCommand("stepBack")),
        ];
        _debugGroup = new StackPanel
        {
            Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center,
            Children = { Gap(), _pauseButton, _stepButtons[0], _stepButtons[1], _stepButtons[2], _stepButtons[3],
                Tool("break", "A breakpoint on the line, or away (F9)", ToggleBreakpoint) },
        };
        var left = new StackPanel
        {
            Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center,
            Children =
            {
                Tool("new", $"A new file ({mod}+N)", NewFile),
                Tool("open", $"Open a file ({mod}+O)", () => _ = OpenDialog()),
                Tool("folder", $"Open a project folder (Shift+{mod}+O)", () => _ = OpenFolderDialog()),
                Tool("save", $"Save ({mod}+S)", () => _ = SaveAndTest(Active)),
                Gap(),
                _runButton,
                Tool("build", "Assemble or compile, without running (F7)", () => _ = Build(run: false)),
                Tool("tests", $"Run the tests of the program's routines ({mod}+T)", () => _ = RunTests()),
                _stopButton,
                _debugGroup,
            },
        };
        var right = new StackPanel
        {
            Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 6, 0),
            Children =
            {
                Tool("sprites", $"The sprite editor (Shift+{mod}+E)", ShowSpriteEditor),
                Tool("maps", $"The map editor (Shift+{mod}+M)", ShowMapEditor),
                Tool("fonts", "The font editor: a font of your own for TEXT and PRINT", ShowFontEditor),
                Tool("palette", $"The machine's sprites and palette, live (Shift+{mod}+P)", ShowVideoWindow),
                Tool("tracker", $"The tracker: songs with the synth's 32 voices, played by the ROM (Shift+{mod}+K)", () => ShowTracker()),
                Tool("sound", $"Sound effects: coins, lasers, explosions …, a bank of them for TRACK SFX (Shift+{mod}+J)", ShowSoundEffects),
                Tool("profiler", $"The profiler: where the program spends its frame (Shift+{mod}+R)", ShowProfiler),
            },
        };
        if (!Mac) left.Children.InsertRange(0, [menu, Gap()]);   // (a Mac's menus are in its menu bar)
        DockPanel.SetDock(right, Dock.Right);
        DockPanel.SetDock(left, Dock.Left);
        var bar = new DockPanel { Height = 40, Margin = new Thickness(4, 0, 0, 0), Children = { right, left } };
        if (Mac) bar.Children.Add(_barTitle);           // (the file's name, where the title bar had it)
        _barContent = bar;
        _toolbar.Child = bar;
        return _toolbar;
    }

    /// <summary>The toolbar's buttons that fit the machine's state: the debugger's while it runs.</summary>
    private void UpdateToolbar()
    {
        if (_runButton is null) return;
        var running = _machine.IsRunning;
        var debugging = running && _session is { Connected: true };
        _runText.Text = debugging && _paused ? "Continue" : "Run";
        _stopButton.IsEnabled = running;
        _debugGroup.IsVisible = debugging;
        _pauseButton.IsEnabled = debugging && !_paused;
        foreach (var b in _stepButtons) b.IsEnabled = debugging && _paused;
    }

    // (bind false: its keys only shown, the editor's own key handler taking them before the text does)
    private MenuItem Item(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None, bool bind = true)
    {
        var item = new MenuItem { Header = header, Command = new Command(run) };
        if (key != Key.None)
        {
            var gesture = new KeyGesture(key, mods);
            item.InputGesture = gesture;
            if (bind && (!Mac || WindowsKey(key))) KeyBindings.Add(new KeyBinding { Gesture = gesture, Command = item.Command });   // (a Mac's menu bar has it)
        }
        return item;
    }

    // ── Open Recent ──────────────────────────────────────────────────

    private readonly MenuItem _recent = new() { Header = "Open _Recent" };
    private const int RecentMax = 12;

    // The file or folder at the top of its list (once), the menu made again, kept
    private void Remember(List<string> list, string path)
    {
        list.Remove(path);
        list.Insert(0, path);
        if (list.Count > RecentMax) list.RemoveRange(RecentMax, list.Count - RecentMax);
        FillRecent();
        _settings.SaveKeepingTheTrackers();
    }

    // File → Open Recent: the files opened last, the project folders, and Clear Recent
    private void FillRecent()
    {
        static string Plain(string s) => s.Replace("_", "__");   // (a menu's _ marks its key)
        string Where(string path) => System.IO.Path.GetFileName(System.IO.Path.GetDirectoryName(path)) ?? "";
        _recent.Items.Clear();
        foreach (var file in _settings.RecentFiles)
        {
            var f = file;
            _recent.Items.Add(new MenuItem
            {
                Header = Plain($"{System.IO.Path.GetFileName(f)}   ({Where(f)})"),
                Command = new Command(() => OpenRecentFile(f)),
            });
        }
        if (_settings.RecentFiles.Count > 0 && _settings.RecentFolders.Count > 0) _recent.Items.Add(new Separator());
        foreach (var folder in _settings.RecentFolders)
        {
            var d = folder;
            _recent.Items.Add(new MenuItem
            {
                Header = Plain($"{System.IO.Path.GetFileName(d.TrimEnd('/', '\\'))}/   ({Where(d.TrimEnd('/', '\\'))}), as the project"),
                Command = new Command(() => OpenRecentFolder(d)),
            });
        }
        if (_recent.Items.Count > 0)
        {
            _recent.Items.Add(new Separator());
            _recent.Items.Add(new MenuItem
            {
                Header = "_Clear Recent",
                Command = new Command(() =>
                {
                    _settings.RecentFiles.Clear();
                    _settings.RecentFolders.Clear();
                    FillRecent();
                    _settings.SaveKeepingTheTrackers();
                }),
            });
        }
        _recent.IsEnabled = _recent.Items.Count > 0;
        if (Mac) SyncNative(_recent);
        if (_startTab is not null) _start.Refresh();
    }

    private void OpenRecentFile(string file)
    {
        if (File.Exists(file)) Open(file);
        else Gone(_settings.RecentFiles, file);
    }

    private void OpenRecentFolder(string folder)
    {
        if (Directory.Exists(folder)) ShowFolder(folder);
        else Gone(_settings.RecentFolders, folder);
    }

    // ── The start page ───────────────────────────────────────────────

    private readonly StartPage _start;
    private TabItem? _startTab;
    private Button? _startClose;

    /// <summary>The start page, in a tab of its own (the first): shown when no file is open, and by Help → Start
    /// Page. A file opened or made takes its place.</summary>
    private void ShowStart()
    {
        if (_startTab is null)
        {
            _start.NextTip();
            var close = _startClose = new Button { Content = Icons.Make("close", null, 12) };
            close.Classes.Add("tabclose");
            close.Click += (_, _) => CloseStart();
            var home = Icons.Make("home", null, 14);
            home.Margin = new Thickness(0, 0, 7, 0);
            _startTab = new TabItem
            {
                Header = new StackPanel
                {
                    Orientation = Orientation.Horizontal,
                    Children = { home, new TextBlock { Text = "Start", VerticalAlignment = VerticalAlignment.Center, FontSize = 13 }, close },
                },
                Content = _start.View,
            };
            _tabs.Items.Insert(0, _startTab);
        }
        _start.Refresh();
        _startClose!.IsVisible = _docs.Count > 0;      // (alone, it stays)
        _tabs.SelectedItem = _startTab;
    }

    private void CloseStart()
    {
        if (_startTab is null || _docs.Count == 0) return;
        _tabs.Items.Remove(_startTab);
        _startTab = null;
    }

    // File → Close Tab: the file's, or the start page's
    private void CloseTab()
    {
        if (_startTab is not null && _tabs.SelectedItem == _startTab) CloseStart();
        else _ = CloseDoc(Active);
    }

    private void Gone(List<string> list, string path)
    {
        AddMessage($"{path} is not there any more: taken out of Open Recent.", Msg.Dim);
        list.Remove(path);
        FillRecent();
        _settings.SaveKeepingTheTrackers();
    }

    // ── Lines moved and duplicated (LineEdits) ───────────────────────

    private bool InText() => Active?.Editor.TextArea.IsKeyboardFocusWithin == true;

    private void MoveLines(int direction)
    {
        if (Active?.Editor is not { } ed) return;
        if (LineEdits.Move(ed.Document, ed.SelectionStart, ed.SelectionLength, direction) is not var (start, length)) return;
        if (length > 0) ed.Select(start, length);
        else ed.CaretOffset = start;
        ed.TextArea.Caret.BringCaretToView();
    }

    private void DuplicateLines()
    {
        if (Active?.Editor is not { } ed) return;
        var (start, length) = LineEdits.Duplicate(ed.Document, ed.SelectionStart, ed.SelectionLength);
        if (length > 0) ed.Select(start, length);
        else ed.CaretOffset = start;
        ed.TextArea.Caret.BringCaretToView();
    }

    private Menu Menu()
    {
        var examples = new MenuItem { Header = "Open _Example" };
        foreach (var (group, files) in FindExamples())
        {
            var sub = new MenuItem { Header = group };
            foreach (var file in files)
            {
                var f = file;
                sub.Items.Add(Item(System.IO.Path.GetFileName(f), () => Open(f)));
            }
            examples.Items.Add(sub);
        }
        examples.IsEnabled = examples.Items.Count > 0;

        var shift = _cmd | KeyModifiers.Shift;
        // Also Cmd/Ctrl+R and Cmd/Ctrl+B, for keyboards where F5 and F7 need fn
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.R, _cmd), Command = new Command(RunOrContinue) });
        // Debugging without function keys: Cmd/Ctrl+. pause, Cmd/Ctrl+' step, Cmd/Ctrl+; step over
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.OemPeriod, _cmd), Command = new Command(() => DebugCommand("pause")) });
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.OemQuotes, _cmd), Command = new Command(() => DebugCommand("step")) });
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.OemQuotes, shift), Command = new Command(() => DebugCommand("stepBack")) });
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.OemSemicolon, _cmd), Command = new Command(() => DebugCommand("stepOver")) });
        KeyBindings.Add(new KeyBinding { Gesture = new KeyGesture(Key.B, _cmd), Command = new Command(() => _ = Build(run: false)) });
        var menu = new Menu
        {
            Items =
            {
                new MenuItem
                {
                    Header = "_File",
                    Items =
                    {
                        // (as the start page has them)
                        Item("New _Assembler Program", NewFile, Key.N, _cmd),
                        Item("New _Basic Program", NewBasicFile, Key.N, _cmd | KeyModifiers.Shift),
                        Item("New Assembler A_pp…", () => _ = NewApp(basic: false)),
                        Item("New Basic App…", () => _ = NewApp(basic: true)),
                        Item("New Assembler _Game…", () => _ = NewGame(basic: false)),
                        Item("New Basic Game…", () => _ = NewGame(basic: true)),
                        new Separator(),
                        Item("_Open File…", () => _ = OpenDialog(), Key.O, _cmd),
                        Item("Open _Folder…", () => _ = OpenFolderDialog(), Key.O, _cmd | KeyModifiers.Shift),
                        _recent,
                        examples,
                        Item("Close F_older", CloseFolder),
                        new Separator(),
                        Item("_Export as App…", () => _ = ExportApp()),
                        Item("Share as a _Link…", () => _ = ShareAsLink()),
                        new Separator(),
                        Item("_Save", () => _ = SaveAndTest(Active), Key.S, _cmd),
                        Item("Save _As…", () => _ = SaveAndTest(Active, asked: true), Key.S, shift),
                        Item("Save A_ll", () => _ = SaveAllAndTest()),
                        new Separator(),
                        Item("_Close Tab", CloseTab, Key.W, _cmd),
                        Item("_Quit", Close, Key.Q, _cmd),
                    },
                },
                new MenuItem
                {
                    Header = "_Edit",
                    Items =
                    {
                        Item("_Undo", Undo, Key.Z, _cmd),
                        Item("_Redo", Redo, Key.Z, shift),
                        new Separator(),
                        Item("_Comment Lines", ToggleComment, Key.Oem2, _cmd),
                        Item("Move Line _Up", () => MoveLines(-1), Key.Up, KeyModifiers.Alt, bind: false),
                        Item("Move Line Do_wn", () => MoveLines(1), Key.Down, KeyModifiers.Alt, bind: false),
                        Item("_Duplicate", DuplicateLines, Key.D, _cmd, bind: false),
                        new Separator(),
                        Item("_Find…", () => Find(false), Key.F, _cmd),
                        Item("_Replace…", () => Find(true), OperatingSystem.IsMacOS() ? Key.F : Key.H, OperatingSystem.IsMacOS() ? _cmd | KeyModifiers.Alt : _cmd),
                        Item("Find in F_iles…", () => _ = FindInFilesDialog(), Key.F, _cmd | KeyModifiers.Shift),
                        Item("Find _Next", () => Active?.Editor.SearchPanel.FindNext(1), Key.G, _cmd),
                        Item("_Go to Line…", () => _ = GoToLineDialog(), Key.L, _cmd),
                        Item("Go to _Definition", GoToDefinition, Key.F12),
                        Item("Go to La_bel…", () => _ = GoToLabelDialog(), Key.L, _cmd | KeyModifiers.Shift),
                        Item("Go Bac_k", GoBack, Key.OemOpenBrackets, _cmd),
                        Item("Find All Re_ferences", FindReferences, Key.F12, KeyModifiers.Shift),
                        Item("Re_name…", () => _ = RenameDialog(), Key.F2),
                        Item("Add rmac's Br_ackets", AddRmacBrackets),
                        Item("A_lign Columns", AlignColumns, Key.L, _cmd | KeyModifiers.Alt),
                        new Separator(),
                        Item("_Bigger Text", () => Zoom(1), Key.OemPlus, _cmd),
                        Item("S_maller Text", () => Zoom(-1), Key.OemMinus, _cmd),
                    },
                },
                new MenuItem
                {
                    Header = "_View",
                    Items = { OutlineItem(), new Separator(), ThemeMenu(), new Separator(), Item("_CRT Settings…", ShowCrtSettings) },
                },
                new MenuItem
                {
                    Header = "_Graphics",
                    Items =
                    {
                        Item("_Sprite Editor…", ShowSpriteEditor, Key.E, _cmd | KeyModifiers.Shift),
                        Item("_Map Editor…", ShowMapEditor, Key.M, _cmd | KeyModifiers.Shift),
                        Item("F_ont Editor…", ShowFontEditor),
                        Item("_Form Designer…", () => ShowFormDesigner(null)),
                    },
                },
                new MenuItem
                {
                    Header = "_Music",
                    Items =
                    {
                        Item("_Tracker…", () => ShowTracker(), Key.K, _cmd | KeyModifiers.Shift),
                        Item("_Sound Effects…", ShowSoundEffects, Key.J, _cmd | KeyModifiers.Shift),
                    },
                },
                new MenuItem
                {
                    Header = "_Build",
                    Items =
                    {
                        Item("_Run / Continue", RunOrContinue, Key.F5),
                        Item("_Assemble", () => _ = Build(run: false), Key.F7),
                        Item("_Stop the Machine", StopMachine, Key.F5, KeyModifiers.Shift),
                        new Separator(),
                        Item("Run _Tests", () => _ = RunTests(), Key.T, _cmd),
                        Item("_Debug the Test", () => _ = DebugTest(), Key.T, _cmd | KeyModifiers.Shift),
                        TestsOnSaveItem(),
                        CoverageItem(),
                        new Separator(),
                        Item("Start the Machine (_NovaOS)", StartBareMachine),
                    },
                },
                new MenuItem
                {
                    Header = "_Debug",
                    Items =
                    {
                        Item("_Pause", () => DebugCommand("pause"), Key.F6),
                        Item("_Step", () => DebugCommand("step"), Key.F11),
                        Item("Step _Over", () => DebugCommand("stepOver"), Key.F10),
                        Item("Step a _Frame", () => DebugCommand("stepFrame"), Key.F8),
                        Item("Step Bac_k", () => DebugCommand("stepBack"), Key.F11, KeyModifiers.Shift),
                        Item("Step Back a Fra_me", () => DebugCommand("stepBackFrame"), Key.F8, KeyModifiers.Shift),
                        new Separator(),
                        Item("Sa_ve the Machine's State", () => DebugCommand("saveState")),
                        Item("_Load the Machine's State", () => DebugCommand("loadState")),
                        new Separator(),
                        Item("Sprites and _Palette…", ShowVideoWindow, Key.P, _cmd | KeyModifiers.Shift),
                        Item("P_rofiler…", ShowProfiler, Key.R, _cmd | KeyModifiers.Shift),
                        new Separator(),
                        Item("Toggle _Breakpoint", ToggleBreakpoint, Key.F9),
                        Item("_Watch Writes To…", () => _ = WatchDialog(), Key.F9, KeyModifiers.Shift),
                        Item("Clear Watc_h", () => SetWatch(null, 0, 0)),
                        Item("Stop Whe_n…", () => _ = StopWhenDialog(), Key.F9, KeyModifiers.Alt),
                        Item("Stop When: Ne_ver", () => SetStopWhen(null, _stopWhenEverywhere)),
                        Item("_Clear All Breakpoints", ClearBreakpoints),
                    },
                },
                new MenuItem
                {
                    Header = "_Help",
                    Items =
                    {
                        Item("_Start Page", ShowStart),
                        Item("Help on the _Word", () => _ = HelpOnWord(), Key.F1),
                        Item("The _Manual (PDF)", () => _ = OpenManual()),
                        Item("The Manual _Online", () => _ = OpenUrl(GitHub + "/tree/main/docs/manual")),
                        Item("_Keyboard Shortcuts", () => _ = ShowShortcuts()),
                        new Separator(),
                        Item("Nova 68 on _GitHub", () => _ = OpenUrl(GitHub)),
                        Item("_Releases (a New Version?)", () => _ = OpenUrl(GitHub + "/releases")),
                        Item("Report a _Problem…", () => _ = OpenUrl(GitHub + "/issues/new")),
                        new Separator(),
                        Item("_About Nova 68", () => _ = ShowAbout()),
                    },
                },
            },
        };
        if (Mac)
        {
            // Quit and About Nova 68 are in the application's menu (its first, named as it)
            var file = (MenuItem)menu.Items[0]!;
            file.Items.RemoveAt(file.Items.Count - 1);
            var help = (MenuItem)menu.Items[^1]!;
            help.Items.RemoveAt(help.Items.Count - 1);
            help.Items.RemoveAt(help.Items.Count - 1);
        }
        return menu;
    }

    // ── Help ─────────────────────────────────────────────────────────

    private const string GitHub = "https://github.com/MrSkutt/Nova68";

    private async Task OpenUrl(string url)
    {
        if (!await Launcher.LaunchUriAsync(new Uri(url))) AddMessage($"Cannot open {url}", Msg.Error);
    }

    /// <summary>The manual's PDF beside Nova 68 (in docs, in a folder above it), else the latest on the web page.</summary>
    private async Task OpenManual()
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
        {
            var pdf = new FileInfo(System.IO.Path.Combine(dir.FullName, "docs", "Nova 68 - Manual.pdf"));
            if (pdf.Exists && await Launcher.LaunchFileInfoAsync(pdf)) return;
        }
        await OpenUrl("https://mrskutt.github.io/Nova68/manual.pdf");
    }

    /// <summary>F1: what the word at the caret is, as the box when hovering shows it.</summary>
    private async Task HelpOnWord()
    {
        if (Active?.Assist is not { } assist) return;
        var (help, word) = assist.HelpAtCaret();
        string message;
        if (help is null)
            message = word.Length == 0 ? "Put the caret on a word to see what it is."
                : $"Nothing is known about {word}. The manual describes the instructions, the hardware and Basic.";
        else
            message = string.Join("\n\n", new[] { help.Syntax, help.Text, help.Cycles is { } c ? $"68040: {c} cycles, as Nova 68 counts them" : "" }
                .Where(s => s.Length > 0));
        if (await Dialogs.Ask(this, help?.Name ?? "Help", message, "Close", "The Manual") == 1) await OpenManual();
    }

    private async Task ShowShortcuts()
    {
        var cmd = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";
        var keys = $"""
            In the editor
              F5 ({cmd}+R)        build and run; continue when stopped
              Shift+F5           stop the machine
              F7 ({cmd}+B)        only build
              {cmd}+T             run the tests of the routines
              {cmd}+Shift+T       follow the test at the caret in the debugger
              F1                 help on the word at the caret
              {cmd}+F / {cmd}+G     find / find the next
              {cmd}+Shift+F       find in all the project's files
              {cmd}+/             comment lines out, or in again
              {cmd}+Alt+L         align the columns, as Devpac
              Alt+Up / Alt+Down  move the lines up / down
              {cmd}+D             duplicate the line or the selection
              {cmd}+L             go to a line
              {cmd}+Shift+L       go to a label (letters choose)
              {cmd}+7             the outline beside the code: show (its filter) / hide
              {cmd}+click, F12     where the name is made
              {cmd}+[             back from there
              Shift+F12          where the name is used
              F2                 rename it, everywhere it is used
              {cmd}+Shift+N       a new Basic program

            NovaOS's editor's keys (Devpac's) too
              Alt+S              save (Shift: save as)
              Alt+A / Alt+X      build / build and run
              Alt+F              find
              Alt+N              the next (Shift: the one before)
              Alt+G              go to a line
              Alt+T / Alt+B      the top / the end{(OperatingSystem.IsMacOS() ? "\n  Ctrl+Y             take the line out" : "")}

            Debugging
              F9                 a breakpoint on the line
              Shift+F9           watch writes to an address
              Alt+F9             stop when a condition holds, a value changes
              F6                 pause
              F11 / F10          step / step over a call
              F8                 run one frame
              Shift+F11 / F8     step back an instruction / a frame
              {cmd}+Shift+P       the sprites and the palette
              {cmd}+Shift+J       the sound effects

            In the machine's window
              F12                reset
              {cmd}+F, F11        full screen
              {cmd}+P             the scaling
              {cmd}+Q             quit
            """;
        var dialog = new Window
        {
            Title = "Keyboard Shortcuts", SizeToContent = SizeToContent.WidthAndHeight, CanResize = false,
            WindowStartupLocation = WindowStartupLocation.CenterOwner, Background = Palette.Brush(Palette.Panel),
            Content = new TextBlock { Text = keys, FontFamily = Palette.Mono, FontSize = 13, Margin = new Thickness(20), Foreground = Palette.Brush(Palette.PanelText) },
        };
        await dialog.ShowDialog(this);
    }

    private async Task ShowAbout()
    {
        var version = typeof(MainWindow).Assembly.GetName().Version?.ToString(3) ?? "";
        var text = $"""
            Nova 68 {version}

            A home computer that never existed: a 68040 with an FPU, a video chip with tile layers,
            sprites and a line list, a blitter, a 32-voice synth, and Nova 68 Basic.

            MIT licence. The 68040 is Musashi by Karl Stenerud (MIT), its FPU uses SoftFloat by
            John R. Hauser, and the text font is font8x8 (public domain). The sound and Basic come
            from AMOS Like Basic. The editor's code font is JetBrains Mono (SIL Open Font License).
            """;
        if (await Dialogs.Ask(this, "About Nova 68", text, "Close", "On GitHub") == 1) await OpenUrl(GitHub);
    }

    private MenuItem TestsOnSaveItem()
    {
        var item = Item("Run the Tests on Sa_ve", ToggleTestsOnSave);
        item.ToggleType = MenuItemToggleType.CheckBox;
        item.IsChecked = _settings.TestsOnSave;
        return _testsOnSaveItem = item;
    }

    private MenuItem CoverageItem()
    {
        var item = Item("Show the Tests' Co_verage", ToggleCoverage);
        item.ToggleType = MenuItemToggleType.CheckBox;
        item.IsChecked = _settings.ShowCoverage;
        return _coverageItem = item;
    }

    private MenuItem OutlineItem()
    {
        var item = Item("_Outline", ToggleOutline, Key.D7, _cmd);
        item.ToggleType = MenuItemToggleType.CheckBox;
        item.IsChecked = _settings.ShowOutline;
        return _outlineItem = item;
    }

    private MenuItem ThemeMenu()
    {
        var menu = new MenuItem { Header = "_Theme" };
        foreach (var theme in Themes.All)
        {
            var t = theme;
            var item = new MenuItem
            {
                Header = t.Name, ToggleType = MenuItemToggleType.Radio, GroupName = "theme",
                Command = new Command(() => ApplyTheme(t)),
            };
            _themeItems.Add(item);
            menu.Items.Add(item);
        }
        return menu;
    }

    /// <summary>Colours every part of the window with the theme, and remembers it.</summary>
    private void ApplyTheme(EditorTheme theme)
    {
        Palette.Apply(theme);
        _settings.Theme = theme.Name;
        foreach (var item in _themeItems)
        {
            item.IsChecked = (string?)item.Header == theme.Name;
            if (Mac) SyncNative(item);
        }

        var t = Palette.Theme;
        Background = Palette.Brush(t.WindowBg);
        var barText = Palette.Readable(t.MenuBg, t.MenuFg, t.EditorFg);
        _menu.Background = Brushes.Transparent;
        _menu.Foreground = Palette.Brush(barText);
        _toolbar.Background = Palette.Brush(t.MenuBg);
        _toolbar.BorderBrush = Palette.Brush(Palette.Border);
        foreach (var b in _toolButtons) Icons.Recolour((Control)b.Content!, Palette.Brush(barText));
        foreach (var g in _gaps) g.Background = Palette.Brush(Palette.Mix(t.MenuBg, barText, 0.25));
        _barTitle.Foreground = Palette.Brush(Palette.Mix(barText, t.MenuBg, 0.25));
        _tabs.Background = Palette.Brush(t.WindowBg);
        _splitter.Background = SplitterLine(Palette.Border, across: true);
        _projectSplitter.Background = SplitterLine(Palette.Border, across: false);
        _outlineSplitter.Background = SplitterLine(Palette.Border, across: false);
        _messages.ApplyTheme();
        _statusBar.Background = Palette.Brush(Palette.StatusBg);
        _stateHint.Foreground = Palette.Brush(Palette.Mix(Palette.StatusText, Palette.StatusBg, 0.3));
        ThemeTests();
        foreach (var d in _docs) ThemeDocument(d);
        if (_startTab is not null) _start.Refresh();
        _debug.ApplyTheme();
        UpdatePosition();
    }

    private void ThemeDocument(EditorDocument d)
    {
        var ed = d.Editor;
        ed.FontFamily = Palette.Mono;
        ed.Background = Palette.Brush(Palette.Background);
        ed.Foreground = Palette.Brush(Palette.Text);
        ed.LineNumbersForeground = Palette.Brush(Palette.Dim);
        ed.TextArea.TextView.CurrentLineBackground = Palette.Brush(Palette.CurrentLine);
        ed.TextArea.SelectionBrush = Palette.Brush(Palette.Selection);
        ed.TextArea.SelectionForeground = null;
        ed.TextArea.CaretBrush = Palette.Brush(Palette.Text);
        d.Numbers.Dim = Palette.Brush(Palette.Mix(Palette.Text, Palette.Background, 0.55));
        d.Numbers.Current = Palette.Brush(Palette.Text);
        d.Numbers.InvalidateVisual();
        ed.TextArea.TextView.Redraw();
        d.Margin.InvalidateVisual();
    }

    /// <summary>
    /// The examples that come with Nova 68, found next to the editor or in the source tree:
    /// HD/examples/asm/name/name.s and HD/examples/basic/*.bas, grouped by language.
    /// </summary>
    private static List<(string Group, List<string> Files)> FindExamples()
    {
        var dir = AppContext.BaseDirectory;
        while (dir is not null)
        {
            var ex = System.IO.Path.Combine(dir, "HD", "examples");
            if (Directory.Exists(ex))
            {
                var groups = new List<(string, List<string>)>();
                var asm = System.IO.Path.Combine(ex, "asm");
                if (Directory.Exists(asm))
                    groups.Add(("_Assembler", Directory.GetDirectories(asm).Order()
                        .Select(d => System.IO.Path.Combine(d, System.IO.Path.GetFileName(d) + ".s")).Where(File.Exists).ToList()));
                var basic = System.IO.Path.Combine(ex, "basic");
                if (Directory.Exists(basic))
                    groups.Add(("_Basic", Directory.GetFiles(basic, "*.bas", SearchOption.AllDirectories).Order().ToList()));
                return groups;
            }
            dir = System.IO.Path.GetDirectoryName(dir);
        }
        return [];
    }

    // ── Documents ────────────────────────────────────────────────────

    // (basic: a new file's language; a file's is its extension's)
    private EditorDocument AddDocument(string? path, string text, bool basic = false)
    {
        basic = path is null ? basic : IsBasic(path);
        var editor = new TextEditor
        {
            Document = new TextDocument(text),
            ShowLineNumbers = false,
            FontFamily = Palette.Mono,
            FontSize = _settings.FontSize,
            Background = Palette.Brush(Palette.Background),
            Foreground = Palette.Brush(Palette.Text),
            LineNumbersForeground = Palette.Brush(Palette.Dim),
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
            Padding = new Thickness(0, 4, 4, 2),
        };
        editor.Options.ConvertTabsToSpaces = false;    // a tab, as NovaOS's editor and Devpac write it
        editor.Options.IndentationSize = 8;
        editor.Options.HighlightCurrentLine = true;
        editor.Options.EnableHyperlinks = false;
        editor.Options.EnableEmailHyperlinks = false;
        editor.TextArea.TextView.CurrentLineBackground = Palette.Brush(Palette.CurrentLine);
        editor.TextArea.TextView.CurrentLineBorder = new Pen(Brushes.Transparent);
        editor.TextArea.SelectionBrush = Palette.Brush(Palette.Selection);
        editor.TextArea.TextView.LineTransformers.Add(new AsmColorizer(basic ? BasicSyntax.Tokenize : AsmSyntax.Tokenize));

        var title = new TextBlock { VerticalAlignment = VerticalAlignment.Center, FontSize = 13 };
        var close = new Button { Content = Icons.Make("close", null, 12) };
        close.Classes.Add("tabclose");
        var tab = new TabItem
        {
            Header = new StackPanel { Orientation = Orientation.Horizontal, Children = { title, close } },
            Content = editor,
        };
        var breakpoints = new Breakpoints(editor.Document);
        var margin = new BreakpointMargin(breakpoints);
        var numbers = new LineNumbers();
        editor.TextArea.LeftMargins.Insert(0, margin);
        editor.TextArea.LeftMargins.Insert(1, numbers);
        editor.TextArea.Caret.PositionChanged += (_, _) => numbers.CaretLine = editor.TextArea.Caret.Line;
        var doc = new EditorDocument { Path = path, Editor = editor, Tab = tab, Title = title, Close = close, Numbers = numbers, Breakpoints = breakpoints, Margin = margin, Basic = basic };
        doc.Assist = new CodeAssist(editor, () => doc.Basic)
        {
            ValueOf = name => _session is { Connected: true } && doc.Path is { } p && p == _runSource
                ? doc.Basic ? _debug.ValueOf(name) : LabelValue(name) : null,
        };
        breakpoints.Changed += SendBreakpoints;
        margin.ConditionAsked += line => _ = AskCondition(doc, line);
        editor.TextArea.AddHandler(PointerPressedEvent, (_, e) =>          // Cmd+click a name: where it is made
        {
            if ((e.KeyModifiers & _cmd) == 0 || !e.GetCurrentPoint(editor).Properties.IsLeftButtonPressed) return;
            if (editor.GetPositionFromPoint(e.GetPosition(editor)) is not { } at) return;
            e.Handled = true;
            GoToDefinition(doc, editor.Document.GetOffset(at.Location));
        }, Avalonia.Interactivity.RoutingStrategies.Tunnel);
        ThemeDocument(doc);
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Heat);
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Execution);
        editor.TextArea.TextView.LineTransformers.Add(doc.Coverage);       // (after the colours: it fades them)
        ShowCoverage(doc);
        if (path is null) doc.Untitled = ++_untitled;
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Errors);
        close.Click += (_, _) => _ = CloseDoc(doc);

        editor.TextChanged += (_, _) =>
        {
            if (!doc.Dirty)
            {
                doc.Dirty = true;
                UpdateTitle(doc);
            }
            if (doc.Errors.Has(editor.TextArea.Caret.Line))
            {
                doc.Errors.Set([]);
                editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            }
            doc.Version++;
            CheckSoon(doc);
            if (doc == Active) _outline.TextChanged();
        };
        editor.TextArea.Caret.PositionChanged += (_, _) =>
        {
            UpdatePosition();
            if (doc == Active) _outline.Follow(editor.TextArea.Caret.Line);
        };
        editor.TextArea.SelectionChanged += (_, _) => UpdatePosition();
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Warnings);

        if (_startTab is not null)                      // (a file takes the start page's place)
        {
            _tabs.Items.Remove(_startTab);
            _startTab = null;
        }
        _docs.Add(doc);
        _tabs.Items.Add(tab);
        _tabs.SelectedItem = tab;
        UpdateTitle(doc);
        CheckSoon(doc);
        return doc;
    }

    // ── Checked as it is typed ───────────────────────────────────────

    /// <summary>The file checked a moment after the typing stops: assembled (or compiled) in the
    /// background as it is, unsaved, its errors marked; its warnings too, the assembler's (moveq past
    /// 127) and Lint's (D0 read after a ROM call that changes it). The caret's line's in the status bar.</summary>
    private void CheckSoon(EditorDocument doc)
    {
        if (doc.Path is { } p && System.IO.Path.GetExtension(p).ToLowerInvariant() is not (".s" or ".bas")) return;
        doc.Checking ??= new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(800) };
        doc.Checking.Stop();
        doc.Checking.Tick -= OnCheck;
        doc.Checking.Tick += OnCheck;
        doc.Checking.Tag = doc;
        doc.Checking.Start();
    }

    private void OnCheck(object? sender, EventArgs e)
    {
        if (sender is not DispatcherTimer { Tag: EditorDocument doc } timer) return;
        timer.Stop();
        if (!_docs.Contains(doc)) return;
        var text = doc.Editor.Document.Text;
        var version = doc.Version;
        var basic = doc.Basic;
        var encoding = doc.Format.Encoding;
        var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, basic ? "untitled.bas" : "untitled.s"));
        _ = Task.Run(() =>
        {
            try
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Builder.SdkPath);
                var result = basic ? Nova68.Basic.BasicCompiler.CompileText(text, path, options).Assembly : M68kAssembler.AssembleText(text, path, options, encoding);
                var lint = basic ? [] : Lint.Check(text, name => CodeHelp.Sdk.TryGetValue(name, out var entry) && entry.Text.Contains('→'));
                Dispatcher.UIThread.Post(() => ShowCheck(doc, version, path, result, lint));
            }
            catch (Exception) { }                       // (a check that cannot be made: none shown)
        });
    }

    private void ShowCheck(EditorDocument doc, int version, string path, AssemblyResult result, List<Lint.Note> lint)
    {
        if (doc.Version != version || !_docs.Contains(doc)) return;
        bool Here(Diagnostic d) => d.Line > 0 && string.Equals(System.IO.Path.GetFullPath(d.File), path, StringComparison.Ordinal);
        var notes = new Dictionary<int, (string, bool)>();
        foreach (var w in result.Warnings.Where(Here)) notes[w.Line] = (w.Message, false);
        foreach (var n in lint) notes[n.Line] = (n.Message, false);
        foreach (var err in result.Errors.Where(Here)) notes[err.Line] = (err.Message, true);
        doc.Notes = notes;
        (doc.Assembled, doc.AssembledVersion, doc.AssembledPath) = (result, version, path);
        doc.Errors.Set(notes.Where(n => n.Value.Item2).Select(n => n.Key));
        doc.Warnings.Set(notes.Where(n => !n.Value.Item2).Select(n => n.Key));
        doc.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        if (doc == Active) UpdatePosition();
    }

    // New and New Basic Program: from the templates NovaOS's New uses (HD/system/templates)
    private void NewFile() => AddDocument(null, Template(AppTemplate.AssemblerProgram));

    private void NewBasicFile() => AddDocument(null, Template(AppTemplate.BasicProgram), basic: true);

    private string Template(string file)
    {
        if (AppTemplate.Read(file) is { } text) return text;
        AddMessage($"The templates are not there (HD/system/templates, beside Nova 68): {file} could not be read.", Msg.Dim);
        return "";
    }

    private static bool IsBasic(string? path) =>
        path is not null && System.IO.Path.GetExtension(path).Equals(".bas", StringComparison.OrdinalIgnoreCase);

    /// <summary>File → New Basic App / New Assembler App: an app to start from (AppTemplate, the templates
    /// NovaOS's New App uses), in a folder of its own: its name and where in one dialog (the folder where the
    /// last one was made, else the project's, else Documents), that folder shown as the project and its source
    /// opened; Run builds it and opens it in NovaOS.</summary>
    private Task NewApp(bool basic) => NewFolder("app", basic, Dialogs.NewApp, AppTemplate.Make,
        "Run builds it and opens it in NovaOS.");

    /// <summary>File → New Basic Game / New Assembler Game: a game to start from (AppTemplate.MakeGame, the templates
    /// NovaOS's New Game uses): a title screen, a ship to fly, stars to catch and rocks to keep away from, points,
    /// levels, sound, game over and the best score kept; in a folder of its own with its pictures, as New App's.</summary>
    private Task NewGame(bool basic) => NewFolder("game", basic, Dialogs.NewGame, AppTemplate.MakeGame,
        "Run builds it and plays it; its pictures are beside it, to draw your own.");

    // New App's and New Game's: the name and where asked for (the folder where the last one was made, else the
    // project's, else Documents), made from the templates, that folder shown as the project and its source opened
    private async Task NewFolder(string what, bool basic, Func<Window, bool, string, Task<(string Name, string Parent)?>> ask,
        Func<string, string, string, bool, string> make, string then)
    {
        try
        {
            if (AppTemplate.Find() is not { } templates)
            {
                AddMessage("The templates are not there: HD/system/templates, beside Nova 68.", Msg.Error);
                return;
            }
            var documents = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
            var start = _settings.AppsFolder is { } last && Directory.Exists(last) ? last
                : _project.Folder ?? (Directory.Exists(documents) ? documents : Environment.GetFolderPath(Environment.SpecialFolder.UserProfile));
            if (await ask(this, basic, start) is not var (name, parent)) return;
            var source = make(templates, parent, name, basic);
            _settings.AppsFolder = parent;
            _settings.SaveKeepingTheTrackers();
            ShowFolder(System.IO.Path.GetDirectoryName(source)!);
            Open(source);
            AddMessage($"{name}: a new {what}, in {System.IO.Path.GetDirectoryName(source)}. {then}", Msg.Ok);
        }
        catch (Exception e)                             // (said, never lost in the task nobody waits for)
        {
            AddMessage($"Cannot make the {what}: {e.Message}", Msg.Error);
        }
    }

    private void Open(string path)
    {
        path = System.IO.Path.GetFullPath(path);
        if (_docs.FirstOrDefault(d => d.Path == path) is { } open)
        {
            _tabs.SelectedItem = open.Tab;
            return;
        }
        try
        {
            var stamp = FileStamp.Of(path);
            var (text, format) = TextFile.Read(path);
            // Replace an untouched empty tab
            if (_docs is [{ Path: null, Dirty: false } only]) RemoveDoc(only);
            var doc = AddDocument(path, text);
            (doc.Format, doc.Stamp) = (format, stamp);
            Remember(_settings.RecentFiles, path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            AddMessage($"Cannot open {path}: {e.Message}", Msg.Error);
        }
    }

    private static readonly FilePickerFileType AsmFiles = new("Assembler and Basic") { Patterns = ["*.s", "*.i", "*.asm", "*.bas"] };
    private static readonly FilePickerFileType BasicFiles = new("Basic program") { Patterns = ["*.bas"] };
    private static readonly FilePickerFileType AssemblerFiles = new("Assembler source") { Patterns = ["*.s", "*.i", "*.asm"] };

    private async Task OpenDialog()
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open", AllowMultiple = true, FileTypeFilter = [AsmFiles, FilePickerFileTypes.All],
        });
        foreach (var f in files)
            if (f.TryGetLocalPath() is { } p) Open(p);
    }

    private async Task<bool> Save(EditorDocument? doc)
    {
        if (doc is null) return false;
        if (doc.Path is null) return await SaveAs(doc);
        if (!await CheckOutside([doc])) return false;       // (changed by another program: which is to be kept?)
        return await Write(doc, doc.Path);
    }

    // The document's text into the file; what is typed while it is written is still not saved
    private async Task<bool> Write(EditorDocument doc, string path)
    {
        try
        {
            var (text, format, version) = (doc.Editor.Document.Text, doc.Format, doc.Version);
            var (used, stamp) = await Task.Run(() => (TextFile.Write(path, text, format), FileStamp.Of(path)));
            if (!used.Encoding.Equals(format.Encoding))
                AddMessage($"{doc.Name} is written as UTF-8 now: it has characters that the old one (a byte each) has not.", Msg.Warning);
            (doc.Path, doc.Format, doc.Stamp) = (path, used, stamp);
            if (doc.Version == version) doc.Dirty = false;
            UpdateTitle(doc);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            AddMessage($"Cannot save {path}: {e.Message}", Msg.Error);
            return false;
        }
    }

    private async Task<bool> SaveAs(EditorDocument? doc)
    {
        if (doc is null) return false;
        var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
        {
            Title = "Save As", SuggestedFileName = doc.Name, DefaultExtension = doc.Basic ? "bas" : "s",
            FileTypeChoices = doc.Basic ? [BasicFiles, AssemblerFiles] : [AssemblerFiles, BasicFiles],
            SuggestedFileType = doc.Basic ? BasicFiles : AssemblerFiles,
        });
        if (chosen is not { } path) return false;
        if (Builder.AsTyped(path) is { } typed)
        {
            // program.bas.s: the panel's type added after the one typed; the name as it was typed (the panel
            // asked about replacing the other)
            if (File.Exists(typed) && await Dialogs.Ask(this, "Save As", $"{System.IO.Path.GetFileName(typed)} is there already. Replace it?", "Replace", "Cancel") != 0)
                return false;
            path = typed;
        }
        path = System.IO.Path.GetFullPath(path);
        if (_docs.FirstOrDefault(d => d != doc && d.Path == path) is { } other)
        {
            AddMessage($"{other.Name} is open in another tab: close it first, or choose another name.", Msg.Error);
            return false;
        }
        if (!await Write(doc, path)) return false;          // (its name is its new one when it is there)
        doc.Basic = IsBasic(path);
        Remember(_settings.RecentFiles, System.IO.Path.GetFullPath(path));
        if (doc.Editor.TextArea.TextView.LineTransformers.OfType<AsmColorizer>().FirstOrDefault() is { } colorizer)
        {
            colorizer.Tokenize = doc.Basic ? BasicSyntax.Tokenize : AsmSyntax.Tokenize;
            doc.Editor.TextArea.TextView.Redraw();
        }
        return true;
    }

    private async Task<bool> SaveAll()
    {
        if (!await CheckOutside(_docs)) return false;
        foreach (var d in _docs.Where(d => d.Dirty || d.Path is null).ToList())
        {
            _tabs.SelectedItem = d.Tab;
            if (!await Save(d)) return false;
        }
        return true;
    }

    private async Task<bool> CloseDoc(EditorDocument? doc)
    {
        if (doc is null) return false;
        if (doc.Dirty)
        {
            _tabs.SelectedItem = doc.Tab;
            var answer = await Dialogs.Ask(this, "Nova 68", $"Save the changes to {doc.Name}?", "Save", "Don't Save", "Cancel");
            if (answer == 0 && !await Save(doc)) return false;
            if (answer is 2 or -1) return false;
        }
        RemoveDoc(doc);
        if (_docs.Count == 0 && !_closing) ShowStart();
        return true;
    }

    private void RemoveDoc(EditorDocument doc)
    {
        _docs.Remove(doc);
        _tabs.Items.Remove(doc.Tab);
    }

    private async void OnClosing(object? sender, WindowClosingEventArgs e)
    {
        if (_closing) return;
        e.Cancel = true;
        _closing = true;
        foreach (var d in _docs.Where(d => d.Dirty).ToList())
        {
            if (!await CloseDoc(d))
            {
                _closing = false;
                return;
            }
        }
        _settings.OpenFiles = _docs.Where(d => d.Path is not null).Select(d => d.Path!).ToList();
        _settings.ActiveFile = Active?.Path;
        _settings.Width = Width;
        _settings.Height = Height;
        _settings.ProjectFolder = _project.Folder;
        if (_project.Folder is not null) _settings.ProjectWidth = _projectGrid.ColumnDefinitions[0].ActualWidth;
        if (_outline.IsVisible && _outlineGrid.ColumnDefinitions[2].ActualWidth > 0) _settings.OutlineWidth = _outlineGrid.ColumnDefinitions[2].ActualWidth;
        _settings.SaveKeepingTheTrackers();
        _machine.Dispose();
        Close();
    }

    // ── Editing ──────────────────────────────────────────────────────

    private bool _swallowText;   // a Devpac key was pressed: what Alt with it would type is not typed

    /// <summary>
    /// The keys of NovaOS's editor, which are Devpac's, beside the Mac's own: Alt+S saves (Shift: as),
    /// Alt+A assembles, Alt+X runs, Alt+F finds, Alt+N the next (Shift: the one before), Alt+G goes
    /// to a line, Alt+T and Alt+B to the top and the end; on a Mac, Ctrl+Y takes the line out.
    /// </summary>
    private void DevpacKey(object? sender, KeyEventArgs e)
    {
        const KeyModifiers alt = KeyModifiers.Alt, shiftAlt = KeyModifiers.Alt | KeyModifiers.Shift;
        var mods = e.KeyModifiers & (KeyModifiers.Alt | KeyModifiers.Shift | KeyModifiers.Control | KeyModifiers.Meta);
        Action? run = (mods, e.Key) switch
        {
            (alt, Key.S) => () => _ = SaveAndTest(Active),
            (shiftAlt, Key.S) => () => _ = SaveAndTest(Active, asked: true),
            (alt, Key.A) => () => _ = Build(run: false),
            (alt, Key.X) => RunOrContinue,
            (alt, Key.F) => () => Find(false),
            (alt, Key.N) => () => Active?.Editor.SearchPanel.FindNext(1),
            (shiftAlt, Key.N) => () => Active?.Editor.SearchPanel.FindPrevious(),
            (alt, Key.G) => () => _ = GoToLineDialog(),
            (alt, Key.T) => () => InEditor(EditingCommands.MoveToDocumentStart),
            (alt, Key.B) => () => InEditor(EditingCommands.MoveToDocumentEnd),
            (KeyModifiers.Control, Key.Y) when OperatingSystem.IsMacOS() => () => InEditor(AvaloniaEditCommands.DeleteLine),
            (alt, Key.Up) when InText() => () => MoveLines(-1),
            (alt, Key.Down) when InText() => () => MoveLines(1),
            _ when mods == _cmd && e.Key == Key.D && InText() => DuplicateLines,
            // Cmd+/ where / is not the key the menu knows (Key.Oem2): Shift+7 on a Swedish keyboard, and others
            _ when e.Key != Key.Oem2 && (mods & ~KeyModifiers.Shift) == _cmd
                && (e.KeySymbol == "/" || (mods == (_cmd | KeyModifiers.Shift) && e.Key == Key.D7)) => ToggleComment,
            _ => null,
        };
        _swallowText = run is not null;
        if (run is null) return;
        e.Handled = true;
        run();
    }

    private void InEditor(RoutedCommand command)
    {
        if (Active?.Editor.TextArea is { } area) command.Execute(null, area);
    }

    private void Find(bool replace)
    {
        if (Active?.Editor is not { } ed) return;
        var panel = ed.SearchPanel;
        panel.IsReplaceMode = replace;
        if (ed.SelectionLength > 0 && !ed.SelectedText.Contains('\n')) panel.SearchPattern = ed.SelectedText;
        panel.Open();
        panel.Reactivate();
    }

    // ── Going to where a name is made, and back ──────────────────────

    private readonly Stack<(string? Path, EditorDocument Doc, int Offset)> _wayBack = new();

    private void GoToDefinition()
    {
        if (Active is { } doc) GoToDefinition(doc, doc.Editor.CaretOffset);
    }

    /// <summary>Go to Definition (F12, Cmd+click): the name at <paramref name="offset"/>, where it is made
    /// in the text or a file it includes (Navigation); Go Back (Cmd+[) returns.</summary>
    private void GoToDefinition(EditorDocument doc, int offset)
    {
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, offset, doc.Basic) is not { } word) return;
        var line = doc.Editor.Document.GetLineByOffset(Math.Min(offset, text.Length)).LineNumber;
        if (Navigation.Definition(word, text, doc.Basic, line, doc.Path, [Builder.SdkPath]) is not { } place)
        {
            AddMessage($"{word}: not made in this file, nor in those it includes.", Msg.Dim);
            return;
        }
        _wayBack.Push((doc.Path, doc, doc.Editor.CaretOffset));
        if (place.Path is null)
        {
            GoTo(doc, place.Symbol.Line);
            return;
        }
        Open(place.Path);
        if (_docs.FirstOrDefault(d => d.Path == Path.GetFullPath(place.Path)) is { } there) GoTo(there, place.Symbol.Line);
    }

    private void GoBack()
    {
        while (_wayBack.TryPop(out var back))
        {
            var doc = _docs.Contains(back.Doc) ? back.Doc : back.Path is { } p ? _docs.FirstOrDefault(d => d.Path == p) : null;
            if (doc is null) continue;
            _tabs.SelectedItem = doc.Tab;
            doc.Editor.TextArea.Caret.Offset = Math.Min(back.Offset, doc.Editor.Document.TextLength);
            doc.Editor.TextArea.Caret.BringCaretToView();
            Dispatcher.UIThread.Post(() => doc.Editor.TextArea.Focus());
            return;
        }
    }

    /// <summary>Go to Label (Shift+Cmd+L): the file's labels, PROCs and constants, typed letters choosing among
    /// them; Return goes to the one chosen.</summary>
    private async Task GoToLabelDialog()
    {
        if (Active is not { } doc) return;
        var symbols = Navigation.Symbols(doc.Editor.Document.Text, doc.Basic).Where(s => s.Kind != "local").ToList();
        if (symbols.Count == 0)
        {
            AddMessage("This file makes no labels.", Msg.Dim);
            return;
        }
        var chosen = await Dialogs.Choose(this, "Go to Label", symbols.Select(s => (s.Name, s.Kind)).ToList());
        if (chosen is not { } i) return;
        _wayBack.Push((doc.Path, doc, doc.Editor.CaretOffset));
        GoTo(doc, symbols[i].Line);
    }

    private async Task GoToLineDialog()
    {
        if (Active is not { } doc) return;
        var text = await Dialogs.Prompt(this, "Go to Line", $"Line (1–{doc.Editor.Document.LineCount}):");
        if (int.TryParse(text, out var line)) GoTo(doc, line);
    }

    private static void GoTo(EditorDocument doc, int line)
    {
        var ed = doc.Editor;
        line = Math.Clamp(line, 1, ed.Document.LineCount);
        var l = ed.Document.GetLineByNumber(line);
        var text = ed.Document.GetText(l);
        ed.TextArea.Caret.Offset = l.Offset + (text.Length - text.TrimStart().Length);
        ed.ScrollToLine(line);
        ed.TextArea.Caret.BringCaretToView();
        Dispatcher.UIThread.Post(() => ed.TextArea.Focus());
    }

    private void GoTo(Diagnostic d)
    {
        if (!File.Exists(d.File) && _docs.All(x => x.Path != d.File)) return;
        Open(d.File);
        if (Active is { } doc && doc.Path == d.File) GoTo(doc, Math.Max(1, d.Line));
    }

    // ── Find in Files, and comments ───────────────────────────────────

    private CancellationTokenSource? _searching;

    /// <summary>Find in Files (Shift+Cmd+F): a text looked for in the project's folder (or the folder of the
    /// file in front) and the folders in it, as the files are saved; each line it is on in the messages,
    /// a click going there.</summary>
    private async Task FindInFilesDialog()
    {
        var folder = _project.Folder ?? (Active?.Path is { } p ? System.IO.Path.GetDirectoryName(p) : null);
        if (folder is null)
        {
            AddMessage("Find in Files looks through the project's folder (File → Open Folder…), or the folder of a file saved.", Msg.Dim);
            return;
        }
        var initial = Active?.Editor is { SelectionLength: > 0 } sel && !sel.SelectedText.Contains('\n') ? sel.SelectedText
            : Active is { } doc ? Navigation.WordAt(doc.Editor.Document.Text, doc.Editor.CaretOffset, doc.Basic) ?? "" : "";
        var (what, matchCase) = await Dialogs.FindInFiles(this, System.IO.Path.GetFileName(folder.TrimEnd('/', '\\')), initial, _settings.FindMatchCase);
        if (string.IsNullOrEmpty(what)) return;
        _settings.FindMatchCase = matchCase;
        _searching?.Cancel();
        var cancel = _searching = new CancellationTokenSource();
        _messages.Clear();
        AddMessage($"Looking for “{what}” in {folder} …", Msg.Dim);
        List<FileSearch.Hit> hits;
        try { hits = await Task.Run(() => FileSearch.Search(folder, what, matchCase, 2000, cancel.Token)); }
        catch (OperationCanceledException) { return; }
        _messages.Clear();
        var files = hits.Select(h => h.File).Distinct().Count();
        AddMessage(hits.Count == 0 ? $"“{what}” is in no file in {folder}."
            : $"“{what}”: {hits.Count}{(hits.Count >= 2000 ? " (the first)" : "")} line{(hits.Count == 1 ? "" : "s")} in {files} file{(files == 1 ? "" : "s")}; a click goes there.",
            hits.Count == 0 ? Msg.Dim : Msg.Ok);
        foreach (var h in hits)
        {
            var line = h.Text.Trim();
            if (line.Length > 160) line = line[..160] + "…";
            AddMessage($"{System.IO.Path.GetRelativePath(folder, h.File)}:{h.Line}:   {line}", Msg.Hit, scroll: false).Tag = h;
        }
        _messages.ScrollToFirst();
    }

    private void GoTo(FileSearch.Hit h)
    {
        var doc = _docs.FirstOrDefault(d => DocKey(d) == h.File);     // (one not saved yet: its tab)
        if (doc is null)
        {
            if (!File.Exists(h.File)) return;
            Open(h.File);
            doc = _docs.FirstOrDefault(d => d.Path == System.IO.Path.GetFullPath(h.File));
        }
        if (doc is null) return;
        _tabs.SelectedItem = doc.Tab;
        var ed = doc.Editor;
        var l = ed.Document.GetLineByNumber(Math.Clamp(h.Line, 1, ed.Document.LineCount));
        var start = l.Offset + Math.Min(h.Column, l.Length);
        ed.Select(start, Math.Min(h.Length, l.EndOffset - start));
        ed.ScrollToLine(l.LineNumber);
        ed.TextArea.Caret.BringCaretToView();
    }

    // ── References and renaming ───────────────────────────────────────

    // A document's path, or for one not saved yet a name of its own
    private static string DocKey(EditorDocument doc) => doc.Path ?? $"({doc.Name})";

    private string? OpenText(string path) => _docs.FirstOrDefault(d => d.Path == path)?.Editor.Document.Text;

    private string? ProjectFolder(EditorDocument doc) => _project.Folder ?? (doc.Path is { } p ? System.IO.Path.GetDirectoryName(p) : null);

    /// <summary>Find All References (Shift+F12): where the name at the caret is used as code, in the project's
    /// sources (References), where it is made marked ◆; in the messages, a click going there.</summary>
    private void FindReferences()
    {
        if (Active is not { } doc) return;
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, doc.Editor.CaretOffset, doc.Basic) is not { } word) return;
        if (!doc.Basic && AsmSyntax.IsReserved(word) || doc.Basic && (BasicSyntax.Keywords.Contains(word) || BasicSyntax.FunctionNames.Contains(word)))
        {
            AddMessage($"{word} is the language's own: it has no references.", Msg.Dim);
            return;
        }
        var folder = ProjectFolder(doc);
        var places = References.Find(word, DocKey(doc), text, doc.Editor.TextArea.Caret.Line, doc.Basic, folder, OpenText, [Builder.SdkPath]);
        _messages.Clear();
        var files = places.Select(p => p.File).Distinct().Count();
        AddMessage(places.Count == 0 ? $"{word} is used nowhere as code."
            : $"{word}: {places.Count} place{(places.Count == 1 ? "" : "s")} in {files} file{(files == 1 ? "" : "s")} (◆ where it is made); a click goes there.",
            places.Count == 0 ? Msg.Dim : Msg.Ok);
        foreach (var p in places)
        {
            var name = folder is not null && !p.File.StartsWith('(') ? System.IO.Path.GetRelativePath(folder, p.File) : System.IO.Path.GetFileName(p.File);
            var line = p.Text.Trim();
            if (line.Length > 160) line = line[..160] + "…";
            AddMessage($"{name}:{p.Line}:   {(p.Made ? "◆ " : "")}{line}", Msg.Hit, scroll: false).Tag = new FileSearch.Hit(p.File, p.Line, p.Column, p.Length, p.Text);
        }
        _messages.ScrollToFirst();
    }

    /// <summary>Rename (F2): the name at the caret given another everywhere it is used as code (References),
    /// in tabs (opened where they are not), each file one step to undo, none saved. Not a name the
    /// language has, the SDK's, nor one a form makes (its control is renamed in the form designer).</summary>
    private async Task RenameDialog()
    {
        if (Active is not { } doc) return;
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, doc.Editor.CaretOffset, doc.Basic) is not { } word) return;
        var line = doc.Editor.TextArea.Caret.Line;
        var folder = ProjectFolder(doc);
        void No(string why) => AddMessage($"{word} cannot be renamed: {why}.", Msg.Error);
        if (doc.Basic)
        {
            if (BasicSyntax.Keywords.Contains(word) || BasicSyntax.FunctionNames.Contains(word)) { No("it is one of Basic's own words"); return; }
            if (word.StartsWith("ID_", StringComparison.OrdinalIgnoreCase) && Navigation.Definition(word, text, true, line, doc.Path, []) is null)
            { No("its form makes it (rename the control in the form designer)"); return; }
        }
        else
        {
            if (AsmSyntax.IsReserved(word)) { No("it is a register, an instruction or a directive"); return; }
            var made = Navigation.Definition(word, text, false, line, doc.Path, [Builder.SdkPath]);
            if (made is null) { No("where it is made is not in this file nor in those it includes"); return; }
            if (made.Path is { } there && (folder is null || !System.IO.Path.GetFullPath(there).StartsWith(System.IO.Path.GetFullPath(folder) + System.IO.Path.DirectorySeparatorChar, StringComparison.Ordinal)))
            { No($"it is made in {System.IO.Path.GetFileName(there)}, outside the project (the SDK's names stay as they are)"); return; }
        }
        var to = (await Dialogs.Prompt(this, "Rename", $"A new name for {word}, everywhere it is used:", word))?.Trim();
        if (string.IsNullOrEmpty(to) || to == word) return;
        if (References.Refuse(word, to, doc.Basic) is { } refused) { AddMessage($"Not renamed: {refused}.", Msg.Error); return; }
        if (References.Find(to, DocKey(doc), text, line, doc.Basic, folder, OpenText, [Builder.SdkPath]) is { Count: > 0 } taken)
        { AddMessage($"Not renamed: {to} is used already ({taken.Count} place{(taken.Count == 1 ? "" : "s")}).", Msg.Error); return; }

        var places = References.Find(word, DocKey(doc), text, line, doc.Basic, folder, OpenText, [Builder.SdkPath]);
        if (!doc.Basic && !word.StartsWith('.'))
        {
            // a file shared with a program the name is not of (each its own copy_str, say): not parted from it
            var made = Navigation.Definition(word, text, false, line, doc.Path, [Builder.SdkPath]);
            var reach = References.ReachOf(made?.Path ?? DocKey(doc), DocKey(doc), text, folder, OpenText, [Builder.SdkPath]);
            foreach (var file in places.Select(p => p.File).Distinct())
                if (reach.Parts.FirstOrDefault(p => !reach.Programs.Contains(p.Key) && p.Value.Contains(file)).Key is { } other)
                {
                    AddMessage($"Not renamed: {System.IO.Path.GetFileName(file)} is also part of {System.IO.Path.GetFileName(other)}, which has a {word} of its own.", Msg.Error);
                    return;
                }
        }
        var scope = !doc.Basic && word.StartsWith('.') ? References.LocalScope(text, line) : (1, int.MaxValue);
        var changed = 0;
        foreach (var file in places.Select(p => p.File).Distinct())
        {
            var target = _docs.FirstOrDefault(d => DocKey(d) == file);
            if (target is null)
            {
                Open(file);
                target = _docs.FirstOrDefault(d => d.Path == file);
            }
            if (target is null) continue;
            var document = target.Editor.Document;
            var here = References.InText(document.Text, word, doc.Basic, target == doc ? scope.Item1 : 1, target == doc ? scope.Item2 : int.MaxValue);
            document.BeginUpdate();                         // (one step to undo)
            foreach (var (l, c) in here.OrderByDescending(h => h.Line).ThenByDescending(h => h.Column))
                document.Replace(document.GetLineByNumber(l).Offset + c, word.Length, to);
            document.EndUpdate();
            changed += here.Count;
        }
        _tabs.SelectedItem = doc.Tab;
        var count = places.Select(p => p.File).Distinct().Count();
        AddMessage($"{word} renamed {to}: {changed} place{(changed == 1 ? "" : "s")} in {count} file{(count == 1 ? "" : "s")}, not saved yet (File → Save All); Cmd+Z in each undoes it.", Msg.Ok);
        if (doc.Basic && (word.EndsWith("_Click", StringComparison.OrdinalIgnoreCase) || word.EndsWith("_Change", StringComparison.OrdinalIgnoreCase)))
            AddMessage("(A form's event: its control keeps its name in the form, so the PROC answers it no longer unless the control is renamed too.)", Msg.Dim);
    }

    /// <summary>Edit → Add rmac's Brackets: the expressions rmac computes otherwise (from left to right,
    /// without precedence) written with the brackets that make it compute what the assembler here does,
    /// in the lines chosen, or the whole file if none are.</summary>
    private void AddRmacBrackets()
    {
        if (Active is not { Basic: false } doc) return;
        var ed = doc.Editor;
        var document = ed.Document;
        var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, "untitled.s"));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Builder.SdkPath);
        var fixes = RmacBrackets.Of(M68kAssembler.AssembleText(document.Text, path, options), path);
        int first = 1, last = document.LineCount;
        if (ed.SelectionLength > 0)
        {
            first = document.GetLineByOffset(ed.SelectionStart).LineNumber;
            var end = document.GetLineByOffset(ed.SelectionStart + ed.SelectionLength);
            last = end.LineNumber > first && ed.SelectionStart + ed.SelectionLength == end.Offset ? end.LineNumber - 1 : end.LineNumber;
        }
        var changed = 0;
        document.BeginUpdate();                             // (one step to undo)
        foreach (var (n, list) in fixes.Where(f => f.Key >= first && f.Key <= last && f.Key <= document.LineCount))
        {
            var line = document.GetLineByNumber(n);
            if (RmacBrackets.Line(document.GetText(line), list) is not { } mended) continue;
            document.Replace(line.Offset, line.Length, mended);
            changed++;
        }
        document.EndUpdate();
        var where = ed.SelectionLength > 0 ? "in the lines chosen" : "in the file";
        AddMessage(changed > 0
            ? $"rmac's brackets added on {changed} line{(changed == 1 ? "" : "s")} {where}: it now computes them as the assembler here does. Cmd+Z undoes it."
            : fixes.Count > 0 ? $"No brackets added {where}: what rmac reads otherwise is made by a macro there, or is not on its line as written." : $"Nothing {where} that rmac computes otherwise.",
            changed > 0 ? Msg.Ok : Msg.Dim);
    }

    /// <summary>Edit → Align Columns (Cmd+Alt+L): the assembler of the lines chosen, or of the whole file, put in
    /// Devpac's columns (<see cref="AsmColumns"/>), one step to undo; the caret stays by the letter it was at.</summary>
    private void AlignColumns()
    {
        if (Active is not { } doc) return;
        if (doc.Basic)
        {
            AddMessage("Align Columns is for assembler: a Basic program's lines have no columns.", Msg.Dim);
            return;
        }
        var ed = doc.Editor;
        var document = ed.Document;
        int first = 1, last = document.LineCount;
        var chosen = ed.SelectionLength > 0;
        if (chosen)
        {
            first = document.GetLineByOffset(ed.SelectionStart).LineNumber;
            var end = document.GetLineByOffset(ed.SelectionStart + ed.SelectionLength);
            last = end.LineNumber > first && ed.SelectionStart + ed.SelectionLength == end.Offset ? end.LineNumber - 1 : end.LineNumber;
        }
        var lines = Enumerable.Range(first, last - first + 1).Select(n => document.GetText(document.GetLineByNumber(n))).ToList();
        var aligned = AsmColumns.Align(lines);
        var caret = ed.TextArea.Caret;
        var (caretLine, caretColumn) = (caret.Line, caret.Column);
        var changed = 0;
        document.BeginUpdate();                             // (one step to undo)
        for (var i = 0; i < lines.Count; i++)
        {
            if (aligned[i] == lines[i]) continue;
            var line = document.GetLineByNumber(first + i);
            document.Replace(line.Offset, line.Length, aligned[i]);
            changed++;
        }
        document.EndUpdate();
        if (caretLine >= first && caretLine <= last)
        {
            // (by the same letter: as many before it that are not space)
            var was = lines[caretLine - first];
            var letters = was[..Math.Min(was.Length, caretColumn - 1)].Count(c => !char.IsWhiteSpace(c));
            var now = aligned[caretLine - first];
            var column = 0;
            for (var seen = 0; column < now.Length && seen < letters; column++)
                if (!char.IsWhiteSpace(now[column])) seen++;
            if (caretColumn - 1 < was.Length && !char.IsWhiteSpace(was[caretColumn - 1]))
                while (column < now.Length && char.IsWhiteSpace(now[column])) column++;     // (before a word: before it still)
            else if (letters == 0) column = Math.Min(caretColumn - 1, now.TakeWhile(char.IsWhiteSpace).Count());
            caret.Position = new AvaloniaEdit.TextViewPosition(caretLine, column + 1);
        }
        if (chosen)
        {
            var from = document.GetLineByNumber(first).Offset;
            ed.Select(from, document.GetLineByNumber(last).EndOffset - from);
        }
        var where = chosen ? "in the lines chosen" : "in the file";
        AddMessage(changed > 0
            ? $"Columns aligned {where}: {changed} line{(changed == 1 ? "" : "s")} changed. Cmd+Z undoes it."
            : $"The columns {where} are aligned already.", changed > 0 ? Msg.Ok : Msg.Dim);
    }

    /// <summary>Comment Lines (Cmd+/): the lines of the selection (or the caret's) made comments, or no longer
    /// (Comments), as one step to undo.</summary>
    private void ToggleComment()
    {
        if (Active?.Editor is not { } ed) return;
        var document = ed.Document;
        int from = ed.SelectionStart, to = ed.SelectionStart + ed.SelectionLength;
        var first = document.GetLineByOffset(from);
        var last = document.GetLineByOffset(to);
        if (ed.SelectionLength > 0 && last.LineNumber > first.LineNumber && to == last.Offset) last = last.PreviousLine;
        int start = first.Offset, length = last.EndOffset - first.Offset;
        var text = document.GetText(start, length);
        var toggled = Comments.Toggle(text);
        if (toggled == text) return;
        var caret = ed.CaretOffset;
        var several = ed.SelectionLength > 0;
        document.Replace(start, length, toggled);
        if (several) ed.Select(start, toggled.Length);
        else ed.CaretOffset = Math.Clamp(caret + toggled.Length - text.Length, start, start + toggled.Length);
    }

    private void Zoom(int step)
    {
        _settings.FontSize = Math.Clamp(_settings.FontSize + step, 9, 32);
        foreach (var d in _docs) d.Editor.FontSize = _settings.FontSize;
    }

    // ── Building and running ─────────────────────────────────────────

    /// <summary>File → Export as App…: builds the program and makes an app of it for this computer.</summary>
    /// <summary>
    /// File → Share as a Link: the program in front, as it is in the editor, and the files it reads beside it, packed
    /// into a link that opens it in Nova 68 in the browser and runs it (ShareLink). It must build, and be a program
    /// (an app opens in NovaOS): checked first. Copied to the clipboard, or opened in the browser.
    /// </summary>
    private async Task ShareAsLink()
    {
        try
        {
            if (Active is not { } doc)
            {
                AddMessage("Open a program to share it as a link.", Msg.Dim);
                return;
            }
            var text = doc.Editor.Document.Text;
            var name = doc.Name;
            var basic = doc.Basic;
            var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, name));
            var built = await Task.Run(() =>
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Builder.SdkPath);
                return basic ? Nova68.Basic.BasicCompiler.CompileText(text, path, options).Assembly : M68kAssembler.AssembleText(text, path, options);
            });
            if (!built.Success)
            {
                AddMessage($"{name} has errors, and a link shares a program that builds: F7 shows them.", Msg.Error);
                return;
            }
            if (Builder.IsApp(built.Output))
            {
                AddMessage($"{name} is an app, which NovaOS opens in a window; a link runs a program. Share its folder instead (File → Export as App makes it one to give away).", Msg.Error);
                return;
            }
            var outside = new List<string>();
            var found = doc.Path is null ? [] : ShareLink.FilesOf(path, text, outside);
            if (await Dialogs.Share(this, name, System.Text.Encoding.UTF8.GetBytes(text), found, outside) is not var (link, action)) return;
            var files = ShareLink.Unpack(link).Count;
            var what = files == 1 ? name : $"{name} and {files - 1} file{(files == 2 ? "" : "s")}";
            if (action == 0 && Clipboard is { } clipboard)
            {
                await Avalonia.Input.Platform.ClipboardExtensions.SetTextAsync(clipboard, link);
                AddMessage(FormattableString.Invariant($"A link to {what} is on the clipboard ({link.Length:N0} characters): it opens in Nova 68 in the browser and runs there."), Msg.Ok);
            }
            else if (action == 1)
            {
                await OpenUrl(link);
                AddMessage(FormattableString.Invariant($"{what}, opened in Nova 68 in the browser from its link ({link.Length:N0} characters)."), Msg.Ok);
            }
        }
        catch (Exception e)                             // (said, never lost)
        {
            AddMessage($"Cannot make the link: {e.Message}", Msg.Error);
        }
    }

    private async Task ExportApp()
    {
        if (await Build(run: false) is not { } program) return;
        var name = System.IO.Path.GetFileNameWithoutExtension(program);
        name = name.Length > 0 ? char.ToUpperInvariant(name[0]) + name[1..] : "Game";
        var file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Export as App",
            SuggestedFileName = OperatingSystem.IsMacOS() ? name + ".app" : name,
        });
        if (file?.TryGetLocalPath() is not { } chosen) return;
        name = System.IO.Path.GetFileNameWithoutExtension(chosen);
        if (OperatingSystem.IsMacOS() && name.EndsWith(".app", StringComparison.OrdinalIgnoreCase)) name = name[..^4];
        var folder = System.IO.Path.GetDirectoryName(chosen)!;
        AddMessage($"Exporting {name}…", Msg.Dim);
        try
        {
            var (app, data) = await Task.Run(() => Exporter.Export(program, name, folder));
            AddMessage($"Exported to {app}", Msg.Ok);
            AddMessage(data.Count == 0 ? "With the program only (its pictures and sounds are inside it)."
                : $"With the files it reads: {string.Join(", ", data)}", Msg.Dim);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidOperationException)
        {
            AddMessage($"Cannot export: {e.Message}", Msg.Error);
        }
    }

    /// <summary>Builds the active file; runs it when <paramref name="run"/>. Returns the program, or null.</summary>
    private async Task<string?> Build(bool run)
    {
        if (Active is not { } doc)
        {
            AddMessage("No program to build: open one, or start one on the start page.", Msg.Dim);
            return null;
        }
        if (!await SaveAll() || doc.Path is null) return null;
        var path = doc.Path;

        _messages.Clear();
        AddMessage($"Assembling {System.IO.Path.GetFileName(path)}…", Msg.Dim);
        var result = await Task.Run(() => Builder.Build(path));
        var asm = result.Assembly;

        _lastErrors = asm.Errors.ToList();
        foreach (var d in _docs)
        {
            d.Errors.Set(_lastErrors.Where(e => e.File == d.Path).Select(e => e.Line));
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        }

        foreach (var e in asm.Errors)
            AddMessage($"{System.IO.Path.GetFileName(e.File)}:{e.Line}: {e.Message}", Msg.Error).Tag = e;
        foreach (var w in asm.Warnings)
            AddMessage($"{System.IO.Path.GetFileName(w.File)}:{w.Line}: {w.Message}", Msg.Warning).Tag = w;
        if (!asm.Success)
        {
            GoTo(asm.Errors[0]);
            UpdatePosition();
            return null;
        }

        AddMessage($"{System.IO.Path.GetFileName(result.ProgramPath)}: text {asm.TextSize}, data {asm.DataSize}, bss {asm.BssSize} bytes ({result.Time.TotalMilliseconds:F0} ms)", Msg.Ok);
        _lastBuild = (result, path);
        if (!run) return result.ProgramPath;
        _lastRun = (result, path);
        if (Builder.IsApp(asm.Output) && _appName is not null && _runDrive is { } drive && _machine.IsRunning
            && _session is { Connected: true } session && References.Inside(result.ProgramPath!, drive))
        {
            // An app run again while NovaOS runs with it on its drive: opened again there, rebuilt, where
            // it was and with what it keeps (HOST_APPRELOAD), the machine running on
            _map = new ProgramMap(asm);
            _variables = result.Variables;
            _runSource = path;
            _appName = System.IO.Path.GetFileName(result.ProgramPath);
            _debug.Variables = [];
            _debug.Map = _map;
            if (_paused) session.Send(new Nova68.Host.DebugCommand("continue"));
            session.Send(new Nova68.Host.DebugCommand("reloadApp", Data: System.IO.Path.GetFullPath(result.ProgramPath!)));
            AddMessage("NovaOS opens the app again, rebuilt, where its window was and with what it keeps; the machine runs on. Shift+F5 stops it.", Msg.Dim);
            UpdateState();
            return result.ProgramPath;
        }
        StartProgram(result, path);
        return result.ProgramPath;
    }

    private (BuildResult Result, string Source)? _lastRun;
    private (BuildResult Result, string Source)? _lastBuild;   // (the last made, run or not: for the tests)
    private string? _runDrive;                              // the drive the machine runs on: the program's folder

    /// <summary>The machine started afresh with the program built (an app: NovaOS opens it).</summary>
    private void StartProgram(BuildResult result, string path)
    {
        var asm = result.Assembly;
        try
        {
            EndSession();
            _map = new ProgramMap(asm);
            _variables = result.Variables;
            _runSource = path;
            foreach (var w in _arrayWindows.ToList()) w.Close();
            _appName = result.ProgramPath!.EndsWith(".app", StringComparison.OrdinalIgnoreCase) ? System.IO.Path.GetFileName(result.ProgramPath) : null;
            _debug.Variables = _appName is null ? Relocated(_map.Base) : [];     // an app's: once NovaOS says where it is
            _session = new DebugSession();
            _session.Received += OnDebugEvent;
            _debug.Map = _map;
            _debug.IsVisible = true;
            _machine.Start(result.ProgramPath!, _session.Endpoint);
            _runDrive = System.IO.Path.GetDirectoryName(System.IO.Path.GetFullPath(result.ProgramPath!));
            AddMessage(_appName is null ? "The machine is running. F12 resets it, Shift+F5 here stops it."
                : "NovaOS opens the app. F5 again opens it again, rebuilt, without starting the machine again. Shift+F5 stops it.", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    /// <summary>The machine without a program: the ROM lists the examples to choose from.</summary>
    private void StartBareMachine()
    {
        try
        {
            EndSession();
            _machine.Start(null);
            AddMessage("The machine starts NovaOS on its drive, HD (with Shift held as it starts, the ROM's program list).", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    private void StopMachine()
    {
        if (!_machine.IsRunning) return;
        _machine.Stop();
        EndSession();
        AddMessage("The machine was stopped.", Msg.Dim);
        UpdateState();
    }

    // ── Debugging ────────────────────────────────────────────────────

    private void RunOrContinue()
    {
        if (_session is { Connected: true } && _paused && _machine.IsRunning) DebugCommand("continue");
        else _ = Build(run: true);
    }

    private void DebugCommand(string cmd)
    {
        switch (cmd)
        {
            case "stop":
                StopMachine();
                return;
            case "continue" when _session is null || !_machine.IsRunning:
                _ = Build(run: true);
                return;
        }
        _session?.Send(new Nova68.Host.DebugCommand(cmd));
    }

    private void OnDebugEvent(Nova68.Host.DebugEvent e)
    {
        if (CallTest(e)) return;                        // (Debug the Test: where the routine is called)
        switch (e.Event)
        {
            case "stopped" when e.Reason == "loaded":
                // NovaOS loaded an app: ours, the lines and breakpoints move to where it is
                if (_appName is not null && e.Data is { } loaded && _map is not null
                    && System.IO.Path.GetFileName(loaded).Equals(_appName, StringComparison.OrdinalIgnoreCase))
                {
                    _map = new ProgramMap(_map.Result, e.Address);
                    _debug.Map = _map;
                    _debug.Variables = Relocated(_map.Base);
                    foreach (var w in _arrayWindows) w.Variable = Relocate(w.Variable, _map.Base);
                    AddMessage($"{_appName} is at ${e.Address:X8}.", Msg.Dim);
                    SendBreakpoints();
                    SendStopWhen();
                }
                _session?.Send(new Nova68.Host.DebugCommand("continue"));
                break;
            case "stopped" when e.Reason == "start":
                // The machine waits for its breakpoints before the program runs (an app's: when NovaOS
                // has loaded it)
                if (_appName is null)
                {
                    SendBreakpoints();
                    if (_stopWhen is not null) SendStopWhen();
                }
                else _session?.Send(new Nova68.Host.DebugCommand("breakpoints", []));
                if (_profiler is not null && _map is not null)
                {
                    _profiler.Restart(_map);
                    StartProfiling();
                }
                _session?.Send(new Nova68.Host.DebugCommand("continue"));
                break;
            case "stopped" when e.Reason == "condition" && e.State is { } heldState:
            {
                // Stop When's condition came to hold: the line that made it marked, said in the messages
                _paused = true;
                _debug.ShowStopped("condition", heldState);
                ShowExecution(e.Address);
                var by = _map?.LineAt(e.Address) is { } l ? $"line {l.Line} of {System.IO.Path.GetFileName(l.File)} (${e.Address:X8})"
                    : $"${e.Address:X8} (not the program's: the ROM's, or another's)";
                var item = AddMessage($"{_stopWhen ?? e.Data}: made so by {by}; stopped after it. F5 goes on.", Msg.Error);
                if (_map?.LineAt(e.Address) is { } at) item.Tag = new Diagnostic(at.File, at.Line, "watch");
                _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _debug.MemoryAddress, Length: 256));
                AfterStop();
                RequestVariables(withArrays: true);
                foreach (var w in _arrayWindows) w.PausedChanged();
                UpdateState();
                break;
            }
            case "stopWhen":
                if (e.Reason is "none") AddMessage("Stop When: never.", Msg.Dim);
                else if (e.Reason is "set" or "holds")
                    AddMessage($"Stop When {_stopWhen}{(_stopWhenEverywhere ? ", in the ROM's routines too" : "")}: it stops right after the instruction that makes it so."
                        + (e.Reason == "holds" ? " It is so already: it stops the next time it becomes so." : ""), Msg.Dim);
                else AddMessage($"Stop When {_stopWhen}: {e.Reason?["error: ".Length..]}.", Msg.Error);
                break;
            case "stopped" when e.Reason == "watch" && e.State is { } watched && e.Data is { } what:
            {
                // the memory watched written: the line that wrote it marked, said in the messages
                _paused = true;
                var parts = what.Split(' ');
                var writer = Convert.ToUInt32(parts[0], 16);
                var size = int.Parse(parts[1]);
                var value = Convert.ToUInt32(parts[2], 16) & (size == 4 ? 0xFFFFFFFF : (1u << (size * 8)) - 1);
                _debug.ShowStopped("watch", watched);
                ShowExecution(writer);
                var by = _map?.LineAt(writer) is { } l ? $"line {l.Line} of {System.IO.Path.GetFileName(l.File)}" : $"${writer:X8} (not the program's: the ROM's, or another's)";
                var item = AddMessage($"{Describe(e.Address)} written: ${value.ToString(size == 1 ? "X2" : size == 2 ? "X4" : "X8")} ({size} byte{(size == 1 ? "" : "s")}) by {by}; stopped after it. F5 goes on.", Msg.Error);
                if (_map?.LineAt(writer) is { } at) item.Tag = new Diagnostic(at.File, at.Line, "watch");
                AfterStop();
                UpdateState();
                break;
            }
            case "stopped" when e.State is { } state:
                _paused = true;
                if (e.Reason == "breakpoint" && e.Data is { } held && _map?.LineAt(state.Pc) is { } stopAt
                    && _docs.FirstOrDefault(d => d.Path == stopAt.File)?.Breakpoints.At(stopAt.Line) is { Says: { } says })
                    AddMessage($"Stopped at line {stopAt.Line} of {System.IO.Path.GetFileName(stopAt.File)}, {says}: it has held {held} time{(held == "1" ? "" : "s")}.", Msg.Dim);
                _debug.ShowStopped(e.Reason ?? "", state);
                ShowExecution(state.Pc);
                _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _debug.MemoryAddress, Length: 256));
                AfterStop();
                RequestVariables(withArrays: true);
                foreach (var w in _arrayWindows) w.PausedChanged();
                TestStopped(e.Reason ?? "", state);
                UpdateState();
                break;
            case "notBack":
                AddMessage($"Not back: {e.Reason}.", Msg.Error);
                break;
            case "reloadFailed":
                // (not on the drive NovaOS runs with: the machine started again with it)
                AddMessage($"Not opened again in the machine as it runs ({e.Reason}): it starts again with it.", Msg.Dim);
                if (_lastRun is { } last) StartProgram(last.Result, last.Source);
                break;
            case "running":
                _paused = false;
                foreach (var w in _arrayWindows) w.PausedChanged();
                _debug.ShowRunning();
                ShowExecution(null);
                UpdateState();
                break;
            case "video" when e.Video is not null:
                _videoWindow?.Show(e.Video);
                break;
            case "variables" when e.Data is not null:
                if (Nova68.Host.DebugJson.Read<List<Nova68.Host.WatchValue>>(e.Data) is { } values) _debug.ShowVariables(values);
                break;
            case "array":
                if (_arrayWindows.FirstOrDefault(w => w.Variable.Name == e.Reason) is { } shown)
                    shown.Show(e.Data is null ? null : Nova68.Host.DebugJson.Read<Nova68.Host.WatchArray>(e.Data));
                break;
            case "memory" when e.Data is not null:
                if (e.Address == _snapshotAt) _snapshot = Convert.FromHexString(e.Data);   // (the labels' values)
                if (e.Address == _debug.MemoryAddress || e.Address != _snapshotAt) _debug.ShowMemory(e.Address, Convert.FromHexString(e.Data));
                break;
            case "stack":
                _debug.ShowCalls(Calls(e.Data ?? ""), _paused ? _debug.LastPc : null);
                break;
            case "profile" when e.Profile is not null:
                _profiler?.Add(e.Profile);
                break;
            case "found":
                _debug.ShowFound(e.Reason == "none" ? null : e.Address, Describe(e.Address));
                break;
        }
    }

    /// <summary>Marks the source line of the instruction at <paramref name="pc"/>, and opens its file.</summary>
    private void ShowExecution(uint? pc)
    {
        foreach (var d in _docs)
        {
            d.Execution.Line = null;
            d.Margin.ExecutionLine = null;
        }
        if (pc is { } address && _map?.LineAt(address) is { } line && File.Exists(line.File))
        {
            Open(line.File);
            if (_docs.FirstOrDefault(d => d.Path == line.File) is { } doc)
            {
                doc.Execution.Line = line.Line;
                doc.Margin.ExecutionLine = line.Line;
                GoTo(doc, line.Line);
            }
        }
        foreach (var d in _docs)
        {
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            d.Margin.InvalidateVisual();
        }
    }

    // ── Watching memory, the calls, the labels' values ───────────────

    private string? _watchName;                             // the label watched (followed when the program moves) …
    private uint _watchAddress;                             // … or an address
    private int _watchLength;
    private uint _snapshotAt = uint.MaxValue;               // the program's data and bss, read when it stops …
    private byte[]? _snapshot;                              // … for a label's value under the pointer

    /// <summary>Debug → Watch Writes To (Shift+F9): a label (the name at the caret first) or an address, and
    /// how many bytes (else to the next label): the machine stops after the first write there.</summary>
    private async Task WatchDialog()
    {
        var word = Active is { } doc ? Navigation.WordAt(doc.Editor.Document.Text, doc.Editor.CaretOffset, doc.Basic) : null;
        var text = await Dialogs.Prompt(this, "Watch Writes To",
            "A label, or an address ($102A40); after a comma how many bytes (else to the next label). The machine stops after the first write there, the program's or the ROM's for it:",
            _watchName ?? word ?? "");
        if (string.IsNullOrWhiteSpace(text)) return;
        var parts = text.Split(',', 2, StringSplitOptions.TrimEntries);
        int length = 0;
        if (parts.Length > 1 && !int.TryParse(parts[1].TrimStart('$'), parts[1].StartsWith('$') ? System.Globalization.NumberStyles.HexNumber : System.Globalization.NumberStyles.Integer, null, out length))
        { AddMessage($"Not a number of bytes: {parts[1]}", Msg.Error); return; }
        var what = parts[0];
        if (what.StartsWith('$') && uint.TryParse(what[1..], System.Globalization.NumberStyles.HexNumber, null, out var address)) SetWatch(null, address, length > 0 ? length : 4);
        else if (uint.TryParse(what, out address)) SetWatch(null, address, length > 0 ? length : 4);
        else SetWatch(what, 0, length);
    }

    private void SetWatch(string? name, uint address, int length)
    {
        (_watchName, _watchAddress, _watchLength) = (name, address, length);
        if (name is null && length == 0)
        {
            _session?.Send(new Nova68.Host.DebugCommand("watch", Address: 0, Length: 0));
            AddMessage("No memory watched.", Msg.Dim);
            return;
        }
        if (ApplyWatch() is { } watched) AddMessage($"Watching {watched}: the machine stops after the first write there.", Msg.Ok);
        else if (_session is null) AddMessage($"{name ?? $"${address:X8}"} is watched when the program runs (F5).", Msg.Dim);
    }

    // The watch sent to the machine, its label where the program is now → what it watches, said
    private string? ApplyWatch()
    {
        if (_session is null || (_watchName is null && _watchLength == 0)) return null;
        var address = _watchAddress;
        var length = _watchLength;
        if (_watchName is { } name)
        {
            if (_map?.Symbol(name) is not { } at)
            {
                AddMessage($"{name} is not a label of the program running.", Msg.Error);
                return null;
            }
            address = at;
            if (length <= 0)                                // to the next label (its block), 64 KB at most
            {
                var next = _map.Result.Labels.Select(n => _map.Symbol(n) ?? 0).Where(a => a > at).DefaultIfEmpty(at + 4u).Min();
                length = (int)Math.Clamp(next - at, 1, 65536);
            }
        }
        _session.Send(new Nova68.Host.DebugCommand("watch", Address: address, Length: length));
        return $"{(_watchName is null ? "" : _watchName + ", ")}${address:X8}–${address + (uint)length - 1:X8} ({length} byte{(length == 1 ? "" : "s")})";
    }

    // An address as the program names it: label+offset ($address)
    private string Describe(uint address)
    {
        if (_map is null) return $"${address:X8}";
        var best = _map.Result.Labels.Select(n => (Name: n, At: _map.Symbol(n) ?? 0)).Where(l => l.At <= address)
            .OrderByDescending(l => l.At).ThenBy(l => l.Name.Contains('.')).FirstOrDefault();
        return best.Name is null ? $"${address:X8}" : $"{best.Name}{(address == best.At ? "" : $"+{address - best.At}")} (${address:X8})";
    }

    // After a stop: the calls that led there, and the program's data for the labels' values
    private void AfterStop()
    {
        _session?.Send(new Nova68.Host.DebugCommand("stack"));
        if (_map is { } map && map.Result.DataSize + map.Result.BssSize > 0)
        {
            _snapshotAt = map.Base + (uint)map.Result.TextSize;
            _snapshot = null;
            _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _snapshotAt, Length: (int)Math.Min(65536, map.Result.DataSize + map.Result.BssSize)));
        }
    }

    private static List<(uint Caller, uint Return)> Calls(string data) =>
        data.Split(';', StringSplitOptions.RemoveEmptyEntries)
            .Select(c => c.Split(','))
            .Select(p => (Convert.ToUInt32(p[0], 16), Convert.ToUInt32(p[1], 16))).ToList();

    // What is at a label of the program, while it is stopped (from its data and bss as read then)
    private string? LabelValue(string name)
    {
        if (!_paused || _map is not { } map || !map.Result.Labels.Contains(name) || map.Symbol(name) is not { } at) return null;
        if (at < _snapshotAt || _snapshot is not { } bytes || at - _snapshotAt >= bytes.Length)
            return at < map.Base + (uint)map.Result.TextSize ? $"${at:X8} (code)" : $"${at:X8}";
        var i = (int)(at - _snapshotAt);
        string Hex(int n) => i + n <= bytes.Length ? "$" + Convert.ToHexString(bytes, i, n) : "–";
        var text = new string(bytes.Skip(i).Take(24).TakeWhile(b => b is >= 32 and < 127).Select(b => (char)b).ToArray());
        return $"${at:X8}: .b {Hex(1)}  .w {Hex(2)}  .l {Hex(4)}" + (text.Length >= 3 ? $"  \"{text}\"" : "");
    }

    private void SendBreakpoints()
    {
        ApplyWatch();
        if (_session is null || _map is null) return;
        var addresses = new List<uint>();
        var breaks = new List<Nova68.Host.DebugBreak>();
        foreach (var d in _docs.Where(d => d.Path is not null))
            foreach (var b in d.Breakpoints.All)
                if (_map.AddressOf(d.Path!, b.Anchor.Line) is { } a)
                {
                    addresses.Add(a);
                    if (!b.Conditional) continue;
                    string? when = null;
                    if (b.When is { } text)
                    {
                        // Its names written out where the program is now (an app's where NovaOS loaded it)
                        var (condition, error) = Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: false));
                        if (condition is null)
                        {
                            if (_conditionWarned.Add($"{d.Path}:{b.Anchor.Line}:{text}"))
                                AddMessage($"Line {b.Anchor.Line} of {System.IO.Path.GetFileName(d.Path)}: its condition {text}: {error}. It stops every time.", Msg.Error);
                            continue;
                        }
                        when = condition.Text;
                    }
                    breaks.Add(new Nova68.Host.DebugBreak(a, when, b.From));
                }
        if (_testCall is { } test) addresses.Add(test.Start);      // (Debug the Test: where the routine is called)
        _session.Send(new Nova68.Host.DebugCommand("breakpoints", addresses.Distinct().ToArray(), Breaks: [.. breaks]));
    }

    private readonly HashSet<string> _conditionWarned = [];

    // Stop When: the machine stops wherever this comes to hold (as typed; null: none), in the program's code or everywhere
    private string? _stopWhen;
    private bool _stopWhenEverywhere;

    private async Task StopWhenDialog()
    {
        var answer = await Dialogs.StopWhen(this, _stopWhen, _stopWhenEverywhere,
            text => Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: true)).Error);
        if (answer is { } a) SetStopWhen(a.When, a.Everywhere);
    }

    private void SetStopWhen(string? when, bool everywhere)
    {
        (_stopWhen, _stopWhenEverywhere) = (when, everywhere);
        if (_session is { Connected: true } && _map is not null) SendStopWhen();
        else AddMessage(when is null ? "Stop When: never." : $"Stop When {when}: set for when the program runs.", Msg.Dim);
    }

    // Stop When to the machine: its names written out where the program is now, the program's code its range
    private void SendStopWhen()
    {
        if (_session is null || _map is null) return;
        if (_stopWhen is null)
        {
            _session.Send(new Nova68.Host.DebugCommand("stopWhen"));
            return;
        }
        var (condition, error) = Nova68.Host.BreakCondition.TryParse(_stopWhen, name => ConditionName(name, checking: false));
        if (condition is null)
        {
            AddMessage($"Stop When {_stopWhen}: {error}.", Msg.Error);
            return;
        }
        var (from, length) = _stopWhenEverywhere ? (0u, 0) : (_map.Base, (int)_map.Result.TextSize);
        _session.Send(new Nova68.Host.DebugCommand("stopWhen", Address: from, Length: length, Data: condition.Text));
    }

    /// <summary>A line's breakpoint made to stop only when a condition holds, and from its nth time (its menu's).</summary>
    private async Task AskCondition(EditorDocument doc, int line)
    {
        var b = doc.Breakpoints.At(line);
        var where = $"line {line}{(doc.Path is { } p ? " of " + System.IO.Path.GetFileName(p) : "")}";
        var answer = await Dialogs.BreakpointCondition(this, where, b?.When, b?.From ?? 1,
            text => Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: true)).Error);
        if (answer is { } a) doc.Breakpoints.Set(line, a.When, a.From);
    }

    /// <summary>
    /// A name in a breakpoint's condition: a Basic variable (its value: a whole number a long, a decimal one 8 bytes),
    /// or a label or constant of the program (its value; a label where it is loaded). <paramref name="checking"/>, as
    /// it is typed with no program built yet: any name (known when it runs).
    /// </summary>
    private Nova68.Host.BreakCondition.Operand? ConditionName(string name, bool checking)
    {
        var variables = _debug.Variables.Count > 0 ? _debug.Variables : _variables;
        if (variables.FirstOrDefault(v => v.Name.Equals(name, StringComparison.OrdinalIgnoreCase)) is { } v)
        {
            if (v.Dims > 0) throw new FormatException($"{name} is an array: its elements are not compared yet");
            return v.Type switch
            {
                Nova68.Basic.BType.Int => Nova68.Host.BreakCondition.Memory(v.Address, 32),
                Nova68.Basic.BType.Float => Nova68.Host.BreakCondition.Memory(v.Address, 64),
                _ => throw new FormatException($"{name} is a text: only numbers are compared"),
            };
        }
        if (_map?.Symbol(name) is { } value) return Nova68.Host.BreakCondition.Number(value);
        return checking && _map is null && variables.Count == 0 ? Nova68.Host.BreakCondition.Number(0) : null;
    }

    // ── The project folder and the preview ──────────────────────────

    private readonly Project.ProjectPanel _project = new();
    private readonly Grid _projectGrid = new();
    private Project.PreviewWindow? _preview;

    private async Task OpenFolderDialog()
    {
        var folders = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions { Title = "Open a Project Folder" });
        if (folders.Count > 0 && folders[0].TryGetLocalPath() is { } path) ShowFolder(path);
    }

    private void ShowFolder(string folder)
    {
        Remember(_settings.RecentFolders, System.IO.Path.GetFullPath(folder));
        _project.Show(folder);
        _project.IsVisible = true;
        _projectGrid.ColumnDefinitions[0].Width = new GridLength(Math.Max(140, _settings.ProjectWidth));
        _projectGrid.ColumnDefinitions[1].Width = new GridLength(4);
    }

    private void CloseFolder()
    {
        if (_project.Folder is not null) _settings.ProjectWidth = _projectGrid.ColumnDefinitions[0].ActualWidth;
        HideFolder();
    }

    private void HideFolder()
    {
        _project.IsVisible = false;
        _projectGrid.ColumnDefinitions[0].Width = new GridLength(0);
        _projectGrid.ColumnDefinitions[1].Width = new GridLength(0);
        _project.Folder = null;
    }

    /// <summary>A file from the project: source and text in a tab, the rest in the preview.</summary>
    private void OpenFromProject(string path)
    {
        if (System.IO.Path.GetExtension(path).Equals(".amostrk", StringComparison.OrdinalIgnoreCase))
        {
            ShowTracker(path);
            return;
        }
        if (System.IO.Path.GetExtension(path).Equals(".form", StringComparison.OrdinalIgnoreCase))
        {
            ShowFormDesigner(path);
            return;
        }
        if (Project.FileKinds.IsText(path))
        {
            Open(path);
            return;
        }
        if (_preview is null)
        {
            _preview = new Project.PreviewWindow();
            _preview.Closed += (_, _) => _preview = null;
            _preview.EditText += Open;
            _preview.EditPicture += p =>
            {
                var editor = new Graphics.SpriteEditorWindow(ActiveProgram);
                editor.Show(this);
                editor.OpenPicture(p);
            };
            _preview.EditMap += p =>
            {
                var editor = new Graphics.MapEditorWindow(ActiveProgram);
                editor.Show(this);
                editor.OpenMapFile(p);
            };
            _preview.RunProgram += RunProgramFile;
            _preview.Show(this);
        }
        _preview.Show(path);
        _preview.Activate();
    }

    /// <summary>A built program run in the machine, without the debugger.</summary>
    private void RunProgramFile(string path)
    {
        try
        {
            EndSession();
            _machine.Start(path);
            AddMessage($"The machine is running {System.IO.Path.GetFileName(path)}.", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    // ── The sprite and map editors ───────────────────────────────────

    /// <summary>The program in the active tab, for the editors' lists of its pictures and maps.</summary>
    private (string Text, string? Path) ActiveProgram() =>
        Active is { } d ? (d.Editor.Text, d.Path) : ("", null);

    private void ShowSpriteEditor() => new Graphics.SpriteEditorWindow(ActiveProgram).Show(this);

    private void ShowMapEditor() => new Graphics.MapEditorWindow(ActiveProgram).Show(this);

    private void ShowFontEditor() => new Graphics.FontEditorWindow().Show(this);

    /// <summary>Graphics → Form Designer: a form laid out; a double-click on a control goes to its code here.</summary>
    private void ShowFormDesigner(string? path)
    {
        var designer = new Forms.FormDesignerWindow
        {
            SourceText = path => _docs.FirstOrDefault(d => d.Path == System.IO.Path.GetFullPath(path))?.Editor.Document.Text,
        };
        designer.EditCode += EditFormCode;
        designer.Show(this);
        if (path is not null) designer.OpenForm(path);
    }

    /// <summary>
    /// A control's code: the program whose window the form is (a new Basic program for it if there is
    /// none), in Basic its PROC Name_Click (a field's Name_Change), made at the end if it is not there;
    /// in assembler the first line that uses its id.
    /// </summary>
    private void EditFormCode(string formPath, Nova68.Core.FormControl? c, string ev)
    {
        var formName = System.IO.Path.GetFileName(formPath);
        var source = Forms.FormCode.SourceOf(formPath);
        if (source is null)
        {
            source = System.IO.Path.ChangeExtension(formPath, ".bas");
            if (File.Exists(source))
            {
                Open(source);
                AddMessage($"{System.IO.Path.GetFileName(source)} does not take {formName} as its window: APP \"{formName}\" does.", Msg.Error);
                return;
            }
            File.WriteAllText(source, Forms.FormCode.NewProgram(formPath));
            AddMessage($"{System.IO.Path.GetFileName(source)}: a new Basic program, its window {formName}.", Msg.Ok);
        }
        source = System.IO.Path.GetFullPath(source);
        Open(source);
        Activate();
        if (Active is not { } doc || doc.Path != source) return;
        var text = doc.Editor.Document.Text;
        if (source.EndsWith(".bas", StringComparison.OrdinalIgnoreCase))
        {
            var (changed, line) = Forms.FormCode.BasicHandler(text, Forms.FormCode.ProcName(c, ev), Forms.FormCode.Parameters(c, ev));
            if (changed != text) doc.Editor.Document.Replace(0, doc.Editor.Document.TextLength, changed);
            GoTo(doc, line);
            var l = doc.Editor.Document.GetLineByNumber(Math.Clamp(line, 1, doc.Editor.Document.LineCount));
            doc.Editor.TextArea.Caret.Offset = l.EndOffset;
        }
        else if (c is null)
        {
            // the form's own: where the app's event routine takes EV_TICK or EV_KEY
            var what = ev == "Tick" ? "EV_TICK" : "EV_KEY";
            var lines = text.Split('\n');
            var at = Array.FindIndex(lines, l => l.Contains(what, StringComparison.OrdinalIgnoreCase) && !l.TrimStart().StartsWith(';'));
            if (at >= 0) GoTo(doc, at + 1);
            AddMessage($"{ev} in assembler: NovaOS calls the event routine with D0 = {what}.", Msg.Dim);
        }
        else
        {
            var line = Forms.FormCode.AssemblerLine(text, c);
            if (line > 0) GoTo(doc, line);
            AddMessage($"ID_{Nova68.Core.FormFile.IdName(c.Name)}: a press on {c.Name} is ROM_FORMHIT's answer (cmp.w #ID_{Nova68.Core.FormFile.IdName(c.Name)},d0).", Msg.Dim);
        }
    }

    // ── The tracker: one window, as it has the one sound engine ─────────

    private Music.TrackerWindow? _tracker;

    private void ShowTracker(string? song = null)
    {
        Music.Workspace.ProjectFolder = _project.Folder;
        if (_tracker is null)
        {
            try
            {
                _tracker = new Music.TrackerWindow();
            }
            catch (Exception e) when (e is InvalidOperationException or DllNotFoundException or IOException)
            {
                AddMessage($"Cannot start the tracker: {e.Message}", Msg.Error);
                return;
            }
            _tracker.Closed += (_, _) => _tracker = null;
            _tracker.Show(this);
        }
        _tracker.Activate();
        if (song is not null) _ = _tracker.LoadFile(song);
    }

    private Music.SoundEffectsWindow? _soundEffects;

    /// <summary>Music → Sound Effects: the sound effect workshop (one window).</summary>
    private void ShowSoundEffects()
    {
        Music.Workspace.ProjectFolder = _project.Folder;
        if (_soundEffects is null)
        {
            _soundEffects = new Music.SoundEffectsWindow();
            _soundEffects.Closed += (_, _) => _soundEffects = null;
            _soundEffects.Show(this);
        }
        _soundEffects.Activate();
    }

    private CrtSettingsWindow? _crtWindow;

    /// <summary>The picture tube's sliders: a running machine window follows them at once.</summary>
    private void ShowCrtSettings()
    {
        if (_crtWindow is not null)
        {
            _crtWindow.Activate();
            return;
        }
        _crtWindow = new CrtSettingsWindow();
        _crtWindow.Closed += (_, _) => _crtWindow = null;
        _crtWindow.Show(this);
    }

    // ── The profiler ─────────────────────────────────────────────────

    private void ShowProfiler()
    {
        if (_profiler is not null)
        {
            _profiler.Activate();
            return;
        }
        if (_map is null)
        {
            AddMessage("Run a program (F5) and the profiler shows where it spends its time.", Msg.Dim);
        }
        _profiler = new ProfilerWindow(_map ?? new ProgramMap(new AssemblyResult()));
        _profiler.GoToLine += (file, line) =>
        {
            Open(file);
            if (_docs.FirstOrDefault(d => d.Path == file) is { } doc) GoTo(doc, line);
        };
        _profiler.HeatChanged += ShowHeat;
        _profiler.Closed += (_, _) =>
        {
            _profiler = null;
            _session?.Send(new Nova68.Host.DebugCommand("profile"));
            ShowHeat();
        };
        _profiler.Show(this);
        StartProfiling();
    }

    private void StartProfiling()
    {
        if (_session is { Connected: true } && _map is not null)
            _session.Send(new Nova68.Host.DebugCommand("profile", Address: ProgramMap.LoadAddress, Length: (int)Math.Max(2, _map.Result.TextSize)));
    }

    /// <summary>The profiler's heat on the lines of the open files.</summary>
    private void ShowHeat()
    {
        var heat = _profiler?.Heat() ?? [];
        foreach (var d in _docs)
        {
            d.Heat.Set(d.Path is not null && heat.TryGetValue(d.Path, out var lines) ? lines : null);
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        }
    }

    private void ShowVideoWindow()
    {
        if (_videoWindow is null)
        {
            _videoWindow = new VideoWindow();
            _videoWindow.Closed += (_, _) =>
            {
                _videoWindow = null;
                _videoTimer.Stop();
            };
            _videoWindow.Show(this);
            _videoTimer.Start();
            if (_session is { Connected: true }) _session.Send(new Nova68.Host.DebugCommand("video"));
        }
        else _videoWindow.Activate();
    }

    private void ToggleBreakpoint()
    {
        if (Active is { } doc) doc.Breakpoints.Toggle(doc.Editor.TextArea.Caret.Line);
    }

    private void ClearBreakpoints()
    {
        foreach (var d in _docs)
            foreach (var line in d.Breakpoints.Lines.ToList())
                d.Breakpoints.Toggle(line);
    }

    // ── A Basic program's variables ──────────────────────────────────

    private static Nova68.Basic.BasicVariable Relocate(Nova68.Basic.BasicVariable v, uint baseAddress) =>
        v with { Address = baseAddress + v.Address };

    /// <summary>The variables, their addresses where the program is loaded.</summary>
    private List<Nova68.Basic.BasicVariable> Relocated(uint baseAddress) => [.. _variables.Select(v => Relocate(v, baseAddress))];

    private void RequestVariables(bool withArrays)
    {
        if (_session is not { Connected: true } || _debug.Variables.Count == 0 || !_debug.IsVisible) return;
        _session.Send(new Nova68.Host.DebugCommand("variables", Data: Nova68.Host.DebugJson.Write(_debug.Variables)));
        if (withArrays)
            foreach (var w in _arrayWindows) RequestArray(w);
    }

    private void RequestArray(ArrayWindow w) =>
        _session?.Send(new Nova68.Host.DebugCommand("array", Data: Nova68.Host.DebugJson.Write(w.Variable)));

    /// <summary>An array double-clicked among the variables: its elements in a window of their own.</summary>
    private void ShowArray(Nova68.Basic.BasicVariable variable)
    {
        if (_arrayWindows.FirstOrDefault(w => w.Variable.Name == variable.Name) is { } open)
        {
            open.Activate();
            RequestArray(open);
            return;
        }
        var window = new ArrayWindow(variable) { Paused = () => _paused };
        window.RefreshRequested += RequestArray;
        window.Edit += cmd => _session?.Send(cmd);
        window.Closed += (_, _) => _arrayWindows.Remove(window);
        _arrayWindows.Add(window);
        window.Show(this);
        RequestArray(window);
    }

    private void EndSession()
    {
        _session?.Dispose();
        _session = null;
        EndTest();
        _paused = false;
        _debug.IsVisible = false;
        _debug.ShowIdle();
        ShowExecution(null);
    }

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
