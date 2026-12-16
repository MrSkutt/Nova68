using Renci.SshNet;
using Renci.SshNet.Common;

namespace Nova68.Ssh;

/// <summary>
/// The person's own SSH keys, as ssh finds them: ~/.ssh/id_ed25519, id_ecdsa and id_rsa. One with a
/// passphrase is opened with it.
/// </summary>
public static class SshKeys
{
    public static string Folder { get; set; } = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".ssh");

    /// <summary>The key files there are.</summary>
    public static IReadOnlyList<string> Files() =>
        [.. new[] { "id_ed25519", "id_ecdsa", "id_rsa" }.Select(n => Path.Combine(Folder, n)).Where(File.Exists)];

    /// <summary>The key at <paramref name="path"/>, opened with <paramref name="passphrase"/> (null none) → it; or null,
    /// <paramref name="needsPassphrase"/> true if it has one (and it was none or wrong), false if it cannot be read.</summary>
    public static PrivateKeyFile? Open(string path, string? passphrase, out bool needsPassphrase)
    {
        needsPassphrase = false;
        try
        {
            return passphrase is null ? new PrivateKeyFile(path) : new PrivateKeyFile(path, passphrase);
        }
        catch (SshPassPhraseNullOrEmptyException)
        {
            needsPassphrase = true;
        }
        catch (SshException e) when (passphrase is not null && e.Message.Contains("passphrase", StringComparison.OrdinalIgnoreCase))
        {
            needsPassphrase = true;
        }
        catch (Exception e) when (e is SshException or IOException or UnauthorizedAccessException or ArgumentException
                                      or System.Security.Cryptography.CryptographicException or FormatException or NotSupportedException)
        {
        }
        return null;
    }

    /// <summary>The path as people say it: ~/.ssh/id_ed25519.</summary>
    public static string Shown(string path)
    {
        var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return path.StartsWith(home, StringComparison.Ordinal) ? "~" + path[home.Length..] : path;
    }
}
