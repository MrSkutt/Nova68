#:project ../src/Nova68.Editor/Nova68.Editor.csproj
#:package Avalonia.Headless@12.1.6
#:property PublishAot=false
// The pictures of the editor's tools in the manual's chapter Make It Your Own (docs/manual/13-make-it-your-own.md): the
// sprite editor, the sound effect workshop, the tracker and the map editor drawn without a screen, each with the
// chapter's own file from HD/examples/basic/firstgame open, as docs/manual/figures/tool-sprites.png, tool-sounds.png,
// tool-tracker.png and tool-map.png:
//   dotnet run tools/tool_pictures.cs            all four
//   dotnet run tools/tool_pictures.cs map        those named
// (Nothing is played: only opened and drawn.)
using Avalonia; using Avalonia.Headless; using Avalonia.Threading; using Avalonia.Controls; using Avalonia.Input; using Avalonia.VisualTree;
using Nova68.Editor.Graphics; using Nova68.Editor.Music;

var root = Path.GetFullPath(Path.Combine(AppContext.GetData("EntryPointFileDirectoryPath") as string ?? ".", ".."));
if (!File.Exists(Path.Combine(root, "README.md"))) root = Directory.GetCurrentDirectory();
var game = Path.Combine(root, "HD", "examples", "basic", "firstgame");
var figures = Path.Combine(root, "docs", "manual", "figures");
bool Wanted(string name) => args.Length == 0 || args.Contains(name, StringComparer.OrdinalIgnoreCase);
(string, string?) Program(string name) => (File.ReadAllText(Path.Combine(game, name)), Path.Combine(game, name));

var session = HeadlessUnitTestSession.StartNew(typeof(Entry));
await session.Dispatch(async () =>
{
    async Task Settle() { for (var i = 0; i < 10; i++) { Dispatcher.UIThread.RunJobs(); await Task.Delay(20); } }
    async Task Picture(Window w, string name, int width, int height, Func<Task> open)
    {
        (w.Width, w.Height) = (width, height);
        w.Show();
        await Settle();
        await open();
        await Settle();
        var path = Path.Combine(figures, $"tool-{name}.png");
        w.CaptureRenderedFrame()!.Save(path);
        Console.WriteLine($"{Path.GetFileName(path)}: {width} x {height}, {new FileInfo(path).Length / 1e3:0} KB");
    }

    Nova68.Editor.Palette.Apply(Nova68.Editor.Themes.Nova);         // the editor's own theme, as it puts it on when it starts

    if (Wanted("sprites"))
    {
        var w = new SpriteEditorWindow(() => Program("your5_cliffs.bas"));
        await Picture(w, "sprites", 1100, 720, () => { w.OpenPicture(Path.Combine(game, "myship_W16_H16_B2.png")); return Task.CompletedTask; });
    }
    if (Wanted("sounds"))
    {
        var w = new SoundEffectsWindow();
        await Picture(w, "sounds", 1000, 700, () => { w.Load(Path.Combine(game, "mysounds.amostrk")); return Task.CompletedTask; });
    }
    if (Wanted("map"))
    {
        var w = new MapEditorWindow(() => Program("your5_cliffs.bas"));
        await Picture(w, "map", 1340, 640, () => { w.OpenMapFile(Path.Combine(game, "cliffs.amosmap")); return Task.CompletedTask; });
    }
    if (Wanted("tracker"))
    {
        var w = new TrackerWindow();
        await Picture(w, "tracker", 1280, 800, () => w.LoadFile(Path.Combine(game, "mysong.amostrk")));
    }
    return 0;
}, CancellationToken.None);
return 0;

static class Entry
{
    public static AppBuilder BuildAvaloniaApp() =>
        AppBuilder.Configure<Nova68.Editor.App>().UseSkia().UseHeadless(new AvaloniaHeadlessPlatformOptions { UseHeadlessDrawing = false });
}
