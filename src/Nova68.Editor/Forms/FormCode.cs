using System.Text.RegularExpressions;
using Nova68.Core;

namespace Nova68.Editor.Forms;

/// <summary>
/// A form's code: the program beside it whose window it is (Basic's APP "x.form", or an assembler
/// source's incbin "x.form"), and in Basic the PROC a control's press calls, found or made.
/// </summary>
public static class FormCode
{
    /// <summary>The source in the form's folder that uses it, or null.</summary>
    public static string? SourceOf(string formPath)
    {
        var dir = Path.GetDirectoryName(Path.GetFullPath(formPath))!;
        var name = Regex.Escape(Path.GetFileName(formPath));
        var uses = new Regex($@"^\s*(APP\s+""{name}""|\S*\s*incbin\s+""{name}"")", RegexOptions.IgnoreCase | RegexOptions.Multiline);
        foreach (var file in Directory.GetFiles(dir, "*.bas").Concat(Directory.GetFiles(dir, "*.s")).Order(StringComparer.Ordinal))
            if (uses.IsMatch(File.ReadAllText(file))) return file;
        return null;
    }

    /// <summary>A new Basic program for the form, to start its code in.</summary>
    public static string NewProgram(string formPath) =>
        $"; {Path.GetFileNameWithoutExtension(formPath)}: an app in Basic, its window {Path.GetFileName(formPath)} (see the manual's Basic: Apps)\n\n" +
        $"APP \"{Path.GetFileName(formPath)}\"\n";

    /// <summary>The PROC a press on the control calls in Basic: Name_Click, a field's Name_Change.</summary>
    public static string ProcName(FormControl c) => $"{c.Name}_{FormFile.DefaultEvent(c.Kind)}";

    /// <summary>
    /// The Basic program <paramref name="text"/> with the control's PROC, found or added at its end →
    /// the text (as it was, or with the PROC), and the line (from 1) inside it, where its code goes.
    /// </summary>
    public static (string Text, int Line) BasicHandler(string text, FormControl c)
    {
        var proc = ProcName(c);
        var lines = text.Split('\n');
        var start = new Regex($@"^\s*PROC\s+{Regex.Escape(proc)}\b", RegexOptions.IgnoreCase);
        for (var i = 0; i < lines.Length; i++)
            if (start.IsMatch(lines[i])) return (text, i + 2);
        var body = text.TrimEnd('\n');
        var added = $"{body}\n\nPROC {proc}\n  \nEND PROC\n";
        return (added, body.Split('\n').Length + 3);
    }

    /// <summary>In an assembler source: the first line that uses the control's id (ID_NAME), or that asks
    /// the ROM what was pressed (ROM_FORMHIT) → its line (from 1), or 0.</summary>
    public static int AssemblerLine(string text, FormControl c)
    {
        var lines = text.Split('\n');
        var id = new Regex($@"\bID_{Regex.Escape(FormFile.IdName(c.Name))}\b(?!\s+equ)", RegexOptions.IgnoreCase);
        for (var i = 0; i < lines.Length; i++)
            if (id.IsMatch(lines[i]) && !lines[i].TrimStart().StartsWith(';')) return i + 1;
        for (var i = 0; i < lines.Length; i++)
            if (lines[i].Contains("ROM_FORMHIT", StringComparison.OrdinalIgnoreCase)) return i + 1;
        return 0;
    }
}
