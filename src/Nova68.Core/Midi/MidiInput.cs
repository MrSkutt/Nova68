namespace Nova68.Core.Midi;

/// <summary>A message from a MIDI controller: the port it came in on, and its status and data bytes
/// (a note, a knob turned …).</summary>
public readonly record struct MidiMessage(string Port, byte Status, byte Data1, byte Data2)
{
    /// <summary>Its channel, 0–15.</summary>
    public int Channel => Status & 0x0F;

    /// <summary>What it is: $80 note off, $90 note on, $B0 a controller, $E0 pitch bend …</summary>
    public int Kind => Status & 0xF0;

    /// <summary>A key pressed (a note on with a velocity: one of 0 is a key let go).</summary>
    public bool IsNoteOn => Kind == 0x90 && Data2 > 0;

    /// <summary>A key let go.</summary>
    public bool IsNoteOff => Kind == 0x80 || (Kind == 0x90 && Data2 == 0);

    /// <summary>A controller (a knob, a fader, a pedal): <see cref="Data1"/> its number, <see cref="Data2"/> its value 0–127.</summary>
    public bool IsControl => Kind == 0xB0;

    /// <summary>A program change (a sound chosen on the controller): <see cref="Data1"/> the program, 0–127.</summary>
    public bool IsProgram => Kind == 0xC0;

    public override string ToString() => $"{Port}: {Status:X2} {Data1:X2} {Data2:X2}";
}

/// <summary>
/// The computer's MIDI inputs: every controller plugged in, each message from any of them told by
/// <see cref="Received"/>, on a thread of the MIDI system's own. CoreMIDI on a Mac, the Windows
/// multimedia calls on Windows, ALSA's raw MIDI devices on Linux. One for the whole program:
/// <see cref="Shared"/>.
/// </summary>
public abstract class MidiInput : IDisposable
{
    private static MidiInput? _shared;
    private static bool _tried;
    private static readonly object Gate = new();

    /// <summary>The computer's MIDI inputs, opened the first time they are asked for; null where there are none to
    /// open (no MIDI system, or it failed).</summary>
    public static MidiInput? Shared
    {
        get
        {
            lock (Gate)
            {
                if (_tried) return _shared;
                _tried = true;
                try
                {
                    _shared = OperatingSystem.IsMacOS() ? new CoreMidiInput()
                        : OperatingSystem.IsWindows() ? new WindowsMidiInput()
                        : OperatingSystem.IsLinux() ? new LinuxMidiInput()
                        : null;
                }
                catch (Exception e) when (e is DllNotFoundException or EntryPointNotFoundException or InvalidOperationException
                                              or IOException or UnauthorizedAccessException)
                {
                    _shared = null;
                }
                return _shared;
            }
        }
    }

    /// <summary>The names of the inputs listened to.</summary>
    public abstract IReadOnlyList<string> Ports { get; }

    /// <summary>Looks again for controllers: one plugged in since is listened to, one taken away forgotten.</summary>
    public abstract void Rescan();

    /// <summary>A message came, from any controller (on the MIDI system's thread: hand it on to the UI's).</summary>
    public event Action<MidiMessage>? Received;

    protected void Raise(MidiMessage message) => Received?.Invoke(message);

    public abstract void Dispose();
}

/// <summary>
/// MIDI bytes made messages, as they come from a port: running status (a status kept for the messages
/// after it), the clock's and other real-time bytes anywhere (left out), and system exclusive messages
/// skipped whole.
/// </summary>
public sealed class MidiParser
{
    private byte _status;
    private readonly byte[] _data = new byte[2];
    private int _have;
    private bool _inSysex;

    /// <summary>The bytes <paramref name="bytes"/> fed in: each message whole is given to <paramref name="message"/>
    /// (status, data 1, data 2; 0 for a message of one data byte).</summary>
    public void Feed(ReadOnlySpan<byte> bytes, Action<byte, byte, byte> message)
    {
        foreach (var b in bytes)
        {
            if (b >= 0xF8) continue;                            // real time: the clock, start, stop …
            if (b == 0xF0) { _inSysex = true; _status = 0; continue; }
            if (b == 0xF7) { _inSysex = false; continue; }
            if (b >= 0x80)
            {
                _inSysex = false;
                _status = b >= 0xF0 ? (byte)0 : b;              // (system common: none of ours, and it ends running status)
                _have = 0;
                continue;
            }
            if (_inSysex || _status == 0) continue;
            _data[_have++] = b;
            if (_have < Length(_status)) continue;
            message(_status, _data[0], _have > 1 ? _data[1] : (byte)0);
            _have = 0;
        }
    }

    // The data bytes a channel message has
    private static int Length(byte status) => (status & 0xF0) is 0xC0 or 0xD0 ? 1 : 2;
}
