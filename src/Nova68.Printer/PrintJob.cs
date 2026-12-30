using System.Text;

namespace Nova68.Printer;

/// <summary>
/// A dot struck on the paper: where (inches from the left edge and from the first page's top), when
/// (seconds), and in which of a colour ribbon's inks (ESC r: 0 black, 1 magenta, 2 cyan, 3 violet,
/// 4 yellow, 5 orange, 6 green); Fine: struck by one of a 24-pin head's thinner pins.
/// </summary>
public readonly record struct Dot(float X, float Y, float Time, byte Colour = 0, bool Fine = false);

/// <summary>
/// What a laser printer leaves on a sheet: toner over W × H inches from (X, Y), its edges on the 300
/// dots an inch it prints at; Time: when that part of the sheet comes out of it. Colour: black, or on
/// a colour laser printer the ink it was sent in (ESC r, as a ribbon's: 1 magenta, 2 cyan, 4 yellow;
/// 3, 5 and 6 two of them, one over the other).
/// </summary>
public readonly record struct Mark(float X, float Y, float W, float H, float Time, byte Colour = 0);

/// <summary>The head's way across a line: from X0 to X1 between T0 and T1 (its row at Y).</summary>
public readonly record struct HeadPass(float T0, float T1, float X0, float X1, float Y, int Dots);

/// <summary>The carriage taken, not printing, to where the next line starts, between T0 and T1 (its stepper motor heard).</summary>
public readonly record struct Return(float T0, float T1, float X0, float X1);

/// <summary>The paper fed: from line Y0 to Y1 between T0 and T1.</summary>
public readonly record struct Feed(float T0, float T1, float Y0, float Y1);

/// <summary>
/// What a 9-pin dot matrix printer does with what it is sent (ESC/P, as an Epson FX does it): each dot
/// it strikes, when and where, its head's passes along the lines (text both ways, as an FX did: each
/// line from the end of it the head is nearer, so it goes on from where the line before left it; graphics
/// always left to right, the carriage brought back for each line, so that their columns stand in line) and the paper fed. The paper is fan-fold, 9.5 inches wide (half an inch of tractor holes at each
/// side) and 11 inches a page.
/// </summary>
public sealed class PrintJob
{
    public const float PaperWidth = 9.5f, PageHeight = 11f;
    public const float LeftMargin = 0.75f;              // where a line starts (the tractor strip and a quarter inch)
    public const float LineWidth = 8f;                  // 80 columns of pica
    public const float TopMargin = 0.5f, BottomMargin = 0.5f;
    public const float PinPitch = 1f / 72f;             // the pins' rows
    public const float HeadSpeed = 8f;                  // inches a second (80 characters of pica)
    public const float ReturnSpeed = 24f;               // the carriage brought back (a third of a second across)
    public const float FinePitch = 1f / 180f;           // a 24-pin head's rows
    public const float FineSpeed = 6f;                  // … and its speed: letter quality takes longer
    private const int LaserRows = 0x1000_0000;          // (a column of ESC * 30: 8 rows 1/300 inch apart, bit 7 the top one)
    private const int DenseRows = 0x0800_0000;          // (a column of graphics of 144 an inch or more: a 24-pin head strikes it with its thinner pins)
    private const int FineLetter = 0x4000_0000, FineRows = 0x2000_0000;   // (a column of 24 pins: a letter's; one of the 9 pins' dots on its rows)
    public const float FeedSpeed = 2.5f;                 // inches of paper a second

    public const float LaserPitch = 1f / 300f;          // a laser printer's dots
    public const float SheetSpeed = 2f;                 // … its sheets through it, inches a second (8 pages a minute)
    public const float WarmUp = 2.5f, Between = 1.5f;   // … its mirror run up before the first, and from sheet to sheet

    public List<Dot> Dots { get; } = [];
    /// <summary>A laser printer's toner (it strikes no dots), down the paper.</summary>
    public List<Mark> Marks { get; } = [];
    public List<HeadPass> Passes { get; } = [];
    public List<Feed> Feeds { get; } = [];
    public List<Return> Returns { get; } = [];
    public int Pages { get; private set; } = 1;
    public float Duration { get; private set; }

    /// <summary>The printer's letters: the ROM's 8×8 font (Latin-1), 8 bytes each, bit 7 the leftmost.</summary>
    private static readonly byte[] Font = LoadFont();

    /// <summary>A letter of the printer's (the ROM's) font: 8 rows, bit 7 the leftmost.</summary>
    internal static ReadOnlySpan<byte> Glyph(int code) => Font.AsSpan((code & 0xFF) * 8, 8);

    private static byte[] LoadFont()
    {
        using var s = typeof(PrintJob).Assembly.GetManifestResourceStream("Nova68.PrinterFont")!;
        using var r = new StreamReader(s);
        var bytes = new List<byte>();
        string? line;
        while ((line = r.ReadLine()) is not null)
        {
            var t = line.Trim();
            if (!t.StartsWith("dc.b")) continue;
            var values = t[4..].Split(';')[0].Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
            foreach (var v in values) bytes.Add(Convert.ToByte(v.TrimStart('$'), 16));
        }
        return [.. bytes];
    }

    // What the printer is set to
    private float _cpi = 10, _lineSpacing = 1f / 6;
    private bool _bold, _italic, _underline, _wide, _wideLine, _condensed;
    private byte _colour;

    // Where it is: the line being gathered (each column of dots at its place), the paper, the head
    private readonly List<(float X, int Pins)> _columns = [];
    // The page as it is laid out: upright, the paper's own; landscape (sideways), turned a quarter
    // to the right: 10 inches of line (90 columns of the turned letters, 8 dots of 1/72 inch each)
    // and 8 of page, printed as dots across the paper as the program Sideways did
    private readonly bool _landscape;
    private readonly float _left = LeftMargin, _width = LineWidth, _top = TopMargin, _bottom = BottomMargin, _page = PageHeight;
    private float _x, _y, _head, _time;

    private readonly int _pins;

    /// <summary>Its head's pins: 9 (draft: each dot seen), 24 (letter quality: letters of its own, their strokes whole), or
    /// none: 300 a laser printer (<see cref="Laser"/>), 301 a colour laser printer (<see cref="InColour"/>).</summary>
    public int Pins => _pins;

    /// <summary>A colour laser printer's (<see cref="Pins"/>).</summary>
    public const int ColourLaser = 301;

    /// <summary>
    /// A laser printer, 300 dots an inch: a page at a time on sheets, nothing struck — the same letters
    /// as 24 pins' drawn smooth, graphics' dots whole squares (a colour ribbon's inks greys: a smaller
    /// square the lighter the ink), each sheet out whole, 8 a minute.
    /// </summary>
    public bool Laser => _pins is 300 or ColourLaser;

    /// <summary>
    /// A colour laser printer: a laser printer with four toners, black, cyan, magenta and yellow. What it is
    /// sent in an ink (ESC r) is that toner, whole dots of it (the one-toner laser printer makes greys of the
    /// inks), and ESC &lt; takes the sheet back to its top, for the next toner over what is on it: a page is
    /// sent a toner at a time.
    /// </summary>
    public bool InColour => _pins == ColourLaser;

    private float Speed => _pins == 24 ? FineSpeed : HeadSpeed;

    private PrintJob(bool landscape = false, int pins = 9)
    {
        _pins = pins is 24 or 300 or ColourLaser ? pins : 9;
        _landscape = landscape;
        if (landscape) (_left, _width, _top, _bottom, _page) = (0.5f, 10f, LeftMargin, LeftMargin, PaperWidth);
        _x = _head = _left;
        _y = _down = _top;
    }

    /// <summary>Whether it was printed sideways.</summary>
    public bool Landscape => _landscape;
    private bool _oneWay;                                // (sideways: its bands are graphics)

    /// <summary>What the printer was sent, printed.</summary>
    public static PrintJob Print(ReadOnlySpan<byte> data, bool landscape = false, int pins = 9)
    {
        var own = Sideways(data);
        landscape = own ?? landscape;
        var job = new PrintJob(landscape, pins);
        job.Run(data);
        if (job.Laser) job.Sheets();
        else if (landscape) job.Turn(own == true);
        return job;
    }

    /// <summary>
    /// Pages <paramref name="first"/> to <paramref name="last"/> (from 1; last 0: to its end) of what the printer was
    /// sent, <paramref name="copies"/> times over: its bytes, cut where the printer begins its pages as it lays them out
    /// (so by its paper upright or sideways), what set the printer before them (bold, the pitch, the line spacing, the
    /// ribbon …) sent first, each copy from a page's top. All of it once: as it is. No such pages: nothing.
    /// </summary>
    public static byte[] Select(ReadOnlySpan<byte> data, int first, int last, int copies, bool landscape = false, int pins = 9)
    {
        copies = Math.Clamp(copies, 1, 99);
        first = Math.Max(1, first);
        if (first == 1 && last <= 0 && copies == 1) return data.ToArray();
        var own = Sideways(data);
        var head = own is null ? 0 : 3;                                 // (ESC ~ n stays at its start)
        var job = new PrintJob(own ?? landscape, pins) { _cuts = [head], _sets = [] };
        job.Run(data);
        var cuts = job._cuts;
        var pages = cuts.Count;
        if (pages > 1 && job._inked < cuts[^1]) pages--;                // (the last begun and nothing on it: none)
        if (last <= 0 || last > pages) last = pages;
        if (first > last) return [];
        int from = cuts[first - 1], to = last < cuts.Count ? cuts[last] : data.Length;
        var o = new List<byte>(data.Length);
        o.AddRange(data[..head]);
        for (var c = 0; c < copies; c++)
        {
            if (c > 0) { o.Add(27); o.Add((byte)'@'); }                 // (the printer as it was first set …
            foreach (var (a, b) in job._sets)                           //  … and as it was at the page's top)
                if (b <= from) o.AddRange(data[a..b]);
            o.AddRange(data[from..to]);
            if (c < copies - 1 && last >= cuts.Count) o.Add(12);        // (its last page not ended: the next copy's a new one)
        }
        return [.. o];
    }

    // Select's: where its pages begin in what it was sent, what of it set the printer (not its text, graphics and
    // feeds), and where its last text or graphics was
    private List<int>? _cuts;
    private List<(int From, int To)>? _sets;
    private int _inked = -1;

    private void Track(ReadOnlySpan<byte> d, int at, int end)
    {
        var b = d[at];
        var esc = b == 27 && at + 1 < d.Length ? (char)d[at + 1] : '\0';
        if (b >= 32 || esc is 'K' or 'L' or 'Y' or 'Z' or '*') _inked = at;
        else if (b is 15 or 18 || (b == 27 && esc is not ('J' or '+' or '<' or '~' or '\0'))) _sets!.Add((at, Math.Min(end, d.Length)));
        while (_cuts!.Count <= _pageNo) _cuts.Add(Math.Min(end, d.Length));
    }

    /// <summary>
    /// What a printout says of its own pages, where it starts with ESC ~ n: 1 sideways (laid out turned a
    /// quarter, 10 inches of line and 8 of page), 0 upright — whatever the printer is set to (a page layout
    /// program's pages are its own: Folio's landscape pages). Null: it says nothing, the printer's setting.
    /// </summary>
    public static bool? Sideways(ReadOnlySpan<byte> data) =>
        data.Length >= 3 && data[0] == 27 && data[1] == '~' ? (data[2] & 1) != 0 : null;

    // A laser printer's sheets: its marks turned onto the sheet if the page is laid out sideways, down
    // the paper, and when each comes out — the mirror run up, then a sheet after the other, top first
    private void Sheets()
    {
        foreach (var (x, y, width, colour, own, end) in _squares) Square(x, y, width, colour, own, end);
        _squares.Clear();
        Array.Fill(_run, -1);
        if (_landscape)
            for (var i = 0; i < Marks.Count; i++)
            {
                var m = Marks[i];
                var sheet = MathF.Floor(m.Y / _page);
                Marks[i] = new Mark(m.Y - sheet * _page, sheet * PageHeight + PageHeight - (m.X + m.W), m.H, m.W, 0, m.Colour);
            }
        Marks.Sort((a, b) => a.Y.CompareTo(b.Y));
        Pages = Marks.Count == 0 ? 1 : (int)(Marks[^1].Y / PageHeight) + 1;
        Feeds.Clear();
        var through = PageHeight / SheetSpeed;
        for (var p = 0; p < Pages; p++)
        {
            var t0 = WarmUp + p * (through + Between);
            Feeds.Add(new Feed(t0, t0 + through, p * PageHeight, (p + 1) * PageHeight));
        }
        for (var i = 0; i < Marks.Count; i++)
        {
            var m = Marks[i];
            var p = Math.Min(Pages - 1, (int)(m.Y / PageHeight));
            Marks[i] = m with { Time = Feeds[p].T0 + (m.Y - p * PageHeight) / SheetSpeed };
        }
        Duration = Feeds[^1].T1 + 1f;                                   // (and it runs down)
    }

    // Sideways: the page laid out turned onto the paper (its lines down the paper from the bottom of
    // each sheet, its top at the paper's left), each dot on a row of pins, and printed again as the
    // printer would: a band of 8 rows a pass, left to right, the paper fed between them. A printout
    // that laid its own pages out sideways (thirds: a page of graphics) keeps its dots a 216th of an
    // inch apart across the paper too: 9 pins strike a band in three passes, the paper fed a 216th
    // between them, as they do its rows.
    private void Turn(bool thirds = false)
    {
        _oneWay = true;
        var fine = _pins == 24;                                         // (24 pins: a band of 24 of its rows)
        thirds &= !fine;
        var pitch = fine ? FinePitch : thirds ? PinPitch / 3 : PinPitch;
        var rows = fine || thirds ? 24 : 8;
        var passes = thirds ? 3 : 1;
        var dots = Dots.Select(d =>
        {
            var sheet = MathF.Floor(d.Y / _page);
            var x = d.Y - sheet * _page;
            var y = sheet * PageHeight + PageHeight - d.X;
            return (X: x, Row: (int)MathF.Round(y / pitch), d.Colour, d.Fine);
        }).OrderBy(d => d.Row).ThenBy(d => d.Colour).ThenBy(d => d.X).ToList();
        Dots.Clear(); Passes.Clear(); Feeds.Clear(); Returns.Clear();
        _x = _head = LeftMargin;
        _y = TopMargin;
        _time = 0;
        _colour = 0;
        for (var i = 0; i < dots.Count;)
        {
            var row = dots[i].Row;                                       // a band: these 8 rows
            var band = dots.Skip(i).TakeWhile(d => d.Row < row + rows).ToList();
            i += band.Count;
            for (var pass = 0; pass < passes; pass++)                      // (thirds: every third row a pass)
            {
                var struck = thirds ? band.Where(d => (d.Row - row) % 3 == pass).ToList() : band;
                if (struck.Count == 0) continue;
                var y = (row + pass) * pitch;
                if (y > _y + 0.0001f) Feed(y);
                foreach (var ink in struck.GroupBy(d => d.Colour))         // (a pass for each ink)
                {
                    _colour = ink.Key;
                    foreach (var column in ink.GroupBy(d => (MathF.Round(d.X * 1000), d.Fine)))
                    {
                        var pins = 0;
                        foreach (var d in column) pins |= fine ? 1 << (d.Row - row) : 0x80 >> ((d.Row - row) / passes);
                        _columns.Add((column.First().X, fine ? pins | (column.Key.Fine ? FineLetter : FineRows) : pins));
                    }
                    PrintLine();
                }
            }
        }
        var last = (int)(_y / PageHeight);
        Feed((last + 1) * PageHeight + TopMargin);
        Duration = _time;
        Pages = Dots.Count == 0 ? 1 : (int)(Dots.Max(d => d.Y) / PageHeight) + 1;
    }

    private void Run(ReadOnlySpan<byte> d)
    {
        for (var i = 0; i < d.Length; i++)
        {
            var b = d[i];
            var at = i;
            switch (b)
            {
                case 13: PrintLine(); _x = _left; break;                                // CR
                case 10: PrintLine(); _x = _left; LineFeed(_lineSpacing); _wideLine = false; break;
                case 12: PrintLine(); _x = _left; FormFeed(); break;                    // FF
                case 9:                                                                         // TAB: every 8 columns
                    var col = (int)MathF.Round((_x - _left) * _cpi);
                    _x = _left + (col / 8 + 1) * 8 / _cpi;
                    break;
                case 8: _x = MathF.Max(_left, _x - CharWidth()); break;                  // BS
                case 14: _wideLine = true; break;                                               // SO: wide to the line's end
                case 20: _wideLine = false; break;                                              // DC4
                case 15: _condensed = true; break;                                              // SI: condensed
                case 18: _condensed = false; break;                                             // DC2
                case 27:
                    i = Escape(d, i + 1) - 1;
                    break;
                default:
                    if (b < 32) break;
                    var code = (int)b;
                    if (b is >= 0xC2 and <= 0xC3 && i + 1 < d.Length && (d[i + 1] & 0xC0) == 0x80)    // (UTF-8 for Latin-1)
                        code = ((b & 0x1F) << 6) | (d[++i] & 0x3F);
                    Char(code);
                    break;
            }
            if (_cuts is not null) Track(d, at, i + 1);
        }
        PrintLine();
        Duration = _time;
        Pages = Dots.Count == 0 ? 1 : (int)(Dots.Max(d => d.Y) / _page) + 1;
    }

    // ESC and what follows it from D[i] → the index after it
    private int Escape(ReadOnlySpan<byte> d, int i)
    {
        if (i >= d.Length) return i;
        var arg1 = i + 1 < d.Length ? d[i + 1] : 0;
        static bool On(int n) => n is 1 or '1';
        switch ((char)d[i])
        {
            case '@': PrintLine(); _colour = 0; _cpi = 10; _lineSpacing = 1f / 6; _bold = _italic = _underline = _wide = _wideLine = _condensed = false; return i + 1;
            case 'E' or 'G': _bold = true; return i + 1;
            case 'F' or 'H': _bold = false; return i + 1;
            case '4': _italic = true; return i + 1;
            case '5': _italic = false; return i + 1;
            case '-': _underline = On(arg1); return i + 2;
            case 'W': _wide = On(arg1); return i + 2;
            case 'P': _cpi = 10; return i + 1;
            case 'M': _cpi = 12; return i + 1;
            case '0': _lineSpacing = 1f / 8; return i + 1;
            case '2': _lineSpacing = 1f / 6; return i + 1;
            case '3': _lineSpacing = arg1 / 216f; return i + 2;
            case 'A': _lineSpacing = arg1 / 72f; return i + 2;
            case 'J': PrintLine(); LineFeed(arg1 / 216f); return i + 2;
            case '+': PrintLine(); LineFeed(arg1 * LaserPitch, false); return i + 2;       // the paper on, in a laser printer's dots
            case 'r': PrintLine(); _colour = (byte)(arg1 % 7); return i + 2;               // the ribbon's colour (what is gathered printed first)
            case '<':                                                                      // a laser printer's sheet from its top again (the next toner over it)
                PrintLine();
                if (Laser) { _x = _left; _down = _top; Feed(_pageNo * _page + _top); }
                return i + 1;
            case 'x' or 'l' or 'Q' or 'C' or 'N' or 'R' or 't': return i + 2;           // (NLQ, margins, page length …: taken, not done)
            case '~': return i + 2;                                                        // (at a printout's start: its pages sideways or upright, Sideways)
            case 'K': return Graphics(d, i + 1, 60);
            case 'L': return Graphics(d, i + 1, 120);
            case 'Y': return Graphics(d, i + 1, 120);
            case 'Z': return Graphics(d, i + 1, 240);
            case '*':
                // (30: a laser printer's own, 300 dots an inch either way: 8 rows of its dots a column)
                var dpi = arg1 switch { 0 => 60, 1 or 2 => 120, 3 => 240, 4 => 80, 5 => 72, 6 => 90, 7 => 144, 30 => 300, _ => 60 };
                return Graphics(d, i + 2, dpi, arg1 == 30);
            default: return i + 1;
        }
    }

    // Graphics: n1 n2 (how many columns), then a byte a column, bit 7 the top pin
    private int Graphics(ReadOnlySpan<byte> d, int i, int dpi, bool own = false)
    {
        if (i + 1 >= d.Length) return d.Length;
        var n = d[i] | d[i + 1] << 8;
        i += 2;
        for (var c = 0; c < n && i < d.Length; c++, i++)
        {
            if (_x > _left + _width) continue;
            if (d[i] != 0) { if (own) _ownPictures = true; else _pinPictures = true; }
            if (d[i] != 0 && own && _colour != 0) _tonerPictures = true;
            if (Laser) { Squares(_x, d[i], 1f / dpi, own); _x += 1f / dpi; continue; }
            _columns.Add((_x, own ? d[i] | LaserRows : dpi >= 144 ? d[i] | DenseRows : d[i]));
            _x += 1f / dpi;
        }
        return i;
    }

    // How much of a dot's square a laser printer fills for a colour ribbon's ink (black: all of it), and
    // the corner it is put in, so that two inks on a dot are darker than one
    private static readonly (float Part, int Corner)[] Tones = [(1, 0), (0.45f, 0), (0.35f, 3), (0.7f, 0), (0.12f, 1), (0.3f, 2), (0.5f, 3)];

    private static readonly byte[] Thin = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

    private static float Snap(float inches) => MathF.Round(inches * 300) * LaserPitch;

    // A column of graphics for a laser printer: its dots kept, until it is known how high they are
    // (OWN: ESC * 30's, its rows the printer's own dots)
    private void Squares(float x, byte pins, float width, bool own)
    {
        // (whole dots beside each other in a row, of one toner: one square as wide as them all, a run — a
        // picture's filled places are few marks then, where they were one a dot)
        var whole = InColour || _colour == 0;
        if (_y != _runY || _colour != _runColour || own != _runOwn || !whole)
        {
            Array.Fill(_run, -1);
            (_runY, _runColour, _runOwn) = (_y, _colour, own);
        }
        for (var row = 0; row < 8; row++)
        {
            if ((pins & 0x80 >> row) == 0) continue;
            var at = _run[row];
            if (whole && at >= 0 && _squares[at].End == x) { _squares[at] = _squares[at] with { End = x + width }; continue; }
            _run[row] = _squares.Count;
            _squares.Add((x, _y + row * (own ? LaserPitch : PinPitch), width, _colour, own, x + width));
        }
    }

    // (WIDTH one dot's, END where the square ends: a run of dots is as wide as from X to END)
    private readonly List<(float X, float Y, float Width, byte Colour, bool Own, float End)> _squares = [];
    private readonly int[] _run = [-1, -1, -1, -1, -1, -1, -1, -1];      // each row's last square in the line being gathered
    private float _runY = float.NaN;
    private byte _runColour;
    private bool _runOwn;
    private bool _pinPictures, _ownPictures;                            // graphics for pins printed; a laser printer's own (ESC * 30)

    /// <summary>
    /// Its pictures were made for another kind of printer than it is printed with: for pins, their dots printed
    /// between the pins' rows (the paper fed less than a row, as Folio does: dots that run together there, and
    /// stand apart as a laser printer's), on a laser printer; or a laser printer's own (ESC * 30), on pins. The
    /// program that printed it prints it better for this one.
    /// </summary>
    public bool OtherHead => Laser ? (_pinPictures && _rows < PinPitch - 0.0005f) || Toners : _ownPictures;

    /// <summary>… a colour laser printer's toners (its own graphics in an ink), on a laser printer with black alone:
    /// its colours are greys there.</summary>
    public bool Toners => Laser && !InColour && _tonerPictures;
    private bool _tonerPictures;
    private float _rows = PinPitch;                                     // the closest the paper was fed: a dot's height

    // … and then each the whole square its column and its row give it: a row the pins' 1/72 inch, or,
    // where a program prints between the rows (the paper fed less than a row, as Folio does: 216
    // rows an inch in three passes), that much
    private void Square(float x, float y, float width, byte colour, bool own, float end)
    {
        var (part, corner) = own || InColour ? (1, 0) : Tones[colour];   // (its own dots: there or not, a program's greys its own; a toner of the colour: all of it)
        if (own && !InColour && colour != 0)
        {
            // (a colour laser printer's toner, on a printer with black alone: a grey, some of its dots only, as
            // light as the ink is, each ink's in places of its own)
            int cx = (int)MathF.Round(x * 300) + colour, cy = (int)MathF.Round(y * 300) + colour * 2;
            if (Thin[(cy & 3) * 4 + (cx & 3)] >= Tones[colour].Part * 16) return;
        }
        var side = MathF.Sqrt(part);
        var rows = own ? LaserPitch : _rows;
        float x0 = x, x1 = part < 1 ? x + width : end, y0 = y, y1 = y0 + rows;
        if (part < 1)
        {
            if ((corner & 1) == 0) x1 = x0 + width * side; else x0 = x1 - width * side;
            if ((corner & 2) == 0) y1 = y0 + rows * side; else y0 = y1 - rows * side;
        }
        (x0, x1, y0, y1) = (Snap(x0), Snap(x1), Snap(y0), Snap(y1));
        if (x1 > x0 && y1 > y0) Marks.Add(new Mark(x0, y0, x1 - x0, y1 - y0, 0, InColour ? colour : (byte)0));
    }

    private float CharWidth()
    {
        var w = 1f / (_condensed ? 17.1f : _cpi);
        if (_landscape) w *= 8 * PinPitch * 10;                         // (sideways: a dot of a letter a row of pins)
        return _wide || _wideLine ? w * 2 : w;
    }

    // A letter's columns of dots into the line (a new line when it is full)
    private void Char(int code)
    {
        var w = CharWidth();
        if (_x + w > _left + _width + 0.001f)
        {
            PrintLine();
            _x = _left;
            LineFeed(_lineSpacing);
        }
        if (Laser)
        {
            // a laser printer: the letter's strokes at 300 dots an inch, each row of it a run of toner
            var n = Math.Max(8, (int)MathF.Round(w * 300));
            float gx = Snap(_x), gy = Snap(_y);
            foreach (var (row, from, length) in LaserGlyph(code & 0xFF, n, _italic, _underline, _bold))
                Marks.Add(new Mark(gx + from * LaserPitch, gy + row * LaserPitch, length * LaserPitch, LaserPitch, 0, InColour ? _colour : (byte)0));
            _x += w;
            return;
        }
        if (_pins == 24)
        {
            // 24 pins: the same letter, its strokes whole — a column each 1/180 inch, each pin that
            // is on a stroke (bold: struck again a little on)
            var n = Math.Max(16, (int)MathF.Ceiling(w * 180 - 0.01f));       // (narrow letters: closer, as it can)
            var columns = FineGlyph(code & 0xFF, n, _italic, _underline);
            for (var j = 0; j < n; j++)
            {
                if (columns[j] == 0) continue;
                _columns.Add((_x + j * w / n, columns[j] | FineLetter));
                if (_bold) _columns.Add((_x + j * w / n + 1f / 240, columns[j] | FineLetter));
            }
            _x += w;
            return;
        }
        var glyph = Font.AsSpan((code & 0xFF) * 8, 8);
        var step = w / 8;
        // Each row's dots: a stroke two dots wide (as the screen's letters have them) struck as one,
        // between them, as a 9-pin head's letters are; longer ones as they are
        for (var r = 0; r < 9; r++)
        {
            var bits = r < 8 ? glyph[r] : (_underline ? 0xFF : 0);
            var pin = 1 << (8 - r);
            for (var c = 0; c < 8;)
            {
                if ((bits & (0x80 >> c)) == 0) { c++; continue; }
                var run = 1;
                while (c + run < 8 && (bits & (0x80 >> (c + run))) != 0) run++;
                if (_wide || _wideLine)                                          // (wide: each dot twice)
                    for (var k = 0; k < run; k++) { Strike(c + k, r, pin); Strike(c + k + 0.5f, r, pin); }
                else if (run == 2 && r < 8) Strike(c + 0.5f, r, pin);
                else for (var k = 0; k < run; k++) Strike(c + k, r, pin);
                c += run;
            }
        }
        void Strike(float col, int row, int pin)
        {
            var x = _x + col * step + (_italic ? (7 - row) * step * 0.18f : 0);
            _columns.Add((x, pin | 0x200));
            if (_bold) _columns.Add((x + step * 0.5f, pin | 0x200));
        }
        _x += w;
    }

    private static readonly System.Collections.Concurrent.ConcurrentDictionary<(int Code, int Columns, bool Italic, bool Underline), int[]> FineGlyphs = new();

    // A letter for 24 pins, N columns across its cell: for each column its pins (bit 0 the top one, a
    // row 1/180 inch). The letter is the head's own, a typewriter's (LetterQuality: drawn as strokes):
    // each pin within a stroke's reach strikes. A letter it has not got is the 9 pins' font whole, its
    // upright strokes two dots wide: each pin within reach of a dot of the font, or of the line
    // between two next to each other (so that a slope is a line, not steps).
    private static int[] FineGlyph(int code, int n, bool italic, bool underline) => FineGlyphs.GetOrAdd((code, n, italic, underline), key =>
    {
        var strokes = new List<(float X0, float Y0, float X1, float Y1)>();
        var reach = 0.3f;
        if (LetterQuality.Strokes(key.Code) is { } own)
        {
            foreach (var o in own) strokes.Add((o.X0, o.Y0, o.X1, o.Y1));
            reach = OwnReach;
        }
        else Whole(Glyph(key.Code), strokes);
        if (key.Underline) strokes.Add((-0.5f, 8.6f, 8.5f, 8.6f));
        var columns = new int[key.Columns];
        for (var j = 0; j < key.Columns; j++)
            for (var pin = 0; pin < 24; pin++)
            {
                var y = pin * (FinePitch / PinPitch);                   // (in the 9 pins' rows)
                var x = j * 8f / key.Columns - (key.Italic ? (7 - y) * 0.18f : 0);
                foreach (var s in strokes)
                {
                    float dx = s.X1 - s.X0, dy = s.Y1 - s.Y0, length = dx * dx + dy * dy;
                    var along = length == 0 ? 0 : Math.Clamp(((x - s.X0) * dx + (y - s.Y0) * dy) / length, 0, 1);
                    float ex = x - s.X0 - along * dx, ey = y - s.Y0 - along * dy;
                    if (ex * ex + ey * ey > reach * reach) continue;
                    columns[j] |= 1 << pin;
                    break;
                }
            }
        return columns;
    });

    private static readonly System.Collections.Concurrent.ConcurrentDictionary<(int Code, int Columns, bool Italic, bool Underline, bool Bold), (short Row, short From, short Length)[]> LaserGlyphs = new();

    // A letter for a laser printer, N of its dots across the cell: the runs of toner, row by row (a
    // row 1/300 inch, from the top pin's), of the same strokes as 24 pins strike
    private static (short Row, short From, short Length)[] LaserGlyph(int code, int n, bool italic, bool underline, bool bold) =>
        LaserGlyphs.GetOrAdd((code, n, italic, underline, bold), key =>
    {
        var strokes = new List<(float X0, float Y0, float X1, float Y1)>();
        var reach = 0.3f;
        if (LetterQuality.Strokes(key.Code) is { } own)
        {
            foreach (var o in own) strokes.Add((o.X0, o.Y0, o.X1, o.Y1));
            reach = OwnReach + 0.05f;                                 // (toner: a little blacker)
        }
        else Whole(Glyph(key.Code), strokes);
        var under = strokes.Count;
        if (key.Underline) strokes.Add((-0.5f, 8.6f, 8.5f, 8.6f));
        if (key.Bold) reach += 0.15f;
        var runs = new List<(short, short, short)>();
        var margin = key.Columns / 2;
        for (var row = -4; row < 46; row++)
        {
            var y = (row + 0.5f) * LaserPitch / PinPitch;               // (in the 9 pins' rows)
            var start = int.MinValue;
            for (var c = -margin; c <= key.Columns + margin; c++)
            {
                var x = (c + 0.5f) * 8f / key.Columns - (key.Italic ? (7 - y) * 0.18f : 0);
                var on = false;
                if (c < key.Columns + margin)
                    for (var i = 0; i < strokes.Count && !on; i++)
                    {
                        var s = strokes[i];
                        float px = i >= under ? (c + 0.5f) * 8f / key.Columns : x;    // (the line under it: not slanted)
                        float dx = s.X1 - s.X0, dy = s.Y1 - s.Y0, length = dx * dx + dy * dy;
                        var along = length == 0 ? 0 : Math.Clamp(((px - s.X0) * dx + (y - s.Y0) * dy) / length, 0, 1);
                        float ex = px - s.X0 - along * dx, ey = y - s.Y0 - along * dy;
                        var r = i >= under ? 0.3f : reach;
                        on = ex * ex + ey * ey <= r * r;
                    }
                if (on && start == int.MinValue) start = c;
                if (!on && start != int.MinValue) { runs.Add(((short)row, (short)start, (short)(c - start))); start = int.MinValue; }
            }
        }
        return [.. runs];
    });

    /// <summary>How far from the middle of a stroke of its own letters a 24-pin head's pins strike (in the 9 pins' rows).</summary>
    private const float OwnReach = 0.36f;

    // The 9 pins' letter as strokes: its dots, and the lines between those next to each other
    private static void Whole(ReadOnlySpan<byte> glyph, List<(float X0, float Y0, float X1, float Y1)> strokes)
    {
        var points = new List<(float X, float Y)>();
        for (var r = 0; r < 8; r++)
            for (var c = 0; c < 8;)
            {
                if ((glyph[r] & (0x80 >> c)) == 0) { c++; continue; }
                points.Add((c, r));
                c++;
            }
        for (var a = 0; a < points.Count; a++)
        {
            strokes.Add((points[a].X, points[a].Y, points[a].X, points[a].Y));
            for (var b = a + 1; b < points.Count; b++)
                if (MathF.Abs(points[a].X - points[b].X) <= 1.01f && MathF.Abs(points[a].Y - points[b].Y) <= 1.01f)
                    strokes.Add((points[a].X, points[a].Y, points[b].X, points[b].Y));
        }
    }

    // The line gathered printed: the head goes along it, striking each column. Text is printed both
    // ways, from the end of the line the head is nearer; a line with graphics in it left to right
    private void PrintLine()
    {
        if (_columns.Count == 0) return;
        _columns.Sort((a, b) => a.X.CompareTo(b.X));
        float from = _columns[0].X, to = _columns[^1].X;
        var forward = _oneWay || MathF.Abs(_head - from) <= MathF.Abs(_head - to);
        if (!forward)
            foreach (var (_, pins) in _columns)
                if ((pins & (0x200 | FineLetter)) == 0 || (pins & LaserRows) != 0) { forward = true; break; }
        var start = forward ? from : to;
        var end = forward ? to : from;
        if (MathF.Abs(_head - start) > 0.01f)                           // the carriage to where it starts
        {
            var back = _time + MathF.Abs(_head - start) / ReturnSpeed;
            Returns.Add(new Return(_time, back, _head, start));
            _time = back;
        }
        var t0 = _time;
        var dots = 0;
        var order = forward ? _columns : Enumerable.Reverse(_columns);
        foreach (var (x, pins) in order)
        {
            var t = t0 + MathF.Abs(x - start) / Speed;
            if ((pins & LaserRows) != 0)                                // ESC * 30 on pins: struck where a laser printer's dots are (close: black)
            {
                for (var p = 0; p < 8; p++)
                {
                    if ((pins & 0x80 >> p) == 0) continue;
                    Dots.Add(new Dot(x, _y + p * LaserPitch, t, _colour, _pins == 24));
                    dots++;
                }
                continue;
            }
            if ((pins & (FineLetter | FineRows)) != 0)                  // 24 pins: bit 0 the top one
            {
                for (var p = 0; p < 24; p++)
                {
                    if ((pins & 1 << p) == 0) continue;
                    Dots.Add(new Dot(x, _y + p * FinePitch, t, _colour, (pins & FineLetter) != 0));
                    dots++;
                }
                continue;
            }
            var nine = (pins & 0x200) != 0;                             // a letter's: 9 pins; graphics' 8, the top 8
            for (var p = 0; p < 9; p++)
            {
                if ((pins & 1 << p) == 0) continue;
                var row = nine ? 8 - p : 7 - p;
                // (24 pins: fine graphics, their columns closer than a 9-pin head's dots are wide, are its thinner
                // pins': the same picture sharper, its greys lighter; a coarse picture's dots stay whole)
                Dots.Add(new Dot(x, _y + row * PinPitch, t, _colour, _pins == 24 && (pins & DenseRows) != 0));
                dots++;
            }
        }
        _time = t0 + MathF.Abs(end - start) / Speed;
        Passes.Add(new HeadPass(t0, _time, start, end, _y, dots));
        _head = end;
        _columns.Clear();
    }

    private void LineFeed(float inches, bool rows = true)
    {
        if (rows && inches > 0.0005f && inches < _rows - 0.0005f) _rows = inches;
        var down = _down + inches;
        if (down > _page - _bottom + 0.001f)                    // (over the fold: the next page's top. Many small feeds
                                                                // add up to a line a hair past it: that is on it)
        {
            _pageNo++;
            down = _top;
        }
        _down = down;
        Feed(_pageNo * _page + down);
    }

    private void FormFeed()
    {
        _pageNo++;
        _down = _top;
        Feed(_pageNo * _page + _top);
    }

    // Where the paper is, counted a page at a time (the page, and how far down it): every page is laid out as the
    // first is, whatever was printed before it (at six lines an inch 60 lines a page, not 61 on some, as the sums'
    // rounding had it further down the paper), and a page cut out of a printout as it was in it (Select)
    private int _pageNo;
    private float _down;

    private void Feed(float y)
    {
        if (Laser) { _y = y; return; }                                  // (a page at a time: laid out first)
        var t1 = _time + (y - _y) / FeedSpeed;
        Feeds.Add(new Feed(_time, t1, _y, y));
        _time = t1;
        _y = y;
    }

    /// <summary>The text of a file as the printer is sent it: its lines ending in CR LF, a form feed after the last page.</summary>
    public static byte[] FromText(string text)
    {
        var sb = new StringBuilder();
        foreach (var line in text.Replace("\r\n", "\n").Split('\n')) sb.Append(line.Replace("\t", "        ")).Append("\r\n");
        sb.Append('\f');
        return Encoding.Latin1.GetBytes(sb.ToString());
    }
}
