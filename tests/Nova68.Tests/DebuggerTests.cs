using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class DebuggerTests
{
    private const uint Org = 0x100000;

    /// <summary>A machine at the ROM's idle loop with a raw program at $100000 and PC on it; the labels' addresses.</summary>
    private static (Machine M, IReadOnlyDictionary<string, long> Labels) Start(string source)
    {
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        var r = M68kAssembler.AssembleText($"        org     ${Org:X}\n" + source, "debug.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, Org);
        m.Cpu[CpuRegister.PC] = Org;
        return (m, r.Symbols);
    }

    private const string Counter = """
        start:  moveq   #0,d0
                moveq   #0,d1
        loop:   addq.l  #1,d0
        here:   addq.l  #2,d1
                bra.s   loop
        """;

    [Fact]
    public void Stops_at_a_breakpoint_and_carries_on_from_it()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        var here = (uint)labels["here"];
        m.SetBreakpoints([here]);

        Assert.True(m.Run());
        Assert.Equal(here, m.Cpu[CpuRegister.PC]);
        Assert.Equal(1u, m.Cpu[CpuRegister.D0]);
        Assert.Equal(0u, m.Cpu[CpuRegister.D1]); // not yet run
        Assert.True(m.InFrame);

        // Continuing runs the instruction at the breakpoint and stops there again next time round
        Assert.True(m.Run());
        Assert.Equal(here, m.Cpu[CpuRegister.PC]);
        Assert.Equal(2u, m.Cpu[CpuRegister.D0]);
        Assert.Equal(2u, m.Cpu[CpuRegister.D1]);
    }

    [Fact]
    public void Steps_one_instruction_at_a_time()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        // The ROM waits in STOP until the vblank: run to the program's first instruction first
        m.SetBreakpoints([Org]);
        Assert.True(m.Run());
        Assert.Equal(Org, m.Cpu[CpuRegister.PC]);
        m.SetBreakpoints([]);
        m.Cpu[CpuRegister.SR] = 0x2700; // no interrupts, so the steps stay in the program
        Assert.True(m.Step());
        Assert.Equal(Org + 2, m.Cpu[CpuRegister.PC]);
        Assert.True(m.Step());
        Assert.Equal((uint)labels["loop"], m.Cpu[CpuRegister.PC]);
        Assert.True(m.Step());
        Assert.True(m.Step());
        Assert.True(m.Step());
        Assert.Equal((uint)labels["loop"], m.Cpu[CpuRegister.PC]);
        Assert.Equal(1u, m.Cpu[CpuRegister.D0]);
        Assert.Equal(2u, m.Cpu[CpuRegister.D1]);
    }

    [Fact]
    public void Without_breakpoints_a_frame_runs_to_its_end()
    {
        var (m, labels) = Start(Counter);
        using var _ = m;
        var frame = m.Frame;
        Assert.False(m.Run());
        Assert.Equal(frame + 1, m.Frame);
        Assert.False(m.InFrame);
        Assert.True(m.Cpu[CpuRegister.D0] > 100_000);

        // RunFrame runs past breakpoints
        m.SetBreakpoints([(uint)labels["here"]]);
        m.RunFrame();
        Assert.Equal(frame + 2, m.Frame);
        m.SetBreakpoints([]);
    }

    [Fact]
    public void Reads_the_fpu_registers()
    {
        var (m, labels) = Start("""
                    fmove.d #2.5,fp3
                    fmove.l #-7,fp7
            done:   bra.s   done
            """);
        using var _ = m;
        m.SetBreakpoints([(uint)labels["done"]]);
        Assert.True(m.Run());
        Assert.Equal(2.5, m.Cpu.GetFp(3));
        Assert.Equal(-7.0, m.Cpu.GetFp(7));
        m.SetBreakpoints([]);
    }
}

[Collection(nameof(CpuCollection))]
public class DebugProtocolTests
{
    [Fact]
    public void Editor_and_machine_talk_over_the_connection()
    {
        using var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        listener.Start();
        var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
        using var link = Nova68.Host.DebugLink.Connect($"127.0.0.1:{port}");
        using var editor = listener.AcceptTcpClient();
        var reader = new StreamReader(editor.GetStream());
        var writer = new StreamWriter(editor.GetStream()) { AutoFlush = true, NewLine = "\n" };
        void Send(Nova68.Host.DebugCommand c) => writer.WriteLine(Nova68.Host.DebugJson.Write(c));
        Nova68.Host.DebugEvent Next() => Nova68.Host.DebugJson.Read<Nova68.Host.DebugEvent>(reader.ReadLine()!)!;

        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();
        var r = M68kAssembler.AssembleText("""
                    org     $100000
            start:  moveq   #0,d0
            loop:   bsr     work
            after:  addq.l  #1,d1
                    bra.s   loop
            work:   addq.l  #1,d0
                    addq.l  #1,d0
                    rts
            text:   dc.b    "Nova"
            """, "p.s", new AssemblerOptions { Format = OutputFormat.Raw });
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;
        uint L(string n) => (uint)r.Symbols[n];

        var debugger = new Nova68.Host.MachineDebugger(m, link);
        debugger.SendStopped("start");
        Assert.Equal("start", Next().Reason);
        Assert.True(debugger.Paused);

        void Poll()
        {
            Thread.Sleep(50); // the commands arrive on the link's reader thread
            debugger.Poll();
        }

        // A breakpoint in the subroutine, then continue
        Send(new("breakpoints", [L("work")]));
        Send(new("continue"));
        Poll();
        Assert.Equal("running", Next().Event);
        while (debugger.RunFrame()) { }
        var stop = Next();
        Assert.Equal("breakpoint", stop.Reason);
        Assert.Equal(L("work"), stop.State!.Pc);
        Assert.Equal(L("work"), stop.State.Disassembly[0].Address);

        // Two steps, then step over the rts… lands after the call
        Send(new("step"));
        Poll();
        Assert.Equal(L("work") + 2, Next().State!.Pc);
        Send(new("breakpoints", []));
        Send(new("step"));
        Send(new("step"));
        Poll();
        Next();
        var back = Next().State!;
        Assert.Equal(L("after"), back.Pc);
        Assert.Equal(2u, back.D[0]);

        // Step over the bsr: runs the whole subroutine
        Send(new("step"));
        Send(new("step"));
        Poll();
        Next();
        Assert.Equal(L("loop"), Next().State!.Pc);
        Send(new("stepOver"));
        Poll();
        Assert.Equal("running", Next().Event);
        while (debugger.RunFrame()) { }
        var over = Next();
        Assert.Equal("step", over.Reason);
        Assert.Equal(L("after"), over.State!.Pc);
        Assert.Equal(4u, over.State.D[0]);

        Send(new("memory", Address: L("text"), Length: 4));
        Poll();
        Assert.Equal("4E6F7661", Next().Data);

        // Changing a register and memory while paused: the new state comes back at once
        Send(new("setRegister", Register: "d3", Value: 0x12345678));
        Poll();
        var edited = Next();
        Assert.Equal("edit", edited.Reason);
        Assert.Equal(0x12345678u, edited.State!.D[3]);
        Send(new("setRegister", Register: "SP", Value: 0x07FFFF00));
        Poll();
        Assert.Equal(0x07FFFF00u, Next().State!.A[7]);
        Send(new("writeMemory", Address: L("text") + 1, Length: 2, Value: 0x4142));
        Poll();
        Next();
        Send(new("memory", Address: L("text"), Length: 4));
        Poll();
        Assert.Equal("4E414261", Next().Data);
        Send(new("writeMemory", Address: Video.Palette + 0xFF010000u + 7 * 4, Length: 4, Value: 0xFF00FF00));   // a chip's register
        Poll();
        Next();
        Assert.Equal(0xFF00FF00u, m.Video.Read(Video.Palette + 7 * 4, 4));

        // The sprite and palette view: palette colour 5 and a sprite that is on, with its image
        m.Video.Write(Video.Palette + 5 * 4, 0xFF123456, 4);
        m.Video.Write(Video.SpriteBase + 3 * Video.SpriteStride + Video.SCtrl, Video.SpriteOn, 2);
        m.Video.Write(Video.SpriteBase + 3 * Video.SpriteStride + Video.SImage, L("text"), 4);
        m.Video.Write(Video.SpriteBase + 3 * Video.SpriteStride + Video.SWidth, 2, 2);
        m.Video.Write(Video.SpriteBase + 3 * Video.SpriteStride + Video.SHeight, 2, 2);
        Send(new("video"));
        Poll();
        var video = Next().Video!;
        Assert.Equal("FF123456", video.Palette.Substring(5 * 8, 8));
        Assert.Equal("4E414261", video.Images[$"{L("text"):X}:2:2"]);       // as changed above
        Assert.Single(video.Images);
    }
}
