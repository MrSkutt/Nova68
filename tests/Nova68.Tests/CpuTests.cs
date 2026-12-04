using System.Buffers.Binary;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Musashi has global state, so CPU tests must not run in parallel.</summary>
[CollectionDefinition(nameof(CpuCollection), DisableParallelization = true)]
public class CpuCollection;

[Collection(nameof(CpuCollection))]
public class CpuTests
{
    private const uint Ssp = 0x0010_0000;
    private const uint CodeStart = MemoryMap.RomBase + 8;

    /// <summary>Builds a ROM with a header (SSP, PC) followed by the machine code, runs it and returns the machine.</summary>
    private static Machine Run(params ushort[] code)
    {
        var machine = new Machine();
        machine.LoadRom(BuildRom([.. code]));
        machine.Reset();
        machine.Cpu.Execute(1000);
        return machine;
    }

    private const ushort Halt = 0x60FE; // bra.s *

    [Fact]
    public void Reset_takes_ssp_and_pc_from_rom_header()
    {
        using var m = Run(Halt);
        Assert.Equal(Ssp, m.Cpu[CpuRegister.A7]);
        Assert.Equal(CodeStart, m.Cpu[CpuRegister.PC]);
        Assert.Equal(0x2700u, m.Cpu[CpuRegister.SR] & 0xFF00);
    }

    [Fact]
    public void Moveq_and_store_to_ram()
    {
        using var m = Run(
            0x702A,                         // moveq   #42,d0
            0x23C0, 0x0000, 0x1000,         // move.l  d0,$1000.l
            Halt);

        Assert.Equal(42u, m.Cpu[CpuRegister.D0]);
        Assert.Equal(42u, m.Bus.Read32(0x1000));
    }

    [Fact]
    public void Writes_to_io_reach_the_device()
    {
        var dev = new RecordingDevice();
        var rom = new List<ushort>
        {
            0x33FC, 0xABCD, 0xFF01, 0x0010, // move.w  #$abcd,$ff010010
            0x2039, 0xFF01, 0x0020,         // move.l  $ff010020,d0
            Halt,
        };

        using var m = new Machine();
        m.Bus.Attach(MemoryMap.VideoRegs, dev);
        m.LoadRom(BuildRom(rom));
        m.Reset();
        m.Cpu.Execute(1000);

        Assert.Equal((0x10u, 0xABCDu, 2), dev.LastWrite);
        Assert.Equal(0xDEADBEEFu, m.Cpu[CpuRegister.D0]);
    }

    [Fact]
    public void Has_68020_plus_instructions()
    {
        using var m = Run(
            0x203C, 0x0001, 0x86A0,         // move.l  #100000,d0
            0x223C, 0x0000, 0x0BB8,         // move.l  #3000,d1
            0x4C01, 0x0000,                 // mulu.l  d1,d0
            Halt);

        Assert.Equal(300_000_000u, m.Cpu[CpuRegister.D0]);
    }

    [Fact]
    public void Has_fpu()
    {
        using var m = Run(
            0x7015,                         // moveq   #21,d0
            0xF200, 0x4000,                 // fmove.l d0,fp0
            0xF200, 0x0022,                 // fadd.x  fp0,fp0
            0xF201, 0x6000,                 // fmove.l fp0,d1
            Halt);

        Assert.Equal(42u, m.Cpu[CpuRegister.D1]);
    }

    [Fact]
    public void Disassembles_code()
    {
        using var m = Run(0x702A, Halt);
        var (text, length) = m.Cpu.Disassemble(CodeStart);

        Assert.StartsWith("moveq", text);
        Assert.Equal(2, length);
    }

    [Fact]
    public void Only_one_cpu_at_a_time()
    {
        using var m = new Machine();
        Assert.Throws<InvalidOperationException>(() => new Cpu(new Bus()));
    }

    private static byte[] BuildRom(List<ushort> code)
    {
        var rom = new byte[8 + code.Count * 2];
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(0), Ssp);
        BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), CodeStart);
        for (var i = 0; i < code.Count; i++)
            BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), code[i]);
        return rom;
    }

    private sealed class RecordingDevice : IDevice
    {
        public (uint Offset, uint Value, int Size) LastWrite;
        public uint Read(uint offset, int size) => offset == 0x20 ? 0xDEADBEEF : 0;
        public void Write(uint offset, uint value, int size) => LastWrite = (offset, value, size);
    }
}
