// Bean, the little figure of examples/basic/walk.bas, as an Aseprite file: HD/examples/basic/pictures/bean.aseprite.
//   dotnet run tools/assets/examples/basic/walk/make_bean.cs
// 24 × 24, two layers (a shadow at 55 %: Basic takes less than half as see-through; and Bean), nine frames and
// three tags: idle (0–1, a blink), walk (2–5) and
// jump (6–8, once). Written as Aseprite writes its files (docs/ase-file-specs.md in Aseprite's sources): a palette
// chunk, the layers, compressed cels, the shadow's linked to the first frame's where it is the same.
using System.IO.Compression;
using System.Text;

const int W = 24, H = 24;
uint Outline = 0xFF5A2E16, Body = 0xFFF2A33A, Light = 0xFFFFD27A, Dark = 0xFFC9762A, Eye = 0xFFFFFFFF, Pupil = 0xFF1E1A2E, Foot = 0xFF3A2440, Cheek = 0xFFF27A6A;

// One frame of Bean: how far the body is up, its half width and height, the feet's places, the eyes open or not
uint[] Bean(int up, double rx, double ry, (int L, int R) feet, bool open, bool tucked = false)
{
    var px = new uint[W * H];
    void Put(int x, int y, uint c) { if (x >= 0 && x < W && y >= 0 && y < H) px[y * W + x] = c; }
    double cx = 11.5, cy = 14 - up;
    // the feet, under the body (tucked: up against it)
    foreach (var (fx, lift) in new[] { (8 + feet.L, 0), (13 + feet.R, 0) })
        for (var y = 0; y < 2; y++)
            for (var x = 0; x < 3; x++)
                Put(fx + x, (tucked ? (int)(cy + ry) - 1 : 21 - up) + y - lift, Foot);
    // the body: an outline, the colour, a darker underside and a light top left
    for (var y = 0; y < H; y++)
        for (var x = 0; x < W; x++)
        {
            double dx = (x - cx) / rx, dy = (y - cy) / ry, d = dx * dx + dy * dy;
            if (d > 1) continue;
            var edge = (x - cx) / (rx - 1) is var ex && (y - cy) / (ry - 1) is var ey && ex * ex + ey * ey > 1;
            Put(x, y, edge ? Outline : dy > 0.45 ? Dark : dx < -0.2 && dy < -0.25 ? Light : Body);
        }
    // the eyes and the cheeks
    var eyeY = (int)Math.Round(cy - ry * 0.25);
    foreach (var ex in new[] { (int)Math.Round(cx - 3), (int)Math.Round(cx + 2) })
    {
        if (open)
        {
            for (var y = 0; y < 3; y++) { Put(ex, eyeY + y, Eye); Put(ex + 1, eyeY + y, Eye); }
            Put(ex + 1, eyeY + 1, Pupil); Put(ex + 1, eyeY + 2, Pupil);
        }
        else { Put(ex, eyeY + 2, Pupil); Put(ex + 1, eyeY + 2, Pupil); }
    }
    Put((int)Math.Round(cx - 5), eyeY + 3, Cheek);
    Put((int)Math.Round(cx + 5), eyeY + 3, Cheek);
    return px;
}

uint[] Shadow(int halfWidth)
{
    var px = new uint[W * H];
    for (var y = 21; y <= 22; y++)
        for (var x = 12 - halfWidth; x < 12 + halfWidth; x++)
            if (y == 21 || (x > 12 - halfWidth && x < 11 + halfWidth)) px[y * W + x] = 0xFF000000;
    return px;
}

var frames = new (uint[] Bean, int Shadow, int Ms)[]
{
    (Bean(0, 7.5, 7, (0, 0), true), 7, 900),             // idle
    (Bean(0, 7.5, 7, (0, 0), false), 7, 140),            //   a blink
    (Bean(0, 7.5, 7, (-1, 1), true), 7, 120),            // walk
    (Bean(1, 7.5, 7, (0, 0), true), 6, 120),
    (Bean(0, 7.5, 7, (1, -1), true), 7, 120),
    (Bean(1, 7.5, 7, (0, 0), true), 6, 120),
    (Bean(-1, 8.5, 6, (-1, 1), true), 8, 80),           // jump: down …
    (Bean(4, 6.5, 8, (0, 0), true, tucked: true), 0, 160),  // … up (no shadow: it would go up with him) …
    (Bean(7, 7.5, 7, (0, 0), true, tucked: true), 0, 300),  // … in the air
};

byte[] W16(int v) => [(byte)v, (byte)(v >> 8)];
byte[] D32(int v) => [(byte)v, (byte)(v >> 8), (byte)(v >> 16), (byte)(v >> 24)];
byte[] Str(string s) { var b = Encoding.UTF8.GetBytes(s); return [.. W16(b.Length), .. b]; }
byte[] Chunk(int type, byte[] data) => [.. D32(6 + data.Length), .. W16(type), .. data];
byte[] Layer(string name, int opacity) => Chunk(0x2004, [.. W16(1 | 2), .. W16(0), .. W16(0), .. W16(0), .. W16(0), .. W16(0), (byte)opacity, 0, 0, 0, .. Str(name)]);
byte[] Cel(int layer, uint[] px)
{
    // only the part that is drawn, as Aseprite keeps a cel
    int x0 = W, y0 = H, x1 = -1, y1 = -1;
    for (var y = 0; y < H; y++) for (var x = 0; x < W; x++) if (px[y * W + x] >> 24 != 0) { x0 = Math.Min(x0, x); y0 = Math.Min(y0, y); x1 = Math.Max(x1, x); y1 = Math.Max(y1, y); }
    int w = x1 - x0 + 1, h = y1 - y0 + 1;
    var raw = new byte[w * h * 4];
    for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++)
        {
            var c = px[(y0 + y) * W + x0 + x];
            var i = (y * w + x) * 4;
            (raw[i], raw[i + 1], raw[i + 2], raw[i + 3]) = ((byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24));
        }
    var m = new MemoryStream();
    using (var z = new ZLibStream(m, CompressionLevel.SmallestSize, leaveOpen: true)) z.Write(raw);
    return Chunk(0x2005, [.. W16(layer), .. W16(x0), .. W16(y0), 255, .. W16(2), .. W16(0), 0, 0, 0, 0, 0, .. W16(w), .. W16(h), .. m.ToArray()]);
}
byte[] Linked(int layer, int frame) => Chunk(0x2005, [.. W16(layer), .. W16(0), .. W16(0), 255, .. W16(1), .. W16(0), 0, 0, 0, 0, 0, .. W16(frame)]);
byte[] Tag(int from, int to, int direction, int repeat, uint colour, string name) =>
    [.. W16(from), .. W16(to), (byte)direction, .. W16(repeat), 0, 0, 0, 0, 0, 0, (byte)(colour >> 16), (byte)(colour >> 8), (byte)colour, 0, .. Str(name)];

uint[] palette = [0xFF000000, Outline, Body, Light, Dark, Eye, Pupil, Foot, Cheek];
var body = new List<byte>();
for (var f = 0; f < frames.Length; f++)
{
    var chunks = new List<byte[]>();
    if (f == 0)
    {
        var pal = new List<byte>([.. D32(palette.Length), .. D32(0), .. D32(palette.Length - 1), 0, 0, 0, 0, 0, 0, 0, 0]);
        foreach (var c in palette) pal.AddRange([0, 0, (byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24)]);
        chunks.Add(Chunk(0x2019, [.. pal]));
        chunks.Add(Layer("Shadow", 140));
        chunks.Add(Layer("Bean", 255));
    }
    var sameShadow = Enumerable.Range(0, f).FirstOrDefault(k => frames[k].Shadow == frames[f].Shadow, -1);
    if (frames[f].Shadow > 0) chunks.Add(sameShadow >= 0 ? Linked(0, sameShadow) : Cel(0, Shadow(frames[f].Shadow)));
    chunks.Add(Cel(1, frames[f].Bean));
    if (f == 0)
        chunks.Add(Chunk(0x2018, [.. W16(3), 0, 0, 0, 0, 0, 0, 0, 0,
            .. Tag(0, 1, 0, 0, 0x6BA3FF, "idle"), .. Tag(2, 5, 0, 0, 0x7FD36B, "walk"), .. Tag(6, 8, 0, 1, 0xF2A33A, "jump")]));
    var all = chunks.SelectMany(c => c).ToArray();
    body.AddRange([.. D32(16 + all.Length), .. W16(0xF1FA), .. W16(chunks.Count), .. W16(frames[f].Ms), 0, 0, .. D32(chunks.Count), .. all]);
}
var head = new byte[128];
D32(128 + body.Count).CopyTo(head, 0);
W16(0xA5E0).CopyTo(head, 4);
W16(frames.Length).CopyTo(head, 6);
W16(W).CopyTo(head, 8);
W16(H).CopyTo(head, 10);
W16(32).CopyTo(head, 12);
D32(1).CopyTo(head, 14);                       // the layers' opacity is valid
W16(100).CopyTo(head, 20);                     // (the old speed)
W16(palette.Length).CopyTo(head, 32);
head[34] = head[35] = 1;                       // square pixels
W16(16).CopyTo(head, 40); W16(16).CopyTo(head, 42);    // the grid
var root = AppContext.GetData("EntryPointFileDirectoryPath") as string ?? Directory.GetCurrentDirectory();
while (!File.Exists(Path.Combine(root, "Nova68.slnx"))) root = Path.GetDirectoryName(root)!;
var to = Path.Combine(root, "HD", "examples", "basic", "pictures", "bean.aseprite");
File.WriteAllBytes(to, [.. head, .. body]);
Console.WriteLine($"{to}: {128 + body.Count} bytes, {frames.Length} frames");
