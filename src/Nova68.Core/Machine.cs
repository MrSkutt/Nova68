using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// Hela Nova 68-maskinen: buss, CPU och (så småningom) video, ljud och blitter.
/// </summary>
/// <remarks>
/// ROM-huvudet: de två första långorden i ROM är start-SSP och start-PC,
/// som vektor 0 och 1 på en vanlig 68k. Emulatorn läser dem vid reset, och
/// ROM:en ansvarar för att sätta upp vektortabellen i RAM (VBR = 0).
/// </remarks>
public sealed class Machine : IDisposable
{
    public Bus Bus { get; } = new();
    public Cpu Cpu { get; }

    /// <summary>Antal bildrutor som körts sedan reset.</summary>
    public long Frame { get; private set; }

    public Machine() => Cpu = new Cpu(Bus);

    public void LoadRom(ReadOnlySpan<byte> image) => Bus.LoadRom(image);

    public void Reset()
    {
        var ssp = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(0));
        var pc = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(4));
        Cpu.Reset(ssp, pc);
        Frame = 0;
    }

    /// <summary>Kör en bildrutas cykelbudget.</summary>
    public void RunFrame()
    {
        Cpu.Execute(Timing.CyclesPerFrame);
        Frame++;
    }

    public void Dispose() => Cpu.Dispose();
}
