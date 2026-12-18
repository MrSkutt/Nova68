using Nova68.Assembler;
using Nova68.Editor;

namespace Nova68.Tests;

/// <summary>Edit → Align Columns: assembler put in Devpac's columns, nothing but the space between the parts changed.</summary>
public class AsmColumnsTests
{
    private static string Root()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root!.FullName, "Nova68.slnx"))) root = root.Parent;
        return root.FullName;
    }

    private static string Align(string text) => string.Join("\n", AsmColumns.Align(text.Split('\n')));

    [Fact]
    public void Code_goes_in_columns_8_16_and_its_comments_where_most_are()
    {
        const string messy = """
            start: moveq #0,d0 ; clear it
              move.l   d0,d1         ; copy
            .loop:     addq.l #1,d0
            	bra.s	.loop	; round
                    rts
            """;
        const string tidy = """
            start:  moveq   #0,d0                   ; clear it
                    move.l  d0,d1                   ; copy
            .loop:  addq.l  #1,d0
                    bra.s   .loop                   ; round
                    rts
            """;
        Assert.Equal(tidy, Align(messy));
        Assert.Equal(tidy, Align(tidy));                                // (aligned already: nothing more)
    }

    [Fact]
    public void A_longer_label_or_instruction_pushes_its_line_on_to_the_next_eighth()
    {
        Assert.Equal(string.Join("\n",
            "in_sight_x:     move.l  d0,d1",
            "        ftentox.x       fp1,fp1",
            "        move.l  #VERY_LONG_NAME_INDEED+(OTHER*4),d0 ; past the column",
            "        nop".PadRight(40) + "; here"), Align("""
            in_sight_x: move.l d0,d1
                    ftentox.x fp1,fp1
                    move.l  #VERY_LONG_NAME_INDEED+(OTHER*4),d0 ; past the column
                    nop     ; here
            """));
    }

    [Fact]
    public void Equates_and_data_are_blocks_at_the_column_nearly_all_need()
    {
        // Equates at 16; data at the column of most of its labels, a much longer one further on
        Assert.Equal("""
            W               equ     624
            SLIDER_STEP     equ     4
            txt_a:          dc.b    "Open",0
            txt_save:       dc.b    "Save",0
            txt_choose:     dc.b    "Choose",0
                            dc.b    "more",0
            txt_cancel:     dc.b    "Cancel",0
            txt_open_a_folder:      dc.b    "Open a folder",0
            txt_b:          dc.b    "B",0
            txt_c:          dc.b    "C",0
            txt_d:          dc.b    "D",0
            txt_e:          dc.b    "E",0
            """, Align("""
            W equ 624
            SLIDER_STEP equ 4
            txt_a: dc.b "Open",0
            txt_save: dc.b "Save",0
            txt_choose: dc.b "Choose",0
                dc.b "more",0
            txt_cancel: dc.b "Cancel",0
            txt_open_a_folder: dc.b "Open a folder",0
            txt_b: dc.b "B",0
            txt_c: dc.b "C",0
            txt_d: dc.b "D",0
            txt_e: dc.b "E",0
            """));
    }

    [Fact]
    public void A_block_in_one_column_already_stays_there()
    {
        const string variables = """
            TYPE_MAX    equ     32
            rep_key:    ds.w    1                           ; the key held
            type_buf:   ds.b    TYPE_MAX
            ; the submenu
            sub_open:   ds.w    1                           ; its item
            """;
        Assert.Equal(variables, Align(variables));
    }

    [Fact]
    public void Tabs_stay_tabs_and_what_is_not_understood_stays_as_it_is()
    {
        Assert.Equal("loop:\tmove.l\td0,d1\t\t\t; a\n\tdbf\td7,loop\t\t\t; b", Align("loop: move.l\td0,d1 ; a\n\tdbf d7,loop\t; b"));
        const string kept = """
            ; a comment line, and one indented
                    ; (indented)
            X=5
            label:
                    dc.b    "a ; b  c",0                    ; the ; in quotes is the text's
            """;
        Assert.Equal(kept, Align(kept));
    }

    [Fact]
    public void Stretches_between_blank_lines_keep_their_own_comment_columns()
    {
        const string two = """
                    move.l  d0,d1                   ; at 40 here
                    rts                             ; …

                    move.l  d0,d1                           ; at 48 here
                    rts
            """;
        Assert.Equal(two, Align(two));
    }

    [Theory]
    [InlineData("HD/system/apps/sfx.s")]
    [InlineData("HD/system/apps/paint.s")]
    [InlineData("HD/system/apps/tracker.s")]
    [InlineData("HD/system/novaos.s")]
    [InlineData("HD/examples/asm/raster/raster.s")]
    public void A_program_aligned_assembles_to_the_same_bytes_and_aligning_again_changes_nothing(string file)
    {
        var path = Path.Combine(Root(), file);
        var text = File.ReadAllText(path).Replace("\r", "");
        var aligned = Align(text);
        Assert.Equal(aligned, Align(aligned));
        Assert.Equal(text.Where(c => !char.IsWhiteSpace(c)), aligned.Where(c => !char.IsWhiteSpace(c)));
        var options = new AssemblerOptions();
        options.IncludePaths.Add(Path.Combine(Root(), "sdk"));
        var before = M68kAssembler.AssembleText(text, path, options);
        var after = M68kAssembler.AssembleText(aligned, path, options);
        Assert.True(before.Success, string.Join("\n", before.Errors));
        Assert.True(after.Success, string.Join("\n", after.Errors));
        Assert.Equal(before.Output, after.Output);
    }
}
