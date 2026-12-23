using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Nova68.Core;

namespace Nova68.Editor.Graphics;

/// <summary>
/// Graphics → Font Editor: a program's own bitmap font (an .n68f), drawn a letter at a time: 8 × 8 as the ROM's
/// console's, or proportional as NovaOS's, each letter its own width, up to 16 × 32. It starts from one of the ROM's
/// two. The letters in a grid at the left (a click, or the letter typed, chooses one), the one chosen large in the
/// middle (the left button draws, or rubs out where it starts on a pixel; the right rubs out; drawn past its width, a
/// proportional letter grows), and a text of your own drawn with the font under it. Assembler draws with it through
/// ROM_FONTTEXT, Basic with FONT LOAD and FONT.
/// </summary>
public sealed class FontEditorWindow : Window
{
    private BitmapFont _font = BitmapFont.NovaOS();
    private string? _path;
    private bool _dirty;
    private int _code = 'A';
    private BitmapFont.Letter? _clipboard;
    private readonly Stack<(byte[] Font, int Code)> _undo = new(), _redo = new();

    private readonly PixelCanvas _letters = new() { Zoom = 3, ShowGrid = false };
    private readonly PixelCanvas _letter = new() { Zoom = 24 };
    private readonly PixelCanvas _preview = new() { Zoom = 2, ShowGrid = false };
    private readonly TextBox _sample = new() { Text = "The quick brown fox jumps over the lazy dog. Åäö 0123456789!", FontSize = 12 };
    private readonly TextBlock _about = new() { FontSize = 13, FontWeight = FontWeight.SemiBold };
    private readonly TextBlock _status = new() { FontSize = 12, Margin = new Thickness(10, 4), TextWrapping = TextWrapping.Wrap };
    private readonly TextBlock _width = new() { FontSize = 12, VerticalAlignment = VerticalAlignment.Center, MinWidth = 70, TextAlignment = TextAlignment.Center };
    private readonly NumericUpDown _height = Number(1, BitmapFont.MaxHeight), _spacing = Number(0, 8), _fixed = Number(1, BitmapFont.MaxWidth);
    private readonly CheckBox _proportional = new() { Content = "Proportional", FontSize = 12 };
    private readonly List<TextBlock> _dim = [];
    private readonly List<Control> _panels = [];
    private bool _showing;                              // (the fields set from the font: not changes)
    private bool? _drawing;                             // (a stroke: drawing, or rubbing out)
    private (int X, int Y)? _last;

    private const int Columns = 16;
    private const uint On = 0xFFECEFF4, Off = 0xFF22262E, Outside = 0xFF16181D, Missing = 0xFF3A2F35;

    public FontEditorWindow()
    {
        Title = "Font Editor – Nova 68";
        Width = 1100;
        Height = 760;

        var top = new WrapPanel
        {
            Margin = new Thickness(10, 10, 10, 4),
            Children =
            {
                Button("New 8×8", () => _ = New(eightByEight: true), "A font of 8 × 8 letters, all of Latin-1, starting from the ROM's (PRINT's, TEXT's)"),
                Button("New Proportional", () => _ = New(eightByEight: false), "A font whose letters are each their own width, starting from NovaOS's (10 rows; the space to ÿ, those it lacks for you to draw)"),
                Button("Open…", () => _ = Open()), Button("Save", () => _ = Save(false)), Button("Save As…", () => _ = Save(true)), Gap(),
                Dim("Height"), _height, Dim("Width"), _fixed, _proportional, Dim("Space"), _spacing,
            },
        };
        foreach (var c in top.Children) c.Margin = new Thickness(0, 0, 6, 4);
        ToolTip.SetTip(_height, "Its letters' rows (1–32): rows taken off the bottom, or empty ones put there");
        ToolTip.SetTip(_fixed, "Every letter's width, when they are all the same (8 for 8 × 8)");
        ToolTip.SetTip(_spacing, "Pixels after each letter, between it and the next");
        ToolTip.SetTip(_proportional, "Each letter as wide as it is (NovaOS's way), or all the same width (the console's)");
        _height.ValueChanged += (_, _) => { if (!_showing) Change(() => _font.SetHeight((int)(_height.Value ?? 8))); };
        _spacing.ValueChanged += (_, _) => { if (!_showing) Change(() => _font.Spacing = (int)(_spacing.Value ?? 1)); };
        _fixed.ValueChanged += (_, _) => { if (!_showing && !_font.Proportional) Change(() => _font.FixedWidth = (int)(_fixed.Value ?? 8)); };
        _proportional.IsCheckedChanged += (_, _) => { if (!_showing) Change(() => SetProportional(_proportional.IsChecked == true)); };

        // ── the letters at the left ──
        _letters.Paint += (x, y, _, phase) => { if (phase == PaintPhase.Down) ChooseAt(x, y); };
        _letters.Hover += (x, y) => _status.Text = LetterAt(x, y) is { } code ? Describe(code) : Hint;
        var left = new DockPanel { Margin = new Thickness(10, 0, 6, 10) };
        var lettersTitle = Dim("The letters: a click chooses one, as does typing it");
        DockPanel.SetDock(lettersTitle, Dock.Top);
        left.Children.AddRange([lettersTitle, new ScrollViewer { Content = _letters, HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto }]);

        // ── the letter chosen, large ──
        _letter.Paint += Draw;
        var letterTools = new WrapPanel
        {
            Children =
            {
                Button("Narrower", () => Change(() => Widen(-1)), "One column less ("),
                _width,
                Button("Wider", () => Change(() => Widen(1)), "One column more )"),
                Gap(),
                Button("←", () => Change(() => Move(-1, 0)), "Move it a pixel (round the edge)"), Button("→", () => Change(() => Move(1, 0))),
                Button("↑", () => Change(() => Move(0, -1))), Button("↓", () => Change(() => Move(0, 1))),
                Button("⇋", () => Change(() => Flip(horizontal: true)), "Mirror it left to right"), Button("⇵", () => Change(() => Flip(horizontal: false)), "Upside down"),
                Button("Invert", () => Change(Invert)), Button("Clear", () => Change(Clear), "Delete"),
                Gap(),
                Button("Copy", Copy, "Cmd/Ctrl+C: the letter, to paste into another"), Button("Paste", () => Change(Paste), "Cmd/Ctrl+V"),
                Button("Undo", Undo, "Cmd/Ctrl+Z"), Button("Redo", Redo, "Shift+Cmd/Ctrl+Z"),
            },
        };
        foreach (var c in letterTools.Children) c.Margin = new Thickness(0, 0, 4, 4);
        var middle = new DockPanel { Margin = new Thickness(6, 0, 10, 10) };
        DockPanel.SetDock(_about, Dock.Top);
        DockPanel.SetDock(letterTools, Dock.Top);
        var previewBox = new StackPanel { Spacing = 6, Margin = new Thickness(0, 10, 0, 0) };
        previewBox.Children.AddRange([Dim("Drawn with the font"), _sample, new ScrollViewer { Content = _preview, HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto, MaxHeight = 140 }]);
        DockPanel.SetDock(previewBox, Dock.Bottom);
        middle.Children.AddRange([_about, letterTools, previewBox, new ScrollViewer { Content = _letter, HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto }]);
        _sample.TextChanged += (_, _) => ShowPreview();

        var main = new Grid { ColumnDefinitions = new ColumnDefinitions("Auto,*") };
        Grid.SetColumn(middle, 1);
        main.Children.AddRange([left, middle]);
        var root = new DockPanel();
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_status, Dock.Bottom);
        root.Children.AddRange([top, _status, main]);
        Content = root;
        _panels.AddRange([top, left, middle]);

        KeyDown += OnKey;
        TextInput += (_, e) =>
        {
            if (e.Source is TextBox || string.IsNullOrEmpty(e.Text)) return;
            var code = char.ConvertToUtf32(e.Text, 0);              // a letter typed: chosen
            if (code > 255) return;
            Choose(code);
            e.Handled = true;
        };
        MacMenus.Use(this, Menus());
        Closing += async (_, e) =>
        {
            if (!_dirty) return;
            e.Cancel = true;
            var answer = await Dialogs.Ask(this, "Font Editor", "Save the font before closing?", "Save", "Don't Save", "Cancel");
            if (answer == 2 || answer < 0 || answer == 0 && !await Save(false)) return;
            _dirty = false;
            Close();
        };
        Palette.Changed += ApplyTheme;
        Closed += (_, _) => Palette.Changed -= ApplyTheme;
        ApplyTheme();
        ShowFont();
        _status.Text = Hint;
    }

    private const string Hint = "The left button draws (or rubs out, where it starts on a pixel), the right rubs out. Assembler: incbin it and draw "
        + "with ROM_FONTTEXT. Basic: FONT LOAD 1, \"name.n68f\" : FONT 1 : TEXT 10, 10, \"Hello\"";

    /// <summary>The font in this file opened (an .n68f, or 2048 bytes of 8 × 8).</summary>
    public void OpenFont(string path)
    {
        try
        {
            _font = BitmapFont.Read(File.ReadAllBytes(path));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            _status.Text = $"Cannot open {System.IO.Path.GetFileName(path)}: {e.Message}.";
            return;
        }
        _path = path;
        _dirty = false;
        _undo.Clear();
        _redo.Clear();
        _code = _font.At('A') is not null ? 'A' : _font.First;
        ShowFont();
        _status.Text = $"{System.IO.Path.GetFileName(path)}: {Kind()}.";
    }

    // ── Files ─────────────────────────────────────────────────────────

    private async Task New(bool eightByEight)
    {
        if (!await Leave()) return;
        _font = eightByEight ? BitmapFont.System8x8() : BitmapFont.NovaOS();
        _path = null;
        _dirty = false;
        _undo.Clear();
        _redo.Clear();
        _code = 'A';
        ShowFont();
        _status.Text = eightByEight ? "A new font of 8 × 8 letters, the ROM's to start from." : "A new proportional font, NovaOS's to start from: the letters it lacks are for you to draw (a letter not drawn is drawn as ?).";
    }

    private async Task Open()
    {
        if (!await Leave()) return;
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Font",
            FileTypeFilter = [new FilePickerFileType("Nova 68 font") { Patterns = ["*.n68f"] }, new FilePickerFileType("8 × 8 font, 2048 bytes") { Patterns = ["*.bin", "*.fnt", "*.f8"] }],
        });
        if (files.Count > 0 && files[0].TryGetLocalPath() is { } path) OpenFont(path);
    }

    private async Task<bool> Save(bool asNew)
    {
        var path = _path;
        if (asNew || path is null)
        {
            path = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Font", SuggestedFileName = path is null ? "font.n68f" : System.IO.Path.GetFileName(path), DefaultExtension = "n68f",
                FileTypeChoices = [new FilePickerFileType("Nova 68 font") { Patterns = ["*.n68f"] }],
            });
            if (path is null) return false;
        }
        try
        {
            Nova68.Core.SafeFile.WriteAllBytes(path, _font.Write());
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            _status.Text = $"Cannot save {System.IO.Path.GetFileName(path)}: {e.Message}.";
            return false;
        }
        _path = path;
        _dirty = false;
        ShowTitle();
        _status.Text = $"Saved {System.IO.Path.GetFileName(path)} ({new FileInfo(path).Length} bytes).";
        return true;
    }

    // Changes not saved: asked first → whether to go on
    private async Task<bool> Leave()
    {
        if (!_dirty) return true;
        var answer = await Dialogs.Ask(this, "Font Editor", "Save the font first?", "Save", "Don't Save", "Cancel");
        return answer == 1 || answer == 0 && await Save(false);
    }

    // ── Changes, undone ───────────────────────────────────────────────

    // A change made, as one step to undo
    private void Change(Action change)
    {
        _undo.Push((_font.Write(), _code));
        _redo.Clear();
        change();
        _dirty = true;
        ShowFont();
    }

    private void Undo()
    {
        if (_undo.Count == 0) return;
        _redo.Push((_font.Write(), _code));
        (var bytes, _code) = _undo.Pop();
        _font = BitmapFont.Read(bytes);
        _dirty = true;
        ShowFont();
    }

    private void Redo()
    {
        if (_redo.Count == 0) return;
        _undo.Push((_font.Write(), _code));
        (var bytes, _code) = _redo.Pop();
        _font = BitmapFont.Read(bytes);
        _dirty = true;
        ShowFont();
    }

    // ── The letter chosen ─────────────────────────────────────────────

    private BitmapFont.Letter? Letter => _code >= _font.First && _code <= _font.Last ? _font.Letters[_code - _font.First] : null;

    private int LetterWidth(BitmapFont.Letter l) => _font.Proportional ? l.Width : _font.FixedWidth;

    // Drawn (or rubbed out) in the letter: from where the stroke was to here
    private void Draw(int x, int y, MouseButton button, PaintPhase phase)
    {
        if (Letter is not { } letter) return;
        if (phase == PaintPhase.Up)
        {
            _drawing = null;
            _last = null;
            return;
        }
        if (x < 0 || y < 0 || x >= BitmapFont.MaxWidth || y >= _font.Height) return;
        if (!_font.Proportional && x >= _font.FixedWidth) return;
        if (phase == PaintPhase.Down)
        {
            _undo.Push((_font.Write(), _code));
            _redo.Clear();
            _drawing = button != MouseButton.Right && !letter[x, y];
        }
        if (_drawing is not { } on) return;
        foreach (var (px, py) in _last is { } from ? Shapes.Line(from.X, from.Y, x, y) : [(x, y)])
        {
            letter[px, py] = on;
            if (on && _font.Proportional && px >= letter.Width) letter.Width = px + 1;     // (drawn past it: it grows)
        }
        _last = (x, y);
        _dirty = true;
        ShowFont();
    }

    private void Widen(int by)
    {
        if (Letter is not { } l) return;
        if (!_font.Proportional)
        {
            _font.FixedWidth = Math.Clamp(_font.FixedWidth + by, 1, BitmapFont.MaxWidth);
            return;
        }
        l.Width = Math.Clamp(l.Width + by, 0, BitmapFont.MaxWidth);
        var keep = (ushort)(0xFFFF << (16 - l.Width));                 // (what is past it rubbed out)
        for (var y = 0; y < l.Rows.Length; y++) l.Rows[y] &= keep;
    }

    private void Move(int dx, int dy)
    {
        if (Letter is not { } l) return;
        var w = Math.Max(1, LetterWidth(l));
        var old = l.Copy();
        for (var y = 0; y < _font.Height; y++)
            for (var x = 0; x < w; x++)
                l[x, y] = old[((x - dx) % w + w) % w, ((y - dy) % _font.Height + _font.Height) % _font.Height];
    }

    private void Flip(bool horizontal)
    {
        if (Letter is not { } l) return;
        var w = Math.Max(1, LetterWidth(l));
        var old = l.Copy();
        for (var y = 0; y < _font.Height; y++)
            for (var x = 0; x < w; x++)
                l[x, y] = horizontal ? old[w - 1 - x, y] : old[x, _font.Height - 1 - y];
    }

    private void Invert()
    {
        if (Letter is not { } l) return;
        var w = LetterWidth(l);
        for (var y = 0; y < _font.Height; y++)
            for (var x = 0; x < w; x++)
                l[x, y] = !l[x, y];
    }

    private void Clear()
    {
        if (Letter is not { } l) return;
        Array.Clear(l.Rows);
    }

    private void Copy()
    {
        if (Letter is not { } l) return;
        _clipboard = l.Copy();
        _status.Text = $"{Name(_code)} copied: Paste puts it in another letter.";
    }

    private void Paste()
    {
        if (Letter is not { } l || _clipboard is not { } from) return;
        l.Width = _font.Proportional ? from.Width : l.Width;
        for (var y = 0; y < l.Rows.Length; y++) l.Rows[y] = y < from.Rows.Length ? from.Rows[y] : (ushort)0;
    }

    // Every letter its own width (as wide as it is drawn, at least as wide as the space was), or all the same
    private void SetProportional(bool on)
    {
        if (on == _font.Proportional) return;
        if (on)
        {
            var w = _font.FixedWidth;
            _font.FixedWidth = 0;
            _font.Spacing = 1;
            foreach (var l in _font.Letters)
            {
                var used = Enumerable.Range(0, 16).LastOrDefault(x => l.Rows.Any(r => (r & (0x8000 >> x)) != 0), -1) + 1;
                l.Width = used == 0 ? (w + 1) / 2 : used;
            }
        }
        else
        {
            _font.FixedWidth = Math.Max(1, _font.Letters.Max(l => l.Width));
            _font.Spacing = 0;
        }
    }

    // ── Choosing ──────────────────────────────────────────────────────

    private void Choose(int code)
    {
        if (code < _font.First || code > _font.Last) return;
        _code = code;
        ShowFont();
    }

    private (int W, int H) Cell => (Math.Max(_font.Proportional ? _font.Letters.Max(l => l.Width) : _font.FixedWidth, 4) + 2, _font.Height + 2);

    private int? LetterAt(int x, int y)
    {
        if (x < 0 || y < 0) return null;
        var (cw, ch) = Cell;
        var i = y / ch * Columns + x / cw;
        return x / cw < Columns && i < _font.Letters.Count ? _font.First + i : null;
    }

    private void ChooseAt(int x, int y)
    {
        if (LetterAt(x, y) is { } code) Choose(code);
    }

    // ── Shown ─────────────────────────────────────────────────────────

    private void ShowFont()
    {
        _showing = true;
        _height.Value = _font.Height;
        _spacing.Value = _font.Spacing;
        _fixed.Value = Math.Max(1, _font.FixedWidth);
        _fixed.IsEnabled = !_font.Proportional;
        _spacing.IsEnabled = _font.Proportional;
        _proportional.IsChecked = _font.Proportional;
        _showing = false;
        _code = Math.Clamp(_code, _font.First, _font.Last);

        // The letters, Columns a row, each in its cell
        var (cw, ch) = Cell;
        var rows = (_font.Letters.Count + Columns - 1) / Columns;
        int gw = Columns * cw, gh = rows * ch;
        var grid = new uint[gw * gh];
        Array.Fill(grid, Outside);
        for (var i = 0; i < _font.Letters.Count; i++)
        {
            var l = _font.Letters[i];
            int ox = i % Columns * cw + 1, oy = i / Columns * ch + 1, w = LetterWidth(l);
            var missing = _font.Proportional && w == 0;
            for (var y = 0; y < _font.Height; y++)
                for (var x = 0; x < Math.Max(w, missing ? cw - 2 : 0); x++)
                    grid[(oy + y) * gw + ox + x] = missing ? Missing : l[x, y] ? On : Off;
        }
        _letters.SetPixels(grid, gw, gh);
        var at = _code - _font.First;
        _letters.Highlight = new PixelRect(at % Columns * cw, at / Columns * ch, cw, ch);

        // The one chosen, large: its columns, and a few past them (drawn there, it grows)
        if (Letter is { } letter)
        {
            var w = LetterWidth(letter);
            var shown = _font.Proportional ? Math.Clamp(Math.Max(w + 3, 8), 1, BitmapFont.MaxWidth) : w;
            var pixels = new uint[shown * _font.Height];
            for (var y = 0; y < _font.Height; y++)
                for (var x = 0; x < shown; x++)
                    pixels[y * shown + x] = x >= w ? (letter[x, y] ? Missing : Outside) : letter[x, y] ? On : Off;
            _letter.SetPixels(pixels, shown, _font.Height);
            _width.Text = _font.Proportional ? $"{w} wide" : $"all {w} wide";
        }
        _about.Text = Describe(_code);
        ShowPreview();
        ShowTitle();
    }

    private void ShowPreview()
    {
        var text = _sample.Text ?? "";
        var w = Math.Max(1, _font.Width(text));
        var pixels = new uint[w * _font.Height];
        Array.Fill(pixels, Off);
        _font.Draw(text, 0, 0, (x, y) => { if (x >= 0 && x < w && y >= 0 && y < _font.Height) pixels[y * w + x] = On; });
        _preview.SetPixels(pixels, w, _font.Height);
        ToolTip.SetTip(_preview, $"{w} pixels wide, {_font.Height} high");
    }

    private void ShowTitle() => Title = $"{(_path is null ? "untitled.n68f" : System.IO.Path.GetFileName(_path))}{(_dirty ? " •" : "")} – Font Editor – Nova 68";

    private string Kind() => _font.Proportional
        ? $"proportional, {_font.Height} rows, the letters from {Name(_font.First)} to {Name(_font.Last)}, {_font.Letters.Count(l => l.Width > 0)} of them drawn"
        : $"{_font.FixedWidth} × {_font.Height}, the letters from {Name(_font.First)} to {Name(_font.Last)}";

    private string Describe(int code)
    {
        var l = code >= _font.First && code <= _font.Last ? _font.Letters[code - _font.First] : null;
        var state = l is null ? "not in the font" : _font.Proportional && l.Width == 0 ? "not drawn yet: drawn as ?" : $"{LetterWidth(l)} wide";
        return $"{Name(code)}   ${code:X2} ({code}), {state}";
    }

    private static string Name(int code) => code switch
    {
        32 => "the space", 160 => "the space that does not break", < 32 or (>= 127 and < 160) => $"#{code}",
        _ => $"“{(char)code}”",
    };

    // ── Keys and menus ────────────────────────────────────────────────

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e.Source is TextBox) return;
        var cmd = e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control);
        var shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        switch (e.Key)
        {
            case Key.Z when cmd && shift: Redo(); break;
            case Key.Z when cmd: Undo(); break;
            case Key.Y when cmd: Redo(); break;
            case Key.S when cmd: _ = Save(shift); break;
            case Key.C when cmd: Copy(); break;
            case Key.V when cmd: Change(Paste); break;
            case Key.Left when !cmd: Choose(_code - 1); break;
            case Key.Right when !cmd: Choose(_code + 1); break;
            case Key.Up when !cmd: Choose(_code - Columns); break;
            case Key.Down when !cmd: Choose(_code + Columns); break;
            case Key.Delete or Key.Back: Change(Clear); break;
            default: return;
        }
        e.Handled = true;
    }

    private List<object> Menus()
    {
        static MenuItem Item(string header, Action run, Key key = Key.None, KeyModifiers mods = KeyModifiers.None) =>
            new() { Header = header, Command = new Command(run), InputGesture = key == Key.None ? null : new KeyGesture(key, mods) };
        const KeyModifiers Cmd = KeyModifiers.Meta, Shift = KeyModifiers.Shift;
        return
        [
            new MenuItem
            {
                Header = "_File",
                Items =
                {
                    Item("New 8 × 8", () => _ = New(true), Key.N, Cmd), Item("New Proportional", () => _ = New(false), Key.N, Cmd | Shift),
                    Item("Open…", () => _ = Open(), Key.O, Cmd), Item("Save", () => _ = Save(false), Key.S, Cmd),
                    Item("Save As…", () => _ = Save(true), Key.S, Cmd | Shift), new Separator(), Item("Close", Close, Key.W, Cmd),
                },
            },
            new MenuItem
            {
                Header = "_Edit",
                Items =
                {
                    Item("Undo", Undo, Key.Z, Cmd), Item("Redo", Redo, Key.Z, Cmd | Shift), new Separator(),
                    Item("Copy the Letter", Copy, Key.C, Cmd), Item("Paste the Letter", () => Change(Paste), Key.V, Cmd),
                    Item("Clear the Letter", () => Change(Clear), Key.Delete),
                },
            },
            new MenuItem
            {
                Header = "_Letter",
                Items =
                {
                    Item("Narrower", () => Change(() => Widen(-1))), Item("Wider", () => Change(() => Widen(1))), new Separator(),
                    Item("Move Left", () => Change(() => Move(-1, 0))), Item("Move Right", () => Change(() => Move(1, 0))),
                    Item("Move Up", () => Change(() => Move(0, -1))), Item("Move Down", () => Change(() => Move(0, 1))), new Separator(),
                    Item("Mirror Left to Right", () => Change(() => Flip(true))), Item("Upside Down", () => Change(() => Flip(false))),
                    Item("Invert", () => Change(Invert)), new Separator(),
                    Item("The Letter Before", () => Choose(_code - 1), Key.Left), Item("The Next Letter", () => Choose(_code + 1), Key.Right),
                },
            },
        ];
    }

    // ── Looks ─────────────────────────────────────────────────────────

    private static NumericUpDown Number(int min, int max) => new()
    {
        Minimum = min, Maximum = max, Increment = 1, FormatString = "0", Width = 104, FontSize = 12,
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
        var t = new TextBlock { Text = text, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 0, 4) };
        _dim.Add(t);
        return t;
    }

    private void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        Foreground = Palette.Brush(Palette.PanelText);
        foreach (var t in _dim) t.Foreground = Palette.Brush(Palette.PanelDim);
        _status.Foreground = Palette.Brush(Palette.PanelDim);
    }
}
