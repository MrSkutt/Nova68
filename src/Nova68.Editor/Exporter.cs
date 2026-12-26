using Nova68.Host;

namespace Nova68.Editor;

/// <summary>
/// Exports a program as an app of its own for this computer: the machine (without the
/// editor), the program and the files it reads while it runs. On macOS it becomes Name.app,
/// elsewhere a folder with Name(.exe) in it.
/// </summary>
public static class Exporter
{
    // The editor's own files, which the machine does not need
    private static readonly string[] EditorOnly =
    [
        "Avalonia", "AvaloniaEdit", "HarfBuzzSharp", "libHarfBuzzSharp", "libAvaloniaNative",
        "av_libglesv2", "Tmds.DBus", "MicroCom", "Nova68.dll", "Nova68.deps.json", "Nova68.runtimeconfig",
        "Nova68.exe", "nova68-asm", "nova68-convert", "createdump",
    ];

    // Files beside the program that are made into it when it is built, or are its source
    private static readonly HashSet<string> NotData = new(StringComparer.OrdinalIgnoreCase)
    {
        ".s", ".i", ".asm", ".bas", ".png", ".wav", ".amostrk", ".amosmap", ".aseprite", ".ase", ".tmx", ".tmj", ".tsx", ".tsj", ".py", ".sh", ".md", ".bak", ".pdb",
    };

    /// <summary>Exports the built program. Returns where the app is, and what was taken along.</summary>
    public static (string App, List<string> Data) Export(string programPath, string name, string destination)
    {
        var here = AppContext.BaseDirectory;
        var hostExe = OperatingSystem.IsWindows() ? "Nova68.Host.exe" : "Nova68.Host";
        if (!File.Exists(Path.Combine(here, hostExe)))
            throw new InvalidOperationException($"The machine ({hostExe}) is not beside the editor, so there is nothing to export with");

        string app, programs, game;
        if (OperatingSystem.IsMacOS())
        {
            app = Path.Combine(destination, name + ".app");
            programs = Path.Combine(app, "Contents", "MacOS");
            game = Path.Combine(app, "Contents", "Resources", ExportedGame.FolderName);
        }
        else
        {
            app = Path.Combine(destination, name);
            programs = app;
            game = Path.Combine(app, ExportedGame.FolderName);
        }
        if (Directory.Exists(app)) Directory.Delete(app, true);
        Directory.CreateDirectory(programs);
        Directory.CreateDirectory(game);

        // The machine: everything beside the editor but the editor's own files
        foreach (var file in Directory.EnumerateFiles(here, "*", SearchOption.AllDirectories))
        {
            var rel = Path.GetRelativePath(here, file);
            var top = rel.Split(Path.DirectorySeparatorChar)[0];
            if (top is "sdk" or "HD" or "examples" || rel.EndsWith(".pdb", StringComparison.Ordinal)) continue;
            if (EditorOnly.Any(p => Path.GetFileName(file).StartsWith(p, StringComparison.Ordinal))) continue;
            if (Path.GetFileName(file) == "Nova68" && !OperatingSystem.IsWindows()) continue;   // the editor's program
            var to = Path.Combine(programs, rel == hostExe ? (OperatingSystem.IsWindows() ? name + ".exe" : name) : rel);
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            File.Copy(file, to);
        }
        if (!OperatingSystem.IsWindows())
            File.SetUnixFileMode(Path.Combine(programs, name), File.GetUnixFileMode(Path.Combine(here, hostExe)));

        // The program and the files it reads while it runs (songs, levels …)
        var source = Path.GetDirectoryName(programPath)!;
        var data = new List<string>();
        File.Copy(programPath, Path.Combine(game, Path.GetFileName(programPath)));
        foreach (var file in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
        {
            var rel = Path.GetRelativePath(source, file);
            if (rel.Split(Path.DirectorySeparatorChar).Any(p => p.StartsWith('.') || p is "bin" or "obj" or "build")) continue;
            if (NotData.Contains(Path.GetExtension(file)) || Path.GetExtension(file).Equals(".n68", StringComparison.OrdinalIgnoreCase)) continue;
            if (file.StartsWith(app, StringComparison.Ordinal)) continue;
            var to = Path.Combine(game, rel);
            Directory.CreateDirectory(Path.GetDirectoryName(to)!);
            File.Copy(file, to);
            data.Add(rel);
        }
        new ExportedGame(name, Path.GetFileName(programPath)).Save(game);

        if (OperatingSystem.IsMacOS())
        {
            var icon = Path.Combine(here, "Nova68.icns");
            if (File.Exists(icon)) File.Copy(icon, Path.Combine(app, "Contents", "Resources", "Nova68.icns"));
            var id = new string(name.Where(char.IsAsciiLetterOrDigit).ToArray()).ToLowerInvariant();
            var version = typeof(Exporter).Assembly.GetName().Version?.ToString(3) ?? "1.0";
            File.WriteAllText(Path.Combine(app, "Contents", "Info.plist"), $"""
                <?xml version="1.0" encoding="UTF-8"?>
                <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
                <plist version="1.0">
                <dict>
                  <key>CFBundleName</key><string>{System.Security.SecurityElement.Escape(name)}</string>
                  <key>CFBundleDisplayName</key><string>{System.Security.SecurityElement.Escape(name)}</string>
                  <key>CFBundleIdentifier</key><string>io.github.mrskutt.nova68.game.{(id == "" ? "app" : id)}</string>
                  <key>CFBundleExecutable</key><string>{System.Security.SecurityElement.Escape(name)}</string>
                  <key>CFBundleIconFile</key><string>Nova68</string>
                  <key>CFBundlePackageType</key><string>APPL</string>
                  <key>CFBundleShortVersionString</key><string>1.0</string>
                  <key>CFBundleVersion</key><string>1.0</string>
                  <key>NSHumanReadableCopyright</key><string>Made with Nova 68 {version}</string>
                  <key>LSMinimumSystemVersion</key><string>12.0</string>
                  <key>NSHighResolutionCapable</key><true/>
                </dict>
                </plist>
                """);
        }
        return (app, data);
    }
}
