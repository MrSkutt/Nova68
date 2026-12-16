using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>A hardware device that answers a 64 kB block in the I/O area.</summary>
public interface IDevice
{
    /// <summary>Reads a register. <paramref name="offset"/> is relative to the start of the block.</summary>
    uint Read(uint offset, int size);

    void Write(uint offset, uint value, int size);
}

/// <summary>
/// The memory bus: a flat 32-bit address space, big endian as on the 68k.
/// Unknown addresses read as 0 and writes to them are ignored.
/// </summary>
public sealed class Bus
{
    private readonly IDevice?[] _devices = new IDevice?[256];

    // Pinned so that the CPU core in C can read and write them directly.
    public byte[] Ram { get; } = GC.AllocateArray<byte>((int)MemoryMap.RamSize, pinned: true);
    public byte[] Rom { get; } = GC.AllocateArray<byte>((int)MemoryMap.RomSize, pinned: true);

    /// <summary>The RAM's pages written since they were last looked at (for rewinding).</summary>
    public RamPages Written { get; } = new();

    public void Attach(uint baseAddress, IDevice device)
    {
        if (baseAddress < MemoryMap.IoBase || (baseAddress & (MemoryMap.IoBlockSize - 1)) != 0)
            throw new ArgumentException($"Ogiltig I/O-adress ${baseAddress:X8}", nameof(baseAddress));
        _devices[(baseAddress - MemoryMap.IoBase) >> 16] = device;
    }

    public void LoadRom(ReadOnlySpan<byte> image)
    {
        if (image.Length > Rom.Length)
            throw new ArgumentException("The ROM image is larger than 1 MB.", nameof(image));
        image.CopyTo(Rom);
    }

    public byte Read8(uint a) => (byte)Read(a, 1);
    public ushort Read16(uint a) => (ushort)Read(a, 2);
    public uint Read32(uint a) => Read(a, 4);

    public void Write8(uint a, byte v) => Write(a, v, 1);
    public void Write16(uint a, ushort v) => Write(a, v, 2);
    public void Write32(uint a, uint v) => Write(a, v, 4);

    /// <summary>I/O access from the CPU core. RAM and ROM are handled directly in C.</summary>
    internal uint ReadIo(uint address, int size) =>
        _devices[(address - MemoryMap.IoBase) >> 16]?.Read(address & (MemoryMap.IoBlockSize - 1), size) ?? 0;

    internal void WriteIo(uint address, uint value, int size) =>
        _devices[(address - MemoryMap.IoBase) >> 16]?.Write(address & (MemoryMap.IoBlockSize - 1), value, size);

    private uint Read(uint address, int size)
    {
        if (address <= MemoryMap.RamSize - (uint)size)
            return BigEndianMemory.Read(Ram, (int)address, size);

        if (address >= MemoryMap.RomBase && address - MemoryMap.RomBase <= MemoryMap.RomSize - (uint)size)
            return BigEndianMemory.Read(Rom, (int)(address - MemoryMap.RomBase), size);

        if (address >= MemoryMap.IoBase)
            return ReadIo(address, size);

        return 0;
    }

    private void Write(uint address, uint value, int size)
    {
        if (address <= MemoryMap.RamSize - (uint)size)
        {
            BigEndianMemory.Write(Ram, (int)address, value, size);
            Written.Touch(address, size);
            return;
        }

        if (address >= MemoryMap.IoBase)
            WriteIo(address, value, size);

        // ROM and unused areas ignore writes.
    }
}

/// <summary>
/// The RAM's pages that were written since they were last looked at, a byte for each 4 KB page:
/// set by the CPU core in C as it writes, and by what else writes the RAM (the blitter, the sound's
/// tap, the host's calls) with <see cref="Touch"/>. <see cref="All"/>: all of it may have changed (a
/// state loaded, a hard reset). Rewinding (<see cref="Rewind"/>) looks only at those pages.
/// </summary>
public sealed class RamPages
{
    public const int Shift = 12;
    public const int Size = 1 << Shift;
    public const int Count = (int)(MemoryMap.RamSize >> Shift);

    /// <summary>A byte a page, non-zero when written (pinned: the CPU core in C sets them).</summary>
    public byte[] Map { get; } = GC.AllocateArray<byte>(Count, pinned: true);

    /// <summary>All of the RAM may have changed.</summary>
    public bool All { get; set; }

    /// <summary>The bytes from <paramref name="address"/>, <paramref name="length"/> of them, written.</summary>
    public void Touch(long address, long length)
    {
        if (length <= 0) return;
        var first = Math.Max(0, address) >> Shift;
        var last = Math.Min(MemoryMap.RamSize - 1, address + length - 1) >> Shift;
        for (var p = first; p <= last; p++) Map[p] = 1;
    }

    public void Clear()
    {
        Array.Clear(Map);
        All = false;
    }
}

/// <summary>Big endian access to a byte array, the way the 68k sees memory.</summary>
internal static class BigEndianMemory
{
    public static uint Read(byte[] mem, int offset, int size) => size switch
    {
        1 => mem[offset],
        2 => BinaryPrimitives.ReadUInt16BigEndian(mem.AsSpan(offset)),
        _ => BinaryPrimitives.ReadUInt32BigEndian(mem.AsSpan(offset)),
    };

    public static void Write(byte[] mem, int offset, uint value, int size)
    {
        switch (size)
        {
            case 1: mem[offset] = (byte)value; break;
            case 2: BinaryPrimitives.WriteUInt16BigEndian(mem.AsSpan(offset), (ushort)value); break;
            default: BinaryPrimitives.WriteUInt32BigEndian(mem.AsSpan(offset), value); break;
        }
    }
}
