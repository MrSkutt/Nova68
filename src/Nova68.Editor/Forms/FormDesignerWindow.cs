using System.Globalization;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Immutable;
using Avalonia.Platform.Storage;
using Nova68.Core;

namespace Nova68.Editor.Forms;

/// <summary>
/// Graphics → Form Designer: an app's window laid out as in Visual Basic, saved as the .form the ROM
/// draws (and its ids beside it, x_form.i). The toolbox puts a control where the form is clicked; a
/// control is chosen with a click, moved by dragging, sized by its corner, stepped with the arrows
/// (with Shift: sized); its properties are at the right. A double-click on a control goes to its code:
/// in Basic its PROC Name_Click (a field's Name_Change), made if it is not there yet.
/// </summary>
public sealed class FormDesignerWindow : Window
{
    private FormFile _form = new();
    private string? _path;
    private bool _dirty;
    private readonly Stack<byte[]> _undo = new(), _redo = new();
    private readonly FormCanvas _canvas;
    private readonly Dictionary<ControlKind, ToggleButton> _tools = [];
    private ToggleButton _arrow = null!;
    private readonly StackPanel _props = new() { Spacing = 4, Margin = new Thickness(10), Width = 230 };
    private readonly TextBlock _status = new() { Margin = new Thickness(10, 4), FontSize = 12 };
    private bool _loading;

    /// <summary>
    /// An event's code wanted (a double-click on a control, or on an event in the list): the form's
    /// path, the control (null: the form's own event), the event (Click, Change, Enter, Tick, Key).
    /// </summary>
    public event Action<string, FormControl?, string>? EditCode;

    /// <summary>A source's text as the editor has it (an open file's, changes and all), or null: from the disk.</summary>
    public Func<string, string?>? SourceText { get; set; }

    public FormDesignerWindow()
    {
        Title = "Form Designer – Nova 68";
        Width = 1000;
        Height = 640;
        MacMenus.Use(this,
        [
            new MenuItem
            {
                Header = "_File",
                Items =
                {
                    MacMenus.Item("New", NewForm), MacMenus.Item("Open…", () => _ = OpenDialog(), Key.O, KeyModifiers.Meta),
                    MacMenus.Item("Save", () => _ = Save(false), Key.S, KeyModifiers.Meta),
                    MacMenus.Item("Save As…", () => _ = Save(true), Key.S, KeyModifiers.Meta | KeyModifiers.Shift),
                    new Separator(), MacMenus.Item("Close", Close, Key.W, KeyModifiers.Meta),
                },
            },
            new MenuItem
            {
                Header = "_Edit",
                Items = { MacMenus.Item("Undo", () => Undo(false), Key.Z, KeyModifiers.Meta), MacMenus.Item("Redo", () => Undo(true), Key.Z, KeyModifiers.Meta | KeyModifiers.Shift) },
            },
        ]);
        _canvas = new FormCanvas(this);

        var toolbox = new StackPanel { Spacing = 4, Margin = new Thickness(10), Width = 110 };
        _arrow = Tool("Arrow", null);
        toolbox.Children.Add(_arrow);
        foreach (var kind in Enum.GetValues<ControlKind>())
            toolbox.Children.Add(_tools[kind] = Tool(kind == ControlKind.Checkbox ? "Check" : kind.ToString(), kind));
        _arrow.IsChecked = true;

        var top = new WrapPanel
        {
            Margin = new Thickness(10, 8),
            Children =
            {
                Button("New", NewForm), Button("Open…", () => _ = OpenDialog()), Button("Save", () => _ = Save(false)),
                Button("Save As…", () => _ = Save(true)),
            },
        };
        var scroll = new ScrollViewer
        {
            Content = _canvas, Background = new ImmutableSolidColorBrush(Color.FromRgb(0x3A, 0x3F, 0x46)),
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
        };
        var main = new DockPanel();
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(_status, Dock.Bottom);
        DockPanel.SetDock(toolbox, Dock.Left);
        var propScroll = new ScrollViewer { Content = _props };
        DockPanel.SetDock(propScroll, Dock.Right);
        main.Children.Add(top);
        main.Children.Add(_status);
        main.Children.Add(toolbox);
        main.Children.Add(propScroll);
        main.Children.Add(scroll);
        Content = main;
        ShowProperties();
        ShowStatus();
        Activated += (_, _) =>                          // (back from the code: its ✓s again)
        {
            _codeAt = default;
            ShowProperties();
        };
        Closing += async (_, e) =>
        {
            if (!_dirty || _closeAnyway) return;
            e.Cancel = true;
            var answer = await Dialogs.Ask(this, "Form Designer", $"Save the changes to {Name()}?", "Save", "Don't Save", "Cancel");
            if (answer is 2 or -1) return;
            if (answer == 0 && !await Save(false)) return;
            _closeAnyway = true;
            Close();
        };
    }

    private bool _closeAnyway;

    private ToggleButton Tool(string label, ControlKind? kind)
    {
        var b = new ToggleButton { Content = label, HorizontalAlignment = HorizontalAlignment.Stretch };
        b.Click += (_, _) =>
        {
            foreach (var t in _tools.Values.Append(_arrow)) t.IsChecked = t == b;
            _canvas.Tool = kind;
            _canvas.Focus();
        };
        return b;
    }

    private static Button Button(string label, Action run)
    {
        var b = new Button { Content = label, Margin = new Thickness(0, 0, 6, 0) };
        b.Click += (_, _) => run();
        return b;
    }

    private string Name() => _path is null ? "untitled.form" : Path.GetFileName(_path);

    // ── The form ────────────────────────────────────────────────────────

    internal FormFile Form => _form;

    /// <summary>Opens a form.</summary>
    public void OpenForm(string path)
    {
        try
        {
            _form = FormFile.Read(File.ReadAllBytes(path));
            _path = Path.GetFullPath(path);
            _dirty = false;
            _undo.Clear();
            _redo.Clear();
            _canvas.Chosen = null;
            Changed(false);
        }
        catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException)
        {
            _status.Text = $"Cannot open {path}: {e.Message}";
        }
    }

    private void NewForm()
    {
        _form = new FormFile();
        _path = null;
        _dirty = false;
        _undo.Clear();
        _redo.Clear();
        _canvas.Chosen = null;
        Changed(false);
    }

    private async Task OpenDialog()
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open a Form", FileTypeFilter = [new FilePickerFileType("Form") { Patterns = ["*.form"] }],
        });
        if (files.Count > 0 && files[0].TryGetLocalPath() is { } path) OpenForm(path);
    }

    /// <summary>Saves the form (and its ids beside it) → true if it was.</summary>
    public async Task<bool> Save(bool asNew)
    {
        var path = _path;
        if (asNew || path is null)
        {
            var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
            {
                Title = "Save the Form", SuggestedFileName = Name(), DefaultExtension = "form",
                FileTypeChoices = [new FilePickerFileType("Form") { Patterns = ["*.form"] }],
            });
            if (chosen is null) return false;
            path = chosen;
        }
        try
        {
            _form.Save(path);
            _path = path;
            _dirty = false;
            ShowStatus($"Saved {Path.GetFileName(path)} and its ids, {Path.GetFileName(path)[..^5]}_form.i.");
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            ShowStatus($"Cannot save {path}: {e.Message}");
            return false;
        }
    }

    /// <summary>Before a change: kept, to be undone.</summary>
    internal void Before()
    {
        _undo.Push(_form.Write());
        _redo.Clear();
    }

    /// <summary>A press that changed nothing: what it kept to be undone forgotten.</summary>
    internal void DropUndo()
    {
        if (_undo.Count > 0) _undo.Pop();
    }

    internal void Undo(bool again)
    {
        var (from, to) = again ? (_redo, _undo) : (_undo, _redo);
        if (from.Count == 0) return;
        to.Push(_form.Write());
        var chosen = _canvas.Chosen is { } c ? _form.Controls.IndexOf(c) : -1;
        _form = FormFile.Read(from.Pop());
        _canvas.Chosen = chosen >= 0 && chosen < _form.Controls.Count ? _form.Controls[chosen] : null;
        Changed();
    }

    /// <summary>After a change: drawn again, its properties shown, the title with a star.</summary>
    internal void Changed(bool dirty = true)
    {
        if (dirty) _dirty = true;
        Title = $"{Name()}{(_dirty ? " *" : "")} – Form Designer – Nova 68";
        _canvas.InvalidateMeasure();
        _canvas.InvalidateVisual();
        ShowProperties();
        ShowStatus();
    }

    internal void ToolUsed()
    {
        foreach (var t in _tools.Values) t.IsChecked = false;
        _arrow.IsChecked = true;
    }

    internal void WantCode(FormControl? c, string ev)
    {
        if (c is not null && c.Name.Length == 0)
        {
            ShowStatus("Give the control a name first: its code goes by it.");
            return;
        }
        if (_path is null)
        {
            ShowStatus("Save the form first: its code is beside it.");
            return;
        }
        if (_dirty) _form.Save(_path);
        _dirty = false;
        Changed(false);
        EditCode?.Invoke(_path, c, ev);
    }

    internal void ShowStatus(string? message = null) =>
        _status.Text = message ?? (_canvas.Chosen is { } c
            ? $"{c.Kind} {c.Name}: {c.X}, {c.Y}, {c.W} × {c.H}, id {c.Id}. Drag it, or its corner; the arrows step it, Shift sizes; Delete takes it out; a double-click goes to its code."
            : $"{_form.W} × {_form.H}, {_form.Controls.Count} controls. Pick a kind at the left and click on the form to put one there.");

    // ── The properties ─────────────────────────────────────────────────

    private void ShowProperties()
    {
        _loading = true;
        _props.Children.Clear();
        if (_canvas.Chosen is not { } c)
        {
            Heading("Form");
            Field("Title", _form.Title, t => _form.Title = t);
            Field("Width", _form.W.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, 16, 1024) is { } n) _form.W = n; });
            Field("Height", _form.H.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, 16, 1024) is { } n) _form.H = n; });
            EventList(null);
        }
        else
        {
            Heading(c.Kind == ControlKind.Checkbox ? "Check" : c.Kind.ToString());
            Field("Name", c.Name, t => c.Name = t);
            Field(FormControl.HasItems(c.Kind) ? "Texts (a|b)" : "Text", c.Text, t => c.Text = t);
            Field("Id", c.Id.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, 0, 9999) is { } n) c.Id = n; });
            Field("X", c.X.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, -999, 9999) is { } n) c.X = n; });
            Field("Y", c.Y.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, -999, 9999) is { } n) c.Y = n; });
            Field("W", c.W.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, 1, 9999) is { } n) c.W = n; });
            Field("H", c.H.ToString(CultureInfo.InvariantCulture), t => { if (Number(t, 1, 9999) is { } n) c.H = n; });
            Flag(c, ControlFlags.Bold, c.Kind == ControlKind.Button ? "Default" : "Bold");
            Flag(c, ControlFlags.Dim, "Dim");
            Flag(c, ControlFlags.Right, "Right");
            Flag(c, ControlFlags.Centre, "Centre");
            Flag(c, ControlFlags.Fixed, "Fixed letters");
            EventList(c);
        }
        _loading = false;
    }

    /// <summary>
    /// The events of the control (or of the form, null) in Basic, a ✓ by those that have their PROC
    /// already: a double-click on one, or Code, goes to it (made if it is not there).
    /// </summary>
    private void EventList(FormControl? c)
    {
        _props.Children.Add(new TextBlock { Text = "Events", FontWeight = FontWeight.Bold, Margin = new Thickness(0, 12, 0, 2) });
        var code = Code();
        var list = new ListBox { MaxHeight = 120 };
        foreach (var ev in c is null ? FormCode.FormEvents : FormCode.Events(c.Kind))
        {
            var proc = FormCode.ProcName(c, ev);
            var has = code is not null && FormCode.HasProc(code, proc);
            var name = c is null || c.Name.Length > 0 ? proc : $"…_{ev}";
            list.Items.Add(new ListBoxItem { Content = $"{(has ? "✓" : "  ")} {name}{FormCode.Parameters(c, ev)}", Tag = ev });
        }
        list.SelectedIndex = 0;
        string Chosen() => (list.SelectedItem as ListBoxItem)?.Tag as string ?? (c is null ? "Tick" : FormFile.DefaultEvent(c.Kind));
        list.DoubleTapped += (_, _) => WantCode(c, Chosen());
        var go = new Button { Content = "Code", Margin = new Thickness(0, 4, 0, 0) };
        go.Click += (_, _) => WantCode(c, Chosen());
        _props.Children.Add(list);
        _props.Children.Add(go);
    }

    /// <summary>The Basic program whose window the form is, as the editor has it, or null.</summary>
    private string? Code()
    {
        if (DateTime.UtcNow - _codeAt < TimeSpan.FromSeconds(1)) return _code;     // (while a control is dragged)
        _codeAt = DateTime.UtcNow;
        _code = null;
        if (_path is null || FormCode.SourceOf(_path) is not { } source || !source.EndsWith(".bas", StringComparison.OrdinalIgnoreCase))
            return null;
        try
        {
            return _code = SourceText?.Invoke(source) ?? File.ReadAllText(source);
        }
        catch (IOException)
        {
            return null;
        }
    }

    private string? _code;
    private DateTime _codeAt;

    private void Heading(string text) =>
        _props.Children.Add(new TextBlock { Text = text, FontWeight = FontWeight.Bold, Margin = new Thickness(0, 0, 0, 6) });

    private void Field(string label, string value, Action<string> set)
    {
        var box = new TextBox { Text = value };
        box.TextChanged += (_, _) =>
        {
            if (_loading) return;
            Before();
            set(box.Text ?? "");
            _dirty = true;
            Title = $"{Name()} * – Form Designer – Nova 68";
            _canvas.InvalidateMeasure();
            _canvas.InvalidateVisual();
            ShowStatus();
        };
        _props.Children.Add(new TextBlock { Text = label, FontSize = 11, Opacity = 0.7 });
        _props.Children.Add(box);
    }

    private void Flag(FormControl c, ControlFlags flag, string label)
    {
        var box = new CheckBox { Content = label, IsChecked = c.Flags.HasFlag(flag) };
        box.IsCheckedChanged += (_, _) =>
        {
            if (_loading) return;
            Before();
            c.Flags = box.IsChecked == true ? c.Flags | flag : c.Flags & ~flag;
            Changed();
        };
        _props.Children.Add(box);
    }

    private static int? Number(string text, int min, int max) =>
        int.TryParse(text, NumberStyles.Integer, CultureInfo.InvariantCulture, out var n) && n >= min && n <= max ? n : null;
}

/// <summary>The form as the ROM draws it (near enough), its controls chosen, moved and sized with the mouse.</summary>
public sealed class FormCanvas : Control
{
    private const int Margin = 16, Grid = 2, Handle = 6;
    private readonly FormDesignerWindow _owner;
    private int _zoom = 2;
    private enum Drag { None, Move, Size }
    private Drag _drag;
    private int _grabX, _grabY;
    private bool _moved;

    public FormControl? Chosen { get; set; }

    /// <summary>The kind put by the next press, or null: the arrow, to choose.</summary>
    public ControlKind? Tool { get; set; }

    public FormCanvas(FormDesignerWindow owner)
    {
        _owner = owner;
        Focusable = true;
        ClipToBounds = true;
    }

    private FormFile Form => _owner.Form;

    protected override Size MeasureOverride(Size available) =>
        new((Form.W + 2 * Margin) * _zoom, (Form.H + 2 * Margin) * _zoom);

    // ── Drawn ───────────────────────────────────────────────────────────

    private static readonly IBrush Text = new ImmutableSolidColorBrush(Color.FromRgb(24, 24, 32));
    private static readonly IBrush TextDim = new ImmutableSolidColorBrush(Color.FromRgb(120, 122, 132));
    private static readonly IBrush Accent = new ImmutableSolidColorBrush(Color.FromRgb(52, 120, 246));
    private static readonly IBrush White = Brushes.White;
    private static readonly IBrush Face = new ImmutableSolidColorBrush(Color.FromRgb(244, 244, 247));
    private static readonly IBrush Edge = new ImmutableSolidColorBrush(Color.FromRgb(170, 172, 184));
    private static readonly IBrush Shade = new ImmutableSolidColorBrush(Color.FromRgb(218, 219, 226));
    private static readonly IBrush Track = new ImmutableSolidColorBrush(Color.FromRgb(206, 207, 214));

    public override void Render(DrawingContext context)
    {
        using var scale = context.PushTransform(Matrix.CreateScale(_zoom, _zoom) * Matrix.CreateTranslation(Margin * _zoom, Margin * _zoom));
        context.DrawRectangle(White, new Pen(Edge, 1.0 / _zoom), new Rect(0, 0, Form.W, Form.H));
        using (context.PushClip(new Rect(0, 0, Form.W, Form.H)))
            foreach (var c in Form.Controls)
                DrawControl(context, c);
        if (Chosen is { } s)
        {
            context.DrawRectangle(null, new Pen(Accent, 1), new Rect(s.X - 1, s.Y - 1, s.W + 2, s.H + 2));
            context.FillRectangle(Accent, new Rect(s.X + s.W - Handle / 2.0, s.Y + s.H - Handle / 2.0, Handle, Handle));
        }
    }

    private static FormattedText Letters(string text, bool bold, bool fixedWidth, IBrush brush) =>
        new(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface(fixedWidth ? new FontFamily("Menlo, Consolas, " + Themes.JetBrainsMono) : FontFamily.Default, FontStyle.Normal,
                bold ? FontWeight.Bold : FontWeight.Normal), 9, brush);

    private static void Centred(DrawingContext context, string text, Rect r, IBrush brush, bool bold = false)
    {
        var t = Letters(text, bold, false, brush);
        context.DrawText(t, new Point(r.X + (r.Width - t.Width) / 2, r.Y + (r.Height - t.Height) / 2));
    }

    private static void DrawControl(DrawingContext context, FormControl c)
    {
        var r = new Rect(c.X, c.Y, c.W, c.H);
        switch (c.Kind)
        {
            case ControlKind.Label:
            {
                var t = Letters(c.Text.Length > 0 ? c.Text : c.Name, c.Flags.HasFlag(ControlFlags.Bold), c.Flags.HasFlag(ControlFlags.Fixed),
                    c.Text.Length == 0 || c.Flags.HasFlag(ControlFlags.Dim) ? TextDim : Text);
                var x = c.Flags.HasFlag(ControlFlags.Right) ? c.X + c.W - t.Width
                    : c.Flags.HasFlag(ControlFlags.Centre) ? c.X + (c.W - t.Width) / 2 : c.X;
                using (context.PushClip(r)) context.DrawText(t, new Point(x, c.Y + (c.H - t.Height) / 2));
                break;
            }
            case ControlKind.Button:
            {
                var on = c.Flags.HasFlag(ControlFlags.Bold);
                context.DrawRectangle(on ? Accent : Face, new Pen(on ? Accent : Edge, 1), r.Deflate(0.5), 3, 3);
                Centred(context, c.Text, r, on ? White : Text);
                break;
            }
            case ControlKind.Checkbox:
                context.DrawRectangle(White, new Pen(Edge, 1), new Rect(c.X + 0.5, c.Y + 0.5, 11, 11), 2, 2);
                context.DrawText(Letters(c.Text, false, false, Text), new Point(c.X + 18, c.Y - 1));
                break;
            case ControlKind.Segments:
            {
                var parts = c.Text.Split('|');
                var w = (double)c.W / Math.Max(1, parts.Length);
                for (var i = 0; i < parts.Length; i++)
                {
                    var p = new Rect(c.X + i * w, c.Y, w, c.H);
                    context.DrawRectangle(i == 0 ? Accent : Face, new Pen(Edge, 1), p.Deflate(0.5));
                    Centred(context, parts[i], p, i == 0 ? White : Text);
                }
                break;
            }
            case ControlKind.Slider:
                context.FillRectangle(Track, new Rect(c.X + 5, c.Y + 6, Math.Max(0, c.W - 10), 3), 1.5f);
                context.DrawEllipse(Face, new Pen(Edge, 1), new Point(c.X + 6, c.Y + 7), 6, 6);
                break;
            case ControlKind.Field:
            {
                context.DrawRectangle(White, new Pen(Shade, 1), r.Deflate(0.5));
                var t = Letters(c.Text, false, false, Text);
                using (context.PushClip(r)) context.DrawText(t, new Point(c.X + 3, c.Y + (c.H - t.Height) / 2));
                break;
            }
            case ControlKind.Stepper:
                context.DrawRectangle(Face, new Pen(Edge, 1), r.Deflate(0.5), 3, 3);
                Centred(context, c.Text, r, Text);
                Centred(context, "<", new Rect(c.X, c.Y, 14, c.H), TextDim);
                Centred(context, ">", new Rect(c.X + c.W - 14, c.Y, 14, c.H), TextDim);
                break;
            case ControlKind.Box:
                context.DrawRectangle(null, new Pen(Shade, 1), r.Deflate(0.5));
                break;
            case ControlKind.Radio:
            {
                var parts = c.Text.Split('|');
                var h = (double)c.H / Math.Max(1, parts.Length);
                for (var i = 0; i < parts.Length; i++)
                {
                    var top = c.Y + i * h + (h - 12) / 2;
                    context.DrawEllipse(i == 0 ? Accent : White, new Pen(i == 0 ? Accent : Edge, 1), new Point(c.X + 6, top + 6), 5.5, 5.5);
                    if (i == 0) context.DrawEllipse(White, null, new Point(c.X + 6, top + 6), 2, 2);
                    context.DrawText(Letters(parts[i], false, false, Text), new Point(c.X + 17, top - 1));
                }
                break;
            }
            case ControlKind.List:
            {
                context.DrawRectangle(White, new Pen(Shade, 1), r.Deflate(0.5));
                using (context.PushClip(r.Deflate(1)))
                {
                    var parts = c.Text.Split('|');
                    for (var i = 0; i < parts.Length; i++)
                    {
                        var row = new Rect(c.X + 1, c.Y + 1 + i * 16, c.W - 2, 16);
                        if (i == 0) context.FillRectangle(Accent, row);
                        var t = Letters(parts[i], false, false, i == 0 ? White : Text);
                        context.DrawText(t, new Point(row.X + 6, row.Y + (16 - t.Height) / 2));
                    }
                }
                break;
            }
            case ControlKind.Popup:
            {
                context.DrawRectangle(Face, new Pen(Edge, 1), r.Deflate(0.5), 3, 3);
                var t = Letters(c.Text.Split('|')[0], false, false, Text);
                using (context.PushClip(new Rect(c.X, c.Y, Math.Max(0, c.W - 20), c.H)))
                    context.DrawText(t, new Point(c.X + 8, c.Y + (c.H - t.Height) / 2));
                Centred(context, "▾", new Rect(c.X + c.W - 18, c.Y, 14, c.H), Text);
                break;
            }
            case ControlKind.Progress:
                context.DrawRectangle(Face, new Pen(Edge, 1), r.Deflate(0.5), 3, 3);
                context.FillRectangle(Accent, new Rect(c.X + 1, c.Y + 1, Math.Max(0, (c.W - 2) / 2.0), Math.Max(0, c.H - 2)));
                break;
        }
    }

    // ── The mouse and the keys ──────────────────────────────────────────

    private (int X, int Y) InForm(Point p) =>
        ((int)Math.Floor(p.X / _zoom) - Margin, (int)Math.Floor(p.Y / _zoom) - Margin);

    private static int Snap(int v) => (int)Math.Round(v / (double)Grid) * Grid;

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        Focus();
        var (x, y) = InForm(e.GetPosition(this));
        _moved = false;
        if (Tool is { } kind)
        {
            _owner.Before();
            var c = Starting(kind);
            c.X = Math.Clamp(Snap(x), 0, Math.Max(0, Form.W - c.W));
            c.Y = Math.Clamp(Snap(y), 0, Math.Max(0, Form.H - c.H));
            Form.Controls.Add(c);
            Chosen = c;
            Tool = null;
            _owner.ToolUsed();
            (_drag, _grabX, _grabY) = (Drag.Move, x - c.X, y - c.Y);
            e.Pointer.Capture(this);
            _owner.Changed();
            return;
        }
        if (Chosen is { } s && Math.Abs(x - (s.X + s.W)) <= Handle && Math.Abs(y - (s.Y + s.H)) <= Handle)
        {
            _owner.Before();
            (_drag, _grabX, _grabY) = (Drag.Size, s.X + s.W - x, s.Y + s.H - y);
            e.Pointer.Capture(this);
            return;
        }
        Chosen = Form.Controls.LastOrDefault(c => x >= c.X && x < c.X + c.W && y >= c.Y && y < c.Y + c.H);
        if (Chosen is { } hit)
        {
            if (e.ClickCount >= 2)
            {
                _owner.WantCode(hit, FormFile.DefaultEvent(hit.Kind));
                return;
            }
            _owner.Before();
            (_drag, _grabX, _grabY) = (Drag.Move, x - hit.X, y - hit.Y);
            e.Pointer.Capture(this);
        }
        _owner.Changed(false);
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (_drag == Drag.None || Chosen is not { } c) return;
        var (x, y) = InForm(e.GetPosition(this));
        if (_drag == Drag.Move)
        {
            var nx = Math.Clamp(Snap(x - _grabX), 0, Math.Max(0, Form.W - c.W));
            var ny = Math.Clamp(Snap(y - _grabY), 0, Math.Max(0, Form.H - c.H));
            if ((nx, ny) == (c.X, c.Y)) return;
            (c.X, c.Y) = (nx, ny);
        }
        else
        {
            var nw = Math.Clamp(Snap(x + _grabX - c.X), 4, Math.Max(4, Form.W - c.X));
            var nh = Math.Clamp(Snap(y + _grabY - c.Y), 4, Math.Max(4, Form.H - c.Y));
            if ((nw, nh) == (c.W, c.H)) return;
            (c.W, c.H) = (nw, nh);
        }
        _moved = true;
        _owner.Changed();
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (_drag != Drag.None && !_moved) _owner.DropUndo();
        _drag = Drag.None;
        e.Pointer.Capture(null);
    }

    protected override void OnKeyDown(KeyEventArgs e)
    {
        base.OnKeyDown(e);
        var cmd = e.KeyModifiers.HasFlag(KeyModifiers.Control) || e.KeyModifiers.HasFlag(KeyModifiers.Meta);
        if (cmd && e.Key == Key.Z)
        {
            _owner.Undo(e.KeyModifiers.HasFlag(KeyModifiers.Shift));
            e.Handled = true;
            return;
        }
        if (Chosen is not { } c) return;
        var shift = e.KeyModifiers.HasFlag(KeyModifiers.Shift);
        switch (e.Key)
        {
            case Key.Delete or Key.Back:
                _owner.Before();
                Form.Controls.Remove(c);
                Chosen = null;
                break;
            case Key.D when cmd:
            {
                _owner.Before();
                var copy = c.Copy();
                copy.Id = Form.Controls.Max(x => x.Id) + 1;
                copy.X += 8;
                copy.Y += 8;
                if (copy.Name.Length > 0) copy.Name = KindName(copy.Kind) + copy.Id;
                Form.Controls.Add(copy);
                Chosen = copy;
                break;
            }
            case Key.Escape:
                Chosen = null;
                break;
            case Key.Left or Key.Right or Key.Up or Key.Down:
            {
                _owner.Before();
                var dx = e.Key == Key.Left ? -1 : e.Key == Key.Right ? 1 : 0;
                var dy = e.Key == Key.Up ? -1 : e.Key == Key.Down ? 1 : 0;
                if (shift) (c.W, c.H) = (Math.Max(1, c.W + dx), Math.Max(1, c.H + dy));
                else (c.X, c.Y) = (Math.Max(0, c.X + dx), Math.Max(0, c.Y + dy));
                break;
            }
            default:
                return;
        }
        e.Handled = true;
        _owner.Changed();
    }

    /// <summary>A new control of the kind, as it starts: its size, its text, a name and an id of its own.</summary>
    private FormControl Starting(ControlKind kind)
    {
        var id = Form.Controls.Count == 0 ? 1 : Form.Controls.Max(c => c.Id) + 1;
        var (w, h, text) = kind switch
        {
            ControlKind.Label => (80, 12, "Label"),
            ControlKind.Button => (80, 22, "Button"),
            ControlKind.Checkbox => (80, 12, "Check"),
            ControlKind.Segments => (150, 22, "One|Two|Three"),
            ControlKind.Slider => (120, 14, ""),
            ControlKind.Field => (120, 22, ""),
            ControlKind.Stepper => (120, 22, "Value"),
            ControlKind.Radio => (100, 54, "One|Two|Three"),
            ControlKind.List => (140, 82, "One|Two|Three"),
            ControlKind.Popup => (120, 22, "One|Two|Three"),
            ControlKind.Progress => (120, 12, ""),
            _ => (120, 80, ""),
        };
        return new FormControl { Kind = kind, Id = id, W = w, H = h, Text = text, Name = KindName(kind) + id };
    }

    private static string KindName(ControlKind kind) => kind == ControlKind.Checkbox ? "Check" : kind.ToString();
}
