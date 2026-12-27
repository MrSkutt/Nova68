#:project ../src/Nova68.Editor/Nova68.Editor.csproj
#:package Avalonia.Headless@12.1.6
#:property PublishAot=false
// The README's picture of the tracker's arrangement: the editor's tracker drawn without a screen, a song opened in
// it, its ARRANGE page shown with the whole song, the clips' curves on and the clip whose cut-off moves the
// furthest chosen, so the piano roll and the curves under it have something to show.
//   dotnet run tools/tracker_shot.cs                     docs/images/arrange.png of Silver Box
//   dotnet run tools/tracker_shot.cs song.amostrk out.png
using Avalonia; using Avalonia.Headless; using Avalonia.Threading; using Avalonia.Controls; using Avalonia.Input;
using Nova68.Editor.Music;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
var songPath = args.Length > 0 ? args[0] : Path.Combine(root, "HD", "examples", "asm", "music", "silver_box.amostrk");
var pngPath = args.Length > 1 ? args[1] : Path.Combine(root, "docs", "images", "arrange.png");
if (!File.Exists(songPath)) { Console.Error.WriteLine($"{songPath}: no such song"); return 1; }

var session = HeadlessUnitTestSession.StartNew(typeof(Entry));
await session.Dispatch(async () =>
{
    var w = new TrackerWindow { Width = 1280, Height = 800 };
    w.Show();
    async Task Settle() { for (var i = 0; i < 8; i++) { Dispatcher.UIThread.RunJobs(); await Task.Delay(20); } }
    void Press(Point at) { w.MouseDown(at, MouseButton.Left); w.MouseUp(at, MouseButton.Left); }
    await Settle();
    await w.LoadFile(Path.GetFullPath(songPath));
    await Settle();
    var song = TrackerSong.Load(songPath);
    (int Place, int Channel, int Travel) best = (0, 0, -1);
    for (var place = 0; place < song.Order.Count; place++)
        for (var ch = 0; ch < song.Channels; ch++)
        {
            var p = song.Patterns[song.PatternAt(place, ch)];
            var cut = ClipAutomation.Points(p, ch, p.Rows, AutoKind.Cutoff);
            var travel = cut.Count < 8 ? 0 : cut.Max(a => a.Value) - cut.Min(a => a.Value);
            if (travel > best.Travel) best = (place, ch, travel);
        }
    w.KeyPressQwerty(PhysicalKey.F8, RawInputModifiers.None); w.KeyReleaseQwerty(PhysicalKey.F8, RawInputModifiers.None);
    await Settle();
    var arrange = w.FindControl<ArrangeView>("Arrange")!;
    Press(arrange.TranslatePoint(new Point(10, 8), w)!.Value);          // the corner's ALL: the whole song
    await Settle();
    Press(arrange.TranslatePoint(new Point(34, 10), w)!.Value);         // and its wave: the clips' curves
    await Settle();
    var starts = ArrangeView.Starts(song);
    double perRow = (arrange.Bounds.Width - 44) / starts[^1], laneH = (arrange.Bounds.Height - 20) / song.Channels;
    Press(arrange.TranslatePoint(new Point(44 + (starts[best.Place] + 2) * perRow, 20 + (best.Channel + 0.5) * laneH), w)!.Value);
    await Settle();
    w.CaptureRenderedFrame()!.Save(pngPath);
    Console.WriteLine($"{Path.GetFileName(pngPath)}: place {arrange.Position}, channel {arrange.Channel + 1}, the curves {(arrange.Curves ? "on" : "off")}, {new FileInfo(pngPath).Length / 1e3:0} kB");
    w.Close();
    return 0;
}, CancellationToken.None);
return 0;

static class Entry
{
    public static AppBuilder BuildAvaloniaApp() =>
        AppBuilder.Configure<Nova68.Editor.App>().UseSkia().UseHeadless(new AvaloniaHeadlessPlatformOptions { UseHeadlessDrawing = false });
}
