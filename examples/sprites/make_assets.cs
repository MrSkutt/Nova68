// Genererar grafiken till sprites-demot: dotnet run make_assets.cs
// Allt är procedurellt: berg, kullar, stjärnor och sken. Skriver binärfiler i
// assets/ (big endian) och assets.s, som tar in dem med incbin.
using System.Text;

const int Tile = 16, MapW = 64, MapH = 23, Width = MapW * Tile, Height = MapH * Tile;
var rnd = new Random(68);
var sb = new StringBuilder();
sb.AppendLine("; Grafik till sprites-demot. Genererad av make_assets.cs, ändra inte för hand.");
Directory.CreateDirectory("assets");
void Bin(string label, byte[] data, string comment)
{
    File.WriteAllBytes($"assets/{label}.bin", data);
    sb.AppendLine();
    sb.AppendLine($"; {comment}");
    sb.AppendLine($"{label}:");
    sb.AppendLine($"        incbin  \"assets/{label}.bin\"");
    sb.AppendLine("        even");
}
byte[] Words(IEnumerable<int> values) => values.SelectMany(v => new[] { (byte)(v >> 8), (byte)v }).ToArray();

// --- Palett 64–127 ($AARRGGBB) ---
var palette = new uint[64];
uint Argb(int a, int r, int g, int b) => (uint)(a << 24 | r << 16 | g << 8 | b);
for (var i = 0; i < 8; i++)                 // 64–71 avlägsna berg, mörkt lila till blått
    palette[i] = Argb(255, 40 + i * 6, 30 + i * 5, 70 + i * 8);
for (var i = 0; i < 4; i++)                 // 80–83 jord, 84–85 gräs
    palette[16 + i] = Argb(255, 70 + i * 12, 48 + i * 8, 30 + i * 5);
palette[20] = Argb(255, 70, 170, 60);
palette[21] = Argb(255, 120, 210, 90);
for (var i = 0; i < 8; i++)                 // 96–103 guld, 104 kontur
    palette[32 + i] = Argb(255, 150 + i * 15, 100 + i * 18, 20 + i * 12);
palette[40] = Argb(255, 90, 50, 10);
for (var i = 0; i < 16; i++)                // 112–127 sken: vitt-cyan med stigande alfa
    palette[48 + i] = Argb(8 + i * 10, 180 + i * 4, 230, 255);

Bin("palette", palette.SelectMany(c => new[] { (byte)(c >> 24), (byte)(c >> 16), (byte)(c >> 8), (byte)c }).ToArray(),
    "Palett 64–127, $AARRGGBB");

// --- Tile-lager: pixlar → unika tiles + karta ---
void Layer(string name, Func<int, int, byte> pixel)
{
    var tiles = new List<byte[]> { new byte[Tile * Tile] }; // tile 0: tom
    var index = new Dictionary<string, int> { [Convert.ToBase64String(tiles[0])] = 0 };
    var map = new ushort[MapW * MapH];
    for (var ty = 0; ty < MapH; ty++)
    for (var tx = 0; tx < MapW; tx++)
    {
        var t = new byte[Tile * Tile];
        for (var y = 0; y < Tile; y++)
        for (var x = 0; x < Tile; x++)
            t[y * Tile + x] = pixel(tx * Tile + x, ty * Tile + y);
        var key = Convert.ToBase64String(t);
        if (!index.TryGetValue(key, out var n)) { n = tiles.Count; tiles.Add(t); index[key] = n; }
        map[ty * MapW + tx] = (ushort)n;
    }
    Bin($"{name}_map", Words(map.Select(v => (int)v)), $"{name}: karta {MapW} × {MapH}, ett word per tile");
    Bin($"{name}_tiles", tiles.SelectMany(t => t).ToArray(), $"{name}: {tiles.Count} tiles à 16 × 16");
}

double Wave(int x, double f, double phase) => Math.Sin(2 * Math.PI * x / Width * f + phase);

// Bakre lagret: stjärnor och avlägsna berg
var stars = new HashSet<(int, int)>();
for (var i = 0; i < 260; i++) stars.Add((rnd.Next(Width), rnd.Next(Height - 120)));
Layer("far", (x, y) =>
{
    var top = Height - (150 + 45 * Wave(x, 3, 0) + 22 * Wave(x, 7, 1) + 8 * Wave(x, 19, 2));
    if (y >= top) return (byte)(64 + Math.Min(7, (int)((y - top) / 18)));
    return stars.Contains((x, y)) ? (byte)(x % 3 == 0 ? 14 : 15) : (byte)0;
});

// Främre lagret: kullar med gräs och rutig jord
Layer("near", (x, y) =>
{
    var top = Height - (75 + 28 * Wave(x, 2, 0.5) + 12 * Wave(x, 9, 0) + 4 * Wave(x, 23, 1));
    if (y < top) return 0;
    if (y < top + 3) return 85;
    if (y < top + 6) return 84;
    return (byte)(80 + (((x >> 3) + (y >> 3)) & 1) + ((y - (int)top) > 40 ? 0 : 2));
});

// --- Sprites ---
// Guldstjärna 32 × 32: fem uddar, ljusare mot mitten, mörk kontur
var gem = new byte[32 * 32];
for (var y = 0; y < 32; y++)
for (var x = 0; x < 32; x++)
{
    double dx = x + 0.5 - 16, dy = y + 0.5 - 16;
    var r = Math.Sqrt(dx * dx + dy * dy);
    var a = Math.Atan2(dy, dx) + Math.PI / 2;
    var edge = 8 + 7 * Math.Pow(Math.Abs(Math.Cos(a * 5 / 2)), 3);
    if (r < edge - 1.2) gem[y * 32 + x] = (byte)(96 + Math.Clamp((int)(8 * (1 - r / edge) + (dx < 0 && dy < 0 ? 1 : 0)), 0, 7));
    else if (r < edge) gem[y * 32 + x] = 104;
}
// Sken 64 × 64: mjuk rund gloria
var glow = new byte[64 * 64];
for (var y = 0; y < 64; y++)
for (var x = 0; x < 64; x++)
{
    double dx = x + 0.5 - 32, dy = y + 0.5 - 32;
    var k = 1 - Math.Sqrt(dx * dx + dy * dy) / 32;
    if (k > 0.03) glow[y * 64 + x] = (byte)(112 + Math.Clamp((int)(k * k * 16), 0, 15));
}
Bin("gem", gem, "Guldstjärna 32 × 32");
Bin("glow", glow, "Sken 64 × 64");
Bin("sine", Words(Enumerable.Range(0, 256).Select(k => (int)Math.Round(32767 * Math.Sin(2 * Math.PI * k / 256)))),
    "Sinus: 256 steg per varv, ±32767");

File.WriteAllText("assets.s", sb.ToString());
Console.WriteLine($"assets.s: {sb.Length:N0} tecken");
