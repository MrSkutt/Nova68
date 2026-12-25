using Nova68.Music;

namespace Nova68.Editor.Music;

/// <summary>What one has kept in the tracker's Create windows, in files beside the editor's settings.</summary>
public static class Kept
{
    public static readonly KeptFile<DrumPattern> Grooves = KeptFiles.Grooves(() => Beside("grooves.json"));
    public static readonly KeptFile<NamedLine> Lines = KeptFiles.Lines(() => Beside("lines.json"));

    private static string Beside(string name) => Path.Combine(Path.GetDirectoryName(Settings.FilePath)!, name);
}
