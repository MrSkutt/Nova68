using System.Buffers.Binary;
using System.Text;

namespace Nova68.Tests;

/// <summary>A drawing's picture as Draft writes one after a drawing (HD/system/vector.s says how), read, or made for the
/// tests of the programs that show one.</summary>
internal sealed record VectorPicture(int W, int H, int Unit, uint Stamp, uint[] Inks, List<VectorPicture.Record> Records)
{
    /// <summary>A line of points so wide (1), a round of what is filled (2), the rounds since the last one filled (3), or a rectangle emptied (4).</summary>
    internal sealed record Record(int Kind, int Ink, int Wide, (int X, int Y)[] Points);

    public const int Line = 1, Edge = 2, Fill = 3, Clear = 4;

    public static VectorPicture Read(ReadOnlySpan<byte> b)
    {
        static int W(ReadOnlySpan<byte> b, int at) => BinaryPrimitives.ReadUInt16BigEndian(b[at..]);
        Assert.Equal("N68V", Encoding.ASCII.GetString(b[..4]));
        Assert.Equal((1, b.Length), (W(b, 4), BinaryPrimitives.ReadInt32BigEndian(b[16..])));
        var inks = new uint[W(b, 6)];
        for (var i = 0; i < inks.Length; i++) inks[i] = BinaryPrimitives.ReadUInt32BigEndian(b[(32 + i * 4)..]);
        var at = 32 + inks.Length * 4;
        var all = new List<Record>();
        while (W(b, at) != 0)
        {
            var points = new (int, int)[W(b, at + 6)];
            for (var i = 0; i < points.Length; i++) points[i] = (W(b, at + 8 + i * 4), W(b, at + 10 + i * 4));
            all.Add(new Record(W(b, at), W(b, at + 2), W(b, at + 4), points));
            at += 8 + points.Length * 4;
        }
        Assert.Equal(b.Length, at + 2);
        return new VectorPicture(W(b, 8), W(b, 10), W(b, 12), BinaryPrimitives.ReadUInt32BigEndian(b[20..]), inks, all);
    }

    /// <summary>The one at the end of a drawing's file.</summary>
    public static VectorPicture Of(byte[] file)
    {
        var end = 32 + 32 * BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(16)) + BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(20));
        return Read(file.AsSpan(end + 1 & ~1));
    }

    public byte[] Bytes()
    {
        var b = new List<byte>("N68V"u8.ToArray());
        void Word(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        void Long(uint v) { Word((int)(v >> 16)); Word((int)(v & 0xFFFF)); }
        Word(1); Word(Inks.Length); Word(W); Word(H); Word(Unit); Word(0);
        Long((uint)(32 + Inks.Length * 4 + Records.Sum(r => 8 + r.Points.Length * 4) + 2)); Long(Stamp); Long(0); Long(0);
        foreach (var ink in Inks) Long(ink);
        foreach (var r in Records)
        {
            Word(r.Kind); Word(r.Ink); Word(r.Wide); Word(r.Points.Length);
            foreach (var (x, y) in r.Points) { Word(x); Word(y); }
        }
        Word(0);
        return [.. b];
    }

    /// <summary>A drawing's file with nothing in it but this picture: enough for the programs that only show it.</summary>
    public byte[] File()
    {
        var b = new byte[32];
        "N68D"u8.CopyTo(b);
        b[5] = 1; b[9] = 1; b[14] = 3;
        return [.. b, .. Bytes()];
    }

    /// <summary>100 by 50 mm on paper: a black line round it 1 mm in, half a millimetre wide, a red triangle filled in its
    /// left half, and a blue line half as wide across its right half.</summary>
    public static VectorPicture Sketch(uint stamp = 0) => new(10000, 5000, 1, stamp, [0x000000, 0xCC0000, 0x0033BF],
    [
        new(Line, 0, 50, [(100, 100), (9900, 100), (9900, 4900), (100, 4900), (100, 100)]),
        new(Edge, 0, 0, [(1000, 4000), (2500, 1000), (4000, 4000)]), new(Fill, 1, 0, []),
        new(Line, 2, 25, [(5500, 2500), (9000, 2500)]),
    ]);

    /// <summary>What Draft leaves on the scrap for this picture: the drawing, and its pixels, which say they are the
    /// drawing's numbered <paramref name="stamp"/> (40 × 20 of them, all orange here, to tell the two apart).</summary>
    public void OnScrap(string drive, uint stamp)
    {
        System.IO.File.WriteAllBytes(Path.Combine(drive, "system", "scrap.n68d"), File());
        var b = new List<byte>("N68I"u8.ToArray());
        void Word(int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }
        foreach (var v in new[] { 1, 1, 40, 20, 1, 0, 0, 0, 0, 40, 0, 800, 0, 800 }) Word(v);
        b.AddRange("DRAF"u8.ToArray()); Word((int)(stamp >> 16)); Word((int)(stamp & 0xFFFF));
        b.AddRange(Enumerable.Repeat((byte)231, 800));
        System.IO.File.WriteAllBytes(Path.Combine(drive, "system", "scrap.n68i"), [.. b]);
    }
}
