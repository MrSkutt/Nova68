using System.Buffers.Binary;

namespace Nova68.Floppy;

/// <summary>What went wrong with the real disk drive.</summary>
public enum FloppyError
{
    /// <summary>No Greaseweazle is on a USB port (or it does not answer).</summary>
    NoDevice,
    /// <summary>The Greaseweazle has no disk drive that finds its track 0.</summary>
    NoDrive,
    /// <summary>No disk is in the drive (it gives no index pulse).</summary>
    NoDisk,
    /// <summary>The disk is none of those read: a PC's (720 KB, 1.44 MB), an Atari ST's, an Amiga's.</summary>
    UnknownDisk,
    /// <summary>The Greaseweazle said no to a command, or said something that is not an answer.</summary>
    Device,
    /// <summary>The reading was stopped.</summary>
    Stopped,
    /// <summary>The disk is write-protected (its tab is open): nothing was written.</summary>
    WriteProtected,
    /// <summary>A track did not read back as it was written (the disk is worn, or the drive does not write).</summary>
    NotWritten,
    /// <summary>The disk in the drive is not the one that is shown any more.</summary>
    AnotherDisk,
}

public sealed class FloppyException(FloppyError error, string message) : Exception(message)
{
    public FloppyError Error { get; } = error;
}

/// <summary>The bytes to and from a Greaseweazle: its USB serial port, or a made-up one in tests.</summary>
public interface IFluxLine : IDisposable
{
    void Write(ReadOnlySpan<byte> bytes);

    /// <summary>Some bytes, one at least, as they come. A <see cref="TimeoutException"/> if none does in time.</summary>
    int Read(Span<byte> bytes);

    /// <summary>What is underway at either end forgotten (the device: by the port's speed set to 10000 and back).</summary>
    void Reset();
}

/// <summary>A track as it was read: the times between its flux reversals, and where the index pulses came.</summary>
/// <param name="Flux">Each time between two reversals, in the device's ticks.</param>
/// <param name="Index">Each index pulse: the ticks from the start of the reading to it.</param>
/// <param name="TicksPerSecond">The device's clock.</param>
public sealed record FluxTrack(uint[] Flux, long[] Index, double TicksPerSecond);

/// <summary>
/// A Greaseweazle (Keir Fraser's, github.com/keirf/greaseweazle): a small board between a USB port and a disk
/// drive's 34-pin cable, that reads a track as the times between its flux reversals. Its protocol, as its own
/// host tools speak it: a command is its number, its whole length, then what it takes; the answer is the
/// number again and a byte that is 0 when all is well. Times are in ticks of the device's own clock (72 MHz
/// on the first model), which it tells with its version (GetInfo). A track's flux comes as a stream that a 0
/// ends: a byte 1–249 is a time; 250–254 and a byte more a longer one; 255 an opcode (1 an index pulse, 2 a
/// space with no reversal) and 28 bits in four bytes, each one's lowest bit set so that no byte is 0.
/// The bus is IBM PC's (drive A after the cable's twist: unit 0) or Shugart's (units 0–3, by their jumpers).
/// A track is written as it is read: the flux of a turn sent as the same stream, begun and ended by the
/// drive's index pulse (WriteFlux); a disk whose tab is open is refused by the device itself. Writing is only
/// ever begun by <see cref="RealDisk.Write"/>, for a whole disk, which NovaOS asks before.
/// </summary>
public sealed class Greaseweazle : IDisposable
{
    private const byte CmdGetPin = 20, CmdNoClickStep = 22;
    private const byte CmdGetInfo = 0, CmdSeek = 2, CmdHead = 3, CmdMotor = 6, CmdReadFlux = 7, CmdWriteFlux = 8, CmdGetFluxStatus = 9,
        CmdSelect = 12, CmdDeselect = 13, CmdSetBusType = 14;
    private const byte AckNoIndex = 2, AckNoTrk0 = 3, AckFluxOverflow = 4, AckFluxUnderflow = 5, AckWriteProtected = 6;

    private static readonly string[] Acks =
    [
        "okay", "bad command", "no index pulse", "track 0 not found", "flux overflow", "flux underflow", "the disk is write protected",
        "no drive unit selected", "no bus type set", "no such unit", "no such pin", "no such cylinder", "out of memory", "out of flash",
    ];

    private readonly IFluxLine _line;

    /// <summary>The firmware's version, and the board's model (1: F1, 7: F7 …).</summary>
    public int Major { get; }
    public int Minor { get; }
    public int Model { get; }

    /// <summary>The ticks a second all its times are counted in.</summary>
    public double TicksPerSecond { get; }

    public Greaseweazle(IFluxLine line)
    {
        _line = line;
        try
        {
            line.Reset();
            Command([CmdGetInfo, 3, 0]);
            Span<byte> info = stackalloc byte[32];
            Read(info);
            (Major, Minor) = (info[0], info[1]);
            TicksPerSecond = BinaryPrimitives.ReadUInt32LittleEndian(info[4..]);
            Model = info[8] == 0 ? 1 : info[8];
            if (info[2] == 0) throw new FloppyException(FloppyError.Device, "the Greaseweazle is in its update mode");
            if (TicksPerSecond < 1e6) throw new FloppyException(FloppyError.Device, "the Greaseweazle told no clock");
        }
        catch (Exception e) when (e is TimeoutException or IOException or InvalidOperationException or UnauthorizedAccessException)
        {
            throw new FloppyException(FloppyError.NoDevice, "no Greaseweazle answers: " + e.Message);
        }
    }

    public string Name => $"Greaseweazle {(Model == 1 ? "F1" : Model == 7 ? "F7" : "V" + Model)}, firmware {Major}.{Minor}";

    private void Read(Span<byte> to)
    {
        while (to.Length > 0)
        {
            var n = _line.Read(to);
            if (n <= 0) throw new TimeoutException("no answer");
            to = to[n..];
        }
    }

    // A command sent and its answer read → what it said (0: all well)
    private byte Ask(ReadOnlySpan<byte> command)
    {
        _line.Write(command);
        Span<byte> answer = stackalloc byte[2];
        Read(answer);
        if (answer[0] != command[0]) throw new FloppyException(FloppyError.Device, $"the Greaseweazle answered another command ({answer[0]}, not {command[0]})");
        return answer[1];
    }

    private void Command(ReadOnlySpan<byte> command)
    {
        var ack = Ask(command);
        if (ack != 0) throw Said(ack);
    }

    private static FloppyException Said(byte ack) => new(
        ack switch { AckNoIndex => FloppyError.NoDisk, AckNoTrk0 => FloppyError.NoDrive, AckWriteProtected => FloppyError.WriteProtected, _ => FloppyError.Device },
        "the Greaseweazle: " + (ack < Acks.Length ? Acks[ack] : "error " + ack));

    /// <summary>
    /// The track under the head written: the flux (the times between its reversals, in ticks) from the drive's
    /// index pulse on, until the next one. All that was on the track is gone. A disk whose write-protect tab
    /// is open is not written: <see cref="FloppyError.WriteProtected"/>.
    /// </summary>
    public void WriteFlux(ReadOnlySpan<uint> flux)
    {
        var stream = Encode(flux, TicksPerSecond);
        for (var tries = 0; ; tries++)
        {
            Command([CmdWriteFlux, 4, 1, 1]);                   // (begun at the index pulse, ended at the next)
            _line.Write(stream);
            Span<byte> done = stackalloc byte[1];
            Read(done);
            var ack = Ask([CmdGetFluxStatus, 2]);
            if (ack == AckFluxUnderflow && tries < 5) continue; // (the USB port was too slow for it: again)
            if (ack != 0) throw Said(ack);
            return;
        }
    }

    /// <summary>Flux as the stream the device takes to write: as it sends what it reads, a 0 last.</summary>
    public static byte[] Encode(ReadOnlySpan<uint> flux, double ticksPerSecond)
    {
        var stream = new List<byte>(flux.Length + 16);
        void Time(uint time)
        {
            if (time == 0) return;
            if (time < 250) stream.Add((byte)time);
            else if (time < 250 + 5 * 255) { stream.Add((byte)(250 + (time - 250) / 255)); stream.Add((byte)(1 + (time - 250) % 255)); }
            else                                                // (a long one: a space with no reversal, then the rest)
            {
                var space = time - 249;
                stream.Add(255); stream.Add(2);
                stream.Add((byte)(1 | space << 1)); stream.Add((byte)(1 | space >> 6)); stream.Add((byte)(1 | space >> 13)); stream.Add((byte)(1 | space >> 20));
                stream.Add(249);
            }
        }
        foreach (var time in flux) Time(time);
        Time((uint)Math.Round(100e-6 * ticksPerSecond));        // (one more, never written: the writing ends as it is taken up,
        stream.Add(0);                                          //   so the last real one is written whole)
        return [.. stream];
    }

    /// <summary>The bus the drive is on: 1 IBM PC's, 2 Shugart's.</summary>
    public void SetBus(int type) => Command([CmdSetBusType, 3, (byte)type]);

    public void Select(int unit) => Command([CmdSelect, 3, (byte)unit]);

    public void Deselect() => Command([CmdDeselect, 2]);

    /// <summary>The unit's motor on (it waits until it is up to speed) or off.</summary>
    public void Motor(int unit, bool on) => Command([CmdMotor, 4, (byte)unit, (byte)(on ? 1 : 0)]);

    /// <summary>The heads to a cylinder. To 0: by the drive's own track 0 signal.</summary>
    public void Seek(int cylinder)
    {
        Cylinder = null;
        Command([CmdSeek, 3, (byte)(sbyte)cylinder]);
        Cylinder = cylinder;
    }

    /// <summary>The cylinder the heads were last sent to; null if that is not known.</summary>
    public int? Cylinder { get; private set; }

    public void Head(int head) => Command([CmdHead, 3, (byte)head]);

    /// <summary>
    /// A pin of the drive's cable, as the selected drive holds it: true high. Pin 34 is the disk change
    /// signal of a PC's drive: low from when the disk is taken out until a step is asked for with a disk in.
    /// </summary>
    public bool Pin(int pin)
    {
        Command([CmdGetPin, 3, (byte)pin]);
        Span<byte> level = stackalloc byte[1];
        Read(level);
        return level[0] != 0;
    }

    /// <summary>A step outward asked of the drive at track 0: its head does not move and nothing is heard, but the disk change signal is told anew.</summary>
    public void QuietStep() => Command([CmdNoClickStep, 2]);

    /// <summary>
    /// The track under the head read: until so many index pulses have come (0: any), or for so many ticks
    /// (0: no limit). With index pulses asked for, a drive that gives none has no disk in it.
    /// </summary>
    public FluxTrack ReadFlux(uint ticks, int indexPulses)
    {
        for (var tries = 0; ; tries++)
        {
            Span<byte> command = stackalloc byte[8];
            command[0] = CmdReadFlux;
            command[1] = 8;
            BinaryPrimitives.WriteUInt32LittleEndian(command[2..], ticks);
            BinaryPrimitives.WriteUInt16LittleEndian(command[6..], (ushort)indexPulses);
            Command(command);
            var stream = new List<byte>(1 << 17);
            var part = new byte[1 << 14];
            while (stream.Count == 0 || stream[^1] != 0)
            {
                var n = _line.Read(part);
                if (n <= 0) throw new TimeoutException("the flux stopped");
                stream.AddRange(part.AsSpan(0, n));
                if (stream.Count > 1 << 26) throw new FloppyException(FloppyError.Device, "the flux never ended");
            }
            var ack = Ask([CmdGetFluxStatus, 2]);
            if (ack == AckFluxOverflow && tries < 5) continue;         // (the USB port was too slow for it: again)
            if (ack != 0)
                throw new FloppyException(ack == AckNoIndex ? FloppyError.NoDisk : FloppyError.Device,
                    "the Greaseweazle: " + (ack < Acks.Length ? Acks[ack] : "error " + ack));
            return Decode(System.Runtime.InteropServices.CollectionsMarshal.AsSpan(stream), TicksPerSecond);
        }
    }

    /// <summary>A flux stream, as the device sends it, as times and index pulses.</summary>
    public static FluxTrack Decode(ReadOnlySpan<byte> stream, double ticksPerSecond)
    {
        var flux = new List<uint>(stream.Length);
        var index = new List<long>();
        long ticks = 0, now = 0;                                // (since the last reversal; since the start, to it)
        for (var i = 0; i < stream.Length; i++)
        {
            int b = stream[i];
            if (b == 0) break;
            if (b == 255)
            {
                if (i + 5 >= stream.Length) break;
                var opcode = stream[i + 1];
                long value = (stream[i + 2] & 254) >> 1 | (stream[i + 3] & 254) << 6 | (stream[i + 4] & 254) << 13 | (stream[i + 5] & 254) << 20;
                i += 5;
                if (opcode == 1) index.Add(now + ticks + value);
                else if (opcode == 2) ticks += value;
                else throw new FloppyException(FloppyError.Device, "the flux has an opcode that is not known (" + opcode + ")");
                continue;
            }
            if (b >= 250)
            {
                if (i + 1 >= stream.Length) break;
                b = 250 + (b - 250) * 255 + stream[++i] - 1;
            }
            ticks += b;
            flux.Add((uint)Math.Min(ticks, uint.MaxValue));
            now += ticks;
            ticks = 0;
        }
        return new FluxTrack([.. flux], [.. index], ticksPerSecond);
    }

    public void Dispose() => _line.Dispose();
}
