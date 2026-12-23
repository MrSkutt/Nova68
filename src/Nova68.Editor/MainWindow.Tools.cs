using Avalonia.Controls;
using Avalonia.Platform.Storage;

namespace Nova68.Editor;

// The project folder and the preview, and the tools' windows: sprites, maps, fonts, forms, the tracker, sound effects.
public sealed partial class MainWindow
{
    // ── The project folder and the preview ──────────────────────────

    private readonly Project.ProjectPanel _project = new();
    private readonly Grid _projectGrid = new();
    private Project.PreviewWindow? _preview;

    private async Task OpenFolderDialog()
    {
        var folders = await StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions { Title = "Open a Project Folder" });
        if (folders.Count > 0 && folders[0].TryGetLocalPath() is { } path) ShowFolder(path);
    }

    private void ShowFolder(string folder)
    {
        Remember(_settings.RecentFolders, System.IO.Path.GetFullPath(folder));
        _project.Show(folder);
        _project.IsVisible = true;
        _projectGrid.ColumnDefinitions[0].Width = new GridLength(Math.Max(140, _settings.ProjectWidth));
        _projectGrid.ColumnDefinitions[1].Width = new GridLength(4);
    }

    private void CloseFolder()
    {
        if (_project.Folder is not null) _settings.ProjectWidth = _projectGrid.ColumnDefinitions[0].ActualWidth;
        HideFolder();
    }

    private void HideFolder()
    {
        _project.IsVisible = false;
        _projectGrid.ColumnDefinitions[0].Width = new GridLength(0);
        _projectGrid.ColumnDefinitions[1].Width = new GridLength(0);
        _project.Folder = null;
    }

    /// <summary>A file from the project: source and text in a tab, the rest in the preview.</summary>
    private void OpenFromProject(string path)
    {
        if (System.IO.Path.GetExtension(path).Equals(".amostrk", StringComparison.OrdinalIgnoreCase))
        {
            ShowTracker(path);
            return;
        }
        if (System.IO.Path.GetExtension(path).Equals(".form", StringComparison.OrdinalIgnoreCase))
        {
            ShowFormDesigner(path);
            return;
        }
        if (Project.FileKinds.IsText(path))
        {
            Open(path);
            return;
        }
        if (_preview is null)
        {
            _preview = new Project.PreviewWindow();
            _preview.Closed += (_, _) => _preview = null;
            _preview.EditText += Open;
            _preview.EditPicture += p =>
            {
                var editor = new Graphics.SpriteEditorWindow(ActiveProgram);
                editor.Show(this);
                editor.OpenPicture(p);
            };
            _preview.EditMap += p =>
            {
                var editor = new Graphics.MapEditorWindow(ActiveProgram);
                editor.Show(this);
                editor.OpenMapFile(p);
            };
            _preview.RunProgram += RunProgramFile;
            _preview.Show(this);
        }
        _preview.Show(path);
        _preview.Activate();
    }

    /// <summary>A built program run in the machine, without the debugger.</summary>
    private void RunProgramFile(string path)
    {
        try
        {
            EndSession();
            _machine.Start(path);
            AddMessage($"The machine is running {System.IO.Path.GetFileName(path)}.", Msg.Dim);
        }
        catch (Exception e)
        {
            AddMessage($"Cannot start the machine: {e.Message}", Msg.Error);
        }
        UpdateState();
    }

    // ── The sprite and map editors ───────────────────────────────────

    /// <summary>The program in the active tab, for the editors' lists of its pictures and maps.</summary>
    private (string Text, string? Path) ActiveProgram() =>
        Active is { } d ? (d.Editor.Text, d.Path) : ("", null);

    private void ShowSpriteEditor() => new Graphics.SpriteEditorWindow(ActiveProgram).Show(this);

    private void ShowMapEditor() => new Graphics.MapEditorWindow(ActiveProgram).Show(this);

    private void ShowFontEditor() => new Graphics.FontEditorWindow().Show(this);

    /// <summary>Graphics → Form Designer: a form laid out; a double-click on a control goes to its code here.</summary>
    private void ShowFormDesigner(string? path)
    {
        var designer = new Forms.FormDesignerWindow
        {
            SourceText = path => _docs.FirstOrDefault(d => d.Path == System.IO.Path.GetFullPath(path))?.Editor.Document.Text,
        };
        designer.EditCode += EditFormCode;
        designer.Show(this);
        if (path is not null) designer.OpenForm(path);
    }

    /// <summary>
    /// A control's code: the program whose window the form is (a new Basic program for it if there is
    /// none), in Basic its PROC Name_Click (a field's Name_Change), made at the end if it is not there;
    /// in assembler the first line that uses its id.
    /// </summary>
    private void EditFormCode(string formPath, Nova68.Core.FormControl? c, string ev)
    {
        var formName = System.IO.Path.GetFileName(formPath);
        var source = Forms.FormCode.SourceOf(formPath);
        if (source is null)
        {
            source = System.IO.Path.ChangeExtension(formPath, ".bas");
            if (File.Exists(source))
            {
                Open(source);
                AddMessage($"{System.IO.Path.GetFileName(source)} does not take {formName} as its window: APP \"{formName}\" does.", Msg.Error);
                return;
            }
            File.WriteAllText(source, Forms.FormCode.NewProgram(formPath));
            AddMessage($"{System.IO.Path.GetFileName(source)}: a new Basic program, its window {formName}.", Msg.Ok);
        }
        source = System.IO.Path.GetFullPath(source);
        Open(source);
        Activate();
        if (Active is not { } doc || doc.Path != source) return;
        var text = doc.Editor.Document.Text;
        if (source.EndsWith(".bas", StringComparison.OrdinalIgnoreCase))
        {
            var (changed, line) = Forms.FormCode.BasicHandler(text, Forms.FormCode.ProcName(c, ev), Forms.FormCode.Parameters(c, ev));
            if (changed != text) doc.Editor.Document.Replace(0, doc.Editor.Document.TextLength, changed);
            GoTo(doc, line);
            var l = doc.Editor.Document.GetLineByNumber(Math.Clamp(line, 1, doc.Editor.Document.LineCount));
            doc.Editor.TextArea.Caret.Offset = l.EndOffset;
        }
        else if (c is null)
        {
            // the form's own: where the app's event routine takes EV_TICK or EV_KEY
            var what = ev == "Tick" ? "EV_TICK" : "EV_KEY";
            var lines = text.Split('\n');
            var at = Array.FindIndex(lines, l => l.Contains(what, StringComparison.OrdinalIgnoreCase) && !l.TrimStart().StartsWith(';'));
            if (at >= 0) GoTo(doc, at + 1);
            AddMessage($"{ev} in assembler: NovaOS calls the event routine with D0 = {what}.", Msg.Dim);
        }
        else
        {
            var line = Forms.FormCode.AssemblerLine(text, c);
            if (line > 0) GoTo(doc, line);
            AddMessage($"ID_{Nova68.Core.FormFile.IdName(c.Name)}: a press on {c.Name} is ROM_FORMHIT's answer (cmp.w #ID_{Nova68.Core.FormFile.IdName(c.Name)},d0).", Msg.Dim);
        }
    }

    // ── The tracker: one window, as it has the one sound engine ─────────

    private Music.TrackerWindow? _tracker;

    private void ShowTracker(string? song = null)
    {
        Music.Workspace.ProjectFolder = _project.Folder;
        if (_tracker is null)
        {
            try
            {
                _tracker = new Music.TrackerWindow();
            }
            catch (Exception e) when (e is InvalidOperationException or DllNotFoundException or IOException)
            {
                AddMessage($"Cannot start the tracker: {e.Message}", Msg.Error);
                return;
            }
            _tracker.Closed += (_, _) => _tracker = null;
            _tracker.Show(this);
        }
        _tracker.Activate();
        if (song is not null) _ = _tracker.LoadFile(song);
    }

    private Music.SoundEffectsWindow? _soundEffects;

    /// <summary>Music → Sound Effects: the sound effect workshop (one window).</summary>
    private void ShowSoundEffects()
    {
        Music.Workspace.ProjectFolder = _project.Folder;
        if (_soundEffects is null)
        {
            _soundEffects = new Music.SoundEffectsWindow();
            _soundEffects.Closed += (_, _) => _soundEffects = null;
            _soundEffects.Show(this);
        }
        _soundEffects.Activate();
    }

    private CrtSettingsWindow? _crtWindow;

    /// <summary>The picture tube's sliders: a running machine window follows them at once.</summary>
    private void ShowCrtSettings()
    {
        if (_crtWindow is not null)
        {
            _crtWindow.Activate();
            return;
        }
        _crtWindow = new CrtSettingsWindow();
        _crtWindow.Closed += (_, _) => _crtWindow = null;
        _crtWindow.Show(this);
    }
}
