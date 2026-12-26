using System.Text;

namespace Nova68.Core;

/// <summary>
/// English text to phonemes for <see cref="Speech"/>: the letter-to-sound rules of the Naval
/// Research Laboratory (Elovitz, Johnson, McHugh and Shore, 1976), numbers read out as words, and
/// phonemes written in brackets ("[HH AH L OW]") taken as they are.
/// </summary>
/// <remarks>
/// A rule is <c>left[match]right=phonemes</c>: the first rule of a letter whose match and contexts
/// fit is used. In the contexts: a space is a word's edge, # one or more vowels, : none or more
/// consonants, ^ one consonant, . a voiced consonant (B D V G J L M N R W Z), + E, I or Y,
/// % a suffix (ER E ES ED ING ELY), @ T S R D L Z N J TH CH or SH.
/// </remarks>
public static class SpeechRules
{
    /// <summary>The text as phonemes: "_" between words, "," and "." (or "?") for the pauses.</summary>
    public static List<string> ToPhonemes(string text)
    {
        var result = new List<string>();
        var i = 0;
        while (i < text.Length)
        {
            var c = text[i];
            if (c == '[')
            {
                var end = text.IndexOf(']', i + 1);
                if (end < 0) end = text.Length;
                foreach (var p in text[(i + 1)..end].Split([' ', ',', '\t'], StringSplitOptions.RemoveEmptyEntries))
                {
                    var name = p.ToUpperInvariant();
                    if (name is "-" or "_") result.Add("_");
                    else if (Speech.IsPhoneme(name)) result.Add(name);
                }
                result.Add("_");
                i = end + 1;
            }
            else if (char.IsLetter(c) || c == '\'' && i + 1 < text.Length && char.IsLetter(text[i + 1]))
            {
                var start = i;
                while (i < text.Length && (char.IsLetter(text[i]) || text[i] == '\'')) i++;
                Word(text[start..i], result);
            }
            else if (char.IsDigit(c))
            {
                var start = i;
                while (i < text.Length && char.IsDigit(text[i])) i++;
                foreach (var w in NumberWords(text[start..i]).Split(' ', StringSplitOptions.RemoveEmptyEntries)) Word(w, result);
            }
            else
            {
                if (c is '.' or '!' or ';' or ':') Pause(result, ".");
                else if (c == '?') Pause(result, "?");
                else if (c is ',' or '-' or '(' or ')' or '"') Pause(result, ",");
                i++;
            }
        }
        return result;
    }

    private static void Pause(List<string> result, string pause)
    {
        while (result.Count > 0 && result[^1] == "_") result.RemoveAt(result.Count - 1);
        if (result.Count > 0 && result[^1] is "," or "." or "?") result[^1] = pause == "," ? result[^1] : pause;
        else if (result.Count > 0) result.Add(pause);
    }

    /// <summary>A word's phonemes after <paramref name="result"/>'s, and a "_" after them.</summary>
    public static void Word(string word, List<string> result)
    {
        var w = " " + word.ToUpperInvariant().Replace('’', '\'') + " ";
        if (Exceptions.TryGetValue(w.Trim(), out var known))
            result.AddRange(Split(known));
        else
        {
            var at = 1;
            while (at < w.Length - 1)
            {
                var c = w[at];
                if (!Rules.TryGetValue(c, out var rules)) { at++; continue; }
                var used = false;
                foreach (var rule in rules)
                {
                    if (string.CompareOrdinal(w, at, rule.Match, 0, rule.Match.Length) != 0) continue;
                    if (!RightFits(rule.Right, w, at + rule.Match.Length) || !LeftFits(rule.Left, w, at - 1)) continue;
                    result.AddRange(rule.Out);
                    at += rule.Match.Length;
                    used = true;
                    break;
                }
                if (!used) at++;
            }
        }
        result.Add("_");
    }

    // ── Contexts ─────────────────────────────────────────────────────

    private static bool IsVowel(char c) => c is 'A' or 'E' or 'I' or 'O' or 'U';
    private static bool IsConsonant(char c) => c is >= 'A' and <= 'Z' && !IsVowel(c);
    private static bool IsLetter(char c) => c is >= 'A' and <= 'Z' or '\'';

    private static bool RightFits(string pattern, string w, int at)
    {
        foreach (var p in pattern)
        {
            var c = at < w.Length ? w[at] : ' ';
            switch (p)
            {
                case ' ':
                    if (IsLetter(c)) return false;
                    at++;
                    break;
                case '#':
                    if (!IsVowel(c)) return false;
                    while (at < w.Length && IsVowel(w[at])) at++;
                    break;
                case ':':
                    while (at < w.Length && IsConsonant(w[at])) at++;
                    break;
                case '^':
                    if (!IsConsonant(c)) return false;
                    at++;
                    break;
                case '.':
                    if (c is not ('B' or 'D' or 'V' or 'G' or 'J' or 'L' or 'M' or 'N' or 'R' or 'W' or 'Z')) return false;
                    at++;
                    break;
                case '+':
                    if (c is not ('E' or 'I' or 'Y')) return false;
                    at++;
                    break;
                case '%':
                {
                    var rest = w[at..];
                    if (rest.StartsWith("ING")) at += 3;
                    else if (rest.StartsWith("ELY")) at += 3;
                    else if (rest.StartsWith("ER") || rest.StartsWith("ES") || rest.StartsWith("ED")) at += 2;
                    else if (rest.StartsWith('E')) at += 1;
                    else return false;
                    break;
                }
                default:
                    if (c != p) return false;
                    at++;
                    break;
            }
        }
        return true;
    }

    private static bool LeftFits(string pattern, string w, int at)
    {
        for (var k = pattern.Length - 1; k >= 0; k--)
        {
            var p = pattern[k];
            var c = at >= 0 ? w[at] : ' ';
            switch (p)
            {
                case ' ':
                    if (IsLetter(c)) return false;
                    at--;
                    break;
                case '#':
                    if (!IsVowel(c)) return false;
                    while (at >= 0 && IsVowel(w[at])) at--;
                    break;
                case ':':
                    while (at >= 0 && IsConsonant(w[at])) at--;
                    break;
                case '^':
                    if (!IsConsonant(c)) return false;
                    at--;
                    break;
                case '.':
                    if (c is not ('B' or 'D' or 'V' or 'G' or 'J' or 'L' or 'M' or 'N' or 'R' or 'W' or 'Z')) return false;
                    at--;
                    break;
                case '+':
                    if (c is not ('E' or 'I' or 'Y')) return false;
                    at--;
                    break;
                case '@':
                    if (c is 'H' && at > 0 && w[at - 1] is 'T' or 'C' or 'S') { at -= 2; break; }
                    if (c is not ('T' or 'S' or 'R' or 'D' or 'L' or 'Z' or 'N' or 'J')) return false;
                    at--;
                    break;
                default:
                    if (c != p) return false;
                    at--;
                    break;
            }
        }
        return true;
    }

    // ── Numbers ──────────────────────────────────────────────────────

    private static readonly string[] Ones =
        ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
         "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"];
    private static readonly string[] Tens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"];

    /// <summary>A number in words: up to 999 999 999 999 as English says it (1100–2099 as years), longer ones digit by digit.</summary>
    public static string NumberWords(string digits)
    {
        if (digits.Length > 12 || digits.Length > 1 && digits[0] == '0')
            return string.Join(' ', digits.Select(d => Ones[d - '0']));
        var n = long.Parse(digits);
        if (n == 0) return "zero";
        // a year as it is said: nineteen eighty six, nineteen hundred, nineteen oh five, twenty twenty six
        if (digits.Length == 4 && n is >= 1100 and <= 2099 and not (>= 2000 and <= 2009))
        {
            var (century, rest) = ((int)n / 100, (int)n % 100);
            return Hundreds(century) + (rest == 0 ? " hundred" : rest < 10 ? " oh " + Ones[rest] : " " + Hundreds(rest));
        }
        var sb = new StringBuilder();
        foreach (var (size, name) in new[] { (1_000_000_000L, "billion"), (1_000_000L, "million"), (1000L, "thousand") })
            if (n >= size)
            {
                sb.Append(Hundreds((int)(n / size))).Append(' ').Append(name).Append(' ');
                n %= size;
            }
        if (n > 0) sb.Append(Hundreds((int)n));
        return sb.ToString().Trim();
    }

    private static string Hundreds(int n)
    {
        var parts = new List<string>();
        if (n >= 100) { parts.Add(Ones[n / 100] + " hundred"); n %= 100; }
        if (n >= 20) { parts.Add(Tens[n / 10] + (n % 10 > 0 ? " " + Ones[n % 10] : "")); }
        else if (n > 0) parts.Add(Ones[n]);
        return string.Join(" ", parts);
    }

    // ── The rules ────────────────────────────────────────────────────

    /// <summary>Words the rules get wrong, as phonemes.</summary>
    private static readonly Dictionary<string, string> Exceptions = new()
    {
        ["A"] = "AX", ["AN"] = "AE N", ["ARE"] = "AA R", ["ANY"] = "EH N IY", ["BEEN"] = "B IH N", ["BOTH"] = "B OW TH",
        ["COME"] = "K AH M", ["DO"] = "D UW", ["DONE"] = "D AH N", ["DOES"] = "D AH Z", ["EYE"] = "AY",
        ["FROM"] = "F R AH M", ["GIVE"] = "G IH V", ["GONE"] = "G AO N", ["HAVE"] = "HH AE V", ["HELLO"] = "HH EH L OW",
        ["I"] = "AY", ["IS"] = "IH Z", ["LIVE"] = "L IH V", ["LOVE"] = "L AH V", ["MOVE"] = "M UW V", ["NOVA"] = "N OW V AX",
        ["OF"] = "AH V", ["ONE"] = "W AH N", ["ONCE"] = "W AH N S", ["OUR"] = "AW ER", ["PUT"] = "P UH T",
        ["SAID"] = "S EH D", ["SAYS"] = "S EH Z", ["SOME"] = "S AH M", ["SURE"] = "SH UH R", ["THE"] = "DH AX",
        ["THERE"] = "DH EH R", ["THEY"] = "DH EY", ["TO"] = "T UW", ["TWO"] = "T UW", ["WAS"] = "W AA Z",
        ["WERE"] = "W ER", ["WHAT"] = "W AH T", ["WHERE"] = "W EH R", ["WHO"] = "HH UW", ["WOMAN"] = "W UH M AX N",
        ["WOMEN"] = "W IH M IH N", ["WORLD"] = "W ER L D", ["YOU"] = "Y UW", ["YOUR"] = "Y AO R", ["GOOD"] = "G UH D",
        ["COMPUTER"] = "K AX M P Y UW T ER", ["ATARI"] = "AX T AA R IY", ["AMIGA"] = "AX M IY G AX",
        ["BASIC"] = "B EY S IH K", ["DATA"] = "D EY T AX", ["SYSTEM"] = "S IH S T AX M", ["READY"] = "R EH D IY",
        ["ERROR"] = "EH R ER", ["WARNING"] = "W AO R N IH NG", ["DANGER"] = "D EY N JH ER", ["ALIEN"] = "EY L IY AX N",
        ["OK"] = "OW K EY", ["OKAY"] = "OW K EY",
    };

    private sealed record Rule(string Left, string Match, string Right, string[] Out);

    private static readonly Dictionary<char, Rule[]> Rules = BuildRules();

    /// <summary>Phonemes written together ("HHAEV") or apart, as the speech table's names.</summary>
    private static string[] Split(string phonemes)
    {
        var list = new List<string>();
        foreach (var part in phonemes.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            for (var i = 0; i < part.Length;)
            {
                if (i + 1 < part.Length && Speech.IsPhoneme(part.Substring(i, 2))) { list.Add(part.Substring(i, 2)); i += 2; }
                else if (part[i] == 'J') { list.Add("JH"); i++; }
                else
                {
                    var one = part[i].ToString();
                    if (Speech.IsPhoneme(one)) list.Add(one);
                    i++;
                }
            }
        }
        return list.ToArray();
    }

    private static Dictionary<char, Rule[]> BuildRules()
    {
        var all = new Dictionary<char, List<Rule>>();
        foreach (var line in RuleText.Split('\n'))
        {
            var r = line.Trim();
            if (r.Length == 0 || r.StartsWith("//")) continue;
            var open = r.IndexOf('[');
            var close = r.IndexOf(']');
            var eq = r.IndexOf('=', close);
            var left = r[..open];
            var match = r[(open + 1)..close];
            var right = r[(close + 1)..eq];
            var output = r[(eq + 1)..];
            if (!all.TryGetValue(match[0], out var list)) all[match[0]] = list = [];
            list.Add(new Rule(left.Replace('_', ' '), match, right.Replace('_', ' '), Split(output)));
        }
        return all.ToDictionary(kv => kv.Key, kv => kv.Value.ToArray());
    }

    // _ is a word's edge (a space in the rules of 1976)
    private const string RuleText = """
        [A]_=AX
        _[ARE]_=AAR
        _[AR]O=AXR
        [AR]#=EHR
        ^[AS]#=EYS
        [A]WA=AX
        [AW]=AO
        _:[ANY]=EHNIY
        [A]^+#=EY
        #:[ALLY]=AXLIY
        _[AL]#=AXL
        [AGAIN]=AXGEHN
        #:[AG]E=IHJ
        [A]^+:#=AE
        _:[A]^+_=EY
        [A]^%=EY
        _[ARR]=AXR
        [ARR]=AER
        _:[AR]_=AAR
        [AR]_=ER
        [AR]=AAR
        [AIR]=EHR
        [AI]=EY
        [AY]=EY
        [AU]=AO
        #:[AL]_=AXL
        #:[ALS]_=AXLZ
        [ALK]=AOK
        [AL]^=AOL
        _:[ABLE]=EYBAXL
        [ABLE]=AXBAXL
        [ANG]+=EYNJ
        [A]=AE
        _[BE]^#=BIH
        [BEING]=BIYIHNG
        _[BOTH]_=BOWTH
        _[BUS]#=BIHZ
        [BUIL]=BIHL
        [BB]=B
        [B]=B
        _[CH]^=K
        ^E[CH]=K
        [CH]=CH
        _S[CI]#=SAY
        [CI]A=SH
        [CI]O=SH
        [CI]EN=SH
        [C]+=S
        [CK]=K
        [COM]%=KAHM
        [C]=K
        #:[DED]_=DIHD
        .E[D]_=D
        #:^E[D]_=T
        _[DE]^#=DIH
        _[DO]_=DUW
        _[DOES]=DAHZ
        _[DOING]=DUWIHNG
        _[DOW]=DAW
        [DU]A=JUW
        [DD]=D
        [D]=D
        #:[E]_=
        '^:[E]_=
        _:[E]_=IY
        #[ED]_=D
        #:[E]D_=
        [EV]ER=EHV
        [E]^%=IY
        [ERI]#=IYRIY
        [ERI]=EHRIH
        #:[ER]#=ER
        [ER]#=EHR
        [ER]=ER
        _[EVEN]=IYVEHN
        #:[E]W=
        T[EW]=UW
        S[EW]=UW
        R[EW]=UW
        D[EW]=UW
        L[EW]=UW
        Z[EW]=UW
        N[EW]=UW
        J[EW]=UW
        TH[EW]=UW
        CH[EW]=UW
        SH[EW]=UW
        [EW]=YUW
        [E]O=IY
        #:S[ES]_=IHZ
        #:C[ES]_=IHZ
        #:G[ES]_=IHZ
        #:Z[ES]_=IHZ
        #:X[ES]_=IHZ
        #:J[ES]_=IHZ
        #:CH[ES]_=IHZ
        #:SH[ES]_=IHZ
        #:[E]S_=
        #:[ELY]_=LIY
        #:[EMENT]=MEHNT
        [EFUL]=FUHL
        [EE]=IY
        [EARN]=ERN
        _[EAR]^=ER
        [EAD]=EHD
        #:[EA]_=IYAX
        [EA]SU=EH
        [EA]=IY
        [EIGH]=EY
        [EI]=IY
        _[EYE]=AY
        [EY]=IY
        [EU]=YUW
        [E]=EH
        [FUL]=FUHL
        [FF]=F
        [F]=F
        [GIV]=GIHV
        _[G]I^=G
        [GE]T=GEH
        SU[GGES]=GJEHS
        [GG]=G
        _B#[G]=G
        [G]+=J
        [GREAT]=GREYT
        #[GH]=
        [G]=G
        _[HAV]=HHAEV
        _[HERE]=HHIYR
        _[HOUR]=AWER
        [HOW]=HHAW
        [H]#=HH
        [H]=
        _[IN]=IHN
        _[I]_=AY
        [IN]D=AYN
        [IER]=IYER
        #:R[IED]=IYD
        [IED]_=AYD
        [IEN]=IYEHN
        [IE]T=AYEH
        _:[I]%=AY
        [I]%=IY
        [IE]=IY
        [I]^+:#=IH
        [IR]#=AYR
        [IZ]%=AYZ
        [IS]%=AYZ
        [I]D%=AY
        +^[I]^+=IH
        [I]T%=AY
        #:^[I]^+=IH
        [I]^+=AY
        [IR]=ER
        [IGH]=AY
        [ILD]=AYLD
        [IGN]_=AYN
        [IGN]^=AYN
        [IGN]%=AYN
        [IQUE]=IYK
        [I]=IH
        [J]=JH
        _[K]N=
        [K]=K
        [LO]C#=LOW
        L[L]=
        #:^[L]%=AXL
        [LEAD]=LIYD
        [L]=L
        [MOV]=MUWV
        [MM]=M
        [M]=M
        E[NG]+=NJ
        [NG]R=NGG
        [NG]#=NGG
        [NGL]%=NGGAXL
        [NG]=NG
        [NK]=NGK
        _[NOW]_=NAW
        [NN]=N
        [N]=N
        [OF]_=AXV
        [OROUGH]=EROW
        #:[OR]_=ER
        #:[ORS]_=ERZ
        [OR]=AOR
        _[ONE]=WAHN
        [OW]=OW
        _[OVER]=OWVER
        [OV]=AHV
        [O]^%=OW
        [O]^EN=OW
        [O]^I#=OW
        [OL]D=OWL
        [OUGHT]=AOT
        [OUGH]=AHF
        _[OU]=AW
        H[OU]S#=AW
        [OUS]=AXS
        [OUR]=AOR
        [OULD]=UHD
        ^[OU]^L=AH
        [OUP]=UWP
        [OU]=AW
        [OY]=OY
        [OING]=OWIHNG
        [OI]=OY
        [OOR]=AOR
        [OOK]=UHK
        [OOD]=UHD
        [OO]=UW
        [O]E=OW
        [O]_=OW
        [OA]=OW
        _[ONLY]=OWNLIY
        _[ONCE]=WAHNS
        [ON'T]=OWNT
        C[O]N=AA
        [O]NG=AO
        _:^[O]N=AH
        I[ON]=AXN
        #:[ON]_=AXN
        #^[ON]=AXN
        [O]ST_=OW
        [OF]^=AOF
        [OTHER]=AHDHER
        [OSS]_=AOS
        #:^[OM]=AHM
        [O]=AA
        [PH]=F
        [PEOP]=PIYP
        [POW]=PAW
        [PUT]_=PUHT
        [PP]=P
        [P]=P
        [QUAR]=KWAOR
        [QU]=KW
        [Q]=K
        _[RE]^#=RIY
        [RR]=R
        [R]=R
        [SH]=SH
        #[SION]=ZHAXN
        [SOME]=SAHM
        #[SUR]#=ZHER
        [SUR]#=SHER
        #[SU]#=ZHUW
        #[SSU]#=SHUW
        #[SED]_=ZD
        #[S]#=Z
        [SAID]=SEHD
        ^[SION]=SHAXN
        [S]S=
        .[S]_=Z
        #:.E[S]_=Z
        #:^##[S]_=Z
        #:^#[S]_=S
        U[S]_=S
        _:#[S]_=Z
        _[SCH]=SK
        [S]C+=
        #[SM]=ZM
        #[SN]'=ZAXN
        [S]=S
        _[THE]_=DHAX
        [TO]_=TUW
        [THAT]_=DHAET
        _[THIS]_=DHIHS
        _[THEY]=DHEY
        _[THERE]=DHEHR
        [THER]=DHER
        [THEIR]=DHEHR
        _[THAN]_=DHAEN
        _[THEM]_=DHEHM
        [THESE]_=DHIYZ
        _[THEN]=DHEHN
        [THROUGH]=THRUW
        [THOSE]=DHOWZ
        [THOUGH]_=DHOW
        _[THUS]=DHAHS
        [TH]=TH
        #:[TED]_=TIHD
        S[TI]#N=CH
        [TI]O=SH
        [TI]A=SH
        [TIEN]=SHAXN
        [TUR]#=CHER
        [TU]A=CHUW
        _[TWO]=TUW
        [TT]=T
        [T]=T
        _[UN]I=YUWN
        _[UN]=AHN
        _[UPON]=AXPAON
        @[UR]#=UHR
        [UR]#=YUHR
        [UR]=ER
        [U]^_=AH
        [U]^^=AH
        [UY]=AY
        _G[U]#=
        G[U]%=
        G[U]#=W
        #N[U]=YUW
        @[U]=UW
        [U]=YUW
        [VIEW]=VYUW
        [V]=V
        _[WERE]=WER
        [WA]S=WAA
        [WA]T=WAA
        [WHERE]=WHEHR
        [WHAT]=WHAAT
        [WHOL]=HHOWL
        [WHO]=HHUW
        [WH]=WH
        [WAR]=WAOR
        [WOR]^=WER
        [WR]=R
        [W]=W
        [X]=KS
        [YOUNG]=YAHNG
        _[YOU]=YUW
        _[YES]=YEHS
        _[Y]=Y
        #:^[Y]_=IY
        #:^[Y]I=IY
        _:[Y]_=AY
        _:[Y]#=AY
        _:[Y]^+:#=IH
        _:[Y]^#=AY
        [Y]=IH
        [ZZ]=Z
        [Z]=Z
        """;
}
