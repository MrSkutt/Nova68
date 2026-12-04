using Nova68.Assembler;
using Nova68.Basic;
using Nova68.Core;

namespace Nova68.Tests;

[Collection(nameof(CpuCollection))]
public class BasicTests
{
    private static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (!File.Exists(Path.Combine(dir, "Nova68.slnx"))) dir = Path.GetDirectoryName(dir)!;
        return dir;
    }

    /// <summary>Compiles and runs a program, and returns the text screen's lines without trailing spaces.</summary>
    private static string[] Run(string source, int frames = 30, string? typed = null)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-basic").FullName;
        try
        {
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, source);
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root, "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors) + "\n" + r.Asm);
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < frames; i++)
            {
                if (i == 10 && typed is not null)
                {
                    m.Input.Text(typed);
                    m.Input.Char(10);
                }
                m.RunFrame();
            }
            return TextScreen.Read(m).Select(l => l.TrimEnd()).ToArray();
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    private static string Screen(string source, int frames = 30, string? typed = null) =>
        string.Join("\n", Run(source, frames, typed)).TrimEnd();

    private static IReadOnlyList<Diagnostic> Errors(string source) =>
        BasicCompiler.CompileText(source, Path.Combine(Root, "x.bas"), Options()).Errors;

    private static AssemblerOptions Options()
    {
        var o = new AssemblerOptions();
        o.IncludePaths.Add(Path.Combine(Root, "sdk"));
        return o;
    }

    [Fact]
    public void Prints_numbers_and_texts()
    {
        Assert.Equal("""
            HELLO
            42
            3.5
            -7
            0.1
            1234567
            1.5E+20
            A5 B
            12345678912.3
            0.333333333333333
            """.Replace("\r", ""), Screen("""
            PRINT "HELLO"
            PRINT 42
            PRINT 7 / 2
            PRINT -7
            PRINT 0.1
            PRINT 1234567
            PRINT 1.5E20
            PRINT "A" & 5; " B"
            PRINT 123456789123 / 10
            PRINT 1 / 3
            """));
    }

    [Fact]
    public void Variables_and_operators()
    {
        Assert.Equal("""
            3.5 3 10 2 14 1024
            1 0 1 1 0
            -4 7 2 1
            """.Replace("\r", ""), Screen("""
            A = 7 / 2 : B% = 7 / 2 : C = 2 + 2 * 4 : D = 17 MOD 5 : E% = (3 + 4) * 2
            PRINT A; " "; B%; " "; C; " "; D; " "; E%; " "; 2 ^ 10
            PRINT 10 > 3; " "; 10 < 3; " "; "abc" < "abd"; " "; NOT 0; " "; 1 > 0 AND 2 < 0
            PRINT -2 ^ 2; " "; 15 DIV 2; " "; 2 ^ 3 ^ 0; " "; 1 OR 0
            """));
    }

    [Fact]
    public void Loops_and_decisions()
    {
        Assert.Equal("""
            10 5 0
            1 2 3
            0 1 2
            HIGH
            9
            """.Replace("\r", ""), Screen("""
            FOR I = 10 TO 0 STEP -5
              PRINT I;" ";
            NEXT I
            PRINT
            N% = 0
            WHILE N% < 3
              N% = N% + 1 : PRINT N%;
              IF N% < 3 THEN PRINT " ";
            WEND
            PRINT
            N% = 0
            REPEAT
              PRINT N%;
              N% = N% + 1
              IF N% < 3 THEN PRINT " ";
            UNTIL N% = 3
            PRINT
            X = 50
            IF X > 100 THEN
              PRINT "HUGE"
            ELSE IF X > 10 THEN
              PRINT "HIGH"
            ELSE
              PRINT "LOW"
            END IF
            T = 0
            DO
              T = T + 1
              IF T = 9 THEN EXIT DO
            LOOP
            PRINT T
            """));
    }

    [Fact]
    public void Strings_and_their_functions()
    {
        Assert.Equal("""
            PINE CONE INE 8
            4 3 7 0
            HELLO hello
            [   ] ***** ==
            hat FF 65 A
            two|trim|3.5
            ÅÄÖ åäö 3
            """.Replace("\r", ""), Screen("""
            S$ = "PINECONE"
            PRINT LEFT$(S$, 4); " "; RIGHT$(S$, 4); " "; MID$(S$, 2, 3); " "; LEN(S$)
            PRINT INSTR(S$, "E"); " "; FIND(S$, "E"); " "; FINDLAST(S$, "E"); " "; INSTR(S$, "X")
            PRINT UPPER$("hello"); " "; LOWER$("HELLO")
            PRINT "[" & SPACE$(3) & "]"; " "; STRING$(5, "*"); " "; REPEAT$("=", 2)
            PRINT REPLACE$("cat", "c", "h"); " "; HEX(255); " "; ASC("A"); " "; CHR$(65)
            PRINT WORD$("one two three", 2); "|"; TRIM$("  trim  "); "|"; VAL("3.5")
            PRINT UPPER$("åäö"); " "; LOWER$("ÅÄÖ"); " "; LEN("åäö")
            """));
    }

    [Fact]
    public void Arrays_data_and_select()
    {
        Assert.Equal("""
            30 20 10
            6
            red green blue
            two
            many
            """.Replace("\r", ""), Screen("""
            DIM T(2) = [10, 20, 30]
            SWAP T(0), T(2)
            PRINT T(0); " "; T(1); " "; T(2)
            DIM G%(2, 3)
            G%(1, 2) = 6
            PRINT G%(1, 2)
            RESTORE Colours
            READ A$, B$, C$
            PRINT A$ & " " & B$ & " " & C$
            FOR N = 2 TO 5 STEP 3
              SELECT CASE N
                CASE 1 : PRINT "one"
                CASE 2, 3 : PRINT "two"
                CASE ELSE : PRINT "many"
              END SELECT
            NEXT
            END
            Colours:
            DATA "red", "green", "blue"
            """));
    }

    [Fact]
    public void Procedures_functions_and_gosub()
    {
        Assert.Equal("""
            Hi Ann
            120
            8 X=1
            sub
            ab
            """.Replace("\r", ""), Screen("""
            PROC Greet(N$)
              PRINT "Hi " & N$
            END PROC
            FUNCTION Fact(N)
              IF N <= 1 THEN RETURN 1
              RETURN N * Fact(N - 1)
            END FUNCTION
            FUNCTION Twice$(S$)
              RETURN S$ & S$
            END FUNCTION
            PROC Show
              LOCAL X
              X = 8
              PRINT X; " X=";
            END PROC
            Greet "Ann"
            PRINT Fact(5)
            X = 1
            Show
            PRINT X
            GOSUB Sub
            PRINT "a" & LEFT$(Twice$("bc"), 1)
            END
            Sub:
              PRINT "sub"
            RETURN
            """));
    }

    [Fact]
    public void Many_strings_are_collected_as_garbage()
    {
        // 1000 times 40 kB is 40 MB, more than the 32 MB string heap: it must be compacted on the way
        Assert.Equal("""
            done 20001 xyz
            """.Replace("\r", ""), Screen("""
            K$ = "xyz"
            FOR I = 1 TO 1000
              A$ = SPACE$(20000) & "x"
            NEXT
            PRINT "done "; LEN(A$); " "; K$
            """, frames: 600));
    }

    [Fact]
    public void Input_reads_what_is_typed()
    {
        var screen = Run("""
            INPUT "Name? ", N$
            PRINT "Hello " & N$ & "!"
            """, frames: 20, typed: "Nova");
        Assert.Equal("Name? Nova", screen[0]);
        Assert.Equal("Hello Nova!", screen[1]);
    }

    [Fact]
    public void Assembler_inside_basic_sees_the_variables()
    {
        Assert.Equal("42", Screen("""
            N% = 41
            ASM
                    addq.l  #1,V_N_I
            END ASM
            PRINT N%
            """));
    }

    [Fact]
    public void Runtime_errors_show_the_line()
    {
        var screen = Screen("""
            DIM A(3)
            PRINT "start"
            A(5) = 1
            """);
        Assert.Contains("Error in line 3: index outside the array", screen);
    }

    [Fact]
    public void Compile_errors_name_the_line()
    {
        Assert.Contains(Errors("PRINT 1\nX = \"text\"\n"), e => e.Line == 2 && e.Message.Contains("number"));
        Assert.Contains(Errors("FOR I = 1 TO 3\nPRINT I\n"), e => e.Message.Contains("NEXT"));
        Assert.Contains(Errors("GOTO Nowhere\n"), e => e.Message.Contains("NOWHERE"));
        Assert.Contains(Errors("PRINT FOO(3)\n"), e => e.Line == 1 && e.Message.Contains("FOO"));
    }

    [Fact]
    public void Basic_lines_map_to_addresses()
    {
        var r = BasicCompiler.CompileText("PRINT 1\nX = 2\n\nPRINT X\n", Path.Combine(Root, "map.bas"), Options());
        Assert.True(r.Success, string.Join("\n", r.Errors));
        var lines = r.Assembly.Lines.Where(l => l.File.EndsWith("map.bas")).Select(l => l.Line).Distinct().ToList();
        Assert.Equal([1, 2, 4], lines);
    }
}
