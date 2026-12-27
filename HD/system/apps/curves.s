; Curves: tables of numbers for a program, made by eye: the sine a scroller swings on, a ramp, a
; square's steps. A table is what a program reads where it would be too slow to work the number
; out: `move.w (a0,d0.w*2),d1` in place of a sine.
;
; Two curves are made, each on its own: X and Y (Curve, at the top right, chooses the one the
; controls under it are of). At the left both are drawn in one diagram, X in the look's accent and
; Y in orange, on one scale, against the steps a program takes through them (the longer one's
; across; the shorter over again). At the right what makes the curve chosen: its shape, how many
; entries, how many waves across them (a quarter or a half of one too), how high, whether round 0
; or from 0 up, where in the wave it begins; and for both the size of an entry.
;
; Test (Space) shows what the two do together: a ball whose place across is X's entry and whose
; place down is Y's, a step a frame, as a program moves a sprite that reads an entry of each every
; frame; behind it its whole way, a dot a step (far apart where it is fast). A pixel is one of the
; numbers, unless they are too high to fit. The controls go on working while it moves.
;
; Copy (Cmd+C) puts the curve chosen on the clipboard as a source reads it, eight numbers a line:
; `dc.b`, `dc.w` or `dc.l` under its name (`curve_x:`, `curve_y:`) for assembler, `DATA` for
; Basic; Copy Both (Shift+Cmd+C) X and then Y. The line under the diagram shows how it begins.
;
; Build:  rmac -p -m68040 -i../../../sdk -o curves.app curves.s

        include "nova68.i"

W               equ     600                     ; its contents' size (its form's)
H               equ     264
        include "curves_form.i"                 ; its controls' ids, as its form has them

PLOT_X          equ     10                      ; the diagram's place …
PLOT_Y          equ     10
PLOT_W          equ     330
PLOT_H          equ     204
IN_X            equ     (PLOT_X+2)              ; … and the curves in it
IN_Y            equ     (PLOT_Y+6)
IN_W            equ     (PLOT_W-4)
IN_H            equ     (PLOT_H-13)
MID_X           equ     (IN_X+(IN_W/2))         ; its middle: the ball's, when both curves are at theirs
MID_Y           equ     (IN_Y+(IN_H/2))
ROOM_W          equ     (IN_W-12)               ; as far across and down as the ball's middle goes
ROOM_H          equ     (IN_H-12)
SAID_Y          equ     (PLOT_Y+PLOT_H+8)       ; what it is, in words
LINE_Y          equ     (SAID_Y+16)             ; how it begins
MAX_ENTRIES     equ     4096
MAX_DOTS        equ     4096                    ; the steps of the ball's way drawn as dots
ENTRIES_N       equ     11                      ; the choices of each stepper
WAVES_N         equ     12
HEIGHT_N        equ     13
A_LINE          equ     8                       ; numbers a line
OUT_MAX         equ     96*1024                 ; its text: twice 4096 longs and their lines
SHOWN           equ     52                      ; letters of its first line under the diagram
FRAMES          equ     50                      ; frames a second
C_Y             equ     (76+(5*30)+(3*5)+0)     ; the Y curve: orange (X is the look's accent)

; A curve: what makes it, and what it then is
CV_SHAPE        equ     0                       ; L 0 a sine, 1 a triangle, 2 a saw, 3 a square
CV_RANGE        equ     4                       ; L 0 round 0, 1 from 0
CV_PHASE        equ     8                       ; L where it begins, 0–1000 of a wave
CV_ENTRIES      equ     12                      ; W which of each stepper's choices
CV_WAVES        equ     14
CV_HEIGHT       equ     16
CV_CUT          equ     18                      ; W its height cut to what an entry holds
CV_COUNT        equ     20                      ; L its entries
CV_LOW          equ     24                      ; L the least and the most an entry may be
CV_HIGH         equ     28
CV_SIZE         equ     32

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    0                               ; the kinds of file it opens: none
        dc.l    0                               ; its icon: NovaOS's for apps
        dc.l    0                               ; no menu of its own
        dc.l    0                               ; nothing kept for it
        dc.l    APPK_DEVELOP

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        bne.s   none
        clr.l   shape                           ; opened: two sines of 256 words, a wave each. Y first: ±63,
        move.w  #4,entries_at                   ; begun a quarter of a wave on (a cosine) …
        move.w  #2,waves_at
        move.w  #2,height_at
        clr.l   range
        move.l  #250,phase
        move.l  #1,size
        clr.l   as
        clr.w   testing
        clr.l   test_shown
        moveq   #1,d0
        bsr     keep
        clr.l   phase                           ; … then X, the one shown: ±127 (together: round an oval)
        move.w  #4,height_at
        clr.l   which
        bsr     make_all
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; A frame: the ball a step on
tick:   tst.w   testing
        beq     none
        addq.l  #1,step
        bra     redraw

; ── The two curves ──────────────────────────────────────────────────────────

; Curve D0 (0 X, 1 Y) → A2 what it is, A3 its table
curve_at:
        lea     curves,a2
        lea     tables,a3
        tst.l   d0
        beq.s   .first
        lea     CV_SIZE(a2),a2
        add.l   #MAX_ENTRIES*4,a3
.first: rts

; Curve D0 to be worked with: what makes it and what it is (shape … high), its table (table_at)
use:    movem.l a2-a3,-(sp)
        bsr     curve_at
        move.l  CV_SHAPE(a2),shape
        move.l  CV_RANGE(a2),range
        move.l  CV_PHASE(a2),phase
        move.w  CV_ENTRIES(a2),entries_at
        move.w  CV_WAVES(a2),waves_at
        move.w  CV_HEIGHT(a2),height_at
        move.w  CV_CUT(a2),cut
        move.l  CV_COUNT(a2),count
        move.l  CV_LOW(a2),low
        move.l  CV_HIGH(a2),high
        move.l  a3,table_at
        movem.l (sp)+,a2-a3
        rts

; … and what is worked with kept as curve D0's
keep:   movem.l a2-a3,-(sp)
        bsr     curve_at
        move.l  shape,CV_SHAPE(a2)
        move.l  range,CV_RANGE(a2)
        move.l  phase,CV_PHASE(a2)
        move.w  entries_at,CV_ENTRIES(a2)
        move.w  waves_at,CV_WAVES(a2)
        move.w  height_at,CV_HEIGHT(a2)
        move.w  cut,CV_CUT(a2)
        move.l  count,CV_COUNT(a2)
        move.l  low,CV_LOW(a2)
        move.l  high,CV_HIGH(a2)
        movem.l (sp)+,a2-a3
        rts

; Both made of what is chosen (the one worked with as its controls are; an entry's size is both's):
; the other first, then the one shown, whose the steppers' texts then are. And what the two have
; together: the steps of the longer (steps), the least and the most of both (all_low, all_high),
; the steps until both begin again together (period)
make_all:
        movem.l d0-d2/a2,-(sp)
        move.l  which,d0
        bsr     keep
        eor.l   #1,d0
        bsr     use
        bsr     make
        bsr     keep
        eor.l   #1,d0
        bsr     use
        bsr     make
        bsr     keep
        lea     curves,a2
        move.l  CV_COUNT(a2),d0
        cmp.l   CV_SIZE+CV_COUNT(a2),d0
        bhs.s   .steps
        move.l  CV_SIZE+CV_COUNT(a2),d0
.steps: move.l  d0,steps
        move.l  CV_LOW(a2),d0
        cmp.l   CV_SIZE+CV_LOW(a2),d0
        ble.s   .low
        move.l  CV_SIZE+CV_LOW(a2),d0
.low:   move.l  d0,all_low
        move.l  CV_HIGH(a2),d0
        cmp.l   CV_SIZE+CV_HIGH(a2),d0
        bge.s   .high
        move.l  CV_SIZE+CV_HIGH(a2),d0
.high:  move.l  d0,all_high
        move.l  CV_COUNT(a2),d0                 ; (X's entries × Y's ÷ what divides both)
        move.l  CV_SIZE+CV_COUNT(a2),d1
.gcd:   tst.l   d1
        beq.s   .both
        divul.l d1,d2:d0
        move.l  d1,d0
        move.l  d2,d1
        bra.s   .gcd
.both:  move.l  CV_COUNT(a2),d1
        divu.l  d0,d1
        mulu.l  CV_SIZE+CV_COUNT(a2),d1
        move.l  d1,period
        movem.l (sp)+,d0-d2/a2
        rts

; ── The table ───────────────────────────────────────────────────────────────

; The table of the curve worked with made of what is chosen: count entries, a long each, at
; table_at; low and high the least and the most it may be (the curve's bottom and top); the
; steppers' texts
make:   movem.l d0-d7/a0-a1,-(sp)
        clr.l   said
        lea     entries_list,a0
        move.w  entries_at,d0
        add.w   d0,d0
        moveq   #0,d7
        move.w  (a0,d0.w),d7                    ; its entries
        move.l  d7,count
        lea     waves_list,a0
        move.w  waves_at,d0
        add.w   d0,d0
        moveq   #0,d6
        move.w  (a0,d0.w),d6                    ; its waves, in quarters
        lea     height_list,a0
        move.w  height_at,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),d5                    ; its height …
        clr.w   cut
        move.l  size,d0
        cmp.l   #2,d0
        beq.s   .fits
        move.l  #32767,d1                       ; … no more than an entry holds
        tst.l   d0
        bne.s   .most
        moveq   #127,d1
.most:  cmp.l   d1,d5
        bls.s   .fits
        move.l  d1,d5
        move.w  #1,cut
.fits:  move.l  d5,d0                           ; round 0: −height to height; from 0: 0 to twice it
        neg.l   d0
        move.l  d0,low
        move.l  d5,high
        tst.l   range
        beq.s   .round
        clr.l   low
        add.l   d5,high
.round: move.l  table_at,a1
        moveq   #0,d4
.entry: move.l  d6,d0                           ; where in the wave: waves × i ÷ entries, and where
        mulu.l  d4,d0                           ; it begins; the part after the point
        fmove.l d0,fp0
        move.l  d7,d0
        lsl.l   #2,d0
        fdiv.l  d0,fp0
        fmove.l phase,fp1
        fdiv.l  #1000,fp1
        fadd.x  fp1,fp0
        fintrz.x fp0,fp1
        fsub.x  fp1,fp0
        bsr     shaped                          ; → −1 to 1
        fmul.l  d5,fp0
        fmove.l fp0,d0                          ; (the nearest whole number)
        tst.l   range
        beq.s   .put
        add.l   d5,d0
.put:   move.l  d0,(a1)+
        addq.l  #1,d4
        cmp.l   d7,d4
        blo     .entry
        lea     entries_text,a1                 ; the steppers: the entries, the waves, the height
        move.l  d7,d0
        bsr     number
        move.l  #entries_text,entries_shown
        lea     waves_names,a0
        move.w  waves_at,d0
        bsr     nth
        move.l  a0,waves_shown
        lea     height_list,a0
        move.w  height_at,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),d0
        lea     height_text,a1
        bsr     number
        move.l  #height_text,height_shown
        movem.l (sp)+,d0-d7/a0-a1
        rts

; FP0 = where in a wave (0 up to 1) → FP0 = the shape there, −1 to 1
shaped: move.l  shape,d0
        beq.s   .sine
        subq.l  #1,d0
        beq.s   .triangle
        subq.l  #1,d0
        beq.s   .saw
        fcmp.d  #0.5,fp0                        ; a square: up the first half, down the second
        fblt    .up
        fmove.l #-1,fp0
        rts
.up:    fmove.l #1,fp0
        rts
.sine:  fmul.d  #6.283185307179586,fp0
        fsin.x  fp0,fp0
        rts
.triangle:                                      ; up to 1 at a quarter, down to −1 at three, up to 0
        fmul.l  #4,fp0
        fcmp.l  #1,fp0
        fble    .done
        fcmp.l  #3,fp0
        fbge    .last
        fneg.x  fp0,fp0
        fadd.l  #2,fp0
        rts
.last:  fsub.l  #4,fp0
.done:  rts
.saw:   fmul.l  #2,fp0                          ; from −1 up to 1
        fsub.l  #1,fp0
        rts

; ── Its contents drawn ──────────────────────────────────────────────────────

draw:   movem.l d2-d7/a2-a5,-(sp)
        suba.l  a0,a0                           ; the look's colours
        rom     ROM_GUITHEME
        move.l  d0,a5
        lea     txt_none,a0                     ; the diagram's place
        moveq   #PLOT_X,d1
        moveq   #PLOT_Y,d2
        move.l  #PLOT_W,d3
        move.l  #PLOT_H,d4
        moveq   #-1,d5
        rom     ROM_GUIFIELD
        tst.w   testing
        beq.s   .curves
        bsr     draw_test
        bra     .words
.curves:
        move.l  #IN_Y+(IN_H/2),d2               ; a line across: where 0 is, if both sides of it are
        move.l  all_low,d0                      ; seen (else its middle)
        bpl.s   .across
        move.l  all_high,d1
        ble.s   .across
        sub.l   d0,d1
        neg.l   d0
        mulu.l  #IN_H-1,d0
        divu.l  d1,d0
        move.l  #IN_Y+IN_H-1,d2
        sub.l   d0,d2
.across:
        moveq   #IN_X,d1
        move.l  #IN_W,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFILL
        move.l  which,d0                        ; the curves: the one chosen last, over the other
        eor.l   #1,d0
        bsr     plot
        eor.l   #1,d0
        bsr     plot
        moveq   #0,d7                           ; their names in their colours, the one chosen bold
.name:  lea     txt_xy,a0
        lea     (a0,d7.l*2),a0
        move.l  d7,d1
        mulu.w  #14,d1
        add.l   #IN_X+6,d1
        moveq   #IN_Y+2,d2
        move.l  d7,d0
        bsr     ink_of
        move.l  d0,d3
        moveq   #0,d4
        cmp.l   which,d7
        bne.s   .plain
        moveq   #STYLE_BOLD,d4
.plain: rom     ROM_GFXTEXT
        addq.l  #1,d7
        cmp.l   #2,d7
        blo.s   .name
.words:
        lea     line,a1                         ; what it is, or what was done with it
        move.l  said,d0
        beq.s   .is
        move.l  d0,a0
        bsr     copy
        bra.s   .say
.is:    tst.w   testing
        beq.s   .curve
        bsr     describe_test
        bra.s   .say
.curve: lea     txt_xy,a0                       ; (X: or Y:, then what it is)
        move.l  which,d0
        lea     (a0,d0.l*2),a0
        bsr     copy
        lea     txt_colon,a0
        bsr     copy
        bsr     describe
.say:   lea     line,a0
        moveq   #PLOT_X,d1
        move.l  #SAID_Y,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        tst.w   testing                         ; (the test: what its dots are)
        beq.s   .begins
        lea     txt_dots,a0
        cmp.l   #65536,scale
        bhs.s   .dots
        lea     txt_small,a0
.dots:  moveq   #PLOT_X,d1
        move.l  #LINE_Y,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .form
.begins:
        lea     out,a1                          ; how it begins: its first line (without the room
        moveq   #0,d4                           ; before it), as far as there is room
        bsr     put_line
        clr.b   (a1)
        lea     out,a0
.room:  cmp.b   #' ',(a0)+
        beq.s   .room
        subq.l  #1,a0
        moveq   #0,d0
.len:   tst.b   (a0,d0.l)
        beq.s   .short
        addq.l  #1,d0
        cmp.l   #SHOWN,d0
        blo.s   .len
        move.b  #'.',-2(a0,d0.l)
        move.b  #'.',-1(a0,d0.l)
        clr.b   (a0,d0.l)
.short: moveq   #PLOT_X,d1
        move.l  #LINE_Y,d2
        moveq   #0,d3
        move.b  TH_TEXTDIM(a5),d3
        moveq   #STYLE_FIXED,d4
        rom     ROM_GFXTEXT
.form:  lea     form,a0                         ; its controls
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        movem.l (sp)+,d2-d7/a2-a5
        bra     none

; Curve D0's colour → D0 (A5 the look's)
ink_of: tst.l   d0
        bne.s   .y
        move.b  TH_ACCENT(a5),d0
        and.l   #$FF,d0
        rts
.y:     move.l  #C_Y,d0
        rts

; Curve D0 drawn in its colour: a column at a time, its entry at the step there (the steps of the
; longer curve across; a shorter one over again), joined to the one before
plot:   movem.l d0-d7/a2-a3,-(sp)
        bsr     curve_at
        bsr     ink_of
        move.l  d0,d5
        move.l  all_high,d6                     ; from the bottom of both to their top
        sub.l   all_low,d6
        bne.s   .span
        moveq   #1,d6
.span:  moveq   #0,d7
.column:
        move.l  d7,d0
        mulu.l  steps,d0
        divu.l  #IN_W,d0
        divul.l CV_COUNT(a2),d1:d0
        move.l  (a3,d1.l*4),d0
        sub.l   all_low,d0
        mulu.l  #IN_H-1,d0
        divu.l  d6,d0
        move.l  #IN_Y+IN_H-1,d2
        sub.l   d0,d2                           ; its y
        tst.l   d7
        bne.s   .join
        move.l  d2,d3
.join:  move.l  d2,-(sp)
        move.l  d3,d4                           ; from the higher of the two to the lower
        cmp.l   d2,d4
        bge.s   .down
        exg     d2,d4
.down:  sub.l   d2,d4
        addq.l  #1,d4
        move.l  d7,d1
        add.l   #IN_X,d1
        moveq   #1,d3
        rom     ROM_GFXFILL
        move.l  (sp)+,d3                        ; (the one before the next)
        addq.l  #1,d7
        cmp.l   #IN_W,d7
        blo     .column
        movem.l (sp)+,d0-d7/a2-a3
        rts

; ── The test ────────────────────────────────────────────────────────────────

; The ball and its way (A5 the look's colours): a cross through the middle, a dot for each step of
; its way (as many as MAX_DOTS), put straight into the canvas, and the ball where it is now
draw_test:
        movem.l d0-d7/a0-a4,-(sp)
        lea     curves,a2                       ; a pixel a number; smaller, if they are too high to
        move.l  #65536,d2                       ; fit: scale, 16.16
        move.l  CV_HIGH(a2),d0
        sub.l   CV_LOW(a2),d0
        cmp.l   #ROOM_W,d0
        bls.s   .down
        move.l  #ROOM_W*65536,d2
        divu.l  d0,d2
.down:  move.l  CV_SIZE+CV_HIGH(a2),d0
        sub.l   CV_SIZE+CV_LOW(a2),d0
        cmp.l   #ROOM_H,d0
        bls.s   .scaled
        move.l  #ROOM_H*65536,d1
        divu.l  d0,d1
        cmp.l   d2,d1
        bhs.s   .scaled
        move.l  d1,d2
.scaled:
        move.l  d2,scale
        moveq   #IN_X,d1                        ; the cross
        move.l  #MID_Y,d2
        move.l  #IN_W,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFILL
        move.l  #MID_X,d1
        moveq   #IN_Y,d2
        moveq   #1,d3
        move.l  #IN_H,d4
        rom     ROM_GFXFILL
        moveq   #0,d1                           ; the canvas: its pixels, its bytes a line
        rom     ROM_GFXCANVASGET
        move.l  d0,a4
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,d6
        move.l  period,d7                       ; its way
        cmp.l   #MAX_DOTS,d7
        bls.s   .way
        move.l  #MAX_DOTS,d7
.way:   moveq   #0,d5
        moveq   #0,d4
        move.b  TH_TEXTDIM(a5),d4
.dot:   move.l  d5,d0
        bsr     place
        mulu.l  d6,d2
        add.l   d1,d2
        move.b  d4,(a4,d2.l)
        addq.l  #1,d5
        cmp.l   d7,d5
        blo.s   .dot
        move.l  step,d0                         ; the ball: round, nine pixels across
        bsr     place
        move.l  d1,d6
        move.l  d2,d7
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        lea     ball,a3
.part:  move.b  (a3)+,d0
        beq.s   .done
        ext.w   d0
        ext.l   d0
        move.l  d6,d1
        sub.l   d0,d1
        move.l  d0,d3
        add.l   d3,d3
        addq.l  #1,d3
        move.b  (a3)+,d0
        ext.w   d0
        ext.l   d0
        move.l  d7,d2
        sub.l   d0,d2
        move.l  d0,d4
        add.l   d4,d4
        addq.l  #1,d4
        rom     ROM_GFXFILL
        bra.s   .part
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Step D0 → D1, D2 where the ball's middle is then, in its contents: X's entry across and Y's
; down, from the middle of what each may be, at scale
place:  movem.l d0/d3-d4/a2-a3,-(sp)
        move.l  d0,d4
        lea     curves,a2
        lea     tables,a3
        divul.l CV_COUNT(a2),d3:d0
        move.l  (a3,d3.l*4),d1
        add.l   d1,d1                           ; (twice as far as it is from its middle)
        sub.l   CV_LOW(a2),d1
        sub.l   CV_HIGH(a2),d1
        muls.l  scale,d1
        add.l   #65536,d1
        asr.l   #8,d1
        asr.l   #8,d1
        asr.l   #1,d1
        add.l   #MID_X,d1
        move.l  d4,d0
        divul.l CV_SIZE+CV_COUNT(a2),d3:d0
        add.l   #MAX_ENTRIES*4,a3
        move.l  (a3,d3.l*4),d2
        add.l   d2,d2
        sub.l   CV_SIZE+CV_LOW(a2),d2
        sub.l   CV_SIZE+CV_HIGH(a2),d2
        muls.l  scale,d2
        add.l   #65536,d2
        asr.l   #8,d2
        asr.l   #8,d2
        asr.l   #1,d2
        add.l   #MID_Y,d2
        movem.l (sp)+,d0/d3-d4/a2-a3
        rts

; Test, or Stop: the ball set going from the tables' first entries, or the curves again
test:   eor.w   #1,testing
        clr.l   step
        clr.l   said
        clr.l   test_shown
        lea     txt_test,a1
        tst.w   testing
        beq.s   .named
        lea     txt_stop,a1
.named: lea     form,a0
        moveq   #ID_TEST,d1
        rom     ROM_FORMTEXT
        bra     redraw

; ── A press at D1, D2: the control there ────────────────────────────────────

press:  lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT                     ; → its id, and in the upper word the part
        move.l  d0,d3
        swap    d3
        ext.l   d3                              ; (a stepper's side: −1 or 1)
        cmp.w   #ID_COPY,d0
        beq     copy_one
        cmp.w   #ID_BOTH,d0
        beq     copy_both
        cmp.w   #ID_TEST,d0
        beq     test
        cmp.w   #ID_WHICH,d0
        beq     .which
        lea     entries_at,a0
        moveq   #ENTRIES_N,d4
        cmp.w   #ID_ENTRIES,d0
        beq.s   .step
        lea     waves_at,a0
        moveq   #WAVES_N,d4
        cmp.w   #ID_WAVES,d0
        beq.s   .step
        lea     height_at,a0
        moveq   #HEIGHT_N,d4
        cmp.w   #ID_HEIGHT,d0
        beq.s   .step
        and.l   #$FFFF,d3                       ; one of several, or the slider's value
        lea     shape,a0
        cmp.w   #ID_SHAPE,d0
        beq.s   .set
        lea     range,a0
        cmp.w   #ID_RANGE,d0
        beq.s   .set
        lea     phase,a0
        cmp.w   #ID_PHASE,d0
        beq.s   .set
        lea     size,a0
        cmp.w   #ID_SIZE,d0
        beq.s   .set
        lea     as,a0
        cmp.w   #ID_AS,d0
        bne     none
.set:   move.l  d3,(a0)
        bra.s   .made
.step:  add.w   (a0),d3                         ; the one before or after, if there is one
        bmi     none
        cmp.w   d4,d3
        bhs     none
        move.w  d3,(a0)
.made:  bsr     make_all
        bra     redraw
.which: and.l   #$FFFF,d3                       ; the other curve: the one worked with kept, that one's
        cmp.l   #1,d3                           ; controls shown
        bhi     none
        move.l  which,d0
        bsr     keep
        move.l  d3,which
        move.l  d3,d0
        bsr     use
        bra.s   .made

; The button held after a press: on the slider, its value follows the pointer
drag:   lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT
        cmp.w   #ID_PHASE,d0
        beq     press
        bra     none

; A key: Cmd+C copies the curve chosen, Shift+Cmd+C both; Space starts and stops the test
key:    cmp.l   #' ',d1
        beq     test
        btst    #3,d3
        beq     none
        tst.l   d1
        bne     none
        cmp.l   #KEY_C,d2
        bne     none
        btst    #0,d3
        bne.s   copy_both

; The curve chosen onto the clipboard, as a source reads it
copy_one:
        lea     out,a1
        move.l  which,d0
        bsr     put_curve
        move.l  #txt_copied,said
        bra.s   copied

; … or both, X and then Y
copy_both:
        lea     out,a1
        moveq   #0,d0
        bsr     put_curve
        moveq   #1,d0
        bsr     put_curve
        move.l  which,d0                        ; (the one chosen worked with again)
        bsr     use
        move.l  #txt_copied2,said
copied: move.l  a1,d0
        sub.l   #out,d0
        move.l  #out,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     redraw

; Curve D0 at A1 (A1 at its end), as a source reads it: what it is, as a remark; its name on a line
; (assembler); its numbers, A_LINE a line
put_curve:
        movem.l d0/d4/a0,-(sp)
        bsr     use
        lea     txt_remark,a0
        tst.l   as
        beq.s   .what
        lea     txt_rem,a0
.what:  bsr     copy
        lea     txt_xy,a0
        lea     (a0,d0.l*2),a0
        bsr     copy
        lea     txt_colon,a0
        bsr     copy
        bsr     describe
        move.b  #10,(a1)+
        tst.l   as
        bne.s   .lines
        lea     txt_names,a0
        bsr     nth
        bsr     copy
        move.b  #10,(a1)+
.lines: moveq   #0,d4
.line:  bsr     put_line
        move.b  #10,(a1)+
        cmp.l   count,d4
        blo.s   .line
        clr.b   (a1)
        movem.l (sp)+,d0/d4/a0
        rts

; ── Text ────────────────────────────────────────────────────────────────────

; What it is, at A1 (A1 at its 0): "Sine: 256 entries, 1 wave, -127 to 127, 512 bytes"
describe:
        movem.l d0-d1/a0,-(sp)
        lea     shape_names,a0
        move.l  shape,d0
        bsr     nth
        bsr     copy
        lea     txt_colon,a0
        bsr     copy
        move.l  count,d0
        bsr     number
        lea     txt_entries,a0
        bsr     copy
        lea     waves_names,a0
        move.w  waves_at,d0
        bsr     nth
        bsr     copy
        lea     txt_wave,a0
        cmp.w   #2,waves_at                     ; (more than one: waves)
        bls.s   .one
        lea     txt_waves,a0
.one:   bsr     copy
        move.l  low,d0
        bsr     number
        lea     txt_to,a0
        bsr     copy
        move.l  high,d0
        bsr     number
        lea     txt_comma,a0
        bsr     copy
        move.l  count,d0
        move.l  size,d1
        lsl.l   d1,d0
        bsr     number
        lea     txt_bytes,a0
        bsr     copy
        tst.w   cut                             ; its height cut to what an entry holds: said
        beq.s   .done
        lea     txt_cut,a0
        bsr     copy
        lea     txt_byte,a0
        tst.l   size
        beq.s   .which
        lea     txt_word,a0
.which: bsr     copy
.done:  movem.l (sp)+,d0-d1/a0
        rts

; The test, at A1 (A1 at its 0): "A step a frame: round again in 256 frames (5.1 s)"
describe_test:
        movem.l d0-d1/a0,-(sp)
        lea     txt_round,a0
        bsr     copy
        move.l  period,d0
        bsr     number
        lea     txt_frames,a0
        bsr     copy
        move.l  period,d0                       ; (tenths of a second)
        mulu.l  #10,d0
        divu.l  #FRAMES,d0
        moveq   #0,d1
        divul.l #10,d1:d0
        bsr     number
        move.b  #'.',(a1)+
        add.b   #'0',d1
        move.b  d1,(a1)+
        lea     txt_seconds,a0
        bsr     copy
        movem.l (sp)+,d0-d1/a0
        rts

; A line of the table worked with at A1 (A1 at its end), from entry D4 (D4 at the next line's
; first): what it begins with, then its numbers with commas between
put_line:
        movem.l d0-d3/a0/a2,-(sp)
        tst.l   as
        beq.s   .asm
        lea     txt_data,a0
        bsr     copy
        bra.s   .numbers
.asm:   lea     txt_indent,a0
        bsr     copy
        lea     txt_sizes,a0                    ; dc.b, dc.w or dc.l
        move.l  size,d0
        bsr     nth
        bsr     copy
.numbers:
        move.l  table_at,a2
        moveq   #A_LINE-1,d3
.number:
        move.l  (a2,d4.l*4),d0
        bsr     number
        addq.l  #1,d4
        cmp.l   count,d4
        bhs.s   .done
        move.b  #',',(a1)+
        dbf     d3,.number
        subq.l  #1,a1                           ; (no comma after a line's last)
.done:  clr.b   (a1)
        movem.l (sp)+,d0-d3/a0/a2
        rts

; D0, with its sign, as digits at A1 (A1 at its 0)
number: movem.l d0-d1/a0,-(sp)
        tst.l   d0
        bpl.s   .plus
        move.b  #'-',(a1)+
        neg.l   d0
.plus:  lea     digits_end,a0
        clr.b   -(a0)
.digit: moveq   #0,d1
        divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d1/a0
        rts

; A0 = texts one after another, D0 = which (from 0) → A0 = that one
nth:    and.w   #$FF,d0
        bra.s   .count
.skip:  tst.b   (a0)+
        bne.s   .skip
.count: dbf     d0,.skip
        rts

; The text A0 at A1, A1 at its 0
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

        data

title:          dc.b    "Curves",0
txt_none:       dc.b    0
shape_names:    dc.b    "Sine",0,"Triangle",0,"Saw",0,"Square",0
waves_names:    dc.b    "1/4",0,"1/2",0,"1",0,"2",0,"3",0,"4",0,"5",0,"6",0,"7",0,"8",0,"12",0,"16",0
txt_sizes:      dc.b    "dc.b    ",0,"dc.w    ",0,"dc.l    ",0
txt_names:      dc.b    "curve_x:",0,"curve_y:",0
txt_xy:         dc.b    "X",0,"Y",0
txt_indent:     dc.b    "        ",0
txt_data:       dc.b    "DATA ",0
txt_remark:     dc.b    "; ",0
txt_rem:        dc.b    "' ",0
txt_test:       dc.b    "Test",0
txt_stop:       dc.b    "Stop",0
txt_round:      dc.b    "A step a frame: round again in ",0
txt_frames:     dc.b    " frames (",0
txt_seconds:    dc.b    " s)",0
txt_dots:       dc.b    "A dot a step: far apart where it is fast",0
txt_small:      dc.b    "A dot a step. Drawn smaller than it is, to fit",0
txt_copied2:    dc.b    "Copied, X and then Y: paste them into a source",0
; The ball: rectangles about its middle, each half as wide and half as high (0 ends them)
ball:           dc.b    4,1, 3,3, 1,4, 0
txt_colon:      dc.b    ": ",0
txt_entries:    dc.b    " entries, ",0
txt_wave:       dc.b    " wave, ",0
txt_waves:      dc.b    " waves, ",0
txt_to:         dc.b    " to ",0
txt_comma:      dc.b    ", ",0
txt_bytes:      dc.b    " bytes",0
txt_cut:        dc.b    ", cut to fit a ",0
txt_byte:       dc.b    "byte",0
txt_word:       dc.b    "word",0
txt_copied:     dc.b    "Copied: paste it into a source",0
        even
; The steppers' choices: entries; waves, in quarters; heights
entries_list:   dc.w    16,32,64,128,256,360,512,720,1024,2048,4096
waves_list:     dc.w    1,2,4,8,12,16,20,24,28,32,48,64
height_list:    dc.l    15,31,63,100,127,255,511,1000,1023,2047,4095,16383,32767
form:           incbin  "curves.form"           ; its controls (the form designer's)
        even

        bss

values:                                         ; a long for each id, as its form has them:
shape:          ds.l    1                       ; 1 the shape chosen (the curve worked with: its own, as
entries_shown:  ds.l    1                       ; 2 the entries, as text    range, phase and the three
waves_shown:    ds.l    1                       ; 3 the waves, as text      steppers' choices are)
height_shown:   ds.l    1                       ; 4 the height, as text
range:          ds.l    1                       ; 5 0 round 0, 1 from 0
phase:          ds.l    1                       ; 6 where it begins, 0–1000 of a wave
size:           ds.l    1                       ; 7 0 bytes, 1 words, 2 longs (both curves')
as:             ds.l    1                       ; 8 0 assembler, 1 Basic
copy_shown:     ds.l    1                       ; 9 Copy (the form's text)
which:          ds.l    1                       ; 10 the curve chosen: 0 X, 1 Y
test_shown:     ds.l    1                       ; 11 Test (its text: ROM_FORMTEXT)
both_shown:     ds.l    1                       ; 12 Copy Both
count:          ds.l    1                       ; its entries (the curve worked with)
low:            ds.l    1                       ; the least and the most an entry may be
high:           ds.l    1
table_at:       ds.l    1                       ; its table
said:           ds.l    1                       ; what was done with it (0: what it is)
steps:          ds.l    1                       ; the entries of the longer of the two
all_low:        ds.l    1                       ; the least and the most of both
all_high:       ds.l    1
period:         ds.l    1                       ; the steps until both begin again together
step:           ds.l    1                       ; the test: the step the ball is at
scale:          ds.l    1                       ; … and how large a number is drawn (16.16: 65536 a pixel)
entries_at:     ds.w    1                       ; which of each stepper's choices
waves_at:       ds.w    1
height_at:      ds.w    1
cut:            ds.w    1                       ; its height cut to what an entry holds
testing:        ds.w    1                       ; the ball shown, moving
entries_text:   ds.b    12
height_text:    ds.b    12
digits:         ds.b    14
digits_end:
line:           ds.b    128
curves:         ds.b    2*CV_SIZE               ; X and Y
tables:         ds.l    2*MAX_ENTRIES           ; their entries, a long each
out:            ds.b    OUT_MAX
