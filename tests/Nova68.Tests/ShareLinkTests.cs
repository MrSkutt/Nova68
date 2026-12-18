using System.Text;
using Nova68.Core;

namespace Nova68.Tests;

/// <summary>A program shared as a link: its files packed into the link's fragment (#share=…), unpacked by the web
/// version; and the files a source reads, found beside it to go with it.</summary>
public class ShareLinkTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    [Fact]
    public void Files_go_into_a_link_and_come_out_as_they_were()
    {
        var picture = new byte[3000];
        new Random(68).NextBytes(picture);
        List<(string, byte[])> files =
        [
            ("Star Catcher.bas", Encoding.UTF8.GetBytes("PRINT \"Hej på dig\"\n")),
            ("pictures/ship_W16_H16_B2.png", picture),
            ("empty.dat", []),
        ];
        var link = ShareLink.Make(files);
        Assert.StartsWith("https://mrskutt.github.io/Nova68/#share=", link);
        Assert.DoesNotContain('+', link);                                   // base64url, nothing to escape
        Assert.DoesNotContain('=', link[(link.IndexOf('#') + 7)..]);

        foreach (var given in new[] { link, link[link.IndexOf('#')..], link[(link.IndexOf('#') + 7)..], link + "&x=1" })
        {
            var back = ShareLink.Unpack(given);
            Assert.Equal(files.Select(f => f.Item1), back.Select(f => f.Path));
            for (var i = 0; i < files.Count; i++) Assert.Equal(files[i].Item2, back[i].Data);
        }
        Assert.Equal("https://example.net/nova/#share=" + ShareLink.Pack(files), ShareLink.Make(files, "https://example.net/nova/"));
    }

    [Fact]
    public void A_link_cut_off_damaged_or_too_big_is_refused()
    {
        var link = ShareLink.Make([("a.bas", Encoding.UTF8.GetBytes(string.Concat(Enumerable.Range(0, 400).Select(i => $"PRINT {i}\n"))))]);
        var cut = Assert.Throws<InvalidDataException>(() => ShareLink.Unpack(link[..(link.Length - 20)]));
        Assert.Contains("cut off", cut.Message);
        Assert.Throws<InvalidDataException>(() => ShareLink.Unpack("#share=bm90IGEgbGluaw"));   // "not a link"
        Assert.Throws<InvalidDataException>(() => ShareLink.Unpack(ShareLink.Make([("a.bas", [])])[..^2] + "!!"));

        // A small link that unpacks to far more than a program (16 MB of zeros): stopped as it unpacks
        var huge = Assert.Throws<InvalidDataException>(() => ShareLink.Unpack(ShareLink.Pack([("a.n68", new byte[17 << 20])])));
        Assert.Contains("too much", huge.Message);
    }

    [Theory]
    [InlineData("game.bas", "game.bas")]
    [InlineData("pictures/ship.png", "pictures/ship.png")]
    [InlineData("pictures\\ship.png", "pictures/ship.png")]
    [InlineData("../secret.txt", null)]
    [InlineData("a/../../b", null)]
    [InlineData("/etc/passwd", null)]
    [InlineData("C:\\boot.ini", null)]
    [InlineData("a//b", null)]
    [InlineData("", null)]
    public void Only_paths_inside_the_programs_folder(string path, string? safe) => Assert.Equal(safe, ShareLink.Safe(path));

    [Fact]
    public void A_link_with_a_file_outside_its_folder_is_refused()
    {
        // made by hand: "N68L", 1, then "../x" (4 bytes long)
        var raw = new MemoryStream();
        raw.Write("N68L"u8); raw.WriteByte(1); raw.WriteByte(4); raw.Write("../x"u8); raw.Write([0, 0, 0, 1, 42]);
        var packed = new MemoryStream();
        using (var d = new System.IO.Compression.DeflateStream(packed, System.IO.Compression.CompressionLevel.Optimal, true)) raw.WriteTo(d);
        var text = Convert.ToBase64String(packed.ToArray()).TrimEnd('=').Replace('+', '-').Replace('/', '_');
        Assert.Contains("outside", Assert.Throws<InvalidDataException>(() => ShareLink.Unpack(text)).Message);
    }

    [Theory]
    [InlineData(true, ".png")]
    [InlineData(false, ".n68i")]
    public void The_files_a_game_reads_go_with_it_but_not_its_best_score(bool basic, string pictures)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-share-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        try
        {
            var source = AppTemplate.MakeGame(Path.Combine(Root(), "HD", "system", "templates"), dir, "Star Catcher", basic);
            File.WriteAllText(Path.Combine(dir, "Star Catcher", "best.txt"), "120\n");     // (as a game played writes it)
            File.WriteAllText(Path.Combine(dir, "secret.png"), "not beside it");
            var outside = new List<string>();
            var text = File.ReadAllText(source) + "\n; \"../secret.png\"\n";
            var found = ShareLink.FilesOf(source, text, outside);
            Assert.Equal(4, found.Count(f => f.Chosen && f.Path.EndsWith(pictures)));
            var best = Assert.Single(found, f => f.Path == "best.txt");
            Assert.False(best.Chosen);                                      // the score the program wrote stays
            Assert.NotNull(best.Why);
            Assert.Equal(["../secret.png"], outside);
            Assert.DoesNotContain(found, f => f.Path.EndsWith(".bas") || f.Path.EndsWith(".s"));   // (not the source itself)
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void An_assembler_file_taken_in_brings_the_files_it_reads()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"nova68-share-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Combine(dir, "parts"));
        try
        {
            File.WriteAllText(Path.Combine(dir, "parts", "gfx.s"), "logo:   incbin  \"logo.n68i\"\n");
            File.WriteAllBytes(Path.Combine(dir, "parts", "logo.n68i"), [1, 2, 3]);
            var main = Path.Combine(dir, "main.s");
            var text = "        include \"nova68.i\"\n        include \"parts/gfx.s\"\n";
            var found = ShareLink.FilesOf(main, text, []);
            Assert.Equal(["parts/gfx.s", "parts/logo.n68i"], found.Select(f => f.Path));   // nova68.i: the SDK's, not beside it
        }
        finally { Directory.Delete(dir, true); }
    }
}
