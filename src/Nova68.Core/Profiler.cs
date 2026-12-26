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
/// <param name="Raster">The last frame line by line (<see cref="Profiler.Lines"/> slices of its cycles, in the order they
/// ran): where the CPU was at the end of each slice, <see cref="Profiler.Waiting"/> if it waited in STOP most of it; null if
/// no frame has ended since profiling began.</param>
public sealed record ProfileSample(long Frames, uint[] Addresses, ulong[] Cycles, ulong Rom, ulong Other, ulong Wait, uint[]? Raster = null)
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
    private uint[]? _last;
    private readonly ushort[] _waited = new ushort[Lines];

    /// <summary>The slices of a frame the raster has: one for each line of the screen.</summary>
    public const int Lines = 360;

    /// <summary>A slice of the raster the CPU spent mostly waiting in STOP (for the next frame, as a rule).</summary>
    public const uint Waiting = 0xFFFFFFFF;

    /// <summary>The frame now running, slice by slice (the machine fills it as it runs).</summary>
    internal uint[] Raster { get; } = new uint[Lines];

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

    /// <summary>The CPU ran <paramref name="used"/> cycles from <paramref name="from"/> in the frame, <paramref name="waited"/>
    /// of them in STOP: the slices it ended or went past get the place it stands at now.</summary>
    internal void Mark(int from, int used, int waited)
    {
        var slice = Timing.CyclesPerFrame / Lines;
        var first = from / slice;
        var end = Math.Min(Lines, (from + used) / slice);
        if (first < Lines) _waited[first] += (ushort)Math.Min(waited, slice);
        if (end <= first) return;
        var pc = _machine.Cpu[CpuRegister.PC];
        for (var i = first; i < end; i++)
        {
            var w = i == first ? _waited[i] : Math.Min(waited, slice);
            Raster[i] = w * 2 > slice ? Waiting : pc;
            _waited[i] = 0;
        }
    }

    /// <summary>A frame ended: its raster is the one a sample gives.</summary>
    internal void EndFrame()
    {
        _last = (uint[])Raster.Clone();
        Array.Clear(_waited);
    }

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
            cpu.ProfileSum(0), cpu.ProfileSum(1), cpu.ProfileSum(2), _last);
        cpu.ClearProfileSums();
        _frame = _machine.System.Frame;
        return sample;
    }
}
