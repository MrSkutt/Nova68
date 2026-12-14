namespace Nova68.Music;

/// <summary>
/// The SID's envelope as the chip makes it (as reSID has it): a 15-bit rate counter that steps the
/// envelope when it reaches its rate's period, an exponential counter that makes decay and release
/// slower as the level falls, and the chip's delay bug: a period set below where the counter is makes
/// it count on to its wrap first, up to 33 ms before the next step, so a note can start late, or not at
/// all, and a gate cleared before the attack's first step lets the release wrap the level round from 0
/// to 255 (a full note, let go at once: some players make drums so). Clocked in the C64's cycles; it says
/// when a note's level first rose after its gate was set (the note heard from there; or wrapped round
/// in the release) and first fell after it was cleared. Steady stretches go in one step.
/// </summary>
public sealed class SidEnvelope
{
    private static readonly int[] Periods = [9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251];

    private enum State { Attack, DecaySustain, Release }

    private int _ad, _sr;
    private bool _gate, _rose, _fell;
    private int _rateCounter, _ratePeriod = Periods[0], _expCounter, _expPeriod = 1;
    private bool _holdZero = true;
    private State _state = State.Release;
    private long _time;

    /// <summary>Its level, 0–255.</summary>
    public int Level { get; private set; }

    /// <summary>When its level first rose since the gate was set, and first fell since it was cleared (−1: not since last taken).</summary>
    public long RoseAt { get; private set; } = -1;

    /// <inheritdoc cref="RoseAt"/>
    public long FellAt { get; private set; } = -1;

    /// <summary>
    /// Whether its decay or release waits for the rate counter to wrap round (its period was set below the
    /// counter): the level held where it is until then.
    /// </summary>
    public bool Held => _state != State.Attack && !_holdZero && _rateCounter >= _ratePeriod;

    /// <summary>Whether the level rose in the release (wrapped round from 0): a note let go as it starts.</summary>
    public bool RoseLetGo { get; private set; }

    /// <summary>The events taken: −1 both.</summary>
    public void Take()
    {
        RoseAt = FellAt = -1;
        RoseLetGo = false;
    }

    private int Sustain => (_sr >> 4) * 0x11;

    /// <summary>Register <paramref name="reg"/> of the voice's seven (4 control, 5 attack and decay, 6 sustain and release) written at cycle <paramref name="time"/>.</summary>
    public void Write(int reg, byte value, long time)
    {
        ClockTo(time);
        switch (reg)
        {
            case 4:
                var gate = (value & 1) != 0;
                if (!_gate && gate)
                {
                    _state = State.Attack;
                    _ratePeriod = Periods[_ad >> 4];
                    _holdZero = false;
                    _rose = false;
                }
                else if (_gate && !gate)
                {
                    _state = State.Release;
                    _ratePeriod = Periods[_sr & 15];
                    _fell = false;
                    if (Level == 0 && FellAt < 0) FellAt = time;          // (silent already: let go at once)
                }
                _gate = gate;
                break;
            case 5:
                _ad = value;
                if (_state == State.Attack) _ratePeriod = Periods[value >> 4];
                else if (_state == State.DecaySustain) _ratePeriod = Periods[value & 15];
                break;
            case 6:
                _sr = value;
                if (_state == State.Release) _ratePeriod = Periods[value & 15];
                break;
        }
    }

    /// <summary>On to cycle <paramref name="time"/>.</summary>
    public void ClockTo(long time)
    {
        while (_time < time)
        {
            var left = time - _time;
            // cycles to the rate counter's next match: up to the period, or on to its wrap (0x8000 becomes 1) and then up to it
            long next = _rateCounter < _ratePeriod ? _ratePeriod - _rateCounter : 0x8000 - _rateCounter + _ratePeriod - 1;
            var steady = _state != State.Attack && (_holdZero || _state == State.DecaySustain && Level == Sustain);
            if (steady && left > next)
            {
                // nothing changes but the counters: as many matches as fit, at once
                var matches = 1 + (left - next) / _ratePeriod;
                _rateCounter = (int)((left - next) % _ratePeriod);
                _expCounter = (int)((_expCounter + matches) % _expPeriod);
                _time = time;
                return;
            }
            if (left < next)
            {
                _rateCounter = _rateCounter < _ratePeriod ? _rateCounter + (int)left
                    : _rateCounter + left >= 0x8000 ? (int)(_rateCounter + left - 0x7FFF) : _rateCounter + (int)left;
                _time = time;
                return;
            }
            _time += next;
            _rateCounter = 0;
            Step();
        }
    }

    private void Step()
    {
        if (_state != State.Attack && ++_expCounter != _expPeriod) return;
        _expCounter = 0;
        if (_holdZero) return;
        switch (_state)
        {
            case State.Attack:
                Level = (Level + 1) & 0xFF;
                if (!_rose)
                {
                    _rose = true;
                    if (RoseAt < 0) RoseAt = _time;
                }
                if (Level == 0xFF)
                {
                    _state = State.DecaySustain;
                    _ratePeriod = Periods[_ad & 15];
                }
                break;
            case State.DecaySustain:
                if (Level != Sustain) Level--;
                break;
            case State.Release:
                if (Level == 0 && RoseAt < 0)
                {
                    RoseAt = _time;                                   // (round from 0 to 255: heard, let go)
                    RoseLetGo = true;
                }
                Level = (Level - 1) & 0xFF;
                if (!_fell)
                {
                    _fell = true;
                    if (FellAt < 0) FellAt = _time;
                }
                break;
        }
        switch (Level)
        {
            case 0xFF: _expPeriod = 1; break;
            case 0x5D: _expPeriod = 2; break;
            case 0x36: _expPeriod = 4; break;
            case 0x1A: _expPeriod = 8; break;
            case 0x0E: _expPeriod = 16; break;
            case 0x06: _expPeriod = 30; break;
            case 0x00: _expPeriod = 1; _holdZero = true; break;
        }
    }
}
