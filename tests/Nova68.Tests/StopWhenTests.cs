using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Stop When: a condition the CPU's core tests before each instruction, stopping where it comes to hold (or a
/// value changes), right after the instruction that made it; the same answers as the debugger's own test.</summary>
[Collection(nameof(CpuCollection))]
public class StopWhenTests
{
    private const uint Org = 0x100000;

    private static (Machine M, IReadOnlyDictionary<string, long> Labels) Start(string source)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        var r = M68kAssembler.AssembleText($"        org     ${Org:X}\n" + source, "s.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, Org);
        m.Cpu[CpuRegister.PC] = Org;
        return (m, r.Symbols);
    }

    [Theory]
    [InlineData("d0 = 5")]
    [InlineData("d0 != 5")]
    [InlineData("d1.w = -1")]
    [InlineData("d1.w < 0")]
    [InlineData("d1 < 0")]
    [InlineData("d2 = -1")]
    [InlineData("d1.b = 255")]
    [InlineData("a1 >= $FF000000")]
    [InlineData("a7 >= $1000")]
    [InlineData("(a0).w = 42")]
    [InlineData("($200000).w = $2A")]
    [InlineData("(a0+4).w = -1")]
    [InlineData("4(a0).w < 0")]
    [InlineData("(a0+8).d = 2.5")]
    [InlineData("(a0+8).d > 3")]
    [InlineData("(-4+a0+8).b = $FF")]
    [InlineData("d0 > 4 and d0 < 6 or d1 = 0")]
    [InlineData("d0 = 4 or d0 = 6 and d0 = 5")]
    public void The_CPUs_core_tests_a_condition_as_the_debugger_does(string text)
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        m.Cpu[CpuRegister.D0] = 5;
        m.Cpu[CpuRegister.D1] = 0xFFFF;
        m.Cpu[CpuRegister.D2] = 0xFFFFFFFF;
        m.Cpu[CpuRegister.A0] = 0x200000;
        m.Cpu[CpuRegister.A1] = 0xFF000000;
        m.Bus.Ram[0x200000] = 0x00; m.Bus.Ram[0x200001] = 0x2A;
        m.Bus.Ram[0x200004] = 0xFF; m.Bus.Ram[0x200005] = 0xFF;
        System.Buffers.Binary.BinaryPrimitives.WriteDoubleBigEndian(m.Bus.Ram.AsSpan(0x200008), 2.5);
        var condition = BreakCondition.Parse(text);
        uint Register(string name) => name switch
        {
            "pc" => m.Cpu[CpuRegister.PC], "sr" => m.Cpu[CpuRegister.SR], "sp" => m.Cpu[CpuRegister.A7], "usp" => m.Cpu[CpuRegister.USP],
            _ => m.Cpu[(name[0] == 'd' ? CpuRegister.D0 : CpuRegister.A0) + (name[1] - '0')],
        };
        byte[] Peek(uint at, int n) => m.Bus.Ram.AsSpan((int)at, n).ToArray();
        var expected = condition.Holds(Register, Peek) ? 1 : 0;
        Assert.Equal(expected, m.Cpu.SetCondition(condition.Compile()));
        Assert.Equal(expected, m.Cpu.TestCondition());
        m.Cpu.SetCondition(null);
    }

    private const string Counter = """
        start:  moveq   #0,d0
        loop:   addq.l  #1,d0
                move.l  d0,d1
                lsr.l   #8,d1
                move.l  d1,count
        next:   nop
                bra.s   loop
        count:  dc.l    0
        """;

    [Fact]
    public void It_stops_right_after_the_instruction_that_makes_it_hold()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        Assert.Equal(0, m.Cpu.SetCondition(BreakCondition.Parse("d0 = 1232").Compile(), Org, (uint)labels["count"]));
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(((uint)labels["loop"] + 2, (uint)labels["loop"]), m.LastCondition);   // after the addq that made it
        Assert.Equal(1232u, m.Cpu[CpuRegister.D0]);
        Assert.Equal((uint)labels["loop"] + 2, m.Cpu[CpuRegister.PC]);
        m.LastCondition = null;

        // On: it holds still, then not, and does not come to hold again
        for (var i = 0; i < 3; i++) Assert.False(m.Run());
        Assert.Null(m.LastCondition);
        Assert.True(m.Cpu[CpuRegister.D0] > 1232);
        m.Cpu.SetCondition(null);
    }

    [Fact]
    public void A_value_that_changes_stops_it_after_the_write()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        var count = (uint)labels["count"];
        m.Cpu.SetCondition(BreakCondition.Parse($"(${count:X}).l changes").Compile(), Org, count);
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(((uint)labels["next"], (uint)labels["next"] - 6), m.LastCondition);   // after the move to it
        Assert.Equal(1u, m.Bus.Read32(count));
        Assert.Equal(256u, m.Cpu[CpuRegister.D0]);
        m.LastCondition = null;
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(2u, m.Bus.Read32(count));                                              // the next change
        Assert.Equal(512u, m.Cpu[CpuRegister.D0]);
        m.Cpu.SetCondition(null);
    }

    [Fact]
    public void Going_back_to_a_state_is_not_taken_for_a_change()
    {
        const string source = """
            start:  moveq   #0,d0
                    moveq   #0,d1
            loop:   addq.l  #1,d0
                    move.l  d0,d2
                    and.l   #255,d2
                    bne.s   loop
                    addq.l  #1,d1                   ; (each 256th time round)
                    bra.s   loop
            end:    nop
            """;
        var (m, labels) = Start(source);
        using var _ = m;
        m.Cpu[CpuRegister.D1] = 0;                              // (as the program sets it)
        m.Cpu.SetCondition(BreakCondition.Parse("d1 changes").Compile(), Org, (uint)labels["end"]);
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(256u, m.Cpu[CpuRegister.D0]);
        var back = m.Cpu.SaveState();
        m.LastCondition = null;
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(512u, m.Cpu[CpuRegister.D0]);
        m.LastCondition = null;
        m.Step();                                               // (on a step: it holds no longer)

        m.Cpu.LoadState(back);                                  // d1 1 again, from 2: not a change to stop for
        for (var i = 0; i < 20 && !m.Run(); i++) { }
        Assert.Equal(512u, m.Cpu[CpuRegister.D0]);
        Assert.Equal(2u, m.Cpu[CpuRegister.D1]);
        m.Cpu.SetCondition(null);
    }

    [Fact]
    public void Only_the_programs_own_code_is_tested_unless_it_is_asked_everywhere()
    {
        // A routine out of the range sets d0 to 1232 and back: not seen in the program's code …
        const string source = """
            start:  moveq   #0,d0
            loop:   bsr     away
                    addq.l  #1,d1
                    bra.s   loop
            end:    nop
            away:   move.l  d0,-(sp)                ; (past the end: out of the range)
                    move.l  #1232,d0
                    move.l  (sp)+,d0
                    rts
            """;
        var (m, labels) = Start(source);
        using var _ = m;
        var code = BreakCondition.Parse("d0 = 1232").Compile();
        m.Cpu.SetCondition(code, Org, (uint)labels["end"]);
        for (var i = 0; i < 3; i++) Assert.False(m.Run());
        Assert.Null(m.LastCondition);
        // … everywhere: in the routine
        m.Cpu.SetCondition(code);
        Assert.True(m.Run());
        Assert.Equal((uint)labels["away"] + 2, m.LastCondition?.By);
        m.Cpu.SetCondition(null);
    }

    [Fact]
    public void The_editor_sets_it_over_the_connection_and_is_told_where_it_came_to_hold()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        using var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        using var link = DebugLink.Connect($"127.0.0.1:{((System.Net.IPEndPoint)listener.LocalEndpoint).Port}");
        using var editor = listener.AcceptTcpClient();
        var reader = new StreamReader(editor.GetStream());
        var writer = new StreamWriter(editor.GetStream()) { AutoFlush = true, NewLine = "\n" };
        void Send(DebugCommand c) => writer.WriteLine(DebugJson.Write(c));
        DebugEvent Next() => DebugJson.Read<DebugEvent>(reader.ReadLine()!)!;
        var debugger = new MachineDebugger(m, link);
        debugger.SendStopped("start");
        Next();
        void Poll() { Thread.Sleep(50); debugger.Poll(); }

        m.Cpu[CpuRegister.D0] = 0;
        Send(new("stopWhen", Address: Org, Length: 64, Data: "d0 = 0"));             // it holds now
        Poll();
        var holds = Next();
        Assert.Equal(("stopWhen", "holds"), (holds.Event, holds.Reason));
        Send(new("stopWhen", Address: Org, Length: 64, Data: "d0 = = 1"));
        Poll();
        var wrong = Next();
        Assert.StartsWith("error:", wrong.Reason);
        Send(new("stopWhen", Address: Org, Length: 64, Data: "D0 == 300"));
        Poll();
        var set = Next();
        Assert.Equal(("set", "d0 = 300"), (set.Reason, set.Data));
        Send(new("continue"));
        Poll();
        Next();
        for (var i = 0; i < 20 && debugger.RunFrame(); i++) { }
        var stop = Next();
        Assert.Equal(("condition", (uint)labels["loop"], "d0 = 300"), (stop.Reason, stop.Address, stop.Data));
        Assert.Equal(300u, stop.State!.D[0]);
        Send(new("stopWhen"));
        Poll();
        Assert.Equal("none", Next().Reason);
    }

}
