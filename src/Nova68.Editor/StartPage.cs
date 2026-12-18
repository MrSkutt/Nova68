using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;

namespace Nova68.Editor;

/// <summary>What the start page's rows do: the editor's own commands.</summary>
public sealed record StartActions(
    Action NewAssembler, Action NewBasic, Action NewBasicApp, Action NewAssemblerApp, Action NewBasicGame, Action NewAssemblerGame,
    Action OpenFile, Action OpenFolder, Action StartMachine,
    Action Manual, Action Shortcuts, Action GitHub,
    Action<string> OpenPath, Action<string> OpenProject);

/// <summary>
/// The start page, in a tab of its own when no file is open (and Help → Start Page): a new program or app,
/// a file or a folder opened, the files and folders opened last, the examples, the manual, and a tip.
/// Made again when it is shown, when the theme changes and when the recent files change.
/// </summary>
public sealed class StartPage
{
    private readonly StartActions _do;
    private readonly Func<IReadOnlyList<string>> _files, _folders;
    private readonly List<(string Group, List<string> Files)> _examples;
    private readonly string _mod = OperatingSystem.IsMacOS() ? "Cmd" : "Ctrl";
    private int _tip = Random.Shared.Next(Tips.Length);
    private static Bitmap? _logo;

    private const int FilesShown = 7, FoldersShown = 3;

    // A tip each time the page is shown ({mod}: Cmd on a Mac, Ctrl elsewhere)
    private static readonly string[] Tips =
    [
        "Write ; test: d0=7 d1=6 => d0=42 above a routine's label, and {mod}+T runs it. Shift+{mod}+T follows it in the debugger.",
        "A program's tests run as you save: the status bar turns green or red, and the lines no test ran fade.",
        "Paused, Shift+F11 steps back: the machine as it was before the last instruction.",
        "Select some lines of assembler: the status bar counts their cycles on the 68040.",
        "{mod}+click a label to go where it is made, and {mod}+[ to come back. Shift+F12 lists where it is used.",
        "F2 renames a label everywhere it is used.",
        "The outline beside the code ({mod}+7) lists the file's headings and routines; type in its filter to find one.",
        "Alt+Up and Alt+Down move the lines; {mod}+D duplicates them.",
        "Edit → Align Columns ({mod}+Alt+L) puts the labels, instructions, operands and comments in Devpac's columns.",
        "Graphics → Font Editor draws a font of your own; Basic's FONT LOAD and FONT draw TEXT with it.",
        "The profiler (Shift+{mod}+R) shows where the program spends its frame.",
        "Debug → Watch Writes To… (Shift+F9) stops the program when it writes to an address.",
        "Debug → Stop When… (Alt+F9) stops the program wherever d0 becomes 1232, or a value changes: right after the line that did it.",
        "NovaOS's editor's keys work here too, Devpac's: Alt+A assembles, Alt+X runs.",
        "F1 tells what the word at the caret is: an instruction and its cycles, a ROM call, a Basic command.",
        "Paused, Shift+F8 steps back to the start of the frame, then a frame at a time.",
        "The tracker (Shift+{mod}+K) writes songs for the synth's 32 voices, played by the ROM.",
    ];

    public StartPage(StartActions actions, Func<IReadOnlyList<string>> files, Func<IReadOnlyList<string>> folders,
        List<(string Group, List<string> Files)> examples)
    {
        _do = actions;
        _files = files;
        _folders = folders;
        _examples = examples;
    }

    /// <summary>The page, in a scroller as tall as it needs.</summary>
    public ScrollViewer View { get; } = new() { HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Disabled };

    /// <summary>The next tip, for the next time the page is shown.</summary>
    public void NextTip() => _tip = (_tip + 1) % Tips.Length;

    /// <summary>The page made again: in the theme's colours, with the files opened last.</summary>
    public void Refresh()
    {
        View.Background = Palette.Brush(Palette.Background);
        View.Content = Make();
    }

    private Control Make()
    {
        var t = Palette.Theme;
        var text = Palette.Brush(Palette.Text);
        var dim = Palette.Brush(Palette.Mix(Palette.Text, Palette.Background, 0.42));
        var accent = Palette.Brush(Palette.Readable(t.EditorBg, t.Accent, t.EditorFg));

        TextBlock Head(string title, double top = 0) => new()
        {
            Text = title, FontSize = 11, FontWeight = FontWeight.SemiBold, LetterSpacing = 0.8, Foreground = dim,
            Margin = new Thickness(10, top, 0, 6),
        };

        Button Row(string icon, string label, string? more, string? tip, Action click)
        {
            var line = new DockPanel { LastChildFill = true };
            var picture = Icons.Make(icon, accent, 16);
            picture.Margin = new Thickness(0, 0, 12, 0);
            line.Children.Add(Docked(picture, Dock.Left));
            if (more is not null)
                line.Children.Add(Docked(new TextBlock
                {
                    Text = more, Foreground = dim, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(12, 0, 0, 0),
                }, Dock.Right));
            line.Children.Add(new TextBlock { Text = label, Foreground = text, FontSize = 13.5, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis });
            var b = new Button { Content = line };
            b.Classes.Add("startlink");
            if (tip is not null) ToolTip.SetTip(b, tip);
            b.Click += (_, _) => click();
            return b;
        }

        // A recent file or folder: its name, and where it is, dimmed
        Button Recent(string icon, string path, Action<string> open)
        {
            var trimmed = path.TrimEnd('/', '\\');
            var name = System.IO.Path.GetFileName(trimmed) + (icon == "folder" ? "/" : "");
            var where = Short(System.IO.Path.GetDirectoryName(trimmed) ?? "");
            var picture = Icons.Make(icon, dim, 16);
            picture.Margin = new Thickness(0, 0, 12, 0);
            var line = new DockPanel
            {
                Children =
                {
                    Docked(picture, Dock.Left),
                    Docked(new TextBlock { Text = name, Foreground = text, FontSize = 13.5, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 10, 0) }, Dock.Left),
                    new TextBlock { Text = where, Foreground = dim, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.PathSegmentEllipsis },
                },
            };
            var b = new Button { Content = line };
            b.Classes.Add("startlink");
            ToolTip.SetTip(b, path);
            b.Click += (_, _) => open(path);
            return b;
        }

        // ── The head: the machine's picture, its name, what it is ──
        _logo ??= typeof(StartPage).Assembly.GetManifestResourceStream("Nova68.Icon") is { } stream ? new Bitmap(stream) : null;
        var version = typeof(StartPage).Assembly.GetName().Version?.ToString(3) ?? "";
        var head = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 16, Margin = new Thickness(10, 0, 0, 26) };
        if (_logo is not null) head.Children.Add(new Image { Source = _logo, Width = 64, Height = 64 });
        head.Children.Add(new StackPanel
        {
            VerticalAlignment = VerticalAlignment.Center, Spacing = 2,
            Children =
            {
                new TextBlock { Text = "Nova 68", FontSize = 30, FontWeight = FontWeight.SemiBold, Foreground = text },
                new TextBlock { Text = $"A home computer that never existed · {version}", FontSize = 13, Foreground = dim },
            },
        });

        // ── Left: making and opening; learning ──
        var shift = $"Shift+{_mod}";
        var left = new StackPanel
        {
            Children =
            {
                Head("START"),
                Row("new", "New Assembler Program", $"{_mod}+N", "A program in 68000 assembler, from NovaOS's template", _do.NewAssembler),
                Row("new", "New Basic Program", $"{shift}+N", "A program in Nova 68 Basic", _do.NewBasic),
                Row("app", "New Assembler App…", null, "An app NovaOS opens in a window, in a folder of its own", _do.NewAssemblerApp),
                Row("app", "New Basic App…", null, "An app NovaOS opens in a window, written in Basic", _do.NewBasicApp),
                Row("game", "New Assembler Game…", null, "A game to make your own: a ship, stars, rocks, points, sound, game over", _do.NewAssemblerGame),
                Row("game", "New Basic Game…", null, "The same game in Basic, its pictures PNGs to draw over", _do.NewBasicGame),
                Row("open", "Open File…", $"{_mod}+O", null, _do.OpenFile),
                Row("folder", "Open Folder…", $"{shift}+O", "A folder as the project: its files on the left", _do.OpenFolder),
                Row("machine", "Start the Machine", null, "Nova 68 with NovaOS, nothing loaded", _do.StartMachine),
                Head("LEARN", 18),
                Row("book", "The Manual", null, "The manual's PDF", _do.Manual),
                Row("keyboard", "Keyboard Shortcuts", null, null, _do.Shortcuts),
                Row("link", "Nova 68 on GitHub", null, "The source, the releases, and where to tell of a problem", _do.GitHub),
            },
        };

        // ── Right: opened last; the examples ──
        var right = new StackPanel { Children = { Head("RECENT") } };
        var files = _files().Take(FilesShown).ToList();
        var folders = _folders().Take(FoldersShown).ToList();
        foreach (var f in files) right.Children.Add(Recent(f.EndsWith(".bas", StringComparison.OrdinalIgnoreCase) ? "basic" : "file", f, _do.OpenPath));
        if (files.Count == 0)
            right.Children.Add(new TextBlock
            {
                Text = "The files you open are listed here.", Foreground = dim, FontSize = 13, Margin = new Thickness(10, 4, 0, 4),
            });
        if (folders.Count > 0)
        {
            right.Children.Add(Head("FOLDERS", 18));
            foreach (var d in folders) right.Children.Add(Recent("folder", d, _do.OpenProject));
        }

        // ── A tip ──
        var tipText = Tips[_tip].Replace("{mod}", _mod);
        right.Children.Add(new Border
        {
            Background = Palette.Brush(Palette.Mix(Palette.Background, Palette.Text, 0.05)),
            CornerRadius = new CornerRadius(8), Padding = new Thickness(14, 10), Margin = new Thickness(10, 22, 0, 0),
            Child = new DockPanel
            {
                Children =
                {
                    Docked(new TextBlock { Text = "Tip", FontWeight = FontWeight.SemiBold, Foreground = accent, FontSize = 13, Margin = new Thickness(0, 0, 12, 0) }, Dock.Left),
                    new TextBlock { Text = tipText, Foreground = text, FontSize = 13, TextWrapping = TextWrapping.Wrap },
                },
            },
        });

        var columns = new Grid { ColumnDefinitions = new ColumnDefinitions("*,40,*") };
        Grid.SetColumn(left, 0);
        Grid.SetColumn(right, 2);
        columns.Children.AddRange([left, right]);

        var page = new StackPanel { Children = { head, columns } };

        // ── The examples, as chips: a click opens one ──
        if (_examples.Count > 0)
        {
            page.Children.Add(Head("EXAMPLES", 24));
            foreach (var (group, list) in _examples)
            {
                if (list.Count == 0) continue;
                var row = new DockPanel { Margin = new Thickness(10, 2, 0, 8) };
                var name = new TextBlock
                {
                    Text = group.Replace("_", ""), Foreground = dim, FontSize = 12.5, Width = 84,
                    VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 5, 0, 0),
                };
                DockPanel.SetDock(name, Dock.Left);
                var chips = new WrapPanel();
                foreach (var file in list)
                {
                    var f = file;
                    var chip = new Button { Content = System.IO.Path.GetFileNameWithoutExtension(f), Margin = new Thickness(0, 0, 6, 6) };
                    chip.Classes.Add("startchip");
                    ToolTip.SetTip(chip, Short(f));
                    chip.Click += (_, _) => _do.OpenPath(f);
                    chips.Children.Add(chip);
                }
                row.Children.AddRange([name, chips]);
                page.Children.Add(row);
            }
        }

        return new Border
        {
            MaxWidth = 920, HorizontalAlignment = HorizontalAlignment.Center,
            Padding = new Thickness(36, 30, 46, 30),
            Child = page,
        };
    }

    private static Control Docked(Control control, Dock dock)
    {
        DockPanel.SetDock(control, dock);
        return control;
    }

    // A path with the home folder as ~
    private static string Short(string path)
    {
        var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return home.Length > 1 && path.StartsWith(home, StringComparison.Ordinal) ? "~" + path[home.Length..] : path;
    }
}
