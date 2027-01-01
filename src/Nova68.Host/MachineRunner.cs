using System.Diagnostics;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Host;

/// <summary>
/// Runs the machine in its window until it is closed. Used by Nova68.Host, and by the
/// editor, which starts itself with --machine in a process of its own.
/// </summary>
public static class MachineRunner
{
    /// Usage: Nova68.Host [--rom file.rom] [--debug host:port] [program.n68 | source.s]
    /// The program's folder is mounted as a drive and the program is started by the ROM.
    /// A source file (.s or .bas) is assembled or compiled first, to a .n68 next to it.
    /// Without --rom the built-in system ROM is used. F12 resets; Cmd+S (Ctrl+S) saves a screenshot and Cmd+R (Ctrl+R)
    /// starts and stops a recording, Cmd+G (Ctrl+G) a GIF, in the pictures' and the films' folders (with Alt too while NovaOS runs);
    /// F5 saves the machine's state and F9 goes back to it (kept in a file for the program too); Shift+F5 starts and stops an
    /// input recording and Shift+F9 plays it again, exactly as it went (kept in a file too); Cmd+Q (Ctrl+Q) or closing the window quits (NovaOS asks first: HOST_POWER).
    /// With --debug the machine connects to the editor's debugger and starts paused.
    public static int Run(string[] args)
    {
        string? romPath = null, programPath = null, debugEndpoint = null;
        for (var i = 0; i < args.Length; i++)
        {
            if (args[i] == "--rom" && i + 1 < args.Length) romPath = args[++i];
            else if (args[i] == "--debug" && i + 1 < args.Length) debugEndpoint = args[++i];
            else if (programPath is null && !args[i].StartsWith("--")) programPath = args[i];
            else
            {
                Console.Error.WriteLine("Usage: Nova68.Host [--rom file.rom] [--debug host:port] [program.n68 | source.s]");
                return 1;
            }
        }

        using var machine = new Machine();
        machine.LoadRom(romPath is null ? SystemRom.Load() : File.ReadAllBytes(romPath));
        var sdk = Path.Combine(AppContext.BaseDirectory, "sdk");        // a program may ask for a source to be built (NovaOS does)
        machine.Host.Builder = (source, program) => Nova68.Basic.ProgramBuilder.Build(source, program, [sdk]);
        machine.Host.SongReader = (path, tune) => Nova68.Music.SongFiles.ToN68s(path, tune);   // songs of any kind, as .n68s
        machine.Host.SoundReader = (path, tune) => Nova68.Music.SoundFiles.Open(path, tune);                   // and MP3s, decoded here
        machine.Host.SongInfoReader = Nova68.Music.SongFiles.Info;
        machine.Host.Tracks = new Nova68.Music.TrackFiles();                      // tracker songs for NovaOS's tracker
        // tcp:// and tls:// connections for programs, each place asked about first (net.json keeps those always allowed)
        var netFile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Nova68", "net.json");
        var knownHosts = Path.Combine(Path.GetDirectoryName(netFile)!, "known_hosts");      // ssh:// too: the host keys trusted
        machine.Host.Net = new Nova68.Ssh.SftpPages(new NetPages(), knownHosts);   // NovaOS's browser's pages: Gemini, Gopher, FTP, SFTP
        machine.Host.PageViews = WebKitPages.Find();                              // … and web pages as they look, where the Mac's WebKit lays them out
        var links = new AskingLinks(new Nova68.Ssh.SshLinks(new NetLinks(), knownHosts), NetPermissions.Load(netFile));
        links.PermissionsChanged += () => links.Permissions.Save(netFile);
        machine.Host.Links = links;
        machine.Host.Archives = new Nova68.Archives.Archives();                    // zip, lha, tar … for NovaOS
        machine.Host.Printer = new Nova68.Printer.DotMatrixPrinter();             // printouts as PDF
        using var realDrive = new Nova68.Floppy.RealDrive();                      // a real disk drive: a Greaseweazle on a USB port
        machine.Host.RealDrive = realDrive;
        using var voice = new Nova68.Voice.ModernVoice();                         // SAY's modern voice, fetched when it is asked for
        machine.Host.Voice = voice;
        var title = "Nova 68";
        var name = title;       // the screenshots' and recordings' names start with it
        // An exported app: the game beside the machine starts at once
        if (programPath is null && ExportedGame.Find() is { } game)
        {
            machine.Host.Mount(game.Folder);
            machine.Host.BootPath = game.Program;
            title = name = game.Name;
        }
        else if (programPath is not null)
        {
            if (Prepare(programPath) is not { } full) return 1;
            machine.Host.Mount(Path.GetDirectoryName(full));
            machine.Host.BootPath = Path.GetFileName(full);
            name = Path.GetFileNameWithoutExtension(full);
            UseNovaOS(machine, full);
        }
        else
        {
            // No program: HD is the drive (NovaOS in HD/system, the examples in HD/examples)
            machine.Host.Mount(FindDrive() ?? Environment.CurrentDirectory);
        }
        machine.Reset();

        using var link = debugEndpoint is null ? null : DebugLink.Connect(debugEndpoint);
        var debugger = link is null ? null : new MachineDebugger(machine, link);
        debugger?.WatchApps();
        debugger?.SendStopped("start");

        using var window = new MachineWindow(title, 1280, 720);
        machine.Host.HostClipboard = new SdlClipboard();                         // text copied and pasted both ways with the computer
        var paused = false;
        using var audio = new AudioOutput(machine.Audio.SampleRate, machine.Audio.SamplesPerFrame);

        // The machine runs exactly 60 frames per second whatever the display's refresh rate.
        // The window is shown with vsync, and we catch up (at most 4 frames) if we fall behind.
        var frameTicks = Stopwatch.Frequency / (double)Timing.FrameRate;
        var clock = Stopwatch.StartNew();
        long framesRun = 0;
        var ahead = new SoundAhead();                           // frames of sound waiting to be played
        var crtVersion = machine.Video.CrtVersion;
        IRecording? recorder = null;
        var saving = new List<Task>();
        byte[]? state = null;                                   // the state F5 kept, for F9
        var rewind = new Rewind(machine);                       // a point every few frames, for F8
        InputTape? tape = null;                                 // Shift+F5's input recording, being made or played
        var aside = new InputDevice();                          // where the hands' input goes while it plays
        var rewound = false;                                    // F8 was held: on from where it went back to
        long rewindTick = 0;
        long shown = -1;                                        // the picture in the window (Machine.Pictures) …
        var still = false;                                      // … and the frame after it had the same
        if (debugger is not null) debugger.Rewind = rewind;     // (and for the debugger's Step Back)

        // F5, or the editor's debugger: the state kept, and in a file for the next time
        void SaveNow()
        {
            state = machine.SaveState();
            saving.Add(KeepState(window, state, name));
        }

        // F9: back to it, the picture and the clock with it
        void LoadNow()
        {
            EndTape();
            state ??= ReadState(name);
            if (state is null)
            {
                window.ShowNotice("no state saved yet: F5 saves one");
                return;
            }
            try
            {
                machine.LoadState(state);
                rewind.Take();                                  // (from outside: run again from before, it would not be)
                window.ShowNotice("back to the saved state", 3);
                window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
                audio.Clear();
                clock.Restart();
                framesRun = 0;
                debugger?.StateLoaded();
            }
            catch (InvalidDataException e)
            {
                window.ShowNotice(e.Message, 8);
                state = null;
            }
        }
        if (debugger is not null)
        {
            debugger.SaveStateRequested += SaveNow;
            debugger.LoadStateRequested += LoadNow;
        }

        // The machine changed from outside (reset, gone back, another program): a recording ends there (kept), a playing stops
        void EndTape()
        {
            if (tape is { Recording: true }) TapeNow();
            else tape?.Stop();
        }

        // Shift+F5: an input recording begun here, or ended and kept
        void TapeNow()
        {
            if (tape is { Recording: true })
            {
                tape.Stop();
                saving.Add(KeepTape(window, tape, name));
                return;
            }
            tape?.Stop();
            tape = InputTape.Record(machine);
            window.ShowNotice("recording the input: Shift+F5 ends it", 3);
        }

        // Shift+F9: the recording played from its start (the hands' input aside meanwhile), or, playing, stopped there
        void PlayNow()
        {
            if (tape is { Playing: true })
            {
                tape.Stop();
                window.ShowNotice("yours from here", 3);
                return;
            }
            if (tape is { Recording: true }) TapeNow();
            try
            {
                tape ??= ReadTape(name);
                if (tape is null)
                {
                    window.ShowNotice("no input recorded yet: Shift+F5 records it", 4);
                    return;
                }
                tape.Play(machine);
            }
            catch (InvalidDataException e)
            {
                window.ShowNotice(e.Message, 8);
                tape = null;
                return;
            }
            rewind.Take();
            window.ShowNotice($"playing the recording ({tape.Frames / (double)Timing.FrameRate:0.0} s): Shift+F9 stops it", 3);
            window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
            audio.Clear();
            clock.Restart();
            framesRun = 0;
            debugger?.StateLoaded();
        }

        // (Closing it is the machine's power button: a program that sees to the button itself, as NovaOS does, asks
        // first and switches the machine off; any other is closed at once)
        while (window.PollEvents(tape is { Playing: true } ? aside : machine.Input, machine.Host.RunsApps) is var action
            && (action != WindowAction.Quit || machine.Host.PressPower()) && !machine.Host.PoweredOff)
        {
            if (action == WindowAction.SaveState) SaveNow();
            if (action == WindowAction.LoadState) LoadNow();
            if (action == WindowAction.TapeInput) TapeNow();
            if (action == WindowAction.PlayTape) PlayNow();
            if (action == WindowAction.Screenshot)
                saving.Add(SaveScreenshot(window, machine, name));
            if (action is WindowAction.Record or WindowAction.RecordGif)
            {
                if (recorder is null) recorder = StartRecording(window, machine, name, action == WindowAction.RecordGif);
                else
                {
                    saving.Add(StopRecording(window, recorder));
                    recorder = null;
                }
            }
            if ((recorder?.Error ?? recorder?.Ended) is { } error)
            {
                window.ShowNotice($"the recording stopped: {error}", 10);
                saving.Add(StopRecording(window, recorder!));
                recorder = null;
            }
            saving.RemoveAll(t => t.IsCompleted);

            if (action == WindowAction.Drop && window.DroppedFile is { } dropped)
            {
                // A program dropped on the window: its folder becomes the drive, and it starts
                if (Prepare(dropped) is { } full)
                {
                    EndTape();
                    tape = null;
                    machine.Host.Mount(Path.GetDirectoryName(full));
                    machine.Host.BootPath = Path.GetFileName(full);
                    UseNovaOS(machine, full);
                    name = Path.GetFileNameWithoutExtension(full);
                    machine.Reset();
                    rewind.Clear();
                    clock.Restart();
                    framesRun = 0;
                }
                continue;
            }
            if (action is WindowAction.Reset or WindowAction.HardReset)
            {
                EndTape();
                if (action == WindowAction.HardReset) machine.HardReset();
                else machine.Reset(soft: true);
                rewind.Take();                                  // (from outside: run again from before, it would not be)
                clock.Restart();
                framesRun = 0;
            }

            if (debugger is not null)
            {
                debugger.Poll();
                if (debugger.Paused != paused)
                {
                    paused = debugger.Paused;
                    window.SetTitle(paused ? $"{title} – paused" : title);
                }
                if (paused)
                {
                    if (debugger.ScreenChanged || action is WindowAction.Reset or WindowAction.HardReset)
                    {
                        debugger.ScreenChanged = false;
                        window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
                    }
                    // When it carries on, it does so from now, without catching up
                    clock.Restart();
                    framesRun = 0;
                    Thread.Sleep(5);
                    continue;
                }
            }

            // A program that asks for a picture tube look (VID_CRT) gets it
            if (machine.Video.CrtVersion != crtVersion)
            {
                crtVersion = machine.Video.CrtVersion;
                window.SetProgramCrt(machine.Video.CrtMode, machine.Video.CrtPercent);
                window.SetProgramFrame(machine.Video.FrameMode);
            }

            // F8 held: back a point every other frame (twice as fast as it went), silent
            if (window.Rewinding && !paused)
            {
                var tick = (long)(clock.ElapsedTicks / frameTicks);
                if (!rewound)
                {
                    EndTape();
                    rewound = true;
                    rewindTick = tick;
                    audio.Clear();
                }
                if (tick - rewindTick >= 2)
                {
                    rewindTick = tick;
                    var more = rewind.Back();
                    window.ShowNotice(rewind.Stopped is { } why ? $"rewinding is off: {why}"
                        : more ? $"rewinding: {rewind.Seconds:0.0} s left" : "as far back as it goes", 2);
                    window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
                    debugger?.StateLoaded();
                }
                else
                    Thread.Sleep(1);
                continue;
            }
            if (rewound)
            {
                rewound = false;                                // on from here, without catching up
                clock.Restart();
                framesRun = 0;
            }

            // Paced by the sound card where there is one: frames are run while less than so many frames
            // of sound wait to be played, so that a frame that takes long (a window dragged in NovaOS, the
            // computer busy for a moment) is not heard, and the next ones catch up. When that was nearly not enough, a
            // frame more is kept for a while. Without one, by the clock.
            long due;
            if (audio.Working)
            {
                var spf = machine.Audio.SamplesPerFrame;
                var queued = audio.Queued;
                if (framesRun > 30) ahead.Saw((double)queued / spf, clock.Elapsed.TotalSeconds);
                else ahead.Restart();
                var missing = ahead.Frames * spf - queued;
                due = framesRun + Math.Clamp((missing + spf - 1) / spf, 0, 4);
            }
            else
            {
                due = (long)(clock.ElapsedTicks / frameTicks);
                if (due - framesRun > 4)
                    framesRun = due - 4;
            }

            var ran = false;
            for (; framesRun < due; framesRun++)
            {
                if (tape is { Playing: true } && !tape.BeginFrame())
                    window.ShowNotice("the recording is over: yours from here", 3);
                if (debugger is null) machine.RunFrame();
                else if (!debugger.RunFrame()) break; // stopped at a breakpoint
                tape?.EndFrame();
                rewind.Frame();
                audio.Push(machine.Audio.FrameSamples);
                recorder?.Add(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight,
                    machine.Audio.FrameSamples, window.Crt, window.Frame);
                ran = true;
            }
            window.SetRecording(recorder?.Length, recorder?.Label ?? "");
            window.SetPointerHidden(machine.Input.HidePointer);

            // A program wants to connect somewhere not yet allowed: asked, the machine waiting meanwhile
            if (links.NextQuestion() is { } question)
            {
                if (ran) window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight);
                var chosen = window.Ask("Nova 68: a connection", question.Text, ["Allow", "Always Allow", "Don't Allow"], enter: 0, escape: 2);
                links.Answer(question, chosen switch { 0 => NetAnswer.Allow, 1 => NetAnswer.AlwaysAllow, _ => NetAnswer.Deny });
                audio.Clear();
                clock.Restart();                                // (on from now, not catching up)
                framesRun = 0;
                continue;
            }

            // The same picture again is not shown again: nothing for the computer to do, until the next frame
            if (ran)
            {
                still = machine.Pictures == shown && !window.Stale;
                if (still) continue;
                window.Present(machine.Screen, machine.Video.ScreenWidth, machine.Video.ScreenHeight, same: machine.Pictures == shown);
                shown = machine.Pictures;
            }
            else
                Thread.Sleep(still ? 4 : 1);
        }

        // What is being recorded or saved is finished first, out of sight
        if (recorder is not null) saving.Add(StopRecording(window, recorder));
        if (saving.Any(t => !t.IsCompleted))
        {
            window.Hide();
            Task.WaitAll([.. saving]);
        }
        return 0;
    }

    // ── Screenshots and recordings ───────────────────────────────────

    /// <summary>The picture as the window shows it, as a PNG in the pictures' folder: larger with a tube or a monitor.</summary>
    private static Task SaveScreenshot(MachineWindow window, Machine machine, string name)
    {
        int w = machine.Video.ScreenWidth, h = machine.Video.ScreenHeight;
        var pixels = machine.Screen.AsSpan(0, w * h).ToArray();
        var (look, frame) = (window.Crt, window.Frame);
        var (sw, sh) = PictureComposer.SizeFor(w, h, frame is not null, look is null && frame is null ? 720 : 1080);
        var path = NewFile(Environment.SpecialFolder.MyPictures, name, ".png");
        window.Flash();
        return Task.Run(() =>
        {
            try
            {
                using var composer = new PictureComposer();
                File.WriteAllBytes(path, PictureComposer.Png(composer.Compose(pixels, w, h, look, frame, sw, sh)));
                window.ShowNotice($"saved {Path.GetFileName(path)}");
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                window.ShowNotice($"could not save the screenshot: {e.Message}", 10);
            }
        });
    }

    // A movie: as the window shows it, at about 720 rows. A GIF: the machine's own pixels (256 colours
    // leave no room for the tube or a monitor), at about 360 rows, which a web page shows as it is
    private static IRecording? StartRecording(MachineWindow window, Machine machine, string name, bool gif)
    {
        int sw = machine.Video.ScreenWidth, sh = machine.Video.ScreenHeight;
        try
        {
            IRecording recorder;
            if (gif)
            {
                var (w, h) = PictureComposer.SizeFor(sw, sh, false, 360);
                recorder = new GifRecorder(NewFile(Environment.SpecialFolder.MyPictures, name, ".gif"), w, h);
            }
            else
            {
                var (w, h) = PictureComposer.SizeFor(sw, sh, window.Frame is not null);
                recorder = new Recorder(NewFile(Environment.SpecialFolder.MyVideos, name, ".mov"), w, h, machine.Audio.SampleRate);
            }
            window.SetRecording(TimeSpan.Zero, recorder.Label);
            return recorder;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            window.ShowNotice($"could not record: {e.Message}", 10);
            return null;
        }
    }

    private static Task StopRecording(MachineWindow window, IRecording recorder)
    {
        window.SetRecording(null);
        window.ShowNotice("saving the recording…", 3600);
        return Task.Run(async () =>
        {
            try
            {
                var file = await recorder.StopAsync();
                window.ShowNotice(recorder.Error is { } e ? $"the recording could not be saved: {e}"
                    : $"saved {Path.GetFileName(file)}" + (recorder.Ended is { } why ? $" (stopped: {why})" : ""), 8);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                window.ShowNotice($"the recording could not be saved: {e.Message}", 10);
            }
        });
    }

    // ── Saved states ─────────────────────────────────────────────────

    /// <summary>Where a program's state is kept between runs: Nova68/States beside the settings, by its name.</summary>
    private static string StateFile(string name) =>
        Path.Combine(Path.GetDirectoryName(CrtSettings.File)!, "States",
            string.Concat(name.Select(c => Path.GetInvalidFileNameChars().Contains(c) ? '-' : c)) + ".n68state");

    private static Task KeepState(MachineWindow window, byte[] state, string name)
    {
        window.ShowNotice("state saved: F9 goes back to it", 3);
        return Task.Run(() =>
        {
            try
            {
                var file = StateFile(name);
                Directory.CreateDirectory(Path.GetDirectoryName(file)!);
                SafeFile.WriteAllBytes(file, state);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        });
    }

    private static string TapeFile(string name) => Path.ChangeExtension(StateFile(name), InputTape.Extension);

    private static Task KeepTape(MachineWindow window, InputTape tape, string name)
    {
        window.ShowNotice($"input recorded ({tape.Frames / (double)Timing.FrameRate:0.0} s): Shift+F9 plays it", 4);
        return Task.Run(() =>
        {
            try
            {
                var file = TapeFile(name);
                Directory.CreateDirectory(Path.GetDirectoryName(file)!);
                SafeFile.WriteAllBytes(file, tape.Save());
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        });
    }

    private static InputTape? ReadTape(string name)
    {
        try { return File.Exists(TapeFile(name)) ? InputTape.Load(File.ReadAllBytes(TapeFile(name))) : null; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    private static byte[]? ReadState(string name)
    {
        try { return File.Exists(StateFile(name)) ? File.ReadAllBytes(StateFile(name)) : null; }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    /// <summary>A new file in a "Nova 68" folder among the user's pictures or films: the program's name and the time.</summary>
    private static string NewFile(Environment.SpecialFolder kind, string name, string extension)
    {
        var root = Environment.GetFolderPath(kind);
        if (string.IsNullOrEmpty(root)) root = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        var folder = Path.Combine(root, "Nova 68");
        Directory.CreateDirectory(folder);
        var safe = string.Concat(name.Select(c => Path.GetInvalidFileNameChars().Contains(c) || c is ':' or '/' or '\\' ? '-' : c)).Trim();
        var stem = $"{(safe.Length > 0 ? safe : "Nova 68")} {DateTime.Now:yyyy-MM-dd HH.mm.ss}";
        var path = Path.Combine(folder, stem + extension);
        for (var i = 2; File.Exists(path) || File.Exists(Path.ChangeExtension(path, ".mp4")); i++)
            path = Path.Combine(folder, $"{stem} ({i}){extension}");
        return path;
    }

    /// <summary>A program to run: a .n68 as it is, a .s or .bas built to a .n68 beside it. Null if it cannot be.</summary>
    /// <summary>
    /// An app runs in NovaOS: the ROM starts NovaOS for an .app, and NovaOS opens it. Its folder is the
    /// drive; when it has no system folder, NovaOS comes from a copy of HD's (its programs and apps), made
    /// for this run, so that what NovaOS keeps stays out of HD.
    /// </summary>
    private static void UseNovaOS(Machine machine, string program)
    {
        machine.Host.SystemFolder = null;
        if (!program.EndsWith(".app", StringComparison.OrdinalIgnoreCase)) return;
        if (Directory.Exists(Path.Combine(Path.GetDirectoryName(program)!, "system"))) return;
        if (FindDrive() is not { } drive || !File.Exists(Path.Combine(drive, "system", "novaos.n68"))) return;
        var copy = Path.Combine(Path.GetTempPath(), $"nova68-system-{Environment.ProcessId}");
        Directory.CreateDirectory(Path.Combine(copy, "apps"));
        File.Copy(Path.Combine(drive, "system", "novaos.n68"), Path.Combine(copy, "novaos.n68"), overwrite: true);
        foreach (var app in Directory.GetFiles(Path.Combine(drive, "system", "apps"), "*.app"))
            File.Copy(app, Path.Combine(copy, "apps", Path.GetFileName(app)), overwrite: true);
        machine.Host.SystemFolder = copy;
    }

    private static string? Prepare(string programPath)
    {
        var full = Path.GetFullPath(programPath);
        if (!File.Exists(full))
        {
            Console.Error.WriteLine($"The program does not exist: {full}");
            return null;
        }
        var ext = Path.GetExtension(full).ToLowerInvariant();
        if (ext is ".s" or ".bas")
        {
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(AppContext.BaseDirectory, "sdk"));
            var result = ext == ".bas"
                ? Nova68.Basic.BasicCompiler.CompileFile(full, options).Assembly
                : M68kAssembler.AssembleFile(full, options);
            foreach (var e in result.Errors)
                Console.Error.WriteLine(e);
            if (!result.Success)
                return null;
            var app = result.Output.Length >= 32 && result.Output[28] == 'N' && result.Output[29] == 'A'
                && result.Output[30] == 'P' && result.Output[31] == 'P';
            full = Path.ChangeExtension(full, app ? ".app" : ".n68");
            File.WriteAllBytes(full, result.Output);
            Console.WriteLine($"{Path.GetFileName(full)}: text {result.TextSize}, data {result.DataSize}, bss {result.BssSize} bytes");
        }
        else if (ext is not (".n68" or ".app"))
        {
            Console.Error.WriteLine($"Not a program: {full}");
            return null;
        }
        return full;
    }

    /// <summary>The drive, HD, beside Nova 68 or in a folder above it.</summary>
    private static string? FindDrive()
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
            if (Directory.Exists(Path.Combine(dir.FullName, "HD")))
                return Path.Combine(dir.FullName, "HD");
        return null;
    }
}
