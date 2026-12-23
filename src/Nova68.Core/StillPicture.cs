namespace Nova68.Core;

/// <summary>
/// What the last picture was drawn from: the video chip's registers and the pieces of the RAM it read (the
/// bitmap, the line list, the tiles and the sprites), so that a picture that would be the same again is not
/// drawn. They are compared byte for byte: the same in gives the same out. While every picture is another (a
/// game) it notes only one in eight, so that it costs next to nothing.
/// </summary>
public sealed class StillPicture
{
    private const int Shift = 12, Page = 1 << Shift, Pages = (int)(MemoryMap.RamSize >> Shift);
    private const int MostPause = 7;

    private readonly ushort[] _from = new ushort[Pages], _to = new ushort[Pages];  // the bytes read of each page (none: _to 0)
    private readonly List<int> _pages = [];                 // … those read
    private byte[] _ram = [];                               // and what was in them, one after the other
    private byte[] _regs = [];
    private bool _kept;                                     // all of it is the last picture's
    private int _pause, _rest;                              // pictures not noted between two that are, and those left

    /// <summary>Every picture is drawn, the same or not (to compare with).</summary>
    public bool Off { get; set; }

    /// <summary>The picture being drawn is noted: <see cref="Read"/> is to be told what it reads.</summary>
    public bool Noting { get; private set; }

    /// <summary>The bytes from <paramref name="address"/>, <paramref name="length"/> of them, are read for the picture.</summary>
    public void Read(long address, long length)
    {
        var end = Math.Min(address + length, MemoryMap.RamSize);
        for (var at = Math.Max(0, address); at < end;)
        {
            var p = (int)(at >> Shift);
            var next = Math.Min(end, (long)(p + 1) << Shift);
            int from = (int)(at & (Page - 1)), to = from + (int)(next - at);
            if (_to[p] == 0)
            {
                _pages.Add(p);
                (_from[p], _to[p]) = ((ushort)from, (ushort)to);
            }
            else
            {
                if (from < _from[p]) _from[p] = (ushort)from;
                if (to > _to[p]) _to[p] = (ushort)to;
            }
            at = next;
        }
    }

    /// <summary>A picture is about to be drawn, not the same as the last.</summary>
    public void Begin()
    {
        _kept = false;
        foreach (var p in _pages) _to[p] = 0;
        _pages.Clear();
        Noting = _rest == 0;
        if (_rest > 0) _rest--;
    }

    /// <summary>It is drawn; <paramref name="whole"/>: from what the registers and the RAM have now, and nothing else.</summary>
    public void End(byte[] ram, byte[] regs, bool whole)
    {
        if (!Noting) return;
        Noting = false;
        if (!whole)
        {
            Rest();
            return;
        }
        if (_regs.Length != regs.Length) _regs = new byte[regs.Length];
        regs.CopyTo(_regs, 0);
        var length = 0;
        foreach (var p in _pages) length += _to[p] - _from[p];
        if (_ram.Length < length) _ram = new byte[length];
        var at = 0;
        foreach (var p in _pages)
        {
            var piece = ram.AsSpan((p << Shift) + _from[p], _to[p] - _from[p]);
            piece.CopyTo(_ram.AsSpan(at));
            at += piece.Length;
        }
        _kept = true;
    }

    /// <summary>Whether a picture drawn now would be the last one again. (Of the registers, those that only
    /// answer the program, <see cref="Video.Hit"/> to <see cref="Video.BeamX"/>, do not count.)</summary>
    public bool Same(byte[] ram, byte[] regs)
    {
        if (!_kept || Off) return false;
        const int answers = (int)Video.Hit, after = (int)Video.BeamX + 2;
        var same = regs.AsSpan(0, answers).SequenceEqual(_regs.AsSpan(0, answers)) && regs.AsSpan(after).SequenceEqual(_regs.AsSpan(after));
        var at = 0;
        for (var i = 0; same && i < _pages.Count; i++)
        {
            var p = _pages[i];
            var length = _to[p] - _from[p];
            same = ram.AsSpan((p << Shift) + _from[p], length).SequenceEqual(_ram.AsSpan(at, length));
            at += length;
        }
        if (same) _pause = 0;
        else Rest();
        return same;
    }

    /// <summary>What was drawn last is not known: the next picture is drawn.</summary>
    public void Forget() => _kept = false;

    // It was another picture: the next ones are not noted, the more of them the longer it has gone on
    private void Rest()
    {
        _kept = false;
        _rest = _pause;
        _pause = Math.Min(_pause * 2 + 1, MostPause);
    }
}
