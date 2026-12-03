using System.Buffers.Binary;

namespace Nova68.Core;

/// <summary>
/// Hela Nova 68-maskinen: buss, CPU, systemregister, video, ljud och fil-gränssnittet.
/// </summary>
/// <remarks>
/// ROM-huvudet: de två första långorden i ROM är start-SSP och start-PC,
/// som vektor 0 och 1 på en vanlig 68k. Emulatorn läser dem vid reset, och
/// ROM:en ansvarar för att sätta upp vektortabellen i RAM (VBR = 0).
/// </remarks>
public sealed class Machine : IDisposable
{
    public const int VblankLevel = 6;
    public const int TimerLevel = SystemRegisters.TimerLevel;

    private bool _inExecute;
    private int _frameCycles; // cykler körda i bildrutan före pågående Execute
    private int _carry;       // cykler som förra bildrutan körde in i den här
    private long _sampleBase; // ljudsampel före aktuell bildruta

    public Bus Bus { get; } = new();
    public Cpu Cpu { get; }
    public SystemRegisters System { get; } = new();
    public Video Video { get; } = new();
    public HostInterface Host { get; }
    public Audio Audio { get; }

    /// <summary>Senast ritade bild, ARGB8888, radlängd = <see cref="Video.ScreenWidth"/>.</summary>
    public uint[] Screen { get; } = new uint[Video.MaxWidth * Video.MaxHeight];

    public long Frame => System.Frame;

    /// <param name="audioRate">Ljudets samplingsfrekvens. 48 kHz; 44,1 kHz används för att jämföra med AMOS Like Basic.</param>
    public Machine(int audioRate = Audio.DefaultSampleRate)
    {
        Cpu = new Cpu(Bus);
        Host = new HostInterface(Bus.Ram);
        Audio = new Audio(Bus.Ram, audioRate) { Clock = CurrentSample };
        Bus.Attach(MemoryMap.SystemRegs, System);
        Bus.Attach(MemoryMap.VideoRegs, Video);
        Bus.Attach(MemoryMap.AudioRegs, Audio);
        Bus.Attach(MemoryMap.HostRegs, Host);
        System.IrqLevelChanged += OnIrqLevelChanged;
        System.Timer.Clock = () => _sampleBase + CurrentSample();
        System.Timer.SampleRate = audioRate;
        System.Timer.Changed += () => { if (_inExecute) Cpu.EndTimeslice(); };
        System.IrqAcknowledged += acked => { if ((acked & (1u << TimerLevel)) != 0) Audio.Release(); };
    }

    public void LoadRom(ReadOnlySpan<byte> image) => Bus.LoadRom(image);

    public void Reset()
    {
        _sampleBase = 0;
        _frameCycles = 0;
        _carry = 0;
        System.Reset();
        Video.Reset();
        Host.Reset();
        Audio.Reset();
        var ssp = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(0));
        var pc = BinaryPrimitives.ReadUInt32BigEndian(Bus.Rom.AsSpan(4));
        Cpu.Reset(ssp, pc);
    }

    /// <summary>
    /// Kör en bildruta: hela cykelbudgeten med timerns tick på rätt cykel, sedan
    /// ritas bilden, resten av bildrutans ljud renderas (<see cref="Audio.FrameSamples"/>)
    /// och vblank-avbrottet (nivå 6) begärs inför nästa bildruta.
    /// </summary>
    public void RunFrame()
    {
        const int cpf = Timing.CyclesPerFrame;
        var spf = Audio.SamplesPerFrame;
        _frameCycles = _carry;
        // En bildruta slutar inte medan ljudet väntar på en ljudsynkad timerrutin:
        // CPU:n kör vidare tills den kvitterar, och nästa bildruta får de cyklerna färre.
        while (_frameCycles < cpf || (Audio.Held && _frameCycles < cpf + cpf / 2))
        {
            // Kör fram till nästa tick, eller till bildrutans slut
            var limit = _frameCycles < cpf ? cpf : _frameCycles + 1000;
            var tick = System.Timer.NextTick - _sampleBase;
            if (tick < spf)
            {
                var tickCycle = (int)((Math.Max(0, tick) * cpf + spf - 1) / spf);
                if (tickCycle <= _frameCycles)
                {
                    FireTimer(System.Timer.NextTick, (int)Math.Max(0, tick));
                    continue;
                }
                limit = tickCycle;
            }

            _inExecute = true;
            var used = Cpu.Execute(limit - _frameCycles);
            _inExecute = false;
            if (used <= 0) break; // säkerhetsspärr, ska inte hända
            _frameCycles += used;
        }

        _carry = Math.Max(0, _frameCycles - cpf);

        Video.Render(Bus.Ram, Screen);
        Audio.EndFrame();
        _sampleBase += spf;
        _frameCycles = 0; // mellan bildrutor står ljudet på nästa bildrutas början
        System.Frame++;
        System.Raise(VblankLevel);
    }

    private void FireTimer(long sample, int inFrame)
    {
        System.Timer.Fire(sample);
        if (System.Timer.Sync)
            Audio.Hold(inFrame);
        System.Raise(TimerLevel);
    }

    /// <summary>Var i bildrutans ljud CPU:n är just nu, i sampel.</summary>
    private int CurrentSample()
    {
        long cycles = _frameCycles + (_inExecute ? Cpu.CyclesRun : 0);
        return (int)(Math.Min(cycles, Timing.CyclesPerFrame) * Audio.SamplesPerFrame / Timing.CyclesPerFrame);
    }

    private void OnIrqLevelChanged(int level)
    {
        Cpu.SetIrq(level);
        // Musashi tittar bara efter avbrott när Execute startar, så avbryt
        // pågående körning; RunFrame fortsätter med resten av budgeten.
        if (_inExecute && level > 0)
            Cpu.EndTimeslice();
    }

    public void Dispose()
    {
        Host.Dispose();
        Cpu.Dispose();
    }
}
