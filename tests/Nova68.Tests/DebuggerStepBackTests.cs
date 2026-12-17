using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>Step Back as the editor asks for it on its link: an instruction back, a frame back, and
/// the stops told as when stepping on.</summary>
[Collection(nameof(CpuCollection))]
public class DebuggerStepBackTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    [Fact]
    public void The_debugger_steps_back_an_instruction_and_a_frame()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:  moveq   #0,d1
            .frame: rom     ROM_WAITVBL
                    moveq   #9,d7
            .loop:  addq.l  #3,d1
                    lsl.l   #1,d1
                    dbf     d7,.loop
                    bra.s   .frame
            """, "stepback.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-dbgback").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "stepback.n68"), program.Output);
            using var listener = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
            listener.Start();
            var port = ((System.Net.IPEndPoint)listener.LocalEndpoint).Port;
            using var link = DebugLink.Connect($"127.0.0.1:{port}");
            using var editor = listener.AcceptTcpClient();
            var reader = new StreamReader(editor.GetStream());
            var writer = new StreamWriter(editor.GetStream()) { AutoFlush = true, NewLine = "\n" };
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "stepback.n68";
            var debugger = new MachineDebugger(m, link);
            var rewind = new Rewind(m);
            DebugEvent Ask(string cmd)
            {
                writer.WriteLine(DebugJson.Write(new DebugCommand(cmd)));
                Thread.Sleep(30);
                debugger.Poll();
                return DebugJson.Read<DebugEvent>(reader.ReadLine()!)!;
            }

            Assert.Equal("notBack", Ask("stepBack").Event);        // (no rewinding given it)
            debugger.Rewind = rewind;
            m.Reset();
            for (var i = 0; i < 40; i++) if (debugger.RunFrame()) rewind.Frame();
            var loop = 0x100000u + (uint)program.Symbols["start.loop"];
            writer.WriteLine(DebugJson.Write(new DebugCommand("breakpoints", [loop])));
            Thread.Sleep(30);
            debugger.Poll();
            while (debugger.RunFrame()) rewind.Frame();             // stops at the loop
            var states = new List<CpuState> { DebugJson.Read<DebugEvent>(reader.ReadLine()!)!.State! };
            Assert.Equal(loop, states[0].Pc);

            for (var i = 0; i < 5; i++) states.Add(Ask("step").State!);     // stepped on …
            for (var i = 4; i >= 0; i--)                                     // … and back, as each was
            {
                var back = Ask("stepBack");
                Assert.Equal(("stopped", "back"), (back.Event, back.Reason));
                Assert.Equal(states[i].Pc, back.State!.Pc);
                Assert.Equal(states[i].D, back.State.D);
            }
            var start = states[0];

            var frame = Ask("stepBackFrame");                       // the end of the frame before
            Assert.Equal(("stopped", "backFrame"), (frame.Event, frame.Reason));
            Assert.False(frame.State!.InFrame);
            Assert.Equal(start.Frame, frame.State.Frame);           // (the frame counted on at its end)
            var again = Ask("stepFrame");                           // on: stopped at the loop again, as before
            Assert.Equal(loop, again.State!.Pc);
            Assert.Equal(start.D, again.State.D);
        }
        finally { Directory.Delete(dir, true); }
    }
}
