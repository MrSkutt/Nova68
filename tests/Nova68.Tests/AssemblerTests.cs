using Nova68.Assembler;
using Nova68.Core;
using Nova68.Music;

namespace Nova68.Tests;

public class AssemblerTests
{
    private static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var dir = AppContext.BaseDirectory;
        while (dir is not null && !File.Exists(Path.Combine(dir, "Nova68.slnx")))
            dir = Path.GetDirectoryName(dir);
        return dir ?? throw new InvalidOperationException("Cannot find the repository");
    }

    /// <summary>Assembles lines in raw format from address 0 and returns the bytes.</summary>
    private static byte[] Raw(string source)
    {
        var r = M68kAssembler.AssembleText("        org 0\n" + source, Path.Combine(Root, "test.s"), new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        return r.Output;
    }

    private static string Hex(byte[] b) => Convert.ToHexString(b);

    private static AssemblyResult Fails(string source) =>
        M68kAssembler.AssembleText(source, Path.Combine(Root, "test.s"));

    // ── The whole repository: the same bytes as rmac ─────────────────

    [Fact]
    public void Rom_is_byte_for_byte_the_one_rmac_builds()
    {
        var options = new AssemblerOptions { Format = OutputFormat.Raw };
        options.IncludePaths.Add(Path.Combine(Root, "sdk"));
        var r = M68kAssembler.AssembleFile(Path.Combine(Root, "rom", "nova68.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(SystemRom.Load(), r.Output);
    }

    [Theory]
    [InlineData("hello")]
    [InlineData("synth")]
    [InlineData("music")]
    [InlineData("sprites")]
    [InlineData("copper")]
    [InlineData("blitter")]
    [InlineData("input")]
    [InlineData("stream")]
    [InlineData("effects")]
    [InlineData("ym")]
    [InlineData("demo")]
    [InlineData("overdrive")]
    [InlineData("greenwood")]
    [InlineData("planes")]
    [InlineData("truecolour")]
    [InlineData("chunky")]
    [InlineData("spectrum")]
    [InlineData("neondrive")]
    [InlineData("grandslide")]
    [InlineData("darkcorners")]
    [InlineData("updraft")]
    [InlineData("wick")]
    [InlineData("echovalley")]
    [InlineData("christmas")]
    [InlineData("greenhill")]
    [InlineData("littlehours")]
    [InlineData("silverbox")]
    [InlineData("acidbox")]
    [InlineData("skylark")]
    [InlineData("switchback")]
    [InlineData("dots")]
    [InlineData("orbs")]
    [InlineData("printer")]
    public void Examples_are_byte_for_byte_the_programs_rmac_builds(string name)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root, "sdk"));
        var dir = Path.Combine(Root, "HD", "examples", "asm", name);
        var r = M68kAssembler.AssembleFile(Path.Combine(dir, name + ".s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(File.ReadAllBytes(Path.Combine(dir, name + ".n68")), r.Output);
    }

    // ── Encodings (checked against rmac and vasm) ────────────────────

    [Theory]
    // rmac's default optimisations
    [InlineData("move.l #1,d0", "7001")]
    [InlineData("move.l #-1,d1", "72FF")]
    [InlineData("move.l #1,a0", "207C00000001")]
    [InlineData("move.l #$12345,d0", "203C00012345")]
    [InlineData("lea $1000,a0", "41F81000")]
    [InlineData("lea $12345,a0", "41F900012345")]
    [InlineData("move.l $FFFF8000,d0", "20388000")]
    [InlineData("move.l $FF000000,d0", "2039FF000000")]
    [InlineData("add.w #1,d0", "D07C0001")]
    [InlineData("cmp.l #0,d0", "B0BC00000000")]
    [InlineData("and.w #$ff,d0", "C07C00FF")]
    [InlineData("add.l #8,a0", "D1FC00000008")]
    [InlineData("sub.l #4,sp", "9FFC00000004")]
    [InlineData("add.w #5,(a1)", "06510005")]
    [InlineData("move.w 0(a0),d0", "30280000")]
    // Addressing modes
    [InlineData("move.w -(a3),12(a4)", "3963000C")]
    [InlineData("move.l -8(a5,d3.w),(a6,a0.l*8)", "2DB530F88E00")]
    [InlineData("move.l (8,a0,d1.w*4),d0", "20301408")]
    [InlineData("move.l ([4,a0,d1.w*4],8),d0", "20301532000000040008")]
    [InlineData("move.l (1000,a0,d0.w),d0", "20300130000003E8")]
    [InlineData("move.l (d0.l*4),d1", "22300D90")]
    [InlineData("move.w ($1234).w,d0", "30381234")]
    [InlineData("move.w $1234.l,d0", "303900001234")]
    [InlineData("lea $1000+(4*8),a1", "43F81020")]
    [InlineData("move.l 2+(3*4)(a0),d0", "2028000E")]
    // Instructions
    [InlineData("btst #3,d0", "08000003")]
    [InlineData("btst d1,(a0)", "0310")]
    [InlineData("bset #9,1(a2)", "08EA00090001")]
    [InlineData("movem.l d0-d3/a0/a6,-(sp)", "48E7F082")]
    [InlineData("movem.l (sp)+,d0-d3/a0/a6", "4CDF410F")]
    [InlineData("movem.l d0,-(sp)", "48E78000")]
    [InlineData("dbf d0,*", "51C8FFFE")]
    [InlineData("divul.l d1,d2:d3", "4C413002")]
    [InlineData("divul.l #10,d0", "4C7C00000000000A")]
    [InlineData("mulu.l d0,d1", "4C001001")]
    [InlineData("muls.l d0,d2:d3", "4C003C02")]
    [InlineData("chk.l d1,d2", "4501")]
    [InlineData("movec d0,vbr", "4E7B0801")]
    [InlineData("stop #$2700", "4E722700")]
    [InlineData("exg a4,a5", "C94D")]
    [InlineData("exg a2,d3", "C78A")]
    [InlineData("move16 (a0)+,(a1)+", "F6209000")]
    [InlineData("move16 (a3)+,(a6)+", "F623E000")]
    [InlineData("move sr,d0", "40C0")]
    [InlineData("andi #$f8ff,sr", "027CF8FF")]
    [InlineData("asl.w #1,d0", "E340")]
    [InlineData("lsl.w #8,d3", "E14B")]
    [InlineData("lsr.w (a0)", "E2D0")]
    [InlineData("st $10(a0)", "50E80010")]
    [InlineData("mulu.w #3,d0", "C0FC0003")]
    [InlineData("link.l a5,#-100000", "480DFFFE7960")]
    [InlineData("trap #15", "4E4F")]
    [InlineData("bra *", "60FE")]
    [InlineData("bra.w *", "6000FFFE")]
    [InlineData("bra.l *", "60FFFFFFFFFE")]
    // FPU
    [InlineData("fmove.d #1.5,fp0", "F23C54003FF8000000000000")]
    [InlineData("fmove.x #-2.25,fp2", "F23C4900C00000009000000000000000")]
    [InlineData("fmove.x fp0,fp1", "F2000080")]
    [InlineData("fadd.l #3,fp2", "F23C412200000003")]
    [InlineData("fsin.x fp1,fp1", "F200048E")]
    [InlineData("fsin.x fp1", "F200048E")]
    [InlineData("fmove.l fp3,d0", "F2006180")]
    [InlineData("fmove.l d1,fpcr", "F2019000")]
    [InlineData("fmove.l fpsr,d0", "F200A800")]
    [InlineData("fbge.w *", "F293FFFE")]
    [InlineData("fdbne d0,*", "F248000EFFFC")]
    [InlineData("fcmp.d 1(pc),fp2", "F23A55380001")]
    // fmovem: rmac gets the lists wrong, these are vasm's (and Motorola's)
    [InlineData("fmovem.x fp0-fp3,-(sp)", "F227E00F")]
    [InlineData("fmovem.x (sp)+,fp0-fp3", "F21FD0F0")]
    [InlineData("fmovem.x fp2/fp7,-(a0)", "F220E084")]
    [InlineData("fmovem.x fp2,(a1)", "F211F020")]
    public void Encodes_like_rmac_and_vasm(string line, string hex)
    {
        Assert.Equal(hex, Hex(Raw("        " + line)));
    }

    [Fact]
    public void Branch_sizes_follow_rmac()
    {
        // A backward branch that fits is short; a forward one is word sized (its target is not known yet)
        Assert.Equal("4E7160FC", Hex(Raw("back:   nop\n        bra back")));
        Assert.Equal("600000024E71", Hex(Raw("        bra next\nnext:   nop")));
        Assert.Equal("60024E714E71", Hex(Raw("        bra.s next\n        nop\nnext:   nop")));
    }

    // ── Directives ───────────────────────────────────────────────────

    [Fact]
    public void Macros_rept_conditionals_and_local_labels()
    {
        var bytes = Raw("""
            COUNT   equ     3
                    macro   push
                    move.\0 \1,-(sp)
                    endm
                    macro   wait
            .w\@:   dbf     \1,.w\@
                    endm
            main:   push.l  d0
                    push.w  #$1234
                    wait    d1
                    rept    COUNT
                    nop
                    endr
                    if      COUNT>2
                    moveq   #1,d7
                    else
                    moveq   #2,d7
                    endc
                    ifnd    NOPE
                    moveq   #3,d7
                    endc
            .loop:  bra.s   .loop
            other:  bra.s   .loop
                    nop
            .loop:  rts
            """);
        Assert.Equal("2F003F3C123451C9FFFE4E714E714E717E017E0360FE60024E714E75", Hex(bytes));
    }

    [Fact]
    public void Data_directives()
    {
        var bytes = Raw("""
            start:  dc.b    "Hi",0
                    even
                    dc.w    end-start,'AB'
                    dc.l    *
                    dcb.w   2,$FFFF
                    dc.s    1.0
                    dc.d    -2.0
                    rsreset
            FIELD_A rs.w    1
            FIELD_B rs.l    2
            SIZE    rs.b    0
                    dc.b    FIELD_A,FIELD_B,SIZE
            end:
            """);
        Assert.Equal("48690000" + "001F4142" + "00000008" + "FFFFFFFF" + "3F800000" + "C000000000000000" + "00020A" + "00", Hex(bytes));
    }

    /// <summary>What a backslash is in quotes: the bytes are those rmac 2.2 gives.</summary>
    [Theory]
    [InlineData("""dc.b "a\nb\tc\rd",0""", "610A6209630D6400")]
    [InlineData("""dc.b "\b\e\f",'\n'""", "081B0C0A")]
    [InlineData("""dc.b "\"Let me in.\"",0""", "224C6574206D6520696E2E2200")]
    [InlineData("""dc.b 'it\'s',"it\'s" ; it's""", "697427736974" + "2773")]
    [InlineData("""dc.b "c:\\d","\\",1""", "633A5C645C01")]
    [InlineData("""dc.b "\!\{" """, "5C5C")]
    [InlineData("""dc.b "a\";b",1 ; "c""", "61223B6201")]                // (the ; is in the string)
    [InlineData("""dc.b "\",",2""", "222C02")]                          // (and so is the comma)
    [InlineData("""dc.w "\n",'\t'+1""", "000A000A")]
    [InlineData("""dc.l 'a\nb'""", "00610A62")]
    [InlineData("""move.b #'\n',d0""", "103C000A")]
    [InlineData("""cmp.b #'\'',d0""", "B03C0027")]
    [InlineData("""cmp.b #'\\',d0""", "B03C005C")]
    [InlineData("""dc.b "a""b",'a''b'""", "612262612762")]              // (a quote twice: ours, rmac has only \")
    public void A_backslash_in_quotes_is_as_rmac_has_it(string line, string hex) =>
        Assert.Equal(hex.Length % 4 == 0 ? hex : hex + "00", Hex(Raw("        " + line)));    // (made even)

    [Fact]
    public void A_backslash_that_means_nothing_is_kept_with_a_warning_and_one_before_the_last_quote_leaves_it_open()
    {
        AssemblyResult Built(string line) =>
            M68kAssembler.AssembleText("        org 0\n        " + line, Path.Combine(Root, "test.s"), new AssemblerOptions { Format = OutputFormat.Raw });
        var r = Built("""dc.b "a\qb",0""");
        Assert.Equal("615C71620000", Hex(r.Output));
        Assert.Contains("\\q", Assert.Single(r.Warnings).Message);
        Assert.Empty(Built("""dc.b "a\nb",0""").Warnings);
        Assert.Contains("closing quote", Assert.Single(Built("""dc.b "a\" """).Errors).Message);
    }

    [Fact]
    public void A_displacement_over_16_bits_works_and_warns_that_rmac_cuts_it()
    {
        AssemblyResult Built(string text) =>
            M68kAssembler.AssembleText("        org 0\n" + text, Path.Combine(Root, "test.s"), new AssemblerOptions { Format = OutputFormat.Raw });
        var far = Built("        lea     40960(a4),a3\n");
        Assert.Empty(far.Errors);
        Assert.Equal("47F40170 0000A000".Replace(" ", ""), Hex(far.Output));                      // the long form
        var w = Assert.Single(far.Warnings);
        Assert.Contains("rmac cuts the displacement 40960 to 16 bits (-24576)", w.Message);
        Assert.Contains("add.l #40960,a4", w.Message);
        Assert.Contains("rmac drops the index's scale (*2)", Assert.Single(Built("        move.w  40000(a0,d1.w*2),d0\n").Warnings).Message);
        Assert.Empty(Built("        move.w  40000(a0,d1.w),d0\n").Warnings);                        // no scale to lose
        Assert.Empty(Built("        lea     32767(a4),a3\n        lea     -32768(a4),a3\n        move.w  -2(a0,d1.w*2),d0\n").Warnings);
    }

    [Fact]
    public void In_a_macro_two_backslashes_are_one_in_its_text()
    {
        Assert.Equal("68656A0A" + "02" + "610A62", Hex(Raw("""
            line    macro
                    dc.b    "\1\\n",\2
                    dc.b    \3
                    endm
                    line    hej,2,"a\nb"
            """)));
    }

    [Fact]
    public void A_program_has_sections_and_relocations()
    {
        var r = M68kAssembler.AssembleText("""
                    text
            start:  lea     table,a0
                    move.l  #start,d0
                    rts
                    data
            table:  dc.l    start,table
                    bss
            buf:    ds.b    100
            """, Path.Combine(Root, "prog.s"));
        Assert.True(r.Success, string.Join("\n", r.Errors));
        var o = r.Output;
        Assert.Equal("601A" + "0000000E" + "00000008" + "00000064", Hex(o[..14]));
        // text: lea table (= $0E),a0; move.l #0,d0; rts. data: 0, $0E
        Assert.Equal("41F90000000E" + "203C00000000" + "4E75" + "00000000" + "0000000E", Hex(o[28..50]));
        // relocations at 2, 8, 14, 18
        Assert.Equal("00000002" + "06" + "06" + "04" + "00", Hex(o[50..]));
    }

    // ── Errors ───────────────────────────────────────────────────────

    [Fact]
    public void Errors_name_the_file_and_line()
    {
        var r = Fails("""
                    nop
                    move.l  missing,d0
                    bogus   d0
                    bra.s   far
                    ds.b    200
            far:    rts
            """);
        Assert.False(r.Success);
        Assert.Contains(r.Errors, e => e.Line == 2 && e.Message.Contains("'missing'"));
        Assert.Contains(r.Errors, e => e.Line == 3 && e.Message.Contains("bogus"));
        Assert.Contains(r.Errors, e => e.Line == 4 && e.Message.Contains("out of range"));
        Assert.All(r.Errors, e => Assert.EndsWith("test.s", e.File));
    }

    [Fact]
    public void Errors_in_includes_and_macros_point_at_the_right_place()
    {
        var files = new Dictionary<string, string>
        {
            [Path.Combine(Root, "main.s")] = "        include \"part.s\"\n        twice\n",
            [Path.Combine(Root, "part.s")] = "        macro   twice\n        moveq   #500,d0\n        endm\n        nop\n        what\n",
        };
        var options = new AssemblerOptions
        {
            ReadFile = p => files.TryGetValue(p, out var s) ? System.Text.Encoding.UTF8.GetBytes(s) : null,
        };
        var r = M68kAssembler.AssembleFile(Path.Combine(Root, "main.s"), options);
        Assert.Contains(r.Errors, e => e.File.EndsWith("part.s") && e.Line == 5);
        Assert.Contains(r.Errors, e => e.File.EndsWith("main.s") && e.Line == 2 && e.Message.Contains("twice"));
    }
}

[Collection(nameof(CpuCollection))]
public class AssembledProgramTests
{
    /// <summary>
    /// rmac encodes "fmovem.x fp0-fp3,-(sp)" as fp4–fp7, so the music interrupt used to
    /// hand back fp4–fp7 in fp0–fp3. The ROM now saves them one by one.
    /// </summary>
    [Fact]
    public void Fpu_registers_survive_the_music_interrupt()
    {
        using var m = new Machine();
        m.LoadRom(SystemRom.Load());
        m.Reset();
        for (var i = 0; i < 3; i++) m.RunFrame();

        var song = SongWriter.Write(TrackerSong.FromJson("""
            { "Speed": 1, "Tempo": 150, "Channels": 4,
              "Instruments": [ { "Wave": "Sine", "Volume": 0.5 } ],
              "Patterns": [ [ "C-4 01 .. ...", "D-4 01 .. ..." ] ] }
            """), _ => null);
        song.CopyTo(m.Bus.Ram, 0x200000);

        var r = M68kAssembler.AssembleText("""
                    org     $100000
                    fmove.l #11,fp0
                    fmove.l #22,fp1
                    fmove.l #33,fp2
                    fmove.l #44,fp3
                    fmove.l #55,fp4
                    lea     $200000,a0
                    moveq   #1,d1
                    moveq   #18,d0                  ; MusicPlay
                    trap    #1
            loop:   fmove.l fp0,d4
                    fmove.l fp1,d5
                    fmove.l fp2,d6
                    fmove.l fp3,d7
                    addq.l  #1,d3
                    bra.s   loop
            """, "fpu.s", new AssemblerOptions { Format = OutputFormat.Raw });
        Assert.True(r.Success, string.Join("\n", r.Errors));
        r.Output.CopyTo(m.Bus.Ram, 0x100000);
        m.Cpu[CpuRegister.PC] = 0x100000;

        for (var i = 0; i < 20; i++) m.RunFrame();
        Assert.True(m.Cpu[CpuRegister.D3] > 1000);
        Assert.Equal(new uint[] { 11, 22, 33, 44 },
            new[] { m.Cpu[CpuRegister.D4], m.Cpu[CpuRegister.D5], m.Cpu[CpuRegister.D6], m.Cpu[CpuRegister.D7] });
    }
}
