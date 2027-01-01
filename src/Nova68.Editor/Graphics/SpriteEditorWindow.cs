using System.Diagnostics;
using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Interactivity;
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
/// machine's fonts, the grid, the spare page and the picture magnified beside it; and as Paint,
/// a picture's own palette, its colours changed where they are and ranges of them cycled.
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
    private readonly Stack<Step> _undo = new(), _redo = new();
    private string? _changing;                // what a slider is changing: one step to undo

    // A step to undo: the frames, their size, the one shown, the palette and its ranges
    private sealed record Step(List<uint[]> Frames, int W, int H, int Frame, uint[]? Palette, List<Nova68.Core.CycleRange> Ranges);

    // Its own palette: the colour chosen before (a range from it), the colour chosen as $AARRGGBB (kept when another
    // picture comes), the palette as shown while its ranges cycle
    private uint _previous, _colourArgb = 0xFFE04040;
    private bool _colourIndexed, _settingMode, _settingChannels;
    private uint[]? _shown;
    private double[] _phases = [];
    private readonly DispatcherTimer _cycleTimer = new() { Interval = TimeSpan.FromMilliseconds(16) };
    private readonly Stopwatch _cycleClock = new();
    private readonly CheckBox _ownPalette = new() { Content = new TextBlock { Text = "Its own palette" } };
    private readonly TextBlock _colourText = new() { FontSize = 11 };
    private readonly Slider _red = Channel(), _green = Channel(), _blue = Channel();
    private readonly StackPanel _paletteTools = new() { Spacing = 0 };
    private readonly StackPanel _cyclePanel = new() { Spacing = 6 };
    private readonly StackPanel _ranges = new() { Spacing = 8 };
    private readonly ToggleButton _cycle = new() { Content = "▶ Cycle", FontSize = 12 };
    private TextBlock _paletteLabel = null!, _usedLabel = null!;

    // Paint's tools: the brush, a polygon's corners, a curve, text being typed, the spray, the spare page
    private Brush? _brush, _brushMirrored, _brushFor, _brushForOf;
    private uint[]? _brushForPalette;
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
        _paletteLabel = Dim("Palette (T is see-through)");
        _usedLabel = Dim("In this sprite");
        var paletteButtons = new WrapPanel
        {
            Children =
            {
                Button("+ Colour", NewColour, "A new colour of its own, a copy of the one chosen"),
                Button("Range (C)", MakeRange, "The colours from the one chosen before to this one cycled (or Shift+click a colour)"),
            },
        };
        foreach (var c in paletteButtons.Children) c.Margin = new Thickness(0, 0, 4, 0);
        _paletteTools.Children.AddRange([ChannelRow("R", _red), ChannelRow("G", _green), ChannelRow("B", _blue), paletteButtons]);
        _cyclePanel.Children.AddRange([new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _cycle, Dim("Colour cycling (Tab)") } }, _ranges]);
        _cycle.IsCheckedChanged += (_, _) => { if (!_settingMode) SetCycling(_cycle.IsChecked == true); };
        _ownPalette.IsCheckedChanged += (_, _) => { if (!_settingMode) SetOwnPalette(_ownPalette.IsChecked == true); };
        ToolTip.SetTip(_ownPalette, "The picture's colours as a palette of its own, as an .n68i, DEGAS or Deluxe Paint keeps them: each pixel a number in it (0 see-through), a colour changed changes wherever it is, and ranges of them cycle. Off: any colour.");
        _cycleTimer.Tick += (_, _) => CycleTick();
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
        var options = new WrapPanel
        {
            Width = 196,
            Children = { _fillShapes, _mirror, new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _grid, _gridStep } }, _magnify },
        };
        foreach (var c in options.Children) c.Margin = new Thickness(0, 0, 12, 2);
        var left = new ScrollViewer
        {
            Width = 212, Margin = new Thickness(10, 0, 0, 10),
            Content = new StackPanel
            {
                Spacing = 8, Margin = new Thickness(0, 0, 16, 0),
                Children =
                {
                    tools,
                    options,
                    _brushRow, _fontRow,
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _current, new StackPanel { Spacing = 2, Children = { _hex, _colourText } } } },
                    _ownPalette,
                    _paletteLabel, _swatches,
                    _paletteTools,
                    _cyclePanel,
                    _usedLabel, _used,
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
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4, Children = { spare, toSpare } },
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
        MacMenus.Use(this, Menus(), UpdateMenus);
        AddHandler(KeyDownEvent, (_, e) =>                      // Tab: the colours cycling, or not (before it moves the focus)
        {
            if (e.Key != Key.Tab || e.KeyModifiers != KeyModifiers.None || e.Source is TextBox || _sheet.Palette is null || _textAt is not null) return;
            SetCycling(!_cycleTimer.IsEnabled);
            e.Handled = true;
        }, RoutingStrategies.Tunnel);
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
            _cycleTimer.Stop();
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
            Load(() => SpriteSheet.Load(p.Path, p.W, p.H, p.Count, ownPalette: true));
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit: true);
    }

    /// <summary>Opens a picture (from the project's preview).</summary>
    public void OpenPicture(string path)
    {
        Load(() => SpriteSheet.Load(path, ownPalette: true));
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
                new FilePickerFileType("Pictures") { Patterns = ["*.png", "*.n68i", "*.aseprite", "*.ase", "*.json", .. OldPatterns, .. SharedPatterns] },
                new FilePickerFileType("Aseprite") { Patterns = ["*.aseprite", "*.ase", "*.json"] },
                new FilePickerFileType("Atari ST and Amiga pictures (DEGAS, NEOchrome, Spectrum 512, IFF)") { Patterns = OldPatterns },
            ],
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        Load(() => SpriteSheet.Load(path, ownPalette: true));
        _undo.Clear();
        _redo.Clear();
        ShowSheet(fit: true);
    }

    private static string? DroppedPicture(DragEventArgs e) =>
        e.DataTransfer.TryGetFiles()?.Select(f => f.TryGetLocalPath()).OfType<string>()
            .FirstOrDefault(p => System.IO.Path.GetExtension(p).ToLowerInvariant() is ".png" or ".n68i" or ".aseprite" or ".ase" or ".json" || Nova68.Core.OldPictures.Known(p));

    // The old computers' pictures the sprite editor opens, as NovaOS's Paint does (Nova68.Core.OldPictures)
    // … and those every computer came to share, and True Paint's animation (its first frame)
    private static readonly string[] SharedPatterns = ["*.gif", "*.jpg", "*.jpeg", "*.tif", "*.tiff", "*.tpa"];
    private static readonly string[] OldPatterns = ["*.pi1", "*.pi2", "*.pi3", "*.pc1", "*.pc2", "*.pc3", "*.neo", "*.spu", "*.spc", "*.iff", "*.ilbm", "*.lbm", "*.img", "*.crg", "*.ol"];

    private void Load(Func<SpriteSheet> load)
    {
        EndPending();
        try
        {
            _sheet = load();
            _frame = 0;
            _dirty = false;
            var palette = _sheet.Palette is { } pal
                ? $" Its own palette of {pal.Length - 1} colours" + (_sheet.Ranges.Count > 0 ? $", {_sheet.Ranges.Count} range{(_sheet.Ranges.Count == 1 ? "" : "s")} of them cycling (Tab shows them)." : ".")
                : "";
            Say(_sheet.Source is { } source
                ? $"{System.IO.Path.GetFileName(source)}: {_sheet.W} × {_sheet.H}, as a new picture: Save keeps it beside it as an .n68i or a PNG, never over it."
                    + palette + (_sheet.Lost is { } lost ? $" Not kept here: {lost}." : "")
                : $"{System.IO.Path.GetFileName(_sheet.Path)}: {_sheet.Frames.Count} frame{(_sheet.Frames.Count == 1 ? "" : "s")} of {_sheet.W} × {_sheet.H}." + palette);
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
            var ext = _sheet.Palette is null ? ".png" : ".n68i";      // (its own palette and its ranges: kept by an .n68i)
            var name = path is not null ? System.IO.Path.GetFileName(path)
                : _sheet.Source is { } source ? System.IO.Path.GetFileNameWithoutExtension(source) + ext
                : $"sprite_W{_sheet.W}_H{_sheet.H}_B{_sheet.Frames.Count}{ext}";
            var beside = (path ?? _sheet.Source) is { } where ? System.IO.Path.GetDirectoryName(where) : null;
            var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Picture", SuggestedFileName = name, DefaultExtension = ext[1..],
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
                if (format <= 1 && _sheet.Palette is null)            // (its own palette: its numbers as they are)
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
                (SpriteSheet.IsN68i(path) ? $", {Nova68.Core.N68Image.FormatName(_sheet.ImageFormat)}" : "") +
                (_sheet.Palette is null ? "." : SpriteSheet.IsN68i(path) && _sheet.ImageFormat is Nova68.Core.N68Image.Indexed or Nova68.Core.N68Image.Bitplanes
                    ? $", its own palette{(_sheet.Ranges.Count > 0 ? " and its cycling" : "")}."
                    : ": its colours, not its palette's numbers or its cycling (an .n68i of a palette keeps them)."));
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
        var colour = 0;                                         // (its own palette: its numbers as they are)
        if (_sheet.Palette is null)
        {
            var first = await Dialogs.Prompt(this, "Export for Assembler", "Its colours from palette colour (1–255):", "16");
            if (!int.TryParse(first, out colour)) return;
        }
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
        if (DrawingBrush is not { } brush)
        {
            Dot(x, y, mirror);
            return;
        }
        brush.Stamp(Frame, _sheet.W, _sheet.H, x, y);
        if (mirror && _mirror.IsChecked == true) _brushMirrored!.Stamp(Frame, _sheet.W, _sheet.H, _sheet.W - x - brush.W % 2, y);
    }

    // The brush for this picture: its numbers, or its colours (Brush.For), made once for each brush and palette
    private Brush? DrawingBrush
    {
        get
        {
            if (_brush is null) return null;
            if (_brushFor is null || _brushForOf != _brush || !ReferenceEquals(_brushForPalette, _sheet.Palette))
            {
                _brushFor = _brush.For(_sheet.Palette);
                _brushMirrored = _brushFor.FlippedX();
                (_brushForOf, _brushForPalette) = (_brush, _sheet.Palette);
            }
            return _brushFor;
        }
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
                if (Brush.Take(Frame, _sheet.W, _sheet.H, x0, y0, x1, y1, _sheet.Palette) is not { } brush) return;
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
        _brushFor = null;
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
        DrawingBrush!.Stamp(shown, _sheet.W, _sheet.H, gx, gy);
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
        var what = _sheet.Palette is null ? (p >> 24 == 0 ? "see-through" : Hex(p)) : p == 0 ? "0, see-through" : $"colour {p}, {Hex(_sheet.Colour(p))}";
        _status.Text = $"x {x}  y {y}   {what}      {_message}";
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
        if (on) _magnified.SetPixels(_sheet.Argb(Frame, _shown), _sheet.W, _sheet.H);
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
        var (sheet, frame, dirty) = _spare ?? (new SpriteSheet(_sheet.W, _sheet.H, _sheet.Frames.Count, _sheet.Across) { Palette = (uint[]?)_sheet.Palette?.Clone() }, 0, false);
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
        var copy = _sheet.Like(_sheet.W, _sheet.H, _sheet.Across);
        (copy.Path, copy.Source) = (null, null);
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
        _changing = null;
        EndPending();                                           // (a polygon, a curve or text before it: done)
        _undo.Push(Snapshot());
        if (_undo.Count > 200) TrimUndo();
        _redo.Clear();
    }

    private Step Snapshot() =>
        new([.. _sheet.Frames.Select(f => (uint[])f.Clone())], _sheet.W, _sheet.H, _frame, (uint[]?)_sheet.Palette?.Clone(), [.. _sheet.Ranges]);

    private void Restore(Step s)
    {
        if (s.W != _sheet.W || s.H != _sheet.H) _sheet = _sheet.Like(s.W, s.H, _sheet.Across);
        _sheet.Frames.Clear();
        _sheet.Frames.AddRange(s.Frames.Select(f => (uint[])f.Clone()));
        _sheet.Palette = (uint[]?)s.Palette?.Clone();
        _sheet.Ranges = [.. s.Ranges];
        _changing = null;
        _frame = Math.Min(s.Frame, _sheet.Frames.Count - 1);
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
        _frame = Math.Clamp(_frame, 0, _sheet.Frames.Count - 1);
        ShowMode();
        _preview.SetPixels(_sheet.Argb(_sheet.Frames[0]), _sheet.W, _sheet.H);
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
        var shown = _sheet.Argb(pixels, _shown);
        _canvas.SetPixels(shown, _sheet.W, _sheet.H);
        if (_magnify.IsChecked == true) _magnified.SetPixels(shown, _sheet.W, _sheet.H);
    }

    /// <summary>A pixel changed: the picture is unsaved, its thumbnail and colours follow.</summary>
    private void Changed()
    {
        _dirty = true;
        ShowFrame();
        if (_frame < _strip.Children.Count && _strip.Children[_frame] is Button { Content: PixelCanvas thumb })
            thumb.SetPixels(_sheet.Argb(Frame), _sheet.W, _sheet.H);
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
            thumb.SetPixels(_sheet.Argb(_sheet.Frames[i]), _sheet.W, _sheet.H);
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
        _preview.SetPixels(_sheet.Argb(_sheet.Frames[_animFrame], _shown), _sheet.W, _sheet.H);
    }

    /// <summary>The colours the picture uses, most used first.</summary>
    private void ShowUsed()
    {
        if (_sheet.Palette is not null) return;                // (its own palette shows them)
        var counts = new Dictionary<uint, int>();
        foreach (var f in _sheet.Frames)
            foreach (var p in f)
                if (p >> 24 != 0) counts[p] = counts.GetValueOrDefault(p) + 1;
        _used.Children.Clear();
        foreach (var c in counts.OrderByDescending(kv => kv.Value).Take(40).Select(kv => kv.Key))
            _used.Children.Add(Swatch(c, c));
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

    /// <summary>The colour drawn with: $AARRGGBB, or with its own palette a colour's number (0 see-through).</summary>
    private void SetColour(uint c)
    {
        if (c != _colour) _previous = _colour;
        _colour = c;
        ShowChosen();
    }

    private void ShowChosen()
    {
        var argb = _sheet.Colour(_colour);
        _colourArgb = argb;
        _current.Background = argb >> 24 == 0 ? Palette.Brush(Color.FromRgb(60, 60, 60)) : new SolidColorBrush(Color.FromUInt32(argb));
        _hex.Text = argb >> 24 == 0 ? "see-through" : Hex(argb);
        if (_sheet.Palette is not { } pal) return;
        _colourText.Text = _colour == 0 ? "Colour 0, see-through" : $"Colour {_colour} of {pal.Length - 1}";
        _settingChannels = true;
        (_red.Value, _green.Value, _blue.Value) = (argb >> 16 & 255, argb >> 8 & 255, argb & 255);
        _settingChannels = false;
        _red.IsEnabled = _green.IsEnabled = _blue.IsEnabled = _colour != 0;
        MarkSwatches();
    }

    private void ReadHex()
    {
        var t = (_hex.Text ?? "").Trim().TrimStart('#', '$');
        if (t.Equals("see-through", StringComparison.OrdinalIgnoreCase) || t.Equals("t", StringComparison.OrdinalIgnoreCase))
        {
            SetColour(0);
            return;
        }
        var ok = uint.TryParse(t, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out var v);
        if (_sheet.Palette is not null)
        {
            if (ok && _colour != 0) SetEntry(_colour, t.Length <= 6 ? 0xFF000000 | v : v);   // (its own palette: the colour changed)
            ShowChosen();
        }
        else if (ok) SetColour(t.Length <= 6 ? 0xFF000000 | v : v);
        else SetColour(_colour);
    }

    private static string Hex(uint c) => c >> 24 == 255 ? $"#{c & 0xFFFFFF:X6}" : $"#{c:X8}";

    // A colour to choose: its value (a colour, or a number in its own palette) and how it looks
    private Border Swatch(uint value, uint c, int size = 20)
    {
        var small = size < 16;
        var b = new Border
        {
            Width = size, Height = size, Margin = new Thickness(0, 0, small ? 1 : 2, small ? 1 : 2), CornerRadius = new CornerRadius(small ? 1 : 2),
            BorderThickness = new Thickness(1), BorderBrush = SwatchEdge, Tag = value,
            Background = c >> 24 == 0 ? Palette.Brush(Color.FromRgb(60, 60, 60)) : new SolidColorBrush(Color.FromUInt32(c)),
            Cursor = new Cursor(StandardCursorType.Hand),
        };
        if (c >> 24 == 0) b.Child = new TextBlock { Text = "T", FontSize = small ? 8 : 11, Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        var indexed = _sheet.Palette is not null && value <= 255;
        ToolTip.SetTip(b, indexed ? (value == 0 ? "0: see-through" : $"Colour {value}: {Hex(c)}. Shift+click: the colours from the one chosen to this one cycled.")
            : c >> 24 == 0 ? "See-through" : Hex(c));
        b.PointerPressed += (_, e) =>
        {
            SetColour(value);
            if (indexed && e.KeyModifiers.HasFlag(KeyModifiers.Shift)) MakeRange();    // (a range from the one chosen before)
        };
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

    // ── The Mac's menu bar ────────────────────────────────────────────

    private readonly Dictionary<Tool, MenuItem> _toolItems = [];
    private readonly List<MenuItem> _brushItems = [];
    private MenuItem? _filledItem, _mirrorItem, _gridItem, _magnifyItem, _playItem;

    // The editor's buttons and keys as menus, for the Mac's menu bar (MacMenus)
    private List<object> Menus()
    {
        static MenuItem Item(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None) =>
            new() { Header = header, Command = new Command(run), InputGesture = key == Key.None ? null : new KeyGesture(key, mods) };
        MenuItem Check(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None)
        {
            var item = Item(header, run, key, mods);
            item.ToggleType = MenuItemToggleType.CheckBox;
            return item;
        }
        void Flip(CheckBox box) => box.IsChecked = box.IsChecked != true;
        const KeyModifiers Cmd = KeyModifiers.Meta, Shift = KeyModifiers.Shift;

        var tools = new MenuItem { Header = "_Tools" };
        foreach (var (tool, name, key) in new[]
                 {
                     (Tool.Pencil, "Pencil", Key.P), (Tool.Line, "Line", Key.L), (Tool.Box, "Box", Key.R), (Tool.Ellipse, "Ellipse", Key.E),
                     (Tool.Polygon, "Polygon", Key.W), (Tool.Curve, "Curve", Key.V), (Tool.Fill, "Fill", Key.F), (Tool.Spray, "Spray", Key.S),
                     (Tool.Brush, "Brush", Key.B), (Tool.Text, "Text", Key.T), (Tool.Picker, "Picker", Key.I),
                 })
        {
            var item = Item(name, () => SetTool(tool), key);
            item.ToggleType = MenuItemToggleType.Radio;
            _toolItems[tool] = item;
            tools.Items.Add(item);
        }
        tools.Items.Add(new Separator());
        tools.Items.Add(_filledItem = Check("Filled Shapes", () => Flip(_fillShapes)));
        tools.Items.Add(_mirrorItem = Check("Mirror Draw", () => Flip(_mirror), Key.Oem2));
        tools.Items.Add(Item("A Range of Colours to Cycle", MakeRange, Key.C));

        var brush = new MenuItem { Header = "_Brush" };
        foreach (var item in new[]
                 {
                     Item("Turn Over Left to Right", () => ChangeBrush(b => b.FlippedX()), Key.X),
                     Item("Turn Over Top to Bottom", () => ChangeBrush(b => b.FlippedY()), Key.Y),
                     Item("Turn a Quarter Round", () => ChangeBrush(b => b.Turned()), Key.Z),
                     Item("Half as Large", () => ChangeBrush(b => b.Half()), Key.H),
                     Item("Twice as Large", () => ChangeBrush(b => b.Twice()), Key.H, Shift),
                     Item("Draw with a Pixel", () => SetBrush(null), Key.Escape),
                 })
        {
            _brushItems.Add(item);
            brush.Items.Add(item);
        }

        return
        [
            new MenuItem
            {
                Header = "_File",
                Items =
                {
                    Item("New…", () => _ = NewSheet(), Key.N, Cmd), Item("Open…", () => _ = OpenFile(), Key.O, Cmd),
                    Item("Save", () => _ = Save(false), Key.S, Cmd), Item("Save As…", () => _ = Save(true), Key.S, Cmd | Shift),
                    Item("Export for Assembler…", () => _ = ExportAsm(), Key.E, Cmd),
                    new Separator(),
                    Item("Close", Close, Key.W, Cmd),
                },
            },
            new MenuItem
            {
                Header = "_Edit",
                Items =
                {
                    Item("Undo", Undo, Key.Z, Cmd), Item("Redo", Redo, Key.Z, Cmd | Shift),
                    new Separator(),
                    Item("Swap with the Spare Page", SwapSpare, Key.J), Item("Copy to the Spare Page", CopyToSpare, Key.J, Shift),
                },
            },
            tools,
            brush,
            new MenuItem
            {
                Header = "F_rames",
                Items =
                {
                    Item("The Frame Before", () => GoTo(_frame - 1), Key.OemComma), Item("The Next Frame", () => GoTo(_frame + 1), Key.OemPeriod),
                    new Separator(),
                    Item("New Frame", NewFrame), Item("Copy Frame", CopyFrame), Item("Delete Frame", DeleteFrame),
                    new Separator(),
                    (_playItem = Check("Play", () => _play.IsChecked = _play.IsChecked != true)),
                },
            },
            new MenuItem
            {
                Header = "_View",
                Items =
                {
                    (_gridItem = Check("Grid", () => Flip(_grid), Key.G)), (_magnifyItem = Check("Magnify", () => Flip(_magnify), Key.M)),
                    new Separator(),
                    Item("Larger", () => _canvas.Zoom++, Key.OemPlus), Item("Smaller", () => _canvas.Zoom--, Key.OemMinus),
                    Item("As Large as Fits", FitZoom, Key.D0),
                },
            },
        ];
    }

    // The menus as the editor is now: the tool chosen, what is ticked, the brush's only with a brush
    private void UpdateMenus()
    {
        foreach (var (tool, item) in _toolItems) item.IsChecked = tool == _tool;
        foreach (var item in _brushItems) item.IsEnabled = _brush is not null;
        if (_filledItem is not null) _filledItem.IsChecked = _fillShapes.IsChecked == true;
        if (_mirrorItem is not null) _mirrorItem.IsChecked = _mirror.IsChecked == true;
        if (_gridItem is not null) _gridItem.IsChecked = _grid.IsChecked == true;
        if (_magnifyItem is not null) _magnifyItem.IsChecked = _magnify.IsChecked == true;
        if (_playItem is not null) _playItem.IsChecked = _play.IsChecked == true;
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
            case Key.C: MakeRange(); break;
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

    // ── Its own palette and its colours cycled ───────────────────────

    /// <summary>The colours shown for this picture: any colour, or its own palette with its tools and ranges; the colour
    /// chosen made one of this picture's.</summary>
    private void ShowMode()
    {
        var pal = _sheet.Palette;
        if (pal is not null && (!_colourIndexed || _colour >= pal.Length))
        {
            _colour = _colourArgb >> 24 == 0 ? 0 : Palettes.Nearest(pal, _colourArgb);
            _previous = _colour;
        }
        else if (pal is null && _colourIndexed) _colour = _colourArgb;
        _colourIndexed = pal is not null;
        _settingMode = true;
        _ownPalette.IsChecked = pal is not null;
        _settingMode = false;
        _paletteTools.IsVisible = _cyclePanel.IsVisible = _colourText.IsVisible = pal is not null;
        _used.IsVisible = _usedLabel.IsVisible = pal is null;
        _paletteLabel.Text = pal is null ? "Palette (T is see-through)" : "Its colours (T is see-through)";
        _phases = new double[_sheet.Ranges.Count];
        _shown = null;
        if (pal is null || _sheet.Ranges.Count == 0) SetCycling(false);
        ShowPalette();
        ShowRanges();
        ShowChosen();
    }

    /// <summary>Its own palette (Paint's Colours → Its Own), or any colour again (→ NovaOS's): its pixels numbered or
    /// coloured, one step to undo.</summary>
    private void SetOwnPalette(bool on)
    {
        if (on == (_sheet.Palette is not null)) return;
        Remember();
        if (on)
        {
            var had = _sheet.ToOwnPalette(_colourArgb);
            Say(had > 255
                ? $"Its own palette: of its {had} colours the 255 most used, the others drawn in their nearest."
                : $"Its own palette: its {had} colours, numbered from 1 (0 is see-through). A colour changed here changes wherever it is; a range of them can cycle.");
        }
        else
        {
            SetCycling(false);
            _sheet.ToAnyColours();
            Say("Any colour again: its palette and its ranges are gone (Cmd+Z brings them back).");
        }
        _dirty = true;
        ShowSheet(fit: false);
    }

    private void ShowPalette()
    {
        _swatches.Children.Clear();
        if (_sheet.Palette is { } pal)
        {
            var size = pal.Length > 48 ? 10 : 20;
            for (var i = 0; i < pal.Length; i++) _swatches.Children.Add(Swatch((uint)i, i == 0 ? 0 : pal[i], size));
        }
        else
            foreach (var c in DefaultPalette()) _swatches.Children.Add(Swatch(c, c));
        MarkSwatches();
    }

    // The colour chosen outlined in white, the one before in the accent (a range goes from it to this one)
    private void MarkSwatches()
    {
        if (_sheet.Palette is null) return;
        foreach (var b in _swatches.Children.OfType<Border>())
        {
            var v = b.Tag is uint t ? t : uint.MaxValue;
            b.BorderThickness = new Thickness(v == _colour || v == _previous ? 2 : 1);
            b.BorderBrush = v == _colour ? Brushes.White : v == _previous ? Palette.Brush(Palette.Highlight) : SwatchEdge;
        }
    }

    private void UpdateSwatch(uint index)
    {
        if (_swatches.Children.OfType<Border>().FirstOrDefault(b => b.Tag is uint v && v == index) is { } b)
            b.Background = new SolidColorBrush(Color.FromUInt32(_sheet.Colour(index)));
    }

    /// <summary>A colour of its own palette changed (its sliders, its #RRGGBB): wherever it is, at once.</summary>
    private void SetEntry(uint index, uint argb)
    {
        if (_sheet.Palette is not { } pal || index == 0 || index >= pal.Length || pal[index] == argb) return;
        RememberOnce($"colour {index}");
        _sheet.Palette![index] = argb;
        _dirty = true;
        if (_shown is not null) _shown = Palettes.Cycled(_sheet.Palette, _sheet.Ranges, _phases);
        UpdateSwatch(index);
        ShowChosen();
        RedrawAll();
        UpdateTitle();
    }

    private void ChannelsChanged()
    {
        if (_settingChannels || _sheet.Palette is null || _colour == 0) return;
        SetEntry(_colour, 0xFF000000u | (uint)_red.Value << 16 | (uint)_green.Value << 8 | (uint)_blue.Value);
    }

    /// <summary>A new colour of its own, a copy of the one chosen, chosen (Paint's A New Colour).</summary>
    private void NewColour()
    {
        if (_sheet.Palette is not { } pal) return;
        if (pal.Length >= 256)
        {
            Say("Its palette is full: 255 colours and see-through.", true);
            return;
        }
        Remember();
        var argb = _sheet.Colour(_colour);
        _sheet.Palette = [.. pal, argb >> 24 == 0 ? 0xFF808080 : argb];
        _dirty = true;
        _shown = null;
        UpdateTitle();
        ShowPalette();
        SetColour((uint)pal.Length);
        Say($"Colour {pal.Length}, a copy of the one chosen: change it with R, G and B, or its #RRGGBB.");
    }

    private const int MostRanges = 4;               // (as many as Paint keeps)

    /// <summary>A range of the colours from the one chosen before to this one, cycled 8 steps a second (Paint's C).</summary>
    private void MakeRange()
    {
        if (_sheet.Palette is null) return;
        uint low = Math.Min(_previous, _colour), high = Math.Max(_previous, _colour);
        if (low == 0 || low == high)
        {
            Say("A range goes from the colour chosen before to the one chosen now: choose one, then Shift+click another.", true);
            return;
        }
        if (_sheet.Ranges.Count >= MostRanges)
        {
            Say($"It has {MostRanges} ranges, as many as Paint keeps: take one away first.", true);
            return;
        }
        Remember();
        _sheet.Ranges.Add(new Nova68.Core.CycleRange((int)low, (int)high, Palettes.Rate(8), true, false));
        _phases = new double[_sheet.Ranges.Count];
        _dirty = true;
        UpdateTitle();
        ShowRanges();
        SetCycling(true);
        Say($"Colours {low}–{high} cycle, 8 steps a second: Tab stops and starts them, ⇄ turns them the other way.");
    }

    private void ShowRanges()
    {
        _ranges.Children.Clear();
        for (var k = 0; k < _sheet.Ranges.Count; k++)
        {
            var r = _sheet.Ranges[k];
            var index = k;
            var on = new CheckBox { IsChecked = r.Active, Content = new TextBlock { Text = $"Colours {r.Low}–{r.High}" }, FontSize = 12 };
            on.IsCheckedChanged += (_, _) => ChangeRange(index, x => x with { Active = on.IsChecked == true }, $"range {index} on");
            var reverse = new ToggleButton { Content = "⇄", IsChecked = r.Reverse, FontSize = 12, Padding = new Thickness(7, 2) };
            reverse.IsCheckedChanged += (_, _) => ChangeRange(index, x => x with { Reverse = reverse.IsChecked == true }, $"range {index} way");
            ToolTip.SetTip(reverse, "The other way");
            var speed = new Slider { Minimum = 0, Maximum = 60, Value = Palettes.StepsASecond(r.Rate), Width = 130 };
            var speedText = new TextBlock { Text = $"{Palettes.StepsASecond(r.Rate):0.#}/s", FontSize = 11, VerticalAlignment = VerticalAlignment.Center };
            speed.PropertyChanged += (_, e) =>
            {
                if (e.Property != RangeBase.ValueProperty) return;
                speedText.Text = $"{speed.Value:0.#}/s";
                ChangeRange(index, x => x with { Rate = Palettes.Rate(speed.Value) }, $"range {index} speed");
            };
            ToolTip.SetTip(speed, "Steps a second (Deluxe Paint's rate: 16384 is 60)");
            _ranges.Children.Add(new StackPanel
            {
                Spacing = 2,
                Children =
                {
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 4, Children = { on, reverse, Button("✕", () => DeleteRange(index), "No longer cycled") } },
                    new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, Children = { speed, speedText } },
                },
            });
        }
        _cycle.IsEnabled = _sheet.Ranges.Count > 0;
    }

    private void ChangeRange(int k, Func<Nova68.Core.CycleRange, Nova68.Core.CycleRange> change, string what)
    {
        if (k >= _sheet.Ranges.Count) return;
        RememberOnce(what);
        _sheet.Ranges[k] = change(_sheet.Ranges[k]);
        _dirty = true;
        UpdateTitle();
        if (_shown is not null && _sheet.Palette is { } pal)
        {
            _shown = Palettes.Cycled(pal, _sheet.Ranges, _phases);
            RedrawAll();
        }
    }

    private void DeleteRange(int k)
    {
        if (k >= _sheet.Ranges.Count) return;
        Remember();
        _sheet.Ranges.RemoveAt(k);
        _phases = new double[_sheet.Ranges.Count];
        _dirty = true;
        UpdateTitle();
        ShowRanges();
        if (_sheet.Ranges.Count == 0) SetCycling(false);
        else if (_shown is not null) _shown = null;
        RedrawAll();
    }

    /// <summary>Its ranges cycling (Tab), as Paint shows them; stopped, its colours as they are.</summary>
    private void SetCycling(bool on)
    {
        if (on && (_sheet.Palette is null || _sheet.Ranges.Count == 0)) on = false;
        _settingMode = true;
        _cycle.IsChecked = on;
        _settingMode = false;
        if (on)
        {
            if (_phases.Length != _sheet.Ranges.Count) _phases = new double[_sheet.Ranges.Count];
            _cycleClock.Restart();
            _cycleTimer.Start();
            return;
        }
        _cycleTimer.Stop();
        if (_shown is null) return;
        _shown = null;
        RedrawAll();
    }

    private void CycleTick()
    {
        if (_sheet.Palette is not { } pal || _sheet.Ranges.Count == 0)
        {
            SetCycling(false);
            return;
        }
        var seconds = _cycleClock.Elapsed.TotalSeconds;
        _cycleClock.Restart();
        if (_phases.Length != _sheet.Ranges.Count) _phases = new double[_sheet.Ranges.Count];
        var moved = _shown is null;
        for (var k = 0; k < _sheet.Ranges.Count; k++)
        {
            var r = _sheet.Ranges[k];
            if (!r.Active) continue;
            var before = Math.Floor(_phases[k]);
            _phases[k] += Palettes.StepsASecond(r.Rate) * seconds;
            if (Math.Floor(_phases[k]) != before) moved = true;
        }
        if (!moved) return;
        _shown = Palettes.Cycled(pal, _sheet.Ranges, _phases);
        ShowFrame();
        if (_sheet.Frames.Count > 0) _preview.SetPixels(_sheet.Argb(_sheet.Frames[_animFrame % _sheet.Frames.Count], _shown), _sheet.W, _sheet.H);
        if (_pointer.X >= 0) Ghost(_pointer.X, _pointer.Y);
    }

    /// <summary>The frame, the frames' pictures and the animation drawn again (a colour changed).</summary>
    private void RedrawAll()
    {
        ShowFrame();
        for (var i = 0; i < _strip.Children.Count && i < _sheet.Frames.Count; i++)
            if (_strip.Children[i] is Button { Content: PixelCanvas thumb }) thumb.SetPixels(_sheet.Argb(_sheet.Frames[i]), _sheet.W, _sheet.H);
        if (_sheet.Frames.Count > 0) _preview.SetPixels(_sheet.Argb(_sheet.Frames[_animFrame % _sheet.Frames.Count], _shown), _sheet.W, _sheet.H);
    }

    /// <summary>One step to undo for a change made bit by bit (a slider dragged).</summary>
    private void RememberOnce(string what)
    {
        if (_changing == what) return;
        Remember();
        _changing = what;
    }

    private static readonly IBrush SwatchEdge = new SolidColorBrush(Color.FromArgb(70, 0, 0, 0));

    private static Slider Channel() => new()
    {
        Minimum = 0, Maximum = 255, Width = 160, Height = 34, SmallChange = 1, LargeChange = 16,
        IsSnapToTickEnabled = true, TickFrequency = 1,
    };

    private StackPanel ChannelRow(string name, Slider slider)
    {
        slider.PropertyChanged += (_, e) => { if (e.Property == RangeBase.ValueProperty) ChannelsChanged(); };
        ToolTip.SetTip(slider, $"The colour's {name switch { "R" => "red", "G" => "green", _ => "blue" }}, 0–255");
        var label = Dim(name);
        label.Width = 12;
        return new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6, Children = { label, slider } };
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
