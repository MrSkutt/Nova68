using Nova68.Core;
using static SDL.SDL3;

namespace Nova68.Host;

/// <summary>
/// The computer's clipboard through SDL, for the machine's programs (<see cref="HostInterface.HostClipboard"/>):
/// called as the machine runs, on the window's thread, as SDL wants.
/// </summary>
internal sealed class SdlClipboard : IClipboard
{
    public string? GetText() => SDL_HasClipboardText() ? SDL_GetClipboardText() : null;

    public void SetText(string text) => SDL_SetClipboardText(text);
}
