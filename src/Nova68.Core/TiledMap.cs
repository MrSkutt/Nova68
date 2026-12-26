using System.IO.Compression;
using System.Text.Json;
using System.Xml.Linq;

namespace Nova68.Core;

/// <summary>
/// A map from Tiled (mapeditor.org): <c>.tmx</c> (XML) or <c>.tmj</c> (JSON), its tilesets in it or in <c>.tsx</c>
/// and <c>.tsj</c> files beside. Its tile layers (those in groups too), its objects and its tilesets are read;
/// picture layers are not. The cells come as Tiled keeps them, global tile ids with the flip bits;
/// <see cref="Cells"/> gives a layer's cells as the tile numbers of its one tileset, −1 for an empty cell,
/// as Nova 68's tile layers take them. An infinite map's chunks make one map, as big as they reach.
/// Only orthogonal maps: Nova 68's tile layers are square grids.
/// </summary>
public sealed class TiledMap
{
    public int Width { get; private set; }
    public int Height { get; private set; }
    public int TileWidth { get; private set; }
    public int TileHeight { get; private set; }
    public List<Layer> Layers { get; } = [];
    public List<Tileset> Tilesets { get; } = [];

    /// <summary>The objects of its object layers, in pixels from the map's top left corner (a tile object's Y is its top, not its foot as in Tiled).</summary>
    public List<Thing> Things { get; } = [];

    /// <summary>An object: its layer's name, its own name and its type (Tiled 1.9's class), where it is and how big.</summary>
    public sealed record Thing(string Layer, string Name, string Type, double X, double Y, double Width, double Height);

    /// <summary>The objects with that name or type, or in a layer of that name (case ignored).</summary>
    public List<Thing> ThingsCalled(string name) =>
        [.. Things.Where(t => string.Equals(t.Name, name, StringComparison.OrdinalIgnoreCase) || string.Equals(t.Type, name, StringComparison.OrdinalIgnoreCase)
            || string.Equals(t.Layer, name, StringComparison.OrdinalIgnoreCase))];

    /// <summary>A tile layer: its cells (Width × Height), global tile ids with Tiled's flip bits.</summary>
    public sealed record Layer(string Name, uint[] Gids, bool Visible);

    /// <summary>A tileset: its tiles cut from <see cref="Image"/> (a full path, or null for a collection of pictures).</summary>
    public sealed record Tileset(int FirstGid, string Name, int TileWidth, int TileHeight, int Columns, int TileCount,
        int Margin, int Spacing, string? Image, uint? Transparent);

    /// <summary>A layer's cells as tile numbers of its tileset (−1 empty), and how many of them were flipped or turned.</summary>
    /// <param name="Cells">Each cell's tile (from 0 in its tileset; −1 none), with <see cref="CellFlipX"/> and <see cref="CellFlipY"/>
    /// when it is turned over, as the video chip's map entries have it.</param>
    /// <param name="Flipped">The cells turned over.</param>
    /// <param name="Turned">Those of them also turned a quarter (Tiled's diagonal flip), which the video chip cannot: they are
    /// turned over only.</param>
    public sealed record LayerCells(int[] Cells, Tileset? Tileset, int Flipped, int Turned = 0);

    /// <summary>A cell's tile turned over left to right, and top to bottom (the video chip's MAP_FLIPX, MAP_FLIPY).</summary>
    public const int CellFlipX = 0x1000, CellFlipY = 0x2000;

    /// <summary>The bits of a global tile id that flip or turn the tile.</summary>
    public const uint FlipBits = 0xF0000000;

    public static bool IsTiled(string path) =>
        Path.GetExtension(path).ToLowerInvariant() is ".tmx" or ".tmj";

    /// <summary>The layer with that name (case ignored), or the first one when the name is null.</summary>
    public Layer? Find(string? name) =>
        name is null ? Layers.FirstOrDefault() : Layers.FirstOrDefault(l => string.Equals(l.Name, name, StringComparison.OrdinalIgnoreCase));

    /// <summary>The tileset a global tile id (flip bits taken away) belongs to.</summary>
    public Tileset? TilesetOf(uint gid)
    {
        gid &= ~FlipBits;
        Tileset? found = null;
        foreach (var t in Tilesets)
            if (t.FirstGid <= gid && (found is null || t.FirstGid > found.FirstGid)) found = t;
        return found;
    }

    /// <summary>
    /// The layer's cells as tile numbers of the one tileset they are from (−1 for an empty cell). A layer with tiles
    /// of two tilesets cannot be one Nova 68 layer: <see cref="InvalidDataException"/> names them.
    /// </summary>
    public LayerCells Cells(Layer layer)
    {
        var cells = new int[layer.Gids.Length];
        Tileset? used = null;
        var flipped = 0;
        var turned = 0;
        for (var i = 0; i < cells.Length; i++)
        {
            var raw = layer.Gids[i];
            var gid = raw & ~FlipBits;
            if (gid == 0) { cells[i] = -1; continue; }
            if ((raw & FlipBits) != 0) flipped++;
            if ((raw & 0x2000_0000) != 0) turned++;
            var t = TilesetOf(gid) ?? throw new InvalidDataException($"the layer {layer.Name} has a tile ({gid}) of no tileset");
            if (used is not null && used != t)
                throw new InvalidDataException($"the layer {layer.Name} has tiles of two tilesets, {used.Name} and {t.Name}: a Nova 68 layer has one (put the tiles in one picture, or in two layers)");
            used = t;
            if (gid - t.FirstGid >= 0x1000)
                throw new InvalidDataException($"the layer {layer.Name} has tile {gid - t.FirstGid} of {t.Name}: a Nova 68 layer has 4096 at most");
            cells[i] = (int)(gid - t.FirstGid) | ((raw & 0x8000_0000) != 0 ? CellFlipX : 0) | ((raw & 0x4000_0000) != 0 ? CellFlipY : 0);
        }
        return new LayerCells(cells, used, flipped, turned);
    }

    public static TiledMap Read(string path)
    {
        var text = File.ReadAllText(path);
        var map = new TiledMap();
        var folder = Path.GetDirectoryName(Path.GetFullPath(path))!;
        var chunked = new List<(string Name, bool Visible, List<Chunk> Chunks)>();
        if (text.TrimStart().StartsWith('<')) map.ReadXml(XDocument.Parse(text).Root!, folder, chunked);
        else
        {
            using var doc = JsonDocument.Parse(text);
            map.ReadJson(doc.RootElement, folder, chunked);
        }
        if (chunked.Count > 0)
        {
            // An infinite map: one map as big as its chunks reach
            var all = chunked.SelectMany(c => c.Chunks).ToList();
            if (all.Count == 0) throw new InvalidDataException("the map is empty");
            int x0 = all.Min(c => c.X), y0 = all.Min(c => c.Y), x1 = all.Max(c => c.X + c.W), y1 = all.Max(c => c.Y + c.H);
            (map.Width, map.Height) = (x1 - x0, y1 - y0);
            for (var i = 0; i < map.Things.Count; i++)
                map.Things[i] = map.Things[i] with { X = map.Things[i].X - x0 * map.TileWidth, Y = map.Things[i].Y - y0 * map.TileHeight };
            foreach (var (name, visible, chunks) in chunked)
            {
                var gids = new uint[map.Width * map.Height];
                foreach (var c in chunks)
                    for (var y = 0; y < c.H; y++)
                        for (var x = 0; x < c.W; x++)
                            gids[(c.Y - y0 + y) * map.Width + c.X - x0 + x] = c.Gids[y * c.W + x];
                map.Layers.Add(new Layer(name, gids, visible));
            }
        }
        if (map.Width <= 0 || map.Height <= 0) throw new InvalidDataException("the map has no size");
        foreach (var l in map.Layers)
            if (l.Gids.Length < map.Width * map.Height)
                throw new InvalidDataException($"the layer {l.Name} has {l.Gids.Length} cells, not {map.Width * map.Height}");
        return map;
    }

    private sealed record Chunk(int X, int Y, int W, int H, uint[] Gids);

    private static void Orthogonal(string? orientation)
    {
        if (orientation is not null and not "orthogonal")
            throw new InvalidDataException($"it is an {orientation} map: Nova 68's tile layers are square grids, so only orthogonal maps");
    }

    // ── .tmx ─────────────────────────────────────────────────────────

    private static int Int(XElement e, string name, int otherwise = 0) =>
        int.TryParse((string?)e.Attribute(name), out var v) ? v : otherwise;

    private void ReadXml(XElement root, string folder, List<(string, bool, List<Chunk>)> chunked)
    {
        if (root.Name.LocalName != "map") throw new InvalidDataException("it is not a Tiled map");
        Orthogonal((string?)root.Attribute("orientation"));
        (Width, Height, TileWidth, TileHeight) = (Int(root, "width"), Int(root, "height"), Int(root, "tilewidth"), Int(root, "tileheight"));
        var infinite = Int(root, "infinite") == 1;
        foreach (var ts in root.Elements("tileset"))
        {
            var first = Int(ts, "firstgid", 1);
            Tilesets.Add((string?)ts.Attribute("source") is { } source ? ExternalTileset(first, Path.Combine(folder, source)) : XmlTileset(first, ts, folder));
        }
        XmlLayers(root, infinite, chunked);
    }

    private void XmlLayers(XElement parent, bool infinite, List<(string, bool, List<Chunk>)> chunked)
    {
        foreach (var e in parent.Elements())
        {
            if (e.Name.LocalName == "group") { XmlLayers(e, infinite, chunked); continue; }
            if (e.Name.LocalName == "objectgroup")
            {
                var group = (string?)e.Attribute("name") ?? "";
                foreach (var o in e.Elements("object"))
                {
                    double D(string a) => double.TryParse((string?)o.Attribute(a), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out var v) ? v : 0;
                    var h = D("height");
                    var tile = o.Attribute("gid") is not null;
                    Things.Add(new Thing(group, (string?)o.Attribute("name") ?? "", (string?)o.Attribute("type") ?? (string?)o.Attribute("class") ?? "",
                        D("x"), tile ? D("y") - h : D("y"), D("width"), h));
                }
                continue;
            }
            if (e.Name.LocalName != "layer") continue;
            var name = (string?)e.Attribute("name") ?? "";
            var visible = (string?)e.Attribute("visible") != "0";
            var data = e.Element("data") ?? throw new InvalidDataException($"the layer {name} has no cells");
            string? encoding = (string?)data.Attribute("encoding"), compression = (string?)data.Attribute("compression");
            if (infinite)
                chunked.Add((name, visible, data.Elements("chunk").Select(c =>
                    new Chunk(Int(c, "x"), Int(c, "y"), Int(c, "width"), Int(c, "height"), XmlCells(c, encoding, compression))).ToList()));
            else
                Layers.Add(new Layer(name, XmlCells(data, encoding, compression), visible));
        }
    }

    private static uint[] XmlCells(XElement data, string? encoding, string? compression) => encoding switch
    {
        null => data.Elements("tile").Select(t => uint.TryParse((string?)t.Attribute("gid"), out var g) ? g : 0).ToArray(),
        "csv" => Csv(data.Value),
        "base64" => Base64(data.Value, compression),
        _ => throw new InvalidDataException($"the cells are in {encoding}, which Nova 68 does not read"),
    };

    private static uint[] Csv(string text) =>
        text.Split([',', '\n', '\r', ' ', '\t'], StringSplitOptions.RemoveEmptyEntries).Select(s => uint.Parse(s.Trim())).ToArray();

    private static uint[] Base64(string text, string? compression)
    {
        var bytes = Convert.FromBase64String(text.Trim());
        if (compression is "zlib" or "gzip")
        {
            using var input = new MemoryStream(bytes);
            using Stream z = compression == "zlib" ? new ZLibStream(input, CompressionMode.Decompress) : new GZipStream(input, CompressionMode.Decompress);
            using var output = new MemoryStream();
            z.CopyTo(output);
            bytes = output.ToArray();
        }
        else if (compression is { Length: > 0 })
            throw new InvalidDataException($"the cells are compressed with {compression}: choose CSV, or Base64 with zlib or gzip, in the map's properties in Tiled");
        var gids = new uint[bytes.Length / 4];
        for (var i = 0; i < gids.Length; i++) gids[i] = BitConverter.ToUInt32(bytes, i * 4);
        return gids;
    }

    private static Tileset XmlTileset(int first, XElement ts, string folder)
    {
        var image = ts.Element("image");
        int tw = Int(ts, "tilewidth"), th = Int(ts, "tileheight"), margin = Int(ts, "margin"), spacing = Int(ts, "spacing");
        string? file = image is null ? null : Path.GetFullPath(Path.Combine(folder, (string?)image.Attribute("source") ?? ""));
        var columns = Int(ts, "columns");
        if (columns <= 0 && image is not null && tw > 0) columns = (Int(image, "width") - 2 * margin + spacing) / (tw + spacing);
        return new Tileset(first, (string?)ts.Attribute("name") ?? "", tw, th, columns, Int(ts, "tilecount"), margin, spacing, file,
            Colour((string?)image?.Attribute("trans")));
    }

    private static uint? Colour(string? hex)
    {
        hex = hex?.TrimStart('#');
        if (hex is null || hex.Length < 6) return null;
        return Convert.ToUInt32(hex[^6..], 16);
    }

    private static Tileset ExternalTileset(int first, string path)
    {
        var text = File.ReadAllText(path);
        var folder = Path.GetDirectoryName(Path.GetFullPath(path))!;
        if (text.TrimStart().StartsWith('<')) return XmlTileset(first, XDocument.Parse(text).Root!, folder);
        using var doc = JsonDocument.Parse(text);
        return JsonTileset(first, doc.RootElement, folder);
    }

    // ── .tmj ─────────────────────────────────────────────────────────

    private static int Int(JsonElement e, string name, int otherwise = 0) =>
        e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.Number ? v.GetInt32() : otherwise;

    private static string? Str(JsonElement e, string name) =>
        e.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;

    private void ReadJson(JsonElement root, string folder, List<(string, bool, List<Chunk>)> chunked)
    {
        if (!root.TryGetProperty("layers", out var layers)) throw new InvalidDataException("it is not a Tiled map");
        Orthogonal(Str(root, "orientation"));
        (Width, Height, TileWidth, TileHeight) = (Int(root, "width"), Int(root, "height"), Int(root, "tilewidth"), Int(root, "tileheight"));
        var infinite = root.TryGetProperty("infinite", out var inf) && inf.ValueKind == JsonValueKind.True;
        if (root.TryGetProperty("tilesets", out var sets))
            foreach (var ts in sets.EnumerateArray())
            {
                var first = Int(ts, "firstgid", 1);
                Tilesets.Add(Str(ts, "source") is { } source ? ExternalTileset(first, Path.Combine(folder, source)) : JsonTileset(first, ts, folder));
            }
        JsonLayers(layers, infinite, chunked);
    }

    private void JsonLayers(JsonElement layers, bool infinite, List<(string, bool, List<Chunk>)> chunked)
    {
        foreach (var e in layers.EnumerateArray())
        {
            var type = Str(e, "type");
            if (type == "group" && e.TryGetProperty("layers", out var inner)) { JsonLayers(inner, infinite, chunked); continue; }
            if (type == "objectgroup" && e.TryGetProperty("objects", out var objects))
            {
                var group = Str(e, "name") ?? "";
                foreach (var o in objects.EnumerateArray())
                {
                    double D(string a) => o.TryGetProperty(a, out var v) && v.ValueKind == JsonValueKind.Number ? v.GetDouble() : 0;
                    var h = D("height");
                    var tile = o.TryGetProperty("gid", out _);
                    Things.Add(new Thing(group, Str(o, "name") ?? "", Str(o, "type") ?? Str(o, "class") ?? "", D("x"), tile ? D("y") - h : D("y"), D("width"), h));
                }
                continue;
            }
            if (type != "tilelayer") continue;
            var name = Str(e, "name") ?? "";
            var visible = !(e.TryGetProperty("visible", out var v) && v.ValueKind == JsonValueKind.False);
            string? encoding = Str(e, "encoding"), compression = Str(e, "compression");
            if (infinite && e.TryGetProperty("chunks", out var chunks))
                chunked.Add((name, visible, chunks.EnumerateArray().Select(c =>
                    new Chunk(Int(c, "x"), Int(c, "y"), Int(c, "width"), Int(c, "height"), JsonCells(c, encoding, compression))).ToList()));
            else
                Layers.Add(new Layer(name, JsonCells(e, encoding, compression), visible));
        }
    }

    private static uint[] JsonCells(JsonElement e, string? encoding, string? compression)
    {
        if (!e.TryGetProperty("data", out var data)) throw new InvalidDataException("a layer has no cells");
        if (data.ValueKind == JsonValueKind.String) return Base64(data.GetString()!, compression);
        if (encoding is "base64") throw new InvalidDataException("a layer's cells are not where they should be");
        return data.EnumerateArray().Select(n => n.GetUInt32()).ToArray();
    }

    private static Tileset JsonTileset(int first, JsonElement ts, string folder)
    {
        int tw = Int(ts, "tilewidth"), th = Int(ts, "tileheight"), margin = Int(ts, "margin"), spacing = Int(ts, "spacing");
        var image = Str(ts, "image");
        var columns = Int(ts, "columns");
        if (columns <= 0 && image is not null && tw > 0) columns = (Int(ts, "imagewidth") - 2 * margin + spacing) / (tw + spacing);
        return new Tileset(first, Str(ts, "name") ?? "", tw, th, columns, Int(ts, "tilecount"), margin, spacing,
            image is null ? null : Path.GetFullPath(Path.Combine(folder, image)), Colour(Str(ts, "transparentcolor")));
    }
}
