using System.Diagnostics;
using System.Reflection;
using Nova68.Assembler;

namespace Nova68.Editor;

/// <param name="Variables">A Basic program's variables (addresses from its start), for the debugger; empty for assembler.</param>
public sealed record BuildResult(AssemblyResult Assembly, string? ProgramPath, TimeSpan Time, IReadOnlyList<Nova68.Basic.BasicVariable> Variables);

/// <summary>
/// Assembles (.s) or compiles (.bas) a source file to a .n68 next to it, with the SDK that comes with
/// the editor; an app ("NAPP" first in its text) to an .app, which NovaOS opens.
/// </summary>
public static class Builder
{
    public static string SdkPath => Path.Combine(AppContext.BaseDirectory, "sdk");

    private static readonly string[] Sources = [".s", ".i", ".asm", ".bas"];

    /// <summary>A name a save panel gave the extension of the type chosen in it after the one typed
    /// (<c>program.bas.s</c>, a Basic program saved with Assembler chosen) → the name as typed
    /// (<c>program.bas</c>); null for any other.</summary>
    public static string? AsTyped(string path)
    {
        var added = Path.GetExtension(path);
        var stem = Path.GetFileNameWithoutExtension(path);
        var typed = Path.GetExtension(stem);
        bool Source(string e) => Sources.Contains(e, StringComparer.OrdinalIgnoreCase);
        return Source(added) && Source(typed) && !typed.Equals(added, StringComparison.OrdinalIgnoreCase) && stem.Length > typed.Length
            ? path[..^added.Length] : null;     // (the rest as it was given: its separators every computer's own)
    }

    public static BuildResult Build(string sourcePath)
    {
        var clock = Stopwatch.StartNew();
        var options = new AssemblerOptions();
        options.IncludePaths.Add(SdkPath);
        IReadOnlyList<Nova68.Basic.BasicVariable> variables = [];
        AssemblyResult result;
        if (Path.GetExtension(sourcePath).Equals(".bas", StringComparison.OrdinalIgnoreCase))
        {
            var basic = Nova68.Basic.BasicCompiler.CompileFile(sourcePath, options);
            result = basic.Assembly;
            variables = basic.Variables;
        }
        else result = M68kAssembler.AssembleFile(sourcePath, options);
        string? output = null;
        if (result.Success)
        {
            output = Path.ChangeExtension(sourcePath, IsApp(result.Output) ? ".app" : ".n68");
            File.WriteAllBytes(output, result.Output);
        }
        return new BuildResult(result, output, clock.Elapsed, variables);
    }

    /// <summary>A program that is an app: "NAPP" first in its text (after the .n68 header).</summary>
    public static bool IsApp(byte[] program) =>
        program.Length >= 32 && program[0] == 0x60 && program[1] == 0x1A
        && program[28] == 'N' && program[29] == 'A' && program[30] == 'P' && program[31] == 'P';
}

/// <summary>
/// The machine in a process of its own: the editor starts itself with --machine, and
/// the machine's window and sound run there (SDL wants the main thread, as Avalonia does).
/// </summary>
public sealed class MachineProcess : IDisposable
{
    private Process? _process;

    /// <summary>A line the machine wrote (on any thread).</summary>
    public event Action<string>? Output;

    /// <summary>The machine stopped, with its exit code (on any thread).</summary>
    public event Action<int>? Exited;

    public bool IsRunning => _process is { HasExited: false };

    /// <param name="debugEndpoint">The editor's debugger (host:port), or null.</param>
    /// <param name="programPath">The program, or null for none: NovaOS on the drive, HD.</param>
    public void Start(string? programPath, string? debugEndpoint = null)
    {
        Stop();
        var exe = Environment.ProcessPath ?? throw new InvalidOperationException("Cannot find the editor's own program");
        var psi = new ProcessStartInfo(exe)
        {
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            WorkingDirectory = programPath is null ? AppContext.BaseDirectory : Path.GetDirectoryName(programPath) ?? ".",
        };
        // Started as "dotnet Nova68.dll": pass the dll on
        if (Path.GetFileNameWithoutExtension(exe).Equals("dotnet", StringComparison.OrdinalIgnoreCase))
            psi.ArgumentList.Add(Assembly.GetEntryAssembly()!.Location);
        psi.ArgumentList.Add("--machine");
        if (debugEndpoint is not null)
        {
            psi.ArgumentList.Add("--debug");
            psi.ArgumentList.Add(debugEndpoint);
        }
        if (programPath is not null) psi.ArgumentList.Add(programPath);

        var p = new Process { StartInfo = psi, EnableRaisingEvents = true };
        p.OutputDataReceived += (_, e) => { if (e.Data is not null) Output?.Invoke(e.Data); };
        p.ErrorDataReceived += (_, e) => { if (e.Data is not null) Output?.Invoke(e.Data); };
        p.Exited += (_, _) =>
        {
            int code;
            try { code = p.ExitCode; }
            catch (InvalidOperationException) { code = -1; }
            if (ReferenceEquals(_process, p)) Exited?.Invoke(code);
        };
        p.Start();
        p.BeginOutputReadLine();
        p.BeginErrorReadLine();
        _process = p;
    }

    public void Stop()
    {
        var p = _process;
        _process = null;
        if (p is null) return;
        try
        {
            if (!p.HasExited) p.Kill(entireProcessTree: true);
        }
        catch (InvalidOperationException)
        {
        }
        p.Dispose();
    }

    public void Dispose() => Stop();
}
