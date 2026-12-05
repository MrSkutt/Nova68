using Nova68.Assembler;

namespace Nova68.Basic;

/// <summary>The result of compiling a Basic program: the program, and the assembler made on the way.</summary>
public sealed record BasicResult(AssemblyResult Assembly, string Asm)
{
    public bool Success => Assembly.Success;
    public IReadOnlyList<Diagnostic> Errors => Assembly.Errors;
}

/// <summary>
/// Nova 68 Basic: compiles a program in the dialect of AMOS Like Basic to 68k code.
/// The code goes through the built-in assembler with the runtime library
/// (sdk/basic/runtime.s), and every instruction is tied to its Basic line, so errors,
/// breakpoints and steps in the debugger refer to the Basic source.
/// </summary>
public static class BasicCompiler
{
    public static BasicResult CompileFile(string path, AssemblerOptions? options = null)
    {
        path = Path.GetFullPath(path);
        return CompileText(File.ReadAllText(path), path, options);
    }

    public static BasicResult CompileText(string source, string path, AssemblerOptions? options = null)
    {
        path = Path.GetFullPath(path);
        options ??= new AssemblerOptions();
        options.Format = OutputFormat.Prg;

        string asm = "";
        List<int> lineMap = [];
        Dictionary<string, byte[]> files = [];
        // Numbers in the generated assembler must not follow the computer's language (e.g. "−7")
        var culture = System.Globalization.CultureInfo.CurrentCulture;
        string asmPath = path + ".s";   // next to the program, so include and incbin find their files there
        AssemblyResult result = new();
        // A program whose code is longer than a 16-bit branch reaches is made again with 32-bit branches
        foreach (var longBranches in new[] { false, true })
        {
            System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
            try
            {
                var program = Parser.Parse(source);
                var gen = new CodeGen(program, Path.GetDirectoryName(path)!) { Options = options, LongBranches = longBranches };
                (asm, lineMap) = gen.Generate();
                files = gen.Files;
                if (gen.Errors.Count > 0)
                    return Failed(gen.Errors.OrderBy(e => e.Line).Select(e => new Diagnostic(path, e.Line, e.Message)), "");
            }
            catch (BasicError e)
            {
                return Failed([new Diagnostic(path, e.Line, e.Message)], "");
            }
            finally
            {
                System.Globalization.CultureInfo.CurrentCulture = culture;
            }

            // The pictures are made in memory; incbin finds them before the disk
            var read = options.ReadFile;
            var made = files;
            options.ReadFile = p => made.TryGetValue(p, out var b) ? b : read is not null ? read(p) : File.Exists(p) ? File.ReadAllBytes(p) : null;
            try
            {
                result = M68kAssembler.AssembleText(asm, asmPath, options);
            }
            finally
            {
                options.ReadFile = read;
            }
            if (!result.Errors.Any(e => e.File == asmPath && e.Message.StartsWith("Branch or PC-relative distance", StringComparison.Ordinal)))
                break;
        }

        int BasicLine(int asmLine) => asmLine >= 1 && asmLine <= lineMap.Count ? lineMap[asmLine - 1] : 0;
        var lines = new List<LineAddress>();
        foreach (var l in result.Lines)
        {
            if (l.File != asmPath) lines.Add(l); // the runtime library and included files
            else if (BasicLine(l.Line) is var b and > 0) lines.Add(new LineAddress(l.Address, path, b));
        }
        var errors = result.Errors.Select(e => e.File == asmPath
            ? new Diagnostic(path, BasicLine(e.Line), $"{e.Message} (in the code made for this line)")
            : e).ToList();

        var mapped = new AssemblyResult
        {
            Output = result.Output, Errors = errors, Symbols = result.Symbols, Labels = result.Labels, Lines = lines,
            TextSize = result.TextSize, DataSize = result.DataSize, BssSize = result.BssSize,
        };
        return new BasicResult(mapped, asm);
    }

    private static BasicResult Failed(IEnumerable<Diagnostic> errors, string asm) =>
        new(new AssemblyResult { Errors = errors.ToList() }, asm);
}
