using System.Runtime.InteropServices;

namespace Nova68.Core;

/// <summary>
/// Rewinding: the machine as it was a moment ago, and before that, as far back as it has kept. Every
/// few frames (<see cref="Frame"/>) it keeps a point: the CPU's and the chips' state, packed, and of
/// the RAM only the pages that changed since the point before (the CPU core and the chips mark the
/// pages they write: <see cref="Bus.Written"/>), as they were; so too the pieces of the large arrays
/// (the sound's echoes) that changed. <see cref="Back"/> puts them back, a point at a time, and the
/// machine goes on from there. What a program did outside the machine stays done: files written,
/// connections (which are closed), a sound the host decodes itself (which plays on).
///
/// The debugger's Step Back (<see cref="RunBackTo"/>) goes back further than a point: to an instruction.
/// Each point notes how many instructions had run (<see cref="Cpu.Instructions"/>), and the rewinding
/// notes what the host gave since (a key, the mouse, text: <see cref="InputDevice.Given"/>) and where it
/// came, what it read from outside the machine for it (the clock: <see cref="HostInterface.FromOutside"/>),
/// and where each frame ended; so the machine is put back at the point before and run again from there as
/// it ran then, to the instruction asked for.
/// </summary>
public sealed class Rewind
{
    private const int Page = RamPages.Size;
    private const int Pages = RamPages.Count;
    private const int Chunk = 4096;                     // a large array's piece, in bytes

    private readonly Machine _m;
    private readonly List<Point> _points = [];
    private readonly byte[]?[] _shadow = new byte[]?[Pages];   // the RAM at the last point, a page each (null: zeros)
    private readonly List<(Array Array, byte[]?[] Chunks)> _big = [];   // the large arrays at the last point
    private int _since;                                 // frames run since the last point
    private long _bytes;                                // all that is kept
    private readonly List<Given> _input = [];           // what the host gave since the oldest point, where it came
    private long _inputBase;                            // (the number of _input[0], counted from the start)
    private readonly List<ulong> _frameEnds = [];       // the instructions run when each frame since the oldest point ended
    private readonly List<(ulong At, long Value)> _outside = [];   // what was read from outside since the oldest point
    private Queue<(ulong At, long Value)>? _again;      // running again: what was read then, to be read again

    /// <param name="machine">The machine.</param>
    /// <param name="framesApart">The frames between two points.</param>
    /// <param name="seconds">How far back it goes, at most.</param>
    /// <param name="budget">Bytes it keeps, at most (the oldest points go first).</param>
    public Rewind(Machine machine, int framesApart = 4, int seconds = 60, long budget = 192L << 20)
    {
        _m = machine;
        _m.Input.Given += Note;
        _m.Host.FromOutside = Outside;
        FramesApart = Math.Max(1, framesApart);
        MaxPoints = Math.Max(2, seconds * Timing.FrameRate / FramesApart + 1);
        Budget = budget;
    }

    public int FramesApart { get; }
    public int MaxPoints { get; }
    public long Budget { get; }

    /// <summary>The points kept.</summary>
    public int Points => _points.Count;

    /// <summary>How far back it can go, in seconds.</summary>
    public double Seconds => _points.Count == 0 ? 0 : ((_points.Count - 1) * FramesApart + _since) / (double)Timing.FrameRate;

    /// <summary>The bytes kept.</summary>
    public long Bytes => _bytes;

    /// <summary>
    /// For tests: each point looks at all of the RAM too, and counts the pages that changed without
    /// being marked as written (<see cref="Untracked"/>); they are kept all the same.
    /// </summary>
    public bool Verify { get; set; }

    /// <summary>Pages found changed that no one marked (with <see cref="Verify"/>).</summary>
    public int Untracked { get; private set; }

    /// <summary>
    /// Why rewinding stopped (a part of the machine it could not keep: the machine runs on without it),
    /// or null while it goes on. <see cref="Clear"/> tries again.
    /// </summary>
    public string? Stopped { get; private set; }

    /// <summary>A frame was run: every <see cref="FramesApart"/> frames a point is kept.</summary>
    public void Frame()
    {
        if (Stopped is not null) return;
        _frameEnds.Add(_m.Cpu.Instructions);
        if (++_since < FramesApart) return;
        try { Take(); }
        catch (Exception e) when (e is InvalidOperationException or InvalidDataException or NotSupportedException or ArgumentException)
        {
            Clear();
            Stopped = e.Message;
        }
    }

    /// <summary>Forgets what is kept (the next frame starts anew).</summary>
    public void Clear()
    {
        Stopped = null;
        _points.Clear();
        _inputBase += _input.Count;
        _input.Clear();
        _frameEnds.Clear();
        _outside.Clear();
        _big.Clear();
        Array.Clear(_shadow);
        _bytes = 0;
        _since = 0;
    }

    /// <summary>A point kept now.</summary>
    public void Take()
    {
        var big = new List<Array>();
        var chips = _m.SaveChips(big);
        _since = 0;
        if (_points.Count == 0 || !SameBig(big))
        {
            Start(chips, big);
            return;
        }
        var last = _points[^1];
        // The large arrays: each piece that changed, as it was at the last point
        for (var i = 0; i < _big.Count; i++)
        {
            var bytes = AsBytes(_big[i].Array);
            var chunks = _big[i].Chunks;
            for (var c = 0; c < chunks.Length; c++)
            {
                var now = Slice(bytes, c);
                if (Same(now, chunks[c])) continue;
                last.Add(new Piece(i, c, chunks[c]));
                chunks[c] = Copy(now);
            }
        }
        // The RAM: each page written, if it changed, as it was
        var written = _m.Bus.Written;
        var ram = _m.Bus.Ram;
        var all = written.All;
        var map = written.Map;
        for (var p = 0; p < Pages; p++)
        {
            if (!all && map[p] == 0 && !Verify) continue;
            var now = ram.AsSpan(p * Page, Page);
            if (Same(now, _shadow[p])) continue;
            if (!all && map[p] == 0) Untracked++;
            last.Add(new Piece(-1, p, _shadow[p]));
            _shadow[p] = Copy(now);
        }
        written.Clear();
        _bytes += last.Bytes - last.Counted;
        last.Counted = last.Bytes;
        Add(NewPoint(chips));
        Trim();
    }

    private Point NewPoint(byte[] chips) => new(chips, _m.Cpu.Instructions, _m.Cpu.LastPc, _inputBase + _input.Count, _m.Input.Save());

    /// <summary>
    /// Back to the last point; if the machine is there already (nothing run since), to the one before.
    /// False when there is none further back (it is then at the oldest).
    /// </summary>
    public bool Back()
    {
        if (_points.Count == 0) return false;
        var further = _since == 0;
        Restore();
        if (further)
        {
            if (_points.Count == 1)
            {
                Load(_points[0]);
                return false;
            }
            DropLast();
        }
        Load(_points[^1]);
        return true;
    }

    /// <summary>
    /// Back to the last point, as it was there, the point kept: to run something again from the same place
    /// (the tests of a program's routines, each from where the program stood). False if there is none.
    /// </summary>
    public bool ToLast()
    {
        if (_points.Count == 0) return false;
        Restore();
        Load(_points[^1]);
        return true;
    }

    // The machine as it was at the point before the last (its RAM and large arrays: Restore first), that one gone
    private void DropLast()
    {
        var before = _points[^2];
        foreach (var piece in before.Pieces)
            if (piece.Part < 0)
            {
                Put(_m.Bus.Ram.AsSpan(piece.Index * Page, Page), piece.Data);
                _shadow[piece.Index] = piece.Data;
            }
            else
            {
                Put(Slice(AsBytes(_big[piece.Part].Array), piece.Index), piece.Data);
                _big[piece.Part].Chunks[piece.Index] = piece.Data;
            }
        _bytes -= before.Counted + _points[^1].Counted;
        before.Pieces.Clear();
        before.Bytes = before.Counted = before.Chips.Length;
        _bytes += before.Counted;
        _points.RemoveAt(_points.Count - 1);
    }

    // ── Back to an instruction (the debugger's Step Back) ────────────

    /// <summary>Why <see cref="RunBackTo"/> did not go back, or null.</summary>
    public string? Why { get; private set; }

    /// <summary>
    /// Back to where <paramref name="instructions"/> instructions had run (<see cref="Cpu.Instructions"/>):
    /// the machine put back at the last point before it, and run again from there as it ran then, what the
    /// host gave given again where it came; breakpoints and the watch do not stop it. <paramref name="inFrame"/>:
    /// it stands in the frame, before the next instruction (as at a breakpoint); otherwise at the end of the
    /// frame that ended there. <paramref name="pc"/>: where the CPU must then stand, if it ran as before.
    /// False, the machine as it was, when that is further back than kept or it went another way this time
    /// (what came from outside it: a connection, the clock, a file changed since): <see cref="Why"/> says which,
    /// and the rewinding starts again from there.
    /// </summary>
    public bool RunBackTo(ulong instructions, bool inFrame = true, uint? pc = null)
    {
        Why = null;
        if (Stopped is { } off) { Why = $"rewinding is off: {off}"; return false; }
        if (_points.Count == 0 || _points[0].Instructions > instructions) { Why = "it is further back than is kept"; return false; }
        var count = _m.Cpu.Instructions;
        var lastPc = _m.Cpu.LastPc;
        byte[] state;                                   // as it is, should it go another way
        try { state = _m.SaveState(); }
        catch (Exception e) when (e is InvalidOperationException or InvalidDataException or NotSupportedException or ArgumentException)
        {
            Why = e.Message;
            return false;
        }
        var input = _m.Input.Save();
        var ok = Replay(instructions, inFrame) && (pc is null || _m.Cpu[CpuRegister.PC] == pc);
        _m.Cpu.StopAt(null);
        if (ok)
        {
            _m.Input.Load(input, held: true);           // the keys held as they are held now
            return true;
        }
        _m.LoadState(state);
        _m.Cpu.Instructions = count;
        _m.Cpu.LastPc = lastPc;
        _m.Input.Load(input);
        Clear();
        Why = "it went another way when it ran again (what came from outside the machine: a connection, the clock, a file changed)";
        return false;
    }

    /// <summary>The instructions run when the frame before ended: the one the machine stands in if
    /// <paramref name="inFrame"/>, else the one before the frame that ended at <paramref name="instructions"/>;
    /// null if that is not kept.</summary>
    public ulong? FrameStart(ulong instructions, bool inFrame)
    {
        for (var i = _frameEnds.Count - 1; i >= 0; i--)
            if (inFrame ? _frameEnds[i] <= instructions : _frameEnds[i] < instructions)
                return _frameEnds[i] >= (_points.Count > 0 ? _points[0].Instructions : ulong.MaxValue) ? _frameEnds[i] : null;
        return null;
    }

    private bool Replay(ulong target, bool inFrame)
    {
        // The frames run from the point to there, and what the host gave on the way
        Restore();
        while (_points.Count > 1 && _points[^1].Instructions > target) DropLast();
        var point = _points[^1];
        var frames = _frameEnds.Count(f => f > point.Instructions && f <= target);
        var given = _input.Skip((int)Math.Max(0, point.InputIndex - _inputBase))
            .Where(g => g.At < target || (g.At == target && (inFrame || !g.InFrame))).ToList();
        _again = new Queue<(ulong, long)>(_outside.Where(o => o.At > point.Instructions && o.At <= target));
        Load(point);
        _m.Input.Load(point.Input);
        var left = frames + 2;
        try
        {
            foreach (var g in given)
            {
                if (!RunTo(g.At, g.InFrame, ref left)) return false;
                g.Apply(_m.Input);                      // (noted again, as it comes)
            }
            return RunTo(target, inFrame, ref left);
        }
        finally { _again = null; }
    }

    // A value read from outside: noted; running again, the one read then (if it is read where it was)
    private long Outside(long read)
    {
        var at = _m.Cpu.Instructions;
        while (_again is { Count: > 0 } again && again.Peek().At <= at)
        {
            var then = again.Dequeue();
            if (then.At == at) read = then.Value;
        }
        _outside.Add((at, read));
        return read;
    }

    // Run on to where so many instructions have run, in the frame or at its end
    private bool RunTo(ulong at, bool inFrame, ref int frames)
    {
        _m.Cpu.StopAt(at);
        for (var runs = 0; runs < 100_000; runs++)
        {
            var count = _m.Cpu.Instructions;
            if (count > at || (count == at && _m.InFrame && !inFrame)) return false;
            if (count == at && _m.InFrame == inFrame) return true;
            if (!_m.Run())
            {
                Frame();                                // a frame ended: noted, and points kept as they come
                if (--frames < 0) return false;
            }
        }
        return false;
    }

    // What the host gave, where the machine stood (a mouse moved again where nothing ran between: the last move)
    private void Note(InputDevice.InputKind kind, Action<InputDevice> apply)
    {
        var given = new Given(_m.Cpu.Instructions, _m.InFrame, kind, apply);
        if (kind == InputDevice.InputKind.Mouse && _input.Count > 0 && _input[^1] is { Kind: InputDevice.InputKind.Mouse } last
            && last.At == given.At && last.InFrame == given.InFrame)
            _input[^1] = given;
        else _input.Add(given);
    }

    private readonly record struct Given(ulong At, bool InFrame, InputDevice.InputKind Kind, Action<InputDevice> Apply);

    // The RAM's pages written since the last point, and the large arrays, as they were at it
    private void Restore()
    {
        var written = _m.Bus.Written;
        var ram = _m.Bus.Ram;
        for (var p = 0; p < Pages; p++)
        {
            if (!written.All && written.Map[p] == 0) continue;
            var now = ram.AsSpan(p * Page, Page);
            if (!Same(now, _shadow[p])) Put(now, _shadow[p]);
        }
        written.Clear();
        foreach (var (array, chunks) in _big)
        {
            var bytes = AsBytes(array);
            for (var c = 0; c < chunks.Length; c++)
            {
                var now = Slice(bytes, c);
                if (!Same(now, chunks[c])) Put(now, chunks[c]);
            }
        }
    }

    private void Load(Point point)
    {
        _m.LoadChips(point.Chips, _big.Select(b => b.Array));
        _m.Bus.Written.Clear();         // (what LoadChips wrote is as the point has it)
        _since = 0;
        _m.Cpu.Instructions = point.Instructions;
        _m.Cpu.LastPc = point.LastPc;
        var keep = (int)Math.Clamp(point.InputIndex - _inputBase, 0, _input.Count);   // (what came after: gone with it)
        _input.RemoveRange(keep, _input.Count - keep);
        var frames = _frameEnds.FindLastIndex(f => f <= point.Instructions) + 1;
        _frameEnds.RemoveRange(frames, _frameEnds.Count - frames);
        var read = _outside.FindLastIndex(o => o.At <= point.Instructions) + 1;
        _outside.RemoveRange(read, _outside.Count - read);
    }

    // The first point, or a machine whose large arrays are other ones: all of it looked at, from now on
    private void Start(byte[] chips, List<Array> big)
    {
        _points.Clear();
        _bytes = 0;
        _inputBase += _input.Count;
        _input.Clear();
        var ram = _m.Bus.Ram;
        for (var p = 0; p < Pages; p++)
        {
            var now = ram.AsSpan(p * Page, Page);
            _shadow[p] = now.IndexOfAnyExcept((byte)0) < 0 ? null : now.ToArray();
        }
        _m.Bus.Written.Clear();
        _big.Clear();
        foreach (var array in big)
        {
            var bytes = AsBytes(array);
            var chunks = new byte[]?[(bytes.Length + Chunk - 1) / Chunk];
            for (var c = 0; c < chunks.Length; c++) chunks[c] = Copy(Slice(bytes, c));
            _big.Add((array, chunks));
        }
        _frameEnds.RemoveAll(f => f < _m.Cpu.Instructions);
        _outside.RemoveAll(o => o.At <= _m.Cpu.Instructions);
        Add(NewPoint(chips));
    }

    private bool SameBig(List<Array> big)
    {
        if (big.Count != _big.Count) return false;
        for (var i = 0; i < big.Count; i++)
            if (!ReferenceEquals(big[i], _big[i].Array)) return false;
        return true;
    }

    private void Add(Point point)
    {
        _points.Add(point);
        point.Counted = point.Bytes;
        _bytes += point.Counted;
    }

    // The oldest points go while there are too many, or too much is kept
    private void Trim()
    {
        var drop = 0;
        var bytes = _bytes;
        while (_points.Count - drop > 2 && (_points.Count - drop > MaxPoints || bytes > Budget))
            bytes -= _points[drop++].Counted;
        if (drop == 0) return;
        _points.RemoveRange(0, drop);
        _bytes = bytes;
        var oldest = _points[0];
        var gone = (int)Math.Clamp(oldest.InputIndex - _inputBase, 0, _input.Count);
        _input.RemoveRange(0, gone);
        _inputBase += gone;
        _frameEnds.RemoveRange(0, _frameEnds.FindIndex(f => f >= oldest.Instructions) is var i and >= 0 ? i : _frameEnds.Count);
        _outside.RemoveRange(0, _outside.FindIndex(o => o.At > oldest.Instructions) is var j and >= 0 ? j : _outside.Count);
    }

    private static Span<byte> AsBytes(Array array) =>
        MemoryMarshal.CreateSpan(ref MemoryMarshal.GetArrayDataReference(array), array.Length * Marshal.SizeOf(array.GetType().GetElementType()!));

    private static Span<byte> Slice(Span<byte> bytes, int chunk) =>
        bytes.Slice(chunk * Chunk, Math.Min(Chunk, bytes.Length - chunk * Chunk));

    // Equal to the kept copy (null: all zeros)
    private static bool Same(ReadOnlySpan<byte> now, byte[]? kept) =>
        kept is null ? now.IndexOfAnyExcept((byte)0) < 0 : now.SequenceEqual(kept);

    private static byte[]? Copy(ReadOnlySpan<byte> now) =>
        now.IndexOfAnyExcept((byte)0) < 0 ? null : now.ToArray();

    private static void Put(Span<byte> into, byte[]? kept)
    {
        if (kept is null) into.Clear();
        else kept.CopyTo(into);
    }

    private readonly record struct Piece(int Part, int Index, byte[]? Data);   // Part −1: a page of the RAM

    // A point: the chips' state then, and what changed between it and the next, as it was at it; the
    // instructions run then, the number of what the host gave next, and the input as it was
    private sealed class Point(byte[] chips, ulong instructions, uint lastPc, long inputIndex, InputDevice.State input)
    {
        public byte[] Chips { get; } = chips;
        public ulong Instructions { get; } = instructions;
        public uint LastPc { get; } = lastPc;
        public long InputIndex { get; } = inputIndex;
        public InputDevice.State Input { get; } = input;
        public List<Piece> Pieces { get; } = [];
        public long Bytes { get; set; } = chips.Length;
        public long Counted { get; set; }               // (of Bytes, in the rewinding's total)

        public void Add(Piece piece)
        {
            Pieces.Add(piece);
            Bytes += piece.Data?.Length ?? 0;
        }
    }
}
