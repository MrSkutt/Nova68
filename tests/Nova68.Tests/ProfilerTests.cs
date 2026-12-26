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
    public void The_raster_shows_the_frame_line_by_line_in_the_order_the_routines_ran()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:
            .frame: rom     ROM_WAITVBL
                    bsr     first
                    bsr     second
                    bra.s   .frame
            first:  move.l  #9000,d0
            .loop:  subq.l  #1,d0
                    bne.s   .loop
                    rts
            second: move.l  #27000,d0
            .loop:  subq.l  #1,d0
                    bne.s   .loop
                    rts
            """, "raster.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-raster").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "raster.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "raster.n68";
            m.Reset();
            for (var i = 0; i < 5; i++) m.RunFrame();
            var profiler = m.StartProfiler(0x100000, (uint)program.TextSize);
            Assert.Null(profiler.Take().Raster);                                        // (no frame has ended yet)
            for (var i = 0; i < 3; i++) m.RunFrame();
            var sample = profiler.Take();
            var raster = sample.Raster!;
            m.StopProfiler();
            Assert.Equal(Profiler.Lines, raster.Length);

            uint At(string label) => 0x100000u + (uint)program.Symbols[label];
            string Of(uint pc) => pc == Profiler.Waiting ? "wait" : pc >= MemoryMap.RomBase ? "rom" : pc < At("second") ? (pc < At("first") ? "start" : "first") : "second";
            var runs = new List<(string Name, int Lines)>();
            foreach (var pc in raster)
                if (runs.Count > 0 && runs[^1].Name == Of(pc)) runs[^1] = (runs[^1].Name, runs[^1].Lines + 1);
                else runs.Add((Of(pc), 1));
            var order = runs.Where(r => r.Lines > 2).Select(r => r.Name).ToList();
            Assert.Equal(["first", "second", "wait"], order);                           // in the order they ran: first, second, then waiting
            var first = runs.Where(r => r.Name == "first").Sum(r => r.Lines);
            var second = runs.Where(r => r.Name == "second").Sum(r => r.Lines);
            Assert.InRange((double)second / first, 2.6, 3.4);                           // three times as long
            var lines = (double)sample.Program / sample.Frames / (Timing.CyclesPerFrame / Profiler.Lines);   // as many lines as the program's cycles fill
            Assert.InRange(first + second, lines - 3, lines + 3);
        }
        finally { Directory.Delete(dir, true); }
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

    [Fact]
    public void The_ROMs_routines_have_their_names_from_its_source_beside_the_editor()
    {
        // As the editor finds it: the source copied beside it, assembled to the very ROM the machine runs
        var map = Nova68.Editor.RomMap.Build(Path.Combine(AppContext.BaseDirectory, "rom", "nova68.s"), Path.Combine(AppContext.BaseDirectory, "sdk"));
        Assert.NotNull(map);
        Assert.Equal("start", map.RoutineAt(MemoryMap.RomBase + 0x20));
        var rom = Nova68.Assembler.M68kAssembler.AssembleFile(Path.Combine(AppContext.BaseDirectory, "rom", "nova68.s"),
            new Nova68.Assembler.AssemblerOptions { Format = Nova68.Assembler.OutputFormat.Raw, IncludePaths = { Path.Combine(AppContext.BaseDirectory, "sdk") } });
        var music = (uint)rom.Symbols["music_tick"];
        Assert.Equal("music_tick", map.RoutineAt(music));
        Assert.Equal("music_tick", map.RoutineAt(music + 6));          // (within it)
        Assert.Null(Nova68.Editor.RomMap.Build(Path.Combine(AppContext.BaseDirectory, "rom", "gone.s"), Path.Combine(AppContext.BaseDirectory, "sdk")));
    }
}
