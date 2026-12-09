using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Templates;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;

namespace Nova68.Editor.Project;

/// <summary>A file or a folder in the project's tree; a folder reads its contents when they are first wanted.</summary>
public sealed class FileNode(string path, bool folder)
{
    private List<FileNode>? _children;

    public string Path { get; } = path;
    public bool IsFolder { get; } = folder;
    public string Name => System.IO.Path.GetFileName(Path.TrimEnd('/', '\\')) is { Length: > 0 } n ? n : Path;

    public IReadOnlyList<FileNode> Children => _children ??= IsFolder ? Read(Path) : [];

    /// <summary>The folders first, then the files, by name; hidden ones and build output left out.</summary>
    public static List<FileNode> Read(string folder)
    {
        static bool Shown(string name) => !name.StartsWith('.') && name is not ("bin" or "obj" or "node_modules") && name != ".DS_Store";
        try
        {
            return
            [
                .. Directory.GetDirectories(folder).Where(d => Shown(System.IO.Path.GetFileName(d)))
                    .Order(StringComparer.OrdinalIgnoreCase).Select(d => new FileNode(d, true)),
                .. Directory.GetFiles(folder).Where(f => Shown(System.IO.Path.GetFileName(f)))
                    .Order(StringComparer.OrdinalIgnoreCase).Select(f => new FileNode(f, false)),
            ];
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return [];
        }
    }
}

/// <summary>
/// The project folder on the left: its files as a tree. A double-click (or Return) opens a
/// file: source and text in the editor, pictures, Markdown, PDFs, sounds, programs and the
/// rest in the preview.
/// </summary>
public sealed class ProjectPanel : DockPanel
{
    private readonly TreeView _tree = new();
    private readonly TextBlock _title = new() { FontWeight = FontWeight.SemiBold, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly Border _head;

    public string? Folder { get; set; }

    /// <summary>A file chosen to open.</summary>
    public event Action<string>? OpenFile;

    /// <summary>The panel's close button.</summary>
    public event Action? CloseRequested;

    public ProjectPanel()
    {
        var refresh = new Button { Content = "⟳", Padding = new Thickness(6, 1), FontSize = 12 };
        ToolTip.SetTip(refresh, "Read the folder again");
        refresh.Click += (_, _) => Refresh();
        var close = new Button { Content = "✕", Padding = new Thickness(6, 1), FontSize = 12 };
        ToolTip.SetTip(close, "Close the folder");
        close.Click += (_, _) => CloseRequested?.Invoke();
        var head = new DockPanel { Margin = new Thickness(8, 6) };
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 2, Children = { refresh, close } };
        DockPanel.SetDock(buttons, Dock.Right);
        head.Children.AddRange([buttons, _title]);
        _head = new Border { Child = head };
        DockPanel.SetDock(_head, Dock.Top);

        _tree.ItemTemplate = new FuncTreeDataTemplate<FileNode>((node, _) => Row(node), node => node.Children);
        _tree.DoubleTapped += (_, _) => Choose();
        _tree.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            Choose();
            e.Handled = true;
        };
        Children.AddRange([_head, _tree]);
        Palette.Changed += ApplyTheme;
        ApplyTheme();
    }

    public void Show(string folder)
    {
        Folder = folder;
        _title.Text = System.IO.Path.GetFileName(folder.TrimEnd('/', '\\'));
        ToolTip.SetTip(_title, folder);
        Refresh();
    }

    public void Refresh()
    {
        if (Folder is null) return;
        _tree.ItemsSource = FileNode.Read(Folder);
    }

    private void Choose()
    {
        if (_tree.SelectedItem is FileNode { IsFolder: false } node) OpenFile?.Invoke(node.Path);
        else if (_tree.SelectedItem is FileNode { IsFolder: true } && _tree.TreeContainerFromItem(_tree.SelectedItem) is TreeViewItem item)
            item.IsExpanded = !item.IsExpanded;
    }

    private static Control Row(FileNode node)
    {
        var ext = System.IO.Path.GetExtension(node.Path).ToLowerInvariant();
        var (glyph, colour) = node.IsFolder ? ("", Palette.PanelDim)
            : ext switch
            {
                ".s" or ".i" or ".asm" or ".bas" => ("◆", Palette.Highlight),
                ".n68" => ("▶", Palette.Ok),
                ".png" or ".jpg" or ".jpeg" or ".gif" or ".bmp" or ".svg" => ("▣", Palette.PanelText),
                ".md" or ".pdf" or ".txt" => ("≡", Palette.PanelText),
                _ => ("·", Palette.PanelDim),
            };
        return new StackPanel
        {
            Orientation = Orientation.Horizontal, Spacing = 6,
            Children =
            {
                new TextBlock { Text = glyph, Width = 12, FontSize = 11, Foreground = Palette.Brush(colour), VerticalAlignment = VerticalAlignment.Center },
                new TextBlock { Text = node.Name, FontSize = 12.5, FontWeight = node.IsFolder ? FontWeight.SemiBold : FontWeight.Normal },
            },
        };
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        _tree.Foreground = Palette.Brush(Palette.PanelText);
        _title.Foreground = Palette.Brush(Palette.PanelText);
        _head.BorderBrush = Palette.Brush(Palette.Border);
        _head.BorderThickness = new Thickness(0, 0, 0, 1);
        Refresh();
    }
}
