using System.Diagnostics;
using SDL;
using static SDL.SDL3;

namespace Nova68.Host;

/// <summary>
/// Sends the machine's sound to the sound card through an SDL3 audio stream. Each frame
/// delivers a block of stereo samples. The queue is kept short, so that the sound does not lag behind
/// the picture. On a Mac the sound card is asked for buffers of 5 ms (SDL's own are 20 ms, three of them),
/// so that a note is heard soon after it is played; the queue in front of them is what keeps the sound going. A sound card that goes away (a TV on an HDMI switch set to another input) and leaves
/// the stream with nothing to play to is noticed, as the queue stops being played, and the stream is
/// opened again on the sound card there is then.
/// </summary>
public sealed unsafe class AudioOutput : IDisposable
{
    private SDL_AudioStream* _stream;
    private readonly SDL_AudioSpec _spec;
    private readonly int _maxQueuedBytes;
    private readonly bool _audio;
    private readonly Stopwatch _clock = Stopwatch.StartNew();
    private readonly StallWatch _watch = new();
    private double _retryAt;

    public AudioOutput(int sampleRate, int samplesPerFrame)
    {
        // At most six frames (100 ms) queued; more than that means we are ahead.
        _maxQueuedBytes = samplesPerFrame * 2 * sizeof(float) * 6;
        _spec = new SDL_AudioSpec { format = SDL_AUDIO_F32, channels = 2, freq = sampleRate };
        if (!SDL_InitSubSystem(SDL_InitFlags.SDL_INIT_AUDIO))
        {
            Console.Error.WriteLine($"No sound: {SDL_GetError()}");
            return;
        }
        _audio = true;
        AskForShortBuffers();
        Open();
        if (_stream == null) Console.Error.WriteLine($"No sound: {SDL_GetError()}");
    }

    // On a Mac, before the sound card is first opened: its buffers 5 ms long (unless SDL_AUDIO_DEVICE_SAMPLE_FRAMES says)
    private static void AskForShortBuffers()
    {
        if (!OperatingSystem.IsMacOS() || SDL_GetHint(SDL_HINT_AUDIO_DEVICE_SAMPLE_FRAMES) != null) return;
        SDL_AudioSpec device;
        int frames;
        if (!SDL_GetAudioDeviceFormat(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &device, &frames) || device.freq <= 0) return;
        SDL_SetHint(SDL_HINT_AUDIO_DEVICE_SAMPLE_FRAMES, ((device.freq + 199) / 200).ToString());
    }

    /// <summary>How many samples (at the stream's rate) the sound card takes from the queue at a time: the least that
    /// must be queued for it never to go without.</summary>
    public int DeviceFrames
    {
        get
        {
            if (_stream == null) return 0;
            SDL_AudioSpec device;
            int frames;
            if (!SDL_GetAudioDeviceFormat(SDL_GetAudioStreamDevice(_stream), &device, &frames) || device.freq <= 0) return 0;
            return (int)((long)frames * _spec.freq / device.freq);
        }
    }

    private void Open()
    {
        var spec = _spec;
        _stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, null, IntPtr.Zero);
        if (_stream != null) SDL_ResumeAudioStreamDevice(_stream);
        _watch.Reset();
    }

    /// <summary>
    /// The stream on the sound card there is now: when the queue has not been played for a while (its
    /// sound card gone), or, without a stream, now and then until a sound card is there.
    /// </summary>
    private void Watch()
    {
        if (!_audio) return;
        var now = _clock.Elapsed.TotalSeconds;
        if (_stream == null)
        {
            if (now < _retryAt) return;
            _retryAt = now + 1;
            Open();
            if (_stream != null) Console.Error.WriteLine("Sound: a sound card again");
            return;
        }
        if (!_watch.Stalled(SDL_GetAudioStreamQueued(_stream), now)) return;
        SDL_DestroyAudioStream(_stream);
        _stream = null;
        Open();
        Console.Error.WriteLine(_stream != null ? "Sound: its sound card went away; opened on the one there is now" : "Sound: no sound card now");
        _retryAt = now + 1;
    }

    /// <summary>Whether a sound card was found.</summary>
    public bool Working => _stream != null;

    /// <summary>The stereo samples (pairs) waiting to be played: what a caller that paces itself by the sound reads.</summary>
    public int Queued
    {
        get
        {
            Watch();
            return _stream == null ? 0 : SDL_GetAudioStreamQueued(_stream) / (2 * sizeof(float));
        }
    }

    /// <summary>Drops what is queued (a stop should be heard at once).</summary>
    public void Clear()
    {
        if (_stream == null) return;
        SDL_ClearAudioStream(_stream);
        _watch.Reset();
    }

    public void Push(ReadOnlySpan<float> samples)
    {
        Watch();
        if (_stream == null || SDL_GetAudioStreamQueued(_stream) > _maxQueuedBytes)
            return;
        fixed (float* p = samples)
            SDL_PutAudioStreamData(_stream, (IntPtr)p, samples.Length * sizeof(float));
        _watch.Pushed(SDL_GetAudioStreamQueued(_stream));
    }

    public void Dispose()
    {
        if (_stream != null)
            SDL_DestroyAudioStream(_stream);
        _stream = null;
        if (_audio) SDL_QuitSubSystem(SDL_InitFlags.SDL_INIT_AUDIO);
    }
}

/// <summary>
/// How many frames of sound are to wait for the sound card: three, so that a note is heard soon after it is played. When
/// they were nearly not enough (a program that keeps the computer busy, or something else that does) one more is kept, and
/// when it has been calm for two minutes one less again.
/// </summary>
public sealed class SoundAhead
{
    public const int Least = 3, Most = 5;
    public const double Nearly = 0.5, Calm = 120;

    private double _since;                                  // the last time there was too little, or one was taken away

    public int Frames { get; private set; } = Least;

    /// <summary>What waits just now, in frames, at a time in seconds (that may begin again from 0).</summary>
    public void Saw(double queued, double now)
    {
        if (now < _since) _since = now;
        if (queued < Nearly)
        {
            if (Frames < Most && (now - _since > 0.25 || Frames == Least)) Frames++;
            _since = now;
        }
        else if (Frames > Least && now - _since > Calm)
        {
            Frames--;
            _since = now;
        }
    }

    /// <summary>The sound began anew (after a stop, rewinding, a question): what was is not counted.</summary>
    public void Restart() => _since = 0;
}

/// <summary>
/// Tells a stream that is no longer played from one that is: the queue's length right after each push,
/// and then whether it has come down since. Sound waiting that has not been played for half a second
/// means the sound card is gone.
/// </summary>
public sealed class StallWatch
{
    public const double Patience = 0.5;

    private int _afterPush = -1;
    private double _since = -1;

    public void Reset()
    {
        _afterPush = -1;
        _since = -1;
    }

    /// <summary>What was queued right after a push.</summary>
    public void Pushed(int queued) => _afterPush = queued;

    /// <summary>The queue now → whether it has waited, unplayed, longer than <see cref="Patience"/>.</summary>
    public bool Stalled(int queued, double now)
    {
        if (queued == 0 || _afterPush < 0 || queued < _afterPush)
        {
            _since = -1;                                           // played (or nothing to play)
            if (queued < _afterPush) _afterPush = queued;
            return false;
        }
        if (_since < 0) _since = now;
        if (now - _since < Patience) return false;
        Reset();
        return true;
    }
}
