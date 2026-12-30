using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The 68881/68882 transcendental instructions, which Musashi lacked, and FMOVEM, which it had wrong.</summary>
[Collection(nameof(CpuCollection))]
public class FpuTests
{
    private static double Run(string op, double x)
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        var r = M68kAssembler.AssembleText($"""
                    org     $100000
                    fmove.d #{x.ToString("R", System.Globalization.CultureInfo.InvariantCulture)},fp1
                    {op}.x  fp1,fp0
                    fmove.d fp0,$200000
            done:   bra.s   done
            """, "fpu.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;
        m.RunFrame();
        return BitConverter.Int64BitsToDouble((long)((ulong)m.Bus.Read32(0x200000) << 32 | m.Bus.Read32(0x200004)));
    }

    [Theory]
    [InlineData("fetox", 1.0, Math.E)]
    [InlineData("flogn", Math.E, 1.0)]
    [InlineData("flog10", 1000.0, 3.0)]
    [InlineData("flog2", 8.0, 3.0)]
    [InlineData("ftentox", 2.0, 100.0)]
    [InlineData("ftwotox", 10.0, 1024.0)]
    [InlineData("ftan", 0.7853981633974483, 1.0)]
    [InlineData("fatan", 1.0, 0.7853981633974483)]
    [InlineData("fasin", 1.0, 1.5707963267948966)]
    [InlineData("facos", 1.0, 0.0)]
    [InlineData("fsinh", 0.0, 0.0)]
    [InlineData("fcosh", 0.0, 1.0)]
    [InlineData("ftanh", 0.0, 0.0)]
    [InlineData("fetoxm1", 0.0, 0.0)]
    [InlineData("flognp1", 0.0, 0.0)]
    [InlineData("fgetman", 12.0, 1.5)]
    [InlineData("fint", 350000000000000.4, 350000000000000.0)]
    [InlineData("fintrz", -1e12 - 0.75, -1e12)]
    [InlineData("fint", 2.5, 2.0)]
    public void Computes(string op, double x, double expected)
    {
        Assert.Equal(expected, Run(op, x), 12);
    }

    /// <summary>How the FPU rounds is a program's until the machine is reset, and goes with a machine's state.</summary>
    [Fact]
    public void How_it_rounds_is_forgotten_by_a_reset_and_kept_in_a_state()
    {
        const long near = 0x3FD5555555555555, up = near + 1;                    // a third
        static long Third(Machine m, string first = "")
        {
            var r = M68kAssembler.AssembleText($"""
                        org     $100000
                        {first}
                        fmove.d #1,fp0
                        fdiv.d  #3,fp0
                        fmove.d fp0,$200000
                done:   bra.s   done
                """, "fpu.s", new AssemblerOptions { Format = OutputFormat.Raw });
            Assert.True(r.Success, string.Join("\n", r.Errors));
            r.Output.CopyTo(m.Bus.Ram, 0x100000);
            m.Cpu[CpuRegister.PC] = 0x100000;
            m.RunFrame();
            return (long)m.Bus.Read32(0x200000) << 32 | m.Bus.Read32(0x200004);
        }
        static Machine New()
        {
            var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Reset();
            for (var i = 0; i < 3; i++) m.RunFrame();
            return m;
        }
        byte[] rounded, plain;
        using (var m = New())
        {
            plain = m.Cpu.SaveState();
            Assert.Equal(near, Third(m));
            Assert.Equal(up, Third(m, "fmove.l #$30,fpcr"));
            Assert.Equal(up, Third(m));
            rounded = m.Cpu.SaveState();
            m.Cpu.LoadState(plain);
            Assert.Equal(near, Third(m));
            m.Cpu.LoadState(rounded);
            Assert.Equal((0x30u, up), (m.Cpu.Fpcr, Third(m)));
            m.Reset();
            Assert.Equal(0u, m.Cpu.Fpcr);
            for (var i = 0; i < 3; i++) m.RunFrame();
            Assert.Equal(near, Third(m));
            Third(m, "fmove.l #$30,fpcr");
        }
        using (var m = New()) Assert.Equal(near, Third(m));                     // another machine: its own
    }

    /// <summary>
    /// A program run with fp0–fp7 = 10–17; a0 = $200100, a1 = $200000. Returns the machine's memory from $200000 on
    /// as the numbers there, 12 bytes each, and a0 after it.
    /// </summary>
    private static (double[] At, uint A0, Machine M) Several(string source)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        for (var i = 0u; i < 0x400; i++) m.Bus.Ram[0x200000 + i] = 0;
        var load = string.Concat(Enumerable.Range(0, 8).Select(i => $"        fmove.l #{10 + i},fp{i}\n"));
        var r = M68kAssembler.AssembleText("        org     $100000\n" + load + "        lea     $200060,a0\n        lea     $200000,a1\n"
            + source + "\ndone:   bra.s   done\n", "fpu.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;
        m.RunFrame();
        double Extended(uint at)
        {
            var e = (int)(m.Bus.Read32(at) >> 16);
            var f = (ulong)m.Bus.Read32(at + 4) << 32 | m.Bus.Read32(at + 8);
            return f == 0 ? 0 : (e >= 0x8000 ? -1 : 1) * Math.ScaleB(f, (e & 0x7FFF) - 16383 - 63);
        }
        return (Enumerable.Range(0, 16).Select(i => Extended(0x200000 + (uint)i * 12)).ToArray(), m.Cpu[CpuRegister.A0], m);
    }

    // FP0 at the lowest address, whichever the mode; -(a0) from $200060 is eight registers down to $200000
    [Theory]
    [InlineData("fmovem.x fp0-fp3,(a1)", 0, 0x200060)]
    [InlineData("fmovem.x fp0-fp3,24(a1)", 2, 0x200060)]
    [InlineData("fmovem.x fp0-fp3,$200000", 0, 0x200060)]
    [InlineData("moveq #12,d1\n fmovem.x fp0-fp3,(a1,d1.l)", 1, 0x200060)]
    [InlineData("fmovem.x fp0-fp3,-(a0)", 4, 0x200030)]
    public void Several_registers_are_stored_one_after_another(string op, int first, uint a0)
    {
        var (at, after, m) = Several("        " + op);
        using (m)
        {
            Assert.Equal([10, 11, 12, 13], at[first..(first + 4)]);
            Assert.Equal(4, at.Count(x => x != 0));
            Assert.Equal(a0, after);
        }
    }

    [Theory]
    [InlineData("lea $200000,a0\n fmovem.x (a0)+,fp4/fp6", 0x200018)]
    [InlineData("fmovem.x (a1),fp4/fp6", 0x200060)]
    [InlineData("fmovem.x $200000,fp4/fp6", 0x200060)]
    [InlineData("moveq #$0A,d0\n dc.w $F211,$D800", 0x200060)]         // fmovem.x (a1),d0: the list in d0
    public void Several_registers_are_read_one_after_another(string op, uint a0)
    {
        var (at, after, m) = Several($"""
                    fmove.x fp1,(a1)
                    fmove.x fp2,12(a1)
                    {op}
                    lea     $2000A0,a2
                    fmove.x fp4,$200090
                    fmove.x fp5,$20009C
                    fmove.x fp6,$2000A8
            """);
        using (m)
        {
            Assert.Equal([11, 15, 12], at[12..15]);
            Assert.Equal(a0, after);
        }
    }

    [Theory]
    [InlineData("fmovem.l fpcr/fpsr,(a1)", 0u, 0x200060u)]
    [InlineData("fmovem.l fpcr/fpsr,-(a0)", 0x58u, 0x200058u)]
    public void The_control_registers_are_stored_one_after_another(string op, uint first, uint a0)
    {
        var (_, after, m) = Several($"        fmove.l #$20,fpcr\n        fmove.l #$01000000,fpsr\n        {op}");
        using (m)
        {
            Assert.Equal(0x20u, m.Bus.Read32(0x200000 + first));
            Assert.Equal(0x01000000u, m.Bus.Read32(0x200004 + first));
            Assert.Equal(a0, after);
        }
    }
}
