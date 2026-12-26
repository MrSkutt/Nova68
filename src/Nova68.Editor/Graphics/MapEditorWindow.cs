using System.Text.Json;
using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;

namespace Nova68.Editor.Graphics;

/// <summary>
/// Graphics → Map Editor: a level drawn with the tiles of a tileset, saved as the .amosmap that
/// MAP LOAD reads (AMOS Like Basic's map file: Width, Height and the cells, −1 = empty; other
/// fields in it are kept). Pencil, line, box, fill and picker; the right button erases.
/// </summary>
public sealed class MapEditorWindow : Window
{
    private enum Tool { Pencil, Line, Box, Fill, Picker }

    private readonly Func<(string Text, string? Path)> _program;
    private SpriteSheet? _tiles;
    private int _tileSize = 16;
    private string? _suggest;                   // the name Save suggests for a map from a Tiled map
    private int _mapW = 40, _mapH = 12;
    private int[] _cells = Enumerable.Repeat(-1, 40 * 12).ToArray();
    private string? _mapPath;
    private JsonObject? _mapJson;             // the file as read, so its other fields are kept
    private int _chosen;                      // the tile drawn with
    private Tool _tool = Tool.Pencil;
    private bool _dirty;
    private int _x0, _y0, _lastX, _lastY;
    private int[]? _before;
    private readonly Stack<(int W, int H, int[] Cells)> _undo = new(), _redo = new();

    private readonly PixelCanvas _map = new() { Zoom = 2 };
    private readonly PixelCanvas _palette = new() { Zoom = 2, ShowGrid = false };
    private readonly ScrollViewer _mapScroll = new() { HorizontalScrollBarVisibility = ScrollBarVisibility.Auto };
    private readonly ComboBox _fromProgram = new() { MinWidth = 300 };
    private readonly NumericUpDown _size = Number(16, 8, 128), _w = Number(40, 1, 256), _h = Number(12, 1, 256);
    private readonly Dictionary<Tool, ToggleButton> _tools = [];
    private readonly CheckBox _fillBox = new() { Content = "Filled" };
    private readonly TextBlock _status = new() { Margin = new Thickness(10, 4), FontSize = 12 };
    private readonly List<TextBlock> _dim = [];
    private string _message = "";
    private int _paletteWidth;

    public MapEditorWindow(Func<(string Text, string? Path)> program)
    {
        _program = program;
        Title = "Map Editor – Nova 68";
        Width = 1100;
        Height = 720;

        _fromProgram.SelectionChanged += (_, _) => _ = OpenFromProgram();
        var top = new WrapPanel
        {
            Margin = new Thickness(10, 8),
            Children =
            {
                _fromProgram, Gap(),
                Button("New Map…", () => _ = NewMap()), Button("Open Map…", () => _ = OpenMap()),
                Button("Open Tileset…", () => _ = OpenTileset()),
                Button("Save", () => _ = Save(false)), Button("Save As…", () => _ = Save(true)), Gap(),
                Dim("Tile"), _size, Gap(), Dim("Map"), _w, Dim("×"), _h,
                Button("Resize", Resize, "The map this many tiles wide and high (cut or filled with empty)"), Gap(),
                Button("−", () => _map.Zoom--, "Smaller (−, or Cmd/Ctrl and the wheel)"), Button("+", () => _map.Zoom++, "Larger (+)"),
                Button("Fit", () => ShowMap(fit: true), "The map's height in the window (0)"),
            },
        };
        foreach (var c in top.Children) c.Margin = new Thickness(0, 0, 6, 4);
        _size.ValueChanged += (_, _) =>
        {
            var s = (int)(_size.Value ?? 16);
            if (s == _tileSize || _tiles?.Path is not { } path) return;
            LoadTileset(path, s);
        };

        var tools = new WrapPanel { Width = 270 };
        foreach (var (tool, label, key) in new[]
                 {
                     (Tool.Pencil, "✎ Pencil", "P"), (Tool.Line, "╱ Line", "L"), (Tool.Box, "▭ Box", "R"),
                     (Tool.Fill, "▧ Fill", "F"), (Tool.Picker, "⌖ Picker", "I"),
                 })
        {
            var b = new ToggleButton { Content = label, Width = 86, Margin = new Thickness(0, 0, 4, 4), FontSize = 12 };
            ToolTip.SetTip(b, $"{label[2..]} ({key})");
            b.Click += (_, _) => SetTool(tool);
            _tools[tool] = b;
            tools.Children.Add(b);
        }
        _palette.Paint += (x, y, _, phase) => { if (phase == PaintPhase.Down) ChooseTile(x, y); };
        var left = new DockPanel { Width = 290, Margin = new Thickness(10, 0, 6, 10) };
        var leftTop = new StackPanel
        {
            Spacing = 8,
            Children =
            {
                tools, _fillBox, Dim("The right button erases. Cmd/Ctrl+Z undoes."),
                new StackPanel
                {
                    Orientation = Orientation.Horizontal, Spacing = 4,
                    Children =
                    {
                        Dim("The tiles (click one to draw with it)"),
                        Button("−", () => _palette.Zoom--, "The tiles smaller"), Button("+", () => _palette.Zoom++, "The tiles larger"),
                    },
                },
            },
        };
        DockPanel.SetDock(leftTop, Dock.Top);
        left.Children.AddRange([leftTop, new ScrollViewer { Content = _palette, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto }]);

        _map.Paint += OnPaint;
        _map.Hover += OnHover;
        _mapScroll.Content = new Border { Padding = new Thickness(8), Child = _map };

        var main = new DockPanel();
        DockPanel.SetDock(left, Dock.Left);
        main.Children.AddRange([left, _mapScroll]);
        var root = new DockPanel();
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_status, Dock.Bottom);
        root.Children.AddRange([top, _status, main]);
        Content = root;

        KeyDown += OnKey;
        MacMenus.Use(this, Menus(), () => { foreach (var (tool, item) in _toolItems) item.IsChecked = tool == _tool; });
        Opened += (_, _) =>
        {
            FillProgramList();
            SetTool(Tool.Pencil);
            ShowMap();
            ShowPalette();
        };
        Closing += async (_, e) =>
        {
            if (!_dirty) return;
            e.Cancel = true;
            var answer = await Dialogs.Ask(this, "Map Editor", "Save the map before closing?", "Save", "Don't Save", "Cancel");
            if (answer == 2) return;
            if (answer == 0 && !await Save(false)) return;
            _dirty = false;
            Close();
        };
        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
    }

    // ── The program's tilesets and maps ───────────────────────────────

    private sealed record Choice(string Label, string? Tileset, int Size, string? Map);

    /// <summary>Each MAP LOAD with the TILE LOAD before it, and the tilesets on their own.</summary>
    private void FillProgramList()
    {
        var (text, path) = _program();
        var folder = path is null ? Environment.CurrentDirectory : System.IO.Path.GetDirectoryName(path)!;
        var choices = new List<Choice>();
        ProgramGraphics.Picture? tileset = null;
        foreach (var line in text.Split('\n'))
        {
            if (ProgramGraphics.Pictures(line, folder) is [{ Tileset: true } t]) tileset = t;
            foreach (var map in ProgramGraphics.Maps(line, folder))
                choices.Add(new Choice($"{System.IO.Path.GetFileName(map)}{(tileset is null ? "" : $"  with {System.IO.Path.GetFileName(tileset.Path)} ({tileset.W})")}",
                    tileset?.Path, tileset?.W ?? 16, map));
        }
        foreach (var t in ProgramGraphics.Pictures(text, folder).Where(p => p.Tileset))
            choices.Add(new Choice($"{System.IO.Path.GetFileName(t.Path)} ({t.W}), tiles only", t.Path, t.W, null));
        _fromProgram.ItemsSource = choices.Select(c => new ComboBoxItem { Content = c.Label, Tag = c }).ToList();
        _fromProgram.IsEnabled = choices.Count > 0;
        _fromProgram.PlaceholderText = choices.Count > 0 ? "From the program" : "The program loads no tiles";
    }

    private async Task OpenFromProgram()
    {
        if (_fromProgram.SelectedItem is not ComboBoxItem { Tag: Choice c }) return;
        if (c.Tileset is { } t) LoadTileset(t, c.Size);
        if (c.Map is { } m)
        {
            if (!await LeaveMap()) return;
            if (File.Exists(m)) LoadMap(m);
            else
            {
                NewCells(40, 12);
                _mapPath = m;
                _mapJson = null;
                Say($"{System.IO.Path.GetFileName(m)} does not exist yet: a new map, saved there.");
            }
        }
        ShowMap(fit: true);
    }

    // ── Files ─────────────────────────────────────────────────────────

    private async Task OpenTileset()
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Tileset", FileTypeFilter = [new FilePickerFileType("Pictures") { Patterns = ["*.png", "*.n68i", "*.aseprite", "*.ase"] }],
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        LoadTileset(path, (int)(_size.Value ?? 16));
        ShowMap();
    }

    private void LoadTileset(string path, int size)
    {
        try
        {
            _tiles = SpriteSheet.Load(path, size, size);
            _tileSize = size;
            _size.Value = size;
            _chosen = Math.Min(_chosen, _tiles.Frames.Count - 1);
            Say($"{System.IO.Path.GetFileName(path)}: {_tiles.Frames.Count} tiles of {size} × {size}.");
            ShowPalette();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException or IndexOutOfRangeException or ArgumentException)
        {
            Say($"Cannot read the tileset: {e.Message}", true);
        }
    }

    /// <summary>Opens a map (from the project's preview); its tiles are chosen with Open Tileset.</summary>
    public void OpenMapFile(string path)
    {
        LoadMap(path);
        if (_tiles is null) _message += " Choose its tiles with Open Tileset…";
        if (IsVisible) ShowMap(fit: true);
    }

    private async Task OpenMap()
    {
        if (!await LeaveMap()) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Map", FileTypeFilter = [new FilePickerFileType("Maps") { Patterns = ["*.amosmap", "*.tmx", "*.tmj"] }],
        });
        if (files.Count == 0 || files[0].TryGetLocalPath() is not { } path) return;
        LoadMap(path);
        ShowMap(fit: true);
    }

    /// <summary>
    /// A layer of a Tiled map (the user chooses which, if it has more than one), as a new map: Save keeps it as an
    /// .amosmap, never over the Tiled map. Its tileset comes with it, cut as Tiled cuts it.
    /// </summary>
    private async Task LoadTiled(string path)
    {
        var name = System.IO.Path.GetFileName(path);
        try
        {
            var map = Nova68.Core.TiledMap.Read(path);
            if (map.Layers.Count == 0) throw new InvalidDataException("it has no tile layer");
            var layer = map.Layers[0];
            if (map.Layers.Count > 1)
            {
                var chosen = await Dialogs.Choose(this, $"A Layer of {name}",
                    [.. map.Layers.Select(l => (l.Name, l.Visible ? $"{l.Gids.Count(g => (g & ~Nova68.Core.TiledMap.FlipBits) != 0):N0} tiles" : "hidden"))]);
                if (chosen is not { } k) return;
                layer = map.Layers[k];
            }
            var cells = map.Cells(layer);
            (_mapW, _mapH, _cells) = (map.Width, map.Height, cells.Cells.Select(c => c < 0 ? c : c & 0xFFF).ToArray());   // (its own maps turn no tiles over)
            _mapPath = null;
            _mapJson = null;
            _suggest = System.IO.Path.GetFileNameWithoutExtension(path) + (map.Layers.Count > 1 ? "_" + layer.Name.ToLowerInvariant().Replace(' ', '_') : "") + ".amosmap";
            _dirty = false;
            _undo.Clear();
            _redo.Clear();
            var tiles = "";
            if (cells.Tileset is { Image: { } image } set && File.Exists(image) && set.TileWidth == set.TileHeight && set.TileWidth is >= 4 and <= 256)
            {
                var size = set.TileWidth;
                var plain = set.Margin == 0 && set.Spacing == 0 && set.Transparent is null;
                var picture = Nova68.Basic.ImageSet.Recut(Nova68.Basic.Png.Decode(File.ReadAllBytes(image)), size, size,
                    new Nova68.Basic.ImageSet.Cut(set.Margin, set.Spacing, set.Columns, set.TileCount, set.Transparent));
                var across = Math.Max(1, picture.Width / size);
                // The tileset remembered with the map only when it is cut as a picture is (no margin, spacing or see-through colour)
                var sheet = plain ? new SpriteSheet(size, size, 0, across) { Path = image } : new SpriteSheet(size, size, 0, across) { Source = image };
                var count = set.TileCount > 0 ? set.TileCount : across * (picture.Height / size);
                for (var t = 0; t < count; t++)
                {
                    var frame = new uint[size * size];
                    for (var y = 0; y < size; y++) Array.Copy(picture.Pixels, (t / across * size + y) * picture.Width + t % across * size, frame, y * size, size);
                    sheet.Frames.Add(frame);
                }
                _tiles = sheet;
                _tileSize = size;
                _size.Value = size;
                _chosen = Math.Min(_chosen, _tiles.Frames.Count - 1);
                ShowPalette();
                tiles = $", its tiles from {System.IO.Path.GetFileName(image)}";
            }
            var flipped = cells.Flipped > 0 ? $" {cells.Flipped} flipped tiles are shown as they are here (Basic's MAP LOAD of the Tiled map turns them over)." : "";
            Say($"{name}, the layer {layer.Name}: {map.Width} × {map.Height} cells{tiles}. Save keeps it as {_suggest}.{flipped}");
            ShowMap(fit: true);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException or System.Xml.XmlException
            or System.Text.Json.JsonException or FormatException or OverflowException or InvalidOperationException)
        {
            Say($"Cannot read the map: {e.Message}", true);
        }
    }

    private void LoadMap(string path)
    {
        if (Nova68.Core.TiledMap.IsTiled(path))
        {
            _ = LoadTiled(path);
            return;
        }
        try
        {
            var json = JsonNode.Parse(File.ReadAllText(path))!.AsObject();
            int w = (int)json["Width"]!, h = (int)json["Height"]!;
            var data = json["Data"]!.AsArray().Select(n => (int)n!).ToArray();
            if (w < 1 || h < 1 || data.Length < w * h) throw new InvalidDataException("its size and cells do not agree");
            (_mapW, _mapH, _cells) = (w, h, data[..(w * h)]);
            _mapPath = path;
            _suggest = null;
            _mapJson = json;
            _dirty = false;
            _undo.Clear();
            _redo.Clear();
            var tiles = "";
            if (json["Tileset"] is JsonValue named && named.TryGetValue<string>(out var t) && t.Length > 0 && !t.StartsWith('/'))
            {
                // the tileset NovaOS's Map Editor keeps with the map, from the map's folder
                var sheet = System.IO.Path.Combine(System.IO.Path.GetDirectoryName(path)!, t);
                var size = json["TileSize"] is JsonValue sized && sized.TryGetValue<int>(out var n) && n is >= 4 and <= 256 ? n : _tileSize;
                if (File.Exists(sheet))
                {
                    LoadTileset(sheet, size);
                    tiles = $", its tiles from {t}";
                }
            }
            Say($"{System.IO.Path.GetFileName(path)}: {w} × {h} cells{tiles}.");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException or InvalidDataException
            or InvalidOperationException or NullReferenceException or FormatException)
        {
            Say($"Cannot read the map: {e.Message}", true);
        }
    }

    private async Task NewMap()
    {
        if (!await LeaveMap()) return;
        var answer = await Dialogs.Prompt(this, "New Map", "Its width and height in tiles (e.g. 120 14):", $"{_mapW} {_mapH}");
        var n = (answer ?? "").Split([' ', ',', '×', 'x'], StringSplitOptions.RemoveEmptyEntries)
            .Select(s => int.TryParse(s, out var v) ? v : 0).ToArray();
        if (n.Length < 2 || n[0] is < 1 or > 256 || n[1] is < 1 or > 256) return;
        NewCells(n[0], n[1]);
        _mapPath = null;
        _suggest = null;
        _mapJson = null;
        ShowMap(fit: true);
    }

    private void NewCells(int w, int h)
    {
        (_mapW, _mapH, _cells) = (w, h, Enumerable.Repeat(-1, w * h).ToArray());
        _dirty = false;
        _undo.Clear();
        _redo.Clear();
    }

    private async Task<bool> Save(bool asNew)
    {
        var path = _mapPath;
        if (asNew || path is null)
        {
            var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Map", SuggestedFileName = path is null ? _suggest ?? "level.amosmap" : System.IO.Path.GetFileName(path),
                DefaultExtension = "amosmap", FileTypeChoices = [new FilePickerFileType("Map") { Patterns = ["*.amosmap"] }],
            });
            if (chosen is null) return false;
            path = chosen;
        }
        try
        {
            var json = _mapJson ?? new JsonObject();
            json["Width"] = _mapW;
            json["Height"] = _mapH;
            json["Data"] = new JsonArray(_cells.Select(c => (JsonNode?)JsonValue.Create(c)).ToArray());
            if (_tiles?.Path is { } sheet)
            {
                // the tileset kept with the map when it is in the map's folder, as NovaOS's Map Editor keeps it
                var rel = System.IO.Path.GetRelativePath(System.IO.Path.GetDirectoryName(System.IO.Path.GetFullPath(path))!, sheet);
                if (!rel.StartsWith("..") && !System.IO.Path.IsPathRooted(rel))
                {
                    json["Tileset"] = rel.Replace('\\', '/');
                    json["TileSize"] = _tileSize;
                }
            }
            Nova68.Core.SafeFile.WriteAllText(path, json.ToJsonString());
            _mapJson = json;
            _mapPath = path;
            _dirty = false;
            Say($"Saved {System.IO.Path.GetFileName(path)}: {_mapW} × {_mapH}. MAP LOAD \"{System.IO.Path.GetFileName(path)}\" reads it.");
            UpdateTitle();
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Say($"Cannot save: {e.Message}", true);
            return false;
        }
    }

    private async Task<bool> LeaveMap()
    {
        if (!_dirty) return true;
        var answer = await Dialogs.Ask(this, "Map Editor", "Save the map first?", "Save", "Don't Save", "Cancel");
        return answer switch { 0 => await Save(false), 1 => true, _ => false };
    }

    private void Resize()
    {
        int w = (int)(_w.Value ?? _mapW), h = (int)(_h.Value ?? _mapH);
        if (w == _mapW && h == _mapH) return;
        Remember();
        var cells = Enumerable.Repeat(-1, w * h).ToArray();
        for (var y = 0; y < Math.Min(h, _mapH); y++)
            for (var x = 0; x < Math.Min(w, _mapW); x++) cells[y * w + x] = _cells[y * _mapW + x];
        (_mapW, _mapH, _cells) = (w, h, cells);
        _dirty = true;
        ShowMap();
    }

    // ── Drawing ───────────────────────────────────────────────────────

    private void OnPaint(int px, int py, MouseButton button, PaintPhase phase)
    {
        int x = Math.Clamp(px, -1, _mapW * _tileSize) / _tileSize, y = Math.Clamp(py, -1, _mapH * _tileSize) / _tileSize;
        if (px < 0) x = -1;
        if (py < 0) y = -1;
        var tile = button == MouseButton.Right ? -1 : _chosen;
        if (_tool == Tool.Picker && button == MouseButton.Left)
        {
            if (In(x, y) && _cells[y * _mapW + x] >= 0) Choose(_cells[y * _mapW + x]);
            return;
        }
        switch (phase)
        {
            case PaintPhase.Down:
                Remember();
                _x0 = _lastX = x;
                _y0 = _lastY = y;
                _before = (int[])_cells.Clone();
                if (_tool == Tool.Fill)
                {
                    foreach (var (cx, cy) in Shapes.Flood(_cells, _mapW, _mapH, x, y)) Set(cx, cy, tile);
                    break;
                }
                if (_tool == Tool.Pencil) Set(x, y, tile);
                else Shape(x, y, tile);
                break;
            case PaintPhase.Move:
                if (_tool == Tool.Pencil)
                {
                    foreach (var (cx, cy) in Shapes.Line(_lastX, _lastY, x, y)) Set(cx, cy, tile);
                    (_lastX, _lastY) = (x, y);
                }
                else if (_tool != Tool.Fill) Shape(x, y, tile);
                break;
            case PaintPhase.Up:
                _before = null;
                return;
        }
        _dirty = true;
        ShowMap();
    }

    private void Shape(int x, int y, int tile)
    {
        if (_before is null) return;
        Array.Copy(_before, _cells, _cells.Length);
        var points = _tool == Tool.Line ? Shapes.Line(_x0, _y0, x, y) : Shapes.Box(_x0, _y0, x, y, _fillBox.IsChecked == true);
        foreach (var (cx, cy) in points) Set(cx, cy, tile);
    }

    private void Set(int x, int y, int tile)
    {
        if (In(x, y)) _cells[y * _mapW + x] = tile;
    }

    private bool In(int x, int y) => x >= 0 && y >= 0 && x < _mapW && y < _mapH;

    private void OnHover(int px, int py)
    {
        if (px < 0)
        {
            _status.Text = _message;
            return;
        }
        int x = px / _tileSize, y = py / _tileSize;
        if (!In(x, y)) return;
        var t = _cells[y * _mapW + x];
        _status.Text = $"cell {x}, {y}   {(t < 0 ? "empty" : $"tile {t}")}      {_message}";
    }

    private void ChooseTile(int px, int py)
    {
        if (_tiles is null) return;
        var across = Math.Min(_tiles.Across, _tiles.Frames.Count);
        var t = py / _tileSize * across + px / _tileSize;
        if (t >= 0 && t < _tiles.Frames.Count && px / _tileSize < across) Choose(t);
    }

    private void Choose(int tile)
    {
        _chosen = tile;
        ShowPalette();
        Say($"Drawing with tile {tile}.");
    }

    // ── Undo ──────────────────────────────────────────────────────────

    private void Remember()
    {
        _undo.Push((_mapW, _mapH, (int[])_cells.Clone()));
        _redo.Clear();
    }

    private void Undo()
    {
        if (_undo.Count == 0) return;
        _redo.Push((_mapW, _mapH, (int[])_cells.Clone()));
        (_mapW, _mapH, _cells) = _undo.Pop();
        _dirty = true;
        ShowMap();
    }

    private void Redo()
    {
        if (_redo.Count == 0) return;
        _undo.Push((_mapW, _mapH, (int[])_cells.Clone()));
        (_mapW, _mapH, _cells) = _redo.Pop();
        _dirty = true;
        ShowMap();
    }

    // ── Showing ───────────────────────────────────────────────────────

    /// <summary>The map drawn with its tiles (empty cells see-through); <paramref name="fit"/>: its height in the window.</summary>
    private void ShowMap(bool fit = false)
    {
        if (fit)
            _map.Zoom = Math.Clamp((int)((_mapScroll.Bounds.Height - 30) / Math.Max(1, _mapH * _tileSize)), 1, 4);
        _w.Value = _mapW;
        _h.Value = _mapH;
        int ts = _tileSize, pw = _mapW * ts, ph = _mapH * ts;
        var pixels = new uint[pw * ph];
        for (var cy = 0; cy < _mapH; cy++)
            for (var cx = 0; cx < _mapW; cx++)
            {
                var t = _cells[cy * _mapW + cx];
                if (t < 0) continue;
                var tile = _tiles is not null && t < _tiles.Frames.Count ? _tiles.Frames[t] : null;
                for (var y = 0; y < ts; y++)
                    for (var x = 0; x < ts; x++)
                        pixels[(cy * ts + y) * pw + cx * ts + x] = tile?[y * ts + x] ?? ((x + y) % 4 == 0 ? 0xFFE04080u : 0xFF602040u);
            }
        _map.GridStep = ts;
        _map.SetPixels(pixels, pw, ph);
        UpdateTitle();
    }

    private void ShowPalette()
    {
        if (_tiles is null)
        {
            _palette.SetPixels([0], 1, 1);
            return;
        }
        var (w, h, pixels) = _tiles.Compose();
        if (_paletteWidth != w)
        {
            _palette.Zoom = Math.Clamp(256 / Math.Max(1, w), 1, 4);   // a new tileset: fitted; then as the user zooms
            _paletteWidth = w;
        }
        _palette.MajorStepX = _palette.MajorStepY = _tileSize;
        var across = Math.Min(_tiles.Across, _tiles.Frames.Count);
        _palette.Highlight = new PixelRect(_chosen % across * _tileSize, _chosen / across * _tileSize, _tileSize, _tileSize);
        _palette.SetPixels(pixels, w, h);
    }

    private void UpdateTitle() =>
        Title = $"Map Editor – {(_mapPath is null ? "a new map" : System.IO.Path.GetFileName(_mapPath))}{(_dirty ? " •" : "")} – Nova 68";

    private void Say(string text, bool error = false)
    {
        _message = text;
        _status.Text = text;
        _status.Foreground = Palette.Brush(error ? Palette.Error : Palette.PanelDim);
    }

    private readonly Dictionary<Tool, MenuItem> _toolItems = [];

    // The editor's buttons and keys as menus, for the Mac's menu bar (MacMenus)
    private List<object> Menus()
    {
        static MenuItem Item(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None) =>
            new() { Header = header, Command = new Command(run), InputGesture = key == Key.None ? null : new KeyGesture(key, mods) };
        const KeyModifiers Cmd = KeyModifiers.Meta, Shift = KeyModifiers.Shift;
        var tools = new MenuItem { Header = "_Tools" };
        foreach (var (tool, name, key) in new[]
                 {
                     (Tool.Pencil, "Pencil", Key.P), (Tool.Line, "Line", Key.L), (Tool.Box, "Box", Key.R),
                     (Tool.Fill, "Fill", Key.F), (Tool.Picker, "Picker", Key.I),
                 })
        {
            var item = Item(name, () => SetTool(tool), key);
            item.ToggleType = MenuItemToggleType.Radio;
            _toolItems[tool] = item;
            tools.Items.Add(item);
        }
        return
        [
            new MenuItem
            {
                Header = "_File",
                Items =
                {
                    Item("New Map…", () => _ = NewMap(), Key.N, Cmd), Item("Open Map…", () => _ = OpenMap(), Key.O, Cmd),
                    Item("Open Tileset…", () => _ = OpenTileset()),
                    Item("Save", () => _ = Save(false), Key.S, Cmd), Item("Save As…", () => _ = Save(true), Key.S, Cmd | Shift),
                    new Separator(),
                    Item("Close", Close, Key.W, Cmd),
                },
            },
            new MenuItem
            {
                Header = "_Edit",
                Items = { Item("Undo", Undo, Key.Z, Cmd), Item("Redo", Redo, Key.Z, Cmd | Shift), new Separator(), Item("Resize the Map", Resize) },
            },
            tools,
            new MenuItem
            {
                Header = "_View",
                Items =
                {
                    Item("Larger", () => _map.Zoom++, Key.OemPlus), Item("Smaller", () => _map.Zoom--, Key.OemMinus),
                    Item("The Map's Height in the Window", () => ShowMap(fit: true), Key.D0),
                    new Separator(),
                    Item("The Tiles Larger", () => _palette.Zoom++), Item("The Tiles Smaller", () => _palette.Zoom--),
                },
            },
        ];
    }

    private void SetTool(Tool tool)
    {
        _tool = tool;
        foreach (var (t, b) in _tools) b.IsChecked = t == tool;
    }

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Source is TextBox) return;
        var cmd = e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control);
        switch (e.Key)
        {
            case Key.Z when cmd && e.KeyModifiers.HasFlag(KeyModifiers.Shift): Redo(); break;
            case Key.Z when cmd: Undo(); break;
            case Key.S when cmd: _ = Save(e.KeyModifiers.HasFlag(KeyModifiers.Shift)); break;
            case Key.P: SetTool(Tool.Pencil); break;
            case Key.L: SetTool(Tool.Line); break;
            case Key.R: SetTool(Tool.Box); break;
            case Key.F: SetTool(Tool.Fill); break;
            case Key.I: SetTool(Tool.Picker); break;
            case Key.OemPlus or Key.Add: _map.Zoom++; break;
            case Key.OemMinus or Key.Subtract: _map.Zoom--; break;
            case Key.D0 or Key.NumPad0: ShowMap(fit: true); break;
            default: return;
        }
        e.Handled = true;
    }

    private static NumericUpDown Number(int value, int min, int max) => new()
    {
        Value = value, Minimum = min, Maximum = max, Increment = 1, FormatString = "0", Width = 110, FontSize = 12,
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
        var t = new TextBlock { Text = text, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap };
        _dim.Add(t);
        return t;
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        foreach (var t in _dim) t.Foreground = Palette.Brush(Palette.PanelDim);
        _status.Foreground = Palette.Brush(Palette.PanelDim);
        _mapScroll.Background = Palette.Brush(Palette.Mix(Palette.Panel, Colors.Black, 0.25));
    }
}
