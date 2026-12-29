; The piano roll's notes, part of tracker.s (tracker_arrange.i shows them): several of them chosen and moved, lengthened, copied
; or taken away as one, and the effects that go with a note where it goes.
;
; Which are chosen is told by the rows they start on (rl_on), and is the clip's: another one chosen, and none is. What is done
; with them is done with a list made of them (rl_notes): they are lifted out of the column as it was, and put in it again.

; a note of a list
NT_ROW          equ     0                       ; W  the row it starts on …
NT_LEN          equ     2                       ; W  … and how many it sounds
NT_NOTE         equ     4                       ; B
NT_INST         equ     5                       ; B
NT_VOL          equ     6                       ; B
NT_FX1          equ     8                       ; W  the effects that are its own: their letter and value, 0 none
NT_FX2          equ     10
NT_WAS          equ     12                      ; L  its row's effects as they were, both
NT_SIZE         equ     16

; ── A note's own effects ────────────────────────────────────────────────────

; Whether the effect D0 (its letter and value) is its note's: the slide to it, its accent, its arpeggio … What a row has of the
; song's (its speed, a jump), of the channel's settings and of the curves is the row's → Z set if it is not the note's
fx_own: movem.l d0-d1/a0,-(sp)
        move.w  d0,d1
        lsr.w   #8,d1
        beq.s   .done
        cmp.w   #$3000,d0                       ; (000 is none)
        beq.s   .done
        cmp.b   #'E',d1
        beq.s   .e
        lea     fx_rows,a0
.each:  tst.b   (a0)
        beq.s   .its
        cmp.b   (a0)+,d1
        bne.s   .each
        bra.s   .done
.e:     lsr.w   #4,d0                           ; (E0, E3, E4, E6, E7 and EE are the row's)
        and.w   #15,d0
        move.w  #$40D9,d1
        btst    d0,d1
        beq.s   .its
        moveq   #0,d0
        bra.s   .done
.its:   moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; Whether only a cell's first effect does what the effect D0 does (on the row's ticks, or as its note is struck) → Z set if not
fx_first:
        movem.l d0-d1/a0,-(sp)
        move.w  d0,d1
        lsr.w   #8,d1
        cmp.b   #'K',d1
        bne.s   .noff
        tst.b   d0
        bra.s   .done
.noff:  cmp.b   #'E',d1
        bne.s   .list
        and.w   #$FF,d0
        cmp.w   #$C0,d0                         ; (E9, ED and EC1 – ECF)
        beq.s   .done
        lsr.w   #4,d0
        cmp.w   #9,d0
        beq.s   .yes
        sub.w   #$C,d0
        cmp.w   #1,d0
        bls.s   .yes
        moveq   #0,d0
        bra.s   .done
.list:  lea     fx_ticks,a0
.each:  tst.b   (a0)
        beq.s   .done
        cmp.b   (a0)+,d1
        bne.s   .each
.yes:   moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The effects of the cell A0 that are its note's → D5, D6 (0 none)
own_of: move.l  d0,-(sp)
        moveq   #0,d5
        moveq   #0,d6
        move.l  2(a0),d0
        lsr.l   #8,d0
        bsr     fx_own
        beq.s   .second
        move.w  d0,d5
.second:
        move.l  4(a0),d0
        lsr.l   #8,d0
        bsr     fx_own
        beq.s   .done
        move.w  d0,d6
.done:  move.l  (sp)+,d0
        rts

; The same, and they are taken out of it
own_out:
        bsr.s   own_of
        tst.w   d5
        beq.s   .second
        clr.b   3(a0)
        clr.b   4(a0)
.second:
        tst.w   d6
        beq.s   .done
        clr.b   5(a0)
        clr.b   6(a0)
.done:  rts

; The cell A0 is to have a note with the effects D5 and D6 its own: those of the note there go with that one, the row's stay
own_in: movem.l d0/d5-d6,-(sp)
        move.w  d5,d0
        or.w    d6,d0
        bne.s   .without
        tst.b   (a0)
        ble.s   .put
.without:
        bsr.s   own_out
.put:   movem.l (sp),d0/d5-d6
        move.w  d5,d0
        bsr.s   fx_put
        move.w  d6,d0
        bsr.s   fx_put
        movem.l (sp)+,d0/d5-d6
        rts

; The effect D0 (0 none) in the first column of the cell A0 that is free; one that only a cell's first effect does has the
; row's make room for it. rl_lost: there was none
fx_put: movem.l d0-d2,-(sp)
        tst.w   d0
        beq.s   .done
        move.l  2(a0),d1
        lsr.l   #8,d1
        move.w  d1,d2
        lsr.w   #8,d2
        beq.s   .first
        cmp.w   #$3000,d1
        beq.s   .first
        tst.b   5(a0)
        bne.s   .full
        bsr     fx_first
        beq.s   .second
        exg     d0,d1
        bsr     fx_first
        exg     d0,d1
        bne.s   .full
        move.b  3(a0),5(a0)
        move.b  4(a0),6(a0)
.first: move.b  d0,4(a0)
        lsr.w   #8,d0
        move.b  d0,3(a0)
        bra.s   .done
.second:
        move.b  d0,6(a0)
        lsr.w   #8,d0
        move.b  d0,5(a0)
        bra.s   .done
.full:  move.w  #1,rl_lost
.done:  movem.l (sp)+,d0-d2
        rts

; ── Which are chosen ────────────────────────────────────────────────────────

; None
sel_none:
        movem.l d0/a0,-(sp)
        clr.w   rl_nudge
        lea     rl_on,a0
        moveq   #(256/4)-1,d0
.each:  clr.l   (a0)+
        dbf     d0,.each
        movem.l (sp)+,d0/a0
        rts

; A list of the chosen notes of the clip shown → rl_notes, A2 its column, D0 how many (Z set: none)
chosen_notes:
        bsr     arr_layout
        bsr     col_base
        movem.l d1/a0-a1/a3,-(sp)
        lea     rl_notes,a1
        lea     rl_on,a3
        clr.w   rl_n
        moveq   #0,d0
.each:  tst.b   (a3)
        beq.s   .next
        cmp.w   ar_rows,d0
        bhs.s   .gone
        bsr     note_cell
        tst.b   (a0)
        ble.s   .gone
        bsr.s   note_take
        bra.s   .next
.gone:  clr.b   (a3)                            ; (there is no note there any more)
.next:  addq.l  #1,a3
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .each
        moveq   #0,d0
        move.w  rl_n,d0
        movem.l (sp)+,d1/a0-a1/a3
        rts

; The note on row D0 of the column A2 put last in the list rl_notes (at A1, moved on)
note_take:
        movem.l d2/d5-d6/a0,-(sp)
        bsr     note_cell
        bsr     note_end
        sub.w   d0,d2
        move.w  d0,NT_ROW(a1)
        move.w  d2,NT_LEN(a1)
        move.b  (a0),NT_NOTE(a1)
        move.b  1(a0),NT_INST(a1)
        move.b  2(a0),NT_VOL(a1)
        bsr     own_of
        move.w  d5,NT_FX1(a1)
        move.w  d6,NT_FX2(a1)
        move.b  3(a0),NT_WAS(a1)
        move.b  4(a0),NT_WAS+1(a1)
        move.b  5(a0),NT_WAS+2(a1)
        move.b  6(a0),NT_WAS+3(a1)
        lea     NT_SIZE(a1),a1
        addq.w  #1,rl_n
        movem.l (sp)+,d2/d5-d6/a0
        rts

; How many there are said: "3 notes chosen" (D0 how many, A0 what of them)
notes_say:
        movem.l d1/a0-a1,-(sp)
        clr.l   msg
        tst.w   d0
        beq.s   .done
        move.l  a0,-(sp)
        lea     rl_says,a1
        moveq   #1,d1
        bsr     decimal
        lea     txt_note,a0
        cmp.w   #1,d0
        beq.s   .one
        lea     txt_notes,a0
.one:   bsr     append
        move.l  (sp)+,a0
        bsr     append
        clr.b   (a1)
        move.l  #rl_says,msg
.done:  movem.l (sp)+,d1/a0-a1
        rts

; The same of those chosen now
chosen_say:
        bsr     chosen_notes
        lea     txt_chosen,a0
        bra.s   notes_say

; A press on the note at row D0 with Cmd: chosen, or not any more
note_toggle:
        clr.w   rl_nudge
        lea     rl_on,a0
        not.b   (a0,d0.w)
        bsr.s   chosen_say
        bra     redraw

; A press on an empty place (D1 its row, D3 its note) with Cmd or Shift: a band from there chooses the notes it touches (with
; both held besides those chosen already)
band_press:
        move.w  d1,bd_row
        move.w  d1,bd_row2
        move.w  d3,bd_note
        move.w  d3,bd_note2
        and.w   #MOD_CMD|MOD_SHIFT,d4
        cmp.w   #MOD_CMD|MOD_SHIFT,d4
        beq.s   .more
        bsr     sel_none
.more:  lea     rl_on,a0
        lea     rl_on0,a1
        moveq   #(256/4)-1,d0
.each:  move.l  (a0)+,(a1)+
        dbf     d0,.each
        clr.l   msg
        move.w  #2,dc_held
        move.w  #DR_BAND,dragging
        bra     redraw

; The band drawn on to row D0 and note D2
band_drag:
        cmp.w   bd_row2,d0
        bne.s   .moved
        cmp.w   bd_note2,d2
        beq     none
.moved: move.w  d0,bd_row2
        move.w  d2,bd_note2
        bsr.s   band_sides
        lea     rl_on,a1
        lea     rl_on0,a3
        moveq   #0,d0
.each:  move.b  (a3)+,d5                        ; (chosen before)
        cmp.w   ar_rows,d0
        bhs.s   .next
        bsr     note_cell
        moveq   #0,d6
        move.b  (a0),d6
        ble.s   .next
        cmp.w   d3,d6
        blo.s   .next
        cmp.w   d4,d6
        bhi.s   .next
        cmp.w   d2,d0
        bhi.s   .next
        move.w  d2,d7
        bsr     note_end
        exg     d2,d7
        cmp.w   d1,d7
        bls.s   .next
        moveq   #-1,d5
.next:  move.b  d5,(a1)+
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .each
        bra     redraw

; The band's rows → D1 to D2, its notes → D3 to D4
band_sides:
        moveq   #0,d1
        move.w  bd_row,d1
        moveq   #0,d2
        move.w  bd_row2,d2
        cmp.w   d1,d2
        bhs.s   .rows
        exg     d1,d2
.rows:  moveq   #0,d3
        move.w  bd_note,d3
        moveq   #0,d4
        move.w  bd_note2,d4
        cmp.w   d3,d4
        bhs.s   .notes
        exg     d3,d4
.notes: rts

; ── What is done with them ──────────────────────────────────────────────────

; Cmd+A: all of the clip's
choose_all:
        bsr     arr_layout
        bsr     sel_none
        lea     rl_on,a0
        move.w  ar_rows,d0
        subq.w  #1,d0
.each:  st      (a0)+                           ; (chosen_notes leaves out the rows without one)
        dbf     d0,.each
        bsr     chosen_say
        bra     redraw

; How far the notes of rl_notes can go, all of them: rl_by0 to rl_by1 rows, rl_up0 to rl_up1 semitones
notes_room:
        movem.l d0-d5/a1,-(sp)
        lea     rl_notes,a1
        move.w  #255,d1
        moveq   #0,d2
        move.w  #255,d3
        moveq   #0,d4
        move.w  rl_n,d5
        subq.w  #1,d5
.each:  move.w  NT_ROW(a1),d0
        cmp.w   d1,d0
        bhs.s   .last
        move.w  d0,d1
.last:  cmp.w   d2,d0
        bls.s   .low
        move.w  d0,d2
.low:   moveq   #0,d0
        move.b  NT_NOTE(a1),d0
        cmp.w   d3,d0
        bhs.s   .high
        move.w  d0,d3
.high:  cmp.w   d4,d0
        bls.s   .next
        move.w  d0,d4
.next:  lea     NT_SIZE(a1),a1
        dbf     d5,.each
        neg.w   d1
        move.w  d1,rl_by0
        move.w  ar_rows,d0
        subq.w  #1,d0
        sub.w   d2,d0
        move.w  d0,rl_by1
        moveq   #NOTE_LOW,d0
        sub.w   d3,d0
        ble.s   .down                           ; (one is lower than the roll goes: it stays there)
        moveq   #0,d0
.down:  move.w  d0,rl_up0
        moveq   #NOTE_TOP,d0
        sub.w   d4,d0
        bpl.s   .up
        moveq   #0,d0
.up:    move.w  d0,rl_up1
        movem.l (sp)+,d0-d5/a1
        rts

; The notes of rl_notes taken out of the column A2, where they were
notes_lift:
        movem.l d0/d2-d3/a1,-(sp)
        lea     rl_notes,a1
        move.w  rl_n,d3
        subq.w  #1,d3
        bmi.s   .done
.each:  moveq   #0,d0
        move.w  NT_ROW(a1),d0
        moveq   #0,d2
        move.w  NT_LEN(a1),d2
        add.w   d0,d2
        bsr     note_lift
        lea     NT_SIZE(a1),a1
        dbf     d3,.each
.done:  movem.l (sp)+,d0/d2-d3/a1
        rts

; They are put in it, rl_by rows on, rl_up semitones up and rl_more rows longer (a row at least). With rl_set they are the chosen
; ones, there now; with rl_stay they are back on their own rows, whose effects are as they were
notes_put:
        movem.l d0-d4/d7/a0/a3,-(sp)
        clr.w   rl_lost
        tst.w   rl_set
        beq.s   .kept
        bsr     sel_none
.kept:  lea     rl_notes,a3
        move.w  rl_n,d7
        subq.w  #1,d7
        bmi     .done
.each:  moveq   #0,d0
        move.w  NT_ROW(a3),d0
        add.w   rl_by,d0
        cmp.w   ar_rows,d0
        bhs.s   .next
        move.w  NT_LEN(a3),d1
        add.w   rl_more,d1
        bgt.s   .long
        moveq   #1,d1
.long:  moveq   #0,d2
        move.b  NT_NOTE(a3),d2
        add.w   rl_up,d2
        move.b  NT_INST(a3),d3
        move.b  NT_VOL(a3),d4
        move.w  NT_FX1(a3),np_fx1
        move.w  NT_FX2(a3),np_fx2
        bsr     note_put
        tst.w   rl_stay
        beq.s   .put
        bsr     note_cell
        move.b  NT_WAS(a3),3(a0)
        move.b  NT_WAS+1(a3),4(a0)
        move.b  NT_WAS+2(a3),5(a0)
        move.b  NT_WAS+3(a3),6(a0)
.put:   tst.w   rl_set
        beq.s   .next
        lea     rl_on,a0
        st      (a0,d0.w)
.next:  lea     NT_SIZE(a3),a3
        dbf     d7,.each
.done:  tst.w   rl_stay
        bne.s   .room
        tst.w   rl_lost
        beq.s   .room
        move.l  #txt_fx_lost,msg
.room:  movem.l (sp)+,d0-d4/d7/a0/a3
        rts

; The chosen ones moved D1 rows on and D2 semitones up, as far as all of them have room for: an arrow. One after another of them
; is one step to undo
notes_nudge:
        bsr     notes_room
        lea     rl_by0,a0
        cmp.w   (a0)+,d1
        bge.s   .from
        move.w  rl_by0,d1
.from:  cmp.w   (a0)+,d1
        ble.s   .to
        move.w  rl_by1,d1
.to:    cmp.w   (a0)+,d2
        bge.s   .low
        move.w  rl_up0,d2
.low:   cmp.w   (a0)+,d2
        ble.s   .high
        move.w  rl_up1,d2
.high:  move.w  d1,d0
        or.w    d2,d0
        beq     none
        tst.w   rl_nudge
        bne.s   .step
        bsr     roll_keep
.step:  bsr     changed
        move.w  d1,rl_by
        move.w  d2,rl_up
        clr.w   rl_more
        move.w  #1,rl_set
        tst.w   d1
        seq     d0
        ext.w   d0
        move.w  d0,rl_stay
        bsr     notes_lift
        bsr     notes_put
        move.w  #1,rl_nudge
        lea     rl_notes,a1                     ; the cursor with the first of them, and it heard on another key
        move.w  NT_ROW(a1),d0
        add.w   d1,d0
        move.w  d0,row
        tst.w   d2
        beq.s   .heard
        moveq   #0,d0
        move.b  NT_NOTE(a1),d0
        add.w   d2,d0
        move.w  d0,rl_note
        move.b  NT_INST(a1),d0
        and.w   #$FF,d0
        move.w  d0,rl_inst
        bsr     roll_hear
.heard: bsr     roll_heard
        bra     redraw

; The chosen ones (a list of them made) taken away
notes_erase:
        bsr     roll_keep
        bsr.s   notes_gone
        bra     redraw
notes_gone:
        bsr     notes_lift
        bsr     sel_none
        bra     roll_heard

; Cmd+C, Cmd+X: the chosen ones, or with none chosen the one sounding at the cursor's row, kept to be put elsewhere
copy_notes:
        bsr.s   notes_copy
        beq     none
        move.w  rl_nclip,d0
        lea     txt_copied2,a0
        bsr     notes_say
        bra     redraw
cut_notes:
        bsr.s   notes_copy
        beq     none
        bsr     roll_keep
        bsr.s   notes_gone
        move.w  rl_nclip,d0
        lea     txt_cut,a0
        bsr     notes_say
        bra     redraw
; → Z set: there is none
notes_copy:
        bsr     chosen_notes
        bne.s   .some
        move.w  row,d0
        cmp.w   ar_rows,d0
        bhs.s   .none
        bsr     note_at
        bmi.s   .none
        lea     rl_notes,a1
        bsr     note_take
.some:  move.w  rl_n,d0
        move.w  d0,rl_nclip
        lea     rl_notes,a0                     ; (their rows counted from the first's)
        lea     rl_clip,a1
        move.w  NT_ROW(a0),d1
        subq.w  #1,d0
.each:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        sub.w   d1,NT_ROW-NT_SIZE(a1)
        dbf     d0,.each
        moveq   #1,d0
        rts
.none:  moveq   #0,d0
        rts

; Cmd+V when notes were copied last: put from the cursor's row on, in its channel, and chosen (what is after the last row is not)
paste_notes:
        bsr     arr_layout
        move.w  row,d2
        cmp.w   ar_rows,d2
        bhs     none
        bsr     col_base
        bsr     roll_keep
        lea     rl_clip,a0
        lea     rl_notes,a1
        move.w  rl_nclip,d0
        move.w  d0,rl_n
        subq.w  #1,d0
.each:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        dbf     d0,.each
        move.w  d2,rl_by
        clr.w   rl_stay
        clr.w   rl_up
        clr.w   rl_more
        move.w  #1,rl_set
        bsr     notes_put
        bsr     roll_heard
        clr.w   sel_on
        bra     redraw

fx_rows:
        dc.b    "GHI8PFBDSVW",0                 ; the row's effects, not its note's
fx_ticks:
        dc.b    "01234567AJPRTW",0              ; those only a cell's first effect does
txt_note:
        dc.b    " note ",0
txt_notes:
        dc.b    " notes ",0
txt_chosen:
        dc.b    "chosen",0
txt_copied2:
        dc.b    "copied",0
txt_cut:
        dc.b    "cut",0
txt_fx_lost:
        dc.b    "An effect of a note's had no room there",0
        even
