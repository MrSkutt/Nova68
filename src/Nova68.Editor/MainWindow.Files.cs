using Avalonia.Controls;
using Avalonia.Threading;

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
