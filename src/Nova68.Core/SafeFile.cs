using System.Text;

namespace Nova68.Core;

/// <summary>
/// Files written so that the old one is never lost: the new contents go to a file of their own beside
/// it, and take its name only when they are all there. On a full disk (or when the computer stops half
/// way) the old file is as it was. .NET's own File.WriteAllText empties the file first, and deletes it
/// when the disk is full.
/// </summary>
public static class SafeFile
{
    private static readonly UTF8Encoding Utf8 = new(encoderShouldEmitUTF8Identifier: false);

    /// <summary>The text (as UTF-8 without a mark, or as <paramref name="encoding"/> has it) in place of what the file had.</summary>
    public static void WriteAllText(string path, string text, Encoding? encoding = null)
    {
        encoding ??= Utf8;
        WriteAllBytes(path, [.. encoding.GetPreamble(), .. encoding.GetBytes(text)]);
    }

    /// <summary>The bytes in place of what the file had, or an exception and the file as it was.</summary>
    /// <exception cref="IOException">It could not be written (the disk is full …).</exception>
    /// <exception cref="UnauthorizedAccessException">It may not be written.</exception>
    public static void WriteAllBytes(string path, byte[] bytes)
    {
        path = Target(path);
        CheckWritable(path);
        var temp = Beside(path);
        try
        {
            File.WriteAllBytes(temp, bytes);
        }
        catch (UnauthorizedAccessException) when (File.Exists(path))
        {
            File.WriteAllBytes(path, bytes);            // (a file that may be written in a folder that may not)
            return;
        }
        catch
        {
            Forget(temp);
            throw;
        }
        Replace(temp, path);
    }

    /// <summary>What <paramref name="write"/> writes in place of what the file had; if it fails, the file as it was (or none).</summary>
    public static void Write(string path, Action<Stream> write)
    {
        path = Target(path);
        CheckWritable(path);
        var there = File.Exists(path);
        var to = there ? Beside(path) : path;
        try
        {
            using var stream = File.Create(to);
            write(stream);
        }
        catch
        {
            Forget(to);
            throw;
        }
        if (there) Replace(to, path);
    }

    /// <summary>The file a path leads to: where a link points, so that the link stays one.</summary>
    internal static string Target(string path)
    {
        path = Path.GetFullPath(path);
        try { return File.ResolveLinkTarget(path, returnFinalTarget: true)?.FullName ?? path; }
        catch (IOException) { return path; }
    }

    /// <summary>A name beside the file for its new contents, hidden, and no other's.</summary>
    internal static string Beside(string path)
    {
        var folder = Path.GetDirectoryName(path)!;
        try
        {
            // (one left by a machine that was stopped while it wrote)
            foreach (var old in Directory.EnumerateFiles(folder, ".n68-*.tmp"))
                if (File.GetLastWriteTimeUtc(old) < DateTime.UtcNow.AddDays(-1)) Forget(old);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
        return Path.Combine(folder, $".n68-{Guid.NewGuid():N}.tmp");
    }

    /// <summary>A file that is write-protected is not written over (a new name in its place would get past that).</summary>
    internal static void CheckWritable(string path)
    {
        if (File.Exists(path) && (File.GetAttributes(path) & FileAttributes.ReadOnly) != 0)
            throw new UnauthorizedAccessException($"{Path.GetFileName(path)} is write-protected.");
    }

    /// <summary>The new contents take the file's name, with the rights it had.</summary>
    internal static void Replace(string temp, string path)
    {
        try
        {
            if (!OperatingSystem.IsWindows() && File.Exists(path)) File.SetUnixFileMode(temp, File.GetUnixFileMode(path));
            try { File.Move(temp, path, overwrite: true); }
            catch (Exception e) when (OperatingSystem.IsWindows() && e is IOException or UnauthorizedAccessException)
            {
                File.Copy(temp, path, overwrite: true);   // (Windows: one that is being read keeps its name)
                Forget(temp);
            }
        }
        catch
        {
            Forget(temp);
            throw;
        }
    }

    internal static void Forget(string temp)
    {
        try { File.Delete(temp); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}
