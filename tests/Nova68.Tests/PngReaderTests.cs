using System.IO.Compression;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

// NovaOS's PNG reader (HD/system/png.s: NovaOS's, Paint's, Folio's and the map editor's, and in full colour Show's), on its own in a program:
// every filter, the kinds of blocks deflate has, one kind after another, and the data in chunks cut anywhere
[Collection(nameof(CpuCollection))]
public class PngReaderTests
{
    private const uint File0 = 0x0200_0000, Raw = 0x0300_0000, Pixels = 0x0400_0000;

    private static string Root()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    private static readonly Lazy<AssemblyResult> InNovas = new(() => Program(0)), InFull = new(() => Program(1));

    private static AssemblyResult Program(int full)
    {
        var system = Path.Combine(Root(), "HD", "system");
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        options.IncludePaths.Add(system);
        return M68kAssembler.AssembleText($"""
                include "nova68.i"
        PNG_MAXW        equ     1024
        PNG_MAXH        equ     1024
        PNG_PIXELS      equ     1024*1024
        PNG_RAW_MAX     equ     $800000
        PNG_TRUE        equ     {full}
                text
        start:
        .wait:  tst.w   go
                beq.s   .wait
                move.l  #{Raw},png_raw
                move.l  #{File0},a0
                move.l  len,d0
                move.l  #{Pixels},a1
                bsr     png_decode
                move.l  d0,result
                clr.w   go
                bra.s   .wait
                include "png.s"
                data
        dither: incbin  "dither.bin"
                bss
        go:     ds.w    1
        len:    ds.l    1
        result: ds.l    1
        """, Path.Combine(system, "png_test.s"), options);
    }

    /// <summary>A PNG of the rows given (bytes a pixel each), row y filtered as filter says, its data packed by pack and
    /// cut into chunks of so many bytes.</summary>
    private static byte[] Png(int w, byte[][] rows, int kind, int bytes, Func<int, int> filter, Func<byte[], byte[]> pack, int chunk, byte[]? palette = null)
    {
        var raw = new MemoryStream();
        var before = new byte[w * bytes];
        for (var y = 0; y < rows.Length; y++)
        {
            var f = filter(y);
            raw.WriteByte((byte)f);
            for (var i = 0; i < w * bytes; i++)
            {
                int a = i >= bytes ? rows[y][i - bytes] : 0, b = before[i], c = i >= bytes ? before[i - bytes] : 0;
                int p = a + b - c, pa = Math.Abs(p - a), pb = Math.Abs(p - b), pc = Math.Abs(p - c);
                var guess = f switch { 1 => a, 2 => b, 3 => (a + b) / 2, 4 => pa <= pb && pa <= pc ? a : pb <= pc ? b : c, _ => 0 };
                raw.WriteByte((byte)(rows[y][i] - guess));
            }
            before = rows[y];
        }
        var png = new MemoryStream();
        png.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        static byte[] Be32(uint v) => [(byte)(v >> 24), (byte)(v >> 16), (byte)(v >> 8), (byte)v];
        void Chunk(string type, byte[] data) { png.Write(Be32((uint)data.Length)); png.Write(System.Text.Encoding.ASCII.GetBytes(type)); png.Write(data); png.Write(new byte[4]); }   // (its check is not looked at)
        Chunk("IHDR", [.. Be32((uint)w), .. Be32((uint)rows.Length), 8, (byte)kind, 0, 0, 0]);
        if (palette != null) Chunk("PLTE", palette);
        foreach (var part in pack(raw.ToArray()).Chunk(chunk)) Chunk("IDAT", part);
        Chunk("IEND", []);
        return png.ToArray();
    }

    private static byte[] Pack(byte[] raw, CompressionLevel level, int flush)
    {
        var packed = new MemoryStream();
        using (var z = new ZLibStream(packed, level, true))
            foreach (var part in raw.Chunk(flush)) { z.Write(part); if (flush < raw.Length) z.Flush(); }   // (flushed: an empty block, stored, after what is packed)
        return packed.ToArray();
    }

    /// <summary>The raw bytes in blocks by turns packed and stored: a stored one begins at a whole byte, right after what a
    /// packed one read ahead of.</summary>
    private static byte[] Turns(byte[] raw)
    {
        var packed = new List<byte> { 0x78, 0x01 };
        var parts = raw.Chunk(3001).ToArray();
        for (var i = 0; i < parts.Length; i++)
            if (i % 2 == 1) packed.AddRange([(byte)(i == parts.Length - 1 ? 1 : 0), (byte)parts[i].Length, (byte)(parts[i].Length >> 8), (byte)~parts[i].Length, (byte)(~parts[i].Length >> 8), .. parts[i]]);
            else
            {
                var one = new MemoryStream();
                using (var d = new DeflateStream(one, CompressionLevel.Optimal, true)) { d.Write(parts[i]); d.Flush(); }
                var b = one.ToArray();                          // (what Flush wrote, without the last, empty block after it)
                var end = b.AsSpan().LastIndexOf([(byte)0, (byte)0, (byte)0xFF, (byte)0xFF]) + 4;
                packed.AddRange(b[..end]);
            }
        if (parts.Length % 2 == 1) packed.AddRange([1, 0, 0, 0xFF, 0xFF]);
        packed.AddRange([0, 0, 0, 0]);
        return [.. packed];
    }

    /// <summary>In NovaOS's colours, a byte a pixel; or as they are, red, green, blue and how much of it is there.</summary>
    [Theory, InlineData(false), InlineData(true)]
    public void Every_filter_and_kind_of_block_reads_as_the_picture_it_was(bool full)
    {
        var program = (full ? InFull : InNovas).Value;
        Assert.True(program.Success, string.Join("\n", program.Errors));
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-png-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        File.WriteAllBytes(Path.Combine(dir, "p.n68"), program.Output);
        try
        {
            using var m = new Machine();
            uint app = 0;
            m.Host.AppLoaded += (_, a) => { if (app == 0) app = a; };
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "p.n68";
            m.Reset();
            for (var i = 0; i < 10; i++) m.RunFrame();
            uint At(string n) => (app == 0 ? 0x100000u : app) + (uint)program.Symbols[n];

            var rgb = new uint[256];                            // a palette of colours all different: a pixel of one is it exactly
            for (var i = 0; i < 256; i++) { rgb[i] = (uint)(i * 0x9E3779 & 0xFFFFFF); m.Bus.Write32(MemoryMap.VideoRegs + Video.Palette + (uint)i * 4, rgb[i]); }
            const int W = 211, H = 90;
            var random = new Random(68);
            var picture = new byte[H][];
            for (var y = 0; y < H; y++)                         // stretches of one colour, of what is above, and of noise; 0 see-through
            {
                picture[y] = new byte[W];
                for (var x = 0; x < W;)
                {
                    int n = Math.Min(W - x, random.Next(1, 60)), how = random.Next(4); var c = (byte)random.Next(100, 250);
                    for (; n > 0; n--, x++) picture[y][x] = how == 0 ? (byte)0 : how == 1 && y > 0 ? picture[y - 1][x] : how == 2 ? c : (byte)random.Next(100, 250);
                }
            }
            byte[][] Rows(int bytes) => [.. picture.Select(r => r.SelectMany(c => bytes == 1 ? [c]
                : new[] { (byte)(rgb[c] >> 16), (byte)(rgb[c] >> 8), (byte)rgb[c], (byte)(c == 0 ? 0 : 255) }.Take(bytes)).ToArray())];

            void Same(string what, byte[] png, bool clear)
            {
                for (var i = 0; i < png.Length; i++) m.Bus.Write8(File0 + (uint)i, png[i]);
                m.Bus.Write32(At("len"), (uint)png.Length);
                m.Bus.Write16(At("go"), 1);
                for (var n = 0; n < 600 && m.Bus.Read16(At("go")) != 0; n++) m.RunFrame();
                Assert.True(m.Bus.Read32(At("result")) == ((uint)W << 16 | H), $"{what}: {m.Bus.Read32(At("result")):X8}");
                for (var y = 0; y < H; y++)
                    for (var x = 0; x < W; x++)
                        if (full)
                        {
                            var c = picture[y][x];
                            Assert.True(m.Bus.Read32(Pixels + (uint)(y * W + x) * 4) == (rgb[c] << 8 | (c == 0 && clear ? 0u : 255u)), $"{what}: {x}, {y}");
                        }
                        else if (picture[y][x] != 0 || clear)
                            Assert.True(m.Bus.Read8(Pixels + (uint)(y * W + x)) == picture[y][x], $"{what}: {x}, {y}");
            }
            (string, Func<byte[], byte[]>)[] packs =
            [
                ("packed", r => Pack(r, CompressionLevel.Optimal, r.Length)), ("fast", r => Pack(r, CompressionLevel.Fastest, r.Length)),
                ("stored", r => Pack(r, CompressionLevel.NoCompression, r.Length)), ("flushed", r => Pack(r, CompressionLevel.Optimal, 777)), ("turns", Turns),
            ];
            foreach (var (name, pack) in packs)
            {
                for (var f = 0; f <= 4; f++) Same($"RGBA, filter {f}, {name}", Png(W, Rows(4), 6, 4, _ => f, pack, 1 << 20), true);
                Same($"RGB, all filters, {name}, small chunks", Png(W, Rows(3), 2, 3, y => (y * 3 + 1) % 5, pack, 1001), false);
                Same($"palette, all filters, {name}, tiny chunks", Png(W, Rows(1), 3, 1, y => y % 5, pack, 97, [.. rgb.SelectMany(c => new[] { (byte)(c >> 16), (byte)(c >> 8), (byte)c })]), false);
            }
        }
        finally { Directory.Delete(dir, true); }
    }
}
