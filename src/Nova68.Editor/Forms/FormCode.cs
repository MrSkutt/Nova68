using System.Text.RegularExpressions;
using Nova68.Core;

namespace Nova68.Editor.Forms;

/// <summary>
/// A form's code: the program beside it whose window it is (Basic's APP "x.form", FORM "x.form", FORM OPEN or FORM DIALOG, or
/// an assembler source's incbin "x.form"), and in Basic the PROC a control's press calls, found or made.
/// </summary>
public static class FormCode
{
    /// <summary>The source in the form's folder that uses it, or null.</summary>
    public static string? SourceOf(string formPath)
    {
        var dir = Path.GetDirectoryName(Path.GetFullPath(formPath))!;
        var name = Regex.Escape(Path.GetFileName(formPath));
        var uses = new Regex($@"^\s*(APP\s+""{name}""|\S*\s*incbin\s+""{name}"")|\bFORM(\s+(OPEN|DIALOG|CLOSE))?\s+""{name}""", RegexOptions.IgnoreCase | RegexOptions.Multiline);
        foreach (var file in Directory.GetFiles(dir, "*.bas").Concat(Directory.GetFiles(dir, "*.s")).Order(StringComparer.Ordinal))
            if (uses.IsMatch(File.ReadAllText(file))) return file;
        return null;
    }

    /// <summary>A new Basic program for the form, to start its code in.</summary>
    public static string NewProgram(string formPath) =>
        $"; {Path.GetFileNameWithoutExtension(formPath)}: an app in Basic, its window {Path.GetFileName(formPath)} (see the manual's Basic: Apps)\n\n" +
        $"APP \"{Path.GetFileName(formPath)}\"\n";

    /// <summary>
    /// The events a control's kind has in Basic, the one a double-click goes to first: Click for every
    /// kind (a box ticked, a segment, an option, an item or the slider's value set before it), a field's
    /// Change (after each change typed) and Enter (at Return), and a stepper's Up (its &gt;) and Down (its &lt;).
    /// </summary>
    public static IReadOnlyList<string> Events(ControlKind kind) =>
        kind switch
        {
            ControlKind.Field => ["Change", "Enter", "Click"],
            ControlKind.Stepper => ["Click", "Up", "Down"],
            _ => ["Click"],
        };

    /// <summary>The form's own events in Basic: Tick (every frame) and Key (the keys no field takes).</summary>
    public static IReadOnlyList<string> FormEvents { get; } = ["Tick", "Key"];

    /// <summary>The PROC an event calls in Basic: Name_Click … for a control, Tick or Key for the form.</summary>
    public static string ProcName(FormControl? c, string ev) => c is null ? ev : $"{c.Name}_{ev}";

    /// <summary>What follows the PROC's name: PROC Key's values, none for the others.</summary>
    public static string Parameters(FormControl? c, string ev) => c is null && ev == "Key" ? "(C%, K%)" : "";

    /// <summary>The PROC a double-click on the control goes to: Name_Click, a field's Name_Change.</summary>
    public static string ProcName(FormControl c) => ProcName(c, FormFile.DefaultEvent(c.Kind));

    private static Regex ProcStart(string proc) => new($@"^\s*PROC\s+{Regex.Escape(proc)}\b", RegexOptions.IgnoreCase | RegexOptions.Multiline);

    /// <summary>True if the Basic program <paramref name="text"/> has the PROC already.</summary>
    public static bool HasProc(string text, string proc) => ProcStart(proc).IsMatch(text);

    /// <summary>
    /// The Basic program <paramref name="text"/> with the PROC, found or added at its end (with
    /// <paramref name="parameters"/> after its name) → the text (as it was, or with the PROC), and the
    /// line (from 1) inside it, where its code goes.
    /// </summary>
    public static (string Text, int Line) BasicHandler(string text, string proc, string parameters = "")
    {
        var lines = text.Split('\n');
        var start = ProcStart(proc);
        for (var i = 0; i < lines.Length; i++)
            if (start.IsMatch(lines[i])) return (text, i + 2);
        var body = text.TrimEnd('\n');
        var added = $"{body}\n\nPROC {proc}{parameters}\n  \nEND PROC\n";
        return (added, body.Split('\n').Length + 3);
    }

    /// <summary>The same for the control's PROC a double-click goes to.</summary>
    public static (string Text, int Line) BasicHandler(string text, FormControl c) => BasicHandler(text, ProcName(c));

    /// <summary>In an assembler source: the first line that uses the control's id (ID_NAME), or that asks
    /// the ROM what was pressed (ROM_FORMHIT) → its line (from 1), or 0.</summary>
    public static int AssemblerLine(string text, FormControl? c)
    {
        if (c is null) return 0;
        var lines = text.Split('\n');
        var id = new Regex($@"\bID_{Regex.Escape(FormFile.IdName(c.Name))}\b(?!\s+equ)", RegexOptions.IgnoreCase);
        for (var i = 0; i < lines.Length; i++)
            if (id.IsMatch(lines[i]) && !lines[i].TrimStart().StartsWith(';')) return i + 1;
        for (var i = 0; i < lines.Length; i++)
            if (lines[i].Contains("ROM_FORMHIT", StringComparison.OrdinalIgnoreCase)) return i + 1;
        return 0;
    }
}
