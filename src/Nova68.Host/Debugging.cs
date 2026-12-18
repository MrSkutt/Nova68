using System.Collections.Concurrent;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using Nova68.Core;

namespace Nova68.Host;

// ── The protocol: one JSON object per line over a local TCP connection ─────

/// <summary>From the editor to the machine.</summary>
/// <param name="Cmd">breakpoints, continue, pause, step, stepOver, stepFrame, stepBack, stepBackFrame, reset, memory, video,
/// stopWhen (Data = a BreakCondition, its names written out, null none: the machine stops wherever it comes to hold,
/// tested before each instruction from Address for Length bytes, Length 0 everywhere),
/// profile (Address = the code's start, Length = its size; 0 stops), find (Data = the bytes as hex: found from Address on,
/// the RAM's end on to the ROM, then from the start again), variables (a Basic program's, Data
/// = them as JSON, BasicVariable's, their addresses where it is loaded), array (Data = one of them), call (a test
/// of a routine: Data = a RoutineSetup as JSON; the machine is set up to call it, and stops again when it returns)</param>
/// <param name="Register">setRegister: D0–D7, A0–A7, SP, PC, SR, USP or SSP</param>
/// <param name="Value">setRegister and writeMemory: the new value</param>
/// <param name="Length">memory: how many bytes; writeMemory: 1, 2 or 4; array: how many elements at most</param>
/// <param name="Breaks">breakpoints: those of them that stop only when their condition holds, or from their nth time</param>
public sealed record DebugCommand(string Cmd, uint[]? Addresses = null, uint Address = 0, int Length = 0, string? Register = null, uint Value = 0,
    string? Data = null, DebugBreak[]? Breaks = null);

/// <summary>A breakpoint that stops only when <paramref name="When"/> holds (a <see cref="BreakCondition"/>, its names
/// written out; null: always), from the <paramref name="From"/>th time it does on (1: each time).</summary>
public sealed record DebugBreak(uint Address, string? When, int From);

/// <summary>From the machine to the editor.</summary>
/// <param name="Event">running, stopped, memory, video, profile (twice a second while profiling), found (find's: at Address;
/// Reason "none" if nowhere), variables
/// (Data = WatchValue's as JSON), array (Reason = its name, Data = a WatchArray as JSON, or null before DIM)</param>
/// <param name="Reason">For stopped: start, pause, breakpoint (one with a condition or a count: Data = the times it has held),
/// condition (Stop When's came to hold: Address = the instruction that made it, Data = it), step,
/// frame, back, backFrame, reset; loaded (an app, at Address, its path in Data);
/// call (a routine set up to be called, as its test gives it), returned (back from it).
/// For notBack: why it did not go back.</param>
public sealed record DebugEvent(string Event, string? Reason = null, CpuState? State = null, uint Address = 0, string? Data = null,
    VideoState? Video = null, ProfileSample? Profile = null);

/// <summary>The palette and the sprites, for the sprite and palette view.</summary>
/// <param name="Palette">256 × $AARRGGBB, big endian, as hex.</param>
/// <param name="Sprites">The 256 sprites' registers (32 bytes each), as hex.</param>
/// <param name="Images">The images of the sprites that are on: "address:width:height" → the pixels as hex.</param>
public sealed record VideoState(int Mode, uint Backdrop, long Frame, string Palette, string Sprites, Dictionary<string, string> Images);

public sealed record CpuState(
    uint[] D, uint[] A, uint Pc, uint Sr, uint Usp, uint Isp,
    double[] Fp, uint Fpcr, uint Fpsr, long Frame, bool InFrame,
    List<DisasmLine> Disassembly);

public sealed record DisasmLine(uint Address, string Hex, string Text);

public static class DebugJson
{
    public static readonly JsonSerializerOptions Options = new()
    {
        NumberHandling = System.Text.Json.Serialization.JsonNumberHandling.AllowNamedFloatingPointLiterals,
    };

    public static string Write<T>(T value) => JsonSerializer.Serialize(value, Options);
    public static T? Read<T>(string line) => JsonSerializer.Deserialize<T>(line, Options);
}

/// <summary>The machine's end of the connection: commands are queued by a reader thread and handled on the main thread.</summary>
public sealed class DebugLink : IDisposable
{
    private readonly TcpClient _client;
    private readonly StreamWriter _writer;
    private readonly ConcurrentQueue<DebugCommand> _commands = new();
    private readonly Lock _lock = new();

    public bool Connected { get; private set; } = true;

    private DebugLink(TcpClient client)
    {
        _client = client;
        var stream = client.GetStream();
        _writer = new StreamWriter(stream, new UTF8Encoding(false)) { AutoFlush = true, NewLine = "\n" };
        var reader = new StreamReader(stream, Encoding.UTF8);
        new Thread(() =>
        {
            try
            {
                while (reader.ReadLine() is { } line)
                    if (DebugJson.Read<DebugCommand>(line) is { } cmd) _commands.Enqueue(cmd);
            }
            catch (Exception e) when (e is IOException or ObjectDisposedException or JsonException)
            {
            }
            Connected = false;
        }) { IsBackground = true, Name = "Debugger" }.Start();
    }

    /// <param name="endpoint">host:port</param>
    public static DebugLink Connect(string endpoint)
    {
        var colon = endpoint.LastIndexOf(':');
        var client = new TcpClient { NoDelay = true };
        client.Connect(endpoint[..colon], int.Parse(endpoint[(colon + 1)..]));
        return new DebugLink(client);
    }

    public bool TryGet(out DebugCommand command) => _commands.TryDequeue(out command!);

    public void Send(DebugEvent e)
    {
        if (!Connected) return;
        try
        {
            lock (_lock)
                _writer.WriteLine(DebugJson.Write(e));
        }
        catch (Exception ex) when (ex is IOException or ObjectDisposedException)
        {
            Connected = false;
        }
    }

    public void Dispose() => _client.Dispose();
}

/// <summary>
/// The debugger inside the machine process: pause, breakpoints, steps, and the CPU state
/// and memory sent to the editor.
/// </summary>
public sealed class MachineDebugger(Machine machine, DebugLink link)
{
    private uint[] _breakpoints = [];
    private readonly Dictionary<uint, Conditional> _conditional = [];   // those that stop only when their condition holds

    // A breakpoint's condition (null: none, only its count), from which time it stops, and the times it has held
    private sealed class Conditional(DebugBreak spec, BreakCondition? when)
    {
        public DebugBreak Spec { get; } = spec;
        public BreakCondition? When { get; } = when;
        public int Hits { get; set; }
    }
    private uint? _temporary; // step over: the instruction after a call
    private bool _calling;    // a routine called for its test: stopped where it returns to

    /// <summary>Starts paused, so the editor can set its breakpoints before the program runs.</summary>
    public bool Paused { get; private set; } = true;

    /// <summary>Set when a step ran to the end of a frame, so the picture should be shown.</summary>
    public bool ScreenChanged { get; set; }

    public bool Connected => link.Connected;

    /// <summary>The host's rewinding: Step Back goes back with it. Each frame run here is noted in it,
    /// and the machine as it is when the editor changes it (a register, the memory, a reset).</summary>
    public Rewind? Rewind { get; set; }

    /// <summary>The editor asks for the machine's state to be saved, or gone back to (as F5 and F9 in its window).</summary>
    public event Action? SaveStateRequested, LoadStateRequested;

    /// <summary>A saved state was loaded: the editor sees where the CPU now stands, if it is paused.</summary>
    public void StateLoaded()
    {
        ScreenChanged = true;
        if (Paused) SendStopped("state");
    }

    /// <summary>Handles the commands that have arrived.</summary>
    public void Poll()
    {
        while (link.TryGet(out var cmd))
            Handle(cmd);
    }

    /// <summary>Runs the rest of the frame. False if the CPU stopped at a breakpoint (now paused).</summary>
    public bool RunFrame()
    {
        if (RunOn())
        {
            Stopped();
            return false;
        }
        if (machine.Profiler is { } profiler && machine.System.Frame % 30 == 0)
            link.Send(new DebugEvent("profile", Profile: profiler.Take()));
        return true;
    }

    private void Handle(DebugCommand cmd)
    {
        switch (cmd.Cmd)
        {
            case "breakpoints":
                _breakpoints = cmd.Addresses ?? [];
                SetConditions(cmd.Breaks ?? []);
                ApplyBreakpoints();
                break;
            case "continue":
                if (!Paused) break;
                Paused = false;
                link.Send(new DebugEvent("running"));
                break;
            case "pause":
                if (Paused) break;
                Paused = true;
                SendStopped("pause");
                break;
            case "step":
                if (!Paused) break;
                Step();
                break;
            case "stepOver":
            {
                if (!Paused) break;
                var pc = machine.Cpu[CpuRegister.PC];
                var (text, length) = machine.Cpu.Disassemble(pc);
                var op = text.Split(' ', 2)[0].ToLowerInvariant();
                if (op.StartsWith("bsr") || op.StartsWith("jsr") || op.StartsWith("trap") || op.StartsWith("dbra") || op.StartsWith("db"))
                {
                    // Run until the instruction after the call (or loop) is reached
                    _temporary = pc + (uint)length;
                    ApplyBreakpoints();
                    Paused = false;
                    link.Send(new DebugEvent("running"));
                }
                else Step();
                break;
            }
            case "stepFrame":
                if (!Paused) break;
                if (RunOn())
                {
                    Stopped();
                    break;
                }
                Rewind?.Frame();
                ScreenChanged = true;
                SendStopped("frame");
                break;
            case "stepBack" or "stepBackFrame":
                if (Paused) StepBack(cmd.Cmd == "stepBackFrame");
                break;
            case "reset":
                machine.Reset();
                _calling = false;
                ApplyBreakpoints();
                Rewind?.Take();
                ScreenChanged = true;
                if (Paused) SendStopped("reset");
                break;
            case "video":
                link.Send(new DebugEvent("video", Video: Video()));
                break;
            case "saveState":
                SaveStateRequested?.Invoke();
                break;
            case "watch":
                // the memory watched: from Address, Length bytes (0: none)
                machine.Cpu.Watch(cmd.Address, cmd.Length > 0 ? cmd.Address + (uint)cmd.Length : cmd.Address);
                break;
            case "stack":
                link.Send(new DebugEvent("stack", Data: CallStack()));
                break;
            case "reloadApp" when cmd.Data is not null:
            {
                // An app rebuilt, opened again in NovaOS as it runs (the editor's Run): if it is on the drive
                var root = machine.Host.Root;
                var full = Path.GetFullPath(cmd.Data);
                if (root is not null && full.StartsWith(Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.Ordinal))
                {
                    machine.Host.AppToReload = "/" + Path.GetRelativePath(root, full).Replace(Path.DirectorySeparatorChar, '/');
                    Rewind?.Take();                     // (asked from outside: run again from before, it is not)
                    link.Send(new DebugEvent("reloading", Data: machine.Host.AppToReload));
                }
                else link.Send(new DebugEvent("reloadFailed", Reason: "not on the machine's drive"));
                break;
            }
            case "loadState":
                LoadStateRequested?.Invoke();
                break;
            case "profile" when cmd.Length > 0:
                machine.StartProfiler(cmd.Address, (uint)cmd.Length);
                break;
            case "profile":
                machine.StopProfiler();
                break;
            case "memory":
                link.Send(new DebugEvent("memory", Address: cmd.Address, Data: Convert.ToHexString(Peek(cmd.Address, Math.Clamp(cmd.Length, 0, 65536)))));
                break;
            case "stopWhen":
            {
                // stopWhen's answer: none, set, holds (it holds now: it stops when it comes to hold again), or why not
                var (answer, text) = SetStopWhen(cmd.Data, cmd.Address, cmd.Length);
                link.Send(new DebugEvent("stopWhen", answer, Data: text));
                break;
            }
            case "find" when cmd.Data is not null:
            {
                var at = Find(Convert.FromHexString(cmd.Data), cmd.Address);
                link.Send(new DebugEvent("found", at is null ? "none" : null, Address: at ?? 0, Data: cmd.Data));
                break;
            }
            case "variables" when cmd.Data is not null:
                if (DebugJson.Read<List<Nova68.Basic.BasicVariable>>(cmd.Data) is { } vars)
                    link.Send(new DebugEvent("variables", Data: DebugJson.Write(BasicWatch.Read(Peek, vars))));
                break;
            case "array" when cmd.Data is not null:
                if (DebugJson.Read<Nova68.Basic.BasicVariable>(cmd.Data) is { } array)
                    link.Send(new DebugEvent("array", Reason: array.Name, Data: DebugJson.Write(BasicWatch.ReadArray(Peek, array, cmd.Length > 0 ? cmd.Length : 65536))));
                break;
            case "setRegister" when Paused && RegisterOf(cmd.Register) is { } reg:
                machine.Cpu[reg] = cmd.Value;
                Rewind?.Take();
                SendStopped("edit");
                break;
            case "call" when Paused && cmd.Data is not null && DebugJson.Read<RoutineSetup>(cmd.Data) is { } setup:
                // A routine called as its test says (the editor's Debug Test): the machine stops again as it returns
                RoutineRunner.Call(machine, setup, (machine.Cpu[CpuRegister.A7] - 256) & ~15u);
                _calling = true;
                ApplyBreakpoints();
                Rewind?.Take();
                ScreenChanged = true;
                SendStopped("call");
                break;
            case "writeMemory" when Paused:
                // Through the bus, so the chips' registers can be written too
                switch (cmd.Length)
                {
                    case 1: machine.Bus.Write8(cmd.Address, (byte)cmd.Value); break;
                    case 2: machine.Bus.Write16(cmd.Address, (ushort)cmd.Value); break;
                    default: machine.Bus.Write32(cmd.Address, cmd.Value); break;
                }
                Rewind?.Take();
                ScreenChanged = true;
                SendStopped("edit");
                break;
        }
    }

    /// <summary>The CPU register for a name in the debugger: D0–D7, A0–A7, SP, PC, SR, USP, SSP (or ISP).</summary>
    public static CpuRegister? RegisterOf(string? name)
    {
        var n = (name ?? "").Trim().ToUpperInvariant();
        if (n.Length == 2 && n[0] is 'D' or 'A' && n[1] is >= '0' and <= '7')
            return (n[0] == 'D' ? CpuRegister.D0 : CpuRegister.A0) + (n[1] - '0');
        return n switch
        {
            "SP" => CpuRegister.A7, "PC" => CpuRegister.PC, "SR" => CpuRegister.SR, "USP" or "US" => CpuRegister.USP,
            "SSP" or "ISP" or "SS" => CpuRegister.ISP, _ => null,
        };
    }

    private void Step()
    {
        if (!machine.Step())
        {
            Rewind?.Frame();
            ScreenChanged = true;
        }
        SendStopped("step");
    }

    /// <summary>
    /// Step Back: the machine as it was an instruction ago (the last one not yet run), or at the start of
    /// the frame it stands in (at the end of the one before), or of the frame before if it stands between
    /// two. The rewinding puts it back at a point a few frames ago and runs it again from there.
    /// </summary>
    private void StepBack(bool frame)
    {
        if (Rewind is not { } rewind)
        {
            link.Send(new DebugEvent("notBack", Reason: "the machine is not rewinding"));
            return;
        }
        var count = machine.Cpu.Instructions;
        var loaded = _loaded;                           // (an app loaded again on the way: not stopped for)
        var stopOnLoad = machine.Host.StopOnAppLoad;
        machine.Host.StopOnAppLoad = false;
        bool back;
        try
        {
            back = frame
                ? rewind.FrameStart(count, machine.InFrame) is { } start && rewind.RunBackTo(start, inFrame: false)
                : count > 0 && rewind.RunBackTo(count - 1, pc: machine.Cpu.LastPc);
        }
        finally
        {
            machine.Host.StopOnAppLoad = stopOnLoad;
            _loaded = loaded;
        }
        if (!back)
        {
            link.Send(new DebugEvent("notBack", Reason: rewind.Why ?? "it is further back than is kept"));
            return;
        }
        ScreenChanged = true;
        SendStopped(frame ? "backFrame" : "back");
    }

    private (string Path, uint Address)? _loaded;

    /// <summary>NovaOS loads apps where it has room: the machine stops as one is loaded, for the editor.</summary>
    public void WatchApps()
    {
        machine.Host.StopOnAppLoad = true;
        machine.Host.AppLoaded += (path, address) => _loaded = (path, address);
    }

    private void Stopped()
    {
        Paused = true;
        if (_loaded is { } app)
        {
            _loaded = null;
            link.Send(new DebugEvent("stopped", "loaded", State(), app.Address, app.Path));
            return;
        }
        if (machine.LastCondition is { } held)
        {
            // Stop When's condition came to hold: the instruction that made it (Address), it (Data)
            machine.LastCondition = null;
            link.Send(new DebugEvent("stopped", "condition", State(), held.By, _stopWhen));
            return;
        }
        if (machine.LastWatch is { } watched)
        {
            // the memory watched written: where (Address), and the instruction, its size and what it wrote
            machine.LastWatch = null;
            link.Send(new DebugEvent("stopped", "watch", State(), watched.Address, $"{watched.Pc:X8} {watched.Size} {watched.Value:X8}"));
            return;
        }
        var reason = "breakpoint";
        if (_calling && machine.Cpu[CpuRegister.PC] == RoutineRunner.Landing)
        {
            reason = "returned";
            _calling = false;
            ApplyBreakpoints();
        }
        if (_temporary is { } t)
        {
            if (machine.Cpu[CpuRegister.PC] == t) reason = "step";
            _temporary = null;
            ApplyBreakpoints();
        }
        if (reason == "breakpoint" && _conditional.TryGetValue(machine.Cpu[CpuRegister.PC], out var c))
        {
            link.Send(new DebugEvent("stopped", reason, State(), Data: c.Hits.ToString(System.Globalization.CultureInfo.InvariantCulture)));
            return;
        }
        SendStopped(reason);
    }

    /// <summary>Runs on to the end of the frame, past a breakpoint whose condition does not hold (or not its time yet)
    /// → true if the CPU stopped (at a breakpoint, a step, a watch) in the middle of it.</summary>
    private bool RunOn()
    {
        while (machine.Run())
            if (!PassedOn()) return true;
        return false;
    }

    // Stopped at a breakpoint that is to stop only when its condition holds (and from its nth time): not now
    private bool PassedOn()
    {
        if (_loaded is not null || machine.LastWatch is not null || machine.LastCondition is not null) return false;
        var pc = machine.Cpu[CpuRegister.PC];
        if (_temporary == pc || (_calling && pc == RoutineRunner.Landing)) return false;
        if (!_conditional.TryGetValue(pc, out var c)) return false;
        if (c.When is { } when && !when.Holds(RegisterNamed, Peek)) return true;
        c.Hits++;
        return c.Hits < c.Spec.From;
    }

    private string? _stopWhen;                                  // Stop When's condition, as it was sent

    // Stop When: its condition (null: none) tested by the CPU before each instruction in its code → none, set or
    // holds, and the condition
    private (string Answer, string? Text) SetStopWhen(string? text, uint from, int length)
    {
        if (string.IsNullOrWhiteSpace(text))
        {
            _stopWhen = null;
            machine.Cpu.SetCondition(null);
            return ("none", null);
        }
        var (condition, error) = BreakCondition.TryParse(text);
        if (condition is null) return ("error: " + error, text);
        _stopWhen = condition.Text;
        var holds = machine.Cpu.SetCondition(condition.Compile(), from, length > 0 ? from + (uint)length : from);
        return (holds > 0 ? "holds" : "set", condition.Text);
    }

    // The breakpoints with conditions; one whose condition and count are as they were keeps the times it has held
    private void SetConditions(DebugBreak[] breaks)
    {
        var had = new Dictionary<uint, Conditional>(_conditional);
        _conditional.Clear();
        foreach (var b in breaks)
        {
            if (b.When is null && b.From <= 1) continue;
            BreakCondition? when = null;
            if (b.When is { } text && BreakCondition.TryParse(text) is var (parsed, _)) when = parsed;
            var c = new Conditional(b, when);
            if (had.TryGetValue(b.Address, out var old) && old.Spec == b) c.Hits = old.Hits;
            _conditional[b.Address] = c;
        }
    }

    // A register by its name, as a condition names it
    private uint RegisterNamed(string name)
    {
        var c = machine.Cpu;
        return name switch
        {
            "pc" => c[CpuRegister.PC],
            "sr" => c[CpuRegister.SR],
            "sp" => c[CpuRegister.A7],
            "usp" => c[CpuRegister.USP],
            _ when name.Length == 2 && name[1] is >= '0' and <= '7' =>
                c[(name[0] == 'd' ? CpuRegister.D0 : CpuRegister.A0) + (name[1] - '0')],
            _ => 0,
        };
    }

    private void ApplyBreakpoints() =>
        machine.SetBreakpoints([.. _breakpoints, .. _temporary is { } t ? [t] : Array.Empty<uint>(), .. _calling ? [RoutineRunner.Landing] : Array.Empty<uint>()]);

    public void SendStopped(string reason) => link.Send(new DebugEvent("stopped", reason, State()));

    private CpuState State()
    {
        var c = machine.Cpu;
        var d = new uint[8];
        var a = new uint[8];
        for (var i = 0; i < 8; i++)
        {
            d[i] = c[CpuRegister.D0 + i];
            a[i] = c[CpuRegister.A0 + i];
        }
        var fp = new double[8];
        for (var i = 0; i < 8; i++) fp[i] = c.GetFp(i);

        var lines = new List<DisasmLine>();
        var pc = c[CpuRegister.PC];
        for (var i = 0; i < 24; i++)
        {
            var (text, length) = c.Disassemble(pc);
            if (length <= 0) break;
            lines.Add(new DisasmLine(pc, Convert.ToHexString(Peek(pc, length)), text));
            pc += (uint)length;
        }
        return new CpuState(d, a, c[CpuRegister.PC], c[CpuRegister.SR], c[CpuRegister.USP], c[CpuRegister.ISP],
            fp, c.Fpcr, c.Fpsr, machine.Frame, machine.InFrame, lines);
    }

    private VideoState Video()
    {
        var regs = machine.Video.Registers;
        static uint Read(ReadOnlySpan<byte> r, uint at, int size)
        {
            uint v = 0;
            for (var i = 0; i < size; i++) v = v << 8 | r[(int)at + i];
            return v;
        }
        var sprites = regs.Slice((int)Core.Video.SpriteBase, Core.Video.Sprites * (int)Core.Video.SpriteStride);
        var images = new Dictionary<string, string>();
        for (var n = 0; n < Core.Video.Sprites; n++)
        {
            var at = (uint)(n * Core.Video.SpriteStride);
            if ((Read(sprites, at + Core.Video.SCtrl, 2) & Core.Video.SpriteOn) == 0) continue;
            var address = Read(sprites, at + Core.Video.SImage, 4);
            var w = (int)Math.Clamp(Read(sprites, at + Core.Video.SWidth, 2), 1, Core.Video.MaxSpriteSize);
            var h = (int)Math.Clamp(Read(sprites, at + Core.Video.SHeight, 2), 1, Core.Video.MaxSpriteSize);
            var key = $"{address:X}:{w}:{h}";
            if (!images.ContainsKey(key)) images[key] = Convert.ToHexString(Peek(address, w * h));
        }
        return new VideoState(machine.Video.CurrentMode, Read(regs, Core.Video.Backdrop, 4), machine.Frame,
            Convert.ToHexString(regs.Slice((int)Core.Video.Palette, 256 * 4)), Convert.ToHexString(sprites), images);
    }

    /// <summary>Memory without side effects: RAM and ROM; the I/O area reads as zero.</summary>
    /// <summary>
    /// The calls that led here: the stack read from A7 up (1 KB), each long on it that is an address right
    /// after a bsr or jsr (the return there), nearest first, 16 at most: "caller,return;…" in hex.
    /// </summary>
    private string CallStack()
    {
        var sp = machine.Cpu[CpuRegister.A7];
        var stack = Peek(sp, 1024);
        var calls = new List<string>();
        for (var i = 0; i + 4 <= stack.Length && calls.Count < 16; i += 2)
        {
            var ret = System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(stack.AsSpan(i));
            if (ret < 8 || (ret & 1) != 0) continue;
            if (CallBefore(ret) is not { } call) continue;
            calls.Add($"{call:X8},{ret:X8}");
            i += 2;                                          // (its four bytes: not read again across it)
        }
        return string.Join(';', calls);
    }

    // The bsr or jsr that returns to `ret`: its address, or null if the words before it are none
    private uint? CallBefore(uint ret)
    {
        ushort Word(uint at) => (ushort)((Peek(at, 1)[0] << 8) | Peek(at + 1, 1)[0]);
        var w2 = Word(ret - 2);
        if ((w2 & 0xFF00) == 0x6100 && (w2 & 0xFF) is not (0 or 0xFF)) return ret - 2;          // bsr.s
        if ((w2 & 0xFFF8) == 0x4E90) return ret - 2;                                            // jsr (An)
        var w4 = Word(ret - 4);
        if (w4 == 0x6100 || (w4 & 0xFFF8) is 0x4EA8 or 0x4EB0 || w4 is 0x4EB8 or 0x4EBA or 0x4EBB) return ret - 4;   // bsr.w, jsr d16(An) …
        var w6 = Word(ret - 6);
        if (w6 is 0x61FF or 0x4EB9) return ret - 6;                                             // bsr.l, jsr abs.l
        return null;
    }

    /// <summary>Where the bytes are in the memory, from <paramref name="from"/> on: the RAM, then the ROM, then from the
    /// RAM's start again up to where it began; null if nowhere.</summary>
    public uint? Find(byte[] pattern, uint from)
    {
        if (pattern.Length == 0) return null;
        var ram = machine.Bus.Ram;
        var rom = machine.Bus.Rom;
        (uint Base, byte[] Bytes)[] regions = [(0, ram), (MemoryMap.RomBase, rom)];
        var first = Array.FindIndex(regions, r => from >= r.Base && from - r.Base < (uint)r.Bytes.Length);
        if (first < 0) { first = from < MemoryMap.RomBase ? 1 : 0; from = regions[first].Base; }
        for (var k = 0; k <= regions.Length; k++)
        {
            var (start, bytes) = regions[(first + k) % regions.Length];
            int begin = 0, end = bytes.Length;
            if (k == 0) begin = (int)(from - start);
            else if (k == regions.Length) end = Math.Min(bytes.Length, (int)(from - start) + pattern.Length - 1);
            if (begin >= end) continue;
            var i = bytes.AsSpan(begin, end - begin).IndexOf(pattern);
            if (i >= 0) return start + (uint)(begin + i);
        }
        return null;
    }

    private byte[] Peek(uint address, int length)
    {
        var bytes = new byte[length];
        var ram = machine.Bus.Ram;
        var rom = machine.Bus.Rom;
        for (var i = 0; i < length; i++)
        {
            var at = address + (uint)i;
            if (at < (uint)ram.Length) bytes[i] = ram[at];
            else if (at >= MemoryMap.RomBase && at - MemoryMap.RomBase < (uint)rom.Length) bytes[i] = rom[at - MemoryMap.RomBase];
        }
        return bytes;
    }
}
