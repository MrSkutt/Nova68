using Nova68.Editor.Project;

namespace Nova68.Tests;

public class ProjectPreviewTests
{
    [Fact]
    public void Markdown_is_read_into_blocks()
    {
        var blocks = Markdown.Parse("""
            # Nova 68

            A **made-up** computer
            with a real 68040.

            - one
              more of one
            1. first

            | Mode | Size |
            |---|---|
            | 0 | 320 × 180 |

            ```asm
                    move.l  d0,d1
            ```
            > a note

            ![The demo](docs/images/demo.png)
            ---
            """);
        Assert.Equal(new Markdown.Heading(1, "Nova 68"), blocks[0]);
        Assert.Equal(new Markdown.Paragraph("A **made-up** computer with a real 68040."), blocks[1]);
        Assert.Equal(new Markdown.ListItem(0, "•", "one more of one"), blocks[2]);
        Assert.Equal(new Markdown.ListItem(0, "1.", "first"), blocks[3]);
        var table = Assert.IsType<Markdown.Table>(blocks[4]);
        Assert.Equal(["Mode", "Size"], table.Rows[0]);
        Assert.Equal(["0", "320 × 180"], table.Rows[1]);
        Assert.Equal(new Markdown.Code("asm", "        move.l  d0,d1"), blocks[5]);
        Assert.Equal(new Markdown.Quote("a note"), blocks[6]);
        Assert.Equal(new Markdown.Picture("The demo", "docs/images/demo.png"), blocks[7]);
        Assert.IsType<Markdown.Rule>(blocks[8]);
    }

    [Fact]
    public void A_wav_is_read()
    {
        // 16-bit mono, 4 samples at 8000 Hz
        var data = new byte[] { 0, 0, 0xFF, 0x7F, 0, 0x80, 0, 0x40 };
        var file = new List<byte>();
        void Text(string s) => file.AddRange(System.Text.Encoding.ASCII.GetBytes(s));
        void U32(int v) => file.AddRange(BitConverter.GetBytes(v));
        void U16(int v) => file.AddRange(BitConverter.GetBytes((short)v));
        Text("RIFF"); U32(36 + data.Length); Text("WAVE");
        Text("fmt "); U32(16); U16(1); U16(1); U32(8000); U32(16000); U16(2); U16(16);
        Text("data"); U32(data.Length); file.AddRange(data);
        var wav = WavInfo.Read(file.ToArray())!;
        Assert.Equal((8000, 1, 16), (wav.Rate, wav.Channels, wav.Bits));
        Assert.Equal(4, wav.Samples.Length);
        Assert.Equal(-1f, wav.Samples[2]);
        Assert.Equal(0.0005, wav.Seconds, 6);
        Assert.Null(WavInfo.Read([1, 2, 3]));
    }

    [Fact]
    public void A_programs_header_and_other_bytes_are_read()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        var hello = File.ReadAllBytes(Path.Combine(root.FullName, "HD/examples/asm/hello/hello.n68"));
        var prg = ProgramInfo.Read(hello)!;
        Assert.True(prg.Text > 0);
        Assert.Null(ProgramInfo.Read([0x12, 0x34]));

        var dump = HexDump.Of([0x4E, 0x75, 0x41, 0x00]);
        Assert.StartsWith("000000  4E 75 41 00", dump);
        Assert.EndsWith("NuA.\n", dump);
        Assert.False(HexDump.LooksLikeText([0x4E, 0x75, 0x00]));
        Assert.True(HexDump.LooksLikeText("Hej på dig"u8.ToArray()));
    }

    [Fact]
    public void A_folder_lists_its_folders_first_and_hides_build_output()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-project").FullName;
        try
        {
            Directory.CreateDirectory(Path.Combine(dir, "pictures"));
            Directory.CreateDirectory(Path.Combine(dir, "bin"));
            Directory.CreateDirectory(Path.Combine(dir, ".git"));
            File.WriteAllText(Path.Combine(dir, "game.bas"), "");
            File.WriteAllText(Path.Combine(dir, "Readme.md"), "");
            var names = FileNode.Read(dir).Select(n => n.Name).ToList();
            Assert.Equal(["pictures", "game.bas", "Readme.md"], names);
            Assert.True(FileKinds.IsText("game.bas"));
            Assert.False(FileKinds.IsText("logo.png"));
            Assert.True(FileKinds.IsPicture("logo.PNG"));
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}

public class SvgPictureTests
{
    [Fact]
    public void The_manuals_figures_are_drawn_at_twice_their_size()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        foreach (var path in Directory.GetFiles(Path.Combine(root.FullName, "docs", "manual", "figures"), "*.svg"))
        {
            using var drawn = Nova68.Editor.Project.SvgPicture.Render(path);
            Assert.NotNull(drawn);
            Assert.Equal(1280, drawn!.Width);                       // 640 wide, twice
            var coloured = 0;
            for (var y = 0; y < drawn.Height; y += 4)
                for (var x = 0; x < drawn.Width; x += 4)
                    if (drawn.GetPixel(x, y) != SkiaSharp.SKColors.White) coloured++;
            Assert.True(coloured > 500, $"{Path.GetFileName(path)} is nearly empty");
        }
        Assert.Null(Nova68.Editor.Project.SvgPicture.Render(Path.Combine(root.FullName, "README.md")));
    }
}
