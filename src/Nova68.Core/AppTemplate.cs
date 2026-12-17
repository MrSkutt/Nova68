namespace Nova68.Core;

/// <summary>
/// What New makes, from the templates in the drive's <c>system/templates</c>: a Basic program, an
/// assembler source, a form (<see cref="Read"/>), and New App, an app to start from, made from them as
/// NovaOS's New → Basic App and New → Assembler App make it. A folder of its own named as the app, its
/// files named as it (<c>name.bas</c> and its form <c>name.form</c>, or <c>name.s</c>), each
/// <c>{name}</c> in them the app's name, and its window's title the name too. It runs as it is: built,
/// it is an .app that NovaOS opens in a window.
/// </summary>
public static class AppTemplate
{
    public const string BasicSource = "Basic App.bas", BasicForm = "Basic App.form", AssemblerSource = "Assembler App.s";
    public const string BasicProgram = "Basic Program.bas", AssemblerProgram = "Assembler Source.s", EmptyForm = "Form.form";
    private const string Mark = "{name}", Title = "Untitled App";

    /// <summary>The templates: HD/system/templates beside Nova 68 or in a folder above it, or null.</summary>
    public static string? Find()
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
        {
            var templates = Path.Combine(dir.FullName, "HD", "system", "templates");
            if (File.Exists(Path.Combine(templates, BasicSource))) return templates;
        }
        return null;
    }

    /// <summary>The template <paramref name="file"/> as a text, each {name} <paramref name="name"/>, or null
    /// if the templates are not there.</summary>
    public static string? Read(string file, string name = "untitled")
    {
        if (Find() is not { } templates) return null;
        try { return File.ReadAllText(Path.Combine(templates, file)).Replace("\r\n", "\n").Replace(Mark, name); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    /// <summary>Why <paramref name="name"/> cannot be an app's name, or null if it can: a file's name
    /// that a Basic line and an assembler text can hold (no / \ : " and not beginning with a dot).</summary>
    public static string? Refuse(string name) =>
        name.Trim().Length == 0 ? "a name, please"
        : name.Length > 64 ? "a shorter name, please"
        : name.IndexOfAny(['/', '\\', ':', '"', '\0']) >= 0 ? "a name without / \\ : or \""
        : name.StartsWith('.') ? "a name that does not begin with a dot"
        : null;

    /// <summary>The app <paramref name="name"/> made in a folder of its own in <paramref name="parent"/>
    /// from the templates in <paramref name="templates"/> → its source's path (to be opened).</summary>
    public static string Make(string templates, string parent, string name, bool basic)
    {
        name = name.Trim();
        if (Refuse(name) is { } why) throw new ArgumentException(why, nameof(name));
        var folder = Path.Combine(parent, name);
        if (Directory.Exists(folder) || File.Exists(folder)) throw new IOException($"“{name}” is there already");
        string Text(string file) => File.ReadAllText(Path.Combine(templates, file)).Replace("\r\n", "\n").Replace(Mark, name);
        var source = Path.Combine(folder, name + (basic ? ".bas" : ".s"));
        if (basic)
        {
            var form = FormFile.Read(File.ReadAllBytes(Path.Combine(templates, BasicForm)));
            form.Title = name;
            var text = Text(BasicSource);
            Directory.CreateDirectory(folder);
            File.WriteAllBytes(Path.Combine(folder, name + ".form"), form.Write());
            File.WriteAllText(source, text);
        }
        else
        {
            var text = Text(AssemblerSource).Replace($"\"{Title}\"", $"\"{name}\"");
            Directory.CreateDirectory(folder);
            File.WriteAllText(source, text);
        }
        return source;
    }
}
