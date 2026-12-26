using System.IO.Compression;
using System.Net;

namespace Nova68.Host;

/// <summary>
/// A program on a web page of its own (File → Export for the Web in the editor, tools/export_web.cs): a zip of
/// Nova 68 for the browser with only the program's folder as its drive (game.dat), started by a click on the page,
/// with nothing else round the machine. For itch.io as an HTML5 game, or any web server that serves files.
/// </summary>
public static class WebExport
{
    /// <summary>
    /// What a game's folder holds that the page leaves out: what it is made from (as Export as App leaves it out),
    /// what the player saves, the machine's own; and other programs.
    /// </summary>
    public static readonly string[] LeftOut = [".s", ".i", ".asm", ".bas", ".png", ".wav", ".amostrk", ".amosmap", ".aseprite", ".ase", ".tmx", ".tmj", ".tsx", ".tsj", ".py", ".sh", ".md", ".bak", ".pdb",
        ".cfg", ".hi", ".sav", ".n68state", ".n68tape", ".zip"];

    // Of Nova 68 for the browser, what a game's page has no use for
    private static readonly string[] Unused = ["hd.dat", "sdk.dat", "manual.pdf", "SERVING.txt"];

    /// <summary>Whether a folder is Nova 68 for the browser, new enough to show a game on its own.</summary>
    public static bool IsWebBuild(string folder) =>
        File.Exists(Path.Combine(folder, "index.html")) && File.Exists(Path.Combine(folder, "main.js"))
        && Directory.Exists(Path.Combine(folder, "_framework"))
        && File.ReadAllText(Path.Combine(folder, "main.js")).Contains("nova68-game", StringComparison.Ordinal);

    /// <summary>
    /// Nova 68 for the browser, as near as it is: the folder given, a web build in the repository (dotnet publish
    /// src/Nova68.Web -c Release), or one beside the program; null if none.
    /// </summary>
    public static string? FindWebBuild(string? given = null)
    {
        if (given is not null) return IsWebBuild(given) ? Path.GetFullPath(given) : null;
        var places = new List<string>();
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
        {
            places.Add(Path.Combine(dir.FullName, "web"));
            var project = Path.Combine(dir.FullName, "src", "Nova68.Web", "bin", "Release");
            if (Directory.Exists(project))
                places.AddRange(Directory.GetDirectories(project, "wwwroot", SearchOption.AllDirectories)
                    .Where(d => d.Contains($"{Path.DirectorySeparatorChar}publish{Path.DirectorySeparatorChar}", StringComparison.Ordinal))
                    .OrderByDescending(Directory.GetLastWriteTimeUtc));
        }
        return places.FirstOrDefault(IsWebBuild);
    }

    /// <summary>
    /// Writes the zip: Nova 68 for the browser from <paramref name="web"/>, and the folder of <paramref name="program"/>
    /// (a .n68) as its drive, without what <see cref="LeftOut"/> names; the page's title <paramref name="title"/>.
    /// Returns the files of the game's folder that went in. The page shows <paramref name="cover"/> (a PNG) as it waits to be
    /// clicked, or the game's own (<see cref="CoverOf"/>) if none is given.
    /// </summary>
    public static IReadOnlyList<string> Export(string program, string web, string zipPath, string? title = null, string? cover = null)
    {
        program = Path.GetFullPath(program);
        if (!program.EndsWith(".n68", StringComparison.OrdinalIgnoreCase) || !File.Exists(program))
            throw new FileNotFoundException("No such program (a .n68).", program);
        if (!IsWebBuild(web)) throw new DirectoryNotFoundException($"{web} is not Nova 68 for the browser (or too old to show a game on its own).");
        var folder = Path.GetDirectoryName(program)!;
        var folderName = Path.GetFileName(folder);
        title ??= Path.GetFileNameWithoutExtension(program);
        cover ??= CoverOf(program);
        if (cover is not null && !IsPng(cover)) throw new InvalidDataException($"{Path.GetFileName(cover)} is not a PNG picture.");

        // The game's folder as a zip, every byte XOR $68 (as hd.dat: main.js turns it back)
        var taken = new List<string>();
        var drive = new MemoryStream();
        using (var zip = new ZipArchive(drive, ZipArchiveMode.Create, leaveOpen: true))
        {
            foreach (var file in GameFiles(folder, program))
            {
                var name = Path.GetRelativePath(folder, file).Replace('\\', '/');
                zip.CreateEntryFromFile(file, $"{folderName}/{name}", CompressionLevel.Optimal);
                taken.Add(name);
            }
        }
        var data = drive.ToArray();
        for (var i = 0; i < data.Length; i++) data[i] ^= 0x68;

        var temp = zipPath + ".part";
        using (var output = new ZipArchive(File.Create(temp), ZipArchiveMode.Create))
        {
            foreach (var file in Directory.GetFiles(web, "*", SearchOption.AllDirectories))
            {
                var name = Path.GetRelativePath(web, file).Replace('\\', '/');
                if (Unused.Contains(name, StringComparer.OrdinalIgnoreCase) || name == "index.html") continue;
                output.CreateEntryFromFile(file, name, CompressionLevel.Optimal);
            }
            using (var page = new StreamWriter(output.CreateEntry("index.html").Open()))
                page.Write(Page(File.ReadAllText(Path.Combine(web, "index.html")), $"{folderName}/{Path.GetFileName(program)}", title, cover is not null));
            if (cover is not null) output.CreateEntryFromFile(cover, "cover.png", CompressionLevel.NoCompression);
            using (var game = output.CreateEntry("game.dat", CompressionLevel.NoCompression).Open())
                game.Write(data);
            // Nova 68's licence and those of what it is made from, as the web build's release has them
            foreach (var licence in new[] { "LICENSE", "THIRD_PARTY.md" })
                if (!File.Exists(Path.Combine(web, licence)) && Near(licence, web) is { } found)
                    output.CreateEntryFromFile(found, licence, CompressionLevel.Optimal);
        }
        File.Move(temp, zipPath, overwrite: true);
        return taken;
    }

    /// <summary>A game's own picture for its page, beside it: cover.png, or wick-cover.png for wick.n68; null if it has none.</summary>
    public static string? CoverOf(string program)
    {
        var folder = Path.GetDirectoryName(Path.GetFullPath(program))!;
        var name = Path.GetFileNameWithoutExtension(program);
        return new[] { $"{name}-cover.png", "cover.png" }.Select(n => Path.Combine(folder, n)).FirstOrDefault(File.Exists);
    }

    private static bool IsPng(string path)
    {
        Span<byte> head = stackalloc byte[8];
        using var file = File.OpenRead(path);
        return file.Read(head) == 8 && head.SequenceEqual((ReadOnlySpan<byte>)[0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
    }

    // A file of the repository's (or beside Nova 68), looked for up from the web build and from Nova 68 itself
    private static string? Near(string name, string web)
    {
        foreach (var start in new[] { web, AppContext.BaseDirectory })
            for (var dir = new DirectoryInfo(Path.GetFullPath(start)); dir is not null; dir = dir.Parent)
                if (File.Exists(Path.Combine(dir.FullName, name))) return Path.Combine(dir.FullName, name);
        return null;
    }

    /// <summary>The files of a game's folder that go on its page's drive.</summary>
    public static IEnumerable<string> GameFiles(string folder, string program)
    {
        static bool Hidden(string part) => part.StartsWith('.') || part is "bin" or "obj" or "build";
        foreach (var file in Directory.GetFiles(folder, "*", SearchOption.AllDirectories).Order(StringComparer.Ordinal))
        {
            var parts = Path.GetRelativePath(folder, file).Split(Path.DirectorySeparatorChar);
            if (parts.Any(Hidden)) continue;
            if (LeftOut.Contains(Path.GetExtension(file), StringComparer.OrdinalIgnoreCase)) continue;
            if (Path.GetExtension(file).Equals(".n68", StringComparison.OrdinalIgnoreCase) && !string.Equals(file, program, StringComparison.OrdinalIgnoreCase)) continue;
            yield return file;
        }
    }

    // index.html with the game's title, the program it starts, and whether it has a picture
    private static string Page(string html, string run, string title, bool cover)
    {
        var safe = WebUtility.HtmlEncode(title);
        html = System.Text.RegularExpressions.Regex.Replace(html, "<title>.*?</title>", $"<title>{safe}</title>");
        html = System.Text.RegularExpressions.Regex.Replace(html, "<meta name=\"apple-mobile-web-app-title\" content=\"[^\"]*\">",
            $"<meta name=\"apple-mobile-web-app-title\" content=\"{safe}\">");
        var meta = $"<meta name=\"nova68-game\" content=\"{WebUtility.HtmlEncode(run)}\">" + (cover ? "\n  <meta name=\"nova68-cover\" content=\"cover.png\">" : "");
        var at = html.IndexOf("<meta charset=\"utf-8\">", StringComparison.Ordinal);
        if (at < 0) throw new InvalidDataException("index.html has no <meta charset>.");
        at += "<meta charset=\"utf-8\">".Length;
        return html[..at] + "\n  " + meta + html[at..];
    }
}
