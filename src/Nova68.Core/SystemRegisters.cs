namespace Nova68.Core;

/// <summary>
/// Systemregister på $FF00 0000: maskin-id, avbrottsstyrning, bildräknare och timern.
/// Se docs/registers.md.
/// </summary>
public sealed class SystemRegisters : IDevice
{
    public const uint Id = 0x00;          // L  R   'N68' + version
    public const uint IrqPending = 0x10;  // L  R/W1C  bit n = avbrottsnivå n väntar
    public const uint IrqEnable = 0x14;   // L  RW  bit n = avbrottsnivå n tillåten
    public const uint FrameCount = 0x18;  // L  R   bildrutor sedan reset
    public const uint TimerCtrl = 0x20;   // L  RW  bit 0 = går, bit 1 = ljudsynk
    public const uint TimerPeriod = 0x24; // L  RW  period i ljudsampel, 16.16
    public const uint TimerTicks = 0x28;  // L  R   tick sedan timern startade
    public const uint TimerTempo = 0x2C;  // L  RW  ProTracker-tempo, sätter perioden

    public const int TimerLevel = 5;

    public const uint MachineId = 0x4E36_3801; // "N68" + version 1

    private readonly byte[] _regs = new byte[0x30];
    private uint _pending;
    private uint _enable;

    /// <summary>Anropas när den högsta aktiva avbrottsnivån kan ha ändrats.</summary>
    public event Action<int>? IrqLevelChanged;

    /// <summary>Anropas med de bitar i IRQ_PENDING som programmet kvitterade.</summary>
    public event Action<uint>? IrqAcknowledged;

    public SystemTimer Timer { get; } = new();

    public uint Frame { get; set; }

    /// <summary>Högsta nivå som både väntar och är tillåten, 0 om ingen.</summary>
    public int ActiveLevel
    {
        get
        {
            var active = _pending & _enable & 0xFE;
            return active == 0 ? 0 : 31 - System.Numerics.BitOperations.LeadingZeroCount(active);
        }
    }

    public void Reset()
    {
        _pending = 0;
        _enable = 0;
        Frame = 0;
        Timer.Reset();
        IrqLevelChanged?.Invoke(0);
    }

    /// <summary>Hårdvaran begär ett avbrott på angiven nivå (1–7).</summary>
    public void Raise(int level)
    {
        _pending |= 1u << level;
        IrqLevelChanged?.Invoke(ActiveLevel);
    }

    public uint Read(uint offset, int size)
    {
        if (offset >= _regs.Length) return 0;
        BigEndianMemory.Write(_regs, (int)Id, MachineId, 4);
        BigEndianMemory.Write(_regs, (int)IrqPending, _pending, 4);
        BigEndianMemory.Write(_regs, (int)IrqEnable, _enable, 4);
        BigEndianMemory.Write(_regs, (int)FrameCount, Frame, 4);
        BigEndianMemory.Write(_regs, (int)TimerCtrl, Timer.Control, 4);
        BigEndianMemory.Write(_regs, (int)TimerPeriod, Timer.Period, 4);
        BigEndianMemory.Write(_regs, (int)TimerTicks, Timer.Ticks, 4);
        BigEndianMemory.Write(_regs, (int)TimerTempo, Timer.Tempo, 4);
        return BigEndianMemory.Read(_regs, (int)offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        if (offset >= _regs.Length) return;

        // Låt byte- och word-skrivningar träffa rätt del av långordet.
        var reg = offset & ~3u;
        var current = reg switch
        {
            IrqEnable => _enable,
            TimerCtrl => Timer.Control,
            TimerPeriod => Timer.Period,
            TimerTempo => Timer.Tempo,
            _ => 0u,
        };
        BigEndianMemory.Write(_regs, (int)reg, current, 4);
        BigEndianMemory.Write(_regs, (int)offset, value, size);
        var v = BigEndianMemory.Read(_regs, (int)reg, 4);

        switch (reg)
        {
            case IrqPending:
                var acked = _pending & v;
                _pending &= ~v; // skriv 1 för att kvittera
                if (acked != 0) IrqAcknowledged?.Invoke(acked);
                break;
            case IrqEnable: _enable = v & 0xFE; break;
            case TimerCtrl: Timer.Control = v; return;
            case TimerPeriod: Timer.Period = v; return;
            case TimerTempo: Timer.Tempo = v; return;
            default: return;
        }

        IrqLevelChanged?.Invoke(ActiveLevel);
    }
}
