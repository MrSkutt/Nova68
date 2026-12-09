using Nova68.Core;
using Nova68.Music;

// Usage: nova68-convert song.amostrk [song.n68s] [--samples folder]...
//        nova68-convert picture.png [picture.n68i] [--format 8|planes|16|24] [--first n] [--frame WxH]
// Converts a song from the tracker in AMOS Like Basic to Nova 68's song format, or a PNG to
// a .n68i picture for assembler.
if (args.Length > 0 && args[0].EndsWith(".png", StringComparison.OrdinalIgnoreCase))
    return Picture(args);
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


// A PNG to a .n68i: in a byte a pixel (8), bitplanes, RGB565 (16) or RGB888 (24); a sheet cut
// into frames of WxH, row by row
static int Picture(string[] args)
{
    string input = args[0], output = Path.ChangeExtension(input, ".n68i");
    var format = N68Image.Indexed;
    int first = 1, fw = 0, fh = 0;
    for (var i = 1; i < args.Length; i++)
    {
        switch (args[i])
        {
            case "--format" when i + 1 < args.Length:
                format = args[++i].ToLowerInvariant() switch
                {
                    "8" or "indexed" => N68Image.Indexed, "planes" or "bitplanes" => N68Image.Bitplanes,
                    "16" or "565" or "rgb565" => N68Image.Rgb565, "24" or "888" or "rgb888" => N68Image.Rgb888, _ => -1,
                };
                break;
            case "--first" when i + 1 < args.Length:
                first = int.TryParse(args[++i], out var f) ? f : -1;
                break;
            case "--frame" when i + 1 < args.Length:
                var parts = args[++i].ToLowerInvariant().Split('x');
                if (parts.Length == 2 && int.TryParse(parts[0], out fw) && int.TryParse(parts[1], out fh)) break;
                fw = -1;
                break;
            default:
                output = args[i];
                break;
        }
    }
    if (format < 0 || first is < 1 or > 255 || fw < 0)
    {
        Console.Error.WriteLine("Usage: nova68-convert picture.png [picture.n68i] [--format 8|planes|16|24] [--first n] [--frame WxH]");
        return 1;
    }
    try
    {
        var pic = Nova68.Basic.Png.Decode(File.ReadAllBytes(input));
        if (fw == 0) (fw, fh) = (pic.Width, pic.Height);
        int across = Math.Max(1, pic.Width / fw), count = across * Math.Max(1, pic.Height / fh);
        var frames = new List<uint[]>();
        for (var n = 0; n < count; n++)
        {
            var frame = new uint[fw * fh];
            int fx = n % across * fw, fy = n / across * fh;
            for (var y = 0; y < fh && fy + y < pic.Height; y++)
                for (var x = 0; x < fw && fx + x < pic.Width; x++) frame[y * fw + x] = pic.Pixels[(fy + y) * pic.Width + fx + x];
            frames.Add(frame);
        }
        var (image, error) = N68Image.FromArgb(frames, fw, fh, format, first);
        if (image is null)
        {
            Console.Error.WriteLine($"{input}: {error}");
            return 1;
        }
        File.WriteAllBytes(output, image.Write());
        Console.WriteLine($"{Path.GetFileName(output)}: {frames.Count} frame{(frames.Count == 1 ? "" : "s")} of {fw} × {fh}, " +
                          $"{N68Image.FormatName(format)}{(image.Palette.Length > 0 ? $", {image.Palette.Length} colours from colour {image.First}" : "")}");
        return 0;
    }
    catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException)
    {
        Console.Error.WriteLine($"{input}: {e.Message}");
        return 1;
    }
}
