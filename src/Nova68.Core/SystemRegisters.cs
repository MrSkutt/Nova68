namespace Nova68.Core;

/// <summary>
/// System registers at $FF00 0000: machine id, interrupt control, frame counter and the timer.
/// See docs/manual/26-system.md.
/// </summary>
public sealed class SystemRegisters : IDevice
{
    public const uint Id = 0x00;          // L  R   'N68' + version
    public const uint IrqPending = 0x10;  // L  R/W1C  bit n = interrupt level n pending
    public const uint IrqEnable = 0x14;   // L  RW  bit n = interrupt level n enabled
    public const uint FrameCount = 0x18;  // L  R   frames since reset
    public const uint TimerCtrl = 0x20;   // L  RW  bit 0 = running, bit 1 = audio sync
    public const uint TimerPeriod = 0x24; // L  RW  period in audio samples, 16.16
    public const uint TimerTicks = 0x28;  // L  R   ticks since the timer started
    public const uint TimerTempo = 0x2C;  // L  RW  ProTracker tempo, sets the period
    public const uint ResetKind = 0x30;   // L  R   how the machine last started: 0 switched on (or a hard reset), 1 a reset
    public const uint IdleCount = 0x34;   // L  R   the CPU's cycles waiting in STOP since reset (wrapping)

    public const int TimerLevel = 5;

    public const uint MachineId = 0x4E36_3801; // "N68" + version 1

    private readonly byte[] _regs = new byte[0x38];
    private uint _pending;
    private uint _enable;

    /// <summary>Called when the highest active interrupt level may have changed.</summary>
    public event Action<int>? IrqLevelChanged;

    /// <summary>Called with the bits in IRQ_PENDING that the program acknowledged.</summary>
    public event Action<uint>? IrqAcknowledged;

    public SystemTimer Timer { get; } = new();

    public uint Frame { get; set; }

    /// <summary>The CPU's cycles spent waiting in STOP since reset (<see cref="IdleCount"/>).</summary>
    public uint Idle { get; set; }

    /// <summary>How the machine last started (<see cref="ResetKind"/>): 0 switched on or a hard reset, 1 a reset, the memory kept.</summary>
    public uint LastReset { get; set; }

    /// <summary>The highest level that is both pending and enabled, 0 if none.</summary>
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
        Idle = 0;
        Timer.Reset();
        IrqLevelChanged?.Invoke(0);
    }

    /// <summary>The hardware raises an interrupt on the given level (1–7).</summary>
    public void Raise(int level)
    {
        _pending |= 1u << level;
        IrqLevelChanged?.Invoke(ActiveLevel);
    }

    public uint Read(uint offset, int size)
    {
        if (offset + size > _regs.Length) return 0;
        BigEndianMemory.Write(_regs, (int)Id, MachineId, 4);
        BigEndianMemory.Write(_regs, (int)IrqPending, _pending, 4);
        BigEndianMemory.Write(_regs, (int)IrqEnable, _enable, 4);
        BigEndianMemory.Write(_regs, (int)FrameCount, Frame, 4);
        BigEndianMemory.Write(_regs, (int)TimerCtrl, Timer.Control, 4);
        BigEndianMemory.Write(_regs, (int)TimerPeriod, Timer.Period, 4);
        BigEndianMemory.Write(_regs, (int)TimerTicks, Timer.Ticks, 4);
        BigEndianMemory.Write(_regs, (int)TimerTempo, Timer.Tempo, 4);
        BigEndianMemory.Write(_regs, (int)ResetKind, LastReset, 4);
        BigEndianMemory.Write(_regs, (int)IdleCount, Idle, 4);
        return BigEndianMemory.Read(_regs, (int)offset, size);
    }

    public void Write(uint offset, uint value, int size)
    {
        if (offset + size > _regs.Length) return;

        // Let byte and word writes hit the right part of the long.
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
                _pending &= ~v; // write 1 to acknowledge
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
