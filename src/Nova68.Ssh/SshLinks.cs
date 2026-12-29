using System.Text;
using Nova68.Core;
using Renci.SshNet;
using Renci.SshNet.Common;

namespace Nova68.Ssh;

/// <summary>
/// Connections for programs (<see cref="INetLinks"/>), SSH too: TCP and TLS as <paramref name="inner"/>
/// makes them, ssh:// here with SSH.NET. The host keys trusted are kept in <paramref name="knownHosts"/>
/// (a line each: host:port, its kind, SHA256:its fingerprint).
/// </summary>
public sealed class SshLinks(INetLinks inner, string knownHosts) : INetLinks
{
    public INetLink Connect(string host, int port, bool tls, bool anyCertificate) => inner.Connect(host, port, tls, anyCertificate);

    public INetLink Pair(LinkCable cable) => inner.Pair(cable);

    public bool Reaches => inner.Reaches;

    public INetLink ConnectSsh(string user, string host, int port, int cols, int rows) => new SshLink(user, host, port, cols, rows, knownHosts);
}

/// <summary>
/// An SSH session, the program its terminal. Before the shell the host talks to the person through
/// it, as ssh does: what it asks shown as text (a host key it does not know: trusted?; the
/// password), what is typed read as lines (a password not shown). What goes wrong is said there
/// too, and then it is closed.
/// </summary>
public sealed class SshLink : INetLink
{
    private const int InMax = 256 << 10;
    private static readonly TimeSpan ConnectTimeout = TimeSpan.FromSeconds(20);
    private readonly object _lock = new();
    private readonly Queue<byte> _in = new();
    private readonly System.Threading.Channels.Channel<byte[]> _out = System.Threading.Channels.Channel.CreateUnbounded<byte[]>();
    private readonly List<byte> _typed = [];
    private readonly string _user, _host, _knownHosts;
    private readonly int _port;
    private TaskCompletionSource<string?>? _line;          // a line the host waits for (a prompt's answer)
    private bool _echo;
    private NetLinkState _state = NetLinkState.Open;        // (open at once: the conversation goes through it)
    private ShellStream? _shell;
    private SshClient? _client;
    private int _cols, _rows;
    private bool _closed;

    public SshLink(string user, string host, int port, int cols, int rows, string knownHosts)
    {
        (_user, _host, _port, _cols, _rows, _knownHosts) = (user, host, port, cols, rows, knownHosts);
        _ = Task.Run(Run);
    }

    public NetLinkState State { get { lock (_lock) return _state; } }
    public int Error => 0;
    public int Waiting { get { lock (_lock) return _in.Count; } }

    public int Read(Span<byte> into)
    {
        lock (_lock)
        {
            var n = Math.Min(into.Length, _in.Count);
            for (var i = 0; i < n; i++) into[i] = _in.Dequeue();
            return n;
        }
    }

    public int Write(ReadOnlySpan<byte> bytes)
    {
        lock (_lock)
        {
            if (_state != NetLinkState.Open || _closed) return 0;
            if (_shell is null)
            {
                Typed(bytes);
                return bytes.Length;
            }
        }
        _out.Writer.TryWrite(bytes.ToArray());
        return bytes.Length;
    }

    public void Resize(int cols, int rows)
    {
        ShellStream? shell;
        lock (_lock)
        {
            (_cols, _rows) = (cols, rows);
            shell = _shell;
        }
        try { shell?.ChangeWindowSize((uint)cols, (uint)rows, 0, 0); }
        catch (Exception) { }
    }

    public void Dispose()
    {
        lock (_lock)
        {
            if (_closed) return;
            _closed = true;
            _line?.TrySetResult(null);
        }
        _out.Writer.TryComplete();
    }

    // ── The conversation before the shell ──

    // What the program wrote while the host waits for a line: Return ends it, Backspace takes one out
    private void Typed(ReadOnlySpan<byte> bytes)
    {
        foreach (var b in bytes)
        {
            if (b is 13 or 10)
            {
                if (_line is null) continue;
                var line = Encoding.UTF8.GetString([.. _typed]);
                _typed.Clear();
                SayLocked("\r\n");
                var waiting = _line;
                _line = null;
                waiting.TrySetResult(line);
            }
            else if (b is 8 or 127)
            {
                if (_typed.Count == 0) continue;
                _typed.RemoveAt(_typed.Count - 1);
                if (_echo) SayLocked("\b \b");
            }
            else if (b == 3)                                    // Ctrl+C: given up
            {
                _typed.Clear();
                var waiting = _line;
                _line = null;
                waiting?.TrySetResult(null);
            }
            else if (b >= 32 && _line is not null)
            {
                _typed.Add(b);
                if (_echo) _in.Enqueue(b);
            }
        }
    }

    private void SayLocked(string text)
    {
        foreach (var b in Encoding.UTF8.GetBytes(text))
            if (_in.Count < InMax) _in.Enqueue(b);
    }

    private void Say(string text)
    {
        lock (_lock) SayLocked(text);
    }

    // The text said, then a line typed (shown or not) → it, or null if it was given up or closed
    private Task<string?> Ask(string text, bool echo)
    {
        lock (_lock)
        {
            SayLocked(text);
            _echo = echo;
            _typed.Clear();
            _line = new TaskCompletionSource<string?>(TaskCreationOptions.RunContinuationsAsynchronously);
            if (_closed) _line.TrySetResult(null);
            return _line.Task;
        }
    }

    // Said, and closed: what was said can still be read
    private void End(string text)
    {
        Say(text);
        lock (_lock) _state = NetLinkState.Closed;
    }

    // ── The session ──

    private async Task Run()
    {
        try
        {
            if (!await LogIn()) return;
            var shell = _client!.CreateShellStream("xterm-256color", (uint)_cols, (uint)_rows, 0, 0, 16384);
            shell.DataReceived += (_, e) =>
            {
                lock (_lock)
                    foreach (var b in e.Data)
                        if (_in.Count < InMax) _in.Enqueue(b);
            };
            shell.Closed += (_, _) => End("");
            lock (_lock)
            {
                _shell = shell;
                if (_typed.Count > 0) _out.Writer.TryWrite([.. _typed]);   // (typed after the last prompt)
                _typed.Clear();
            }
            Resize(_cols, _rows);                                  // (if it changed meanwhile)
            await foreach (var bytes in _out.Reader.ReadAllAsync())
            {
                shell.Write(bytes, 0, bytes.Length);
                shell.Flush();
            }
        }
        catch (Exception e) when (e is SshException or System.Net.Sockets.SocketException or IOException or ObjectDisposedException
                                      or InvalidOperationException)
        {
            End(_trustRefused ? "" : $"\r\nssh: {e.Message}\r\n");          // (a key not trusted: said already)
        }
        finally
        {
            try { _shell?.Dispose(); } catch (Exception) { }
            try { _client?.Disconnect(); _client?.Dispose(); } catch (Exception) { }
            lock (_lock)
                if (_state == NetLinkState.Open) _state = NetLinkState.Closed;
        }
    }

    // Connected and logged in: the person's keys (~/.ssh; a passphrase asked for one that has it), then
    // keyboard-interactive (as a server's PAM asks), else a password (three tries)
    private async Task<bool> LogIn()
    {
        var keys = new List<IPrivateKeySource>();
        foreach (var file in SshKeys.Files())
        {
            if (SshKeys.Open(file, null, out var locked) is { } key)
            {
                keys.Add(key);
                continue;
            }
            for (var attempt = 0; locked && attempt < 3; attempt++)
            {
                var phrase = await Ask($"Enter passphrase for key '{SshKeys.Shown(file)}' (Return: without it): ", false);
                if (string.IsNullOrEmpty(phrase)) break;
                if (SshKeys.Open(file, phrase, out locked) is { } opened) keys.Add(opened);
                else if (locked) Say("Bad passphrase, try again.\r\n");
            }
        }
        var interactive = new KeyboardInteractiveAuthenticationMethod(_user);
        interactive.AuthenticationPrompt += (_, e) =>
        {
            if (!string.IsNullOrWhiteSpace(e.Instruction)) Say(e.Instruction.TrimEnd() + "\r\n");
            foreach (var prompt in e.Prompts)
                prompt.Response = Ask(prompt.Request, prompt.IsEchoed).GetAwaiter().GetResult() ?? throw new SshAuthenticationException("Given up.");
        };
        AuthenticationMethod[] methods = keys.Count > 0 ? [new PrivateKeyAuthenticationMethod(_user, [.. keys]), interactive] : [interactive];
        try
        {
            await Connect(new ConnectionInfo(_host, _port, _user, methods));
            return true;
        }
        catch (SshAuthenticationException e) when (!e.Message.Contains("Given up") && !_trustRefused)
        {
            if (e.Message.Contains("password", StringComparison.OrdinalIgnoreCase) || e.Message.Contains("keyboard-interactive")) { }
            else if (e.Message.Contains("publickey"))
            {
                End($"{_user}@{_host}: this server lets in only with a key (publickey), and it took none of those in {SshKeys.Shown(SshKeys.Folder)}.\r\n");
                return false;
            }
        }
        catch (SshAuthenticationException)
        {
            End(_trustRefused ? "" : "Given up.\r\n");
            return false;
        }
        for (var attempt = 0; attempt < 3; attempt++)
        {
            var password = await Ask($"{_user}@{_host}'s password: ", false);
            if (password is null)
            {
                End("Given up.\r\n");
                return false;
            }
            try
            {
                await Connect(new ConnectionInfo(_host, _port, _user, new PasswordAuthenticationMethod(_user, password)));
                return true;
            }
            catch (SshAuthenticationException)
            {
                Say("Permission denied, please try again.\r\n");
            }
        }
        End($"{_user}@{_host}: Permission denied.\r\n");
        return false;
    }

    private bool _trustRefused;

    // Connected, the host's key trusted (known, or the person says so)
    private async Task Connect(ConnectionInfo info)
    {
        info.Timeout = ConnectTimeout;
        try { _client?.Dispose(); } catch (Exception) { }
        var client = new SshClient(info);
        client.HostKeyReceived += (_, e) => e.CanTrust = Trusted(e);
        _client = client;
        await client.ConnectAsync(CancellationToken.None);
    }

    // The host's key: known, trusted; another than the one known, refused (a warning); new, asked
    private bool Trusted(HostKeyEventArgs e)
    {
        var place = $"{_host.ToLowerInvariant()}:{_port}";
        var print = "SHA256:" + e.FingerPrintSHA256;
        var known = KnownKey(place);
        if (known is not null)
        {
            if (known == $"{e.HostKeyName} {print}") return true;
            Say($"\r\nWARNING: the host key of {_host} is not the one it had: someone may be in between.\r\n"
                + $"It was {known}, now {e.HostKeyName} {print}.\r\nNot connected. (Take its line out of {_knownHosts} to trust the new one.)\r\n");
            _trustRefused = true;
            return false;
        }
        var answer = Ask($"The host {_host} is not known yet. Its key is\r\n  {e.HostKeyName} {print}\r\n"
            + "Trust it and connect (yes/no)? ", true).GetAwaiter().GetResult();
        if (answer is null || !answer.Trim().Equals("yes", StringComparison.OrdinalIgnoreCase))
        {
            Say("Not connected.\r\n");
            _trustRefused = true;
            return false;
        }
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(_knownHosts)!);
            File.AppendAllText(_knownHosts, $"{place} {e.HostKeyName} {print}\n");
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException) { }
        Say($"Trusted: kept in {Path.GetFileName(_knownHosts)}.\r\n");
        return true;
    }

    private string? KnownKey(string place)
    {
        try
        {
            if (!File.Exists(_knownHosts)) return null;
            foreach (var line in File.ReadLines(_knownHosts))
            {
                var parts = line.Split(' ', 2, StringSplitOptions.TrimEntries);
                if (parts.Length == 2 && parts[0].Equals(place, StringComparison.OrdinalIgnoreCase)) return parts[1];
            }
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException) { }
        return null;
    }
}
