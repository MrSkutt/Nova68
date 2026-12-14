using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>The debugger shows a Basic program's variables and arrays by their names, read from memory.</summary>
[Collection(nameof(CpuCollection))]
public class BasicWatchTests
{
    private static string Root => Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", ".."));

    private const string Program = """
        Score% = 42 : Speed = 2.5 : Name$ = "Nova åäö"
        Empty$ = ""
        DIM Grid%(2, 3)
        DIM Names$(2)
        DIM Heights(1)
        Grid%(1, 2) = 7 : Grid%(2, 3) = -1
        Names$(1) = "two"
        Heights(1) = 0.25
        Lives% = Score% / 6
        DO : WAIT VBL : LOOP
        PROC Never
          DIM Later%(5)
        END PROC
        """;

    [Fact]
    public void A_programs_variables_and_arrays_are_read_by_their_names()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-watch").FullName;
        try
        {
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, Program);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root, "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            // as the program first spells them, in name order, the hidden ones left out
            Assert.Equal(["Empty$", "Grid%", "Heights", "Later%", "Lives%", "Name$", "Names$", "Score%", "Speed"],
                r.Variables.Select(v => v.Name));

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();

            byte[] Peek(uint address, int length) => m.Bus.Ram.AsSpan((int)address, length).ToArray();
            var loaded = r.Variables.Select(v => v with { Address = v.Address + 0x100000 }).ToList();
            var values = BasicWatch.Read(Peek, loaded).ToDictionary(v => v.Name, v => v.Value);
            Assert.Equal("42", values["Score%"]);
            Assert.Equal("2.5", values["Speed"]);
            Assert.Equal("\"Nova åäö\"", values["Name$"]);
            Assert.Equal("\"\"", values["Empty$"]);
            Assert.Equal("7", values["Lives%"]);
            Assert.Equal("DIM (2, 3)", values["Grid%"]);
            Assert.Equal("not DIMmed yet", values["Later%"]);

            var grid = BasicWatch.ReadArray(Peek, loaded.Single(v => v.Name == "Grid%"))!;
            Assert.Equal([3, 4], grid.Sizes);
            Assert.Equal(12, grid.Count);
            Assert.Equal("7", grid.Values[1 * 4 + 2]);
            Assert.Equal("-1", grid.Values[11]);
            Assert.Equal("1, 2", BasicWatch.Indices(grid.Sizes, 6));
            Assert.Equal(["\"\"", "\"two\"", "\"\""], BasicWatch.ReadArray(Peek, loaded.Single(v => v.Name == "Names$"))!.Values);
            var heights = BasicWatch.ReadArray(Peek, loaded.Single(v => v.Name == "Heights"))!;
            Assert.Equal(["0", "0.25"], heights.Values);
            Assert.Equal(8, heights.ElementSize);
            Assert.Null(BasicWatch.ReadArray(Peek, loaded.Single(v => v.Name == "Later%")));
            Assert.Equal(2, BasicWatch.ReadArray(Peek, loaded.Single(v => v.Name == "Grid%"), most: 2)!.Values.Length);
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void The_editor_asks_the_machine_for_them_and_changes_numbers_while_paused()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-watch").FullName;
        try
        {
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, Program);
            var built = Nova68.Editor.Builder.Build(path);
            Assert.True(built.Assembly.Success, string.Join("\n", built.Assembly.Errors));
            Assert.Contains(built.Variables, v => v.Name == "Grid%" && v.Dims == 2);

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
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 30; i++) m.RunFrame();
            var debugger = new MachineDebugger(m, link);
            debugger.SendStopped("pause");
            Assert.Equal("pause", Next().Reason);
            void Poll()
            {
                Thread.Sleep(50);
                debugger.Poll();
            }

            var loaded = built.Variables.Select(v => v with { Address = v.Address + 0x100000 }).ToList();
            Dictionary<string, WatchValue> Variables()
            {
                Send(new DebugCommand("variables", Data: DebugJson.Write(loaded)));
                Poll();
                var e = Next();
                Assert.Equal("variables", e.Event);
                return DebugJson.Read<List<WatchValue>>(e.Data!)!.ToDictionary(v => v.Name);
            }
            var vars = Variables();
            Assert.Equal("42", vars["Score%"].Value);
            Assert.Equal([3, 4], vars["Grid%"].Sizes!);

            Send(new DebugCommand("array", Data: DebugJson.Write(loaded.Single(v => v.Name == "Grid%"))));
            Poll();
            var a = Next();
            Assert.Equal(("array", "Grid%"), (a.Event, a.Reason));
            var grid = DebugJson.Read<WatchArray>(a.Data!)!;
            Assert.Equal("7", grid.Values[6]);

            // Changed as the panel and the array's window change them: a whole number, a decimal one, an element
            var score = loaded.Single(v => v.Name == "Score%");
            var speed = loaded.Single(v => v.Name == "Speed");
            foreach (var (type, at, typed) in new[] { (BType.Int, score.Address, "$64"), (BType.Float, speed.Address, "-1.75"),
                         (BType.Int, grid.At + 6 * 4u, "-9") })
            {
                var (writes, error) = Nova68.Editor.DebugPanel.WritesFor(type, at, typed);
                Assert.Null(error);
                foreach (var w in writes!) Send(w);
                Poll();
                foreach (var _ in writes) Assert.Equal("edit", Next().Reason);
            }
            vars = Variables();
            Assert.Equal("100", vars["Score%"].Value);
            Assert.Equal("-1.75", vars["Speed"].Value);
            Assert.Equal("-9", BasicWatch.ReadArray((at, n) => m.Bus.Ram.AsSpan((int)at, n).ToArray(), loaded.Single(v => v.Name == "Grid%"))!.Values[6]);
            Assert.NotNull(Nova68.Editor.DebugPanel.WritesFor(BType.Str, 0, "x").Error);
            Assert.NotNull(Nova68.Editor.DebugPanel.WritesFor(BType.Int, 0, "lots").Error);
        }
        finally { Directory.Delete(dir, true); }
    }
}
