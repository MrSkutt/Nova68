using System.Buffers.Binary;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The packer (<see cref="ProgramPacker"/>): a program squeezed, with a 68k unpacker in front of it.</summary>
[Collection(nameof(CpuCollection))]
public class PackerTests
{
    private const uint Base = 0x100000;

    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Fact]
    public void What_is_squeezed_comes_back_as_it_was()
    {
        var random = new Random(68);
        var noise = new byte[70000];
        random.NextBytes(noise);
        var text = System.Text.Encoding.ASCII.GetBytes(string.Concat(Enumerable.Repeat("the keep is awake, the keep is dark; ", 3000)));
        var program = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", "asm", "darkcorners", "darkcorners.n68"));
        foreach (var data in new[] { [], [1, 2, 3], new byte[100000], noise, text, program, [.. Enumerable.Range(0, 300).Select(i => (byte)(i % 3))] })
        {
            var packed = ProgramPacker.Compress(data);
            Assert.Equal(data, ProgramPacker.Decompress(packed, data.Length));
            var tight = ProgramPacker.CompressTight(data);
            Assert.Equal(data, ProgramPacker.DecompressTight(tight, data.Length));
            if (data.Length > 1000) Assert.True(tight.Length <= packed.Length * 101 / 100 + 8, $"{tight.Length} against {packed.Length}");
        }
        Assert.True(ProgramPacker.CompressTight(new byte[100000]).Length < 16);
        Assert.True(ProgramPacker.CompressTight(program).Length < ProgramPacker.Compress(program).Length * 9 / 10);
        Assert.True(ProgramPacker.Compress(new byte[100000]).Length < 500);
        Assert.True(ProgramPacker.Compress(text).Length < text.Length / 20);
        Assert.True(ProgramPacker.Compress(noise).Length < noise.Length * 101 / 100);
    }

    [Theory]
    [InlineData("asm/darkcorners/darkcorners.n68")]
    [InlineData("asm/wick/wick.n68")]
    [InlineData("basic/speech.n68")]
    [InlineData("asm/littlehours/littlehours.n68")]
    public void A_packed_program_unpacks_itself_and_starts_as_it_would_have(string name)
    {
        foreach (var mode in new[] { PackMode.Fast, PackMode.Tight })
            Unpacks(name, mode);
    }

    private static void Unpacks(string name, PackMode mode)
    {
        var program = File.ReadAllBytes(Path.Combine(Root(), "HD", "examples", name));
        var packed = ProgramPacker.Pack(program, mode);
        if (program.Length <= ProgramPacker.TightMost)
            Assert.Equal(Math.Min(packed.Length, ProgramPacker.Pack(program, mode == PackMode.Fast ? PackMode.Tight : PackMode.Fast).Length),
                ProgramPacker.Pack(program).Length);                  // (Best: the smaller of them)
        Assert.True(packed.Length < program.Length * 9 / 10, $"{packed.Length} of {program.Length}");
        Assert.True(ProgramPacker.IsPacked(packed));
        Assert.False(ProgramPacker.IsPacked(program));
        Assert.Throws<InvalidDataException>(() => ProgramPacker.Pack(packed));

        var text = BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(2)) + BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(6));
        var bss = BinaryPrimitives.ReadInt32BigEndian(program.AsSpan(10));
        var (ram, registers) = AtStart(program, 1);
        var (again, packedRegisters) = AtStart(packed, 2);            // (the first time is the unpacker's start)
        Assert.Equal(ram.AsSpan(0, text + bss).ToArray(), again.AsSpan(0, text + bss).ToArray());
        Assert.Equal(registers, packedRegisters);
    }

    // The program run till it starts (its first instruction reached so many times): its memory then, and its registers
    private static (byte[] Ram, uint[] Registers) AtStart(byte[] program, int times)
    {
        var dir = Directory.CreateTempSubdirectory("pack").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "p.n68"), program);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "p.n68";
            m.Reset();
            m.SetBreakpoints([Base]);
            for (var hit = 0; hit < times; hit++)
            {
                var stopped = false;
                for (var i = 0; i < 2000 && !stopped; i++) stopped = m.Run();
                Assert.True(stopped, $"no start ({hit})");
                if (hit + 1 < times) { m.SetBreakpoints([]); m.Step(); m.SetBreakpoints([Base]); }
            }
            var registers = new[] { CpuRegister.D0, CpuRegister.D1, CpuRegister.A0, CpuRegister.A1, CpuRegister.A7 }.Select(r => m.Cpu[r]).ToArray();
            return (m.Bus.Ram.AsSpan((int)Base, (int)(m.Bus.Ram.Length - Base)).ToArray(), registers);
        }
        finally { Directory.Delete(dir, true); }
    }
}
