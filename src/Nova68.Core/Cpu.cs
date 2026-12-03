using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace Nova68.Core;

/// <summary>Register i samma ordning som Musashis m68k_register_t.</summary>
public enum CpuRegister
{
    D0, D1, D2, D3, D4, D5, D6, D7,
    A0, A1, A2, A3, A4, A5, A6, A7,
    PC, SR, SP, USP, ISP, MSP, SFC, DFC, VBR, CACR, CAAR,
}

/// <summary>
/// 68040-kärnan (Musashi). Musashi har globalt tillstånd, så det får bara
/// finnas en <see cref="Cpu"/> åt gången i processen.
/// </summary>
public sealed unsafe partial class Cpu : IDisposable
{
    private const uint CpuType68040 = 9; // M68K_CPU_TYPE_68040

    private static Bus? s_bus;
    private static readonly Lock s_lock = new();

    private readonly Bus _bus;
    private bool _disposed;

    public Cpu(Bus bus)
    {
        lock (s_lock)
        {
            if (s_bus is not null)
                throw new InvalidOperationException("Det kan bara finnas en Cpu åt gången (Musashi har globalt tillstånd).");
            s_bus = bus;
        }

        _bus = bus;
        fixed (byte* ram = bus.Ram)
        fixed (byte* rom = bus.Rom)
        {
            // Arrayerna är pinned, så pekarna gäller så länge Bus lever.
            Native.n68_attach(ram, (uint)bus.Ram.Length, rom, MemoryMap.RomBase, (uint)bus.Rom.Length,
                &OnIoRead, &OnIoWrite);
        }

        Native.n68_init(CpuType68040);
    }

    /// <summary>Nollställer CPU:n i supervisor-läge med avbrott avstängda.</summary>
    public void Reset(uint ssp, uint pc) => Native.n68_reset(ssp, pc);

    /// <summary>Kör minst <paramref name="cycles"/> cykler. Returnerar antal körda cykler.</summary>
    public int Execute(int cycles) => Native.n68_execute(cycles);

    /// <summary>Cykler som körts hittills i pågående <see cref="Execute"/>.</summary>
    public int CyclesRun => Native.n68_cycles_run();

    /// <summary>Avbryter pågående <see cref="Execute"/> efter aktuell instruktion.</summary>
    public void EndTimeslice() => Native.n68_end_timeslice();

    /// <summary>Sätter avbrottsnivå 0–7 (autovektor). 0 tar bort avbrottet.</summary>
    public void SetIrq(int level) => Native.n68_set_irq((uint)level);

    public uint this[CpuRegister reg]
    {
        get => Native.n68_get_reg((int)reg);
        set => Native.n68_set_reg((int)reg, value);
    }

    /// <summary>Disassemblerar en instruktion. Returnerar texten och längden i byte.</summary>
    public (string Text, int Length) Disassemble(uint pc)
    {
        var buffer = stackalloc byte[256];
        var length = Native.n68_disassemble(buffer, pc, CpuType68040);
        return (Marshal.PtrToStringAnsi((nint)buffer) ?? "", (int)length);
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        Native.n68_attach(null, 0, null, 0, 0, null, null);
        lock (s_lock)
            s_bus = null;
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static uint OnIoRead(uint address, int size) => s_bus?.ReadIo(address, size) ?? 0;

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvCdecl)])]
    private static void OnIoWrite(uint address, uint value, int size) => s_bus?.WriteIo(address, value, size);

    private static partial class Native
    {
        private const string Lib = "nova68cpu";

        [LibraryImport(Lib)]
        public static partial void n68_attach(byte* ram, uint ramSize, byte* rom, uint romBase, uint romSize,
            delegate* unmanaged[Cdecl]<uint, int, uint> ioRead,
            delegate* unmanaged[Cdecl]<uint, uint, int, void> ioWrite);

        [LibraryImport(Lib)] public static partial void n68_init(uint cpuType);
        [LibraryImport(Lib)] public static partial void n68_reset(uint ssp, uint pc);
        [LibraryImport(Lib)] public static partial int n68_execute(int cycles);
        [LibraryImport(Lib)] public static partial void n68_end_timeslice();
        [LibraryImport(Lib)] public static partial int n68_cycles_run();
        [LibraryImport(Lib)] public static partial void n68_set_irq(uint level);
        [LibraryImport(Lib)] public static partial uint n68_get_reg(int reg);
        [LibraryImport(Lib)] public static partial void n68_set_reg(int reg, uint value);
        [LibraryImport(Lib)] public static partial uint n68_disassemble(byte* buffer, uint pc, uint cpuType);
    }
}
