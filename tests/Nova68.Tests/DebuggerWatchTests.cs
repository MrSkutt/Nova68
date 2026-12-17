using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>The debugger's watch and calls, as the editor asks for them on its link: the machine stops
/// after a write into the memory watched, and tells the calls that led there.</summary>
[Collection(nameof(CpuCollection))]
public class DebuggerWatchTests
{
    private static string Root()
    {
        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        while (!Directory.Exists(Path.Combine(dir!.FullName, "sdk"))) dir = dir.Parent;
        return dir.FullName;
    }

    [Fact]
    public void A_watched_write_stops_the_machine_and_the_calls_that_led_there_are_told()
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var program = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    text
            start:  bsr     outer
            .wait:  rom     ROM_WAITVBL
                    bra.s   .wait
            outer:  nop
                    bsr     inner
                    rts
            inner:  lea     buf,a0
            write:  move.w  #$1234,6(a0)
                    rts
                    bss
            buf:    ds.l    4
            """, "calls.s", options);
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Directory.CreateTempSubdirectory("nova68-dbgwatch").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "calls.n68"), program.Output);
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
            m.Host.BootPath = "calls.n68";
            var debugger = new MachineDebugger(m, link);
            const uint Base = 0x100000;
            uint At(string name) => Base + (uint)program.Symbols[name];

            Send(new DebugCommand("watch", Address: At("buf") + 4, Length: 4));     // the second long
            Thread.Sleep(50);
            debugger.Poll();
            m.Reset();
            DebugEvent? stop = null;
            for (var i = 0; i < 120 && stop is null; i++)
            {
                if (debugger.RunFrame()) continue;
                var e = Next();
                Assert.Equal("watch", e.Reason);
                if (Convert.ToUInt32(e.Data!.Split(' ')[0], 16) - Base < (uint)program.TextSize) stop = e;   // (past the ROM's)
            }
            Assert.NotNull(stop);
            Assert.Equal(At("buf") + 6, stop.Address);                                   // where …
            Assert.Equal($"{At("write"):X8} 2 00001234", stop.Data);                     // … by which, how much, what
            Assert.Equal(At("write") + 6, stop.State!.Pc);                               // stopped after it

            Send(new DebugCommand("stack"));
            Thread.Sleep(50);
            debugger.Poll();
            var stack = Next();
            Assert.Equal("stack", stack.Event);
            var calls = stack.Data!.Split(';').Select(c => Convert.ToUInt32(c.Split(',')[0], 16)).ToList();
            Assert.Equal([At("outer") + 2, At("start")], calls.Take(2));               // bsr inner, then bsr outer
        }
        finally { Directory.Delete(dir, true); }
    }
}
