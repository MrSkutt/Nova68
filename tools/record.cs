#:project ../src/Nova68.Host/Nova68.Host.csproj
// Records a program as Cmd+R in the machine's window does, without a window and as fast as the computer can:
//   dotnet run tools/record.cs HD/examples/asm/christmas/christmas.n68 90 "God Jul.mp4"
// the program, how many seconds, and the file (an MP4 if the computer can make one, as Recorder says; else a .mov).
// The first second or so, until the program shows something, is left out; the last two fade to black and silence.
using System.Diagnostics;
using Nova68.Core;
using Nova68.Host;

if (args.Length < 3 || !File.Exists(args[0]) || !double.TryParse(args[1], System.Globalization.CultureInfo.InvariantCulture, out var seconds))
{
    Console.Error.WriteLine("dotnet run tools/record.cs program.n68 seconds file.mp4");
    return 1;
}
using var m = new Machine();
m.LoadRom(SystemRom.Load());
m.Host.Mount(Path.GetDirectoryName(Path.GetFullPath(args[0])));
m.Host.BootPath = Path.GetFileName(args[0]);
m.Reset();
for (var i = 0; i < 75; i++) m.RunFrame();
var to = Path.GetFullPath(args[2]);
Directory.CreateDirectory(Path.GetDirectoryName(to)!);
var (w, h) = PictureComposer.SizeFor(m.Video.ScreenWidth, m.Video.ScreenHeight, false);
var recorder = new Recorder(Path.ChangeExtension(to, ".mov"), w, h, m.Audio.SampleRate);
int frames = (int)(seconds * 60), fade = Math.Min(120, frames / 4);
var picture = new uint[1280 * 720];
var watch = Stopwatch.StartNew();
for (var i = 0; i < frames; i++)
{
    m.RunFrame();
    int sw = m.Video.ScreenWidth, sh = m.Video.ScreenHeight;
    var left = Math.Min(1f, (frames - 1 - i) / (float)fade);
    var sound = m.Audio.FrameSamples.ToArray();
    if (left < 1)
    {
        for (var k = 0; k < sound.Length; k++) sound[k] *= left;
        var dim = (uint)(left * 256);
        for (var k = 0; k < sw * sh; k++) { var p = m.Screen[k]; picture[k] = 0xFF000000 | ((p & 0xFF00FF) * dim >> 8 & 0xFF00FF) | ((p >> 8 & 0xFF) * dim & 0xFF00); }
    }
    else m.Screen.AsSpan(0, sw * sh).CopyTo(picture);
    recorder.Add(picture, sw, sh, sound, null, null);
    if (i % 600 == 599) Console.WriteLine($"{(i + 1) / 60} of {seconds:0} seconds, {watch.Elapsed.TotalSeconds:0} gone");
}
var file = await recorder.StopAsync();
if (recorder.Error is { } error) { Console.Error.WriteLine(error); return 1; }
Console.WriteLine($"{file}: {w} × {h}, {new FileInfo(file).Length / 1e6:0.0} MB");
return 0;
