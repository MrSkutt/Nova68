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

    /// <param name="machine">The machine.</param>
    /// <param name="framesApart">The frames between two points.</param>
    /// <param name="seconds">How far back it goes, at most.</param>
    /// <param name="budget">Bytes it keeps, at most (the oldest points go first).</param>
    public Rewind(Machine machine, int framesApart = 4, int seconds = 60, long budget = 192L << 20)
    {
        _m = machine;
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
        if (Stopped is not null || ++_since < FramesApart) return;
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
        Add(new Point(chips));
        Trim();
    }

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
        Load(_points[^1]);
        return true;
    }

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
    }

    // The first point, or a machine whose large arrays are other ones: all of it looked at, from now on
    private void Start(byte[] chips, List<Array> big)
    {
        _points.Clear();
        _bytes = 0;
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
        Add(new Point(chips));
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

    // A point: the chips' state then, and what changed between it and the next, as it was at it
    private sealed class Point(byte[] chips)
    {
        public byte[] Chips { get; } = chips;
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
