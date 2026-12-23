using System.Runtime.ExceptionServices;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace Nova68.Core;

/// <summary>Registers in the same order as Musashi's m68k_register_t.</summary>
public enum CpuRegister
{
    D0, D1, D2, D3, D4, D5, D6, D7,
    A0, A1, A2, A3, A4, A5, A6, A7,
    PC, SR, SP, USP, ISP, MSP, SFC, DFC, VBR, CACR, CAAR,
}

/// <summary>
/// The 68040 core (Musashi). Musashi has global state, so there may only
/// be one <see cref="Cpu"/> at a time in the process.
/// </summary>
public sealed unsafe partial class Cpu : IDisposable
{
    private const uint CpuType68040 = 9; // M68K_CPU_TYPE_68040

    private static Bus? s_bus;
    private static readonly Lock s_lock = new();

    private readonly Bus _bus;
    private bool _disposed;
    private uint[] _breakpoints = [];       // the debugger's, kept to be set again after a loan
    private (long[] Code, uint Lo, uint Hi)? _condition;   // its Stop When, likewise
    private ulong[]? _profileCounts;
    private uint _profileBase;
    private bool _step;

    public Cpu(Bus bus)
    {
        lock (s_lock)
        {
            if (s_bus is not null)
                throw new InvalidOperationException("There can only be one Cpu at a time (Musashi has global state).");
            s_bus = bus;
        }

        _bus = bus;
        Attach();
        Native.n68_init(CpuType68040);
    }

    private void Attach()
    {
        fixed (byte* ram = _bus.Ram)
        fixed (byte* rom = _bus.Rom)
        {
            // The arrays are pinned, so the pointers are valid as long as Bus lives.
            Native.n68_attach(ram, (uint)_bus.Ram.Length, rom, MemoryMap.RomBase, (uint)_bus.Rom.Length,
                &OnIoRead, &OnIoWrite);
        }
        fixed (byte* written = _bus.Written.Map)
            Native.n68_set_written(written);
    }

    /// <summary>
    /// Lends the core out while <paramref name="action"/> runs, between time slices: the state is
    /// kept, and another <see cref="Cpu"/> may be made and disposed in the meantime (the Basic
    /// compiler renders TRACK SFX sounds in a machine of its own). Then it carries on as it was,
    /// its breakpoints, stepping and profiler with it.
    /// </summary>
    public void Lend(Action action)
    {
        var state = SaveState();
        Native.n68_attach(null, 0, null, 0, 0, null, null);
        Native.n68_set_written(null);
        lock (s_lock)
            s_bus = null;
        try
        {
            action();
        }
        finally
        {
            lock (s_lock)
            {
                if (s_bus is not null)
                    throw new InvalidOperationException("The CPU was lent out and not given back.");
                s_bus = _bus;
            }
            Attach();
            Native.n68_init(CpuType68040);
            LoadState(state);
            SetBreakpoints(_breakpoints);
            if (_condition is { } c) SetCondition(c.Code, c.Lo, c.Hi);
            SetStep(_step);
            Profile(_profileCounts, _profileBase);
        }
    }

    /// <summary>Resets the CPU in supervisor mode with interrupts disabled.</summary>
    public void Reset(uint ssp, uint pc) => Native.n68_reset(ssp, pc);

    /// <summary>
    /// The profiler: from now on each instruction's cycles are added to <paramref name="counts"/>
    /// (one per word of the code from <paramref name="baseAddress"/>; a pinned array), the rest to
    /// <see cref="ProfileSum"/>. Null stops it.
    /// </summary>
    public void Profile(ulong[]? counts, uint baseAddress)
    {
        _profileCounts = counts;
        _profileBase = baseAddress;
        if (counts is null)
        {
            Native.n68_profile(null, 0, 0);
            return;
        }
        Native.n68_profile((ulong*)Unsafe.AsPointer(ref MemoryMarshal.GetArrayDataReference(counts)), baseAddress, (uint)counts.Length);
    }

    /// <summary>The profiler's sums outside the code: 0 the ROM, 1 other memory, 2 waiting in STOP.</summary>
    public ulong ProfileSum(int which) => Native.n68_profile_sum(which);

    public void ClearProfileSums() => Native.n68_profile_clear_sums();

    /// <summary>The cycles of the last <see cref="Execute"/> the CPU spent waiting in STOP for an interrupt.</summary>
    public int Waited => Native.n68_waited();

    /// <summary>Runs at least <paramref name="cycles"/> cycles. Returns the number of cycles run.</summary>
    public int Execute(int cycles)
    {
        var ran = Native.n68_execute(cycles);
        if (s_fault is not { } fault) return ran;
        s_fault = null;
        fault.Throw();                                  // (the same one, from where it came)
        return ran;
    }

    // An exception in the chips while the core ran: it cannot go through the core (that ends the whole
    // process), so it is kept, the core stopped, and thrown again by Execute
    private static ExceptionDispatchInfo? s_fault;

    private static void Fault(Exception e)
    {
        s_fault ??= ExceptionDispatchInfo.Capture(e);
        Native.n68_end_timeslice();
    }

    /// <summary>Cycles run so far in the current <see cref="Execute"/>.</summary>
    public int CyclesRun => Native.n68_cycles_run();

    /// <summary>Ends the current <see cref="Execute"/> after the current instruction.</summary>
    public void EndTimeslice() => Native.n68_end_timeslice();

    /// <summary>Sets interrupt level 0–7 (autovector). 0 removes the interrupt.</summary>
    public void SetIrq(int level) => Native.n68_set_irq((uint)level);

    public uint this[CpuRegister reg]
    {
        get => Native.n68_get_reg((int)reg);
        set => Native.n68_set_reg((int)reg, value);
    }

    /// <summary>Disassembles one instruction. Returns the text and the length in bytes.</summary>
    public (string Text, int Length) Disassemble(uint pc)
    {
        var buffer = stackalloc byte[256];
        var length = Native.n68_disassemble(buffer, pc, CpuType68040);
        return (Marshal.PtrToStringAnsi((nint)buffer) ?? "", (int)length);
    }

    // ── The debugger ─────────────────────────────────────────────────

    /// <summary>Execute stops just before an instruction at one of these addresses (at most 256).</summary>
    public void SetBreakpoints(IReadOnlyList<uint> addresses)
    {
        var list = addresses.ToArray();
        _breakpoints = list;
        fixed (uint* p = list)
            Native.n68_set_breakpoints(p, list.Length);
    }

    /// <summary>On: Execute stops after one instruction.</summary>
    public void SetStep(bool on)
    {
        _step = on;
        Native.n68_set_step(on ? 1 : 0);
    }

    /// <summary>The next instruction is not stopped at if it is at <paramref name="pc"/> (continuing from a breakpoint).</summary>
    public void SkipOnce(uint pc) => Native.n68_skip_once(pc);

    /// <summary>Whether Execute stopped at a breakpoint or after a step since the last call.</summary>
    public bool TakeHit()
    {
        uint pc;
        return Native.n68_take_hit(&pc) != 0;
    }

    /// <summary>The instructions run, counted since the CPU was made: where it is, as a number, for running
    /// to again (<see cref="Rewind"/>). Set again when the machine is put back as it was.</summary>
    public ulong Instructions
    {
        get => Native.n68_instructions();
        set => Native.n68_set_instructions(value);
    }

    /// <summary>The address of the last instruction run (set again with <see cref="Instructions"/>).</summary>
    public uint LastPc
    {
        get => Native.n68_last_pc();
        set => Native.n68_set_last_pc(value);
    }

    /// <summary>Execute stops when <see cref="Instructions"/> reaches <paramref name="count"/>, before the
    /// next instruction (a hit, as at a breakpoint); breakpoints, steps and the watch do not stop it
    /// meanwhile. Null: off.</summary>
    public void StopAt(ulong? count)
    {
        Native.n68_stop_at(count ?? 0, count is null ? 0 : 1);
        if (count is null) Native.n68_rearm_condition();    // (run back to a point: Stop When tests afresh from there)
    }

    /// <summary>The debugger's watch: Execute stops after the CPU's first write into [<paramref name="from"/>,
    /// <paramref name="to"/>) (the program's, or the ROM's for it; not the host's nor the blitter's). from = to: none.</summary>
    public void Watch(uint from, uint to) => Native.n68_set_watch(from, to);

    /// <summary>
    /// Stop When: Execute stops before an instruction in [<paramref name="lo"/>, <paramref name="hi"/>) (lo = hi: any)
    /// when the condition (<paramref name="code"/>: the debugger's BreakCondition compiled) comes to hold, tested before
    /// each of them; null none. → whether it holds now (1, 0; −1 its code is not one).
    /// </summary>
    public int SetCondition(long[]? code, uint lo = 0, uint hi = 0)
    {
        _condition = code is null ? null : (code, lo, hi);
        code ??= [];
        fixed (long* p = code)
            return Native.n68_set_condition(p, code.Length, lo, hi);
    }

    /// <summary>The condition tested now (1, 0, −1: none, or not one); its values' changes counted from the test before.</summary>
    public int TestCondition() => Native.n68_test_condition();

    /// <summary>Whether Execute stopped for Stop When since the last call: where (before which instruction), and the
    /// instruction before it that made it hold.</summary>
    public (uint Pc, uint By)? TakeCondition()
    {
        uint* hit = stackalloc uint[2];
        return Native.n68_take_condition(hit) != 0 ? (hit[0], hit[1]) : null;
    }

    /// <summary>The write into the watched memory since the last call, or null.</summary>
    public WatchHit? TakeWatch()
    {
        uint* hit = stackalloc uint[3];
        var size = Native.n68_take_watch(hit);
        return size == 0 ? null : new WatchHit(hit[0], hit[1], hit[2], size);
    }

    /// <summary>FP0–FP7, rounded to double.</summary>
    public double GetFp(int i) => Native.n68_get_fp(i);

    /// <summary>Everything that changes as the CPU runs (registers, flags, the FPU, interrupts), as bytes the same on every computer.</summary>
    public byte[] SaveState()
    {
        var state = new byte[Native.n68_save_state(null, 0)];
        fixed (byte* p = state)
            Native.n68_save_state(p, state.Length);
        return state;
    }

    /// <summary>Takes back a state from <see cref="SaveState"/>.</summary>
    public void LoadState(ReadOnlySpan<byte> state)
    {
        fixed (byte* p = state)
            if (Native.n68_load_state(p, state.Length) == 0)
                throw new InvalidDataException("Not a saved state of the CPU.");
        Native.n68_rearm_condition();
    }

    public uint Fpcr => Native.n68_get_fp_control(0);
    public uint Fpsr => Native.n68_get_fp_control(1);
    public uint Fpiar => Native.n68_get_fp_control(2);

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        Native.n68_attach(null, 0, null, 0, 0, null, null);
        Native.n68_set_written(null);
        lock (s_lock)
            s_bus = null;
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static uint OnIoRead(uint address, int size)
    {
        try { return s_bus?.ReadIo(address, size) ?? 0; }
        catch (Exception e) { Fault(e); return 0; }
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static void OnIoWrite(uint address, uint value, int size)
    {
        try { s_bus?.WriteIo(address, value, size); }
        catch (Exception e) { Fault(e); }
    }

    private static partial class Native
    {
        private const string Lib = "nova68cpu";

        [LibraryImport(Lib)]
        public static partial void n68_attach(byte* ram, uint ramSize, byte* rom, uint romBase, uint romSize,
            delegate* unmanaged[Cdecl]<uint, int, uint> ioRead,
            delegate* unmanaged[Cdecl]<uint, uint, int, void> ioWrite);

        [LibraryImport(Lib)] public static partial void n68_set_written(byte* pages);
        [LibraryImport(Lib)] public static partial void n68_init(uint cpuType);
        [LibraryImport(Lib)] public static partial void n68_reset(uint ssp, uint pc);
        [LibraryImport(Lib)] public static partial int n68_execute(int cycles);
        [LibraryImport(Lib)] public static partial void n68_end_timeslice();
        [LibraryImport(Lib)] public static partial int n68_cycles_run();
        [LibraryImport(Lib)] public static partial int n68_waited();
        [LibraryImport(Lib)] public static partial void n68_set_irq(uint level);
        [LibraryImport(Lib)] public static partial uint n68_get_reg(int reg);
        [LibraryImport(Lib)] public static partial void n68_set_reg(int reg, uint value);
        [LibraryImport(Lib)] public static partial uint n68_disassemble(byte* buffer, uint pc, uint cpuType);
        [LibraryImport(Lib)] public static partial void n68_set_breakpoints(uint* list, int count);
        [LibraryImport(Lib)] public static partial void n68_set_step(int on);
        [LibraryImport(Lib)] public static partial void n68_skip_once(uint pc);
        [LibraryImport(Lib)] public static partial int n68_take_hit(uint* pc);
        [LibraryImport(Lib)] public static partial ulong n68_instructions();
        [LibraryImport(Lib)] public static partial void n68_set_instructions(ulong count);
        [LibraryImport(Lib)] public static partial uint n68_last_pc();
        [LibraryImport(Lib)] public static partial void n68_set_last_pc(uint pc);
        [LibraryImport(Lib)] public static partial void n68_stop_at(ulong count, int on);
        [LibraryImport(Lib)] public static partial void n68_set_watch(uint lo, uint hi);
        [LibraryImport(Lib)] public static partial int n68_take_watch(uint* hit);
        [LibraryImport(Lib)] public static partial int n68_set_condition(long* code, int count, uint lo, uint hi);
        [LibraryImport(Lib)] public static partial int n68_test_condition();
        [LibraryImport(Lib)] public static partial void n68_rearm_condition();
        [LibraryImport(Lib)] public static partial int n68_take_condition(uint* hit);
        [LibraryImport(Lib)] public static partial double n68_get_fp(int i);
        [LibraryImport(Lib)] public static partial uint n68_get_fp_control(int which);
        [LibraryImport(Lib)] public static partial void n68_profile(ulong* counts, uint baseAddress, uint words);
        [LibraryImport(Lib)] public static partial ulong n68_profile_sum(int which);
        [LibraryImport(Lib)] public static partial void n68_profile_clear_sums();
        [LibraryImport(Lib)] public static partial int n68_save_state(byte* output, int max);
        [LibraryImport(Lib)] public static partial int n68_load_state(byte* input, int length);
    }
}

/// <summary>A write into the watched memory: the instruction that wrote (its address), where, what, how many bytes.</summary>
public readonly record struct WatchHit(uint Pc, uint Address, uint Value, int Size);
