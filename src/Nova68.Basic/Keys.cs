namespace Nova68.Basic;

/// <summary>
/// The names of keys, controller buttons and axes, as in AMOS Like Basic. Keys become
/// USB HID usage IDs, the codes of Nova 68's key map.
/// </summary>
public static class Keys
{
    private static readonly Dictionary<string, int> KeyCodes = Make();

    private static Dictionary<string, int> Make()
    {
        var d = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase)
        {
            ["Return"] = 0x28, ["Enter"] = 0x28, ["Escape"] = 0x29, ["Esc"] = 0x29, ["Back"] = 0x2A, ["Backspace"] = 0x2A,
            ["Tab"] = 0x2B, ["Space"] = 0x2C, ["Minus"] = 0x2D, ["Equals"] = 0x2E, ["Comma"] = 0x36, ["Period"] = 0x37,
            ["Slash"] = 0x38, ["CapsLock"] = 0x39, ["Insert"] = 0x49, ["Home"] = 0x4A, ["PageUp"] = 0x4B,
            ["Delete"] = 0x4C, ["End"] = 0x4D, ["PageDown"] = 0x4E, ["Right"] = 0x4F, ["Left"] = 0x50, ["Down"] = 0x51,
            ["Up"] = 0x52, ["NumPad0"] = 0x62, ["LeftCtrl"] = 0xE0, ["LeftShift"] = 0xE1, ["LeftAlt"] = 0xE2,
            ["LeftCmd"] = 0xE3, ["RightCtrl"] = 0xE4, ["RightShift"] = 0xE5, ["RightAlt"] = 0xE6, ["RightCmd"] = 0xE7,
        };
        for (var c = 'A'; c <= 'Z'; c++) d[c.ToString()] = 0x04 + (c - 'A');
        for (var n = 1; n <= 9; n++)
        {
            d[$"D{n}"] = 0x1E + n - 1;
            d[$"NumPad{n}"] = 0x59 + n - 1;
        }
        d["D0"] = 0x27;
        for (var n = 1; n <= 12; n++) d[$"F{n}"] = 0x3A + n - 1;
        return d;
    }

    public static int? Code(string name) => KeyCodes.TryGetValue(name.Trim(), out var c) ? c : null;

    /// <summary>The bit of a controller button in PAD_BUTTONS.</summary>
    public static int? Button(string name) => name.Trim().ToUpperInvariant() switch
    {
        "A" => 0, "B" => 1, "X" => 2, "Y" => 3, "LB" => 4, "RB" => 5, "SELECT" or "BACK" => 6, "START" => 7,
        "LSTICK" or "LEFTSTICK" => 8, "RSTICK" or "RIGHTSTICK" => 9, "UP" => 10, "DOWN" => 11, "LEFT" => 12,
        "RIGHT" => 13, "GUIDE" => 14, _ => null,
    };

    /// <summary>0 LeftX, 1 LeftY, 2 RightX, 3 RightY, 4 LT, 5 RT.</summary>
    public static int? Axis(string name) => name.Trim().ToUpperInvariant() switch
    {
        "LEFTX" => 0, "LEFTY" => 1, "RIGHTX" => 2, "RIGHTY" => 3, "LT" => 4, "RT" => 5, _ => null,
    };
}
