using System.Buffers.Binary;
namespace Nova68.Floppy;

/// <summary>
/// A track's flux made bits, and the bits sectors. MFM: each data bit is two cells on the disk, a clock cell
/// and the data's; a reversal of the flux is a 1, and between two reversals are one, two or three cells
/// without (so 4, 6 or 8 µs on a disk of 720 or 880 KB, whose cell is 2 µs; half that on one of 1.44 MB).
/// The times are followed by a clock that is nudged by each reversal (its pace by a twentieth of how far off
/// the reversal came, its phase by six tenths), as a drive's speed is never quite the disk's.
/// A sector is found by its sync, a pattern that breaks MFM's rule for clock cells and so comes nowhere
/// else: $4489. An Amiga's track is eleven sectors written in one go (22 on a disk of 1.76 MB): two syncs,
/// then the sector's number and track, a label, two sums and 512 bytes, each part with its odd bits first
/// and its even bits after. IBM's (a PC's, an Atari ST's): three syncs and $FE before a sector's address
/// (cylinder, head, number, size), three and $FB before its bytes, a CRC after each.
/// </summary>
public static class Mfm
{
    /// <summary>A cell's ticks on the disk this flux is from, and whether it is a high density one's (1 µs).</summary>
    public static (double Cell, bool High) Cell(ReadOnlySpan<uint> flux, double ticksPerSecond)
    {
        // The shortest time that is common is two cells
        var some = flux[..Math.Min(flux.Length, 20000)].ToArray();
        Array.Sort(some);
        var shortest = some.Length == 0 ? 0 : some[some.Length / 10] / ticksPerSecond;
        var high = shortest < 3e-6;
        return ((high ? 1e-6 : 2e-6) * ticksPerSecond, high);
    }

    /// <summary>The flux as cells: a byte a cell, 1 where the flux turned.</summary>
    public static byte[] Bits(ReadOnlySpan<uint> flux, double cell)
    {
        long all = 0;
        foreach (var f in flux) all += f;
        var bits = new byte[(int)Math.Min(all / (cell * 0.85) + 64, 1 << 26)];
        var count = 0;
        double clock = cell, least = cell * 0.9, most = cell * 1.1, ticks = 0;
        foreach (var f in flux)
        {
            ticks += f;
            if (ticks < clock / 2) continue;                    // (too soon to be a cell of its own)
            var zeros = 0;
            while (true)
            {
                ticks -= clock;
                if (ticks < clock / 2) break;
                zeros++;
                if (count < bits.Length) bits[count++] = 0;
            }
            if (count < bits.Length) bits[count++] = 1;
            if (zeros <= 3) clock = Math.Clamp(clock + ticks * 0.05, least, most);
            else clock = cell;                                  // (no MFM: the clock as it should be)
            ticks *= 0.4;
        }
        return bits.AsSpan(0, count).ToArray();
    }

    private static uint Raw(byte[] bits, int at, int count)
    {
        uint v = 0;
        for (var k = 0; k < count; k++) v = v << 1 | bits[at + k];
        return v;
    }

    /// <summary>
    /// The Amiga's sectors found in a track's cells, each that is whole (both its sums right) and says it is
    /// of this track put in <paramref name="sectors"/> by its number, if it is not there already.
    /// </summary>
    public static void Amiga(byte[] bits, int track, Dictionary<int, byte[]> sectors)
    {
        const int cells = 1080 * 8;                             // a sector after its syncs
        uint window = 0;
        for (var i = 0; i + cells < bits.Length; i++)
        {
            window = window << 1 | bits[i];
            if (window != 0x44894489) continue;
            var at = i + 1;
            static uint Join(uint odd, uint even) => (odd & 0x55555555) << 1 | even & 0x55555555;
            var info = Join(Raw(bits, at, 32), Raw(bits, at + 32, 32));
            int format = (int)(info >> 24), itsTrack = (int)(info >> 16 & 0xFF), number = (int)(info >> 8 & 0xFF);
            if (format != 0xFF || itsTrack != track || number >= 22 || sectors.ContainsKey(number)) continue;
            uint sum = 0;
            for (var k = 0; k < 10; k++) sum ^= Raw(bits, at + k * 32, 32);
            if ((sum & 0x55555555) != Join(Raw(bits, at + 320, 32), Raw(bits, at + 352, 32))) continue;
            var data = new byte[512];
            sum = 0;
            for (var k = 0; k < 128; k++)
            {
                uint odd = Raw(bits, at + 448 + k * 32, 32), even = Raw(bits, at + 448 + 4096 + k * 32, 32);
                sum ^= odd ^ even;
                var value = Join(odd, even);
                data[k * 4] = (byte)(value >> 24); data[k * 4 + 1] = (byte)(value >> 16); data[k * 4 + 2] = (byte)(value >> 8); data[k * 4 + 3] = (byte)value;
            }
            if ((sum & 0x55555555) != Join(Raw(bits, at + 384, 32), Raw(bits, at + 416, 32))) continue;
            sectors[number] = data;
            i = at + cells - 64;                                // (on, past it)
        }
    }

    /// <summary>CRC-16 as IBM's sectors have it (CCITT's polynomial, $FFFF to begin with), a byte more.</summary>
    public static ushort Crc(ushort crc, byte b)
    {
        crc ^= (ushort)(b << 8);
        for (var k = 0; k < 8; k++) crc = (ushort)((crc & 0x8000) != 0 ? crc << 1 ^ 0x1021 : crc << 1);
        return crc;
    }

    /// <summary>
    /// IBM's sectors found in a track's cells, each of 512 bytes whose address says this cylinder and whose
    /// CRCs are right put in <paramref name="sectors"/> by its number (1 the first), if it is not there already.
    /// </summary>
    public static void Ibm(byte[] bits, int cylinder, Dictionary<int, byte[]> sectors)
    {
        byte Byte(int at)
        {
            var b = 0;
            for (var k = 0; k < 8; k++) b = b << 1 | bits[at + k * 2 + 1];
            return (byte)b;
        }
        ushort Start(byte mark)                                 // (the sum of the three syncs, $A1 each, and the mark)
        {
            ushort crc = 0xFFFF;
            for (var k = 0; k < 3; k++) crc = Crc(crc, 0xA1);
            return Crc(crc, mark);
        }
        uint window = 0;
        int number = -1, size = 0, addressEnd = 0;
        for (var i = 0; i + 16 * 8 < bits.Length; i++)
        {
            window = window << 1 | bits[i];
            if ((window & 0xFFFF) != 0x4489) continue;
            var at = i + 1;
            while (at + 32 < bits.Length && Raw(bits, at, 16) == 0x4489) at += 16;
            var mark = Byte(at);
            at += 16;
            if (mark == 0xFE)
            {
                if (at + 6 * 16 > bits.Length) break;
                var crc = Start(mark);
                Span<byte> address = stackalloc byte[6];
                for (var k = 0; k < 6; k++) crc = Crc(crc, address[k] = Byte(at + k * 16));
                number = -1;
                if (crc != 0 || address[0] != cylinder) continue;
                (number, size, addressEnd) = (address[2], 128 << (address[3] & 3), at + 6 * 16);
                i = addressEnd - 1;
            }
            else if (mark is 0xFB or 0xF8 && number >= 0 && at - addressEnd < 1100)
            {
                var wanted = number;
                number = -1;
                if (size != 512 || at + (size + 2) * 16 > bits.Length || sectors.ContainsKey(wanted)) continue;
                var crc = Start(mark);
                var data = new byte[size];
                for (var k = 0; k < size; k++) crc = Crc(crc, data[k] = Byte(at + k * 16));
                crc = Crc(Crc(crc, Byte(at + size * 16)), Byte(at + (size + 1) * 16));
                if (crc != 0) continue;
                sectors[wanted] = data;
                i = at + (size + 2) * 16 - 1;
            }
        }
    }

    // ── Writing: a track's cells made from its sectors ─────────────────────────────────────────────────

    private sealed class Track(int length)
    {
        public readonly List<byte> Cells = new(length + length / 8);
        private int _before;

        // A bit of data: its clock cell (1 only between two 0s), then itself
        public void Bit(int bit)
        {
            Cells.Add((byte)((_before | bit) == 0 ? 1 : 0));
            Cells.Add((byte)bit);
            _before = bit;
        }

        public void Byte(int b) { for (var k = 7; k >= 0; k--) Bit(b >> k & 1); }
        public void Bytes(int b, int count) { for (var k = 0; k < count; k++) Byte(b); }

        // Sixteen cells as they are: a sync, which no data gives ($4489: $A1 with a clock cell left out)
        public void Raw(int cells, int lastBit)
        {
            for (var k = 15; k >= 0; k--) Cells.Add((byte)(cells >> k & 1));
            _before = lastBit;
        }

        // The rest of the turn: whole bytes of the gap's
        public byte[] Filled(int b)
        {
            while (Cells.Count + 16 <= length) Byte(b);
            return [.. Cells];
        }
    }

    /// <summary>The cells of a turn of an IBM track: 2 µs each on a disk of 720 KB, 1 µs on one of 1.44 MB.</summary>
    public static int TurnCells(bool high) => high ? 200_000 : 100_000;

    /// <summary>
    /// An IBM track's cells from the index pulse on, as a PC formats and writes it (System 34: the gap, the
    /// index mark, then each sector's address and its 512 bytes, both with their CRC, and the gaps between),
    /// for a turn of the disk: <paramref name="data"/> is the track's sectors one after the other.
    /// </summary>
    public static byte[] IbmTrack(ReadOnlySpan<byte> data, int cylinder, int head, int sectors, bool high)
    {
        var t = new Track(TurnCells(high));
        void Marked(int mark, ReadOnlySpan<byte> bytes)
        {
            t.Bytes(0, 12);
            ushort crc = 0xFFFF;
            for (var k = 0; k < 3; k++) { t.Raw(0x4489, 1); crc = Crc(crc, 0xA1); }
            t.Byte(mark);
            crc = Crc(crc, (byte)mark);
            foreach (var b in bytes) { t.Byte(b); crc = Crc(crc, b); }
            t.Byte(crc >> 8); t.Byte(crc & 0xFF);
        }
        t.Bytes(0x4E, 80);
        t.Bytes(0, 12);
        for (var k = 0; k < 3; k++) t.Raw(0x5224, 0);           // (the index mark: $C2 with a clock cell left out, then $FC)
        t.Byte(0xFC);
        t.Bytes(0x4E, 50);
        for (var s = 0; s < sectors; s++)
        {
            Marked(0xFE, [(byte)cylinder, (byte)head, (byte)(s + 1), 2]);
            t.Bytes(0x4E, 22);
            Marked(0xFB, data.Slice(s * 512, 512));
            t.Bytes(0x4E, 84);                                  // (shorter than a PC formats 1.44 MB with: room for a drive that turns fast)
        }
        return t.Filled(0x4E);
    }

    /// <summary>
    /// An Amiga track's cells from the index pulse on, as AmigaDOS writes it: its 11 sectors one after the
    /// other (two zero bytes, two syncs, then what tells which sector it is, its label, the two sums and its
    /// 512 bytes, each as its odd bits and then its even ones), and zeros for the rest of the turn.
    /// <paramref name="track"/> is the cylinder × 2 + the side.
    /// </summary>
    public static byte[] AmigaTrack(ReadOnlySpan<byte> data, int track)
    {
        const int sectors = 11;
        var t = new Track(TurnCells(false));
        void Halves(ReadOnlySpan<uint> longs)
        {
            foreach (var v in longs) for (var k = 31; k > 0; k -= 2) t.Bit((int)(v >> k & 1));
            foreach (var v in longs) for (var k = 30; k >= 0; k -= 2) t.Bit((int)(v >> k & 1));
        }
        static uint Sum(ReadOnlySpan<uint> longs)
        {
            uint sum = 0;
            foreach (var v in longs) sum ^= v >> 1 & 0x55555555 ^ v & 0x55555555;
            return sum;
        }
        t.Bytes(0, 32);
        Span<uint> label = stackalloc uint[4];
        Span<uint> longs = stackalloc uint[128];
        for (var s = 0; s < sectors; s++)
        {
            t.Bytes(0, 2);
            t.Raw(0x4489, 1); t.Raw(0x4489, 1);
            ReadOnlySpan<uint> info = [0xFF000000 | (uint)track << 16 | (uint)s << 8 | (uint)(sectors - s)];
            for (var k = 0; k < 128; k++) longs[k] = BinaryPrimitives.ReadUInt32BigEndian(data.Slice(s * 512 + k * 4, 4));
            Halves(info);
            Halves(label);
            Halves([Sum(info) ^ Sum(label)]);
            Halves([Sum(longs)]);
            Halves(longs);
        }
        return t.Filled(0);
    }

    /// <summary>
    /// The times between the reversals of a track's cells, in ticks: the flux that writes it. The cells are
    /// those of a turn; a tenth more of the gap they end with follows, for a drive that turns too slowly (the
    /// writing ends at the index pulse, wherever in the gap that comes).
    /// </summary>
    public static uint[] Flux(ReadOnlySpan<byte> cells, double cellTicks)
    {
        var flux = new List<uint>(cells.Length / 2 + cells.Length / 20);
        double ticks = 0;
        void Cell(byte cell)
        {
            ticks += cellTicks;
            if (cell == 0) return;
            var whole = Math.Round(ticks);
            flux.Add((uint)whole);
            ticks -= whole;
        }
        foreach (var cell in cells) Cell(cell);
        var gap = cells[^32..];
        for (var k = cells.Length / 320; k > 0; k--)
            foreach (var cell in gap) Cell(cell);
        return [.. flux];
    }
}
