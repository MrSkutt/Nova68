namespace Nova68.Basic;

public sealed class BasicProgram
{
    public List<Stmt> Statements { get; } = [];
    public Dictionary<string, Expr> Constants { get; } = [];
    public HashSet<string> Procedures { get; } = [];
}

/// <summary>Parses tokens into statements, with the precedence of AMOS Like Basic.</summary>
public sealed class Parser
{
    private readonly List<Token> _t;
    private readonly Dictionary<int, List<string>> _asm;
    private readonly BasicProgram _program = new();
    private int _p;

    private static readonly HashSet<string> SynthCommands =
    [
        "BPM", "WAVE", "VOLUME", "MUSIC", "LOOP", "STOP", "ADSR", "GATE", "PULSE", "FILTER", "FILTERENV",
        "VIBRATO", "GLIDE", "BEND", "ARP", "RING", "SYNC", "OSC2", "LFO", "ECHO", "PAN",
    ];

    private static readonly HashSet<string> Keywords =
    [
        "PRINT", "LPRINT", "IF", "THEN", "ELSE", "ELSEIF", "ENDIF", "END", "FOR", "TO", "STEP", "NEXT", "WHILE", "WEND", "REPEAT",
        "UNTIL", "DO", "LOOP", "EXIT", "GOTO", "GOSUB", "RETURN", "ON", "PROC", "FUNCTION", "LOCAL", "DIM", "CONST",
        "SELECT", "CASE", "IS", "DEFAULT", "INC", "DEC", "SWAP", "DATA", "READ", "RESTORE", "INPUT", "LET", "AND",
        "OR", "XOR", "NOT", "MOD", "DIV", "CLS", "LOCATE", "INK", "PAPER", "WAIT", "VBL", "TRACK", "POKE", "DOKE",
        "LOKE", "PALETTE", "BACKDROP", "RANDOMIZE", "ASM", "AT",
        "PLOT", "LINE", "BOX", "BAR", "CIRCLE", "CIRCLEF", "ELLIPSE", "FILL", "CLSG", "INKG", "TEXT", "SPRITE", "IMAGE",
        "SCREEN", "DOUBLE", "TILE", "SCROLL", "MAP", "BOB", "PASTE", "GET", "PLAY", "SAM", "SAY",
        "OPEN", "CLOSE", "RESUME", "YM", "MSGBOX", "FORM", "POPUP", "FONT",
    ];

    private static readonly HashSet<string> SpriteCommands =
        ["LOAD", "IMAGE", "ON", "OFF", "POS", "MOVE", "FRAME", "ZOOM", "ROTATE", "ALPHA", "HANDLE", "PRIORITY", "ANIM",
         "GROUP", "UNGROUP", "CLEARGROUP"];

    private Parser(List<Token> tokens, Dictionary<int, List<string>> asm)
    {
        _t = tokens;
        _asm = asm;
    }

    public static BasicProgram Parse(string source)
    {
        var tokens = Lexer.Lex(source, out var asm);
        var parser = new Parser(tokens, asm);
        // The procedures and functions first, so that calls can be told from assignments
        for (var i = 0; i + 1 < tokens.Count; i++)
            if (tokens[i].Kind == Tok.Ident && tokens[i].Text is "PROC" or "FUNCTION" && tokens[i + 1].Kind == Tok.Ident
                && (i == 0 || !tokens[i - 1].Is("END") && !tokens[i - 1].Is("EXIT")))
                parser._program.Procedures.Add(tokens[i + 1].Text);
        parser._program.Statements.AddRange(parser.Block([]));
        if (parser.Cur.Kind != Tok.Eof)
            throw new BasicError(parser.Cur.Line, $"{parser.Describe(parser.Cur)} without its beginning");
        return parser._program;
    }

    // ── Tokens ───────────────────────────────────────────────────────

    private Token Cur => _t[_p];
    private Token Peek(int n = 1) => _t[Math.Min(_p + n, _t.Count - 1)];
    private Token Next() => _t[_p++];
    private bool At(string word) => Cur.Is(word);
    private bool AtEnd => Cur.Kind is Tok.NewLine or Tok.Eof || Cur.Is(":");

    private bool Accept(string word)
    {
        if (!At(word)) return false;
        _p++;
        return true;
    }

    private void Expect(string word)
    {
        if (!Accept(word)) throw new BasicError(Cur.Line, $"Expected {word}, found {Describe(Cur)}");
    }

    private string Describe(Token t) => t.Kind switch
    {
        Tok.NewLine => "the end of the line",
        Tok.Eof => "the end of the program",
        _ => $"'{t}'",
    };

    private string Name()
    {
        if (Cur.Kind != Tok.Ident || Keywords.Contains(Cur.Text))
            throw new BasicError(Cur.Line, $"Expected a name, found {Describe(Cur)}");
        return Next().Text;
    }

    // ── Statements ───────────────────────────────────────────────────

    /// <summary>Statements until one of the end words (not consumed) at the start of a statement.</summary>
    private List<Stmt> Block(string[] ends)
    {
        var list = new List<Stmt>();
        while (true)
        {
            while (Cur.Kind == Tok.NewLine || Cur.Is(":")) _p++;
            if (Cur.Kind == Tok.Eof) return list;
            if (IsEnd(ends)) return list;
            Statement(list, lineStart: _p == 0 || _t[_p - 1].Kind == Tok.NewLine);
        }
    }

    private bool IsEnd(string[] ends)
    {
        foreach (var e in ends)
        {
            var words = e.Split(' ');
            var ok = true;
            for (var i = 0; i < words.Length && ok; i++)
                ok = Peek(i).Is(words[i]);
            if (ok) return true;
        }
        return false;
    }

    private void Statement(List<Stmt> list, bool lineStart)
    {
        var t = Cur;
        var line = t.Line;

        // Labels: a line number, or a name and a colon at the start of the line
        if (lineStart && t.Kind == Tok.Num && t.IsInt)
        {
            _p++;
            list.Add(new LabelStmt(line, t.Text));
            return;
        }
        if (lineStart && t.Kind == Tok.Ident && !Keywords.Contains(t.Text) && !_program.Procedures.Contains(t.Text) && Peek().Is(":"))
        {
            _p += 2;
            list.Add(new LabelStmt(line, t.Text));
            return;
        }

        if (t.Kind != Tok.Ident) throw new BasicError(line, $"A statement cannot start with {Describe(t)}");
        var w = t.Text;
        switch (w)
        {
            case "REM": _p++; return;
            case "LET":
                _p++;
                list.Add(Assignment());
                break;
            case "PRINT":
                _p++;
                list.Add(Print(line));
                break;
            case "LPRINT":
                _p++;
                if (Accept("END"))                                      // LPRINT END ["name"]: the printout printed now
                    list.Add(new CommandStmt(line, "LPRINT END", AtEnd || At("ELSE") ? [] : Arguments(null)));
                else list.Add(Print(line) with { Printer = true });
                break;
            case "IF":
                _p++;
                list.Add(If(line));
                return;
            case "FOR":
            {
                _p++;
                var v = Target();
                Expect("=");
                var from = Expression();
                Expect("TO");
                var to = Expression();
                var step = Accept("STEP") ? Expression() : null;
                var body = Block(["NEXT"]);
                Expect("NEXT");
                if (Cur.Kind == Tok.Ident && !Keywords.Contains(Cur.Text)) _p++; // NEXT I
                list.Add(new ForStmt(line, v, from, to, step, body));
                break;
            }
            case "WHILE":
            {
                _p++;
                var c = Expression();
                var body = Block(["WEND"]);
                Expect("WEND");
                list.Add(new WhileStmt(line, c, body));
                break;
            }
            case "REPEAT":
            {
                _p++;
                var body = Block(["UNTIL"]);
                Expect("UNTIL");
                list.Add(new RepeatStmt(line, body, Expression()));
                break;
            }
            case "DO":
            {
                _p++;
                var pre = LoopCondition();
                var body = Block(["LOOP"]);
                Expect("LOOP");
                list.Add(new DoStmt(line, pre, body, LoopCondition()));
                break;
            }
            case "EXIT":
            {
                _p++;
                var kind = Cur.Kind == Tok.Ident && Cur.Text is "FOR" or "DO" or "WHILE" or "REPEAT" or "PROC" or "FUNCTION" ? Next().Text : "";
                list.Add(new ExitStmt(line, kind));
                break;
            }
            case "GOTO" or "GOSUB":
                _p++;
                list.Add(new GotoStmt(line, LabelName(), w == "GOSUB"));
                break;
            case "ON" when Peek().Kind == Tok.Ident && Peek().Text == "ERROR":
            {
                _p += 2;
                if (Accept("GOTO"))
                {
                    if (Cur.Kind == Tok.Num && Cur.Text == "0")
                    {
                        _p++;
                        list.Add(new OnErrorStmt(line, 0, null));
                    }
                    else list.Add(new OnErrorStmt(line, 2, LabelName()));
                }
                else if (Cur.Kind == Tok.Ident && Cur.Text == "RESUME" && Peek().Is("NEXT"))
                {
                    _p += 2;
                    list.Add(new OnErrorStmt(line, 1, null));
                }
                else if (Cur.Kind == Tok.Ident && Cur.Text is "BREAK" || At("END"))
                {
                    _p++;
                    list.Add(new OnErrorStmt(line, 0, null));
                }
                else throw new BasicError(line, "Expected ON ERROR GOTO label, ON ERROR GOTO 0 or ON ERROR RESUME NEXT");
                break;
            }
            case "RESUME":
                _p++;
                if (Accept("NEXT")) list.Add(new ResumeStmt(line, true, null));
                else list.Add(new ResumeStmt(line, false, AtEnd || At("ELSE") ? null : LabelName()));
                break;
            case "OPEN":
            {
                _p++;
                var mode = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (mode is not ("IN" or "OUT" or "APPEND" or "NET"))
                    throw new BasicError(line, "Expected OPEN IN, OPEN OUT, OPEN APPEND or OPEN NET, then the channel and the file name (or the address)");
                list.Add(new CommandStmt(line, "OPEN " + mode, Arguments(null)));
                break;
            }
            case "CLOSE":
                _p++;
                Accept("#");
                list.Add(new CommandStmt(line, "CLOSE", AtEnd || At("ELSE") ? [] : Arguments(null)));
                break;
            case "ON":
            {
                _p++;
                var v = Expression();
                var gosub = At("GOSUB");
                if (!Accept("GOTO") && !Accept("GOSUB")) throw new BasicError(line, "Expected GOTO or GOSUB after ON");
                var labels = new List<string> { LabelName() };
                while (Accept(",")) labels.Add(LabelName());
                list.Add(new OnGotoStmt(line, v, labels, gosub));
                break;
            }
            case "RETURN":
                _p++;
                list.Add(new ReturnStmt(line, AtEnd || At("ELSE") ? null : Expression()));
                break;
            case "PROC" or "FUNCTION":
            {
                _p++;
                var name = Next().Text;
                var pars = new List<string>();
                if (Accept("("))
                {
                    if (!At(")"))
                    {
                        do pars.Add(Name()); while (Accept(","));
                    }
                    Expect(")");
                }
                var end = w == "PROC" ? "END PROC" : "END FUNCTION";
                var body = Block([end]);
                Expect("END");
                Next();
                list.Add(new ProcDef(line, name, pars, body, w == "FUNCTION"));
                break;
            }
            case "LOCAL":
            {
                _p++;
                var names = new List<string> { Name() };
                while (Accept(",")) names.Add(Name());
                list.Add(new LocalStmt(line, names));
                break;
            }
            case "DIM":
            {
                _p++;
                do
                {
                    var name = Name();
                    Expect("(");
                    var sizes = Arguments(")");
                    List<Expr>? init = null;
                    if (Accept("="))
                    {
                        init = [];
                        ArrayLiteral(init);
                    }
                    list.Add(new DimStmt(line, name, sizes, init));
                } while (Accept(","));
                break;
            }
            case "CONST":
            {
                _p++;
                var name = Name();
                Expect("=");
                var e = Expression();
                if (e is UnaryExpr { Op: "-", Operand: NumExpr n }) e = n with { Value = -n.Value };
                if (e is not (NumExpr or StrExpr)) throw new BasicError(line, "CONST needs a number or a text");
                _program.Constants[name] = e;
                break;
            }
            case "SELECT":
                _p++;
                list.Add(Select(line));
                break;
            case "INC" or "DEC":
                _p++;
                list.Add(new IncStmt(line, Target(), w == "INC" ? 1 : -1));
                break;
            case "SWAP":
            {
                _p++;
                var a = Target();
                Expect(",");
                list.Add(new SwapStmt(line, a, Target()));
                break;
            }
            case "DATA":
            {
                _p++;
                var values = new List<Expr>();
                do
                {
                    var e = Expression();
                    if (e is UnaryExpr { Op: "-", Operand: NumExpr n }) e = n with { Value = -n.Value };
                    if (e is not (NumExpr or StrExpr)) throw new BasicError(line, "DATA can only hold numbers and texts");
                    values.Add(e);
                } while (Accept(","));
                list.Add(new DataStmt(line, values));
                break;
            }
            case "READ":
            {
                _p++;
                var targets = new List<Expr> { Target() };
                while (Accept(",")) targets.Add(Target());
                list.Add(new ReadStmt(line, targets));
                break;
            }
            case "RESTORE":
                _p++;
                list.Add(new RestoreStmt(line, AtEnd ? null : LabelName()));
                break;
            case "INPUT" when Peek().Is("#"):
            {
                _p += 2;
                var channel = Expression();
                Expect(",");
                var targets = new List<Expr> { Target() };
                while (Accept(",")) targets.Add(Target());
                list.Add(new InputStmt(line, null, targets, channel));
                break;
            }
            case "INPUT":
            {
                _p++;
                Expr? prompt = null;
                if (Cur.Kind == Tok.Str)
                {
                    prompt = new StrExpr(line, Next().Text);
                    if (!Accept(",")) Expect(";");
                }
                var targets = new List<Expr> { Target() };
                while (Accept(",")) targets.Add(Target());
                list.Add(new InputStmt(line, prompt, targets));
                break;
            }
            case "END":
                _p++;
                list.Add(new EndStmt(line));
                break;
            case "ASM":
                _p++;
                list.Add(new AsmStmt(line, _asm[line]));
                break;
            case "CLS":
                _p++;
                list.Add(new CommandStmt(line, "CLS", []));
                break;
            case "APP":
                // APP "x.form": the program is an app, its window the form (CodeGen)
                _p++;
                list.Add(new CommandStmt(line, "APP", Arguments(null)));
                break;
            case "FORM":
            {
                // FORM "y.form": another of the app's forms shown in the window; FORM OPEN "y.form" in a
                // window of its own, FORM DIALOG "y.form" the same, the app's others waiting; FORM CLOSE
                // ["y.form"] its window closed (none: the window whose control called); FORM REDRAW its
                // windows drawn again (PROC Draw)
                var sub = Peek().Text is "OPEN" or "DIALOG" or "CLOSE" or "REDRAW" ? Peek().Text : null;
                _p += sub is null ? 1 : 2;
                var name = sub is null ? "FORM" : "FORM " + sub;
                list.Add(new CommandStmt(line, name, sub == "REDRAW" || sub == "CLOSE" && AtEnd ? [] : Arguments(null)));
                break;
            }
            case "CONTROL" when Peek().Text is "TEXT" or "VALUE":
                // CONTROL TEXT id, text$ / CONTROL VALUE id, n: a control of an app's form
                _p++;
                list.Add(new CommandStmt(line, "CONTROL " + Next().Text, Arguments(null)));
                break;
            case "POPUP":
                // POPUP "Open", "-", "Delete": a menu at the pointer when this event is done (an app's);
                // the item chosen given to PROC Menu(N%), from 1, the lines ("-") not counted
                _p++;
                list.Add(new CommandStmt(line, "POPUP", Arguments(null)));
                break;
            case "POINTER" when Peek().Text is "ON" or "OFF":
                // POINTER OFF: the computer's pointer hidden (the program draws its own); ON: shown
                _p++;
                list.Add(new CommandStmt(line, Next().Text == "OFF" ? "POINTER OFF" : "POINTER ON", []));
                break;
            case "YM":
                // YM register, value / YM VOLUME percent / YM CLOCK Hz / YM OFF: the YM2149
                _p++;
                if (Cur.Kind == Tok.Ident && Cur.Text is "VOLUME" or "CLOCK" or "OFF")
                {
                    var what = Next().Text;
                    list.Add(new CommandStmt(line, "YM " + what, what == "OFF" ? [] : Arguments(null)));
                }
                else list.Add(new CommandStmt(line, "YM", Arguments(null)));
                break;
            case "MSGBOX":
                // MSGBOX message$ [, buttons$ [, title$ [, icon]]]: an alert, waited on
                _p++;
                list.Add(new CommandStmt(line, "MSGBOX", Arguments(null)));
                break;
            case "LOCATE" or "INK" or "PAPER" or "RANDOMIZE" or "POKE" or "DOKE" or "LOKE" or "PALETTE" or "BACKDROP":
                _p++;
                list.Add(new CommandStmt(line, w, Arguments(null)));
                break;
            case "WAIT":
                _p++;
                if (Cur.Kind == Tok.Ident && Cur.Text == "MUSIC")
                {
                    _p++;
                    list.Add(new CommandStmt(line, "WAIT MUSIC", AtEnd || At("ELSE") ? [] : [Expression()]));
                }
                else list.Add(Accept("VBL") ? new CommandStmt(line, "WAIT VBL", []) : new CommandStmt(line, "WAIT", [Expression()]));
                break;
            case "PLOT" or "LINE" or "BOX" or "BAR" or "CIRCLE" or "CIRCLEF" or "ELLIPSE" or "FILL" or "TEXT":
                _p++;
                SkipLayer();
                list.Add(new CommandStmt(line, w, Arguments(null)));
                break;
            case "CLSG":
                _p++;
                if (Accept("#")) Expression(); // a layer: Nova 68 has one bitmap
                list.Add(new CommandStmt(line, w, []));
                break;
            case "INKG":
                _p++;
                list.Add(new CommandStmt(line, w, Arguments(null)));
                break;
            case "SPRITE":
            {
                _p++;
                SkipLayer();
                if (Cur.Kind == Tok.Ident && SpriteCommands.Contains(Cur.Text))
                {
                    var sub = Next().Text;
                    list.Add(new CommandStmt(line, "SPRITE " + sub, Arguments(null)));
                }
                else list.Add(new CommandStmt(line, "SPRITE", Arguments(null)));
                break;
            }
            case "SCREEN":
                _p++;
                if (Cur.Kind == Tok.Ident && Cur.Text == "FRAME")
                {
                    // SCREEN FRAME "TV" or SCREEN FRAME OFF
                    _p++;
                    if (Cur.Kind == Tok.Ident && Cur.Text == "OFF")
                    {
                        _p++;
                        list.Add(new CommandStmt(line, "SCREEN FRAME", [new StrExpr(line, "OFF")]));
                    }
                    else list.Add(new CommandStmt(line, "SCREEN FRAME", Arguments(null)));
                }
                else if (Cur.Kind == Tok.Ident && Cur.Text is "SELECT" or "ON" or "OFF" or "CRT")
                    list.Add(new CommandStmt(line, "SCREEN " + Next().Text, Arguments(null)));
                else list.Add(new CommandStmt(line, "SCREEN", Arguments(null)));
                break;
            case "TILE":
            {
                _p++;
                var sub = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (sub is not ("LOAD" or "MAP" or "SET" or "DRAW"))
                    throw new BasicError(line, "Expected TILE LOAD, MAP, SET or DRAW");
                if (sub == "DRAW" && Accept("#"))
                {
                    var layer = Expression();
                    Expect(",");
                    list.Add(new CommandStmt(line, "TILE DRAW#", [layer, .. Arguments(null)]));
                }
                else list.Add(new CommandStmt(line, "TILE " + sub, Arguments(null)));
                break;
            }
            case "MAP":
            {
                _p++;
                var sub = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (sub is not ("LOAD" or "OBJECTS")) throw new BasicError(line, "Expected MAP LOAD or MAP OBJECTS");
                list.Add(new CommandStmt(line, "MAP " + sub, Arguments(null)));
                break;
            }
            case "BOB":
                _p++;
                if (Cur.Kind == Tok.Ident && Cur.Text == "OFF")
                {
                    _p++;
                    list.Add(new CommandStmt(line, "BOB OFF", AtEnd ? [] : Arguments(null)));
                }
                else list.Add(new CommandStmt(line, "BOB", Arguments(null)));
                break;
            case "PASTE" or "GET":
            {
                _p++;
                if (Cur.Kind != Tok.Ident || Cur.Text is not ("IMAGE" or "BOB"))
                    throw new BasicError(line, $"Expected {w} IMAGE");
                _p++;
                // AMOS writes GET BOB n, x1, y1 TO x2, y2
                var args = new List<Expr>();
                do args.Add(Expression());
                while (Accept(",") || Cur.Kind == Tok.Ident && Cur.Text == "TO" && Next() is not null);
                list.Add(new CommandStmt(line, w + " IMAGE", args));
                break;
            }
            case "PLAY":
            {
                _p++;
                var sub = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (SoundSet.Effects.Contains(sub))
                {
                    list.Add(new CommandStmt(line, "PLAY", [new StrExpr(line, sub)]));
                    break;
                }
                if (!SynthCommands.Contains(sub))
                    throw new BasicError(line, sub == ""
                        ? "Expected a sound effect (PLAY LASER …) or a synth command (PLAY MUSIC …)"
                        : $"PLAY {sub} is not in Nova 68 Basic");
                list.Add(new CommandStmt(line, "PLAY " + sub, AtEnd || At("ELSE") ? [] : Arguments(null)));
                break;
            }
            case "SAM":
            {
                _p++;
                var sub = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (sub is not ("PLAY" or "LOOP" or "STOP")) throw new BasicError(line, "Expected SAM PLAY, SAM LOOP or SAM STOP");
                list.Add(new CommandStmt(line, "SAM " + sub, AtEnd ? [] : Arguments(null)));
                break;
            }
            case "SAY":
                _p++;
                if (Cur.Kind == Tok.Ident && Cur.Is("VOICE"))
                {
                    _p++;
                    list.Add(new CommandStmt(line, "SAY VOICE", AtEnd || At("ELSE") ? [] : Arguments(null)));
                    break;
                }
                list.Add(new CommandStmt(line, "SAY", AtEnd || At("ELSE") ? [] : Arguments(null)));
                break;
            case "SCROLL":
                _p++;
                list.Add(new CommandStmt(line, "SCROLL", Arguments(null)));
                break;
            case "DOUBLE":
            {
                _p++;
                Expect("BUFFER");
                var on = !(Cur.Kind == Tok.Ident && Cur.Text == "OFF");
                if (Cur.Kind == Tok.Ident && Cur.Text is "ON" or "OFF") _p++;
                list.Add(new CommandStmt(line, "DOUBLE BUFFER", [new NumExpr(line, on ? 1 : 0, true)]));
                break;
            }
            case "IMAGE":
                _p++;
                Expect("LOAD");
                list.Add(new CommandStmt(line, "IMAGE LOAD", Arguments(null)));
                break;
            case "OBJECT" when !Peek().Is("=") && !Peek().Is("(") && !_program.Procedures.Contains("OBJECT"):
            {
                // An object from Solid: OBJECT LOAD n, "ship.n68m" (read as the program is compiled), OBJECT MIDDLE n,
                // OBJECT PALETTE first, count, OBJECT CAMERA x, y, z, turn, tilt, roll, and drawn: OBJECT n, x, y, z, turn,
                // tilt, roll, or OBJECT SHOW n, turn, tilt, roll. (A variable may still be named so)
                _p++;
                var part = Cur.Kind == Tok.Ident && Cur.Text is "LOAD" or "MIDDLE" or "PALETTE" or "SHOW" or "CAMERA" ? " " + Next().Text : "";
                list.Add(new CommandStmt(line, "OBJECT" + part, Arguments(null)));
                break;
            }
            case "FONT":
                // FONT LOAD n, "name.n68f" (read as the program is compiled), FONT n (0: the ROM's)
                _p++;
                list.Add(Accept("LOAD") ? new CommandStmt(line, "FONT LOAD", Arguments(null)) : new CommandStmt(line, "FONT", [Expression()]));
                break;
            case "TRACK":
            {
                _p++;
                var sub = Cur.Kind == Tok.Ident ? Next().Text : "";
                if (sub == "SFX")
                {
                    if (Cur.Kind == Tok.Ident && Cur.Text is "LOAD" or "VOLUME" or "STOP")
                        list.Add(new CommandStmt(line, "TRACK SFX " + Next().Text, AtEnd ? [] : Arguments(null)));
                    else list.Add(new CommandStmt(line, "TRACK SFX", Arguments(null)));
                    break;
                }
                if (sub is not ("LOAD" or "PLAY" or "STOP" or "LOOP"))
                    throw new BasicError(line, "Expected TRACK LOAD, PLAY, STOP, LOOP or SFX");
                list.Add(new CommandStmt(line, "TRACK " + sub, AtEnd ? [] : Arguments(null)));
                break;
            }
            default:
                if (_program.Procedures.Contains(w))
                {
                    _p++;
                    List<Expr> args;
                    if (At("(") && ClosesStatement())
                    {
                        _p++;
                        args = Arguments(")");
                    }
                    else args = AtEnd || At("ELSE") ? [] : Arguments(null);
                    list.Add(new CallStmt(line, w, args));
                    break;
                }
                if (Keywords.Contains(w)) throw new BasicError(line, $"{w} cannot be used here");
                list.Add(Assignment());
                break;
        }
        if (!AtEnd && !At("ELSE"))
            throw new BasicError(Cur.Line, $"Unexpected {Describe(Cur)} after the statement");
    }

    /// <summary>Whether the bracket at the current token closes just before the end of the statement: Name(a, b).</summary>
    private bool ClosesStatement()
    {
        var depth = 0;
        for (var i = _p; i < _t.Count; i++)
        {
            var t = _t[i];
            if (t.Kind is Tok.NewLine or Tok.Eof) return false;
            if (t.Is("(")) depth++;
            else if (t.Is(")") && --depth == 0)
            {
                var n = _t[i + 1];
                return n.Kind is Tok.NewLine or Tok.Eof || n.Is(":") || n.Is("ELSE");
            }
        }
        return false;
    }

    /// <summary>A "#layer," in front: AMOS Like Basic's layers; Nova 68 Basic draws in the one bitmap.</summary>
    private void SkipLayer()
    {
        if (!Accept("#")) return;
        Expression();
        Expect(",");
    }

    private string LabelName()
    {
        if (Cur.Kind == Tok.Num) return Next().Text;
        return Name();
    }

    private Expr? LoopCondition()
    {
        if (Accept("WHILE")) return Expression();
        if (Accept("UNTIL")) return new UnaryExpr(Cur.Line, "NOT", Expression());
        return null;
    }

    private AssignStmt Assignment()
    {
        var line = Cur.Line;
        var target = Target();
        Expect("=");
        return new AssignStmt(line, target, Expression());
    }

    /// <summary>A variable or an array element.</summary>
    private Expr Target()
    {
        var line = Cur.Line;
        var name = Name();
        if (Accept("(")) return new CallExpr(line, name, Arguments(")"));
        return new VarExpr(line, name);
    }

    /// <summary>Expressions separated by commas, up to the closing word (consumed), or to the end of the statement.</summary>
    private List<Expr> Arguments(string? close)
    {
        var list = new List<Expr>();
        if (close is not null && Accept(close)) return list;
        do list.Add(Expression()); while (Accept(","));
        if (close is not null) Expect(close);
        return list;
    }

    private void ArrayLiteral(List<Expr> into)
    {
        Expect("[");
        if (!At("]"))
        {
            do
            {
                if (At("[")) ArrayLiteral(into);
                else into.Add(Expression());
            } while (Accept(","));
        }
        Expect("]");
    }

    private PrintStmt Print(int line)
    {
        Expr? row = null, col = null, channel = null;
        if (Accept("#"))
        {
            channel = Expression();
            if (!Accept(",")) Accept(";");
        }
        if (Accept("AT"))
        {
            row = Expression();
            Expect(",");
            col = Expression();
            Accept(",");
        }
        var items = new List<PrintItem>();
        while (!AtEnd && !At("ELSE"))
        {
            Expr? value = null;
            if (!At(";") && !At(",")) value = Expression();
            string? sep = null;
            if (At(";") || At(",")) sep = Next().Text;
            items.Add(new PrintItem(value, sep));
            if (sep is null) break;
        }
        return new PrintStmt(line, row, col, items, channel);
    }

    private Stmt If(int line)
    {
        var cond = Expression();
        Accept("THEN");
        if (Cur.Kind != Tok.NewLine && Cur.Kind != Tok.Eof)
        {
            // On one line: IF c THEN a : b ELSE c : d
            var then = SingleLine();
            List<Stmt>? els = null;
            if (Accept("ELSE")) els = SingleLine();
            return new IfStmt(line, [(cond, then)], els);
        }

        var branches = new List<(Expr, List<Stmt>)> { (cond, Block(["ELSE", "ELSEIF", "END IF", "ENDIF"])) };
        List<Stmt>? elseBody = null;
        while (true)
        {
            if (Accept("ELSEIF") || At("ELSE") && Peek().Is("IF") && (_p += 2) > 0)
            {
                var c = Expression();
                Accept("THEN");
                branches.Add((c, Block(["ELSE", "ELSEIF", "END IF", "ENDIF"])));
                continue;
            }
            if (Accept("ELSE"))
            {
                elseBody = Block(["END IF", "ENDIF"]);
                continue;
            }
            if (Accept("ENDIF")) break;
            Expect("END");
            Expect("IF");
            break;
        }
        return new IfStmt(line, branches, elseBody);
    }

    private List<Stmt> SingleLine()
    {
        var list = new List<Stmt>();
        if (Cur.Kind == Tok.Num && Cur.IsInt)
        {
            list.Add(new GotoStmt(Cur.Line, Next().Text, false)); // IF … THEN 100
            return list;
        }
        while (Cur.Kind is not (Tok.NewLine or Tok.Eof) && !At("ELSE"))
        {
            if (Accept(":")) continue;
            Statement(list, lineStart: false);
        }
        return list;
    }

    private SelectStmt Select(int line)
    {
        Accept("CASE");
        var value = Expression();
        var cases = new List<SelectCase>();
        List<Stmt>? els = null;
        while (true)
        {
            while (Cur.Kind == Tok.NewLine || Cur.Is(":")) _p++;
            if (Accept("END"))
            {
                Expect("SELECT");
                break;
            }
            if (Accept("DEFAULT") || At("CASE") && Peek().Is("ELSE") && (_p += 2) > 0)
            {
                els = Block(["CASE", "DEFAULT", "END SELECT"]);
                continue;
            }
            Expect("CASE");
            var items = new List<(Expr, Expr?, string?)>();
            do
            {
                if (Accept("IS"))
                {
                    var op = Next().Text;
                    if (op is not ("=" or "<>" or "<" or ">" or "<=" or ">=")) throw new BasicError(line, "Expected a comparison after IS");
                    items.Add((Expression(), null, op));
                }
                else
                {
                    var low = Expression();
                    items.Add(Accept("TO") ? (low, Expression(), null) : (low, null, null));
                }
            } while (Accept(","));
            cases.Add(new SelectCase(items, Block(["CASE", "DEFAULT", "END SELECT"])));
        }
        return new SelectStmt(line, value, cases, els);
    }

    // ── Expressions ──────────────────────────────────────────────────

    public Expr Expression() => Or();

    private Expr Or()
    {
        var e = And();
        while (At("OR") || At("XOR"))
        {
            var op = Next();
            e = new BinaryExpr(op.Line, op.Text, e, And());
        }
        return e;
    }

    private Expr And()
    {
        var e = Not();
        while (At("AND"))
        {
            var op = Next();
            e = new BinaryExpr(op.Line, "AND", e, Not());
        }
        return e;
    }

    private Expr Not()
    {
        if (At("NOT"))
        {
            var op = Next();
            return new UnaryExpr(op.Line, "NOT", Not());
        }
        return Comparison();
    }

    private Expr Comparison()
    {
        var e = Sum();
        while (Cur.Kind == Tok.Op && Cur.Text is "=" or "<>" or "<" or ">" or "<=" or ">=")
        {
            var op = Next();
            e = new BinaryExpr(op.Line, op.Text, e, Sum());
        }
        return e;
    }

    private Expr Sum()
    {
        var e = Product();
        while (Cur.Kind == Tok.Op && Cur.Text is "+" or "-" or "&")
        {
            var op = Next();
            e = new BinaryExpr(op.Line, op.Text, e, Product());
        }
        return e;
    }

    private Expr Product()
    {
        var e = Unary();
        while (Cur.Kind == Tok.Op && Cur.Text is "*" or "/" or "\\" || At("MOD") || At("DIV"))
        {
            var op = Next();
            e = new BinaryExpr(op.Line, op.Text == "\\" ? "DIV" : op.Text, e, Unary());
        }
        return e;
    }

    private Expr Unary()
    {
        if (Cur.Is("-"))
        {
            var op = Next();
            return new UnaryExpr(op.Line, "-", Unary());
        }
        if (Cur.Is("+"))
        {
            _p++;
            return Unary();
        }
        return Power();
    }

    private Expr Power()
    {
        var e = Primary();
        if (Cur.Is("^"))
        {
            var op = Next();
            return new BinaryExpr(op.Line, "^", e, Unary()); // from the right, and -2 ^ 2 = -4
        }
        return e;
    }

    private Expr Primary()
    {
        var t = Cur;
        switch (t.Kind)
        {
            case Tok.Num:
                _p++;
                return new NumExpr(t.Line, t.Value, t.IsInt);
            case Tok.Str:
                _p++;
                return new StrExpr(t.Line, t.Text);
            case Tok.Op when t.Text == "(":
            {
                _p++;
                var e = Expression();
                Expect(")");
                return e;
            }
            case Tok.Ident when t.Text == "TILE" && Peek().Is("("):
                _p += 2;
                return new CallExpr(t.Line, "TILE", Arguments(")"));
            case Tok.Ident when t.Text == "TEXT" && Peek().Kind == Tok.Ident && Peek().Text == "WIDTH":
                _p += 2;
                Expect("(");
                return new CallExpr(t.Line, "TEXT WIDTH", Arguments(")"));
            case Tok.Ident when t.Text == "SCREEN" && Peek().Kind == Tok.Ident && Peek().Text is "WIDTH" or "HEIGHT":
                _p++;
                return new CallExpr(t.Line, "SCREEN " + Next().Text, []);
            case Tok.Ident when t.Text.EndsWith('#') && Peek().Kind == Tok.Ident:
            {
                // SPRITE#X(no) and the like
                _p++;
                var name = t.Text + Next().Text;
                Expect("(");
                return new CallExpr(t.Line, name, Arguments(")"));
            }
            case Tok.Ident when !Keywords.Contains(t.Text) || t.Text is "INC" or "DEC" or "YM" or "MSGBOX":
            {
                _p++;
                if (Accept("(")) return new CallExpr(t.Line, t.Text, Arguments(")"));
                return new VarExpr(t.Line, t.Text);
            }
        }
        throw new BasicError(t.Line, $"Expected a value, found {Describe(t)}");
    }
}
