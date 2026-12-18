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
    /// New Basic App / New Assembler App: the app's name and the folder its own folder is made in, in one dialog
    /// (Choose… for another folder), checked as they are typed: the name one an app can have, the folder there,
    /// the app's folder not there yet. (name, the folder) or null if cancelled.
    /// </summary>
    public static async Task<(string Name, string Parent)?> NewApp(Window owner, bool basic, string parent)
    {
        (string, string)? result = null;
        var dialog = Make(basic ? "New Basic App" : "New Assembler App");
        var name = new TextBox { Text = "My App", MinWidth = 360 };
        var where = new TextBox { Text = parent };
        var choose = new Button { Content = "Choose…", VerticalAlignment = VerticalAlignment.Stretch };
        var note = new TextBlock { TextWrapping = Avalonia.Media.TextWrapping.Wrap, MaxWidth = 460, FontSize = 12 };
        var make = new Button { Content = "Make", IsDefault = true, MinWidth = 80 };
        var cancel = new Button { Content = "Cancel", IsCancel = true, MinWidth = 80 };

        void Check()
        {
            var n = (name.Text ?? "").Trim();
            var p = (where.Text ?? "").Trim();
            var folder = p.Length > 0 && AppTemplate.Refuse(n) is null ? Path.Combine(p, n) : "";
            var why = AppTemplate.Refuse(n) is { } refused ? $"Not an app's name: {refused}."
                : !Directory.Exists(p) ? "That folder is not there."
                : Directory.Exists(folder) || File.Exists(folder) ? $"“{n}” is there already, in that folder."
                : null;
            make.IsEnabled = why is null;
            note.Text = why ?? $"Its folder: {folder}\nIn it {n}{(basic ? $".bas and its window, {n}.form" : ".s")}; Run builds it and opens it in NovaOS.";
            note.Foreground = why is null ? null : Palette.Brush(Palette.Readable(Palette.Panel, Palette.Error, Avalonia.Media.Colors.Red));
            note.Opacity = why is null ? 0.75 : 1;
        }
        name.TextChanged += (_, _) => Check();
        where.TextChanged += (_, _) => Check();
        choose.Click += async (_, _) =>
        {
            var start = Directory.Exists(where.Text) ? await dialog.StorageProvider.TryGetFolderFromPathAsync(where.Text!) : null;
            var picked = await dialog.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
            {
                Title = "Where the app's folder is made", SuggestedStartLocation = start,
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
                new TextBlock { Text = "Its name (its folder's, its files' and its window's):" }, name,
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
