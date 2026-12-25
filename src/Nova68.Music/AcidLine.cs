namespace Nova68.Music;

/// <summary>A step of a 303's line: how many semitones over the line's root, whether it sounds (its note is kept while
/// it rests), whether it is accented, and whether it is held and slid into the next.</summary>
public readonly record struct AcidStep(int Note, bool On, bool Slide, bool Accent);

/// <summary>
/// A line for a TB-303 (the tracker's 303 Line): its steps, and chance to make them by. A line by chance has its root
/// often, some of the scale's better notes and jumps of an octave, and its second half goes much as its first, so that
/// it sounds as one that somebody meant. Each part can be made anew by itself: the notes, which steps rest, the slides
/// and the accents.
/// </summary>
public sealed class AcidLine
{
    public const int MostSteps = 32, MostOver = 24;         // (notes up to two octaves over the root)

    /// <summary>The scales, semitones over the root.</summary>
    public static readonly (string Name, int[] Notes)[] Scales =
    [
        ("Minor Pentatonic", [0, 3, 5, 7, 10]), ("Minor", [0, 2, 3, 5, 7, 8, 10]), ("Phrygian", [0, 1, 3, 5, 7, 8, 10]),
        ("Dorian", [0, 2, 3, 5, 7, 9, 10]), ("Harmonic Minor", [0, 2, 3, 5, 7, 8, 11]), ("Blues", [0, 3, 5, 6, 7, 10]),
        ("Major", [0, 2, 4, 5, 7, 9, 11]), ("Major Pentatonic", [0, 2, 4, 7, 9]), ("Whole Tones", [0, 2, 4, 6, 8, 10]),
        ("Octaves", [0]), ("Chromatic", [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
    ];

    private readonly Random _random;

    public AcidLine(int? seed = null) => _random = seed is { } s ? new Random(s) : new Random();

    /// <summary>The root as a MIDI note (33: A-1).</summary>
    public int Root { get; set; } = 33;
    public int Scale { get; set; }

    /// <summary>How many steps sound, slide, are accented, and are an octave up, in percent.</summary>
    public int Notes { get; set; } = 80;
    public int Slides { get; set; } = 30;
    public int Accents { get; set; } = 35;
    public int Octaves { get; set; } = 35;

    private AcidStep[] _steps = new AcidStep[16];
    public IReadOnlyList<AcidStep> Steps => _steps;

    /// <summary>How many steps before it comes round. Made longer, what there is goes on in the new ones.</summary>
    public int Length
    {
        get => _steps.Length;
        set
        {
            var n = Math.Clamp(value, 1, MostSteps);
            _steps = [.. Enumerable.Range(0, n).Select(i => _steps[i % _steps.Length])];
        }
    }

    public AcidStep this[int step]
    {
        get => _steps[step];
        set => _steps[step] = value with { Note = Math.Clamp(value.Note, 0, MostOver) };
    }

    /// <summary>All its steps, to go back to later (<see cref="Restore"/>).</summary>
    public AcidStep[] Copy() => [.. _steps];

    public void Restore(AcidStep[] steps) => _steps = [.. steps.Take(MostSteps)];

    // ── By chance ────────────────────────────────────────────────────

    /// <summary>A new line.</summary>
    public void New()
    {
        NewRhythm();
        NewNotes();
        NewSlides();
        NewAccents();
    }

    private bool Chance(double percent) => _random.NextDouble() * 100 < percent;

    // The second half as the first, but for some of it
    private void Echoed(double anew, Func<int, AcidStep> make, Func<AcidStep, AcidStep, AcidStep> take)
    {
        var half = _steps.Length / 2;
        for (var i = 0; i < _steps.Length; i++)
            _steps[i] = half >= 4 && i >= half && !Chance(anew) ? take(_steps[i], _steps[i - half]) : make(i);
    }

    /// <summary>Which steps sound and which rest: the first always sounds, those on a beat more often.</summary>
    public void NewRhythm() =>
        Echoed(35, i => _steps[i] with { On = i == 0 || Chance(Notes is <= 0 or >= 100 ? Notes : Notes + (i % 4 == 0 ? 10 : i % 4 == 3 ? -6 : 0)) },
            (step, before) => step with { On = before.On });

    /// <summary>Other notes for the steps, those that rest too.</summary>
    public void NewNotes() => Echoed(40, i => _steps[i] with { Note = SomeNote(i) }, (step, before) => step with { Note = before.Note });

    private int SomeNote(int i)
    {
        var scale = Scales[Math.Clamp(Scale, 0, Scales.Length - 1)].Notes;
        // The root more often than all others together at the line's start, and half as often elsewhere
        var note = i == 0 || Chance(42) ? 0 : scale[_random.Next(scale.Length)];
        // The fifth and the seventh rather than a note a step from the root
        if (note is 1 or 2 && Chance(50)) note = scale.Contains(7) ? 7 : 0;
        if (Chance(Octaves)) note += 12;
        if (note is > 0 and < 12 && Chance(Octaves / 5.0)) note += 12;
        return Math.Min(note, MostOver);
    }

    /// <summary>Other slides: from steps that sound, mostly to one that sounds at another pitch.</summary>
    public void NewSlides()
    {
        for (var i = 0; i < _steps.Length; i++)
        {
            var (step, next) = (_steps[i], _steps[(i + 1) % _steps.Length]);
            var much = !step.On || !next.On ? 0 : next.Note == step.Note ? Slides * 0.4 : Slides * 1.25;
            _steps[i] = step with { Slide = Chance(much) };
        }
    }

    /// <summary>Other accents, off the beat a little more often than on it.</summary>
    public void NewAccents()
    {
        for (var i = 0; i < _steps.Length; i++)
            _steps[i] = _steps[i] with { Accent = _steps[i].On && Chance(Accents * (i % 4 == 0 ? 0.8 : 1.07)) };
    }

    // ── By hand ──────────────────────────────────────────────────────

    /// <summary>All of it a step later (or earlier), round its end.</summary>
    public void Shift(int by)
    {
        var n = _steps.Length;
        _steps = [.. Enumerable.Range(0, n).Select(i => _steps[((i - by) % n + n) % n])];
    }

    /// <summary>The note of the scale nearest to <paramref name="over"/> semitones over the root.</summary>
    public int InScale(int over)
    {
        var scale = Scales[Math.Clamp(Scale, 0, Scales.Length - 1)].Notes;
        return Enumerable.Range(0, MostOver + 1).Where(n => scale.Contains(n % 12)).MinBy(n => (Math.Abs(n - over), n));
    }

    /// <summary>Its notes put into its scale (another scale chosen).</summary>
    public void Fit()
    {
        for (var i = 0; i < _steps.Length; i++) _steps[i] = _steps[i] with { Note = InScale(_steps[i].Note) };
    }

    // ── In a pattern ─────────────────────────────────────────────────

    /// <summary>What a step is in a pattern: its note, null for a rest, and its effects, X00 its accent and Z00 its slide.</summary>
    public (int? Note, char[] Effects) Cell(int row)
    {
        var step = _steps[row % _steps.Length];
        if (!step.On) return (null, []);
        return (Root + step.Note, (step.Accent, step.Slide) switch { (true, true) => ['X', 'Z'], (true, _) => ['X'], (_, true) => ['Z'], _ => [] });
    }

    /// <summary>A line as a channel of a pattern has it: its notes (null: none) and whether X and Z are on their rows. The
    /// root becomes its lowest note's, and its length the shortest it comes round in (8, 16 or 32). False if it has no
    /// notes, or they are further apart than a line's.</summary>
    public bool Read(IReadOnlyList<(int? Note, bool Accent, bool Slide)> rows)
    {
        var sounding = rows.Where(r => r.Note is not null).Select(r => r.Note!.Value).ToList();
        if (sounding.Count == 0) return false;
        int low = sounding.Min(), high = sounding.Max();
        // (the root as it was, if the line keeps to it)
        var root = low >= Root && high <= Root + MostOver ? Root : low;
        if (high > root + MostOver) return false;
        var length = new[] { 8, 16, 32 }.FirstOrDefault(n => n <= rows.Count && Enumerable.Range(0, rows.Count).All(r => rows[r] == rows[r % n]), 0);
        if (length == 0) length = Math.Min(rows.Count, 16);
        Root = root;
        _steps = [.. rows.Take(length).Select(r => new AcidStep((r.Note ?? root) - root, r.Note is not null, r.Slide, r.Accent))];
        return true;
    }
}

/// <summary>A line with a name: a ready-made one (<see cref="All"/>), or one that has been kept.</summary>
/// <param name="Root">Its lowest note (MIDI).</param>
/// <param name="Scale">Its scale's name (<see cref="AcidLine.Scales"/>).</param>
public sealed record NamedLine(string Name, int Root, string Scale, AcidStep[] Steps)
{
    /// <summary>Its scale's place among them (the first, if there is none of that name).</summary>
    [System.Text.Json.Serialization.JsonIgnore]
    public int ScaleNumber => Math.Max(0, Array.FindIndex(AcidLine.Scales, s => s.Name == Scale));

    public static NamedLine Of(AcidLine line, string name) => new(name, line.Root, AcidLine.Scales[line.Scale].Name, line.Copy());

    // Steps as they are written here: semitones over the root, ! an accent, ~ a slide into the next, a dot a rest
    private static NamedLine Line(string name, string scale, string steps, int root = 33) => new(name, root, scale, [.. steps.Split(' ', StringSplitOptions.RemoveEmptyEntries).Select(s =>
        s == "." ? new AcidStep(0, false, false, false) : new AcidStep(int.Parse(s.TrimEnd('!', '~'), System.Globalization.CultureInfo.InvariantCulture), true, s.Contains('~'), s.Contains('!')))]);

    public static readonly NamedLine[] All =
    [
        Line("Silver Box", "Minor", "0! 0 12~ 0 . 0! 3~ 15 0 . 12! 10~ 7 0 10!~ 12"),
        Line("Rolling", "Minor Pentatonic", "0! 0 0 12~ 0 0 0! 0 3 0 0 12~ 0! 10~ 0 0"),
        Line("Squelch", "Minor Pentatonic", "0! . 12~ 24 . 12! . 0~ 12 . 3! 0~ 12 . 10~ 0"),
        Line("Hypnosis", "Minor Pentatonic", "0 0 3~ 0 0! 0 3~ 5 0 0 3~ 0 0! 10~ 7 5"),
        Line("Night Bus", "Minor", "0! . . 0 7~ 8 . 0 . 0! . 7~ 5 3 . 2~"),
        Line("Basement", "Phrygian", "0! 1~ 0 . 0 12! 1~ 0 . 0 1!~ 3 1 0 . 10~"),
        Line("Up and Down", "Octaves", "0! 12 0~ 12 0 . 12! 0 0~ 24 . 0 12! 0 . 12~"),
        Line("Warehouse", "Minor Pentatonic", "0! 0~ 3 . 0 . 0! . 0~ 5 . 3! 0 . 0~ 10"),
        Line("Lazy", "Minor", "0! . . . 7~ 5 . . 3! . . 0~ 10 . . ."),
        Line("Too Much Coffee", "Minor Pentatonic", "0! 3 12~ 10 0! 3 12~ 15 0! 3 12~ 10 7! 5~ 3 0"),
        Line("Blue Hour", "Blues", "0! . 3~ 5 6!~ 7 . 0 . 10 7~ 6 5! 3~ 0 ."),
        Line("Sunrise", "Major Pentatonic", "0! 4~ 7 . 9 12!~ 16 . 12 9~ 7 . 4! 7~ 2 0", 36),
        Line("Long Way Home", "Dorian", "0! 0 9~ 10 0 . 7! 5~ 9 0 0 3~ 5! 7 . 9~ 0! 0 9~ 12 0 . 10! 9~ 7 0 0 3~ 2!~ 5 . 10~"),
    ];
}
