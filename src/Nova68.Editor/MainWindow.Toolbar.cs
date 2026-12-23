using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Nova68.Editor;

// The toolbar, Open Recent and the start page.
public sealed partial class MainWindow
{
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
}
