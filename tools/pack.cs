#:project ../src/Nova68.Assembler/Nova68.Assembler.csproj
// Packs a program, as Atomik and Pack-Ice did on the Atari ST: a 68k unpacker in front of it squeezed.
//   dotnet run tools/pack.cs HD/examples/asm/neondrive/neondrive.n68 [packed.n68]
// Without a second name it is written beside the first, as name-packed.n68. One that would not get smaller
// is not written (unless --force is given). It is packed both ways and the smaller kept (up to 1 MB), unless
// --fast (the bytes' way only: the quickest to unpack) or --tight (the bits' way) is given.
using Nova68.Assembler;

var force = args.Contains("--force");
var mode = args.Contains("--fast") ? PackMode.Fast : args.Contains("--tight") ? PackMode.Tight : PackMode.Best;
var names = args.Where(a => !a.StartsWith("--")).ToArray();
if (names.Length is < 1 or > 2 || !File.Exists(names[0]))
{
    Console.Error.WriteLine("dotnet run tools/pack.cs program.n68 [packed.n68] [--force] [--fast | --tight]");
    return 1;
}
var program = File.ReadAllBytes(names[0]);
byte[] packed;
try { packed = ProgramPacker.Pack(program, mode); }
catch (InvalidDataException e) { Console.Error.WriteLine($"{names[0]}: {e.Message}"); return 1; }
var to = names.Length > 1 ? names[1] : Path.Combine(Path.GetDirectoryName(Path.GetFullPath(names[0]))!, Path.GetFileNameWithoutExtension(names[0]) + "-packed.n68");
Console.WriteLine($"{Path.GetFileName(names[0])}: {program.Length:N0} bytes, packed {packed.Length:N0} ({100.0 * packed.Length / program.Length:0} %)");
if (packed.Length >= program.Length && !force)
{
    Console.WriteLine("Not smaller: not written (--force writes it anyway)");
    return 0;
}
File.WriteAllBytes(to, packed);
Console.WriteLine($"Written: {to}");
return 0;
