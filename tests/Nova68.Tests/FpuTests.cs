using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The 68881/68882 transcendental instructions, which Musashi lacked.</summary>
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
}
