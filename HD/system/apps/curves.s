; Curves: tables of numbers for a program, made by eye: the sine a scroller swings on, a ramp, a
; square's steps. A table is what a program reads where it would be too slow to work the number
; out: `move.w (a0,d0.w*2),d1` in place of a sine.
;
; At the left the curve, as its entries are (few of them: steps); at the right what makes it: its
; shape, how many entries, how many waves across them (a quarter or a half of one too), how high,
; whether round 0 or from 0 up, where in the wave it begins, and the size of an entry. Copy
; (Cmd+C) puts it on the clipboard as a source reads it, eight numbers a line: `dc.b`, `dc.w` or
; `dc.l` for assembler, `DATA` for Basic. The line under the curve shows how it begins.
;
; Build:  rmac -p -m68040 -i../../../sdk -o curves.app curves.s

        include "nova68.i"

W               equ     600                     ; its contents' size (its form's)
H               equ     264
        include "curves_form.i"                 ; its controls' ids, as its form has them

PLOT_X          equ     10                      ; the curve's place …
PLOT_Y          equ     10
PLOT_W          equ     330
PLOT_H          equ     204
IN_W            equ     (PLOT_W-4)              ; … and the curve in it
IN_H            equ     (PLOT_H-13)
SAID_Y          equ     (PLOT_Y+PLOT_H+8)       ; what it is, in words
LINE_Y          equ     (SAID_Y+16)             ; how it begins
MAX_ENTRIES     equ     4096
ENTRIES_N       equ     11                      ; the choices of each stepper
WAVES_N         equ     12
HEIGHT_N        equ     13
A_LINE          equ     8                       ; numbers a line
OUT_MAX         equ     72*1024                 ; its text: 4096 longs and their lines
SHOWN           equ     52                      ; letters of its first line under the curve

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
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        bne.s   none
        clr.l   shape                           ; opened: a sine of 256 words, one wave, ±127
        move.w  #4,entries_at
        move.w  #2,waves_at
        move.w  #4,height_at
        clr.l   range
        clr.l   phase
        move.l  #1,size
        clr.l   as
        bsr     make
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; ── The table ───────────────────────────────────────────────────────────────

; The table made of what is chosen: count entries, a long each, in table; low and high the least
; and the most it may be (the curve's bottom and top); the steppers' texts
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
.round: lea     table,a1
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
        lea     txt_none,a0                     ; the curve's place
        moveq   #PLOT_X,d1
        moveq   #PLOT_Y,d2
        move.l  #PLOT_W,d3
        move.l  #PLOT_H,d4
        moveq   #-1,d5
        rom     ROM_GUIFIELD
        moveq   #PLOT_X+2,d1                    ; its middle: a line across
        moveq   #PLOT_Y+6+(IN_H/2),d2
        move.l  #IN_W,d3
        moveq   #1,d4
        moveq   #0,d5
        move.b  TH_SHADE(a5),d5
        rom     ROM_GFXFILL
        move.l  high,d6                         ; from its bottom to its top
        sub.l   low,d6
        bne.s   .span
        moveq   #1,d6
.span:  moveq   #0,d7                           ; a column at a time: the entry there, joined to the
.column:                                        ; one before
        move.l  d7,d0
        mulu.l  count,d0
        divu.l  #IN_W,d0
        lea     table,a0
        move.l  (a0,d0.l*4),d0
        sub.l   low,d0
        mulu.l  #IN_H-1,d0
        divu.l  d6,d0
        move.l  #PLOT_Y+6+IN_H-1,d2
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
        add.l   #PLOT_X+2,d1
        moveq   #1,d3
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d3                        ; (the one before the next)
        addq.l  #1,d7
        cmp.l   #IN_W,d7
        blo     .column
        lea     line,a1                         ; what it is, or what was done with it
        move.l  said,d0
        beq.s   .is
        move.l  d0,a0
        bsr     copy
        bra.s   .say
.is:    bsr     describe
.say:   lea     line,a0
        moveq   #PLOT_X,d1
        move.l  #SAID_Y,d2
        moveq   #0,d3
        move.b  TH_TEXT(a5),d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     out,a1                          ; how it begins: its first line, as far as there is room
        moveq   #0,d4
        bsr     put_line
        clr.b   (a1)
        lea     out,a0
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
        lea     form,a0                         ; its controls
        lea     values,a1
        moveq   #0,d1
        rom     ROM_FORMDRAW
        movem.l (sp)+,d2-d7/a2-a5
        bra     none

; ── A press at D1, D2: the control there ────────────────────────────────────

press:  lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT                     ; → its id, and in the upper word the part
        move.l  d0,d3
        swap    d3
        ext.l   d3                              ; (a stepper's side: −1 or 1)
        cmp.w   #ID_COPY,d0
        beq     copy_out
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
.made:  bsr     make
        bra     redraw

; The button held after a press: on the slider, its value follows the pointer
drag:   lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT
        cmp.w   #ID_PHASE,d0
        beq     press
        bra     none

; A key: Cmd+C copies
key:    btst    #3,d3
        beq     none
        tst.l   d1
        bne     none
        cmp.l   #KEY_C,d2
        bne     none

; The table onto the clipboard, as a source reads it
copy_out:
        lea     out,a1
        lea     txt_remark,a0                   ; what it is, as a remark
        bsr     copy
        bsr     describe
        move.b  #10,(a1)+
        moveq   #0,d4
.line:  bsr     put_line
        move.b  #10,(a1)+
        cmp.l   count,d4
        blo.s   .line
        move.l  a1,d0
        sub.l   #out,d0
        move.l  #out,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        move.l  #txt_copied,said
        bra     redraw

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

; A line of the table at A1 (A1 at its end), from entry D4 (D4 at the next line's first): what it
; begins with (the first has the table's name), then its numbers with commas between
put_line:
        movem.l d0-d3/a0/a2,-(sp)
        tst.l   as
        beq.s   .asm
        lea     txt_data,a0
        bsr     copy
        bra.s   .numbers
.asm:   lea     txt_label,a0
        tst.l   d4
        beq.s   .first
        lea     txt_indent,a0
.first: bsr     copy
        lea     txt_sizes,a0                    ; dc.b, dc.w or dc.l
        move.l  size,d0
        bsr     nth
        bsr     copy
.numbers:
        lea     table,a2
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
txt_label:      dc.b    "curve:  ",0
txt_indent:     dc.b    "        ",0
txt_data:       dc.b    "DATA ",0
txt_remark:     dc.b    "; ",0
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
shape:          ds.l    1                       ; 1 the shape chosen
entries_shown:  ds.l    1                       ; 2 the entries, as text
waves_shown:    ds.l    1                       ; 3 the waves, as text
height_shown:   ds.l    1                       ; 4 the height, as text
range:          ds.l    1                       ; 5 0 round 0, 1 from 0
phase:          ds.l    1                       ; 6 where it begins, 0–1000 of a wave
size:           ds.l    1                       ; 7 0 bytes, 1 words, 2 longs
as:             ds.l    1                       ; 8 0 assembler, 1 Basic
copy_shown:     ds.l    1                       ; 9 Copy (the form's text)
count:          ds.l    1                       ; its entries
low:            ds.l    1                       ; the least and the most an entry may be
high:           ds.l    1
said:           ds.l    1                       ; what was done with it (0: what it is)
entries_at:     ds.w    1                       ; which of each stepper's choices
waves_at:       ds.w    1
height_at:      ds.w    1
cut:            ds.w    1                       ; its height cut to what an entry holds
entries_text:   ds.b    12
height_text:    ds.b    12
digits:         ds.b    14
digits_end:
line:           ds.b    128
table:          ds.l    MAX_ENTRIES
out:            ds.b    OUT_MAX
