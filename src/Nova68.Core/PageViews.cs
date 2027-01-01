using System.Diagnostics;
using System.Globalization;
using System.Text.Json;

namespace Nova68.Core;

/// <summary>A link's place in a web page shown as it looks: a rectangle in the page's pixels, and where it goes.</summary>
public readonly record struct PageLink(int X, int Y, int Width, int Height, string Address);

/// <summary>
/// A web page as it looks: laid out as a web browser lays it out, so many pixels across, in its whole length
/// (<paramref name="Pixels"/>: a row after another, $AARRGGBB), with its address (where it ended, if it was sent
/// elsewhere), its title and where its links are.
/// </summary>
public sealed record PageView(string Address, string Title, int Width, int Rows, uint[] Pixels, IReadOnlyList<PageLink> Links)
{
    // NovaOS's colours for pictures (system/assets.i): 76 + red·30 + green·5 + blue, of six reds, six greens and
    // five blues; and the part of a step each place in an 8 × 8 square adds, as the Browser's own pic_cube has it
    private const int Cube = 76;
    private static readonly byte[] Places =
    [
        5, 128, 32, 160, 8, 136, 40, 168, 192, 64, 224, 96, 200, 72, 232, 104,
        48, 176, 16, 144, 56, 184, 24, 152, 240, 112, 208, 80, 248, 120, 216, 88,
        12, 140, 44, 172, 5, 132, 36, 164, 204, 76, 236, 108, 196, 68, 228, 100,
        60, 188, 28, 156, 52, 180, 20, 148, 252, 124, 220, 92, 244, 116, 212, 84,
    ];

    // A grey's blue for each of its six steps of red and green (blue has five): so that a grey is two of the cube's
    // near-greys, not specks of yellow and blue
    private static readonly byte[] GreyBlue = [0, 1, 2, 2, 3, 4];

    /// <summary>The cube's white: what there is beyond a page's end.</summary>
    public const byte White = Cube + 5 * 30 + 5 * 5 + 4;

    /// <summary>
    /// The pixels as NovaOS's colours, a byte each: each colour the cube's, of the two steps it is between the one
    /// its place says (so that a colour between two is a pattern of both). A grey (a page's text, its rules and
    /// grounds) goes by one step for all three, to stay grey. What is not all there is on white.
    /// </summary>
    public byte[] ToCube()
    {
        var to = new byte[Width * Rows];
        for (var y = 0; y < Rows; y++)
        {
            var row = (y & 7) * 8;
            for (var x = 0; x < Width; x++)
            {
                var c = Pixels[y * Width + x];
                int a = (int)(c >> 24), r = (int)(c >> 16 & 255), g = (int)(c >> 8 & 255), b = (int)(c & 255);
                if (a < 255) (r, g, b) = ((r * a + 255 * (255 - a) + 127) / 255, (g * a + 255 * (255 - a) + 127) / 255, (b * a + 255 * (255 - a) + 127) / 255);
                var place = Places[row + (x & 7)];
                if (Math.Max(r, Math.Max(g, b)) - Math.Min(r, Math.Min(g, b)) <= 16)
                {
                    var step = (r + 2 * g + b) / 4 * 5 + place >> 8;
                    to[y * Width + x] = (byte)(Cube + step * 35 + GreyBlue[step]);
                }
                else to[y * Width + x] = (byte)(Cube + (r * 5 + place >> 8) * 30 + (g * 5 + place >> 8) * 5 + (b * 4 + place >> 8));
            }
        }
        return to;
    }
}

/// <summary>
/// Web pages as they look, for the page view of NovaOS's Browser (HOST_NETVIEW): something that lays a page out as
/// a web browser does. Where there is none (<see cref="HostInterface.PageViews"/> null), the Browser has its text
/// view only.
/// </summary>
public interface IPageViews
{
    /// <summary>The page at <paramref name="url"/> (http:// or https://) laid out <paramref name="width"/> pixels
    /// across. Null: it could not be shown as a page (no answer, a file that is no page).</summary>
    Task<PageView?> ViewAsync(string url, int width, CancellationToken cancel);
}

/// <summary>
/// Web pages laid out by the Mac's own WebKit: the helper nova68-webpage (mac/webpage, built beside the program
/// where there is a Swift compiler), started once for each page. It lays the page out with the page's own scripts
/// not run, writes its picture as a PNG and, on its standard output, a line of JSON: its address, title, width,
/// rows and links (each x, y, width, height, address), or {"error": …}. Nothing is kept between pages.
/// </summary>
public sealed class WebKitPages(string helper) : IPageViews
{
    /// <summary>The helper's name, beside the program.</summary>
    public const string HelperName = "nova68-webpage";

    /// <summary>A page's rows, at most: a longer one is shown so far.</summary>
    public const int MostRows = 12000;

    private const int MostLinks = 4000;
    private static readonly TimeSpan Longest = TimeSpan.FromSeconds(45);

    /// <summary>The helper beside the program, on a Mac where it has been built; null: no page views here.</summary>
    public static WebKitPages? Find()
    {
        if (!OperatingSystem.IsMacOS()) return null;
        var path = Path.Combine(AppContext.BaseDirectory, HelperName);
        return File.Exists(path) ? new WebKitPages(path) : null;
    }

    public async Task<PageView?> ViewAsync(string url, int width, CancellationToken cancel)
    {
        if (!Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https")) return null;
        var png = Path.Combine(Path.GetTempPath(), $"nova68-page-{Guid.NewGuid():N}.png");
        try
        {
            var start = new ProcessStartInfo(helper) { RedirectStandardOutput = true, RedirectStandardError = true, UseShellExecute = false, CreateNoWindow = true };
            foreach (var argument in new[] { uri.AbsoluteUri, width.ToString(CultureInfo.InvariantCulture), MostRows.ToString(CultureInfo.InvariantCulture), png })
                start.ArgumentList.Add(argument);                   // (each its own argument: no shell reads the address)
            using var process = Process.Start(start);
            if (process is null) return null;
            process.ErrorDataReceived += (_, _) => { };              // (what it complains of is read, so that it never waits to say it)
            process.BeginErrorReadLine();
            using var limit = CancellationTokenSource.CreateLinkedTokenSource(cancel);
            limit.CancelAfter(Longest);
            string told;
            try
            {
                told = await process.StandardOutput.ReadToEndAsync(limit.Token);
                await process.WaitForExitAsync(limit.Token);
            }
            catch (OperationCanceledException)
            {
                try { process.Kill(entireProcessTree: true); } catch (Exception e) when (e is InvalidOperationException or System.ComponentModel.Win32Exception) { }
                cancel.ThrowIfCancellationRequested();
                return null;                                        // (it took too long)
            }
            if (process.ExitCode != 0 || !File.Exists(png)) return null;
            return Read(told, await File.ReadAllBytesAsync(png, cancel));
        }
        catch (Exception e) when (e is IOException or System.ComponentModel.Win32Exception or UnauthorizedAccessException or InvalidOperationException)
        {
            return null;
        }
        finally
        {
            try { File.Delete(png); } catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        }
    }

    /// <summary>What the helper gave (its line of JSON and its PNG) as a page's view; null: it is none.</summary>
    public static PageView? Read(string told, byte[] png)
    {
        try
        {
            using var json = JsonDocument.Parse(told);
            var root = json.RootElement;
            if (root.ValueKind != JsonValueKind.Object || root.TryGetProperty("error", out _)) return null;
            var picture = PngPicture.Read(png);
            if (picture.Width < 1 || picture.Height < 1) return null;
            var address = root.TryGetProperty("address", out var a) && a.ValueKind == JsonValueKind.String ? a.GetString() ?? "" : "";
            var title = root.TryGetProperty("title", out var t) && t.ValueKind == JsonValueKind.String ? t.GetString() ?? "" : "";
            var links = new List<PageLink>();
            if (root.TryGetProperty("links", out var list) && list.ValueKind == JsonValueKind.Array)
                foreach (var link in list.EnumerateArray())
                {
                    if (links.Count >= MostLinks) break;
                    if (link.ValueKind != JsonValueKind.Array || link.GetArrayLength() != 5 || link[4].ValueKind != JsonValueKind.String) continue;
                    if (!Whole(link[0], out var x) || !Whole(link[1], out var y) || !Whole(link[2], out var w) || !Whole(link[3], out var h)) continue;
                    var to = link[4].GetString() ?? "";
                    if (w < 1 || h < 1 || !(to.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || to.StartsWith("https://", StringComparison.OrdinalIgnoreCase))) continue;
                    links.Add(new PageLink(x, y, w, h, to));
                }
            return new PageView(address, title, picture.Width, picture.Height, picture.Pixels, links);
        }
        catch (Exception e) when (e is JsonException or InvalidDataException)
        {
            return null;
        }

        static bool Whole(JsonElement number, out int whole)          // (10 and 10.0 alike)
        {
            whole = 0;
            if (number.ValueKind != JsonValueKind.Number || !number.TryGetDouble(out var value) || !(Math.Abs(value) < 1_000_000)) return false;
            whole = (int)Math.Round(value);
            return true;
        }
    }
}

/// <summary>
/// The page the host is laying out or has laid out for the Browser's page view (<see cref="HostInterface"/>,
/// NETVIEW). It is the computer's doing, not the machine's state: a saved state leaves it out (StateFields), and
/// a state loaded leaves it as it is (a program that asks for rows of a page that is no more is told so).
/// </summary>
internal sealed class ShownPage
{
    public Task<(PageView View, byte[] Cube)?>? Coming;             // the page asked for, and its pixels as NovaOS's colours
    public CancellationTokenSource? Cancel;
    public object? Taken;                                           // the one of those that View is
    public PageView? View;                                          // the one there (its pixels let go: the colours are kept)
    public byte[]? Cube;
}
