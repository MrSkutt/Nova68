using System.Diagnostics;
using Nova68.Core;
using Nova68.Host;

// Användning: Nova68.Host [rom-fil]
// Utan argument startar den inbyggda demon. Esc avslutar, F12 gör reset.
var rom = args.Length > 0 ? File.ReadAllBytes(args[0]) : DemoRom.Build();

using var machine = new Machine();
machine.LoadRom(rom);
machine.Reset();

using var window = new MachineWindow("Nova 68", 1280, 720);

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
        ran = true;
    }

    if (ran)
        window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
    else
        Thread.Sleep(1);
}
