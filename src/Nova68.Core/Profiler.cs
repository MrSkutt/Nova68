namespace Nova68.Core;

/// <summary>
/// What the CPU spent its cycles on since the last sample: the program's instructions by
/// address, and the sums outside it.
/// </summary>
/// <param name="Frames">The frames the sample covers.</param>
/// <param name="Addresses">The instructions that ran, in order of address.</param>
/// <param name="Cycles">Their cycles, the interrupts entered after each included.</param>
/// <param name="Rom">Cycles in the system ROM (its calls and the music player), waiting excluded.</param>
/// <param name="Other">Cycles in code elsewhere in memory.</param>
/// <param name="Wait">Cycles the CPU waited in STOP (the ROM waiting for the vertical blank).</param>
public sealed record ProfileSample(long Frames, uint[] Addresses, ulong[] Cycles, ulong Rom, ulong Other, ulong Wait)
{
    public ulong Program => Cycles.Aggregate(0UL, (a, b) => a + b);
    public ulong Total => Program + Rom + Other + Wait;
}

/// <summary>Counts the cycles of a range of code (the program's text) per instruction.</summary>
public sealed class Profiler
{
    private readonly Machine _machine;
    private readonly ulong[] _counts;
    private long _frame;

    public uint Base { get; }

    internal Profiler(Machine machine, uint baseAddress, uint size)
    {
        _machine = machine;
        Base = baseAddress;
        _counts = GC.AllocateArray<ulong>((int)Math.Max(1, (size + 1) / 2), pinned: true);
        _frame = machine.System.Frame;
        machine.Cpu.Profile(_counts, baseAddress);
    }

    internal void Stop() => _machine.Cpu.Profile(null, 0);

    /// <summary>What was counted since the last sample; the counts start again from 0.</summary>
    public ProfileSample Take()
    {
        var addresses = new List<uint>();
        var cycles = new List<ulong>();
        for (var i = 0; i < _counts.Length; i++)
        {
            if (_counts[i] == 0) continue;
            addresses.Add(Base + (uint)i * 2);
            cycles.Add(_counts[i]);
        }
        Array.Clear(_counts);
        var cpu = _machine.Cpu;
        var sample = new ProfileSample(_machine.System.Frame - _frame, addresses.ToArray(), cycles.ToArray(),
            cpu.ProfileSum(0), cpu.ProfileSum(1), cpu.ProfileSum(2));
        cpu.ClearProfileSums();
        _frame = _machine.System.Frame;
        return sample;
    }
}
