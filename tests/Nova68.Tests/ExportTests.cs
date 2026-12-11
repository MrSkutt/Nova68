using System.Text.Json;
using Nova68.Editor;

namespace Nova68.Tests;

public class ExportTests
{
    private static string Root => Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../.."));

    [Fact]
    public void Export_makes_an_app_with_the_machine_and_the_game()
    {
        var dest = Directory.CreateTempSubdirectory("nova68-export").FullName;
        try
        {
            // stars.bas reads its song while it runs; its source and pictures stay behind
            var program = Path.Combine(Root, "HD/examples/basic/stars.n68");
            var (app, data) = Exporter.Export(program, "Star Rain", dest);

            var programs = OperatingSystem.IsMacOS() ? Path.Combine(app, "Contents/MacOS") : app;
            var game = OperatingSystem.IsMacOS() ? Path.Combine(app, "Contents/Resources/game") : Path.Combine(app, "game");
            Assert.EndsWith(OperatingSystem.IsMacOS() ? "Star Rain.app" : "Star Rain", app);
            Assert.True(File.Exists(Path.Combine(programs, OperatingSystem.IsWindows() ? "Star Rain.exe" : "Star Rain")));
            Assert.True(File.Exists(Path.Combine(programs, "Nova68.Host.dll")));
            Assert.Empty(Directory.GetFiles(programs, "Avalonia*"));               // not the editor
            Assert.False(File.Exists(Path.Combine(programs, "Nova68.dll")));
            Assert.True(File.Exists(Path.Combine(game, "stars.n68")));
            Assert.Contains("acid_sunrise.n68s", data);
            Assert.DoesNotContain(data, d => d.EndsWith(".bas") || d.EndsWith(".png") || d.EndsWith(".n68"));
            // The machine finds it from where its own files are
            var found = Nova68.Host.ExportedGame.Find(programs);
            Assert.NotNull(found);
            Assert.Equal("Star Rain", found.Name);
            Assert.Equal(Path.GetFullPath(game), found.Folder);
            var json = JsonDocument.Parse(File.ReadAllText(Path.Combine(game, "game.json"))).RootElement;
            Assert.Equal("Star Rain", json.GetProperty("Name").GetString());
            Assert.Equal("stars.n68", json.GetProperty("Program").GetString());
            if (OperatingSystem.IsMacOS())
            {
                Assert.Contains("<string>Star Rain</string>", File.ReadAllText(Path.Combine(app, "Contents/Info.plist")));
                Assert.True(File.Exists(Path.Combine(app, "Contents/Resources/Nova68.icns")));
                Assert.True((File.GetUnixFileMode(Path.Combine(programs, "Star Rain")) & UnixFileMode.UserExecute) != 0);
            }
        }
        finally
        {
            Directory.Delete(dest, true);
        }
    }
}
