using System.Buffers.Binary;

namespace Nova68.Assembler;

/// <summary>
/// Packs a program (.n68: a TOS program, $601A) as Atomik and Pack-Ice did on the Atari ST: its text,
/// data and relocation table squeezed (an LZ of our own, in the manner of LZ4), and a small 68k unpacker in
/// front of them. As it starts the unpacker moves itself and what is packed up out of the way, unpacks the
/// program where it was loaded, relocates it as the ROM's loader would have, clears its BSS and jumps into it
/// with the registers as the ROM gave them (A1, the end of the program, its own end). The packed program is
/// absolute: the ROM has nothing to relocate in it.
/// </summary>
public static class ProgramPacker
{
    private const int Header = 28;
    private const int MinMatch = 4;
    private const int Window = 65535;
    private const int HashBits = 16;
    private const int Chain = 96;                       // matches tried at each place

    // The unpacker. All of it PC-relative; info and what is packed come after it, and from `moved` on it is
    // moved to start + HIGH before it unpacks (or it would write over itself).
    private const string StubHead = """
        TEXT    equ     0                       ; the program's text and data, bytes
        BSS     equ     4                       ; its BSS
        TOTAL   equ     8                       ; what is unpacked: text, data and the relocation table
        HIGH    equ     12                      ; where the unpacker goes, from start
        MOVED   equ     16                      ; how much moves there, bytes (a multiple of 4)

        start:  subq.l  #4,sp                   ; (where it starts, for the RTS at the end)
                movem.l d0-d7/a0-a6,-(sp)
                lea     start(pc),a4
                lea     moved(pc),a0
                move.l  a4,a1
                add.l   info+HIGH(pc),a1
                move.l  a1,a5
                move.l  info+MOVED(pc),d0
                lsr.l   #2,d0
        .move:  move.l  (a0)+,(a1)+
                subq.l  #1,d0
                bne.s   .move
                jmp     (a5)

        """;

    private const string StubTail = """
        .reloc: move.l  a4,a1                   ; relocated: the table is after the text and data
                add.l   info+TEXT(pc),a1
                move.l  (a1)+,d0
                beq.s   .bss
                move.l  a4,a0
                add.l   d0,a0
                move.l  a4,d1
        .fix:   add.l   d1,(a0)
        .next:  moveq   #0,d0
                move.b  (a1)+,d0
                beq.s   .bss
                cmp.b   #1,d0
                bne.s   .step
                lea     254(a0),a0
                bra.s   .next
        .step:  add.l   d0,a0
                bra.s   .fix

        .bss:   move.l  a4,a0                   ; its BSS cleared (the table was in it)
                add.l   info+TEXT(pc),a0
                move.l  info+BSS(pc),d0
                move.l  d0,d1
                lsr.l   #2,d0
                beq.s   .bytes
        .long:  clr.l   (a0)+
                subq.l  #1,d0
                bne.s   .long
        .bytes: and.w   #3,d1
                bra.s   .b2
        .byte:  clr.b   (a0)+
        .b2:    dbf     d1,.byte
                move.l  a0,d0                   ; A1: its end, even, as the ROM gives it
                addq.l  #1,d0
                and.b   #$FE,d0
                move.l  d0,36(sp)
                move.l  a4,60(sp)
                movem.l (sp)+,d0-d7/a0-a6
                rts
                cnop    0,4
        info:   dc.l    0,0,0,0,0
        packed:
        """;

    private const string LzLoop = """
        moved:  lea     packed(pc),a0           ; A0 what is packed, A1 where it goes, A2 its end
                move.l  a4,a1
                move.l  a4,a2
                add.l   info+TOTAL(pc),a2
        .seq:   moveq   #0,d0                   ; a token: literals (high 4 bits), then a match (low 4)
                move.b  (a0)+,d0
                move.l  d0,d1
                lsr.b   #4,d1
                cmp.b   #15,d1
                bne.s   .lit
        .lmore: moveq   #0,d2
                move.b  (a0)+,d2
                add.l   d2,d1
                cmp.b   #255,d2
                beq.s   .lmore
        .lit:   subq.l  #1,d1
                bcs.s   .lend
        .lcopy: move.b  (a0)+,(a1)+
                subq.l  #1,d1
                bcc.s   .lcopy
        .lend:  cmp.l   a2,a1
                bhs.s   .reloc
                moveq   #0,d2                   ; how far back the match is, …
                move.b  (a0)+,d2
                lsl.w   #8,d2
                move.b  (a0)+,d2
                move.l  a1,a3
                sub.l   d2,a3
                and.w   #15,d0                  ; … and how long, less 4
                cmp.w   #15,d0
                bne.s   .mlen
        .mmore: moveq   #0,d2
                move.b  (a0)+,d2
                add.l   d2,d0
                cmp.b   #255,d2
                beq.s   .mmore
        .mlen:  addq.l  #3,d0
        .mcopy: move.b  (a3)+,(a1)+
                subq.l  #1,d0
                bcc.s   .mcopy
                bra.s   .seq

        """;

    private const string TightLoop = """
        moved:  lea     packed(pc),a0           ; A0 what is packed, A1 where it goes, A2 its end
                move.l  a4,a1
                move.l  a4,a2
                add.l   info+TOTAL(pc),a2
                moveq   #-128,d7                ; the bits: none yet
                moveq   #1,d6                   ; the last distance back
        .lits:  bsr.s   .gamma                  ; literals: how many, then them
        .lcopy: move.b  (a0)+,(a1)+
                subq.l  #1,d0
                bne.s   .lcopy
                cmp.l   a2,a1
                bhs.s   .reloc
                bsr.s   .bit                    ; 0: as far back as the last, 1: a new distance
                bcs.s   .new
                bsr.s   .gamma
        .copy:  move.l  a1,a3
                sub.l   d6,a3
        .mcopy: move.b  (a3)+,(a1)+
                subq.l  #1,d0
                bne.s   .mcopy
                cmp.l   a2,a1
                bhs.s   .reloc
                bsr.s   .bit                    ; 0: literals, 1: a new distance
                bcc.s   .lits
        .new:   bsr.s   .gamma                  ; its high byte + 1, its low byte, its length − 1
                subq.l  #1,d0
                lsl.l   #8,d0
                move.b  (a0)+,d0
                addq.l  #1,d0
                move.l  d0,d6
                bsr.s   .gamma
                addq.l  #1,d0
                bra.s   .copy
        .bit:   add.b   d7,d7                   ; a bit → C and X (a byte read when they run out)
                bne.s   .got
                move.b  (a0)+,d7
                addx.b  d7,d7
        .got:   rts
        .gamma: moveq   #1,d0                   ; Elias gamma, interlaced: 0 and a bit, …, 1
        .g:     bsr.s   .bit
                bcs.s   .gend
                bsr.s   .bit
                addx.l  d0,d0
                bra.s   .g
        .gend:  rts

        """;

    private const string Stub = StubHead + "\n" + LzLoop + "\n" + StubTail;
    private const string StubTight = StubHead + "\n" + TightLoop + "\n" + StubTail;

    private static readonly Dictionary<bool, (byte[] Code, int InfoAt)> Stubs = [];

    // The unpacker assembled (tight: the bits' one) → its code, and where its info is in it
    private static (byte[] Code, int InfoAt) StubCode(bool tight = false)
    {
        lock (Stubs)
        {
            if (Stubs.TryGetValue(tight, out var made)) return made;
            var r = M68kAssembler.AssembleText(tight ? StubTight : Stub, "unpacker.s");
            if (r.Errors.Count > 0) throw new InvalidOperationException("The unpacker: " + string.Join("; ", r.Errors));
            var text = BinaryPrimitives.ReadInt32BigEndian(r.Output.AsSpan(2));
            return Stubs[tight] = (r.Output.AsSpan(Header, text).ToArray(), (int)r.Symbols["info"]);
        }
    }

    /// <summary>Whether a program is one this packed (either unpacker in front).</summary>
    public static bool IsPacked(ReadOnlySpan<byte> program)
    {
        foreach (var tight in new[] { false, true })
        {
            var (stub, infoAt) = StubCode(tight);
            if (program.Length > Header + stub.Length && BinaryPrimitives.ReadUInt16BigEndian(program) == 0x601A
                && program.Slice(Header, infoAt).SequenceEqual(stub.AsSpan(0, infoAt))) return true;
        }
        return false;
    }

    /// <summary>The largest program packed both ways to see which is smaller (the tight way takes longer).</summary>
    public const int TightMost = 1 << 20;

    /// <summary>The program packed: a program again, that unpacks itself as it starts. <paramref name="mode"/>:
    /// Best packs it both ways (up to <see cref="TightMost"/>) and keeps the smaller.</summary>
    /// <exception cref="InvalidDataException">It is not a program, or is packed already.</exception>
    public static byte[] Pack(ReadOnlySpan<byte> program, PackMode mode = PackMode.Best)
    {
        if (program.Length < Header || BinaryPrimitives.ReadUInt16BigEndian(program) != 0x601A) throw new InvalidDataException("Not a program ($601A)");
        if (IsPacked(program)) throw new InvalidDataException("Packed already");
        int text = BinaryPrimitives.ReadInt32BigEndian(program[2..]) + BinaryPrimitives.ReadInt32BigEndian(program[6..]);
        int bss = BinaryPrimitives.ReadInt32BigEndian(program[10..]), symbols = BinaryPrimitives.ReadInt32BigEndian(program[14..]);
        var absolute = BinaryPrimitives.ReadUInt16BigEndian(program[26..]) != 0;
        if (text < 0 || bss < 0 || symbols < 0 || Header + (long)text + symbols > program.Length) throw new InvalidDataException("Not a program: its sizes are wrong");
        var table = absolute ? [] : program[(Header + text + symbols)..];
        if (table.Length < 4) table = new byte[4];      // (no table: a first offset of 0)

        var plain = new byte[text + table.Length];
        program.Slice(Header, text).CopyTo(plain);
        table.CopyTo(plain.AsSpan(text));
        var packed = mode == PackMode.Tight ? CompressTight(plain) : Compress(plain);
        var tight = mode == PackMode.Tight;
        if (mode == PackMode.Best && plain.Length <= TightMost && CompressTight(plain) is var bits && bits.Length + 40 < packed.Length)
            (packed, tight) = (bits, true);

        var (stub, infoAt) = StubCode(tight);
        var movedAt = MovedFrom(stub);                  // (from `moved`: all after the first part's jump)
        var body = stub.Length + packed.Length;
        body = (body + 3) & ~3;
        var moved = body - movedAt;
        var high = Math.Max(Math.Max(text + bss, plain.Length), body);
        high = (high + 15) & ~15;
        var output = new byte[Header + body];
        BinaryPrimitives.WriteUInt16BigEndian(output, 0x601A);
        BinaryPrimitives.WriteInt32BigEndian(output.AsSpan(2), body);
        BinaryPrimitives.WriteInt32BigEndian(output.AsSpan(10), high + moved + 16 - body);   // room for it all, cleared by the ROM
        BinaryPrimitives.WriteUInt16BigEndian(output.AsSpan(26), 1);                       // absolute: nothing for the ROM to relocate
        stub.CopyTo(output, Header);
        var info = output.AsSpan(Header + infoAt);
        BinaryPrimitives.WriteInt32BigEndian(info, text);
        BinaryPrimitives.WriteInt32BigEndian(info[4..], bss);
        BinaryPrimitives.WriteInt32BigEndian(info[8..], plain.Length);
        BinaryPrimitives.WriteInt32BigEndian(info[12..], high);
        BinaryPrimitives.WriteInt32BigEndian(info[16..], moved);
        packed.CopyTo(output, Header + stub.Length);
        return output;
    }

    // Where `moved` is in the unpacker: after the JMP (A5) ($4ED5) that ends its first part
    private static int MovedFrom(byte[] stub)
    {
        for (var i = 0; i + 1 < stub.Length; i += 2)
            if (stub[i] == 0x4E && stub[i + 1] == 0xD5) return i + 2;
        throw new InvalidOperationException("The unpacker has no JMP (A5)");
    }

    /// <summary>
    /// Bytes squeezed: tokens, each its literals' count (high 4 bits) and its match's length less 4 (low 4),
    /// 15 meaning more in the bytes that follow (each added, till one is not 255); the literals; then the
    /// match's distance back, 2 bytes big-endian. The last token has only literals.
    /// </summary>
    public static byte[] Compress(ReadOnlySpan<byte> data)
    {
        var output = new List<byte>(data.Length / 2 + 16);
        var head = new int[1 << HashBits];
        Array.Fill(head, -1);
        var prev = new int[Math.Max(1, data.Length)];
        int at = 0, literals = 0;

        static int Hash(int i, ReadOnlySpan<byte> d) => (int)((BinaryPrimitives.ReadUInt32LittleEndian(d[i..]) * 2654435761u) >> (32 - HashBits));
        void Insert(int i, ReadOnlySpan<byte> d)
        {
            if (i + 4 > d.Length) return;
            var h = Hash(i, d);
            prev[i] = head[h];
            head[h] = i;
        }
        (int Length, int Distance) Find(int i, ReadOnlySpan<byte> d)
        {
            if (i + MinMatch > d.Length) return (0, 0);
            int best = 0, distance = 0, tries = Chain;
            for (var c = head[Hash(i, d)]; c >= 0 && i - c <= Window && tries-- > 0; c = prev[c])
            {
                if (best > 0 && best < d.Length - i && d[c + best] != d[i + best]) continue;
                var n = 0;
                var most = d.Length - i;
                while (n < most && d[c + n] == d[i + n]) n++;
                if (n > best) { best = n; distance = i - c; if (n >= 4096) break; }
            }
            return best >= MinMatch ? (best, distance) : (0, 0);
        }
        void Length(int n)
        {
            for (; n >= 255; n -= 255) output.Add(255);
            output.Add((byte)n);
        }
        void Sequence(ReadOnlySpan<byte> d, int from, int count, int match, int distance)
        {
            var m = match - MinMatch;
            output.Add((byte)((Math.Min(count, 15) << 4) | (match == 0 ? 0 : Math.Min(m, 15))));
            if (count >= 15) Length(count - 15);
            for (var k = 0; k < count; k++) output.Add(d[from + k]);
            if (match == 0) return;
            output.Add((byte)(distance >> 8));
            output.Add((byte)distance);
            if (m >= 15) Length(m - 15);
        }

        var span = data;
        while (at < span.Length)
        {
            var (length, distance) = Find(at, span);
            Insert(at, span);
            if (length > 0)
            {
                var (next, _) = at + 1 < span.Length ? Find(at + 1, span) : (0, 0);
                if (next > length) { literals++; at++; continue; }     // a longer one a byte on: this one a literal
                Sequence(span, at - literals, literals, length, distance);
                for (var k = at + 1; k < at + length; k++) Insert(k, span);
                at += length;
                literals = 0;
                continue;
            }
            literals++;
            at++;
        }
        Sequence(span, span.Length - literals, literals, 0, 0);
        return [.. output];
    }

    /// <summary>What <see cref="Compress"/> squeezed, unpacked as the 68k unpacker does it.</summary>
    public static byte[] Decompress(ReadOnlySpan<byte> packed, int length)
    {
        var output = new byte[length];
        int at = 0, o = 0;
        int More(ReadOnlySpan<byte> p)
        {
            int n = 0, b;
            do { b = p[at++]; n += b; } while (b == 255);
            return n;
        }
        while (true)
        {
            var token = packed[at++];
            var count = token >> 4;
            if (count == 15) count += More(packed);
            packed.Slice(at, count).CopyTo(output.AsSpan(o));
            at += count;
            o += count;
            if (o >= length) return output;
            var distance = packed[at] << 8 | packed[at + 1];
            at += 2;
            var match = token & 15;
            if (match == 15) match += More(packed);
            match += MinMatch;
            for (var k = 0; k < match; k++, o++) output[o] = output[o - distance];
        }
    }

    // ── The tight way: bits ─────────────────────────────────────────────────────────────────────────────
    // A stream of bytes and, among them, bytes of bits (each read, high bit first, when the last runs out, as
    // ZX0 does): a block of literals (how many, then them); after literals a bit, 0 a match as far back as the
    // last (its length) or 1 a new one; after a match a bit, 0 literals or 1 a new one. A new match: its
    // distance − 1's high bits + 1, its low byte, its length − 1. Numbers ≥ 1 are Elias gamma, interlaced: for
    // each bit under the top one a 0 and that bit, then a 1. It begins with literals, and the last distance is 1.

    private const int TightWindow = 65536;
    private const int TightChain = 16;
    private const int TightLengths = 24;                // a match's lengths tried, besides its longest
    private const int TightLong = 256;                  // a match this long: the places inside it not searched
    private const int TightMaxLen = TightMost;

    private static int Gamma(int v) => 2 * (31 - System.Numerics.BitOperations.LeadingZeroCount((uint)v)) + 1;

    private sealed class Bits
    {
        public readonly List<byte> Out = [];
        private int _at = -1, _left;
        public void Bit(int b)
        {
            if (_left == 0) { _at = Out.Count; Out.Add(0); _left = 8; }
            _left--;
            if (b != 0) Out[_at] |= (byte)(1 << _left);
        }
        public void Gamma(int v)
        {
            var top = 31 - System.Numerics.BitOperations.LeadingZeroCount((uint)v);
            for (var i = top - 1; i >= 0; i--) { Bit(0); Bit((v >> i) & 1); }
            Bit(1);
        }
    }

    /// <summary>Bytes squeezed the tight way (see above), parsed for the fewest bits it can find: slower than
    /// <see cref="Compress"/>, and smaller.</summary>
    public static byte[] CompressTight(ReadOnlySpan<byte> data)
    {
        var n = data.Length;
        if (n == 0) return [];
        const int Inf = int.MaxValue / 2;
        // Two states at each place: after a match (M) and after literals (L)
        var costM = new int[n + 1]; var offM = new int[n + 1]; var fromM = new int[n + 1]; var litBefore = new bool[n + 1];
        var costL = new int[n + 1]; var runL = new int[n + 1];
        Array.Fill(costM, Inf); Array.Fill(costL, Inf);
        costM[0] = 0; offM[0] = 1;

        const int Bits3 = 17;
        var head = new int[1 << Bits3];
        Array.Fill(head, -1);
        var prev = new int[n];
        int Hash(int i, ReadOnlySpan<byte> d) => (int)(((uint)(d[i] | d[i + 1] << 8 | d[i + 2] << 16) * 2654435761u) >> (32 - Bits3));

        void Relax(int at, int cost, int off, int from, bool lit)
        {
            if (cost < costM[at]) { costM[at] = cost; offM[at] = off; fromM[at] = from; litBefore[at] = lit; }
        }
        int Base(int i) => costM[i] + (i == 0 ? 0 : 1);      // literals after a match: its bit (none at the start)

        int skipTo = 0, skipBase = 0;
        for (var i = 0; i <= n; i++)
        {
            if (i > 0)
            {
                // literals ending here: the run before longer by one, or one begun after a match
                if (costL[i - 1] < Inf)
                {
                    var s = runL[i - 1];
                    costL[i] = Base(s) + Gamma(i - s) + 8 * (i - s);
                    runL[i] = s;
                }
                if (costM[i - 1] < Inf && Base(i - 1) + 1 + 8 < costL[i])
                {
                    costL[i] = Base(i - 1) + 1 + 8;
                    runL[i] = i - 1;
                }
            }
            if (i == n) break;
            var here = Math.Min(costL[i], costM[i]);
            if (i < skipTo && here + 16 >= skipBase)
            {
                if (i + 3 <= n) { var hs = Hash(i, data); prev[i] = head[hs]; head[hs] = i; }
                continue;
            }
            var longest = 0;
            var fromLit = costL[i] < Inf && i > 0;
            var fromMatch = costM[i] < Inf && i > 0;
            var lastOff = fromLit ? offM[runL[i]] : 0;
            // as far back as the last, after literals
            if (fromLit && lastOff <= i)
            {
                var len = 0;
                while (i + len < n && len < TightMaxLen && data[i + len] == data[i + len - lastOff]) len++;
                longest = Math.Max(longest, len);
                for (var l = 1; l <= len; l = l < TightLengths || l == len ? l + 1 : len)
                    Relax(i + l, costL[i] + 1 + Gamma(l), lastOff, i, true);
            }
            // new distances
            if (i + 3 <= n)
            {
                var h = Hash(i, data);
                if (fromLit || fromMatch)
                {
                    var (bc, bl) = fromLit && (!fromMatch || costL[i] <= costM[i]) ? (costL[i], true) : (costM[i], false);
                    var tries = TightChain;
                    for (var c = head[h]; c >= 0 && i - c <= TightWindow && tries-- > 0; c = prev[c])
                    {
                        var len = 0;
                        while (i + len < n && len < TightMaxLen && data[c + len] == data[i + len]) len++;
                        if (len < 2) continue;
                        longest = Math.Max(longest, len);
                        var d = i - c;
                        var dc = bc + 1 + Gamma(((d - 1) >> 8) + 1) + 8;
                        for (var l = 2; l <= len; l = l < TightLengths || l == len ? l + 1 : len)
                            Relax(i + l, dc + Gamma(l - 1), d, i, bl);
                    }
                }
                prev[i] = head[h];
                head[h] = i;
            }
            if (longest >= TightLong && i + longest - 1 > skipTo) (skipTo, skipBase) = (i + longest - 1, here);
        }

        // The way back: blocks from the end to the start
        var blocks = new List<(bool Lit, int From, int To, int Off, bool Rep)>();
        var at = n;
        var inLit = costL[n] <= costM[n];
        while (at > 0)
        {
            if (inLit)
            {
                var s = runL[at];
                blocks.Add((true, s, at, 0, false));
                at = s;
                inLit = false;
            }
            else
            {
                var f = fromM[at];
                var lit = litBefore[at];
                var rep = lit && offM[runL[f]] == offM[at];
                blocks.Add((false, f, at, offM[at], rep));
                at = f;
                inLit = lit;
            }
        }
        blocks.Reverse();

        var bits = new Bits();
        var o = bits.Out;
        var last = 1;
        for (var b = 0; b < blocks.Count; b++)
        {
            var (isLit, from, to, off, isRep) = blocks[b];
            var after = b == 0 ? (bool?)null : blocks[b - 1].Lit;
            if (isLit)
            {
                if (after is not null) bits.Bit(0);
                bits.Gamma(to - from);
                for (var k = from; k < to; k++) o.Add(data[k]);
            }
            else if (after == true && off == last)
            {
                bits.Bit(0);
                bits.Gamma(to - from);
            }
            else
            {
                bits.Bit(1);
                bits.Gamma(((off - 1) >> 8) + 1);
                o.Add((byte)(off - 1));
                bits.Gamma(to - from - 1);
                last = off;
            }
            if (!isLit) last = off;
        }
        return [.. o];
    }

    /// <summary>What <see cref="CompressTight"/> squeezed, unpacked as the 68k unpacker does it.</summary>
    public static byte[] DecompressTight(ReadOnlySpan<byte> packed, int length)
    {
        var output = new byte[length];
        if (length == 0) return output;
        int at = 0, o = 0, bitsByte = 0, left = 0, last = 1;
        int Bit(ReadOnlySpan<byte> p)
        {
            if (left == 0) { bitsByte = p[at++]; left = 8; }
            left--;
            return (bitsByte >> left) & 1;
        }
        int Gamma(ReadOnlySpan<byte> p)
        {
            var v = 1;
            while (Bit(p) == 0) v = v << 1 | Bit(p);
            return v;
        }
        void Copy(int len) { for (var k = 0; k < len; k++, o++) output[o] = output[o - last]; }
        void New(ReadOnlySpan<byte> p)
        {
            var hi = Gamma(p) - 1;
            last = (hi << 8 | p[at++]) + 1;
            Copy(Gamma(p) + 1);
        }
        while (true)
        {
            var count = Gamma(packed);
            packed.Slice(at, count).CopyTo(output.AsSpan(o));
            at += count; o += count;
            if (o >= length) return output;
            if (Bit(packed) == 0) Copy(Gamma(packed));
            else New(packed);
            while (true)
            {
                if (o >= length) return output;
                if (Bit(packed) == 0) break;
                New(packed);
            }
        }
    }
}

/// <summary>How <see cref="ProgramPacker.Pack"/> squeezes: Best both ways (the smaller kept), Fast the bytes' way only, Tight the bits'.</summary>
public enum PackMode { Best, Fast, Tight }
