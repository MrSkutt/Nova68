using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Platform.Storage;

namespace Nova68.Editor;

// The menus and their keys, the help, the themes and the examples.
public sealed partial class MainWindow
{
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
                        Item("Export for the _Web…", () => _ = ExportWeb()),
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
                        Item("_Pack the Program", () => _ = PackProgram()),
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
              {cmd}+S             a screenshot
              {cmd}+R             a recording, and stop
              (with NovaOS running: Alt+{cmd}; its own are in NovaOS → Keyboard Shortcuts)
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
    /// HD/examples/asm/name/name.s and HD/examples/basic/*.bas, grouped by language, and the steps of the manual's
    /// Your First Game (basic/firstgame).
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
                {
                    var steps = System.IO.Path.Combine(basic, "firstgame");
                    var all = Directory.GetFiles(basic, "*.bas", SearchOption.AllDirectories).Order().ToLookup(f => System.IO.Path.GetDirectoryName(f) == steps);
                    groups.Add(("_Basic", all[false].ToList()));
                    if (all[true].Any()) groups.Add(("_First Game", all[true].ToList()));
                }
                return groups;
            }
            dir = System.IO.Path.GetDirectoryName(dir);
        }
        return [];
    }
}
