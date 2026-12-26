#:project ../../../src/Nova68.Core/Nova68.Core.csproj
// Writes HD/system/fonts/blocky.n68f: the ROM's 8 × 8 console font (font8x8, public domain) made proportional, each
// letter as wide as it is drawn and a pixel between them, for NovaOS's text (the look Phosphor names it):
//   dotnet run tools/assets/system/make_blocky.cs
using Nova68.Core;

var eight = BitmapFont.System8x8();
var font = new BitmapFont(8, 32, 224, 0, 1);
for (var code = 32; code < 256; code++)
{
    var from = eight.Letters[code - eight.First];
    var to = font.Letters[code - 32];
    int left = 8, right = -1;
    for (var y = 0; y < 8; y++)
        for (var x = 0; x < 8; x++)
            if (from[x, y]) { left = Math.Min(left, x); right = Math.Max(right, x); }
    if (right < 0) { to.Width = code is 32 or 0xA0 ? 4 : 0; continue; }          // (a space; the rest are not letters)
    to.Width = right - left + 1;
    for (var y = 0; y < 8; y++) to.Rows[y] = (ushort)(from.Rows[y] << left);
}
var root = AppContext.GetData("EntryPointFileDirectoryPath") as string ?? Directory.GetCurrentDirectory();
var path = Path.GetFullPath(Path.Combine(root, "../../../HD/system/fonts/blocky.n68f"));
File.WriteAllBytes(path, font.Write());
Console.WriteLine($"{path}: {font.Letters.Count(l => l.Width > 0)} letters, \"Hello\" {font.Width("Hello")} pixels wide (NovaOS's {BitmapFont.NovaOS().Width("Hello")})");
