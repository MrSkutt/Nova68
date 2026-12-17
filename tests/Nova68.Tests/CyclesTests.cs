using Nova68.Assembler;
using Nova68.Core;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The editor's cycles of the lines chosen: its table (tools/make_cycles.py, from Musashi's)
/// against what the CPU counts as it runs them, through the profiler.</summary>
[Collection(nameof(CpuCollection))]
public class CyclesTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    [Fact]
    public void The_lines_cycles_are_those_the_CPU_takes_to_run_them()
    {
        const string source = """
                    include "nova68.i"
                    text
            start:
            .frame: bsr     work
                    rom     ROM_WAITVBL
                    bra.s   .frame
            work:   lea     buf,a0
            ; ── from here …
                    nop
                    moveq   #12,d0
                    move.l  d0,d1
                    move.l  (a0)+,d2
                    move.w  d1,(a0)
                    add.l   d1,d0
                    mulu.w  d1,d0
                    moveq   #3,d1
                    divu.w  d1,d0
                    swap    d0
                    ext.l   d0
                    lsl.l   #2,d0
                    btst    #3,d0
                    tst.l   d2
                    cmp.l   d1,d0
                    lea     4(a0),a1
                    movem.l d0-d3/a0,-(sp)
                    movem.l (sp)+,d0-d3/a0
                    clr.l   d3
            ; ── … to here
                    rts
                    data
            buf:    dc.l    1,2,3,4
            """;
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var file = Path.GetFullPath("cycles.s");
        var program = M68kAssembler.AssembleText(source, file, options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var lines = source.Split('\n');
        var from = Array.FindIndex(lines, l => l.Contains("from here")) + 2;
        var to = Array.FindIndex(lines, l => l.Contains("to here"));                 // (lines from 1)

        var dir = Directory.CreateTempSubdirectory("nova68-cycles").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "cycles.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "cycles.n68";
            m.Reset();
            for (var i = 0; i < 5; i++) m.RunFrame();
            var profiler = m.StartProfiler(0x100000, (uint)program.TextSize);
            for (var i = 0; i < 20; i++) m.RunFrame();
            var s = profiler.Take();
            m.StopProfiler();

            ulong Ran(long address) => s.Cycles[Array.IndexOf(s.Addresses, 0x100000u + (uint)address)];
            var addresses = program.Lines.Where(l => l.Line >= from && l.Line <= to && l.File == file).Select(l => l.Address).Distinct().ToList();
            Assert.Equal(to - from + 1, addresses.Count);
            var times = Ran(addresses[0]) / (ulong)Cycles.Of(0x4E71);                  // (nop: how many times it ran)
            Assert.InRange(times, 19UL, 21UL);
            var image = program.Output.AsSpan(28);
            foreach (var a in addresses)                                                 // each, as the table has it
            {
                var op = System.Buffers.Binary.BinaryPrimitives.ReadUInt16BigEndian(image[(int)a..]);
                var count = Cycles.OfLines(program, file, program.Lines.First(l => l.Address == a && l.File == file).Line,
                    program.Lines.First(l => l.Address == a && l.File == file).Line, n => lines[n - 1])!;
                Assert.True(Ran(a) == times * (ulong)count.Cycles, $"{lines[program.Lines.First(l => l.Address == a).Line - 1].Trim()} (${op:X4}): ran {Ran(a) / times}, counted {count.Cycles}");
            }
            var all = Cycles.OfLines(program, file, from, to, n => lines[n - 1])!;      // and all of them, as the status bar says
            Assert.Equal(to - from + 1, all.Instructions);
            Assert.Equal(addresses.Aggregate(0UL, (sum, a) => sum + Ran(a)), times * (ulong)all.Cycles);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_macro_is_counted_with_its_instructions_data_in_the_code_left_out()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var file = Path.GetFullPath("macro.s");
        const string source = "        include \"nova68.i\"\n        text\n        rom     ROM_WAITVBL\n        dc.w    $4E71\n        nop\n";
        var program = M68kAssembler.AssembleText(source, file, options);
        var lines = source.Split('\n');
        var count = Cycles.OfLines(program, file, 3, 5, n => lines[n - 1])!;
        Assert.Equal(3, count.Instructions);                                             // moveq, trap, nop: not the dc.w
        Assert.Equal(Cycles.Of(0x7006) + Cycles.Of(0x4E41) + Cycles.Of(0x4E71), count.Cycles);
        Assert.Contains("3 lines: 3 instructions", Cycles.Say(count, 3));
    }
}
