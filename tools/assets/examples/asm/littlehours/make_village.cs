#:property PublishAot=false
#:property AllowUnsafeBlocks=true
#:include ../../../shared/solids.cs
#:include village.cs
#:include seasons.cs
#:include baker.cs
#:include people.cs
// Makes the graphics of Little Hours:  dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs [preview folder] [quick] [winter] [spring] [summer] [autumn] [people]
//
// The village is modelled as solids (distance functions) and seen by rays. What is written is not a picture but what the
// program makes one of, by the clock: for each pixel its colour, how much of the sky it sees, how much of the sun at
// sixteen times from its rising to its setting, which lamps and windows light it, and how far away it is.
System.Globalization.CultureInfo.DefaultThreadCurrentCulture = System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
string Here([System.Runtime.CompilerServices.CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/littlehours")); Directory.CreateDirectory(output);
string[] words = ["quick", "winter", "spring", "summer", "autumn", "people"]; var preview = args.FirstOrDefault(q => !words.Contains(q)); var quick = args.Contains("quick");

bool Wants(string what) => args.Contains(what) || !words[1..].Any(q => args.Contains(q)); if (preview is not null) Directory.CreateDirectory(preview);
foreach (var season in Enum.GetValues<Season>()) if (Wants(season.ToString().ToLowerInvariant())) { Year.Now = season; Year.When = 1; var baker = new Baker(new Village()); baker.See(quick); if (preview is not null) baker.Preview(preview); if (!quick) baker.Write(output); }
if (Wants("people")) foreach (var season in Enum.GetValues<Season>()) { Year.Now = season; People.Write(output, preview); }
