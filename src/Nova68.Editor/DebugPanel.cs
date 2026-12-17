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
    private readonly TextBox _address = new() { FontSize = 12, Width = 170, Text = "$00100000" };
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

        var buttons = new WrapPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };
        foreach (var (text, cmd, tip) in new[]
                 {
                     ("▶", "continue", "Continue (F5)"), ("❚❚", "pause", "Pause (F6)"), ("Step", "step", "Step one instruction (F11)"),
                     ("Over", "stepOver", "Step over a call or loop (F10)"), ("Frame", "stepFrame", "Run to the end of the frame (F8)"),
                     ("Back", "stepBack", "Back one instruction: the machine as it was before it ran (Shift+F11)"),
                     ("Frame back", "stepBackFrame", "Back to the start of the frame, or to the start of the one before (Shift+F8)"),
                     ("Reset", "reset", "Reset the machine"), ("■", "stop", "Stop the machine (Shift+F5)"),
                     ("Save state", "saveState", "Keep the whole machine as it is now, to go back to (F5 in the machine's window)"),
                     ("Load state", "loadState", "Go back to the saved state: the CPU, the memory, the chips and the sound as they were (F9 in the machine's window)"),
                 })
        {
            var b = new Button { Content = text, Margin = new Thickness(0, 0, 4, 4), Padding = new Thickness(8, 3), FontSize = 12 };
            ToolTip.SetTip(b, tip);
            b.Click += (_, _) => Command?.Invoke(cmd);
            buttons.Children.Add(b);
        }

        var go = new Button { Content = "Show", Padding = new Thickness(8, 3), FontSize = 12, Margin = new Thickness(4, 0, 0, 0) };
        go.Click += (_, _) => ShowAddress();
        _address.KeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter) return;
            ShowAddress();
            e.Handled = true;
        };
        ToolTip.SetTip(_address, "An address ($1000, 4096) or a symbol");

        // Changing a register or memory: what (D0, PC, $FF010000.w, a symbol) and the value
        var set = new Button { Content = "Set", Padding = new Thickness(8, 3), FontSize = 12, Margin = new Thickness(4, 0, 0, 0) };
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
                Margin = new Thickness(10, 8),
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
                    new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 4), Children = { _address, go } },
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
    };

    private TextBlock Heading(string text)
    {
        var h = new TextBlock { Text = text, FontSize = 11, Margin = new Thickness(0, 10, 0, 3) };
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
        uint? address = null;
        if (Map?.Symbol(text) is { } sym) address = sym;
        else if (text.StartsWith('$') && uint.TryParse(text[1..], NumberStyles.HexNumber, null, out var h)) address = h;
        else if (text.StartsWith("0x") && uint.TryParse(text[2..], NumberStyles.HexNumber, null, out h)) address = h;
        else if (uint.TryParse(text, out var d)) address = d;
        else if (uint.TryParse(text, NumberStyles.HexNumber, null, out h)) address = h;
        if (address is null)
        {
            _memory.Text = $"Unknown address or symbol: {text}";
            return;
        }
        MemoryAddress = address.Value;
        MemoryRequested?.Invoke(MemoryAddress);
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
    }
}
