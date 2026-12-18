using Nova68.Assembler;
using Nova68.Core;
using Nova68.Editor;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>The tests of a program's own routines: ; test: … above a routine's label, run in a machine of their
/// own (nova68-asm --test, the editor's Run Tests), and followed in the debugger (Debug the Test).</summary>
[Collection(nameof(CpuCollection))]
public class RoutineTestsTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(dir!.FullName, "Nova68.slnx"))) dir = dir.Parent;
        return dir.FullName;
    }

    private const string Source = """
                include "nova68.i"
                text
        ; tests keep: d2-d7/a2-a6
        ; tests from: ready
        start:  move.w  #99,count               ; (set up before the tests: they start at ready)
        ready:  rts

        ; test: d0=7 d1=6 => d0=42
        ; test: d0=-3 d1=5 => d0=-15 cycles<=100
        ; test: d0.w=-3 d1.w=5 => d0.w=-15
        ; test: d0=7 d1=6 => d0=41
        mul16:  muls.w  d1,d0
                rts

        ; test: a0="hello" => d0=5 a0=a0
        ; test: a0="" => d0=0
        strlen: move.l  a0,a1
        .loop:  tst.b   (a1)+
                bne.s   .loop
                move.l  a1,d0
                sub.l   a0,d0
                subq.l  #1,d0
                rts

        ; test: a0="abc" a1=ds.b(4) => (a1)="ABC" a1=a1+4
        ; test: a0="abc" a1=ds.b(3) => (a1)="ABC"
        ; test: a0="abc" a1=ds.b(4) => (a1)="ABD"
        upper:  move.b  (a0)+,d0
                cmp.b   #'a',d0
                blo.s   .put
                cmp.b   #'z',d0
                bhi.s   .put
                sub.b   #32,d0
        .put:   move.b  d0,(a1)+
                bne.s   upper
                rts

        ; test: d0=10 d1=2 => d0=5 z=0
        ; test: d0=10 d1=0 => d0=0
        div:    divu.w  d1,d0
                ext.l   d0
                rts

        ; test: => d0.w=99 (count).w=99 (table+2).w=20
        ; test: => cycles<=1000
        count0: moveq   #0,d0
                move.w  count,d0
                rts

        ; test: d0=1 => d0=1
        spoils: moveq   #1,d3
                rts

        ; test: =>
        forever: bra.s  forever

        ; test: d0=1 =>
        pop:    addq.l  #4,sp
                rts

        ; test: x=1 d0=5 d1=7 => d1=13 x=0 c=0
        ; test: x=0 d0=5 d1=7 => d1=12
        addx:   addx.l  d0,d1
                rts

        ; test: a1=ds.w(2) => (a1)=dc.w(1,-2) (a1).l=$0001FFFE
        words:  move.w  #1,(a1)+
                move.w  #-2,(a1)+
                rts

        ; test strlen: a0=dc.b("hi",0) => d0=2
        ; test: => (nowhere).w=1
        ; test: d0=dc.b(300)
        ; test: => (a1)="x"
        nothing: rts

                data
        table:  dc.w    10,20,30
                bss
        count:  ds.w    1
        """;

    private static AssemblyResult Program(string dir, string source = Source)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var path = Path.Combine(dir, "routines.s");
        File.WriteAllText(path, source);
        var program = M68kAssembler.AssembleFile(path, options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        return program;
    }

    [Fact]
    public void The_tests_are_read_from_the_comments_above_the_labels()
    {
        var set = RoutineTests.Find("x.s", Source.Split('\n'));
        Assert.Equal("ready", set.From);
        Assert.Equal(4, set.FromLine);
        var mul = set.Tests.Where(t => t.Routine == "mul16").ToList();
        Assert.Equal(4, mul.Count);
        Assert.Equal(("d0=7 d1=6", "d0=42"), (mul[0].Given, mul[0].Expected));
        Assert.Equal(RoutineTests.RegisterList("d2-d7/a2-a6"), mul[0].Keeps);
        Assert.Equal("d2-d7/a2-a6", RoutineTests.RegisterNames(mul[0].Keeps));
        Assert.Contains(set.Tests, t => t.Routine == "strlen" && t.Text == "a0=dc.b(\"hi\",0) => d0=2");   // named, anywhere
        Assert.Equal(set.Tests.Select(t => t.Line).Order(), set.Tests.Select(t => t.Line));

        // Not above a label: told so; a local label with its global one
        var stray = RoutineTests.Find("y.s", ["; test: d0=1", "        rts", "glob:   nop", "; test: d0=2", ".loc:   rts"]);
        Assert.Contains("just above the label", stray.Tests[0].Error);
        Assert.Equal("glob.loc", stray.Tests[1].Routine);
    }

    [Fact]
    public void Each_routine_is_called_as_its_test_says_and_what_it_did_is_looked_at()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-routines").FullName;
        try
        {
            var program = Program(dir);
            var set = RoutineTests.Find(program);
            var results = RoutineRunner.Run(program, set).ToList();
            Assert.Equal(set.Tests.Count, results.Count);
            string? Failure(int line) => results.Single(r => r.Test.Line == line) is var r && r.Passed ? null : string.Join(" | ", r.Failures);
            int Line(string text) => set.Tests.First(t => t.Text == text).Line;

            Assert.Null(Failure(Line("d0=7 d1=6 => d0=42")));
            var mul = results.Single(r => r.Test.Text == "d0=7 d1=6 => d0=42");
            Assert.Equal(2, mul.Instructions);                                     // muls, rts
            Assert.Equal("d0", mul.Changed);
            Assert.True(mul.Cycles is > 0 and < 100);
            Assert.Null(Failure(Line("d0=-3 d1=5 => d0=-15 cycles<=100")));
            Assert.Null(Failure(Line("d0.w=-3 d1.w=5 => d0.w=-15")));             // (the high words not given: muls.w reads none)
            Assert.Equal("d0 is $0000002A (42), not $00000029 (41)", Failure(Line("d0=7 d1=6 => d0=41")));

            Assert.Null(Failure(Line("a0=\"hello\" => d0=5 a0=a0")));
            Assert.Null(Failure(Line("a0=\"\" => d0=0")));
            Assert.Null(Failure(Line("a0=\"abc\" a1=ds.b(4) => (a1)=\"ABC\" a1=a1+4")));
            Assert.Equal("it wrote past the end of the memory given by a1=ds.b(3)", Failure(Line("a0=\"abc\" a1=ds.b(3) => (a1)=\"ABC\"")));
            Assert.Equal("(a1) is \"ABC\" (41 42 43 00), not \"ABD\" (41 42 44 00)", Failure(Line("a0=\"abc\" a1=ds.b(4) => (a1)=\"ABD\"")));

            Assert.Null(Failure(Line("d0=10 d1=2 => d0=5 z=0")));
            var zero = results.Single(r => r.Test.Text == "d0=10 d1=0 => d0=0");
            var divu = program.Lines.First(l => l.Address == program.Symbols["div"]).Line;
            Assert.Equal($"a division by zero at line {divu}", Failure(zero.Test.Line));
            Assert.Equal(divu, zero.WhereLine);

            // From "tests from: ready": the program's setting up done first; the registers it is to keep
            Assert.Null(Failure(Line("=> d0.w=99 (count).w=99 (table+2).w=20")));
            Assert.StartsWith("it changed d3 ($DEADBEEF → $00000001), which it is to keep (d2-d7/a2-a6)", Failure(Line("d0=1 => d0=1")));
            Assert.Null(Failure(Line("=> cycles<=1000")));

            Assert.StartsWith("it had not returned after 2 s of the machine's time: it was at line", Failure(Line("=>")));
            Assert.Equal("it took 4 bytes more off the stack than it put on", Failure(Line("d0=1 =>")));
            Assert.Null(Failure(Line("x=1 d0=5 d1=7 => d1=13 x=0 c=0")));
            Assert.Null(Failure(Line("x=0 d0=5 d1=7 => d1=12")));
            Assert.Null(Failure(Line("a1=ds.w(2) => (a1)=dc.w(1,-2) (a1).l=$0001FFFE")));
            Assert.Null(Failure(Line("a0=dc.b(\"hi\",0) => d0=2")));

            // What cannot be run as written
            Assert.Equal("(nowhere).w=1: nowhere is not known in the program", Failure(Line("=> (nowhere).w=1")));
            Assert.Equal("d0=dc.b(300): 300 does not fit in a byte", Failure(Line("d0=dc.b(300)")));
            Assert.StartsWith("(a1)=\"x\": a1 is not given, so it points nowhere", Failure(Line("=> (a1)=\"x\"")));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editors_process_tells_each_result_as_a_line_it_reads_back()
    {
        var test = new RoutineTest("/a/b.s", 3, "mul16", "d0=7 d1=6 => d0=41", 0x7CFC);
        var line = DebugJson.Write(new RoutineTestMessage(Result: new RoutineResult(test, ["d0 is $0000002A (42), not $00000029 (41)"], 37, 2, "d0")));
        var back = DebugJson.Read<RoutineTestMessage>(line)!.Result!;
        Assert.Equal(test, back.Test);
        Assert.False(back.Passed);
        Assert.Equal(["d0 is $0000002A (42), not $00000029 (41)"], back.Failures);
        Assert.Equal((37L, 2L, "d0"), (back.Cycles, back.Instructions, back.Changed));
    }

    [Fact]
    public void The_debugger_calls_the_routine_as_its_test_does_and_stops_as_it_returns()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-calltest").FullName;
        try
        {
            var program = Program(dir);
            File.WriteAllBytes(Path.Combine(dir, "routines.n68"), program.Output);
            using var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
            listener.Start();
            var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
            using var link = DebugLink.Connect($"127.0.0.1:{port}");
            using var editor = listener.AcceptTcpClient();
            var reader = new StreamReader(editor.GetStream());
            var writer = new StreamWriter(editor.GetStream()) { AutoFlush = true, NewLine = "\n" };
            void Send(DebugCommand c) => writer.WriteLine(DebugJson.Write(c));
            DebugEvent Next() => DebugJson.Read<DebugEvent>(reader.ReadLine()!)!;

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "routines.n68";
            var debugger = new MachineDebugger(m, link) { Rewind = new Rewind(m) };
            m.Reset();
            var start = RoutineRunner.LoadAddress + (uint)program.Symbols["ready"];
            Send(new DebugCommand("breakpoints", [start]));
            Send(new DebugCommand("continue"));
            Thread.Sleep(50);
            debugger.Poll();
            Assert.Equal("running", Next().Event);
            for (var i = 0; i < 120 && debugger.RunFrame(); i++) { }
            Assert.Equal(start, Next().State!.Pc);                               // (at the start of the tests)

            var set = RoutineTests.Find(program);
            var call = RoutineTests.Plan(set.Tests.First(t => t.Text.StartsWith("a0=\"hello\"")), program, RoutineRunner.LoadAddress, RoutineRunner.ScratchStart);
            Send(new DebugCommand("call", Data: DebugJson.Write(RoutineSetup.Of(call))));
            Thread.Sleep(50);
            debugger.Poll();
            var called = Next();
            Assert.Equal("call", called.Reason);
            Assert.Equal(RoutineRunner.LoadAddress + (uint)program.Symbols["strlen"], called.State!.Pc);
            Assert.Equal("hello", System.Text.Encoding.ASCII.GetString(Enumerable.Range(0, 5).Select(i => m.Bus.Read8(called.State.A[0] + (uint)i)).ToArray()));
            Assert.Equal(RoutineCall.Unset, called.State.D[0]);
            Assert.Equal(0x0700u, called.State.Sr & 0x0700);                      // (the interrupts held off)

            Send(new DebugCommand("step"));
            Thread.Sleep(50);
            debugger.Poll();
            Assert.Equal("step", Next().Reason);
            Send(new DebugCommand("continue"));
            Thread.Sleep(50);
            debugger.Poll();
            Assert.Equal("running", Next().Event);
            Assert.False(debugger.RunFrame());
            var back = Next();
            Assert.Equal("returned", back.Reason);
            Assert.Equal(RoutineRunner.Landing, back.State!.Pc);
            Assert.Equal(5u, back.State.D[0]);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_tests_coverage_is_the_lines_of_their_routines_they_ran()
    {
        const string source = """
                    include "nova68.i"
            start:  rom     ROM_EXIT
            ; test: d0=5 => d0=5
            ; test: d0=-3 => d0=3
            absval: tst.l   d0
                    bpl.s   .done
                    neg.l   d0
            .done:  rts
                    dc.b    "not code",0
                    even
            ; test: d0=0 => d0=1
            clamp:  tst.l   d0
                    bne.s   .big
                    moveq   #1,d0
                    rts
            .big:   cmp.l   #100,d0
                    ble.s   .ok
                    moveq   #100,d0
            .ok:    rts
            untested:
                    moveq   #7,d0
                    rts
            """;
        var dir = Directory.CreateTempSubdirectory("nova68-coverage").FullName;
        try
        {
            var program = Program(dir, source);
            var set = RoutineTests.Find(program);
            var counts = GC.AllocateArray<ulong>((int)(program.TextSize / 2 + 1), pinned: true);
            Assert.All(RoutineRunner.Run(program, set, counts), r => Assert.True(r.Passed, r.ToString()));
            var coverage = RoutineCoverage.Of(program, set, counts);
            var file = Assert.Single(coverage.Files);
            Assert.EndsWith("routines.s", file.File);
            Assert.Equal([5, 6, 7, 8, 12, 13, 14, 15, 16, 17, 18, 19], file.Code);   // (not the data, nor untested)
            Assert.Equal([16, 17, 18, 19], file.NotRun);                             // clamp's .big: no test goes there
            Assert.Equal((12, 8), (coverage.Lines, coverage.Run));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_testing_example_passes_and_leaves_only_clamps_high_to_be_tested()
    {
        var source = Path.Combine(Root(), "HD", "examples", "asm", "testing", "testing.s");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleFile(source, options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var set = RoutineTests.Find(program);
        Assert.Equal("ready", set.From);
        var counts = GC.AllocateArray<ulong>((int)(program.TextSize / 2 + 1), pinned: true);
        var results = RoutineRunner.Run(program, set, counts).ToList();
        Assert.Equal(16, results.Count);
        Assert.All(results, r => Assert.True(r.Passed, r.ToString()));
        var notRun = Assert.Single(Assert.Single(RoutineCoverage.Of(program, set, counts).Files).NotRun);
        Assert.StartsWith(".high:", File.ReadAllLines(source)[notRun - 1]);
    }
}
