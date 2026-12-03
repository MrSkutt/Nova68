using System.Diagnostics;
using Nova68.Core;
using Nova68.Host;

// Användning: Nova68.Host [--rom fil.rom] [program.n68]
// Programmets mapp monteras som enhet och programmet startas av ROM:en.
// Utan --rom används den inbyggda system-ROM:en. Esc avslutar, F12 gör reset.
string? romPath = null, programPath = null;
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--rom" && i + 1 < args.Length) romPath = args[++i];
    else if (programPath is null && !args[i].StartsWith("--")) programPath = args[i];
    else
    {
        Console.Error.WriteLine("Användning: Nova68.Host [--rom fil.rom] [program.n68]");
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
        Console.Error.WriteLine($"Programmet finns inte: {full}");
        return 1;
    }
    machine.Host.Mount(Path.GetDirectoryName(full));
    machine.Host.BootPath = Path.GetFileName(full);
}
machine.Reset();

using var window = new MachineWindow("Nova 68", 1280, 720);
using var audio = new AudioOutput(machine.Audio.SampleRate, machine.Audio.SamplesPerFrame);

// Maskinen kör exakt 60 bildrutor per sekund oavsett skärmens frekvens.
// Fönstret visas med vsync, och vi kör ikapp (högst 4 bildrutor) om vi ligger efter.
var frameTicks = Stopwatch.Frequency / (double)Timing.FrameRate;
var clock = Stopwatch.StartNew();
long framesRun = 0;

while (window.PollEvents() is var action && action != WindowAction.Quit)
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
