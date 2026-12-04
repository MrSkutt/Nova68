using SDL;
using static SDL.SDL3;

namespace Nova68.Host;

public enum WindowAction
{
    None,
    Quit,
    Reset,
}

/// <summary>
/// The machine's window in SDL3. Shows the picture sharply scaled up by whole
/// integer factors, with black borders around it.
/// </summary>
public sealed unsafe class MachineWindow : IDisposable
{
    private readonly SDL_Window* _window;
    private readonly SDL_Renderer* _renderer;
    private SDL_Texture* _texture;
    private int _texWidth, _texHeight;

    public MachineWindow(string title, int width, int height)
    {
        if (!SDL_Init(SDL_InitFlags.SDL_INIT_VIDEO))
            throw new InvalidOperationException($"SDL_Init: {SDL_GetError()}");

        _window = SDL_CreateWindow(title, width, height,
            SDL_WindowFlags.SDL_WINDOW_RESIZABLE | SDL_WindowFlags.SDL_WINDOW_HIGH_PIXEL_DENSITY);
        if (_window == null)
            throw new InvalidOperationException($"SDL_CreateWindow: {SDL_GetError()}");

        _renderer = SDL_CreateRenderer(_window, (byte*)null);
        if (_renderer == null)
            throw new InvalidOperationException($"SDL_CreateRenderer: {SDL_GetError()}");

        SDL_SetRenderVSync(_renderer, 1);
    }

    public WindowAction PollEvents()
    {
        var result = WindowAction.None;
        SDL_Event e;
        while (SDL_PollEvent(&e))
        {
            switch ((SDL_EventType)e.type)
            {
                case SDL_EventType.SDL_EVENT_QUIT:
                    return WindowAction.Quit;
                case SDL_EventType.SDL_EVENT_KEY_DOWN when e.key.key == SDL_Keycode.SDLK_ESCAPE:
                    return WindowAction.Quit;
                case SDL_EventType.SDL_EVENT_KEY_DOWN when e.key.key == SDL_Keycode.SDLK_F12 && !e.key.repeat:
                    result = WindowAction.Reset;
                    break;
            }
        }
        return result;
    }

    /// <summary>Shows a picture in ARGB8888 (line length = width).</summary>
    public void Present(uint[] pixels, int width, int height)
    {
        if (width != _texWidth || height != _texHeight)
            CreateTexture(width, height);

        fixed (uint* p = pixels)
            SDL_UpdateTexture(_texture, null, (IntPtr)p, width * sizeof(uint));

        SDL_SetRenderDrawColor(_renderer, 0, 0, 0, 255);
        SDL_RenderClear(_renderer);
        SDL_RenderTexture(_renderer, _texture, null, null);
        SDL_RenderPresent(_renderer);
    }

    private void CreateTexture(int width, int height)
    {
        if (_texture != null)
            SDL_DestroyTexture(_texture);

        _texture = SDL_CreateTexture(_renderer, SDL_PixelFormat.SDL_PIXELFORMAT_ARGB8888,
            SDL_TextureAccess.SDL_TEXTUREACCESS_STREAMING, width, height);
        SDL_SetTextureScaleMode(_texture, SDL_ScaleMode.SDL_SCALEMODE_NEAREST);
        SDL_SetRenderLogicalPresentation(_renderer, width, height,
            SDL_RendererLogicalPresentation.SDL_LOGICAL_PRESENTATION_INTEGER_SCALE);
        _texWidth = width;
        _texHeight = height;
    }

    public void Dispose()
    {
        if (_texture != null) SDL_DestroyTexture(_texture);
        SDL_DestroyRenderer(_renderer);
        SDL_DestroyWindow(_window);
        SDL_Quit();
    }
}
