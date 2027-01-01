using System.Buffers.Binary;
using Nova68.Floppy;

namespace Nova68.Tests;

/// <summary>
/// A made-up Greaseweazle with a disk drive on its cable, for the tests: it answers the commands the reader
/// sends as the real one does, and a track read is the flux of a disk image's sectors, MFM as a drive would
/// have written them (IBM's or the Amiga's), the drive turning a little too fast, each reversal a little off
/// its place, the reading begun anywhere on the track. A track written is kept as the flux that came, from
/// the index pulse to the next (what comes after that is never written), and read back as that.
/// </summary>
public sealed class FakeGreaseweazle : IFluxLine
{
    public const double Ticks = 72e6;

    /// <summary>Where the drive is wired: the bus (1 IBM PC's, 2 Shugart's) and its unit; a unit of −1: none.</summary>
    public (int Bus, int Unit) Drive = (1, 0);

    /// <summary>The cells of a track (a byte each, 1 a reversal; one turn), or null: no disk is in the drive.</summary>
    public Func<int, int, byte[]>? Disk;

    /// <summary>A disk of 1.44 or 1.76 MB: cells of 1 µs.</summary>
    public bool High;

    /// <summary>Sectors that read wrong (cylinder, head, the sector's place on the track from 0), each for so many readings of its track.</summary>
    public readonly Dictionary<(int, int, int), int> Faults = [];

    /// <summary>The cells a sector takes on a track and where the first begins, for <see cref="Faults"/>.</summary>
    public (int First, int Each) Layout;

    public int Reads, Seeks, Writes;

    /// <summary>The disk's write-protect tab is open: a track is not written, and the device says so.</summary>
    public bool Protected;

    /// <summary>Tracks (cylinder, head) that are written wrong, each so many times: some of the flux is lost.</summary>
    public readonly Dictionary<(int, int), int> Spoiled = [];

    /// <summary>The tracks written (cylinder, head), in that order.</summary>
    public readonly List<(int, int)> WrittenTracks = [];

    /// <summary>The cylinders the heads were sent to, in that order.</summary>
    public readonly List<int> Sought = [];
    public bool MotorOn, Selected;
    public int Cylinder = 33;
    public Action? OnRead;

    private readonly Queue<byte> _out = new();
    private readonly List<byte> _in = [];
    private readonly Dictionary<(int, int), int> _readsOf = [];
    private int _bus, _unit = -1, _head, _status;
    private bool _writing;
    private readonly Dictionary<(int, int), uint[]> _written = [];
    private const double Turn = 0.2 * Ticks * 0.988;            // (a drive that turns 1.2 % too fast)
    private readonly Random _random = new(68);

    public void Dispose() { }
    public void Reset() { _out.Clear(); _in.Clear(); }

    public int Read(Span<byte> bytes)
    {
        if (_out.Count == 0) throw new TimeoutException("nothing to read");
        var n = 0;
        while (n < bytes.Length && _out.Count > 0) bytes[n++] = _out.Dequeue();
        return n;
    }

    public void Write(ReadOnlySpan<byte> bytes)
    {
        _in.AddRange(bytes);
        while (true)
        {
            if (_writing)                                       // (a track's flux, till its 0)
            {
                var end = _in.IndexOf(0);
                if (end < 0) return;
                var stream = _in.GetRange(0, end + 1).ToArray();
                _in.RemoveRange(0, end + 1);
                _writing = false;
                Written(stream);
                continue;
            }
            if (_in.Count < 2 || _in.Count < _in[1]) return;
            var command = _in.GetRange(0, _in[1]).ToArray();
            _in.RemoveRange(0, command.Length);
            Do(command);
        }
    }

    private bool There => _bus == Drive.Bus && _unit == Drive.Unit && Selected;

    private void Do(byte[] c)
    {
        void Ack(int code) { _out.Enqueue(c[0]); _out.Enqueue((byte)code); }
        switch (c[0])
        {
            case 0:                                             // GetInfo
                Ack(0);
                var info = new byte[32];
                info[0] = 1; info[1] = 6; info[2] = 1; info[3] = 22; info[8] = 1;
                BinaryPrimitives.WriteUInt32LittleEndian(info.AsSpan(4), (uint)Ticks);
                foreach (var b in info) _out.Enqueue(b);
                break;
            case 14: _bus = c[2]; Ack(c[2] is 1 or 2 ? 0 : 1); break;       // SetBusType
            case 12:                                            // Select
                if (_bus == 0) { Ack(8); break; }
                _unit = c[2]; Selected = true; Ack(0);
                break;
            case 13: Selected = false; _unit = -1; Ack(0); break;           // Deselect
            case 6:                                             // Motor
                if (c[2] == Drive.Unit && _bus == Drive.Bus) MotorOn = c[3] != 0;
                Ack(0);
                break;
            case 2:                                             // Seek
                if (!Selected) { Ack(7); break; }
                if (!There) { Ack(3); break; }
                Cylinder = (sbyte)c[2]; Seeks++; Sought.Add(Cylinder); Ack(0);
                break;
            case 3: _head = c[2]; Ack(0); break;                            // Head
            case 7:                                             // ReadFlux
                Ack(0);
                Flux(BinaryPrimitives.ReadUInt32LittleEndian(c.AsSpan(2)), BinaryPrimitives.ReadUInt16LittleEndian(c.AsSpan(6)));
                break;
            case 8:                                             // WriteFlux: begun and ended at the index pulse
                if (Protected && There && Disk is not null) { Ack(6); break; }
                if (c[1] != 4 || c[2] != 1 || c[3] != 1) { Ack(1); break; }
                Ack(0);
                _writing = true;
                break;
            case 9: Ack(_status); break;                                    // GetFluxStatus
            default: Ack(1); break;                             // (erasing among them: never sent)
        }
    }

    // A track's flux has come: what of it fits between two index pulses is the track now
    private void Written(byte[] stream)
    {
        Writes++;
        _status = 0;
        _out.Enqueue(1);                                        // (done)
        if (!There || !MotorOn || Disk is null)
        {
            _status = 2;                                        // no index pulse
            return;
        }
        var flux = Greaseweazle.Decode(stream, Ticks).Flux;
        var kept = new List<uint>();
        double at = 0;
        foreach (var time in flux.AsSpan(0, flux.Length - 1))   // (the last one is never written)
        {
            if (at + time > Turn) break;
            at += time;
            kept.Add(time);
        }
        if (Spoiled.TryGetValue((Cylinder, _head), out var times) && times > 0)
        {
            Spoiled[(Cylinder, _head)] = times - 1;
            var from = kept.Count / 2;
            uint lost = 0;
            for (var k = 0; k < 400; k++) lost += kept[from + k];
            kept.RemoveRange(from, 400);
            kept.Insert(from, lost);
        }
        _written[(Cylinder, _head)] = [.. kept];
        WrittenTracks.Add((Cylinder, _head));
    }

    // A track that was written, read: its flux as it was kept, round and round, begun anywhere
    private void Back(uint[] kept, uint ticks, int pulses)
    {
        void Long(long v) { _out.Enqueue((byte)(1 | v << 1)); _out.Enqueue((byte)(1 | v >> 6)); _out.Enqueue((byte)(1 | v >> 13)); _out.Enqueue((byte)(1 | v >> 20)); }
        double start = _random.NextDouble() * Turn, end = ticks > 0 ? start + ticks : double.MaxValue, last = start;
        var fine = kept.Length > 80_000 ? 0.5 : 1;
        var seen = 0;
        for (var turn = 0; ; turn++)
        {
            double at = turn * Turn;
            if (at > start)                                     // the index pulse
            {
                if (at >= end) break;
                _out.Enqueue(255); _out.Enqueue(1);
                Long((long)(at - last));
                if (pulses > 0 && ++seen >= pulses) break;
            }
            var done = false;
            foreach (var time in kept)
            {
                at += time;
                if (at <= start) continue;
                if (at >= end) { done = true; break; }
                var took = (int)Math.Round(at - last + _random.Next(-6, 7) * fine);
                if (took < 1) took = 1;
                last += took;
                if (took < 250) _out.Enqueue((byte)took);
                else if (took < 250 + 5 * 255) { _out.Enqueue((byte)(250 + (took - 250) / 255)); _out.Enqueue((byte)(1 + (took - 250) % 255)); }
                else { _out.Enqueue(255); _out.Enqueue(2); Long(took - 249); _out.Enqueue(249); }
            }
            if (done) break;
        }
        _out.Enqueue(0);
    }

    private void Flux(uint ticks, int pulses)
    {
        Reads++;
        OnRead?.Invoke();
        _status = 0;
        if (!There || !MotorOn || Disk is null)
        {
            _status = 2;                                        // no index pulse
            _out.Enqueue(0);
            return;
        }
        if (_written.TryGetValue((Cylinder, _head), out var kept))
        {
            Back(kept, ticks, pulses);
            return;
        }
        var cells = (byte[])Disk(Cylinder, _head).Clone();
        var reading = _readsOf[(Cylinder, _head)] = _readsOf.GetValueOrDefault((Cylinder, _head)) + 1;
        foreach (var ((cylinder, head, place), times) in Faults)
            if (cylinder == Cylinder && head == _head && reading <= times)
                for (var k = 0; k < 40; k++) cells[Layout.First + place * Layout.Each + Layout.Each / 2 + k * 7] ^= 1;
        var cell = (High ? 72 : 144) * 0.988;                   // (a drive that turns 1.2 % too fast)
        var at = _random.Next(cells.Length);
        double now = 0, last = 0, end = ticks > 0 ? ticks : double.MaxValue;
        var seen = 0;
        void Long(long v) { _out.Enqueue((byte)(1 | v << 1)); _out.Enqueue((byte)(1 | v >> 6)); _out.Enqueue((byte)(1 | v >> 13)); _out.Enqueue((byte)(1 | v >> 20)); }
        while (now < end)
        {
            if (at == cells.Length)                             // the index pulse
            {
                at = 0;
                _out.Enqueue(255); _out.Enqueue(1);
                Long((long)(now - last));
                if (pulses > 0 && ++seen >= pulses) break;
            }
            now += cell;
            if (cells[at++] == 0) continue;
            var time = (int)Math.Round(now - last + _random.Next(-6, 7) * (High ? 0.5 : 1));
            last += time;
            if (time < 250) _out.Enqueue((byte)time);
            else if (time < 250 + 5 * 255) { _out.Enqueue((byte)(250 + (time - 250) / 255)); _out.Enqueue((byte)(1 + (time - 250) % 255)); }
            else { _out.Enqueue(255); _out.Enqueue(2); Long(time - 249); _out.Enqueue(249); }       // (a long one: a space, then the rest)
        }
        _out.Enqueue(0);
    }

    // ── A disk image's tracks as cells ──────────────────────────────────────────────────────────────────

    private sealed class Cells(int count)
    {
        public readonly byte[] All = new byte[count];
        public int At;
        private int _before;

        public void Bit(int bit)
        {
            All[At++] = (byte)((_before | bit) == 0 ? 1 : 0);
            All[At++] = (byte)bit;
            _before = bit;
        }

        public void Byte(int b) { for (var k = 7; k >= 0; k--) Bit(b >> k & 1); }
        public void Bytes(int b, int count) { for (var k = 0; k < count; k++) Byte(b); }

        public void Sync()                                      // $A1 with a clock cell left out: $4489
        {
            for (var k = 15; k >= 0; k--) All[At++] = (byte)(0x4489 >> k & 1);
            _before = 1;
        }

        public void Fill(int b) { while (At + 16 <= All.Length) Byte(b); while (At < All.Length) All[At++] = 0; }
    }

    /// <summary>IBM's tracks of a disk image (a PC's, an Atari ST's): so many sectors of 512 bytes a track.</summary>
    public void Ibm(byte[] image, int heads, int sectors, bool high = false)
    {
        High = high;
        _written.Clear();                                       // (another disk: nothing has been written to this one)
        var gap = high ? 84 : sectors > 9 ? 12 : 40;
        Layout = (60 * 16, (12 + 3 + 1 + 4 + 2 + 22 + 12 + 3 + 1 + 512 + 2 + gap) * 16);
        Disk = (cylinder, head) =>
        {
            var c = new Cells(high ? 200_000 : 100_000);
            if (head >= heads) { c.Fill(0); return c.All; }     // (one side only: the other never written)
            c.Bytes(0x4E, 60);
            for (var s = 1; s <= sectors; s++)
            {
                void Marked(int mark, ReadOnlySpan<byte> bytes)
                {
                    c.Bytes(0, 12);
                    ushort crc = 0xFFFF;
                    for (var k = 0; k < 3; k++) { c.Sync(); crc = Mfm.Crc(crc, 0xA1); }
                    c.Byte(mark);
                    crc = Mfm.Crc(crc, (byte)mark);
                    foreach (var b in bytes) { c.Byte(b); crc = Mfm.Crc(crc, b); }
                    c.Byte(crc >> 8); c.Byte(crc & 0xFF);
                }
                Marked(0xFE, [(byte)cylinder, (byte)head, (byte)s, 2]);
                c.Bytes(0x4E, 22);
                var at = ((cylinder * heads + head) * sectors + s - 1) * 512;
                Marked(0xFB, at + 512 <= image.Length ? image.AsSpan(at, 512) : new byte[512]);
                c.Bytes(0x4E, gap);
            }
            c.Fill(0x4E);
            return c.All;
        };
    }

    /// <summary>The Amiga's tracks of a disk image: 11 sectors a track (22 on a disk of 1.76 MB), written in one go.</summary>
    public void Amiga(byte[] image, bool high = false)
    {
        High = high;
        _written.Clear();                                       // (another disk: nothing has been written to this one)
        var sectors = high ? 22 : 11;
        Layout = (0, 544 * 16);
        Disk = (cylinder, head) =>
        {
            var c = new Cells(high ? 200_000 : 100_000);
            var track = cylinder * 2 + head;
            void Halves(ReadOnlySpan<uint> longs)               // the odd bits of them all, then the even ones
            {
                foreach (var v in longs) for (var k = 31; k > 0; k -= 2) c.Bit((int)(v >> k & 1));
                foreach (var v in longs) for (var k = 30; k >= 0; k -= 2) c.Bit((int)(v >> k & 1));
            }
            static uint Sum(ReadOnlySpan<uint> longs)
            {
                uint sum = 0;
                foreach (var v in longs) sum ^= v >> 1 & 0x55555555 ^ v & 0x55555555;
                return sum;
            }
            for (var s = 0; s < sectors; s++)
            {
                c.Bytes(0, 2);
                c.Sync(); c.Sync();
                uint[] info = [0xFF000000 | (uint)track << 16 | (uint)s << 8 | (uint)(sectors - s)];
                var label = new uint[4];
                var data = new uint[128];
                var at = (track * sectors + s) * 512;
                for (var k = 0; k < 128; k++) data[k] = BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(at + k * 4));
                Halves(info);
                Halves(label);
                Halves([Sum(info) ^ Sum(label)]);
                Halves([Sum(data)]);
                Halves(data);
            }
            c.Fill(0);
            return c.All;
        };
    }
}
