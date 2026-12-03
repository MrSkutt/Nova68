using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>En hårdvaruenhet som svarar på ett 64 kB-block i I/O-området.</summary>
public interface IDevice
{
    /// <summary>Läser ett register. <paramref name="offset"/> är relativ blockets start.</summary>
    uint Read(uint offset, int size);

    void Write(uint offset, uint value, int size);
}

/// <summary>
/// Minnesbussen: platt 32-bitars adressrymd, big endian som på 68k.
/// Okända adresser läses som 0 och skrivningar dit ignoreras.
/// </summary>
public sealed class Bus
{
    private readonly IDevice?[] _devices = new IDevice?[256];

    // Fästa (pinned) så att CPU-kärnan i C kan läsa och skriva dem direkt.
    public byte[] Ram { get; } = GC.AllocateArray<byte>((int)MemoryMap.RamSize, pinned: true);
    public byte[] Rom { get; } = GC.AllocateArray<byte>((int)MemoryMap.RomSize, pinned: true);

    public void Attach(uint baseAddress, IDevice device)
    {
        if (baseAddress < MemoryMap.IoBase || (baseAddress & (MemoryMap.IoBlockSize - 1)) != 0)
            throw new ArgumentException($"Ogiltig I/O-adress ${baseAddress:X8}", nameof(baseAddress));
        _devices[(baseAddress - MemoryMap.IoBase) >> 16] = device;
    }

    public void LoadRom(ReadOnlySpan<byte> image)
    {
        if (image.Length > Rom.Length)
            throw new ArgumentException("ROM-avbilden är större än 1 MB.", nameof(image));
        image.CopyTo(Rom);
    }

    public byte Read8(uint a) => (byte)Read(a, 1);
    public ushort Read16(uint a) => (ushort)Read(a, 2);
    public uint Read32(uint a) => Read(a, 4);

    public void Write8(uint a, byte v) => Write(a, v, 1);
    public void Write16(uint a, ushort v) => Write(a, v, 2);
    public void Write32(uint a, uint v) => Write(a, v, 4);

    /// <summary>I/O-åtkomst från CPU-kärnan. RAM och ROM hanteras direkt i C.</summary>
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
            return;
        }

        if (address >= MemoryMap.IoBase)
            WriteIo(address, value, size);

        // ROM och oanvända områden ignorerar skrivningar.
    }
}

/// <summary>Big endian-åtkomst i en bytearray, som 68k ser minnet.</summary>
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
