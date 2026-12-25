using Avalonia.Interactivity;
using Nova68.Music;

namespace Nova68.Editor.Music;

// The Create menu: music made by the tracker, written in the pattern shown. A 303's line (AcidWindow) in a channel, and a
// drum machine's groove (GrooveWindow) in four. What is written is notes and effects as any others.
public partial class TrackerWindow
{
    private AcidWindow? _acid;
    private GrooveWindow? _grooves;

    internal bool IsPlaying => _playMode != PlayMode.None;
    internal int PlayingRow => Pattern.PlayRow;
    internal int PatternShown => Pattern.PatternIndex;

    internal void PlayOrStop()
    {
        if (_playMode != PlayMode.None) Stop();
        else PlayPattern(0);
    }

    private void CreateAcid_OnClick(object? sender, RoutedEventArgs e) => OpenAcid();
    private void CreateGroove_OnClick(object? sender, RoutedEventArgs e) => OpenGrooves();

    // ── A 303's line ─────────────────────────────────────────────────

    // The song's 303 (an instrument with its filter): the one chosen if it is one, else the first
    private int AcidNumber
    {
        get
        {
            bool Is(int n) => n >= 1 && n <= _song.Instruments.Count && _song.Instruments[n - 1] is { Ladder: true, IsKit: false };
            if (_acidNumber > 0 && Is(_acidNumber)) return _acidNumber;
            return _acidNumber = Is(Pattern.Instrument) ? Pattern.Instrument : Enumerable.Range(1, _song.Instruments.Count).FirstOrDefault(Is);
        }
    }

    private int _acidNumber;

    internal TrackerInstrument? AcidInstrument => AcidNumber is > 0 and var n ? _song.Instruments[n - 1] : null;

    internal AcidWindow OpenAcid(int? seed = null)
    {
        if (_acid is not null) { _acid.Activate(); return _acid; }
        ShowInstrumentPage(false);
        _acidNumber = 0;
        if (AcidNumber == 0) AddFromLibrary("Bass", "303 Style Saw");
        else Pattern.Instrument = AcidNumber;
        RefreshInstrumentList();
        // The cursor's channel if a line is there already, or nothing; else the first of the same kind
        var line = new AcidLine(seed);
        var order = Enumerable.Range(0, _song.Channels).OrderBy(c => c == Pattern.CursorChannel ? 0 : 1).ToList();
        var channel = order.FirstOrDefault(c => !Pattern.ChannelEmpty(c) && Pattern.ChannelOf(c, AcidNumber) && ReadAcid(line, c), -1);
        if (channel < 0)
        {
            channel = FreeChannels(1, 0);
            line.New();
            WriteAcid(line, channel, null);
        }
        _acid = new AcidWindow(this, line, channel);
        _acid.Closed += (_, _) => _acid = null;
        _acid.Show(this);
        return _acid;
    }

    // An instrument of the library added to the song, and chosen
    private void AddFromLibrary(string category, string name)
    {
        try
        {
            AddInstrument(InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, category, name + InstrumentLibrary.Extension)));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Text.Json.JsonException)
        {
            SetStatus($"{name}: {ex.Message}");
        }
    }

    // So many channels beside each other with nothing in this pattern, the cursor's first if it can be; more channels in the song if there are none
    private int FreeChannels(int many, int from)
    {
        bool Free(int c) => Enumerable.Range(c, many).All(k => k < _song.Channels && Pattern.ChannelEmpty(k));
        var at = Free(Pattern.CursorChannel) && Pattern.CursorChannel >= from ? Pattern.CursorChannel
            : Enumerable.Range(from, Math.Max(0, _song.Channels - from)).Where(Free).Append(-1).First();
        if (at >= 0) return at;
        // After the last channel with something in it
        at = Enumerable.Range(0, _song.Channels).Where(c => !Pattern.ChannelEmpty(c)).Append(-1).Max() + 1;
        at = Math.Min(at, TrackerSong.MaxChannels - many);
        if (at + many > _song.Channels)
        {
            PushUndo();
            _song.Channels = at + many;
            var was = _loading;
            _loading = true;
            ChannelsBox.Value = _song.Channels;
            _loading = was;
            Pattern.ChannelsChanged();
        }
        return at;
    }

    private TrackerPattern PatternOf(int channel) => _song.Patterns[Pattern.PatternIndexOf(channel)];

    private bool ReadAcid(AcidLine line, int channel)
    {
        var p = PatternOf(channel);
        return line.Read([.. Enumerable.Range(0, p.Rows).Select(r => p[r, channel]).Select(c =>
            ((int?)(c.Note >= 0 ? c.Note : null), c.Effect == 'X' || c.Effect2 == 'X', c.Effect == 'Z' || c.Effect2 == 'Z'))]);
    }

    /// <summary>The line in a channel (from 0) of the pattern shown, round and round to its end. The filter's effects that
    /// are there (G, H, I: a knob recorded) stay, where there is room beside an accent and a slide.</summary>
    internal void WriteAcid(AcidLine line, int channel, string? key)
    {
        if (channel < 0 || channel >= _song.Channels || AcidNumber == 0) return;
        PushUndo(key);
        var p = PatternOf(channel);
        for (var r = 0; r < p.Rows; r++)
        {
            var (note, effects) = line.Cell(r);
            var all = effects.Select(c => (Effect: c, Param: 0)).Concat(Swept(p[r, channel])).Take(2).ToList();
            var cell = note is { } n ? new TrackerCell(n, AcidNumber, '\0', 0) : TrackerCell.Empty;
            if (all.Count > 0) cell = cell.WithEffect(all[0].Effect, all[0].Param);
            if (all.Count > 1) cell = cell.WithEffect2(all[1].Effect, all[1].Param);
            p[r, channel] = cell;
        }
        SongChanged();
    }

    private static IEnumerable<(char Effect, int Param)> Swept(TrackerCell c)
    {
        if (c.Effect is 'G' or 'H' or 'I') yield return (c.Effect, c.Param);
        if (c.Effect2 is 'G' or 'H' or 'I') yield return (c.Effect2, c.Param2);
    }

    /// <summary>The line moved to another channel, if there is nothing in that.</summary>
    internal bool MoveAcid(AcidLine line, int from, int to)
    {
        if (to < 0 || to >= _song.Channels) return false;
        if (!Pattern.ChannelEmpty(to)) { SetStatus($"Channel {to + 1} has notes in this pattern: the line stays in channel {from + 1}"); return false; }
        PushUndo();
        var (a, b) = (PatternOf(from), PatternOf(to));
        for (var r = 0; r < a.Rows; r++)
        {
            if (r < b.Rows) b[r, to] = a[r, from];
            a[r, from] = TrackerCell.Empty;
        }
        SongChanged();
        return true;
    }

    /// <summary>The 303 changed: a knob turned in its window, as on the instrument page (recorded in edit mode while the song plays).</summary>
    internal void EditAcid(string key, Action<TrackerInstrument> change, string? label = null, double value = 0)
    {
        if (AcidNumber == 0) return;
        if (Pattern.Instrument != AcidNumber)
        {
            Pattern.Instrument = AcidNumber;
            RefreshInstrumentList();
        }
        if (label is not null && RecordKnob(key, label, value)) return;
        EditInstrument(key, change);
        if (InstrumentPage.IsVisible) RefreshInstrumentPanel();
    }

    // ── A drum groove ────────────────────────────────────────────────

    private readonly HashSet<string> _groovesKits = [];                 // the kits grooves have added to the song

    // The kits added for other grooves that nothing plays any more: gone again (those last in the song, so that no number changes)
    private void TidyKits(string kept)
    {
        var last = _song.Instruments.Count;
        var chosen = _song.Instruments.ElementAtOrDefault(Pattern.Instrument - 1);
        for (var i = last - 1; i >= 0 && _song.Instruments[i] is { IsKit: true } kit; i--)
        {
            if (kit.Name == kept) continue;
            var number = i + 1;
            if (!_groovesKits.Contains(kit.Name) || _song.Patterns.Any(p => Enumerable.Range(0, p.Rows).Any(r => Enumerable.Range(0, TrackerSong.MaxChannels).Any(c => p[r, c].Instrument == number)))) break;
            _song.Instruments.RemoveAt(i);
            foreach (var p in _song.Patterns)
                for (var r = 0; r < p.Rows; r++)
                    for (var c = 0; c < TrackerSong.MaxChannels; c++)
                        if (p[r, c] is { } cell && cell.Instrument > number) p[r, c] = cell.WithNote(cell.Note, cell.Instrument - 1);
        }
        if (_song.Instruments.Count == last) return;
        Pattern.Instrument = Math.Max(1, chosen is null ? _song.Instruments.Count : _song.Instruments.IndexOf(chosen) + 1);
        RefreshInstrumentList();
        RefreshInstrumentPanel();
    }

    internal GrooveWindow OpenGrooves()
    {
        if (_grooves is not null) { _grooves.Activate(); return _grooves; }
        ShowInstrumentPage(false);
        // The channels a groove was written in before (a kit's notes, and nothing else), or four free ones
        bool Drums(int c) => Pattern.ChannelEmpty(c) || Enumerable.Range(1, _song.Instruments.Count).Any(i => _song.Instruments[i - 1].IsKit && Pattern.ChannelOf(c, i));
        var channel = Enumerable.Range(0, Math.Max(0, _song.Channels - DrumGrooves.Lanes + 1))
            .Where(c => !Pattern.ChannelEmpty(c) && Enumerable.Range(c, DrumGrooves.Lanes).All(Drums)).Append(-1).First();
        if (channel < 0) channel = FreeChannels(DrumGrooves.Lanes, 0);
        _grooves = new GrooveWindow(this, channel);
        _grooves.Closed += (_, _) => _grooves = null;
        _grooves.Show(this);
        return _grooves;
    }

    /// <summary>A groove in four channels from <paramref name="channel"/> (from 0) of the pattern shown, in place of what is
    /// there, played by the kit of the library named <paramref name="kit"/> (added to the song if it is not in it).</summary>
    internal void WriteGroove(DrumGroove groove, string kit, int channel, int life, bool fill, int swing, int seed, bool tempo, string? key)
    {
        int Number() => _song.Instruments.FindIndex(i => i.IsKit && i.Name == kit) + 1;
        var added = Number() == 0;
        if (added)
        {
            AddFromLibrary("Kits", kit);                                                // (an undo step, this one's)
            _groovesKits.Add(kit);
        }
        var number = Number();
        if (number == 0) return;
        if (!added) PushUndo(key);
        if (tempo && _song.Tempo != groove.Bpm * _song.Speed / 6)
        {
            _song.Tempo = Math.Clamp(groove.Bpm * _song.Speed / 6, 32, 255);
            var was = _loading;
            _loading = true;
            TempoBox.Value = _song.Tempo;
            _loading = was;
        }
        var lanes = Math.Min(DrumGrooves.Lanes, _song.Channels - channel);
        for (var c = channel; c < channel + lanes; c++)
            for (var r = 0; r < PatternOf(c).Rows; r++) PatternOf(c)[r, c] = TrackerCell.Empty;
        var names = _song.Instruments[number - 1].Kit!.Select(s => s.Short).ToList();
        // (as many ticks late as fit in a row)
        var late = Math.Min(swing, Math.Max(0, _song.Speed - 1));
        foreach (var hit in DrumGrooves.Write(groove, PatternOf(channel).Rows, names, life, fill, late, seed))
        {
            if (hit.Lane >= lanes || hit.Row >= PatternOf(channel + hit.Lane).Rows) continue;
            PatternOf(channel + hit.Lane)[hit.Row, channel + hit.Lane] =
                new TrackerCell(Kits.FirstNote + hit.Pad, number, hit.Late > 0 ? 'E' : '\0', hit.Late > 0 ? 0xD0 + hit.Late : 0, hit.Volume == 64 ? TrackerCell.NoVolume : hit.Volume);
        }
        TidyKits(kit);
        SongChanged();
        SetStatus($"{groove.Name} in channels {channel + 1}–{channel + lanes}, played by {kit}" + (tempo ? "" : $" (it is at home at tempo {groove.Bpm})"));
    }
}
