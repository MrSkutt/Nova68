using System.Net;
using System.Net.Sockets;
using System.Text;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Avalonia.Threading;
using AvaloniaEdit.Document;
using AvaloniaEdit.Editing;
using AvaloniaEdit.Rendering;
using Nova68.Assembler;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>
/// The editor's end of the debugger connection. It listens on a local port, the machine
/// process connects with --debug, and events arrive on the UI thread.
/// </summary>
public sealed class DebugSession : IDisposable
{
    private readonly TcpListener _listener = new(IPAddress.Loopback, 0);
    private TcpClient? _client;
    private StreamWriter? _writer;
    private readonly Lock _lock = new();
    private bool _disposed;

    public event Action<DebugEvent>? Received;

    public string Endpoint => $"127.0.0.1:{((IPEndPoint)_listener.LocalEndpoint).Port}";
    public bool Connected => _writer is not null;

    public DebugSession()
    {
        _listener.Start(1);
        _ = Accept();
    }

    private async Task Accept()
    {
        try
        {
            var client = await _listener.AcceptTcpClientAsync();
            client.NoDelay = true;
            _client = client;
            var stream = client.GetStream();
            lock (_lock)
                _writer = new StreamWriter(stream, new UTF8Encoding(false)) { AutoFlush = true, NewLine = "\n" };
            var reader = new StreamReader(stream, Encoding.UTF8);
            new Thread(() =>
            {
                try
                {
                    while (reader.ReadLine() is { } line)
                    {
                        if (DebugJson.Read<DebugEvent>(line) is { } e)
                            Dispatcher.UIThread.Post(() => { if (!_disposed) Received?.Invoke(e); });
                    }
                }
                catch (Exception e) when (e is IOException or ObjectDisposedException or System.Text.Json.JsonException)
                {
                }
            }) { IsBackground = true, Name = "Debugger" }.Start();
        }
        catch (Exception e) when (e is SocketException or ObjectDisposedException)
        {
        }
    }

    public void Send(DebugCommand command)
    {
        lock (_lock)
        {
            if (_writer is null) return;
            try
            {
                _writer.WriteLine(DebugJson.Write(command));
            }
            catch (Exception e) when (e is IOException or ObjectDisposedException)
            {
                _writer = null;
            }
        }
    }

    public void Dispose()
    {
        _disposed = true;
        _listener.Stop();
        _client?.Dispose();
    }
}

/// <summary>Maps between source lines and program addresses, from the last successful build.</summary>
public sealed class ProgramMap
{
    /// <summary>Where the ROM loads a program; the text section starts here.</summary>
    public const uint LoadAddress = 0x0010_0000;

    /// <summary>Where this program's text starts: <see cref="LoadAddress"/>, or where NovaOS loaded an app.</summary>
    public uint Base { get; }

    private readonly Dictionary<uint, LineAddress> _byAddress = [];
    private readonly Dictionary<string, SortedDictionary<int, uint>> _byLine = new(StringComparer.Ordinal);
    private readonly Dictionary<uint, string> _labels = [];
    private readonly uint[] _routines;   // the global labels in the code, in order

    public AssemblyResult Result { get; }

    public ProgramMap(AssemblyResult result, uint baseAddress = LoadAddress)
    {
        Result = result;
        Base = baseAddress;
        foreach (var l in result.Lines)
        {
            if (l.Address >= result.TextSize) continue; // code only
            var address = Base + (uint)l.Address;
            _byAddress.TryAdd(address, l);
            if (!_byLine.TryGetValue(l.File, out var lines)) _byLine[l.File] = lines = [];
            lines.TryAdd(l.Line, address);
        }
        foreach (var name in result.Labels)
        {
            var address = Base + (uint)result.Symbols[name];
            // Prefer the global label over a local one at the same address
            if (!_labels.TryGetValue(address, out var old) || old.Contains('.') && !name.Contains('.'))
                _labels[address] = name;
        }
        _routines = result.Labels.Where(n => !n.Contains('.') && result.Symbols[n] < result.TextSize)
            .Select(n => Base + (uint)result.Symbols[n]).Distinct().Order().ToArray();
    }

    /// <summary>The routine an address is in: the global label at or before it, or null before the first.</summary>
    public uint? RoutineAt(uint address)
    {
        var i = Array.BinarySearch(_routines, address);
        if (i < 0) i = ~i - 1;
        return i >= 0 ? _routines[i] : null;
    }

    public LineAddress? LineAt(uint address) => _byAddress.TryGetValue(address, out var l) ? l : null;

    /// <summary>The address of the first instruction on this line, or on the next line with code.</summary>
    public uint? AddressOf(string file, int line)
    {
        if (!_byLine.TryGetValue(file, out var lines)) return null;
        foreach (var (n, address) in lines)
            if (n >= line) return address;
        return null;
    }

    public string? LabelAt(uint address) => _labels.GetValueOrDefault(address);

    /// <summary>A symbol's address or value: labels are relocated to where the program is loaded.</summary>
    public uint? Symbol(string name) =>
        Result.Symbols.TryGetValue(name, out var v) ? (uint)(Result.Labels.Contains(name) ? Base + v : v) : null;
}

/// <summary>A breakpoint: its line (kept as the text is edited), and when it stops: only when <see cref="When"/> holds
/// (a <see cref="Nova68.Host.BreakCondition"/> as typed; null always), from the <see cref="From"/>th time it does on.</summary>
public sealed class Breakpoint(TextAnchor anchor)
{
    public TextAnchor Anchor { get; } = anchor;
    public string? When { get; set; }
    public int From { get; set; } = 1;
    public bool Conditional => When is not null || From > 1;

    /// <summary>What it waits for, in words ("when d0 = 5, from the 3rd time"), or null: it always stops.</summary>
    public string? Says => !Conditional ? null
        : string.Join(", ", new[] { When is { } w ? $"when {w}" : null, From > 1 ? $"from the {Ordinal(From)} time" : null }.OfType<string>());

    public static string Ordinal(int n) => n + (n % 100 is 11 or 12 or 13 ? "th" : (n % 10) switch { 1 => "st", 2 => "nd", 3 => "rd", _ => "th" });
}

/// <summary>The breakpoints of a document, kept on their lines while the text is edited.</summary>
public sealed class Breakpoints(TextDocument document)
{
    private readonly List<Breakpoint> _list = [];

    public event Action? Changed;

    public IEnumerable<int> Lines => All.Select(b => b.Anchor.Line).Distinct().Order();

    /// <summary>Those whose line is still there.</summary>
    public IEnumerable<Breakpoint> All => _list.Where(b => !b.Anchor.IsDeleted);

    public bool Has(int line) => At(line) is not null;

    public Breakpoint? At(int line) => All.FirstOrDefault(b => b.Anchor.Line == line);

    public void Toggle(int line)
    {
        _list.RemoveAll(b => b.Anchor.IsDeleted);
        if (At(line) is { } there) _list.Remove(there);
        else Add(line);
        Changed?.Invoke();
    }

    /// <summary>The line's breakpoint (made if it has none) stops only when <paramref name="when"/> holds (null:
    /// always), from the <paramref name="from"/>th time on.</summary>
    public void Set(int line, string? when, int from)
    {
        var b = At(line) ?? Add(line);
        b.When = string.IsNullOrWhiteSpace(when) ? null : when.Trim();
        b.From = Math.Max(1, from);
        Changed?.Invoke();
    }

    private Breakpoint Add(int line)
    {
        var anchor = document.CreateAnchor(document.GetLineByNumber(line).Offset);
        anchor.MovementType = AnchorMovementType.BeforeInsertion;
        var b = new Breakpoint(anchor);
        _list.Add(b);
        return b;
    }
}

/// <summary>The margin left of the line numbers: red dots for breakpoints (orange with a ? for one with a condition),
/// an arrow where the CPU stands. A click toggles one; the right button (or Ctrl+click) has a menu: a condition, or
/// none, or away.</summary>
public sealed class BreakpointMargin : AbstractMargin
{
    private readonly Breakpoints _breakpoints;
    private static readonly IBrush Dot = Palette.Brush(Color.Parse("#E5484D"));
    private static readonly IBrush Conditional = Palette.Brush(Color.Parse("#F0883E"));
    private static readonly IBrush Arrow = Palette.Brush(Color.Parse("#FFD866"));

    public int? ExecutionLine { get; set; }

    /// <summary>A line's condition to be asked for (the menu's Stop Only When…).</summary>
    public event Action<int>? ConditionAsked;

    public BreakpointMargin(Breakpoints breakpoints)
    {
        _breakpoints = breakpoints;
        _breakpoints.Changed += InvalidateVisual;
        Cursor = new Cursor(StandardCursorType.Hand);
    }

    protected override Size MeasureOverride(Size availableSize) => new(16, 0);

    protected override void OnTextViewChanged(TextView? oldTextView, TextView? newTextView)
    {
        if (oldTextView is not null) oldTextView.VisualLinesChanged -= OnLinesChanged;
        base.OnTextViewChanged(oldTextView, newTextView);
        if (newTextView is not null) newTextView.VisualLinesChanged += OnLinesChanged;
    }

    private void OnLinesChanged(object? sender, EventArgs e) => InvalidateVisual();

    public override void Render(DrawingContext dc)
    {
        dc.FillRectangle(Brushes.Transparent, new Rect(Bounds.Size)); // so the whole margin takes clicks
        if (TextView is not { VisualLinesValid: true } view) return;
        foreach (var v in view.VisualLines)
        {
            var n = v.FirstDocumentLine.LineNumber;
            var y = v.VisualTop - view.VerticalOffset + v.Height / 2;
            if (_breakpoints.At(n) is { } b)
            {
                dc.DrawEllipse(b.Conditional ? Conditional : Dot, null, new Point(8, y), 5, 5);
                if (b.Conditional)
                {
                    var q = new FormattedText("?", System.Globalization.CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
                        new Typeface(FontFamily.Default, FontStyle.Normal, FontWeight.Bold), 9, Brushes.White);
                    dc.DrawText(q, new Point(8 - q.Width / 2, y - q.Height / 2));
                }
            }
            if (ExecutionLine == n)
            {
                var g = new StreamGeometry();
                using (var c = g.Open())
                {
                    c.BeginFigure(new Point(3, y - 5), true);
                    c.LineTo(new Point(13, y));
                    c.LineTo(new Point(3, y + 5));
                    c.EndFigure(true);
                }
                dc.DrawGeometry(Arrow, null, g);
            }
        }
    }

    // The line under a point of the margin
    private int? LineAt(PointerEventArgs e)
    {
        if (TextView is not { VisualLinesValid: true } view) return null;
        var y = e.GetPosition(view).Y + view.VerticalOffset;
        return view.GetVisualLineFromVisualTop(y)?.FirstDocumentLine.LineNumber;
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        if (LineAt(e) is not { } line) return;
        var point = e.GetCurrentPoint(this).Properties;
        if (point.IsRightButtonPressed || (OperatingSystem.IsMacOS() && e.KeyModifiers.HasFlag(KeyModifiers.Control)))
            Menu(line);
        else
            _breakpoints.Toggle(line);
        e.Handled = true;
    }

    // Its menu: a breakpoint added, made to stop only when something holds, made to stop always, taken away
    private void Menu(int line)
    {
        var b = _breakpoints.At(line);
        MenuItem Item(string header, Action act)
        {
            var item = new MenuItem { Header = header };
            item.Click += (_, _) => act();
            return item;
        }
        var menu = new ContextMenu();
        if (b is null)
        {
            menu.Items.Add(Item("Add a Breakpoint", () => _breakpoints.Toggle(line)));
            menu.Items.Add(Item("Add a Breakpoint That Stops Only When…", () => ConditionAsked?.Invoke(line)));
        }
        else
        {
            menu.Items.Add(Item(b.Conditional ? "Change When It Stops…" : "Stop Only When…", () => ConditionAsked?.Invoke(line)));
            if (b.Conditional) menu.Items.Add(Item("Stop Every Time", () => _breakpoints.Set(line, null, 1)));
            menu.Items.Add(new Separator());
            menu.Items.Add(Item("Remove the Breakpoint", () => _breakpoints.Toggle(line)));
        }
        menu.Open(this);
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        var says = LineAt(e) is { } line && _breakpoints.At(line) is { } b
            ? b.Says is { } s ? $"Stops {s}. The right button changes it." : "Stops every time. The right button: only when something holds."
            : null;
        if (!Equals(ToolTip.GetTip(this), says)) ToolTip.SetTip(this, says);
    }
}

/// <summary>A yellow background on the line where the CPU stands.</summary>
public sealed class ExecutionMarker : IBackgroundRenderer
{
    private static IBrush Fill => Palette.Brush(Color.FromArgb(70, 0xFF, 0xD8, 0x66));

    public int? Line { get; set; }
    public KnownLayer Layer => KnownLayer.Background;

    public void Draw(TextView textView, DrawingContext dc)
    {
        if (Line is not { } n || !textView.VisualLinesValid) return;
        foreach (var v in textView.VisualLines)
        {
            if (v.FirstDocumentLine.LineNumber != n) continue;
            dc.FillRectangle(Fill, new Rect(0, v.VisualTop - textView.VerticalOffset, textView.Bounds.Width, v.Height));
        }
    }
}
