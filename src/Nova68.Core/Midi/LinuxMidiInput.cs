using System.Collections.Concurrent;
using System.Text.RegularExpressions;

namespace Nova68.Core.Midi;

/// <summary>
/// Linux's MIDI inputs: ALSA's raw MIDI devices (/dev/snd/midiC<i>card</i>D<i>device</i>), each read as a
/// stream of bytes on a thread of its own, named as /proc/asound/cards names its card. One that another
/// program holds, or that may not be read (not in the audio group), is left out.
/// </summary>
public sealed partial class LinuxMidiInput : MidiInput
{
    private const string Devices = "/dev/snd";
    private readonly ConcurrentDictionary<string, Device> _open = new();     // by its path
    private readonly object _gate = new();
    private volatile bool _closed;

    private sealed record Device(string Name, FileStream Stream);

    internal LinuxMidiInput() => Rescan();

    public override IReadOnlyList<string> Ports => [.. _open.Values.Select(d => d.Name).Order(StringComparer.OrdinalIgnoreCase)];

    public override void Rescan()
    {
        if (!Directory.Exists(Devices)) return;
        lock (_gate)
        {
            var cards = CardNames();
            foreach (var path in Directory.GetFiles(Devices, "midiC*D*").Order())
            {
                if (_open.ContainsKey(path) || RawDevice().Match(Path.GetFileName(path)) is not { Success: true } m) continue;
                var card = int.Parse(m.Groups[1].Value);
                var device = int.Parse(m.Groups[2].Value);
                var name = cards.GetValueOrDefault(card, $"MIDI {card}") + (device > 0 ? $" {device + 1}" : "");
                FileStream stream;
                try
                {
                    stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, bufferSize: 1);
                }
                catch (Exception e) when (e is IOException or UnauthorizedAccessException)
                {
                    continue;
                }
                var opened = new Device(name, stream);
                _open[path] = opened;
                new Thread(() => Listen(path, opened)) { IsBackground = true, Name = "MIDI " + name }.Start();
            }
        }
    }

    // A device's bytes as they come, until it is taken away
    private void Listen(string path, Device device)
    {
        var parser = new MidiParser();
        var buffer = new byte[256];
        try
        {
            int n;
            while (!_closed && (n = device.Stream.Read(buffer, 0, buffer.Length)) > 0)
                parser.Feed(buffer.AsSpan(0, n), (status, d1, d2) => Raise(new MidiMessage(device.Name, status, d1, d2)));
        }
        catch (Exception e) when (e is IOException or ObjectDisposedException)
        {
            // (taken away, or closed)
        }
        _open.TryRemove(path, out _);
        device.Stream.Dispose();
    }

    // " 1 [M32            ]: USB-Audio - KOMPLETE KONTROL M32" → 1: "KOMPLETE KONTROL M32"
    private static Dictionary<int, string> CardNames()
    {
        var names = new Dictionary<int, string>();
        try
        {
            foreach (var line in File.ReadLines("/proc/asound/cards"))
                if (CardLine().Match(line) is { Success: true } m) names[int.Parse(m.Groups[1].Value)] = m.Groups[2].Value.Trim();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            // (no names: numbers)
        }
        return names;
    }

    [GeneratedRegex(@"^midiC(\d+)D(\d+)$")]
    private static partial Regex RawDevice();

    [GeneratedRegex(@"^\s*(\d+)\s*\[[^\]]*\]:\s*[^-]*-\s*(.+)$")]
    private static partial Regex CardLine();

    public override void Dispose()
    {
        _closed = true;
        foreach (var d in _open.Values) d.Stream.Dispose();
        _open.Clear();
    }
}
