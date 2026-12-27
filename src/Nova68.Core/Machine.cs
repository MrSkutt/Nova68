using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// The whole Nova 68 machine: bus, CPU, system registers, video, blitter, sound, input and the file interface.
/// </summary>
/// <remarks>
/// The ROM header: the first two longs in ROM are the initial SSP and PC,
/// like vectors 0 and 1 on an ordinary 68k. The emulator reads them on reset, and
/// the ROM is responsible for setting up the vector table in RAM (VBR = 0).
/// </remarks>
public sealed partial class Machine : IDisposable
{
    public const int VblankLevel = 6;
    public const int TimerLevel = SystemRegisters.TimerLevel;
    public const int BlitterLevel = Blitter.Level;
    public const int InputLevel = InputDevice.Level;
    public const int StreamLevel = Audio.StreamLevel;

    private bool _inExecute;
    private bool _inFrame;    // a frame has started and not yet ended (stopped by the debugger)
    private bool _stopped;    // the CPU stands at an instruction the debugger stopped at
    private int _frameCycles; // cycles run in the frame before the current Execute
    private int _carry;       // cycles the previous frame ran into this one
    private long _sampleBase; // audio samples before the current frame
    private long _cycleBase;  // CPU cycles before the current frame

    public Bus Bus { get; } = new();
    public Cpu Cpu { get; }
    public SystemRegisters System { get; } = new();
    public Video Video { get; } = new();
    public HostInterface Host { get; }
    public Audio Audio { get; }
    public Blitter Blitter { get; }
    public InputDevice Input { get; } = new();

    /// <summary>The last picture drawn, ARGB8888, line length = <see cref="Video.ScreenWidth"/>.</summary>
    public uint[] Screen { get; } = new uint[Video.MaxWidth * Video.MaxHeight];

    /// <summary>The pictures drawn so far: a frame whose picture is the last one again draws none, and
    /// <see cref="Screen"/> is as it was (so there is nothing new to show).</summary>
    public long Pictures { get; private set; }

    public long Frame => System.Frame;

    /// <param name="audioRate">The audio sample rate. 48 kHz; 44.1 kHz is used to compare with AMOS Like Basic.</param>
    public Machine(int audioRate = Audio.DefaultSampleRate)
    {
        Cpu = new Cpu(Bus);
        Host = new HostInterface(Bus.Ram);
        Video.Ram = Bus.Ram;
        Video.BeamPosition = () => _inFrame ? (double)CurrentCycle() / Timing.CyclesPerFrame : 0;
        Audio = new Audio(Bus.Ram, audioRate) { Clock = CurrentSample };
        Blitter = new Blitter(Bus.Ram) { Clock = () => _cycleBase + CurrentCycle(), Written = Bus.Written };
        Audio.Written = Bus.Written;
        Host.Written = Bus.Written;                 // (the pages they write marked, as the CPU's are: for rewinding)
        Host.FrameNow = () => System.Frame;         // (its time, for the power button: asked for within the last second)
        Blitter.Started += () => { if (_inExecute) Cpu.EndTimeslice(); };
        Blitter.Finished += () => System.Raise(BlitterLevel);
        Input.Event += () => System.Raise(InputLevel);
        Audio.StreamInterrupt += () => System.Raise(StreamLevel);
        Audio.StreamHalfPlayed += half => Host.Sounds.HalfPlayed(half);   // (a sound the host plays: its next frames)
        Host.Sounds.Stream = () => (Audio.StreamOnStereo16, Audio.StreamAddress, Audio.StreamLength, Audio.StreamPosition);
        Bus.Attach(MemoryMap.SystemRegs, System);
        Bus.Attach(MemoryMap.VideoRegs, Video);
        Bus.Attach(MemoryMap.BlitterRegs, Blitter);
        Bus.Attach(MemoryMap.AudioRegs, Audio);
        Bus.Attach(MemoryMap.InputRegs, Input);
        Bus.Attach(MemoryMap.HostRegs, Host);
        System.IrqLevelChanged += OnIrqLevelChanged;
        System.Timer.Clock = () => _sampleBase + CurrentSample();
        System.Timer.SampleRate = audioRate;
        System.Timer.Changed += () => { if (_inExecute) Cpu.EndTimeslice(); };
        Host.BuildRequested += () => { if (_inExecute) Cpu.EndTimeslice(); };
        System.IrqAcknowledged += acked => { if ((acked & (1u << TimerLevel)) != 0) Audio.Release(); };
    }

    public void LoadRom(ReadOnlySpan<byte> image) => Bus.LoadRom(image);

    /// <summary>The profiler, while it runs.</summary>
    public Profiler? Profiler { get; private set; }

    /// <summary>Starts counting the cycles of the code in [baseAddress, baseAddress + size).</summary>
    public Profiler StartProfiler(uint baseAddress, uint size)
    {
        StopProfiler();
        return Profiler = new Profiler(this, baseAddress, size);
    }

    public void StopProfiler()
    {
        Profiler?.Stop();
        Profiler = null;
    }

    /// <summary>
    /// Starts the machine from its ROM, as when it was switched on; <paramref name="soft"/>: a reset,
    /// as F12, which a program can tell (SYS_RESET = 1). The memory is kept either way.
    /// </summary>
    public void Reset(bool soft = false)
    {
        System.LastReset = soft ? 1u : 0u;
        _inFrame = false;
        _stopped = false;
        _sampleBase = 0;
        _cycleBase = 0;
        _frameCycles = 0;
        _carry = 0;
        Blitter.Reset();
        Input.Reset();
        System.Reset();
        Video.Reset();
        Host.Reset();
        Audio.Reset();
        var ssp = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(0));
        var pc = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(4));
        Cpu.Reset(ssp, pc);
    }

    /// <summary>A hard reset (Shift+F12): the memory cleared and the machine started as when it was switched on.</summary>
    public void HardReset()
    {
        Array.Clear(Bus.Ram);
        Bus.Written.All = true;
        Reset();
    }

    /// <summary>
    /// Runs one frame: the whole cycle budget with the timer's ticks on the right cycle, then
    /// the picture is drawn, the rest of the frame's sound is rendered (<see cref="Audio.FrameSamples"/>)
    /// and the vblank interrupt (level 6) is raised for the next frame. Breakpoints are run past.
    /// </summary>
    public void RunFrame()
    {
        while (Run()) { }
    }

    /// <summary>Whether the machine stands in the middle of a frame (stopped by the debugger).</summary>
    public bool InFrame => _inFrame;

    /// <summary>The CPU's cycles since the machine was started: the frames' and those of the frame it stands in.</summary>
    public long Cycles => _cycleBase + (_inFrame ? CurrentCycle() : _carry);

    /// <summary>
    /// Runs until the frame ends (returns false) or the CPU stops at a breakpoint or after a
    /// step (returns true, in the middle of the frame). The next call carries on from there.
    /// </summary>
    public bool Run()
    {
        const int cpf = Timing.CyclesPerFrame;
        var spf = Audio.SamplesPerFrame;
        if (!_inFrame)
        {
            _frameCycles = _carry;
            _inFrame = true;
        }
        if (_stopped)
        {
            Cpu.SkipOnce(Cpu[CpuRegister.PC]);
            _stopped = false;
        }

        // A frame does not end while the sound waits for an audio-synced timer routine:
        // the CPU runs on until it acknowledges, and the next frame gets that many cycles fewer.
        while (_frameCycles < cpf || (Audio.Held && _frameCycles < cpf + cpf / 2))
        {
            // Run up to the next tick or blitter finish, or to the end of the frame
            var limit = _frameCycles < cpf ? cpf : _frameCycles + 1000;
            if (Blitter.Busy)
            {
                var done = Blitter.DoneAt - _cycleBase;
                if (done <= _frameCycles)
                {
                    Blitter.Finish();
                    continue;
                }
                limit = (int)Math.Min(limit, done);
            }
            var tick = System.Timer.NextTick - _sampleBase;
            if (tick < spf)
            {
                var tickCycle = (int)((Math.Max(0, tick) * cpf + spf - 1) / spf);
                if (tickCycle <= _frameCycles)
                {
                    FireTimer(System.Timer.NextTick, (int)Math.Max(0, tick));
                    continue;
                }
                limit = Math.Min(limit, tickCycle);
            }

            // The stream's interrupt on the exact sample where half the buffer has been played
            if (!Audio.Held && Audio.NextStreamInterrupt() is var streamAt and < int.MaxValue)
            {
                var streamCycle = (int)(((long)streamAt * cpf + spf - 1) / spf);
                if (streamCycle <= _frameCycles)
                {
                    Audio.RenderTo(streamAt);
                    continue;
                }
                limit = Math.Min(limit, streamCycle);
            }

            var raster = Profiler?.Raster;          // profiling: the frame in slices of a line, each slice's place
            if (raster is not null)
            {
                var slice = cpf / raster.Length;
                if (_frameCycles < cpf) limit = Math.Min(limit, (_frameCycles / slice + 1) * slice);
            }
            _inExecute = true;
            var used = Cpu.Execute(limit - _frameCycles);
            _inExecute = false;
            if (raster is not null) Profiler!.Mark(_frameCycles, Math.Max(0, used), Cpu.Waited);
            _frameCycles += Math.Max(0, used);
            System.Idle += (uint)Cpu.Waited;        // (those of them waited in STOP: IDLE_COUNT)
            if (Host.BuildPending)                  // a program asked for a build: done now, the CPU lent out
                Cpu.Lend(Host.RunPendingBuild);
            if (Host.TakeStop())                    // an app loaded, and the debugger wants to know first
            {
                _stopped = true;
                return true;
            }
            if (Cpu.TakeHit())
            {
                _stopped = true;
                return true;
            }
            if (Cpu.TakeWatch() is { } watched)     // the watched memory written: stopped after the instruction
            {
                LastWatch = watched;
                _stopped = true;
                return true;
            }
            if (Cpu.TakeCondition() is { } held)    // Stop When: its condition came to hold
            {
                LastCondition = held;
                _stopped = true;
                return true;
            }
            if (used <= 0) break; // safety net, should not happen
        }

        _carry = Math.Max(0, _frameCycles - cpf);
        _cycleBase += cpf;
        Profiler?.EndFrame();

        if (Video.RenderIfChanged(Bus.Ram, Screen)) Pictures++;
        Audio.EndFrame();
        _sampleBase += spf;
        _frameCycles = 0; // between frames the sound stands at the start of the next frame
        _inFrame = false;
        System.Frame++;
        System.Raise(VblankLevel);
        return false;
    }

    /// <summary>The write into the watched memory Run last stopped for (Cpu.Watch), or null; the debugger takes it.</summary>
    public WatchHit? LastWatch { get; set; }

    /// <summary>Stop When's condition coming to hold, that Run last stopped for (Cpu.SetCondition): where it stopped
    /// and the instruction that made it hold; null none. The debugger takes it.</summary>
    public (uint Pc, uint By)? LastCondition { get; set; }

    /// <summary>Runs one instruction (or to the end of the frame if the CPU waits in STOP). True if it stopped after the instruction.</summary>
    public bool Step()
    {
        Cpu.SetStep(true);
        try
        {
            return Run();
        }
        finally
        {
            Cpu.SetStep(false);
        }
    }

    /// <summary>Breakpoints: Run stops just before an instruction at one of these addresses.</summary>
    public void SetBreakpoints(IReadOnlyList<uint> addresses) => Cpu.SetBreakpoints(addresses);

    private void FireTimer(long sample, int inFrame)
    {
        System.Timer.Fire(sample);
        if (System.Timer.Sync)
            Audio.Hold(inFrame);
        System.Raise(TimerLevel);
    }

    /// <summary>Where in the frame the CPU is right now, in cycles.</summary>
    private int CurrentCycle() => _frameCycles + (_inExecute ? Cpu.CyclesRun : 0);

    /// <summary>Where in the frame's sound the CPU is right now, in samples.</summary>
    private int CurrentSample()
    {
        long cycles = _frameCycles + (_inExecute ? Cpu.CyclesRun : 0);
        return (int)(Math.Min(cycles, Timing.CyclesPerFrame) * Audio.SamplesPerFrame / Timing.CyclesPerFrame);
    }

    private void OnIrqLevelChanged(int level)
    {
        Cpu.SetIrq(level);
        // Musashi only looks for interrupts when Execute starts, so end the
        // current run; RunFrame carries on with the rest of the budget.
        if (_inExecute && level > 0)
            Cpu.EndTimeslice();
    }

    public void Dispose()
    {
        Host.Dispose();
        Cpu.Dispose();
    }
}
