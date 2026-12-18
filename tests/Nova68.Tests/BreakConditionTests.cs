using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Breakpoints that stop only when a condition holds, and from their nth time: the conditions read and
/// tested, and the machine's debugger running past them until they hold.</summary>
[Collection(nameof(CpuCollection))]
public class BreakConditionTests
{
    // Registers and memory to test conditions against: d0 = 5, d1 = $FFFF (−1 as a word), a0 = $1000, a1 = $FF000000
    private static uint Register(string name) => name switch
    {
        "d0" => 5, "d1" => 0xFFFF, "d2" => 0xFFFFFFFF, "a0" => 0x1000, "a1" => 0xFF000000, "sp" => 0x8000, "pc" => 0x100000,
        _ => 0,
    };

    private static readonly byte[] Ram = MakeRam();

    private static byte[] MakeRam()
    {
        var ram = new byte[0x2000];
        ram[0x1000] = 0x00; ram[0x1001] = 0x2A;                     // ($1000).w = 42
        ram[0x1004] = 0xFF; ram[0x1005] = 0xFF;                     // 4(a0).w = $FFFF
        System.Buffers.Binary.BinaryPrimitives.WriteDoubleBigEndian(ram.AsSpan(0x1008), 2.5);
        return ram;
    }

    private static byte[] Peek(uint at, int n) => [.. Enumerable.Range(0, n).Select(i => at + i < Ram.Length ? Ram[at + i] : (byte)0)];

    private static bool Holds(string text, Func<string, BreakCondition.Operand?>? names = null) =>
        BreakCondition.Parse(text, names).Holds(Register, Peek);

    [Theory]
    [InlineData("d0 = 5", true)]
    [InlineData("D0 == 5", true)]
    [InlineData("d0 != 5", false)]
    [InlineData("d0 <> 4", true)]
    [InlineData("d0 > 4 and d0 < 6", true)]
    [InlineData("d0 = 4 or d0 = 5", true)]
    [InlineData("d0 = 4 or d0 = 6 and d0 = 5", false)]          // (and first: 4, or 6-and-5)
    [InlineData("d1.w = -1", true)]                              // a word's sizes: $FFFF and −1 the same …
    [InlineData("d1.w = $FFFF", true)]
    [InlineData("d1.w < 0", true)]                               // … a data register signed
    [InlineData("d1 < 0", false)]                                // (a long: $0000FFFF)
    [InlineData("d2 = -1", true)]
    [InlineData("d2 < 0", true)]
    [InlineData("d1.b = 255", true)]
    [InlineData("a1 >= $FF000000", true)]                        // an address register unsigned
    [InlineData("a7 = $8000", true)]
    [InlineData("pc = $100000", true)]
    [InlineData("(a0).w = 42", true)]                            // memory
    [InlineData("($1000).w = $2A", true)]
    [InlineData("(a0+4).w = -1", true)]
    [InlineData("4(a0).w = $FFFF", true)]
    [InlineData("4(a0).w < 0", true)]                            // (memory signed)
    [InlineData("(a0).b = 0", true)]
    [InlineData("(a0) = 42", true)]                              // (a long without a size: $002AFFFF? no: …)
    [InlineData("(a0+8).d = 2.5", true)]
    [InlineData("(a0+8).d > 2", true)]
    [InlineData("d0 = 'A'", false)]
    [InlineData("d0 = %101", true)]
    [InlineData("(a0).w = '\0*'", true)]                         // (up to four letters, as assembler packs them)
    [InlineData("(a0+4).w = 'ÿÿ'", true)]
    public void Conditions_hold_or_not(string text, bool holds)
    {
        if (text == "(a0) = 42")                                // a long: $002A, then $0000, from $1000
        {
            Assert.False(Holds(text));
            Assert.True(Holds("(a0) = $002A0000"));
            return;
        }
        Assert.Equal(holds, Holds(text));
    }

    [Fact]
    public void A_value_changes_when_it_is_not_what_it_was_at_the_test_before()
    {
        uint d0 = 5;
        var ram = new byte[16];
        uint Reg(string name) => name == "d0" ? d0 : 0;
        byte[] At(uint at, int n) => ram.AsSpan((int)at, n).ToArray();
        var c = BreakCondition.Parse("d0 changes or ($4).w changed");
        Assert.Equal("d0 changes or ($4).w changes", c.Text);
        Assert.False(c.Holds(Reg, At));                         // (the first test: nothing to have changed from)
        Assert.False(c.Holds(Reg, At));
        d0 = 6;
        Assert.True(c.Holds(Reg, At));
        Assert.False(c.Holds(Reg, At));
        ram[5] = 1;                                             // (both noted, whichever way the other goes)
        d0 = 7;
        Assert.True(c.Holds(Reg, At));
        Assert.False(c.Holds(Reg, At));

        var both = BreakCondition.Parse("d0 changes and d0 = 9");
        both.Holds(Reg, At);
        d0 = 8;
        Assert.False(both.Holds(Reg, At));
        d0 = 9;
        Assert.True(both.Holds(Reg, At));
    }

    [Fact]
    public void Names_are_the_programs_and_the_machine_is_sent_them_written_out()
    {
        BreakCondition.Operand? Names(string name) => name.ToLowerInvariant() switch
        {
            "score" => BreakCondition.Memory(0x1000, 16),          // a variable: its value
            "speed#" => BreakCondition.Memory(0x1008, 64),
            "table" => BreakCondition.Number(0x1000),               // a label: its address
            _ => null,
        };
        var c = BreakCondition.Parse("score = 42 and speed# > 2 and (table+4).w < 0", Names);
        Assert.Equal("($1000).w = 42 and ($1008).d > 2 and ($1000+4).w < 0", c.Text);
        Assert.True(c.Holds(Register, Peek));
        var again = BreakCondition.Parse(c.Text);                   // (the machine reads it as it is sent)
        Assert.True(again.Holds(Register, Peek));
        Assert.Equal(c.Text, again.Text);
        Assert.Equal("d0.w = 5 and (4+a0).b != 0", BreakCondition.Parse("D0.W==5 && 4(a0).b<>0").Text);
    }

    [Theory]
    [InlineData("", "no condition")]
    [InlineData("d0", "a comparison after d0")]
    [InlineData("d0 = ", "missing")]
    [InlineData("d9 = 1", "d9 is not a register")]
    [InlineData("score > 1", "score is not a register")]
    [InlineData("d0.q = 1", "a size is .b, .w or .l")]
    [InlineData("(a0 = 1", "a ) is missing")]
    [InlineData("d0 = 1 also", "not understood")]
    [InlineData("d0 = $", "hex digits")]
    public void A_wrong_one_says_what_is_wrong(string text, string says)
    {
        var (condition, error) = BreakCondition.TryParse(text);
        Assert.Null(condition);
        Assert.Contains(says, error);
    }

    [Fact]
    public void The_machine_runs_past_a_breakpoint_until_its_condition_holds_and_its_time_has_come()
    {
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
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        var r = M68kAssembler.AssembleText("""
                    org     $100000
            start:  moveq   #0,d0
                    clr.l   count
            loop:   addq.l  #1,d0
                    addq.l  #1,count
            here:   nop
                    bra.s   loop
            count:  dc.l    0
            """, "c.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;
        var here = (uint)r.Symbols["here"];
        var count = (uint)r.Symbols["count"];

        var debugger = new MachineDebugger(m, link);
        debugger.SendStopped("start");
        Next();
        void Poll() { Thread.Sleep(50); debugger.Poll(); }
        DebugEvent RunToStop()
        {
            for (var frames = 0; frames < 20; frames++)
                if (!debugger.RunFrame()) return Next();
            throw new Xunit.Sdk.XunitException("it never stopped");
        }

        // Only when d0 = 5: the first four times run past
        Send(new("breakpoints", [here], Breaks: [new(here, "d0 = 5", 1)]));
        Send(new("continue"));
        Poll();
        Assert.Equal("running", Next().Event);
        var stop = RunToStop();
        Assert.Equal(("breakpoint", here, 5u, "1"), (stop.Reason, stop.State!.Pc, stop.State.D[0], stop.Data));

        // From its 3rd time on (always holding): it stops at d0 = 8, then 9 …
        Send(new("breakpoints", [here], Breaks: [new(here, null, 3)]));
        Send(new("continue"));
        Poll();
        Next();
        stop = RunToStop();
        Assert.Equal((8u, "3"), (stop.State!.D[0], stop.Data));
        Send(new("continue"));
        Poll();
        Next();
        stop = RunToStop();
        Assert.Equal((9u, "4"), (stop.State!.D[0], stop.Data));

        // Memory: the count in it a long, 20 or more, the 2nd time it holds (as the editor sends it: written out)
        var when = BreakCondition.Parse("(counter).l >= 20", n => n == "counter" ? BreakCondition.Number(count) : null).Text;
        Assert.Equal($"(${count:X}).l >= 20", when);
        Send(new("breakpoints", [here], Breaks: [new(here, when, 2)]));
        Send(new("continue"));
        Poll();
        Next();
        stop = RunToStop();
        Assert.Equal((21u, "2"), (m.Bus.Read32(count), stop.Data));

        // A plain breakpoint again: each time
        Send(new("breakpoints", [here]));
        Send(new("continue"));
        Poll();
        Next();
        stop = RunToStop();
        Assert.Equal((22u, (string?)null), (stop.State!.D[0], stop.Data));
    }
}
