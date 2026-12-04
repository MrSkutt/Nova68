using System.Diagnostics;
using Nova68.Core;
using Nova68.Host;

// Usage: Nova68.Host [--rom file.rom] [program.n68]
// The program's folder is mounted as a drive and the program is started by the ROM.
// Without --rom the built-in system ROM is used. F12 resets; Cmd+Q (Ctrl+Q) or closing the window quits.
string? romPath = null, programPath = null;
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--rom" && i + 1 < args.Length) romPath = args[++i];
    else if (programPath is null && !args[i].StartsWith("--")) programPath = args[i];
    else
    {
        Console.Error.WriteLine("Usage: Nova68.Host [--rom file.rom] [program.n68]");
        return 1;
    }
}

using var machine = new Machine();
machine.LoadRom(romPath is null ? SystemRom.Load() : File.ReadAllBytes(romPath));
if (programPath is not null)
{
    var full = Path.GetFullPath(programPath);
    if (!File.Exists(full))
    {
        Console.Error.WriteLine($"The program does not exist: {full}");
        return 1;
    }
    machine.Host.Mount(Path.GetDirectoryName(full));
    machine.Host.BootPath = Path.GetFileName(full);
}
machine.Reset();

using var window = new MachineWindow("Nova 68", 1280, 720);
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

    var due = (long)(clock.ElapsedTicks / frameTicks);
    if (due - framesRun > 4)
        framesRun = due - 4;

    var ran = false;
    for (; framesRun < due; framesRun++)
    {
        machine.RunFrame();
        audio.Push(machine.Audio.FrameSamples);
        ran = true;
    }

    if (ran)
        window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
    else
        Thread.Sleep(1);
}

return 0;
