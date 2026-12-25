#:property PublishAot=false
#:property AllowUnsafeBlocks=true
#:property JsonSerializerIsReflectionEnabledByDefault=true
#:include ../../../shared/solids.cs
#:include village.cs
#:include seasons.cs
#:include baker.cs
#:include people.cs
#:include fine.cs
#:include closely.cs
// Makes the graphics of Little Hours:  dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs [preview folder] [quick] [winter] [spring] [summer] [autumn] [people]
//
// The village is modelled as solids (distance functions) and seen by rays. What is written is not a picture but what the
// program makes one of, by the clock: for each pixel its colour, how much of the sky it sees, how much of the sun at
// sixteen times from its rising to its setting, which lamps and windows light it, and how far away it is.
System.Globalization.CultureInfo.DefaultThreadCurrentCulture = System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;
string Here([System.Runtime.CompilerServices.CallerFilePath] string p = "") => Path.GetDirectoryName(p)!;
var output = Path.GetFullPath(Path.Combine(Here(), "../../../../../HD/examples/asm/littlehours")); Directory.CreateDirectory(output);
string[] words = ["quick", "winter", "spring", "summer", "autumn", "people", "fine", "spring-bare", "autumn-bare"]; var preview = args.FirstOrDefault(q => !words.Contains(q) && !q.Contains('=')); var quick = args.Contains("quick");

bool Wants(string what) => args.Contains(what) || !words[1..].Any(q => args.Contains(q)); if (preview is not null) Directory.CreateDirectory(preview);
if (args.Contains("fine"))
{
    // the seasons that are named, seen closely, for the Mac:  fine winter spring-bare spring summer autumn autumn-bare [scale=5] [only=x,y,w,h] [preview folder]
    double Number(string what, double otherwise) => args.FirstOrDefault(q => q.StartsWith(what + "=")) is { } v ? double.Parse(v[(what.Length + 1)..]) : otherwise; (int, int, int, int)? part = args.FirstOrDefault(q => q.StartsWith("only=")) is { } o ? o[5..].Split(',').Select(int.Parse).ToArray() is [var x, var y, var w, var h] ? (x, y, w, h) : null : null;
    Village.Fine = true; foreach (var season in Enum.GetValues<Season>()) foreach (var bare in new[] { true, false }) { Year.Now = season; Village.Leafless = bare; if (args.Contains(Village.Called)) { Year.When = 1; new Baker(new Village()).Fine(Path.GetFullPath(Path.Combine(Here(), "../../../../../mac/littlehours/build")), Number("scale", 5), preview, part); } }
    return;
}
foreach (var season in Enum.GetValues<Season>()) if (Wants(season.ToString().ToLowerInvariant())) { Year.Now = season; Year.When = 1; var baker = new Baker(new Village()); baker.See(quick); if (preview is not null) baker.Preview(preview); if (!quick) baker.Write(output); }
if (Wants("people")) foreach (var season in Enum.GetValues<Season>()) { Year.Now = season; People.Write(output, preview); }
