using System.Text.Json;
using Nova68.Core;

namespace Nova68.Editor;

/// <summary>A text that was not saved: its file (null: it had none yet), its name, and what it was.</summary>
public sealed record UnsavedText(string? Path, string Name, bool Basic, string Text);

/// <summary>
/// Copies of the texts that are not saved, for an editor that did not get to ask about them (it crashed,
/// or the computer stopped). Each editor running has a folder of its own in <paramref name="root"/>, held by
/// a lock; one that no editor holds was left by one that is gone, and its texts are offered at the next start.
/// </summary>
public sealed class Recovery(string root) : IDisposable
{
    private static readonly List<Recovery> s_held = [];     // (kept: a lock let go by the garbage collector would be no lock)
    private string? _folder;
    private FileStream? _lock;
    private string _kept = "";

    /// <summary>The texts not saved, as they are now (none: the copies are taken away).</summary>
    public void Keep(IReadOnlyList<UnsavedText> texts)
    {
        try
        {
            if (texts.Count == 0)
            {
                if (_folder is not null && _kept.Length > 0) File.Delete(Path.Combine(_folder, "texts.json"));
                _kept = "";
                return;
            }
            var json = JsonSerializer.Serialize(texts);
            if (json == _kept) return;
            if (_folder is null)
            {
                var folder = Path.Combine(root, Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(folder);
                _lock = new FileStream(Path.Combine(folder, "lock"), FileMode.Create, FileAccess.ReadWrite, FileShare.None);
                _folder = folder;
                lock (s_held) s_held.Add(this);
            }
            SafeFile.WriteAllText(Path.Combine(_folder, "texts.json"), json);
            _kept = json;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }     // (no copy, then: tried again)
    }

    /// <summary>The texts left by editors that are gone, and their folders (<see cref="Forget"/> them when they are taken care of).</summary>
    public (List<UnsavedText> Texts, List<string> Folders) Left()
    {
        List<UnsavedText> texts = [];
        List<string> folders = [];
        if (!Directory.Exists(root)) return (texts, folders);
        foreach (var folder in Directory.GetDirectories(root).Where(f => f != _folder))
        {
            try
            {
                using (new FileStream(Path.Combine(folder, "lock"), FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None)) { }
                var file = Path.Combine(folder, "texts.json");
                if (File.Exists(file) && JsonSerializer.Deserialize<List<UnsavedText>>(File.ReadAllText(file)) is { Count: > 0 } left)
                {
                    texts.AddRange(left);
                    folders.Add(folder);
                }
                else Directory.Delete(folder, true);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { }   // (another editor's, or damaged)
        }
        return (texts, folders);
    }

    public static void Forget(IEnumerable<string> folders)
    {
        foreach (var folder in folders)
            try { Directory.Delete(folder, true); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }

    /// <summary>The editor closes as it should: nothing to come back to.</summary>
    public void Dispose()
    {
        _lock?.Dispose();
        lock (s_held) s_held.Remove(this);
        if (_folder is not null) Forget([_folder]);
        _folder = null;
        _kept = "";
    }
}
