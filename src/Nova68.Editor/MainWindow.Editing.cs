using Avalonia.Input;
using Avalonia.Threading;
using AvaloniaEdit;
using AvaloniaEdit.Document;
using Nova68.Assembler;

namespace Nova68.Editor;

// What is done to the text in front: the keys, going to a name and back, Find in Files, references and renaming,
// the columns, and the check a moment after the typing stops.
public sealed partial class MainWindow
{
    // ── Editing ──────────────────────────────────────────────────────

    private bool _swallowText;   // a Devpac key was pressed: what Alt with it would type is not typed

    /// <summary>
    /// The keys of NovaOS's editor, which are Devpac's, beside the Mac's own: Alt+S saves (Shift: as),
    /// Alt+A assembles, Alt+X runs, Alt+F finds, Alt+N the next (Shift: the one before), Alt+G goes
    /// to a line, Alt+T and Alt+B to the top and the end; on a Mac, Ctrl+Y takes the line out.
    /// </summary>
    private void DevpacKey(object? sender, KeyEventArgs e)
    {
        const KeyModifiers alt = KeyModifiers.Alt, shiftAlt = KeyModifiers.Alt | KeyModifiers.Shift;
        var mods = e.KeyModifiers & (KeyModifiers.Alt | KeyModifiers.Shift | KeyModifiers.Control | KeyModifiers.Meta);
        Action? run = (mods, e.Key) switch
        {
            (alt, Key.S) => () => _ = SaveAndTest(Active),
            (shiftAlt, Key.S) => () => _ = SaveAndTest(Active, asked: true),
            (alt, Key.A) => () => _ = Build(run: false),
            (alt, Key.X) => RunOrContinue,
            (alt, Key.F) => () => Find(false),
            (alt, Key.N) => () => Active?.Editor.SearchPanel.FindNext(1),
            (shiftAlt, Key.N) => () => Active?.Editor.SearchPanel.FindPrevious(),
            (alt, Key.G) => () => _ = GoToLineDialog(),
            (alt, Key.T) => () => InEditor(EditingCommands.MoveToDocumentStart),
            (alt, Key.B) => () => InEditor(EditingCommands.MoveToDocumentEnd),
            (KeyModifiers.Control, Key.Y) when OperatingSystem.IsMacOS() => () => InEditor(AvaloniaEditCommands.DeleteLine),
            (alt, Key.Up) when InText() => () => MoveLines(-1),
            (alt, Key.Down) when InText() => () => MoveLines(1),
            _ when mods == _cmd && e.Key == Key.D && InText() => DuplicateLines,
            // Cmd+/ where / is not the key the menu knows (Key.Oem2): Shift+7 on a Swedish keyboard, and others
            _ when e.Key != Key.Oem2 && (mods & ~KeyModifiers.Shift) == _cmd
                && (e.KeySymbol == "/" || (mods == (_cmd | KeyModifiers.Shift) && e.Key == Key.D7)) => ToggleComment,
            _ => null,
        };
        _swallowText = run is not null;
        if (run is null) return;
        e.Handled = true;
        run();
    }

    private void InEditor(RoutedCommand command)
    {
        if (Active?.Editor.TextArea is { } area) command.Execute(null, area);
    }

    private void Find(bool replace)
    {
        if (Active?.Editor is not { } ed) return;
        var panel = ed.SearchPanel;
        panel.IsReplaceMode = replace;
        if (ed.SelectionLength > 0 && !ed.SelectedText.Contains('\n')) panel.SearchPattern = ed.SelectedText;
        panel.Open();
        panel.Reactivate();
    }

    // ── Going to where a name is made, and back ──────────────────────

    private readonly Stack<(string? Path, EditorDocument Doc, int Offset)> _wayBack = new();

    private void GoToDefinition()
    {
        if (Active is { } doc) GoToDefinition(doc, doc.Editor.CaretOffset);
    }

    /// <summary>Go to Definition (F12, Cmd+click): the name at <paramref name="offset"/>, where it is made
    /// in the text or a file it includes (Navigation); Go Back (Cmd+[) returns.</summary>
    private void GoToDefinition(EditorDocument doc, int offset)
    {
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, offset, doc.Basic) is not { } word) return;
        var line = doc.Editor.Document.GetLineByOffset(Math.Min(offset, text.Length)).LineNumber;
        if (Navigation.Definition(word, text, doc.Basic, line, doc.Path, [Builder.SdkPath]) is not { } place)
        {
            AddMessage($"{word}: not made in this file, nor in those it includes.", Msg.Dim);
            return;
        }
        _wayBack.Push((doc.Path, doc, doc.Editor.CaretOffset));
        if (place.Path is null)
        {
            GoTo(doc, place.Symbol.Line);
            return;
        }
        Open(place.Path);
        if (_docs.FirstOrDefault(d => d.Path == Path.GetFullPath(place.Path)) is { } there) GoTo(there, place.Symbol.Line);
    }

    private void GoBack()
    {
        while (_wayBack.TryPop(out var back))
        {
            var doc = _docs.Contains(back.Doc) ? back.Doc : back.Path is { } p ? _docs.FirstOrDefault(d => d.Path == p) : null;
            if (doc is null) continue;
            _tabs.SelectedItem = doc.Tab;
            doc.Editor.TextArea.Caret.Offset = Math.Min(back.Offset, doc.Editor.Document.TextLength);
            doc.Editor.TextArea.Caret.BringCaretToView();
            Dispatcher.UIThread.Post(() => doc.Editor.TextArea.Focus());
            return;
        }
    }

    /// <summary>Go to Label (Shift+Cmd+L): the file's labels, PROCs and constants, typed letters choosing among
    /// them; Return goes to the one chosen.</summary>
    private async Task GoToLabelDialog()
    {
        if (Active is not { } doc) return;
        var symbols = Navigation.Symbols(doc.Editor.Document.Text, doc.Basic).Where(s => s.Kind != "local").ToList();
        if (symbols.Count == 0)
        {
            AddMessage("This file makes no labels.", Msg.Dim);
            return;
        }
        var chosen = await Dialogs.Choose(this, "Go to Label", symbols.Select(s => (s.Name, s.Kind)).ToList());
        if (chosen is not { } i) return;
        _wayBack.Push((doc.Path, doc, doc.Editor.CaretOffset));
        GoTo(doc, symbols[i].Line);
    }

    private async Task GoToLineDialog()
    {
        if (Active is not { } doc) return;
        var text = await Dialogs.Prompt(this, "Go to Line", $"Line (1–{doc.Editor.Document.LineCount}):");
        if (int.TryParse(text, out var line)) GoTo(doc, line);
    }

    private static void GoTo(EditorDocument doc, int line)
    {
        var ed = doc.Editor;
        line = Math.Clamp(line, 1, ed.Document.LineCount);
        var l = ed.Document.GetLineByNumber(line);
        var text = ed.Document.GetText(l);
        ed.TextArea.Caret.Offset = l.Offset + (text.Length - text.TrimStart().Length);
        ed.ScrollToLine(line);
        ed.TextArea.Caret.BringCaretToView();
        Dispatcher.UIThread.Post(() => ed.TextArea.Focus());
    }

    private void GoTo(Diagnostic d)
    {
        if (!File.Exists(d.File) && _docs.All(x => x.Path != d.File)) return;
        Open(d.File);
        if (Active is { } doc && doc.Path == d.File) GoTo(doc, Math.Max(1, d.Line));
    }

    // ── Find in Files, and comments ───────────────────────────────────

    private CancellationTokenSource? _searching;

    /// <summary>Find in Files (Shift+Cmd+F): a text looked for in the project's folder (or the folder of the
    /// file in front) and the folders in it, as the files are saved; each line it is on in the messages,
    /// a click going there.</summary>
    private async Task FindInFilesDialog()
    {
        var folder = _project.Folder ?? (Active?.Path is { } p ? System.IO.Path.GetDirectoryName(p) : null);
        if (folder is null)
        {
            AddMessage("Find in Files looks through the project's folder (File → Open Folder…), or the folder of a file saved.", Msg.Dim);
            return;
        }
        var initial = Active?.Editor is { SelectionLength: > 0 } sel && !sel.SelectedText.Contains('\n') ? sel.SelectedText
            : Active is { } doc ? Navigation.WordAt(doc.Editor.Document.Text, doc.Editor.CaretOffset, doc.Basic) ?? "" : "";
        var (what, matchCase) = await Dialogs.FindInFiles(this, System.IO.Path.GetFileName(folder.TrimEnd('/', '\\')), initial, _settings.FindMatchCase);
        if (string.IsNullOrEmpty(what)) return;
        _settings.FindMatchCase = matchCase;
        _searching?.Cancel();
        var cancel = _searching = new CancellationTokenSource();
        _messages.Clear();
        AddMessage($"Looking for “{what}” in {folder} …", Msg.Dim);
        List<FileSearch.Hit> hits;
        try { hits = await Task.Run(() => FileSearch.Search(folder, what, matchCase, 2000, cancel.Token)); }
        catch (OperationCanceledException) { return; }
        _messages.Clear();
        var files = hits.Select(h => h.File).Distinct().Count();
        AddMessage(hits.Count == 0 ? $"“{what}” is in no file in {folder}."
            : $"“{what}”: {hits.Count}{(hits.Count >= 2000 ? " (the first)" : "")} line{(hits.Count == 1 ? "" : "s")} in {files} file{(files == 1 ? "" : "s")}; a click goes there.",
            hits.Count == 0 ? Msg.Dim : Msg.Ok);
        foreach (var h in hits)
        {
            var line = h.Text.Trim();
            if (line.Length > 160) line = line[..160] + "…";
            AddMessage($"{System.IO.Path.GetRelativePath(folder, h.File)}:{h.Line}:   {line}", Msg.Hit, scroll: false).Tag = h;
        }
        _messages.ScrollToFirst();
    }

    private void GoTo(FileSearch.Hit h)
    {
        var doc = _docs.FirstOrDefault(d => DocKey(d) == h.File);     // (one not saved yet: its tab)
        if (doc is null)
        {
            if (!File.Exists(h.File)) return;
            Open(h.File);
            doc = _docs.FirstOrDefault(d => d.Path == System.IO.Path.GetFullPath(h.File));
        }
        if (doc is null) return;
        _tabs.SelectedItem = doc.Tab;
        var ed = doc.Editor;
        var l = ed.Document.GetLineByNumber(Math.Clamp(h.Line, 1, ed.Document.LineCount));
        var start = l.Offset + Math.Min(h.Column, l.Length);
        ed.Select(start, Math.Min(h.Length, l.EndOffset - start));
        ed.ScrollToLine(l.LineNumber);
        ed.TextArea.Caret.BringCaretToView();
    }

    // ── References and renaming ───────────────────────────────────────

    // A document's path, or for one not saved yet a name of its own
    private static string DocKey(EditorDocument doc) => doc.Path ?? $"({doc.Name})";

    private string? OpenText(string path) => _docs.FirstOrDefault(d => d.Path == path)?.Editor.Document.Text;

    private string? ProjectFolder(EditorDocument doc) => _project.Folder ?? (doc.Path is { } p ? System.IO.Path.GetDirectoryName(p) : null);

    /// <summary>Find All References (Shift+F12): where the name at the caret is used as code, in the project's
    /// sources (References), where it is made marked ◆; in the messages, a click going there.</summary>
    private void FindReferences()
    {
        if (Active is not { } doc) return;
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, doc.Editor.CaretOffset, doc.Basic) is not { } word) return;
        if (!doc.Basic && AsmSyntax.IsReserved(word) || doc.Basic && (BasicSyntax.Keywords.Contains(word) || BasicSyntax.FunctionNames.Contains(word)))
        {
            AddMessage($"{word} is the language's own: it has no references.", Msg.Dim);
            return;
        }
        var folder = ProjectFolder(doc);
        var places = References.Find(word, DocKey(doc), text, doc.Editor.TextArea.Caret.Line, doc.Basic, folder, OpenText, [Builder.SdkPath]);
        _messages.Clear();
        var files = places.Select(p => p.File).Distinct().Count();
        AddMessage(places.Count == 0 ? $"{word} is used nowhere as code."
            : $"{word}: {places.Count} place{(places.Count == 1 ? "" : "s")} in {files} file{(files == 1 ? "" : "s")} (◆ where it is made); a click goes there.",
            places.Count == 0 ? Msg.Dim : Msg.Ok);
        foreach (var p in places)
        {
            var name = folder is not null && !p.File.StartsWith('(') ? System.IO.Path.GetRelativePath(folder, p.File) : System.IO.Path.GetFileName(p.File);
            var line = p.Text.Trim();
            if (line.Length > 160) line = line[..160] + "…";
            AddMessage($"{name}:{p.Line}:   {(p.Made ? "◆ " : "")}{line}", Msg.Hit, scroll: false).Tag = new FileSearch.Hit(p.File, p.Line, p.Column, p.Length, p.Text);
        }
        _messages.ScrollToFirst();
    }

    /// <summary>Rename (F2): the name at the caret given another everywhere it is used as code (References),
    /// in tabs (opened where they are not), each file one step to undo, none saved. Not a name the
    /// language has, the SDK's, nor one a form makes (its control is renamed in the form designer).</summary>
    private async Task RenameDialog()
    {
        if (Active is not { } doc) return;
        var text = doc.Editor.Document.Text;
        if (Navigation.WordAt(text, doc.Editor.CaretOffset, doc.Basic) is not { } word) return;
        var line = doc.Editor.TextArea.Caret.Line;
        var folder = ProjectFolder(doc);
        void No(string why) => AddMessage($"{word} cannot be renamed: {why}.", Msg.Error);
        if (doc.Basic)
        {
            if (BasicSyntax.Keywords.Contains(word) || BasicSyntax.FunctionNames.Contains(word)) { No("it is one of Basic's own words"); return; }
            if (word.StartsWith("ID_", StringComparison.OrdinalIgnoreCase) && Navigation.Definition(word, text, true, line, doc.Path, []) is null)
            { No("its form makes it (rename the control in the form designer)"); return; }
        }
        else
        {
            if (AsmSyntax.IsReserved(word)) { No("it is a register, an instruction or a directive"); return; }
            var made = Navigation.Definition(word, text, false, line, doc.Path, [Builder.SdkPath]);
            if (made is null) { No("where it is made is not in this file nor in those it includes"); return; }
            if (made.Path is { } there && (folder is null || !System.IO.Path.GetFullPath(there).StartsWith(System.IO.Path.GetFullPath(folder) + System.IO.Path.DirectorySeparatorChar, StringComparison.Ordinal)))
            { No($"it is made in {System.IO.Path.GetFileName(there)}, outside the project (the SDK's names stay as they are)"); return; }
        }
        var to = (await Dialogs.Prompt(this, "Rename", $"A new name for {word}, everywhere it is used:", word))?.Trim();
        if (string.IsNullOrEmpty(to) || to == word) return;
        if (References.Refuse(word, to, doc.Basic) is { } refused) { AddMessage($"Not renamed: {refused}.", Msg.Error); return; }
        if (References.Find(to, DocKey(doc), text, line, doc.Basic, folder, OpenText, [Builder.SdkPath]) is { Count: > 0 } taken)
        { AddMessage($"Not renamed: {to} is used already ({taken.Count} place{(taken.Count == 1 ? "" : "s")}).", Msg.Error); return; }

        var places = References.Find(word, DocKey(doc), text, line, doc.Basic, folder, OpenText, [Builder.SdkPath]);
        if (!doc.Basic && !word.StartsWith('.'))
        {
            // a file shared with a program the name is not of (each its own copy_str, say): not parted from it
            var made = Navigation.Definition(word, text, false, line, doc.Path, [Builder.SdkPath]);
            var reach = References.ReachOf(made?.Path ?? DocKey(doc), DocKey(doc), text, folder, OpenText, [Builder.SdkPath]);
            foreach (var file in places.Select(p => p.File).Distinct())
                if (reach.Parts.FirstOrDefault(p => !reach.Programs.Contains(p.Key) && p.Value.Contains(file)).Key is { } other)
                {
                    AddMessage($"Not renamed: {System.IO.Path.GetFileName(file)} is also part of {System.IO.Path.GetFileName(other)}, which has a {word} of its own.", Msg.Error);
                    return;
                }
        }
        var scope = !doc.Basic && word.StartsWith('.') ? References.LocalScope(text, line) : (1, int.MaxValue);
        var changed = 0;
        foreach (var file in places.Select(p => p.File).Distinct())
        {
            var target = _docs.FirstOrDefault(d => DocKey(d) == file);
            if (target is null)
            {
                Open(file);
                target = _docs.FirstOrDefault(d => d.Path == file);
            }
            if (target is null) continue;
            var document = target.Editor.Document;
            var here = References.InText(document.Text, word, doc.Basic, target == doc ? scope.Item1 : 1, target == doc ? scope.Item2 : int.MaxValue);
            document.BeginUpdate();                         // (one step to undo)
            foreach (var (l, c) in here.OrderByDescending(h => h.Line).ThenByDescending(h => h.Column))
                document.Replace(document.GetLineByNumber(l).Offset + c, word.Length, to);
            document.EndUpdate();
            changed += here.Count;
        }
        _tabs.SelectedItem = doc.Tab;
        var count = places.Select(p => p.File).Distinct().Count();
        AddMessage($"{word} renamed {to}: {changed} place{(changed == 1 ? "" : "s")} in {count} file{(count == 1 ? "" : "s")}, not saved yet (File → Save All); Cmd+Z in each undoes it.", Msg.Ok);
        if (doc.Basic && (word.EndsWith("_Click", StringComparison.OrdinalIgnoreCase) || word.EndsWith("_Change", StringComparison.OrdinalIgnoreCase)))
            AddMessage("(A form's event: its control keeps its name in the form, so the PROC answers it no longer unless the control is renamed too.)", Msg.Dim);
    }

    /// <summary>Edit → Add rmac's Brackets: the expressions rmac computes otherwise (from left to right,
    /// without precedence) written with the brackets that make it compute what the assembler here does,
    /// in the lines chosen, or the whole file if none are.</summary>
    private void AddRmacBrackets()
    {
        if (Active is not { Basic: false } doc) return;
        var ed = doc.Editor;
        var document = ed.Document;
        var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, "untitled.s"));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Builder.SdkPath);
        var fixes = RmacBrackets.Of(M68kAssembler.AssembleText(document.Text, path, options), path);
        int first = 1, last = document.LineCount;
        if (ed.SelectionLength > 0)
        {
            first = document.GetLineByOffset(ed.SelectionStart).LineNumber;
            var end = document.GetLineByOffset(ed.SelectionStart + ed.SelectionLength);
            last = end.LineNumber > first && ed.SelectionStart + ed.SelectionLength == end.Offset ? end.LineNumber - 1 : end.LineNumber;
        }
        var changed = 0;
        document.BeginUpdate();                             // (one step to undo)
        foreach (var (n, list) in fixes.Where(f => f.Key >= first && f.Key <= last && f.Key <= document.LineCount))
        {
            var line = document.GetLineByNumber(n);
            if (RmacBrackets.Line(document.GetText(line), list) is not { } mended) continue;
            document.Replace(line.Offset, line.Length, mended);
            changed++;
        }
        document.EndUpdate();
        var where = ed.SelectionLength > 0 ? "in the lines chosen" : "in the file";
        AddMessage(changed > 0
            ? $"rmac's brackets added on {changed} line{(changed == 1 ? "" : "s")} {where}: it now computes them as the assembler here does. Cmd+Z undoes it."
            : fixes.Count > 0 ? $"No brackets added {where}: what rmac reads otherwise is made by a macro there, or is not on its line as written." : $"Nothing {where} that rmac computes otherwise.",
            changed > 0 ? Msg.Ok : Msg.Dim);
    }

    /// <summary>Edit → Align Columns (Cmd+Alt+L): the assembler of the lines chosen, or of the whole file, put in
    /// Devpac's columns (<see cref="AsmColumns"/>), one step to undo; the caret stays by the letter it was at.</summary>
    private void AlignColumns()
    {
        if (Active is not { } doc) return;
        if (doc.Basic)
        {
            AddMessage("Align Columns is for assembler: a Basic program's lines have no columns.", Msg.Dim);
            return;
        }
        var ed = doc.Editor;
        var document = ed.Document;
        int first = 1, last = document.LineCount;
        var chosen = ed.SelectionLength > 0;
        if (chosen)
        {
            first = document.GetLineByOffset(ed.SelectionStart).LineNumber;
            var end = document.GetLineByOffset(ed.SelectionStart + ed.SelectionLength);
            last = end.LineNumber > first && ed.SelectionStart + ed.SelectionLength == end.Offset ? end.LineNumber - 1 : end.LineNumber;
        }
        var lines = Enumerable.Range(first, last - first + 1).Select(n => document.GetText(document.GetLineByNumber(n))).ToList();
        var aligned = AsmColumns.Align(lines);
        var caret = ed.TextArea.Caret;
        var (caretLine, caretColumn) = (caret.Line, caret.Column);
        var changed = 0;
        document.BeginUpdate();                             // (one step to undo)
        for (var i = 0; i < lines.Count; i++)
        {
            if (aligned[i] == lines[i]) continue;
            var line = document.GetLineByNumber(first + i);
            document.Replace(line.Offset, line.Length, aligned[i]);
            changed++;
        }
        document.EndUpdate();
        if (caretLine >= first && caretLine <= last)
        {
            // (by the same letter: as many before it that are not space)
            var was = lines[caretLine - first];
            var letters = was[..Math.Min(was.Length, caretColumn - 1)].Count(c => !char.IsWhiteSpace(c));
            var now = aligned[caretLine - first];
            var column = 0;
            for (var seen = 0; column < now.Length && seen < letters; column++)
                if (!char.IsWhiteSpace(now[column])) seen++;
            if (caretColumn - 1 < was.Length && !char.IsWhiteSpace(was[caretColumn - 1]))
                while (column < now.Length && char.IsWhiteSpace(now[column])) column++;     // (before a word: before it still)
            else if (letters == 0) column = Math.Min(caretColumn - 1, now.TakeWhile(char.IsWhiteSpace).Count());
            caret.Position = new AvaloniaEdit.TextViewPosition(caretLine, column + 1);
        }
        if (chosen)
        {
            var from = document.GetLineByNumber(first).Offset;
            ed.Select(from, document.GetLineByNumber(last).EndOffset - from);
        }
        var where = chosen ? "in the lines chosen" : "in the file";
        AddMessage(changed > 0
            ? $"Columns aligned {where}: {changed} line{(changed == 1 ? "" : "s")} changed. Cmd+Z undoes it."
            : $"The columns {where} are aligned already.", changed > 0 ? Msg.Ok : Msg.Dim);
    }

    /// <summary>Comment Lines (Cmd+/): the lines of the selection (or the caret's) made comments, or no longer
    /// (Comments), as one step to undo.</summary>
    private void ToggleComment()
    {
        if (Active?.Editor is not { } ed) return;
        var document = ed.Document;
        int from = ed.SelectionStart, to = ed.SelectionStart + ed.SelectionLength;
        var first = document.GetLineByOffset(from);
        var last = document.GetLineByOffset(to);
        if (ed.SelectionLength > 0 && last.LineNumber > first.LineNumber && to == last.Offset) last = last.PreviousLine;
        int start = first.Offset, length = last.EndOffset - first.Offset;
        var text = document.GetText(start, length);
        var toggled = Comments.Toggle(text);
        if (toggled == text) return;
        var caret = ed.CaretOffset;
        var several = ed.SelectionLength > 0;
        document.Replace(start, length, toggled);
        if (several) ed.Select(start, toggled.Length);
        else ed.CaretOffset = Math.Clamp(caret + toggled.Length - text.Length, start, start + toggled.Length);
    }

    private void Zoom(int step)
    {
        _settings.FontSize = Math.Clamp(_settings.FontSize + step, 9, 32);
        foreach (var d in _docs) d.Editor.FontSize = _settings.FontSize;
    }

    // ── Lines moved and duplicated (LineEdits) ───────────────────────

    private bool InText() => Active?.Editor.TextArea.IsKeyboardFocusWithin == true;

    private void MoveLines(int direction)
    {
        if (Active?.Editor is not { } ed) return;
        if (LineEdits.Move(ed.Document, ed.SelectionStart, ed.SelectionLength, direction) is not var (start, length)) return;
        if (length > 0) ed.Select(start, length);
        else ed.CaretOffset = start;
        ed.TextArea.Caret.BringCaretToView();
    }

    private void DuplicateLines()
    {
        if (Active?.Editor is not { } ed) return;
        var (start, length) = LineEdits.Duplicate(ed.Document, ed.SelectionStart, ed.SelectionLength);
        if (length > 0) ed.Select(start, length);
        else ed.CaretOffset = start;
        ed.TextArea.Caret.BringCaretToView();
    }

    // ── Checked as it is typed ───────────────────────────────────────

    /// <summary>The file checked a moment after the typing stops: assembled (or compiled) in the
    /// background as it is, unsaved, its errors marked; its warnings too, the assembler's (moveq past
    /// 127) and Lint's (D0 read after a ROM call that changes it). The caret's line's in the status bar.</summary>
    private void CheckSoon(EditorDocument doc)
    {
        if (doc.Path is { } p && System.IO.Path.GetExtension(p).ToLowerInvariant() is not (".s" or ".bas")) return;
        doc.Checking ??= new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(800) };
        doc.Checking.Stop();
        doc.Checking.Tick -= OnCheck;
        doc.Checking.Tick += OnCheck;
        doc.Checking.Tag = doc;
        doc.Checking.Start();
    }

    private void OnCheck(object? sender, EventArgs e)
    {
        if (sender is not DispatcherTimer { Tag: EditorDocument doc } timer) return;
        timer.Stop();
        if (!_docs.Contains(doc)) return;
        var text = doc.Editor.Document.Text;
        var version = doc.Version;
        var basic = doc.Basic;
        var encoding = doc.Format.Encoding;
        var path = System.IO.Path.GetFullPath(doc.Path ?? System.IO.Path.Combine(_project.Folder ?? Environment.CurrentDirectory, basic ? "untitled.bas" : "untitled.s"));
        _ = Task.Run(() =>
        {
            try
            {
                var options = new AssemblerOptions();
                options.IncludePaths.Add(Builder.SdkPath);
                var result = basic ? Nova68.Basic.BasicCompiler.CompileText(text, path, options).Assembly : M68kAssembler.AssembleText(text, path, options, encoding);
                var lint = basic ? [] : Lint.Check(text, name => CodeHelp.Sdk.TryGetValue(name, out var entry) && entry.Text.Contains('→'));
                Dispatcher.UIThread.Post(() => ShowCheck(doc, version, path, result, lint));
            }
            catch (Exception) { }                       // (a check that cannot be made: none shown)
        });
    }

    private void ShowCheck(EditorDocument doc, int version, string path, AssemblyResult result, List<Lint.Note> lint)
    {
        if (doc.Version != version || !_docs.Contains(doc)) return;
        bool Here(Diagnostic d) => d.Line > 0 && string.Equals(System.IO.Path.GetFullPath(d.File), path, StringComparison.Ordinal);
        var notes = new Dictionary<int, (string, bool)>();
        foreach (var w in result.Warnings.Where(Here)) notes[w.Line] = (w.Message, false);
        foreach (var n in lint) notes[n.Line] = (n.Message, false);
        foreach (var err in result.Errors.Where(Here)) notes[err.Line] = (err.Message, true);
        doc.Notes = notes;
        (doc.Assembled, doc.AssembledVersion, doc.AssembledPath) = (result, version, path);
        doc.Errors.Set(notes.Where(n => n.Value.Item2).Select(n => n.Key));
        doc.Warnings.Set(notes.Where(n => !n.Value.Item2).Select(n => n.Key));
        doc.Editor.TextArea.TextView.InvalidateLayer(AvaloniaEdit.Rendering.KnownLayer.Background);
        if (doc == Active) UpdatePosition();
    }
}
