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
/// IMAGE LOAD and TILE LOAD read them. The tools of AMOS Like Basic's sprite editor: pencil,
/// line, box, ellipse, fill and picker, drawing mirrored, the frames played as an animation.
/// Saved as a PNG in the same layout; exported for assembler as palette indices and colours.
/// </summary>
public sealed class SpriteEditorWindow : Window
{
    private enum Tool { Pencil, Line, Box, Ellipse, Fill, Picker }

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

    private readonly PixelCanvas _canvas = new();
    private readonly PixelCanvas _preview = new() { ShowGrid = false };
    private readonly ScrollViewer _scroll = new() { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto };
    private readonly ComboBox _pictures = new() { MinWidth = 260, PlaceholderText = "Pictures in the program" };
    private readonly NumericUpDown _frameW = Number(32), _frameH = Number(32);
    private readonly Dictionary<Tool, ToggleButton> _tools = [];
    private readonly CheckBox _fillShapes = new() { Content = "Filled" };
    private readonly CheckBox _mirror = new() { Content = "Mirror draw" };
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
        foreach (var (tool, label, key) in new[]
                 {
                     (Tool.Pencil, "✎ Pencil", "P"), (Tool.Line, "╱ Line", "L"), (Tool.Box, "▭ Box", "R"),
                     (Tool.Ellipse, "◯ Ellipse", "E"), (Tool.Fill, "▧ Fill", "F"), (Tool.Picker, "⌖ Picker", "I"),
                 })
        {
            var b = new ToggleButton { Content = label, Width = 86, Margin = new Thickness(0, 0, 4, 4), FontSize = 12 };
            ToolTip.SetTip(b, $"{label[2..]} ({key})");
            b.Click += (_, _) => SetTool(tool);
            _tools[tool] = b;
            tools.Children.Add(b);
        }
        _hex.LostFocus += (_, _) => ReadHex();
        _hex.KeyDown += (_, e) => { if (e.Key == Key.Enter) { ReadHex(); _canvas.Focus(); } };
        foreach (var c in DefaultPalette()) _swatches.Children.Add(Swatch(c));
        var left = new StackPanel
        {
            Width = 196, Spacing = 8, Margin = new Thickness(10, 0, 6, 10),
            Children =
            {
                tools, _fillShapes, _mirror,
                new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8, Children = { _current, _hex } },
                Dim("Palette (T is see-through)"), _swatches,
                Dim("In this sprite"), _used,
            },
        };
        ToolTip.SetTip(_mirror, "Everything drawn is drawn mirrored left to right too");
        ToolTip.SetTip(_hex, "#RRGGBB, or #AARRGGBB with see-through");

        // ── the picture in the middle ──
        _canvas.Paint += OnPaint;
        _canvas.Hover += OnHover;
        _scroll.Content = new Border { Padding = new Thickness(8), Child = _canvas, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };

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
        main.Children.AddRange([left, right, _scroll]);
        var root = new DockPanel();
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_status, Dock.Bottom);
        root.Children.AddRange([top, _status, main]);
        Content = root;
        _panels.AddRange([top, left, right]);

        KeyDown += OnKey;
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
            if (!_dirty) return;
            e.Cancel = true;
            var answer = await Dialogs.Ask(this, "Sprite Editor", "Save the picture before closing?", "Save", "Don't Save", "Cancel");
            if (answer == 2) return;
            if (answer == 0 && !await Save(false)) return;
            _dirty = false;
            Close();
        };
        Closed += (_, _) => _animation.Stop();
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

    private void OnPaint(int x, int y, MouseButton button, PaintPhase phase)
    {
        var tool = button == MouseButton.Right ? Tool.Picker : _tool;
        if (tool == Tool.Picker)
        {
            if (In(x, y)) SetColour(Frame[y * _sheet.W + x]);
            return;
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
                    foreach (var (px, py) in Shapes.Flood(Frame, _sheet.W, _sheet.H, x, y)) Plot(px, py, false);
                    Changed();
                    return;
                }
                if (tool == Tool.Pencil) Plot(x, y);
                else DrawShape(tool, x, y);
                break;
            case PaintPhase.Move:
                if (tool == Tool.Pencil)
                {
                    foreach (var (px, py) in Shapes.Line(_lastX, _lastY, x, y)) Plot(px, py);
                    _lastX = x;
                    _lastY = y;
                }
                else if (tool != Tool.Fill) DrawShape(tool, x, y);
                break;
            case PaintPhase.Up:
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
        var fill = _fillShapes.IsChecked == true;
        var points = tool switch
        {
            Tool.Line => Shapes.Line(_x0, _y0, x, y),
            Tool.Box => Shapes.Box(_x0, _y0, x, y, fill),
            _ => Shapes.Ellipse(_x0, _y0, x, y, fill),
        };
        foreach (var (px, py) in points) Plot(px, py);
    }

    private void Plot(int x, int y, bool mirror = true)
    {
        if (In(x, y)) Frame[y * _sheet.W + x] = _colour;
        if (mirror && _mirror.IsChecked == true && In(_sheet.W - 1 - x, y)) Frame[y * _sheet.W + _sheet.W - 1 - x] = _colour;
    }

    private bool In(int x, int y) => x >= 0 && y >= 0 && x < _sheet.W && y < _sheet.H;

    private void OnHover(int x, int y)
    {
        if (x < 0 || !In(x, y))
        {
            _status.Text = _message;
            return;
        }
        var p = Frame[y * _sheet.W + x];
        _status.Text = $"x {x}  y {y}   {(p >> 24 == 0 ? "see-through" : Hex(p))}      {_message}";
    }

    // ── Frames ────────────────────────────────────────────────────────

    private void GoTo(int frame)
    {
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
        if (_undo.Count == 0) return;
        _redo.Push(Snapshot());
        Restore(_undo.Pop());
    }

    private void Redo()
    {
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
        _canvas.SetPixels(Frame, _sheet.W, _sheet.H);
        _frameText.Text = $"Frame {_frame} of {_sheet.Frames.Count} ({_sheet.W} × {_sheet.H})";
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
        Title = $"Sprite Editor – {(_sheet.Path is null ? "a new picture" : System.IO.Path.GetFileName(_sheet.Path))}{(_dirty ? " •" : "")} – Nova 68";

    private string _message = "";

    private void Say(string text, bool error = false)
    {
        _message = text;
        _status.Text = text;
        _status.Foreground = Palette.Brush(error ? Palette.Error : Palette.PanelDim);
    }

    // ── Tools and colours ─────────────────────────────────────────────

    private void SetTool(Tool tool)
    {
        _tool = tool;
        foreach (var (t, b) in _tools) b.IsChecked = t == tool;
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
        switch (e.Key)
        {
            case Key.Z when cmd && e.KeyModifiers.HasFlag(KeyModifiers.Shift): Redo(); break;
            case Key.Z when cmd: Undo(); break;
            case Key.Y when cmd: Redo(); break;
            case Key.S when cmd: _ = Save(e.KeyModifiers.HasFlag(KeyModifiers.Shift)); break;
            case Key.P: SetTool(Tool.Pencil); break;
            case Key.L: SetTool(Tool.Line); break;
            case Key.R: SetTool(Tool.Box); break;
            case Key.E: SetTool(Tool.Ellipse); break;
            case Key.F: SetTool(Tool.Fill); break;
            case Key.I: SetTool(Tool.Picker); break;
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
