using System.Collections.Concurrent;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

namespace Nova68.Core.Midi;

/// <summary>
/// Windows's MIDI inputs, through the multimedia calls (winmm): each device opened with a callback, which
/// the system calls with each short message. A device is known by its number, which changes as devices
/// come and go: when the names differ, all are opened again.
/// </summary>
public sealed unsafe class WindowsMidiInput : MidiInput
{
    private const uint CallbackFunction = 0x0003_0000;
    private const uint MimData = 0x3C3;

    private static WindowsMidiInput? _instance;
    private readonly ConcurrentDictionary<nint, Device> _devices = new();   // by its number + 1 (the callback's instance)
    private readonly object _gate = new();

    private sealed record Device(nint Handle, string Name, MidiParser Parser);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct MidiInCaps
    {
        public ushort Manufacturer, Product;
        public uint DriverVersion;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name;
        public uint Support;
    }

    internal WindowsMidiInput()
    {
        _instance = this;
        Rescan();
    }

    public override IReadOnlyList<string> Ports => [.. _devices.Values.Select(d => d.Name)];

    public override void Rescan()
    {
        lock (_gate)
        {
            var names = new List<string>();
            var count = midiInGetNumDevs();
            for (uint i = 0; i < count; i++)
                names.Add(midiInGetDevCapsW(i, out var caps, (uint)Marshal.SizeOf<MidiInCaps>()) == 0 ? caps.Name : $"MIDI {i + 1}");
            if (names.SequenceEqual(_devices.OrderBy(d => d.Key).Select(d => d.Value.Name))) return;
            CloseAll();
            for (var i = 0; i < names.Count; i++)
            {
                var instance = (nint)(i + 1);
                if (midiInOpen(out var handle, (uint)i, (nint)(delegate* unmanaged[Stdcall]<nint, uint, nint, nint, nint, void>)&Callback,
                        instance, CallbackFunction) != 0) continue;     // (another program has it)
                _devices[instance] = new Device(handle, names[i], new MidiParser());
                midiInStart(handle);
            }
        }
    }

    [UnmanagedCallersOnly(CallConvs = [typeof(CallConvStdcall)])]
    private static void Callback(nint handle, uint message, nint instance, nint param1, nint param2)
    {
        try
        {
            if (message != MimData || _instance is not { } input || !input._devices.TryGetValue(instance, out var device)) return;
            Span<byte> bytes = [(byte)param1, (byte)(param1 >> 8), (byte)(param1 >> 16)];
            lock (device.Parser)
                device.Parser.Feed(bytes, (status, d1, d2) => input.Raise(new MidiMessage(device.Name, status, d1, d2)));
        }
        catch (Exception)
        {
            // (nothing may be thrown back into the system)
        }
    }

    private void CloseAll()
    {
        foreach (var d in _devices.Values)
        {
            midiInStop(d.Handle);
            midiInReset(d.Handle);
            midiInClose(d.Handle);
        }
        _devices.Clear();
    }

    public override void Dispose()
    {
        lock (_gate) CloseAll();
        if (ReferenceEquals(_instance, this)) _instance = null;
    }

    [DllImport("winmm.dll")] private static extern uint midiInGetNumDevs();
    [DllImport("winmm.dll", CharSet = CharSet.Unicode)] private static extern int midiInGetDevCapsW(nuint id, out MidiInCaps caps, uint size);
    [DllImport("winmm.dll")] private static extern int midiInOpen(out nint handle, uint id, nint callback, nint instance, uint flags);
    [DllImport("winmm.dll")] private static extern int midiInStart(nint handle);
    [DllImport("winmm.dll")] private static extern int midiInStop(nint handle);
    [DllImport("winmm.dll")] private static extern int midiInReset(nint handle);
    [DllImport("winmm.dll")] private static extern int midiInClose(nint handle);
}
