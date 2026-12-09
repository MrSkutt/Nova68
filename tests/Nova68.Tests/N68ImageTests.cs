using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Tests;

public class N68ImageTests
{
    private const uint Red = 0xFFFF0000, Blue = 0xFF0000FF, Green = 0xFF00FF00;

    private static List<uint[]> Frames()
    {
        var a = new uint[10 * 3];
        var b = new uint[10 * 3];
        a[0] = Red;
        a[9] = Blue;
        b[10 * 2 + 4] = Green;
        return [a, b];
    }

    [Theory]
    [InlineData(N68Image.Indexed)]
    [InlineData(N68Image.Bitplanes)]
    [InlineData(N68Image.Rgb888)]
    public void A_picture_comes_back_from_its_file(int format)
    {
        var (image, error) = N68Image.FromArgb(Frames(), 10, 3, format, 16);
        Assert.Null(error);
        var back = N68Image.Read(image!.Write());
        Assert.Equal((format, 10, 3, 2), (back.Format, back.Width, back.Height, back.Frames.Length));
        var a = back.ToArgb(0);
        var b = back.ToArgb(1);
        Assert.Equal(Red, a[0]);
        Assert.Equal(Blue, a[9]);
        Assert.Equal(Green, b[24]);
        if (format == N68Image.Rgb888) Assert.Equal(0xFF000000, a[1]);   // no see-through: black
        else Assert.Equal(0u, a[1]);                                      // colour 0: see-through
        if (format == N68Image.Bitplanes)
        {
            Assert.Equal(16, back.First);                                // colours 16–18 …
            Assert.Equal(5, back.Planes);                                // … need five planes
            Assert.Equal(2 * 3 * 5, back.Frames[0].Length);              // 2 bytes a row, 3 rows, 5 planes
        }
        else if (format == N68Image.Indexed) Assert.Equal(16, back.First);
    }

    [Fact]
    public void Rgb565_keeps_the_colours_to_its_precision()
    {
        var (image, _) = N68Image.FromArgb(Frames(), 10, 3, N68Image.Rgb565);
        var back = N68Image.Read(image!.Write());
        Assert.Equal(Red, back.ToArgb(0)[0]);
        Assert.Equal(new byte[] { 0xF8, 0x00 }, back.Frames[0][..2]);
    }

    [Fact]
    public void The_header_is_what_the_sdk_says_and_basic_loads_it()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(root.FullName, "sdk"));
        var (image, _) = N68Image.FromArgb(Frames(), 10, 3, N68Image.Indexed, 16);
        var file = image!.Write();
        // The SDK's names give the same places as the file
        var r = M68kAssembler.AssembleText("""
                    include "nova68.i"
                    org     0
                    dc.w    IMG_FORMAT,IMG_W,IMG_FRAMES,IMG_FIRST,IMG_COLOURS,IMG_DATA,IMG_PALETTE
            """, "img.s", new AssemblerOptions { Format = OutputFormat.Raw, IncludePaths = { Path.Combine(root.FullName, "sdk") } });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        int At(int i) => r.Output[i * 2] << 8 | r.Output[i * 2 + 1];
        Assert.Equal(N68Image.Indexed, file[At(0)] << 8 | file[At(0) + 1]);
        Assert.Equal(10, file[At(1)] << 8 | file[At(1) + 1]);
        Assert.Equal(2, file[At(2)] << 8 | file[At(2) + 1]);
        Assert.Equal(16, file[At(3)] << 8 | file[At(3) + 1]);
        Assert.Equal(3, file[At(4)] << 8 | file[At(4) + 1]);
        Assert.Equal(32 + 3 * 4, (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(At(5))));
        Assert.Equal(Red, System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(At(6))));

        // Basic's SPRITE LOAD reads it, with its frame size
        var dir = Directory.CreateTempSubdirectory("nova68-n68i").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "gem.n68i"), file);
            File.WriteAllText(Path.Combine(dir, "gem.bas"), "SPRITE LOAD 1, \"gem.n68i\"\nSPRITE ON 1\n");
            var basic = Nova68.Basic.BasicCompiler.CompileFile(Path.Combine(dir, "gem.bas"), options);
            Assert.True(basic.Success, string.Join("\n", basic.Errors));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void The_editor_opens_and_saves_a_n68i_and_finds_it_in_assembler()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-n68i").FullName;
        try
        {
            var sheet = new Nova68.Editor.Graphics.SpriteSheet(10, 3, 0, 2) { ImageFormat = N68Image.Bitplanes };
            sheet.Frames.AddRange(Frames());
            var path = Path.Combine(dir, "gem.n68i");
            Assert.Null(sheet.Save(path));
            var back = Nova68.Editor.Graphics.SpriteSheet.Load(path);
            Assert.Equal((10, 3, 2, N68Image.Bitplanes), (back.W, back.H, back.Frames.Count, back.ImageFormat));
            Assert.Equal(Red, back.Frames[0][0]);
            var found = Nova68.Editor.Graphics.ProgramGraphics.Pictures("logo:   incbin  \"gem.n68i\"\n; incbin \"not.n68i\"", dir);
            Assert.Equal([path], found.Select(p => p.Path));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}
