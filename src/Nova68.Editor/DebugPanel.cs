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
    private CpuState? _previous;

    /// <summary>A button was pressed: continue, pause, step, stepOver, stepFrame, reset or stop.</summary>
    public event Action<string>? Command;

    /// <summary>The memory view wants 256 bytes from this address.</summary>
    public event Action<uint>? MemoryRequested;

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
                     ("Reset", "reset", "Reset the machine"), ("■", "stop", "Stop the machine (Shift+F5)"),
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

        Child = new ScrollViewer
        {
            HorizontalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto,
            Content = new StackPanel
            {
                Margin = new Thickness(10, 8),
                Children =
                {
                    buttons, _status,
                    Heading("Registers"), _registers,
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
        _address.FontFamily = Palette.Mono;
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
            "pause" => "Paused",
            "reset" => "Reset",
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
        void Reg(string name, string value, bool changed, int pad = 0)
        {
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
