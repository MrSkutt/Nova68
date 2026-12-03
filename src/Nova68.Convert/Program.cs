using Nova68.Music;

// Användning: nova68-convert låt.amostrk [låt.n68s] [--samples mapp]...
// Konverterar en låt från trackern i AMOS Like Basic till Nova 68:s låtformat.
string? input = null, output = null;
var sampleFolders = new List<string>();
for (var i = 0; i < args.Length; i++)
{
    if (args[i] == "--samples" && i + 1 < args.Length) sampleFolders.Add(args[++i]);
    else if (input is null) input = args[i];
    else if (output is null) output = args[i];
    else input = null;
}
if (input is null)
{
    Console.Error.WriteLine("Användning: nova68-convert låt.amostrk [låt.n68s] [--samples mapp]...");
    return 1;
}
output ??= Path.ChangeExtension(input, ".n68s");

try
{
    var song = TrackerSong.Load(input);
    var finder = new SampleFinder(input, sampleFolders);
    var warnings = new List<string>();
    var bytes = SongWriter.Write(song, finder.Load, warnings);
    File.WriteAllBytes(output, bytes);
    foreach (var w in warnings) Console.Error.WriteLine($"Varning: {w}");
    Console.WriteLine($"{Path.GetFileName(output)}: \"{song.Title}\", {song.Channels} kanaler, {song.Instruments.Count} instrument, {bytes.Length:N0} byte");
    return 0;
}
catch (Exception e) when (e is FormatException or NotSupportedException or IOException)
{
    Console.Error.WriteLine($"{input}: {e.Message}");
    return 1;
}
