namespace Nova68.Core;

/// <summary>
/// The sound chip's mixer: the machine's own faders, after everything a program sets. Each source
/// is a strip, its fader, mute and solo, and a meter of what comes through it (after the fader);
/// the master's fader and mute after them all, with a meter for each side. Programs set their
/// voices' and the chips' volumes as before; the mixer is for the one listening (NovaOS's mixer),
/// and a reset leaves it as it is, as a real mixer's knobs stay where they were.
/// </summary>
public sealed partial class Audio
{
    // Offsets from GlobalBase
    public const uint GMixMaster = 0x100;       // percent (16.16), 100 at first: all of it
    public const uint GMixMasterFlags = 0x104;  // integer: bit 0 muted
    public const uint GMixLevelL = 0x108;       // R: the loudest since the last read, percent of full scale (16.16)
    public const uint GMixLevelR = 0x10C;
    public const uint GMixStrip = 0x200;        // + strip × MixStripSize:
    public const uint MixGain = 0x0;            //   percent (16.16), 100 at first
    public const uint MixFlags = 0x4;           //   integer: bit 0 muted, bit 1 solo
    public const uint MixLevel = 0x8;           //   R: the loudest since the last read, percent (16.16)
    public const uint MixStripSize = 0x10;

    public const uint MixMuted = 1, MixSolo = 2;

    /// <summary>The strips: the 32 voices, the YM's A, B and C, the stream, the reverb's and the delay's returns.</summary>
    public const int MixYm = 32, MixStream = 35, MixReverb = 36, MixDelay = 37, MixStrips = 38;

    private readonly uint[] _mixGainReg = new uint[MixStrips];
    private readonly uint[] _mixFlags = new uint[MixStrips];
    private readonly double[] _mixGain = new double[MixStrips];    // as heard: muted, or not solo while others are, 0
    private readonly double[] _mixPeak = new double[MixStrips];
    private uint _mixMasterReg = Percent100, _mixMasterFlags;
    private double _mixMaster = 1, _mixPeakL, _mixPeakR;

    private void InitMixer()
    {
        Array.Fill(_mixGainReg, Percent100);
        UpdateMix();
    }

    /// <summary>Strip <paramref name="strip"/>'s fader as heard now (0 muted).</summary>
    private double Mix(int strip) => _mixGain[strip];

    /// <summary>Strip <paramref name="strip"/> let <paramref name="level"/> through (after its fader): its meter.</summary>
    private void Meter(int strip, double level)
    {
        level = Math.Abs(level);
        if (level > _mixPeak[strip]) _mixPeak[strip] = level;
    }

    private void UpdateMix()
    {
        var solo = _mixFlags.Any(f => (f & MixSolo) != 0);
        for (var i = 0; i < MixStrips; i++)
        {
            var heard = (_mixFlags[i] & MixMuted) == 0 && (!solo || (_mixFlags[i] & MixSolo) != 0);
            _mixGain[i] = heard ? Math.Clamp(FromFixed(_mixGainReg[i]) / 100.0, 0, 2) : 0;
        }
        _mixMaster = (_mixMasterFlags & MixMuted) != 0 ? 0 : Math.Clamp(FromFixed(_mixMasterReg) / 100.0, 0, 2);
        _ym.ChannelGain[0] = _mixGain[MixYm];
        _ym.ChannelGain[1] = _mixGain[MixYm + 1];
        _ym.ChannelGain[2] = _mixGain[MixYm + 2];
    }

    private static bool IsMixer(uint reg) => reg >= GMixMaster && reg < GMixStrip + MixStrips * MixStripSize;

    private uint ReadMixer(uint reg)
    {
        switch (reg)
        {
            case GMixMaster: return _mixMasterReg;
            case GMixMasterFlags: return _mixMasterFlags;
            case GMixLevelL: return TakeLevel(ref _mixPeakL);
            case GMixLevelR: return TakeLevel(ref _mixPeakR);
        }
        if (reg < GMixStrip) return 0;
        var strip = (int)((reg - GMixStrip) / MixStripSize);
        return ((reg - GMixStrip) % MixStripSize) switch
        {
            MixGain => _mixGainReg[strip],
            MixFlags => _mixFlags[strip],
            MixLevel => TakeLevel(ref _mixPeak[strip]),
            _ => 0,
        };
    }

    private static uint TakeLevel(ref double peak)
    {
        var level = ToFixed(Math.Min(peak, 300) * 100);
        peak = 0;
        return level;
    }

    private void WriteMixer(uint reg, uint offset, uint value, int size)
    {
        switch (reg)
        {
            case GMixMaster: _mixMasterReg = Merge(_mixMasterReg, offset, value, size); break;
            case GMixMasterFlags: _mixMasterFlags = Merge(_mixMasterFlags, offset, value, size) & MixMuted; break;
            default:
                if (reg < GMixStrip) return;
                var strip = (int)((reg - GMixStrip) / MixStripSize);
                switch ((reg - GMixStrip) % MixStripSize)
                {
                    case MixGain: _mixGainReg[strip] = Merge(_mixGainReg[strip], offset, value, size); break;
                    case MixFlags: _mixFlags[strip] = Merge(_mixFlags[strip], offset, value, size) & (MixMuted | MixSolo); break;
                    default: return;
                }
                break;
        }
        UpdateMix();
    }
}
