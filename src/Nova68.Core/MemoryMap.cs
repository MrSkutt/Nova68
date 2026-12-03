namespace Nova68.Core;

/// <summary>Adresser och storlekar enligt docs/spec.md.</summary>
public static class MemoryMap
{
    public const uint RamBase = 0x0000_0000;
    public const uint RamSize = 128 * 1024 * 1024;

    public const uint RomBase = 0xF000_0000;
    public const uint RomSize = 1024 * 1024;

    public const uint IoBase = 0xFF00_0000;
    public const uint IoBlockSize = 0x1_0000;

    public const uint SystemRegs = 0xFF00_0000;
    public const uint VideoRegs = 0xFF01_0000;
    public const uint BlitterRegs = 0xFF02_0000;
    public const uint AudioRegs = 0xFF03_0000;
    public const uint InputRegs = 0xFF04_0000;
    public const uint HostRegs = 0xFF05_0000;
}

/// <summary>Tidsbudget: 100 MHz nominellt, 60 bildrutor per sekund.</summary>
public static class Timing
{
    public const int CpuHz = 100_000_000;
    public const int FrameRate = 60;
    public const int CyclesPerFrame = CpuHz / FrameRate;
}
