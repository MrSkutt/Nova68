using System.Buffers.Binary;
using Nova68.Assembler;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>rmac computes an expression from left to right, without precedence: the assembler warns
/// where that gives another value than its own (C-like) precedence, says how rmac reads it and how to
/// write it for both, and the editor's Edit → Add rmac's Brackets writes it so.</summary>
public class RmacOrderTests
{
    private static AssemblyResult Assemble(string source, string path = "order.s")
    {
        var options = new AssemblerOptions { Format = OutputFormat.Raw };
        return M68kAssembler.AssembleText(source, Path.Combine(Path.GetTempPath(), path), options);
    }

    private static uint[] Longs(AssemblyResult r) =>
        Enumerable.Range(0, r.Output.Length / 4).Select(i => BinaryPrimitives.ReadUInt32BigEndian(r.Output.AsSpan(i * 4))).ToArray();

    private static string Source(params string[] expressions) =>
        "        org     0\nSYM     equ     $100\nTWO     equ     2\n" + string.Concat(expressions.Select(e => $"        dc.l    {e}\n"));

    // What rmac 2.x gives (rmac -fr), each beside what the assembler here gives: the same where rmac's
    // order groups it as the precedence does, otherwise warned about
    public static TheoryData<string, uint, uint> Expressions => new()
    {
        { "2+3*4", 20, 14 },
        { "SYM+64*4", 0x500, 0x200 },
        { "1|2<<4", 0x30, 0x21 },
        { "SYM*2+TWO*3", 0x606, 0x206 },
        { "-SYM+2*4", 0xFFFFFC08, 0xFFFFFF08 },
        { "1<<2+1", 5, 8 },
        { "1+7%4", 0, 4 },
        { "(SYM+1*2)", 0x202, 0x102 },
        { "64*4+SYM", 0x200, 0x200 },
        { "SYM-2-1", 0xFD, 0xFD },
        { "SYM&$F0|1", 1, 1 },
        { "SYM+(64*4)", 0x200, 0x200 },
    };

    [Theory]
    [MemberData(nameof(Expressions))]
    public void An_expression_rmac_computes_otherwise_is_warned_about_with_how_it_reads_and_is_written(string expression, uint rmac, uint here)
    {
        var r = Assemble(Source(expression));
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Equal(here, Longs(r)[0]);
        if (rmac == here)
        {
            Assert.Empty(r.Warnings);
            return;
        }
        var warning = Assert.Single(r.Warnings);
        Assert.Equal(4, warning.Line);
        Assert.StartsWith($"rmac reads {expression} from left to right, as ", warning.Message);
        Assert.Equal(expression, warning.Fix!.Text);

        // as rmac reads it: what rmac gives; as it is to be written: what is given here, and no warning
        var reads = warning.Message.Split(", as ")[1].Split(": write ")[0];
        var both = Assemble(Source(reads, warning.Fix.Replacement));
        Assert.Equal([rmac, here], Longs(both));
        Assert.Empty(both.Warnings);
    }

    [Fact]
    public void Each_part_rmac_would_not_compute_first_is_put_in_brackets()
    {
        var r = Assemble(Source("SYM|2+3<<1*4", "-(SYM+1*2)*3", "SYM*2+TWO*3-1"));
        Assert.Equal(["SYM|(2+3<<(1*4))", "-(SYM+(1*2))*3", "SYM*2+(TWO*3)-1"], r.Warnings.Select(w => w.Fix!.Replacement));
        Assert.Contains("as ((SYM|2)+3<<1)*4:", r.Warnings[0].Message);
        Assert.Contains("as -((SYM+1)*2)*3:", r.Warnings[1].Message);
    }

    [Fact]
    public void Operands_and_register_lists_are_not_taken_for_expressions()
    {
        var options = new AssemblerOptions();
        var r = M68kAssembler.AssembleText("""
            ROOM    equ     4
                    text
                    movem.l d0-d7/a0-a6,-(sp)
                    move.w  ROOM*2(a0,d1.w),d2
                    lea     ROOM*2+4(a0),a1
                    move.l  #ROOM<<2|1,d0
                    rts
            """, Path.Combine(Path.GetTempPath(), "ops.s"), options);
        Assert.True(r.Success, string.Join("\n", r.Errors));
        Assert.Empty(r.Warnings);
    }

    [Fact]
    public void The_warnings_are_given_with_errors_too_so_the_editor_shows_them_as_it_is_typed()
    {
        var r = Assemble(Source("SYM+64*4") + "        nosuch  d0\n");
        Assert.False(r.Success);
        Assert.Equal([4], r.Warnings.Select(w => w.Line));
    }

    [Fact]
    public void Add_rmacs_brackets_writes_them_in_the_lines_and_the_program_is_the_same()
    {
        const string source = """
                    org     0
            SYM     equ     $100
                    dc.l    SYM+64*4,SYM+64*4       ; SYM+64*4 in a comment stays
                    move.w  SYM+2*4.w,d0
                    lea     4+2*3(a0),a1
            NAME    equ     SYM|2<<4
                    dc.l    SYM*2+64                ; (computed alike)
            """;
        var before = Assemble(source, "brackets.s");
        Assert.True(before.Success, string.Join("\n", before.Errors));
        var path = Path.Combine(Path.GetTempPath(), "brackets.s");
        var fixes = RmacBrackets.Of(before, path);
        Assert.Equal([3, 4, 5, 6], fixes.Keys.Order());

        var lines = source.Split('\n');
        foreach (var (n, list) in fixes)
            lines[n - 1] = RmacBrackets.Line(lines[n - 1], list) ?? lines[n - 1];
        Assert.Equal("        dc.l    SYM+(64*4),SYM+(64*4)       ; SYM+64*4 in a comment stays", lines[2]);
        Assert.Equal("        move.w  SYM+(2*4).w,d0", lines[3]);
        Assert.Equal("        lea     4+(2*3)(a0),a1", lines[4]);
        Assert.Equal("NAME    equ     SYM|(2<<4)", lines[5]);

        var after = Assemble(string.Join('\n', lines), "brackets.s");
        Assert.Empty(after.Warnings);
        Assert.Equal(before.Output, after.Output);
        Assert.Null(RmacBrackets.Line("        dc.l    XSYM+64*4,SYM+64*40", [new TextFix("SYM+64*4", "SYM+(64*4)")]));   // (part of others)
    }
}
