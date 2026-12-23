using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Platform.Storage;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.Document;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>The texts and their files: one changed by another program is read again, or asked about, and
/// copies are kept of those not saved, should the editor not get to ask about them.</summary>
public sealed partial class MainWindow
{
    private static readonly string s_folder = System.IO.Path.GetDirectoryName(System.IO.Path.GetFullPath(Settings.FilePath))!;

    private readonly Recovery _recovery = new(System.IO.Path.Combine(s_folder, "recovery"));
    private readonly DispatcherTimer _filesTimer = new() { Interval = TimeSpan.FromSeconds(2) };
    private bool _askingOutside;
    private DateTime _lastFault;
    private int _faults;

    // At the start: the files looked at every other second while the editor is in front, and as it comes there
    private void WatchFiles()
    {
        Activated += (_, _) => _ = CheckOutside(_docs);
        _filesTimer.Tick += (_, _) =>
        {
            KeepCopies();
            if (IsActive) _ = CheckOutside(_docs);
        };
        _filesTimer.Start();
        Dispatcher.UIThread.UnhandledException += OnFault;
        Closed += (_, _) =>
        {
            _filesTimer.Stop();
            Dispatcher.UIThread.UnhandledException -= OnFault;
            _recovery.Dispose();
        };
        Opened += (_, _) => Dispatcher.UIThread.Post(() => _ = OfferLeft());
    }

    // What is not saved, copied, if it is not what was copied last
    private void KeepCopies()
    {
        var now = string.Join(' ', _docs.Where(d => d.Dirty).Select(d => $"{System.Runtime.CompilerServices.RuntimeHelpers.GetHashCode(d)}:{d.Version}"));
        if (now == _copied) return;
        _copied = now;
        _recovery.Keep(Unsaved());
    }

    private string _copied = "";

    private List<UnsavedText> Unsaved() =>
        _docs.Where(d => d.Dirty).Select(d => new UnsavedText(d.Path, d.Name, d.Basic, d.Editor.Document.Text)).ToList();

    // ── Documents ────────────────────────────────────────────────────

    // (basic: a new file's language; a file's is its extension's)
    private EditorDocument AddDocument(string? path, string text, bool basic = false)
    {
        basic = path is null ? basic : IsBasic(path);
        var editor = new TextEditor
        {
            Document = new TextDocument(text),
            ShowLineNumbers = false,
            FontFamily = Palette.Mono,
            FontSize = _settings.FontSize,
            Background = Palette.Brush(Palette.Background),
            Foreground = Palette.Brush(Palette.Text),
            LineNumbersForeground = Palette.Brush(Palette.Dim),
            HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
            Padding = new Thickness(0, 4, 4, 2),
        };
        editor.Options.ConvertTabsToSpaces = false;    // a tab, as NovaOS's editor and Devpac write it
        editor.Options.IndentationSize = 8;
        editor.Options.HighlightCurrentLine = true;
        editor.Options.EnableHyperlinks = false;
        editor.Options.EnableEmailHyperlinks = false;
        editor.TextArea.TextView.CurrentLineBackground = Palette.Brush(Palette.CurrentLine);
        editor.TextArea.TextView.CurrentLineBorder = new Pen(Brushes.Transparent);
        editor.TextArea.SelectionBrush = Palette.Brush(Palette.Selection);
        editor.TextArea.TextView.LineTransformers.Add(new AsmColorizer(basic ? BasicSyntax.Tokenize : AsmSyntax.Tokenize));

        var title = new TextBlock { VerticalAlignment = VerticalAlignment.Center, FontSize = 13 };
        var close = new Button { Content = Icons.Make("close", null, 12) };
        close.Classes.Add("tabclose");
        var tab = new TabItem
        {
            Header = new StackPanel { Orientation = Orientation.Horizontal, Children = { title, close } },
            Content = editor,
        };
        var breakpoints = new Breakpoints(editor.Document);
        var margin = new BreakpointMargin(breakpoints);
        var numbers = new LineNumbers();
        editor.TextArea.LeftMargins.Insert(0, margin);
        editor.TextArea.LeftMargins.Insert(1, numbers);
        editor.TextArea.Caret.PositionChanged += (_, _) => numbers.CaretLine = editor.TextArea.Caret.Line;
        var doc = new EditorDocument { Path = path, Editor = editor, Tab = tab, Title = title, Close = close, Numbers = numbers, Breakpoints = breakpoints, Margin = margin, Basic = basic };
        doc.Assist = new CodeAssist(editor, () => doc.Basic)
        {
            ValueOf = name => _session is { Connected: true } && doc.Path is { } p && p == _runSource
                ? doc.Basic ? _debug.ValueOf(name) : LabelValue(name) : null,
        };
        breakpoints.Changed += SendBreakpoints;
        margin.ConditionAsked += line => _ = AskCondition(doc, line);
        editor.TextArea.AddHandler(PointerPressedEvent, (_, e) =>          // Cmd+click a name: where it is made
        {
            if ((e.KeyModifiers & _cmd) == 0 || !e.GetCurrentPoint(editor).Properties.IsLeftButtonPressed) return;
            if (editor.GetPositionFromPoint(e.GetPosition(editor)) is not { } at) return;
            e.Handled = true;
            GoToDefinition(doc, editor.Document.GetOffset(at.Location));
        }, Avalonia.Interactivity.RoutingStrategies.Tunnel);
        ThemeDocument(doc);
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Heat);
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Execution);
        editor.TextArea.TextView.LineTransformers.Add(doc.Coverage);       // (after the colours: it fades them)
        ShowCoverage(doc);
        if (path is null) doc.Untitled = ++_untitled;
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Errors);
        close.Click += (_, _) => _ = CloseDoc(doc);

        editor.TextChanged += (_, _) =>
        {
            if (!doc.Dirty)
            {
                doc.Dirty = true;
                UpdateTitle(doc);
            }
            if (doc.Errors.Has(editor.TextArea.Caret.Line))
            {
                doc.Errors.Set([]);
                editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
            }
            doc.Version++;
            CheckSoon(doc);
            if (doc == Active) _outline.TextChanged();
        };
        editor.TextArea.Caret.PositionChanged += (_, _) =>
        {
            UpdatePosition();
            if (doc == Active) _outline.Follow(editor.TextArea.Caret.Line);
        };
        editor.TextArea.SelectionChanged += (_, _) => UpdatePosition();
        editor.TextArea.TextView.BackgroundRenderers.Add(doc.Warnings);

        if (_startTab is not null)                      // (a file takes the start page's place)
        {
            _tabs.Items.Remove(_startTab);
            _startTab = null;
        }
        _docs.Add(doc);
        _tabs.Items.Add(tab);
        _tabs.SelectedItem = tab;
        UpdateTitle(doc);
        CheckSoon(doc);
        return doc;
    }

    // New and New Basic Program: from the templates NovaOS's New uses (HD/system/templates)
    private void NewFile() => AddDocument(null, Template(AppTemplate.AssemblerProgram));

    private void NewBasicFile() => AddDocument(null, Template(AppTemplate.BasicProgram), basic: true);

    private string Template(string file)
    {
        if (AppTemplate.Read(file) is { } text) return text;
        AddMessage($"The templates are not there (HD/system/templates, beside Nova 68): {file} could not be read.", Msg.Dim);
        return "";
    }

    private static bool IsBasic(string? path) =>
        path is not null && System.IO.Path.GetExtension(path).Equals(".bas", StringComparison.OrdinalIgnoreCase);

    /// <summary>File → New Basic App / New Assembler App: an app to start from (AppTemplate, the templates
    /// NovaOS's New App uses), in a folder of its own: its name and where in one dialog (the folder where the
    /// last one was made, else the project's, else Documents), that folder shown as the project and its source
    /// opened; Run builds it and opens it in NovaOS.</summary>
    private Task NewApp(bool basic) => NewFolder("app", basic, Dialogs.NewApp, AppTemplate.Make,
        "Run builds it and opens it in NovaOS.");

    /// <summary>File → New Basic Game / New Assembler Game: a game to start from (AppTemplate.MakeGame, the templates
    /// NovaOS's New Game uses): a title screen, a ship to fly, stars to catch and rocks to keep away from, points,
    /// levels, sound, game over and the best score kept; in a folder of its own with its pictures, as New App's.</summary>
    private Task NewGame(bool basic) => NewFolder("game", basic, Dialogs.NewGame, AppTemplate.MakeGame,
        "Run builds it and plays it; its pictures are beside it, to draw your own.");

    // New App's and New Game's: the name and where asked for (the folder where the last one was made, else the
    // project's, else Documents), made from the templates, that folder shown as the project and its source opened
    private async Task NewFolder(string what, bool basic, Func<Window, bool, string, Task<(string Name, string Parent)?>> ask,
        Func<string, string, string, bool, string> make, string then)
    {
        try
        {
            if (AppTemplate.Find() is not { } templates)
            {
                AddMessage("The templates are not there: HD/system/templates, beside Nova 68.", Msg.Error);
                return;
            }
            var documents = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
            var start = _settings.AppsFolder is { } last && Directory.Exists(last) ? last
                : _project.Folder ?? (Directory.Exists(documents) ? documents : Environment.GetFolderPath(Environment.SpecialFolder.UserProfile));
            if (await ask(this, basic, start) is not var (name, parent)) return;
            var source = make(templates, parent, name, basic);
            _settings.AppsFolder = parent;
            _settings.SaveKeepingTheTrackers();
            ShowFolder(System.IO.Path.GetDirectoryName(source)!);
            Open(source);
            AddMessage($"{name}: a new {what}, in {System.IO.Path.GetDirectoryName(source)}. {then}", Msg.Ok);
        }
        catch (Exception e)                             // (said, never lost in the task nobody waits for)
        {
            AddMessage($"Cannot make the {what}: {e.Message}", Msg.Error);
        }
    }

    private void Open(string path)
    {
        path = System.IO.Path.GetFullPath(path);
        if (_docs.FirstOrDefault(d => d.Path == path) is { } open)
        {
            _tabs.SelectedItem = open.Tab;
            return;
        }
        try
        {
            var stamp = FileStamp.Of(path);
            var (text, format) = TextFile.Read(path);
            // Replace an untouched empty tab
            if (_docs is [{ Path: null, Dirty: false } only]) RemoveDoc(only);
            var doc = AddDocument(path, text);
            (doc.Format, doc.Stamp) = (format, stamp);
            Remember(_settings.RecentFiles, path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            AddMessage($"Cannot open {path}: {e.Message}", Msg.Error);
        }
    }

    private static readonly FilePickerFileType AsmFiles = new("Assembler and Basic") { Patterns = ["*.s", "*.i", "*.asm", "*.bas"] };
    private static readonly FilePickerFileType BasicFiles = new("Basic program") { Patterns = ["*.bas"] };
    private static readonly FilePickerFileType AssemblerFiles = new("Assembler source") { Patterns = ["*.s", "*.i", "*.asm"] };

    private async Task OpenDialog()
    {
        var files = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = "Open", AllowMultiple = true, FileTypeFilter = [AsmFiles, FilePickerFileTypes.All],
        });
        foreach (var f in files)
            if (f.TryGetLocalPath() is { } p) Open(p);
    }

    private async Task<bool> Save(EditorDocument? doc)
    {
        if (doc is null) return false;
        if (doc.Path is null) return await SaveAs(doc);
        if (!await CheckOutside([doc])) return false;       // (changed by another program: which is to be kept?)
        return await Write(doc, doc.Path);
    }

    // The document's text into the file; what is typed while it is written is still not saved
    private async Task<bool> Write(EditorDocument doc, string path)
    {
        try
        {
            var (text, format, version) = (doc.Editor.Document.Text, doc.Format, doc.Version);
            var (used, stamp) = await Task.Run(() => (TextFile.Write(path, text, format), FileStamp.Of(path)));
            if (!used.Encoding.Equals(format.Encoding))
                AddMessage($"{doc.Name} is written as UTF-8 now: it has characters that the old one (a byte each) has not.", Msg.Warning);
            (doc.Path, doc.Format, doc.Stamp) = (path, used, stamp);
            if (doc.Version == version) doc.Dirty = false;
            UpdateTitle(doc);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            AddMessage($"Cannot save {path}: {e.Message}", Msg.Error);
            return false;
        }
    }

    private async Task<bool> SaveAs(EditorDocument? doc)
    {
        if (doc is null) return false;
        var chosen = await SavePanel.Ask(this, new FilePickerSaveOptions
        {
            Title = "Save As", SuggestedFileName = doc.Name, DefaultExtension = doc.Basic ? "bas" : "s",
            FileTypeChoices = doc.Basic ? [BasicFiles, AssemblerFiles] : [AssemblerFiles, BasicFiles],
            SuggestedFileType = doc.Basic ? BasicFiles : AssemblerFiles,
        });
        if (chosen is not { } path) return false;
        if (Builder.AsTyped(path) is { } typed)
        {
            // program.bas.s: the panel's type added after the one typed; the name as it was typed (the panel
            // asked about replacing the other)
            if (File.Exists(typed) && await Dialogs.Ask(this, "Save As", $"{System.IO.Path.GetFileName(typed)} is there already. Replace it?", "Replace", "Cancel") != 0)
                return false;
            path = typed;
        }
        path = System.IO.Path.GetFullPath(path);
        if (_docs.FirstOrDefault(d => d != doc && d.Path == path) is { } other)
        {
            AddMessage($"{other.Name} is open in another tab: close it first, or choose another name.", Msg.Error);
            return false;
        }
        if (!await Write(doc, path)) return false;          // (its name is its new one when it is there)
        doc.Basic = IsBasic(path);
        Remember(_settings.RecentFiles, System.IO.Path.GetFullPath(path));
        if (doc.Editor.TextArea.TextView.LineTransformers.OfType<AsmColorizer>().FirstOrDefault() is { } colorizer)
        {
            colorizer.Tokenize = doc.Basic ? BasicSyntax.Tokenize : AsmSyntax.Tokenize;
            doc.Editor.TextArea.TextView.Redraw();
        }
        return true;
    }

    private async Task<bool> SaveAll()
    {
        if (!await CheckOutside(_docs)) return false;
        foreach (var d in _docs.Where(d => d.Dirty || d.Path is null).ToList())
        {
            _tabs.SelectedItem = d.Tab;
            if (!await Save(d)) return false;
        }
        return true;
    }

    private async Task<bool> CloseDoc(EditorDocument? doc)
    {
        if (doc is null) return false;
        if (doc.Dirty)
        {
            _tabs.SelectedItem = doc.Tab;
            var answer = await Dialogs.Ask(this, "Nova 68", $"Save the changes to {doc.Name}?", "Save", "Don't Save", "Cancel");
            if (answer == 0 && !await Save(doc)) return false;
            if (answer is 2 or -1) return false;
        }
        RemoveDoc(doc);
        if (_docs.Count == 0 && !_closing) ShowStart();
        return true;
    }

    private void RemoveDoc(EditorDocument doc)
    {
        _docs.Remove(doc);
        _tabs.Items.Remove(doc.Tab);
    }

    private async void OnClosing(object? sender, WindowClosingEventArgs e)
    {
        if (_closing) return;
        e.Cancel = true;
        _closing = true;
        foreach (var d in _docs.Where(d => d.Dirty).ToList())
        {
            if (!await CloseDoc(d))
            {
                _closing = false;
                return;
            }
        }
        _settings.OpenFiles = _docs.Where(d => d.Path is not null).Select(d => d.Path!).ToList();
        _settings.ActiveFile = Active?.Path;
        _settings.Width = Width;
        _settings.Height = Height;
        _settings.ProjectFolder = _project.Folder;
        if (_project.Folder is not null) _settings.ProjectWidth = _projectGrid.ColumnDefinitions[0].ActualWidth;
        if (_outline.IsVisible && _outlineGrid.ColumnDefinitions[2].ActualWidth > 0) _settings.OutlineWidth = _outlineGrid.ColumnDefinitions[2].ActualWidth;
        _settings.SaveKeepingTheTrackers();
        _machine.Dispose();
        Close();
    }

    // ── Changed by another program ───────────────────────────────────

    /// <summary>The files another program (NovaOS's editor, git …) has changed since they were read here: one
    /// with nothing unsaved is read again, else it is asked which to keep. → false if a question was left unanswered.</summary>
    private async Task<bool> CheckOutside(IEnumerable<EditorDocument> docs)
    {
        if (_askingOutside) return false;
        foreach (var doc in docs.ToList())
        {
            if (!_docs.Contains(doc) || doc.Path is not { } path || doc.Stamp is not { } known) continue;
            var now = FileStamp.Of(path);
            if (now == known || now is null && known == FileStamp.Gone) continue;
            if (now is null)
            {
                doc.Stamp = FileStamp.Gone;                 // (told once; saved, it is made again)
                doc.Dirty = true;
                UpdateTitle(doc);
                AddMessage($"{doc.Name} is no longer on the disk. Its text is still here: Save makes it again.", Msg.Warning);
                continue;
            }
            string text;
            TextFormat format;
            try { (text, format) = TextFile.Read(path); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { continue; }     // (being written: the next time)
            if (text != doc.Editor.Document.Text)
            {
                if (doc.Dirty)
                {
                    _askingOutside = true;
                    int answer;
                    try
                    {
                        _tabs.SelectedItem = doc.Tab;
                        answer = await Dialogs.Ask(this, "Nova 68",
                            $"{doc.Name} has been changed by another program, and here too.\nKeep what is here (Save then writes over the other), or read the file again?", "Keep Mine", "Read Again");
                    }
                    finally { _askingOutside = false; }
                    if (answer < 0) return false;
                    if (answer == 0)
                    {
                        doc.Stamp = now;                    // (asked about: not again until it changes once more)
                        continue;
                    }
                }
                var (start, length, piece) = TextFile.Difference(doc.Editor.Document.Text, text);
                doc.Editor.Document.Replace(start, length, piece);
                AddMessage($"{doc.Name} was changed by another program: read again.", Msg.Dim);
            }
            (doc.Stamp, doc.Format, doc.Dirty) = (now, format, false);
            UpdateTitle(doc);
        }
        return true;
    }

    // ── Not saved when the editor was gone ───────────────────────────

    private async Task OfferLeft()
    {
        var (texts, folders) = _recovery.Left();
        if (texts.Count == 0) return;
        var names = string.Join(", ", texts.Select(t => t.Name).Distinct());
        var answer = await Dialogs.Ask(this, "Nova 68",
            $"The editor was not closed as it should be the last time. {(texts.Count == 1 ? "A text was" : $"{texts.Count} texts were")} not saved: {names}.", "Open Them", "Throw Away");
        if (answer < 0) return;                             // (asked again the next time)
        if (answer == 0)
        {
            foreach (var left in texts)
            {
                EditorDocument? doc = null;
                if (left.Path is { } path && File.Exists(path))
                {
                    Open(path);
                    doc = _docs.FirstOrDefault(d => d.Path == path);
                }
                if (doc is null) doc = AddDocument(null, left.Text, left.Basic);
                else
                {
                    var (start, length, piece) = TextFile.Difference(doc.Editor.Document.Text, left.Text);
                    doc.Editor.Document.Replace(start, length, piece);      // (Undo gives what the file has)
                }
                doc.Dirty = true;
                UpdateTitle(doc);
            }
            AddMessage($"Back, not saved yet: {names}.", Msg.Ok);
            _recovery.Keep(Unsaved());
        }
        Recovery.Forget(folders);
    }

    // ── Errors no one thought of ─────────────────────────────────────

    // An error in the editor itself is told, and it goes on: what was being done is not done, but no text is
    // lost. If they keep coming (many a second: the window cannot be drawn) it ends, with the copies kept
    private void OnFault(object? sender, DispatcherUnhandledExceptionEventArgs e)
    {
        _recovery.Keep(Unsaved());
        _faults = DateTime.UtcNow - _lastFault < TimeSpan.FromSeconds(1) ? _faults + 1 : 1;
        _lastFault = DateTime.UtcNow;
        Log(e.Exception);
        if (_faults > 20) return;
        e.Handled = true;
        if (_faults == 1)
            AddMessage($"An error in the editor: {e.Exception.Message} What you did may not be done, but your texts are here: save them. (More in {System.IO.Path.Combine(s_folder, "errors.log")}.)", Msg.Error);
    }

    private static void Log(Exception e)
    {
        try
        {
            var log = System.IO.Path.Combine(s_folder, "errors.log");
            Directory.CreateDirectory(s_folder);
            if (new FileInfo(log) is { Exists: true, Length: > 1 << 20 }) File.Delete(log);
            File.AppendAllText(log, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss} {e}\n\n");
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException) { }
    }
}
