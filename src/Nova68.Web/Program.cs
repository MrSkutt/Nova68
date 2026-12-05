using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.JavaScript;
using Nova68.Core;

namespace Nova68.Web;

/// <summary>
/// Nova 68 in the browser. The page (main.js) calls in here: it starts the machine, runs
/// frames to the display's clock, and passes on the keys, the mouse and the pads. Each
/// frame's picture and sound go back out to the page.
/// </summary>
[System.Runtime.Versioning.SupportedOSPlatform("browser")]
public static partial class Program
{
    private const string Examples = "/examples";   // the examples, the drive at the start
    private const string Dropped = "/dropped";     // programs the user opened

    private static Machine? s_machine;
    private static byte[] s_rgba = [];

    public static void Main() { }

    // ── From the page ─────────────────────────────────────────────────

    /// <summary>Starts the machine with the examples (a zip) as its drive, and the sound at this rate.</summary>
    [JSExport]
    public static void Start(byte[] examples, int sampleRate)
    {
        Directory.CreateDirectory(Examples);
        using (var zip = new ZipArchive(new MemoryStream(examples), ZipArchiveMode.Read))
            zip.ExtractToDirectory(Examples, overwriteFiles: true);
        s_machine = new Machine(sampleRate);
        s_machine.LoadRom(SystemRom.Load());
        ShowExamples();
    }

    /// <summary>Back to the examples: the ROM's program list.</summary>
    [JSExport]
    public static void ShowExamples()
    {
        if (s_machine is not { } m) return;
        m.Host.Mount(Examples);
        m.Host.BootPath = null;
        m.Reset();
    }

    /// <summary>A file the user opened, kept for <see cref="RunDropped"/>; the first call clears the old ones.</summary>
    [JSExport]
    public static void AddFile(string name, byte[] data, bool first)
    {
        if (first && Directory.Exists(Dropped)) Directory.Delete(Dropped, true);
        Directory.CreateDirectory(Dropped);
        File.WriteAllBytes(Path.Combine(Dropped, Path.GetFileName(name)), data);
    }

    /// <summary>Runs a program among the opened files, with them as its drive.</summary>
    [JSExport]
    public static void RunDropped(string program)
    {
        if (s_machine is not { } m) return;
        m.Host.Mount(Dropped);
        m.Host.BootPath = Path.GetFileName(program);
        m.Reset();
    }

    [JSExport]
    public static void Reset() => s_machine?.Reset();

    /// <summary>Runs frames; each one's sound goes to the page, then the last picture.</summary>
    [JSExport]
    public static void RunFrames(int count)
    {
        if (s_machine is not { } m) return;
        for (var i = 0; i < count; i++)
        {
            m.RunFrame();
            // A writable view of the samples for the call (the page only reads them)
            var bytes = MemoryMarshal.AsBytes(m.Audio.FrameSamples);
            Audio(MemoryMarshal.CreateSpan(ref MemoryMarshal.GetReference(bytes), bytes.Length));
        }
        Present(m);
    }

    [JSExport] public static void KeyDown(int code) => s_machine?.Input.KeyDown(code);
    [JSExport] public static void KeyUp(int code) => s_machine?.Input.KeyUp(code);
    [JSExport] public static void Text(string text) => s_machine?.Input.Text(text);
    [JSExport] public static void Char(int code) => s_machine?.Input.Char(code);
    [JSExport] public static void MouseMove(int x, int y) => s_machine?.Input.MouseMove(x, y);
    [JSExport] public static void MouseButton(int button, bool down) => s_machine?.Input.MouseButton(button, down);
    [JSExport] public static void Wheel(int steps) => s_machine?.Input.Wheel(steps);

    [JSExport]
    public static void Pad(int index, bool connected, int buttons, int leftX, int leftY, int rightX, int rightY, int leftTrigger, int rightTrigger) =>
        s_machine?.Input.SetPad(index, connected, (ushort)buttons, (short)leftX, (short)leftY, (short)rightX, (short)rightY,
            (short)leftTrigger, (short)rightTrigger);

    // ── To the page ───────────────────────────────────────────────────

    /// <summary>The picture as RGBA bytes, for the canvas.</summary>
    private static void Present(Machine m)
    {
        int w = m.Video.ScreenWidth, h = m.Video.ScreenHeight;
        if (s_rgba.Length != w * h * 4) s_rgba = new byte[w * h * 4];
        var screen = m.Screen;
        for (int i = 0, o = 0; i < w * h; i++, o += 4)
        {
            var p = screen[i];
            s_rgba[o] = (byte)(p >> 16);
            s_rgba[o + 1] = (byte)(p >> 8);
            s_rgba[o + 2] = (byte)p;
            s_rgba[o + 3] = 255;
        }
        Show(s_rgba, w, h);
    }

    [JSImport("show", "main.js")]
    private static partial void Show([JSMarshalAs<JSType.MemoryView>] Span<byte> rgba, int width, int height);

    /// <summary>A frame's sound: stereo floats, as bytes (valid only during the call).</summary>
    [JSImport("audio", "main.js")]
    private static partial void Audio([JSMarshalAs<JSType.MemoryView>] Span<byte> samples);
}
