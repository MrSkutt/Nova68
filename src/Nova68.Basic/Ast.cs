namespace Nova68.Basic;

public enum BType { Int, Float, Str }

// ── Expressions ──────────────────────────────────────────────────────

public abstract record Expr(int Line);
public sealed record NumExpr(int Line, double Value, bool IsInt) : Expr(Line);
public sealed record StrExpr(int Line, string Value) : Expr(Line);
public sealed record VarExpr(int Line, string Name) : Expr(Line);
/// <summary>NAME(args): an array element, a FUNCTION or a built-in function; decided by the code generator.</summary>
public sealed record CallExpr(int Line, string Name, List<Expr> Args) : Expr(Line);
public sealed record UnaryExpr(int Line, string Op, Expr Operand) : Expr(Line);
public sealed record BinaryExpr(int Line, string Op, Expr Left, Expr Right) : Expr(Line);

// ── Statements ───────────────────────────────────────────────────────

public abstract record Stmt(int Line);
public sealed record AssignStmt(int Line, Expr Target, Expr Value) : Stmt(Line);
public sealed record PrintItem(Expr? Value, string? Separator);
public sealed record PrintStmt(int Line, Expr? Row, Expr? Col, List<PrintItem> Items, Expr? Channel = null, bool Printer = false) : Stmt(Line);
public sealed record IfStmt(int Line, List<(Expr Cond, List<Stmt> Body)> Branches, List<Stmt>? Else) : Stmt(Line);
public sealed record ForStmt(int Line, Expr Var, Expr From, Expr To, Expr? Step, List<Stmt> Body) : Stmt(Line);
public sealed record WhileStmt(int Line, Expr Cond, List<Stmt> Body) : Stmt(Line);
public sealed record RepeatStmt(int Line, List<Stmt> Body, Expr Cond) : Stmt(Line);
/// <summary>DO [WHILE|UNTIL c] … LOOP [WHILE|UNTIL c]. Until conditions are stored negated by the parser.</summary>
public sealed record DoStmt(int Line, Expr? PreWhile, List<Stmt> Body, Expr? PostWhile) : Stmt(Line);
public sealed record ExitStmt(int Line, string Kind) : Stmt(Line);
public sealed record GotoStmt(int Line, string Label, bool Gosub) : Stmt(Line);
public sealed record OnGotoStmt(int Line, Expr Value, List<string> Labels, bool Gosub) : Stmt(Line);
public sealed record ReturnStmt(int Line, Expr? Value) : Stmt(Line);
public sealed record LabelStmt(int Line, string Name) : Stmt(Line);
public sealed record CallStmt(int Line, string Name, List<Expr> Args) : Stmt(Line);
public sealed record ProcDef(int Line, string Name, List<string> Params, List<Stmt> Body, bool IsFunction) : Stmt(Line);
public sealed record LocalStmt(int Line, List<string> Names) : Stmt(Line);
public sealed record DimStmt(int Line, string Name, List<Expr> Sizes, List<Expr>? Init) : Stmt(Line);
public sealed record SelectCase(List<(Expr Low, Expr? High, string? IsOp)> Items, List<Stmt> Body);
public sealed record SelectStmt(int Line, Expr Value, List<SelectCase> Cases, List<Stmt>? Else) : Stmt(Line);
public sealed record IncStmt(int Line, Expr Target, int Delta) : Stmt(Line);
public sealed record SwapStmt(int Line, Expr A, Expr B) : Stmt(Line);
public sealed record DataStmt(int Line, List<Expr> Values) : Stmt(Line);
public sealed record ReadStmt(int Line, List<Expr> Targets) : Stmt(Line);
public sealed record RestoreStmt(int Line, string? Label) : Stmt(Line);
public sealed record InputStmt(int Line, Expr? Prompt, List<Expr> Targets, Expr? Channel = null) : Stmt(Line);

/// <summary>ON ERROR: Mode 0 stops at errors, 1 goes on with the next statement, 2 goes to Label.</summary>
public sealed record OnErrorStmt(int Line, int Mode, string? Label) : Stmt(Line);

/// <summary>RESUME (the statement again), RESUME NEXT, or RESUME label.</summary>
public sealed record ResumeStmt(int Line, bool Next, string? Label) : Stmt(Line);
public sealed record EndStmt(int Line) : Stmt(Line);
/// <summary>A built-in command such as CLS, LOCATE, WAIT VBL or TRACK PLAY, with its arguments.</summary>
public sealed record CommandStmt(int Line, string Name, List<Expr> Args) : Stmt(Line);
public sealed record AsmStmt(int Line, List<string> Lines) : Stmt(Line);
