using System.Globalization;

namespace Nova68.Printer;

/// <summary>
/// NOVA Roman 10: the 24-pin head's own letters, a typewriter's with its serifs, drawn as strokes
/// (lqfont.txt, which says how) so that the pins on a stroke strike whatever the letter's width:
/// pica, elite, condensed or wide. The cell is 8 wide; y is in the 9 pins' rows (1/72 inch), the
/// line the letters stand on at 7.
/// </summary>
internal static class LetterQuality
{
    public readonly record struct Stroke(float X0, float Y0, float X1, float Y1);

    private const float Line = 7, Middle = 3.4f;

    private static readonly Dictionary<string, List<Stroke>> Parts = [];
    private static readonly Stroke[]?[] Letters = Load();

    /// <summary>A letter's strokes (its Latin-1 code), or null: one the font has not got.</summary>
    public static Stroke[]? Strokes(int code) => code is >= 0 and < 256 ? Letters[code] : null;

    private static Stroke[]?[] Load()
    {
        using var s = typeof(LetterQuality).Assembly.GetManifestResourceStream("Nova68.LetterQualityFont")!;
        using var r = new StreamReader(s);
        var lines = new Dictionary<string, string[]>();
        string? line;
        while ((line = r.ReadLine()) is not null)
        {
            if (line.Length == 0 || line.StartsWith("//")) continue;
            var tokens = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            lines[tokens[0]] = tokens[1..];
        }
        var letters = new Stroke[]?[256];
        foreach (var name in lines.Keys)
        {
            var code = name.Length == 1 ? name[0] : name.Length == 3 && name[0] == 'x' && int.TryParse(name[1..], NumberStyles.HexNumber, null, out var hex) ? hex : -1;
            if (code is >= 0 and < 256) letters[code] = [.. Part(name, lines)];
        }
        return letters;
    }

    private static List<Stroke> Part(string name, Dictionary<string, string[]> lines)
    {
        if (Parts.TryGetValue(name, out var done)) return done;
        var strokes = new List<Stroke>();
        Parts[name] = strokes;                                          // (a part that names itself: nothing of it yet)
        (float X, float Y)? last = null;
        void To(float x, float y)
        {
            if (last is var (lx, ly)) strokes.Add(new Stroke(lx, ly, x, y));
            last = (x, y);
        }
        static float[] Numbers(string text) => [.. text.Split(',').Select(n => float.Parse(n, CultureInfo.InvariantCulture))];
        foreach (var token in lines[name])
        {
            if (token == "|") { last = null; continue; }
            if (token[0] == '@' && token.Length > 1)                    // another's strokes: moved, and made as high and as wide
            {
                var colon = token.IndexOf(':', 2);
                var other = colon < 0 ? token[1..] : token[1..colon];
                var p = colon < 0 ? [] : Numbers(token[(colon + 1)..]);
                float dx = p.Length > 0 ? p[0] : 0, dy = p.Length > 1 ? p[1] : 0, sy = p.Length > 2 ? p[2] : 1, sx = p.Length > 3 ? p[3] : 1;
                var own = other == "dot";                               // (a dot is put where it is told, not made smaller)
                foreach (var o in Part(other, lines))
                    strokes.Add(own ? new Stroke(o.X0 + dx, o.Y0 + dy, o.X1 + dx, o.Y1 + dy)
                        : new Stroke(Middle + (o.X0 - Middle) * sx + dx, Line - (Line - o.Y0) * sy + dy, Middle + (o.X1 - Middle) * sx + dx, Line - (Line - o.Y1) * sy + dy));
                last = null;
                continue;
            }
            if (token[0] == '(' && token[^1] == ')' && token.Length > 2)   // an arc of an ellipse
            {
                var a = Numbers(token[1..^1]);
                var steps = Math.Max(2, (int)MathF.Ceiling(MathF.Abs(a[5] - a[4]) / 12));
                for (var i = 0; i <= steps; i++)
                {
                    var angle = (a[4] + (a[5] - a[4]) * i / steps) * MathF.PI / 180;
                    To(a[0] + a[2] * MathF.Cos(angle), a[1] + a[3] * MathF.Sin(angle));
                }
                continue;
            }
            var point = Numbers(token);
            To(point[0], point[1]);
        }
        return strokes;
    }
}
