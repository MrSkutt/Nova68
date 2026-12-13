using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.JavaScript;
using Nova68.Assembler;
using Nova68.Basic;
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
    private const string Examples = "/hd";         // HD: NovaOS and the examples, the drive at the start
    private const string Dropped = "/dropped";     // programs the user opened
    private const string Sdk = "/sdk";             // the include files, for building sources

    private static Machine? s_machine;
    private static int s_sampleRate;
    private static byte[] s_rgba = [];
    private static int s_crtVersion = -1;
    private static bool s_pointerHidden;

    public static void Main() { }

    // ── From the page ─────────────────────────────────────────────────

    /// <summary>Starts the machine with HD (a zip: NovaOS and the examples) as its drive, and the sound at this rate.</summary>
    [JSExport]
    public static void Start(byte[] examples, byte[] sdk, int sampleRate)
    {
        Unzip(examples, Examples);
        Unzip(sdk, Sdk);
        s_sampleRate = sampleRate;
        NewMachine();
        ShowExamples();
    }

    private static void Unzip(byte[] data, string folder)
    {
        Directory.CreateDirectory(folder);
        using var zip = new ZipArchive(new MemoryStream(data), ZipArchiveMode.Read);
        zip.ExtractToDirectory(folder, overwriteFiles: true);
    }

    private static void NewMachine()
    {
        s_machine = new Machine(s_sampleRate);
        s_crtVersion = -1;
        s_machine.LoadRom(SystemRom.Load());
        s_machine.Host.Builder = (source, program) => ProgramBuilder.Build(source, program, [Sdk]);   // NovaOS builds Basic programs
        s_machine.Host.SongReader = path => Nova68.Music.SongFiles.ToN68s(path);                   // and plays songs of any kind
        s_machine.Host.SoundReader = Nova68.Music.SoundFiles.Open;                                    // and MP3s, decoded here
        s_machine.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
    }

    /// <summary>
    /// Builds an opened source (.s or .bas) to a .n68 beside it. Returns the .n68's name, or
    /// the errors. The machine is made again: the Basic compiler plays TRACK SFX sounds in a
    /// machine of its own, and there can only be one CPU at a time.
    /// </summary>
    [JSExport]
    public static string Build(string source)
    {
        var path = Path.Combine(Dropped, Path.GetFileName(source));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Sdk);
        s_machine?.Dispose();
        s_machine = null;
        try
        {
            var result = Path.GetExtension(path).Equals(".bas", StringComparison.OrdinalIgnoreCase)
                ? BasicCompiler.CompileFile(path, options).Assembly
                : M68kAssembler.AssembleFile(path, options);
            if (!result.Success)
                return string.Join("\n", result.Errors.Take(8).Select(e => $"{Path.GetFileName(e.File)}:{e.Line}: {e.Message}"));
            var program = Path.ChangeExtension(path, ".n68");
            File.WriteAllBytes(program, result.Output);
            return Path.GetFileName(program);
        }
        catch (Exception e)
        {
            return e.Message;
        }
        finally
        {
            NewMachine();
        }
    }

    /// <summary>Back to HD: NovaOS, started again.</summary>
    [JSExport]
    public static void ShowExamples()
    {
        if (s_machine is not { } m) return;
        m.Host.Mount(Examples);
        m.Host.BootPath = null;
        m.Reset();
    }

    /// <summary>
    /// Runs a program on HD ("examples/asm/overdrive/overdrive.n68"), in its own folder; an older link
    /// without the examples/ ("asm/overdrive/overdrive.n68") finds it there too. False if there is no such.
    /// </summary>
    [JSExport]
    public static bool RunExample(string path)
    {
        if (s_machine is not { } m) return false;
        var full = Path.GetFullPath(Path.Combine(Examples, path.TrimStart('/')));
        if (!File.Exists(full)) full = Path.GetFullPath(Path.Combine(Examples, "examples", path.TrimStart('/')));
        if (!full.StartsWith(Examples + "/", StringComparison.Ordinal) || !File.Exists(full)) return false;
        m.Host.Mount(Path.GetDirectoryName(full));
        m.Host.BootPath = Path.GetFileName(full);
        m.Reset();
        return true;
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
    public static void Reset(bool hard)
    {
        if (hard) s_machine?.HardReset();
        else s_machine?.Reset(soft: true);
    }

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
        // A program that draws its own pointer: the browser's is hidden over the picture
        if (m.Input.HidePointer != s_pointerHidden)
        {
            s_pointerHidden = m.Input.HidePointer;
            Pointer(s_pointerHidden);
        }
        // What the program asks of the picture tube (VID_CRT, SCREEN CRT)
        if (m.Video.CrtVersion != s_crtVersion)
        {
            s_crtVersion = m.Video.CrtVersion;
            Crt(m.Video.CrtMode, m.Video.CrtPercent);
            Frame(m.Video.FrameMode);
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
    [JSImport("crt", "main.js")]
    private static partial void Crt(int mode, [JSMarshalAs<JSType.Array<JSType.Number>>] int[] percent);

    [JSImport("frame", "main.js")]
    private static partial void Frame(int mode);

    [JSImport("pointer", "main.js")]
    private static partial void Pointer(bool hidden);

    [JSImport("audio", "main.js")]
    private static partial void Audio([JSMarshalAs<JSType.MemoryView>] Span<byte> samples);
}
