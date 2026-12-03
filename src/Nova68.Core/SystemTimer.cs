namespace Nova68.Core;

/// <summary>
/// Den programmerbara timern (avbrottsnivå 5). Den räknar i ljudets sampelklocka,
/// så att musik som spelas från timeravbrottet ligger exakt i takt med ljudet.
/// </summary>
/// <remarks>
/// Räknaren fungerar som tick-räknaren i ChiptuneSynth: för varje sampel minskar den
/// med 1, och när den når 0 eller under blir det ett tick och perioden läggs till.
/// Perioden kan vara ett bråktal, så tempon som inte delar samplingsfrekvensen jämnt
/// håller takten utan att glida. En ny period gäller från nästa tick.
/// </remarks>
public sealed class SystemTimer
{
    public const uint CtrlRun = 1;   // bit 0: timern går. 0 → 1 startar om räknaren
    public const uint CtrlSync = 2;  // bit 1: ljudet väntar på tickens sampel tills avbrottet kvitteras

    private uint _ctrl;
    private uint _periodReg = 960 << 16;
    private double _period = 960;
    private double _left;
    private long _base; // sampel som räknaren har räknats fram till

    /// <summary>Aktuell position i ljudet, i sampel sedan reset.</summary>
    public Func<long>? Clock { get; set; }

    /// <summary>Anropas när timern startas, stoppas eller får ny period.</summary>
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
                _left = _period;
                _base = Clock?.Invoke() ?? 0;
                Ticks = 0;
            }
            Changed?.Invoke();
        }
    }

    /// <summary>Perioden i sampel, 16.16 fixtal. Minst 1.</summary>
    public uint Period
    {
        get => _periodReg;
        set
        {
            _periodReg = value;
            _period = Math.Max(1.0, (int)value / 65536.0);
            Changed?.Invoke();
        }
    }

    /// <summary>Sampel där nästa tick kommer, eller <see cref="long.MaxValue"/> om timern står.</summary>
    public long NextTick => Running ? _base + (long)Math.Ceiling(_left) - 1 : long.MaxValue;

    /// <summary>Räknar fram till ticket på sampel <paramref name="sample"/> och lägger till perioden.</summary>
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
        Ticks = 0;
    }
}
