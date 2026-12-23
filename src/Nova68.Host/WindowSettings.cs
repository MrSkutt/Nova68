namespace Nova68.Host;

/// <summary>The machine window's size, place and scaling, kept for the next start (window.json beside crt.json).</summary>
public static class WindowSettings
{
    public sealed record Stored(int Width, int Height, int? X = null, int? Y = null, string? Scale = null);

    public static string File => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Nova68", "window.json");

    /// <summary>What was kept, or null: none, or not a size a window can have.</summary>
    public static Stored? Load(string? path = null)
    {
        try
        {
            path ??= File;
            if (System.IO.File.Exists(path) &&
                System.Text.Json.JsonSerializer.Deserialize<Stored>(System.IO.File.ReadAllText(path)) is { } s &&
                s.Width is >= 160 and <= 16384 && s.Height is >= 90 and <= 16384)
                return s;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException)
        {
        }
        return null;
    }

    public static void Save(Stored stored, string? path = null)
    {
        try
        {
            path ??= File;
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            Nova68.Core.SafeFile.WriteAllText(path, System.Text.Json.JsonSerializer.Serialize(stored));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
        }
    }
}
