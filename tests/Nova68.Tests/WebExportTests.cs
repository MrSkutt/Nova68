using System.IO.Compression;
using Nova68.Host;

namespace Nova68.Tests;

/// <summary>A program exported for the web (<see cref="WebExport"/>): a page of its own with only its folder as the drive.</summary>
public class WebExportTests
{
    [Fact]
    public void A_game_goes_on_a_page_of_its_own_with_its_folder_and_not_what_is_kept_of_the_player()
    {
        var root = Directory.CreateTempSubdirectory("webexport").FullName;
        try
        {
            var web = Path.Combine(root, "web");
            Directory.CreateDirectory(Path.Combine(web, "_framework"));
            File.WriteAllText(Path.Combine(web, "index.html"),
                "<!doctype html>\n<html><head>\n  <meta charset=\"utf-8\">\n  <title>Nova 68</title>\n  <meta name=\"apple-mobile-web-app-title\" content=\"Nova 68\">\n</head><body></body></html>");
            File.WriteAllText(Path.Combine(web, "main.js"), "const game = document.querySelector('meta[name=\"nova68-game\"]');");
            File.WriteAllText(Path.Combine(web, "_framework", "dotnet.js"), "//");
            foreach (var unused in new[] { "hd.dat", "sdk.dat", "manual.pdf", "SERVING.txt" }) File.WriteAllText(Path.Combine(web, unused), "x");
            Assert.True(WebExport.IsWebBuild(web));
            Assert.Equal(Path.GetFullPath(web), WebExport.FindWebBuild(web));

            var game = Path.Combine(root, "Dark & Light");
            Directory.CreateDirectory(Path.Combine(game, "levels"));
            Directory.CreateDirectory(Path.Combine(game, ".trash"));
            foreach (var name in new[] { "dl.n68", "dl-packed.n68", "dl.s", "dl.cfg", "dl.hi", "music.n68s", "music.amostrk", "art.png", "levels/one.map", ".trash/old.n68", ".DS_Store" })
                File.WriteAllText(Path.Combine(game, name), name);

            var zip = Path.Combine(root, "out.zip");
            var taken = WebExport.Export(Path.Combine(game, "dl.n68"), web, zip, "Dark <& Light>");
            Assert.Equal(["dl.n68", "levels/one.map", "music.n68s"], taken);

            using var archive = ZipFile.OpenRead(zip);
            var names = archive.Entries.Select(e => e.FullName).Order(StringComparer.Ordinal).ToArray();
            Assert.Equal(["LICENSE", "THIRD_PARTY.md", "_framework/dotnet.js", "game.dat", "index.html", "main.js"], names);   // (the licences from the repository)
            string page;
            using (var reader = new StreamReader(archive.GetEntry("index.html")!.Open())) page = reader.ReadToEnd();
            Assert.Contains("<meta name=\"nova68-game\" content=\"Dark &amp; Light/dl.n68\">", page);
            Assert.Contains("<title>Dark &lt;&amp; Light&gt;</title>", page);
            Assert.Contains("content=\"Dark &lt;&amp; Light&gt;\">", page);

            var data = new MemoryStream();
            using (var s = archive.GetEntry("game.dat")!.Open()) s.CopyTo(data);
            var bytes = data.ToArray();
            for (var i = 0; i < bytes.Length; i++) bytes[i] ^= 0x68;
            using var drive = new ZipArchive(new MemoryStream(bytes));
            Assert.Equal(["Dark & Light/dl.n68", "Dark & Light/levels/one.map", "Dark & Light/music.n68s"],
                drive.Entries.Select(e => e.FullName).Order(StringComparer.Ordinal).ToArray());

            Assert.DoesNotContain("nova68-cover", page);

            // A picture of its own beside it is shown as the page waits to be clicked (and is not on the drive)
            File.WriteAllBytes(Path.Combine(game, "dl-cover.png"), BasicTests.MakePng(2, 2, [0xFF000000, 0xFFFFFFFF, 0xFFFFFFFF, 0xFF000000]));
            Assert.Equal(Path.Combine(game, "dl-cover.png"), WebExport.CoverOf(Path.Combine(game, "dl.n68")));
            archive.Dispose();
            Assert.Equal(["dl.n68", "levels/one.map", "music.n68s"], WebExport.Export(Path.Combine(game, "dl.n68"), web, zip, "Dark"));
            using (var covered = ZipFile.OpenRead(zip))
            {
                Assert.Equal(File.ReadAllBytes(Path.Combine(game, "dl-cover.png")).Length, covered.GetEntry("cover.png")!.Length);
                using var reader = new StreamReader(covered.GetEntry("index.html")!.Open());
                Assert.Contains("<meta name=\"nova68-cover\" content=\"cover.png\">", reader.ReadToEnd());
            }
            Assert.Throws<InvalidDataException>(() => WebExport.Export(Path.Combine(game, "dl.n68"), web, zip, cover: Path.Combine(game, "dl.s")));

            File.WriteAllText(Path.Combine(web, "main.js"), "// an older page");
            Assert.False(WebExport.IsWebBuild(web));
            Assert.Throws<DirectoryNotFoundException>(() => WebExport.Export(Path.Combine(game, "dl.n68"), web, zip));
        }
        finally { Directory.Delete(root, true); }
    }
}
