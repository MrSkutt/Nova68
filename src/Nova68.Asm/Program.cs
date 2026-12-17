using Nova68.Assembler;

// nova68-asm – the Nova 68 assembler on the command line. It also compiles Nova 68
// Basic (.bas); with -S it writes the assembler made from it next to the program.
//
//   nova68-asm [-i<dir>] [-d<sym>[=value]] [-f prg|raw] [-o out] source.s
//
// The default is a program (.n68, the TOS PRG layout) next to the source.
// The SDK (nova68.i, hardware.i) is found without -i.
// -f raw writes the bytes as they are, from the address given by org (the ROM).
var options = new AssemblerOptions();
string? source = null, output = null;
var writeAsm = false;
for (var i = 0; i < args.Length; i++)
{
    var a = args[i];
    if (a == "-o" && i + 1 < args.Length) output = args[++i];
    else if (a.StartsWith("-o") && a.Length > 2) output = a[2..];
    else if (a.StartsWith("-i") && a.Length > 2) options.IncludePaths.Add(Path.GetFullPath(a[2..]));
    else if (a == "-i" && i + 1 < args.Length) options.IncludePaths.Add(Path.GetFullPath(args[++i]));
    else if (a.StartsWith("-d") && a.Length > 2)
    {
        var parts = a[2..].Split('=', 2);
        options.Defines[parts[0]] = parts.Length > 1 ? ParseNumber(parts[1]) : 0;
    }
    else if (a == "-f" && i + 1 < args.Length || a.StartsWith("-f") && a.Length > 2)
    {
        var f = a.Length > 2 ? a[2..] : args[++i];
        options.Format = f switch
        {
            "prg" or "p" => OutputFormat.Prg,
            "raw" or "r" or "bin" => OutputFormat.Raw,
            _ => throw new ArgumentException($"Unknown format {f} (prg or raw)"),
        };
    }
    else if (a == "-p") options.Format = OutputFormat.Prg;
    else if (a == "-S") writeAsm = true;
    else if (!a.StartsWith('-') && source is null) source = a;
    else return Usage();
}
if (source is null) return Usage();
// The SDK that comes with the assembler is searched last
options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory, "sdk"));

AssemblyResult result;
if (Path.GetExtension(source).Equals(".bas", StringComparison.OrdinalIgnoreCase))
{
    // Nova 68 Basic: compiled to assembler first (-S also writes that assembler)
    var basic = Nova68.Basic.BasicCompiler.CompileFile(source, options);
    if (writeAsm && basic.Asm.Length > 0) File.WriteAllText(Path.ChangeExtension(source, ".bas.s"), basic.Asm);
    result = basic.Assembly;
}
else result = M68kAssembler.AssembleFile(source, options);
foreach (var e in result.Errors)
    Console.Error.WriteLine(e);
foreach (var w in result.Warnings)
    Console.Error.WriteLine($"{w.File}:{w.Line}: warning: {w.Message}");
if (!result.Success)
{
    Console.Error.WriteLine($"{result.Errors.Count} error{(result.Errors.Count == 1 ? "" : "s")}.");
    return 1;
}

output ??= Path.ChangeExtension(source, options.Format == OutputFormat.Prg ? ".n68" : ".bin");
File.WriteAllBytes(output, result.Output);
Console.WriteLine($"{output}: text {result.TextSize}, data {result.DataSize}, bss {result.BssSize} bytes");
return 0;

static long ParseNumber(string s) =>
    s.StartsWith('$') ? Convert.ToInt64(s[1..], 16) : s.StartsWith("0x") ? Convert.ToInt64(s[2..], 16) : long.Parse(s);

static int Usage()
{
    Console.Error.WriteLine("Usage: nova68-asm [-i<dir>] [-d<sym>[=value]] [-f prg|raw] [-S] [-o out] source.s|source.bas");
    return 2;
}
