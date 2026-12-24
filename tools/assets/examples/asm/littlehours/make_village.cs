#:property PublishAot=false
#:property AllowUnsafeBlocks=true
#:include ../../../shared/solids.cs
#:include village.cs
#:include baker.cs
#:include people.cs
// Makes the graphics of Little Hours:  dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs [preview folder]
//
// The village is modelled as solids (distance functions) and seen by rays. What is written is not a picture but what the
// program makes one of, by the clock: for each pixel its colour, how much of the sky it sees, how much of the sun at
// sixteen times from its rising to its setting, which lamps and windows light it, and how far away it is.
System.Globalization.CultureInfo.DefaultThreadCurrentCulture = System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
string Here([System.Runtime.CompilerServices.CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/littlehours")); Directory.CreateDirectory(output);
var preview = args.Length > 0 ? args[0] : null; var quick = args.Contains("quick");

var village = new Village(); var baker = new Baker(village); baker.See(quick);
if (preview is not null) { Directory.CreateDirectory(preview); baker.Preview(preview); }
if (!quick) baker.Write(output);
People.Write(output, preview);
