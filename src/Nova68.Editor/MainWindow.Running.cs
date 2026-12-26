using Avalonia.Platform.Storage;
using Nova68.Assembler;
using Nova68.Core;

namespace Nova68.Editor;

// The program in front built and run, shared as a link, and exported as an app.
public sealed partial class MainWindow
{
    // ── Building and running ─────────────────────────────────────────

    /// <summary>
    /// File → Share as a Link: the program in front, as it is in the editor, and the files it reads beside it, packed
    /// into a link that opens it in Nova 68 in the browser and runs it (ShareLink). It must build, and be a program
    /// (an app opens in NovaOS): checked first. Copied to the clipboard, or opened in the browser.
    /// </summary>
    private async Task ShareAsLink()
    {
        try
        {
            if (Active is not { } doc)
            {
                AddMessage("Open a program to share it as a link.", Msg.Dim);
                return;
            }
            var text = doc.Editor.Document.Text;
            var name = doc.Name;
            var basic = doc.Basic;
            var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, name));
            var built = await Task.Run(() =>
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Builder.SdkPath);
                return basic ? Nova68.Basic.BasicCompiler.CompileText(text, path, options).Assembly : M68kAssembler.AssembleText(text, path, options);
            });
            if (!built.Success)
            {
                AddMessage($"{name} has errors, and a link shares a program that builds: F7 shows them.", Msg.Error);
                return;
            }
            if (Builder.IsApp(built.Output))
            {
                AddMessage($"{name} is an app, which NovaOS opens in a window; a link runs a program. Share its folder instead (File → Export as App makes it one to give away).", Msg.Error);
                return;
            }
            var outside = new List<string>();
            var found = doc.Path is null ? [] : ShareLink.FilesOf(path, text, outside);
            if (await Dialogs.Share(this, name, System.Text.Encoding.UTF8.GetBytes(text), found, outside) is not var (link, action)) return;
            var files = ShareLink.Unpack(link).Count;
            var what = files == 1 ? name : $"{name} and {files - 1} file{(files == 2 ? "" : "s")}";
            if (action == 0 && Clipboard is { } clipboard)
            {
                await Avalonia.Input.Platform.ClipboardExtensions.SetTextAsync(clipboard, link);
                AddMessage(FormattableString.Invariant($"A link to {what} is on the clipboard ({link.Length:N0} characters): it opens in Nova 68 in the browser and runs there."), Msg.Ok);
            }
            else if (action == 1)
            {
                await OpenUrl(link);
                AddMessage(FormattableString.Invariant($"{what}, opened in Nova 68 in the browser from its link ({link.Length:N0} characters)."), Msg.Ok);
            }
        }
        catch (Exception e)                             // (said, never lost)
        {
            AddMessage($"Cannot make the link: {e.Message}", Msg.Error);
        }
    }

    /// <summary>File → Export as App…: builds the program and makes an app of it for this computer.</summary>
    /// <summary>
    /// Build → Pack the Program: built, then packed beside it as name-packed.n68 (ProgramPacker: an unpacker in front of
    /// it squeezed, as Atomik and Pack-Ice did), with the sizes before and after. An app is not packed: NovaOS loads
    /// those itself; nor one that would not get smaller.
    /// </summary>
    private async Task PackProgram()
    {
        if (await Build(run: false) is not { } program) return;
        try
        {
            var bytes = await File.ReadAllBytesAsync(program);
            var name = System.IO.Path.GetFileName(program);
            if (Builder.IsApp(bytes))
            {
                AddMessage($"{name} is an app, which NovaOS loads itself: only a program (.n68) is packed.", Msg.Error);
                return;
            }
            var packed = await Task.Run(() => ProgramPacker.Pack(bytes));
            var share = FormattableString.Invariant($"{bytes.Length:N0} bytes, packed {packed.Length:N0} ({100.0 * packed.Length / bytes.Length:0} %)");
            if (packed.Length >= bytes.Length)
            {
                AddMessage($"{name}: {share}: not smaller, so not written.", Msg.Warning);
                return;
            }
            var to = System.IO.Path.Combine(System.IO.Path.GetDirectoryName(program)!, System.IO.Path.GetFileNameWithoutExtension(program) + "-packed.n68");
            await File.WriteAllBytesAsync(to, packed);
            AddMessage($"{name}: {share}: {System.IO.Path.GetFileName(to)} beside it, which unpacks itself as it starts.", Msg.Ok);
        }
        catch (Exception e) when (e is IOException or InvalidDataException or UnauthorizedAccessException)
        {
            AddMessage($"Not packed: {e.Message}", Msg.Error);
        }
    }

    private async Task ExportApp()
    {
        if (await Build(run: false) is not { } program) return;
        var name = System.IO.Path.GetFileNameWithoutExtension(program);
        name = name.Length > 0 ? char.ToUpperInvariant(name[0]) + name[1..] : "Game";
        var file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Export as App",
            SuggestedFileName = OperatingSystem.IsMacOS() ? name + ".app" : name,
        });
        if (file?.TryGetLocalPath() is not { } chosen) return;
        name = System.IO.Path.GetFileNameWithoutExtension(chosen);
        if (OperatingSystem.IsMacOS() && name.EndsWith(".app", StringComparison.OrdinalIgnoreCase)) name = name[..^4];
        var folder = System.IO.Path.GetDirectoryName(chosen)!;
        AddMessage($"Exporting {name}…", Msg.Dim);
        try
        {
            var (app, data) = await Task.Run(() => Exporter.Export(program, name, folder));
            AddMessage($"Exported to {app}", Msg.Ok);
            AddMessage(data.Count == 0 ? "With the program only (its pictures and sounds are inside it)."
                : $"With the files it reads: {string.Join(", ", data)}", Msg.Dim);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidOperationException)
        {
            AddMessage($"Cannot export: {e.Message}", Msg.Error);
        }
    }

    // The program on a web page of its own, as a zip (for itch.io), with the files it reads
    private async Task ExportWeb()
    {
        if (await Build(run: false) is not { } program) return;
        if (Builder.IsApp(await File.ReadAllBytesAsync(program)))
        {
            AddMessage($"{System.IO.Path.GetFileName(program)} is an app, which runs in NovaOS's windows: only a program (.n68) has a page of its own.", Msg.Error);
            return;
        }
        if (Nova68.Host.WebExport.FindWebBuild() is not { } web)
        {
            AddMessage("Nova 68 for the browser is not here: dotnet publish src/Nova68.Web -c Release makes it (with the wasm-tools workload), "
                + "or put the web release's folder beside Nova 68 as web.", Msg.Error);
            return;
        }
        var name = System.IO.Path.GetFileNameWithoutExtension(program);
        name = name.Length > 0 ? char.ToUpperInvariant(name[0]) + name[1..] : "Game";
        var file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Export for the Web",
            SuggestedFileName = name + " (web).zip",
            DefaultExtension = "zip",
        });
        if (file?.TryGetLocalPath() is not { } chosen) return;
        AddMessage($"Exporting {name} for the web…", Msg.Dim);
        try
        {
            var files = await Task.Run(() => Nova68.Host.WebExport.Export(program, web, chosen, name));
            AddMessage(FormattableString.Invariant($"Exported to {chosen} ({new FileInfo(chosen).Length / 1048576.0:0.0} MB), with {string.Join(", ", files)}"), Msg.Ok);
            AddMessage("On itch.io: Kind of project HTML, upload the zip and tick \"This file will be played in the browser\"; 960 × 540 fits the picture.", Msg.Dim);
            var stem = System.IO.Path.GetFileNameWithoutExtension(program);
            AddMessage(Nova68.Host.WebExport.CoverOf(program) is { } cover
                ? $"The page shows {System.IO.Path.GetFileName(cover)} until it is clicked."
                : $"A picture beside it called {stem}-cover.png (or cover.png) is shown on the page until it is clicked.", Msg.Dim);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            AddMessage($"Cannot export: {e.Message}", Msg.Error);
        }
    }

    /// <summary>Builds the active file; runs it when <paramref name="run"/>. Returns the program, or null.</summary>
    private async Task<string?> Build(bool run)
    {
        if (Active is not { } doc)
        {
            AddMessage("No program to build: open one, or start one on the start page.", Msg.Dim);
            return null;
        }
        if (!await SaveAll() || doc.Path is null) return null;
        var path = doc.Path;

        _messages.Clear();
        AddMessage($"Assembling {System.IO.Path.GetFileName(path)}…", Msg.Dim);
        var result = await Task.Run(() => Builder.Build(path));
        var asm = result.Assembly;

        _lastErrors = asm.Errors.ToList();
        foreach (var d in _docs)
        {
            d.Errors.Set(_lastErrors.Where(e => e.File == d.Path).Select(e => e.Line));
            d.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        }

        foreach (var e in asm.Errors)
            AddMessage($"{System.IO.Path.GetFileName(e.File)}:{e.Line}: {e.Message}", Msg.Error).Tag = e;
        foreach (var w in asm.Warnings)
            AddMessage($"{System.IO.Path.GetFileName(w.File)}:{w.Line}: {w.Message}", Msg.Warning).Tag = w;
        if (!asm.Success)
        {
            GoTo(asm.Errors[0]);
            UpdatePosition();
            return null;
        }

        AddMessage($"{System.IO.Path.GetFileName(result.ProgramPath)}: text {asm.TextSize}, data {asm.DataSize}, bss {asm.BssSize} bytes ({result.Time.TotalMilliseconds:F0} ms)", Msg.Ok);
        _lastBuild = (result, path);
        if (!run) return result.ProgramPath;
        _lastRun = (result, path);
        if (Builder.IsApp(asm.Output) && _appName is not null && _runDrive is { } drive && _machine.IsRunning
            && _session is { Connected: true } session && References.Inside(result.ProgramPath!, drive))
        {
            // An app run again while NovaOS runs with it on its drive: opened again there, rebuilt, where
            // it was and with what it keeps (HOST_APPRELOAD), the machine running on
            _map = new ProgramMap(asm);
            _variables = result.Variables;
            _runSource = path;
            _appName = System.IO.Path.GetFileName(result.ProgramPath);
            _debug.Variables = [];
            _debug.Map = _map;
            if (_paused) session.Send(new Nova68.Host.DebugCommand("continue"));
            session.Send(new Nova68.Host.DebugCommand("reloadApp", Data: System.IO.Path.GetFullPath(result.ProgramPath!)));
            AddMessage("NovaOS opens the app again, rebuilt, where its window was and with what it keeps; the machine runs on. Shift+F5 stops it.", Msg.Dim);
            UpdateState();
            return result.ProgramPath;
        }
        StartProgram(result, path);
        return result.ProgramPath;
    }

    private (BuildResult Result, string Source)? _lastRun;
    private (BuildResult Result, string Source)? _lastBuild;   // (the last made, run or not: for the tests)
    private string? _runDrive;                              // the drive the machine runs on: the program's folder

    /// <summary>The machine started afresh with the program built (an app: NovaOS opens it).</summary>
    private void StartProgram(BuildResult result, string path)
    {
        var asm = result.Assembly;
        try
        {
            EndSession();
            _map = new ProgramMap(asm);
            _variables = result.Variables;
            _runSource = path;
            foreach (var w in _arrayWindows.ToList()) w.Close();
            _appName = result.ProgramPath!.EndsWith(".app", StringComparison.OrdinalIgnoreCase) ? System.IO.Path.GetFileName(result.ProgramPath) : null;
            _debug.Variables = _appName is null ? Relocated(_map.Base) : [];     // an app's: once NovaOS says where it is
            _session = new DebugSession();
            _session.Received += OnDebugEvent;
            _debug.Map = _map;
            _debug.IsVisible = true;
            _machine.Start(result.ProgramPath!, _session.Endpoint);
            _runDrive = System.IO.Path.GetDirectoryName(System.IO.Path.GetFullPath(result.ProgramPath!));
            AddMessage(_appName is null ? "The machine is running. F12 resets it, Shift+F5 here stops it."
                : "NovaOS opens the app. F5 again opens it again, rebuilt, without starting the machine again. Shift+F5 stops it.", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    /// <summary>The machine without a program: the ROM lists the examples to choose from.</summary>
    private void StartBareMachine()
    {
        try
        {
            EndSession();
            _machine.Start(null);
            AddMessage("The machine starts NovaOS on its drive, HD (with Shift held as it starts, the ROM's program list).", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    private void StopMachine()
    {
        if (!_machine.IsRunning) return;
        _machine.Stop();
        EndSession();
        AddMessage("The machine was stopped.", Msg.Dim);
        UpdateState();
    }
}
