using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class ProfilerTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    [Fact]
    public void The_profiler_counts_every_cycle_by_instruction()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:
            .frame: bsr     busy
                    rom     ROM_WAITVBL
                    bra.s   .frame
            busy:   move.l  #20000,d0
            .loop:  subq.l  #1,d0
                    bne.s   .loop
                    rts
            """, "busy.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-prof").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "busy.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "busy.n68";
            m.Reset();
            for (var i = 0; i < 5; i++) m.RunFrame();

            var profiler = m.StartProfiler(0x100000, (uint)program.TextSize);
            for (var i = 0; i < 60; i++) m.RunFrame();
            var s = profiler.Take();

            Assert.Equal(60, s.Frames);
            // Every cycle of the 60 frames is somewhere (a frame's start may carry a few over)
            Assert.InRange((double)s.Total / (60L * Timing.CyclesPerFrame), 0.99, 1.01);
            // The loop's two instructions take nearly all the program's time, the same each
            var loop = 0x100000u + (uint)program.Symbols["busy"] + 6;
            var subq = s.Cycles[Array.IndexOf(s.Addresses, loop)];
            var bne = s.Cycles[Array.IndexOf(s.Addresses, loop + 2)];
            Assert.True((double)(subq + bne) / s.Program > 0.99);
            Assert.Equal(0UL, subq % (60 * 20000));                // the same for every round
            // The rest of the frame the CPU waits for the vertical blank
            Assert.True(s.Wait > s.Program);

            // A second sample counts from 0 again; stopped, nothing more is counted
            for (var i = 0; i < 10; i++) m.RunFrame();
            Assert.Equal(10, profiler.Take().Frames);
            m.StopProfiler();
            for (var i = 0; i < 10; i++) m.RunFrame();
            Assert.Empty(profiler.Take().Addresses);

            // Breakpoints still stop the program while it is profiled
            profiler = m.StartProfiler(0x100000, (uint)program.TextSize);
            m.SetBreakpoints([loop + 2]);
            Assert.True(m.Run());
            Assert.Equal(loop + 2, m.Cpu[CpuRegister.PC]);
            m.SetBreakpoints([]);
            while (m.Run()) { }
            Assert.Contains(loop, profiler.Take().Addresses);
            m.StopProfiler();
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
