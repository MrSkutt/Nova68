using System.IO.Compression;
using System.Text;

namespace Nova68.Core;

/// <summary>A picture of the old computers', read: its size and its pixels ($RRGGBB, a row after another).</summary>
public sealed record OldPicture(int Width, int Height, uint[] Pixels, string Kind);

/// <summary>
/// The Atari ST's and the Amiga's pictures, read for NovaOS (HOST_PICREAD) as PNGs: DEGAS and DEGAS
/// Elite (.PI1–.PI3, packed .PC1–.PC3), NEOchrome (.NEO), Spectrum 512 (.SPU, packed .SPC: 48
/// colours a line, as Steve Belczyk's FindIndex chooses them) and IFF (.IFF, .ILBM, .LBM: Deluxe
/// Paint's ILBM of 1 to 8 planes, Extra Half-Brite, HAM6 and HAM8, 24 planes; PBM, Deluxe Paint's
/// own on the PC; an animation's first picture: ANIM, Deluxe Paint ST's DPST). The ST's palette has 3 bits a colour (the STE's 4, its
/// extra bit the lowest, kept first); a medium-resolution picture (640 × 200, its pixels twice as
/// tall as wide) comes out with each line twice.
/// </summary>
public static class OldPictures
{
    private static readonly string[] Extensions =
        [".pi1", ".pi2", ".pi3", ".pc1", ".pc2", ".pc3", ".neo", ".spu", ".spc", ".iff", ".ilbm", ".lbm"];

    /// <summary>Whether a file of this name is one of the pictures read here.</summary>
    public static bool Known(string name) => Extensions.Contains(Path.GetExtension(name).ToLowerInvariant());

    /// <summary>The picture in the bytes (its kind from what it starts with, and its name's ending).</summary>
    /// <exception cref="InvalidDataException">Not a picture this reads, or damaged.</exception>
    public static OldPicture Read(byte[] b, string name)
    {
        var ext = Path.GetExtension(name).ToLowerInvariant();
        if (b.Length >= 12 && Ascii(b, 0, 4) == "FORM") return Iff(b);
        return ext switch
        {
            ".pi1" or ".pi2" or ".pi3" or ".pc1" or ".pc2" or ".pc3" => Degas(b),
            ".neo" => Neo(b),
            ".spu" => Spectrum(b.Length >= 51104 ? b : throw new InvalidDataException("a Spectrum 512 picture cut short"), b[32000..]),
            ".spc" => Spc(b),
            _ => throw new InvalidDataException("not a picture this reads"),
        };
    }

    /// <summary>The picture as a PNG (8-bit RGB, unfiltered).</summary>
    public static byte[] Png(OldPicture p)
    {
        var raw = new byte[p.Height * (1 + p.Width * 3)];
        var at = 0;
        for (var y = 0; y < p.Height; y++)
        {
            raw[at++] = 0;
            for (var x = 0; x < p.Width; x++)
            {
                var c = p.Pixels[y * p.Width + x];
                raw[at++] = (byte)(c >> 16);
                raw[at++] = (byte)(c >> 8);
                raw[at++] = (byte)c;
            }
        }
        using var packed = new MemoryStream();
        using (var z = new ZLibStream(packed, CompressionLevel.Optimal, true)) z.Write(raw);
        using var o = new MemoryStream();
        o.Write([0x89, (byte)'P', (byte)'N', (byte)'G', 13, 10, 26, 10]);
        var header = new byte[13];
        Be32(header, 0, (uint)p.Width);
        Be32(header, 4, (uint)p.Height);
        header[8] = 8;
        header[9] = 2;
        Chunk(o, "IHDR", header);
        Chunk(o, "IDAT", packed.ToArray());
        Chunk(o, "IEND", []);
        return o.ToArray();
    }

    // ── The Atari ST ─────────────────────────────────────────────────────────

    // The ST's 16 colours: 3 bits each (0x0RGB), or the STE's 4 (their extra bit the lowest, kept as
    // the highest of the four) if any of them has one
    private static uint[] StPalette(byte[] b, int at, int count = 16)
    {
        var words = new int[count];
        for (var i = 0; i < count; i++) words[i] = (b[at + i * 2] << 8 | b[at + i * 2 + 1]) & 0xFFF;
        var ste = words.Any(w => (w & 0x888) != 0);
        return [.. words.Select(w => StColour(w, ste))];
    }

    private static uint StColour(int w, bool ste)
    {
        uint Channel(int n) => ste ? (uint)(((n & 7) << 1 | (n >> 3 & 1)) * 17) : (uint)((n & 7) * 255 / 7);
        return Channel(w >> 8 & 15) << 16 | Channel(w >> 4 & 15) << 8 | Channel(w & 15);
    }

    // The ST's screen: 16 pixels a group of as many words as planes (1, 2 or 4), each word a plane
    private static OldPicture StScreen(byte[] screen, int resolution, uint[] palette, string kind)
    {
        var (w, h, planes) = resolution switch { 0 => (320, 200, 4), 1 => (640, 200, 2), _ => (640, 400, 1) };
        var tall = resolution == 1 ? 2 : 1;                     // (medium: each line twice, for its pixels' shape)
        var pixels = new uint[w * h * tall];
        var lineBytes = w / 16 * planes * 2;
        for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++)
            {
                var group = y * lineBytes + x / 16 * planes * 2;
                var bit = 15 - (x & 15);
                var c = 0;
                for (var p = 0; p < planes; p++)
                {
                    var at = group + p * 2;
                    if (at + 1 >= screen.Length) continue;
                    var word = screen[at] << 8 | screen[at + 1];
                    c |= (word >> bit & 1) << p;
                }
                var rgb = planes == 1 ? (c == 0 ? 0xFFFFFFu : 0u) : palette[c];
                for (var k = 0; k < tall; k++) pixels[(y * tall + k) * w + x] = rgb;
            }
        return new OldPicture(w, h * tall, pixels, kind);
    }

    private static OldPicture Degas(byte[] b)
    {
        if (b.Length < 34) throw new InvalidDataException("a DEGAS picture cut short");
        var word = b[0] << 8 | b[1];
        var resolution = word & 3;
        if (resolution == 3) throw new InvalidDataException("not a DEGAS picture (its resolution)");
        var palette = StPalette(b, 2);
        byte[] screen;
        if ((word & 0x8000) == 0)
        {
            if (b.Length < 32034) throw new InvalidDataException("a DEGAS picture cut short");
            screen = b[34..32034];
        }
        else
        {
            // DEGAS Elite packed: PackBits, each line's planes one after another (as IFF's BODY)
            var planes = resolution switch { 0 => 4, 1 => 2, _ => 1 };
            var rows = resolution == 2 ? 400 : 200;
            var planeBytes = resolution == 0 ? 40 : 80;         // (a plane's line: 320 or 640 pixels)
            var lines = PackBits(b, 34, rows * planes * planeBytes);
            screen = Interleave(lines, rows, planes, planeBytes);
        }
        return StScreen(screen, resolution, palette, "DEGAS");
    }

    // Lines of planes one after another (each plane's bytes of a line together) → the ST's screen
    private static byte[] Interleave(byte[] lines, int rows, int planes, int planeBytes)
    {
        var screen = new byte[rows * planes * planeBytes];
        for (var y = 0; y < rows; y++)
            for (var p = 0; p < planes; p++)
                for (var i = 0; i < planeBytes; i += 2)
                {
                    var from = (y * planes + p) * planeBytes + i;
                    var to = y * planes * planeBytes + i / 2 * planes * 2 + p * 2;
                    screen[to] = lines[from];
                    screen[to + 1] = lines[from + 1];
                }
        return screen;
    }

    private static OldPicture Neo(byte[] b)
    {
        if (b.Length < 32128) throw new InvalidDataException("a NEOchrome picture cut short");
        var resolution = (b[2] << 8 | b[3]) & 3;
        if (resolution == 3) throw new InvalidDataException("not a NEOchrome picture (its resolution)");
        return StScreen(b[128..32128], resolution, StPalette(b, 4), "NEOchrome");
    }

    // Spectrum 512: 199 lines (the first not shown), 48 colours each (three palettes), the colour of
    // each pixel chosen by where it is (FindIndex, Steve Belczyk's, public domain)
    private static OldPicture Spectrum(byte[] screen, byte[] palettes)
    {
        var all = new int[199 * 48];
        for (var i = 0; i < all.Length && i * 2 + 1 < palettes.Length; i++) all[i] = palettes[i * 2] << 8 | palettes[i * 2 + 1];
        var ste = all.Any(w => (w & 0x888) != 0);
        var pixels = new uint[320 * 199];
        for (var y = 1; y < 200; y++)
            for (var x = 0; x < 320; x++)
            {
                var group = y * 160 + x / 16 * 8;
                var bit = 15 - (x & 15);
                var c = 0;
                for (var p = 0; p < 4; p++) c |= ((screen[group + p * 2] << 8 | screen[group + p * 2 + 1]) >> bit & 1) << p;
                var x1 = 10 * c + ((c & 1) != 0 ? -5 : 1);
                var index = x >= x1 && x < x1 + 160 ? c + 16 : x >= x1 + 160 ? c + 32 : c;
                pixels[(y - 1) * 320 + x] = StColour(all[(y - 1) * 48 + index] & 0xFFF, ste);
            }
        return new OldPicture(320, 199, pixels, "Spectrum 512");
    }

    // Spectrum 512 packed: its planes (lines 1–199) run-length packed one after another, then each
    // palette as a bit for each colour there and the colours
    private static OldPicture Spc(byte[] b)
    {
        if (b.Length < 12 || b[0] != 'S' || b[1] != 'P') throw new InvalidDataException("not a Spectrum 512 picture");
        var dataLength = (int)Be32(b, 4);
        var paletteLength = (int)Be32(b, 8);
        if (12 + dataLength > b.Length) throw new InvalidDataException("a Spectrum 512 picture cut short");
        var screen = new byte[32000];
        int at = 12, end = 12 + dataLength, n = 0;
        var planes = new byte[31840];
        while (n < planes.Length && at < end)
        {
            var x = (sbyte)b[at++];
            if (x >= 0)
                for (var k = 0; k <= x && n < planes.Length && at < end; k++) planes[n++] = b[at++];
            else
            {
                var v = at < end ? b[at++] : (byte)0;
                for (var k = 0; k < -x + 2 && n < planes.Length; k++) planes[n++] = v;
            }
        }
        if (n < planes.Length) throw new InvalidDataException("a Spectrum 512 picture cut short");
        for (var p = 0; p < 4; p++)
            for (var i = 0; i < 7960; i += 2)
            {
                var to = 160 + i / 2 * 8 + p * 2;
                screen[to] = planes[p * 7960 + i];
                screen[to + 1] = planes[p * 7960 + i + 1];
            }
        var palettes = new byte[199 * 48 * 2];
        at = 12 + dataLength;
        end = Math.Min(b.Length, at + paletteLength);
        for (var set = 0; set < 597 && at + 1 < end; set++)
        {
            var mask = b[at] << 8 | b[at + 1];
            at += 2;
            for (var c = 0; c < 16; c++)
                if ((mask >> c & 1) != 0 && at + 1 < end)
                {
                    palettes[(set * 16 + c) * 2] = b[at];
                    palettes[(set * 16 + c) * 2 + 1] = b[at + 1];
                    at += 2;
                }
        }
        return Spectrum(screen, palettes) with { Kind = "Spectrum 512 (packed)" };
    }

    // PackBits (ByteRun1): 0–127 so many and one bytes as they are, −1 to −127 the next byte so
    // many and one times over, −128 nothing → as many bytes as asked for
    private static byte[] PackBits(byte[] b, int at, int count)
    {
        var o = new byte[count];
        var n = 0;
        while (n < count)
        {
            if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
            var x = (sbyte)b[at++];
            if (x >= 0)
                for (var k = 0; k <= x; k++)
                {
                    if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
                    var v = b[at++];
                    if (n < count) o[n++] = v;
                }
            else if (x != -128)
            {
                if (at >= b.Length) throw new InvalidDataException("the picture is cut short");
                var v = b[at++];
                for (var k = 0; k < -x + 1; k++) if (n < count) o[n++] = v;
            }
        }
        return o;
    }

    // ── IFF (Deluxe Paint's ILBM and PBM) ────────────────────────────────────

    private static OldPicture Iff(byte[] b)
    {
        var kind = Ascii(b, 8, 4);
        if (kind is not ("ILBM" or "PBM "))                    // an animation (ANIM, DPaint ST's DPST): its first picture
        {
            for (var at = 12; at + 12 <= b.Length;)
            {
                var size = (int)Be32(b, at + 4);
                if (Ascii(b, at, 4) == "FORM" && Ascii(b, at + 8, 4) is "ILBM" or "PBM ")
                    return Iff(b[at..Math.Min(b.Length, at + 8 + size)]);
                at += 8 + size + (size & 1);
            }
            throw new InvalidDataException($"an IFF {kind.Trim()}, not a picture");
        }
        byte[]? header = null, map = null, body = null;
        uint modes = 0;
        for (var at = 12; at + 8 <= b.Length;)
        {
            var id = Ascii(b, at, 4);
            var size = (int)Math.Min(Be32(b, at + 4), (uint)(b.Length - at - 8));
            var data = b[(at + 8)..(at + 8 + size)];
            switch (id)
            {
                case "BMHD": header = data; break;
                case "CMAP": map = data; break;
                case "CAMG" when size >= 4: modes = Be32(data, 0); break;
                case "BODY": body = data; break;
            }
            at += 8 + size + (size & 1);
        }
        if (header is null || header.Length < 20 || body is null) throw new InvalidDataException("an IFF picture with no BMHD or BODY");
        int w = header[0] << 8 | header[1], h = header[2] << 8 | header[3];
        int planes = header[8], masking = header[9], compression = header[10];
        if (w is < 1 or > 4096 || h is < 1 or > 4096) throw new InvalidDataException("an IFF picture of no size");
        if (compression > 1) throw new InvalidDataException("an IFF picture packed in a way this does not read");
        var pixels = new uint[w * h];
        var palette = Palette(map, planes);
        if (kind == "PBM ")                                     // a byte a pixel, each line even
        {
            var rowBytes = w + (w & 1);
            var rows = compression == 1 ? PackBits(body, 0, rowBytes * h) : Pad(body, rowBytes * h);
            for (var y = 0; y < h; y++)
                for (var x = 0; x < w; x++) pixels[y * w + x] = palette[rows[y * rowBytes + x]];
            return new OldPicture(w, h, pixels, "Deluxe Paint (PBM)");
        }
        var ham = (modes & 0x800) != 0 && planes is 6 or 8;
        var ehb = !ham && planes == 6 && ((modes & 0x80) != 0 || map is null || map.Length / 3 <= 32);
        if (ehb)
            for (var i = 0; i < 32; i++) palette[32 + i] = palette[i] >> 1 & 0x7F7F7F;
        var bytesPerPlane = (w + 15) / 16 * 2;
        var planesInRow = planes + (masking == 1 ? 1 : 0);
        var data2 = compression == 1 ? PackBits(body, 0, bytesPerPlane * planesInRow * h) : Pad(body, bytesPerPlane * planesInRow * h);
        for (var y = 0; y < h; y++)
        {
            var row = y * bytesPerPlane * planesInRow;
            var previous = palette[0];
            for (var x = 0; x < w; x++)
            {
                var value = 0;
                for (var p = 0; p < planes; p++)
                    value |= (data2[row + p * bytesPerPlane + x / 8] >> (7 - (x & 7)) & 1) << p;
                uint rgb;
                if (planes == 24) rgb = (uint)((value & 0xFF) << 16 | (value >> 8 & 0xFF) << 8 | value >> 16 & 0xFF);
                else if (ham)
                {
                    var bits = planes - 2;                      // HAM6: 4 bits a change, HAM8: 6
                    var control = value >> bits;
                    var v = value & ((1 << bits) - 1);
                    var level = bits == 4 ? (uint)(v * 17) : (uint)(v << 2 | v >> 4);
                    rgb = control switch
                    {
                        0 => palette[v],
                        1 => previous & 0xFFFF00 | level,                 // blue
                        2 => previous & 0x00FFFF | level << 16,           // red
                        _ => previous & 0xFF00FF | level << 8,            // green
                    };
                }
                else rgb = palette[value];
                pixels[y * w + x] = previous = rgb;
            }
        }
        var what = planes == 24 ? "Deluxe Paint (24-bit)" : ham ? $"Deluxe Paint (HAM{planes})" : ehb ? "Deluxe Paint (Extra Half-Brite)" : "Deluxe Paint";
        return new OldPicture(w, h, pixels, what);
    }

    // CMAP's colours (256 places: those it has not, black; none at all, greys); a palette of 4 bits a
    // colour stored as 8 (its low halves all 0) widened, as old programs wrote them
    private static uint[] Palette(byte[]? map, int planes)
    {
        var palette = new uint[256];
        if (map is null)
        {
            var count = 1 << Math.Min(planes, 8);
            for (var i = 0; i < 256; i++) { var g = (uint)(i * 255 / Math.Max(1, count - 1)) & 0xFF; palette[i] = g << 16 | g << 8 | g; }
            return palette;
        }
        var n = Math.Min(256, map.Length / 3);
        var narrow = map.Take(n * 3).All(v => (v & 15) == 0);
        for (var i = 0; i < n; i++)
        {
            uint C(byte v) => narrow ? (uint)(v | v >> 4) : v;
            palette[i] = C(map[i * 3]) << 16 | C(map[i * 3 + 1]) << 8 | C(map[i * 3 + 2]);
        }
        return palette;
    }

    private static byte[] Pad(byte[] b, int count) => b.Length >= count ? b[..count] : [.. b, .. new byte[count - b.Length]];

    // ── Small things ─────────────────────────────────────────────────────────

    private static string Ascii(byte[] b, int at, int n) => at + n <= b.Length ? Encoding.ASCII.GetString(b, at, n) : "";
    private static uint Be32(byte[] b, int at) => (uint)(b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]);
    private static void Be32(byte[] b, int at, uint v) { b[at] = (byte)(v >> 24); b[at + 1] = (byte)(v >> 16); b[at + 2] = (byte)(v >> 8); b[at + 3] = (byte)v; }

    private static void Chunk(Stream o, string type, byte[] data)
    {
        var head = new byte[8];
        Be32(head, 0, (uint)data.Length);
        Encoding.ASCII.GetBytes(type).CopyTo(head, 4);
        o.Write(head);
        o.Write(data);
        var crc = 0xFFFFFFFFu;
        foreach (var v in head.AsSpan(4).ToArray().Concat(data))
        {
            crc ^= v;
            for (var k = 0; k < 8; k++) crc = (crc & 1) != 0 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
        }
        var tail = new byte[4];
        Be32(tail, 0, ~crc);
        o.Write(tail);
    }
}
