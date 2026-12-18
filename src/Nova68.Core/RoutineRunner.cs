using Nova68.Assembler;

namespace Nova68.Core;

/// <summary>What became of a test of a routine.</summary>
/// <param name="Failures">What was not as it should be; empty when it passed.</param>
/// <param name="Cycles">The routine's cycles, from its first instruction to its RTS (with it).</param>
/// <param name="Changed">The registers it changed (d0/a0-a1), or "".</param>
/// <param name="WhereFile">For a routine that did not return (an error, too long): where it stood, or null.</param>
public sealed record RoutineResult(RoutineTest Test, IReadOnlyList<string> Failures, long Cycles = 0, long Instructions = 0,
    string Changed = "", string? WhereFile = null, int WhereLine = 0)
{
    public bool Passed => Failures.Count == 0;

    /// <summary>As the command line tells it: file:line: ok/FAILED, the routine and the test, and how it went.</summary>
    public override string ToString()
    {
        var head = $"{Test.File}:{Test.Line}: {(Passed ? "ok" : "FAILED")} {(Test.Routine.Length > 0 ? Test.Routine + ": " : "")}{Test.Text}";
        if (!Passed)
            return $"{head}\n    {string.Join("\n    ", Failures)}";
        return $"{head} ({Cycles} cycles, {Instructions} instructions{(Changed.Length > 0 ? "; changes " + Changed : "")})";
    }
}

/// <summary>What a routine is called with: where it is, its registers and the memory given.</summary>
/// <param name="Registers">d0–d7, a0–a6.</param>
/// <param name="Flags">The CCR (x n z v c).</param>
public sealed record RoutineSetup(uint Address, uint[] Registers, int Flags, IReadOnlyList<RoutinePiece> Memory)
{
    public static RoutineSetup Of(RoutineCall call) =>
        new(call.Address, [.. Enumerable.Range(0, 15).Select(call.AtCall)], call.Flags.Value & call.Flags.Mask,
            [.. call.Memory.Select(m => new RoutinePiece(m.Address, m.Bytes))]);
}

public sealed record RoutinePiece(uint Address, byte[] Bytes);

/// <summary>
/// Runs the tests of a program's own routines (<see cref="RoutineTests"/>), in a machine of its own: the ROM
/// loads the program and it is stopped before its first instruction (or, with "; tests from: label", run to the
/// label). There each routine is called as its test says, from the same machine each time: the registers and
/// the memory given, the flags, and on the stack where it returns to. It runs with the interrupts held off, so
/// its cycles are its own (ROM_WAITVBL waits all the same: its STOP lets them in); when it is back, what it was
/// to do is looked at. An error in it (a division by zero, an address error) and a routine that does not
/// return within <see cref="MostFrames"/> frames are told with where it stood.
/// </summary>
public static class RoutineRunner
{
    /// <summary>Where the ROM loads a program.</summary>
    public const uint LoadAddress = 0x0010_0000;

    /// <summary>Where a routine returns to (a BRA to itself, stopped at), and after it the memory given: 1 MB below the stack's.</summary>
    public const uint Landing = MemoryMap.RamSize - 2 * 1024 * 1024;

    /// <summary>Where the memory a test gives starts.</summary>
    public const uint ScratchStart = Landing + 16;

    /// <summary>The frames a routine may take (2 s of the machine's time).</summary>
    public const int MostFrames = 120;

    /// <summary>The frames the program may take to come to where the tests start.</summary>
    public const int StartFrames = 600;

    private static readonly Dictionary<int, string> Exceptions = new()
    {
        [2] = "a bus error", [3] = "an address error", [4] = "an illegal instruction", [5] = "a division by zero",
        [6] = "CHK out of bounds", [7] = "TRAPV with the overflow set", [8] = "a privileged instruction in user mode",
        [10] = "a line-A instruction", [11] = "a line-F instruction",
    };

    /// <summary>Runs <paramref name="set"/>'s tests of <paramref name="program"/>, each result as it comes.
    /// The machine is made here: none other may be in the process meanwhile (the CPU core is one). With
    /// <paramref name="coverage"/> (a pinned array, a count for each word of the program's code from
    /// <see cref="LoadAddress"/>), the profiler counts there the cycles of each instruction the tests run: where it
    /// is not 0, a test ran it (<see cref="RoutineCoverage"/>).</summary>
    public static IEnumerable<RoutineResult> Run(AssemblyResult program, RoutineTestSet set, ulong[]? coverage = null)
    {
        if (set.Tests.Count == 0) yield break;
        var dir = Directory.CreateTempSubdirectory("nova68-tests").FullName;
        try
        {
            const string Name = "tests.n68";
            File.WriteAllBytes(Path.Combine(dir, Name), program.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = Name;
            m.Reset();

            var lines = program.Lines.Where(l => l.Address < program.TextSize).OrderBy(l => l.Address).ToArray();
            var failed = Start(m, program, set);
            if (failed is not null)
            {
                foreach (var test in set.Tests) yield return new RoutineResult(test, [failed]);
                yield break;
            }
            var sp = (m.Cpu[CpuRegister.A7] - 256) & ~15u;
            var vbr = m.Cpu[CpuRegister.VBR];
            var handlers = new Dictionary<uint, int>();
            foreach (var vector in Exceptions.Keys)
                handlers.TryAdd(m.Bus.Read32(vbr + (uint)vector * 4), vector);
            var rewind = new Rewind(m);
            rewind.Take();
            if (coverage is not null) m.Cpu.Profile(coverage, LoadAddress);     // (the tests' own instructions, not the start's)

            foreach (var test in set.Tests)
            {
                rewind.ToLast();
                var call = RoutineTests.Plan(test, program, LoadAddress, ScratchStart);
                yield return call.Error is { } error ? new RoutineResult(test, [error]) : Call(m, test, call, sp, handlers, lines);
            }
            if (coverage is not null) m.Cpu.Profile(null, 0);
        }
        finally
        {
            try { Directory.Delete(dir, true); }
            catch (IOException) { }
        }
    }

    // The program loaded and stopped before its first instruction, or run to "; tests from:": null, or why not
    private static string? Start(Machine m, AssemblyResult program, RoutineTestSet set)
    {
        var at = LoadAddress;
        if (set.From is { } from)
        {
            if (!program.Labels.Contains(from))
                return $"; tests from: {from} ({Path.GetFileName(set.FromFile)}:{set.FromLine}): there is no label {from}";
            at = LoadAddress + (uint)program.Symbols[from];
        }
        m.SetBreakpoints([at]);
        for (var frames = 0; frames < StartFrames; frames++)
            while (m.Run())
                if (m.Cpu[CpuRegister.PC] == at)
                {
                    m.SetBreakpoints([]);
                    return null;
                }
        return set.From is null ? "the ROM did not start the program"
            : $"the program did not come to {set.From} (; tests from:, {Path.GetFileName(set.FromFile)}:{set.FromLine}) in {StartFrames / Timing.FrameRate} s";
    }

    /// <summary>
    /// Sets the routine up to be called (the debugger's Debug Test does so too): the memory given, on the stack
    /// at <paramref name="sp"/> where it returns to (<see cref="Landing"/>, four times: a routine that takes too
    /// much off the stack still comes back there), the registers and flags, the interrupts held off, the PC.
    /// </summary>
    public static void Call(Machine m, RoutineSetup setup, uint sp)
    {
        m.Bus.Write16(Landing, 0x60FE);                         // bra.s *
        foreach (var piece in setup.Memory)
            for (var i = 0; i < piece.Bytes.Length; i++) m.Bus.Write8(piece.Address + (uint)i, piece.Bytes[i]);
        for (var i = 0u; i < 4; i++) m.Bus.Write32(sp + i * 4, Landing);
        var sr = m.Cpu[CpuRegister.SR];
        m.Cpu[CpuRegister.SR] = (sr & 0xF000) | 0x0700 | (uint)(setup.Flags & 0x1F);
        for (var r = 0; r < 15; r++) m.Cpu[CpuRegister.D0 + r] = setup.Registers[r];
        m.Cpu[CpuRegister.A7] = sp;
        m.Cpu[CpuRegister.PC] = setup.Address;
    }

    private static RoutineResult Call(Machine m, RoutineTest test, RoutineCall call, uint sp, Dictionary<uint, int> handlers, LineAddress[] lines)
    {
        Call(m, RoutineSetup.Of(call), sp);
        m.SetBreakpoints([Landing, .. handlers.Keys]);
        var cycles = m.Cycles;
        var count = m.Cpu.Instructions;
        var failures = new List<string>();
        uint? stood = null;
        for (var frames = 0; ; )
        {
            if (m.Run())
            {
                var pc = m.Cpu[CpuRegister.PC];
                if (pc == Landing) break;
                if (handlers.TryGetValue(pc, out var vector))
                {
                    var frame = m.Bus.Read16(m.Cpu[CpuRegister.A7] + 6) & 0xFFF;     // the exception's frame: its vector
                    if (Exceptions.ContainsKey(frame / 4)) vector = frame / 4;
                    stood = m.Cpu.LastPc;
                    failures.Add($"{Exceptions[vector]} at {Where(stood.Value, lines, test)}");
                    break;
                }
                continue;
            }
            if (call.MaxCycles is { } most && m.Cycles - cycles > most)
            {
                stood = m.Cpu[CpuRegister.PC];
                failures.Add($"it had not returned after {most} cycles ({Check(call)}): it was at {Where(stood.Value, lines, test)}");
                break;
            }
            if (++frames > MostFrames)
            {
                stood = m.Cpu[CpuRegister.PC];
                failures.Add($"it had not returned after {MostFrames / Timing.FrameRate} s of the machine's time: it was at {Where(stood.Value, lines, test)}");
                break;
            }
        }
        m.SetBreakpoints([]);
        var used = m.Cycles - cycles;
        var run = (long)(m.Cpu.Instructions - count);
        var (whereFile, whereLine) = stood is { } s && Line(s, lines) is { } l ? (l.File, l.Line) : (null, 0);
        if (failures.Count > 0) return new RoutineResult(test, failures, used, run, "", whereFile, whereLine);

        // Back: what it changed, and what it was to do
        ushort changed = 0;
        for (var r = 0; r < 15; r++)
            if (m.Cpu[CpuRegister.D0 + r] != call.AtCall(r)) changed |= (ushort)(1 << r);
        var off = (long)m.Cpu[CpuRegister.A7] - (sp + 4L);
        if (off > 0) failures.Add($"it took {off} bytes more off the stack than it put on");
        else if (off < 0) failures.Add($"it left {-off} bytes on the stack");
        for (var r = 0; r < 15; r++)
            if ((call.Keeps & changed & (1 << r)) != 0)
                failures.Add($"it changed {RoutineCall.RegisterName(r)} (${call.AtCall(r):X8} → ${m.Cpu[CpuRegister.D0 + r]:X8}), which it is to keep ({RoutineTests.RegisterNames(call.Keeps)})");
        foreach (var check in call.Checks)
            if (Failure(m, check, used) is { } failure) failures.Add(failure);
        foreach (var guard in call.Guards)
        {
            var bytes = Read(m, guard.Address, RoutineCall.GuardLength);
            if (bytes.All(b => b == RoutineCall.GuardByte)) continue;
            failures.Add(guard.After ? $"it wrote past the end of the memory given by {guard.What}"
                : $"it wrote before the start of the memory given by {guard.What}");
        }
        return new RoutineResult(test, failures, used, run, RoutineTests.RegisterNames(changed));
    }

    private static string Check(RoutineCall call) => call.Checks.OfType<CyclesCheck>().First().Text;

    // What is not as the check says, or null
    private static string? Failure(Machine m, RoutineCheck check, long cycles)
    {
        switch (check)
        {
            case RegisterCheck c:
            {
                var mask = c.Size == 4 ? uint.MaxValue : (1u << (c.Size * 8)) - 1;
                var value = m.Cpu[CpuRegister.D0 + c.Register] & mask;
                var name = RoutineCall.RegisterName(c.Register) + (c.Size == 1 ? ".b" : c.Size == 2 ? ".w" : "");
                return value == c.Value ? null : $"{name} is {Number(value, c.Size)}, not {Number(c.Value, c.Size)}";
            }
            case FlagCheck f:
            {
                var set = (m.Cpu[CpuRegister.SR] & (1u << f.Bit)) != 0;
                return set == f.Set ? null : $"{"xnzvc"[4 - f.Bit]} is {(set ? 1 : 0)}, not {(f.Set ? 1 : 0)}";
            }
            case MemoryCheck c:
            {
                var bytes = Read(m, c.Address, c.Bytes.Length);
                if (bytes.AsSpan().SequenceEqual(c.Bytes)) return null;
                var target = c.Text[..RoutineTests.Outside(c.Text, "=")];
                if (c.IsNumber)
                    return $"{target} is {Number(Big(bytes), c.Bytes.Length)}, not {Number(Big(c.Bytes), c.Bytes.Length)}";
                return $"{target} is {RoutineTests.Show(bytes, c.IsText)}, not {RoutineTests.Show(c.Bytes, c.IsText)}";
            }
            case CyclesCheck c:
            {
                var ok = c.Equal ? cycles == c.Cycles : c.Less ? cycles < c.Cycles : cycles <= c.Cycles;
                return ok ? null : $"it took {cycles} cycles, not {c.Text[6..]}";
            }
        }
        return null;
    }

    private static uint Big(byte[] bytes) => bytes.Aggregate(0u, (v, b) => v << 8 | b);

    private static byte[] Read(Machine m, uint address, int length)
    {
        var bytes = new byte[length];
        for (var i = 0; i < length; i++) bytes[i] = m.Bus.Read8(address + (uint)i);
        return bytes;
    }

    // $0000002A (42): hex in the size, and signed
    private static string Number(uint value, int size)
    {
        var signed = size switch { 1 => (sbyte)value, 2 => (short)value, _ => (long)(int)value };
        return FormattableString.Invariant($"${value.ToString(size == 1 ? "X2" : size == 2 ? "X4" : "X8")} ({signed})");
    }

    private static LineAddress? Line(uint pc, LineAddress[] lines)
    {
        if (pc < LoadAddress) return null;
        var offset = pc - LoadAddress;
        LineAddress? found = null;
        foreach (var l in lines)
        {
            if (l.Address > offset) break;
            found = l;
        }
        return found is { } f && offset - f.Address < 32 ? f : null;
    }

    private static string Where(uint pc, LineAddress[] lines, RoutineTest test)
    {
        if (Line(pc, lines) is { } l)
            return l.File == test.File ? $"line {l.Line}" : $"{Path.GetFileName(l.File)}:{l.Line}";
        return pc >= MemoryMap.RomBase && pc < MemoryMap.RomBase + MemoryMap.RomSize ? $"${pc:X8} (in the ROM)" : $"${pc:X8}";
    }
}
