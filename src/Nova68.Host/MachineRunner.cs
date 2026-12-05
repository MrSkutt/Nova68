using System.Diagnostics;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Host;

/// <summary>
/// Runs the machine in its window until it is closed. Used by Nova68.Host, and by the
/// editor, which starts itself with --machine in a process of its own.
/// </summary>
public static class MachineRunner
{
    /// Usage: Nova68.Host [--rom file.rom] [--debug host:port] [program.n68 | source.s]
    /// The program's folder is mounted as a drive and the program is started by the ROM.
    /// A source file (.s or .bas) is assembled or compiled first, to a .n68 next to it.
    /// Without --rom the built-in system ROM is used. F12 resets; Cmd+Q (Ctrl+Q) or closing the window quits.
    /// With --debug the machine connects to the editor's debugger and starts paused.
    public static int Run(string[] args)
    {
        string? romPath = null, programPath = null, debugEndpoint = null;
        for (var i = 0; i < args.Length; i++)
        {
            if (args[i] == "--rom" && i + 1 < args.Length) romPath = args[++i];
            else if (args[i] == "--debug" && i + 1 < args.Length) debugEndpoint = args[++i];
            else if (programPath is null && !args[i].StartsWith("--")) programPath = args[i];
            else
            {
                Console.Error.WriteLine("Usage: Nova68.Host [--rom file.rom] [--debug host:port] [program.n68 | source.s]");
                return 1;
            }
        }

        using var machine = new Machine();
        machine.LoadRom(romPath is null ? SystemRom.Load() : File.ReadAllBytes(romPath));
        var title = "Nova 68";
        // An exported app: the game beside the machine starts at once
        if (programPath is null && ExportedGame.Find() is { } game)
        {
            machine.Host.Mount(game.Folder);
            machine.Host.BootPath = game.Program;
            title = game.Name;
        }
        else if (programPath is not null)
        {
            var full = Path.GetFullPath(programPath);
            if (!File.Exists(full))
            {
                Console.Error.WriteLine($"The program does not exist: {full}");
                return 1;
            }
            var ext = Path.GetExtension(full).ToLowerInvariant();
            if (ext is ".s" or ".bas")
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory, "sdk"));
                var result = ext == ".bas"
                    ? Nova68.Basic.BasicCompiler.CompileFile(full, options).Assembly
                    : M68kAssembler.AssembleFile(full, options);
                foreach (var e in result.Errors)
                    Console.Error.WriteLine(e);
                if (!result.Success)
                    return 1;
                full = Path.ChangeExtension(full, ".n68");
                File.WriteAllBytes(full, result.Output);
                Console.WriteLine($"{Path.GetFileName(full)}: text {result.TextSize}, data {result.DataSize}, bss {result.BssSize} bytes");
            }
            machine.Host.Mount(Path.GetDirectoryName(full));
            machine.Host.BootPath = Path.GetFileName(full);
        }
        machine.Reset();

        using var link = debugEndpoint is null ? null : DebugLink.Connect(debugEndpoint);
        var debugger = link is null ? null : new MachineDebugger(machine, link);
        debugger?.SendStopped("start");

        using var window = new MachineWindow(title, 1280, 720);
        var paused = false;
        using var audio = new AudioOutput(machine.Audio.SampleRate, machine.Audio.SamplesPerFrame);

        // The machine runs exactly 60 frames per second whatever the display's refresh rate.
        // The window is shown with vsync, and we catch up (at most 4 frames) if we fall behind.
        var frameTicks = Stopwatch.Frequency / (double)Timing.FrameRate;
        var clock = Stopwatch.StartNew();
        long framesRun = 0;

        while (window.PollEvents(machine.Input) is var action && action != WindowAction.Quit)
        {
            if (action == WindowAction.Reset)
            {
                machine.Reset();
                clock.Restart();
                framesRun = 0;
            }

            if (debugger is not null)
            {
                debugger.Poll();
                if (debugger.Paused != paused)
                {
                    paused = debugger.Paused;
                    window.SetTitle(paused ? $"{title} – paused" : title);
                }
                if (paused)
                {
                    if (debugger.ScreenChanged || action == WindowAction.Reset)
                    {
                        debugger.ScreenChanged = false;
                        window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
                    }
                    // When it carries on, it does so from now, without catching up
                    clock.Restart();
                    framesRun = 0;
                    Thread.Sleep(5);
                    continue;
                }
            }

            var due = (long)(clock.ElapsedTicks / frameTicks);
            if (due - framesRun > 4)
                framesRun = due - 4;

            var ran = false;
            for (; framesRun < due; framesRun++)
            {
                if (debugger is null) machine.RunFrame();
                else if (!debugger.RunFrame()) break; // stopped at a breakpoint
                audio.Push(machine.Audio.FrameSamples);
                ran = true;
            }

            if (ran)
                window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
            else
                Thread.Sleep(1);
        }

        return 0;
    }
}
