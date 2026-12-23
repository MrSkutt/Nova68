using AvaloniaEdit.Document;
using Nova68.Assembler;

namespace Nova68.Editor;

// The machine running, followed: stopped and stepped, its memory, calls and variables, the profiler.
public sealed partial class MainWindow
{
    // ── Debugging ────────────────────────────────────────────────────

    private void RunOrContinue()
    {
        if (_session is { Connected: true } && _paused && _machine.IsRunning) DebugCommand("continue");
        else _ = Build(run: true);
    }

    private void DebugCommand(string cmd)
    {
        switch (cmd)
        {
            case "stop":
                StopMachine();
                return;
            case "continue" when _session is null || !_machine.IsRunning:
                _ = Build(run: true);
                return;
        }
        _session?.Send(new Nova68.Host.DebugCommand(cmd));
    }

    private void OnDebugEvent(Nova68.Host.DebugEvent e)
    {
        if (CallTest(e)) return;                        // (Debug the Test: where the routine is called)
        switch (e.Event)
        {
            case "stopped" when e.Reason == "loaded":
                // NovaOS loaded an app: ours, the lines and breakpoints move to where it is
                if (_appName is not null && e.Data is { } loaded && _map is not null
                    && System.IO.Path.GetFileName(loaded).Equals(_appName, StringComparison.OrdinalIgnoreCase))
                {
                    _map = new ProgramMap(_map.Result, e.Address);
                    _debug.Map = _map;
                    _debug.Variables = Relocated(_map.Base);
                    foreach (var w in _arrayWindows) w.Variable = Relocate(w.Variable, _map.Base);
                    AddMessage($"{_appName} is at ${e.Address:X8}.", Msg.Dim);
                    SendBreakpoints();
                    SendStopWhen();
                }
                _session?.Send(new Nova68.Host.DebugCommand("continue"));
                break;
            case "stopped" when e.Reason == "start":
                // The machine waits for its breakpoints before the program runs (an app's: when NovaOS
                // has loaded it)
                if (_appName is null)
                {
                    SendBreakpoints();
                    if (_stopWhen is not null) SendStopWhen();
                }
                else _session?.Send(new Nova68.Host.DebugCommand("breakpoints", []));
                if (_profiler is not null && _map is not null)
                {
                    _profiler.Restart(_map);
                    StartProfiling();
                }
                _session?.Send(new Nova68.Host.DebugCommand("continue"));
                break;
            case "stopped" when e.Reason == "condition" && e.State is { } heldState:
            {
                // Stop When's condition came to hold: the line that made it marked, said in the messages
                _paused = true;
                _debug.ShowStopped("condition", heldState);
                ShowExecution(e.Address);
                var by = _map?.LineAt(e.Address) is { } l ? $"line {l.Line} of {System.IO.Path.GetFileName(l.File)} (${e.Address:X8})"
                    : $"${e.Address:X8} (not the program's: the ROM's, or another's)";
                var item = AddMessage($"{_stopWhen ?? e.Data}: made so by {by}; stopped after it. F5 goes on.", Msg.Error);
                if (_map?.LineAt(e.Address) is { } at) item.Tag = new Diagnostic(at.File, at.Line, "watch");
                _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _debug.MemoryAddress, Length: 256));
                AfterStop();
                RequestVariables(withArrays: true);
                foreach (var w in _arrayWindows) w.PausedChanged();
                UpdateState();
                break;
            }
            case "stopWhen":
                if (e.Reason is "none") AddMessage("Stop When: never.", Msg.Dim);
                else if (e.Reason is "set" or "holds")
                    AddMessage($"Stop When {_stopWhen}{(_stopWhenEverywhere ? ", in the ROM's routines too" : "")}: it stops right after the instruction that makes it so."
                        + (e.Reason == "holds" ? " It is so already: it stops the next time it becomes so." : ""), Msg.Dim);
                else AddMessage($"Stop When {_stopWhen}: {e.Reason?["error: ".Length..]}.", Msg.Error);
                break;
            case "stopped" when e.Reason == "watch" && e.State is { } watched && e.Data is { } what:
            {
                // the memory watched written: the line that wrote it marked, said in the messages
                _paused = true;
                var parts = what.Split(' ');
                var writer = Convert.ToUInt32(parts[0], 16);
                var size = int.Parse(parts[1]);
                var value = Convert.ToUInt32(parts[2], 16) & (size == 4 ? 0xFFFFFFFF : (1u << (size * 8)) - 1);
                _debug.ShowStopped("watch", watched);
                ShowExecution(writer);
                var by = _map?.LineAt(writer) is { } l ? $"line {l.Line} of {System.IO.Path.GetFileName(l.File)}" : $"${writer:X8} (not the program's: the ROM's, or another's)";
                var item = AddMessage($"{Describe(e.Address)} written: ${value.ToString(size == 1 ? "X2" : size == 2 ? "X4" : "X8")} ({size} byte{(size == 1 ? "" : "s")}) by {by}; stopped after it. F5 goes on.", Msg.Error);
                if (_map?.LineAt(writer) is { } at) item.Tag = new Diagnostic(at.File, at.Line, "watch");
                AfterStop();
                UpdateState();
                break;
            }
            case "stopped" when e.State is { } state:
                _paused = true;
                if (e.Reason == "breakpoint" && e.Data is { } held && _map?.LineAt(state.Pc) is { } stopAt
                    && _docs.FirstOrDefault(d => d.Path == stopAt.File)?.Breakpoints.At(stopAt.Line) is { Says: { } says })
                    AddMessage($"Stopped at line {stopAt.Line} of {System.IO.Path.GetFileName(stopAt.File)}, {says}: it has held {held} time{(held == "1" ? "" : "s")}.", Msg.Dim);
                _debug.ShowStopped(e.Reason ?? "", state);
                ShowExecution(state.Pc);
                _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _debug.MemoryAddress, Length: 256));
                AfterStop();
                RequestVariables(withArrays: true);
                foreach (var w in _arrayWindows) w.PausedChanged();
                TestStopped(e.Reason ?? "", state);
                UpdateState();
                break;
            case "notBack":
                AddMessage($"Not back: {e.Reason}.", Msg.Error);
                break;
            case "reloadFailed":
                // (not on the drive NovaOS runs with: the machine started again with it)
                AddMessage($"Not opened again in the machine as it runs ({e.Reason}): it starts again with it.", Msg.Dim);
                if (_lastRun is { } last) StartProgram(last.Result, last.Source);
                break;
            case "running":
                _paused = false;
                foreach (var w in _arrayWindows) w.PausedChanged();
                _debug.ShowRunning();
                ShowExecution(null);
                UpdateState();
                break;
            case "video" when e.Video is not null:
                _videoWindow?.Show(e.Video);
                break;
            case "variables" when e.Data is not null:
                if (Nova68.Host.DebugJson.Read<List<Nova68.Host.WatchValue>>(e.Data) is { } values) _debug.ShowVariables(values);
                break;
            case "array":
                if (_arrayWindows.FirstOrDefault(w => w.Variable.Name == e.Reason) is { } shown)
                    shown.Show(e.Data is null ? null : Nova68.Host.DebugJson.Read<Nova68.Host.WatchArray>(e.Data));
                break;
            case "memory" when e.Data is not null:
                if (e.Address == _snapshotAt) _snapshot = Convert.FromHexString(e.Data);   // (the labels' values)
                if (e.Address == _debug.MemoryAddress || e.Address != _snapshotAt) _debug.ShowMemory(e.Address, Convert.FromHexString(e.Data));
                break;
            case "stack":
                _debug.ShowCalls(Calls(e.Data ?? ""), _paused ? _debug.LastPc : null);
                break;
            case "profile" when e.Profile is not null:
                _profiler?.Add(e.Profile);
                break;
            case "found":
                _debug.ShowFound(e.Reason == "none" ? null : e.Address, Describe(e.Address));
                break;
        }
    }

    /// <summary>Marks the source line of the instruction at <paramref name="pc"/>, and opens its file.</summary>
    private void ShowExecution(uint? pc)
    {
        foreach (var d in _docs)
        {
            d.Execution.Line = null;
            d.Margin.ExecutionLine = null;
        }
        if (pc is { } address && _map?.LineAt(address) is { } line && File.Exists(line.File))
        {
            Open(line.File);
            if (_docs.FirstOrDefault(d => d.Path == line.File) is { } doc)
            {
                doc.Execution.Line = line.Line;
                doc.Margin.ExecutionLine = line.Line;
                GoTo(doc, line.Line);
            }
        }
        foreach (var d in _docs)
        {
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            d.Margin.InvalidateVisual();
        }
    }

    // ── Watching memory, the calls, the labels' values ───────────────

    private string? _watchName;                             // the label watched (followed when the program moves) …
    private uint _watchAddress;                             // … or an address
    private int _watchLength;
    private uint _snapshotAt = uint.MaxValue;               // the program's data and bss, read when it stops …
    private byte[]? _snapshot;                              // … for a label's value under the pointer

    /// <summary>Debug → Watch Writes To (Shift+F9): a label (the name at the caret first) or an address, and
    /// how many bytes (else to the next label): the machine stops after the first write there.</summary>
    private async Task WatchDialog()
    {
        var word = Active is { } doc ? Navigation.WordAt(doc.Editor.Document.Text, doc.Editor.CaretOffset, doc.Basic) : null;
        var text = await Dialogs.Prompt(this, "Watch Writes To",
            "A label, or an address ($102A40); after a comma how many bytes (else to the next label). The machine stops after the first write there, the program's or the ROM's for it:",
            _watchName ?? word ?? "");
        if (string.IsNullOrWhiteSpace(text)) return;
        var parts = text.Split(',', 2, StringSplitOptions.TrimEntries);
        int length = 0;
        if (parts.Length > 1 && !int.TryParse(parts[1].TrimStart('$'), parts[1].StartsWith('$') ? System.Globalization.NumberStyles.HexNumber : System.Globalization.NumberStyles.Integer, null, out length))
        { AddMessage($"Not a number of bytes: {parts[1]}", Msg.Error); return; }
        var what = parts[0];
        if (what.StartsWith('$') && uint.TryParse(what[1..], System.Globalization.NumberStyles.HexNumber, null, out var address)) SetWatch(null, address, length > 0 ? length : 4);
        else if (uint.TryParse(what, out address)) SetWatch(null, address, length > 0 ? length : 4);
        else SetWatch(what, 0, length);
    }

    private void SetWatch(string? name, uint address, int length)
    {
        (_watchName, _watchAddress, _watchLength) = (name, address, length);
        if (name is null && length == 0)
        {
            _session?.Send(new Nova68.Host.DebugCommand("watch", Address: 0, Length: 0));
            AddMessage("No memory watched.", Msg.Dim);
            return;
        }
        if (ApplyWatch() is { } watched) AddMessage($"Watching {watched}: the machine stops after the first write there.", Msg.Ok);
        else if (_session is null) AddMessage($"{name ?? $"${address:X8}"} is watched when the program runs (F5).", Msg.Dim);
    }

    // The watch sent to the machine, its label where the program is now → what it watches, said
    private string? ApplyWatch()
    {
        if (_session is null || (_watchName is null && _watchLength == 0)) return null;
        var address = _watchAddress;
        var length = _watchLength;
        if (_watchName is { } name)
        {
            if (_map?.Symbol(name) is not { } at)
            {
                AddMessage($"{name} is not a label of the program running.", Msg.Error);
                return null;
            }
            address = at;
            if (length <= 0)                                // to the next label (its block), 64 KB at most
            {
                var next = _map.Result.Labels.Select(n => _map.Symbol(n) ?? 0).Where(a => a > at).DefaultIfEmpty(at + 4u).Min();
                length = (int)Math.Clamp(next - at, 1, 65536);
            }
        }
        _session.Send(new Nova68.Host.DebugCommand("watch", Address: address, Length: length));
        return $"{(_watchName is null ? "" : _watchName + ", ")}${address:X8}–${address + (uint)length - 1:X8} ({length} byte{(length == 1 ? "" : "s")})";
    }

    // An address as the program names it: label+offset ($address)
    private string Describe(uint address)
    {
        if (_map is null) return $"${address:X8}";
        var best = _map.Result.Labels.Select(n => (Name: n, At: _map.Symbol(n) ?? 0)).Where(l => l.At <= address)
            .OrderByDescending(l => l.At).ThenBy(l => l.Name.Contains('.')).FirstOrDefault();
        return best.Name is null ? $"${address:X8}" : $"{best.Name}{(address == best.At ? "" : $"+{address - best.At}")} (${address:X8})";
    }

    // After a stop: the calls that led there, and the program's data for the labels' values
    private void AfterStop()
    {
        _session?.Send(new Nova68.Host.DebugCommand("stack"));
        if (_map is { } map && map.Result.DataSize + map.Result.BssSize > 0)
        {
            _snapshotAt = map.Base + (uint)map.Result.TextSize;
            _snapshot = null;
            _session?.Send(new Nova68.Host.DebugCommand("memory", Address: _snapshotAt, Length: (int)Math.Min(65536, map.Result.DataSize + map.Result.BssSize)));
        }
    }

    private static List<(uint Caller, uint Return)> Calls(string data) =>
        data.Split(';', StringSplitOptions.RemoveEmptyEntries)
            .Select(c => c.Split(','))
            .Select(p => (Convert.ToUInt32(p[0], 16), Convert.ToUInt32(p[1], 16))).ToList();

    // What is at a label of the program, while it is stopped (from its data and bss as read then)
    private string? LabelValue(string name)
    {
        if (!_paused || _map is not { } map || !map.Result.Labels.Contains(name) || map.Symbol(name) is not { } at) return null;
        if (at < _snapshotAt || _snapshot is not { } bytes || at - _snapshotAt >= bytes.Length)
            return at < map.Base + (uint)map.Result.TextSize ? $"${at:X8} (code)" : $"${at:X8}";
        var i = (int)(at - _snapshotAt);
        string Hex(int n) => i + n <= bytes.Length ? "$" + Convert.ToHexString(bytes, i, n) : "–";
        var text = new string(bytes.Skip(i).Take(24).TakeWhile(b => b is >= 32 and < 127).Select(b => (char)b).ToArray());
        return $"${at:X8}: .b {Hex(1)}  .w {Hex(2)}  .l {Hex(4)}" + (text.Length >= 3 ? $"  \"{text}\"" : "");
    }

    private void SendBreakpoints()
    {
        ApplyWatch();
        if (_session is null || _map is null) return;
        var addresses = new List<uint>();
        var breaks = new List<Nova68.Host.DebugBreak>();
        foreach (var d in _docs.Where(d => d.Path is not null))
            foreach (var b in d.Breakpoints.All)
                if (_map.AddressOf(d.Path!, b.Anchor.Line) is { } a)
                {
                    addresses.Add(a);
                    if (!b.Conditional) continue;
                    string? when = null;
                    if (b.When is { } text)
                    {
                        // Its names written out where the program is now (an app's where NovaOS loaded it)
                        var (condition, error) = Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: false));
                        if (condition is null)
                        {
                            if (_conditionWarned.Add($"{d.Path}:{b.Anchor.Line}:{text}"))
                                AddMessage($"Line {b.Anchor.Line} of {System.IO.Path.GetFileName(d.Path)}: its condition {text}: {error}. It stops every time.", Msg.Error);
                            continue;
                        }
                        when = condition.Text;
                    }
                    breaks.Add(new Nova68.Host.DebugBreak(a, when, b.From));
                }
        if (_testCall is { } test) addresses.Add(test.Start);      // (Debug the Test: where the routine is called)
        _session.Send(new Nova68.Host.DebugCommand("breakpoints", addresses.Distinct().ToArray(), Breaks: [.. breaks]));
    }

    private readonly HashSet<string> _conditionWarned = [];

    // Stop When: the machine stops wherever this comes to hold (as typed; null: none), in the program's code or everywhere
    private string? _stopWhen;
    private bool _stopWhenEverywhere;

    private async Task StopWhenDialog()
    {
        var answer = await Dialogs.StopWhen(this, _stopWhen, _stopWhenEverywhere,
            text => Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: true)).Error);
        if (answer is { } a) SetStopWhen(a.When, a.Everywhere);
    }

    private void SetStopWhen(string? when, bool everywhere)
    {
        (_stopWhen, _stopWhenEverywhere) = (when, everywhere);
        if (_session is { Connected: true } && _map is not null) SendStopWhen();
        else AddMessage(when is null ? "Stop When: never." : $"Stop When {when}: set for when the program runs.", Msg.Dim);
    }

    // Stop When to the machine: its names written out where the program is now, the program's code its range
    private void SendStopWhen()
    {
        if (_session is null || _map is null) return;
        if (_stopWhen is null)
        {
            _session.Send(new Nova68.Host.DebugCommand("stopWhen"));
            return;
        }
        var (condition, error) = Nova68.Host.BreakCondition.TryParse(_stopWhen, name => ConditionName(name, checking: false));
        if (condition is null)
        {
            AddMessage($"Stop When {_stopWhen}: {error}.", Msg.Error);
            return;
        }
        var (from, length) = _stopWhenEverywhere ? (0u, 0) : (_map.Base, (int)_map.Result.TextSize);
        _session.Send(new Nova68.Host.DebugCommand("stopWhen", Address: from, Length: length, Data: condition.Text));
    }

    /// <summary>A line's breakpoint made to stop only when a condition holds, and from its nth time (its menu's).</summary>
    private async Task AskCondition(EditorDocument doc, int line)
    {
        var b = doc.Breakpoints.At(line);
        var where = $"line {line}{(doc.Path is { } p ? " of " + System.IO.Path.GetFileName(p) : "")}";
        var answer = await Dialogs.BreakpointCondition(this, where, b?.When, b?.From ?? 1,
            text => Nova68.Host.BreakCondition.TryParse(text, name => ConditionName(name, checking: true)).Error);
        if (answer is { } a) doc.Breakpoints.Set(line, a.When, a.From);
    }

    /// <summary>
    /// A name in a breakpoint's condition: a Basic variable (its value: a whole number a long, a decimal one 8 bytes),
    /// or a label or constant of the program (its value; a label where it is loaded). <paramref name="checking"/>, as
    /// it is typed with no program built yet: any name (known when it runs).
    /// </summary>
    private Nova68.Host.BreakCondition.Operand? ConditionName(string name, bool checking)
    {
        var variables = _debug.Variables.Count > 0 ? _debug.Variables : _variables;
        if (variables.FirstOrDefault(v => v.Name.Equals(name, StringComparison.OrdinalIgnoreCase)) is { } v)
        {
            if (v.Dims > 0) throw new FormatException($"{name} is an array: its elements are not compared yet");
            return v.Type switch
            {
                Nova68.Basic.BType.Int => Nova68.Host.BreakCondition.Memory(v.Address, 32),
                Nova68.Basic.BType.Float => Nova68.Host.BreakCondition.Memory(v.Address, 64),
                _ => throw new FormatException($"{name} is a text: only numbers are compared"),
            };
        }
        if (_map?.Symbol(name) is { } value) return Nova68.Host.BreakCondition.Number(value);
        return checking && _map is null && variables.Count == 0 ? Nova68.Host.BreakCondition.Number(0) : null;
    }

    // ── The profiler ─────────────────────────────────────────────────

    private void ShowProfiler()
    {
        if (_profiler is not null)
        {
            _profiler.Activate();
            return;
        }
        if (_map is null)
        {
            AddMessage("Run a program (F5) and the profiler shows where it spends its time.", Msg.Dim);
        }
        _profiler = new ProfilerWindow(_map ?? new ProgramMap(new AssemblyResult()));
        _profiler.GoToLine += (file, line) =>
        {
            Open(file);
            if (_docs.FirstOrDefault(d => d.Path == file) is { } doc) GoTo(doc, line);
        };
        _profiler.HeatChanged += ShowHeat;
        _profiler.Closed += (_, _) =>
        {
            _profiler = null;
            _session?.Send(new Nova68.Host.DebugCommand("profile"));
            ShowHeat();
        };
        _profiler.Show(this);
        StartProfiling();
    }

    private void StartProfiling()
    {
        if (_session is { Connected: true } && _map is not null)
            _session.Send(new Nova68.Host.DebugCommand("profile", Address: ProgramMap.LoadAddress, Length: (int)Math.Max(2, _map.Result.TextSize)));
    }

    /// <summary>The profiler's heat on the lines of the open files.</summary>
    private void ShowHeat()
    {
        var heat = _profiler?.Heat() ?? [];
        foreach (var d in _docs)
        {
            d.Heat.Set(d.Path is not null && heat.TryGetValue(d.Path, out var lines) ? lines : null);
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        }
    }

    private void ShowVideoWindow()
    {
        if (_videoWindow is null)
        {
            _videoWindow = new VideoWindow();
            _videoWindow.Closed += (_, _) =>
            {
                _videoWindow = null;
                _videoTimer.Stop();
            };
            _videoWindow.Show(this);
            _videoTimer.Start();
            if (_session is { Connected: true }) _session.Send(new Nova68.Host.DebugCommand("video"));
        }
        else _videoWindow.Activate();
    }

    private void ToggleBreakpoint()
    {
        if (Active is { } doc) doc.Breakpoints.Toggle(doc.Editor.TextArea.Caret.Line);
    }

    private void ClearBreakpoints()
    {
        foreach (var d in _docs)
            foreach (var line in d.Breakpoints.Lines.ToList())
                d.Breakpoints.Toggle(line);
    }

    // ── A Basic program's variables ──────────────────────────────────

    private static Nova68.Basic.BasicVariable Relocate(Nova68.Basic.BasicVariable v, uint baseAddress) =>
        v with { Address = baseAddress + v.Address };

    /// <summary>The variables, their addresses where the program is loaded.</summary>
    private List<Nova68.Basic.BasicVariable> Relocated(uint baseAddress) => [.. _variables.Select(v => Relocate(v, baseAddress))];

    private void RequestVariables(bool withArrays)
    {
        if (_session is not { Connected: true } || _debug.Variables.Count == 0 || !_debug.IsVisible) return;
        _session.Send(new Nova68.Host.DebugCommand("variables", Data: Nova68.Host.DebugJson.Write(_debug.Variables)));
        if (withArrays)
            foreach (var w in _arrayWindows) RequestArray(w);
    }

    private void RequestArray(ArrayWindow w) =>
        _session?.Send(new Nova68.Host.DebugCommand("array", Data: Nova68.Host.DebugJson.Write(w.Variable)));

    /// <summary>An array double-clicked among the variables: its elements in a window of their own.</summary>
    private void ShowArray(Nova68.Basic.BasicVariable variable)
    {
        if (_arrayWindows.FirstOrDefault(w => w.Variable.Name == variable.Name) is { } open)
        {
            open.Activate();
            RequestArray(open);
            return;
        }
        var window = new ArrayWindow(variable) { Paused = () => _paused };
        window.RefreshRequested += RequestArray;
        window.Edit += cmd => _session?.Send(cmd);
        window.Closed += (_, _) => _arrayWindows.Remove(window);
        _arrayWindows.Add(window);
        window.Show(this);
        RequestArray(window);
    }

    private void EndSession()
    {
        _session?.Dispose();
        _session = null;
        EndTest();
        _paused = false;
        _debug.IsVisible = false;
        _debug.ShowIdle();
        ShowExecution(null);
    }
}
