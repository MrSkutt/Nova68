using System.Diagnostics;
using System.Reflection;
using System.Text;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;

namespace Nova68.Editor;

/// <summary>A line from the tests' process: how many there are (and the program's files), a test's result, why none
/// could be run, or at the end what of the tested routines they ran.</summary>
public sealed record RoutineTestMessage(int? Count = null, RoutineResult? Result = null, string? Error = null,
    string[]? Files = null, RoutineCoverage? Coverage = null);

/// <summary>
/// Build → Run Tests: the tests of a program's routines (; test: … above a label) run in a process of their own,
/// the editor started again with --tests (the CPU core is one in a process, and the tracker may have its machine
/// in the editor's); it assembles the source and writes a line of JSON for each test as it is run.
/// </summary>
public static class RoutineTestProcess
{
    /// <summary>The process's side: <paramref name="source"/> assembled and its tests run.</summary>
    public static int Run(string source)
    {
        var output = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)) { AutoFlush = true, NewLine = "\n" };
        void Say(RoutineTestMessage message) => output.WriteLine(DebugJson.Write(message));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Builder.SdkPath);
        var program = M68kAssembler.AssembleFile(source, options);
        if (!program.Success)
        {
            Say(new RoutineTestMessage(Error: $"it does not assemble: {program.Errors[0]}"));
            return 1;
        }
        if (program.Output is not [0x60, 0x1A, ..])
        {
            Say(new RoutineTestMessage(Error: "the tests run a program as the ROM loads it, and this is not one (org, -f raw)"));
            return 1;
        }
        var set = RoutineTests.Find(program);
        Say(new RoutineTestMessage(Count: set.Tests.Count, Files: [.. program.Lines.Select(l => l.File).Distinct()]));
        var counts = GC.AllocateArray<ulong>((int)(program.TextSize / 2 + 1), pinned: true);
        foreach (var result in RoutineRunner.Run(program, set, counts))
            Say(new RoutineTestMessage(Result: result));
        if (set.Tests.Count > 0) Say(new RoutineTestMessage(Coverage: RoutineCoverage.Of(program, set, counts)));
        return 0;
    }

    /// <summary>The editor's side: the process started for <paramref name="source"/>; each line it writes
    /// and its end are told on the UI thread.</summary>
    public static Process Start(string source, Action<RoutineTestMessage> received, Action<string> ended)
    {
        var exe = Environment.ProcessPath ?? throw new InvalidOperationException("Cannot find the editor's own program");
        var psi = new ProcessStartInfo(exe)
        {
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            CreateNoWindow = true,
            WorkingDirectory = Path.GetDirectoryName(source) ?? ".",
        };
        if (Path.GetFileNameWithoutExtension(exe).Equals("dotnet", StringComparison.OrdinalIgnoreCase))
            psi.ArgumentList.Add(Assembly.GetEntryAssembly()!.Location);
        psi.ArgumentList.Add("--tests");
        psi.ArgumentList.Add(source);
        var errors = new StringBuilder();
        var p = new Process { StartInfo = psi, EnableRaisingEvents = true };
        p.OutputDataReceived += (_, e) =>
        {
            if (e.Data is null) return;
            RoutineTestMessage? message = null;
            try { message = DebugJson.Read<RoutineTestMessage>(e.Data); }
            catch (System.Text.Json.JsonException) { }
            if (message is not null) Avalonia.Threading.Dispatcher.UIThread.Post(() => received(message));
        };
        p.ErrorDataReceived += (_, e) => { if (e.Data is not null) lock (errors) errors.AppendLine(e.Data); };
        p.Exited += (_, _) =>
        {
            p.WaitForExit();                            // (the last lines read first)
            string error;
            lock (errors) error = errors.ToString().Trim();
            Avalonia.Threading.Dispatcher.UIThread.Post(() => ended(error));
        };
        p.Start();
        p.BeginOutputReadLine();
        p.BeginErrorReadLine();
        return p;
    }
}
