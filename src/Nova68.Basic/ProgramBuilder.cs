using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Basic;

/// <summary>
/// Builds a source, Basic (.bas) or assembler (.s), into a program (.n68): what the host interface's
/// BUILD asks for (<see cref="HostInterface.Builder"/>), so that NovaOS runs a Basic program with a
/// double-click. The errors are told by their lines, not the computer's paths.
/// </summary>
public static class ProgramBuilder
{
    public static BuildFailure? Build(string source, string program, IEnumerable<string> includePaths)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.AddRange(includePaths);
        var result = Path.GetExtension(source).Equals(".bas", StringComparison.OrdinalIgnoreCase)
            ? BasicCompiler.CompileFile(source, options).Assembly
            : M68kAssembler.AssembleFile(source, options);
        if (result.Success)
        {
            File.WriteAllBytes(program, result.Output);
            return null;
        }
        var full = Path.GetFullPath(source);
        bool InSource(Diagnostic e) => string.IsNullOrEmpty(e.File) || string.Equals(Path.GetFullPath(e.File), full, StringComparison.Ordinal);
        string Where(Diagnostic e) =>
            e.Line <= 0 ? "" : InSource(e) ? $"Line {e.Line}: " : $"{Path.GetFileName(e.File)}, line {e.Line}: ";
        var first = result.Errors.FirstOrDefault();
        var line = first is not null && first.Line > 0 && InSource(first) ? first.Line : 0;
        var text = string.Join("\n", result.Errors.Take(4).Select(e => Where(e) + e.Message));
        return new BuildFailure(line, text.Length > 0 ? text : "It could not be built.");
    }
}
