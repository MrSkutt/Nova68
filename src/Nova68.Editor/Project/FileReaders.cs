using System.Buffers.Binary;
using System.Diagnostics;
using System.Text;

namespace Nova68.Editor.Project;

/// <summary>What kind of file it is, for the project panel: opened as text, or shown in the preview.</summary>
public static class FileKinds
{
    private static readonly HashSet<string> TextFiles = new(StringComparer.OrdinalIgnoreCase)
    {
        ".s", ".i", ".asm", ".inc", ".bas", ".txt", ".json", ".csv", ".py", ".cs", ".xml", ".yml", ".yaml",
        ".toml", ".ini", ".cfg", ".html", ".css", ".js", ".sh", ".amostrk", ".log",
    };

    private static readonly HashSet<string> Pictures = new(StringComparer.OrdinalIgnoreCase) { ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".svg" };

    public static bool IsText(string path) => TextFiles.Contains(Path.GetExtension(path));
    public static bool IsPicture(string path) => Pictures.Contains(Path.GetExtension(path));
    public static bool IsMarkdown(string path) => Path.GetExtension(path).Equals(".md", StringComparison.OrdinalIgnoreCase);
}

/// <summary>A WAV file's format and its samples, as −1…1 of the first channel.</summary>
public sealed record WavInfo(int Rate, int Channels, int Bits, double Seconds, float[] Samples)
{
    public static WavInfo? Read(byte[] file)
    {
        if (file.Length < 12 || Encoding.ASCII.GetString(file, 0, 4) != "RIFF" || Encoding.ASCII.GetString(file, 8, 4) != "WAVE") return null;
        int rate = 0, channels = 0, bits = 0, format = 0;
        for (var at = 12; at + 8 <= file.Length;)
        {
            var id = Encoding.ASCII.GetString(file, at, 4);
            var size = BinaryPrimitives.ReadInt32LittleEndian(file.AsSpan(at + 4));
            var body = at + 8;
            if (size < 0 || body + size > file.Length) size = file.Length - body;
            if (id == "fmt " && size >= 16)
            {
                format = BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(body));
                channels = BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(body + 2));
                rate = BinaryPrimitives.ReadInt32LittleEndian(file.AsSpan(body + 4));
                bits = BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(body + 14));
            }
            else if (id == "data" && channels > 0 && bits is 8 or 16 && format is 1 or 0xFFFE)
            {
                var step = channels * bits / 8;
                var count = size / step;
                var samples = new float[count];
                for (var i = 0; i < count; i++)
                {
                    var p = body + i * step;
                    samples[i] = bits == 8 ? (file[p] - 128) / 128f : BinaryPrimitives.ReadInt16LittleEndian(file.AsSpan(p)) / 32768f;
                }
                return new WavInfo(rate, channels, bits, rate > 0 ? (double)count / rate : 0, samples);
            }
            at = body + size + (size & 1);
        }
        return rate > 0 ? new WavInfo(rate, channels, bits, 0, []) : null;
    }
}

/// <summary>A Nova 68 program's header (the layout of a TOS PRG).</summary>
public sealed record ProgramInfo(uint Text, uint Data, uint Bss, uint Symbols)
{
    public static ProgramInfo? Read(byte[] file)
    {
        if (file.Length < 28 || BinaryPrimitives.ReadUInt16BigEndian(file) != 0x601A) return null;
        return new ProgramInfo(BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(2)), BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(6)),
            BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(10)), BinaryPrimitives.ReadUInt32BigEndian(file.AsSpan(14)));
    }
}

public static class HexDump
{
    /// <summary>Address, 16 bytes in hex and as text, a line each; at most <paramref name="max"/> bytes.</summary>
    public static string Of(byte[] data, int max = 16384)
    {
        var sb = new StringBuilder();
        var n = Math.Min(data.Length, max);
        for (var at = 0; at < n; at += 16)
        {
            sb.Append($"{at:X6}  ");
            for (var i = 0; i < 16; i++)
            {
                sb.Append(at + i < n ? $"{data[at + i]:X2} " : "   ");
                if (i == 7) sb.Append(' ');
            }
            sb.Append(' ');
            for (var i = 0; i < 16 && at + i < n; i++)
                sb.Append(data[at + i] is >= 32 and < 127 ? (char)data[at + i] : '.');
            sb.Append('\n');
        }
        if (data.Length > n) sb.Append($"… {data.Length - n:N0} more bytes\n");
        return sb.ToString();
    }

    /// <summary>Text: no zero bytes and valid UTF-8 in its first part.</summary>
    public static bool LooksLikeText(byte[] data)
    {
        var n = Math.Min(data.Length, 8192);
        if (data.AsSpan(0, n).Contains((byte)0)) return false;
        try
        {
            new UTF8Encoding(false, true).GetString(data, 0, n);
            return true;
        }
        catch (DecoderFallbackException)
        {
            return n == 8192;   // cut in the middle of a character
        }
    }
}

/// <summary>A PDF's first page as a PNG, by the system's own tools: Quick Look on macOS, pdftoppm (Poppler) elsewhere.</summary>
public static class PdfPage
{
    public static async Task<string?> RenderFirstAsync(string pdf)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-pdf").FullName;
        try
        {
            if (OperatingSystem.IsMacOS())
            {
                await Run("qlmanage", "-t", "-s", "1400", "-o", dir, pdf);
                var png = Path.Combine(dir, Path.GetFileName(pdf) + ".png");
                return File.Exists(png) ? png : null;
            }
            await Run("pdftoppm", "-png", "-r", "110", "-f", "1", "-l", "1", pdf, Path.Combine(dir, "page"));
            return Directory.GetFiles(dir, "page*.png").FirstOrDefault();
        }
        catch (Exception e) when (e is System.ComponentModel.Win32Exception or IOException or InvalidOperationException)
        {
            return null;        // no such tool
        }
    }

    private static async Task Run(string tool, params string[] args)
    {
        var psi = new ProcessStartInfo(tool) { UseShellExecute = false, RedirectStandardOutput = true, RedirectStandardError = true, CreateNoWindow = true };
        foreach (var a in args) psi.ArgumentList.Add(a);
        using var p = Process.Start(psi) ?? throw new InvalidOperationException(tool);
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(20));
        try { await p.WaitForExitAsync(timeout.Token); }
        catch (OperationCanceledException) { p.Kill(); }
    }
}
