using Nova68.Core;

// Tillfällig start tills SDL3-fönstret finns på plats.
var bus = new Bus();
Console.WriteLine($"Nova 68: {MemoryMap.RamSize / (1024 * 1024)} MB RAM, {Timing.CyclesPerFrame:N0} cykler/bildruta");
