using Nova68.Music;

// Usage: nova68-convert song.amostrk [song.n68s] [--samples folder]...
// Converts a song from the tracker in AMOS Like Basic to Nova 68's song format.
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
    Console.Error.WriteLine("Usage: nova68-convert song.amostrk [song.n68s] [--samples folder]...");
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
    foreach (var w in warnings) Console.Error.WriteLine($"Warning: {w}");
    Console.WriteLine($"{Path.GetFileName(output)}: \"{song.Title}\", {song.Channels} channels, {song.Instruments.Count} instruments, {bytes.Length:N0} bytes");
    return 0;
}
catch (Exception e) when (e is FormatException or NotSupportedException or IOException)
{
    Console.Error.WriteLine($"{input}: {e.Message}");
    return 1;
}
