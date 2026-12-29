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
    private const string Server = "Server";        // the server's drive, in HD's top (when the server has one)

    private static ServerFolder? s_server;
    private static AskingLinks? s_links;                // programs' connections, through the server's relay (if it has one)
    private static NetPages? s_pages;                   // the browser's pages (Gemini, Gopher, FTP), through it too
    private static NetQuestion? s_asking;               // the place the person is being asked about

    private static Machine? s_machine;
    private static Rewind? s_rewind;                    // a point every few frames, to go back to
    private static string s_running = "NovaOS";         // what runs: a saved state is kept for it
    private static int s_sampleRate;
    private static byte[] s_rgba = [];
    private static int s_crtVersion = -1;
    private static bool s_pointerHidden;

    // The drive kept in the browser (IndexedDB, through the page): what differs from hd.dat
    private static readonly HashSet<string> s_original = new(StringComparer.Ordinal);    // what hd.dat holds
    private static Dictionary<string, (long Size, DateTime Time)>? s_kept;              // the drive as last kept
    private static int s_changesSeen;                                                   // the machine's Host.Changes
    private static long s_frames;
    private static long s_shown = -1;                                // the picture on the page (Machine.Pictures) …
    private static int s_same;                                       // … and the frames since that had the same
    private static long s_keepAt;                                                       // the frame to keep it at; 0: nothing to keep

    public static void Main() { }

    // ── From the page ─────────────────────────────────────────────────

    /// <summary>
    /// Unpacks HD (a zip: NovaOS and the examples) and the include files. Then the page gives back
    /// what this browser kept of the drive (<see cref="Restore"/>), and starts the machine (<see cref="Start"/>).
    /// </summary>
    [JSExport]
    public static void Unpack(byte[] examples, byte[] sdk)
    {
        Unzip(examples, Examples);
        Unzip(sdk, Sdk);
        s_original.Clear();
        s_original.UnionWith(Scan().Keys);
    }

    /// <summary>
    /// One thing this browser kept of the drive, put back over HD: a file ("file", its bytes and
    /// time in ms), a folder made ("dir", the path ending in /), or something of HD's that was
    /// deleted ("gone"). The page gives the gone first, then the folders, then the files.
    /// </summary>
    [JSExport]
    public static void Restore(string path, string kind, byte[] data, double time)
    {
        try
        {
            var full = Path.GetFullPath(Path.Combine(Examples, path));
            if (!full.StartsWith(Examples + "/", StringComparison.Ordinal)) return;
            if (path == Server || path.StartsWith(Server + "/", StringComparison.Ordinal)) return;    // (the server's, if it has one)
            switch (kind)
            {
                case "gone":
                    if (Directory.Exists(full)) Directory.Delete(full, recursive: true);
                    else if (File.Exists(full)) File.Delete(full);
                    break;
                case "dir":
                    if (File.Exists(full.TrimEnd('/'))) File.Delete(full.TrimEnd('/'));
                    Directory.CreateDirectory(full);
                    break;
                case "file":
                    if (Directory.Exists(full)) Directory.Delete(full, recursive: true);
                    Directory.CreateDirectory(Path.GetDirectoryName(full)!);
                    File.WriteAllBytes(full, data);
                    File.SetLastWriteTimeUtc(full, DateTimeOffset.FromUnixTimeMilliseconds((long)time).UtcDateTime);
                    break;
            }
        }
        // (a record that is not as it should be is passed over: the rest still comes back)
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException) { }
    }

    /// <summary>
    /// The server has a drive of its own (at <paramref name="url"/>, listed by Caddy's browse): it is a
    /// folder of HD, Server, fetched as it is used. Written through the server's relay (relay/drive/)
    /// when it lets this page (<paramref name="write"/>: "yes"; "password": when it is given,
    /// <see cref="ServerWritable"/>; else read only). Not kept in the browser: the server keeps it.
    /// </summary>
    [JSExport]
    public static void UseServer(string url, string write)
    {
        var root = Path.Combine(Examples, Server);
        if (Directory.Exists(root)) Directory.Delete(root, recursive: true);      // (one this browser made itself: the server's wins)
        s_server = new ServerFolder(root, url, FetchSync, SendToServer, "relay/drive/") { Writable = write == "yes", Told = DriveSay };
        ServerWritable(write == "yes", write == "password");
        s_server.Fetch(root);
    }

    /// <summary>The server's drive written from now on (its password given), or no longer (<paramref name="password"/>:
    /// one may be given).</summary>
    [JSExport]
    public static void ServerWritable(bool on, bool password)
    {
        if (s_server is null) return;
        s_server.Writable = on;
        s_server.ReadOnlyWhy = on ? null : password
            ? "The Server folder is read only until its password is given: Your drive, under the machine."
            : "The Server folder is read only on this server (its owner lets the page write there with NOVA68_DRIVE_WRITE).";
    }

    // A change to the server's drive, waited for: the page answers its status in its first two bytes
    private static (int Status, byte[] Body) SendToServer(string method, string url, byte[]? body)
    {
        var answer = DriveSend(method, url, body ?? []);
        return answer is { Length: >= 2 } ? (answer[0] << 8 | answer[1], answer[2..]) : (0, []);
    }

    /// <summary>
    /// The server has a relay (Nova68.Relay, at the WebSocket address <paramref name="url"/>, which ends in
    /// "relay/"; "": it has none, and only links through a server they name can be made): programs'
    /// connections go through it, each place asked about first (those always allowed were kept by the
    /// page: <paramref name="permissions"/>, as <see cref="NetPermissions.ToJson"/> writes them), and
    /// NovaOS's browser fetches its pages through it.
    /// </summary>
    [JSExport]
    public static void UseRelay(string url, string permissions)
    {
        s_links = new AskingLinks(new WebLinks(url), NetPermissions.FromJson(permissions));
        s_links.PermissionsChanged += () => KeepNet(s_links.Permissions.ToJson());
        if (url.Length > 0) s_pages = new NetPages(new RelayConnector(url + "connect"));
        if (s_machine is not null)
        {
            s_machine.Host.Links = s_links;
            s_machine.Host.Net = s_pages;
        }
    }

    /// <summary>The person's answer to <see cref="AskNet"/>: 0 allow, 1 always allow, else not.</summary>
    [JSExport]
    public static void Answered(int choice)
    {
        if (s_asking is not { } question || s_links is null) return;
        s_asking = null;
        s_links.Answer(question, choice switch { 0 => NetAnswer.Allow, 1 => NetAnswer.AlwaysAllow, _ => NetAnswer.Deny });
    }

    // The relay's WebSocket events, for WebLinks
    [JSExport] public static void LinkOpened(int id) => WebLinks.Opened(id);
    [JSExport] public static void LinkFailed(int id, int error) => WebLinks.Failed(id, error);
    [JSExport] public static void LinkData(int id, byte[] data) => WebLinks.Data(id, data);
    [JSExport] public static void LinkClosed(int id) => WebLinks.Closed(id);

    /// <summary>Starts the machine, with the sound at this rate.</summary>
    [JSExport]
    public static void Start(int sampleRate)
    {
        s_kept = Scan();
        s_sampleRate = sampleRate;
        NewMachine();
        ShowExamples();
    }

    private static void Unzip(byte[] data, string folder)
    {
        Directory.CreateDirectory(folder);
        using var zip = new ZipArchive(new MemoryStream(data), ZipArchiveMode.Read);
        zip.ExtractToDirectory(folder, overwriteFiles: true);

        // A zip's times are its maker's clock, which is read here as this browser's own: west of where
        // it was made they are ahead of now, and a program would look newer than its source changed
        // after it (and the old program run). Then all go back as much, the newest now.
        var files = new DirectoryInfo(folder).GetFiles("*", SearchOption.AllDirectories);
        var ahead = files.Length == 0 ? TimeSpan.Zero : files.Max(f => f.LastWriteTimeUtc) - DateTime.UtcNow;
        if (ahead > TimeSpan.Zero)
            foreach (var f in files) f.LastWriteTimeUtc -= ahead;
    }

    private static void NewMachine()
    {
        s_machine = new Machine(s_sampleRate);
        s_rewind = new Rewind(s_machine, budget: 96L << 20);
        s_crtVersion = -1;
        s_shown = -1;
        s_changesSeen = 0;
        s_machine.LoadRom(SystemRom.Load());
        s_machine.Host.Builder = (source, program) => ProgramBuilder.Build(source, program, [Sdk]);   // NovaOS builds Basic programs
        s_machine.Host.SongReader = (path, tune) => Nova68.Music.SongFiles.ToN68s(path, tune);                   // and plays songs of any kind
        s_machine.Host.SoundReader = (path, tune) => Nova68.Music.SoundFiles.Open(path, tune);                                    // and MP3s, decoded here
        s_machine.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
        s_machine.Host.Tracks = new Nova68.Music.TrackFiles();                                       // tracker songs for NovaOS's tracker
        s_machine.Host.Archives = new Nova68.Archives.Archives();                                    // zip, lha, tar … for NovaOS
        s_machine.Host.Printer = new Nova68.Printer.DotMatrixPrinter();                              // printouts as PDF
        s_machine.Host.Remote = s_server;                                                            // the server's drive
        s_machine.Host.Links = s_links;                                                              // its relay: tcp:// and tls://
        s_machine.Host.Net = s_pages;                                                                // … and the browser's pages
        s_machine.Host.HostClipboard = s_clipboard;                                                  // text copied and pasted with the computer
    }

    private static readonly PageClipboard s_clipboard = new();

    /// <summary>
    /// The computer's clipboard as the page can have it: the text last pasted into the page (Cmd+V, or
    /// read as the page came back, where it may), and what the machine copies handed to the page to put there.
    /// </summary>
    private sealed class PageClipboard : IClipboard
    {
        public string? Text;

        public string? GetText() => Text;

        public void SetText(string text)
        {
            Text = text;
            ClipboardOut(text);
        }
    }

    /// <summary>The computer's clipboard, as the page was given it (pasted): what the machine's programs paste.</summary>
    [JSExport]
    public static void ClipboardIn(string text) => s_clipboard.Text = text;

    /// <summary>Text copied in the machine, for the page to put on the computer's clipboard.</summary>
    [JSImport("clipboardOut", "main.js")]
    private static partial void ClipboardOut(string text);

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
        s_machine?.Dispose();             // (its files closed, what was written in them there)
        s_machine = null;
        KeepDrive();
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
        s_rewind?.Clear();
        s_running = "NovaOS";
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
        s_rewind?.Clear();
        s_running = Path.GetRelativePath(Examples, full).Replace('\\', '/');
        (s_ran, s_over) = (false, 0);
        return true;
    }

    // The ROM's stack while a program runs, 0 when none does (sv_exitsp in rom/nova68.s)
    private const uint ProgramRuns = 0x0414;
    private static bool s_ran;
    private static int s_over;

    /// <summary>
    /// Whether the program <see cref="RunExample"/> started has ended, and the ROM's list of files is back: a game's page
    /// then offers to play it again. (Between programs that start others, a frame or two without one is not an end.)
    /// </summary>
    [JSExport]
    public static bool Ended()
    {
        if (s_machine is not { } m) return false;
        if (m.Bus.Read32(ProgramRuns) != 0) (s_ran, s_over) = (true, 0);
        else if (s_ran) s_over++;
        return s_over >= 10;
    }

    /// <summary>A file the user opened, kept for <see cref="RunDropped"/>; the first call clears the old ones.</summary>
    [JSExport]
    public static void AddFile(string name, byte[] data, bool first)
    {
        if (first && Directory.Exists(Dropped)) Directory.Delete(Dropped, true);
        Directory.CreateDirectory(Dropped);
        File.WriteAllBytes(Path.Combine(Dropped, Path.GetFileName(name)), data);
    }

    /// <summary>The program a link holds (<c>#share=…</c>, File → Share as a Link in the editor): the name of the one to
    /// run, or "" if the link holds none (or is not whole).</summary>
    [JSExport]
    public static string SharedName(string link)
    {
        try { return Path.GetFileName(ShareLink.Unpack(link)[0].Path); }
        catch (InvalidDataException) { return ""; }
    }

    /// <summary>
    /// The program a link holds, unpacked where an opened one goes (its drive when it runs, <see cref="RunDropped"/>),
    /// and kept on HD too, in <c>Shared/</c> its name, to be read and changed in NovaOS. Returns the name of the one to
    /// run (a .bas or .s, for the page to build, or a .n68), or "!" and why it cannot be.
    /// </summary>
    [JSExport]
    public static string OpenShared(string link)
    {
        List<(string Path, byte[] Data)> files;
        try { files = ShareLink.Unpack(link); }
        catch (InvalidDataException e) { return "!" + e.Message; }
        var main = files[0].Path;
        if (main.Contains('/') || !(main.EndsWith(".bas", StringComparison.OrdinalIgnoreCase) || main.EndsWith(".s", StringComparison.OrdinalIgnoreCase)
            || main.EndsWith(".n68", StringComparison.OrdinalIgnoreCase)))
            return "!it holds no program to run";
        try
        {
            if (Directory.Exists(Dropped)) Directory.Delete(Dropped, true);
            var shared = Path.Combine(Examples, "Shared", Path.GetFileNameWithoutExtension(main));
            foreach (var (path, data) in files)
                foreach (var root in new[] { Dropped, shared })
                {
                    var to = Path.Combine(root, path);
                    Directory.CreateDirectory(Path.GetDirectoryName(to)!);
                    File.WriteAllBytes(to, data);
                }
            KeepDrive();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            return "!" + e.Message;
        }
        return main;
    }

    /// <summary>Runs a program among the opened files, with them as its drive.</summary>
    [JSExport]
    public static void RunDropped(string program)
    {
        if (s_machine is not { } m) return;
        m.Host.Mount(Dropped);
        m.Host.BootPath = Path.GetFileName(program);
        m.Reset();
        s_rewind?.Clear();
        s_running = "dropped/" + Path.GetFileName(program);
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
            if (m.Host.PoweredOff) m.HardReset();       // (switched off by its program, NovaOS's Shut Down: a page has no window to close, so it is switched on again)
            s_rewind?.Frame();
            s_frames++;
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
        if (m.Pictures != s_shown || ++s_same >= 30) Present(m);     // (the same again: shown twice a second only)
        NoteChanges(m);
        // A program wants to connect somewhere not yet allowed: the page asks (the machine goes on)
        if (s_asking is null && s_links?.NextQuestion() is { } question)
        {
            s_asking = question;
            AskNet(question.Text);
        }
        if (s_keepAt != 0 && s_frames >= s_keepAt) KeepDrive();
    }

    // ── Going back: rewinding, and saved states ───────────────────────

    /// <summary>
    /// Rewinding (the page calls it every other frame while its button or F8 is held): back a point,
    /// the picture shown → the seconds it can still go back, or −1 when it is as far back as it goes.
    /// </summary>
    [JSExport]
    public static double RewindStep()
    {
        if (s_machine is not { } m || s_rewind is not { } rewind) return -1;
        var more = rewind.Back();
        Present(m);
        return more ? rewind.Seconds : -1;
    }

    /// <summary>What runs, as a name its saved state is kept under ("NovaOS", "examples/asm/overdrive/overdrive.n68" …).</summary>
    [JSExport]
    public static string Running() => s_running;

    /// <summary>The machine's state now, everything in it, for the page to keep (F5's on the computer).</summary>
    [JSExport]
    public static byte[] SaveState() => s_machine?.SaveState() ?? [];

    /// <summary>Back to a state the page kept → "" if it is so, else why not (another version's state).</summary>
    [JSExport]
    public static string LoadState(byte[] state)
    {
        if (s_machine is not { } m) return "The machine is not running.";
        try
        {
            m.LoadState(state);
        }
        catch (InvalidDataException e)
        {
            return e.Message;
        }
        Present(m);
        return "";
    }

    // ── The drive kept in the browser ─────────────────────────────────

    /// <summary>The drive changed: kept a second later (once a second at most, for a program that writes all the time).</summary>
    private static void NoteChanges(Machine m)
    {
        if (m.Host.Changes == s_changesSeen) return;
        s_changesSeen = m.Host.Changes;
        if (s_keepAt == 0) s_keepAt = s_frames + 60;
    }

    /// <summary>
    /// Keeps what changed on the drive since last time (a second after the machine changed it, and
    /// when the page is hidden or left, or a program is built): the files written, the folders made,
    /// and what of HD's is gone, each given to the page for IndexedDB; what was made and is gone
    /// again is forgotten. A file a program has open is kept as far as it has written it.
    /// </summary>
    [JSExport]
    public static void KeepDrive()
    {
        if (s_kept is not { } kept) return;
        s_keepAt = 0;
        s_machine?.Host.Flush();
        Dictionary<string, (long Size, DateTime Time)> now;
        try
        {
            now = Scan();
        }
        catch (IOException)
        {
            s_keepAt = s_frames + 60;                            // tried again a second later
            return;
        }
        List<string>? unread = null;
        foreach (var (path, entry) in now)
        {
            if (kept.TryGetValue(path, out var was) && was == entry) continue;
            if (path.EndsWith('/'))
            {
                if (s_original.Contains(path)) Forget(path);     // a folder of HD's made again: no longer gone
                else Keep(path, "dir", [], 0);
                continue;
            }
            byte[] data;
            try
            {
                data = File.ReadAllBytes(Path.Combine(Examples, path));
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                (unread ??= []).Add(path);
                continue;
            }
            Keep(path, "file", data, new DateTimeOffset(entry.Time).ToUnixTimeMilliseconds());
        }
        foreach (var path in kept.Keys)
        {
            if (now.ContainsKey(path)) continue;
            if (s_original.Contains(path)) Keep(path, "gone", [], 0);
            else Forget(path);
        }
        if (unread is not null)
        {
            // A file that could not be read: as it was kept before, and tried again a second later
            foreach (var path in unread)
                if (kept.TryGetValue(path, out var was)) now[path] = was;
                else now.Remove(path);
            s_keepAt = s_frames + 60;
        }
        s_kept = now;
    }

    /// <summary>The drive as it is: each file's size and time, each folder (its path ending in /), relative to HD;
    /// the server's drive left out (it is the server's to keep).</summary>
    private static Dictionary<string, (long Size, DateTime Time)> Scan()
    {
        var found = new Dictionary<string, (long Size, DateTime Time)>(StringComparer.Ordinal);
        void Walk(DirectoryInfo folder)
        {
            foreach (var info in folder.EnumerateFileSystemInfos())
            {
                var path = Path.GetRelativePath(Examples, info.FullName).Replace('\\', '/');
                if (info is FileInfo file) found[path] = (file.Length, file.LastWriteTimeUtc);
                else if (s_server is null || path != Server)
                {
                    found[path + "/"] = (-1, default);
                    Walk((DirectoryInfo)info);
                }
            }
        }
        Walk(new DirectoryInfo(Examples));
        return found;
    }

    /// <summary>The whole drive as a zip, to download.</summary>
    [JSExport]
    public static byte[] DriveZip()
    {
        KeepDrive();
        using var zip = new MemoryStream();
        using (var archive = new ZipArchive(zip, ZipArchiveMode.Create, leaveOpen: true))
            foreach (var path in Scan().Keys.Order(StringComparer.Ordinal))              // (not the server's drive)
                if (path.EndsWith('/')) archive.CreateEntry(path);
                else archive.CreateEntryFromFile(Path.Combine(Examples, path), path, CompressionLevel.Fastest);
        return zip.ToArray();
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
        s_shown = m.Pictures;
        s_same = 0;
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

    [JSImport("askNet", "main.js")]
    private static partial void AskNet(string text);

    [JSImport("keepNet", "main.js")]
    private static partial void KeepNet(string json);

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

    /// <summary>Something of the drive for IndexedDB: "file" (its bytes, valid only during the call, and time), "dir" or "gone".</summary>
    [JSImport("keep", "main.js")]
    private static partial void Keep(string path, string kind, [JSMarshalAs<JSType.MemoryView>] Span<byte> data, double time);

    /// <summary>A URL fetched while the machine waits (the server's drive): a folder's listing as JSON, or a file's bytes; null if there is none.</summary>
    [JSImport("fetchSync", "main.js")]
    [return: JSMarshalAs<JSType.Array<JSType.Number>>]
    private static partial byte[]? FetchSync(string url, bool listing);

    /// <summary>A change sent to the server's drive, waited for (with its password, if the page has one): its
    /// status in two bytes, then what it answered.</summary>
    [JSImport("driveSend", "main.js")]
    [return: JSMarshalAs<JSType.Array<JSType.Number>>]
    private static partial byte[] DriveSend(string method, string url, [JSMarshalAs<JSType.MemoryView>] Span<byte> body);

    /// <summary>Said under the machine: why a change to the server's drive was not made.</summary>
    [JSImport("driveSay", "main.js")]
    private static partial void DriveSay(string text);

    /// <summary>Something of the drive IndexedDB no longer needs to keep.</summary>
    [JSImport("forget", "main.js")]
    private static partial void Forget(string path);
}
