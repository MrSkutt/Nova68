using Nova68.Core;

namespace Nova68.Tests;

public class InputTests
{
    private readonly InputDevice _in = new();

    [Fact]
    public void Key_events_queue_and_held_keys_show_in_the_bitmap()
    {
        var events = 0;
        _in.Event += () => events++;
        _in.KeyDown(InputDevice.HidA);
        _in.KeyDown(InputDevice.HidLShift);

        Assert.Equal(2, events);
        Assert.Equal(1u << 4, _in.Read(InputDevice.KeyState, 1));          // A = key 4: bit 4 of byte 0
        Assert.Equal((uint)InputDevice.ModShift, _in.Read(InputDevice.Modifiers, 2));

        _in.KeyUp(InputDevice.HidA);
        Assert.Equal(InputDevice.KeyPressed | 0x04, _in.Read(InputDevice.KeyEvent, 4));
        Assert.Equal(InputDevice.KeyPressed | 0xE1, _in.Read(InputDevice.KeyEvent, 4));
        Assert.Equal(0x04u, _in.Read(InputDevice.KeyEvent, 4));           // released
        Assert.Equal(0u, _in.Read(InputDevice.KeyEvent, 4));              // empty
        Assert.False(_in.IsHeld(InputDevice.HidA));
    }

    [Fact]
    public void Text_becomes_characters()
    {
        _in.Text("Hå€😀");
        _in.Char(10);
        Assert.Equal(new uint[] { 'H', 'å', '€', 0x1F600, 10, 0 },
            Enumerable.Range(0, 6).Select(_ => _in.Read(InputDevice.KeyChar, 4)));
    }

    [Fact]
    public void Mouse_position_buttons_and_wheel()
    {
        _in.MouseMove(-5, 200);
        _in.MouseButton(1, true);
        _in.Wheel(3);
        _in.Wheel(-1);

        Assert.Equal(0xFFFB_00C8u, _in.Read(InputDevice.MouseX, 4)); // x and y in one long
        Assert.Equal(2u, _in.Read(InputDevice.MouseButtons, 2));
        Assert.Equal(2u, _in.Read(InputDevice.MouseWheel, 2));
        Assert.Equal(0u, _in.Read(InputDevice.MouseWheel, 2));        // reading clears
    }

    [Fact]
    public void A_button_pressed_since_it_was_last_asked_is_told_once_held_still_or_not()
    {
        Assert.Equal(0u, _in.Read(InputDevice.MousePressed, 2));
        _in.MouseButton(0, true);
        Assert.Equal(1u, _in.Read(InputDevice.MouseButtons, 2));        // (seen held: no matter)
        Assert.Equal(1u, _in.Read(InputDevice.MousePressed, 2));
        Assert.Equal(0u, _in.Read(InputDevice.MousePressed, 2));        // reading clears

        _in.MouseButton(0, false); _in.MouseButton(0, true);            // let go and pressed again between two
        Assert.Equal(1u, _in.Read(InputDevice.MouseButtons, 2));        // reads: held as it was, and
        Assert.Equal(0u, _in.Read(InputDevice.MouseClicks, 2));         // no click too short, but
        Assert.Equal(1u, _in.Read(InputDevice.MousePressed, 2));        // pressed since

        _in.MouseButton(0, false);                                      // let go: not a press
        Assert.Equal(0u, _in.Read(InputDevice.MousePressed, 2));

        _in.MouseButton(1, true); _in.MouseButton(1, false);            // kept through a saved state, beside
        _in.MouseButton(2, true);                                       // the click too short
        var state = _in.Save();
        _in.Reset();
        Assert.Equal(0u, _in.Read(InputDevice.MousePressed, 2));
        _in.Load(state);
        Assert.Equal(4u, _in.Read(InputDevice.MouseButtons, 2));
        Assert.Equal(2u, _in.Read(InputDevice.MouseClicks, 2));
        Assert.Equal(6u, _in.Read(InputDevice.MousePressed, 2));
    }

    [Fact]
    public void A_click_too_short_to_be_seen_is_kept_until_it_is_read()
    {
        _in.MouseButton(0, true); _in.MouseButton(0, false);           // pressed and let go between two reads
        Assert.Equal(0u, _in.Read(InputDevice.MouseButtons, 2));
        Assert.Equal(1u, _in.Read(InputDevice.MouseClicks, 2));
        Assert.Equal(0u, _in.Read(InputDevice.MouseClicks, 2));         // reading clears

        _in.MouseButton(0, true);                                       // a press seen while held: not again
        Assert.Equal(1u, _in.Read(InputDevice.MouseButtons, 2));
        _in.MouseButton(0, false);
        Assert.Equal(0u, _in.Read(InputDevice.MouseClicks, 2));

        _in.MouseButton(2, true); _in.MouseButton(2, false);            // kept through a saved state
        var state = _in.Save();
        _in.Reset();
        _in.Load(state);
        Assert.Equal(4u, _in.Read(InputDevice.MouseClicks, 2));
    }

    [Fact]
    public void Keyboard_plays_controller_0_until_turned_off()
    {
        _in.KeyDown(InputDevice.HidLeft);
        _in.KeyDown(InputDevice.HidZ);
        var pad0 = InputDevice.PadBase;
        Assert.Equal((uint)(InputDevice.PadLeft | InputDevice.PadA), _in.Read(pad0 + InputDevice.PadButtons, 2));
        Assert.Equal(1u, _in.Read(pad0 + InputDevice.PadConnected, 2));

        _in.Write(InputDevice.Control, 0, 2);
        Assert.Equal(0u, _in.Read(pad0 + InputDevice.PadButtons, 2));
        Assert.Equal(0u, _in.Read(pad0 + InputDevice.PadConnected, 2));

        _in.SetPad(1, true, InputDevice.PadB, leftX: -32768, rightTrigger: 32767);
        var pad1 = InputDevice.PadBase + InputDevice.PadStride;
        Assert.Equal((uint)InputDevice.PadB, _in.Read(pad1 + InputDevice.PadButtons, 2));
        Assert.Equal(0x8000u, _in.Read(pad1 + InputDevice.PadLeftX, 2));
        Assert.Equal(32767u, _in.Read(pad1 + InputDevice.PadRightTrigger, 2));
    }
}

[Collection(nameof(CpuCollection))]
public class InputRomTests
{
    [Fact]
    public void Rom_prints_what_is_typed_and_raises_level_2()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();

        m.Input.Text("Hej!");
        m.Input.Char(8);  // backspace
        m.Input.Text("?");
        m.Input.Char(10);
        m.Input.Text("åäö");
        for (var i = 0; i < 2; i++) m.RunFrame();

        var text = TextScreen.Read(m);
        Assert.Equal("  Hej?", text[7]);
        Assert.StartsWith("åäö", text[8]);
        Assert.NotEqual(0u, m.System.Read(SystemRegisters.IrqPending, 4) & (1u << Machine.InputLevel));
    }
}
