using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Platform.Storage;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>Small modal dialogs: a question with buttons, and a line of text.</summary>
public static class Dialogs
{
    /// <summary>Asks a question; returns the index of the chosen button, or −1 if the dialog was closed.</summary>
    public static async Task<int> Ask(Window owner, string title, string message, params string[] buttons)
    {
        var result = -1;
        var dialog = Make(title);
        var row = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right };
        for (var i = 0; i < buttons.Length; i++)
        {
            var index = i;
            var b = new Button { Content = buttons[i], IsDefault = i == 0, IsCancel = i == buttons.Length - 1, MinWidth = 90 };
            b.HorizontalContentAlignment = HorizontalAlignment.Center;
            b.Click += (_, _) =>
            {
                result = index;
                dialog.Close();
            };
            row.Children.Add(b);
        }
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 16,
            Children = { new TextBlock { Text = message, TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 420 }, row },
        };
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>Asks for a line of text; null if cancelled.</summary>
    public static async Task<string?> Prompt(Window owner, string title, string label, string initial = "")
    {
        string? result = null;
        var dialog = Make(title);
        var box = new TextBox { Text = initial, MinWidth = 260 };
        var ok = new Button { Content = "OK", IsDefault = true, MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };
        ok.Click += (_, _) =>
        {
            result = box.Text;
            dialog.Close();
        };
        cancel.Click += (_, _) => dialog.Close();
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 12,
            Children =
            {
                new TextBlock { Text = label }, box,
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right, Children = { ok, cancel } },
            },
        };
        dialog.Opened += (_, _) =>
        {
            box.Focus();
            box.SelectAll();
        };
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>
    /// New Basic App, New Assembler App, New Basic Game, New Assembler Game: the name and the folder its own folder is
    /// made in, in one dialog (Choose… for another folder), checked as they are typed: the name one an app or a game
    /// can have, the folder there, its folder not there yet. <paramref name="contents"/> says what goes in it, for a
    /// name. (name, the folder) or null if cancelled.
    /// </summary>
    public static Task<(string Name, string Parent)?> NewApp(Window owner, bool basic, string parent) =>
        NewFolder(owner, basic ? "New Basic App" : "New Assembler App", "Its name (its folder's, its files' and its window's):", "My App", parent,
            n => $"In it {n}{(basic ? $".bas and its window, {n}.form" : ".s")}; Run builds it and opens it in NovaOS.");

    public static Task<(string Name, string Parent)?> NewGame(Window owner, bool basic, string parent) =>
        NewFolder(owner, basic ? "New Basic Game" : "New Assembler Game", "Its name (its folder's, its file's and its title screen's):", "My Game", parent,
            n => $"In it {n}{(basic ? ".bas and its pictures, PNGs" : ".s and its pictures, .n68i")}; Run builds it and plays it.");

    public static async Task<(string Name, string Parent)?> NewFolder(Window owner, string title, string label, string initial, string parent,
        Func<string, string> contents)
    {
        (string, string)? result = null;
        var dialog = Make(title);
        var name = new TextBox { Text = initial, MinWidth = 360 };
        var where = new TextBox { Text = parent };
        var choose = new Button { Content = "Choose…", VerticalAlignment = VerticalAlignment.Stretch };
        var note = new TextBlock { TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 460, FontSize = 12, HorizontalAlignment = HorizontalAlignment.Left };
        var make = new Button { Content = "Make", IsDefault = true, MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };

        void Check()
        {
            var n = (name.Text ?? "").Trim();
            var p = (where.Text ?? "").Trim();
            var folder = p.Length > 0 && AppTemplate.Refuse(n) is null ? Path.Combine(p, n) : "";
            var why = AppTemplate.Refuse(n) is { } refused ? $"Not a name it can have: {refused}."
                : !Directory.Exists(p) ? "That folder is not there."
                : Directory.Exists(folder) || File.Exists(folder) ? $"“{n}” is there already, in that folder."
                : null;
            make.IsEnabled = why is null;
            note.Text = why ?? $"Its folder: {folder}\n{contents(n)}";
            if (why is null) note.ClearValue(TextBlock.ForegroundProperty);    // (null would be no colour at all: unseen)
            else note.Foreground = Palette.Brush(Palette.Readable(Palette.Panel, Palette.Error, Avalonia.Media.Colors.Red));
            note.Opacity = why is null ? 0.75 : 1;
        }
        name.TextChanged += (_, _) => Check();
        where.TextChanged += (_, _) => Check();
        choose.Click += async (_, _) =>
        {
            var start = Directory.Exists(where.Text) ? await dialog.StorageProvider.TryGetFolderFromPathAsync(where.Text!) : null;
            var picked = await dialog.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = "Where its folder is made", SuggestedStartLocation = start,
            });
            if (picked.Count > 0 && picked[0].TryGetLocalPath() is { } p) where.Text = p;
        };
        make.Click += (_, _) =>
        {
            result = ((name.Text ?? "").Trim(), (where.Text ?? "").Trim());
            dialog.Close();
        };
        cancel.Click += (_, _) => dialog.Close();
        var whereRow = new DockPanel { Children = { choose, where } };
        DockPanel.SetDock(choose, Dock.Right);
        choose.Margin = new Thickness(8, 0, 0, 0);
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 8,
            Children =
            {
                new TextBlock { Text = label }, name,
                new TextBlock { Text = "Where its folder is made:", Margin = new Thickness(0, 6, 0, 0) }, whereRow,
                note,
                new StackPanel
                {
                    Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right,
                    Margin = new Thickness(0, 6, 0, 0), Children = { make, cancel },
                },
            },
        };
        dialog.Opened += (_, _) =>
        {
            name.Focus();
            name.SelectAll();
        };
        Check();
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>
    /// File → Share as a Link: the program <paramref name="name"/> (<paramref name="source"/>, the one to run) and the
    /// files it reads (<paramref name="found"/>: each to tick, those it writes not ticked), the link they make and how
    /// long it is, those it reads from outside its folder named (they cannot go with it). → the link, and 0 to copy it,
    /// 1 to open it in the browser; null if closed.
    /// </summary>
    public static async Task<(string Link, int Action)?> Share(Window owner, string name, byte[] source, IReadOnlyList<ShareLink.Found> found,
        IReadOnlyList<string> outside)
    {
        (string, int)? result = null;
        var dialog = Make("Share as a Link");
        static string Size(long bytes) => bytes < 1024 ? $"{bytes} bytes" : FormattableString.Invariant($"{bytes / 1024.0:0.0} KB");
        var boxes = found.Select(f => new CheckBox
        {
            // (a TextBlock: a text as Content would take the _ in ship_W16_H16_B2.png as a key's mark)
            IsChecked = f.Chosen, Content = new TextBlock { Text = f.Path + "   " + Size(f.Size) + (f.Why is null ? "" : $"   ({f.Why})") },
        }).ToList();
        var length = new TextBlock { FontSize = 12, TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 480, HorizontalAlignment = HorizontalAlignment.Left };
        var link = "";
        void Remake()
        {
            var files = new List<(string, byte[])> { (name, source) };
            for (var i = 0; i < found.Count; i++)
                if (boxes[i].IsChecked == true)
                {
                    try { files.Add((found[i].Path, File.ReadAllBytes(found[i].FullPath))); }
                    catch (Exception e) when (e is IOException or UnauthorizedAccessException) { boxes[i].IsChecked = false; }
                }
            link = ShareLink.Make(files);
            length.Text = FormattableString.Invariant($"The link: {link.Length:N0} characters.")
                + (link.Length > ShareLink.LongLink ? " That is long: a mail or a chat may cut it off, and then it does not open. Leave out a big file, or send the folder instead." : "");
            if (link.Length > ShareLink.LongLink) length.Foreground = Palette.Brush(Palette.Readable(Palette.Panel, Palette.Highlight, Avalonia.Media.Colors.Orange));
            else length.ClearValue(TextBlock.ForegroundProperty);      // (null would be no colour at all: unseen)
        }
        foreach (var b in boxes) b.IsCheckedChanged += (_, _) => Remake();
        Remake();

        var copy = new Button { Content = "Copy Link", IsDefault = true, MinWidth = 100 };
        var open = new Button { Content = "Open in the Browser", MinWidth = 100 };
        var close = new Button { Content = "Close", IsCancel = true, MinWidth = 80 };
        copy.Click += (_, _) => { result = (link, 0); dialog.Close(); };
        open.Click += (_, _) => { result = (link, 1); dialog.Close(); };
        close.Click += (_, _) => dialog.Close();
        var list = new StackPanel { Spacing = 4, Margin = new Thickness(8, 0, 0, 0) };
        list.Children.Add(new TextBlock { Text = $"{name}   {Size(source.Length)}   (the program)" });
        foreach (var b in boxes) list.Children.Add(b);
        var panel = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 10, MaxWidth = 560,
            Children =
            {
                new TextBlock
                {
                    Text = $"A link that opens {name} in Nova 68 in the browser, builds it and runs it. The program is in the link itself: "
                        + "nothing is sent anywhere until you send the link to someone.",
                    TextWrapping = Avalonia.Media.TextWrapping.Wrap,
                },
                new TextBlock { Text = found.Count == 0 ? "In it:" : "In it (the files it reads, beside it):" },
                list,
            },
        };
        if (outside.Count > 0)
            panel.Children.Add(new TextBlock
            {
                Text = "Not in it, outside its folder: " + string.Join(", ", outside), FontSize = 12, Opacity = 0.75,
                TextWrapping = Avalonia.Media.TextWrapping.Wrap,
            });
        panel.Children.Add(length);
        panel.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 6, 0, 0), Children = { copy, open, close },
        });
        dialog.Content = panel;
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>Find in Files: the text to look for in <paramref name="folder"/>'s files, and whether its
    /// letters' case must be the same; (null, …) if cancelled.</summary>
    public static async Task<(string? Text, bool MatchCase)> FindInFiles(Window owner, string folder, string initial, bool matchCase)
    {
        string? result = null;
        var dialog = Make("Find in Files");
        var box = new TextBox { Text = initial, MinWidth = 320 };
        var exact = new CheckBox { Content = "Match case", IsChecked = matchCase };
        var ok = new Button { Content = "Find", IsDefault = true, MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };
        ok.Click += (_, _) =>
        {
            result = box.Text;
            dialog.Close();
        };
        cancel.Click += (_, _) => dialog.Close();
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 12,
            Children =
            {
                new TextBlock { Text = $"Look for this in every text file in {folder} and the folders in it:" }, box, exact,
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right, Children = { ok, cancel } },
            },
        };
        dialog.Opened += (_, _) =>
        {
            box.Focus();
            box.SelectAll();
        };
        await dialog.ShowDialog(owner);
        return (result, exact.IsChecked == true);
    }

    /// <summary>One of <paramref name="items"/> chosen (its place among them), or null: a field whose
    /// letters keep those that have them, a list under it; Return or a double-click chooses, Up and Down
    /// move in the list.</summary>
    public static async Task<int?> Choose(Window owner, string title, IReadOnlyList<(string Name, string Kind)> items)
    {
        int? result = null;
        var dialog = Make(title);
        dialog.SizeToContent = SizeToContent.Manual;
        dialog.Width = 380;
        dialog.Height = 420;
        dialog.CanResize = true;
        var box = new TextBox { Watermark = "Letters of its name" };
        var list = new ListBox();
        var shown = new List<int>();
        void Fill()
        {
            var typed = box.Text ?? "";
            shown.Clear();
            for (var i = 0; i < items.Count; i++)
                if (items[i].Name.Contains(typed, StringComparison.OrdinalIgnoreCase)) shown.Add(i);
            shown.Sort((a, b) =>
            {
                var sa = items[a].Name.StartsWith(typed, StringComparison.OrdinalIgnoreCase);
                var sb = items[b].Name.StartsWith(typed, StringComparison.OrdinalIgnoreCase);
                return sa == sb ? a.CompareTo(b) : sa ? -1 : 1;
            });
            list.ItemsSource = shown.Select(i => $"{items[i].Name}   ({items[i].Kind})").ToList();
            list.SelectedIndex = shown.Count > 0 ? 0 : -1;
        }
        void Done()
        {
            if (list.SelectedIndex >= 0 && list.SelectedIndex < shown.Count) result = shown[list.SelectedIndex];
            dialog.Close();
        }
        box.TextChanged += (_, _) => Fill();
        box.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Down && list.SelectedIndex < shown.Count - 1) list.SelectedIndex++;
            else if (e.Key == Key.Up && list.SelectedIndex > 0) list.SelectedIndex--;
            else if (e.Key == Key.Enter) Done();
            else if (e.Key == Key.Escape) dialog.Close();
            else return;
            if (list.SelectedItem is { } item) list.ScrollIntoView(item);
            e.Handled = true;
        };
        list.DoubleTapped += (_, _) => Done();
        list.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Enter) Done();
            else if (e.Key == Key.Escape) dialog.Close();
        };
        var grid = new Grid { RowDefinitions = new RowDefinitions("Auto,*"), Margin = new Thickness(12) };
        Grid.SetRow(list, 1);
        list.Margin = new Thickness(0, 8, 0, 0);
        grid.Children.Add(box);
        grid.Children.Add(list);
        dialog.Content = grid;
        Fill();
        dialog.Opened += (_, _) => box.Focus();
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>
    /// When the breakpoint on a line stops: only when a condition holds (empty: always), from its nth time on (1: each
    /// time). <paramref name="check"/> says what is wrong with a condition as it is typed (null: nothing), and OK waits
    /// for one it takes. (the condition or null, the time) or null if cancelled.
    /// </summary>
    public static async Task<(string? When, int From)?> BreakpointCondition(Window owner, string where, string? when, int from,
        Func<string, string?> check)
    {
        (string?, int)? result = null;
        var dialog = Make("When the Breakpoint Stops");
        var box = new TextBox { Text = when ?? "", MinWidth = 380, FontFamily = Palette.Mono, Watermark = "always" };
        var times = new NumericUpDown { Value = Math.Max(1, from), Minimum = 1, Maximum = 1_000_000, Increment = 1, FormatString = "0", Width = 130 };
        var error = new TextBlock { TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 420, Foreground = Palette.Brush(Palette.Error), FontSize = 12 };
        var ok = new Button { Content = "OK", IsDefault = true, MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };
        void Check()
        {
            var text = (box.Text ?? "").Trim();
            var wrong = text.Length == 0 ? null : check(text);
            error.Text = wrong is null ? "" : $"Not yet: {wrong}.";
            ok.IsEnabled = wrong is null;
        }
        box.TextChanged += (_, _) => Check();
        ok.Click += (_, _) =>
        {
            var text = (box.Text ?? "").Trim();
            result = (text.Length == 0 ? null : text, (int)(times.Value ?? 1));
            dialog.Close();
        };
        cancel.Click += (_, _) => dialog.Close();
        var hint = new TextBlock
        {
            Text = "Registers, memory and the program's names compared, joined by and, or:\n"
                + "d0 = 5     d1.w < 0     (a0).b = 0     4(a1).w != $FFFF     score > 10 and lives = 0",
            FontSize = 12, Opacity = 0.7, TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 420,
        };
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 10,
            Children =
            {
                new TextBlock { Text = $"The breakpoint at {where} stops only when this holds (empty: always):" }, box, hint, error,
                new StackPanel
                {
                    Orientation = Orientation.Horizontal, Spacing = 8,
                    Children = { new TextBlock { Text = "and from its", VerticalAlignment = VerticalAlignment.Center }, times,
                        new TextBlock { Text = "th time on (1: every time).", VerticalAlignment = VerticalAlignment.Center } },
                },
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right, Children = { ok, cancel } },
            },
        };
        dialog.Opened += (_, _) =>
        {
            Check();
            box.Focus();
            box.SelectAll();
        };
        await dialog.ShowDialog(owner);
        return result;
    }

    /// <summary>
    /// Stop When: the condition the machine is to stop when it comes to hold, wherever (empty or Never: none), and
    /// whether it is tested in the ROM's routines too, as it is typed checked by <paramref name="check"/>. (the
    /// condition or null, everywhere) or null if cancelled.
    /// </summary>
    public static async Task<(string? When, bool Everywhere)?> StopWhen(Window owner, string? when, bool everywhere, Func<string, string?> check)
    {
        (string?, bool)? result = null;
        var dialog = Make("Stop When");
        var box = new TextBox { Text = when ?? "", MinWidth = 420, FontFamily = Palette.Mono, Watermark = "d0 = 1232" };
        var rom = new CheckBox { Content = new TextBlock { Text = "In the ROM's routines and interrupts too (they use the registers for a while)" }, IsChecked = everywhere };
        var error = new TextBlock { TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 460, Foreground = Palette.Brush(Palette.Error), FontSize = 12 };
        var ok = new Button { Content = "OK", IsDefault = true, MinWidth = 80 };
        var never = new Button { Content = "Never", MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };
        ToolTip.SetTip(never, "Stop When no longer");
        void Check()
        {
            var text = (box.Text ?? "").Trim();
            var wrong = text.Length == 0 ? null : check(text);
            error.Text = wrong is null ? "" : $"Not yet: {wrong}.";
            ok.IsEnabled = wrong is null;
        }
        box.TextChanged += (_, _) => Check();
        ok.Click += (_, _) =>
        {
            var text = (box.Text ?? "").Trim();
            result = (text.Length == 0 ? null : text, rom.IsChecked == true);
            dialog.Close();
        };
        never.Click += (_, _) =>
        {
            result = (null, rom.IsChecked == true);
            dialog.Close();
        };
        cancel.Click += (_, _) => dialog.Close();
        dialog.Content = new StackPanel
        {
            Margin = new Thickness(20), Spacing = 10,
            Children =
            {
                new TextBlock { Text = "The machine stops wherever this comes to hold, right after the instruction that made it:" }, box,
                new TextBlock
                {
                    Text = "As a breakpoint's conditions, and a value that changes:\n"
                        + "d0 = 1232      a0.w = $FFFF      (score).l > 99\n"
                        + "lives changes      (a0).b changes and d1 = 0",
                    FontSize = 12, Opacity = 0.7, TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 460,
                },
                error, rom,
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, HorizontalAlignment = HorizontalAlignment.Right, Children = { ok, never, cancel } },
            },
        };
        dialog.Opened += (_, _) =>
        {
            Check();
            box.Focus();
            box.SelectAll();
        };
        await dialog.ShowDialog(owner);
        return result;
    }

    private static Window Make(string title) => new()
    {
        Title = title,
        SizeToContent = SizeToContent.WidthAndHeight,
        CanResize = false,
        WindowStartupLocation = WindowStartupLocation.CenterOwner,
        ShowInTaskbar = false,
    };
}

/// <summary>An ICommand from a delegate, for menus and key bindings.</summary>
public sealed class Command(Action run) : System.Windows.Input.ICommand
{
    public event EventHandler? CanExecuteChanged { add { } remove { } }
    public bool CanExecute(object? parameter) => true;
    public void Execute(object? parameter) => run();
}

/// <summary>
/// The save panel, alike on every computer. A Mac's adds the extension of the type chosen in it to the name it is
/// given, or that is typed in it, again even when the name ends with it, for a type the Mac does not know (.bas,
/// .form, .amosmap, .amosinst, .amostrk): untitled.bas became untitled.bas.bas; and as it was asked it may leave the
/// extension out. There it is given the name without its type's extension (the type chosen as the name's, the
/// default extension left out: Avalonia would choose each type whose extension it ends with, "bas" the assembler's
/// "s" too). What it gives is made right everywhere (<see cref="Fix"/>): an extension twice once, none the type's,
/// asked about first when that changes it to a file that is there.
/// </summary>
public static class SavePanel
{
    public static async Task<string?> Ask(Window owner, FilePickerSaveOptions options, bool? mac = null)
    {
        mac ??= OperatingSystem.IsMacOS();
        var type = options.SuggestedFileType;
        var defaultExtension = options.DefaultExtension;
        if (options.SuggestedFileName is { } name && mac == true)
        {
            var ext = Path.GetExtension(name);
            var named = (options.FileTypeChoices ?? []).FirstOrDefault(t => (t.Patterns ?? []).Contains("*" + ext, StringComparer.OrdinalIgnoreCase));
            if (ext.Length > 1 && named is not null)
            {
                options.SuggestedFileName = name[..^ext.Length];
                type ??= options.SuggestedFileType = named;
            }
            if (options.SuggestedFileType is not null) options.DefaultExtension = null;
        }
        type ??= options.FileTypeChoices?.FirstOrDefault();
        var path = (await owner.StorageProvider.SaveFilePickerAsync(options))?.TryGetLocalPath();
        if (path is null) return null;
        var wanted = (type?.Patterns ?? []).FirstOrDefault(p => p.StartsWith("*.", StringComparison.Ordinal) && p.Length > 2)?[1..]
            ?? (defaultExtension is { Length: > 0 } d ? "." + d.TrimStart('.') : null);
        var known = (options.FileTypeChoices ?? []).SelectMany(t => t.Patterns ?? []).Where(p => p.StartsWith("*.", StringComparison.Ordinal)).Select(p => p[1..]).ToList();
        var fixedPath = Fix(path, wanted, known);
        if (fixedPath != path && File.Exists(fixedPath)
            && await Dialogs.Ask(owner, options.Title ?? "Save", $"{Path.GetFileName(fixedPath)} is there already. Replace it?", "Replace", "Cancel") != 0)
            return null;
        return fixedPath;
    }

    /// <summary>The path a save panel gave, made right: an extension twice (<c>program.bas.bas</c>) once; one that is
    /// none of the panel's types' (<paramref name="known"/>; none at all, or <c>game v1.2</c>) followed by
    /// <paramref name="extension"/>, the type's (".bas"); any other as it is.</summary>
    public static string Fix(string path, string? extension, IReadOnlyCollection<string>? known = null)
    {
        var ext = Path.GetExtension(path);
        var stem = Path.GetFileNameWithoutExtension(path);
        if (ext.Length > 1 && stem.Length > ext.Length && Path.GetExtension(stem).Equals(ext, StringComparison.OrdinalIgnoreCase))
            return path[..^ext.Length];     // (the rest as it was given: its separators every computer's own)
        known ??= extension is null ? [] : [extension];
        var mine = ext.Length > 1 && known.Contains(ext, StringComparer.OrdinalIgnoreCase);
        return !mine && extension is { Length: > 1 } && Path.GetFileName(path).Length > 0 && !(ext.Length > 1 && known.Count == 0)
            ? path + extension : path;
    }
}
