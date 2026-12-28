namespace Nova68.Core;

/// <summary>
/// Keyboard, mouse and game controllers at $FF04 0000. See docs/manual/25-input.md.
/// </summary>
/// <remarks>
/// The host feeds events in between frames (<see cref="KeyDown"/>, <see cref="Text"/>,
/// <see cref="MouseMove"/> and so on). Key codes are USB HID usage IDs, the same as SDL's
/// scancodes. Key and character events go into queues, and each one raises interrupt
/// level 2.
/// </remarks>
public sealed class InputDevice : IDevice
{
    public const uint KeyEvent = 0x00;     // L  R: next key event (pops), 0 = none
    public const uint KeyChar = 0x04;      // L  R: next character (pops), 0 = none
    public const uint Modifiers = 0x08;    // W  R: ModShift | ModCtrl | ModAlt | ModGui
    public const uint Control = 0x0A;      // W  RW: CtrlKeyboardPad | CtrlHidePointer
    public const uint MouseX = 0x10;       // W  R: signed, machine pixels
    public const uint MouseY = 0x12;       // W  R
    public const uint MouseButtons = 0x14; // W  R: bit 0 left, 1 right, 2 middle
    public const uint MouseWheel = 0x16;   // W  R: signed steps since the last read (clears)
    public const uint MouseClicks = 0x18;  // W  R: bit n: button n pressed and let go unseen (clears)
    public const uint MousePressed = 0x1A; // W  R: bit n: button n pressed since this was last read (clears)
    public const uint PadBase = 0x40;      // 4 controllers × PadStride
    public const uint PadStride = 0x10;
    public const uint PadButtons = 0x00;   // W  Pad* bits
    public const uint PadConnected = 0x02; // W  bit 0 = connected
    public const uint PadLeftX = 0x04;     // W  signed −32768–32767
    public const uint PadLeftY = 0x06;
    public const uint PadRightX = 0x08;
    public const uint PadRightY = 0x0A;
    public const uint PadLeftTrigger = 0x0C;  // W  0–32767
    public const uint PadRightTrigger = 0x0E;
    public const uint KeyState = 0x100;    // 32 bytes: bit n of byte n / 8 = key n is held

    public const uint KeyPressed = 0x8000_0000; // in a key event: pressed (otherwise released)

    public const ushort ModShift = 1, ModCtrl = 2, ModAlt = 4, ModGui = 8;
    public const ushort CtrlKeyboardPad = 1;
    public const ushort CtrlHidePointer = 2;   // the computer's own pointer hidden over the picture: the program draws one

    /// <summary>The program draws its own pointer: the host hides the computer's over the picture.</summary>
    public bool HidePointer => (_control & CtrlHidePointer) != 0;

    public const ushort PadA = 1 << 0, PadB = 1 << 1, PadX = 1 << 2, PadY = 1 << 3,
        PadLB = 1 << 4, PadRB = 1 << 5, PadBack = 1 << 6, PadStart = 1 << 7,
        PadLStick = 1 << 8, PadRStick = 1 << 9, PadUp = 1 << 10, PadDown = 1 << 11,
        PadLeft = 1 << 12, PadRight = 1 << 13, PadGuide = 1 << 14;

    public const int Pads = 4;
    public const int QueueSize = 64;
    public const int Level = 2;

    // HID usage IDs used for the keyboard controller
    public const int HidRight = 0x4F, HidLeft = 0x50, HidDown = 0x51, HidUp = 0x52,
        HidZ = 0x1D, HidX = 0x1B, HidA = 0x04, HidS = 0x16, HidReturn = 0x28, HidTab = 0x2B,
        HidLShift = 0xE1, HidRShift = 0xE5, HidLCtrl = 0xE0, HidRCtrl = 0xE4,
        HidLAlt = 0xE2, HidRAlt = 0xE6, HidLGui = 0xE3, HidRGui = 0xE7;

    private readonly Queue<uint> _keys = new();
    private readonly Queue<uint> _chars = new();
    private readonly byte[] _held = new byte[32];
    private readonly Pad[] _pads = new Pad[Pads];
    private ushort _control = CtrlKeyboardPad;
    private short _mouseX, _mouseY, _wheel;
    private ushort _buttons;
    private ushort _unseen;                // pressed while MouseButtons was not read (bit n: button n)
    private ushort _pressed;               // pressed since MousePressed was last read (bit n: button n)

    /// <summary>Called when an event arrives; the machine raises interrupt level 2.</summary>
    public event Action? Event;

    /// <summary>
    /// What the host gives (a key, the mouse, a pad, text), as it is given: to give it again the same way
    /// (<see cref="Rewind"/> runs the machine again from a moment ago, the input given where it came).
    /// <paramref name="Kind"/> says which, so that a mouse moved again can take the place of the last move.
    /// </summary>
    public event Action<InputKind, Action<InputDevice>>? Given;

    public enum InputKind { Key, Text, Mouse, Button, Wheel, Pad, State }

    /// <summary>An input recording that is being made (<see cref="InputTape"/>): what the host gives is written on it too.</summary>
    internal InputTape? Taping { get; set; }

    public struct Pad
    {
        public bool Connected;
        public ushort Buttons;
        public short LeftX, LeftY, RightX, RightY, LeftTrigger, RightTrigger;
    }

    public void Reset()
    {
        _keys.Clear();
        _chars.Clear();
        Array.Clear(_held);
        _control = CtrlKeyboardPad;
        _wheel = 0;
        _buttons = 0;
        _unseen = 0;
        _pressed = 0;
        for (var i = 0; i < Pads; i++) _pads[i] = default;
    }

    // ── From the host ────────────────────────────────────────────────

    public void KeyDown(int code) => Key(code, true);
    public void KeyUp(int code) => Key(code, false);

    private void Key(int code, bool down)
    {
        if (code is <= 0 or >= 256) return;
        Given?.Invoke(InputKind.Key, i => i.Key(code, down));
        Taping?.Key(code, down);
        var bit = (byte)(1 << (code & 7));
        var wasDown = (_held[code >> 3] & bit) != 0;
        if (down) _held[code >> 3] |= bit;
        else _held[code >> 3] &= (byte)~bit;
        if (down == wasDown && !down) return; // a release of a key that was not held
        Push(_keys, (uint)code | (down ? KeyPressed : 0));
    }

    /// <summary>Typed text (UTF-8 from the host), one queue entry per character.</summary>
    public void Text(string text)
    {
        Given?.Invoke(InputKind.Text, i => i.Text(text));
        Taping?.Text(text);
        for (var i = 0; i < text.Length; i++)
        {
            var cp = char.ConvertToUtf32(text, i);
            if (char.IsHighSurrogate(text[i])) i++;
            Push(_chars, (uint)cp);
        }
    }

    /// <summary>A control character such as backspace (8) or return (10), which the host does not send as text.</summary>
    public void Char(int codePoint)
    {
        Given?.Invoke(InputKind.Text, i => i.Char(codePoint));
        Taping?.Char(codePoint);
        Push(_chars, (uint)codePoint);
    }

    public void MouseMove(int x, int y)
    {
        Given?.Invoke(InputKind.Mouse, i => i.MouseMove(x, y));
        Taping?.Mouse(x, y);
        _mouseX = (short)Math.Clamp(x, short.MinValue, short.MaxValue);
        _mouseY = (short)Math.Clamp(y, short.MinValue, short.MaxValue);
    }

    public void MouseButton(int button, bool down)
    {
        if (button is < 0 or > 2) return;
        Given?.Invoke(InputKind.Button, i => i.MouseButton(button, down));
        Taping?.Button(button, down);
        if (down) _buttons |= (ushort)(1 << button);
        else _buttons &= (ushort)~(1 << button);
        if (down) _unseen |= (ushort)(1 << button);
        if (down) _pressed |= (ushort)(1 << button);
    }

    public void Wheel(int steps)
    {
        Given?.Invoke(InputKind.Wheel, i => i.Wheel(steps));
        Taping?.Wheel(steps);
        _wheel = (short)Math.Clamp(_wheel + steps, short.MinValue, short.MaxValue);
    }

    public void SetPad(int index, bool connected, ushort buttons = 0, short leftX = 0, short leftY = 0,
        short rightX = 0, short rightY = 0, short leftTrigger = 0, short rightTrigger = 0)
    {
        if (index is < 0 or >= Pads) return;
        Given?.Invoke(InputKind.Pad, i => i.SetPad(index, connected, buttons, leftX, leftY, rightX, rightY, leftTrigger, rightTrigger));
        Taping?.Pad(index, connected, buttons, leftX, leftY, rightX, rightY, leftTrigger, rightTrigger);
        _pads[index] = new Pad
        {
            Connected = connected, Buttons = buttons, LeftX = leftX, LeftY = leftY,
            RightX = rightX, RightY = rightY, LeftTrigger = leftTrigger, RightTrigger = rightTrigger,
        };
    }

    private void Push(Queue<uint> queue, uint value)
    {
        if (queue.Count >= QueueSize) queue.Dequeue(); // full: the oldest goes
        queue.Enqueue(value);
        Event?.Invoke();
    }

    /// <summary>All of it as it is now, for <see cref="Load"/>.</summary>
    /// (The buttons pressed unseen are kept in the high byte of <see cref="State.Buttons"/>.)
    public State Save() => new([.. _keys], [.. _chars], (byte[])_held.Clone(), (Pad[])_pads.Clone(), _control, _mouseX, _mouseY, _wheel, (ushort)(_buttons | _unseen << 8 | _pressed << 12));

    /// <summary>
    /// Puts back what <see cref="Save"/> kept; <paramref name="held"/>: only what is held (the keys, the
    /// mouse and its buttons, the pads), as the hands on them have it, the events not yet read left as they are.
    /// </summary>
    public void Load(State state, bool held = false)
    {
        if (held) Given?.Invoke(InputKind.State, i => i.Load(state, true));
        state.Held.CopyTo(_held, 0);
        state.Pads.CopyTo(_pads, 0);
        (_mouseX, _mouseY, _buttons, _unseen, _pressed) = (state.MouseX, state.MouseY, (ushort)(state.Buttons & 0xFF),
            (ushort)(state.Buttons >> 8 & 0xF), (ushort)(state.Buttons >> 12));
        if (held) return;
        _keys.Clear();
        foreach (var k in state.Keys) _keys.Enqueue(k);
        _chars.Clear();
        foreach (var c in state.Chars) _chars.Enqueue(c);
        (_control, _wheel) = (state.Control, state.Wheel);
    }

    /// <summary>The input as it was at a moment (<see cref="Save"/>).</summary>
    public sealed record State(uint[] Keys, uint[] Chars, byte[] Held, Pad[] Pads, ushort Control, short MouseX, short MouseY, short Wheel, ushort Buttons);

    public bool IsHeld(int code) => code is > 0 and < 256 && (_held[code >> 3] & (1 << (code & 7))) != 0;

    // ── Registers ────────────────────────────────────────────────────

    public uint Read(uint offset, int size)
    {
        if (offset >= KeyState && offset < KeyState + 32)
        {
            var at = (int)(offset - KeyState);
            uint v = 0;
            for (var i = 0; i < size; i++)
                v = v << 8 | (at + i < 32 ? _held[at + i] : 0u);
            return v;
        }

        if (offset is KeyEvent or KeyChar)
            return size == 4 ? offset == KeyEvent ? Pop(_keys) : Pop(_chars) : 0;
        if (offset < 0x08) return 0;
        if (size == 4) // two word registers at once, e.g. MOUSE_X and MOUSE_Y
            return Read(offset, 2) << 16 | Read(offset + 2, 2);

        var reg = offset & ~1u;

        uint value = reg switch
        {
            Modifiers => Mods(),
            Control => _control,
            MouseX => (ushort)_mouseX,
            MouseY => (ushort)_mouseY,
            MouseButtons => ReadButtons(),
            MouseWheel => ReadWheel(),
            MouseClicks => ReadClicks(),
            MousePressed => ReadPressed(),
            _ when reg >= PadBase && reg < PadBase + Pads * PadStride => PadRegister(reg - PadBase),
            _ => 0,
        };
        return size == 1 ? (offset & 1) == 0 ? value >> 8 : value & 0xFF : value;
    }

    private static uint Pop(Queue<uint> queue) => queue.Count > 0 ? queue.Dequeue() : 0;

    /// <summary>The buttons held; a button read while it is held has been seen.</summary>
    private uint ReadButtons()
    {
        _unseen &= (ushort)~_buttons;
        return _buttons;
    }

    /// <summary>
    /// The buttons that were pressed and let go again without MouseButtons being read while they were
    /// held: clicks too short for the program to see (it was busy). Reading clears them.
    /// </summary>
    private uint ReadClicks()
    {
        var c = (ushort)(_unseen & ~_buttons);
        _unseen &= _buttons;
        return c;
    }

    /// <summary>
    /// The buttons pressed since this was last read, held still or not. A program that was busy and finds a
    /// button held that it had seen held can tell that it was let go and pressed again meanwhile: the second
    /// click of a quick double-click. Reading clears them.
    /// </summary>
    private uint ReadPressed()
    {
        var p = _pressed;
        _pressed = 0;
        return p;
    }

    private uint ReadWheel()
    {
        var w = (ushort)_wheel;
        _wheel = 0;
        return w;
    }

    private uint Mods()
    {
        uint m = 0;
        if (IsHeld(HidLShift) || IsHeld(HidRShift)) m |= ModShift;
        if (IsHeld(HidLCtrl) || IsHeld(HidRCtrl)) m |= ModCtrl;
        if (IsHeld(HidLAlt) || IsHeld(HidRAlt)) m |= ModAlt;
        if (IsHeld(HidLGui) || IsHeld(HidRGui)) m |= ModGui;
        return m;
    }

    private uint PadRegister(uint offset)
    {
        var index = (int)(offset / PadStride);
        var p = _pads[index];
        if (index == 0 && (_control & CtrlKeyboardPad) != 0)
        {
            // The keyboard plays controller 0: arrows, Z = A, X = B, A = X, S = Y, Return = Start, Tab = Back
            p.Connected = true;
            if (IsHeld(HidUp)) p.Buttons |= PadUp;
            if (IsHeld(HidDown)) p.Buttons |= PadDown;
            if (IsHeld(HidLeft)) p.Buttons |= PadLeft;
            if (IsHeld(HidRight)) p.Buttons |= PadRight;
            if (IsHeld(HidZ)) p.Buttons |= PadA;
            if (IsHeld(HidX)) p.Buttons |= PadB;
            if (IsHeld(HidA)) p.Buttons |= PadX;
            if (IsHeld(HidS)) p.Buttons |= PadY;
            if (IsHeld(HidReturn)) p.Buttons |= PadStart;
            if (IsHeld(HidTab)) p.Buttons |= PadBack;
        }
        return (offset % PadStride) switch
        {
            PadButtons => p.Buttons,
            PadConnected => p.Connected ? 1u : 0,
            PadLeftX => (ushort)p.LeftX,
            PadLeftY => (ushort)p.LeftY,
            PadRightX => (ushort)p.RightX,
            PadRightY => (ushort)p.RightY,
            PadLeftTrigger => (ushort)p.LeftTrigger,
            PadRightTrigger => (ushort)p.RightTrigger,
            _ => 0,
        };
    }

    public void Write(uint offset, uint value, int size)
    {
        if ((offset & ~1u) == Control)
            _control = (ushort)(size == 1 && (offset & 1) == 0 ? (value & 0xFF) << 8 | (_control & 0xFFu) : value);
    }
}
