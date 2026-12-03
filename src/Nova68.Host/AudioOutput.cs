using SDL;
using static SDL.SDL3;

namespace Nova68.Host;

/// <summary>
/// Skickar maskinens ljud till ljudkortet via en SDL3-ljudström. Varje bildruta
/// lämnar ett block stereosampel. Kön hålls kort, så att ljudet inte släpar efter
/// bilden.
/// </summary>
public sealed unsafe class AudioOutput : IDisposable
{
    private readonly SDL_AudioStream* _stream;
    private readonly int _maxQueuedBytes;

    public AudioOutput(int sampleRate, int samplesPerFrame)
    {
        if (!SDL_InitSubSystem(SDL_InitFlags.SDL_INIT_AUDIO))
        {
            Console.Error.WriteLine($"Inget ljud: {SDL_GetError()}");
            return;
        }

        var spec = new SDL_AudioSpec { format = SDL_AUDIO_F32, channels = 2, freq = sampleRate };
        _stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, null, IntPtr.Zero);
        if (_stream == null)
        {
            Console.Error.WriteLine($"Inget ljud: {SDL_GetError()}");
            return;
        }

        // Högst sex bildrutor (100 ms) i kö; mer än så betyder att vi ligger före.
        _maxQueuedBytes = samplesPerFrame * 2 * sizeof(float) * 6;
        SDL_ResumeAudioStreamDevice(_stream);
    }

    public void Push(ReadOnlySpan<float> samples)
    {
        if (_stream == null || SDL_GetAudioStreamQueued(_stream) > _maxQueuedBytes)
            return;
        fixed (float* p = samples)
            SDL_PutAudioStreamData(_stream, (IntPtr)p, samples.Length * sizeof(float));
    }

    public void Dispose()
    {
        if (_stream != null)
            SDL_DestroyAudioStream(_stream);
        SDL_QuitSubSystem(SDL_InitFlags.SDL_INIT_AUDIO);
    }
}
