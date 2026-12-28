using System.Buffers.Binary;
using System.Diagnostics;
using Nova68.Assembler;
using Nova68.Core;
using Nova68.Host;
using Song = Nova68.Music.TrackerSong;
using Cell = Nova68.Music.TrackerCell;

namespace Nova68.Editor.Music;

/// <summary>
/// The tracker's sound: a Nova 68 of its own inside the editor, without a picture, whose ROM plays
/// the song with its 68k player through the sound chip. What is heard is what a program plays.
/// </summary>
/// <remarks>
/// A small program in the machine waits for commands (play the song at $200000, stop) and writes
/// where the song is, every frame. To play from a place in the song, the engine converts a song
/// that starts there; when it ends, the whole song (or the pattern) goes on from its start, round.
/// Changes while it plays are written into the song in memory, where the player reads them: a
/// cell is 8 bytes and an instrument 256 wherever they are, so the song keeps its layout. A note
/// tried out while nothing plays is a little song of its own, so that it sounds exactly as in the
/// song; while the song plays, it goes to a free voice. The machine runs a frame at a time on a
/// thread of its own, as fast as the sound card plays it.
/// </remarks>
public sealed class TrackerEngine : IDisposable
{
    private const uint SongAt = 0x0020_0000;
    private const uint CommandAt = 0x0010_0400, LoopAt = 0x0010_0404, ResultAt = 0x0010_0408, PositionAt = 0x0010_040C;
    private const uint CmdPlay = 1, CmdStop = 2;

    // The ROM player's own (rom/music.s): the row it reads at its next tick (m_row), and the flag that has the voices
    // given their instruments' registers again at it (m_refresh), effects for channels to apply at it (m_fxnow,
    // m_fxnew); the timer that ticks it (SYS_TIMER_CTRL)
    private const uint NextRowAt = 0x1012, RefreshAt = 0x1050, EffectNowAt = 0x1051, EffectsNewAt = 0x1060;
    // … and, for a scope, whether it plays (m_playing), its channels (m_channels), tempo (m_tempo), and in each channel
    // (MUS_CH, CH_SIZE) the ticks since its note (CH_NOTETICKS) and its instrument (CH_INSTNUM)
    private const uint PlayingAt = 0x1004, ChannelCountAt = 0x100E, TempoAt = 0x1018;
    private const uint ChannelsAt = 0x1100, ChannelSize = 128, NoteTicksIn = 68, InstrumentIn = 88;
    private const uint TimerCtrlAt = 0xFF00_0000 + SystemRegisters.TimerCtrl;

    private static TrackerEngine? _shared;

    /// <summary>The engine the tracker uses: one for the editor (the CPU can only be in one machine at a time).</summary>
    public static TrackerEngine Shared => _shared ??= new TrackerEngine(realtime: true);

    private readonly Machine _machine;
    private readonly AudioOutput? _output;
    private readonly Thread? _thread;
    private readonly object _gate = new();
    private readonly Queue<Action> _actions = new();
    private volatile bool _quit;

    // What plays: the request it was made from, and how its positions map back onto the song
    private Request? _request;
    private bool _started, _stopping;
    private int _where = -1;
    private readonly bool[] _muted = new bool[Song.MaxChannels];
    private readonly double[] _levels = new double[Audio.Voices];
    private int _previewVoice = -1;
    private bool _previewSong;
    private long _frame;

    // A song to play: with the metronome's channel after its own when Clicks (it clicks if On), a bar of it first if CountIn
    private sealed record Request(TrackerSong Song, string? Path, int Position, int Row, bool PatternOnly, bool Loop,
        Metronome? Clicks = null, bool CountIn = false);

    private Metronome _metronome = new(Metronome.Sounds[0], false);

    /// <summary>What went wrong last (a song that cannot be played, a missing sample), or null.</summary>
    public string? Message { get; private set; }

    /// <summary>Whether a sound card was found.</summary>
    public bool HasSound => _output?.Working == true;

    public TrackerEngine(bool realtime)
    {
        _machine = new Machine();
        _machine.LoadRom(SystemRom.Load());
        _machine.Reset();
        for (var i = 0; i < 3; i++) _machine.RunFrame();
        var program = M68kAssembler.AssembleText(Player, "player.s", new AssemblerOptions { Format = OutputFormat.Raw });
        if (!program.Success) throw new InvalidOperationException(string.Join("\n", program.Errors));
        program.Output.CopyTo(_machine.Bus.Ram, 0x0010_0000);
        _machine.Bus.Write32(PositionAt, uint.MaxValue);
        _machine.Cpu[CpuRegister.PC] = 0x0010_0000;
        if (!realtime) return;
        _output = new AudioOutput(_machine.Audio.SampleRate, _machine.Audio.SamplesPerFrame);
        _thread = new Thread(Run) { IsBackground = true, Name = "Tracker sound", Priority = ThreadPriority.AboveNormal };
        _thread.Start();
    }

    // The machine's program: waits a frame, carries out a command, writes where the song is
    private const string Player = """
                org     $100000
        start:  clr.w   $FF010002                       ; VID_CTRL: no picture to draw
        frame:  moveq   #6,d0                           ; WaitVbl
                trap    #1
                move.l  $100400,d0                      ; a command?
                beq.s   where
                clr.l   $100400
                cmp.l   #1,d0
                bne.s   stop
                lea     $200000,a0                      ; play the song there
                move.l  $100404,d1                      ; round at its end?
                moveq   #18,d0                          ; MusicPlay
                trap    #1
                move.l  d0,$100408
                bra.s   where
        stop:   moveq   #19,d0                          ; MusicStop
                trap    #1
        where:  moveq   #20,d0                          ; MusicPos
                trap    #1
                move.l  d0,$10040C
                bra.s   frame
        """;

    // ── Running ──────────────────────────────────────────────────────

    private void Run()
    {
        var clock = Stopwatch.StartNew();
        var frames = 0L;
        while (!_quit)
        {
            Step();
            frames++;
            if (_output?.Working == true)
            {
                _output.Push(_machine.Audio.FrameSamples);
                // The next frame made once a frame is left, and what the sound card takes at a time (5 ms on a Mac):
                // the sound card sets the pace, and a note played is heard a frame or two after (a frame takes 2–3 ms)
                var least = _machine.Audio.SamplesPerFrame + _output.DeviceFrames;
                while (!_quit && _output.Queued > least) Thread.Sleep(1);
            }
            else
            {
                var due = frames * 1000 / 60 - clock.ElapsedMilliseconds;
                if (due > 0) Thread.Sleep((int)due);
            }
        }
    }

    /// <summary>One frame: the commands waiting, the frame itself, and what it shows.</summary>
    public void Step()
    {
        lock (_gate)
        {
            while (_actions.Count > 0) _actions.Dequeue()();
            _machine.RunFrame();
            _frame++;
            for (var v = 0; v < Audio.Voices; v++) _levels[v] = Math.Max(_machine.Audio.TakePeak(v), _levels[v] * 0.85);
            Follow();
            LetGoPreview();
            TidyLive();
            ArpClock();
        }
    }

    private void Do(Action action)
    {
        lock (_gate) _actions.Enqueue(action);
    }

    // Where the song is now; at the end of a song started part way, the whole of it from its start
    private void Follow()
    {
        var pos = _machine.Bus.Read32(PositionAt);
        var playing = pos != uint.MaxValue && _machine.Bus.Read32(CommandAt) == 0;
        if (playing)
        {
            _started = true;
            _where = (int)pos;
            return;
        }
        if (!_started || _request is not { } r) return;
        _started = false;
        _where = -1;
        if (_stopping || _previewSong)
        {
            _request = null;
            _stopping = _previewSong = false;
            return;
        }
        // The part from the middle has ended (or the count-in and the song): on from the start, round and round
        Start(r with { Position = r.PatternOnly ? r.Position : 0, Row = 0, Loop = true, CountIn = false });
    }

    // ── Playing ──────────────────────────────────────────────────────

    /// <summary>Plays the song from a place: the whole song round and round, or one place in the order list; first a bar
    /// of the metronome alone if <paramref name="countIn"/>.</summary>
    public void Play(TrackerSong song, string? path, int position, int row, bool patternOnly, bool countIn = false)
    {
        Metronome metronome;
        lock (_gate)
        {
            _playsAsked++;
            _countInAsked = countIn;
            metronome = _metronome;
        }
        var r = new Request(song, path, Math.Clamp(position, 0, song.Order.Count - 1), Math.Max(0, row), patternOnly,
            Loop: !countIn && row == 0 && (patternOnly || position == 0), metronome, countIn);
        Do(() =>
        {
            _playsAsked--;
            _previewSong = false;
            Start(r);
        });
    }

    private int _playsAsked;            // plays asked for and not started yet (at the next frame): the song plays already
    private bool _countInAsked;

    /// <summary>The metronome: its sound, and whether it clicks while the song plays (heard at once if it does).</summary>
    public void SetMetronome(Metronome metronome)
    {
        lock (_gate) _metronome = metronome;
        Do(() =>
        {
            if (_request is { Clicks: not null } r && !_previewSong && r.Clicks != metronome) Apply(r with { Clicks = metronome });
        });
    }

    /// <summary>An effect applied now to a channel of the song playing, as if read in a cell of its own at the next tick
    /// (Gxx, Hxx, Ixx: a knob turned while the tracker records, heard at once where the pattern has it from earlier).</summary>
    public void EffectNow(int channel, char effect, int param)
    {
        if (channel is < 0 or >= Song.MaxChannels || effect == '\0') return;
        Do(() =>
        {
            if (_request is null || _previewSong || _machine.Bus.Read8(PlayingAt) == 0) return;
            _machine.Bus.Write16(EffectsNewAt + (uint)channel * 2, (ushort)((byte)effect << 8 | (param & 0xFF)));
            _machine.Bus.Write8(EffectNowAt, 1);
        });
    }

    /// <summary>Whether the count-in plays: a bar of the metronome before the song (its last row not: from then on
    /// <see cref="Where"/> says the place it starts from, where a key struck a little early goes).</summary>
    public bool CountingIn
    {
        get
        {
            lock (_gate)
            {
                if (_playsAsked > 0) return _countInAsked;
                return _request is { CountIn: true } && !_previewSong
                       && (_where < 0 || (_where >> 16 == 0 && (_where & 0xFFFF) < Metronome.BarRows - 1));
            }
        }
    }

    private void Start(Request r)
    {
        byte[] bytes;
        try
        {
            bytes = Build(r);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
        {
            Message = e.Message;
            return;
        }
        Silence();
        _request = r;
        bytes.CopyTo(_machine.Bus.Ram, SongAt);
        _songLength = bytes.Length;
        _machine.Bus.Write32(LoopAt, r.Loop ? 1u : 0u);
        _machine.Bus.Write32(CommandAt, CmdPlay);
        _machine.Bus.Write32(PositionAt, uint.MaxValue);
        _started = _stopping = false;
        _letGo = LetGo.Held;
        _where = -1;
    }

    /// <summary>The song changed while it plays: written into the one in memory, or played again from where it is.</summary>
    public void Update(TrackerSong song)
    {
        Do(() =>
        {
            RekeyVoices(song);
            if (_request is not { } r) return;
            if (_previewSong)
            {
                if (LivePlaying) LiveInstruments(song);
                else PreviewInstrument(song, r);
                return;
            }
            Apply(r with { Song = song });
        });
    }

    // The song playing as it is now: written into the one in memory, or played again from where it is
    private void Apply(Request now)
    {
        byte[] bytes;
        try
        {
            bytes = Build(now);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
        {
            Message = e.Message;
            return;
        }
        _request = now;
        if (SameLayout(bytes))
            Rewrite(bytes);
        else if (Where() is var (position, row) && position >= 0)
            Start(now with { Position = position, Row = row, Loop = false, CountIn = false });
    }

    // The same size and header (counts and offsets) as the song in memory: only cells and instruments differ
    private bool SameLayout(byte[] bytes)
    {
        if (bytes.Length != _songLength) return false;
        var ram = _machine.Bus.Ram;
        for (var i = 0; i < 0x40; i++)
            if (ram[SongAt + i] != bytes[i]) return false;
        return true;
    }

    private int _songLength;

    // The song in memory written anew, of the same layout: if an instrument changed, the notes that sound with it go on
    // with it as it is now (a knob turned is heard on a note held), as the player gives the voices theirs again
    private void Rewrite(byte[] bytes)
    {
        var insts = (int)BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(0x1C));
        var size = BinaryPrimitives.ReadUInt16BigEndian(bytes.AsSpan(0x10)) * 256;
        var changed = insts + size <= bytes.Length
                      && !bytes.AsSpan(insts, size).SequenceEqual(_machine.Bus.Ram.AsSpan((int)SongAt + insts, size));
        bytes.CopyTo(_machine.Bus.Ram, SongAt);
        if (changed) _machine.Bus.Write8(RefreshAt, 1);
    }

    public void Stop()
    {
        Do(() =>
        {
            if (_request is null) return;
            _stopping = true;
            _machine.Bus.Write32(CommandAt, CmdStop);
            _output?.Clear();
        });
    }

    /// <summary>Everything quiet at once: the song stopped and every voice silenced.</summary>
    public void Panic()
    {
        Do(() =>
        {
            if (_request is not null) _stopping = true;
            _machine.Bus.Write32(CommandAt, CmdStop);
            Silence();
        });
    }

    private void Silence()
    {
        for (var v = 0; v < Audio.Voices; v++) _machine.Audio.Write((uint)v * Audio.VoiceStride + Audio.VCmd, 3, 4);
        _previewVoice = -1;
        _voiceOf.Clear();
        _voiceSince.Clear();
        _keyed.Clear();
    }

    /// <summary>Whether the song plays, or is to from the next frame (asked to play).</summary>
    public bool IsPlaying
    {
        get
        {
            lock (_gate) return _playsAsked > 0 || (_request is not null && !_previewSong);
        }
    }

    /// <summary>Where in the song it plays: the place in the order list and the row, or (−1, −1).</summary>
    public (int Position, int Row) Where()
    {
        lock (_gate)
        {
            if (_request is not { } r || _previewSong || _where < 0) return (-1, -1);
            int position = _where >> 16, row = _where & 0xFFFF;
            if (r.CountIn)
            {
                if (position == 0) return row < Metronome.BarRows - 1 ? (-1, -1) : (r.Position, r.Row);
                position--;
            }
            if (r.PatternOnly) return (r.Position, position == 0 ? row + r.Row : row);
            return (position + r.Position, position == 0 ? row + r.Row : row);
        }
    }

    /// <summary>A channel kept quiet: its notes left out of what plays.</summary>
    public void SetMute(int channel, bool muted)
    {
        if (channel < 0 || channel >= Song.MaxChannels) return;
        Do(() =>
        {
            _muted[channel] = muted;
            if (muted && channel < Audio.Voices) _machine.Audio.Write((uint)channel * Audio.VoiceStride + Audio.VCmd, 3, 4);
            if (_request is { } r && !_previewSong)
            {
                try
                {
                    var bytes = Build(r);
                    if (SameLayout(bytes)) bytes.CopyTo(_machine.Bus.Ram, SongAt);
                }
                catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
                {
                    Message = e.Message;
                }
            }
        });
    }

    /// <summary>How loud a channel is now, 0–1, falling back slowly (for a meter).</summary>
    public double Level(int channel)
    {
        lock (_gate) return channel is >= 0 and < Audio.Voices ? Math.Min(1, _levels[channel]) : 0;
    }

    /// <summary>
    /// The voice to show instrument <paramref name="instrument"/>'s sound from (the instrument page's scope): of those
    /// that sound it, a note held before one let go, a note played beside the song (a MIDI key's, one tried out) before
    /// the song's, the one shown before while it is held, else the one struck last; −1 if none sounds it.
    /// </summary>
    public int VoiceWithInstrument(int instrument)
    {
        lock (_gate)
        {
            var best = -1;
            (int, int, int, double) bestRank = (2, 2, 2, 0);
            void Consider(int voice, bool beside, double age)
            {
                var stage = _machine.Audio.Read((uint)voice * Audio.VoiceStride + Audio.VCmd, 4) >> 8;
                if (stage == 0) return;                                          // (silent)
                var rank = (stage == 4 ? 1 : 0, beside ? 0 : 1, voice == _scopeVoice ? 0 : 1, age);
                if (rank.CompareTo(bestRank) < 0) (best, bestRank) = (voice, rank);
            }
            foreach (var (voice, k) in _keyed)
                if (k.Instrument == instrument && (voice == _previewVoice || _voiceOf.ContainsValue(voice)))
                    Consider(voice, true, _frame - k.Since);
            if (_request is not null && _machine.Bus.Read8(PlayingAt) != 0)
            {
                var framesPerTick = 150.0 / Math.Max(32, (int)_machine.Bus.Read16(TempoAt));
                var channels = Math.Min((int)_machine.Bus.Read16(ChannelCountAt), Audio.Voices);
                for (var c = 0; c < channels; c++)
                {
                    var at = ChannelsAt + (uint)c * ChannelSize;
                    int number = _machine.Bus.Read16(at + InstrumentIn);
                    if (_previewSong && !LivePlaying) number = number == 1 ? _previewOf.Instrument : 0;    // (its one)
                    else if (!_previewSong && _muted[c]) continue;
                    if (number == instrument) Consider(c, false, _machine.Bus.Read32(at + NoteTicksIn) * framesPerTick);
                }
            }
            return _scopeVoice = best;
        }
    }

    private int _scopeVoice = -1;

    /// <summary>A channel's latest samples, for a scope.</summary>
    public void ReadScope(int channel, Span<float> dest)
    {
        lock (_gate)
        {
            if (channel is >= 0 and < Audio.Voices) _machine.Audio.ReadScope(channel, dest);
            else dest.Clear();
        }
    }

    // ── Rendering ────────────────────────────────────────────────────

    /// <summary>
    /// The whole song once, as the ROM plays it, as fast as the machine can: stereo samples at
    /// <see cref="SampleRate"/>, with <paramref name="tail"/> seconds after its end for the
    /// release and the echoes. What plays now stops; the muted channels are left out.
    /// </summary>
    public float[] Render(TrackerSong song, string? path, double tail = 3, double most = 600, Action<double>? progress = null)
    {
        lock (_gate)
        {
            _actions.Clear();
            _playsAsked = 0;
            _machine.Bus.Write32(CommandAt, CmdStop);
            _machine.RunFrame();
            _machine.RunFrame();
            Silence();
            _previewSong = false;
            Start(new Request(song, path, 0, 0, false, false));
            _request = null;                                    // (no going round: it ends)
            var samples = new List<float>();
            int frames = (int)(most * 60), ended = -1, tailFrames = (int)(tail * 60);
            var started = false;
            for (var f = 0; f < frames; f++)
            {
                _machine.RunFrame();
                samples.AddRange(_machine.Audio.FrameSamples);
                var playing = _machine.Bus.Read32(PositionAt) != uint.MaxValue;
                if (playing) started = true;
                else if (started && ended < 0) ended = f;
                if (ended >= 0 && f - ended >= tailFrames) break;
                if (f % 300 == 0) progress?.Invoke(Math.Min(1, f / (60.0 * song.Order.Count * 8)));
            }
            Silence();
            _where = -1;
            return [.. samples];
        }
    }

    public int SampleRate => _machine.Audio.SampleRate;

    /// <summary>Stereo samples as a 16-bit WAV file.</summary>
    public static void WriteWav(string path, float[] stereo, int rate)
    {
        using var f = new BinaryWriter(File.Create(path));
        var bytes = stereo.Length * 2;
        f.Write("RIFF"u8);
        f.Write(36 + bytes);
        f.Write("WAVEfmt "u8);
        f.Write(16);
        f.Write((short)1);
        f.Write((short)2);
        f.Write(rate);
        f.Write(rate * 4);
        f.Write((short)4);
        f.Write((short)16);
        f.Write("data"u8);
        f.Write(bytes);
        foreach (var x in stereo) f.Write((short)Math.Clamp(Math.Round(x * 32767), -32768, 32767));
    }

    // ── Trying out a note ────────────────────────────────────────────

    /// <summary>
    /// Plays a note with an instrument (from 1) until <see cref="PreviewRelease"/>. With nothing else
    /// playing it is a song of one note, played by the ROM as in the song; while the song plays it
    /// goes to the voice after the song's channels.
    /// </summary>
    public void Preview(TrackerSong song, string? path, int instrument, int note)
    {
        if (instrument < 1 || instrument > song.Instruments.Count || note < 0) return;
        Do(() =>
        {
            if (_request is not null && !_previewSong)
            {
                PreviewOnVoice(song, path, instrument, note);
                return;
            }
            var one = new TrackerSong { Title = "Preview", Speed = 6, Tempo = 125, Channels = 3 };
            one.Instruments.Add(song.Instruments[instrument - 1]);
            one.Patterns[0] = new TrackerPattern(TrackerSong.MaxRows);
            one.Patterns[0][0, 0] = new TrackerCell(note, 1, '\0', 0);
            _previewSong = true;
            Start(new Request(one, path, 0, 0, false, false));
            _previewSong = _request is not null;
            _previewOf = (song, instrument);
        });
    }

    private (TrackerSong Song, int Instrument) _previewOf;            // the instrument the song of one note plays

    // The instrument the note tried out plays changed: its song of one note with it as it is now
    private void PreviewInstrument(TrackerSong song, Request r)
    {
        if (!ReferenceEquals(song, _previewOf.Song) || _previewOf.Instrument > song.Instruments.Count) return;
        r.Song.Instruments[0] = song.Instruments[_previewOf.Instrument - 1];
        try
        {
            if (Build(r) is var bytes && SameLayout(bytes)) Rewrite(bytes);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
        {
            Message = e.Message;
        }
    }

    private void PreviewOnVoice(TrackerSong song, string? path, int instrument, int note)
    {
        var voice = FirstVoiceAfter(song);
        if (KeyOn(voice, song, path, instrument, note, -1)) _previewVoice = voice;
    }

    // A note on a voice of its own, the instrument's registers written there (volume: 0–64 as the volume column's, or
    // −1 the instrument's own); false for one of samples, which live in the song
    private bool KeyOn(int voice, TrackerSong song, string? path, int instrument, int note, int volume)
    {
        var keyed = new Keyed(song, path, instrument, volume, _frame, note);
        if (!SetVoice(voice, keyed, out var pitch)) return false;
        _keyed[voice] = keyed;
        Choke(voice);
        var at = (uint)voice * Audio.VoiceStride;
        _machine.Audio.Write(at + Audio.VPitch, (uint)pitch << 16, 4);
        _machine.Audio.Write(at + Audio.VCmd, Audio.CmdKeyOn, 4);
        return true;
    }

    private sealed record Keyed(TrackerSong Song, string? Path, int Instrument, int Volume, long Since, int Note);
    private readonly Dictionary<int, Keyed> _keyed = [];                // the voices KeyOn played a note on: with what
    private readonly Dictionary<int, int> _chokeOf = [];               // … and their sounds' choke groups

    // A note KeyOn struck in a choke group: the other voices it played the group's notes on cut, as the ROM's player
    // cuts its channels' (a closed hi-hat played live cuts an open one)
    private void Choke(int voice)
    {
        if (_chokeOf.GetValueOrDefault(voice) is not (> 0 and var group)) return;
        foreach (var other in _keyed.Keys)
            if (other != voice && _chokeOf.GetValueOrDefault(other) == group)
            {
                var at = (uint)other * Audio.VoiceStride;
                _machine.Audio.Write(at + Audio.VRelease, Nova68.Music.InstrumentCompiler.Fixed(ChokeMs), 4);
                _machine.Audio.Write(at + Audio.VCmd, Audio.CmdKeyOff, 4);
            }
    }

    private const double ChokeMs = 6;                                   // (as the ROM's CHOKE_MS)

    // The instrument's registers on the voice, its volume and pan; false for one of samples the song playing has not
    private bool SetVoice(int voice, Keyed k) => SetVoice(voice, k, out _);

    // … and the note it sounds at: a drum kit's note its sound's (none for a note outside its sounds: false)
    private bool SetVoice(int voice, Keyed k, out int pitch)
    {
        pitch = k.Note;
        var music = ToMusic(k.Song);
        if (Nova68.Music.Kits.Sound(music, k.Instrument, k.Note) is not { } found) return false;
        var (sound, note) = found;
        pitch = note;
        _chokeOf[voice] = sound.Choke;
        var compiled = Nova68.Music.InstrumentCompiler.Compile(sound, k.Instrument, Samples(k.Path));
        if ((compiled.Flags & Nova68.Music.CompiledInstrument.FlagSample) != 0 && !PlaceSample(music, k.Instrument, k.Note, compiled))
            return false;
        var at = (uint)voice * Audio.VoiceStride;
        for (var i = 0; i < compiled.Registers.Length; i++)
            _machine.Audio.Write(at + Nova68.Music.CompiledInstrument.FirstRegister + (uint)i * 4, compiled.Registers[i], 4);
        var level = k.Volume < 0 ? compiled.DefaultVolume : k.Volume;
        _machine.Audio.Write(at + Audio.VVolume, Nova68.Music.InstrumentCompiler.Fixed(compiled.Volume * 100 * level / 64.0), 4);
        _machine.Audio.Write(at + Audio.VPan, Nova68.Music.InstrumentCompiler.Fixed(compiled.PanPercent), 4);
        return true;
    }

    // A sample instrument's (or a kit's sound's) sample where the song playing has it, as its player would place it:
    // the song's instrument of it found (a kit's sounds are after the song's own and the metronome's, as Kits.Expand
    // puts them), its sample the same length; false if the song playing has it not (another song tried out, say)
    private bool PlaceSample(Nova68.Music.TrackerSong song, int number, int note, Nova68.Music.CompiledInstrument compiled)
    {
        if (_request is null || _previewSong || _machine.Bus.Read32(SongAt) != Nova68.Music.SongWriter.Magic) return false;
        int count = _machine.Bus.Read16(SongAt + 0x10), index = number;
        if (Nova68.Music.Kits.IsKit(song, number))
        {
            if (Nova68.Music.Kits.Plain(song, number, note) is not var (plain, _)) return false;
            var sounds = song.Instruments.Sum(i => i.Kit is { Count: > 0 } kit ? Math.Min(kit.Count, Nova68.Music.Kits.MaxSounds) : 0);
            index = count - sounds + plain - song.Instruments.Count;
        }
        if (index < 1 || index > count) return false;
        var entry = SongAt + _machine.Bus.Read32(SongAt + 0x1C) + (uint)(index - 1) * Nova68.Music.SongWriter.InstrumentSize;
        uint Register(uint r) => _machine.Bus.Read32(entry + 0x40 + r - Nova68.Music.CompiledInstrument.FirstRegister);
        if ((_machine.Bus.Read16(entry) & Nova68.Music.CompiledInstrument.FlagSample) == 0
            || Register(Audio.VSampleLength) != compiled[Audio.VSampleLength]) return false;
        compiled[Audio.VSampleAddr] = SongAt + Register(Audio.VSampleAddr);
        return true;
    }

    // The song changed: the notes KeyOn plays that still sound, with their instruments as they are now
    private void RekeyVoices(TrackerSong song)
    {
        foreach (var (voice, k) in _keyed.ToList())
        {
            if (voice != _previewVoice && !_voiceOf.ContainsValue(voice))
                _keyed.Remove(voice);
            else if (ReferenceEquals(k.Song, song) && k.Instrument <= song.Instruments.Count)
                SetVoice(voice, k);
        }
    }

    // ── Played live (a MIDI keyboard): several notes at once ─────────

    private const int LiveChannels = 8, LiveRows = 64;
    private TrackerSong? _live;                                         // the song the notes played live go into
    private readonly int[] _liveId = new int[LiveChannels];             // each channel's note held (its id), or −1
    private readonly long[] _liveSince = new long[LiveChannels];        // when it was last pressed or let go
    private readonly int[] _liveRow = new int[LiveChannels];            // the row its last cell went in, −1 none waiting
    private readonly List<(int Row, int Channel, long Due)> _liveWritten = [];   // cells to clear once played
    private readonly Dictionary<int, int> _voiceOf = [];                // while the song plays: a note's id → its voice
    private readonly Dictionary<int, long> _voiceSince = [];
    private readonly Dictionary<int, long> _letGoAt = [];              // a voice's live note let go: when

    private bool LivePlaying => _live is not null && _previewSong && ReferenceEquals(_request?.Song, _live);

    /// <summary>
    /// A note played live, as a MIDI keyboard plays it: it sounds until <see cref="LiveRelease"/> of the same
    /// <paramref name="id"/>, beside the others held (eight at once). While nothing else plays they go into a song
    /// of their own that goes round, a row a tick at the song's tempo, each in a channel, in the row the player reads
    /// next, its tick brought to the frame's start, so that they sound at once and exactly as in the song (tables,
    /// samples and all); while the song plays, each on a voice after its channels.
    /// <paramref name="volume"/>: 0–64 as the volume column's (the key's velocity), or −1 the instrument's own.
    /// </summary>
    public void LiveNote(TrackerSong song, string? path, int id, int instrument, int note, int volume = -1)
    {
        if (instrument < 1 || instrument > song.Instruments.Count || note is < 0 or > 119) return;
        Do(() => LiveNoteNow(song, path, id, instrument, note, volume));
    }

    private void LiveNoteNow(TrackerSong song, string? path, int id, int instrument, int note, int volume)
    {
        if (instrument < 1 || instrument > song.Instruments.Count || note is < 0 or > 119) return;
        ReleaseLive(id);
        if (_request is not null && !_previewSong)
        {
            NoteOnVoice(song, path, id, instrument, note, volume);
            return;
        }
        // a kit's note: its sound's instrument and note in the live song, which the ROM's player has made plain
        if (song.Instruments[instrument - 1].IsKit)
        {
            if (Nova68.Music.Kits.Plain(ToMusic(song), instrument, note) is not var (sound, at)) return;
            (instrument, note) = (sound, at);
        }
        if (!LivePlaying) StartLive(song, path);
        var channel = FreeLiveChannel();
        _liveId[channel] = id;
        _liveSince[channel] = _frame;
        WriteLive(channel, new Cell(note, instrument, '\0', 0, volume < 0 ? Cell.NoVolume : Math.Clamp(volume, 0, 64), '\0', 0));
    }

    // ── The arpeggiator: the keys held played one at a time, in the song's time ─

    private const int ArpId = 1000;                     // (its note's id among those played live)
    private readonly Arpeggiator _arp = new();
    private (TrackerSong Song, string? Path, int Instrument, int Volume)? _arpVoice;
    private double _arpTicks;                           // the song stopped: ticks since its last step
    private int _arpRow = -1;                           // the song playing: the row it last looked at

    /// <summary>A step of the arpeggiator played: its note, the row of the song it was played at (−1: the song is not
    /// playing), and every tick (<see cref="Arpeggiator.Fast"/>) the effect's 0xy, −1 otherwise; then a note of −1 is
    /// the same note going on, its 0xy for the row. On the engine's thread.</summary>
    public event Action<int, int, int>? ArpStepped;

    // every tick: the note held, its 0xy, the ticks since it began, its voice
    private int _fastNote = -1, _fastParam, _fastVoice = -1;
    private double _fastTicks;

    /// <summary>The arpeggiator's order (<see cref="ArpOrder.Off"/>: none), its octaves (1–4) and a note every so many
    /// rows (1–4).</summary>
    public void SetArp(ArpOrder order, int octaves, int rows)
    {
        Do(() =>
        {
            StopArp();
            _arp.Order = order;
            _arp.Octaves = Math.Clamp(octaves, 1, 4);
            _arp.Rows = Math.Clamp(rows, 0, 4);
        });
    }

    /// <summary>Keys pressed for the arpeggiator, with <paramref name="instrument"/> at <paramref name="volume"/> (−1 its
    /// own): the first key held starts it, its first note at once.</summary>
    public void ArpPress(TrackerSong song, string? path, int instrument, IReadOnlyList<int> notes, int volume = -1)
    {
        Do(() =>
        {
            var first = !_arp.Holding;
            foreach (var n in notes) _arp.Press(n);
            _arpVoice = (song, path, instrument, volume);
            if (_arp.Fast)
            {
                var row = _request is not null && !_previewSong ? Where().Row : -1;
                if (first) (_fastTicks, _arpRow) = (0, row);
                FastChanged(row);
                return;
            }
            if (!first) return;
            _arpTicks = -Math.Clamp(song.Tempo, 32, 255) * 0.4 / 60;    // (the clock this frame counts from it)
            _arpRow = _request is not null && !_previewSong ? Where().Row : -1;
            ArpStep(_arpRow);
        });
    }

    /// <summary>Keys of the arpeggiator let go: the last stops it, its note let go.</summary>
    public void ArpRelease(IReadOnlyList<int> notes)
    {
        Do(() =>
        {
            foreach (var n in notes) _arp.Release(n);
            if (!_arp.Holding) StopArp();
            else if (_arp.Fast) FastChanged(_request is not null && !_previewSong ? Where().Row : -1);
        });
    }

    private void StopArp()
    {
        _arp.Clear();
        ReleaseLive(ArpId);
        _arpVoice = null;
        _fastNote = _fastVoice = -1;
    }

    // Every tick: the keys held changed (or a row began): its note and 0xy again, the note struck anew if it is
    // another, and told for the row
    private void FastChanged(int row, bool newRow = false)
    {
        if (_arpVoice is not { } v) return;
        var (note, param) = Arpeggiator.Effect(_arp.Held, _arp.Order);
        if (note < 0) return;
        var struck = note != _fastNote;
        if (struck)
        {
            ReleaseLive(ArpId);
            var voice = Math.Clamp(Math.Max(LiveChannels, FirstVoiceAfter(v.Song)), 0, Audio.Voices - 1);
            if (!KeyOn(voice, v.Song, v.Path, v.Instrument, note, v.Volume)) return;
            _voiceOf[ArpId] = voice;                                     // (kept from the others played live)
            _voiceSince[ArpId] = _frame;
            (_fastVoice, _fastNote) = (voice, note);
        }
        if (!struck && param == _fastParam && !newRow) return;
        _fastParam = param;
        ArpStepped?.Invoke(struck ? note : -1, row, param);
    }

    // Every tick: the note, x or y above it, as the ticks go by (as the player's 0xy: a step a tick)
    private void FastPitch()
    {
        if (_fastVoice < 0 || _arpVoice is not { } v) return;
        _fastTicks += Math.Clamp(v.Song.Tempo, 32, 255) * 0.4 / 60;
        var step = (int)_fastTicks % 3;
        var add = step == 1 ? _fastParam >> 4 : step == 2 ? _fastParam & 15 : 0;
        _machine.Audio.Write((uint)_fastVoice * Audio.VoiceStride + Audio.VPitch, (uint)((_fastNote + add) << 16), 4);
    }

    // Each frame: with the song playing, a step on each row a step falls on; stopped, by its tempo and speed
    private void ArpClock()
    {
        if (!_arp.On || !_arp.Holding || _arpVoice is not { } v) return;
        if (_arp.Fast)
        {
            FastPitch();
            if (_request is null || _previewSong) return;
            var at = Where().Row;                                          // the song playing: each row its 0xy
            if (at < 0 || at == _arpRow) return;
            _arpRow = at;
            FastChanged(at, newRow: true);
            return;
        }
        if (_request is not null && !_previewSong)
        {
            var row = Where().Row;
            if (row < 0 || row == _arpRow) return;
            _arpRow = row;
            if (row % _arp.Rows == 0) ArpStep(row);
            return;
        }
        _arpTicks += Math.Clamp(v.Song.Tempo, 32, 255) * 0.4 / 60;         // (ProTracker's: 125 is 50 ticks a second)
        var each = Math.Clamp(v.Song.Speed, 1, 31) * _arp.Rows;
        if (_arpTicks < each) return;
        _arpTicks -= each;
        ArpStep(-1);
    }

    private void ArpStep(int row)
    {
        if (_arpVoice is not { } v) return;
        var note = _arp.Next();
        if (note < 0) return;
        LiveNoteNow(v.Song, v.Path, ArpId, v.Instrument, note, v.Volume);
        ArpStepped?.Invoke(note, row, -1);
    }

    /// <summary>A note played live let go: its release is heard.</summary>
    public void LiveRelease(int id) => Do(() => ReleaseLive(id));

    private void ReleaseLive(int id)
    {
        if (_voiceOf.Remove(id, out var voice))
        {
            _voiceSince.Remove(id);
            _letGoAt[voice] = _frame;
            _machine.Audio.Write((uint)voice * Audio.VoiceStride + Audio.VCmd, Audio.CmdKeyOff, 4);
            return;
        }
        if (!LivePlaying) return;
        for (var c = 0; c < LiveChannels; c++)
        {
            if (_liveId[c] != id) continue;
            _liveId[c] = -1;
            _liveSince[c] = _frame;
            WriteLive(c, new Cell(Cell.NoteOff, 0, '\0', 0, Cell.NoVolume, '\0', 0));
        }
    }

    // The song of the notes played live: the song's instruments, LiveChannels empty channels of LiveRows rows,
    // a row a tick at the song's tempo, round and round
    private void StartLive(TrackerSong song, string? path)
    {
        _live = new TrackerSong { Title = "Live", Speed = 1, Tempo = Math.Clamp(song.Tempo, 32, 255), Channels = LiveChannels };
        _liveSpeed = Math.Clamp(song.Speed, 1, 31);
        _live.Instruments.AddRange(song.Instruments);
        _live.Patterns[0] = new TrackerPattern(LiveRows);
        Array.Fill(_liveId, -1);
        Array.Fill(_liveSince, 0);
        Array.Fill(_liveRow, -1);
        _liveWritten.Clear();
        _previewSong = true;
        Start(new Request(_live, path, 0, 0, PatternOnly: true, Loop: true));
        if (!ReferenceEquals(_request?.Song, _live)) _live = null;     // (it could not be made)
    }

    // The instruments changed (a knob turned): the live song's too, as its notes sound
    private void LiveInstruments(TrackerSong song)
    {
        if (_live is null || _request is not { } r) return;
        _live.Instruments.Clear();
        _live.Instruments.AddRange(song.Instruments);
        _live.Tempo = Math.Clamp(song.Tempo, 32, 255);
        _liveSpeed = Math.Clamp(song.Speed, 1, 31);
        byte[] bytes;
        try
        {
            bytes = Build(r);
        }
        catch (Exception e) when (e is NotSupportedException or FormatException or InvalidOperationException or ArgumentException)
        {
            Message = e.Message;
            return;
        }
        if (SameLayout(bytes)) Rewrite(bytes);
        else StartLive(song, r.Path);                                  // (another number of instruments, another tempo)
    }

    private int _liveSpeed = 6;                                         // the song's speed, as the live song's rows are ticks

    // The live song's instruments: their LFOs and echo in time with the song's rows (so many rows a period) given in
    // the live song's, which are ticks, so that they go as fast as in the song
    private void LiveTimings(byte[] bytes)
    {
        var insts = (int)BinaryPrimitives.ReadUInt32BigEndian(bytes.AsSpan(0x1C));
        var count = BinaryPrimitives.ReadUInt16BigEndian(bytes.AsSpan(0x10));
        for (var i = 0; i < count; i++)
            foreach (var field in new[] { 0x14, 0x16, 0x18 })                  // I_LFO1ROWS, I_LFO2ROWS, I_ECHOROWS
            {
                var at = bytes.AsSpan(insts + i * 256 + field, 2);
                BinaryPrimitives.WriteUInt16BigEndian(at, (ushort)Math.Min(BinaryPrimitives.ReadUInt16BigEndian(at) * _liveSpeed, ushort.MaxValue));
            }
    }

    // A channel for a note: one not held, the one let go longest ago (so that a release goes on), else the oldest held
    private int FreeLiveChannel()
    {
        var best = -1;
        for (var c = 0; c < LiveChannels; c++)
            if (_liveId[c] < 0 && (best < 0 || _liveSince[c] < _liveSince[best])) best = c;
        if (best >= 0) return best;
        best = 0;
        for (var c = 1; c < LiveChannels; c++)
            if (_liveSince[c] < _liveSince[best]) best = c;
        return best;
    }

    // A cell into the live song, in memory where the player reads it and in the song (so that a rebuild keeps it):
    // in the row the player reads at its next tick, which is then brought to the start of the frame to come (its first
    // row before it starts); a note let go goes after the one it lets go of if that has not been read yet
    private void WriteLive(int channel, Cell cell)
    {
        var playing = _machine.Bus.Read32(PositionAt) != uint.MaxValue && _machine.Bus.Read32(CommandAt) == 0;
        var next = playing ? _machine.Bus.Read16(NextRowAt) % LiveRows : 0;
        int Ahead(int r) => (r - next + LiveRows) % LiveRows;
        var row = next;
        if (_liveRow[channel] >= 0 && Ahead(_liveRow[channel]) < LiveRows / 2) row = (_liveRow[channel] + 1) % LiveRows;
        _liveRow[channel] = row;
        PutLive(row, channel, cell);
        // cleared once read: so many ticks on, in frames, and two more
        _liveWritten.Add((row, channel, _frame + (Ahead(row) + 1) * (150 + _live!.Tempo - 1) / _live.Tempo + 2));
        if (!playing) return;
        _machine.Bus.Write32(TimerCtrlAt, 0);
        _machine.Bus.Write32(TimerCtrlAt, SystemTimer.CtrlRun | SystemTimer.CtrlSync | SystemTimer.CtrlNow);
    }

    private void PutLive(int row, int channel, Cell cell)
    {
        _live!.Patterns[0][row, channel] = cell.Note == Cell.NoNote ? TrackerCell.Empty
            : new TrackerCell(cell.Note == Cell.NoteOff ? TrackerCell.NoteOff : cell.Note, cell.Instrument, '\0', 0, cell.Volume);
        var patterns = SongAt + _machine.Bus.Read32(SongAt + 0x18);
        var at = SongAt + _machine.Bus.Read32(patterns) + 2 + (uint)((row * LiveChannels + channel) * Nova68.Music.SongWriter.CellSize);
        Nova68.Music.SongWriter.EncodeCell(cell, _machine.Bus.Ram.AsSpan((int)at, Nova68.Music.SongWriter.CellSize));
    }

    // The live cells played by now cleared, so that they do not sound again when the song comes round
    private void TidyLive()
    {
        if (_liveWritten.Count == 0) return;
        if (!LivePlaying)
        {
            _liveWritten.Clear();
            return;
        }
        for (var i = _liveWritten.Count - 1; i >= 0; i--)
        {
            var (row, channel, due) = _liveWritten[i];
            if (due > _frame) continue;
            _liveWritten.RemoveAt(i);
            if (_liveRow[channel] == row) _liveRow[channel] = -1;
            if (!_liveWritten.Exists(w => w.Row == row && w.Channel == channel)) PutLive(row, channel, Cell.Empty);
        }
    }

    // The first voice after the channels of the song playing, the metronome's among them
    private int FirstVoiceAfter(TrackerSong song) =>
        Math.Clamp(song.Channels + (_request is { Clicks: not null } && !_previewSong ? 1 : 0), 0, Audio.Voices - 1);

    // While the song plays: the note on a voice after its channels, one not in use (else the oldest)
    private void NoteOnVoice(TrackerSong song, string? path, int id, int instrument, int note, int volume)
    {
        // a voice not held: one silent, else the one let go longest ago (so a drum's tail rings on under the next
        // pad struck); all held, the one held longest
        var first = FirstVoiceAfter(song);
        var voice = -1;
        var since = long.MaxValue;
        for (var v = first; v < Audio.Voices; v++)
        {
            if (_voiceOf.ContainsValue(v) || v == _previewVoice) continue;
            if (_machine.Audio.Read((uint)v * Audio.VoiceStride + Audio.VCmd, 4) >> 8 == 0)
            {
                voice = v;
                break;
            }
            if (_letGoAt.GetValueOrDefault(v, long.MinValue) < since) (voice, since) = (v, _letGoAt.GetValueOrDefault(v, long.MinValue));
        }
        if (voice < 0)
        {
            var oldest = _voiceSince.MinBy(kv => kv.Value).Key;
            voice = _voiceOf[oldest];
            _voiceOf.Remove(oldest);
            _voiceSince.Remove(oldest);
        }
        if (!KeyOn(voice, song, path, instrument, note, volume)) return;
        _voiceOf[id] = voice;
        _voiceSince[id] = _frame;
    }

    /// <summary>The note tried out is let go: its release is heard, the player going on under it as in a song, so that
    /// the instrument's table, its vibrato and its LFOs go on through the release (a chord made by the table is not left
    /// on one of its notes); the song of one note ends when it is quiet.</summary>
    public void PreviewRelease()
    {
        Do(() =>
        {
            if (_previewSong && _request is not null && !LivePlaying)
            {
                if (_letGo == LetGo.Held) _letGo = LetGo.Asked;
            }
            else if (_previewSong)
            {
                _stopping = true;
                _machine.Bus.Write32(CommandAt, CmdStop);
            }
            else if (_previewVoice >= 0)
            {
                _machine.Audio.Write((uint)_previewVoice * Audio.VoiceStride + Audio.VCmd, Audio.CmdKeyOff, 4);
                _previewVoice = -1;
            }
        });
    }

    // The song of one note, its note let go: Asked, the player is given a key-off for its channel (K00, as if read in a
    // cell of its own) once it plays, for a note let go before its song had started; Sent, the song is stopped when
    // every voice is quiet, or after LetGoFrames at most (an echo that does not die)
    private enum LetGo { Held, Asked, Sent }
    private LetGo _letGo;
    private long _letGoSince;
    private const int LetGoFrames = 20 * 60, QuietFrames = 6;
    private int _quiet;

    private void LetGoPreview()
    {
        if (_letGo == LetGo.Held) return;
        if (_request is null || !_previewSong || LivePlaying || _stopping)
        {
            _letGo = LetGo.Held;
            return;
        }
        if (_letGo == LetGo.Asked)
        {
            if (_machine.Bus.Read32(PositionAt) == uint.MaxValue || _machine.Bus.Read32(CommandAt) != 0
                || _machine.Bus.Read8(PlayingAt) == 0) return;                // (not started yet)
            _machine.Bus.Write16(EffectsNewAt, 'K' << 8);
            _machine.Bus.Write8(EffectNowAt, 1);
            _letGo = LetGo.Sent;
            _letGoSince = _frame;
            _quiet = 0;
            return;
        }
        var sounding = false;
        for (var v = 0; v < Audio.Voices && !sounding; v++)
            sounding = _machine.Audio.Read((uint)v * Audio.VoiceStride + Audio.VCmd, 4) >> 8 != 0 && _levels[v] > 0.0005;
        _quiet = sounding ? 0 : _quiet + 1;
        if (_frame - _letGoSince < 3 || (_quiet < QuietFrames && _frame - _letGoSince < LetGoFrames)) return;
        _letGo = LetGo.Held;
        _stopping = true;
        _machine.Bus.Write32(CommandAt, CmdStop);
    }

    // ── Making the song the ROM plays ────────────────────────────────

    // The song as the converter reads it
    private static Song ToMusic(TrackerSong song) => Song.FromJson(song.ToJson());

    private static Func<string, Nova68.Music.SampleData?> Samples(string? path) => FindSamples(path).Load;

    /// <summary>Looks for a song's samples from its folder up, and last among the editor's own (Assets/Sound/…).</summary>
    public static Nova68.Music.SampleFinder FindSamples(string? songPath) =>
        new(songPath ?? Path.Combine(Environment.CurrentDirectory, "song.amostrk"), [Path.Combine(AppContext.BaseDirectory, "Assets")]) { Kept = Unsaved };

    /// <summary>Samples the song has that are not written yet (a module's, imported and not saved: ModuleImport), by the
    /// paths its instruments name; written beside the song when it is saved.</summary>
    public static Dictionary<string, Nova68.Music.SampleData> Unsaved { get; } = new(StringComparer.OrdinalIgnoreCase);

    /// <summary>
    /// The song to play for a request: the places from where it starts (or the one place), each
    /// with its channels' own patterns put together, the first from its row, and the muted
    /// channels empty.
    /// </summary>
    private byte[] Build(Request r)
    {
        var song = ToMusic(r.Song);
        var positions = r.PatternOnly ? [r.Position] : Enumerable.Range(r.Position, song.Order.Count - r.Position).ToArray();
        var patterns = new List<Cell[,]>();
        foreach (var p in positions)
        {
            var composed = song.Composed(p);
            if (patterns.Count == 0 && r.Row > 0)
            {
                var rows = composed.GetLength(0);
                var from = Math.Min(r.Row, rows - 1);
                var cut = new Cell[rows - from, Song.MaxChannels];
                for (var y = from; y < rows; y++)
                    for (var c = 0; c < Song.MaxChannels; c++) cut[y - from, c] = composed[y, c];
                composed = cut;
            }
            for (var c = 0; c < Song.MaxChannels; c++)
                if (_muted[c] && !_previewSong)
                    for (var y = 0; y < composed.GetLength(0); y++) composed[y, c] = Cell.Empty;
            patterns.Add(composed);
        }
        if (r.Clicks is { } metronome && song.Channels < Song.MaxChannels) AddMetronome(song, r, metronome, patterns);
        song.Patterns = patterns;
        song.Order = Enumerable.Range(0, patterns.Count).ToList();
        song.ChannelOrder = [];
        var warnings = new List<string>();
        var bytes = Nova68.Music.SongWriter.Write(song, Samples(r.Path), warnings);
        Message = warnings.FirstOrDefault();
        if (ReferenceEquals(r.Song, _live)) LiveTimings(bytes);
        return bytes;
    }

    // The metronome's channel after the song's, its two instruments after the song's: a note on every beat if it is on
    // (as the rows are counted in the pattern, the first from the row it starts from), a bar of it first for a count-in
    private static void AddMetronome(Song song, Request r, Metronome metronome, List<Cell[,]> patterns)
    {
        var channel = song.Channels++;
        var (beat, bar) = metronome.Instruments();
        song.Instruments.Add(beat.Instrument);
        song.Instruments.Add(bar.Instrument);
        int beatNumber = song.Instruments.Count - 1, barNumber = song.Instruments.Count;
        Cell Click(int row) => row % Metronome.BarRows == 0 ? new Cell(bar.Note, barNumber, '\0', 0, Cell.NoVolume, '\0', 0)
            : row % Metronome.RowsPerBeat == 0 ? new Cell(beat.Note, beatNumber, '\0', 0, Cell.NoVolume, '\0', 0)
            : Cell.Empty;
        for (var p = 0; p < patterns.Count; p++)
        {
            var from = p == 0 ? r.Row : 0;
            for (var y = 0; y < patterns[p].GetLength(0); y++) patterns[p][y, channel] = metronome.On ? Click(from + y) : Cell.Empty;
        }
        if (!r.CountIn) return;
        var countIn = new Cell[Metronome.BarRows, Song.MaxChannels];
        for (var y = 0; y < Metronome.BarRows; y++)
            for (var c = 0; c < Song.MaxChannels; c++) countIn[y, c] = c == channel ? Click(y) : Cell.Empty;
        patterns.Insert(0, countIn);
    }

    public void Dispose()
    {
        _quit = true;
        _thread?.Join(500);
        _output?.Dispose();
        _machine.Dispose();
        if (ReferenceEquals(_shared, this)) _shared = null;
    }
}
