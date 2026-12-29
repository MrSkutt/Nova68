; The curves under the piano roll, part of tracker.s (tracker_arrange.i shows them): the values the clip's rows set, over the same
; rows. Five of them: the volume (its column, or C), the filter's cut-off and resonance (G, H), the pulse wave's width (I) and the
; place between the speakers (8). A value lasts to the next one, a volume to the next note too; from a row's G, H or I to the next
; row's the player glides. A name at the left pressed: its curve alone, and it can be drawn then, with Shift as a straight line;
; dragged with Alt values are taken away, and one with the right button.

CU_KINDS        equ     5
CU_ROW          equ     9                       ; a name's row
CU_H            equ     (CU_KINDS*CU_ROW)+2     ; all of it
CU_TOP          equ     4                       ; the highest value …
CU_IN           equ     CU_H-CU_TOP-3           ; … so far over 0
CU_ASIS         equ     10                      ; so many keys at least are left over them, or they are not shown …
CU_LEAST        equ     6                       ; … when they were asked for
DR_CURVE        equ     10                      ; a curve being drawn (dragging)
C_NOROOM        equ     106                     ; the rows with no room for one (the palette's cube: 1, 0, 0)

; ── A cell's values ─────────────────────────────────────────────────────────

; The value of the kind D7 the cell A0 sets → D0 (−1: none; the flags as it)
cu_value:
        movem.l d1/a1,-(sp)
        lea     cu_letters,a1
        move.b  (a1,d7.w),d1
        moveq   #0,d0
        move.b  4(a0),d0
        cmp.b   3(a0),d1
        beq.s   .most
        move.b  6(a0),d0
        cmp.b   5(a0),d1
        beq.s   .most
        moveq   #-1,d0
        tst.w   d7
        bne.s   .done
        cmp.b   #$FF,2(a0)
        beq.s   .done
        moveq   #0,d0
        move.b  2(a0),d0
.most:  tst.w   d7
        bne.s   .done
        cmp.w   #64,d0
        bls.s   .done
        moveq   #64,d0
.done:  movem.l (sp)+,d1/a1
        tst.l   d0
        rts

; The cell A0 is to set the value D0 of the kind D7: in the effect that does already, the volume's column, or else an effect that is
; free. With cu_dry only told → Z set: it has no room for it
cu_set: movem.l d1/a1,-(sp)
        lea     cu_letters,a1
        move.b  (a1,d7.w),d1
        lea     3(a0),a1
        cmp.b   (a1),d1
        beq.s   .put
        addq.l  #2,a1
        cmp.b   (a1),d1
        beq.s   .put
        tst.w   d7
        beq.s   .volume
        subq.l  #2,a1
        bsr.s   .free
        beq.s   .put
        addq.l  #2,a1
        bsr.s   .free
        beq.s   .put
        moveq   #0,d1
        bra.s   .done
.volume:
        tst.w   cu_dry
        bne.s   .did
        move.b  d0,2(a0)
        bra.s   .did
.put:   tst.w   cu_dry
        bne.s   .did
        move.b  d1,(a1)
        move.b  d0,1(a1)
.did:   moveq   #1,d1
.done:  movem.l (sp)+,d1/a1
        rts
.free:  tst.b   (a1)                            ; (none, or 000)
        beq.s   .is
        cmp.b   #'0',(a1)
        bne.s   .is
        tst.b   1(a1)
.is:    rts

; It sets none any more
cu_clear:
        movem.l d1/a1,-(sp)
        lea     cu_letters,a1
        move.b  (a1,d7.w),d1
        cmp.b   3(a0),d1
        bne.s   .second
        clr.b   3(a0)
        clr.b   4(a0)
.second:
        cmp.b   5(a0),d1
        bne.s   .volume
        clr.b   5(a0)
        clr.b   6(a0)
.volume:
        tst.w   d7
        bne.s   .done
        move.b  #$FF,2(a0)
.done:  movem.l (sp)+,d1/a1
        rts

; A line of the kind D7 in the column A2, from the value D1 at row D0 to D3 at row D2: each row after the first (or that one, if it
; is the only one) has its value on it, or with D3 −1 none → D4 how many rows it changes; with cu_dry it is only counted
cu_line:
        movem.l d0-d3/d5-d6/a0,-(sp)
        move.w  d0,cu_r0
        move.w  d1,cu_v0
        move.w  d3,cu_v1
        moveq   #0,d4
        moveq   #0,d5                           ; how many rows on, and which way
        move.w  d2,d5
        moveq   #1,d6
        sub.w   d0,d5
        bpl.s   .way
        neg.w   d5
        moveq   #-1,d6
.way:   moveq   #0,d1
        tst.w   d5
        beq.s   .each
        moveq   #1,d1
.each:  move.w  d1,d0
        muls.w  d6,d0
        add.w   cu_r0,d0
        bsr     note_cell
        moveq   #0,d2
        move.w  cu_v1,d2
        bmi.s   .wipe
        tst.w   d5
        beq.s   .value
        sub.w   cu_v0,d2                        ; (to the nearest; never less than 0)
        muls.w  d1,d2
        move.w  cu_v0,d3
        mulu.w  d5,d3
        add.l   d3,d2
        add.l   d2,d2
        add.l   d5,d2
        move.w  d5,d3
        add.w   d3,d3
        divu.w  d3,d2
        and.l   #$FFFF,d2
.value: bsr     cu_value
        cmp.l   d2,d0
        beq.s   .next
        move.l  d2,d0
        bsr     cu_set
        beq.s   .next
        addq.w  #1,d4
        bra.s   .next
.wipe:  bsr     cu_value
        bmi.s   .next
        addq.w  #1,d4
        tst.w   cu_dry
        bne.s   .next
        bsr     cu_clear
.next:  addq.w  #1,d1
        cmp.w   d5,d1
        bls.s   .each
        movem.l (sp)+,d0-d3/d5-d6/a0
        rts

; (none and redraw, near enough to branch to)
cu_none:
        moveq   #0,d0
        rts
cu_redraw:
        moveq   #APP_REDRAW,d0
        rts

; ── Pressed, and drawn ──────────────────────────────────────────────────────

; Cmd+K, its menu's Curves: shown under the roll, or not
curves_toggle:
        clr.w   cu_only
        moveq   #2,d0
        cmp.w   #VIEW_ARR,view                  ; (from another page: that page first)
        bne.s   .page
        bsr     arr_layout
        tst.w   cu_y
        beq.s   .show
        moveq   #1,d0
        move.w  d0,cu_mode
        bra     cu_redraw
.show:  move.w  d0,cu_mode
        clr.l   msg
        bsr     arr_layout
        tst.w   cu_y
        bne     cu_redraw
        move.l  #txt_cu_low,msg
        bra     cu_redraw
.page:  move.w  d0,cu_mode
        bra     toggle_arr

; A press on them (D5, D6; D4 the keys held)
curves_press:
        clr.l   msg
        cmp.l   #AR_X,d5
        bge.s   .rows
        moveq   #0,d0                           ; a name: its curve alone, or all of them again
        move.w  d6,d0
        sub.w   cu_y,d0
        subq.w  #1,d0
        bmi     cu_none
        divu.w  #CU_ROW,d0
        and.l   #$FFFF,d0
        cmp.w   #CU_KINDS,d0
        bhs     cu_none
        addq.w  #1,d0
        cmp.w   cu_only,d0
        bne.s   .one
        moveq   #0,d0
.one:   move.w  d0,cu_only
        bra     cu_redraw
.rows:  move.l  d5,d0
        sub.l   #AR_X,d0
        divu.w  ar_rw,d0
        and.l   #$FFFF,d0
        cmp.w   ar_rows,d0
        bhs     cu_none
        move.w  d0,row
        move.l  d0,d2
        tst.w   cu_only
        bne.s   .draws
        move.l  #txt_cu_name,msg
        bra     cu_redraw
.draws: tst.w   edit
        beq     cu_redraw
        bsr     col_base
        clr.w   cu_kept
        clr.w   cu_straight
        clr.w   cu_wipe
        move.w  d4,d0
        and.w   #MOD_ALT|MOD_RIGHT,d0
        beq.s   .value
        move.w  #1,cu_wipe
.value: bsr     cu_at                           ; → D3
        move.w  d2,cu_from                      ; from here …
        move.w  d3,cu_fromval
        tst.w   cu_wipe
        bne.s   .goes
        btst    #0,d4
        beq.s   .goes
        move.w  #1,cu_straight                  ; … or with Shift straight from the value set last, if it is this clip's
        bsr     roll_copy
        move.l  rl_for,d0
        cmp.l   cu_lastfor,d0
        bne.s   .goes
        move.w  cu_only,d0
        cmp.w   cu_lastkind,d0
        bne.s   .goes
        move.w  cu_lastrow,cu_from
        move.w  cu_lastval,cu_fromval
.goes:  btst    #5,d4                           ; (the right button is not followed: that row only)
        bne.s   .there
        move.w  #DR_CURVE,dragging
.there: bsr     curve_to
        bra     cu_redraw

; Dragged on (D1, D2 where the pointer is)
curve_drag:
        move.l  d1,d0
        move.l  d2,d6
        bsr     col_base
        moveq   #0,d2
        sub.l   #AR_X,d0
        bmi.s   .row
        divu.w  ar_rw,d0
        move.w  d0,d2
        cmp.w   ar_rows,d2
        blo.s   .row
        move.w  ar_rows,d2
        subq.w  #1,d2
.row:   bsr.s   cu_at
        cmp.w   row,d2
        bne.s   .goes
        cmp.w   cu_now,d3
        beq     cu_none
.goes:  move.w  d2,row
        bsr.s   curve_to
        bra     cu_redraw

; The value where the pointer is (D6 its y) → D3, −1 when values are taken away
cu_at:  moveq   #-1,d3
        tst.w   cu_wipe
        bne.s   .done
        moveq   #CU_TOP+CU_IN,d3
        add.w   cu_y,d3
        sub.w   d6,d3
        bpl.s   .low
        moveq   #0,d3
.low:   cmp.w   #CU_IN,d3
        bls.s   .high
        moveq   #CU_IN,d3
.high:  cmp.w   #1,cu_only                      ; (the volume's: 0 – 64)
        bne.s   .wide
        lsl.w   #6,d3
        bra.s   .part
.wide:  mulu.w  #255,d3
.part:  add.l   #CU_IN/2,d3
        divu.w  #CU_IN,d3
        and.l   #$FFFF,d3
.done:  rts

; The curve goes on to row D2 and value D3, in the column A2. The clip is kept to be undone before the first row that changes
curve_to:
        movem.l d0-d1/d4/d7,-(sp)
        move.w  cu_only,d7
        subq.w  #1,d7
        move.w  cu_from,d0
        move.w  cu_fromval,d1
        tst.w   cu_kept
        bne.s   .kept
        move.w  #1,cu_dry
        bsr     cu_line
        clr.w   cu_dry
        tst.w   d4
        beq.s   .said
        move.w  #1,cu_kept
        bsr     roll_keep
        bra.s   .draw
.kept:  tst.w   cu_straight                     ; (a line: from the column as it was)
        beq.s   .draw
        bsr     roll_back
.draw:  bsr     cu_line
        bsr     roll_heard
.said:  move.w  d3,cu_now
        tst.w   cu_straight                     ; the next one from here
        bne.s   .last
        move.w  d2,cu_from
        move.w  d3,cu_fromval
.last:  tst.w   d3
        bmi.s   .tell
        move.l  rl_for,cu_lastfor
        move.w  cu_only,cu_lastkind
        move.w  d2,cu_lastrow
        move.w  d3,cu_lastval
.tell:  bsr.s   curve_say
        movem.l (sp)+,d0-d1/d4/d7
        rts

; What it is now said: "CUT 7F on row 12"
curve_say:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  d2,d0
        bsr     note_cell
        move.w  d3,d0
        bmi.s   .room
        move.w  #1,cu_dry
        bsr     cu_set
        beq.s   .none
        clr.w   cu_dry
.room:  lea     cu_says,a1
        bsr     cu_name
        bsr     append
        lea     txt_cu_gone,a0
        move.w  d3,d0
        bmi.s   .row
        move.b  #' ',(a1)+
        bsr     hex2
        lea     txt_cu_row,a0
.row:   bsr     append
        moveq   #0,d0
        move.w  d2,d0
        moveq   #1,d1
        bsr     decimal
        clr.b   (a1)
        move.l  #cu_says,msg
        bra.s   .done
.none:  clr.w   cu_dry
        move.l  #txt_cu_full,msg
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The kind D7's name → A0
cu_name:
        move.w  d7,d0
        lsl.w   #2,d0
        lea     cu_names,a0
        add.w   d0,a0
        rts

; Its menu's Smooth the Curve: of rows after each other with a value each, all but the first and the last half way to the middle of
; those beside them
curve_smooth:
        cmp.w   #VIEW_ARR,view
        bne     cu_none
        tst.w   edit
        beq     cu_none
        move.l  #txt_cu_name,msg
        move.w  cu_only,d7
        beq     cu_redraw
        subq.w  #1,d7
        bsr     arr_layout
        bsr     col_base
        lea     cu_was,a3
        moveq   #0,d3
.was:   move.w  d3,d0
        bsr     note_cell
        bsr     cu_value
        move.w  d0,(a3)+
        addq.w  #1,d3
        cmp.w   ar_rows,d3
        blo.s   .was
        clr.w   cu_kept
        lea     cu_was+2,a3
        moveq   #1,d3
.each:  move.w  ar_rows,d0
        subq.w  #1,d0
        cmp.w   d0,d3
        bhs.s   .done
        move.w  (a3)+,d2
        bmi.s   .next
        move.w  d2,d4
        add.w   d2,d2
        tst.w   -4(a3)
        bmi.s   .next
        tst.w   (a3)
        bmi.s   .next
        add.w   -4(a3),d2
        add.w   (a3),d2
        addq.w  #2,d2
        lsr.w   #2,d2
        cmp.w   d4,d2
        beq.s   .next
        tst.w   cu_kept
        bne.s   .kept
        move.w  #1,cu_kept
        bsr     roll_keep
.kept:  move.w  d3,d0
        bsr     note_cell
        move.w  d2,d0
        bsr     cu_set
.next:  addq.w  #1,d3
        bra.s   .each
.done:  move.l  #txt_cu_even,msg
        tst.w   cu_kept
        beq     cu_redraw
        move.l  #txt_cu_smooth,msg
        bsr     roll_heard
        bra     cu_redraw

; ── Shown ───────────────────────────────────────────────────────────────────

draw_curves:
        tst.w   cu_y
        beq     .none
        moveq   #0,d2                           ; a line over them
        move.w  cu_y,d2
        moveq   #AR_LX,d1
        move.l  cv_w,d3
        sub.l   d1,d3
        moveq   #1,d4
        moveq   #C_BORDERDARK,d5
        bsr     bar
        moveq   #0,d6                           ; the beats, as in the roll
.beat:  cmp.w   ar_rows,d6
        bhs.s   .beats
        moveq   #C_BEATLINE,d5
        move.w  d6,d0
        and.w   #15,d0
        bne.s   .thin
        moveq   #C_EMPTY,d5
.thin:  moveq   #1,d3
        bsr     .column
        addq.w  #4,d6
        bra.s   .beat
.beats: moveq   #AR_X,d1                        ; the middle
        moveq   #CU_TOP+(CU_IN/2),d2
        add.w   cu_y,d2
        moveq   #0,d3
        move.w  ar_rows,d3
        mulu.w  ar_rw,d3
        moveq   #1,d4
        moveq   #C_BEATLINE,d5
        bsr     bar
        move.w  cu_only,d7                      ; the rows with no room for the one that is drawn: reddish
        subq.w  #1,d7
        ble.s   .rooms
        bsr     col_base
        move.w  #1,cu_dry
        moveq   #0,d6
.room:  move.w  d6,d0
        bsr     note_cell
        bsr     cu_set
        bne.s   .has
        moveq   #C_NOROOM,d5
        moveq   #0,d3
        move.w  ar_rw,d3
        bsr     .column
.has:   addq.w  #1,d6
        cmp.w   ar_rows,d6
        blo.s   .room
        clr.w   cu_dry
.rooms: move.w  row,d6                          ; the cursor's row, and the one playing
        move.l  #C_SNOW,d5
        moveq   #1,d3
        bsr     .column
        tst.w   playing
        beq.s   .curves
        move.w  playrow,d4
        bsr     play_here
        tst.l   d0
        bne.s   .curves
        move.w  playrow,d6
        bmi.s   .curves
        moveq   #C_VOL,d5
        moveq   #1,d3
        bsr     .column
.curves:
        moveq   #0,d7
.kind:  move.w  cu_only,d0
        beq.s   .draw
        subq.w  #1,d0
        cmp.w   d7,d0
        bne.s   .name
.draw:  bsr     draw_curve
.name:  move.l  d7,d2                           ; its name: its colour if the clip has such values
        mulu.w  #CU_ROW,d2
        add.w   cu_y,d2
        addq.w  #1,d2
        move.w  cu_only,d0
        subq.w  #1,d0
        cmp.w   d7,d0
        bne.s   .others
        moveq   #AR_LX,d1
        moveq   #AR_X-AR_LX-2,d3
        moveq   #CU_ROW,d4
        moveq   #C_BEATLINE,d5
        bsr     bar
.others:
        bsr     cu_name
        moveq   #AR_LX+3,d1
        moveq   #C_TEXTDIM,d3
        bsr     cu_has
        beq.s   .dim
        bsr     cu_colour
        move.l  d5,d3
.dim:   moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        cmp.w   #CU_KINDS,d7
        blo.s   .kind
.none:  rts
; A bar D3 wide in colour D5 over all of the curves' height, at row D6
.column:
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        moveq   #2,d2
        add.w   cu_y,d2
        moveq   #CU_H-2,d4
        bra     bar

; Whether the clip has any value of the kind D7 → Z set: none
cu_has: movem.l d0-d1/a0/a2,-(sp)
        bsr     col_base
        moveq   #0,d1
.each:  move.w  d1,d0
        bsr     note_cell
        bsr     cu_value
        bpl.s   .has
        addq.w  #1,d1
        cmp.w   ar_rows,d1
        blo.s   .each
        moveq   #0,d0
        bra.s   .done
.has:   moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0/a2
        rts

; Its colour → D5
cu_colour:
        move.l  a0,-(sp)
        lea     cu_colours,a0
        moveq   #0,d5
        move.b  (a0,d7.w),d5
        move.l  (sp)+,a0
        rts

; The curve of the kind D7: level while a value lasts, a slope where the player glides, a dot where one is set
draw_curve:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     col_base
        clr.w   cu_inst
        move.w  #-1,cu_open
        moveq   #0,d3
.row:   cmp.w   ar_rows,d3
        bhs     .ended
        move.w  d3,d0
        bsr     note_cell
        moveq   #0,d1                           ; an instrument: a volume lasts no longer, another one ends the others
        move.b  1(a0),d1
        beq.s   .value
        tst.w   d7
        beq.s   .ends
        move.w  cu_inst,d0
        beq.s   .same
        cmp.w   d0,d1
        beq.s   .same
.ends:  bsr     .level
        move.w  #-1,cu_open
.same:  move.w  d1,cu_inst
.value: bsr     cu_value
        bmi.s   .next
        move.w  d0,d6
        move.w  cu_open,d1
        bmi.s   .first
        tst.w   d7
        beq.s   .step
        cmp.w   #4,d7
        beq.s   .step
        addq.w  #1,d1
        cmp.w   d3,d1
        bne.s   .step
        bsr     .slope
        bra.s   .first
.step:  bsr.s   .level
        bsr.s   .rise
.first: move.w  d3,cu_open
        move.w  d6,cu_openval
.next:  addq.w  #1,d3
        bra.s   .row
.ended: bsr.s   .level
        move.w  cu_openval,d6
        movem.l (sp)+,d0-d7/a0-a2
        rts
; From the row its last value is on to row D3
.level: movem.l d0-d6,-(sp)
        move.w  cu_open,d6
        bmi.s   .nolevel
        move.w  cu_openval,d0
        bsr     cu_y_of
        move.w  d6,d0
        bsr     cu_x_of
        move.w  d3,d0
        sub.w   d6,d0
        mulu.w  ar_rw,d0
        move.l  d0,d3
        moveq   #2,d4
        bsr     cu_colour
        bsr     bar
        cmp.w   #6,ar_rw                        ; (the dot, if there is room between them)
        blo.s   .nolevel
        subq.l  #1,d1
        subq.l  #1,d2
        moveq   #4,d3
        moveq   #4,d4
        bsr     bar
.nolevel:
        movem.l (sp)+,d0-d6
        rts
; At row D3 from its last value to the value D6
.rise:  movem.l d0-d6,-(sp)
        move.w  d3,d0
        bsr     cu_x_of
        move.w  cu_openval,d0
        bsr     cu_y_of
        move.l  d2,d4
        move.w  d6,d0
        bsr     cu_y_of
        cmp.l   d2,d4
        bge.s   .down
        exg     d2,d4
.down:  sub.l   d2,d4
        addq.l  #1,d4
        moveq   #1,d3
        bsr     cu_colour
        bsr     bar
        movem.l (sp)+,d0-d6
        rts
; From the row before D3, where its last value is, to the value D6 there
.slope: movem.l d0-d7/a0-a1,-(sp)
        move.w  cu_openval,d0
        bsr     cu_y_of
        move.l  d2,a0                           ; (from this y …
        move.w  d6,d0
        bsr     cu_y_of
        sub.l   a0,d2
        move.l  d2,a1                           ; … so much lower)
        move.w  d3,d0
        subq.w  #1,d0
        bsr     cu_x_of
        bsr     cu_colour
        moveq   #0,d6                           ; each dot across
.dot:   move.l  a1,d2
        muls.w  d6,d2
        divs.w  ar_rw,d2
        ext.l   d2
        add.l   a0,d2
        addq.w  #1,d6
        move.l  a1,d4
        muls.w  d6,d4
        divs.w  ar_rw,d4
        ext.l   d4
        add.l   a0,d4
        cmp.l   d2,d4
        bge.s   .falls
        exg     d2,d4
.falls: sub.l   d2,d4
        addq.l  #2,d4
        moveq   #1,d3
        bsr     bar
        addq.l  #1,d1
        cmp.w   ar_rw,d6
        blo.s   .dot
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The value D0's y, of the kind D7 → D2
cu_y_of:
        moveq   #0,d2
        move.w  d0,d2
        mulu.w  #CU_IN,d2
        tst.w   d7
        bne.s   .wide
        lsr.l   #6,d2
        bra.s   .from
.wide:  divu.w  #255,d2
.from:  neg.w   d2
        add.w   cu_y,d2
        add.w   #CU_TOP+CU_IN,d2
        and.l   #$FFFF,d2
        rts

; Row D0's x → D1
cu_x_of:
        moveq   #0,d1
        move.w  d0,d1
        mulu.w  ar_rw,d1
        add.l   #AR_X,d1
        rts

cu_letters:
        dc.b    "CGHI8",0
cu_colours:                                     ; (the palette's cube: green, orange, red, blue, violet)
        dc.b    127,241,232,125,180,0
cu_names:
        dc.b    "VOL",0,"CUT",0,"RES",0,"PW",0,0,"PAN",0
txt_cu_row:
        dc.b    " on row ",0
txt_cu_gone:
        dc.b    " taken away on row ",0
txt_cu_full:
        dc.b    "That row has two other effects: no room for it",0
txt_cu_low:
        dc.b    "The window is too low for the curves",0
txt_cu_name:
        dc.b    "Click a curve's name at the left first: that one alone, to be drawn",0
txt_cu_smooth:
        dc.b    "Smoothed (again: smoother)",0
txt_cu_even:
        dc.b    "Nothing to smooth: no rows after each other with values",0
        even
