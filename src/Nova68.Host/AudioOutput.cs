using SDL;
using static SDL.SDL3;

namespace Nova68.Host;

/// <summary>
/// Sends the machine's sound to the sound card through an SDL3 audio stream. Each frame
/// delivers a block of stereo samples. The queue is kept short, so that the sound does not lag behind
/// the picture.
/// </summary>
public sealed unsafe class AudioOutput : IDisposable
{
    private readonly SDL_AudioStream* _stream;
    private readonly int _maxQueuedBytes;

    public AudioOutput(int sampleRate, int samplesPerFrame)
    {
        if (!SDL_InitSubSystem(SDL_InitFlags.SDL_INIT_AUDIO))
        {
            Console.Error.WriteLine($"No sound: {SDL_GetError()}");
            return;
        }

        var spec = new SDL_AudioSpec { format = SDL_AUDIO_F32, channels = 2, freq = sampleRate };
        _stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, null, IntPtr.Zero);
        if (_stream == null)
        {
            Console.Error.WriteLine($"No sound: {SDL_GetError()}");
            return;
        }

        // At most six frames (100 ms) queued; more than that means we are ahead.
        _maxQueuedBytes = samplesPerFrame * 2 * sizeof(float) * 6;
        SDL_ResumeAudioStreamDevice(_stream);
    }

    /// <summary>Whether a sound card was found.</summary>
    public bool Working => _stream != null;

    /// <summary>The stereo samples (pairs) waiting to be played: what a caller that paces itself by the sound reads.</summary>
    public int Queued => _stream == null ? 0 : SDL_GetAudioStreamQueued(_stream) / (2 * sizeof(float));

    /// <summary>Drops what is queued (a stop should be heard at once).</summary>
    public void Clear()
    {
        if (_stream != null) SDL_ClearAudioStream(_stream);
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
