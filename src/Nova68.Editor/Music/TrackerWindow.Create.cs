using Avalonia.Interactivity;
using Nova68.Music;

namespace Nova68.Editor.Music;

// The Create menu: music made by the tracker for the pattern shown. A 303's line (AcidWindow) in a channel, and a drum
// machine's groove (GrooveWindow) in four, both tried first, heard with the song (Heard), and then written. What is written is notes and effects as any others.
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

    // The library's, while the song has none: it is put in the song with the line
    private TrackerInstrument? _acidOwn;

    internal TrackerInstrument? AcidInstrument
    {
        get
        {
            if (AcidNumber is > 0 and var n) return _song.Instruments[n - 1];
            if (_acidOwn is not null) return _acidOwn;
            try { return _acidOwn = InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, "Bass", "303 Style Saw" + InstrumentLibrary.Extension)); }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Text.Json.JsonException) { SetStatus($"303 Style Saw: {ex.Message}"); }
            return null;
        }
    }

    internal AcidWindow OpenAcid(int? seed = null)
    {
        if (_acid is not null) { _acid.Activate(); return _acid; }
        ShowInstrumentPage(false);
        (_acidNumber, _acidOwn, _lineAt) = (0, null, (-1, -1));
        if (AcidNumber > 0)
        {
            Pattern.Instrument = AcidNumber;
            RefreshInstrumentList();
        }
        // The cursor's channel if a line is there already, else the first with one; a new line goes in a free one
        var line = new AcidLine(seed);
        var order = Enumerable.Range(0, _song.Channels).OrderBy(c => c == Pattern.CursorChannel ? 0 : 1).ToList();
        var channel = AcidNumber == 0 ? -1 : order.FirstOrDefault(c => !Pattern.ChannelEmpty(c) && Pattern.ChannelOf(c, AcidNumber) && ReadAcid(line, c), -1);
        if (channel >= 0) _lineAt = (Pattern.PatternIndexOf(channel), channel);
        _acid = new AcidWindow(this, line, channel >= 0 ? channel : FreeAt(1, GrooveHome is >= 0 and var g ? Enumerable.Range(g, DrumGrooves.Lanes) : []), channel >= 0);
        _acid.Closed += (_, _) =>
        {
            _acid = null;
            TryLine(null, 0);
        };
        _acid.Show(this);
        return _acid;
    }

    // So many channels beside each other with nothing in this pattern, the cursor's first if it can be; after the song's last if there are none.
    // others: those that the other window has its eyes on
    private int FreeAt(int many, IEnumerable<int> others)
    {
        var taken = others.ToHashSet();
        bool Free(int c) => Enumerable.Range(c, many).All(k => k < _song.Channels && !taken.Contains(k) && Pattern.ChannelEmpty(k));
        if (Free(Pattern.CursorChannel)) return Pattern.CursorChannel;
        var at = Enumerable.Range(0, _song.Channels).Where(Free).Append(-1).First();
        if (at < 0) at = Enumerable.Range(0, _song.Channels).Where(c => !Pattern.ChannelEmpty(c)).Concat(taken).Append(-1).Max() + 1;       // (after the last with something in it)
        return Math.Min(at, TrackerSong.MaxChannels - many);
    }

    private TrackerPattern PatternOf(int channel) => _song.Patterns[Pattern.PatternIndexOf(channel)];

    private bool ReadAcid(AcidLine line, int channel) => line.Read(LineIn(channel));

    // What a channel of the pattern shown has, as a line sees it: notes, accents and slides
    private List<(int? Note, bool Accent, bool Slide)> LineIn(int channel)
    {
        var p = PatternOf(channel);
        return [.. Enumerable.Range(0, p.Rows).Select(r => p[r, channel]).Select(c =>
            ((int?)(c.Note >= 0 ? c.Note : null), c.Effect == 'X' || c.Effect2 == 'X', c.Effect == 'Z' || c.Effect2 == 'Z'))];
    }

    private (AcidLine Line, int Channel)? _triedLine;                   // a line heard, but not in the pattern
    private (int Pattern, int Channel) _lineAt = (-1, -1);              // where in the song the window's line is, if it is

    // The channel of the pattern shown that has the window's line (or what has been made of it by hand), or −1
    private int LineHome => _lineAt.Channel is >= 0 and var c && c < _song.Channels && Pattern.PatternIndexOf(c) == _lineAt.Pattern && AcidNumber > 0 && Pattern.ChannelOf(c, AcidNumber) ? c : -1;

    /// <summary>Whether the pattern shown has the line, as it is, in that channel.</summary>
    internal bool LineIsIn(AcidLine line, int channel) => channel < _song.Channels && AcidNumber > 0 && Pattern.ChannelOf(channel, AcidNumber)
        && LineIn(channel) is var there && Enumerable.Range(0, there.Count).All(r => line.Cell(r) is var (note, fx) && there[r] == (note, fx.Contains('X'), fx.Contains('Z')));

    /// <summary>Whether a line may go in a channel (from 0) of the pattern shown: one with nothing in it (and that the drums' window does not write in), or with the 303's own notes.</summary>
    internal bool LineFits(int channel) => channel >= 0 && channel < TrackerSong.MaxChannels
        && (_grooves is null || channel < _groovesAt || channel >= _groovesAt + DrumGrooves.Lanes)
        && (channel >= _song.Channels || Pattern.ChannelEmpty(channel) || AcidNumber > 0 && Pattern.ChannelOf(channel, AcidNumber));

    /// <summary>How many channels there are to choose from: the song's, and one more.</summary>
    internal int ChannelsToChoose => Math.Min(TrackerSong.MaxChannels, _song.Channels + 1);

    /// <summary>A line to be heard in a channel, without it being written (null: none any more).</summary>
    internal void TryLine(AcidLine? line, int channel)
    {
        _triedLine = line is null ? null : (line, channel);
        Replay();
    }

    /// <summary>The line written in a channel of the pattern shown, round and round to its end: one step to undo. False if there is something else there.</summary>
    internal bool WriteLine(AcidLine line, int channel)
    {
        if (!LineFits(channel))
        {
            SetStatus($"Channel {channel + 1} has other notes in pattern {PatternShown:D2}: choose another channel for the line (◀ CH ▶)");
            return false;
        }
        if (AcidInstrument is null || AcidNumber == 0 && _song.Instruments.Count >= 255) return false;
        PushUndo();
        _triedLine = null;
        PutLine(_song, line, channel);
        _lineAt = (Pattern.PatternIndexOf(channel), channel);
        Pattern.Instrument = AcidNumber;
        SongGrown();
        SetStatus($"The line written in channel {channel + 1} of pattern {PatternShown:D2}");
        return true;
    }

    // A line in a song (the one open here, or a copy of it): its instrument, its channel, its notes. The filter's effects that are there (G, H, I: a
    // knob recorded) stay, where there is room beside an accent and a slide; and it goes out of the channel it was in
    private bool PutLine(TrackerSong song, AcidLine line, int channel)
    {
        if (AcidInstrument is not { } inst) return false;
        if (!song.Instruments.Contains(inst))
        {
            if (song.Instruments.Count >= 255) return false;
            song.Instruments.Add(inst);
        }
        var number = song.Instruments.IndexOf(inst) + 1;
        song.Channels = Math.Max(song.Channels, channel + 1);
        TrackerPattern Of(int c) => song.Patterns[Pattern.PatternIndexOf(c)];
        var from = LineHome >= 0 ? LineHome : channel;
        var swept = Enumerable.Range(0, Of(from).Rows).Select(r => Swept(Of(from)[r, from]).ToList()).ToList();
        if (from != channel) for (var r = 0; r < Of(from).Rows; r++) Of(from)[r, from] = TrackerCell.Empty;
        var p = Of(channel);
        for (var r = 0; r < p.Rows; r++)
        {
            var (note, effects) = line.Cell(r);
            var all = effects.Select(c => (Effect: c, Param: 0)).Concat(r < swept.Count ? swept[r] : []).Take(2).ToList();
            var cell = note is { } n ? new TrackerCell(n, number, '\0', 0) : TrackerCell.Empty;
            if (all.Count > 0) cell = cell.WithEffect(all[0].Effect, all[0].Param);
            if (all.Count > 1) cell = cell.WithEffect2(all[1].Effect, all[1].Param);
            p[r, channel] = cell;
        }
        return true;
    }

    private static IEnumerable<(char Effect, int Param)> Swept(TrackerCell c)
    {
        if (c.Effect is 'G' or 'H' or 'I') yield return (c.Effect, c.Param);
        if (c.Effect2 is 'G' or 'H' or 'I') yield return (c.Effect2, c.Param2);
    }

    /// <summary>The 303 changed: a knob turned in its window, as on the instrument page (recorded in edit mode while the song plays, if the line is in the pattern).</summary>
    internal void EditAcid(string key, Action<TrackerInstrument> change, string? label = null, double value = 0)
    {
        if (AcidNumber == 0)
        {
            if (AcidInstrument is not { } own) return;
            change(own);                                                    // (not in the song yet)
            Replay();
            return;
        }
        if (Pattern.Instrument != AcidNumber)
        {
            Pattern.Instrument = AcidNumber;
            RefreshInstrumentList();
        }
        if (label is not null && _triedLine is null && RecordKnob(key, label, value)) return;
        EditInstrument(key, change);
        if (InstrumentPage.IsVisible) RefreshInstrumentPanel();
    }

    // ── What is tried ────────────────────────────────────────────────

    // The song as it is played: with the line and the groove that are tried in it, in place of what their channels have in the pattern shown
    private TrackerSong Heard
    {
        get
        {
            if (_tried is null && _triedLine is null) return _song;
            var song = new TrackerSong
            {
                Title = _song.Title, Speed = _song.Speed, Tempo = _song.Tempo, Channels = _song.Channels, Mode = _song.Mode, Ym = _song.Ym,
                Instruments = [.. _song.Instruments], Order = _song.Order, ChannelOrder = _song.ChannelOrder, Patterns = [.. _song.Patterns],
            };
            var channels = new List<int>();
            if (_tried is not null) channels.AddRange(Enumerable.Range(_groovesAt, DrumGrooves.Lanes));
            if (_triedLine is { } t) channels.AddRange(LineHome >= 0 ? [t.Channel, LineHome] : [t.Channel]);
            foreach (var p in channels.Select(Pattern.PatternIndexOf).Distinct())
            {
                var copy = new TrackerPattern(_song.Patterns[p].Rows);
                for (var r = 0; r < copy.Rows; r++) for (var c = 0; c < TrackerSong.MaxChannels; c++) copy[r, c] = _song.Patterns[p][r, c];
                song.Patterns[p] = copy;
            }
            if (_triedLine is { } line) PutLine(song, line.Line, line.Channel);
            if (_tried is { } g) PutIn(song, g);
            return song;
        }
    }

    // It goes on playing, as the song is now
    private void Replay()
    {
        if (_playMode == PlayMode.Song) TryEngine(() => ChiptuneSynth.TrackUpdate(HeardSong));
        else if (_playMode == PlayMode.Pattern) TryEngine(() => ChiptuneSynth.TrackUpdate(Heard, Pattern.PatternIndex, PositionToPlay));
    }

    // Something has been written: more channels, instruments or another tempo, perhaps
    private void SongGrown()
    {
        var was = _loading;
        _loading = true;
        TempoBox.Value = _song.Tempo;
        ChannelsBox.Value = _song.Channels;
        _loading = was;
        Pattern.ChannelsChanged();
        RefreshInstrumentList();
        SongChanged();
    }

    // The song has gone back (or forth) a step, or is another one: what was written may be out of it
    private void TellCreators(bool another = false)
    {
        if (another) (_acidNumber, _lineAt) = (0, (-1, -1));
        _acid?.Look();
        _grooves?.Undone();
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

    /// <summary>A groove as it is to be written: its drums, the kit that plays them, and how (<see cref="DrumGrooves.Write(DrumPattern, int, IReadOnlyList{string}, int, bool, int, int, (int, int)?)"/>).</summary>
    internal sealed record Groove(DrumPattern Drums, string Kit, int Life, bool Fill, int Swing, int Seed, bool Tempo, (int Least, int Most)? Each);

    private Groove? _tried;                                             // a groove heard, but not in the pattern
    private int _groovesAt;

    internal GrooveWindow OpenGrooves()
    {
        if (_grooves is not null) { _grooves.Activate(); return _grooves; }
        ShowInstrumentPage(false);
        // The channels a groove was written in before, or four free ones
        var channel = GrooveHome;
        var there = channel >= 0 ? ReadGroove(channel) : null;
        _groovesAt = channel >= 0 ? channel : FreeAt(DrumGrooves.Lanes, _acid is null ? [] : [_acid.Channel]);
        _grooves = new GrooveWindow(this, _groovesAt, there);
        _grooves.Closed += (_, _) =>
        {
            _grooves = null;
            TryGroove(null);
        };
        _grooves.Show(this);
        return _grooves;
    }

    // The first of the four channels of the pattern shown that the drums are in (or are to be, in their window), or −1
    private int GrooveHome => _grooves is not null ? _groovesAt : Enumerable.Range(0, Math.Max(0, _song.Channels - DrumGrooves.Lanes + 1))
        .Where(c => !Pattern.ChannelEmpty(c) && c != _acid?.Channel && Enumerable.Range(c, DrumGrooves.Lanes).All(k => DrumsOnly(k) && k != _acid?.Channel)).Append(-1).First();

    // Whether a channel has nothing in the pattern shown but a kit's notes, or nothing at all
    private bool DrumsOnly(int c) => Pattern.ChannelEmpty(c) || Enumerable.Range(1, _song.Instruments.Count).Any(i => _song.Instruments[i - 1].IsKit && Pattern.ChannelOf(c, i));

    // The drums there are in four channels of the pattern shown, as a groove to change
    private DrumPattern? ReadGroove(int channel)
    {
        var strokes = new List<(int, string, int)>();
        string? kit = null;
        for (var c = channel; c < channel + DrumGrooves.Lanes; c++)
            for (var r = 0; r < PatternOf(c).Rows; r++)
            {
                var cell = PatternOf(c)[r, c];
                if (cell.Note < Kits.FirstNote || cell.Instrument < 1 || cell.Instrument > _song.Instruments.Count || _song.Instruments[cell.Instrument - 1] is not { IsKit: true } inst) continue;
                var pad = cell.Note - Kits.FirstNote;
                if (pad >= inst.Kit!.Count) continue;
                kit ??= inst.Name;
                strokes.Add((r, inst.Kit[pad].Short, cell.Volume == TrackerCell.NoVolume ? 64 : cell.Volume));
            }
        return kit is null ? null : DrumPattern.Read(strokes, "In the pattern now", kit);
    }

    /// <summary>A groove to be heard, without it being written (null: none any more, the song as it is).</summary>
    internal void TryGroove(Groove? groove)
    {
        _tried = groove;
        Replay();
    }

    /// <summary>The groove written in the pattern shown, in place of what its four channels have there: one step to undo.</summary>
    internal bool WriteGroove(Groove g)
    {
        if (Enumerable.Range(_groovesAt, DrumGrooves.Lanes).FirstOrDefault(c => c < _song.Channels && !DrumsOnly(c), -1) is >= 0 and var taken)
        {
            SetStatus($"Channel {taken + 1} has other notes in pattern {PatternShown:D2}, and the groove would take their place: nothing written");
            return false;
        }
        PushUndo();
        _tried = null;
        var had = _song.Instruments.Count;
        if (!PutIn(_song, g)) { SetStatus($"The library has no kit called {g.Kit}"); return false; }
        if (_song.Instruments.Count > had) _groovesKits.Add(g.Kit);
        TidyKits(g.Kit);
        SongGrown();
        SetStatus($"{g.Drums.Name} written in channels {_groovesAt + 1}–{_groovesAt + DrumGrooves.Lanes}, played by {g.Kit}" + (g.Tempo ? "" : $" (it is at home at tempo {g.Drums.Bpm})"));
        return true;
    }

    /// <summary>The short names of a kit's sounds: the song's kit of that name, or the library's.</summary>
    internal List<(string Short, string Name)> SoundsOf(string kit) => [.. (KitNamed(_song, kit)?.Kit ?? []).Select(s => (s.Short, s.Name))];

    private static TrackerInstrument? KitNamed(TrackerSong song, string name)
    {
        if (song.Instruments.Find(i => i.IsKit && i.Name == name) is { } there) return there;
        try { return InstrumentLibrary.Load(Path.Combine(InstrumentLibrary.Folder, "Kits", name + InstrumentLibrary.Extension)); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Text.Json.JsonException) { return null; }
    }

    // A groove in a song (the one open here, or a copy of it): its kit, its channels, its notes
    private bool PutIn(TrackerSong song, Groove g)
    {
        if (KitNamed(song, g.Kit) is not { IsKit: true } kit) return false;
        if (!song.Instruments.Contains(kit))
        {
            if (song.Instruments.Count >= 255) return false;
            song.Instruments.Add(kit);
        }
        var number = song.Instruments.IndexOf(kit) + 1;
        song.Channels = Math.Max(song.Channels, _groovesAt + DrumGrooves.Lanes);
        if (g.Tempo) song.Tempo = Math.Clamp(g.Drums.Bpm * song.Speed / 6, 32, 255);
        TrackerPattern Of(int channel) => song.Patterns[Pattern.PatternIndexOf(channel)];
        for (var c = _groovesAt; c < _groovesAt + DrumGrooves.Lanes; c++)
            for (var r = 0; r < Of(c).Rows; r++) Of(c)[r, c] = TrackerCell.Empty;
        // (as many ticks late as fit in a row)
        var late = Math.Min(g.Swing, Math.Max(0, song.Speed - 1));
        foreach (var hit in DrumGrooves.Write(g.Drums, Of(_groovesAt).Rows, [.. kit.Kit!.Select(s => s.Short)], g.Life, g.Fill, late, g.Seed, g.Each))
        {
            var c = _groovesAt + hit.Lane;
            if (hit.Row >= Of(c).Rows) continue;
            Of(c)[hit.Row, c] = new TrackerCell(Kits.FirstNote + hit.Pad, number, hit.Late > 0 ? 'E' : '\0', hit.Late > 0 ? 0xD0 + hit.Late : 0, hit.Volume == 64 ? TrackerCell.NoVolume : hit.Volume);
        }
        return true;
    }
}
