using System.Globalization;
using System.Text;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Documents;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>The debugger panel: controls, registers, disassembly and a memory view.</summary>
public sealed class DebugPanel : Border
{
    private static IBrush Normal => Palette.Brush(Palette.PanelText);
    private static IBrush Changed => Palette.Brush(Palette.Readable(Palette.Panel, Color.Parse("#FFB454"), Color.Parse("#C25E00"), Color.Parse("#8A3A00")));
    private static IBrush Dim => Palette.Brush(Palette.PanelDim);
    private static IBrush Label => Palette.Brush(Palette.Readable(Palette.Panel, Palette.For(TokenKind.Label), Palette.PanelText));
    private static IBrush Current => Palette.Brush(Palette.Highlight);

    private readonly TextBlock _status = new() { FontWeight = FontWeight.SemiBold, Margin = new Thickness(0, 0, 0, 6) };
    private readonly SelectableTextBlock _registers = Mono();
    private readonly SelectableTextBlock _disassembly = Mono();
    private readonly SelectableTextBlock _memory = Mono();
    private readonly TextBox _address = new() { FontSize = 12, Width = 150, Text = "$00100000" };
    private readonly TextBox _find = new() { FontSize = 12, Width = 190, Watermark = "Find: text, $4E75, 1000.l" };
    private readonly TextBlock _memorySays = new() { FontSize = 11, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 4), IsVisible = false };
    private readonly Button _back = new() { Content = "◀", Margin = new Thickness(0, 0, 4, 0) };
    private readonly Stack<uint> _history = new();          // the memory shown before, for ◀
    private (uint At, int Length)? _found;                  // the bytes found, marked in the memory view
    private string? _lastFind;
    private readonly TextBox _target = new() { FontSize = 12, Width = 130, Watermark = "D0, $FF010000.w" };
    private readonly TextBox _value = new() { FontSize = 12, Width = 110, Watermark = "$1F, 42, -1" };
    private readonly TextBlock _editError = new() { FontSize = 11, TextWrapping = TextWrapping.Wrap };
    private readonly Dictionary<string, string> _shown = [];   // register → the value shown, for double-clicks
    private CpuState? _previous;

    /// <summary>A button was pressed: continue, pause, step, stepOver, stepFrame, reset or stop.</summary>
    public event Action<string>? Command;

    /// <summary>A register or memory is to be changed (setRegister or writeMemory).</summary>
    public event Action<DebugCommand>? Edit;

    /// <summary>The memory view wants 256 bytes from this address.</summary>
    public event Action<uint>? MemoryRequested;

    /// <summary>These bytes are to be found in the memory, from this address on (find).</summary>
    public event Action<byte[], uint>? FindRequested;

    /// <summary>A place in the code clicked (the calls): its line to be shown.</summary>
    public event Action<uint>? CodeRequested;

    // ── The calls that led to where it stopped ───────────────────────
    private readonly StackPanel _callsList = new();
    private readonly StackPanel _callsSection = new() { IsVisible = false };

    /// <summary>Where it stopped last (its PC), or null while it runs.</summary>
    public uint? LastPc => _previous?.Pc;

    /// <summary>The calls that led here, nearest first (the bsr or jsr that called, and where it returns):
    /// each as the routine it is in, label+offset, and its line; a click goes there.</summary>
    public void ShowCalls(IReadOnlyList<(uint Caller, uint Return)> calls, uint? pc)
    {
        _callsList.Children.Clear();
        void Add(uint at, string how)
        {
            var where = Map?.RoutineAt(at) is { } r && Map.LabelAt(r) is { } name ? name + (at == r ? "" : $"+{at - r}") : $"${at:X8}";
            var line = Map?.LineAt(at) is { } l ? $"   {System.IO.Path.GetFileName(l.File)}:{l.Line}" : Map is null ? "" : "   (not the program's)";
            var row = new TextBlock { Text = $"{how} {where}{line}", FontSize = 12, Foreground = Normal, Cursor = new Cursor(StandardCursorType.Hand) };
            row.PointerPressed += (_, _) => CodeRequested?.Invoke(at);
            _callsList.Children.Add(row);
        }
        if (pc is { } now) Add(now, "in");
        foreach (var c in calls) Add(c.Caller, "called from");
        _callsSection.IsVisible = _callsList.Children.Count > 0;
    }

    /// <summary>An array's elements are to be shown (it was double-clicked).</summary>
    public event Action<Nova68.Basic.BasicVariable>? ArrayRequested;

    // ── A Basic program's variables ─────────────────────────────────
    private readonly TextBlock _varsHeading;
    private readonly TextBox _varsFilter = new() { FontSize = 12, Watermark = "Filter by name or value", Margin = new Thickness(0, 0, 0, 4) };
    private readonly StackPanel _varsList = new();
    private readonly StackPanel _varsSection = new() { IsVisible = false };
    private IReadOnlyList<Nova68.Basic.BasicVariable> _variables = [];
    private List<WatchValue>? _lastValues;
    private Dictionary<string, string> _previousValues = new(StringComparer.Ordinal);
    private Dictionary<string, string> _shownValues = new(StringComparer.Ordinal);

    /// <summary>The Basic program's variables, their addresses where it is loaded (none: assembler, the section hidden).</summary>
    public IReadOnlyList<Nova68.Basic.BasicVariable> Variables
    {
        get => _variables;
        set
        {
            _variables = value;
            _varsSection.IsVisible = value.Count > 0;
            _lastValues = null;
            _previousValues.Clear();
            _shownValues.Clear();
            _varsList.Children.Clear();
        }
    }

    public ProgramMap? Map { get; set; }
    public uint MemoryAddress { get; private set; } = ProgramMap.LoadAddress;

    public DebugPanel()
    {
        BorderThickness = new Thickness(1, 0, 0, 0);
        Width = 380;

        // (continuing, pausing, the steps and stopping are the top bar's; here what it has not)
        var buttons = new WrapPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };
        foreach (var (text, cmd, tip) in new[]
                 {
                     ("Frame back", "stepBackFrame", "Back to the start of the frame, or to the start of the one before (Shift+F8)"),
                     ("Reset", "reset", "Reset the machine"),
                     ("Save state", "saveState", "Keep the whole machine as it is now, to go back to (F5 in the machine's window)"),
                     ("Load state", "loadState", "Go back to the saved state: the CPU, the memory, the chips and the sound as they were (F9 in the machine's window)"),
                 })
        {
            var b = new Button { Content = text, Margin = new Thickness(0, 0, 4, 4) };
            b.Classes.Add("chip");
            ToolTip.SetTip(b, tip);
            b.Click += (_, _) => Command?.Invoke(cmd);
            buttons.Children.Add(b);
        }

        var go = new Button { Content = "Show", Margin = new Thickness(4, 0, 0, 0) };
        go.Classes.Add("chip");
        go.Click += (_, _) => ShowAddress();
        _address.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            ShowAddress();
            e.Handled = true;
        };
        ToolTip.SetTip(_address, "An address ($1000, 4096), a symbol, or a register (a0, d1), with + or − a number after it");
        var find = new Button { Content = "Find", Margin = new Thickness(4, 0, 0, 0) };
        find.Classes.Add("chip");
        find.Click += (_, _) => Find();
        _find.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            Find();
            e.Handled = true;
        };
        ToolTip.SetTip(_find, "Text (\"in quotes\" for spaces), bytes in hex ($4E75, 4E 75 00) or a number of a size (1000.l, -1.w, $FF.b). Again: the next");
        _back.Classes.Add("chip");
        _back.IsEnabled = false;
        _back.Click += (_, _) => Back();
        ToolTip.SetTip(_back, "Back to the memory shown before (a pointer followed, something found)");
        ToolTip.SetTip(_memory, "Cmd+click (Ctrl+click) a byte: the long from it followed, as a pointer. The right button: its menu");
        ToolTip.SetTip(_registers, "Cmd+click (Ctrl+click) a register: the memory it points at. The right button: its menu. Double-click: to change it");
        _registers.AddHandler(PointerPressedEvent, (_, e) => RegisterPressed(e), Avalonia.Interactivity.RoutingStrategies.Tunnel);
        _memory.AddHandler(PointerPressedEvent, (_, e) => MemoryPressed(e), Avalonia.Interactivity.RoutingStrategies.Tunnel);
        foreach (var block in new[] { _registers, _memory })     // (its menu opened: not the text's Copy over it)
            block.AddHandler(ContextRequestedEvent, (_, e) =>
            {
                if (!_menuOpened) return;
                _menuOpened = false;
                e.Handled = true;
            }, Avalonia.Interactivity.RoutingStrategies.Tunnel);

        // Changing a register or memory: what (D0, PC, $FF010000.w, a symbol) and the value
        var set = new Button { Content = "Set", Margin = new Thickness(4, 0, 0, 0) };
        set.Classes.Add("chip");
        set.Click += (_, _) => SetValue();
        _value.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            SetValue();
            e.Handled = true;
        };
        ToolTip.SetTip(_target, "A register (D0–D7, A0–A7, SP, PC, SR, USP, SSP), an address or symbol with .b, .w or .l (.l if none), or a Basic variable. Double-click a register, an address or a variable to fill it in");
        ToolTip.SetTip(_value, "The new value: $1F, %101, 42 or -1");
        _callsSection.Children.Add(Heading("Calls"));
        _callsSection.Children.Add(_callsList);
        _varsHeading = Heading("Basic variables");
        _varsSection.Children.Add(_varsHeading);
        _varsSection.Children.Add(_varsFilter);
        _varsSection.Children.Add(_varsList);
        _varsFilter.TextChanged += (_, _) => { if (_lastValues is not null) ShowVariables(_lastValues, keepChanges: true); };
        ToolTip.SetTip(_varsFilter, "Double-click a variable to change it (paused), an array to see its elements");
        _registers.DoubleTapped += (_, _) => PickRegister();
        _memory.DoubleTapped += (_, _) => PickAddress();

        Child = new ScrollViewer
        {
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
            Content = new StackPanel
            {
                Margin = new Thickness(12, 10),
                Children =
                {
                    buttons, _status,
                    _callsSection,
                    _varsSection,
                    Heading("Registers"), _registers,
                    new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 6, 0, 0), Children = { _target, new TextBlock { Text = " = ", VerticalAlignment = VerticalAlignment.Center }, _value, set } },
                    _editError,
                    Heading("Disassembly"), _disassembly,
                    Heading("Memory"),
                    new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4), Children = { _back, _address, go } },
                    new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4), Children = { _find, find } },
                    _memorySays,
                    _memory,
                },
            },
        };
        ApplyTheme();
        ShowIdle();
    }

    private readonly List<TextBlock> _headings = [];
    private string _lastReason = "";
    private byte[]? _lastMemory;
    private uint _lastMemoryAddress;

    private static SelectableTextBlock Mono() => new()
    {
        FontSize = 12, TextWrapping = TextWrapping.NoWrap,
        Background = Brushes.Transparent,                   // (a click between letters is its too)
    };

    private TextBlock Heading(string text)
    {
        var h = new TextBlock { Text = text.ToUpperInvariant(), FontSize = 11, FontWeight = FontWeight.SemiBold, LetterSpacing = 0.6, Margin = new Thickness(0, 14, 0, 4) };
        _headings.Add(h);
        return h;
    }

    /// <summary>Takes the current theme's colours and font, and draws the last state again.</summary>
    public void ApplyTheme()
    {
        Background = Palette.Brush(Palette.Panel);
        BorderBrush = Palette.Brush(Palette.Border);
        foreach (var t in new[] { _registers, _disassembly, _memory })
        {
            t.FontFamily = Palette.Mono;
            t.Foreground = Normal;
        }
        _varsFilter.FontFamily = Palette.Mono;
        if (_lastValues is not null) ShowVariables(_lastValues, keepChanges: true);
        _address.FontFamily = Palette.Mono;
        _find.FontFamily = Palette.Mono;
        _memorySays.Foreground = Dim;
        _target.FontFamily = Palette.Mono;
        _value.FontFamily = Palette.Mono;
        _editError.Foreground = Changed;
        foreach (var h in _headings) h.Foreground = Dim;
        var previous = _previous;
        if (previous is not null)
        {
            _previous = null;
            ShowStopped(_lastReason, previous);
            _previous = previous;
        }
        else if (_status.Text?.StartsWith("Not running") == true) ShowIdle();
        else ShowRunning();
        if (_lastMemory is not null) ShowMemory(_lastMemoryAddress, _lastMemory);
    }

    public void ShowIdle()
    {
        _previous = null;
        _status.Text = "Not running. F5 runs the program; click left of a line number for a breakpoint.";
        _status.TextWrapping = TextWrapping.Wrap;
        _status.Foreground = Dim;
    }

    public void ShowRunning()
    {
        _callsSection.IsVisible = false;
        _status.Text = "Running";
        _status.Foreground = Palette.Brush(Palette.Ok);
    }

    public void ShowStopped(string reason, CpuState s)
    {
        _lastReason = reason;
        _status.Text = reason switch
        {
            "breakpoint" => "Stopped at a breakpoint",
            "step" => "Stepped",
            "frame" => $"At the end of frame {s.Frame}",
            "back" => "Stepped back",
            "backFrame" => $"Back at the end of frame {s.Frame}",
            "pause" => "Paused",
            "reset" => "Reset",
            "edit" => "Changed",
            "state" => "Back at the saved state",
            "watch" => "Stopped: the memory watched was written",
            "condition" => "Stopped by Stop When",
            "call" => "At the routine, called by its test",
            "returned" => "Back from the routine, at its test",
            _ => "Stopped",
        };
        _status.Foreground = Current;
        ShowRegisters(s);
        ShowDisassembly(s);
        _previous = s;
    }

    private void ShowRegisters(CpuState s)
    {
        var p = _previous;
        var inl = new InlineCollection();
        _shown.Clear();
        void Reg(string name, string value, bool changed, int pad = 0)
        {
            _shown[name] = value;
            inl.Add(new Run(name + " ") { Foreground = Dim });
            inl.Add(new Run(value) { Foreground = changed ? Changed : Normal });
            if (pad > 0) inl.Add(new Run(new string(' ', pad)));
        }

        for (var i = 0; i < 8; i++)
        {
            Reg($"D{i}", s.D[i].ToString("X8"), p is not null && p.D[i] != s.D[i], 3);
            Reg($"A{i}", s.A[i].ToString("X8"), p is not null && p.A[i] != s.A[i]);
            inl.Add(new LineBreak());
        }
        Reg("PC", s.Pc.ToString("X8"), false, 3);
        Reg("SR", s.Sr.ToString("X4"), p is not null && p.Sr != s.Sr, 1);
        inl.Add(new Run(Flags(s.Sr)) { Foreground = Dim });
        inl.Add(new LineBreak());
        Reg("US", s.Usp.ToString("X8"), p is not null && p.Usp != s.Usp, 3);
        Reg("SS", s.Isp.ToString("X8"), p is not null && p.Isp != s.Isp);
        inl.Add(new LineBreak());
        for (var i = 0; i < 8; i++)
        {
            Reg($"FP{i}", s.Fp[i].ToString("G10", CultureInfo.InvariantCulture), p is not null && !p.Fp[i].Equals(s.Fp[i]));
            inl.Add(new LineBreak());
        }
        Reg("FPCR", s.Fpcr.ToString("X4"), p is not null && p.Fpcr != s.Fpcr, 2);
        Reg("FPSR", s.Fpsr.ToString("X8"), p is not null && p.Fpsr != s.Fpsr);
        inl.Add(new LineBreak());
        inl.Add(new Run($"Frame {s.Frame}{(s.InFrame ? " (in the middle)" : "")}") { Foreground = Dim });
        _registers.Inlines = inl;
    }

    /// <summary>T S M, the interrupt mask and X N Z V C.</summary>
    private static string Flags(uint sr)
    {
        var sb = new StringBuilder();
        sb.Append((sr & 0x8000) != 0 ? 'T' : '-');
        sb.Append((sr & 0x2000) != 0 ? 'S' : '-');
        sb.Append($" I{(sr >> 8) & 7} ");
        const string names = "XNZVC";
        for (var i = 0; i < 5; i++)
            sb.Append((sr & (1u << (4 - i))) != 0 ? names[i] : '-');
        return sb.ToString();
    }

    private void ShowDisassembly(CpuState s)
    {
        var inl = new InlineCollection();
        var first = true;
        foreach (var l in s.Disassembly)
        {
            if (Map?.LabelAt(l.Address) is { } label)
            {
                inl.Add(new Run(label + ":") { Foreground = Label });
                inl.Add(new LineBreak());
            }
            var hex = l.Hex.Length > 12 ? l.Hex[..12] + "…" : l.Hex;
            inl.Add(new Run((first ? "▶ " : "  ") + l.Address.ToString("X8") + "  ") { Foreground = first ? Current : Dim });
            inl.Add(new Run(hex.PadRight(14)) { Foreground = Dim });
            inl.Add(new Run(l.Text) { Foreground = first ? Current : Normal });
            inl.Add(new LineBreak());
            first = false;
        }
        _disassembly.Inlines = inl;
    }

    /// <summary>The variables' values as the machine read them; those changed since the last are marked.</summary>
    public void ShowVariables(List<WatchValue> values, bool keepChanges = false)
    {
        if (!keepChanges)
        {
            _previousValues = _shownValues;
            _shownValues = values.ToDictionary(v => v.Name, v => v.Value, StringComparer.Ordinal);
        }
        _lastValues = values;
        var filter = (_varsFilter.Text ?? "").Trim();
        _varsList.Children.Clear();
        foreach (var v in values)
        {
            if (filter.Length > 0 && !v.Name.Contains(filter, StringComparison.OrdinalIgnoreCase)
                && !v.Value.Contains(filter, StringComparison.OrdinalIgnoreCase)) continue;
            var changed = _previousValues.TryGetValue(v.Name, out var old) && old != v.Value;
            var row = new TextBlock { FontFamily = Palette.Mono, FontSize = 12, TextWrapping = TextWrapping.NoWrap, Cursor = new Cursor(StandardCursorType.Hand) };
            row.Inlines = new InlineCollection
            {
                new Run(v.Name) { Foreground = Label },
                new Run(v.Sizes is null ? " = " : " ") { Foreground = Dim },
                new Run(v.Value) { Foreground = changed ? Changed : v.Sizes is null && v.Value == "not DIMmed yet" ? Dim : Normal },
            };
            var name = v.Name;
            row.DoubleTapped += (_, _) => PickVariable(name);
            ToolTip.SetTip(row, v.Sizes is not null ? "Double-click to see its elements"
                : v.Type == (int)Nova68.Basic.BType.Str ? "A text: shown, not changed here" : "Double-click to change it (paused)");
            _varsList.Children.Add(row);
        }
        if (_varsList.Children.Count == 0)
            _varsList.Children.Add(new TextBlock { Text = values.Count == 0 ? "No variables" : "None matches", Foreground = Dim, FontSize = 12 });
    }

    /// <summary>A variable's value as last read (its name in any case), or null: none such, or not running.</summary>
    public string? ValueOf(string name) =>
        _variables.FirstOrDefault(v => v.Name.Equals(name, StringComparison.OrdinalIgnoreCase)) is { } v
            ? _shownValues.GetValueOrDefault(v.Name) : null;

    /// <summary>A variable double-clicked: an array's elements shown, a number into the change row.</summary>
    private void PickVariable(string name)
    {
        if (_variables.FirstOrDefault(v => v.Name == name) is not { } variable) return;
        if (variable.Dims > 0)
        {
            ArrayRequested?.Invoke(variable);
            return;
        }
        _target.Text = name;
        _value.Text = _shownValues.GetValueOrDefault(name, "");
        _value.Focus();
        _value.SelectAll();
    }

    /// <summary>The writes that give a Basic number variable (or an array's element at <paramref name="at"/>) a new
    /// value typed as Basic writes numbers; an error instead for a text or something not a number.</summary>
    public static (List<DebugCommand>? Writes, string? Error) WritesFor(Nova68.Basic.BType type, uint at, string? typed)
    {
        var text = (typed ?? "").Trim();
        if (type == Nova68.Basic.BType.Str) return (null, "A text cannot be changed here: only whole and decimal numbers.");
        if (type == Nova68.Basic.BType.Int)
        {
            if (ParseNumber(text) is { } whole) return ([new DebugCommand("writeMemory", Address: at, Length: 4, Value: whole)], null);
            if (double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out var d) && d is >= int.MinValue and <= int.MaxValue)
                return ([new DebugCommand("writeMemory", Address: at, Length: 4, Value: unchecked((uint)(int)Math.Truncate(d)))], null);
            return (null, $"\"{text}\" is not a whole number.");
        }
        double value;
        if (double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out var f)) value = f;
        else if (ParseNumber(text) is { } n) value = text.StartsWith('-') ? (int)n : n;
        else return (null, $"\"{text}\" is not a number.");
        var bits = BitConverter.DoubleToUInt64Bits(value);
        return ([new DebugCommand("writeMemory", Address: at, Length: 4, Value: (uint)(bits >> 32)),
                 new DebugCommand("writeMemory", Address: at + 4, Length: 4, Value: (uint)bits)], null);
    }

    // ── Changing registers and memory ───────────────────────────────

    private void SetValue()
    {
        _editError.Text = "";
        if (_previous is null)
        {
            _editError.Text = "Pause the program first.";
            return;
        }
        var target = (_target.Text ?? "").Trim();
        // A Basic variable, by its name
        if (_variables.FirstOrDefault(v => v.Name.Equals(target, StringComparison.OrdinalIgnoreCase)) is { } variable)
        {
            if (variable.Dims > 0)
            {
                _editError.Text = $"{variable.Name} is an array: double-click it to change its elements.";
                return;
            }
            var (writes, error) = WritesFor(variable.Type, variable.Address, _value.Text);
            if (error is not null) _editError.Text = error;
            else foreach (var w in writes!) Edit?.Invoke(w);
            return;
        }
        if (ParseNumber(_value.Text) is not { } value)
        {
            _editError.Text = "The value is a number: $1F, %101, 42 or -1.";
            return;
        }
        if (MachineDebugger.RegisterOf(target) is not null)
        {
            Edit?.Invoke(new DebugCommand("setRegister", Register: target, Value: value));
            return;
        }
        var size = 4;
        var at = target;
        var dot = target.LastIndexOf('.');
        var suffix = dot > 0 ? target[(dot + 1)..].ToLowerInvariant() : "";
        if (suffix is "b" or "w" or "l")
        {
            size = suffix == "b" ? 1 : suffix == "w" ? 2 : 4;
            at = target[..dot];
        }
        if (Address(at) is not { } address)
        {
            _editError.Text = $"Not a register, an address or a symbol: {target}";
            return;
        }
        Edit?.Invoke(new DebugCommand("writeMemory", Address: address, Length: size, Value: value));
    }

    /// <summary>$hex, 0xhex, %binary or decimal, also negative.</summary>
    public static uint? ParseNumber(string? text)
    {
        var t = (text ?? "").Trim().Replace("_", "");
        var negative = t.StartsWith('-');
        if (negative) t = t[1..];
        uint v;
        if (t.StartsWith('$') && uint.TryParse(t[1..], NumberStyles.HexNumber, null, out v)) { }
        else if (t.StartsWith("0x", StringComparison.OrdinalIgnoreCase) && uint.TryParse(t[2..], NumberStyles.HexNumber, null, out v)) { }
        else if (t.StartsWith('%') && t.Length > 1 && t[1..].All(c => c is '0' or '1')) v = System.Convert.ToUInt32(t[1..], 2);
        else if (!uint.TryParse(t, NumberStyles.None, CultureInfo.InvariantCulture, out v)) return null;
        return negative ? unchecked(0u - v) : v;
    }

    /// <summary>Double-click on a register's name or value: it and its value go into the change row.</summary>
    private void PickRegister()
    {
        var sel = (_registers.SelectedText ?? "").Trim();
        if (sel.Length == 0) return;
        var name = _shown.ContainsKey(sel.ToUpperInvariant()) ? sel.ToUpperInvariant()
            : _shown.FirstOrDefault(p => p.Value.Equals(sel, StringComparison.OrdinalIgnoreCase)).Key;
        if (name is null || name.StartsWith("FP")) return;        // the FPU's registers cannot be changed here
        _target.Text = name switch { "US" => "USP", "SS" => "SSP", _ => name };
        _value.Text = "$" + _shown[name];
        _value.Focus();
        _value.SelectAll();
    }

    /// <summary>Double-click on a row's address in the memory view: the long there goes into the change row.</summary>
    private void PickAddress()
    {
        var sel = (_memory.SelectedText ?? "").Trim();
        if (sel.Length != 8 || !uint.TryParse(sel, NumberStyles.HexNumber, null, out var address)) return;
        _target.Text = $"${address:X8}.l";
        if (_lastMemory is { } mem && address >= _lastMemoryAddress && address + 4 <= _lastMemoryAddress + mem.Length)
        {
            var i = (int)(address - _lastMemoryAddress);
            _value.Text = $"${mem[i]:X2}{mem[i + 1]:X2}{mem[i + 2]:X2}{mem[i + 3]:X2}";
        }
        _value.Focus();
        _value.SelectAll();
    }

    private uint? Address(string text)
    {
        if (Map?.Symbol(text) is { } sym) return sym;
        if (text.StartsWith('$') && uint.TryParse(text[1..], NumberStyles.HexNumber, null, out var h)) return h;
        if (text.StartsWith("0x") && uint.TryParse(text[2..], NumberStyles.HexNumber, null, out h)) return h;
        if (uint.TryParse(text, out var d)) return d;
        return uint.TryParse(text, NumberStyles.HexNumber, null, out h) ? h : null;
    }

    private void ShowAddress()
    {
        var text = (_address.Text ?? "").Trim();
        if (AddressOf(text) is not { } address)
        {
            Say($"Unknown address, symbol or register: {text}");
            return;
        }
        Go(address, $"{text} is ${address:X8}");
    }

    /// <summary>An address typed: a number, a symbol or a register (as the CPU stands), with + or − a number after it.</summary>
    private uint? AddressOf(string text)
    {
        var plus = text.IndexOfAny(['+', '-'], 1);
        if (plus > 0)
        {
            if (AddressOf(text[..plus].Trim()) is not { } at || ParseNumber(text[(plus + 1)..].Trim()) is not { } offset) return null;
            return text[plus] == '+' ? at + offset : at - offset;
        }
        if (RegisterValue(text) is { } register) return register;
        if (Map?.Symbol(text) is { } sym) return sym;
        if (text.StartsWith('$') && uint.TryParse(text[1..], NumberStyles.HexNumber, null, out var h)) return h;
        if (text.StartsWith("0x") && uint.TryParse(text[2..], NumberStyles.HexNumber, null, out h)) return h;
        if (uint.TryParse(text, out var d)) return d;
        return uint.TryParse(text, NumberStyles.HexNumber, null, out h) ? h : null;
    }

    // A register's value as the CPU stood when it stopped (D0–D7, A0–A7, SP, PC, USP, SSP)
    private uint? RegisterValue(string name)
    {
        if (_previous is not { } s) return null;
        var n = name.Trim().ToUpperInvariant();
        if (n.Length == 2 && n[1] is >= '0' and <= '7') return n[0] switch { 'D' => s.D[n[1] - '0'], 'A' => s.A[n[1] - '0'], _ => null };
        return n switch { "SP" => s.A[7], "PC" => s.Pc, "USP" or "US" => s.Usp, "SSP" or "SS" => s.Isp, _ => null };
    }

    /// <summary>The memory from <paramref name="address"/> shown (the one shown before kept for ◀), saying why.</summary>
    public void Go(uint address, string? says = null)
    {
        if (address != MemoryAddress)
        {
            _history.Push(MemoryAddress);
            _back.IsEnabled = true;
        }
        MemoryAddress = address;
        _address.Text = $"${address:X8}";
        if (says is not null) Say(says);
        MemoryRequested?.Invoke(MemoryAddress);
    }

    private void Back()
    {
        if (_history.Count == 0) return;
        MemoryAddress = _history.Pop();
        _back.IsEnabled = _history.Count > 0;
        _address.Text = $"${MemoryAddress:X8}";
        Say(null);
        MemoryRequested?.Invoke(MemoryAddress);
    }

    private void Say(string? text)
    {
        _memorySays.Text = text ?? "";
        _memorySays.IsVisible = text is not null;
    }

    // ── Finding ─────────────────────────────────────────────────────

    private void Find()
    {
        var text = _find.Text ?? "";
        var (bytes, error) = FindPattern(text);
        if (bytes is null)
        {
            Say(error);
            return;
        }
        // The same again: from after the last found; else from the memory shown
        var from = text == _lastFind && _found is { } last ? last.At + 1 : MemoryAddress;
        _lastFind = text;
        _found = (from, bytes.Length);
        FindRequested?.Invoke(bytes, from);
    }

    /// <summary>The find's answer: the bytes at <paramref name="at"/> (<paramref name="where"/>, said), or nowhere.</summary>
    public void ShowFound(uint? at, string where)
    {
        if (at is not { } a || _found is not { } f)
        {
            _found = null;
            Say($"Not found in the memory: {_lastFind}");
            return;
        }
        var wrapped = a < f.At;
        _found = (a, f.Length);
        Go(a & ~15u, $"Found at {where}{(wrapped ? ", from the start again" : "")}. Find again: the next.");
    }

    /// <summary>What a find looks for: text ("in quotes" for spaces at its ends), bytes in hex ($4E75, 4E 75 00, 0x4E),
    /// or a number of a size (1000.l, −1.w, $FF.b) → its bytes, or null and why not.</summary>
    public static (byte[]? Bytes, string? Error) FindPattern(string text)
    {
        var t = text.Trim();
        if (t.Length == 0) return (null, "Type what to find: text, $4E75 or 1000.l");
        if (t.Length >= 2 && t[0] == '"' && t[^1] == '"') return Latin1(t[1..^1]);
        // A number of a size
        if (t.Length > 2 && t[^2] == '.' && char.ToLowerInvariant(t[^1]) is 'b' or 'w' or 'l' && ParseNumber(t[..^2]) is { } number)
        {
            var size = char.ToLowerInvariant(t[^1]) switch { 'b' => 1, 'w' => 2, _ => 4 };
            if (size < 4 && number > (1u << (size * 8)) - 1 && number < unchecked(0u - (1u << (size * 8 - 1)))) return (null, $"{t[..^2]} does not fit in .{t[^1]}");
            return ([.. Enumerable.Range(0, size).Select(i => (byte)(number >> ((size - 1 - i) * 8)))], null);
        }
        // Hex: with $ or 0x, or pairs of digits apart ("4E 75")
        var parts = t.Split([' ', ','], StringSplitOptions.RemoveEmptyEntries);
        bool Hex(string s) => s.Length > 0 && s.All(char.IsAsciiHexDigit);
        string Digits(string s) => s.StartsWith('$') ? s[1..] : s.StartsWith("0x", StringComparison.OrdinalIgnoreCase) ? s[2..] : s;
        var marked = parts.All(p => (p.StartsWith('$') || p.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) && Hex(Digits(p)));
        var pairs = parts.Length > 1 && parts.All(p => p.Length == 2 && Hex(p));
        if (marked || pairs)
        {
            var bytes = new List<byte>();
            foreach (var p in parts)
            {
                var digits = Digits(p);
                if (digits.Length % 2 == 1) digits = "0" + digits;
                bytes.AddRange(Convert.FromHexString(digits));
            }
            return bytes.Count > 256 ? (null, "At most 256 bytes are found") : ([.. bytes], null);
        }
        return Latin1(t);

        static (byte[]?, string?) Latin1(string s)
        {
            if (s.Length == 0) return (null, "Type the text to find between the quotes");
            if (s.Length > 256) return (null, "At most 256 letters are found");
            return s.Any(c => c > 255) ? (null, "Only letters of Latin-1 (as the machine's font has them)") : ([.. s.Select(c => (byte)c)], null);
        }
    }

    // ── Pointers followed ───────────────────────────────────────────

    private static readonly double CharWidth = new FormattedText("0", CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
        new Typeface(Palette.Mono), 12, null).Width;

    // The line and column of a point in one of the monospaced blocks (its lines evenly apart: its height shared)
    private static (int Line, int Column)? Place(SelectableTextBlock block, Point p)
    {
        var count = block.TextLayout.TextLines.Count;
        var height = (block.Bounds.Height - block.Padding.Top - block.Padding.Bottom) / Math.Max(1, count);
        if (height <= 0) return null;
        var line = (int)Math.Floor((p.Y - block.Padding.Top) / height);
        return line >= 0 && line < count ? (line, (int)Math.Floor((p.X - block.Padding.Left) / CharWidth)) : null;
    }

    private bool _menuOpened;                               // (its own menu, not the text's Copy)

    private static bool Following(PointerPressedEventArgs e, Visual on) =>
        e.KeyModifiers.HasFlag(OperatingSystem.IsMacOS() ? KeyModifiers.Meta : KeyModifiers.Control)
        && e.GetCurrentPoint(on).Properties.IsLeftButtonPressed;

    /// <summary>The register at a place in the registers (as they are laid out: D and A beside each other, then PC,
    /// US and SS): its name and value; null on none, or the SR, the FPU's.</summary>
    private (string Name, uint Value)? RegisterAt(int line, int column)
    {
        if (_previous is not { } s) return null;
        var second = column >= 14;
        return line switch
        {
            < 8 => second ? ($"A{line}", s.A[line]) : ($"D{line}", s.D[line]),
            8 when !second => ("PC", s.Pc),
            9 => second ? ("SSP", s.Isp) : ("USP", s.Usp),
            _ => null,
        };
    }

    private void RegisterPressed(PointerPressedEventArgs e)
    {
        var right = e.GetCurrentPoint(_registers).Properties.IsRightButtonPressed;
        if (!right && !Following(e, _registers)) return;
        if (Place(_registers, e.GetPosition(_registers)) is not { } place || RegisterAt(place.Line, place.Column) is not { } r) return;
        e.Handled = true;
        if (!right)
        {
            Go(r.Value, $"{r.Name} points at ${r.Value:X8}");
            return;
        }
        var menu = new ContextMenu();
        menu.Items.Add(MenuItem($"Show the Memory at {r.Name} (${r.Value:X8})", () => Go(r.Value, $"{r.Name} points at ${r.Value:X8}")));
        if (Map?.LineAt(r.Value) is not null)
            menu.Items.Add(MenuItem($"Show the Code at {r.Name}", () => CodeRequested?.Invoke(r.Value)));
        menu.Items.Add(MenuItem($"Change {r.Name}…", () =>
        {
            _target.Text = r.Name;
            _value.Text = $"${r.Value:X8}";
            _value.Focus();
            _value.SelectAll();
        }));
        _menuOpened = true;
        menu.Open(_registers);
    }

    /// <summary>The byte at a place in the memory view (its hex or its letter): its address, or null.</summary>
    private uint? ByteAt(int line, int column)
    {
        if (_lastMemory is null) return null;
        int k;
        if (column is >= 10 and < 50)
        {
            var c = column - 10;
            k = c / 5 * 2 + (c % 5 >= 2 ? 1 : 0);
        }
        else if (column is >= 51 and < 67) k = column - 51;
        else return null;
        var at = (uint)(line * 16 + k);
        return at < _lastMemory.Length ? _lastMemoryAddress + at : null;
    }

    // The long from an address in the memory shown, or null if it is not all shown
    private uint? LongAt(uint address)
    {
        if (_lastMemory is not { } m || address < _lastMemoryAddress || address + 4 > _lastMemoryAddress + m.Length) return null;
        var i = (int)(address - _lastMemoryAddress);
        return (uint)(m[i] << 24 | m[i + 1] << 16 | m[i + 2] << 8 | m[i + 3]);
    }

    private void MemoryPressed(PointerPressedEventArgs e)
    {
        var right = e.GetCurrentPoint(_memory).Properties.IsRightButtonPressed;
        if (!right && !Following(e, _memory)) return;
        if (Place(_memory, e.GetPosition(_memory)) is not { } place || ByteAt(place.Line, place.Column) is not { } at) return;
        e.Handled = true;
        var pointer = LongAt(at);
        if (!right)
        {
            if (pointer is { } p) Go(p, $"The long at ${at:X8} points at ${p:X8}");
            return;
        }
        var menu = new ContextMenu();
        if (pointer is { } to)
        {
            menu.Items.Add(MenuItem($"Follow the Long at ${at:X8}: ${to:X8}", () => Go(to, $"The long at ${at:X8} points at ${to:X8}")));
            if (Map?.LineAt(to) is not null) menu.Items.Add(MenuItem($"Show the Code at ${to:X8}", () => CodeRequested?.Invoke(to)));
        }
        menu.Items.Add(MenuItem($"Change the Long at ${at:X8}…", () =>
        {
            _target.Text = $"${at:X8}.l";
            _value.Text = pointer is { } v ? $"${v:X8}" : "";
            _value.Focus();
            _value.SelectAll();
        }));
        menu.Items.Add(MenuItem($"Find Where ${at:X8} Is Kept", () =>
        {
            _find.Text = $"${at:X8}";
            Find();
        }));
        _menuOpened = true;
        menu.Open(_memory);
    }

    private static MenuItem MenuItem(string header, Action act)
    {
        var item = new MenuItem { Header = header };
        item.Click += (_, _) => act();
        return item;
    }

    public void ShowMemory(uint address, byte[] data)
    {
        _lastMemory = data;
        _lastMemoryAddress = address;
        var sb = new StringBuilder();
        for (var row = 0; row < data.Length; row += 16)
        {
            sb.Append((address + (uint)row).ToString("X8")).Append("  ");
            for (var i = 0; i < 16; i++)
            {
                sb.Append(row + i < data.Length ? data[row + i].ToString("X2") : "  ");
                if (i % 2 == 1) sb.Append(' ');
            }
            sb.Append(' ');
            for (var i = 0; i < 16 && row + i < data.Length; i++)
            {
                var b = data[row + i];
                sb.Append(b is >= 32 and < 127 ? (char)b : '.');
            }
            sb.Append('\n');
        }
        _memory.Text = sb.ToString().TrimEnd();
        if (_found is { } f && f.At >= address && f.At < address + (uint)data.Length)
        {
            // The bytes found, marked in their row (their hex)
            var i = (int)(f.At - address);
            int row = i / 16, first = i % 16, last = Math.Min(15, first + f.Length - 1);
            var rowStart = row * 68;
            _memory.SelectionStart = rowStart + 10 + first * 2 + first / 2;
            _memory.SelectionEnd = rowStart + 10 + last * 2 + last / 2 + 2;
        }
    }
}
