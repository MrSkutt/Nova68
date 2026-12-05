using System.Text.Json;

namespace Nova68.Host;

/// <summary>
/// A program exported as an app (File → Export as App… in the editor): the machine finds it
/// next to itself, in a folder "game" with a game.json, and starts it at once. In a macOS app
/// the folder is in Contents/Resources.
/// </summary>
public sealed record ExportedGame(string Name, string Program)
{
    public const string FolderName = "game";
    public const string FileName = "game.json";

    /// <summary>The folder the game was found in (its drive).</summary>
    public string Folder { get; init; } = "";

    public static ExportedGame? Find() => Find(AppContext.BaseDirectory);

    /// <summary>The game beside the machine's files in <paramref name="here"/>.</summary>
    public static ExportedGame? Find(string here)
    {
        foreach (var dir in new[] { Path.Combine(here, FolderName), Path.Combine(here, "..", "Resources", FolderName) })
        {
            var file = Path.Combine(dir, FileName);
            if (!File.Exists(file)) continue;
            try
            {
                var game = JsonSerializer.Deserialize<ExportedGame>(File.ReadAllText(file));
                if (game is not null && File.Exists(Path.Combine(dir, game.Program)))
                    return game with { Folder = Path.GetFullPath(dir) };
            }
            catch (JsonException)
            {
            }
        }
        return null;
    }

    public void Save(string folder) =>
        File.WriteAllText(Path.Combine(folder, FileName), JsonSerializer.Serialize(this with { Folder = "" }, new JsonSerializerOptions { WriteIndented = true }));
}
