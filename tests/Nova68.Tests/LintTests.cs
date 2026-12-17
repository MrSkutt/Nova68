using Nova68.Assembler;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>The warnings the editor shows as code is typed: the assembler's (moveq past 127) and
/// Lint's (D0 read after a ROM call that changes it).</summary>
public class LintTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static AssemblyResult Assemble(string source)
    {
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        return M68kAssembler.AssembleText(source, Path.Combine(Path.GetTempPath(), "lint.s"), options);
    }

    [Fact]
    public void Moveq_past_127_is_assembled_as_rmac_does_and_warned_about()
    {
        var r = Assemble("ROOM equ 128\n        moveq   #ROOM,d1\n        moveq   #127,d2\n        moveq   #-128,d3\n        moveq   #255,d4\n");
        Assert.True(r.Success);
        Assert.Equal([2, 5], r.Warnings.Select(w => w.Line));
        Assert.Contains("#128 becomes -128", r.Warnings[0].Message.Replace('−', '-'));
        var code = r.Output.Skip(28).Take(8).ToArray();                      // (after the program's header)
        Assert.Equal(new byte[] { 0x72, 0x80, 0x74, 0x7F, 0x76, 0x80, 0x78, 0xFF }, code);
    }

    private static readonly HashSet<string> Gives = ["ROM_LOAD", "ROM_OPEN", "ROM_GFXTEXTW"];

    private static int[] Lines(string source) => Lint.Check(source, Gives.Contains).Select(n => n.Line).ToArray();

    [Fact]
    public void D0_read_after_a_ROM_call_that_gives_nothing_back_is_warned_about()
    {
        // What Pulsar and the scroll bars of To Do and Archives once did: D0 kept through a call
        Assert.Equal([5], Lines("""
                    move.l  d4,d0                   ; (its height)
                    moveq   #C,d5
                    rom     ROM_GFXFILL
                    nop
                    move.l  d0,d4
            """));
        Assert.Equal([3], Lines("""
                    rom     ROM_GFXFILL
                    beq.s   .x
                    lea     (a0,d0.w*4),a1
            """));                                              // (on past a branch; as an index, read too)
    }

    [Fact]
    public void An_answer_in_D0_a_D0_written_first_a_label_or_a_call_after_it_is_not_warned_about()
    {
        Assert.Empty(Lines("""
                    rom     ROM_LOAD
                    tst.l   d0
            """));                                              // (an answer: read for it)
        Assert.Empty(Lines("""
                    rom     ROM_GFXFILL
                    moveq   #0,d0
                    move.l  d0,d4
            """));
        Assert.Empty(Lines("""
                    rom     ROM_GFXFILL
                    movem.l (sp)+,d0-d2
                    move.l  d0,d4
            """));
        Assert.Empty(Lines("""
                    rom     ROM_GFXFILL
            .next:  move.l  d0,d4
            """));                                              // (another way comes in at a label)
        Assert.Empty(Lines("""
                    rom     ROM_GFXFILL
                    bsr     work
                    move.l  d0,d4
            """));
        Assert.Empty(Lines("""
                    rom     ROM_GFXFILL
                    movem.l d0/a0,-(sp)                 ; (kept: not a use)
                    move.l  d1, d0
            """));
    }

    [Fact]
    public void The_SDKs_help_holds_a_comment_that_goes_on_under_its_line()
    {
        Assert.True(Directory.Exists(Builder.SdkPath), Builder.SdkPath);
        Assert.Contains("→", CodeHelp.Sdk["ROM_LOADAT"].Text);         // (its answer on the line under it)
        Assert.DoesNotContain("→", CodeHelp.Sdk["ROM_GFXFILL"].Text);
    }
}
