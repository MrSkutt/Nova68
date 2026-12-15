using System.Text;

namespace Nova68.Printer;

/// <summary>
/// A dot struck on the paper: where (inches from the left edge and from the first page's top), when
/// (seconds), and in which of a colour ribbon's inks (ESC r: 0 black, 1 magenta, 2 cyan, 3 violet,
/// 4 yellow, 5 orange, 6 green).
/// </summary>
public readonly record struct Dot(float X, float Y, float Time, byte Colour = 0);

/// <summary>The head's way across a line: from X0 to X1 between T0 and T1 (its row at Y).</summary>
public readonly record struct HeadPass(float T0, float T1, float X0, float X1, float Y, int Dots);

/// <summary>The carriage brought back to where the next line starts, between T0 and T1 (its stepper motor heard).</summary>
public readonly record struct Return(float T0, float T1, float X0, float X1);

/// <summary>The paper fed: from line Y0 to Y1 between T0 and T1.</summary>
public readonly record struct Feed(float T0, float T1, float Y0, float Y1);

/// <summary>
/// What a 9-pin dot matrix printer does with what it is sent (ESC/P, as an Epson FX does it): each dot
/// it strikes, when and where, its head's passes along the lines (left to right, the carriage brought
/// back by its stepper motor for the next, as most did) and the paper fed. The paper is fan-fold, 9.5 inches wide (half an inch of tractor holes at each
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
    public const float FeedSpeed = 4f;                  // inches of paper a second

    public List<Dot> Dots { get; } = [];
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

    private PrintJob(bool landscape = false)
    {
        _landscape = landscape;
        if (landscape) (_left, _width, _top, _bottom, _page) = (0.5f, 10f, LeftMargin, LeftMargin, PaperWidth);
        _x = _head = _left;
        _y = _top;
    }

    /// <summary>Whether it was printed sideways.</summary>
    public bool Landscape => _landscape;
    private bool _forward = true;

    /// <summary>What the printer was sent, printed.</summary>
    public static PrintJob Print(ReadOnlySpan<byte> data, bool landscape = false)
    {
        var job = new PrintJob(landscape);
        job.Run(data);
        if (landscape) job.Turn();
        return job;
    }

    // Sideways: the page laid out turned onto the paper (its lines down the paper from the bottom of
    // each sheet, its top at the paper's left), each dot on a row of pins, and printed again as the
    // printer would: a band of 8 rows a pass, left to right, the paper fed between them
    private void Turn()
    {
        var dots = Dots.Select(d =>
        {
            var sheet = MathF.Floor(d.Y / _page);
            var x = d.Y - sheet * _page;
            var y = sheet * PageHeight + PageHeight - d.X;
            return (X: x, Row: (int)MathF.Round(y / PinPitch), d.Colour);
        }).OrderBy(d => d.Row).ThenBy(d => d.Colour).ThenBy(d => d.X).ToList();
        Dots.Clear(); Passes.Clear(); Feeds.Clear(); Returns.Clear();
        _x = _head = LeftMargin;
        _y = TopMargin;
        _time = 0;
        _colour = 0;
        for (var i = 0; i < dots.Count;)
        {
            var row = dots[i].Row;                                       // a band: these 8 rows
            var band = dots.Skip(i).TakeWhile(d => d.Row < row + 8).ToList();
            i += band.Count;
            var y = row * PinPitch;
            if (y > _y + 0.0001f) Feed(y);
            foreach (var ink in band.GroupBy(d => d.Colour))               // (a pass for each ink)
            {
                _colour = ink.Key;
                foreach (var column in ink.GroupBy(d => MathF.Round(d.X * 1000)))
                {
                    var pins = 0;
                    foreach (var d in column) pins |= 0x80 >> (d.Row - row);
                    _columns.Add((column.First().X, pins));
                }
                PrintLine();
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
            case 'r': PrintLine(); _colour = (byte)(arg1 % 7); return i + 2;               // the ribbon's colour (what is gathered printed first)
            case 'x' or 'l' or 'Q' or 'C' or 'N' or 'R' or 't': return i + 2;           // (NLQ, margins, page length …: taken, not done)
            case 'K': return Graphics(d, i + 1, 60);
            case 'L': return Graphics(d, i + 1, 120);
            case 'Y': return Graphics(d, i + 1, 120);
            case 'Z': return Graphics(d, i + 1, 240);
            case '*':
                var dpi = arg1 switch { 0 => 60, 1 or 2 => 120, 3 => 240, 4 => 80, 5 => 72, 6 => 90, _ => 60 };
                return Graphics(d, i + 2, dpi);
            default: return i + 1;
        }
    }

    // Graphics: n1 n2 (how many columns), then a byte a column, bit 7 the top pin
    private int Graphics(ReadOnlySpan<byte> d, int i, int dpi)
    {
        if (i + 1 >= d.Length) return d.Length;
        var n = d[i] | d[i + 1] << 8;
        i += 2;
        for (var c = 0; c < n && i < d.Length; c++, i++)
        {
            if (_x > _left + _width) continue;
            _columns.Add((_x, d[i]));
            _x += 1f / dpi;
        }
        return i;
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

    // The line gathered printed: the head goes along it (the other way than the line before), striking each column
    private void PrintLine()
    {
        if (_columns.Count == 0) return;
        _columns.Sort((a, b) => a.X.CompareTo(b.X));
        float from = _columns[0].X, to = _columns[^1].X;
        var start = _forward ? from : to;
        var end = _forward ? to : from;
        if (MathF.Abs(_head - start) > 0.01f)                           // the carriage back to where it starts
        {
            var back = _time + MathF.Abs(_head - start) / ReturnSpeed;
            Returns.Add(new Return(_time, back, _head, start));
            _time = back;
        }
        var t0 = _time;
        var dots = 0;
        var order = _forward ? _columns : Enumerable.Reverse(_columns);
        foreach (var (x, pins) in order)
        {
            var t = t0 + MathF.Abs(x - start) / HeadSpeed;
            var nine = (pins & 0x200) != 0;                             // a letter's: 9 pins; graphics' 8, the top 8
            for (var p = 0; p < 9; p++)
            {
                if ((pins & 1 << p) == 0) continue;
                var row = nine ? 8 - p : 7 - p;
                Dots.Add(new Dot(x, _y + row * PinPitch, t, _colour));
                dots++;
            }
        }
        _time = t0 + MathF.Abs(end - start) / HeadSpeed;
        Passes.Add(new HeadPass(t0, _time, start, end, _y, dots));
        _head = end;
        _columns.Clear();
    }

    private void LineFeed(float inches)
    {
        var y = _y + inches;
        var page = (int)(_y / _page);
        if (y > (page + 1) * _page - _bottom)                  // (over the fold: the next page's top)
        {
            y = (page + 1) * _page + _top;
        }
        Feed(y);
    }

    private void FormFeed()
    {
        var page = (int)(_y / _page);
        Feed((page + 1) * _page + _top);
    }

    private void Feed(float y)
    {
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
