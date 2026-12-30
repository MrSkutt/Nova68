using System.Diagnostics;
using System.Runtime.InteropServices;
using Nova68.Core;
using SDL;
using static SDL.SDL3;

namespace Nova68.Host;

public enum WindowAction
{
    None,
    Quit,
    Reset,      // F12: a reset (soft, the memory kept)
    HardReset,  // Shift+F12: as switched on
    Drop,       // a file was dropped on the window: see DroppedFile
    Screenshot, // Cmd/Ctrl+S
    Record,     // Cmd/Ctrl+R: a recording starts or stops
    RecordGif,  // Cmd/Ctrl+G: a GIF starts or stops
    SaveState,  // F5: the machine's state kept
    LoadState,  // F9: and taken back
    TapeInput,  // Shift+F5: an input recording starts or stops
    PlayTape,   // Shift+F9: the input recording played again (or stopped)
}

/// <summary>
/// The machine's window in SDL3. Shows the picture sharply scaled up by whole
/// integer factors, with black borders around it, and passes keyboard, text,
/// mouse and game controllers on to the machine.
/// </summary>
/// <remarks>
/// The host keeps some keys for itself: F12 resets (Shift+F12: a hard reset), Cmd+F / F11 / Alt+Enter switch to full
/// screen, Cmd+P changes the scaling, Cmd+T the picture tube look, Cmd+B the monitor round the picture, Cmd+S saves a
/// screenshot, Cmd+R starts and stops a recording, Cmd+G a GIF, F5 saves the machine's state and F9 loads it, F8 held rewinds
/// (<see cref="Rewinding"/>), and Cmd+Q (Ctrl+Q elsewhere), Esc (while
/// <see cref="EscQuits"/> is on) or closing the window quits. The rest goes to the machine. While that runs NovaOS its apps have
/// the keys with Cmd, and the window's need Alt too (<see cref="IsOwn"/>).
/// </remarks>
public sealed unsafe class MachineWindow : IDisposable
{
    private readonly SDL_Window* _window;
    private readonly SDL_Renderer* _renderer;
    private SDL_Texture* _texture;
    private int _texWidth, _texHeight;
    private readonly SDL_Gamepad*[] _pads = new SDL_Gamepad*[InputDevice.Pads];

    public MachineWindow(string title, int width, int height)
    {
        _title = title;
        if (!SDL_Init(SDL_InitFlags.SDL_INIT_VIDEO | SDL_InitFlags.SDL_INIT_GAMEPAD))
            throw new InvalidOperationException($"SDL_Init: {SDL_GetError()}");

        // As it was when it was last closed: its size, its place (if that is on a screen still), its scaling
        var kept = WindowSettings.Load();
        if (kept is not null)
        {
            (width, height) = (kept.Width, kept.Height);
            if (Enum.TryParse<Scaling>(kept.Scale, out var scale)) Scale = scale;
        }
        _window = SDL_CreateWindow(title, width, height,
            SDL_WindowFlags.SDL_WINDOW_RESIZABLE | SDL_WindowFlags.SDL_WINDOW_HIGH_PIXEL_DENSITY);
        if (_window == null)
            throw new InvalidOperationException($"SDL_CreateWindow: {SDL_GetError()}");
        if (kept is { X: { } x, Y: { } y } && OnAScreen(x, y, width, height))
            SDL_SetWindowPosition(_window, x, y);
        KeepPlace();

        SetIcon();

        _renderer = SDL_CreateRenderer(_window, (byte*)null);
        if (_renderer == null)
            throw new InvalidOperationException($"SDL_CreateRenderer: {SDL_GetError()}");

        SDL_SetRenderVSync(_renderer, 1);
        SDL_StartTextInput(_window);
        ShowTitle();     // with the remembered tube look, if any
    }

    /// <summary>
    /// Whether a key pressed with <paramref name="mod"/> held is the window's own (F, P, T, B, S, R and G are): with Cmd
    /// (Ctrl elsewhere), but not when the machine runs NovaOS, whose apps have those (Cmd+S saves, Cmd+P prints). With Alt
    /// too it is always the window's: the left Alt where Ctrl and the right one, AltGr, type letters.
    /// </summary>
    public static bool IsOwn(SDL_Keymod mod, bool runsApps, bool? mac = null)
    {
        var onMac = mac ?? OperatingSystem.IsMacOS();
        return (mod & (onMac ? SDL_Keymod.SDL_KMOD_GUI : SDL_Keymod.SDL_KMOD_CTRL)) != 0
            && (!runsApps || (mod & (onMac ? SDL_Keymod.SDL_KMOD_ALT : SDL_Keymod.SDL_KMOD_LALT)) != 0);
    }

    /// <summary>Handles the window's events and passes input on to <paramref name="input"/>. <paramref name="runsApps"/>:
    /// the machine runs NovaOS (<see cref="HostInterface.RunsApps"/>), whose apps have the keys with Cmd.</summary>
    public WindowAction PollEvents(InputDevice input, bool runsApps)
    {
        CheckSettings();
        CheckNotice();
        var result = WindowAction.None;
        // Sized by hand, and left so a moment: in whole steps of the picture (pixel perfect)
        if (_snapAt > 0 && _clock.Elapsed.TotalSeconds >= _snapAt)
        {
            _snapAt = -1;
            if (_lastPixels is not null) FitWindow(_lastWidth, _lastHeight);
        }
        SDL_Event e;
        while (SDL_PollEvent(&e))
        {
            // (the display's and the window's events, and the renderer's: what it shows may be gone)
            if ((uint)e.type is >= 0x150 and < 0x300) _exposed = true;
            if ((uint)e.type is >= 0x2000 and < 0x2100) _exposed = _lost = true;
            switch ((SDL_EventType)e.type)
            {
                case SDL_EventType.SDL_EVENT_QUIT:
                    return WindowAction.Quit;

                case SDL_EventType.SDL_EVENT_WINDOW_RESIZED:
                    if (Scale == Scaling.PixelPerfect) _snapAt = _clock.Elapsed.TotalSeconds + 0.4;
                    KeepPlace();
                    break;

                case SDL_EventType.SDL_EVENT_WINDOW_MOVED:
                    KeepPlace();
                    break;

                case SDL_EventType.SDL_EVENT_DROP_FILE:
                    DroppedFile = Marshal.PtrToStringUTF8((IntPtr)e.drop.data);
                    if (DroppedFile is not null) return WindowAction.Drop;
                    break;

                case SDL_EventType.SDL_EVENT_KEY_DOWN:
                {
                    var cmd = (e.key.mod & (OperatingSystem.IsMacOS() ? SDL_Keymod.SDL_KMOD_GUI : SDL_Keymod.SDL_KMOD_CTRL)) != 0;
                    var alt = (e.key.mod & SDL_Keymod.SDL_KMOD_ALT) != 0;
                    var own = IsOwn(e.key.mod, runsApps);
                    if (e.key.key == SDL_Keycode.SDLK_Q && cmd)
                        return WindowAction.Quit;
                    if (EscQuits && e.key.key == SDL_Keycode.SDLK_ESCAPE)
                        return WindowAction.Quit;
                    // Full screen: Cmd/Ctrl+F, F11 or Alt+Enter
                    if (e.key.key == SDL_Keycode.SDLK_F && own || e.key.key == SDL_Keycode.SDLK_F11
                        || e.key.key is SDL_Keycode.SDLK_RETURN && alt)
                    {
                        if (!e.key.repeat) ToggleFullscreen();
                        break;
                    }
                    // The scaling: Cmd/Ctrl+P
                    if (e.key.key == SDL_Keycode.SDLK_P && own)
                    {
                        if (!e.key.repeat) NextScaling();
                        break;
                    }
                    // The picture tube effect: Cmd/Ctrl+T, through the looks and off
                    if (e.key.key == SDL_Keycode.SDLK_T && own)
                    {
                        if (!e.key.repeat) NextCrt();
                        break;
                    }
                    // A monitor round the picture: Cmd/Ctrl+B, through the monitors and none
                    if (e.key.key == SDL_Keycode.SDLK_B && own)
                    {
                        if (!e.key.repeat) NextFrame();
                        break;
                    }
                    // A screenshot: Cmd/Ctrl+S; a recording, started and stopped: Cmd/Ctrl+R
                    if (e.key.key == SDL_Keycode.SDLK_S && own)
                    {
                        if (!e.key.repeat) result = WindowAction.Screenshot;
                        break;
                    }
                    if (e.key.key == SDL_Keycode.SDLK_R && own)
                    {
                        if (!e.key.repeat) result = WindowAction.Record;
                        break;
                    }
                    if (e.key.key == SDL_Keycode.SDLK_G && own)
                    {
                        if (!e.key.repeat) result = WindowAction.RecordGif;
                        break;
                    }
                    // The machine's state: F5 keeps it, F9 goes back to it; with Shift an input recording, made and played
                    if (e.key.key is SDL_Keycode.SDLK_F5 or SDL_Keycode.SDLK_F9)
                    {
                        var shifted = (e.key.mod & SDL_Keymod.SDL_KMOD_SHIFT) != 0;
                        if (!e.key.repeat)
                            result = e.key.key == SDL_Keycode.SDLK_F5
                                ? shifted ? WindowAction.TapeInput : WindowAction.SaveState
                                : shifted ? WindowAction.PlayTape : WindowAction.LoadState;
                        break;
                    }
                    // Rewinding: while F8 is held
                    if (e.key.key == SDL_Keycode.SDLK_F8)
                    {
                        Rewinding = true;
                        break;
                    }
                    if (e.key.key == SDL_Keycode.SDLK_F12)
                    {
                        if (!e.key.repeat)
                            result = (e.key.mod & SDL_Keymod.SDL_KMOD_SHIFT) != 0 ? WindowAction.HardReset : WindowAction.Reset;
                        break;
                    }
                    if (!e.key.repeat) input.KeyDown((int)e.key.scancode);
                    // Keys that type a control character rather than text
                    var control = e.key.key switch
                    {
                        SDL_Keycode.SDLK_RETURN or SDL_Keycode.SDLK_KP_ENTER => 10,
                        SDL_Keycode.SDLK_BACKSPACE => 8,
                        SDL_Keycode.SDLK_TAB => 9,
                        SDL_Keycode.SDLK_ESCAPE => 27,
                        _ => 0,
                    };
                    if (control != 0) input.Char(control);
                    break;
                }

                case SDL_EventType.SDL_EVENT_KEY_UP:
                    if (e.key.key == SDL_Keycode.SDLK_F8) Rewinding = false;
                    else if (e.key.key is not (SDL_Keycode.SDLK_F12 or SDL_Keycode.SDLK_F11 or SDL_Keycode.SDLK_F5 or SDL_Keycode.SDLK_F9))
                        input.KeyUp((int)e.key.scancode);
                    break;

                case SDL_EventType.SDL_EVENT_TEXT_INPUT:
                    if (e.text.GetText() is { } text)
                        input.Text(text);
                    break;

                case SDL_EventType.SDL_EVENT_MOUSE_MOTION:
                {
                    float x, y;
                    SDL_RenderCoordinatesFromWindow(_renderer, e.motion.x, e.motion.y, &x, &y);
                    if (_framed)     // in the window's pixels: the glass is the picture
                        input.MouseMove((int)MathF.Floor((x - _glass.x) / _glass.w * _lastWidth), (int)MathF.Floor((y - _glass.y) / _glass.h * _lastHeight));
                    else
                        input.MouseMove((int)MathF.Floor(x / _shownScale), (int)MathF.Floor(y / _shownScale));
                    break;
                }

                case SDL_EventType.SDL_EVENT_MOUSE_BUTTON_DOWN:
                case SDL_EventType.SDL_EVENT_MOUSE_BUTTON_UP:
                {
                    // SDL: 1 left, 2 middle, 3 right. Nova 68: bit 0 left, 1 right, 2 middle
                    var button = e.button.button switch { 1 => 0, 3 => 1, 2 => 2, _ => -1 };
                    input.MouseButton(button, (SDL_EventType)e.type == SDL_EventType.SDL_EVENT_MOUSE_BUTTON_DOWN);
                    break;
                }

                case SDL_EventType.SDL_EVENT_MOUSE_WHEEL:
                    input.Wheel(e.wheel.integer_y);
                    break;

                case SDL_EventType.SDL_EVENT_GAMEPAD_ADDED:
                {
                    for (var i = 0; i < _pads.Length; i++)
                        if (_pads[i] == null)
                        {
                            _pads[i] = SDL_OpenGamepad(e.gdevice.which);
                            break;
                        }
                    break;
                }

                case SDL_EventType.SDL_EVENT_GAMEPAD_REMOVED:
                    for (var i = 0; i < _pads.Length; i++)
                        if (_pads[i] != null && SDL_GetGamepadID(_pads[i]) == e.gdevice.which)
                        {
                            SDL_CloseGamepad(_pads[i]);
                            _pads[i] = null;
                        }
                    break;
            }
        }

        for (var i = 0; i < _pads.Length; i++)
            ReadPad(input, i);
        return result;
    }

    private void ReadPad(InputDevice input, int index)
    {
        var pad = _pads[index];
        if (pad == null)
        {
            input.SetPad(index, false);
            return;
        }

        ushort buttons = 0;
        foreach (var (button, bit) in ButtonMap)
            if (SDL_GetGamepadButton(pad, button)) buttons |= bit;
        input.SetPad(index, true, buttons,
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_LEFTX),
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_LEFTY),
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_RIGHTX),
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_RIGHTY),
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_LEFT_TRIGGER),
            SDL_GetGamepadAxis(pad, SDL_GamepadAxis.SDL_GAMEPAD_AXIS_RIGHT_TRIGGER));
    }

    private static readonly (SDL_GamepadButton Button, ushort Bit)[] ButtonMap =
    [
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_SOUTH, InputDevice.PadA),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_EAST, InputDevice.PadB),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_WEST, InputDevice.PadX),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_NORTH, InputDevice.PadY),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_LEFT_SHOULDER, InputDevice.PadLB),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER, InputDevice.PadRB),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_BACK, InputDevice.PadBack),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_START, InputDevice.PadStart),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_LEFT_STICK, InputDevice.PadLStick),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_RIGHT_STICK, InputDevice.PadRStick),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_DPAD_UP, InputDevice.PadUp),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_DPAD_DOWN, InputDevice.PadDown),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_DPAD_LEFT, InputDevice.PadLeft),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_DPAD_RIGHT, InputDevice.PadRight),
        (SDL_GamepadButton.SDL_GAMEPAD_BUTTON_GUIDE, InputDevice.PadGuide),
    ];

    public void SetTitle(string title)
    {
        _title = title;
        ShowTitle();
    }

    private void ShowTitle() => SDL_SetWindowTitle(_window, (Scale switch
    {
        Scaling.Fit => $"{_title} – fit",
        Scaling.Stretch => $"{_title} – stretch",
        _ => _title,
    }) + (Crt is { } look ? $" – CRT: {(_programActive ? "the program's" : look.Name)}" : "")
       + (Frame is { } frame ? $" – {MonitorTitle(frame)}" : "")
       + (_recordingText is { } rec ? $" – {rec}" : "")
       + (_notice is { } notice ? $" – {notice}" : ""));

    // What was shown last, and how: shown again when either changes
    private bool _exposed = true;                       // something was done to the window since
    private double _presentedAt;
    private (CrtFilter.Look?, MonitorFrame?, Scaling, bool, bool) _presentedAs;
    private (CrtFilter.Look?, MonitorFrame?, Scaling, bool, bool) ShownAs => (Crt, Frame, Scale, _fullscreen, _recording);

    /// <summary>
    /// Whether the window is to be drawn anew though the machine's picture is the last one again: it was sized,
    /// moved or uncovered, its tube or monitor is another, a screenshot's flash or a recording's dot is on it;
    /// and twice a second anyhow, for what no one tells it of.
    /// </summary>
    public bool Stale
    {
        get
        {
            var now = _clock.Elapsed.TotalSeconds;
            return _exposed || _recording || now - _presentedAt >= 0.5 || _flashAt >= 0 && _presentedAt - _flashAt < 0.35 || _presentedAs != ShownAs;
        }
    }

    private bool _lost = true;                          // the texture may not have the picture any more
    private CrtFilter.Look? _textureLook;

    /// <summary>Shows a picture in ARGB8888 (line length = width); <paramref name="same"/>: the one shown last, so
    /// that it need not go through the tube and to the graphics card again.</summary>
    public void Present(uint[] pixels, int width, int height, bool same = false)
    {
        _exposed = false;
        _presentedAt = _clock.Elapsed.TotalSeconds;
        _presentedAs = ShownAs;
        _lastPixels = pixels;
        _lastWidth = width;
        _lastHeight = height;
        // A picture of another shape or size, a monitor put on or off, full screen: the window follows
        var fit = (width, height, _fullscreen || Frame is not null, Scale);
        if (_fittedFor != fit)
        {
            _fittedFor = fit;
            FitWindow(width, height);
        }
        var scale = 1;
        int ow, oh;
        SDL_GetRenderOutputSize(_renderer, &ow, &oh);
        var frame = Frame;
        if (frame is not null) PrepareFrame(frame, ow, oh, width / (double)height);
        if (Crt is not null)
        {
            // The effect needs room: the picture is made about as large as the window (or the glass) shows it
            scale = CrtFilter.ScaleFor(height, frame is null ? oh : (int)_glass.h);
        }
        same &= !_lost && _textureLook == Crt && width * scale == _texWidth && height * scale == _texHeight;
        if (width * scale != _texWidth || height * scale != _texHeight)
            CreateTexture(width * scale, height * scale, scale > 1 || frame is not null);
        _shownScale = scale;
        if (!same)
        {
            if (Crt is { } tube) pixels = _crt.Apply(pixels, width, height, scale, tube);
            fixed (uint* p = pixels)
                SDL_UpdateTexture(_texture, null, (IntPtr)p, width * scale * sizeof(uint));
            _lost = false;
            _textureLook = Crt;
        }

        SDL_SetRenderDrawColor(_renderer, 0, 0, 0, 255);
        SDL_RenderClear(_renderer);
        if (frame is not null)
        {
            // The monitor, the picture in its glass, and the glass's edge and light over it
            var glass = _glass;
            SDL_RenderTexture(_renderer, _frameUnder, null, null);
            SDL_RenderTexture(_renderer, _texture, null, &glass);
            SDL_RenderTexture(_renderer, _frameOver, null, null);
        }
        else SDL_RenderTexture(_renderer, _texture, null, null);
        DrawSignals(frame is not null ? ow : _texWidth, frame is not null ? oh : _texHeight);
        SDL_RenderPresent(_renderer);
    }

    // ── Screenshots and recordings ───────────────────────────────────

    private readonly Stopwatch _clock = Stopwatch.StartNew();
    private double _flashAt = -1;
    private string? _recordingText, _notice;
    private volatile string? _pendingNotice;
    private double _noticeUntil, _pendingSeconds;
    private bool _recording;

    /// <summary>A short white flash over the picture, as a camera's: a screenshot was taken.</summary>
    public void Flash() => _flashAt = _clock.Elapsed.TotalSeconds;

    /// <summary>A few words in the title for a while, such as the file saved. May be called from any thread.</summary>
    public void ShowNotice(string text, double seconds = 5)
    {
        _pendingSeconds = seconds;
        _pendingNotice = text;
    }

    /// <summary>The time recorded, shown in the title with a blinking red dot in the corner; null when not recording.</summary>
    public void SetRecording(TimeSpan? length, string label = "REC")
    {
        _recording = length is not null;
        var text = length is { } t ? $"● {label} {(int)t.TotalMinutes}:{t.Seconds:00}" : null;
        if (text == _recordingText) return;
        _recordingText = text;
        ShowTitle();
    }

    private bool _pointerHidden;

    /// <summary>The computer's pointer hidden over the window, while the program draws its own (INP_HIDEPOINTER).</summary>
    public void SetPointerHidden(bool hidden)
    {
        if (hidden == _pointerHidden) return;
        _pointerHidden = hidden;
        if (hidden) SDL_HideCursor();
        else SDL_ShowCursor();
    }

    /// <summary>Hides the window (while what was recorded is saved, at the end).</summary>
    public void Hide() => SDL_HideWindow(_window);

    /// <summary>
    /// Asks the person, in a box of the system's own over the window, and waits: the button chosen
    /// (its number in <paramref name="buttons"/>), or <paramref name="escape"/> when it is closed.
    /// Return chooses <paramref name="enter"/>.
    /// </summary>
    public int Ask(string title, string text, string[] buttons, int enter, int escape)
    {
        var strings = new List<nint>();
        nint Utf8(string s)
        {
            var p = System.Runtime.InteropServices.Marshal.StringToCoTaskMemUTF8(s);
            strings.Add(p);
            return p;
        }
        try
        {
            var data = stackalloc SDL_MessageBoxButtonData[buttons.Length];
            for (var i = 0; i < buttons.Length; i++)
            {
                // (listed right to left, as macOS shows a box's buttons: the first on the right)
                var flags = (SDL_MessageBoxButtonFlags)0;
                if (i == enter) flags |= SDL_MessageBoxButtonFlags.SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT;
                if (i == escape) flags |= SDL_MessageBoxButtonFlags.SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT;
                data[i] = new SDL_MessageBoxButtonData { flags = flags, buttonID = i, text = (byte*)Utf8(buttons[i]) };
            }
            var box = new SDL_MessageBoxData
            {
                flags = SDL_MessageBoxFlags.SDL_MESSAGEBOX_WARNING | SDL_MessageBoxFlags.SDL_MESSAGEBOX_BUTTONS_RIGHT_TO_LEFT,
                window = _window,
                title = (byte*)Utf8(title),
                message = (byte*)Utf8(text),
                numbuttons = buttons.Length,
                buttons = data,
            };
            var chosen = escape;
            return SDL_ShowMessageBox(&box, &chosen) && chosen >= 0 && chosen < buttons.Length ? chosen : escape;
        }
        finally
        {
            foreach (var p in strings) System.Runtime.InteropServices.Marshal.FreeCoTaskMem(p);
        }
    }

    private void CheckNotice()
    {
        var now = _clock.Elapsed.TotalSeconds;
        if (Interlocked.Exchange(ref _pendingNotice, null) is { } text)
        {
            _notice = text;
            _noticeUntil = now + _pendingSeconds;
            ShowTitle();
        }
        else if (_notice is not null && now > _noticeUntil)
        {
            _notice = null;
            ShowTitle();
        }
    }

    // The flash and the recording's dot, over the picture: in the window's pixels when a monitor is shown, else the picture's
    private void DrawSignals(int w, int h)
    {
        var now = _clock.Elapsed.TotalSeconds;
        var flash = now - _flashAt;
        if (_flashAt >= 0 && flash < 0.35)
        {
            SDL_SetRenderDrawBlendMode(_renderer, SDL_BlendMode.SDL_BLENDMODE_BLEND);
            SDL_SetRenderDrawColor(_renderer, 255, 255, 255, (byte)(180 * (1 - flash / 0.35)));
            SDL_RenderFillRect(_renderer, null);
        }
        if (!_recording || now % 1 > 0.6) return;
        const int Segments = 24;
        var r = MathF.Max(4, h / 50f);
        float cx = w - r * 2.4f, cy = r * 2.4f;
        var red = new SDL_FColor { r = 0.95f, g = 0.1f, b = 0.1f, a = 1 };
        var v = stackalloc SDL_Vertex[Segments * 3];
        for (var i = 0; i < Segments; i++)
        {
            float a0 = i * MathF.Tau / Segments, a1 = (i + 1) * MathF.Tau / Segments;
            v[i * 3] = new SDL_Vertex { position = new SDL_FPoint { x = cx, y = cy }, color = red };
            v[i * 3 + 1] = new SDL_Vertex { position = new SDL_FPoint { x = cx + r * MathF.Cos(a0), y = cy + r * MathF.Sin(a0) }, color = red };
            v[i * 3 + 2] = new SDL_Vertex { position = new SDL_FPoint { x = cx + r * MathF.Cos(a1), y = cy + r * MathF.Sin(a1) }, color = red };
        }
        SDL_RenderGeometry(_renderer, null, v, Segments * 3, null, 0);
    }

    private void CreateTexture(int width, int height, bool smooth)
    {
        if (_texture != null)
            SDL_DestroyTexture(_texture);

        _texture = SDL_CreateTexture(_renderer, SDL_PixelFormat.SDL_PIXELFORMAT_ARGB8888,
            SDL_TextureAccess.SDL_TEXTUREACCESS_STREAMING, width, height);
        // The machine's pixels sharp; the tube's picture, already large, smoothly to the window
        SDL_SetTextureScaleMode(_texture, smooth && Crt is not null ? SDL_ScaleMode.SDL_SCALEMODE_LINEAR : SDL_ScaleMode.SDL_SCALEMODE_NEAREST);
        _texWidth = width;
        _texHeight = height;
        ApplyScaling();
    }

    /// <summary>The window's icon: 64 × 64 RGBA bytes made by tools/icon/make_icons.sh.</summary>
    private void SetIcon()
    {
        using var stream = typeof(MachineWindow).Assembly.GetManifestResourceStream("Nova68.Icon64");
        if (stream is null || stream.Length != 64 * 64 * 4) return;
        var rgba = new byte[64 * 64 * 4];
        stream.ReadExactly(rgba);
        fixed (byte* p = rgba)
        {
            // RGBA in memory is ABGR8888 in SDL's (little-endian) naming
            var surface = SDL_CreateSurfaceFrom(64, 64, SDL_PixelFormat.SDL_PIXELFORMAT_ABGR8888, (IntPtr)p, 64 * 4);
            if (surface == null) return;
            SDL_SetWindowIcon(_window, surface);
            SDL_DestroySurface(surface);
        }
    }

    // ── Full screen and scaling ──────────────────────────────────────

    /// <summary>Esc closes the machine. Handy while testing; set to false for a release, so that programs get Esc.</summary>
    public const bool EscQuits = false;

    public enum Scaling { PixelPerfect, Fit, Stretch }

    /// <summary>The file last dropped on the window (WindowAction.Drop).</summary>
    public string? DroppedFile { get; private set; }

    /// <summary>F8 is held: the machine goes back in time instead of on.</summary>
    public bool Rewinding { get; private set; }

    /// <summary>Pixel perfect: whole multiples with black borders. Fit: as big as the window with the shape kept. Stretch: the whole window.</summary>
    public Scaling Scale { get; private set; } = Scaling.PixelPerfect;

    private string _title = "Nova 68";
    private bool _fullscreen;

    public void SetScaling(Scaling scale)
    {
        Scale = scale;
        ApplyScaling();
        ShowTitle();
    }

    private void NextScaling() => SetScaling((Scaling)(((int)Scale + 1) % 3));

    private void ApplyScaling()
    {
        if (_texWidth == 0) return;
        _framed = Frame is not null;
        if (_framed)
        {
            // A monitor is drawn in the window's own pixels
            SDL_SetRenderLogicalPresentation(_renderer, 0, 0, SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_DISABLED);
            return;
        }
        SDL_SetRenderLogicalPresentation(_renderer, _texWidth, _texHeight, Crt is not null && Scale == Scaling.PixelPerfect
            ? SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_LETTERBOX    // the tube's picture is not in whole steps
            : Scale switch
        {
            Scaling.Fit => SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_LETTERBOX,
            Scaling.Stretch => SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_STRETCH,
            _ => SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_INTEGER_SCALE,
        });
    }

    // ── The picture tube ─────────────────────────────────────────────

    private readonly CrtFilter _crt = new();
    private int _shownScale = 1;
    private uint[]? _lastPixels;
    private int _lastWidth, _lastHeight;

    // The user's look (Cmd+T, the editor's CRT Settings), and the program's wish (VID_CRT, SCREEN CRT):
    // a program that asks gets its way, until Cmd+T or a reset
    private CrtFilter.Look? _userLook = CrtSettings.Load().Look;
    private int[] _userValues = CrtSettings.Load().Values;
    private CrtFilter.Look? _programLook;
    private bool _programActive;
    private DateTime _settingsTime = SettingsTime();
    private readonly System.Diagnostics.Stopwatch _settingsCheck = System.Diagnostics.Stopwatch.StartNew();

    /// <summary>The picture tube look shown, or null for the plain sharp pixels.</summary>
    public CrtFilter.Look? Crt => _programActive ? _programLook : _userLook;

    /// <summary>What the program asks for in VID_CRT: 0 nothing (the user's choice), 1 off, 2 on with <paramref name="percent"/>.</summary>
    public void SetProgramCrt(int mode, int[] percent)
    {
        _programActive = mode is 1 or 2;
        _programLook = mode == 2 ? CrtFilter.Look.FromPercent(percent) : null;
        CrtChanged();
    }

    /// <summary>Cmd+T: the ready-made looks in turn, then off; the user's again, and remembered.</summary>
    private void NextCrt()
    {
        var i = _userLook is null ? 0 : Array.IndexOf(CrtFilter.Looks, _userLook) + 1;
        _userLook = i < CrtFilter.Looks.Length ? CrtFilter.Looks[i] : null;
        if (_userLook is not null) _userValues = _userLook.Percent;
        _programActive = false;
        CrtSettings.Save(_userLook is not null, _userValues);
        _settingsTime = SettingsTime();
        CrtChanged();
    }

    // ── The monitor round the picture ─────────────────────────────────

    // The user's monitor (Cmd+B, the editor's CRT Settings) and the program's wish (VID_FRAME, SCREEN
    // FRAME), as for the tube: a program that asks gets its way, until Cmd+B or a reset
    private string? _userFrameName = CrtSettings.LoadFrame();
    private MonitorFrame? _userFrame;
    private int _programFrame;
    private MonitorFrame? _programFrameShown;
    private bool _programFrameActive;
    private bool _framed;
    private SDL_FRect _glass;
    private SDL_Texture* _frameUnder, _frameOver;
    private (MonitorFrame Frame, int W, int H, double Aspect)? _frameFor;

    /// <summary>The monitor shown round the picture, or null for none.</summary>
    public MonitorFrame? Frame
    {
        get
        {
            if (_programFrameActive) return _programFrameShown;
            if (_userFrame is null && _userFrameName is { } name) _userFrame = MonitorFrame.Find(name);
            return _userFrame;
        }
    }

    private static string MonitorTitle(MonitorFrame f) =>
        MonitorFrame.BuiltIn.FirstOrDefault(b => b.Name == f.File).Title ?? Path.GetFileNameWithoutExtension(f.File);

    /// <summary>What the program asks for in VID_FRAME: 0 nothing (the user's choice), 1 none, 2… the built-in monitors.</summary>
    public void SetProgramFrame(int mode)
    {
        if (mode == _programFrame && _programFrameActive == mode >= 1) return;
        _programFrame = mode;
        _programFrameActive = mode >= 1;
        _programFrameShown = mode >= 2 && mode - 2 < MonitorFrame.BuiltIn.Length ? MonitorFrame.Find(MonitorFrame.BuiltIn[mode - 2].Name) : null;
        CrtChanged();
    }

    /// <summary>Cmd+B: the monitors in turn, then none; the user's again, and remembered.</summary>
    private void NextFrame()
    {
        var names = MonitorFrame.BuiltIn.Select(b => b.Name).ToList();
        var i = _userFrameName is null ? 0 : names.IndexOf(_userFrameName) + 1;
        _userFrameName = i >= 0 && i < names.Count ? names[i] : null;
        _userFrame = null;
        _programFrameActive = false;
        CrtSettings.SaveFrame(_userFrameName);
        _settingsTime = SettingsTime();
        CrtChanged();
    }

    // The monitor's two layers for this window and this shape of picture, drawn when either changes
    private void PrepareFrame(MonitorFrame frame, int w, int h, double aspect)
    {
        if (_frameFor is { } f && f.Frame == frame && f.W == w && f.H == h && Math.Abs(f.Aspect - aspect) < 1e-6) return;
        _frameFor = (frame, w, h, aspect);
        using var layers = frame.Render(w, h, aspect);
        _glass = new SDL_FRect { x = layers.Glass.Left, y = layers.Glass.Top, w = layers.Glass.Width, h = layers.Glass.Height };
        _frameUnder = Upload(_frameUnder, layers.Under, SDL_BlendMode.SDL_BLENDMODE_NONE);
        _frameOver = Upload(_frameOver, layers.Over, SDL_BlendMode.SDL_BLENDMODE_BLEND_PREMULTIPLIED);
    }

    private SDL_Texture* Upload(SDL_Texture* old, SkiaSharp.SKBitmap bitmap, SDL_BlendMode blend)
    {
        if (old != null) SDL_DestroyTexture(old);
        var t = SDL_CreateTexture(_renderer, SDL_PixelFormat.SDL_PIXELFORMAT_ARGB8888, SDL_TextureAccess.SDL_TEXTUREACCESS_STATIC,
            bitmap.Width, bitmap.Height);
        SDL_UpdateTexture(t, null, bitmap.GetPixels(), bitmap.RowBytes);
        SDL_SetTextureBlendMode(t, blend);
        SDL_SetTextureScaleMode(t, SDL_ScaleMode.SDL_SCALEMODE_NEAREST);
        return t;
    }

    /// <summary>The settings file changed (the editor's CRT Settings): its look at once.</summary>
    private void CheckSettings()
    {
        if (_settingsCheck.ElapsedMilliseconds < 200) return;
        _settingsCheck.Restart();
        var time = SettingsTime();
        if (time == _settingsTime) return;
        _settingsTime = time;
        (_userLook, _userValues) = CrtSettings.Load();
        _programActive = false;
        var name = CrtSettings.LoadFrame();
        if (name != _userFrameName)
        {
            _userFrameName = name;
            _userFrame = null;
            _programFrameActive = false;
        }
        CrtChanged();
    }

    private static DateTime SettingsTime()
    {
        try { return File.GetLastWriteTimeUtc(CrtSettings.File); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return default; }
    }

    private void CrtChanged()
    {
        ApplyScaling();
        ShowTitle();
        if (_lastPixels is not null) Present(_lastPixels, _lastWidth, _lastHeight);   // at once, also while paused
    }

    // ── The window's shape: the picture's ────────────────────────────

    private (int W, int H, bool Free, Scaling Scale)? _fittedFor;
    private double _snapAt = -1;

    /// <summary>
    /// The window in the picture's shape, so that no black is round it: sized by hand it keeps the shape,
    /// and pixel perfect it is whole times the picture's size (at the picture's change, and a moment after
    /// it was sized). With a monitor (its wall fills any window), stretched, or in full screen it is free.
    /// </summary>
    private void FitWindow(int picW, int picH)
    {
        if (_fullscreen || Frame is not null || Scale == Scaling.Stretch || picW <= 0 || picH <= 0)
        {
            SetAspect(0, 0);
            return;
        }
        SetAspect(picW, picH);
        if (Scale != Scaling.PixelPerfect) return;
        var density = SDL_GetWindowPixelDensity(_window);
        if (density <= 0) density = 1;
        int w, h;
        SDL_GetWindowSize(_window, &w, &h);
        var k = Math.Max(1, (int)Math.Round(h * density / picH));
        // On the screen, with the window's title bar
        int top = 0, left = 0, bottom = 0, right = 0;
        SDL_GetWindowBordersSize(_window, &top, &left, &bottom, &right);
        SDL_Rect usable;
        var onScreen = SDL_GetDisplayUsableBounds(SDL_GetDisplayForWindow(_window), &usable);
        if (onScreen)
            while (k > 1 && (picW * k / density > usable.w - left - right || picH * k / density > usable.h - top - bottom)) k--;
        int nw = (int)Math.Round(picW * k / density), nh = (int)Math.Round(picH * k / density);
        if (nw == w && nh == h) return;
        SDL_SetWindowSize(_window, nw, nh);
        if (!onScreen) return;
        int x, y;
        SDL_GetWindowPosition(_window, &x, &y);
        x = Math.Clamp(x, usable.x + left, Math.Max(usable.x + left, usable.x + usable.w - right - nw));
        y = Math.Clamp(y, usable.y + top, Math.Max(usable.y + top, usable.y + usable.h - bottom - nh));
        SDL_SetWindowPosition(_window, x, y);
    }

    /// <summary>The window keeps the shape <paramref name="w"/> : <paramref name="h"/> when it is sized by hand, or any (0, 0).</summary>
    private void SetAspect(int w, int h)
    {
        if (_aspect == (w, h)) return;
        _aspect = (w, h);
        // On macOS SDL takes the shape away by setting the window's aspect ratio to 0 : 0, which AppKit
        // divides by as the window is sized (an exception that ends the program). So there the window is
        // told itself: its aspect ratio, or resize increments of 1 × 1, which put an aspect ratio away.
        if (OperatingSystem.IsMacOS())
        {
            var ns = SDL_GetPointerProperty(SDL_GetWindowProperties(_window), SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, IntPtr.Zero);
            if (ns != IntPtr.Zero)
            {
                if (w > 0 && h > 0) Cocoa.SendSize(ns, Cocoa.Selector("setContentAspectRatio:"), new Cocoa.Size(w, h));
                else Cocoa.SendSize(ns, Cocoa.Selector("setContentResizeIncrements:"), new Cocoa.Size(1, 1));
                return;
            }
        }
        var aspect = w > 0 && h > 0 ? w / (float)h : 0;
        SDL_SetWindowAspectRatio(_window, aspect, aspect);
    }

    private (int W, int H) _aspect;

    private static class Cocoa
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct Size(double width, double height)
        {
            public double Width = width, Height = height;
        }

        [DllImport("/usr/lib/libobjc.A.dylib", EntryPoint = "sel_registerName")]
        public static extern IntPtr Selector([MarshalAs(UnmanagedType.LPUTF8Str)] string name);

        [DllImport("/usr/lib/libobjc.A.dylib", EntryPoint = "objc_msgSend")]
        public static extern void SendSize(IntPtr receiver, IntPtr selector, Size size);
    }

    // ── Kept for the next start ──────────────────────────────────────

    private (int X, int Y, int W, int H) _place;

    /// <summary>The window's place and size as it is now, unless it fills the screen.</summary>
    private void KeepPlace()
    {
        if (_fullscreen || (SDL_GetWindowFlags(_window) & SDL_WindowFlags.SDL_WINDOW_FULLSCREEN) != 0) return;
        int x, y, w, h;
        SDL_GetWindowPosition(_window, &x, &y);
        SDL_GetWindowSize(_window, &w, &h);
        if (w > 0 && h > 0) _place = (x, y, w, h);
    }

    /// <summary>Whether a window at <paramref name="x"/>, <paramref name="y"/> would have its title bar on a screen.</summary>
    private static bool OnAScreen(int x, int y, int w, int h)
    {
        var rect = new SDL_Rect { x = x, y = y, w = w, h = h };
        var display = SDL_GetDisplayForRect(&rect);
        SDL_Rect usable;
        if (display == 0 || !SDL_GetDisplayUsableBounds(display, &usable)) return false;
        return x + 40 > usable.x && x + Math.Min(w, 200) - 40 < usable.x + usable.w
            && y >= usable.y - 40 && y < usable.y + usable.h - 40;
    }

    private void ToggleFullscreen()
    {
        _fullscreen = !_fullscreen;
        SDL_SetWindowFullscreen(_window, _fullscreen);
    }

    public void Dispose()
    {
        if (_place.W > 0) WindowSettings.Save(new WindowSettings.Stored(_place.W, _place.H, _place.X, _place.Y, Scale.ToString()));
        if (_frameUnder != null) SDL_DestroyTexture(_frameUnder);
        if (_frameOver != null) SDL_DestroyTexture(_frameOver);
        foreach (var pad in _pads)
            if (pad != null) SDL_CloseGamepad(pad);
        if (_texture != null) SDL_DestroyTexture(_texture);
        SDL_StopTextInput(_window);
        SDL_DestroyRenderer(_renderer);
        SDL_DestroyWindow(_window);
        SDL_Quit();
    }
}
