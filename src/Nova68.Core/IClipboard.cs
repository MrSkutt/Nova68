namespace Nova68.Core;

/// <summary>
/// The computer's own clipboard, as the host has it (the window's, the web page's): what a program
/// in the machine copies is put there too, and what it pastes is taken from there, so text goes
/// both ways between the machine's programs and the computer's. Set on <see cref="HostInterface.HostClipboard"/>.
/// </summary>
public interface IClipboard
{
    /// <summary>The text on the computer's clipboard, or null when there is none (the machine's own is pasted then).</summary>
    string? GetText();

    /// <summary>Text copied in the machine, put on the computer's clipboard.</summary>
    void SetText(string text);
}
