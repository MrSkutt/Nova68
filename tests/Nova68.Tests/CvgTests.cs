using System.Buffers.Binary;
using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>Calamus vector pictures (.cvg, Nova 68's symbols) drawn by the host: as Basic's IMAGE LOAD and SPRITE LOAD read
/// them, at the size the program gives, a path from the drive's top.</summary>
[Collection(nameof(CpuCollection))]
public class CvgTests
{
    private static string Root()
    {
        var d = new DirectoryInfo(AppContext.BaseDirectory);
        while (d is not null && !File.Exists(Path.Combine(d.FullName, "Nova68.slnx")) && !Directory.Exists(Path.Combine(d.FullName, "HD", "system"))) d = d.Parent;
        return d!.FullName;
    }

    private static void Be16(List<byte> b, int v) { b.Add((byte)(v >> 8)); b.Add((byte)v); }

    /// <summary>A picture of paths, each (its box, how dark, its contours of points 0–16384 in the box).</summary>
    private static byte[] Cvg(int w, int h, params (int X, int Y, int W, int H, int Dark, (int X, int Y)[][] Contours)[] paths)
    {
        var b = new List<byte>("CALAMUSCVG"u8.ToArray());
        Be16(b, 1000); Be16(b, 3); b.AddRange(new byte[4]); Be16(b, w); Be16(b, h);
        foreach (var p in paths)
        {
            var rec = new List<byte>();
            foreach (var v in new[] { p.X, p.Y, p.W, p.H, 1, p.Dark, 0, 0, 0, 0 }) Be16(rec, v);
            foreach (var c in p.Contours)
            {
                Be16(rec, 0); Be16(rec, c[0].X); Be16(rec, c[0].Y);
                foreach (var q in c.Skip(1).Append(c[0])) { Be16(rec, 1); Be16(rec, q.X); Be16(rec, q.Y); }
            }
            Be16(rec, 15);
            Be16(b, 4);
            var len = 6 + rec.Count;
            b.Add((byte)(len >> 24)); b.Add((byte)(len >> 16)); b.Add((byte)(len >> 8)); b.Add((byte)len);
            b.AddRange(rec);
        }
        var bytes = b.ToArray();
        BinaryPrimitives.WriteUInt32BigEndian(bytes.AsSpan(14), (uint)(bytes.Length - 22));
        return bytes;
    }

    // A square ring: the outside one way round, the hole the other (filled non-zero), black; a grey square beside it
    private static readonly byte[] Ring = Cvg(200, 100,
        (0, 0, 8192, 16384, 100, [[(0, 0), (16384, 0), (16384, 16384), (0, 16384)], [(4096, 4096), (4096, 12288), (12288, 12288), (12288, 4096)]]),
        (8192, 0, 8192, 16384, 50, [[(0, 0), (16384, 0), (16384, 16384), (0, 16384)]]));

    [Fact]
    public void A_picture_is_drawn_filled_non_zero_its_greys_as_dark_as_it_says()
    {
        Assert.True(CvgFile.IsCvg(Ring));
        Assert.Equal((200, 100), CvgFile.Size(Ring));
        var px = CvgFile.Render(Ring, 80, 40);
        uint At(int x, int y) => px[y * 80 + x];
        Assert.Equal(0xFF000000u, At(4, 20));                               // the ring, black
        Assert.Equal(0u, At(20, 20) >> 24);                                 // its hole, see-through
        Assert.Equal(0xFF808080u, At(60, 20));                              // the square, half dark
        var small = CvgFile.Render(Ring, 30, 15);                           // (the hole's edge at 3.75 px: smoothed)
        Assert.InRange(small[7 * 30 + 3] >> 24, 1u, 254u);
    }

    [Fact]
    public void Every_symbol_is_drawn()
    {
        var symbols = Directory.GetFiles(Path.Combine(Root(), "HD", "system", "symbols"), "*.cvg", SearchOption.AllDirectories);
        Assert.NotEmpty(symbols);
        foreach (var f in symbols)
        {
            var px = CvgFile.Render(File.ReadAllBytes(f), 48, 48);
            Assert.True(px.Count(p => p >> 24 >= 128) > 48, Path.GetFileName(f));
        }
    }

    [Fact]
    public void Basic_loads_a_symbol_from_the_drives_top_at_the_size_it_gives()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-cvg").FullName;
        try
        {
            Directory.CreateDirectory(Path.Combine(dir, "system", "symbols", "Shapes"));
            File.WriteAllBytes(Path.Combine(dir, "system", "novaos.n68"), [0]);
            File.WriteAllBytes(Path.Combine(dir, "system", "symbols", "Shapes", "ring.cvg"), Ring);
            Directory.CreateDirectory(Path.Combine(dir, "games"));
            var path = Path.Combine(dir, "games", "test.bas");
            File.WriteAllText(path, """
                IMAGE LOAD 1, "/system/symbols/Shapes/ring.cvg", 40, 20, 1
                SPRITE LOAD 2, "/system/symbols/Shapes/ring.cvg"
                SPRITE 1, 100, 100, 1
                PRINT SPRITE#WIDTH(1); " "; SPRITE#HEIGHT(1); " "; SPRITE#WIDTH(2); " "; SPRITE#HEIGHT(2)
                """);
            var o = new AssemblerOptions(); o.IncludePaths.Add(Path.Combine(Root(), "sdk"));
            var r = BasicCompiler.CompileFile(path, o);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "games", "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "games/test.n68";
            m.Reset();
            for (var i = 0; i < 60; i++) m.RunFrame();
            Assert.Equal("40 20 64 32", TextScreen.Read(m)[0].TrimEnd());   // (none given: 64 across, as high as its shape)
        }
        finally { Directory.Delete(dir, true); }
    }
}
