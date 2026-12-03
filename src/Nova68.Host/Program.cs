using System.Buffers.Binary;
using System.Diagnostics;
using Nova68.Core;

// Tillfällig start tills SDL3-fönstret finns på plats: kör en
// räkneloop och mäter hur fort emulatorn är jämfört med realtid.
ushort[] code =
[
    0x5380,       // loop: subq.l #1,d0
    0x60FC,       //       bra.s  loop
];

var rom = new byte[8 + code.Length * 2];
BinaryPrimitives.WriteUInt32BigEndian(rom, 0x0010_0000);
BinaryPrimitives.WriteUInt32BigEndian(rom.AsSpan(4), MemoryMap.RomBase + 8);
for (var i = 0; i < code.Length; i++)
    BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(8 + i * 2), code[i]);

using var machine = new Machine();
machine.LoadRom(rom);
machine.Reset();

const int frames = 600;
var sw = Stopwatch.StartNew();
for (var i = 0; i < frames; i++)
    machine.RunFrame();
sw.Stop();

var emulated = frames / (double)Timing.FrameRate;
Console.WriteLine($"Nova 68: {MemoryMap.RamSize / (1024 * 1024)} MB RAM, {Timing.CyclesPerFrame:N0} cykler/bildruta");
Console.WriteLine($"{frames} bildrutor ({emulated:F0} s maskintid) på {sw.Elapsed.TotalSeconds:F2} s " +
                  $"= {emulated / sw.Elapsed.TotalSeconds:F1}× realtid");
