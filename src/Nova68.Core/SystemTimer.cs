namespace Nova68.Core;

/// <summary>
/// The programmable timer (interrupt level 5). It counts in the audio sample clock,
/// so that music played from the timer interrupt stays exactly in time with the sound.
/// </summary>
/// <remarks>
/// The counter works like ChiptuneSynth's tick counter: for each sample it goes down
/// by 1, and when it reaches 0 or below there is a tick and the period is added.
/// The period can be a fraction, so tempos that do not divide the sample rate evenly
/// keep time without drifting. A new period applies from the next tick.
/// </remarks>
public sealed class SystemTimer
{
    public const uint CtrlRun = 1;   // bit 0: the timer runs. 0 → 1 restarts the counter
    public const uint CtrlSync = 2;  // bit 1: the sound waits at the tick's sample until the interrupt is acknowledged
    public const uint CtrlNow = 4;   // bit 2: on start the first tick comes at once

    private uint _ctrl;
    private uint _periodReg = 960 << 16;
    private double _period = 960;
    private double _left;
    private long _base; // the sample the counter has been counted up to
    private uint _tempo;

    /// <summary>The audio sample rate, for <see cref="Tempo"/>.</summary>
    public int SampleRate { get; set; } = Audio.DefaultSampleRate;

    /// <summary>The sample at which the timer was last started.</summary>
    public long StartSample { get; private set; }

    /// <summary>The current position in the sound, in samples since reset.</summary>
    public Func<long>? Clock { get; set; }

    /// <summary>Called when the timer is started, stopped or given a new period.</summary>
    public event Action? Changed;

    public bool Running => (_ctrl & CtrlRun) != 0;
    public bool Sync => (_ctrl & CtrlSync) != 0;
    public uint Ticks { get; private set; }

    public uint Control
    {
        get => _ctrl;
        set
        {
            var start = (value & CtrlRun) != 0 && !Running;
            _ctrl = value & (CtrlRun | CtrlSync);
            if (start)
            {
                // Like ChiptuneSynth's tick counter: 0 gives a tick on the first sample
                _left = (value & CtrlNow) != 0 ? 0 : _period;
                _base = Clock?.Invoke() ?? 0;
                StartSample = _base;
                Ticks = 0;
            }
            Changed?.Invoke();
        }
    }

    /// <summary>The period in samples, 16.16 fixed point. At least 1.</summary>
    public uint Period
    {
        get => _periodReg;
        set
        {
            _periodReg = value;
            _period = Math.Max(1.0, (int)value / 65536.0);
            _tempo = 0;
            Changed?.Invoke();
        }
    }

    /// <summary>
    /// ProTracker tempo (integer): the period becomes the sample rate / (tempo · 0.4), computed
    /// exactly as in ChiptuneSynth. 0 when the period was written directly.
    /// </summary>
    public uint Tempo
    {
        get => _tempo;
        set
        {
            if (value == 0) return;
            _tempo = value;
            _period = Math.Max(1.0, SampleRate / (value * 0.4));
            _periodReg = (uint)(int)Math.Min(Math.Round(_period * 65536.0), int.MaxValue);
            Changed?.Invoke();
        }
    }

    /// <summary>The sample of the next tick, or <see cref="long.MaxValue"/> if the timer is stopped.</summary>
    public long NextTick => Running ? _base + Math.Max(0, (long)Math.Ceiling(_left) - 1) : long.MaxValue;

    /// <summary>Counts up to the tick on sample <paramref name="sample"/> and adds the period.</summary>
    public void Fire(long sample)
    {
        _left -= sample - _base + 1;
        _left += _period;
        _base = sample + 1;
        Ticks++;
    }

    public void Reset()
    {
        _ctrl = 0;
        _periodReg = 960 << 16;
        _period = 960;
        _left = 0;
        _base = 0;
        _tempo = 0;
        StartSample = 0;
        Ticks = 0;
    }
}
