using System.Collections.Concurrent;
using System.Runtime.InteropServices;
using System.Text;

namespace Nova68.Core.Midi;

/// <summary>
/// A Mac's MIDI inputs, through CoreMIDI: a client with an input port that every source is connected to
/// (a controller plugged in later too: CoreMIDI says its setup changed, on the run loop of the thread
/// that made the client, the UI's in the editor). Each source's bytes go through a <see cref="MidiParser"/>
/// of its own.
/// </summary>
public sealed unsafe class CoreMidiInput : MidiInput
{
    private const string CoreMidi = "/System/Library/Frameworks/CoreMIDI.framework/CoreMIDI";
    private const string CoreFoundation = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation";
    private const uint Utf8 = 0x0800_0100;
    private const int SetupChanged = 1;                 // kMIDIMsgSetupChanged

    private static CoreMidiInput? _instance;            // (where CoreMIDI's callbacks find it)
    private readonly uint _client, _port;
    private readonly nint _nameKey, _displayNameKey;
    private readonly ConcurrentDictionary<uint, Source> _sources = new();
    private readonly object _gate = new();

    private sealed record Source(string Name, MidiParser Parser);

    internal CoreMidiInput()
    {
        _instance = this;
        var name = CFString("Nova 68");
        var made = MIDIClientCreate(name, (nint)(delegate* unmanaged<nint, nint, void>)&Notified, 0, out _client);
        CFRelease(name);
        if (made != 0) throw new InvalidOperationException($"CoreMIDI made no client ({made})");
        name = CFString("Nova 68 in");
        made = MIDIInputPortCreate(_client, name, (nint)(delegate* unmanaged<nint, nint, nint, void>)&Read, 0, out _port);
        CFRelease(name);
        if (made != 0) throw new InvalidOperationException($"CoreMIDI made no input port ({made})");
        // (the properties' names are CoreMIDI's to fill in as it starts: read after the client)
        var lib = NativeLibrary.Load(CoreMidi);
        _nameKey = Marshal.ReadIntPtr(NativeLibrary.GetExport(lib, "kMIDIPropertyName"));
        _displayNameKey = Marshal.ReadIntPtr(NativeLibrary.GetExport(lib, "kMIDIPropertyDisplayName"));
        Rescan();
    }

    public override IReadOnlyList<string> Ports => [.. _sources.Values.Select(s => s.Name).Order(StringComparer.OrdinalIgnoreCase)];

    public override void Rescan()
    {
        lock (_gate)
        {
            var now = new HashSet<uint>();
            var count = MIDIGetNumberOfSources();
            for (nuint i = 0; i < count; i++)
            {
                var source = MIDIGetSource(i);
                if (source == 0 || !now.Add(source) || _sources.ContainsKey(source)) continue;
                _sources[source] = new Source(Name(source), new MidiParser());
                MIDIPortConnectSource(_port, source, (nint)source);
            }
            foreach (var gone in _sources.Keys.Where(k => !now.Contains(k)).ToList())
            {
                MIDIPortDisconnectSource(_port, gone);
                _sources.TryRemove(gone, out _);
            }
        }
    }

    // A source's name: its own, else the one with its device's
    private string Name(uint endpoint)
    {
        foreach (var key in new[] { _nameKey, _displayNameKey })
        {
            if (MIDIObjectGetStringProperty(endpoint, key, out var text) != 0 || text == 0) continue;
            var buffer = new byte[512];
            var ok = CFStringGetCString(text, buffer, buffer.Length, Utf8);
            CFRelease(text);
            if (ok) return Encoding.UTF8.GetString(buffer, 0, Array.IndexOf(buffer, (byte)0) is var end and >= 0 ? end : buffer.Length);
        }
        return $"MIDI {endpoint}";
    }

    // A list of packets from a source: each packet's bytes, the packets four-aligned on ARM (MIDIPacketNext)
    [UnmanagedCallersOnly]
    private static void Read(nint list, nint readRefCon, nint sourceRefCon)
    {
        try
        {
            _instance?.Packets((byte*)list, (uint)sourceRefCon);
        }
        catch (Exception)
        {
            // (nothing may be thrown back into CoreMIDI)
        }
    }

    private void Packets(byte* list, uint source)
    {
        if (!_sources.TryGetValue(source, out var from)) return;
        var count = *(uint*)list;
        var packet = list + 4;
        var aligned = RuntimeInformation.ProcessArchitecture is Architecture.Arm64 or Architecture.Arm;
        for (var n = 0; n < count; n++)
        {
            var length = *(ushort*)(packet + 8);
            var data = packet + 10;
            lock (from.Parser)
                from.Parser.Feed(new ReadOnlySpan<byte>(data, length), (status, d1, d2) => Raise(new MidiMessage(from.Name, status, d1, d2)));
            packet = data + length;
            if (aligned) packet = (byte*)(((nuint)packet + 3) & ~(nuint)3);
        }
    }

    // The setup changed (a controller plugged in or taken away): looked through again
    [UnmanagedCallersOnly]
    private static void Notified(nint message, nint refCon)
    {
        try
        {
            if (*(int*)message == SetupChanged) _instance?.Rescan();
        }
        catch (Exception)
        {
            // (as Read)
        }
    }

    /// <summary>A MIDI source of the program's own that other programs, and this one's input, see as a controller:
    /// what is sent through it comes in as from a keyboard (for tests).</summary>
    public sealed class VirtualSource : IDisposable
    {
        private readonly uint _endpoint;

        public VirtualSource(CoreMidiInput input, string name)
        {
            var text = CFString(name);
            var made = MIDISourceCreate(input._client, text, out _endpoint);
            CFRelease(text);
            if (made != 0) throw new InvalidOperationException($"CoreMIDI made no source ({made})");
        }

        /// <summary>The bytes <paramref name="bytes"/> sent at once, as one packet.</summary>
        public void Send(params byte[] bytes)
        {
            var list = stackalloc byte[16 + bytes.Length];
            *(uint*)list = 1;
            *(ulong*)(list + 4) = 0;                            // (now)
            *(ushort*)(list + 12) = (ushort)bytes.Length;
            for (var i = 0; i < bytes.Length; i++) list[14 + i] = bytes[i];
            MIDIReceived(_endpoint, (nint)list);
        }

        public void Dispose() => MIDIEndpointDispose(_endpoint);
    }

    public override void Dispose()
    {
        MIDIClientDispose(_client);
        if (ReferenceEquals(_instance, this)) _instance = null;
    }

    private static nint CFString(string s) => CFStringCreateWithCString(0, s, Utf8);

    [DllImport(CoreMidi)] private static extern int MIDIClientCreate(nint name, nint notify, nint refCon, out uint client);
    [DllImport(CoreMidi)] private static extern int MIDIClientDispose(uint client);
    [DllImport(CoreMidi)] private static extern int MIDIInputPortCreate(uint client, nint name, nint read, nint refCon, out uint port);
    [DllImport(CoreMidi)] private static extern int MIDIPortConnectSource(uint port, uint source, nint refCon);
    [DllImport(CoreMidi)] private static extern int MIDIPortDisconnectSource(uint port, uint source);
    [DllImport(CoreMidi)] private static extern nuint MIDIGetNumberOfSources();
    [DllImport(CoreMidi)] private static extern uint MIDIGetSource(nuint index);
    [DllImport(CoreMidi)] private static extern int MIDIObjectGetStringProperty(uint obj, nint property, out nint text);
    [DllImport(CoreMidi)] private static extern int MIDISourceCreate(uint client, nint name, out uint source);
    [DllImport(CoreMidi)] private static extern int MIDIReceived(uint source, nint packets);
    [DllImport(CoreMidi)] private static extern int MIDIEndpointDispose(uint endpoint);
    [DllImport(CoreFoundation)] private static extern nint CFStringCreateWithCString(nint allocator, string text, uint encoding);
    [DllImport(CoreFoundation)] private static extern bool CFStringGetCString(nint text, byte[] buffer, nint size, uint encoding);
    [DllImport(CoreFoundation)] private static extern void CFRelease(nint obj);
}
