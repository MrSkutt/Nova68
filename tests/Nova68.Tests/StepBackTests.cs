using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>The debugger's Step Back: the rewinding puts the machine back at a point a few frames ago
/// and runs it again from there, what the host gave (keys, text, the mouse) given again where it came
/// and the clock read as it was, to the instruction before: each register as it was then.</summary>
[Collection(nameof(CpuCollection))]
public class StepBackTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    // Each frame: the keys, the characters, the mouse and the clock read into D6, then a loop working on it
    private const string Source = """
                include "nova68.i"
                text
        start:  moveq   #0,d5
                moveq   #0,d6
        .frame: rom     ROM_WAITVBL
                addq.l  #1,d5
        .keys:  move.l  INP+INP_KEY,d0
                beq.s   .chars
                add.l   d0,d6
                bra.s   .keys
        .chars: move.l  INP+INP_CHAR,d0
                beq.s   .mouse
                lsl.l   #3,d6
                add.l   d0,d6
                bra.s   .chars
        .mouse: move.w  INP+INP_MOUSE_X,d0
                ext.l   d0
                add.l   d0,d6
                lea     HOST,a0                 ; the clock: hour, minute, second
                clr.l   HOST_ARG0(a0)
                move.l  #HOST_TIME,HOST_CMD(a0)
                add.l   HOST_RESULT(a0),d6
                tst.l   flag
                bne.s   .other
                moveq   #40,d7
        .work:  add.l   d5,d6
                rol.l   #1,d6
                dbf     d7,.work
                bra.s   .frame
        .other: neg.l   d6
                bra.s   .frame
                bss
        flag:   ds.l    1
        """;

    private static uint[] Registers(Machine m) => [.. Enumerable.Range(0, 18).Select(i => m.Cpu[(CpuRegister)i])];

    [Fact]
    public void Each_step_back_is_the_machine_as_it_was_an_instruction_before_the_input_given_again()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText(Source, "back.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-back").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "back.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "back.n68";
            m.Reset();
            var rewind = new Rewind(m);
            const uint Base = 0x100000;
            var work = Base + (uint)program.Symbols["start.work"];
            var frameEnds = new Dictionary<ulong, uint[]>();       // the registers as each frame ended
            bool Go()                                              // on to a stop, or the frame's end
            {
                if (m.Run()) return true;
                rewind.Frame();
                frameEnds[m.Cpu.Instructions] = Registers(m);
                return false;
            }
            void Frames(int n) { for (var i = 0; i < n; i++) while (Go()) { } }

            Frames(40);                                            // started, running its frames
            m.Input.KeyDown(4);                                    // input between frames, as the host gives it
            Frames(1);
            m.Input.KeyUp(4);
            m.Input.Text("hi");
            m.Input.MouseMove(100, 50);
            Frames(1);
            m.SetBreakpoints([work]);
            Assert.True(Go());                                     // stopped in the loop …
            var then = m.Cpu.Instructions;
            var thenRegisters = Registers(m);
            m.Input.Char(13);                                      // … a character given while it stands there
            m.SetBreakpoints([]);
            Frames(1);
            m.SetBreakpoints([work]);
            Assert.True(Go());                                     // the next frame, the character read
            m.SetBreakpoints([]);

            // Stepped on instruction by instruction, each noted …
            var trace = new List<(ulong Count, uint[] Registers)> { (m.Cpu.Instructions, Registers(m)) };
            for (var i = 0; i < 40; i++)
            {
                if (!m.Step()) rewind.Frame();
                trace.Add((m.Cpu.Instructions, Registers(m)));
            }
            Assert.Equal(trace[0].Count + 40, trace[^1].Count);

            // … and back, an instruction at a time, as each was (a breakpoint on the way does not stop it;
            // the clock read again as it was then, a second later)
            Thread.Sleep(1100);
            m.SetBreakpoints([work]);
            for (var i = trace.Count - 2; i >= 0; i--)
            {
                Assert.True(rewind.RunBackTo(m.Cpu.Instructions - 1, pc: m.Cpu.LastPc), rewind.Why);
                Assert.Equal(trace[i].Count, m.Cpu.Instructions);
                Assert.Equal(trace[i].Registers, Registers(m));
            }

            // Back over the frames to where it stood, the character given there given again; on from there,
            // it runs as it did (but for the clock, read as it is now: D6)
            Assert.True(rewind.RunBackTo(then), rewind.Why);
            Assert.Equal(thenRegisters, Registers(m));
            Assert.Equal([13u], m.Input.Save().Chars);
            m.SetBreakpoints([]);
            Frames(1);
            m.SetBreakpoints([work]);
            Assert.True(Go());
            static IEnumerable<uint> ButD6(uint[] r) => r.Where((_, i) => i != 6);
            Assert.Equal(ButD6(trace[0].Registers), ButD6(Registers(m)));

            // Back a frame: to the end of the one before, as it was then
            var start = rewind.FrameStart(m.Cpu.Instructions, m.InFrame)!.Value;
            Assert.True(rewind.RunBackTo(start, inFrame: false), rewind.Why);
            Assert.False(m.InFrame);
            Assert.Equal(frameEnds[start], Registers(m));
            var before = rewind.FrameStart(m.Cpu.Instructions, m.InFrame)!.Value;
            Assert.True(before < start);
            Assert.True(rewind.RunBackTo(before, inFrame: false), rewind.Why);
            Assert.Equal(frameEnds[before], Registers(m));

            // Not as far back as that
            Assert.False(rewind.RunBackTo(0));
            Assert.Contains("further back", rewind.Why);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void NovaOS_runs_again_as_it_ran_its_clock_read_as_it_was_then()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var dir = Directory.CreateTempSubdirectory("nova68-backos").FullName;
        Directory.CreateDirectory(Path.Combine(dir, "system"));
        foreach (var f in new[] { "novaos.n68", "icons.bin" })
            File.Copy(Path.Combine(root.FullName, "HD", "system", f), Path.Combine(dir, "system", f));
        try
        {
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Reset();
            var rewind = new Rewind(m);
            var frameEnds = new Dictionary<ulong, uint[]>();
            void Frames(int n)
            {
                for (var i = 0; i < n; i++)
                {
                    while (m.Run()) { }
                    rewind.Frame();
                    frameEnds[m.Cpu.Instructions] = Registers(m);
                }
            }
            Frames(120);                                           // started, its desktop and the clock in its menu bar
            m.Input.MouseMove(300, 200);
            Frames(3);
            m.Cpu.StopAt(m.Cpu.Instructions + 5000);               // stopped somewhere in a frame
            while (!m.Run())
            {
                rewind.Frame();
                frameEnds[m.Cpu.Instructions] = Registers(m);
            }
            m.Cpu.StopAt(null);
            var trace = new List<(ulong Count, uint[] Registers)> { (m.Cpu.Instructions, Registers(m)) };
            for (var i = 0; i < 30; i++)
            {
                if (!m.Step()) rewind.Frame();
                trace.Add((m.Cpu.Instructions, Registers(m)));
            }

            Thread.Sleep(1100);                                    // (the clock's second another now)
            for (var i = trace.Count - 2; i >= 0; i--)
            {
                Assert.True(rewind.RunBackTo(m.Cpu.Instructions - 1, pc: m.Cpu.LastPc), rewind.Why);
                Assert.Equal(trace[i].Registers, Registers(m));
            }
            for (var i = 0; i < 3; i++)                            // and back a frame at a time
            {
                var start = rewind.FrameStart(m.Cpu.Instructions, m.InFrame)!.Value;
                Assert.True(rewind.RunBackTo(start, inFrame: false), rewind.Why);
                Assert.Equal(frameEnds[start], Registers(m));
            }
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void A_machine_that_goes_another_way_when_run_again_is_left_as_it_was()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText(Source, "other.s", options);
        var dir = Directory.CreateTempSubdirectory("nova68-other").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "other.n68"), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "other.n68";
            m.Reset();
            var rewind = new Rewind(m);
            for (var i = 0; i < 40; i++) { m.RunFrame(); rewind.Frame(); }
            const uint Base = 0x100000;
            m.Bus.Write32(Base + (uint)program.Symbols["flag"], 1);       // from outside (as a connection would)
            m.RunFrame();
            m.SetBreakpoints([Base + (uint)program.Symbols["start.other"]]);
            Assert.True(m.Run());
            var count = m.Cpu.Instructions;
            var registers = Registers(m);
            var flag = m.Bus.Read32(Base + (uint)program.Symbols["flag"]);

            Assert.False(rewind.RunBackTo(count - 1, pc: m.Cpu.LastPc));   // run again, it does not come here
            Assert.Contains("another way", rewind.Why);
            Assert.Equal(count, m.Cpu.Instructions);                        // left as it was
            Assert.Equal(registers, Registers(m));
            Assert.Equal(flag, m.Bus.Read32(Base + (uint)program.Symbols["flag"]));
        }
        finally { Directory.Delete(dir, true); }
    }
}
