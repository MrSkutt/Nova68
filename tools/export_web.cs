#:project ../src/Nova68.Host/Nova68.Host.csproj
// A program on a web page of its own, as a zip to put on itch.io (an HTML5 game) or any web server, as the editor's
// File → Export for the Web makes it:
//   dotnet run tools/export_web.cs HD/examples/asm/wick/wick.n68 [Wick.zip] [--title "Wick"] [--cover picture.png] [--web folder]
// The program's folder is the page's drive: the files it reads (as Export as App takes them: not the sources, .s,
// .bas, .png, .wav, .amostrk …), not what the player saves (.cfg, .hi, .sav), other programs or hidden ones.
// The page shows --cover as it waits to be clicked, or the game's own beside it (wick-cover.png, or cover.png).
// Nova 68 for the browser comes from --web, or from a web build in the repository: dotnet publish src/Nova68.Web -c Release.
using Nova68.Host;

string? title = null, web = null, cover = null;
var rest = new List<string>();
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--title" && i + 1 < args.Length) title = args[++i];
    else if (args[i] == "--web" && i + 1 < args.Length) web = args[++i];
    else if (args[i] == "--cover" && i + 1 < args.Length) cover = Path.GetFullPath(args[++i]);
    else rest.Add(args[i]);
}
if (rest.Count is < 1 or > 2 || !File.Exists(rest[0]))
{
    Console.Error.WriteLine("dotnet run tools/export_web.cs program.n68 [game.zip] [--title \"Its Name\"] [--cover picture.png] [--web folder]");
    return 1;
}
var found = WebExport.FindWebBuild(web);
if (found is null)
{
    Console.Error.WriteLine(web is null
        ? "No Nova 68 for the browser here: dotnet publish src/Nova68.Web -c Release makes one (or give --web folder)."
        : $"{web} is not Nova 68 for the browser, or too old to show a game on its own.");
    return 1;
}
var program = Path.GetFullPath(rest[0]);
var zip = Path.GetFullPath(rest.Count > 1 ? rest[1] : Path.ChangeExtension(program, null) + "-web.zip");
var files = WebExport.Export(program, found, zip, title, cover);
Console.WriteLine($"{zip}: {new FileInfo(zip).Length / 1024.0 / 1024:0.0} MB, the drive {string.Join(", ", files)}");
Console.WriteLine("On itch.io: Kind of project HTML, upload the zip, \"This file will be played in the browser\", 16:9 (such as 960 × 540).");
return 0;
