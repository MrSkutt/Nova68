using System.Text;
using System.Text.RegularExpressions;
using Nova68.Core;

namespace Nova68.Voice;

/// <summary>
/// English text to the sounds the network knows, written as it learnt them (misaki's alphabet: IPA with
/// A, I, O, Q, W and Y for the diphthongs). A word comes from the list; if it is not there, from the word
/// it is made of (its -s, -ed or -ing), letter by letter if it is an abbreviation, or by the rules the
/// voice of the 1980s reads by (<see cref="SpeechRules"/>).
/// </summary>
internal sealed partial class Pronunciation(WordList words)
{
    private const string Vowels = "AIOQWYaiuæɑɒɔəɛɜɪʊʌᵻɐ";
    private const char Stress = 'ˈ', HalfStress = 'ˌ';

    /// <summary>The network takes 510 symbols at a time; its own code gives it no more than this.</summary>
    public const int Longest = 350;

    [GeneratedRegex(@"\[[^\]]*\]?|\p{L}+(?:['’]\p{L}+)*|\d{1,3}(?:,\d{3})+(?!\d)|\d+|[^\s\p{L}\d]|\s+")]
    private static partial Regex Pieces();

    [GeneratedRegex(@"(?<=[.!?…])\s+")]
    private static partial Regex SentenceEnds();

    /// <summary>The text's sounds, in pieces the network can say, cut between sentences if they can be.</summary>
    public List<string> Read(string text)
    {
        var whole = Sounds(text);
        if (whole.Length <= Longest) return whole.Any(Vowels.Contains) ? [whole] : [];
        var pieces = new List<string>();
        foreach (var sentence in SentenceEnds().Split(whole))
        {
            var rest = sentence.Trim();
            while (rest.Length > 0)
            {
                var cut = rest.Length <= Longest ? rest.Length : rest.LastIndexOf(' ', Longest);
                if (cut <= 0) cut = Longest;
                var part = rest[..cut];
                rest = rest[cut..].Trim();
                if (pieces.Count > 0 && pieces[^1].Length + 1 + part.Length <= Longest) pieces[^1] += " " + part;
                else pieces.Add(part);
            }
        }
        pieces.RemoveAll(p => !p.Any(Vowels.Contains));
        return pieces;
    }

    /// <summary>What is said, piece by piece: a word, sounds in brackets as they are, or a mark that makes a pause.</summary>
    private readonly record struct Piece(string Text, bool Word = false, bool Sounds = false);

    internal string Sounds(string text)
    {
        var pieces = Split(text);
        var said = new string[pieces.Count];
        // from the end: how "the", "to" and "a" are said depends on what comes after them
        char next = '\0';                                   // the next word's first sound; none: a pause, or the end
        for (var i = pieces.Count - 1; i >= 0; i--)
        {
            var piece = pieces[i];
            said[i] = piece.Word ? Word(piece.Text, next, first: i == 0 || !pieces[i - 1].Word) : piece.Text;
            next = piece.Word || piece.Sounds ? said[i].FirstOrDefault(c => c is not (Stress or HalfStress)) : '\0';
        }
        var result = new StringBuilder();
        for (var i = 0; i < pieces.Count; i++)
        {
            if (said[i].Length == 0) continue;
            if (result.Length > 0 && (pieces[i].Word || pieces[i].Sounds || said[i] == "—")) result.Append(' ');
            result.Append(said[i]);
        }
        return result.ToString().TrimStart(',', '.', ';', ':', '—', ' ');
    }

    private static List<Piece> Split(string text)
    {
        var pieces = new List<Piece>();
        void Words(string words)
        {
            foreach (var w in words.Split(' ', StringSplitOptions.RemoveEmptyEntries)) pieces.Add(new Piece(w, Word: true));
        }
        void Mark(string mark)
        {
            // two marks together: the stronger one ("Yes!)" ends as "Yes!")
            if (pieces.Count > 0 && !pieces[^1].Word && !pieces[^1].Sounds)
            {
                if (pieces[^1].Text is "," or "—" or ";" or ":") pieces[^1] = new Piece(mark == "," ? pieces[^1].Text : mark);
            }
            else if (pieces.Count > 0) pieces.Add(new Piece(mark));
        }
        var parts = Pieces().Matches(text).Select(m => m.Value).ToList();
        for (var i = 0; i < parts.Count; i++)
        {
            var part = parts[i];
            var after = i + 1 < parts.Count ? parts[i + 1] : "";
            var spaced = i == 0 || char.IsWhiteSpace(parts[i - 1][0]);
            if (part[0] == '[')
            {
                foreach (var sounds in InBrackets(part)) pieces.Add(new Piece(sounds, Sounds: true));
            }
            else if (char.IsLetter(part[0])) pieces.Add(new Piece(part.Replace('’', '\''), Word: true));
            else if (char.IsDigit(part[0]))
            {
                var minus = i > 0 && parts[i - 1] == "-" && (i == 1 || !char.IsLetterOrDigit(parts[i - 2][^1]));
                if (minus) Words("minus");
                Words(SpeechRules.NumberWords(part.Replace(",", "")));
                if (after == "." && i + 2 < parts.Count && char.IsDigit(parts[i + 2][0]))
                {
                    Words("point " + string.Join(' ', parts[i + 2].Where(char.IsDigit).Select(d => SpeechRules.NumberWords(d.ToString()))));
                    i += 2;
                }
            }
            else switch (part)
            {
                case "%": Words("percent"); break;
                case "&": Words("and"); break;
                case "+": Words("plus"); break;
                case "=": Words("equals"); break;
                case "@": Words("at"); break;
                case "°": Words("degrees"); break;
                case "." or "!" or "?" or "…" or ";" or ":" or "," or "—": Mark(part); break;
                case "–": Mark("—"); break;
                case "-": if (spaced && char.IsWhiteSpace(after.FirstOrDefault())) Mark("—"); break;     // else between two words: nothing
                case "(" or ")" or "\"" or "“" or "”": Mark(","); break;
            }
        }
        // a quotation's or a bracket's comma before the end is none
        if (pieces.Count > 0 && pieces[^1] is { Word: false, Sounds: false, Text: "," or "—" }) pieces.RemoveAt(pieces.Count - 1);
        return pieces;
    }

    // ── A word ───────────────────────────────────────────────────────

    private string Word(string word, char next, bool first)
    {
        var small = word.ToLowerInvariant();
        bool pause = next == '\0', vowel = Vowels.Contains(next);
        switch (small)                                      // the small words, as misaki says them
        {
            case "a" when word == "a" || first && !pause: return "ɐ";
            case "am" when !pause: return "ɐm";
            case "an": return "ɐn";
            case "i": return "ˌI";
            case "in": return pause ? "ˈɪn" : "ɪn";
            case "the": return vowel ? "ði" : "ðə";
            case "to": return pause ? "tu" : vowel ? "tʊ" : "tə";
        }
        if (word.Length == 1 && words.Find(word.ToUpperInvariant()) is { } name) return name;
        var large = word.Length > 1 && word.Any(char.IsUpper) && word == word.ToUpperInvariant();
        var sounds = Known(small, pause);
        if (sounds is null && large && word.Length <= 5 && word.All(char.IsLetter) && (word.Length <= 3 || !word.Any("AEIOUY".Contains)))
            return Spelled(word);
        // nobody's word: read by the rules, an 's after it as after any other
        sounds ??= small.EndsWith("'s") && small.Length > 3 ? WithS(ByRule(word[..^2])) : ByRule(word);
        // a word in large letters is said with weight, one that only starts with one with a little
        if (large) sounds = sounds.Contains(Stress) ? sounds : sounds.Contains(HalfStress) ? sounds.Replace(HalfStress, Stress) : Stressed(sounds, Stress);
        else if (char.IsUpper(word[0]) && !sounds.Contains(Stress) && !sounds.Contains(HalfStress)) sounds = Stressed(sounds, HalfStress);
        return sounds;
    }

    private string? Known(string word, bool pause) => words.Find(word, pause) ?? Ending(word);

    /// <summary>A word the list has without its -s, -ed or -ing.</summary>
    private string? Ending(string word)
    {
        string? Stem(int off, string on = "") => word.Length - off > 1 ? words.Find(word[..^off] + on) : null;
        if (word.EndsWith('s') && !word.EndsWith("ss") &&
            (Stem(1) ?? (word.EndsWith("'s") || word.EndsWith("es") && !word.EndsWith("ies") ? Stem(2) : word.EndsWith("ies") ? Stem(3, "y") : null)) is { } s)
            return WithS(s);
        if (word.EndsWith("s'")) return Known(word[..^1], false);
        if (word.EndsWith("ed") && (Stem(1) ?? Stem(2) ?? Doubled(2)) is { } d)
            return d[^1] switch
            {
                'p' or 'k' or 'f' or 'θ' or 'ʃ' or 's' or 'ʧ' => d + "t",
                'd' => d + "ᵻd",
                't' => (Tapped(d) ? d[..^1] + "T" : d) + "ᵻd",
                _ => d + "d",
            };
        if (word.EndsWith("ing") && word.Length > 4 && (Stem(3) ?? Stem(3, "e") ?? Doubled(3)) is { } g)
            return (Tapped(g) ? g[..^1] + "T" : g) + "ɪŋ";
        return null;

        string? Doubled(int off) => word.Length - off > 2 && word[^(off + 1)] == word[^(off + 2)] ? Stem(off + 1) : null;
        static bool Tapped(string s) => s.Length > 1 && s[^1] == 't' && "AIOWYiuæɑəɛɪɹʊʌ".Contains(s[^2]);
    }

    private static string WithS(string sounds) =>
        sounds.Length == 0 ? "" : sounds + ("ptkfθ".Contains(sounds[^1]) ? "s" : "szʃʒʧʤ".Contains(sounds[^1]) ? "ᵻz" : "z");

    /// <summary>An abbreviation: each letter's name, the last with the most weight.</summary>
    private string Spelled(string word)
    {
        var names = word.Select(c => words.Find(c.ToString()) ?? "").Where(n => n.Length > 0).ToArray();
        for (var i = 0; i < names.Length - 1; i++) names[i] = names[i].Replace(Stress, HalfStress);
        return string.Concat(names);
    }

    // ── The old voice's phonemes ─────────────────────────────────────

    private static readonly Dictionary<string, string> Phonemes = new()
    {
        ["IY"] = "i", ["IH"] = "ɪ", ["EH"] = "ɛ", ["AE"] = "æ", ["AA"] = "ɑ", ["AO"] = "ɔ", ["AH"] = "ʌ", ["UH"] = "ʊ", ["UW"] = "u",
        ["ER"] = "ɜɹ", ["AX"] = "ə", ["EY"] = "A", ["AY"] = "I", ["OW"] = "O", ["AW"] = "W", ["OY"] = "Y",
        ["W"] = "w", ["WH"] = "w", ["Y"] = "j", ["R"] = "ɹ", ["L"] = "l", ["M"] = "m", ["N"] = "n", ["NG"] = "ŋ",
        ["S"] = "s", ["Z"] = "z", ["SH"] = "ʃ", ["ZH"] = "ʒ", ["F"] = "f", ["V"] = "v", ["TH"] = "θ", ["DH"] = "ð", ["HH"] = "h",
        ["P"] = "p", ["B"] = "b", ["T"] = "t", ["D"] = "d", ["K"] = "k", ["G"] = "ɡ", ["CH"] = "ʧ", ["JH"] = "ʤ",
    };

    private static string Written(IEnumerable<string> phonemes)
    {
        var sounds = string.Concat(phonemes.Select(p => Phonemes.GetValueOrDefault(p, "")));
        // the weight on its first vowel that is not a murmur
        var at = sounds.AsSpan().IndexOfAny("AIOQWYaiuæɑɒɔɛɜɪʊʌ");
        return at < 0 ? sounds : sounds.Insert(at, Stress.ToString());
    }

    private static string ByRule(string word)
    {
        var phonemes = new List<string>();
        SpeechRules.Word(word, phonemes);
        return Written(phonemes);
    }

    /// <summary>"[HH EH L OW _ DH EH R]": each word's sounds.</summary>
    private static IEnumerable<string> InBrackets(string text)
    {
        var word = new List<string>();
        foreach (var p in SpeechRules.ToPhonemes(text).Append("_"))
            if (p != "_") word.Add(p);
            else if (word.Count > 0)
            {
                yield return Written(word);
                word.Clear();
            }
    }

    /// <summary>The mark before the first vowel.</summary>
    private static string Stressed(string sounds, char mark)
    {
        var at = sounds.AsSpan().IndexOfAny(Vowels);
        return at < 0 ? sounds : sounds.Insert(at, mark.ToString());
    }
}
