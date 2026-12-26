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

    [Fact]
    public void Screen_crt_asks_the_host_for_a_picture_tube()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-basic").FullName;
        try
        {
            var path = Path.Combine(dir, "crt.bas");
            File.WriteAllText(path, "SCREEN CRT 1, 80, 20\nWAIT 500\nSCREEN CRT 0\nDO\nLOOP\n");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root, "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "crt.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "crt.n68";
            m.Reset();
            Assert.Equal(0, m.Video.CrtMode);                       // nothing asked: the user's choice
            for (var i = 0; i < 4; i++) m.RunFrame();
            Assert.Equal(2, m.Video.CrtMode);                       // on, the rest as Standard
            Assert.Equal([80, 20, 50, 50, 122, 100], m.Video.CrtPercent);
            var seen = m.Video.CrtVersion;
            for (var i = 0; i < 40; i++) m.RunFrame();
            Assert.Equal(1, m.Video.CrtMode);                       // off
            Assert.NotEqual(seen, m.Video.CrtVersion);
            m.Reset();
            Assert.Equal(0, m.Video.CrtMode);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Screen_frame_asks_the_host_for_a_monitor()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-basic").FullName;
        try
        {
            var path = Path.Combine(dir, "frame.bas");
            File.WriteAllText(path, "SCREEN FRAME \"TV\"\nWAIT 500\nSCREEN FRAME OFF\nDO\nLOOP\n");
            var options = new AssemblerOptions();
            options.IncludePaths.Add(Path.Combine(Root, "sdk"));
            var r = BasicCompiler.CompileFile(path, options);
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "frame.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "frame.n68";
            m.Reset();
            Assert.Equal(0, m.Video.FrameMode);                     // nothing asked: the user's choice
            var seen = m.Video.CrtVersion;
            for (var i = 0; i < 4; i++) m.RunFrame();
            Assert.Equal(4, m.Video.FrameMode);                     // the TV
            Assert.NotEqual(seen, m.Video.CrtVersion);              // the host is told
            for (var i = 0; i < 40; i++) m.RunFrame();
            Assert.Equal(1, m.Video.FrameMode);                     // none
            m.Reset();
            Assert.Equal(0, m.Video.FrameMode);
            var bad = BasicCompiler.CompileText("SCREEN FRAME \"Amiga\"\n", "bad.bas", options);
            Assert.False(bad.Success);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Pointer_off_and_on_tell_the_host_to_hide_the_computers_pointer()
    {
        var lines = Run("pointer = 2\nPRINT DEEK($FF04000A)\nPOINTER OFF\nPRINT DEEK($FF04000A)\nPOINTER ON\nPRINT DEEK($FF04000A)\n");
        Assert.Equal(["1", "3", "1"], lines.Where(l => l.Length > 0).Take(3));
    }

    [Fact]
    public void YM_writes_and_reads_the_YM2149s_registers_and_sets_its_volume_and_clock()
    {
        var lines = Run("""
            YM 0, 284 : YM 1, 1 : YM 7, $3E : YM 8, 15
            YM VOLUME 50 : YM CLOCK 1000000
            PRINT YM(0); " "; YM(1); " "; YM(7); " "; YM(8); " "; YM(16 + 0)
            PRINT LEEK($FF033044) / 65536; " "; LEEK($FF033040)
            YM OFF
            PRINT YM(7); " "; YM(8)
            """);
        Assert.Equal(["28 1 62 15 28", "50 1000000", "63 0"], lines.Where(l => l.Length > 0).Take(3));
    }

    [Fact]
    public void MSGBOX_asks_and_the_button_pressed_is_its_answer()
    {
        // Esc: the last button; Return: the first (the default); as a statement it only waits
        var lines = Run("""
            a = MSGBOX("Delete the file?" + CHR$(10) + "It cannot be brought back.", "Delete|Keep", "Delete", 2)
            PRINT "A"; a
            b = MSGBOX("Again?", "Yes|No|Later")
            PRINT "B"; b
            MSGBOX "Done"
            PRINT "C"
            """, frames: 60, typed: null, keys: [0x29, 0x28, 0x28]);
        Assert.Equal(["A2", "B1", "C"], lines.Where(l => l.Length > 0).Take(3));
    }

    /// <summary>Compiles and runs a program, and returns the text screen's lines without trailing spaces.</summary>
    private static string[] Run(string source, int frames = 30, string? typed = null, int[]? keys = null)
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
                if (keys is not null && i >= 10 && (i - 10) % 8 == 0 && (i - 10) / 8 < keys.Length)
                    m.Input.KeyDown(keys[(i - 10) / 8]);                 // (a key a few frames apart, let go at once)
                if (keys is not null && i >= 11 && (i - 11) % 8 == 0 && (i - 11) / 8 < keys.Length)
                    m.Input.KeyUp(keys[(i - 11) / 8]);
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
    public void SELECT_CASE_on_a_whole_number_leaves_the_variables_after_it_alone()
    {
        // its hidden copy of the value was a decimal number's 8 bytes in a whole number's 4, over
        // what came after it: here the array's place
        Assert.Equal("two 7", Screen("""
            N% = 2
            DIM A%(3)
            A%(1) = 7
            SELECT CASE N%
              CASE 2 : PRINT "two";
            END SELECT
            PRINT " "; A%(1)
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
    public void Graphics_commands_draw_in_the_bitmap()
    {
        var screen = Run("""
            INKG 5 : PLOT 10, 10 : BAR 20, 20, 29, 29 : LINE 0, 50, 99, 50 : CIRCLEF 200, 100, 10
            INKG 6 : BOX 300, 100, 320, 120 : INKG 7 : FILL 310, 110
            INKG 8 : CIRCLE 400, 100, 20
            A$ = STR$(POINT(10, 10)) & " " & STR$(POINT(25, 25)) & " " & STR$(POINT(50, 50)) & " " & STR$(POINT(200, 100))
            B$ = STR$(POINT(209, 100)) & " " & STR$(POINT(300, 110)) & " " & STR$(POINT(310, 110)) & " " & STR$(POINT(330, 110))
            C$ = STR$(POINT(420, 100)) & " " & STR$(POINT(400, 80)) & " " & STR$(POINT(400, 100)) & " " & STR$(POINT(-1, 0))
            LOCATE 40, 1 : PRINT A$ : PRINT B$ : PRINT C$
            """);
        Assert.Equal("5 5 5 5", screen[39]);
        Assert.Equal("5 6 7 0", screen[40]);
        Assert.Equal("8 8 0 -1", screen[41]);
    }

    [Fact]
    public void A_sprites_handle_stays_where_it_is_as_it_is_zoomed_and_turned_over()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-handle").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "pic.png"), MakePng(24, 24, Enumerable.Repeat(0xFFFF0000u, 24 * 24).ToArray()));
            var path = Path.Combine(dir, "test.bas");
            // The handle at the feet (12, 22) of a picture of 24 x 24, zoomed about its middle (12, 12)
            File.WriteAllText(path, """
                SPRITE LOAD 1, "pic.png"
                SPRITE HANDLE 1, 12, 22
                SPRITE ZOOM 1, 200
                SPRITE POS 1, 100, 100
                SPRITE LOAD 2, "pic.png"
                SPRITE HANDLE 2, 4, 22
                SPRITE POS 2, 100, 100
                SPRITE ZOOM 2, -300, 50
                DO : WAIT VBL : LOOP
                """);
            var r = BasicCompiler.CompileFile(path, Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();
            uint Reg(int n, uint offset) => m.Video.Read(Video.SpriteBase + (uint)n * Video.SpriteStride + offset, 4);
            // 100 − (12 + 0 × 2) across; 100 − (12 + 10 × 2) down: the feet at 100 at twice the size
            Assert.Equal((88u << 16, 68u << 16), (Reg(1, Video.SX), Reg(1, Video.SY)));
            // Turned over, the handle 8 left of the middle is 8 right of it, three times: 100 − (12 + 24); half as high: 100 − (12 + 5)
            // (and SPRITE ZOOM after SPRITE POS places it again)
            Assert.Equal((64u << 16, 83u << 16), (Reg(2, Video.SX), Reg(2, Video.SY)));
        }
        finally { Directory.Delete(dir, true); }
    }

    [Fact]
    public void Sprites_from_png_files()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sprites").FullName;
        try
        {
            // 2 frames of 4 × 2: red, green, transparent, blue | all white
            File.WriteAllBytes(Path.Combine(dir, "pic.png"), MakePng(8, 2,
            [
                0xFFFF0000, 0xFF00FF00, 0x00000000, 0xFF0000FF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF,
                0xFFFF0000, 0xFF00FF00, 0x00000000, 0xFF0000FF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF,
            ]));
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, """
                SPRITE LOAD 3, "pic.png", 4, 2, 2
                SPRITE HANDLE 3, 2, 1
                SPRITE POS 3, 100.5, 50
                SPRITE ZOOM 3, 200, -100
                SPRITE ROTATE 3, 90
                SPRITE ALPHA 3, 255
                SPRITE FRAME 3, 1
                IMAGE LOAD 7, "pic.png", 4, 2, 2
                SPRITE 4, 101, 49, 7
                PRINT SPRITE#X(3); " "; SPRITE#WIDTH(3); " "; SPRITE#FRAME(3); " "; HITBOX(3, 4); " "; HITBOX(3, 5)
                """);
            var r = BasicCompiler.CompileFile(path, Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();

            Assert.Equal("100.5 4 1 1 0", TextScreen.Read(m)[0].TrimEnd());
            uint Reg(int n, uint offset, int size) => m.Video.Read(Video.SpriteBase + (uint)n * Video.SpriteStride + offset, size);
            Assert.Equal((uint)(98.5 * 65536), Reg(3, Video.SX, 4));          // the handle is taken off
            Assert.Equal((uint)(49 * 65536), Reg(3, Video.SY, 4));
            Assert.Equal(0x20000u, Reg(3, Video.SScaleX, 4));
            Assert.Equal(0x10000u, Reg(3, Video.SScaleY, 4));
            Assert.Equal((uint)(Video.SpriteOn | Video.SpriteFlipY | (3 << 4)), Reg(3, Video.SCtrl, 2));
            Assert.Equal(16384u, Reg(3, Video.SAngle, 2));
            Assert.Equal(0u, Reg(3, Video.SAlpha, 2));
            Assert.Equal(4u, Reg(3, Video.SWidth, 2));
            // Frame 1 is all white; frame 0 has red, green, transparent (0) and blue, from colour 128 on
            var image = Reg(3, Video.SImage, 4);
            var white = m.Bus.Ram[image];
            Assert.Equal(0xFFFFFFFFu, m.Video.Read(Video.Palette + white * 4u, 4));
            var frame0 = image - 8;
            Assert.Equal(0, m.Bus.Ram[frame0 + 2]);
            Assert.Equal(0xFFFF0000u, m.Video.Read(Video.Palette + m.Bus.Ram[frame0] * 4u, 4));
            Assert.True(m.Bus.Ram[frame0] >= 128);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Tile_layers_from_a_tileset()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-tiles").FullName;
        try
        {
            // Two 32 × 32 tiles side by side: red and green
            var pixels = new uint[64 * 32];
            for (var y = 0; y < 32; y++)
                for (var x = 0; x < 64; x++)
                    pixels[y * 64 + x] = x < 32 ? 0xFFFF0000 : 0xFF00FF00;
            File.WriteAllBytes(Path.Combine(dir, "t.png"), MakePng(64, 32, pixels));
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                SCREEN SELECT 2
                TILE MAP 10, 5
                TILE LOAD "t.png", 32, 32
                TILE SET 3, 1, 1
                TILE SET 0, 0, 0
                TILE DRAW 0, 0
                SCROLL 2, 40, -8
                SCREEN OFF 0
                LOKE {Mailbox}, TILE(2, 3 * 32 + 5, 32 + 31) : LOKE {Mailbox + 4}, TILE(2, 10, 10)
                LOKE {Mailbox + 8}, TILE(2, 200, 100) : LOKE {Mailbox + 12}, TILE(2, 999, 0)
                """);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();

            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            Assert.Equal(0u, m.Bus.Read32(Mailbox + 4));
            Assert.Equal(0xFFFFFFFFu, m.Bus.Read32(Mailbox + 8));      // an empty cell
            Assert.Equal(0xFFFFFFFFu, m.Bus.Read32(Mailbox + 12));     // outside the map
            // Basic's layer 2 is the chip's layer 0: 16 × 16 tiles, 20 × 10 of them, on
            uint Reg(uint offset, int size) => m.Video.Read(Video.TileBase + offset, size);
            Assert.Equal((uint)(Video.TileOn | Video.TileSize16), Reg(Video.TCtrl, 2));
            Assert.Equal(20u, Reg(Video.TMapWidth, 2));
            Assert.Equal(10u, Reg(Video.TMapHeight, 2));
            Assert.Equal(40u, Reg(Video.TScrollX, 4));
            Assert.Equal(unchecked((uint)-8), Reg(Video.TScrollY, 4));
            // Tile 1 (green) in cell 3, 1: the chip's tiles 5–8 (0 is empty, tile 0 is 1–4)
            var map = Reg(Video.TMap, 4);
            ushort Entry(int x, int y) => (ushort)m.Bus.Read16(map + (uint)(y * 20 + x) * 2);
            Assert.Equal(new ushort[] { 5, 6, 7, 8 }, new[] { Entry(6, 2), Entry(7, 2), Entry(6, 3), Entry(7, 3) });
            Assert.Equal(new ushort[] { 1, 2, 3, 4 }, new[] { Entry(0, 0), Entry(1, 0), Entry(0, 1), Entry(1, 1) });
            Assert.Equal(0, Entry(2, 0));
            var tiles = Reg(Video.TTiles, 4);
            Assert.Equal(0, m.Bus.Ram[tiles]);                                       // tile 0: empty
            Assert.Equal(0xFF00FF00u, m.Video.Read(Video.Palette + m.Bus.Ram[tiles + 5 * 256] * 4u, 4));
            Assert.Equal(0, (int)(m.Video.Read(Video.Control, 2) & Video.ControlBitmapOn)); // SCREEN OFF 0
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Map_load_and_map_objects()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-map").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "t.png"), MakePng(32, 16, new uint[32 * 16].Select((_, i) => i % 32 < 16 ? 0xFFFF0000u : 0xFF0000FFu).ToArray()));
            // 4 × 3: tile 1 (the marker) at (1, 0) and (3, 2), tile 0 elsewhere on the bottom row
            File.WriteAllText(Path.Combine(dir, "m.amosmap"), """{"Width":4,"Height":3,"Data":[-1,1,-1,-1, -1,-1,-1,-1, 0,0,0,1]}""");
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                SCREEN SELECT 1
                TILE LOAD "t.png", 16, 16
                MAP LOAD "m.amosmap"
                MAP OBJECTS 1, X(), Y(), N
                LOKE {Mailbox}, N : LOKE {Mailbox + 4}, X(0) : LOKE {Mailbox + 8}, Y(0)
                LOKE {Mailbox + 12}, X(1) : LOKE {Mailbox + 16}, Y(1)
                LOKE {Mailbox + 20}, TILE(1, 16, 0) : LOKE {Mailbox + 24}, TILE(1, 0, 32)
                MAP OBJECTS 0, A%(), B%(), M, KEEP
                LOKE {Mailbox + 28}, M : LOKE {Mailbox + 32}, A%(2) : LOKE {Mailbox + 36}, TILE(1, 32, 32)
                """);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();

            uint[] got = Enumerable.Range(0, 10).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
            Assert.Equal(new uint[] { 2, 16, 0, 48, 32, 0xFFFFFFFF, 0, 3, 32, 0 }, got);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    internal static byte[] MakePng(int w, int h, uint[] argb)
    {
        var raw = new MemoryStream();
        for (var y = 0; y < h; y++)
        {
            raw.WriteByte(0);
            for (var x = 0; x < w; x++)
            {
                var c = argb[y * w + x];
                raw.Write([(byte)(c >> 16), (byte)(c >> 8), (byte)c, (byte)(c >> 24)]);
            }
        }
        var z = new MemoryStream();
        using (var zs = new System.IO.Compression.ZLibStream(z, System.IO.Compression.CompressionLevel.Optimal, true))
            zs.Write(raw.ToArray());
        var png = new MemoryStream();
        png.Write([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
        void Chunk(string tag, byte[] data)
        {
            var len = new byte[4];
            System.Buffers.Binary.BinaryPrimitives.WriteInt32BigEndian(len, data.Length);
            png.Write(len);
            png.Write(System.Text.Encoding.ASCII.GetBytes(tag));
            png.Write(data);
            png.Write([0, 0, 0, 0]); // the CRC is not checked
        }
        var ihdr = new byte[13];
        System.Buffers.Binary.BinaryPrimitives.WriteInt32BigEndian(ihdr, w);
        System.Buffers.Binary.BinaryPrimitives.WriteInt32BigEndian(ihdr.AsSpan(4), h);
        ihdr[8] = 8;
        ihdr[9] = 6;
        Chunk("IHDR", ihdr);
        Chunk("IDAT", z.ToArray());
        Chunk("IEND", []);
        return png.ToArray();
    }

    [Fact]
    public void Keys_controllers_and_the_mouse()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-keys").FullName;
        try
        {
            var path = Path.Combine(dir, "test.bas");
            File.WriteAllText(path, """
                FOR I = 1 TO 5 : WAIT VBL : NEXT
                PRINT KEYSTATE("Left"); KEYSTATE("Right"); KEYSTATE("Space"); KEYSTATE("a"); KEYSTATE("F1")
                PRINT JOYSTATE(1, "Left"); JOYSTATE(1, "A"); JOYSTATE(2, "B"); JOYSTATE(2, "Start"); JOYSTATE(5, "A")
                PRINT JOYAXIS(2, "LeftX"); " "; JOYAXIS(2, "RT"); " "; JOYAXIS(1, "LeftY")
                PRINT MOUSEX; " "; MOUSEY; " "; MOUSEKEY
                """);
            var r = BasicCompiler.CompileFile(path, Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);

            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            m.Input.KeyDown(InputDevice.HidLeft);    // the keyboard is also controller 1
            m.Input.KeyDown(0x2C);                   // space
            m.Input.KeyDown(InputDevice.HidA);
            m.Input.SetPad(1, true, InputDevice.PadB, leftX: -32767, rightTrigger: 16384);
            m.Input.MouseMove(123, 45);
            m.Input.MouseButton(1, true);
            for (var i = 0; i < 20; i++) m.RunFrame();

            var screen = TextScreen.Read(m).Select(l => l.TrimEnd()).ToArray();
            Assert.Equal("10110", screen[0]);
            Assert.Equal("10100", screen[1]);
            Assert.Equal("-100 50 0", screen[2]);
            Assert.Equal("123 45 2", screen[3]);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    /// <summary>Compiles and starts a program; the test runs the frames.</summary>
    private static (Machine M, string Dir) Start(string source)
    {
        var dir = Directory.CreateTempSubdirectory("nova68-basic").FullName;
        var path = Path.Combine(dir, "test.bas");
        File.WriteAllText(path, source);
        var r = BasicCompiler.CompileFile(path, Options());
        Assert.True(r.Success, string.Join("\n", r.Errors));
        File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
        var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Host.Mount(dir);
        m.Host.BootPath = "test.n68";
        m.Reset();
        return (m, dir);
    }

    private const uint Mailbox = 0x03F0_0000;

    [Fact]
    public void Screen_sets_the_resolution()
    {
        var (m, dir) = Start($"""
            SCREEN 320, 180
            LOKE {Mailbox}, SCREEN WIDTH : LOKE {Mailbox + 4}, SCREEN HEIGHT
            INKG 5 : BAR 0, 0, 9, 9 : PRINT "Hi"
            LOKE {Mailbox + 8}, POINT(5, 5) : LOKE {Mailbox + 12}, POINT(319, 179) : LOKE {Mailbox + 16}, POINT(320, 5)
            """);
        using var _ = m;
        for (var i = 0; i < 10; i++) m.RunFrame();
        Directory.Delete(dir, true);
        Assert.Equal(0u, m.Video.Read(Video.Mode, 2));
        Assert.Equal(320u, m.Bus.Read32(Mailbox));
        Assert.Equal(180u, m.Bus.Read32(Mailbox + 4));
        Assert.Equal(14u, m.Bus.Read32(Mailbox + 8));                   // the text was printed over the bar
        Assert.Equal(0u, m.Bus.Read32(Mailbox + 12));
        Assert.Equal(0xFFFFFFFFu, m.Bus.Read32(Mailbox + 16));          // outside: −1
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Bobs_put_back_what_was_under_them(bool dbl)
    {
        var (m, dir) = Start($"""
            INKG 9 : BAR 1, 1, 2, 2
            GET IMAGE 1, 0, 0, 4, 4
            {(dbl ? "DOUBLE BUFFER" : "")}
            INKG 5 : BAR 0, 0, 639, 359 : PASTE IMAGE 300, 10, 1
            {(dbl ? "WAIT VBL : BAR 0, 0, 639, 359 : PASTE IMAGE 300, 10, 1" : "")}
            BOB 0, 100, 100, 1
            WAIT VBL
            LOKE {Mailbox}, POINT(101, 101) : LOKE {Mailbox + 4}, POINT(100, 100)
            BOB 0, 200, 100, 1
            WAIT VBL
            WAIT VBL
            LOKE {Mailbox + 8}, POINT(101, 101) : LOKE {Mailbox + 12}, POINT(201, 101) : LOKE {Mailbox + 16}, POINT(301, 11)
            BOB OFF
            WAIT VBL : WAIT VBL
            LOKE {Mailbox + 20}, POINT(201, 101) : LOKE {Mailbox + 24}, 1
            """);
        using var _ = m;
        for (var i = 0; i < 20; i++) m.RunFrame();
        Directory.Delete(dir, true);
        uint[] got = Enumerable.Range(0, 7).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
        // One screen: the bob is in it after WAIT VBL. Two: the screen drawn in next is the other
        // one, and what the bob covered there has been put back.
        var bob = dbl ? 5u : 9u;
        Assert.Equal(new uint[] { bob, 5, 5, bob, 9, 5, 1 }, got);
    }

    [Fact]
    public void Play_effects_and_sam()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-sam").FullName;
        try
        {
            // A WAV: 8-bit stereo at 11025 Hz, 1000 frames of a square wave
            var pcm = Enumerable.Range(0, 2000).Select(i => (byte)(i / 2 % 40 < 20 ? 200 : 56)).ToArray();
            var wav = new List<byte>();
            void U32(int v) => wav.AddRange(BitConverter.GetBytes(v));
            void U16(int v) => wav.AddRange(BitConverter.GetBytes((short)v));
            wav.AddRange("RIFF"u8.ToArray()); U32(36 + pcm.Length); wav.AddRange("WAVEfmt "u8.ToArray());
            U32(16); U16(1); U16(2); U32(11025); U32(11025 * 2); U16(2); U16(8);
            wav.AddRange("data"u8.ToArray()); U32(pcm.Length); wav.AddRange(pcm);
            File.WriteAllBytes(Path.Combine(dir, "t.wav"), wav.ToArray());
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                PLAY LASER
                SAM LOOP "t.wav"
                WAIT VBL : WAIT VBL
                LOKE {Mailbox}, 1
                DO : WAIT VBL : LOOP
                """);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();
            Assert.Equal(1u, m.Bus.Read32(Mailbox));

            uint Reg(int voice, uint reg) => m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
            // The laser on voice 25: 0.15 s at 22050 Hz, no loop
            Assert.Equal(3307u, Reg(25, Audio.VSampleLength));
            Assert.Equal(22050u, Reg(25, Audio.VSampleRate));
            Assert.Equal(0u, Reg(25, Audio.VLoopEnd));
            // The WAV on voice 26, made mono, looping, and sounding
            Assert.Equal(1000u, Reg(26, Audio.VSampleLength));
            Assert.Equal(11025u, Reg(26, Audio.VSampleRate));
            Assert.Equal(1000u, Reg(26, Audio.VLoopEnd));
            Assert.Equal(1u, Reg(26, Audio.VCmd) & 1);
            var addr = Reg(26, Audio.VSampleAddr);
            Assert.Equal((short)(72 << 8), (short)m.Bus.Read16(addr));   // 200 − 128, 16 bits
            m.RunFrame();
            Assert.True(m.Audio.FrameSamples.ToArray().Max(Math.Abs) > 0.1f);       // and it is heard
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Files_are_written_and_read()
    {
        var (m, dir) = Start($"""
            OPEN OUT 1, "scores.txt"
            PRINT #1, "Ada"
            PRINT #1, 1200
            PRINT #1, "x"; 2.5, "y"
            CLOSE 1
            OPEN APPEND 2, "scores.txt" : PRINT #2, "Bo" : CLOSE
            OPEN IN 3, "scores.txt"
            INPUT #3, N$, S
            LOKE {Mailbox}, LEN(N$) : LOKE {Mailbox + 4}, S
            C = 0
            WHILE NOT EOF(3)
              INPUT #3, L$ : INC C
            WEND
            LOKE {Mailbox + 8}, C : LOKE {Mailbox + 12}, ASC(L$)
            INPUT #3, E$ : LOKE {Mailbox + 16}, LEN(E$) + 100
            CLOSE 3
            LOKE {Mailbox + 20}, 1
            """);
        using var _ = m;
        for (var i = 0; i < 20; i++) m.RunFrame();
        var text = File.ReadAllText(Path.Combine(dir, "scores.txt"));
        Directory.Delete(dir, true);
        Assert.Equal("Ada\n1200\nx2.5\ty\nBo\n", text);
        uint[] got = Enumerable.Range(0, 6).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
        Assert.Equal(new uint[] { 3, 1200, 2, 'B', 100, 1 }, got);
    }

    [Fact]
    public void LPRINT_prints_on_the_machines_printer_LPRINT_END_and_the_programs_end_finish_the_printout()
    {
        var (m, dir) = Start("""
            LPRINT "HELLO"
            LPRINT 12; "x"
            LPRINT END "first"
            LPRINT "TWO"
            """);
        using var _ = m;
        m.Host.Printer = new Nova68.Printer.DotMatrixPrinter();
        for (var i = 0; i < 30; i++) m.RunFrame();
        var first = File.ReadAllText(Path.Combine(dir, "Printouts", "first.prn"));
        var second = File.ReadAllText(Path.Combine(dir, "Printouts", "Printout.prn"));
        var pdf = File.Exists(Path.Combine(dir, "Printouts", "first.pdf"));
        Directory.Delete(dir, true);
        Assert.Equal("HELLO\n12x\n", first);
        Assert.Equal("TWO\n", second);                     // (the program's end printed it)
        Assert.True(pdf);
    }

    [Fact]
    public void On_error_goto_resume_and_resume_next()
    {
        var (m, dir) = Start($"""
            ON ERROR GOTO Oops
            OPEN IN 1, "missing.txt"
            LOKE {Mailbox}, 7
            ON ERROR RESUME NEXT
            OPEN IN 1, "missing.txt" : LOKE {Mailbox + 4}, 8
            LOKE {Mailbox + 8}, 9
            ON ERROR GOTO Fix
            D% = 0
            LOKE {Mailbox + 12}, 100 DIV D%
            LOKE {Mailbox + 20}, 1
            DO : WAIT VBL : LOOP
            Oops:
              LOKE {Mailbox + 16}, ERL * 1000 + LEN(ERR$)
              RESUME NEXT
            Fix:
              D% = 4
              RESUME
            """);
        using var _ = m;
        for (var i = 0; i < 20; i++) m.RunFrame();
        Directory.Delete(dir, true);
        uint[] got = Enumerable.Range(0, 6).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
        // RESUME NEXT skips only the OPEN, so LOKE 8 on the same line still runs
        Assert.Equal(new uint[] { 7, 8, 9, 25, 2000 + (uint)"the file was not found".Length, 1 }, got);
    }

    [Fact]
    public void Hit_hitcircle_and_sprite_groups()
    {
        var dir = Directory.CreateTempSubdirectory("nova68-hit").FullName;
        try
        {
            // 16 × 16: only the left half can be seen
            File.WriteAllBytes(Path.Combine(dir, "half.png"), MakePng(16, 16, new uint[256].Select((_, i) => i % 16 < 8 ? 0xFFFFFFFFu : 0u).ToArray()));
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                IMAGE LOAD 1, "half.png"
                SPRITE 1, 100, 100, 1
                SPRITE 2, 110, 100, 1
                SPRITE 3, 300, 100, 1
                LOKE {Mailbox}, HITBOX(1, 2) * 10 + HIT(1, 2)
                SPRITE POS 2, 104, 100
                LOKE {Mailbox + 4}, HIT(1, 2) * 10 + HITCIRCLE(1, 2)
                SPRITE POS 2, 130, 100
                LOKE {Mailbox + 8}, HITCIRCLE(1, 2) * 10 + HITBOX(1, 2)
                SPRITE POS 2, 104, 100
                SPRITE GROUP 2, "enemies" : SPRITE GROUP 3, "enemies" : SPRITE GROUP 1, "enemies"
                LOKE {Mailbox + 12}, HITGROUP(1, "enemies") * 100 + HITBOXGROUP(1, "enemies") * 10 + HITCIRCLEGROUP(3, "enemies")
                SPRITE UNGROUP 2, "enemies"
                LOKE {Mailbox + 16}, HITBOXGROUP(1, "enemies") + HITGROUP(1, "nobody")
                SPRITE GROUP 2, "enemies" : SPRITE CLEARGROUP "enemies"
                LOKE {Mailbox + 20}, HITBOXGROUP(1, "enemies") + 50
                """);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            for (var i = 0; i < 20; i++) m.RunFrame();
            uint[] got = Enumerable.Range(0, 6).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray();
            // 1: the boxes overlap but the halves do not. 2: they do. 3: apart.
            // 4: sprite 2 is in the group (and 1 itself is skipped); 3 touches nobody.
            // 5: without 2 nobody; an unknown group is empty. 6: cleared.
            Assert.Equal(new uint[] { 10, 11, 0, 220, 0, 50 }, got);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Play_music_on_the_synth()
    {
        var (m, dir) = Start($"""
            PLAY BPM 120
            PLAY WAVE 1, "Square" : PLAY VOLUME 1, 0.5 : PLAY ADSR 1, 1, 2, 80, 4
            PLAY OSC2 1, "Sawtooth", -12, 10, 40
            PLAY LFO 1, 2, "CUTOFF", "TRIANGLE", 18, 2
            PLAY FILTER 1, "LOW", 1500, 40
            PLAY MUSIC 1, "C5:4 E G:8 R:8 A4:2."
            PLAY WAVE 2, "Drums" : PLAY LOOP 2, "BD:4 SD"
            PLAY ARP 3, "0 4 7", 60 : PLAY MUSIC 3, "C4:1"
            LOKE {Mailbox}, PLAYING(1) * 10 + ANYPLAYING()
            WAIT MUSIC 1
            LOKE {Mailbox + 4}, PLAYING(1) * 10 + PLAYING(2)
            PLAY STOP
            LOKE {Mailbox + 8}, ANYPLAYING() + 5
            DO : WAIT VBL : LOOP
            """);
        using var _ = m;
        uint Reg(int voice, uint reg) => m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
        var pitches = new List<uint>();
        var arp = new HashSet<uint>();
        var drumLength = 0u;
        for (var i = 0; i < 260; i++)
        {
            m.RunFrame();
            var p = Reg(16, Audio.VPitch) >> 16;
            if (p != 0 && (pitches.Count == 0 || pitches[^1] != p)) pitches.Add(p);
            if (i < 60) arp.Add(Reg(18, Audio.VPitch) >> 16);
            if (i == 10) drumLength = Reg(17, Audio.VSampleLength);
        }
        Directory.Delete(dir, true);
        // C5 E5 G5 (rest) A4, after the voice's pitch at reset (60)
        Assert.Equal(new uint[] { 72, 76, 79, 69 }, pitches.SkipWhile(p => p == 60).ToArray());
        Assert.Equal(new uint[] { 60, 64, 67 }, arp.Order().ToArray());        // C4 as a chord
        Assert.Equal(5512u, drumLength);                                       // BD: 0.25 s at 22050 Hz
        Assert.Equal(50u << 16, Reg(16, Audio.VVolume));
        Assert.Equal(80u << 16, Reg(16, Audio.VSustain));
        Assert.Equal(3u, Reg(16, Audio.VOsc2));                                // sawtooth + 1
        Assert.Equal(unchecked((uint)(-1190 << 16)), Reg(16, Audio.VOsc2Pitch)); // −12 semitones + 10 cents
        Assert.Equal(1u, Reg(16, Audio.VFilter));
        Assert.Equal((uint)(1 | 3 << 8 | 0x10000), Reg(16, Audio.VLfo2));
        Assert.Equal(new uint[] { 11, 1, 5 }, Enumerable.Range(0, 3).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray());
    }

    [Fact]
    public void Effects_in_braces_in_the_notes()
    {
        var (m, dir) = Start($$"""
            PLAY BPM 120
            PLAY WAVE 1, "Square"
            A$ = "{WAVE SAW; VOLUME 0.5; ADSR 1, 2, 80, 4} C4:4 {VIBRATO 20, 6; PAN -60} D4 "
            A$ = A$ + "{FILTER LOW, 800, 50; OSC2 SAW 0 10 40; LFO 2 CUTOFF TRIANGLE 18 2} E4 "
            A$ = A$ + "{ARP 0 4 7; ARPRATE 60} F4:1 {ARP; BEND 2; FADE 0, 500} G4:2"
            PLAY MUSIC 1, A$
            WAIT MUSIC 1
            LOKE {{Mailbox}}, 1
            DO : WAIT VBL : LOOP
            """);
        using var _ = m;
        uint Reg(uint reg) => m.Audio.Read(16 * Audio.VoiceStride + reg, 4);
        var arp = new HashSet<uint>();
        var volumes = new List<uint>();
        uint last = 0;
        for (var i = 0; i < 320; i++)
        {
            m.RunFrame();
            var p = Reg(Audio.VPitch) >> 16;
            if (i is > 100 and < 200) arp.Add(p);
            if (i > 215) volumes.Add(Reg(Audio.VVolume) >> 16);
            last = p;
        }
        Directory.Delete(dir, true);
        Assert.Equal(1u, m.Bus.Read32(Mailbox));
        Assert.Equal(2u, Reg(Audio.VWave));                                   // SAW
        Assert.Equal(80u << 16, Reg(Audio.VSustain));
        Assert.Equal(20u << 16, Reg(Audio.VVibDepth));
        Assert.Equal(unchecked((uint)(-60 << 16)), Reg(Audio.VPan));
        Assert.Equal(1u, Reg(Audio.VFilter));
        Assert.Equal(800u << 16, Reg(Audio.VCutoff));
        Assert.Equal(3u, Reg(Audio.VOsc2));
        Assert.Equal(10u << 16, Reg(Audio.VOsc2Pitch));
        Assert.Equal((uint)(1 | 3 << 8 | 0x10000), Reg(Audio.VLfo2));
        Assert.Equal(new uint[] { 65, 69, 72 }, arp.Order().ToArray());       // F4 as a chord
        Assert.Equal(69u, last);                                              // G4 bent up 2
        Assert.True(volumes[0] is >= 30 and < 50 && volumes[^1] == 0, string.Join(",", volumes.Take(5)) + "…" + volumes[^1]); // faded out
    }

    [Fact]
    public void Track_sfx_records_tracker_instruments()
    {
        var bank = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "../../../../../HD/examples/basic/sounds/sfx.amostrk"));
        var dir = Directory.CreateTempSubdirectory("nova68-sfx").FullName;
        try
        {
            File.Copy(bank, Path.Combine(dir, "sfx.amostrk"));
            File.WriteAllText(Path.Combine(dir, "test.bas"), $"""
                TRACK SFX LOAD "sfx.amostrk"
                TRACK SFX VOLUME 0.8
                TRACK SFX "Jump", "C-4"
                WAIT 10
                TRACK SFX "Coin", "B5", 200
                LOKE {Mailbox}, 1
                DO : WAIT VBL : LOOP
                """);
            var r = BasicCompiler.CompileFile(Path.Combine(dir, "test.bas"), Options());
            Assert.True(r.Success, string.Join("\n", r.Errors));
            File.WriteAllBytes(Path.Combine(dir, "test.n68"), r.Assembly.Output);
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "test.n68";
            m.Reset();
            var peak = 0f;
            for (var i = 0; i < 40; i++)
            {
                m.RunFrame();
                peak = Math.Max(peak, m.Audio.FrameSamples.ToArray().Max(Math.Abs));
            }
            uint Reg(int voice, uint reg) => m.Audio.Read((uint)voice * Audio.VoiceStride + reg, 4);
            Assert.Equal(1u, m.Bus.Read32(Mailbox));
            var jump = Reg(25, Audio.VSampleLength);
            var coin = Reg(26, Audio.VSampleLength);
            Assert.InRange(jump, 22050u / 20, 22050u * 2);          // a recording, under two seconds
            Assert.InRange(coin, 22050u / 20, 22050u * 2);
            Assert.Equal(22050u, Reg(25, Audio.VSampleRate));
            Assert.Equal(80u << 16, Reg(25, Audio.VVolume));
            Assert.True(peak > 0.05f, $"peak {peak}");
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void Nova_blaster_compiles_with_long_branches_and_runs()
    {
        // The game's code is longer than 32 KB, so the compiler makes it with 32-bit branches
        var game = Path.Combine(Root, "HD/examples/basic/blaster/blaster.bas");
        var r = BasicCompiler.CompileFile(game, Options());
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.True(r.Assembly.TextSize > 32768);
        Assert.Contains("bsr.l", r.Asm);

        var dir = Directory.CreateTempSubdirectory("nova68-blaster").FullName;
        try
        {
            File.WriteAllBytes(Path.Combine(dir, "blaster.n68"), r.Assembly.Output);
            File.Copy(Path.Combine(Root, "HD/examples/basic/blaster/nova_rainbow.n68s"), Path.Combine(dir, "nova_rainbow.n68s"));
            using var m = new Machine();
            m.LoadRom(SystemRom.Load());
            m.Host.Mount(dir);
            m.Host.BootPath = "blaster.n68";
            m.Reset();
            for (var i = 0; i < 120; i++) m.RunFrame();
            m.Input.KeyDown(0x2C);                                   // Space: the game starts …
            for (var i = 0; i < 10; i++) m.RunFrame();
            m.Input.KeyUp(0x2C);                                     // … once it is let go
            for (var i = 0; i < 10; i++) m.RunFrame();
            m.Input.KeyDown(0x2C);                                   // and fire
            for (var i = 0; i < 60; i++) m.RunFrame();
            uint Reg(int sprite, uint reg) => m.Video.Read(Video.SpriteBase + (uint)sprite * Video.SpriteStride + reg, 4);
            Assert.True((Reg(1, Video.SCtrl) >> 16 & Video.SpriteOn) != 0, "the ship is on");
            Assert.Contains(Enumerable.Range(2, 8), s => (Reg(s, Video.SCtrl) >> 16 & Video.SpriteOn) != 0);   // shots flying
            Assert.True(m.Audio.Read(Audio.VCmd, 4) != 0 || TrackPlaying(m), "the song plays");
        }
        finally
        {
            Directory.Delete(dir, true);
        }

        static bool TrackPlaying(Machine m) => Enumerable.Range(0, 8).Any(v => (m.Audio.Read((uint)v * Audio.VoiceStride + Audio.VCmd, 4) & 1) != 0);
    }

    [Fact]
    public void Mod_with_decimals()
    {
        var (m, dir) = Start($"""
            Y = 68
            LOKE {Mailbox}, INT(((Y / 8) MOD 16) * 100) : LOKE {Mailbox + 4}, INT((8.5 MOD 16) * 100)
            LOKE {Mailbox + 8}, INT((7.5 MOD 16) * 100) : LOKE {Mailbox + 12}, INT((-7.5 MOD 2) * 100)
            LOKE {Mailbox + 16}, INT((17.25 MOD 16) * 100)
            """);
        using var _ = m;
        for (var i = 0; i < 10; i++) m.RunFrame();
        Directory.Delete(dir, true);
        Assert.Equal(new uint[] { 850, 850, 750, unchecked((uint)-150), 125 }, Enumerable.Range(0, 5).Select(i => m.Bus.Read32(Mailbox + (uint)i * 4)).ToArray());
    }

    [Theory]
    [InlineData(320, 240, 4)]
    [InlineData(640, 480, 5)]
    public void Screen_has_4_3_resolutions(int w, int h, int mode)
    {
        var (m, dir) = Start($"""
            SCREEN {w}, {h}
            INKG 9 : PLOT {w - 1}, {h - 1}
            LOKE {Mailbox}, POINT({w - 1}, {h - 1}) : LOKE {Mailbox + 4}, SCREEN WIDTH * 10000 + SCREEN HEIGHT
            """);
        using var _ = m;
        for (var i = 0; i < 10; i++) m.RunFrame();
        Directory.Delete(dir, true);
        Assert.Equal((uint)mode, m.Video.Read(Video.Mode, 2));
        Assert.Equal((uint)w, m.Video.Read(Video.Width, 2));
        Assert.Equal((uint)h, m.Video.Read(Video.Height, 2));
        Assert.Equal(9u, m.Bus.Read32(Mailbox));
        Assert.Equal((uint)(w * 10000 + h), m.Bus.Read32(Mailbox + 4));
        Assert.Equal(9, m.Screen[(h - 1) * w + w - 1] == m.Video.Read(Video.Palette + 9 * 4, 4) ? 9 : 0); // the last pixel is drawn
    }

    [Fact]
    public void Double_buffering_shows_the_picture_at_wait_vbl()
    {
        var (m, dir) = Start($"""
            DOUBLE BUFFER
            INKG 7 : BAR 0, 0, 9, 9
            LOKE {Mailbox}, 1
            REPEAT : UNTIL LEEK({Mailbox + 4}) = 1
            WAIT VBL
            LOKE {Mailbox}, 2
            INKG 8 : BAR 0, 0, 9, 9
            REPEAT : UNTIL LEEK({Mailbox + 4}) = 2
            WAIT VBL
            LOKE {Mailbox}, 3
            DO : LOOP
            """);
        using var _ = m;
        byte Shown() => m.Bus.Ram[m.Video.Read(Video.Bitmap, 4) + 5 * 640 + 5];
        void Until(uint mark)
        {
            for (var i = 0; i < 30 && m.Bus.Read32(Mailbox) != mark; i++) m.RunFrame();
            Assert.Equal(mark, m.Bus.Read32(Mailbox));
        }

        Until(1);
        var first = m.Video.Read(Video.Bitmap, 4);
        Assert.NotEqual(7, Shown());                                    // drawn, but not shown yet
        m.Bus.Write32(Mailbox + 4, 1);
        Until(2);
        Assert.Equal(7, Shown());                                       // WAIT VBL showed it
        var second = m.Video.Read(Video.Bitmap, 4);
        Assert.NotEqual(first, second);
        m.RunFrame();
        Assert.Equal(7, Shown());                                       // the colour 8 bar is still hidden
        m.Bus.Write32(Mailbox + 4, 2);
        Until(3);
        Assert.Equal(8, Shown());
        Assert.Equal(first, m.Video.Read(Video.Bitmap, 4));            // the buffers take turns
        Directory.Delete(dir, true);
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
        // A missing WAV file is an error on its line, not a crash
        Assert.Contains(Errors("SAM LOOP \"nowhere.wav\"\nSAM PLAY \"nowhere.wav\"\n"), e => e.Line == 1 && e.Message.Contains("nowhere.wav"));
        Assert.Contains(Errors("PRINT FOO(3)\n"), e => e.Line == 1 && e.Message.Contains("FOO"));
        Assert.Contains(Errors("PRINT KEYSTATE(\"Lefty\")\n"), e => e.Message.Contains("Lefty"));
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
