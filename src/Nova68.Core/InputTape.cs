using System.IO.Compression;
using System.Text;

namespace Nova68.Core;

/// <summary>
/// An input recording: the machine's state as it began (<see cref="Machine.SaveState"/>), and all the host gave it
/// after that (keys, text, the mouse, the controllers), each with the frame it came before; and what the programs read
/// from outside the machine (the clock: <see cref="HostInterface.FromOutside"/>). Played, the machine is put back in
/// that state and given the same, at the same frames: it does again exactly what it did, picture for picture. A bug
/// shown again, a game tried by itself, a demo of it.
///
/// The host gives input only between frames, so a frame is where each thing came. Recording: <see cref="Record"/>, then
/// <see cref="EndFrame"/> after each frame, and <see cref="Stop"/>. Playing: <see cref="Play"/>, then
/// <see cref="BeginFrame"/> before each frame (false when it is over) and <see cref="EndFrame"/> after it. Kept in a
/// file (<see cref="Save"/>, <see cref="Load"/>): "N68T", then the rest packed.
/// </summary>
public sealed class InputTape
{
    public const string Extension = ".n68tape";
    private static readonly byte[] Magic = "N68T"u8.ToArray();
    private const int Version = 1;

    private enum Kind : byte { Key, Text, Char, Mouse, Button, Wheel, Pad }

    private readonly record struct Given(int Frame, Kind Kind, int A, int B, string? Text = null, short[]? Pad = null);

    private readonly List<Given> _given = [];
    private readonly List<long> _outside = [];
    private Machine? _m;
    private Func<long, long>? _before;                  // what read from outside before (Rewind's), kept on
    private int _frame, _next, _nextOutside;
    private bool _recording, _playing;

    private InputTape(byte[] start, InputDevice.State input) => (Start, Input) = (start, input);

    /// <summary>The machine's state as the recording began.</summary>
    public byte[] Start { get; }

    /// <summary>The input's then (not in the machine's state: what is held, and what was given and not yet read).</summary>
    public InputDevice.State Input { get; }

    /// <summary>How many frames it holds.</summary>
    public int Frames { get; private set; }

    /// <summary>The frame it is at, recording or playing.</summary>
    public int Frame => _frame;

    public bool Recording => _recording;
    public bool Playing => _playing;

    /// <summary>A recording begun now, of what the host gives machine <paramref name="m"/> from here on.</summary>
    public static InputTape Record(Machine m)
    {
        var tape = new InputTape(m.SaveState(), m.Input.Save()) { _m = m, _recording = true };
        m.Input.Taping = tape;
        tape._before = m.Host.FromOutside;
        m.Host.FromOutside = tape.Outside;
        return tape;
    }

    /// <summary>The recording ends here.</summary>
    public void Stop()
    {
        if (_m is null) return;
        if (_recording) Frames = _frame;
        if (_m.Input.Taping == this) _m.Input.Taping = null;
        if (_m.Host.FromOutside == Outside) _m.Host.FromOutside = _before;
        _recording = _playing = false;
        _m = null;
    }

    /// <summary>It played on machine <paramref name="m"/> from its start: the machine put back as it was then.</summary>
    public void Play(Machine m)
    {
        if (_recording) throw new InvalidOperationException("Still recording");
        m.LoadState(Start);
        m.Input.Load(Input);
        _m = m;
        _playing = true;
        _frame = _next = _nextOutside = 0;
        _before = m.Host.FromOutside;
        m.Host.FromOutside = Outside;
    }

    /// <summary>Before a frame it plays: what came before it given → false when it is over (and nothing given).</summary>
    public bool BeginFrame()
    {
        if (!_playing || _m is null) return false;
        if (_frame >= Frames)
        {
            Stop();
            return false;
        }
        var input = _m.Input;
        for (; _next < _given.Count && _given[_next].Frame <= _frame; _next++)
        {
            var g = _given[_next];
            switch (g.Kind)
            {
                case Kind.Key: if (g.B != 0) input.KeyDown(g.A); else input.KeyUp(g.A); break;
                case Kind.Text: input.Text(g.Text ?? ""); break;
                case Kind.Char: input.Char(g.A); break;
                case Kind.Mouse: input.MouseMove(g.A, g.B); break;
                case Kind.Button: input.MouseButton(g.A, g.B != 0); break;
                case Kind.Wheel: input.Wheel(g.A); break;
                case Kind.Pad:
                    var p = g.Pad!;
                    input.SetPad(g.A, g.B != 0, (ushort)p[0], p[1], p[2], p[3], p[4], p[5], p[6]);
                    break;
            }
        }
        return true;
    }

    /// <summary>A frame was run.</summary>
    public void EndFrame()
    {
        if (_recording || _playing) _frame++;
    }

    // What the host gave, as it gave it (InputDevice, while recording)
    internal void Key(int code, bool down) => Note(new Given(_frame, Kind.Key, code, down ? 1 : 0));
    internal void Text(string text) => Note(new Given(_frame, Kind.Text, 0, 0, text));
    internal void Char(int codePoint) => Note(new Given(_frame, Kind.Char, codePoint, 0));
    internal void Mouse(int x, int y) => Note(new Given(_frame, Kind.Mouse, x, y));
    internal void Button(int button, bool down) => Note(new Given(_frame, Kind.Button, button, down ? 1 : 0));
    internal void Wheel(int steps) => Note(new Given(_frame, Kind.Wheel, steps, 0));
    internal void Pad(int index, bool connected, ushort buttons, short leftX, short leftY, short rightX, short rightY, short leftTrigger, short rightTrigger) =>
        Note(new Given(_frame, Kind.Pad, index, connected ? 1 : 0, null, [(short)buttons, leftX, leftY, rightX, rightY, leftTrigger, rightTrigger]));

    private void Note(Given given)
    {
        if (_recording) _given.Add(given);
    }

    // The clock read: recording, kept; playing, what was read then (and, past that, the clock itself)
    private long Outside(long now)
    {
        if (_playing && _nextOutside < _outside.Count) now = _outside[_nextOutside++];
        if (_before is { } before) now = before(now);
        if (_recording) _outside.Add(now);
        return now;
    }

    /// <summary>The recording as a file's bytes.</summary>
    public byte[] Save()
    {
        if (_recording) throw new InvalidOperationException("Still recording");
        var output = new MemoryStream();
        output.Write(Magic);
        using (var packed = new BrotliStream(output, CompressionLevel.Optimal, leaveOpen: true))
        using (var w = new BinaryWriter(packed, Encoding.UTF8))
        {
            w.Write(Version);
            w.Write(Frames);
            w.Write(Start.Length);
            w.Write(Start);
            WriteInput(w, Input);
            w.Write(_given.Count);
            foreach (var g in _given)
            {
                w.Write(g.Frame);
                w.Write((byte)g.Kind);
                w.Write(g.A);
                w.Write(g.B);
                if (g.Kind == Kind.Text) w.Write(g.Text ?? "");
                if (g.Kind == Kind.Pad) foreach (var v in g.Pad!) w.Write(v);
            }
            w.Write(_outside.Count);
            foreach (var v in _outside) w.Write(v);
        }
        return output.ToArray();
    }

    /// <summary>A recording from a file's bytes.</summary>
    /// <exception cref="InvalidDataException">Not a recording of Nova 68's, or a damaged one.</exception>
    public static InputTape Load(ReadOnlySpan<byte> file)
    {
        if (file.Length < Magic.Length || !file[..Magic.Length].SequenceEqual(Magic)) throw new InvalidDataException("Not an input recording of Nova 68.");
        try
        {
            using var packed = new BrotliStream(new MemoryStream(file[Magic.Length..].ToArray()), CompressionMode.Decompress);
            using var r = new BinaryReader(packed, Encoding.UTF8);
            if (r.ReadInt32() != Version) throw new InvalidDataException("An input recording of another version.");
            var frames = r.ReadInt32();
            var start = r.ReadBytes(r.ReadInt32());
            var tape = new InputTape(start, ReadInput(r)) { Frames = frames };
            for (var n = r.ReadInt32(); n > 0; n--)
            {
                int frame = r.ReadInt32();
                var kind = (Kind)r.ReadByte();
                int a = r.ReadInt32(), b = r.ReadInt32();
                var text = kind == Kind.Text ? r.ReadString() : null;
                short[]? pad = null;
                if (kind == Kind.Pad) { pad = new short[7]; for (var i = 0; i < 7; i++) pad[i] = r.ReadInt16(); }
                tape._given.Add(new Given(frame, kind, a, b, text, pad));
            }
            for (var n = r.ReadInt32(); n > 0; n--) tape._outside.Add(r.ReadInt64());
            return tape;
        }
        catch (Exception e) when (e is EndOfStreamException or IOException or ArgumentException or OverflowException)
        {
            throw new InvalidDataException("A damaged input recording.");
        }
    }

    private static void WriteInput(BinaryWriter w, InputDevice.State s)
    {
        w.Write(s.Keys.Length); foreach (var k in s.Keys) w.Write(k);
        w.Write(s.Chars.Length); foreach (var c in s.Chars) w.Write(c);
        w.Write(s.Held.Length); w.Write(s.Held);
        w.Write(s.Pads.Length);
        foreach (var p in s.Pads)
        {
            w.Write(p.Connected); w.Write(p.Buttons);
            w.Write(p.LeftX); w.Write(p.LeftY); w.Write(p.RightX); w.Write(p.RightY); w.Write(p.LeftTrigger); w.Write(p.RightTrigger);
        }
        w.Write(s.Control); w.Write(s.MouseX); w.Write(s.MouseY); w.Write(s.Wheel); w.Write(s.Buttons);
    }

    private static InputDevice.State ReadInput(BinaryReader r)
    {
        var keys = new uint[Count(r, 4096)]; for (var i = 0; i < keys.Length; i++) keys[i] = r.ReadUInt32();
        var chars = new uint[Count(r, 4096)]; for (var i = 0; i < chars.Length; i++) chars[i] = r.ReadUInt32();
        var held = r.ReadBytes(Count(r, 4096));
        var pads = new InputDevice.Pad[Count(r, 64)];
        for (var i = 0; i < pads.Length; i++)
            pads[i] = new InputDevice.Pad
            {
                Connected = r.ReadBoolean(), Buttons = r.ReadUInt16(), LeftX = r.ReadInt16(), LeftY = r.ReadInt16(),
                RightX = r.ReadInt16(), RightY = r.ReadInt16(), LeftTrigger = r.ReadInt16(), RightTrigger = r.ReadInt16(),
            };
        return new InputDevice.State(keys, chars, held, pads, r.ReadUInt16(), r.ReadInt16(), r.ReadInt16(), r.ReadInt16(), r.ReadUInt16());
    }

    private static int Count(BinaryReader r, int most)
    {
        var n = r.ReadInt32();
        if (n < 0 || n > most) throw new InvalidDataException("A damaged input recording.");
        return n;
    }
}
