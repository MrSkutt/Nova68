using Avalonia.Controls;
using Avalonia.Threading;
using AvaloniaEdit;
using Nova68.Assembler;

namespace Nova68.Editor;

/// <summary>An open file: its tab, its editor and its error markers.</summary>
public sealed class EditorDocument
{
    public string? Path;
    public required TextEditor Editor;
    public required TabItem Tab;
    public required TextBlock Title;
    public readonly ErrorMarkers Errors = new();
    public readonly ErrorMarkers Warnings = new(warning: true);
    public readonly ExecutionMarker Execution = new();
    public readonly ProfileHeat Heat = new();
    public readonly CoverageMarks Coverage = new();
    public required Breakpoints Breakpoints;
    public required BreakpointMargin Margin;
    public required LineNumbers Numbers;
    public required Button Close;
    public bool Dirty;
    public TextFormat Format = TextFormat.Usual;        // its file's characters and line ends …
    public FileStamp? Stamp;                            // … and the file as it was, read or written
    public int Untitled;
    public bool Basic;
    public CodeAssist? Assist;
    public int Version;                                 // (each change: a check started before it is stale)
    public Dictionary<int, (string Text, bool Error)> Notes = [];   // the check's, by line
    public AssemblyResult? Assembled;                   // … the program it made (Version: as of which change),
    public int AssembledVersion = -1;                   // for the cycles of the lines chosen
    public string? AssembledPath;
    public DispatcherTimer? Checking;

    public string Name => Path is null ? $"untitled{(Untitled > 1 ? Untitled.ToString() : "")}.{(Basic ? "bas" : "s")}" : System.IO.Path.GetFileName(Path);
}
