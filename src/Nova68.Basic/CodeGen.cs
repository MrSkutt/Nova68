using System.Globalization;
using System.Text;

namespace Nova68.Basic;

/// <summary>
/// Turns a parsed Basic program into 68k assembler that uses sdk/basic/runtime.s.
/// Values are computed into D0 (whole numbers), FP0 (decimal numbers) or A0 (strings);
/// values waiting for the other side of an operator are pushed on the stack.
/// </summary>
public sealed class CodeGen
{
    private readonly BasicProgram _program;
    private readonly List<(string Text, int Line)> _text = [];
    private readonly StringBuilder _data = new();
    private readonly SortedDictionary<string, BType> _vars = new(StringComparer.Ordinal);
    private readonly Dictionary<string, (BType Type, int Dims)> _arrays = [];
    private readonly Dictionary<string, ProcDef> _procs = [];
    private readonly Dictionary<string, string?> _labels = [];        // label → the procedure it is in, or null
    private readonly Dictionary<string, string> _strings = [];         // text → its constant's label
    private readonly List<DataStmt> _dataStmts = [];
    private readonly List<(int Line, string Name)> _labelLines = [];
    private readonly List<BasicError> _errors = [];
    private readonly Stack<(string Kind, string Exit)> _loops = new();
    private int _line;
    private int _unique;
    private ProcDef? _proc;
    private string _procExit = "";

    public IReadOnlyList<BasicError> Errors => _errors;

    /// <summary>The program's variables and arrays (not the hidden ones the code made), for the debugger:
    /// each name in capitals as the program has it, its label, its type and its dimensions (0: not an array).</summary>
    public IEnumerable<(string Name, string Label, BType Type, int Dims)> Variables =>
        _vars.Where(v => !v.Key.StartsWith("nb_", StringComparison.Ordinal)).Select(v => (v.Key, VarLabel(v.Key), v.Value, 0))
            .Concat(_arrays.Select(a => (a.Key, ArrayLabel(a.Key), a.Value.Type, a.Value.Dims)));

    private readonly string _dir;
    private readonly ImageSet _images = new();
    private readonly SoundSet _sounds = new();
    private string? _sfxBank;   // TRACK SFX LOAD: the sound bank, as the program goes

    /// <summary>
    /// Branches and calls with 32-bit distances (bsr.l, beq.l …), for programs whose code is
    /// longer than a 16-bit branch reaches. The compiler turns it on when it is needed.
    /// </summary>
    public bool LongBranches { get; init; }

    private static readonly System.Text.RegularExpressions.Regex ShortableBranch =
        new(@"^(\s+)(bra|bsr|bhi|bls|bcc|bcs|bhs|blo|bne|beq|bvc|bvs|bpl|bmi|bge|blt|bgt|ble)(\s+)", System.Text.RegularExpressions.RegexOptions.Compiled);

    /// <summary>The assembler's options (the SDK's folder), for TRACK SFX's recordings.</summary>
    public Nova68.Assembler.AssemblerOptions Options { get; init; } = new();
    private bool _onError;      // the program has ON ERROR: each statement notes where it starts and ends
    private bool _anim;         // the program has SPRITE ANIM: the runtime moves its sprites on (NB_ANIM)
    private bool _uses3D;       // … OBJECT: the runtime has its objects (NB_OBJECTS)
    private readonly List<byte[]> _objects = [];                    // the files of OBJECT LOAD
    private readonly Dictionary<CommandStmt, int> _objectOf = new(ReferenceEqualityComparer.Instance);
    private readonly Dictionary<CommandStmt, int> _thingsOf = [];       // MAP OBJECTS "level.tmx", "name": its table of objects
    private readonly List<(int X, int Y)[]> _things = [];
    private int _stmtCount;
    private readonly Dictionary<CommandStmt, int> _soundOf = [];
    private readonly Dictionary<CommandStmt, int> _imageOf = [];
    private readonly Dictionary<CommandStmt, int> _mapOf = [];
    private bool _flips;                // a map has tiles turned over (Tiled's): the runtime's rt_tl_put turns them
    private readonly Dictionary<CommandStmt, int> _fontOf = [];
    private readonly List<byte[]> _fonts = [];
    private readonly List<(int W, int H, int[] Cells)> _maps = [];

    /// <summary>Files the generated assembler includes with incbin (the pictures), by full path.</summary>
    public Dictionary<string, byte[]> Files { get; } = [];

    /// <param name="sourceDir">The program's folder: pictures are looked for there.</param>
    public CodeGen(BasicProgram program, string sourceDir)
    {
        _program = program;
        _dir = sourceDir;
    }

    // ── The whole program ────────────────────────────────────────────

    /// <summary>The assembler source, and for each of its lines the Basic line it comes from (0 = none).</summary>
    public (string Asm, List<int> Lines) Generate()
    {
        foreach (var s in _program.Statements.OfType<ProcDef>())
        {
            if (!_procs.TryAdd(s.Name, s)) _errors.Add(new BasicError(s.Line, $"{s.Name} is defined twice"));
        }
        try
        {
            ReadApp();
        }
        catch (BasicError e)
        {
            _errors.Add(e);
        }
        Collect(_program.Statements, null);
        try
        {
            _images.Build();
        }
        catch (BasicError e)
        {
            _errors.Add(e);
        }

        Emit($"NB_ANIM equ {(_anim ? 1 : 0)}");
        Emit($"NB_THINGS equ {(_things.Count > 0 ? 1 : 0)}");
        Emit($"NB_FLIPS equ {(_flips ? 1 : 0)}");
        Emit($"NB_OBJECTS equ {(_uses3D ? 1 : 0)}");
        Emit("        include \"nova68.i\"");
        Emit("        text");
        Emit("nb_start:");
        if (_app is not null)
        {
            // An app: NovaOS's header, then its main program, which runs as its window opens and returns
            Emit("        dc.l    \"NAPP\"");
            Emit("        dc.l    rt_app_event");
            Emit($"        dc.w    {_app.First.W},{_app.First.H}");
            Emit("        dc.l    rt_app_title");
            Emit("        dc.l    RT_APP_MEMORY");
            // (its types, icon, menu and keep none; the right button its own if it has PROC Press)
            Emit("        dc.l    0,0,0,0");
            Emit($"        dc.l    {(_procs.ContainsKey("PRESS") ? "APPF_RIGHT" : "0")}");
            Emit("nb_main:");
        }
        else Emit("        bsr     rt_init");
        Emit($"        move.l  #{(_dataStmts.Count > 0 ? "nb_data_0" : "nb_data_end")},rt_dptr");
        if (_images.Entries.Count > 0 && _app is null)
        {
            Emit("        lea     nb_palette,a0");
            Emit("        bsr     rt_setpal");
        }
        Statements(_program.Statements.Where(s => s is not ProcDef));
        Emit(_app is not null ? "        rts" : "        jmp     rt_end");

        foreach (var p in _procs.Values) Procedure(p);

        Emit("        include \"basic/runtime.s\"");
        if (_app is not null) Emit("        include \"basic/app.s\"");
        if (_uses3D)
        {
            Emit("        include \"basic/object.s\"");
            Emit("        include \"solid.i\"");
        }

        // Constants, DATA and variables
        var lines = new List<(string, int)>(_text);
        var tail = new StringBuilder();
        var table = new StringBuilder();
        DataTable(table); // first, as it can add string constants
        tail.AppendLine("        data");
        tail.Append(_data);
        tail.Append(table);
        Pictures(tail);
        tail.AppendLine("        even");
        if (_app is not null) AppData(tail);
        tail.AppendLine("        bss");
        foreach (var (name, type) in _vars)
            tail.AppendLine($"{VarLabel(name)}: ds.l {(type == BType.Float ? 2 : 1)}");
        foreach (var name in _arrays.Keys)
            tail.AppendLine($"{ArrayLabel(name)}: ds.l 1");
        if (_app is not null)
        {
            for (var k = 0; k < _app.Forms.Count; k++)
            {
                tail.AppendLine($"nb_values_{k}: ds.l {Math.Max(1, _app.Forms[k].Ids)}");
                tail.AppendLine($"nb_texts_{k}: ds.b {Math.Max(1, _app.Forms[k].Ids) * 64}");
            }
            tail.AppendLine("        even");
            tail.AppendLine("nb_room: ds.l 1");     // the last: its memory (APP_MEMORY) from here
        }
        foreach (var l in tail.ToString().Split('\n'))
            lines.Add((l.TrimEnd('\r'), 0));

        var sb = new StringBuilder();
        foreach (var (t, _) in lines)
            sb.Append(LongBranches ? ShortableBranch.Replace(t, "$1$2.l$3") : t).Append('\n');
        return (sb.ToString(), lines.Select(l => l.Item2).ToList());
    }

    private void Emit(string asm) => _text.Add((asm, _line));

    // ── An app (APP "x.form") ────────────────────────────────────────
    // The program is an app NovaOS runs in a window: its window is its form, read here as it is
    // compiled, and FORM "y.form" shows another of its forms there (each FORM's form is read too).
    // Each control with a name is a constant, ID_NAME (as the form designer's x_form.i names it for
    // assembler; a later form's number in its upper word), and PROC Name_Click is called when it is
    // pressed. A name more than one form has is the control of that name in the form shown: ID_NAME
    // has $FFFF in its upper word and the name's number in its lower, and its PROCs are shared.

    private sealed record AppForm(string Path, string File, int W, int H, int Ids, List<(int Id, string Name)> Controls);

    private sealed class AppForms
    {
        public List<AppForm> Forms { get; } = [];
        public Dictionary<string, int> Ids { get; } = [];    // a control's name (as IdName has it) → its id, as the program has it
        public List<string> Shared { get; } = [];            // the names more than one form has
        public AppForm First => Forms[0];
    }

    private AppForms? _app;

    private static string IdName(string name) =>
        string.Concat(name.ToUpperInvariant().Select(ch => char.IsAsciiLetterOrDigit(ch) ? ch : '_'));

    /// <summary>Every statement, those in PROCs and in blocks too.</summary>
    private static IEnumerable<Stmt> AllStatements(IEnumerable<Stmt> stmts)
    {
        foreach (var s in stmts)
        {
            yield return s;
            IEnumerable<List<Stmt>> bodies = s is ProcDef p ? [p.Body] : BodiesOf(s);
            foreach (var body in bodies)
                foreach (var t in AllStatements(body)) yield return t;
        }
    }

    private void ReadApp()
    {
        var apps = _program.Statements.OfType<CommandStmt>().Where(c => c.Name == "APP").ToList();
        var forms = AllStatements(_program.Statements).OfType<CommandStmt>()
            .Where(c => c.Name is "FORM" or "FORM OPEN" or "FORM DIALOG" || c is { Name: "FORM CLOSE", Args.Count: > 0 }).ToList();
        if (apps.Count == 0)
        {
            if (forms.Count > 0) throw new BasicError(forms[0].Line, "FORM is for an app: APP \"window.form\" first");
            return;
        }
        var a = apps[0];
        if (apps.Count > 1) throw new BasicError(apps[1].Line, "A program has one APP");
        if (a.Args.Count != 1 || a.Args[0] is not StrExpr file)
            throw new BasicError(a.Line, "APP needs its form's file, for example APP \"window.form\"");
        _app = new AppForms();
        _app.Forms.Add(ReadForm(a.Line, file.Value));
        foreach (var f in forms)
        {
            if (f.Args.Count != 1 || f.Args[0] is not StrExpr other)
                throw new BasicError(f.Line, $"{f.Name} needs a form's file, for example {f.Name} \"settings.form\"");
            if (FormIndex(f.Line, other.Value) < 0) _app.Forms.Add(ReadForm(f.Line, other.Value));
        }
        // each name: its form and id, or, in more than one form, the one in the form shown
        var where = new Dictionary<string, List<(int Form, int Id)>>();
        for (var k = 0; k < _app.Forms.Count; k++)
            foreach (var (id, name) in _app.Forms[k].Controls)
            {
                var key = IdName(name);
                if (!where.TryGetValue(key, out var list)) where[key] = list = [];
                if (list.All(w => w.Form != k)) list.Add((k, id));
            }
        foreach (var (key, list) in where)
        {
            int id;
            if (list.Count == 1) id = list[0].Form << 16 | list[0].Id;
            else
            {
                id = unchecked((int)0xFFFF0000) | _app.Shared.Count;
                _app.Shared.Add(key);
            }
            _app.Ids[key] = id;
            _program.Constants["ID_" + key] = new NumExpr(a.Line, id, true);
        }
    }

    /// <summary>The app's form of that file's number among its forms, or −1.</summary>
    private int FormIndex(int line, string file)
    {
        var path = System.IO.Path.GetFullPath(System.IO.Path.Combine(_dir, file));
        return _app!.Forms.FindIndex(f => string.Equals(f.Path, path, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>A form of the app's, read: its size, its ids, its controls with names.</summary>
    private AppForm ReadForm(int line, string file)
    {
        var path = System.IO.Path.GetFullPath(System.IO.Path.Combine(_dir, file));
        byte[] f;
        try
        {
            f = Options.ReadFile?.Invoke(path) ?? File.ReadAllBytes(path);
        }
        catch (IOException)
        {
            throw new BasicError(line, $"{file} could not be read");
        }
        catch (UnauthorizedAccessException)
        {
            throw new BasicError(line, $"{file} could not be read");
        }
        int W(int at) => f[at] << 8 | f[at + 1];
        if (f.Length < 16 || f[0] != 'N' || f[1] != 'F' || f[2] != 'R' || f[3] != 'M')
            throw new BasicError(line, $"{file} is not a form");
        var controls = new List<(int, string)>();
        var ids = 0;
        for (var i = 0; i < W(10) && 16 + (i + 1) * 20 <= f.Length; i++)
        {
            var at = 16 + i * 20;
            var id = W(at + 2);
            var name = (int)System.Buffers.Binary.BinaryPrimitives.ReadUInt32BigEndian(f.AsSpan(at + 16));
            ids = Math.Max(ids, id);
            if (id == 0 || name <= 0 || name >= f.Length) continue;
            var end = Array.IndexOf(f, (byte)0, name);
            var n = Encoding.UTF8.GetString(f, name, (end < 0 ? f.Length : end) - name);
            if (n.Length == 0) continue;
            controls.Add((id, n));
        }
        return new AppForm(path, file, W(6), W(8), ids, controls);
    }

    /// <summary>
    /// The app's forms, each with its descriptor (nb_fds, FD_… in basic/app.s): the form, its values and
    /// texts, its ids, for each id the PROCs it calls (its press's Name_Click, a field's change and Return,
    /// a stepper's sides Name_Up and Name_Down), its file's name, and for each name more than one form
    /// has its id in it; then PROC Tick's and PROC Key's.
    /// </summary>
    private void AppData(StringBuilder tail)
    {
        var app = _app!;
        tail.AppendLine($"nb_form_count equ {app.Forms.Count}");
        tail.AppendLine($"nb_shared_count equ {app.Shared.Count}");
        tail.AppendLine("nb_fds:");
        for (var k = 0; k < app.Forms.Count; k++)
        {
            tail.AppendLine($"        dc.l    nb_form_{k},nb_values_{k},nb_texts_{k},{app.Forms[k].Ids},nb_clicks_{k},nb_changes_{k},nb_enters_{k},nb_ups_{k},nb_downs_{k},nb_fname_{k},nb_shared_{k}");
            tail.AppendLine("        dc.w    0,0,-1,0");     // its field with the cursor, its popup open, its window (none yet)
        }
        for (var k = 0; k < app.Forms.Count; k++)
        {
            var form = app.Forms[k];
            tail.AppendLine($"nb_form_{k}: incbin \"{form.Path.Replace("\\", "/")}\"");
            tail.AppendLine("        even");
            foreach (var (table, suffix) in new[] { ("nb_clicks", "_CLICK"), ("nb_changes", "_CHANGE"), ("nb_enters", "_ENTER"),
                         ("nb_ups", "_UP"), ("nb_downs", "_DOWN") })
            {
                tail.Append($"{table}_{k}:");
                for (var id = 1; id <= Math.Max(1, form.Ids); id++)
                {
                    var proc = form.Controls.Where(c => c.Id == id).Select(c => IdName(c.Name) + suffix)
                        .FirstOrDefault(p => _procs.TryGetValue(p, out var d) && !d.IsFunction && d.Params.Count == 0);
                    tail.AppendLine($"        dc.l    {(proc is null ? "0" : ProcLabel(proc))}");
                }
            }
            tail.Append($"nb_shared_{k}:");
            if (app.Shared.Count == 0) tail.AppendLine("        dc.w    0");
            foreach (var name in app.Shared)
                tail.AppendLine($"        dc.w    {form.Controls.Where(c => IdName(c.Name) == name).Select(c => c.Id).FirstOrDefault()}");
            tail.AppendLine($"nb_fname_{k}: dc.b    \"{System.IO.Path.GetFileName(form.File).Replace("\"", "").Replace("\\", @"\\")}\",0");
            tail.AppendLine("        even");
        }
        tail.AppendLine($"nb_tick: dc.l    {(_procs.TryGetValue("TICK", out var t) && !t.IsFunction && t.Params.Count == 0 ? ProcLabel("TICK") : "0")}");
        // PROC Key(C%, K%): the character typed, or the key pressed (two whole numbers)
        var key = _procs.TryGetValue("KEY", out var k2) && !k2.IsFunction && k2.Params.Count == 2
            && k2.Params.All(p => TypeOfName(p) == BType.Int);
        if (_procs.ContainsKey("KEY") && !key)
            _errors.Add(new BasicError(k2!.Line, "PROC Key takes two whole numbers: PROC Key(C%, K%)"));
        tail.AppendLine($"nb_keyproc: dc.l    {(key ? ProcLabel("KEY") : "0")}");
        // PROC Draw: on the window's contents each time they are drawn, before its form
        var draw = _procs.TryGetValue("DRAW", out var d2) && !d2.IsFunction && d2.Params.Count == 0;
        if (_procs.ContainsKey("DRAW") && !draw)
            _errors.Add(new BasicError(d2!.Line, "PROC Draw takes nothing: PROC Draw"));
        tail.AppendLine($"nb_drawproc: dc.l    {(draw ? ProcLabel("DRAW") : "0")}");
        // PROC Press(X%, Y%, B%): a press on no control (B% 1, 5 a double-click) or the right button
        // anywhere (2); PROC Drag(X%, Y%) each frame the button is held after one on no control;
        // PROC Menu(N%): POPUP's item N% chosen
        tail.AppendLine($"nb_pressproc: dc.l    {AppProc("PRESS", 3, "PROC Press takes three whole numbers: PROC Press(X%, Y%, B%)")}");
        tail.AppendLine($"nb_dragproc: dc.l    {AppProc("DRAG", 2, "PROC Drag takes two whole numbers: PROC Drag(X%, Y%)")}");
        tail.AppendLine($"nb_menuproc: dc.l    {AppProc("MENU", 1, "PROC Menu takes a whole number: PROC Menu(N%)")}");
    }

    /// <summary>An app's PROC NAME of so many whole numbers: its label, or 0 (none, or wrong: an error).</summary>
    private string AppProc(string name, int count, string wrong)
    {
        if (!_procs.TryGetValue(name, out var p)) return "0";
        if (!p.IsFunction && p.Params.Count == count && p.Params.All(q => TypeOfName(q) == BType.Int)) return ProcLabel(name);
        _errors.Add(new BasicError(p.Line, wrong));
        return "0";
    }
    private string Label() => $"nb_{++_unique}";

    private void Error(int line, string message) => throw new BasicError(line, message);

    // ── Names and types ──────────────────────────────────────────────

    private static string Mangle(string name) =>
        name.Replace("$", "_S").Replace("%", "_I").Replace("#", "_H");

    private static string VarLabel(string name) => "V_" + Mangle(name);
    private static string ArrayLabel(string name) => "A_" + Mangle(name);
    private static string ProcLabel(string name) => "P_" + Mangle(name);
    private static string UserLabel(string name) => "L_" + Mangle(name);

    public static BType TypeOfName(string name) =>
        name.EndsWith('$') ? BType.Str : name.EndsWith('%') ? BType.Int : BType.Float;

    private static int SizeOf(BType t) => t == BType.Float ? 8 : 4;

    private void Var(string name)
    {
        if (!_program.Constants.ContainsKey(name) && !name.Contains('.')) _vars.TryAdd(name, TypeOfName(name));
    }

    /// <summary>
    /// Name.Text or Name.Value in an app: the control of its form named so (its id), and the property's
    /// type: Text a text, Value a whole number (a box ticked, the segment chosen, the slider's 0–1000).
    /// </summary>
    private (int Id, BType Type) Property(string name, int line)
    {
        var dot = name.IndexOf('.');
        var (control, property) = (name[..dot], name[(dot + 1)..]);
        if (_app is null) throw new BasicError(line, $"{name}: a control's property is for an app (APP \"window.form\" first)");
        if (!_app.Ids.TryGetValue(control, out var c))
            throw new BasicError(line, _app.Forms.Count == 1 ? $"The form has no control named {control}" : $"No form of the app has a control named {control}");
        return property switch
        {
            "TEXT" => (c, BType.Str),
            "VALUE" => (c, BType.Int),
            _ => throw new BasicError(line, $"A control has .Text and .Value, not .{property}"),
        };
    }

    /// <summary>Variables, arrays, labels and DATA, through the whole program.</summary>
    private void Collect(IEnumerable<Stmt> stmts, string? proc)
    {
        foreach (var s in stmts)
        {
            switch (s)
            {
                case ProcDef p:
                    if (proc is not null) _errors.Add(new BasicError(p.Line, "A PROC or FUNCTION cannot be inside another one"));
                    foreach (var name in p.Params) Var(name);
                    Collect(p.Body, p.Name);
                    break;
                case LabelStmt l:
                    if (!_labels.TryAdd(l.Name, proc)) _errors.Add(new BasicError(l.Line, $"The label {l.Name} is defined twice"));
                    _labelLines.Add((l.Line, l.Name));
                    break;
                case DimStmt d:
                    _arrays[d.Name] = (TypeOfName(d.Name), d.Sizes.Count);
                    break;
                case DataStmt d:
                    _dataStmts.Add(d);
                    break;
                case OnErrorStmt:
                    _onError = true;
                    break;
                case CommandStmt { Name: "PLAY", Args: [StrExpr effect] } c:
                    _soundOf[c] = _sounds.AddEffect(effect.Value);
                    break;
                case CommandStmt { Name: "SAM PLAY" or "SAM LOOP" or "SAM STOP" } c:
                    try
                    {
                        if (c.Name == "SAM STOP" && c.Args.Count == 0) break;
                        if (c.Args.Count != 1 || c.Args[0] is not StrExpr wav)
                            throw new BasicError(c.Line, $"{c.Name} needs the WAV file's name in quotation marks (it is read when the program is compiled)");
                        _soundOf[c] = _sounds.AddWav(Path.GetFullPath(Path.Combine(_dir, wav.Value)), c.Line);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "TRACK SFX LOAD" } c:
                    if (c.Args is [StrExpr bank]) _sfxBank = Path.GetFullPath(Path.Combine(_dir, bank.Value));
                    else _errors.Add(new BasicError(c.Line, "TRACK SFX LOAD needs the sound bank's file name in quotation marks (it is read when the program is compiled)"));
                    break;
                case CommandStmt { Name: "TRACK SFX" } c:
                    try
                    {
                        _soundOf[c] = TrackSfx(c);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "MAP LOAD" } c:
                    try
                    {
                        _mapOf[c] = Map(c);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "MAP OBJECTS" } c:
                    // X() and Y() are arrays, made by MAP OBJECTS if the program has no DIM for them
                    var tiledThings = c.Args.Count > 0 && c.Args[0] is StrExpr;
                    foreach (var a in c.Args.Skip(tiledThings ? 2 : 1).Take(2))
                        if (a is CallExpr { Args.Count: 0 } arr) _arrays.TryAdd(arr.Name, (TypeOfName(arr.Name), 1));
                    if (tiledThings)
                        try
                        {
                            _thingsOf[c] = Things(c);
                        }
                        catch (BasicError e)
                        {
                            _errors.Add(e);
                        }
                    break;
                case CommandStmt { Name: "TILE LOAD" } c:
                    try
                    {
                        if (c.Args.Count is 1 or 2 && c.Args[0] is StrExpr tiled && Nova68.Core.TiledMap.IsTiled(tiled.Value))
                        {
                            _imageOf[c] = TiledTiles(c, tiled.Value);
                            break;
                        }
                        if (c.Args.Count is < 2 or > 3 || c.Args[0] is not StrExpr tf || c.Args[1] is not NumExpr { IsInt: true } cw)
                            throw new BasicError(c.Line, "TILE LOAD needs the file name in quotation marks and the tile size, for example TILE LOAD \"tiles.png\", 32, 32");
                        if (c.Args.Count == 3 && (c.Args[2] is not NumExpr { IsInt: true } ch || (int)ch.Value != (int)cw.Value))
                            throw new BasicError(c.Line, "Nova 68's tiles are square: the width and height must be the same");
                        _imageOf[c] = _images.AddTileset(Path.GetFullPath(Path.Combine(_dir, tf.Value)), (int)cw.Value, c.Line);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "FONT LOAD" } c:
                    try
                    {
                        _fontOf[c] = Font(c);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "OBJECT LOAD" } c:
                    _uses3D = true;
                    try
                    {
                        _objectOf[c] = Object3D(c);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case CommandStmt { Name: "OBJECT" or "OBJECT MIDDLE" or "OBJECT PALETTE" or "OBJECT SHOW" or "OBJECT CAMERA" }:
                    _uses3D = true;
                    break;
                case CommandStmt { Name: "SPRITE ANIM" }:
                    _anim = true;
                    break;
                case CommandStmt { Name: "SPRITE LOAD" or "IMAGE LOAD" } c:
                    try
                    {
                        _imageOf[c] = Picture(c);
                    }
                    catch (BasicError e)
                    {
                        _errors.Add(e);
                    }
                    break;
                case LocalStmt l:
                    foreach (var n in l.Names) Var(n);
                    break;
            }
            foreach (var e in ExprsOf(s)) CollectVars(e);
            foreach (var body in BodiesOf(s)) Collect(body, proc);
        }
    }

    private void CollectVars(Expr e)
    {
        switch (e)
        {
            case VarExpr v when !IsBuiltinName(v.Name): Var(v.Name); break;
            case CallExpr c: foreach (var a in c.Args) CollectVars(a); break;
            case UnaryExpr u: CollectVars(u.Operand); break;
            case BinaryExpr b: CollectVars(b.Left); CollectVars(b.Right); break;
        }
    }

    private static IEnumerable<Expr> ExprsOf(Stmt s) => s switch
    {
        AssignStmt a => [a.Target, a.Value],
        PrintStmt p => new[] { p.Row, p.Col }.Concat(p.Items.Select(i => i.Value)).OfType<Expr>(),
        IfStmt i => i.Branches.Select(b => b.Cond),
        ForStmt f => new[] { f.Var, f.From, f.To, f.Step }.OfType<Expr>(),
        WhileStmt w => [w.Cond],
        RepeatStmt r => [r.Cond],
        DoStmt d => new[] { d.PreWhile, d.PostWhile }.OfType<Expr>(),
        OnGotoStmt o => [o.Value],
        ReturnStmt r => r.Value is null ? [] : [r.Value],
        CallStmt c => c.Args,
        DimStmt d => d.Sizes.Concat(d.Init ?? []),
        SelectStmt s2 => s2.Cases.SelectMany(c => c.Items.SelectMany(i => new[] { i.Low, i.High }.OfType<Expr>())).Append(s2.Value),
        IncStmt i => [i.Target],
        SwapStmt w => [w.A, w.B],
        ReadStmt r => r.Targets,
        InputStmt i => i.Targets,
        CommandStmt c => c.Args,
        _ => [],
    };

    private static IEnumerable<List<Stmt>> BodiesOf(Stmt s) => s switch
    {
        IfStmt i => i.Branches.Select(b => b.Body).Concat(i.Else is null ? [] : [i.Else]),
        ForStmt f => [f.Body],
        WhileStmt w => [w.Body],
        RepeatStmt r => [r.Body],
        DoStmt d => [d.Body],
        SelectStmt s2 => s2.Cases.Select(c => c.Body).Concat(s2.Else is null ? [] : [s2.Else]),
        _ => [],
    };

    // ── Statements ───────────────────────────────────────────────────

    private void Statements(IEnumerable<Stmt> stmts)
    {
        foreach (var s in stmts)
        {
            try
            {
                Statement(s);
            }
            catch (BasicError e)
            {
                _errors.Add(e);
            }
        }
    }

    private void Statement(Stmt s)
    {
        if (!_onError || s is LabelStmt or ProcDef or DataStmt or LocalStmt)
        {
            StatementCode(s);
            return;
        }
        // For ON ERROR: where the statement starts (RESUME), where the next one starts
        // (RESUME NEXT), and the stack as it is between statements
        var n = _stmtCount++;
        Emit($"nb_s{n}:");
        Emit("        move.l  sp,rt_stmtsp");
        Emit($"        move.l  #nb_s{n},rt_stmtpc");
        Emit($"        move.l  #nb_se{n},rt_stmtnext");
        StatementCode(s);
        Emit($"nb_se{n}:");
    }

    private void StatementCode(Stmt s)
    {
        _line = s.Line;
        if (s is LabelStmt l)
        {
            Emit($"{UserLabel(l.Name)}:");
            return;
        }
        if (s is ProcDef) Error(s.Line, "A PROC or FUNCTION cannot be inside a block");
        if (s is not (DataStmt or LocalStmt or AsmStmt))
            Emit($"        move.l  #{s.Line},rt_line");
        if (UsesStrings(s)) Emit("        bsr     rt_gc");

        switch (s)
        {
            case AssignStmt a:
                Store(a.Target, a.Value);
                break;
            case PrintStmt p:
                Print(p);
                break;
            case IfStmt i:
                If(i);
                break;
            case ForStmt f:
                For(f);
                break;
            case WhileStmt w:
            {
                string top = Label(), exit = Label();
                Emit($"{top}:");
                JumpIfFalse(w.Cond, exit);
                Loop("WHILE", exit, w.Body);
                Emit($"        bra     {top}");
                Emit($"{exit}:");
                break;
            }
            case RepeatStmt r:
            {
                string top = Label(), exit = Label();
                Emit($"{top}:");
                Loop("REPEAT", exit, r.Body);
                _line = r.Cond.Line;
                JumpIfFalse(r.Cond, top);
                Emit($"{exit}:");
                break;
            }
            case DoStmt d:
            {
                string top = Label(), exit = Label();
                Emit($"{top}:");
                if (d.PreWhile is not null) JumpIfFalse(d.PreWhile, exit);
                Loop("DO", exit, d.Body);
                if (d.PostWhile is not null)
                {
                    JumpIfFalse(d.PostWhile, exit);
                }
                Emit($"        bra     {top}");
                Emit($"{exit}:");
                break;
            }
            case ExitStmt x:
                Exit(x);
                break;
            case GotoStmt g:
                CheckLabel(g.Line, g.Label);
                Emit(g.Gosub ? $"        bsr     {UserLabel(g.Label)}" : $"        bra     {UserLabel(g.Label)}");
                break;
            case OnGotoStmt o:
            {
                ToInt(o.Value);
                var end = Label();
                for (var i = 0; i < o.Labels.Count; i++)
                {
                    CheckLabel(o.Line, o.Labels[i]);
                    Emit($"        cmp.l   #{i + 1},d0");
                    if (o.Gosub)
                    {
                        var next = Label();
                        Emit($"        bne     {next}");
                        Emit($"        bsr     {UserLabel(o.Labels[i])}");
                        Emit($"        bra     {end}");
                        Emit($"{next}:");
                    }
                    else Emit($"        beq     {UserLabel(o.Labels[i])}");
                }
                Emit($"{end}:");
                break;
            }
            case ReturnStmt r:
                Return(r);
                break;
            case CallStmt c:
                Call(c.Line, c.Name, c.Args, statement: true);
                break;
            case LocalStmt loc:
                if (_proc is null) Error(loc.Line, "LOCAL can only be used in a PROC or FUNCTION");
                foreach (var n in loc.Names) Clear(n);
                break;
            case DimStmt d:
                Dim(d);
                break;
            case SelectStmt sel:
                Select(sel);
                break;
            case IncStmt inc:
                Inc(inc);
                break;
            case SwapStmt sw:
                Swap(sw);
                break;
            case DataStmt:
                break;
            case ReadStmt r:
                foreach (var t in r.Targets)
                {
                    var type = TargetType(t);
                    Emit($"        bsr     rt_read_{(type == BType.Int ? "int" : type == BType.Float ? "float" : "str")}");
                    StoreResult(t, type);
                }
                break;
            case RestoreStmt r:
                Restore(r);
                break;
            case InputStmt inp:
                Input(inp);
                break;
            case OnErrorStmt oe:
                if (oe.Label is not null)
                {
                    CheckLabel(oe.Line, oe.Label);
                    Emit($"        move.l  #{UserLabel(oe.Label)},rt_onerr");
                }
                Emit($"        move.l  #{oe.Mode},rt_errmode");
                Emit("        clr.l   rt_inerr");
                break;
            case ResumeStmt r:
                if (r.Label is not null)
                {
                    CheckLabel(r.Line, r.Label);
                    Emit("        bsr     rt_resume_at");
                    Emit($"        bra     {UserLabel(r.Label)}");
                }
                else Emit(r.Next ? "        jmp     rt_resume_next" : "        jmp     rt_resume");
                break;
            case EndStmt:
                Emit("        jmp     rt_end");
                break;
            case CommandStmt c:
                Command(c);
                break;
            case AsmStmt a:
                foreach (var line in a.Lines) Emit(line);
                break;
            default:
                Error(s.Line, $"Cannot compile {s.GetType().Name}");
                break;
        }
    }

    private void Loop(string kind, string exit, List<Stmt> body)
    {
        _loops.Push((kind, exit));
        Statements(body);
        _loops.Pop();
    }

    private void Exit(ExitStmt x)
    {
        if (x.Kind is "PROC" or "FUNCTION")
        {
            if (_proc is null) Error(x.Line, $"EXIT {x.Kind} outside a procedure");
            Emit($"        bra     {_procExit}");
            return;
        }
        foreach (var (kind, exit) in _loops)
        {
            if (x.Kind.Length == 0 || kind == x.Kind)
            {
                Emit($"        bra     {exit}");
                return;
            }
        }
        Error(x.Line, x.Kind.Length == 0 ? "EXIT outside a loop" : $"EXIT {x.Kind} outside a {x.Kind} loop");
    }

    private void CheckLabel(int line, string label)
    {
        if (!_labels.TryGetValue(label, out var proc)) Error(line, $"The label {label} does not exist");
        if (proc != _proc?.Name)
            Error(line, $"The label {label} is in {(proc is null ? "the main program" : proc)}; jumps cannot go into or out of a procedure");
    }

    private void If(IfStmt i)
    {
        var end = Label();
        foreach (var (cond, body) in i.Branches)
        {
            var next = Label();
            _line = cond.Line;
            JumpIfFalse(cond, next);
            Statements(body);
            Emit($"        bra     {end}");
            Emit($"{next}:");
        }
        if (i.Else is not null) Statements(i.Else);
        Emit($"{end}:");
    }

    private void For(ForStmt f)
    {
        var type = TargetType(f.Var);
        if (type == BType.Str) Error(f.Line, "FOR needs a number variable");
        if (f.Var is not VarExpr v) throw new BasicError(f.Line, "FOR needs a plain variable, not an array element");
        var id = ++_unique;
        var end = $"nb_for_end_{id}";
        var step = $"nb_for_step_{id}";
        _vars[end] = type;
        _vars[step] = type;

        Store(f.Var, f.From);
        EvalAs(f.To, type);
        StoreReg(VarLabel(end), type);
        if (f.Step is null)
        {
            if (type == BType.Int) Emit($"        move.l  #1,{VarLabel(step)}");
            else
            {
                Emit("        fmove.l #1,fp0");
                Emit($"        fmove.d fp0,{VarLabel(step)}");
            }
        }
        else
        {
            EvalAs(f.Step, type);
            StoreReg(VarLabel(step), type);
        }

        string top = Label(), body = Label(), next = Label(), exit = Label(), down = Label();
        Emit($"{top}:");
        if (type == BType.Int)
        {
            Emit($"        move.l  {VarLabel(v.Name)},d0");
            Emit($"        tst.l   {VarLabel(step)}");
            Emit($"        bmi     {down}");
            Emit($"        cmp.l   {VarLabel(end)},d0");
            Emit($"        bgt     {exit}");
            Emit($"        bra     {body}");
            Emit($"{down}:");
            Emit($"        cmp.l   {VarLabel(end)},d0");
            Emit($"        blt     {exit}");
        }
        else
        {
            Emit($"        fmove.d {VarLabel(v.Name)},fp0");
            Emit($"        tst.l   {VarLabel(step)}");
            Emit($"        bmi     {down}");
            Emit($"        fcmp.d  {VarLabel(end)},fp0");
            Emit($"        fbgt    {exit}");
            Emit($"        bra     {body}");
            Emit($"{down}:");
            Emit($"        fcmp.d  {VarLabel(end)},fp0");
            Emit($"        fblt    {exit}");
        }
        Emit($"{body}:");
        _loops.Push(("FOR", exit));
        Statements(f.Body);
        _loops.Pop();
        Emit($"{next}:");
        if (type == BType.Int)
        {
            Emit($"        move.l  {VarLabel(step)},d0");
            Emit($"        add.l   d0,{VarLabel(v.Name)}");
        }
        else
        {
            Emit($"        fmove.d {VarLabel(v.Name)},fp0");
            Emit($"        fadd.d  {VarLabel(step)},fp0");
            Emit($"        fmove.d fp0,{VarLabel(v.Name)}");
        }
        Emit($"        bra     {top}");
        Emit($"{exit}:");
    }

    private void Return(ReturnStmt r)
    {
        if (r.Value is null)
        {
            Emit("        rts");
            return;
        }
        if (_proc is not { IsFunction: true }) Error(r.Line, "RETURN with a value can only be used in a FUNCTION");
        var type = TypeOfName(_proc!.Name);
        EvalAs(r.Value, type);
        if (type == BType.Str) Emit("        bsr     rt_stemp");
        Emit($"        bra     {_procExit}");
    }

    private void Clear(string name)
    {
        var type = TypeOfName(name);
        switch (type)
        {
            case BType.Str:
                Emit($"        lea     {VarLabel(name)},a1");
                Emit("        bsr     rt_sclear");
                break;
            case BType.Float:
                Emit($"        clr.l   {VarLabel(name)}");
                Emit($"        clr.l   {VarLabel(name)}+4");
                break;
            default:
                Emit($"        clr.l   {VarLabel(name)}");
                break;
        }
    }

    private void Dim(DimStmt d)
    {
        var (type, dims) = _arrays[d.Name];
        var skip = Label();
        Emit($"        tst.l   {ArrayLabel(d.Name)}");
        Emit($"        beq.s   {skip}");
        Emit("        jmp     rt_err_dim");
        Emit($"{skip}:");
        foreach (var size in d.Sizes)
        {
            ToInt(size);
            Emit("        move.l  d0,-(sp)");
        }
        Emit($"        move.l  #{SizeOf(type)},d0");
        Emit($"        moveq   #{dims},d1");
        Emit("        bsr     rt_dim");
        Emit($"        lea     {dims * 4}(sp),sp");
        Emit($"        move.l  a0,{ArrayLabel(d.Name)}");
        if (d.Init is null) return;
        // Starting values, in order through the elements
        for (var i = 0; i < d.Init.Count; i++)
        {
            EvalAs(d.Init[i], type);
            if (type == BType.Str) Emit("        move.l  a0,-(sp)");
            Emit($"        move.l  {ArrayLabel(d.Name)},a1");
            Emit($"        lea     {8 + 4 * dims + i * SizeOf(type)}(a1),a1");
            switch (type)
            {
                case BType.Int: Emit("        move.l  d0,(a1)"); break;
                case BType.Float: Emit("        fmove.d fp0,(a1)"); break;
                default:
                    Emit("        move.l  (sp)+,a0");
                    Emit("        bsr     rt_sassign");
                    break;
            }
        }
    }

    private void Select(SelectStmt sel)
    {
        var type = TypeOf(sel.Value);
        // (its name's ending its type, as Store and the comparisons go by the name: no ending would
        // be a decimal number's 8 bytes stored into a whole number's 4, over the variable after it)
        var hidden = $"nb_sel_{++_unique}" + (type == BType.Int ? "%" : type == BType.Str ? "$" : "");
        _vars[hidden] = type;
        var selVar = new VarExpr(sel.Line, hidden);
        Store(selVar, sel.Value);
        var end = Label();
        foreach (var c in sel.Cases)
        {
            string body = Label(), next = Label();
            foreach (var (low, high, isOp) in c.Items)
            {
                Expr test = isOp is not null ? new BinaryExpr(sel.Line, isOp, selVar, low)
                    : high is not null ? new BinaryExpr(sel.Line, "AND", new BinaryExpr(sel.Line, ">=", selVar, low), new BinaryExpr(sel.Line, "<=", selVar, high))
                    : new BinaryExpr(sel.Line, "=", selVar, low);
                Truth(test);
                Emit($"        tst.l   d0");
                Emit($"        bne     {body}");
            }
            Emit($"        bra     {next}");
            Emit($"{body}:");
            Statements(c.Body);
            Emit($"        bra     {end}");
            Emit($"{next}:");
        }
        if (sel.Else is not null) Statements(sel.Else);
        Emit($"{end}:");
        if (type == BType.Str)
        {
            Emit($"        lea     {VarLabel(hidden)},a1");
            Emit("        bsr     rt_sclear");
        }
    }

    private void Inc(IncStmt inc)
    {
        var type = TargetType(inc.Target);
        if (type == BType.Str) Error(inc.Line, "INC and DEC need a number variable");
        Address(inc.Target);
        if (type == BType.Int)
            Emit(inc.Delta > 0 ? "        addq.l  #1,(a0)" : "        subq.l  #1,(a0)");
        else
        {
            Emit("        fmove.d (a0),fp0");
            Emit(inc.Delta > 0 ? "        fadd.l  #1,fp0" : "        fsub.l  #1,fp0");
            Emit("        fmove.d fp0,(a0)");
        }
    }

    private void Swap(SwapStmt sw)
    {
        var ta = TargetType(sw.A);
        if (ta != TargetType(sw.B)) Error(sw.Line, "SWAP needs two variables of the same kind");
        Address(sw.A);
        Emit("        move.l  a0,-(sp)");
        Address(sw.B);
        Emit("        move.l  a0,a1");
        Emit("        move.l  (sp)+,a0");
        Emit("        move.l  (a0),d0");
        Emit("        move.l  (a1),d1");
        Emit("        move.l  d1,(a0)");
        Emit("        move.l  d0,(a1)");
        if (ta == BType.Float)
        {
            Emit("        move.l  4(a0),d0");
            Emit("        move.l  4(a1),d1");
            Emit("        move.l  d1,4(a0)");
            Emit("        move.l  d0,4(a1)");
        }
        if (ta == BType.Str)
        {
            // Each string's owner is now the other place
            string s1 = Label(), s2 = Label();
            Emit("        tst.l   d1");
            Emit($"        beq.s   {s1}");
            Emit("        move.l  d1,a2");
            Emit("        move.l  a0,(a2)");
            Emit($"{s1}:");
            Emit("        tst.l   d0");
            Emit($"        beq.s   {s2}");
            Emit("        move.l  d0,a2");
            Emit("        move.l  a1,(a2)");
            Emit($"{s2}:");
        }
    }

    private void Restore(RestoreStmt r)
    {
        if (r.Label is null)
        {
            Emit($"        move.l  #{(_dataStmts.Count > 0 ? "nb_data_0" : "nb_data_end")},rt_dptr");
            return;
        }
        if (!_labels.ContainsKey(r.Label)) Error(r.Line, $"The label {r.Label} does not exist");
        var labelLine = _labelLines.First(l => l.Name == r.Label).Line;
        var index = _dataStmts.FindIndex(d => d.Line >= labelLine);
        Emit($"        move.l  #{(index < 0 ? "nb_data_end" : $"nb_data_{index}")},rt_dptr");
    }

    private void Input(InputStmt inp)
    {
        if (inp.Channel is not null)
        {
            foreach (var t in inp.Targets)
            {
                ToInt(inp.Channel);
                Emit("        bsr     rt_finput");
                var type = TargetType(t);
                if (type != BType.Str)
                {
                    Emit("        bsr     rt_val");
                    Convert(BType.Float, type, inp.Line);
                }
                StoreResult(t, type);
            }
            return;
        }
        if (inp.Prompt is not null)
        {
            Eval(inp.Prompt);
            Emit("        bsr     rt_pstr");
        }
        foreach (var t in inp.Targets)
        {
            if (inp.Prompt is null || t != inp.Targets[0])
            {
                Eval(new StrExpr(inp.Line, "? "));
                Emit("        bsr     rt_pstr");
            }
            Emit("        bsr     rt_input");
            var type = TargetType(t);
            if (type != BType.Str)
            {
                Emit("        bsr     rt_val");
                Convert(BType.Float, type, inp.Line);
            }
            StoreResult(t, type);
        }
    }

    private void Print(PrintStmt p)
    {
        if (p.Printer)
        {
            // LPRINT: the printing goes to the machine's printer until the statement ends
            Emit("        moveq   #-1,d0");
            Emit("        move.l  d0,rt_outh");
            Print(p with { Printer = false });
            Emit("        clr.l   rt_outh");
            return;
        }
        if (p.Channel is not null)
        {
            // PRINT #: the printing goes to the file until the statement ends
            ToInt(p.Channel);
            Emit("        bsr     rt_pfile");
            Print(p with { Channel = null });
            Emit("        clr.l   rt_outh");
            return;
        }
        if (p.Row is not null)
        {
            ToInt(p.Row);
            Emit("        move.l  d0,-(sp)");
            ToInt(p.Col!);
            Emit("        move.l  d0,d1");
            Emit("        move.l  (sp)+,d0");
            Emit("        bsr     rt_locate");
        }
        string? last = null;
        foreach (var item in p.Items)
        {
            if (item.Value is not null)
            {
                var type = Eval(item.Value);
                Emit(type switch { BType.Int => "        bsr     rt_pint", BType.Float => "        bsr     rt_pfloat", _ => "        bsr     rt_pstr" });
            }
            if (item.Separator == ",") Emit("        bsr     rt_ptab");
            last = item.Separator;
        }
        if (last is null) Emit("        bsr     rt_pnl");
    }

    private void Command(CommandStmt c)
    {
        void Need(int n)
        {
            if (c.Args.Count != n) Error(c.Line, $"{c.Name} needs {n} value{(n == 1 ? "" : "s")}");
        }

        switch (c.Name)
        {
            case "CLS":
                Emit("        bsr     rt_cls");
                break;
            case "POPUP":
                // POPUP "Open", "-", "Delete": its menu at the pointer when the event is done (PROC Menu)
                if (_app is null) Error(c.Line, "POPUP is for an app: APP \"window.form\" first");
                if (c.Args.Count == 0) Error(c.Line, "POPUP needs its items, for example POPUP \"Open\", \"-\", \"Delete\"");
                Emit("        bsr     rt_menu_new");
                foreach (var item in c.Args)
                {
                    EvalAs(item, BType.Str);
                    Emit("        bsr     rt_menu_add");
                }
                break;
            case "POINTER OFF":
                // The computer's pointer hidden over the picture, for a program that draws its own
                Emit("        or.w    #INP_HIDEPOINTER,INP+INP_CTRL");
                break;
            case "POINTER ON":
                Emit("        and.w   #$FFFF-INP_HIDEPOINTER,INP+INP_CTRL");
                break;
            case "SCREEN SELECT":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        bsr     rt_tl_select");
                break;
            case "SCREEN CRT":
            {
                // SCREEN CRT on [, scanlines, curvature, mask, vignette, brightness, softness]: as in
                // AMOS Like Basic, in percent; left out: the Standard look
                if (c.Args.Count is < 1 or > 7)
                    throw new BasicError(c.Line, "SCREEN CRT needs 1 (on) or 0 (off), and up to six values: scanlines, curvature, mask, vignette, brightness, softness");
                int[] standard = [55, 50, 50, 50, 122, 100];
                string[] regs = ["SCAN", "CURVE", "MASK", "VIGNETTE", "BRIGHT", "SOFT"];
                for (var i = 0; i < 6; i++)
                {
                    if (i + 1 < c.Args.Count)
                    {
                        ToInt(c.Args[i + 1]);
                        Emit($"        move.w  d0,VID+VID_CRT_{regs[i]}");
                    }
                    else Emit($"        move.w  #{standard[i]},VID+VID_CRT_{regs[i]}");
                }
                ToInt(c.Args[0]);
                Emit("        tst.l   d0");
                Emit("        sne     d0");
                Emit("        and.w   #1,d0");
                Emit("        addq.w  #CRT_OFF,d0");            // 0 → off, else on
                Emit("        move.w  d0,VID+VID_CRT");
                break;
            }
            case "SCREEN FRAME":
            {
                // SCREEN FRAME "TV": a monitor round the picture, as in AMOS Like Basic; OFF: none
                string[] names = ["C64", "ATARI", "TV", "VGA"];
                if (c.Args.Count != 1 || c.Args[0] is not StrExpr { Value: var name }
                    || (name.ToUpperInvariant() != "OFF" && Array.IndexOf(names, name.ToUpperInvariant()) < 0))
                    throw new BasicError(c.Line, "SCREEN FRAME needs a monitor in quotes, \"C64\", \"Atari\", \"TV\" or \"VGA\", or OFF");
                var mode = name.ToUpperInvariant() == "OFF" ? 1 : Array.IndexOf(names, name.ToUpperInvariant()) + 2;
                Emit($"        move.w  #{mode},VID+VID_FRAME");
                break;
            }
            case "SCREEN ON" or "SCREEN OFF":
                Need(1);
                ToInt(c.Args[0]);
                Emit($"        moveq   #{(c.Name == "SCREEN ON" ? 1 : 0)},d1");
                Emit("        bsr     rt_layer_onoff");
                break;
            case "OPEN IN" or "OPEN OUT" or "OPEN APPEND" or "OPEN NET":
                Need(2);
                EvalAs(c.Args[1], BType.Str);
                Emit("        move.l  a0,-(sp)");
                ToInt(c.Args[0]);
                Emit("        move.l  (sp)+,a0");
                Emit($"        moveq   #{c.Name switch { "OPEN IN" => 0, "OPEN OUT" => 1, "OPEN NET" => 4, _ => 3 }},d1");   // (4: RT_NET)
                Emit("        bsr     rt_open");
                break;
            case "LPRINT END":
                if (c.Args.Count > 0)
                {
                    EvalAs(c.Args[0], BType.Str);
                    Emit("        bsr     rt_cstring");
                }
                else Emit("        sub.l   a0,a0");
                Emit("        bsr     rt_lprint_end");
                break;
            case "CLOSE":
                if (c.Args.Count == 0) Emit("        moveq   #-1,d0");
                else Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_close");
                break;
            case var name when name.StartsWith("PLAY ", StringComparison.Ordinal):
                Synth(c);
                break;
            case "WAIT MUSIC":
                if (c.Args.Count == 0) Emit("        moveq   #-1,d0");
                else Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_mwait");
                break;
            case "PLAY" or "SAM PLAY" or "SAM LOOP":
                if (!_soundOf.TryGetValue(c, out var sound)) break;   // its error is already reported
                Emit($"        lea     nb_sound_{sound},a0");
                Emit($"        moveq   #{(c.Name == "SAM LOOP" ? 1 : 0)},d0");
                Emit("        bsr     rt_sfx_play");
                break;
            case "SAY":
                Args(c, (BType.Str, "a0"));
                Emit("        bsr     rt_say");
                break;
            case "SAY VOICE":
            {
                // pitch (Hz), speed, throat, melody as 16.16 in SAY's speech block; those left out 0, the default
                string[] fields = ["SPK_PITCH", "SPK_SPEED", "SPK_THROAT", "SPK_MELODY"];
                // or a modern voice by her name, and her speed
                if (c.Args.Count > 0 && c.Args[0] is StrExpr named)
                {
                    if (!named.Value.Trim().Equals("Eleanor", StringComparison.OrdinalIgnoreCase))
                        Error(c.Line, $"SAY VOICE knows no voice called \"{named.Value}\": it is \"Eleanor\"");
                    if (c.Args.Count > 2) Error(c.Line, "SAY VOICE \"Eleanor\" takes one value more, her speed");
                    if (c.Args.Count == 1) Emit("        clr.l   rt_saytalk+SPK_SPEED");
                    else
                    {
                        EvalAs(c.Args[1], BType.Float);
                        Emit("        fmul.d  #65536,fp0");
                        Emit("        fmove.l fp0,rt_saytalk+SPK_SPEED");
                    }
                    Emit("        bsr     rt_say_modern");
                    break;
                }
                if (c.Args.Count > 4) Error(c.Line, "SAY VOICE takes at most four values: pitch, speed, throat, melody");
                Emit("        clr.l   rt_saytalk+SPK_VOICE");
                for (var i = 0; i < fields.Length; i++)
                {
                    if (i >= c.Args.Count)
                    {
                        Emit($"        clr.l   rt_saytalk+{fields[i]}");
                        continue;
                    }
                    EvalAs(c.Args[i], BType.Float);
                    Emit("        fmul.d  #65536,fp0");
                    Emit("        fmove.l fp0,d0");
                    if (fields[i] == "SPK_MELODY")
                    {
                        // a melody of 0 (or less) is none, a robot's: −1 in the block, whose 0 is the default
                        Emit("        tst.l   d0");
                        Emit("        sle     d1");
                        Emit("        extb.l  d1");
                        Emit("        or.l    d1,d0");
                    }
                    Emit($"        move.l  d0,rt_saytalk+{fields[i]}");
                }
                break;
            }
            case "SAM STOP":
                Emit(_soundOf.TryGetValue(c, out var stop) ? $"        lea     nb_sound_{stop},a0" : "        sub.l   a0,a0");
                Emit("        bsr     rt_sfx_stop");
                break;
            case "MAP LOAD":
                if (!_mapOf.TryGetValue(c, out var mapNo)) break;           // (told when it was read)
                Emit($"        lea     nb_map_{mapNo},a0");
                Emit("        bsr     rt_map_load");
                break;
            case "MAP OBJECTS" when c.Args.Count > 0 && c.Args[0] is StrExpr:
            {
                // MAP OBJECTS "level.tmx", "name", X(), Y() [, count]: the objects of a Tiled map, read when the program was built
                if (c.Args.Count is < 4 or > 5 || c.Args[2] is not CallExpr { Args.Count: 0 } xs || c.Args[3] is not CallExpr { Args.Count: 0 } ys)
                    throw new BasicError(c.Line, "MAP OBJECTS with a Tiled map needs its file, a name and two arrays: MAP OBJECTS \"level.tmx\", \"coin\", X(), Y() [, count]");
                if (TypeOfName(xs.Name) == BType.Str || TypeOfName(ys.Name) == BType.Str) Error(c.Line, "MAP OBJECTS needs number arrays");
                if (!_thingsOf.TryGetValue(c, out var things)) break;       // (told when it was read)
                Emit($"        lea     nb_things_{things},a2");
                Emit($"        lea     {ArrayLabel(xs.Name)},a0");
                Emit($"        lea     {ArrayLabel(ys.Name)},a1");
                Emit($"        moveq   #{SizeOf(TypeOfName(xs.Name))},d2");
                Emit($"        moveq   #{SizeOf(TypeOfName(ys.Name))},d3");
                Emit("        bsr     rt_map_things");
                if (c.Args.Count == 5)
                {
                    if (c.Args[4] is not VarExpr count) throw new BasicError(c.Line, "The fifth value of MAP OBJECTS with a Tiled map is the variable for how many");
                    Convert(BType.Int, TypeOfName(count.Name), c.Line);
                    StoreReg(VarLabel(count.Name), TypeOfName(count.Name));
                }
                break;
            }
            case "MAP OBJECTS":
            {
                if (c.Args.Count is < 3 or > 5 || c.Args[1] is not CallExpr { Args.Count: 0 } xs || c.Args[2] is not CallExpr { Args.Count: 0 } ys)
                    throw new BasicError(c.Line, "MAP OBJECTS needs a tile and two arrays: MAP OBJECTS tile, X(), Y() [, count [, KEEP]]");
                if (TypeOfName(xs.Name) == BType.Str || TypeOfName(ys.Name) == BType.Str) Error(c.Line, "MAP OBJECTS needs number arrays");
                var keep = c.Args.Count == 5 && c.Args[4] is VarExpr { Name: "KEEP" };
                if (c.Args.Count == 5 && !keep) Error(c.Line, "The fifth value of MAP OBJECTS can only be KEEP");
                ToInt(c.Args[0]);
                Emit($"        lea     {ArrayLabel(xs.Name)},a0");
                Emit($"        lea     {ArrayLabel(ys.Name)},a1");
                Emit($"        moveq   #{SizeOf(TypeOfName(xs.Name))},d2");
                Emit($"        moveq   #{SizeOf(TypeOfName(ys.Name))},d3");
                Emit($"        moveq   #{(keep ? 1 : 0)},d1");
                Emit("        bsr     rt_map_objects");
                if (c.Args.Count >= 4 && c.Args[3] is VarExpr count)
                {
                    Convert(BType.Int, TypeOfName(count.Name), c.Line);
                    StoreReg(VarLabel(count.Name), TypeOfName(count.Name));
                }
                break;
            }
            case "BOB":
                if (c.Args.Count == 4) c = c with { Args = [.. c.Args, new NumExpr(c.Line, 0, true)] };
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"), (BType.Int, "d3"), (BType.Int, "d4"));
                Emit("        bsr     rt_bob");
                break;
            case "BOB OFF":
                if (c.Args.Count == 0) Emit("        moveq   #-1,d0");
                else Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_bob_off");
                break;
            case "PASTE IMAGE":
                if (c.Args.Count == 3) c = c with { Args = [.. c.Args, new NumExpr(c.Line, 0, true)] };
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"), (BType.Int, "d3"));
                Emit("        bsr     rt_paste");
                break;
            case "GET IMAGE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"), (BType.Int, "d3"), (BType.Int, "d4"));
                Emit("        bsr     rt_getimg");
                break;
            case "TILE LOAD":
                if (!_imageOf.TryGetValue(c, out var tilesNo)) break;       // (told when it was read)
                Emit($"        lea     nb_image_{tilesNo},a0");
                Emit("        bsr     rt_tl_load");
                break;
            case "TILE MAP":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_tl_map");
                break;
            case "TILE SET":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"));
                Emit("        bsr     rt_tl_set");
                break;
            case "TILE DRAW":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_tl_draw");
                break;
            case "TILE DRAW#":
                Args(c, (BType.Int, "d0"), (BType.Int, "d2"), (BType.Int, "d3"));
                Emit("        movem.l d2-d3,-(sp)");
                Emit("        bsr     rt_tl_select");
                Emit("        movem.l (sp)+,d0-d1");
                Emit("        bsr     rt_tl_draw");
                break;
            case "SCROLL":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"));
                Emit("        bsr     rt_scroll");
                break;
            case "SCREEN":
                Need(2);
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_screen");
                break;
            case "DOUBLE BUFFER":
                ToInt(c.Args[0]);
                Emit("        bsr     rt_double");
                break;
            case "LOCATE":
                Need(2);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,-(sp)");
                ToInt(c.Args[1]);
                Emit("        move.l  d0,d1");
                Emit("        move.l  (sp)+,d0");
                Emit("        bsr     rt_locate");
                break;
            case "INK" or "PAPER" or "RANDOMIZE":
                Need(1);
                ToInt(c.Args[0]);
                Emit($"        bsr     rt_{c.Name.ToLowerInvariant()}");
                break;
            case "WAIT VBL":
                Emit("        bsr     rt_waitvbl");
                break;
            case "WAIT":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        bsr     rt_wait");
                break;
            case "YM":
                // a register of the YM2149 (0–15), at AUD + AUD_YM, a long each
                Need(2);
                ToInt(c.Args[0]);
                Emit("        moveq   #15,d1");
                Emit("        and.l   d0,d1");
                Emit("        lsl.l   #2,d1");
                Emit("        move.l  d1,-(sp)");
                ToInt(c.Args[1]);
                Emit("        move.l  (sp)+,d1");
                Emit("        lea     AUD+AUD_YM,a0");
                Emit("        move.l  d0,(a0,d1.l)");
                break;
            case "MSGBOX":
                MsgBox(c.Line, c.Args, "MSGBOX");
                break;
            case "YM VOLUME":
                Need(1);
                EvalAs(c.Args[0], BType.Float);
                Emit("        fmul.d  #65536,fp0");
                Emit("        fmove.l fp0,AUD+AUD_YM_VOLUME");
                break;
            case "YM CLOCK":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,AUD+AUD_YM_CLOCK");
                break;
            case "YM OFF":
                // its levels 0, its tone and noise off, no effect
                Emit("        lea     AUD+AUD_YM,a0");
                Emit("        move.l  #$3F,7*4(a0)");
                Emit("        clr.l   8*4(a0)");
                Emit("        clr.l   9*4(a0)");
                Emit("        clr.l   10*4(a0)");
                Emit("        clr.l   AUD_YM_FX-AUD_YM(a0)");
                Emit("        clr.l   AUD_YM_FX-AUD_YM+$10(a0)");
                Emit("        clr.l   AUD_YM_FX-AUD_YM+$20(a0)");
                break;
            case "POKE" or "DOKE" or "LOKE":
                Need(2);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,-(sp)");
                ToInt(c.Args[1]);
                Emit("        move.l  (sp)+,a0");
                Emit($"        move.{(c.Name == "POKE" ? "b" : c.Name == "DOKE" ? "w" : "l")}  d0,(a0)");
                break;
            case "PALETTE":
                Need(2);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,-(sp)");
                ToInt(c.Args[1]);
                Emit("        or.l    #$FF000000,d0");
                Emit("        move.l  (sp)+,d1");
                Emit("        and.l   #255,d1");
                Emit("        lsl.l   #2,d1");
                Emit("        lea     VID+VID_PALETTE,a1");
                Emit("        move.l  d0,(a1,d1.l)");
                break;
            case "BACKDROP":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,VID+VID_BACKDROP");
                break;
            case "PLOT" or "FILL":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit($"        bsr     rt_{c.Name.ToLowerInvariant()}");
                break;
            case "LINE" or "BOX" or "BAR":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"), (BType.Int, "d3"));
                Emit($"        bsr     rt_{(c.Name == "LINE" ? "drawline" : c.Name.ToLowerInvariant())}");
                break;
            case "CIRCLE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"));
                Emit("        move.l  d2,d3");
                Emit("        moveq   #0,d4");
                Emit("        bsr     rt_ellipse");
                break;
            case "CIRCLEF" or "ELLIPSE":
                if (c.Name == "CIRCLEF" && c.Args.Count == 3) c = c with { Args = [.. c.Args, c.Args[2]] };
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"), (BType.Int, "d3"));
                Emit($"        moveq   #{(c.Name == "CIRCLEF" ? 1 : 0)},d4");
                Emit("        bsr     rt_ellipse");
                break;
            case "CLSG":
                Emit("        bsr     rt_clsg");
                break;
            case "INKG":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        bsr     rt_inkg_set");
                break;
            case "TEXT":
                Need(3);
                if (TypeOf(c.Args[2]) != BType.Str) c = c with { Args = [c.Args[0], c.Args[1], new CallExpr(c.Line, "STR$", [c.Args[2]])] };
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Str, "a0"));
                Emit("        bsr     rt_text");
                break;
            case "FONT LOAD":
                if (!_fontOf.TryGetValue(c, out var font)) break;           // (told when it was read)
                ToInt(c.Args[0]);
                Emit($"        lea     nb_font_{font},a0");
                Emit("        bsr     rt_font_set");
                break;
            case "OBJECT LOAD":
                if (!_objectOf.TryGetValue(c, out var object3D)) break;     // (told when it was read)
                ToInt(c.Args[0]);
                Emit($"        lea     nb_object_{object3D},a0");
                Emit($"        move.l  #{_objects[object3D].Length},d1");
                Emit("        bsr     rt_obj_load");
                break;
            case "OBJECT MIDDLE":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_obj_middle");
                break;
            case "OBJECT PALETTE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_obj_palette");
                break;
            case "OBJECT" or "OBJECT SHOW" or "OBJECT CAMERA":
            {
                // Its number, if it has one, and up to six numbers in rt_obj_at: x, y, z, turn, tilt, roll (OBJECT SHOW: the last three)
                var (numbered, from, least, needs) = c.Name switch
                {
                    "OBJECT" => (1, 0, 4, "OBJECT needs its number and where it is, x, y and z, and maybe how it is turned: OBJECT 1, 0, 100, 0, turn, tilt, roll"),
                    "OBJECT SHOW" => (1, 3, 1, "OBJECT SHOW needs its number, and maybe how it is turned: OBJECT SHOW 1, turn, tilt, roll"),
                    _ => (0, 0, 3, "OBJECT CAMERA needs where it is, x, y and z, and maybe how it is turned: OBJECT CAMERA 0, -100, 20, turn, tilt, roll"),
                };
                if (c.Args.Count < least || c.Args.Count > numbered + 6 - from)
                {
                    Error(c.Line, needs);
                    break;
                }
                for (var k = 0; k < c.Args.Count; k++)
                {
                    var type = k < numbered ? BType.Int : BType.Float;
                    EvalAs(c.Args[k], type);
                    Push(type, pin: ContainsUserCall(c.Args.Skip(k + 1)));
                }
                for (var k = 5; k >= 0; k--)
                {
                    var given = k >= from && k - from + numbered < c.Args.Count;
                    Emit($"        {(given ? "move.l  (sp)+," : "clr.l   ")}rt_obj_at+{k * 8}");
                    Emit($"        {(given ? "move.l  (sp)+," : "clr.l   ")}rt_obj_at+{k * 8 + 4}");
                }
                if (numbered > 0) Emit("        move.l  (sp)+,rt_obj_no");
                Emit(c.Name switch { "OBJECT" => "        bsr     rt_obj_draw", "OBJECT SHOW" => "        bsr     rt_obj_show", _ => "        bsr     rt_obj_camera" });
                break;
            }
            case "FONT":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_font_use");
                break;
            case "SPRITE LOAD" or "IMAGE LOAD":
                if (c.Args.Count is not (2 or 5)) Error(c.Line, $"{c.Name} needs a number and a file name, and maybe width, height and count");
                if (!_imageOf.TryGetValue(c, out var pictureNo)) break;     // (told when it was read)
                ToInt(c.Args[0]);
                Emit($"        lea     nb_image_{pictureNo},a0");
                if (c.Name == "IMAGE LOAD") Emit("        bsr     rt_bank_set");
                else
                {
                    Emit("        moveq   #0,d1");
                    Emit("        bsr     rt_spr_image");
                }
                break;
            case "SPRITE IMAGE":
                if (c.Args.Count == 2) c = c with { Args = [.. c.Args, new NumExpr(c.Line, 0, true)] };
                Args(c, (BType.Int, "d0"), (BType.Int, "d2"), (BType.Int, "d1"));
                Emit("        movem.l d0-d1,-(sp)");
                Emit("        move.l  d2,d0");
                Emit("        bsr     rt_bank_get");
                Emit("        movem.l (sp)+,d0-d1");
                Emit("        bsr     rt_spr_image");
                break;
            case "SPRITE":
                // SPRITE no, x, y, bank: the bank's first picture, at x, y, on
                Args(c, (BType.Int, "d0"), (BType.Float, "fp0"), (BType.Float, "fp1"), (BType.Int, "d2"));
                Emit("        move.l  d0,-(sp)");
                Emit("        move.l  d2,d0");
                Emit("        bsr     rt_bank_get");
                Emit("        move.l  (sp),d0");
                Emit("        moveq   #0,d1");
                Emit("        bsr     rt_spr_image");
                Emit("        move.l  (sp)+,d0");
                Emit("        bsr     rt_spr_pos");
                break;
            case "SPRITE GROUP" or "SPRITE UNGROUP":
                Args(c, (BType.Int, "d0"), (BType.Str, "a0"));
                Emit($"        bsr     rt_spr_{c.Name[7..].ToLowerInvariant()}");
                break;
            case "SPRITE CLEARGROUP":
                Args(c, (BType.Str, "a0"));
                Emit("        bsr     rt_spr_cleargroup");
                break;
            case "SPRITE ON" or "SPRITE OFF":
                Args(c, (BType.Int, "d0"));
                Emit($"        moveq   #{(c.Name == "SPRITE ON" ? 1 : 0)},d1");
                Emit("        bsr     rt_spr_onoff");
                break;
            case "SPRITE POS" or "SPRITE MOVE":
                Args(c, (BType.Int, "d0"), (BType.Float, "fp0"), (BType.Float, "fp1"));
                Emit($"        bsr     rt_spr_{(c.Name == "SPRITE POS" ? "pos" : "move")}");
                break;
            case "SPRITE ANIM":
                // SPRITE ANIM no, "tag": the sprite plays a tag of its Aseprite picture; SPRITE ANIM no: it stops
                if (c.Args.Count is not (1 or 2)) Error(c.Line, "SPRITE ANIM needs the sprite and the tag's name, for example SPRITE ANIM 1, \"walk\" (SPRITE ANIM 1 stops it)");
                if (c.Args.Count == 2 && c.Args[1] is StrExpr { Value: var tag } && tag.Length > 0 && !_images.Entries.Any(e => e.Anims.Any(a => a.Name == tag)))
                    Error(c.Line, $"SPRITE ANIM: no picture loaded has the tag \"{tag}\""
                        + (_images.Entries.SelectMany(e => e.Anims).Select(a => a.Name).Distinct().ToList() is { Count: > 0 } tags ? $" (they have {string.Join(", ", tags)})" : " (tags come from Aseprite files)"));
                if (c.Args.Count == 1) c = c with { Args = [.. c.Args, new StrExpr(c.Line, "")] };
                Args(c, (BType.Int, "d0"), (BType.Str, "a0"));
                Emit("        bsr     rt_spr_anim");
                break;
            case "SPRITE FRAME" or "SPRITE ALPHA" or "SPRITE PRIORITY":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit($"        bsr     rt_spr_{c.Name[7..].ToLowerInvariant()}");
                break;
            case "SPRITE ZOOM":
                if (c.Args.Count == 2) c = c with { Args = [.. c.Args, c.Args[1]] };
                Args(c, (BType.Int, "d0"), (BType.Float, "fp0"), (BType.Float, "fp1"));
                Emit("        bsr     rt_spr_zoom");
                break;
            case "SPRITE ROTATE":
                Args(c, (BType.Int, "d0"), (BType.Float, "fp0"));
                Emit("        bsr     rt_spr_rotate");
                break;
            case "SPRITE HANDLE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"));
                Emit("        bsr     rt_spr_handle");
                break;
            case "TRACK SFX LOAD":
                break;                  // read by the compiler
            case "TRACK SFX":
                if (!_soundOf.TryGetValue(c, out var sfx)) break;     // its error is already noted
                Emit($"        lea     nb_sound_{sfx},a0");
                Emit("        moveq   #0,d0");
                Emit("        bsr     rt_sfx_play");
                break;
            case "TRACK SFX VOLUME":
                Args(c, (BType.Float, "fp0"));
                Emit("        fmul.l  #100*65536,fp0");
                Emit("        fmove.l fp0,rt_sfxvol");
                Emit("        move.l  #1,rt_sfxvolset");
                break;
            case "TRACK SFX STOP":
                Emit("        sub.l   a0,a0");
                Emit("        bsr     rt_sfx_stop");
                break;
            case "APP":
                break;
            case "FORM":
                // FORM "settings.form": another of the app's forms in its window (read as it is compiled)
                if (_app is null || c.Args is not [StrExpr shown]) Error(c.Line, "FORM needs a form's file, for example FORM \"settings.form\", in an app");
                else
                {
                    Emit($"        move.l  #{FormIndex(c.Line, shown.Value)},d0");
                    Emit("        bsr     rt_form_show");
                }
                break;
            case "FORM OPEN" or "FORM DIALOG":
                // FORM OPEN "about.form": in a window of its own; FORM DIALOG: the app's others wait
                if (_app is null || c.Args is not [StrExpr opened]) Error(c.Line, $"{c.Name} needs a form's file, for example {c.Name} \"settings.form\", in an app");
                else
                {
                    Emit($"        move.l  #{FormIndex(c.Line, opened.Value)},d0");
                    Emit($"        moveq   #{(c.Name == "FORM DIALOG" ? 1 : 0)},d1");
                    Emit("        bsr     rt_form_open");
                }
                break;
            case "FORM REDRAW":
                // FORM REDRAW: the app's windows drawn again when this event is done (PROC Draw called)
                if (_app is null) Error(c.Line, "FORM REDRAW is for an app: APP \"window.form\" first");
                Emit("        bsr     rt_app_redraw");
                break;
            case "FORM CLOSE":
                // FORM CLOSE ["about.form"]: its window closed (none: the window whose control called)
                if (_app is null) Error(c.Line, "FORM CLOSE is for an app: APP \"window.form\" first");
                else if (c.Args is [StrExpr closed]) Emit($"        move.l  #{FormIndex(c.Line, closed.Value)},d0");
                else if (c.Args.Count == 0) Emit("        moveq   #-1,d0");
                else Error(c.Line, "FORM CLOSE takes a form's file, for example FORM CLOSE \"settings.form\", or nothing: its own window");
                Emit("        bsr     rt_form_close");
                break;
            case "CONTROL TEXT":
                if (_app is null) Error(c.Line, "CONTROL is for an app: APP \"window.form\" first");
                Need(2);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,-(sp)");
                EvalAs(c.Args[1], BType.Str);
                Emit("        move.l  (sp)+,d0");
                Emit("        bsr     rt_ctl_text");
                break;
            case "CONTROL VALUE":
                if (_app is null) Error(c.Line, "CONTROL is for an app: APP \"window.form\" first");
                Need(2);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,-(sp)");
                ToInt(c.Args[1]);
                Emit("        move.l  d0,d1");
                Emit("        move.l  (sp)+,d0");
                Emit("        bsr     rt_ctl_value");
                break;
            case "TRACK LOAD":
                Need(1);
                EvalAs(c.Args[0], BType.Str);
                Emit("        bsr     rt_track_load");
                break;
            case "TRACK PLAY":
                Emit("        bsr     rt_track_play");
                break;
            case "TRACK STOP":
                Emit("        bsr     rt_track_stop");
                break;
            case "TRACK LOOP":
                Need(1);
                ToInt(c.Args[0]);
                Emit("        move.l  d0,rt_loop");
                break;
            default:
                Error(c.Line, $"Unknown command {c.Name}");
                break;
        }
    }

    // ── Procedures and functions ─────────────────────────────────────
    // Every variable is global, as in AMOS Like Basic: a procedure saves the variables
    // that are its parameters and locals, and gives them back at the end. So procedures
    // called from inside see them, and recursion works.

    private void Procedure(ProcDef p)
    {
        _proc = p;
        _line = p.Line;
        _procExit = $"{ProcLabel(p.Name)}_exit";
        var saved = p.Params.Concat(LocalsOf(p.Body)).Distinct().ToList();
        var offsets = new Dictionary<string, int>();
        var frame = 0;
        foreach (var name in saved)
        {
            frame += SizeOf(TypeOfName(name));
            offsets[name] = -frame;
        }

        Emit($"{ProcLabel(p.Name)}:");
        Emit($"        link    a6,#-{frame}");
        foreach (var name in saved)
        {
            var v = VarLabel(name);
            var o = offsets[name];
            switch (TypeOfName(name))
            {
                case BType.Int:
                    Emit($"        move.l  {v},{o}(a6)");
                    Emit($"        clr.l   {v}");
                    break;
                case BType.Float:
                    Emit($"        move.l  {v},{o}(a6)");
                    Emit($"        move.l  {v}+4,{o + 4}(a6)");
                    Emit($"        clr.l   {v}");
                    Emit($"        clr.l   {v}+4");
                    break;
                default:
                {
                    // The saved string is owned by its place in the frame meanwhile
                    var skip = Label();
                    Emit($"        move.l  {v},d0");
                    Emit($"        move.l  d0,{o}(a6)");
                    Emit($"        beq.s   {skip}");
                    Emit("        move.l  d0,a0");
                    Emit($"        lea     {o}(a6),a1");
                    Emit("        move.l  a1,(a0)");
                    Emit($"        clr.l   {v}");
                    Emit($"{skip}:");
                    break;
                }
            }
        }
        // The arguments: the caller pushed the first one first
        var argOffset = 8;
        for (var i = p.Params.Count - 1; i >= 0; i--)
        {
            var name = p.Params[i];
            var v = VarLabel(name);
            switch (TypeOfName(name))
            {
                case BType.Int:
                    Emit($"        move.l  {argOffset}(a6),{v}");
                    break;
                case BType.Float:
                    Emit($"        move.l  {argOffset}(a6),{v}");
                    Emit($"        move.l  {argOffset + 4}(a6),{v}+4");
                    break;
                default:
                {
                    var skip = Label();
                    Emit($"        move.l  {argOffset}(a6),d0");
                    Emit($"        move.l  d0,{v}");
                    Emit($"        beq.s   {skip}");
                    Emit("        move.l  d0,a0");
                    Emit($"        move.l  #{v},(a0)");
                    Emit($"        clr.l   {argOffset}(a6)");
                    Emit($"{skip}:");
                    break;
                }
            }
            argOffset += SizeOf(TypeOfName(name));
        }

        Statements(p.Body);
        _line = p.Line;
        if (p.IsFunction)
        {
            // Falling off the end returns 0 or ""
            switch (TypeOfName(p.Name))
            {
                case BType.Int: Emit("        moveq   #0,d0"); break;
                case BType.Float: Emit("        fmove.l #0,fp0"); break;
                default: Emit("        sub.l   a0,a0"); break;
            }
        }
        Emit($"{_procExit}:");
        var result = p.IsFunction ? TypeOfName(p.Name) : (BType?)null;
        if (result == BType.Int) Emit("        move.l  d0,-(sp)");
        if (result == BType.Float) Emit("        fmove.d fp0,-(sp)");
        if (result == BType.Str) Emit("        move.l  a0,-(sp)");
        foreach (var name in Enumerable.Reverse(saved))
        {
            var v = VarLabel(name);
            var o = offsets[name];
            switch (TypeOfName(name))
            {
                case BType.Int:
                    Emit($"        move.l  {o}(a6),{v}");
                    break;
                case BType.Float:
                    Emit($"        move.l  {o}(a6),{v}");
                    Emit($"        move.l  {o + 4}(a6),{v}+4");
                    break;
                default:
                {
                    var skip = Label();
                    Emit($"        lea     {v},a1");
                    Emit("        bsr     rt_sclear");
                    Emit($"        move.l  {o}(a6),d1");
                    Emit($"        move.l  d1,{v}");
                    Emit($"        beq.s   {skip}");
                    Emit("        move.l  d1,a1");
                    Emit($"        move.l  #{v},(a1)");
                    Emit($"{skip}:");
                    break;
                }
            }
        }
        if (result == BType.Int) Emit("        move.l  (sp)+,d0");
        if (result == BType.Float) Emit("        fmove.d (sp)+,fp0");
        if (result == BType.Str) Emit("        move.l  (sp)+,a0");
        Emit("        unlk    a6");
        Emit("        rts");
        _proc = null;
    }

    private static IEnumerable<string> LocalsOf(List<Stmt> body)
    {
        foreach (var s in body)
        {
            if (s is LocalStmt l)
                foreach (var n in l.Names) yield return n;
            foreach (var b in BodiesOf(s))
                foreach (var n in LocalsOf(b)) yield return n;
        }
    }

    /// <summary>Calls a PROC or FUNCTION: the arguments are pushed, the first one first.</summary>
    private BType? Call(int line, string name, List<Expr> args, bool statement)
    {
        if (!_procs.TryGetValue(name, out var p)) throw new BasicError(line, $"{name} is not a PROC or FUNCTION");
        if (statement && p.IsFunction) Error(line, $"{name} is a FUNCTION: use its value, for example X = {name}(…)");
        if (!statement && !p.IsFunction) Error(line, $"{name} is a PROC: it has no value");
        if (args.Count != p.Params.Count)
            Error(line, $"{name} takes {p.Params.Count} value{(p.Params.Count == 1 ? "" : "s")}, not {args.Count}");
        var size = 0;
        for (var i = 0; i < args.Count; i++)
        {
            var type = TypeOfName(p.Params[i]);
            EvalAs(args[i], type);
            Push(type, pin: true);
            size += SizeOf(type);
        }
        Emit($"        bsr     {ProcLabel(name)}");
        if (size > 0) Emit($"        lea     {size}(sp),sp");
        return p.IsFunction ? TypeOfName(name) : null;
    }

    // ── Storing ──────────────────────────────────────────────────────

    private BType TargetType(Expr target) => target switch
    {
        VarExpr v when _program.Constants.ContainsKey(v.Name) => throw new BasicError(v.Line, $"{v.Name} is a CONST and cannot change"),
        VarExpr v when v.Name.Contains('.') => Property(v.Name, v.Line).Type,
        VarExpr v => TypeOfName(v.Name),
        CallExpr c when _arrays.TryGetValue(c.Name, out var a) => a.Type,
        CallExpr c => throw new BasicError(c.Line, $"{c.Name} is not an array (create it with DIM)"),
        _ => throw new BasicError(target.Line, "Expected a variable"),
    };

    /// <summary>A0 = the address of a variable or array element.</summary>
    private void Address(Expr target)
    {
        TargetType(target);
        if (target is VarExpr v)
        {
            Emit($"        lea     {VarLabel(v.Name)},a0");
            return;
        }
        var c = (CallExpr)target;
        var (_, dims) = _arrays[c.Name];
        if (c.Args.Count != dims) Error(c.Line, $"{c.Name} has {dims} dimension{(dims == 1 ? "" : "s")}");
        foreach (var index in c.Args)
        {
            ToInt(index);
            Emit("        move.l  d0,-(sp)");
        }
        Emit($"        move.l  {ArrayLabel(c.Name)},a0");
        Emit($"        moveq   #{dims},d1");
        Emit("        bsr     rt_aelem");
        Emit($"        lea     {dims * 4}(sp),sp");
    }

    private void Store(Expr target, Expr value)
    {
        var type = TargetType(target);
        EvalAs(value, type);
        StoreResult(target, type);
    }

    /// <summary>Stores the value in D0/FP0/A0 (already of the target's type).</summary>
    private void StoreResult(Expr target, BType type)
    {
        if (target is VarExpr p && p.Name.Contains('.'))
        {
            // A control's property: CONTROL TEXT / CONTROL VALUE
            var (id, _) = Property(p.Name, p.Line);
            if (type == BType.Str)
            {
                Emit($"        move.l  #{id},d0");
                Emit("        bsr     rt_ctl_text");
            }
            else
            {
                Emit("        move.l  d0,d1");
                Emit($"        move.l  #{id},d0");
                Emit("        bsr     rt_ctl_value");
            }
            return;
        }
        if (target is VarExpr v)
        {
            StoreReg(VarLabel(v.Name), type);
            return;
        }
        var pin = ContainsUserCall(((CallExpr)target).Args);
        Push(type, pin);
        Address(target);
        Emit("        move.l  a0,a1");
        Pop(type, "0", pin);
        switch (type)
        {
            case BType.Int: Emit("        move.l  d0,(a1)"); break;
            case BType.Float: Emit("        fmove.d fp0,(a1)"); break;
            default: Emit("        bsr     rt_sassign"); break;
        }
    }

    private void StoreReg(string label, BType type)
    {
        switch (type)
        {
            case BType.Int: Emit($"        move.l  d0,{label}"); break;
            case BType.Float: Emit($"        fmove.d fp0,{label}"); break;
            default:
                Emit($"        lea     {label},a1");
                Emit("        bsr     rt_sassign");
                break;
        }
    }

    // ── The stack ────────────────────────────────────────────────────

    /// <summary>Pushes D0/FP0/A0. A pinned string is owned by its stack place, so that it
    /// survives a string compaction in a function called before it is taken back.</summary>
    private void Push(BType type, bool pin)
    {
        switch (type)
        {
            case BType.Int: Emit("        move.l  d0,-(sp)"); break;
            case BType.Float: Emit("        fmove.d fp0,-(sp)"); break;
            default:
                Emit("        move.l  a0,-(sp)");
                if (pin)
                {
                    Emit("        move.l  sp,a1");
                    Emit("        bsr     rt_spin");
                    Emit("        move.l  a0,(sp)");
                }
                break;
        }
    }

    /// <summary>Pops into D0/FP0/A0 (reg "0") or D1/FP1/A1 (reg "1").</summary>
    private void Pop(BType type, string reg, bool pinned)
    {
        switch (type)
        {
            case BType.Int: Emit($"        move.l  (sp)+,d{reg}"); break;
            case BType.Float: Emit($"        fmove.d (sp)+,fp{reg}"); break;
            default:
                Emit($"        move.l  (sp)+,a{reg}");
                if (pinned)
                {
                    if (reg == "1") Emit("        exg     a0,a1");
                    Emit("        bsr     rt_sunpin");
                    if (reg == "1") Emit("        exg     a0,a1");
                }
                break;
        }
    }

    private bool ContainsUserCall(Expr e) => e switch
    {
        CallExpr c => _procs.ContainsKey(c.Name) || ContainsUserCall(c.Args),
        UnaryExpr u => ContainsUserCall(u.Operand),
        BinaryExpr b => ContainsUserCall(b.Left) || ContainsUserCall(b.Right),
        _ => false,
    };

    private bool ContainsUserCall(IEnumerable<Expr> es) => es.Any(ContainsUserCall);

    private bool UsesStrings(Stmt s)
    {
        try
        {
            return s switch
            {
                AssignStmt a => TargetType(a.Target) == BType.Str || UsesStrings(a.Value),
                PrintStmt or InputStmt => true,
                ReadStmt r => r.Targets.Any(t => TargetType(t) == BType.Str),
                CommandStmt c => c.Args.Any(UsesStrings),
                CallStmt c => c.Args.Any(UsesStrings),
                ForStmt f => UsesStrings(f.From) || UsesStrings(f.To) || f.Step is not null && UsesStrings(f.Step),
                IfStmt i => UsesStrings(i.Branches[0].Cond),
                SelectStmt s2 => true,
                ReturnStmt r => r.Value is not null && UsesStrings(r.Value),
                OnGotoStmt o => UsesStrings(o.Value),
                DimStmt d => d.Init is not null && TypeOfName(d.Name) == BType.Str,
                _ => false,
            };
        }
        catch (BasicError)
        {
            return false;
        }
    }

    private bool UsesStrings(Expr e)
    {
        if (TypeOf(e) == BType.Str) return true;
        return e switch
        {
            CallExpr c => c.Args.Any(UsesStrings),
            UnaryExpr u => UsesStrings(u.Operand),
            BinaryExpr b => UsesStrings(b.Left) || UsesStrings(b.Right),
            _ => false,
        };
    }

    // ── Types of expressions ─────────────────────────────────────────

    private static readonly Dictionary<string, BType> BuiltinTypes = new()
    {
        ["ABS"] = BType.Float, ["INT"] = BType.Int, ["SGN"] = BType.Int, ["SQR"] = BType.Float, ["SIN"] = BType.Float,
        ["COS"] = BType.Float, ["TAN"] = BType.Float, ["ATN"] = BType.Float, ["EXP"] = BType.Float, ["LOG"] = BType.Float,
        ["LOG10"] = BType.Float, ["LOG2"] = BType.Float, ["MIN"] = BType.Float, ["MAX"] = BType.Float, ["RND"] = BType.Float,
        ["LEN"] = BType.Int, ["ASC"] = BType.Int, ["VAL"] = BType.Float, ["INSTR"] = BType.Int, ["FIND"] = BType.Int,
        ["FINDLAST"] = BType.Int, ["INC"] = BType.Float, ["DEC"] = BType.Float, ["PEEK"] = BType.Int, ["DEEK"] = BType.Int,
        ["LEEK"] = BType.Int, ["YM"] = BType.Int, ["MSGBOX"] = BType.Int, ["MILLIS"] = BType.Int, ["TICKS"] = BType.Int, ["TIMER"] = BType.Int,
        ["TRACKPLAYING"] = BType.Int, ["TRACKPOS"] = BType.Int, ["TRACKROW"] = BType.Int, ["TRACKSYNC"] = BType.Int,
        ["TRACKHIT"] = BType.Int, ["TRACKPAD"] = BType.Int, ["PI"] = BType.Float,
        ["LEFT$"] = BType.Str, ["RIGHT$"] = BType.Str, ["MID$"] = BType.Str, ["CHR$"] = BType.Str, ["STR$"] = BType.Str,
        ["HEX$"] = BType.Str, ["HEX"] = BType.Str, ["UPPER$"] = BType.Str, ["LOWER$"] = BType.Str, ["SPACE$"] = BType.Str,
        ["STRING$"] = BType.Str, ["TRIM$"] = BType.Str, ["REPEAT$"] = BType.Str, ["REPLACE$"] = BType.Str,
        ["WORD$"] = BType.Str, ["INKEY$"] = BType.Str, ["CONTROL"] = BType.Int, ["CONTROL$"] = BType.Str, ["FORM$"] = BType.Str,
        ["KEYCODE"] = BType.Int,
        ["KEYSTATE"] = BType.Int, ["JOYSTATE"] = BType.Int, ["JOYAXIS"] = BType.Int,
        ["MOUSEX"] = BType.Int, ["MOUSEY"] = BType.Int, ["MOUSEKEY"] = BType.Int, ["MOUSEWHEEL"] = BType.Int,
        ["POINT"] = BType.Int, ["HITBOX"] = BType.Int, ["HIT"] = BType.Int, ["HITCIRCLE"] = BType.Int,
        ["HITGROUP"] = BType.Int, ["HITBOXGROUP"] = BType.Int, ["HITCIRCLEGROUP"] = BType.Int, ["SCREEN WIDTH"] = BType.Int, ["SCREEN HEIGHT"] = BType.Int, ["TILE"] = BType.Int, ["TEXT WIDTH"] = BType.Int,
        ["EOF"] = BType.Int, ["LOC"] = BType.Int, ["PLAYING"] = BType.Int, ["ANYPLAYING"] = BType.Int, ["ERR$"] = BType.Str, ["ERL"] = BType.Int, ["SPRITE#X"] = BType.Float, ["SPRITE#Y"] = BType.Float,
        ["SPRITE#WIDTH"] = BType.Int, ["SPRITE#HEIGHT"] = BType.Int, ["SPRITE#FRAME"] = BType.Int, ["SPRITE#VISIBLE"] = BType.Int, ["SPRITE#ANIM"] = BType.Int,
    };

    /// <summary>Built-ins that are used without brackets.</summary>
    private static bool IsBuiltinName(string name) =>
        name is "INKEY$" or "MILLIS" or "TICKS" or "TIMER" or "TRACKPLAYING" or "TRACKPOS" or "TRACKROW" or "TRACKSYNC" or "PI"
            or "MOUSEX" or "MOUSEY" or "MOUSEKEY" or "MOUSEWHEEL" or "ERR$" or "ERL" or "FORM$";

    public BType TypeOf(Expr e)
    {
        switch (e)
        {
            case NumExpr n: return n.IsInt ? BType.Int : BType.Float;
            case StrExpr: return BType.Str;
            case VarExpr v when _program.Constants.TryGetValue(v.Name, out var c): return TypeOf(c);
            case VarExpr v when IsBuiltinName(v.Name): return BuiltinTypes[v.Name];
            case VarExpr v when v.Name.Contains('.'): return Property(v.Name, v.Line).Type;
            case VarExpr v: return TypeOfName(v.Name);
            case CallExpr c when _arrays.TryGetValue(c.Name, out var a): return a.Type;
            case CallExpr c when _procs.ContainsKey(c.Name): return TypeOfName(c.Name);
            case CallExpr c when c.Name is "ABS" or "MIN" or "MAX" or "INC" or "DEC":
                return c.Args.All(a => TypeOf(a) == BType.Int) ? BType.Int : BType.Float;
            case CallExpr c when BuiltinTypes.TryGetValue(c.Name, out var t): return t;
            case CallExpr c: throw new BasicError(c.Line, $"{c.Name} is not an array, a FUNCTION or a function Nova 68 Basic knows");
            case UnaryExpr u: return u.Op == "NOT" ? BType.Int : TypeOf(u.Operand);
            case BinaryExpr b:
                switch (b.Op)
                {
                    case "=" or "<>" or "<" or ">" or "<=" or ">=" or "AND" or "OR" or "XOR": return BType.Int;
                    case "&": return BType.Str;
                    case "/" or "^": return BType.Float;
                    case "DIV": return BType.Int;
                    case "+" when TypeOf(b.Left) == BType.Str || TypeOf(b.Right) == BType.Str: return BType.Str;
                    default:
                        var l = TypeOf(b.Left);
                        var r = TypeOf(b.Right);
                        if (l == BType.Str || r == BType.Str) throw new BasicError(b.Line, $"{b.Op} cannot be used with text");
                        return l == BType.Int && r == BType.Int ? BType.Int : BType.Float;
                }
        }
        throw new BasicError(e.Line, "Unknown expression");
    }

    // ── Expressions ──────────────────────────────────────────────────

    private void EvalAs(Expr e, BType type) => Convert(Eval(e), type, e.Line);

    private void ToInt(Expr e) => EvalAs(e, BType.Int);

    private void Convert(BType from, BType to, int line)
    {
        if (from == to) return;
        if (from == BType.Str || to == BType.Str)
            Error(line, to == BType.Str ? "Expected a text here (use STR$ or & for a number)" : "Expected a number here, not a text (use VAL)");
        if (to == BType.Float) Emit("        fmove.l d0,fp0");
        else
        {
            Emit("        fintrz.x fp0,fp0");
            Emit("        fmove.l fp0,d0");
        }
    }

    /// <summary>The value into D0, FP0 or A0. Returns its type.</summary>
    private BType Eval(Expr e)
    {
        switch (e)
        {
            case NumExpr n:
                if (n.IsInt) Emit($"        move.l  #{(int)n.Value},d0");
                else Emit($"        fmove.d #{Float(n.Value)},fp0");
                return n.IsInt ? BType.Int : BType.Float;
            case StrExpr s:
                Emit(s.Value.Length == 0 ? "        sub.l   a0,a0" : $"        lea     {StringConstant(s.Value)},a0");
                return BType.Str;
            case VarExpr v when _program.Constants.TryGetValue(v.Name, out var c):
                return Eval(c);
            case VarExpr v when IsBuiltinName(v.Name):
                return Builtin(new CallExpr(v.Line, v.Name, []));
            case VarExpr v when v.Name.Contains('.'):
            {
                var (id, type) = Property(v.Name, v.Line);
                Emit($"        move.l  #{id},d0");
                Emit(type == BType.Str ? "        bsr     rt_ctl_gets" : "        bsr     rt_ctl_get");
                return type;
            }
            case VarExpr v:
            {
                var type = TypeOfName(v.Name);
                Emit(type switch
                {
                    BType.Int => $"        move.l  {VarLabel(v.Name)},d0",
                    BType.Float => $"        fmove.d {VarLabel(v.Name)},fp0",
                    _ => $"        move.l  {VarLabel(v.Name)},a0",
                });
                return type;
            }
            case CallExpr c when _arrays.TryGetValue(c.Name, out var a):
                Address(c);
                Emit(a.Type switch
                {
                    BType.Int => "        move.l  (a0),d0",
                    BType.Float => "        fmove.d (a0),fp0",
                    _ => "        move.l  (a0),a0",
                });
                return a.Type;
            case CallExpr c when _procs.ContainsKey(c.Name):
                return Call(c.Line, c.Name, c.Args, statement: false)!.Value;
            case CallExpr c:
                return Builtin(c);
            case UnaryExpr u:
                return Unary(u);
            case BinaryExpr b:
                return Binary(b);
        }
        throw new BasicError(e.Line, "Unknown expression");
    }

    private static string Float(double v) => v.ToString("R", CultureInfo.InvariantCulture) is var s && (s.Contains('.') || s.Contains('E')) ? s : s + ".0";

    private string StringConstant(string text)
    {
        if (_strings.TryGetValue(text, out var label)) return label;
        label = $"nb_str_{_strings.Count}";
        _strings[text] = label;
        var bytes = Encoding.UTF8.GetBytes(text);
        _data.AppendLine($"{label}: dc.l -1,{bytes.Length}");
        for (var i = 0; i < bytes.Length; i += 16)
            _data.AppendLine("        dc.b    " + string.Join(",", bytes.Skip(i).Take(16).Select(b => "$" + b.ToString("X2"))));
        _data.AppendLine("        even");
        return label;
    }

    private BType Unary(UnaryExpr u)
    {
        if (u.Op == "NOT")
        {
            Truth(u.Operand);
            Emit("        eor.l   #1,d0");
            return BType.Int;
        }
        if (u.Operand is NumExpr n) return Eval(n with { Value = -n.Value });
        var type = Eval(u.Operand);
        switch (type)
        {
            case BType.Int: Emit("        neg.l   d0"); break;
            case BType.Float: Emit("        fneg.x  fp0,fp0"); break;
            default: Error(u.Line, "A text cannot be negative"); break;
        }
        return type;
    }

    /// <summary>D0 = 1 if the value is true (not 0), otherwise 0.</summary>
    private void Truth(Expr e)
    {
        var type = Eval(e);
        if (e is BinaryExpr { Op: "=" or "<>" or "<" or ">" or "<=" or ">=" or "AND" or "OR" or "XOR" } || e is UnaryExpr { Op: "NOT" })
            return; // already 1 or 0
        switch (type)
        {
            case BType.Int:
                Emit("        tst.l   d0");
                Emit("        sne     d0");
                break;
            case BType.Float:
                Emit("        ftst.x  fp0");
                Emit("        fsne    d0");
                break;
            default:
                Error(e.Line, "A text cannot be true or false; compare it, for example A$ <> \"\"");
                break;
        }
        Emit("        and.l   #1,d0");
    }

    private void JumpIfFalse(Expr cond, string target)
    {
        // A condition with texts makes temporary strings each time round a loop
        if (UsesStrings(cond)) Emit("        bsr     rt_gc");
        Truth(cond);
        Emit("        tst.l   d0");
        Emit($"        beq     {target}");
    }

    private BType Binary(BinaryExpr b)
    {
        switch (b.Op)
        {
            case "AND" or "OR" or "XOR":
            {
                Truth(b.Left);
                Emit("        move.l  d0,-(sp)");
                Truth(b.Right);
                Emit("        move.l  (sp)+,d1");
                Emit($"        {(b.Op == "AND" ? "and" : b.Op == "OR" ? "or" : "eor")}.l   d1,d0");
                return BType.Int;
            }
            case "&":
                Concat(b.Left, b.Right, b.Line, anyType: true);
                return BType.Str;
            case "+" when TypeOf(b.Left) == BType.Str || TypeOf(b.Right) == BType.Str:
                Concat(b.Left, b.Right, b.Line, anyType: false);
                return BType.Str;
            case "=" or "<>" or "<" or ">" or "<=" or ">=":
                Compare(b);
                return BType.Int;
        }

        var lt = TypeOf(b.Left);
        var rt = TypeOf(b.Right);
        var type = b.Op is "/" or "^" || lt == BType.Float || rt == BType.Float ? BType.Float : BType.Int;
        Operands(b.Left, b.Right, type);
        if (type == BType.Int)
        {
            switch (b.Op)
            {
                case "+": Emit("        add.l   d1,d0"); break;
                case "-": Emit("        sub.l   d1,d0"); break;
                case "*": Emit("        muls.l  d1,d0"); break;
                case "DIV":
                    Emit("        tst.l   d1");
                    Emit("        beq     rt_err_div");
                    Emit("        divs.l  d1,d0");
                    break;
                case "MOD":
                    Emit("        tst.l   d1");
                    Emit("        beq     rt_err_div");
                    Emit("        divsl.l d1,d2:d0");
                    Emit("        move.l  d2,d0");
                    break;
                default: Error(b.Line, $"Unknown operator {b.Op}"); break;
            }
            return BType.Int;
        }
        switch (b.Op)
        {
            case "+": Emit("        fadd.x  fp1,fp0"); break;
            case "-": Emit("        fsub.x  fp1,fp0"); break;
            case "*": Emit("        fmul.x  fp1,fp0"); break;
            case "/": Emit("        fdiv.x  fp1,fp0"); break;
            case "MOD": Emit("        fmod.x  fp1,fp0"); break;
            case "^": Emit("        bsr     rt_pow"); break;
            case "DIV":
                Emit("        fdiv.x  fp1,fp0");
                Emit("        fintrz.x fp0,fp0");
                Emit("        fmove.l fp0,d0");
                return BType.Int;
            default: Error(b.Line, $"Unknown operator {b.Op}"); break;
        }
        return BType.Float;
    }

    /// <summary>Left into D0/FP0, right into D1/FP1, both as <paramref name="type"/>.</summary>
    private void Operands(Expr left, Expr right, BType type)
    {
        // A simple right side needs no stack
        if (right is NumExpr or VarExpr && TypeOf(right) != BType.Str && !(right is VarExpr rv && (IsBuiltinName(rv.Name) || _program.Constants.ContainsKey(rv.Name))))
        {
            EvalAs(left, type);
            if (type == BType.Int)
            {
                Emit(right is NumExpr n ? $"        move.l  #{(int)n.Value},d1" : $"        move.l  {VarLabel(((VarExpr)right).Name)},d1");
            }
            else if (right is NumExpr n)
                Emit($"        fmove.d #{Float(n.Value)},fp1");
            else
            {
                var name = ((VarExpr)right).Name;
                Emit(TypeOfName(name) == BType.Int ? $"        fmove.l {VarLabel(name)},fp1" : $"        fmove.d {VarLabel(name)},fp1");
            }
            return;
        }
        EvalAs(left, type);
        Push(type, pin: false);
        EvalAs(right, type);
        if (type == BType.Int)
        {
            Emit("        move.l  d0,d1");
            Emit("        move.l  (sp)+,d0");
        }
        else
        {
            Emit("        fmove.x fp0,fp1");
            Emit("        fmove.d (sp)+,fp0");
        }
    }

    private void ToStr(Expr e)
    {
        switch (Eval(e))
        {
            case BType.Int: Emit("        bsr     rt_istr"); break;
            case BType.Float: Emit("        bsr     rt_fstr"); break;
        }
    }

    private void Concat(Expr left, Expr right, int line, bool anyType)
    {
        if (!anyType && (TypeOf(left) != BType.Str || TypeOf(right) != BType.Str))
            Error(line, "+ joins two texts; use & to join a text and a number");
        ToStr(left);
        var pin = ContainsUserCall(right);
        Push(BType.Str, pin);
        ToStr(right);
        Emit("        move.l  a0,a1");
        Pop(BType.Str, "0", pin);
        Emit("        bsr     rt_concat");
    }

    private void Compare(BinaryExpr b)
    {
        var lt = TypeOf(b.Left);
        var rt = TypeOf(b.Right);
        var cc = b.Op switch { "=" => "eq", "<>" => "ne", "<" => "lt", ">" => "gt", "<=" => "le", _ => "ge" };
        if (lt == BType.Str || rt == BType.Str)
        {
            if (lt != rt) Error(b.Line, "A text can only be compared with a text");
            Eval(b.Left);
            var pin = ContainsUserCall(b.Right);
            Push(BType.Str, pin);
            Eval(b.Right);
            Emit("        move.l  a0,a1");
            Pop(BType.Str, "0", pin);
            Emit("        bsr     rt_scmp");
            Emit("        tst.l   d0");
            Emit($"        s{cc}     d0");
        }
        else if (lt == BType.Int && rt == BType.Int)
        {
            Operands(b.Left, b.Right, BType.Int);
            Emit("        cmp.l   d1,d0");
            Emit($"        s{cc}     d0");
        }
        else
        {
            Operands(b.Left, b.Right, BType.Float);
            Emit("        fcmp.x  fp1,fp0");
            Emit($"        fs{cc}    d0");
        }
        Emit("        and.l   #1,d0");
    }

    /// <summary>
    /// MSGBOX message$ [, buttons$ [, title$ [, icon]]] (a statement, or a function: the button pressed,
    /// 1 the first): the ROM's alert, its message's lines wrapped, "Yes|No" its buttons, the first the default.
    /// </summary>
    private void MsgBox(int line, List<Expr> args, string name)
    {
        if (args.Count is < 1 or > 4)
            Error(line, $"{name} takes the message, and if you like the buttons (\"Yes|No\"), a title and an icon (0–4)");
        var all = new List<Expr>(args);
        if (all.Count < 2) all.Add(new StrExpr(line, ""));
        if (all.Count < 3) all.Add(new StrExpr(line, ""));
        if (all.Count < 4) all.Add(new NumExpr(line, 0, true));
        Args(new CallExpr(line, name, all), (BType.Str, "a0"), (BType.Str, "a1"), (BType.Str, "a2"), (BType.Int, "d0"));
        Emit("        bsr     rt_msgbox");
    }

    // ── Built-in functions ───────────────────────────────────────────

    private void Args(CommandStmt c, params (BType Type, string Reg)[] regs) =>
        Args(new CallExpr(c.Line, c.Name, c.Args), regs);

    /// <summary>Evaluates the arguments into the registers given ("d0", "fp1", "a2" …).</summary>
    private void Args(CallExpr c, params (BType Type, string Reg)[] regs)
    {
        if (c.Args.Count != regs.Length)
            Error(c.Line, $"{c.Name} takes {regs.Length} value{(regs.Length == 1 ? "" : "s")}, not {c.Args.Count}");
        if (regs.Length == 1)
        {
            EvalAs(c.Args[0], regs[0].Type);
            var first = regs[0].Reg;
            if (first is "d1") Emit("        move.l  d0,d1");
            if (first is "a1") Emit("        move.l  a0,a1");
            if (first is "fp1") Emit("        fmove.x fp0,fp1");
            return;
        }
        var sizes = regs.Select(r => SizeOf(r.Type)).ToArray();
        for (var i = 0; i < regs.Length; i++)
        {
            EvalAs(c.Args[i], regs[i].Type);
            Push(regs[i].Type, pin: ContainsUserCall(c.Args.Skip(i + 1)));
        }
        var offset = 0;
        for (var i = regs.Length - 1; i >= 0; i--)
        {
            var reg = regs[i].Reg;
            Emit(regs[i].Type == BType.Float ? $"        fmove.d {offset}(sp),{reg}" : $"        move.l  {offset}(sp),{reg}");
            offset += sizes[i];
        }
        Emit($"        lea     {offset}(sp),sp");
    }

    private BType Builtin(CallExpr c)
    {
        const string Deg = "0.017453292519943295", Rad = "57.29577951308232";
        var name = c.Name;
        switch (name)
        {
            case "ABS":
            {
                var t = TypeOf(c);
                Args(c, (t, t == BType.Int ? "d0" : "fp0"));
                if (t == BType.Int)
                {
                    var l = Label();
                    Emit("        tst.l   d0");
                    Emit($"        bpl.s   {l}");
                    Emit("        neg.l   d0");
                    Emit($"{l}:");
                }
                else Emit("        fabs.x  fp0,fp0");
                return t;
            }
            case "INT":
                if (c.Args.Count == 1 && TypeOf(c.Args[0]) == BType.Int)
                {
                    Args(c, (BType.Int, "d0"));
                    return BType.Int;
                }
                Args(c, (BType.Float, "fp0"));
                Emit("        bsr     rt_floor");
                Emit("        fmove.l fp0,d0");
                return BType.Int;
            case "SGN":
            {
                string done = Label(), neg = Label();
                if (c.Args.Count == 1 && TypeOf(c.Args[0]) == BType.Int)
                {
                    Args(c, (BType.Int, "d0"));
                    Emit("        tst.l   d0");
                    Emit($"        beq.s   {done}");
                    Emit($"        bmi.s   {neg}");
                }
                else
                {
                    Args(c, (BType.Float, "fp0"));
                    Emit("        moveq   #0,d0");
                    Emit("        ftst.x  fp0");
                    Emit($"        fbeq    {done}");
                    Emit($"        fblt    {neg}");
                }
                Emit("        moveq   #1,d0");
                Emit($"        bra.s   {done}");
                Emit($"{neg}:");
                Emit("        moveq   #-1,d0");
                Emit($"{done}:");
                return BType.Int;
            }
            case "SQR": Args(c, (BType.Float, "fp0")); Emit("        fsqrt.x fp0,fp0"); return BType.Float;
            case "SIN": Args(c, (BType.Float, "fp0")); Emit($"        fmul.d  #{Deg},fp0"); Emit("        fsin.x  fp0,fp0"); return BType.Float;
            case "COS": Args(c, (BType.Float, "fp0")); Emit($"        fmul.d  #{Deg},fp0"); Emit("        fcos.x  fp0,fp0"); return BType.Float;
            case "TAN": Args(c, (BType.Float, "fp0")); Emit($"        fmul.d  #{Deg},fp0"); Emit("        ftan.x  fp0,fp0"); return BType.Float;
            case "ATN": Args(c, (BType.Float, "fp0")); Emit("        fatan.x fp0,fp0"); Emit($"        fmul.d  #{Rad},fp0"); return BType.Float;
            case "EXP": Args(c, (BType.Float, "fp0")); Emit("        fetox.x fp0,fp0"); return BType.Float;
            case "LOG": Args(c, (BType.Float, "fp0")); Emit("        flogn.x fp0,fp0"); return BType.Float;
            case "LOG10": Args(c, (BType.Float, "fp0")); Emit("        flog10.x fp0,fp0"); return BType.Float;
            case "LOG2": Args(c, (BType.Float, "fp0")); Emit("        flog2.x fp0,fp0"); return BType.Float;
            case "PI": Emit("        fmove.d #3.141592653589793,fp0"); return BType.Float;
            case "MIN" or "MAX":
            {
                var t = TypeOf(c);
                var keep = Label();
                if (t == BType.Int)
                {
                    Args(c, (t, "d0"), (t, "d1"));
                    Emit("        cmp.l   d1,d0");
                    Emit($"        b{(name == "MIN" ? "le" : "ge")}.s  {keep}");
                    Emit("        move.l  d1,d0");
                }
                else
                {
                    Args(c, (t, "fp0"), (t, "fp1"));
                    Emit("        fcmp.x  fp1,fp0");
                    Emit($"        fb{(name == "MIN" ? "le" : "ge")}   {keep}");
                    Emit("        fmove.x fp1,fp0");
                }
                Emit($"{keep}:");
                return t;
            }
            case "INC" or "DEC":
            {
                var t = TypeOf(c);
                Args(c, (t, t == BType.Int ? "d0" : "fp0"));
                Emit(t == BType.Int ? $"        {(name == "INC" ? "addq" : "subq")}.l  #1,d0" : $"        f{(name == "INC" ? "add" : "sub")}.l  #1,fp0");
                return t;
            }
            case "RND": Args(c, (BType.Float, "fp0")); Emit("        bsr     rt_rnd"); return BType.Float;
            case "LEN": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_len"); return BType.Int;
            case "ASC": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_asc"); return BType.Int;
            case "VAL": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_val"); return BType.Float;
            case "INSTR" or "FIND":
            {
                if (c.Args.Count == 2) c = c with { Args = [.. c.Args, new NumExpr(c.Line, name == "FIND" ? 0 : 1, true)] };
                Args(c, (BType.Str, "a0"), (BType.Str, "a1"), (BType.Int, "d0"));
                if (name == "FIND") Emit("        addq.l  #1,d0");
                Emit("        bsr     rt_instr");
                if (name == "FIND") Emit("        subq.l  #1,d0");
                return BType.Int;
            }
            case "FINDLAST": Args(c, (BType.Str, "a0"), (BType.Str, "a1")); Emit("        bsr     rt_findlast"); return BType.Int;
            case "PEEK" or "DEEK" or "LEEK":
                Args(c, (BType.Int, "d0"));
                Emit("        move.l  d0,a0");
                if (name == "LEEK") Emit("        move.l  (a0),d0");
                else
                {
                    Emit("        moveq   #0,d0");
                    Emit(name == "PEEK" ? "        move.b  (a0),d0" : "        move.w  (a0),d0");
                }
                return BType.Int;
            case "MSGBOX": MsgBox(c.Line, c.Args, name); return BType.Int;
            case "YM":
                // YM(register): what the YM2149's register 0–15 holds
                Args(c, (BType.Int, "d0"));
                Emit("        moveq   #15,d1");
                Emit("        and.l   d0,d1");
                Emit("        lsl.l   #2,d1");
                Emit("        lea     AUD+AUD_YM,a0");
                Emit("        move.l  (a0,d1.l),d0");
                return BType.Int;
            case "MILLIS" or "TICKS" or "TIMER":
                if (c.Args.Count > 0) Error(c.Line, $"{name} takes no values");
                Emit("        bsr     rt_millis");
                return BType.Int;
            case "TRACKPLAYING": Emit("        bsr     rt_track_playing"); return BType.Int;
            case "CONTROL":
                if (_app is null) Error(c.Line, "CONTROL is for an app: APP \"window.form\" first");
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_ctl_get");
                return BType.Int;
            case "FORM$":
                if (_app is null) Error(c.Line, "FORM$ is for an app: APP \"window.form\" first");
                if (c.Args.Count > 0) Error(c.Line, "FORM$ takes no values");
                Emit("        bsr     rt_form_name");
                return BType.Str;
            case "CONTROL$":
                if (_app is null) Error(c.Line, "CONTROL$ is for an app: APP \"window.form\" first");
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_ctl_gets");
                return BType.Str;
            case "KEYCODE":
                // KEYCODE("Left"): the key's code, as PROC Key's K% has it
                if (c.Args.Count != 1 || c.Args[0] is not StrExpr kn)
                    throw new BasicError(c.Line, "KEYCODE takes the key's name in quotation marks, for example KEYCODE(\"Return\")");
                Emit($"        move.l  #{Keys.Code(kn.Value) ?? throw new BasicError(c.Line, $"Unknown key \"{kn.Value}\" (see the key names in docs/manual/44-basic-input-files.md)")},d0");
                return BType.Int;
            case "TRACKHIT" or "TRACKPAD":
                Args(c, (BType.Int, "d0"));
                Emit($"        bsr     rt_track_{(name == "TRACKHIT" ? "hit" : "pad")}");
                return BType.Int;
            case "TRACKSYNC":
                Emit("        bsr     rt_track_sync");
                return BType.Int;
            case "TRACKPOS" or "TRACKROW":
                Emit($"        moveq   #{(name == "TRACKROW" ? 1 : 0)},d1");
                Emit("        bsr     rt_track_where");
                return BType.Int;
            case "LEFT$" or "RIGHT$" or "REPEAT$" or "WORD$":
                Args(c, (BType.Str, "a0"), (BType.Int, "d0"));
                Emit($"        bsr     rt_{(name == "LEFT$" ? "left" : name == "RIGHT$" ? "right" : name == "REPEAT$" ? "repeat" : "word")}");
                return BType.Str;
            case "MID$":
                if (c.Args.Count == 2) c = c with { Args = [.. c.Args, new NumExpr(c.Line, -1, true)] };
                Args(c, (BType.Str, "a0"), (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_mid");
                return BType.Str;
            case "CHR$": Args(c, (BType.Int, "d0")); Emit("        bsr     rt_chr"); return BType.Str;
            case "STR$":
                if (c.Args.Count != 1) Error(c.Line, "STR$ takes 1 value");
                ToStr(c.Args[0]);
                return BType.Str;
            case "HEX$" or "HEX": Args(c, (BType.Int, "d0")); Emit("        bsr     rt_hex"); return BType.Str;
            case "UPPER$": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_upper"); return BType.Str;
            case "LOWER$": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_lower"); return BType.Str;
            case "TRIM$": Args(c, (BType.Str, "a0")); Emit("        bsr     rt_trim"); return BType.Str;
            case "SPACE$": Args(c, (BType.Int, "d0")); Emit("        bsr     rt_space"); return BType.Str;
            case "STRING$":
                if (c.Args.Count == 2 && TypeOf(c.Args[1]) != BType.Str)
                    c = c with { Args = [c.Args[0], new CallExpr(c.Line, "CHR$", [c.Args[1]])] };
                Args(c, (BType.Int, "d0"), (BType.Str, "a0"));
                Emit("        bsr     rt_string");
                return BType.Str;
            case "REPLACE$":
                Args(c, (BType.Str, "a0"), (BType.Str, "a1"), (BType.Str, "a2"));
                Emit("        bsr     rt_replace");
                return BType.Str;
            case "INKEY$":
                Emit("        bsr     rt_inkey");
                return BType.Str;
            case "KEYSTATE":
            {
                if (c.Args.Count != 1) Error(c.Line, "KEYSTATE takes the key's name, for example KEYSTATE(\"Left\")");
                var code = c.Args[0] switch
                {
                    StrExpr s => Keys.Code(s.Value) ?? throw new BasicError(c.Line, $"Unknown key \"{s.Value}\" (see the key names in docs/manual/44-basic-input-files.md)"),
                    NumExpr { IsInt: true } n => (int)n.Value,
                    _ => throw new BasicError(c.Line, "KEYSTATE needs the key's name in quotation marks, or its key code"),
                };
                if (code is < 1 or > 255) Error(c.Line, "Key codes are 1–255");
                Emit($"        btst    #{code & 7},INP+INP_KEYS+{code >> 3}");
                Emit("        sne     d0");
                Emit("        and.l   #1,d0");
                return BType.Int;
            }
            case "JOYSTATE" or "JOYAXIS":
            {
                if (c.Args.Count != 2 || c.Args[1] is not StrExpr part)
                    throw new BasicError(c.Line, $"{name} takes the controller (1–4) and the name in quotation marks, for example {name}(1, \"{(name == "JOYSTATE" ? "A" : "LeftX")}\")");
                var which = (name == "JOYSTATE" ? Keys.Button(part.Value) : Keys.Axis(part.Value))
                    ?? throw new BasicError(c.Line, $"Unknown {(name == "JOYSTATE" ? "button" : "axis")} \"{part.Value}\"");
                Args(new CallExpr(c.Line, name, [c.Args[0]]), (BType.Int, "d0"));
                Emit($"        moveq   #{which},d1");
                Emit($"        bsr     rt_{name.ToLowerInvariant()}");
                return BType.Int;
            }
            case "MOUSEX" or "MOUSEY":
                Emit($"        move.w  INP+INP_MOUSE_{name[5]},d0");
                Emit("        ext.l   d0");
                return BType.Int;
            case "MOUSEKEY":
                Emit("        moveq   #0,d0");
                Emit("        move.w  INP+INP_MOUSE_BTN,d0");
                return BType.Int;
            case "MOUSEWHEEL":
                Emit("        move.w  INP+INP_MOUSE_WHEEL,d0");
                Emit("        ext.l   d0");
                return BType.Int;
            case "TILE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"), (BType.Int, "d2"));
                Emit("        bsr     rt_tl_get");
                return BType.Int;
            case "EOF":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_eof");
                return BType.Int;
            case "LOC":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_loc");
                return BType.Int;
            case "PLAYING":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_mplaying");
                return BType.Int;
            case "ANYPLAYING":
                if (c.Args.Count > 0) Error(c.Line, "ANYPLAYING takes no values");
                Emit("        bsr     rt_manyplaying");
                return BType.Int;
            case "ERR$":
                Emit("        bsr     rt_errstr");
                return BType.Str;
            case "ERL":
                Emit("        move.l  rt_errline,d0");
                return BType.Int;
            case "SCREEN WIDTH" or "SCREEN HEIGHT":
                Emit($"        move.l  {(name == "SCREEN WIDTH" ? "rt_gw" : "rt_gh")},d0");
                return BType.Int;
            case "TEXT WIDTH":
                Args(c, (BType.Str, "a0"));
                Emit("        bsr     rt_textwidth");
                return BType.Int;
            case "POINT" or "HITBOX" or "HIT" or "HITCIRCLE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit($"        bsr     rt_{name.ToLowerInvariant()}");
                return BType.Int;
            case "HITGROUP" or "HITBOXGROUP" or "HITCIRCLEGROUP":
                Args(c, (BType.Int, "d0"), (BType.Str, "a0"));
                Emit($"        moveq   #{(name == "HITGROUP" ? 0 : name == "HITBOXGROUP" ? 1 : 2)},d1");
                Emit("        bsr     rt_hitgroup");
                return BType.Int;
            case "SPRITE#ANIM":
                // 1 while the sprite plays a tag (SPRITE ANIM), 0 when it has played as often as it should or stopped
                Args(c, (BType.Int, "d0"));
                Emit(_anim ? "        bsr     rt_anim_playing" : "        moveq   #0,d0");
                return BType.Int;
            case "SPRITE#X" or "SPRITE#Y" or "SPRITE#WIDTH" or "SPRITE#HEIGHT" or "SPRITE#FRAME" or "SPRITE#VISIBLE":
            {
                Args(c, (BType.Int, "d0"));
                var which = name[7..] switch { "X" => 0, "Y" => 1, "WIDTH" => 2, "HEIGHT" => 3, "FRAME" => 4, _ => 5 };
                Emit($"        moveq   #{which},d1");
                Emit("        bsr     rt_spr_get");
                return which < 2 ? BType.Float : BType.Int;
            }
        }
        throw new BasicError(c.Line, $"{name} is not an array, a FUNCTION or a function Nova 68 Basic knows");
    }

    // ── DATA ─────────────────────────────────────────────────────────

    private void DataTable(StringBuilder sb)
    {
        for (var i = 0; i < _dataStmts.Count; i++)
        {
            sb.AppendLine($"nb_data_{i}:");
            foreach (var v in _dataStmts[i].Values)
            {
                switch (v)
                {
                    case NumExpr { IsInt: true } n:
                        sb.AppendLine("        dc.w    0");
                        sb.AppendLine($"        dc.l    {(int)n.Value}");
                        break;
                    case NumExpr n:
                        sb.AppendLine("        dc.w    1");
                        sb.AppendLine($"        dc.d    {Float(n.Value)}");
                        break;
                    case StrExpr s:
                        sb.AppendLine("        dc.w    2");
                        sb.AppendLine($"        dc.l    {(s.Value.Length == 0 ? "0" : StringConstant(s.Value))}");
                        break;
                }
            }
        }
        sb.AppendLine("nb_data_end:");
        sb.AppendLine("        dc.w    -1");
    }

    // ── Pictures ─────────────────────────────────────────────────────

    /// <summary>SPRITE LOAD / IMAGE LOAD no, "file" [, width, height, count]: the picture is read now, by the compiler.</summary>
    private int Picture(CommandStmt c)
    {
        if (c.Args.Count < 2 || c.Args[1] is not StrExpr file)
            throw new BasicError(c.Line, $"{c.Name} needs the file name in quotation marks (the picture is read when the program is compiled)");
        int Number(int i) => c.Args.Count > i ? c.Args[i] is NumExpr { IsInt: true } n ? (int)n.Value
            : throw new BasicError(c.Line, $"{c.Name}: width, height and count must be plain numbers") : 0;
        var path = OnDrive(file.Value);
        var index = _images.Add(path, Number(2), Number(3), Number(4), c.Line);
        var e = _images.Entries[index];
        if (c.Name == "SPRITE LOAD" && (e.W > 64 || e.H > 64))
            throw new BasicError(c.Line, $"Nova 68's sprites are at most 64 × 64 pixels, and {Path.GetFileName(path)} is {e.W} × {e.H}: cut it into a sheet, or zoom a smaller one with SPRITE ZOOM");
        return index;
    }

    /// <summary>A file's path: beside the program, or from the drive's top if it begins with / (the drive: the folder
    /// above the program's that holds system/novaos.n68), as "/system/symbols/Shapes/heart.cvg".</summary>
    private string OnDrive(string file)
    {
        if (file.StartsWith('/'))
            for (var d = new DirectoryInfo(_dir); d is not null; d = d.Parent)
                if (File.Exists(Path.Combine(d.FullName, "system", "novaos.n68"))
                    && Path.GetFullPath(Path.Combine(d.FullName, file.TrimStart('/'))) is var onDrive && File.Exists(onDrive))
                    return onDrive;
        return Path.GetFullPath(Path.Combine(_dir, file));          // (beside the program, or a whole path on the host)
    }

    /// <summary>FONT LOAD no, "name.n68f": the font is read now, by the compiler (an .n68f, or 2048 bytes of 8 × 8).</summary>
    private int Font(CommandStmt c)
    {
        if (c.Args.Count != 2 || c.Args[1] is not StrExpr file)
            throw new BasicError(c.Line, "FONT LOAD needs a number and the font's file name in quotation marks, for example FONT LOAD 1, \"big.n68f\" (Graphics → Font Editor makes them)");
        if (c.Args[0] is NumExpr { IsInt: true } n && n.Value is < 1 or > 15)
            throw new BasicError(c.Line, "FONT LOAD's number is 1 to 15 (FONT 0 is the ROM's 8 × 8)");
        var path = Path.GetFullPath(Path.Combine(_dir, file.Value));
        try
        {
            _fonts.Add(Nova68.Core.BitmapFont.Read(File.ReadAllBytes(path)).Write());
        }
        catch (Exception e) when (e is FileNotFoundException or DirectoryNotFoundException)
        {
            throw new BasicError(c.Line, $"FONT LOAD: there is no {file.Value} beside the program");
        }
        catch (InvalidDataException e)
        {
            throw new BasicError(c.Line, $"FONT LOAD: {file.Value}: {e.Message}");
        }
        return _fonts.Count - 1;
    }

    /// <summary>OBJECT LOAD no, "name.n68m": an object from Solid, read now, by the compiler.</summary>
    private int Object3D(CommandStmt c)
    {
        if (_app is not null) throw new BasicError(c.Line, "OBJECT needs a screen of its own: not in an app");
        if (c.Args.Count != 2 || c.Args[1] is not StrExpr file)
            throw new BasicError(c.Line, "OBJECT LOAD needs a number and the object's file name in quotation marks, for example OBJECT LOAD 1, \"ship.n68m\" (NovaOS's Solid makes them)");
        if (c.Args[0] is NumExpr { IsInt: true } n && n.Value is < 0 or > 63)
            throw new BasicError(c.Line, "OBJECT LOAD's number is 0 to 63");
        byte[] bytes;
        try
        {
            bytes = File.ReadAllBytes(Path.GetFullPath(Path.Combine(_dir, file.Value)));
        }
        catch (Exception e) when (e is FileNotFoundException or DirectoryNotFoundException)
        {
            throw new BasicError(c.Line, $"OBJECT LOAD: there is no {file.Value} beside the program");
        }
        if (bytes.Length < 32 || !bytes.AsSpan(0, 4).SequenceEqual("N68M"u8))
            throw new BasicError(c.Line, $"OBJECT LOAD: {file.Value} is not an object of Nova's own, .n68m (open it in Solid and save it)");
        _objects.Add(bytes);
        return _objects.Count - 1;
    }

    // ── The synth: PLAY MUSIC and the commands that shape the sound ─────

    private static readonly Dictionary<string, int> Waves = new(StringComparer.OrdinalIgnoreCase)
    {
        ["SQUARE"] = 0, ["TRIANGLE"] = 1, ["SAWTOOTH"] = 2, ["SAW"] = 2, ["NOISE"] = 3, ["PULSE"] = 4, ["SINE"] = 6,
    };
    private static readonly Dictionary<string, int> Filters = new(StringComparer.OrdinalIgnoreCase)
    {
        ["OFF"] = 0, ["LOW"] = 1, ["HIGH"] = 2, ["BAND"] = 3,
    };
    private static readonly Dictionary<string, int> LfoTargets = new(StringComparer.OrdinalIgnoreCase)
    {
        ["OFF"] = 0, ["PITCH"] = 1, ["VOLUME"] = 2, ["CUTOFF"] = 3, ["RESONANCE"] = 4, ["PULSE"] = 5, ["PULSEWIDTH"] = 5,
        ["OSC2"] = 6, ["OSC2PITCH"] = 6, ["OSC2MIX"] = 7, ["PAN"] = 8,
    };
    private static readonly Dictionary<string, int> LfoShapes = new(StringComparer.OrdinalIgnoreCase)
    {
        ["SINE"] = 0, ["TRIANGLE"] = 1, ["SQUARE"] = 2, ["SAWUP"] = 3, ["SAW"] = 3, ["SAWDOWN"] = 4, ["RANDOM"] = 5,
    };
    private int _arpCount;

    /// <summary>A word in quotation marks that must be one of <paramref name="names"/>.</summary>
    private int Named(CommandStmt c, int arg, Dictionary<string, int> names, string what)
    {
        if (c.Args.Count <= arg || c.Args[arg] is not StrExpr s || !names.TryGetValue(s.Value.Trim(), out var v))
            throw new BasicError(c.Line, $"{c.Name} needs {what} in quotation marks: {string.Join(", ", names.Keys.Select(k => '"' + k + '"'))}");
        return v;
    }

    private void Synth(CommandStmt c)
    {
        var line = c.Line;
        void Min(int n)
        {
            if (c.Args.Count < n) throw new BasicError(line, $"{c.Name} needs at least {n} values");
        }
        switch (c.Name)
        {
            case "PLAY BPM":
                Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_mbpm");
                break;
            case "PLAY WAVE":
            {
                Min(2);
                var drums = c.Args[1] is StrExpr { Value: var w } && w.Trim().Equals("DRUMS", StringComparison.OrdinalIgnoreCase);
                var wave = drums ? -1 : Named(c, 1, Waves, "the wave (or \"Drums\")");
                if (drums) _sounds.AddDrums();
                ToInt(c.Args[0]);
                Emit($"        moveq   #{wave},d1");
                Emit("        bsr     rt_mwave");
                break;
            }
            case "PLAY MUSIC" or "PLAY LOOP":
                Args(c, (BType.Int, "d0"), (BType.Str, "a0"));
                Emit($"        moveq   #{(c.Name == "PLAY LOOP" ? 1 : 0)},d1");
                Emit("        bsr     rt_mplay");
                break;
            case "PLAY STOP":
                if (c.Args.Count == 0) Emit("        moveq   #-1,d0");
                else Args(c, (BType.Int, "d0"));
                Emit("        bsr     rt_mstop");
                break;
            case "PLAY VOLUME":
                VoiceRegs(c, 1, [], ("AUD_VOLUME", 100));
                break;
            case "PLAY ADSR":
                Min(5);
                VoiceRegs(c, 1, [], ("AUD_ATTACK", 1), ("AUD_DECAY", 1), ("AUD_SUSTAIN", 1), ("AUD_RELEASE", 1));
                break;
            case "PLAY PULSE":
                VoiceRegs(c, 1, [], ("AUD_PULSEWIDTH", 1), ("AUD_PWM_DEPTH", 1), ("AUD_PWM_RATE", 1));
                break;
            case "PLAY FILTER":
                Min(2);
                VoiceRegs(c, 2, [("AUD_FILTER", Named(c, 1, Filters, "the filter"))], ("AUD_CUTOFF", 1), ("AUD_RESONANCE", 1));
                break;
            case "PLAY FILTERENV":
                VoiceRegs(c, 1, [], ("AUD_FENV_DEPTH", 1), ("AUD_FENV_ATTACK", 1), ("AUD_FENV_DECAY", 1));
                break;
            case "PLAY VIBRATO":
                VoiceRegs(c, 1, [], ("AUD_VIB_DEPTH", 1), ("AUD_VIB_RATE", 1));
                break;
            case "PLAY PAN":
                VoiceRegs(c, 1, [], ("AUD_PAN", 1));
                break;
            case "PLAY ECHO":
                VoiceRegs(c, 1, [], ("AUD_ECHO_MIX", 1), ("AUD_ECHO_TIME", 1), ("AUD_ECHO_FB", 1));
                break;
            case "PLAY OSC2":
            {
                Min(2);
                if (c.Args[1] is StrExpr { Value: var o } && o.Trim().Equals("OFF", StringComparison.OrdinalIgnoreCase))
                {
                    VoiceRegs(c with { Args = [c.Args[0]] }, 1, [("AUD_OSC2", 0)]);
                    break;
                }
                var wave = Named(c, 1, Waves, "the wave (or \"OFF\")");
                // semitones and cents: the register is in cents
                var semis = c.Args.Count > 2 ? c.Args[2] : new NumExpr(line, 0, true);
                var cents = c.Args.Count > 3 ? c.Args[3] : new NumExpr(line, 0, true);
                var pitch = new BinaryExpr(line, "+", new BinaryExpr(line, "*", semis, new NumExpr(line, 100, true)), cents);
                List<Expr> args = [c.Args[0], pitch, .. c.Args.Skip(4)];
                VoiceRegs(c with { Args = args }, 1, [("AUD_OSC2", wave + 1)], ("AUD_OSC2_PITCH", 1), ("AUD_OSC2_MIX", 1));
                break;
            }
            case "PLAY LFO":
            {
                Min(3);
                if (c.Args[1] is not NumExpr { IsInt: true, Value: 1 or 2 } n)
                    throw new BasicError(line, "PLAY LFO needs the LFO's number, 1 or 2: PLAY LFO channel, 1, \"CUTOFF\", \"SINE\", depth, rate");
                var reg = n.Value == 1 ? "AUD_LFO1" : "AUD_LFO2";
                var target = Named(c, 2, LfoTargets, "what the LFO moves");
                if (target == 0)
                {
                    VoiceRegs(c with { Args = [c.Args[0]] }, 1, [(reg, 0)]);
                    break;
                }
                var shape = Named(c, 3, LfoShapes, "the LFO's shape");
                VoiceRegs(c with { Args = [c.Args[0], .. c.Args.Skip(4)] }, 1,
                    [(reg, shape | target << 8 | 0x10000)], (reg + "_DEPTH", 1), (reg + "_RATE", 1));
                break;
            }
            case "PLAY GATE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_mgate");
                break;
            case "PLAY GLIDE":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit("        bsr     rt_mglide");
                break;
            case "PLAY BEND":
                Args(c, (BType.Int, "d0"), (BType.Float, "fp0"));
                Emit("        fmul.l  #65536,fp0");
                Emit("        fmove.l fp0,d1");
                Emit("        bsr     rt_mbend");
                break;
            case "PLAY RING" or "PLAY SYNC":
                Args(c, (BType.Int, "d0"), (BType.Int, "d1"));
                Emit($"        moveq   #{(c.Name == "PLAY RING" ? 0 : 8)},d2");
                Emit("        bsr     rt_mmod");
                break;
            case "PLAY ARP":
            {
                Min(2);
                if (c.Args[1] is not StrExpr steps)
                    throw new BasicError(line, "PLAY ARP needs the steps in quotation marks, like PLAY ARP 1, \"0 4 7\", 50");
                var values = new List<int>();
                foreach (var part in steps.Value.Split(' ', StringSplitOptions.RemoveEmptyEntries))
                    values.Add(int.TryParse(part, System.Globalization.NumberStyles.AllowLeadingSign, System.Globalization.CultureInfo.InvariantCulture, out var v) && v is >= -48 and <= 48
                        ? v : throw new BasicError(line, $"PLAY ARP: {part} is not a step (semitones, −48 to 48)"));
                if (values.Count > 8) throw new BasicError(line, "PLAY ARP takes at most 8 steps");
                var label = $"nb_arp_{_arpCount++}";
                _data.AppendLine($"{label}:  dc.b    {string.Join(",", new[] { values.Count }.Concat(values))}");
                _data.AppendLine("        even");
                var rate = c.Args.Count > 2 ? c.Args[2] : new NumExpr(line, 50, true);
                Args(new CallExpr(line, c.Name, [c.Args[0], rate]), (BType.Int, "d0"), (BType.Float, "fp0"));
                Emit("        fmul.l  #65536,fp0");
                Emit("        fmove.l fp0,d1");
                Emit($"        lea     {label},a0");
                Emit("        bsr     rt_marp");
                break;
            }
            default:
                Error(line, $"{c.Name} is not in Nova 68 Basic");
                break;
        }
    }

    /// <summary>
    /// Sets registers of a channel's voice: the arguments from <paramref name="first"/> on (the
    /// last ones may be left out) as 16.16 fixed point times their scale, and fixed whole values.
    /// </summary>
    private void VoiceRegs(CommandStmt c, int first, (string Reg, int Value)[] fixedValues, params (string Reg, double Scale)[] regs)
    {
        if (c.Args.Count == 0) throw new BasicError(c.Line, $"{c.Name} needs the channel first");
        var values = c.Args.Count - first;
        if (values > regs.Length) Error(c.Line, $"{c.Name} takes at most {regs.Length + first} values");
        values = Math.Clamp(values, 0, regs.Length);
        for (var i = 0; i < values; i++)
        {
            EvalAs(c.Args[first + i], BType.Float);
            Emit($"        fmul.d  #{(regs[i].Scale * 65536).ToString(System.Globalization.CultureInfo.InvariantCulture)},fp0");
            Emit("        fmove.l fp0,-(sp)");
        }
        ToInt(c.Args[0]);
        Emit("        bsr     rt_mvoice");
        for (var i = values - 1; i >= 0; i--)
            Emit($"        move.l  (sp)+,{regs[i].Reg}(a1)");
        foreach (var (reg, value) in fixedValues)
            Emit($"        move.l  #{value},{reg}(a1)");
    }

    /// <summary>TRACK SFX instrument, note [, ms [, channel]]: recorded now from the sound bank.</summary>
    private int TrackSfx(CommandStmt c)
    {
        if (_sfxBank is null) throw new BasicError(c.Line, "TRACK SFX needs a sound bank first: TRACK SFX LOAD \"sfx.amostrk\"");
        if (c.Args.Count is < 2 or > 4)
            throw new BasicError(c.Line, "TRACK SFX takes the instrument and the note, and the length in ms if you like: TRACK SFX \"Jump\", \"C-4\"");
        var instrument = c.Args[0] switch
        {
            StrExpr s => s.Value,
            NumExpr { IsInt: true } n => ((int)n.Value).ToString(System.Globalization.CultureInfo.InvariantCulture),
            _ => throw new BasicError(c.Line, "TRACK SFX: the instrument must be written out, as a name in quotation marks or a number (the sound is made when the program is compiled)"),
        };
        var note = c.Args[1] switch
        {
            StrExpr s => SfxRenderer.ParseNote(s.Value, c.Line),
            NumExpr { IsInt: true } n => (int)n.Value,
            _ => throw new BasicError(c.Line, "TRACK SFX: the note must be written out, like \"C-4\" or 60"),
        };
        int? ms = c.Args.Count > 2 ? c.Args[2] is NumExpr { IsInt: true } m ? (int)m.Value
            : throw new BasicError(c.Line, "TRACK SFX: the length must be a number of ms written out") : null;
        var key = $"sfx:{_sfxBank}|{instrument}|{note}|{ms}";
        return _sounds.AddRecorded(key, () => SfxRenderer.Render(_sfxBank, instrument, note, ms, Options, c.Line), SfxRenderer.Rate);
    }

    /// <summary>A Tiled map (its layer by name, or the first), read now by the compiler; its errors as BasicErrors.</summary>
    private (Nova68.Core.TiledMap Map, Nova68.Core.TiledMap.Layer Layer, Nova68.Core.TiledMap.LayerCells Cells) Tiled(CommandStmt c, string file, string what)
    {
        string? name = null;
        if (c.Args.Count == 2)
            name = c.Args[1] is StrExpr n ? n.Value : throw new BasicError(c.Line, $"{what} needs the layer's name in quotation marks, for example {what} \"{file}\", \"Ground\"");
        try
        {
            var map = Nova68.Core.TiledMap.Read(Path.GetFullPath(Path.Combine(_dir, file)));
            if (map.Layers.Count == 0) throw new BasicError(c.Line, $"{file} has no tile layer");
            var layer = map.Find(name) ?? throw new BasicError(c.Line,
                $"{file} has no layer \"{name}\" (its tile layers are {string.Join(", ", map.Layers.Select(l => l.Name))})");
            return (map, layer, map.Cells(layer));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException or System.Xml.XmlException
            or InvalidDataException or FormatException or OverflowException or InvalidOperationException)
        {
            throw new BasicError(c.Line, $"Cannot read the map {file}: {e.Message}");
        }
    }

    /// <summary>MAP OBJECTS "level.tmx", "name", …: the places of the objects with that name or type, or in a layer of that name.</summary>
    private int Things(CommandStmt c)
    {
        if (c.Args.Count < 2 || c.Args[0] is not StrExpr file || c.Args[1] is not StrExpr name)
            throw new BasicError(c.Line, "MAP OBJECTS with a Tiled map needs its file and a name in quotation marks: MAP OBJECTS \"level.tmx\", \"coin\", X(), Y() [, count]");
        Nova68.Core.TiledMap map;
        try
        {
            map = Nova68.Core.TiledMap.Read(Path.GetFullPath(Path.Combine(_dir, file.Value)));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException or System.Xml.XmlException
            or InvalidDataException or FormatException or OverflowException or InvalidOperationException)
        {
            throw new BasicError(c.Line, $"Cannot read the map {file.Value}: {e.Message}");
        }
        var found = map.ThingsCalled(name.Value);
        if (found.Count == 0)
        {
            static string List(IEnumerable<string> names) => string.Join(", ", names.Where(n => n.Length > 0).Distinct(StringComparer.OrdinalIgnoreCase).Take(12));
            var known = map.Things.Count == 0 ? "it has no objects" :
                $"its objects' names: {List(map.Things.Select(t => t.Name))}; types: {List(map.Things.Select(t => t.Type))}; layers: {List(map.Things.Select(t => t.Layer))}";
            throw new BasicError(c.Line, $"{file.Value} has no object called \"{name.Value}\" ({known})");
        }
        _things.Add([.. found.Select(t => ((int)Math.Round(t.X), (int)Math.Round(t.Y)))]);
        return _things.Count - 1;
    }

    /// <summary>TILE LOAD "level.tmx" [, "layer"]: the tileset that layer of the Tiled map uses (the first, if it has no tiles).</summary>
    private int TiledTiles(CommandStmt c, string file)
    {
        var (map, layer, cells) = Tiled(c, file, "TILE LOAD");
        var set = cells.Tileset ?? map.Tilesets.FirstOrDefault() ?? throw new BasicError(c.Line, $"{file} has no tileset");
        if (set.Image is null)
            throw new BasicError(c.Line, $"The tileset {set.Name} in {file} is a collection of pictures: Nova 68 needs its tiles in one picture");
        if (set.TileWidth != set.TileHeight)
            throw new BasicError(c.Line, $"The tiles of {set.Name} are {set.TileWidth} × {set.TileHeight}: Nova 68's tiles are square");
        if (!File.Exists(set.Image))
            throw new BasicError(c.Line, $"Cannot find {Path.GetFileName(set.Image)}, the picture of the tileset {set.Name} in {file}");
        var cut = set.Margin == 0 && set.Spacing == 0 && set.Transparent is null && set.Columns <= 0 ? null
            : new ImageSet.Cut(set.Margin, set.Spacing, set.Columns, set.TileCount, set.Transparent);
        return _images.AddTileset(set.Image, set.TileWidth, c.Line, cut);
    }

    /// <summary>MAP LOAD "file.amosmap", or a Tiled map's layer (MAP LOAD "level.tmx" [, "layer"]), read now by the compiler.</summary>
    private int Map(CommandStmt c)
    {
        if (c.Args.Count is 1 or 2 && c.Args[0] is StrExpr tiled && Nova68.Core.TiledMap.IsTiled(tiled.Value))
        {
            var (map, _, cells) = Tiled(c, tiled.Value, "MAP LOAD");
            _maps.Add((map.Width, map.Height, cells.Cells));
            if (cells.Flipped > 0) _flips = true;
            return _maps.Count - 1;
        }
        if (c.Args.Count != 1 || c.Args[0] is not StrExpr file)
            throw new BasicError(c.Line, "MAP LOAD needs the file name in quotation marks (the map is read when the program is compiled)");
        var path = Path.GetFullPath(Path.Combine(_dir, file.Value));
        try
        {
            using var doc = System.Text.Json.JsonDocument.Parse(File.ReadAllBytes(path));
            var root = doc.RootElement;
            var w = root.GetProperty("Width").GetInt32();
            var h = root.GetProperty("Height").GetInt32();
            var cells = root.GetProperty("Data").EnumerateArray().Select(e => e.GetInt32()).ToArray();
            if (w <= 0 || h <= 0 || cells.Length < w * h) throw new InvalidDataException("the map's size and its cells do not agree");
            _maps.Add((w, h, cells));
            return _maps.Count - 1;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.Text.Json.JsonException
            or InvalidDataException or KeyNotFoundException or InvalidOperationException)
        {
            throw new BasicError(c.Line, $"Cannot read the map {file.Value}: {e.Message}");
        }
    }

    private void Pictures(StringBuilder sb)
    {
        // The drums of PLAY WAVE "Drums" for the synth's player (zeros when there are none)
        sb.AppendLine("        even");
        sb.AppendLine("nb_drums:");
        sb.AppendLine("        dc.l    " + (_sounds.Drums is { } drums ? string.Join(",", drums.Select(d => $"nb_sound_{d}")) : "0,0,0,0,0,0"));
        foreach (var s in _sounds.Entries)
        {
            var file = Path.Combine(_dir, $"__nova68_sound_{s.Index}.bin");
            Files[file] = SoundSet.BigEndian(s.Samples);
            sb.AppendLine("        even");
            sb.AppendLine($"nb_sound_{s.Index}:");
            sb.AppendLine($"        dc.l    {s.Samples.Length},{s.Rate}");
            sb.AppendLine($"        incbin  \"__nova68_sound_{s.Index}.bin\"");
        }
        for (var i = 0; i < _maps.Count; i++)
        {
            var (w, h, cells) = _maps[i];
            sb.AppendLine("        even");
            sb.AppendLine($"nb_map_{i}:");
            sb.AppendLine($"        dc.l    {w},{h}");
            foreach (var chunk in cells.Take(w * h).Chunk(20))
                sb.AppendLine("        dc.w    " + string.Join(",", chunk));
        }
        for (var i = 0; i < _things.Count; i++)
        {
            // MAP OBJECTS' objects of a Tiled map: how many, then x and y of each
            sb.AppendLine("        even");
            sb.AppendLine($"nb_things_{i}:");
            sb.AppendLine($"        dc.l    {_things[i].Length}");
            foreach (var chunk in _things[i].Chunk(8))
                sb.AppendLine("        dc.l    " + string.Join(",", chunk.Select(t => $"{t.X},{t.Y}")));
        }
        for (var i = 0; i < _fonts.Count; i++)
        {
            Files[Path.Combine(_dir, $"__nova68_font_{i}.bin")] = _fonts[i];
            sb.AppendLine("        even");
            sb.AppendLine($"nb_font_{i}:");
            sb.AppendLine($"        incbin  \"__nova68_font_{i}.bin\"");
        }
        for (var i = 0; i < _objects.Count; i++)
        {
            Files[Path.Combine(_dir, $"__nova68_object_{i}.bin")] = _objects[i];
            sb.AppendLine("        even");
            sb.AppendLine($"nb_object_{i}:");
            sb.AppendLine($"        incbin  \"__nova68_object_{i}.bin\"");
        }
        if (_images.Entries.Count == 0)
        {
            if (_anim) sb.AppendLine("        even\nnb_anims:\n        dc.l    0");     // (SPRITE ANIM with no pictures: none to play)
            return;
        }
        sb.AppendLine("        even");
        sb.AppendLine("nb_palette:");
        sb.AppendLine($"        dc.l    {_images.Palette.Length}");
        foreach (var chunk in _images.Palette.Chunk(8))
            sb.AppendLine("        dc.l    " + string.Join(",", chunk.Select(c => "$" + c.ToString("X8"))));
        for (var i = 0; i < _images.Entries.Count; i++)
        {
            var e = _images.Entries[i];
            var file = Path.Combine(_dir, $"__nova68_picture_{i}.bin");
            Files[file] = e.Data;
            sb.AppendLine("        even");
            sb.AppendLine($"nb_image_{i}:");
            // A tileset: cell size, the chip's tile size, k, count. A picture: width, height, count.
            sb.AppendLine(e.Hardware > 0 ? $"        dc.w    {e.W},{e.Hardware},{e.K},{e.Count}" : $"        dc.w    {e.W},{e.H},{e.Count},0");
            sb.AppendLine($"        incbin  \"__nova68_picture_{i}.bin\"");
        }
        if (!_anim) return;
        // SPRITE ANIM's tags: [picture.l][name.l][steps.l] each, 0 at the end; the steps [count.w][times.w], then [picture.w][frames.w]
        sb.AppendLine("        even");
        sb.AppendLine("nb_anims:");
        for (var i = 0; i < _images.Entries.Count; i++)
            for (var k = 0; k < _images.Entries[i].Anims.Count; k++)
                sb.AppendLine($"        dc.l    nb_image_{i},nb_anim_{i}_{k}_name,nb_anim_{i}_{k}");
        sb.AppendLine("        dc.l    0");
        for (var i = 0; i < _images.Entries.Count; i++)
            for (var k = 0; k < _images.Entries[i].Anims.Count; k++)
            {
                var a = _images.Entries[i].Anims[k];
                sb.AppendLine($"nb_anim_{i}_{k}:");
                sb.AppendLine($"        dc.w    {a.Steps.Length},{Math.Min(a.Times, 65535)}");
                foreach (var chunk in a.Steps.Chunk(8))
                    sb.AppendLine("        dc.w    " + string.Join(",", chunk.Select(s => $"{s.Picture},{Math.Min(s.Frames, 65535)}")));
                sb.AppendLine($"nb_anim_{i}_{k}_name:");
                sb.AppendLine("        dc.b    " + string.Join(",", System.Text.Encoding.UTF8.GetBytes(a.Name).Select(b => b.ToString()).Append("0")));
                sb.AppendLine("        even");
            }
    }
}
