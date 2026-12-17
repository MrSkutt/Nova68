using System.Text.Json;
using System.Text.RegularExpressions;

namespace Nova68.Editor;

/// <summary>
/// What the editor knows to help while typing and hovering: the 68k instructions with their
/// cycles (tools/help/make_asm_help.py), the SDK's names (hardware registers, ROM calls) with
/// their comments, and Nova 68 Basic's commands and functions from the manual's tables.
/// </summary>
public static class CodeHelp
{
    public sealed record Entry(string Name, string Syntax, string Text, string Kind, string? Cycles = null);

    private static readonly Lazy<Dictionary<string, Entry>> Instructions = new(LoadInstructions);
    private static readonly Lazy<Dictionary<string, Entry>> SdkSymbols = new(LoadSdk);
    private static readonly Lazy<Dictionary<string, Entry>> BasicEntries = new(LoadBasic);

    public static IReadOnlyDictionary<string, Entry> AsmInstructions => Instructions.Value;
    public static IReadOnlyDictionary<string, Entry> Sdk => SdkSymbols.Value;
    public static IReadOnlyDictionary<string, Entry> Basic => BasicEntries.Value;

    /// <summary>An instruction, with or without its size (move.l → move).</summary>
    public static Entry? Instruction(string word)
    {
        var dot = word.IndexOf('.');
        var name = (dot > 0 ? word[..dot] : word).ToLowerInvariant();
        return Instructions.Value.GetValueOrDefault(name);
    }

    /// <summary>A Basic command or function: the two-word name first ("SPRITE ZOOM" before "SPRITE").</summary>
    public static Entry? BasicWord(string word, string? next)
    {
        var all = BasicEntries.Value;
        if (next is not null && all.TryGetValue(word + " " + next, out var pair)) return pair;
        return all.GetValueOrDefault(word);
    }

    private static Stream? Resource(string name) => typeof(CodeHelp).Assembly.GetManifestResourceStream(name);

    private static Dictionary<string, Entry> LoadInstructions()
    {
        var map = new Dictionary<string, Entry>(StringComparer.OrdinalIgnoreCase);
        using var stream = Resource("Nova68.AsmHelp");
        if (stream is null) return map;
        using var doc = JsonDocument.Parse(stream);
        foreach (var p in doc.RootElement.EnumerateObject())
        {
            var cycles = p.Value.GetProperty("cycles").GetString();
            map[p.Name] = new Entry(p.Name, p.Value.GetProperty("syntax").GetString() ?? "", p.Value.GetProperty("text").GetString() ?? "",
                "instruction", string.IsNullOrEmpty(cycles) ? null : cycles);
        }
        return map;
    }

    // "NAME  equ  value  ; comment" in the SDK's include files
    private static Dictionary<string, Entry> LoadSdk()
    {
        var map = new Dictionary<string, Entry>(StringComparer.OrdinalIgnoreCase);
        if (!Directory.Exists(Builder.SdkPath)) return map;
        var line = new Regex(@"^([A-Za-z_][\w]*)\s+equ\s+([^;]+?)\s*(?:;\s*(.*))?$", RegexOptions.IgnoreCase);
        var more = new Regex(@"^\s+;\s*(.*)$");                  // (its comment going on, on the lines under it)
        foreach (var file in Directory.GetFiles(Builder.SdkPath, "*.i"))
        {
            string? last = null;
            foreach (var text in File.ReadLines(file))
            {
                var m = line.Match(text);
                if (!m.Success)
                {
                    if (last is not null && more.Match(text) is { Success: true } c && map.TryGetValue(last, out var e))
                        map[last] = e with { Text = (e.Text + " " + c.Groups[1].Value.Trim()).Trim() };
                    else last = null;
                    continue;
                }
                var name = m.Groups[1].Value;
                last = map.TryAdd(name, new Entry(name, $"{name} = {m.Groups[2].Value.Trim()}", m.Groups[3].Value.Trim(),
                    name.StartsWith("ROM_", StringComparison.Ordinal) ? "ROM call" : "SDK")) ? name : null;
            }
        }
        map.TryAdd("rom", new Entry("rom", "rom ROM_NAME", "Calls a function of the system ROM: moveq #ROM_NAME,d0 and trap #1.", "macro"));
        return map;
    }

    // The manual's Basic tables: "| `SPRITE ZOOM no, percent [, percentY]` | Size, 100 = normal |"
    private static Dictionary<string, Entry> LoadBasic()
    {
        var map = new Dictionary<string, Entry>(StringComparer.OrdinalIgnoreCase);
        var asm = typeof(CodeHelp).Assembly;
        var row = new Regex(@"^\|\s*(.+?)\s*\|\s*(.+?)\s*\|", RegexOptions.Multiline);
        var name = new Regex(@"^([A-Z][A-Z0-9#]*[$%]?)(?:\s+([A-Z][A-Z0-9]*[$%]?)(?![a-z(]))?(\()?");
        foreach (var res in asm.GetManifestResourceNames().Where(n => n.StartsWith("Nova68.Manual.", StringComparison.Ordinal)).Order())
        {
            using var stream = asm.GetManifestResourceStream(res)!;
            var md = new StreamReader(stream).ReadToEnd();
            foreach (Match r in row.Matches(md))
            {
                var text = Plain(r.Groups[2].Value);
                if (text.StartsWith("---", StringComparison.Ordinal)) continue;
                foreach (Match code in Regex.Matches(r.Groups[1].Value, "`([^`]+)`"))
                {
                    var syntax = code.Groups[1].Value;
                    var n = name.Match(syntax);
                    if (!n.Success) continue;
                    var key = n.Groups[2].Success ? n.Groups[1].Value + " " + n.Groups[2].Value : n.Groups[1].Value;
                    map.TryAdd(key, new Entry(key, syntax, text, n.Groups[3].Success ? "function" : "command"));
                }
            }
        }
        return map;
    }

    /// <summary>Markdown to plain text: no backticks, stars or links.</summary>
    public static string Plain(string md) =>
        Regex.Replace(Regex.Replace(md.Replace("`", "").Replace("**", ""), @"\[([^\]]+)\]\([^)]*\)", "$1"), @"\s+", " ").Trim();
}
