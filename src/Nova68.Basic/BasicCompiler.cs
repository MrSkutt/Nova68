using Nova68.Assembler;

namespace Nova68.Basic;

/// <summary>The result of compiling a Basic program: the program, and the assembler made on the way.</summary>
public sealed record BasicResult(AssemblyResult Assembly, string Asm)
{
    public bool Success => Assembly.Success;
    public IReadOnlyList<Diagnostic> Errors => Assembly.Errors;

    /// <summary>The program's variables and arrays, for the debugger to show.</summary>
    public IReadOnlyList<BasicVariable> Variables { get; init; } = [];
}

/// <summary>A variable or an array of a Basic program: its name as the program first spells it, where it is
/// (<paramref name="Address"/> from the program's start: its value, or for an array, or a text, where it is),
/// its type, and an array's dimensions (0: a plain variable).</summary>
/// <remarks>In memory: a whole number is a long, a decimal number a double (8 bytes), a text a pointer
/// to [owner.l][bytes.l][UTF-8] or 0 for "", an array a pointer to [dimensions.l][element size.l]
/// [count per dimension.l …][elements, the last index counting fastest] or 0 before DIM.</remarks>
public sealed record BasicVariable(string Name, uint Address, BType Type, int Dims);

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
        List<(string Name, string Label, BType Type, int Dims)> found = [];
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
                found = gen.Variables.ToList();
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
        var spelled = Spellings(source);
        var variables = result.Success
            ? found.Where(v => result.Symbols.ContainsKey(v.Label))
                .Select(v => new BasicVariable(spelled.GetValueOrDefault(v.Name, v.Name), (uint)result.Symbols[v.Label], v.Type, v.Dims))
                .OrderBy(v => v.Name, StringComparer.OrdinalIgnoreCase).ToList()
            : [];
        return new BasicResult(mapped, asm) { Variables = variables };
    }

    /// <summary>Each name in capitals → as the program first spells it (Score% for SCORE%), outside texts and comments.</summary>
    private static Dictionary<string, string> Spellings(string source)
    {
        var names = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var raw in source.Split('\n'))
        {
            var line = System.Text.RegularExpressions.Regex.Replace(raw, "\"[^\"]*(\"|$)", " ");
            var comment = System.Text.RegularExpressions.Regex.Match(line, "(^|\\s)(;|')|^\\s*REM\\b", System.Text.RegularExpressions.RegexOptions.IgnoreCase);
            if (comment.Success) line = line[..comment.Index];
            foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(line, "[A-Za-z_][A-Za-z0-9_]*[%$#]?"))
                names.TryAdd(m.Value.ToUpperInvariant(), m.Value);
        }
        return names;
    }

    private static BasicResult Failed(IEnumerable<Diagnostic> errors, string asm) =>
        new(new AssemblyResult { Errors = errors.ToList() }, asm);
}
