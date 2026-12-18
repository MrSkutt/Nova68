using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;

namespace Nova68.Editor.Graphics;

/// <summary>
/// Graphics → Sprite Editor: pictures drawn pixel by pixel, a frame at a time, as SPRITE LOAD,
/// IMAGE LOAD and TILE LOAD read them. The tools of AMOS Like Basic's sprite editor (pencil, line,
/// box, ellipse, fill and picker, drawing mirrored, the frames played as an animation) and those of
/// NovaOS's Paint: the spray, a brush taken from the picture, polygons, curves, text in the
/// machine's fonts, the grid, the spare page and the picture magnified beside it.
/// Saved as a PNG in the same layout; exported for assembler as palette indices and colours.
/// </summary>
public sealed class SpriteEditorWindow : Window
{
    private enum Tool { Pencil, Line, Box, Ellipse, Polygon, Curve, Fill, Spray, Brush, Text, Picker }

    private readonly Func<(string Text, string? Path)> _program;
    private SpriteSheet _sheet = new(32, 32);
    private int _frame;
    private Tool _tool = Tool.Pencil;
    private uint _colour = 0xFFE04040;
    private bool _dirty;

    // drawing
    private int _x0, _y0, _lastX, _lastY;
    private uint[]? _before;                  // the frame as it was when a shape began
    private readonly Stack<List<uint[]>> _undo = new(), _redo = new();

    // Paint's tools: the brush, a polygon's corners, a curve, text being typed, the spray, the spare page
    private Brush? _brush, _brushMirrored;
    private readonly List<(int X, int Y)> _corners = [];
    private int _curve;                       // a curve: 1 its line being dragged, 2 being bent
    private (int X, int Y) _curveEnd;
    private (int X, int Y)? _textAt;
    private string _text = "";
    private bool _grabbing;                   // a box being drawn round a brush
    private readonly DispatcherTimer _sprayTimer = new() { Interval = TimeSpan.FromMilliseconds(40) };
    private readonly Random _random = new();
    private (SpriteSheet Sheet, int Frame, bool Dirty)? _spare;
    private bool _onSpare;
    private (int X, int Y) _pointer = (-1, -1), _lastOver = (-1, -1), _magAt;

    private readonly PixelCanvas _canvas = new();
    private readonly PixelCanvas _preview = new() { ShowGrid = false };
    private readonly ScrollViewer _scroll = new() { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto };
    private readonly ComboBox _pictures = new() { MinWidth = 260, PlaceholderText = "Pictures in the program" };
    private readonly NumericUpDown _frameW = Number(32), _frameH = Number(32);
    private readonly Dictionary<Tool, ToggleButton> _tools = [];
    private readonly CheckBox _fillShapes = new() { Content = "Filled" };
    private readonly CheckBox _mirror = new() { Content = "Mirror draw" };
    private readonly CheckBox _grid = new() { Content = "Grid" };
    private readonly NumericUpDown _gridStep = new() { Value = 8, Minimum = 2, Maximum = 256, Increment = 1, FormatString = "0", Width = 96, FontSize = 12 };
    private readonly CheckBox _magnify = new() { Content = "Magnify" };
    private readonly PixelCanvas _magnified = new();
    private readonly ScrollViewer _magScroll = new() { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, IsVisible = false, Margin = new Thickness(4, 0, 0, 0) };
    private readonly Grid _middle = new() { ColumnDefinitions = new ColumnDefinitions("*,0") };
    private readonly ComboBox _font = new() { ItemsSource = new[] { "8 × 8, PRINT's", "NovaOS's, Paint's" }, SelectedIndex = 0, FontSize = 12, Width = 180 };
    private readonly StackPanel _brushRow = new() { Spacing = 4, IsVisible = false };
    private readonly TextBlock _brushText = new() { FontSize = 12 };
    private readonly StackPanel _fontRow = new() { Spacing = 4, IsVisible = false };
    private readonly Border _current = new() { Width = 40, Height = 40, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(3) };
    private readonly TextBox _hex = new() { Width = 96, FontSize = 12 };
    private readonly WrapPanel _swatches = new() { Width = 180 };
    private readonly WrapPanel _used = new() { Width = 180 };
    private readonly WrapPanel _strip = new();
    private readonly TextBlock _frameText = new() { VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _status = new() { Margin = new Thickness(10, 4), FontSize = 12 };
    private readonly ToggleButton _play = new() { Content = "▶ Play", IsChecked = true };
    private readonly Slider _fps = new() { Minimum = 1, Maximum = 30, Value = 8, Width = 110 };
    private readonly DispatcherTimer _animation = new();
    private int _animFrame;
    private readonly List<Control> _panels = [];
    private readonly List<TextBlock> _dim = [];

    public SpriteEditorWindow(Func<(string Text, string? Path)> program)
    {
        _program = program;
        Title = "Sprite Editor – Nova 68";
        // A picture dropped on the window: opened, as in NovaOS's Paint (PNG, .n68i, the Atari ST's and the Amiga's)
        DragDrop.SetAllowDrop(this, true);
        AddHandler(DragDrop.DragOverEvent, (_, e) => e.DragEffects = DroppedPicture(e) is null ? DragDropEffects.None : DragDropEffects.Copy);
        AddHandler(DragDrop.DropEvent, async (_, e) =>
        {
            if (DroppedPicture(e) is not { } path || !await LeaveSheet()) return;
            OpenPicture(path);
        });
        Width = 1100;
        Height = 760;

        // ── the bar at the top ──
        var newButton = Button("New…", () => _ = NewSheet());
        var open = Button("Open…", () => _ = OpenFile());
        var save = Button("Save", () => _ = Save(false));
        var saveAs = Button("Save As…", () => _ = Save(true));
        var export = Button("Export for Assembler…", () => _ = ExportAsm());
        var spare = Button("⇄ Spare Page", SwapSpare, "This picture swapped with the spare page (J): each its own picture, name and changes, nothing to undo after a swap. A brush taken on one draws on the other.");
        var toSpare = Button("Copy to Spare", CopyToSpare, "This picture copied to the spare page (Shift+J)");
        var cut = Button("Cut", Recut);
        ToolTip.SetTip(cut, "Cut the picture again into frames of this size");
        ToolTip.SetTip(export, "name.bin (the frames as palette indices), name_pal.bin (their colours) and name.i (the sizes)");
        _pictures.SelectionChanged += (_, _) => OpenFromProgram();
        var top = new WrapPanel
        {
            Margin = new Thickness(10, 8),
            Children =
            {
                _pictures, Gap(), newButton, open, save, saveAs, export, Gap(),
                Dim("Frame"), _frameW, Dim("×"), _frameH, cut,
            },
        };
        foreach (var c in top.Children) c.Margin = new Thickness(0, 0, 6, 4);

        // ── tools and colours on the left ──
        var tools = new WrapPanel { Width = 180 };
        foreach (var (tool, glyph, name, keys) in new[]
                 {
                     (Tool.Pencil, "✎", "Pencil", "P"), (Tool.Line, "╱", "Line", "L"),
                     (Tool.Box, "▭", "Box", "R, filled Shift+R"), (Tool.Ellipse, "◯", "Ellipse", "E or O, filled with Shift"),
                     (Tool.Polygon, "△", "Polygon", "W, filled Shift+W: click its corners; the first again, the last twice or Return closes it"),
                     (Tool.Curve, "∿", "Curve", "V: drag a line, bend it to the pointer, click"),
                     (Tool.Fill, "▧", "Fill", "F"), (Tool.Spray, "∴", "Spray", "S: dots round the pointer while the button is held"),
                     (Tool.Brush, "▣", "Brush", "B: a box drawn round a part of the picture; the pencil, lines, shapes and spray then draw with it"),
                     (Tool.Text, "A", "Text", "T: click, type; Return keeps it, Esc not"),
                     (Tool.Picker, "⌖", "Picker", "I, or the right button with any tool"),
                 })
        {
            var b = new ToggleButton { Content = $"{glyph} {name}", Width = 86, Margin = new Thickness(0, 0, 4, 4), FontSize = 12 };
            ToolTip.SetTip(b, $"{name} ({keys})");
            b.Click += (_, _) => SetTool(tool);
            _tools[tool] = b;
            tools.Children.Add(b);
        }
        _hex.LostFocus += (_, _) => ReadHex();
        _hex.KeyDown += (_, e) => { if (e.Key == Key.Enter) { ReadHex(); _canvas.Focus(); } };
        foreach (var c in DefaultPalette()) _swatches.Children.Add(Swatch(c));
        var brushButtons = new WrapPanel
        {
            Width = 186,
            Children =
            {
                Button("⇋", () => ChangeBrush(b => b.FlippedX()), "Turn the brush over left to right (X)"),
                Button("⇵", () => ChangeBrush(b => b.FlippedY()), "Turn it over top to bottom (Y)"),
                Button("↻", () => ChangeBrush(b => b.Turned()), "Turn it a quarter round (Z)"),
                Button("½", () => ChangeBrush(b => b.Half()), "Half as large (H)"),
                Button("×2", () => ChangeBrush(b => b.Twice()), "Twice as large (Shift+H)"),
                Button("Pixel", () => SetBrush(null), "Draw with a pixel again (Esc)"),
            },
        };
        foreach (var c in brushButtons.Children) c.Margin = new Thickness(0, 0, 3, 3);
        _brushRow.Children.AddRange([_brushText, brushButtons]);
        _fontRow.Children.AddRange([Dim("The text's font"), _font]);
        _font.SelectionChanged += (_, _) => ShowText();
        var left = new ScrollViewer
        {
            Width = 212, Margin = new Thickness(10, 0, 0, 10),
            Content = new StackPanel
            {
                Spacing = 8, Margin = new Thickness(0, 0, 16, 0),
                Children =
                {
                    tools,
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12, Children = { _fillShapes, _mirror } },
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12, Children = { _grid, _gridStep } },
                    _magnify,
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4, Children = { spare, toSpare } },
                    _brushRow, _fontRow,
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _current, _hex } },
                    Dim("Palette (T is see-through)"), _swatches,
                    Dim("In this sprite"), _used,
                },
            },
        };
        ToolTip.SetTip(_mirror, "Everything drawn is drawn mirrored left to right too (/)");
        ToolTip.SetTip(_grid, "The points on a grid (G): the nearest of its points; a brush's corner on one, so tiles line up");
        ToolTip.SetTip(_gridStep, "The grid's step, in pixels");
        ToolTip.SetTip(_magnify, "The picture magnified beside it, four times more, round where the pointer was (M; the arrows move it). Draw in either.");
        _grid.IsCheckedChanged += (_, _) => _canvas.GridStep = _magnified.GridStep = GridStep;
        _gridStep.ValueChanged += (_, _) => _canvas.GridStep = _magnified.GridStep = GridStep;
        _magnify.IsCheckedChanged += (_, _) => ShowMagnifier();
        _sprayTimer.Tick += (_, _) => Spray();
        ToolTip.SetTip(_hex, "#RRGGBB, or #AARRGGBB with see-through");

        // ── the picture in the middle ──
        _canvas.Paint += OnPaint;
        _canvas.Hover += (x, y) =>
        {
            if (x >= 0) _lastOver = (x, y);
            OnHover(x, y);
        };
        _canvas.ZoomChanged += () =>
        {
            _magnified.Zoom = Math.Min(64, _canvas.Zoom * 4);
            Magnify(_magAt.X, _magAt.Y);
        };
        _magnified.Paint += OnPaint;
        _magnified.Hover += OnHover;
        _scroll.Content = new Border { Padding = new Thickness(8), Child = _canvas, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        _magScroll.Content = new Border { Padding = new Thickness(8), Child = _magnified, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top };
        Grid.SetColumn(_magScroll, 1);
        _middle.Children.AddRange([_scroll, _magScroll]);

        // ── the frames on the right ──
        _play.IsCheckedChanged += (_, _) => _animation.IsEnabled = _play.IsChecked == true;
        _fps.PropertyChanged += (_, e) => { if (e.Property == RangeBase.ValueProperty) _animation.Interval = TimeSpan.FromSeconds(1 / _fps.Value); };
        _animation.Interval = TimeSpan.FromSeconds(1 / 8.0);
        _animation.Tick += (_, _) => Animate();
        var frameButtons = new WrapPanel
        {
            Children =
            {
                Button("◀", () => GoTo(_frame - 1), ",  the frame before"), Button("▶", () => GoTo(_frame + 1), ".  the next frame"),
                Button("Copy Frame", CopyFrame, "A copy of this frame after it, to change into the next step"),
                Button("New Frame", NewFrame, "An empty frame after this one"),
                Button("Delete", DeleteFrame, "Takes this frame away"),
                Button("⇋", () => Change(FlipX), "Flip left to right"), Button("⇵", () => Change(FlipY), "Flip upside down"),
                Button("←", () => Change(f => Shift(f, -1, 0)), "Move one pixel (round the edge)"), Button("→", () => Change(f => Shift(f, 1, 0)), "Move one pixel"),
                Button("↑", () => Change(f => Shift(f, 0, -1)), "Move one pixel"), Button("↓", () => Change(f => Shift(f, 0, 1)), "Move one pixel"),
                Button("Undo", Undo, "Cmd/Ctrl+Z"), Button("Redo", Redo, "Shift+Cmd/Ctrl+Z"),
                Button("−", () => _canvas.Zoom--, "Smaller (−, or Cmd/Ctrl and the wheel)"), Button("+", () => _canvas.Zoom++, "Larger (+)"),
                Button("Fit", FitZoom, "As large as fits (0)"),
                Button("Preview −", () => _preview.Zoom--, "The animation smaller"), Button("Preview +", () => _preview.Zoom++, "The animation larger"),
            },
        };
        foreach (var c in frameButtons.Children) c.Margin = new Thickness(0, 0, 4, 4);
        var right = new StackPanel
        {
            Width = 250, Spacing = 8, Margin = new Thickness(6, 0, 10, 10),
            Children =
            {
                Dim("The animation"),
                new ScrollViewer { MaxHeight = 260, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, Content = _preview },
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _play, _fps } },
                _frameText, frameButtons,
                Dim("The frames"), new ScrollViewer { MaxHeight = 260, Content = _strip },
            },
        };

        var main = new DockPanel();
        DockPanel.SetDock(left, Dock.Left);
        DockPanel.SetDock(right, Dock.Right);
        main.Children.AddRange([left, right, _middle]);
        var root = new DockPanel();
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_status, Dock.Bottom);
        root.Children.AddRange([top, _status, main]);
        Content = root;
        _panels.AddRange([top, left, right]);

        KeyDown += OnKey;
        TextInput += OnTextInput;
        Opened += (_, _) =>
        {
            FillPictureList();
            SetTool(Tool.Pencil);
            SetColour(_colour);
            ShowSheet(fit: true);
            _animation.Start();
        };
        Closing += async (_, e) =>
        {
            EndPending();
            if (!_dirty && _spare is not { Dirty: true }) return;
            e.Cancel = true;
            if (_dirty)
            {
                var answer = await Dialogs.Ask(this, "Sprite Editor", $"Save {(_onSpare ? "the spare page" : "the picture")} before closing?", "Save", "Don't Save", "Cancel");
                if (answer == 2) return;
                if (answer == 0 && !await Save(false)) return;
                _dirty = false;
            }
            if (_spare is { Dirty: true })
            {
                SwapSpare();                                    // (the other page shown, to be asked about)
                var answer = await Dialogs.Ask(this, "Sprite Editor", $"{(_onSpare ? "The spare page" : "The other page")} has changes too: save it before closing?", "Save", "Don't Save", "Cancel");
                if (answer == 2) return;
                if (answer == 0 && !await Save(false)) return;
                _dirty = false;
                _spare = null;
            }
            Close();
        };
        Closed += (_, _) =>
        {
            _animation.Stop();
            _sprayTimer.Stop();
        };
        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
    }

    // ── Files ─────────────────────────────────────────────────────────

    private void FillPictureList()
    {
        var (text, path) = _program();
        var folder = path is null ? Environment.CurrentDirectory : System.IO.Path.GetDirectoryName(path)!;
        var pictures = ProgramGraphics.Pictures(text, folder);
        _pictures.ItemsSource = pictures.Select(p => new ComboBoxItem
        {
            Content = $"{System.IO.Path.GetFileName(p.Path)}  {(p.W > 0 ? $"{p.W}×{p.H}" : "")}{(p.Tileset ? "  tiles" : "")}",
            Tag = p,
        }).ToList();
        _pictures.IsEnabled = pictures.Count > 0;
        _pictures.PlaceholderText = pictures.Count > 0 ? "Pictures in the program" : "The program loads no pictures";
    }

    private async void OpenFromProgram()
    {
        if (_pictures.SelectedItem is not ComboBoxItem { Tag: ProgramGraphics.Picture p }) return;
        if (!await LeaveSheet()) return;
        if (!File.Exists(p.Path))
        {
            // Not drawn yet: a new sheet of the size the program asks for, saved where it looks
            _sheet = new SpriteSheet(p.W > 0 ? p.W : 32, p.H > 0 ? p.H : 32, Math.Max(1, p.Count)) { Path = p.Path };
            Say($"{System.IO.Path.GetFileName(p.Path)} does not exist yet: a new picture, saved there.");
        }
        else
            Load(() => SpriteSheet.Load(p.Path, p.W, p.H, p.Count));
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit: true);
    }

    /// <summary>Opens a picture (from the project's preview).</summary>
    public void OpenPicture(string path)
    {
        Load(() => SpriteSheet.Load(path));
        _undo.Clear();
        _redo.Clear();
        if (IsVisible) ShowSheet(fit: true);
    }

    private async Task OpenFile()
    {
        if (!await LeaveSheet()) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Picture",
            FileTypeFilter =
            [
                new FilePickerFileType("Pictures") { Patterns = ["*.png", "*.n68i", .. OldPatterns] },
                new FilePickerFileType("Atari ST and Amiga pictures (DEGAS, NEOchrome, Spectrum 512, IFF)") { Patterns = OldPatterns },
            ],
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        Load(() => SpriteSheet.Load(path));
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit: true);
    }

    private static string? DroppedPicture(DragEventArgs e) =>
        e.DataTransfer.TryGetFiles()?.Select(f => f.TryGetLocalPath()).OfType<string>()
            .FirstOrDefault(p => System.IO.Path.GetExtension(p).ToLowerInvariant() is ".png" or ".n68i" || Nova68.Core.OldPictures.Known(p));

    // The old computers' pictures the sprite editor opens, as NovaOS's Paint does (Nova68.Core.OldPictures)
    private static readonly string[] OldPatterns = ["*.pi1", "*.pi2", "*.pi3", "*.pc1", "*.pc2", "*.pc3", "*.neo", "*.spu", "*.spc", "*.iff", "*.ilbm", "*.lbm"];

    private void Load(Func<SpriteSheet> load)
    {
        EndPending();
        try
        {
            _sheet = load();
            _frame = 0;
            _dirty = false;
            Say(_sheet.Source is { } source
                ? $"{System.IO.Path.GetFileName(source)}: {_sheet.W} × {_sheet.H}, as a new picture: Save keeps it beside it as a PNG or an .n68i, never over it."
                    + (_sheet.Lost is { } lost ? $" Not kept here: {lost}." : "")
                : $"{System.IO.Path.GetFileName(_sheet.Path)}: {_sheet.Frames.Count} frame{(_sheet.Frames.Count == 1 ? "" : "s")} of {_sheet.W} × {_sheet.H}.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException or IndexOutOfRangeException or ArgumentException)
        {
            Say($"Cannot read the picture: {e.Message}", true);
        }
    }

    private async Task NewSheet()
    {
        if (!await LeaveSheet()) return;
        var answer = await Dialogs.Prompt(this, "New Picture", "The frames' width, height and how many (e.g. 32 32 4):", "32 32 4");
        var n = (answer ?? "").Split([' ', ',', '×', 'x'], StringSplitOptions.RemoveEmptyEntries)
            .Select(s => int.TryParse(s, out var v) ? v : 0).ToArray();
        if (n.Length < 2 || n[0] is < 1 or > 2048 || n[1] is < 1 or > 2048) return;   // pictures for the blitter can be large
        _sheet = new SpriteSheet(n[0], n[1], n.Length > 2 ? Math.Clamp(n[2], 1, 256) : 1);
        _frame = 0;
        _dirty = false;
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit: true);
    }

    /// <summary>Saves the picture (asking where when it has no file yet, or for Save As). False if not saved.</summary>
    private async Task<bool> Save(bool asNew)
    {
        EndPending();
        var path = _sheet.Path;
        if (asNew || path is null)
        {
            var name = path is not null ? System.IO.Path.GetFileName(path)
                : _sheet.Source is { } source ? System.IO.Path.GetFileNameWithoutExtension(source) + ".png"
                : $"sprite_W{_sheet.W}_H{_sheet.H}_B{_sheet.Frames.Count}.png";
            var beside = (path ?? _sheet.Source) is { } where ? System.IO.Path.GetDirectoryName(where) : null;
            var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Picture", SuggestedFileName = name, DefaultExtension = "png",
                SuggestedStartLocation = beside is not null && Directory.Exists(beside) ? await StorageProvider.TryGetFolderFromPathAsync(beside) : null,
                FileTypeChoices =
                [
                    new FilePickerFileType("PNG picture") { Patterns = ["*.png"] },
                    new FilePickerFileType("Nova 68 picture, for assembler") { Patterns = ["*.n68i"] },
                ],
            });
            if (chosen is null) return false;
            path = chosen;
            // A .n68i: in which of the machine's formats
            if (SpriteSheet.IsN68i(path) && (asNew || _sheet.ImageFormat == 0))
            {
                var format = await Dialogs.Ask(this, "Save as .n68i", "In which format?",
                    "A byte a pixel (palette)", "Bitplanes (palette)", "RGB565", "RGB888", "Cancel");
                if (format == 4 || format < 0) return false;
                _sheet.ImageFormat = format switch
                {
                    0 => Nova68.Core.N68Image.Indexed, 1 => Nova68.Core.N68Image.Bitplanes,
                    2 => Nova68.Core.N68Image.Rgb565, _ => Nova68.Core.N68Image.Rgb888,
                };
                if (format <= 1)
                {
                    var first = await Dialogs.Prompt(this, "Save as .n68i", "Its colours from palette colour (1–255; 1 for bitplanes):",
                        format == 1 ? "1" : _sheet.First.ToString());
                    if (!int.TryParse(first, out var f)) return false;
                    _sheet.First = Math.Clamp(f, 1, 255);
                }
            }
        }
        try
        {
            if (_sheet.Save(path) is { } error)
            {
                Say(error, true);
                return false;
            }
            _dirty = false;
            Say($"Saved {System.IO.Path.GetFileName(path)}: {_sheet.Frames.Count} frames of {_sheet.W} × {_sheet.H}" +
                (SpriteSheet.IsN68i(path) ? $", {Nova68.Core.N68Image.FormatName(_sheet.ImageFormat)}." : "."));
            UpdateTitle();
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Say($"Cannot save: {e.Message}", true);
            return false;
        }
    }

    private async Task ExportAsm()
    {
        EndPending();
        var name = System.IO.Path.GetFileNameWithoutExtension(_sheet.Path ?? "sprite");
        var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
        {
            Title = "Export for Assembler", SuggestedFileName = name + ".bin", DefaultExtension = "bin",
        });
        if (chosen is not { } path) return;
        var first = await Dialogs.Prompt(this, "Export for Assembler", "Its colours from palette colour (1–255):", "16");
        if (!int.TryParse(first, out var colour)) return;
        try
        {
            var result = _sheet.ExportAsm(path, colour);
            Say(result, !result.StartsWith("Wrote", StringComparison.Ordinal));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Say($"Cannot export: {e.Message}", true);
        }
    }

    /// <summary>Asks to save a changed picture before another is opened. False: stay.</summary>
    private async Task<bool> LeaveSheet()
    {
        EndPending();
        if (!_dirty) return true;
        var answer = await Dialogs.Ask(this, "Sprite Editor", "Save the picture first?", "Save", "Don't Save", "Cancel");
        return answer switch { 0 => await Save(false), 1 => true, _ => false };
    }

    private void Recut()
    {
        int w = (int)(_frameW.Value ?? 0), h = (int)(_frameH.Value ?? 0);
        if (w < 1 || h < 1 || (w == _sheet.W && h == _sheet.H)) return;
        Remember();
        _sheet = _sheet.Recut(w, h);
        _frame = 0;
        _dirty = true;
        ShowSheet(fit: true);
    }

    // ── Drawing ───────────────────────────────────────────────────────

    private uint[] Frame => _sheet.Frames[_frame];

    // The tools that draw with the brush, when there is one
    private static bool DrawsWithBrush(Tool tool) =>
        tool is Tool.Pencil or Tool.Line or Tool.Box or Tool.Ellipse or Tool.Polygon or Tool.Curve or Tool.Spray;

    // A polygon, a curve or text, not drawn yet
    private bool Pending => _corners.Count > 0 || _curve > 0 || _textAt is not null;

    private void OnPaint(int x, int y, MouseButton button, PaintPhase phase)
    {
        var tool = button == MouseButton.Right ? Tool.Picker : _tool;
        if (tool == Tool.Picker)
        {
            if (In(x, y)) SetColour(Frame[y * _sheet.W + x]);
            return;
        }
        (x, y) = OnGrid(x, y, tool);
        switch (tool)
        {
            case Tool.Polygon: PolygonAt(x, y, phase); return;
            case Tool.Curve: CurveAt(x, y, phase); return;
            case Tool.Text: if (phase == PaintPhase.Down) TextAt(x, y); return;
            case Tool.Brush: GrabAt(x, y, phase); return;
        }
        switch (phase)
        {
            case PaintPhase.Down:
                Remember();
                _x0 = _lastX = x;
                _y0 = _lastY = y;
                _before = (uint[])Frame.Clone();
                if (tool == Tool.Fill)
                {
                    foreach (var (px, py) in Shapes.Flood(Frame, _sheet.W, _sheet.H, x, y)) Dot(px, py, false);
                    _before = null;
                    Changed();
                    return;
                }
                if (tool == Tool.Pencil) Plot(x, y);
                else if (tool == Tool.Spray)
                {
                    Spray();
                    _sprayTimer.Start();
                }
                else DrawShape(tool, x, y);
                break;
            case PaintPhase.Move:
                if (_before is null) return;
                if (tool == Tool.Pencil)
                {
                    foreach (var (px, py) in Shapes.Line(_lastX, _lastY, x, y)) Plot(px, py);
                    _lastX = x;
                    _lastY = y;
                }
                else if (tool == Tool.Spray)
                {
                    (_lastX, _lastY) = (x, y);                 // (sprayed there by its timer)
                    return;
                }
                else if (tool != Tool.Fill) DrawShape(tool, x, y);
                break;
            case PaintPhase.Up:
                _sprayTimer.Stop();
                if (_before is null) return;
                _before = null;
                Changed();
                return;
        }
        ShowFrame();
    }

    /// <summary>The shape from where the button went down to here, over the frame as it was.</summary>
    private void DrawShape(Tool tool, int x, int y)
    {
        if (_before is null) return;
        Array.Copy(_before, Frame, Frame.Length);
        if (tool == Tool.Line)
            foreach (var (px, py) in Shapes.Line(_x0, _y0, x, y)) Plot(px, py);
        else if (tool == Tool.Box) Outline(fill => Shapes.Box(_x0, _y0, x, y, fill));
        else Outline(fill => Shapes.Ellipse(_x0, _y0, x, y, fill));
    }

    // A shape: filled in the colour when Filled is ticked, its edge drawn (with the brush, when there is one)
    private void Outline(Func<bool, IEnumerable<(int X, int Y)>> shape)
    {
        var fill = _fillShapes.IsChecked == true;
        if (fill) foreach (var (px, py) in shape(true)) Dot(px, py);
        if (!fill || _brush is not null) foreach (var (px, py) in shape(false)) Plot(px, py);
    }

    /// <summary>A point drawn: the brush there (its middle), or a pixel in the colour; mirrored too.</summary>
    private void Plot(int x, int y, bool mirror = true)
    {
        if (_brush is null)
        {
            Dot(x, y, mirror);
            return;
        }
        _brush.Stamp(Frame, _sheet.W, _sheet.H, x, y);
        if (mirror && _mirror.IsChecked == true) _brushMirrored!.Stamp(Frame, _sheet.W, _sheet.H, _sheet.W - x - _brush.W % 2, y);
    }

    /// <summary>A pixel in the colour; mirrored too.</summary>
    private void Dot(int x, int y, bool mirror = true)
    {
        if (In(x, y)) Frame[y * _sheet.W + x] = _colour;
        if (mirror && _mirror.IsChecked == true && In(_sheet.W - 1 - x, y)) Frame[y * _sheet.W + _sheet.W - 1 - x] = _colour;
    }

    private bool In(int x, int y) => x >= 0 && y >= 0 && x < _sheet.W && y < _sheet.H;

    // ── Paint's tools: the grid, the spray, the polygon, the curve, text and the brush ──

    private int GridStep => _grid.IsChecked == true ? (int)(_gridStep.Value ?? 8) : 1;

    /// <summary>The point on the grid, when it is on: the nearest of its points (with a brush: where its corner is on one).</summary>
    private (int X, int Y) OnGrid(int x, int y, Tool tool)
    {
        var step = GridStep;
        if (step <= 1) return (x, y);
        if (_brush is { } b && DrawsWithBrush(tool))
            return (Shapes.Snap(x - b.W / 2, step) + b.W / 2, Shapes.Snap(y - b.H / 2, step) + b.H / 2);
        return (Shapes.Snap(x, step), Shapes.Snap(y, step));
    }

    // The spray's reach: an eighth of the picture's larger side, 2 to 8 pixels (Paint's is 8), and its dots a step
    private int SprayReach => Math.Clamp(Math.Max(_sheet.W, _sheet.H) / 8, 2, 8);

    private void Spray()
    {
        if (_before is null || _tool != Tool.Spray)
        {
            _sprayTimer.Stop();
            return;
        }
        var reach = SprayReach;
        foreach (var (px, py) in Shapes.Spray(_lastX, _lastY, reach, Math.Max(1, reach * reach / 5), _random)) Plot(px, py);
        ShowFrame();
    }

    // A polygon: its corners clicked, closed by the first again, the last twice, or Return
    private void PolygonAt(int x, int y, PaintPhase phase)
    {
        if (phase == PaintPhase.Move && _corners.Count > 0)
        {
            PreviewPolygon(x, y);
            return;
        }
        if (phase != PaintPhase.Down) return;
        if (_corners.Count == 0)
        {
            Remember();
            _before = (uint[])Frame.Clone();
            _corners.Add((x, y));
            Say("A polygon: click its corners. The first again, the last twice or Return closes it; Esc leaves it.");
            PreviewPolygon(x, y);
            return;
        }
        var (fx, fy) = _corners[0];
        if ((x, y) == _corners[^1] || (_corners.Count >= 3 && Math.Abs(x - fx) <= 1 && Math.Abs(y - fy) <= 1) || _corners.Count >= MostCorners)
        {
            FinishPolygon();
            return;
        }
        _corners.Add((x, y));
        PreviewPolygon(x, y);
    }

    private const int MostCorners = 256;

    private void PreviewPolygon(int x, int y)
    {
        if (_before is null) return;
        Array.Copy(_before, Frame, Frame.Length);
        foreach (var (px, py) in Shapes.Polyline([.. _corners, (x, y)], closed: false)) Plot(px, py);
        ShowFrame();
    }

    private void FinishPolygon()
    {
        if (_before is null || _corners.Count == 0) return;
        Array.Copy(_before, Frame, Frame.Length);
        var corners = _corners.ToList();
        Outline(fill => Shapes.Polygon(corners, fill));
        _corners.Clear();
        _before = null;
        Changed();
    }

    // A curve: a line dragged, then bent so that its middle follows the pointer, drawn with a click
    private void CurveAt(int x, int y, PaintPhase phase)
    {
        switch (phase)
        {
            case PaintPhase.Down when _curve == 2:
                DrawCurve(x, y);
                _curve = 0;
                _before = null;
                Changed();
                return;
            case PaintPhase.Down:
                Remember();
                _before = (uint[])Frame.Clone();
                (_x0, _y0, _curve) = (x, y, 1);
                DrawCurveLine(x, y);
                break;
            case PaintPhase.Move when _curve == 1:
                DrawCurveLine(x, y);
                break;
            case PaintPhase.Move when _curve == 2:
                DrawCurve(x, y);
                break;
            case PaintPhase.Up when _curve == 1:
                if ((x, y) == (_x0, _y0))
                {
                    CancelPending();                            // (a click, no line: nothing)
                    return;
                }
                _curveEnd = (x, y);
                _curve = 2;
                Say("Now bend it: its middle follows the pointer. A click draws it; Esc leaves it.");
                break;
        }
    }

    private void DrawCurveLine(int x, int y)
    {
        if (_before is null) return;
        Array.Copy(_before, Frame, Frame.Length);
        foreach (var (px, py) in Shapes.Line(_x0, _y0, x, y)) Plot(px, py);
        ShowFrame();
    }

    private void DrawCurve(int x, int y)
    {
        if (_before is null) return;
        Array.Copy(_before, Frame, Frame.Length);
        foreach (var (px, py) in Shapes.Curve(_x0, _y0, _curveEnd.X, _curveEnd.Y, x, y)) Plot(px, py);
        ShowFrame();
    }

    // Text: typed where it was clicked (its top left), in the colour
    private PixelFont TextFont => _font.SelectedIndex == 1 ? PixelFont.NovaOS : PixelFont.Text;

    private void TextAt(int x, int y)
    {
        if (_textAt is not null) KeepText();
        Remember();
        _before = (uint[])Frame.Clone();
        _textAt = (x, y);
        _text = "";
        Say("Type the text: Return keeps it, Esc leaves it.");
        ShowText();
    }

    private void ShowText()
    {
        if (_before is null || _textAt is not { } at) return;
        Array.Copy(_before, Frame, Frame.Length);
        foreach (var (px, py) in TextFont.Draw(_text, at.X, at.Y)) Dot(px, py, mirror: false);
        _canvas.Highlight = _magnified.Highlight = new PixelRect(at.X, at.Y, TextFont.Width(_text) + 1, TextFont.Height);
        ShowFrame();
    }

    private void KeepText()
    {
        if (_textAt is null) return;
        var typed = _text.Length > 0;
        _textAt = null;
        _text = "";
        _before = null;
        _canvas.Highlight = _magnified.Highlight = default;
        if (typed) Changed();
        else
        {
            if (_undo.Count > 0) _undo.Pop();                  // (nothing typed: nothing to undo)
            ShowFrame();
        }
    }

    private void OnTextInput(object? sender, TextInputEventArgs e)
    {
        if (e.Source is TextBox || string.IsNullOrEmpty(e.Text)) return;
        if (_textAt is null)
        {
            if (e.Text == "/")                                  // Paint's /: drawing mirrored, or not (whichever key makes it)
            {
                _mirror.IsChecked = _mirror.IsChecked != true;
                e.Handled = true;
            }
            return;
        }
        _text += new string([.. e.Text.Where(c => c >= ' ')]);
        ShowText();
        e.Handled = true;
    }

    /// <summary>A polygon, a curve or text not drawn after all (Esc): the frame as it was, nothing to undo.</summary>
    private void CancelPending()
    {
        if (!Pending) return;
        if (_before is not null) Array.Copy(_before, Frame, Frame.Length);
        _corners.Clear();
        _curve = 0;
        _textAt = null;
        _text = "";
        _before = null;
        _canvas.Highlight = _magnified.Highlight = default;
        if (_undo.Count > 0) _undo.Pop();
        ShowFrame();
    }

    /// <summary>Before anything else is done: text typed kept, a polygon or a curve left undrawn.</summary>
    private void EndPending()
    {
        _sprayTimer.Stop();
        if (_grabbing)
        {
            _grabbing = false;
            _canvas.Highlight = _magnified.Highlight = default;
        }
        if (_textAt is not null) KeepText();
        else CancelPending();
    }

    // The brush: a box drawn round a part of the frame, taken when the button is let go; the pencil then draws with it
    private void GrabAt(int x, int y, PaintPhase phase)
    {
        switch (phase)
        {
            case PaintPhase.Down:
                (_x0, _y0, _grabbing) = (x, y, true);
                ShowGrab(x, y);
                break;
            case PaintPhase.Move when _grabbing:
                ShowGrab(x, y);
                break;
            case PaintPhase.Up when _grabbing:
                _grabbing = false;
                _canvas.Highlight = _magnified.Highlight = default;
                var (x0, y0, x1, y1) = GrabBox(x, y);
                if (Brush.Take(Frame, _sheet.W, _sheet.H, x0, y0, x1, y1) is not { } brush) return;
                SetBrush(brush);
                SetTool(Tool.Pencil);
                Say($"A brush of {brush.W} × {brush.H}: the pencil, the lines, the shapes' edges and the spray draw with it. "
                    + "X and Y turn it over, Z a quarter round, H half, Shift+H twice; Esc draws with a pixel again.");
                break;
        }
    }

    // The box the brush is taken from, corner to corner (on the grid: up to the grid's line at the pointer)
    private (int X0, int Y0, int X1, int Y1) GrabBox(int x, int y)
    {
        int x0 = Math.Min(_x0, x), x1 = Math.Max(_x0, x), y0 = Math.Min(_y0, y), y1 = Math.Max(_y0, y);
        if (GridStep > 1) (x1, y1) = (Math.Max(x0, x1 - 1), Math.Max(y0, y1 - 1));
        return (x0, y0, x1, y1);
    }

    private void ShowGrab(int x, int y)
    {
        var (x0, y0, x1, y1) = GrabBox(x, y);
        (x0, x1) = (Math.Clamp(x0, 0, _sheet.W - 1), Math.Clamp(x1, 0, _sheet.W - 1));
        (y0, y1) = (Math.Clamp(y0, 0, _sheet.H - 1), Math.Clamp(y1, 0, _sheet.H - 1));
        _canvas.Highlight = _magnified.Highlight = new PixelRect(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
    }

    private void SetBrush(Brush? brush)
    {
        _brush = brush;
        _brushMirrored = brush?.FlippedX();
        _brushRow.IsVisible = brush is not null;
        if (brush is not null) _brushText.Text = $"The brush: {brush.W} × {brush.H}";
        ShowFrame();
        if (_pointer.X >= 0) Ghost(_pointer.X, _pointer.Y);
    }

    private void ChangeBrush(Func<Brush, Brush> change)
    {
        if (_brush is not null) SetBrush(change(_brush));
    }

    // The brush shown at the pointer while nothing is being drawn, as Paint shows it
    private void Ghost(int x, int y)
    {
        if (_brush is null || !DrawsWithBrush(_tool) || _before is not null || Pending || _grabbing || !In(x, y)) return;
        var (gx, gy) = OnGrid(x, y, _tool);
        var shown = (uint[])Frame.Clone();
        _brush.Stamp(shown, _sheet.W, _sheet.H, gx, gy);
        ShowPixels(shown);
    }

    private void OnHover(int x, int y)
    {
        _pointer = (x, y);
        if (x < 0 || !In(x, y))
        {
            _status.Text = _message;
            if (_brush is not null && _before is null && !Pending) ShowFrame();     // (the brush no longer shown)
            return;
        }
        var p = Frame[y * _sheet.W + x];
        _status.Text = $"x {x}  y {y}   {(p >> 24 == 0 ? "see-through" : Hex(p))}      {_message}";
        var (gx, gy) = OnGrid(x, y, _tool);
        if (_corners.Count > 0) PreviewPolygon(gx, gy);
        else if (_curve == 2) DrawCurve(gx, gy);
        else Ghost(x, y);
    }

    // ── The magnified view and the spare page ──────────────────────

    private void ShowMagnifier()
    {
        var on = _magnify.IsChecked == true;
        _middle.ColumnDefinitions[1].Width = on ? new GridLength(1, GridUnitType.Star) : new GridLength(0);
        _magScroll.IsVisible = on;
        var (x, y) = _lastOver.X >= 0 ? _lastOver : (_sheet.W / 2, _sheet.H / 2);
        if (on) _magnified.SetPixels(Frame, _sheet.W, _sheet.H);
        Dispatcher.UIThread.Post(() =>                          // (once the views have their sizes: the picture as
        {                                                       // large as its half holds, magnified four times more)
            FitZoom();
            if (!on) return;
            _magnified.Zoom = Math.Min(64, _canvas.Zoom * 4);
            Magnify(x, y);
        }, DispatcherPriority.Background);
    }

    /// <summary>The magnified view round a pixel (where the pointer was when it was shown; the arrows move it).</summary>
    private void Magnify(int x, int y)
    {
        if (_magnify.IsChecked != true) return;
        _magAt = (Math.Clamp(x, 0, _sheet.W - 1), Math.Clamp(y, 0, _sheet.H - 1));
        var z = _magnified.Zoom;
        var view = _magScroll.Viewport;
        _magScroll.Offset = new Vector(Math.Max(0, 8 + (_magAt.X + 0.5) * z - view.Width / 2), Math.Max(0, 8 + (_magAt.Y + 0.5) * z - view.Height / 2));
    }

    /// <summary>This picture and the spare page swapped (J): each its own picture, name and changes; nothing to
    /// undo after. The first time the spare page is empty, as large.</summary>
    private void SwapSpare()
    {
        EndPending();
        var (sheet, frame, dirty) = _spare ?? (new SpriteSheet(_sheet.W, _sheet.H, _sheet.Frames.Count, _sheet.Across), 0, false);
        var fit = sheet.W != _sheet.W || sheet.H != _sheet.H;
        _spare = (_sheet, _frame, _dirty);
        (_sheet, _frame, _dirty) = (sheet, frame, dirty);
        _onSpare = !_onSpare;
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit);
        Say(_onSpare ? "The spare page: J swaps back. A brush taken here draws there too." : "Back from the spare page (J swaps again).");
    }

    /// <summary>This picture copied to the spare page (Shift+J), its frames as they are, its name none.</summary>
    private void CopyToSpare()
    {
        EndPending();
        var copy = new SpriteSheet(_sheet.W, _sheet.H, 0, _sheet.Across);
        copy.Frames.AddRange(_sheet.Frames.Select(f => (uint[])f.Clone()));
        _spare = (copy, _frame, true);
        Say("This picture copied to the spare page: J swaps to it.");
    }

    // ── Frames ────────────────────────────────────────────────────────

    private void GoTo(int frame)
    {
        EndPending();
        _frame = Math.Clamp(frame, 0, _sheet.Frames.Count - 1);
        ShowFrame();
        MarkStrip();
    }

    private void CopyFrame()
    {
        Remember();
        _sheet.Frames.Insert(_frame + 1, (uint[])Frame.Clone());
        _frame++;
        StructureChanged();
    }

    private void NewFrame()
    {
        Remember();
        _sheet.Frames.Insert(_frame + 1, new uint[_sheet.W * _sheet.H]);
        _frame++;
        StructureChanged();
    }

    private void DeleteFrame()
    {
        if (_sheet.Frames.Count == 1) return;
        Remember();
        _sheet.Frames.RemoveAt(_frame);
        _frame = Math.Min(_frame, _sheet.Frames.Count - 1);
        StructureChanged();
    }

    private void Change(Func<uint[], uint[]> change)
    {
        Remember();
        _sheet.Frames[_frame] = change(Frame);
        Changed();
        ShowFrame();
    }

    private uint[] FlipX(uint[] f)
    {
        var r = new uint[f.Length];
        for (var y = 0; y < _sheet.H; y++)
            for (var x = 0; x < _sheet.W; x++) r[y * _sheet.W + x] = f[y * _sheet.W + _sheet.W - 1 - x];
        return r;
    }

    private uint[] FlipY(uint[] f)
    {
        var r = new uint[f.Length];
        for (var y = 0; y < _sheet.H; y++) Array.Copy(f, (_sheet.H - 1 - y) * _sheet.W, r, y * _sheet.W, _sheet.W);
        return r;
    }

    private uint[] Shift(uint[] f, int dx, int dy)
    {
        var r = new uint[f.Length];
        for (var y = 0; y < _sheet.H; y++)
            for (var x = 0; x < _sheet.W; x++)
                r[((y + dy + _sheet.H) % _sheet.H) * _sheet.W + (x + dx + _sheet.W) % _sheet.W] = f[y * _sheet.W + x];
        return r;
    }

    // ── Undo ──────────────────────────────────────────────────────────

    private void Remember()
    {
        EndPending();                                           // (a polygon, a curve or text before it: done)
        _undo.Push(Snapshot());
        if (_undo.Count > 200) TrimUndo();
        _redo.Clear();
    }

    private List<uint[]> Snapshot() => [.. _sheet.Frames.Select(f => (uint[])f.Clone()), [(uint)_sheet.W, (uint)_sheet.H, (uint)_frame]];

    private void Restore(List<uint[]> s)
    {
        var info = s[^1];
        if (info[0] != _sheet.W || info[1] != _sheet.H)
            _sheet = new SpriteSheet((int)info[0], (int)info[1], 0, _sheet.Across) { Path = _sheet.Path };
        _sheet.Frames.Clear();
        _sheet.Frames.AddRange(s.Take(s.Count - 1).Select(f => (uint[])f.Clone()));
        _frame = Math.Min((int)info[2], _sheet.Frames.Count - 1);
        _dirty = true;
        ShowSheet(fit: false);
    }

    private void TrimUndo()
    {
        var keep = _undo.Take(150).Reverse().ToList();
        _undo.Clear();
        foreach (var s in keep) _undo.Push(s);
    }

    private void Undo()
    {
        if (Pending)
        {
            CancelPending();                                    // (what is being drawn: not drawn)
            return;
        }
        if (_undo.Count == 0) return;
        _redo.Push(Snapshot());
        Restore(_undo.Pop());
    }

    private void Redo()
    {
        EndPending();
        if (_redo.Count == 0) return;
        _undo.Push(Snapshot());
        Restore(_redo.Pop());
    }

    // ── Showing ───────────────────────────────────────────────────────

    private void ShowSheet(bool fit)
    {
        _frameW.Value = _sheet.W;
        _frameH.Value = _sheet.H;
        if (fit)
        {
            var box = _scroll.Bounds.Size;
            _canvas.Zoom = PixelCanvas.FitZoom(_sheet.W, _sheet.H, Math.Max(200, box.Width - 24), Math.Max(200, box.Height - 24));
        }
        _preview.Zoom = PixelCanvas.FitZoom(_sheet.W, _sheet.H, 240, 140);
        _animFrame = 0;
        _preview.SetPixels(_sheet.Frames[0], _sheet.W, _sheet.H);
        _frame = Math.Clamp(_frame, 0, _sheet.Frames.Count - 1);
        ShowFrame();
        BuildStrip();
        ShowUsed();
        UpdateTitle();
    }

    /// <summary>The frame as large as the middle of the window holds.</summary>
    private void FitZoom()
    {
        var box = _scroll.Bounds.Size;
        _canvas.Zoom = PixelCanvas.FitZoom(_sheet.W, _sheet.H, Math.Max(200, box.Width - 24), Math.Max(200, box.Height - 24));
    }

    private void ShowFrame()
    {
        ShowPixels(Frame);
        _frameText.Text = $"Frame {_frame} of {_sheet.Frames.Count} ({_sheet.W} × {_sheet.H})";
    }

    private void ShowPixels(uint[] pixels)
    {
        _canvas.SetPixels(pixels, _sheet.W, _sheet.H);
        if (_magnify.IsChecked == true) _magnified.SetPixels(pixels, _sheet.W, _sheet.H);
    }

    /// <summary>A pixel changed: the picture is unsaved, its thumbnail and colours follow.</summary>
    private void Changed()
    {
        _dirty = true;
        ShowFrame();
        if (_frame < _strip.Children.Count && _strip.Children[_frame] is Button { Content: PixelCanvas thumb })
            thumb.SetPixels(Frame, _sheet.W, _sheet.H);
        ShowUsed();
        UpdateTitle();
    }

    private void StructureChanged()
    {
        _dirty = true;
        ShowFrame();
        BuildStrip();
        UpdateTitle();
    }

    private void BuildStrip()
    {
        _strip.Children.Clear();
        var zoom = PixelCanvas.FitZoom(_sheet.W, _sheet.H, 48, 48);
        for (var i = 0; i < _sheet.Frames.Count; i++)
        {
            var thumb = new PixelCanvas { ShowGrid = false, Zoom = zoom, IsHitTestVisible = false };
            thumb.SetPixels(_sheet.Frames[i], _sheet.W, _sheet.H);
            var index = i;
            var b = new Button { Content = thumb, Padding = new Thickness(3), Margin = new Thickness(0, 0, 4, 4) };
            b.Click += (_, _) => GoTo(index);
            ToolTip.SetTip(b, $"Frame {i}");
            _strip.Children.Add(b);
        }
        MarkStrip();
    }

    private void MarkStrip()
    {
        for (var i = 0; i < _strip.Children.Count; i++)
            if (_strip.Children[i] is Button b)
            {
                b.BorderThickness = new Thickness(2);
                b.BorderBrush = i == _frame ? Palette.Brush(Palette.Highlight) : Brushes.Transparent;
            }
        _frameText.Text = $"Frame {_frame} of {_sheet.Frames.Count} ({_sheet.W} × {_sheet.H})";
    }

    private void Animate()
    {
        if (_sheet.Frames.Count == 0) return;
        _animFrame = (_animFrame + 1) % _sheet.Frames.Count;
        _preview.SetPixels(_sheet.Frames[_animFrame], _sheet.W, _sheet.H);
    }

    /// <summary>The colours the picture uses, most used first.</summary>
    private void ShowUsed()
    {
        var counts = new Dictionary<uint, int>();
        foreach (var f in _sheet.Frames)
            foreach (var p in f)
                if (p >> 24 != 0) counts[p] = counts.GetValueOrDefault(p) + 1;
        _used.Children.Clear();
        foreach (var c in counts.OrderByDescending(kv => kv.Value).Take(40).Select(kv => kv.Key))
            _used.Children.Add(Swatch(c));
    }

    private void UpdateTitle() =>
        Title = $"Sprite Editor – {(_sheet.Path is null ? "a new picture" : System.IO.Path.GetFileName(_sheet.Path))}{(_onSpare ? " (the spare page)" : "")}{(_dirty ? " •" : "")} – Nova 68";

    private string _message = "";

    private void Say(string text, bool error = false)
    {
        _message = text;
        _status.Text = text;
        _status.Foreground = Palette.Brush(error ? Palette.Error : Palette.PanelDim);
    }

    // ── Tools and colours ─────────────────────────────────────────────

    private void SetTool(Tool tool, bool? filled = null)
    {
        if (tool != _tool) EndPending();
        _tool = tool;
        if (filled is { } f) _fillShapes.IsChecked = f;
        foreach (var (t, b) in _tools) b.IsChecked = t == tool;
        _fontRow.IsVisible = tool == Tool.Text;
        ShowFrame();                                            // (the brush shown at the pointer, or not)
    }

    private void SetColour(uint c)
    {
        _colour = c;
        _current.Background = c >> 24 == 0 ? Palette.Brush(Color.FromRgb(60, 60, 60)) : new SolidColorBrush(Color.FromUInt32(c));
        _hex.Text = c >> 24 == 0 ? "see-through" : Hex(c);
    }

    private void ReadHex()
    {
        var t = (_hex.Text ?? "").Trim().TrimStart('#', '$');
        if (t.Equals("see-through", StringComparison.OrdinalIgnoreCase) || t.Equals("t", StringComparison.OrdinalIgnoreCase))
        {
            SetColour(0);
            return;
        }
        if (uint.TryParse(t, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out var v))
            SetColour(t.Length <= 6 ? 0xFF000000 | v : v);
        else SetColour(_colour);
    }

    private static string Hex(uint c) => c >> 24 == 255 ? $"#{c & 0xFFFFFF:X6}" : $"#{c:X8}";

    private Control Swatch(uint c)
    {
        var b = new Border
        {
            Width = 20, Height = 20, Margin = new Thickness(0, 0, 2, 2), CornerRadius = new CornerRadius(2),
            BorderThickness = new Thickness(1), BorderBrush = new SolidColorBrush(Color.FromArgb(70, 0, 0, 0)),
            Background = c >> 24 == 0 ? Palette.Brush(Color.FromRgb(60, 60, 60)) : new SolidColorBrush(Color.FromUInt32(c)),
            Cursor = new Cursor(StandardCursorType.Hand),
        };
        if (c >> 24 == 0) b.Child = new TextBlock { Text = "T", FontSize = 11, Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        ToolTip.SetTip(b, c >> 24 == 0 ? "See-through" : Hex(c));
        b.PointerPressed += (_, _) => SetColour(c);
        return b;
    }

    /// <summary>See-through, greys, and twelve hues in a light, a middle and a dark shade.</summary>
    private static IEnumerable<uint> DefaultPalette()
    {
        yield return 0;
        foreach (var g in new[] { 0, 34, 68, 110, 160, 210, 255 }) yield return 0xFF000000u | (uint)(g << 16 | g << 8 | g);
        for (var shade = 0; shade < 3; shade++)
            for (var h = 0; h < 12; h++)
            {
                var (s, v) = shade switch { 0 => (0.45, 1.0), 1 => (0.8, 0.9), _ => (0.85, 0.5) };
                yield return Hsv(h * 30, s, v);
            }
        // skin and wood
        foreach (var c in new uint[] { 0xFFF6C89C, 0xFFD4986C, 0xFF9A6438, 0xFF5E3A1E }) yield return c;
    }

    private static uint Hsv(double h, double s, double v)
    {
        var c = v * s;
        var x = c * (1 - Math.Abs(h / 60 % 2 - 1));
        var m = v - c;
        var (r, g, b) = (h / 60) switch { < 1 => (c, x, 0.0), < 2 => (x, c, 0.0), < 3 => (0.0, c, x), < 4 => (0.0, x, c), < 5 => (x, 0.0, c), _ => (c, 0.0, x) };
        return 0xFF000000 | (uint)Math.Round((r + m) * 255) << 16 | (uint)Math.Round((g + m) * 255) << 8 | (uint)Math.Round((b + m) * 255);
    }

    // ── Keys ──────────────────────────────────────────────────────────

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Source is TextBox) return;
        var cmd = e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control);
        var shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        if (cmd)
        {
            switch (e.Key)
            {
                case Key.Z when shift: Redo(); break;
                case Key.Z: Undo(); break;
                case Key.Y: Redo(); break;
                case Key.S: _ = Save(shift); break;
                default: return;
            }
            e.Handled = true;
            return;
        }
        if (_textAt is not null)
        {
            // Typing text: the letters are typed (TextInput), these keep it, leave it or take a letter back
            switch (e.Key)
            {
                case Key.Enter: KeepText(); break;
                case Key.Escape: CancelPending(); break;
                case Key.Back:
                    if (_text.Length > 0)
                    {
                        _text = _text[..^1];
                        ShowText();
                    }
                    break;
                default: return;
            }
            e.Handled = true;
            return;
        }
        if (e.KeyModifiers.HasFlag(KeyModifiers.Alt)) return;
        switch (e.Key)
        {
            case Key.P: SetTool(Tool.Pencil); break;
            case Key.L: SetTool(Tool.Line); break;
            case Key.R: SetTool(Tool.Box, filled: shift); break;
            case Key.E or Key.O: SetTool(Tool.Ellipse, filled: shift); break;
            case Key.W: SetTool(Tool.Polygon, filled: shift); break;
            case Key.V: SetTool(Tool.Curve); break;
            case Key.F: SetTool(Tool.Fill); break;
            case Key.S: SetTool(Tool.Spray); break;
            case Key.B: SetTool(Tool.Brush); break;
            case Key.T: SetTool(Tool.Text); break;
            case Key.I: SetTool(Tool.Picker); break;
            case Key.G: _grid.IsChecked = _grid.IsChecked != true; break;
            case Key.M: _magnify.IsChecked = _magnify.IsChecked != true; break;
            case Key.J when shift: CopyToSpare(); break;
            case Key.J: SwapSpare(); break;
            case Key.X when _brush is not null: ChangeBrush(b => b.FlippedX()); break;
            case Key.Y when _brush is not null: ChangeBrush(b => b.FlippedY()); break;
            case Key.Z when _brush is not null: ChangeBrush(b => b.Turned()); break;
            case Key.H when _brush is not null: ChangeBrush(b => shift ? b.Twice() : b.Half()); break;
            case Key.Escape when Pending: CancelPending(); break;
            case Key.Escape when _brush is not null: SetBrush(null); break;
            case Key.Enter when _corners.Count > 0: FinishPolygon(); break;
            case Key.Left when _magnify.IsChecked == true: Magnify(_magAt.X - 4, _magAt.Y); break;
            case Key.Right when _magnify.IsChecked == true: Magnify(_magAt.X + 4, _magAt.Y); break;
            case Key.Up when _magnify.IsChecked == true: Magnify(_magAt.X, _magAt.Y - 4); break;
            case Key.Down when _magnify.IsChecked == true: Magnify(_magAt.X, _magAt.Y + 4); break;
            case Key.OemComma: GoTo(_frame - 1); break;
            case Key.OemPeriod: GoTo(_frame + 1); break;
            case Key.OemPlus or Key.Add: _canvas.Zoom++; break;
            case Key.OemMinus or Key.Subtract: _canvas.Zoom--; break;
            case Key.D0 or Key.NumPad0: FitZoom(); break;
            default: return;
        }
        e.Handled = true;
    }

    // ── Little helpers ────────────────────────────────────────────────

    private static NumericUpDown Number(int value) => new()
    {
        Value = value, Minimum = 1, Maximum = 2048, Increment = 1, FormatString = "0", Width = 110, FontSize = 12,
    };

    private static Button Button(string text, Action click, string? tip = null)
    {
        var b = new Button { Content = text, FontSize = 12, Padding = new Thickness(8, 3) };
        b.Click += (_, _) => click();
        if (tip is not null) ToolTip.SetTip(b, tip);
        return b;
    }

    private static Control Gap() => new Border { Width = 10 };

    private TextBlock Dim(string text)
    {
        var t = new TextBlock { Text = text, FontSize = 12, VerticalAlignment = VerticalAlignment.Center };
        _dim.Add(t);
        return t;
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        foreach (var t in _dim) t.Foreground = Palette.Brush(Palette.PanelDim);
        _status.Foreground = Palette.Brush(Palette.PanelDim);
        _current.BorderBrush = Palette.Brush(Palette.Border);
        _scroll.Background = Palette.Brush(Palette.Mix(Palette.Panel, Colors.Black, 0.25));
        MarkStrip();
    }
}
