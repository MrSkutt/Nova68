; Curves: tables of numbers for a program, made by eye: the sine a scroller swings on, a ramp, a
; ball's bounce, a way drawn by hand. A table is what a program reads where it would be too slow to
; work the number out: `move.w (a0,d0.w*2),d1` in place of a sine.
;
; Two curves are made, each on its own: X and Y (Curve, at the top right, chooses the one the
; controls under it are of), and a third if it is wanted, Z: how large what goes there is, 256 its own
; size (128, if an entry is a byte). Z is there once it is chosen, until its height is none again. At the
; left they are drawn in one diagram, X in the look's accent and Y in orange, on one scale, Z in green
; on its own, against the steps a program takes through them (the longest one's
; across; the shorter over again). At the right what makes the curve chosen: its shape, how many
; entries, how many waves across them (a quarter or a half of one too), how high, whether round 0
; or from 0 up (Z round its own size, or from nothing up), where in the wave it begins; a second wave added on (how many, how high: a sine);
; how many entries a frame takes in the test; and for both the size of an entry. A number between a
; stepper's < and > is typed after a click on it.
;
; Drawn is a shape made by hand: a press in the diagram draws the curve chosen, which from then on is
; its points (POINTS of them across the table), begun as it was. Smooth rounds them.
;
; Test (Space) shows what the two do together: a ball whose place across is X's entry and whose
; place down is Y's, so many entries on a frame, as a program moves a sprite that reads an entry of
; each every frame; behind it its whole way, a dot a frame (far apart where it is fast). A pixel is
; one of the numbers, unless they are too high to fit. With Z the ball is larger and smaller too. The
; controls go on working while it moves.
;
; Copy (Cmd+C) puts the curve chosen on the clipboard as a source reads it, eight numbers a line:
; `dc.b`, `dc.w` or `dc.l` under its name (`curve_x:`, `curve_y:`) for assembler, `DATA` for
; Basic; Copy Both (Shift+Cmd+C) X and then Y (Copy All, with Z: and then Z). The line under the diagram shows how it begins.
; With an example (Example: A Ball) what is copied is a program that uses it: curves_example.i.
; Export Source writes the same to a file (.s, .bas), Export Table the numbers of the curve chosen
; alone, for `incbin`. The two are saved as a file of its own (.curves), to go on with.
;
; What is saved, undone and kept is one block, doc (DOC_…): the curves as they are made (CV_…)
; and their points, Z's last (a file without it is as it was before there was one); what they then are (MK_…) and their tables are made of it (make_all).
;
; Build:  rmac -p -m68040 -i../../../sdk -i.. -o curves.app curves.s

        include "nova68.i"

W               equ     600                     ; its contents' size (its form's)
H               equ     270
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
MAX_HEIGHT      equ     1000000
MAX_WAVES       equ     4000                    ; (in quarters)
MAX_STEP        equ     64
MAX_DOTS        equ     4096                    ; the steps of the ball's way drawn as dots
A_LINE          equ     8                       ; numbers a line
OUT_MAX         equ     174*1024                ; its text: three times 4096 longs and their lines, and the example
SHOWN           equ     52                      ; letters of its first line under the diagram
FRAMES          equ     60                      ; frames a second
PATH            equ     192
C_Y             equ     (76+(5*30)+(3*5)+0)     ; the Y curve: orange (X is the look's accent)
C_Z             equ     (76+(0*30)+(3*5)+1)     ; the Z curve: green
C_SHINE         equ     (76+(5*30)+(5*5)+4)     ; the light on the ball that Z makes larger and smaller: white
CURVE_X         equ     0
CURVE_Y         equ     1
CURVE_Z         equ     2
CURVES          equ     3
OWN_SIZE        equ     256                     ; Z's entry for a thing as large as it is …
OWN_BYTE        equ     128                     ; … if an entry is a byte
Z_HEIGHT        equ     127                     ; Z's height when it is first there
Z_BALL          equ     8                       ; the ball's own size with Z: its radius …
Z_BALLMAX       equ     120                     ; … and no larger than this
NEVER           equ     1000000000              ; frames until they begin again together: more than half a year
KEY_E           equ     $08
KEY_TAB         equ     $2B
KEY_PADENTER    equ     KEY_ENTER

; The shapes (as the form's popup lists them)
SH_SINE         equ     0
SH_TRIANGLE     equ     1
SH_SAW          equ     2
SH_SQUARE       equ     3
SH_BOUNCE       equ     4                       ; a ball on a floor (its largest number), for ever
SH_DROP         equ     5                       ; one that falls and bounces to rest; from here to Drawn
SH_EASEIN       equ     6                       ; the last entry is the wave's end, not the one before
SH_EASEOUT      equ     7                       ; it: they go from one place to another once
SH_EASEBOTH     equ     8
SH_DRAWN        equ     9
SHAPES          equ     10

; A curve: what makes it, a long each (LIMITS: what each may be, in this order)
CV_SHAPE        equ     0                       ; SH_…
CV_RANGE        equ     4                       ; 0 round 0, 1 from 0
CV_PHASE        equ     8                       ; where it begins, 0–1000 of a wave (the second's own too)
CV_COUNT        equ     12                      ; its entries
CV_WAVES        equ     16                      ; its waves, in quarters
CV_HEIGHT       equ     20
CV_WAVES2       equ     24                      ; the second wave's
CV_HEIGHT2      equ     28                      ; (0: none)
CV_STEP         equ     32                      ; the test: entries a frame
CV_DRAWN        equ     36                      ; 1: its points are drawn (Drawn chosen again: they are back)
CV_SIZE         equ     40
; … and what it then is
MK_CUT          equ     0                       ; L 1: its heights cut to what an entry holds; 2: Z's, to stay over 0
MK_LOW          equ     4                       ; L the least and the most an entry may be
MK_HIGH         equ     8
MK_PERIOD       equ     12                      ; L the frames until it begins again
MK_SIZE         equ     16

POINTS          equ     512                     ; a drawn curve's points, a word each: −32767 to 32767
POINT_MAX       equ     32767

; What is saved: a .curves file as it is in memory
DOC_MAGIC       equ     0                       ; L "CRVS"
DOC_VERSION     equ     4                       ; L 1, or 2 if Z is in it
DOC_ENTRY       equ     8                       ; L an entry's size: 0 bytes, 1 words, 2 longs
DOC_AS          equ     12                      ; L 0 for assembler, 1 for Basic
DOC_CURVES      equ     16                      ; X and Y (CV_…)
DOC_POINTS      equ     (DOC_CURVES+(2*CV_SIZE)) ; their points
DOC_LEN1        equ     (DOC_POINTS+(2*POINTS*2))   ; (as far as a file without Z goes)
DOC_Z           equ     DOC_LEN1                ; Z (CV_…)
DOC_ZPOINTS     equ     (DOC_Z+CV_SIZE)         ; and its points
DOC_LEN         equ     (DOC_ZPOINTS+(POINTS*2))
UNDO_N          equ     16                      ; the changes that can be taken back

KEEP_LEFT       equ     200                     ; (what NovaOS keeps, after the path) 1: curves with no
                                                ; file are in kept_path
KEEP_EXAMPLE    equ     201                     ; … 1: an example is copied with them

; The menu
M_NEW           equ     1
M_OPEN          equ     2
M_SAVE          equ     3
M_SAVEAS        equ     4
M_SOURCE        equ     5
M_TABLE         equ     6
M_UNDO          equ     7
M_COPY          equ     8
M_BOTH          equ     9
M_SMOOTH        equ     10
M_TEST          equ     11

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0                               ; memory it wants after its BSS: none
        dc.l    app_kinds                       ; the kinds of file it opens
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep_block
        dc.l    APPK_DEVELOP

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  movem.l d2-d7/a2-a5,-(sp)
        bsr.s   .one
        movem.l (sp)+,d2-d7/a2-a5
        rts
.one:   tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: bsr     make_title
        moveq   #APP_REDRAW,d0
        rts

; A frame: the ball a step on
tick:   tst.w   testing
        beq     none
        move.l  step,d0
        addq.l  #1,d0
        cmp.l   period,d0
        blo.s   .on
        moveq   #0,d0
.on:    move.l  d0,step
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ────────────────────────────────────────────

; Opened: a sine and a cosine; started again (D1 = 1), what it had
open:   move.l  d1,d7
        clr.w   testing
        clr.l   test_shown
        clr.w   after_save
        bsr     new_doc
        tst.l   d7
        beq.s   .new
        lea     keep_block,a0                   ; its file …
        tst.b   (a0)
        beq.s   .left
        bsr     load_doc
        bra.s   .new
.left:  tst.b   KEEP_LEFT(a0)                   ; … or what had none
        beq.s   .new
        clr.b   KEEP_LEFT(a0)
        lea     kept_path,a0
        bsr     load_doc
        bne.s   .new
        clr.b   doc_path
        move.w  #1,modified
        move.l  #kept_path,HOST+HOST_ARG0
        move.l  #HOST_DELETE,HOST+HOST_CMD
.new:   moveq   #0,d0
        tst.l   d7
        beq.s   .example
        move.b  keep_block+KEEP_EXAMPLE,d0
.example:
        move.l  d0,example
        tst.l   said
        bne.s   .shown
        move.l  #txt_hello,said
.shown: bsr     make_title
        bra     none

; A file given: opened, not over what would be lost
file:   move.l  d1,a0
        bsr     to_ask
        beq.s   .open
        move.l  #txt_savefirst,said
        bra     redraw
.open:  bsr     load_doc
        bra     redraw

; Closing: what would be lost asked about first
close:  bsr     to_ask
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Save, 2 Don't Save, 3 Cancel
        cmp.l   #2,d0
        beq     none
        cmp.l   #1,d0
        bne.s   .stay
        lea     doc_path,a0                     ; saved, then closed
        tst.b   (a0)
        beq.s   .sheet
        bsr     save_doc
        beq     none
        bra.s   .stay
.sheet: move.w  #1,after_save
        bsr     ask_save_as
.stay:  moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: a file's changes saved in it and the file kept to open again; what
; has no file put by
leave:  lea     keep_block,a1
        clr.b   (a1)
        clr.b   KEEP_LEFT(a1)
        move.b  example+3,KEEP_EXAMPLE(a1)
        lea     doc_path,a0
        tst.b   (a0)
        beq.s   .none
        tst.w   modified
        beq.s   .path
        bsr     save_doc
        lea     doc_path,a0
.path:  bsr     copy
        bra     none
.none:  tst.w   modified
        beq     none
        lea     kept_path,a0
        bsr     doc_file
        bsr     write_file
        bne     none
        move.b  #1,KEEP_LEFT(a1)
        bra     none

; → Z clear if what is shown should be asked about before it goes: a file's, changed, or one drawn by
; hand (what the controls make is soon made again)
to_ask: movem.l d0/a0,-(sp)
        tst.w   modified
        beq.s   .no
        tst.b   doc_path
        bne.s   .yes
        lea     doc+DOC_CURVES,a0
        cmp.l   #SH_DRAWN,CV_SHAPE(a0)
        beq.s   .yes
        cmp.l   #SH_DRAWN,CV_SIZE+CV_SHAPE(a0)
        beq.s   .yes
        cmp.l   #SH_DRAWN,doc+DOC_Z+CV_SHAPE
        beq.s   .yes
.no:    moveq   #0,d0
        bra.s   .done
.yes:   moveq   #1,d0
.done:  movem.l (sp)+,d0/a0
        rts

; Two sines of 256 words, a wave each: X ±127, Y ±63 begun a quarter of a wave on (a cosine),
; together round an oval. No file
new_doc:
        movem.l d0/a0-a1,-(sp)
        lea     doc,a1
        move.w  #(DOC_LEN/4)-1,d0
.clear: clr.l   (a1)+
        dbf     d0,.clear
        lea     first_doc,a0
        lea     doc,a1
        move.w  #(DOC_POINTS/4)-1,d0
.first: move.l  (a0)+,(a1)+
        dbf     d0,.first
        bsr     no_z
        clr.b   doc_path
        clr.w   modified
        clr.w   undo_n
        clr.w   editing
        clr.l   said
        clr.l   which
        bsr     make_all
        movem.l (sp)+,d0/a0-a1
        rts

; Z as it is before it is there: a sine, no height
no_z:   movem.l d0/a0-a1,-(sp)
        lea     first_z,a0
        lea     doc+DOC_Z,a1
        moveq   #(CV_SIZE/4)-1,d0
.curve: move.l  (a0)+,(a1)+
        dbf     d0,.curve
        move.w  #(POINTS/2)-1,d0
.point: clr.l   (a1)+
        dbf     d0,.point
        movem.l (sp)+,d0/a0-a1
        rts

; ── The curves ──────────────────────────────────────────────────────────────

; Curve D0 (CURVE_…) → A1 its points, A2 what makes it, A3 its table, A4 what it then is
curve_at:
        lea     doc+DOC_ZPOINTS,a1
        lea     doc+DOC_Z,a2
        lea     tables+(CURVE_Z*MAX_ENTRIES*4),a3
        lea     mades+(CURVE_Z*MK_SIZE),a4
        cmp.l   #CURVE_Z,d0
        beq.s   .first
        lea     doc+DOC_POINTS,a1
        lea     doc+DOC_CURVES,a2
        lea     tables,a3
        lea     mades,a4
        tst.l   d0
        beq.s   .first
        lea     POINTS*2(a1),a1
        lea     CV_SIZE(a2),a2
        add.l   #MAX_ENTRIES*4,a3
        lea     MK_SIZE(a4),a4
.first: rts

; → A2 what makes the curve chosen
chosen_at:
        movem.l d0/a1/a3-a4,-(sp)
        move.l  which,d0
        bsr     curve_at
        movem.l (sp)+,d0/a1/a3-a4
        rts

; Is curve D0 there (Z is while it has a height)? → Z clear if it is
is_there:
        cmp.l   #CURVE_Z,d0
        bne.s   .yes
        tst.l   doc+DOC_Z+CV_HEIGHT
        bne.s   .is
        tst.l   doc+DOC_Z+CV_HEIGHT2
.is:    rts
.yes:   move.w  #0,ccr
        rts

; → D0 Z's entry for a thing as large as it is
own_size:
        move.l  #OWN_SIZE,d0
        tst.l   doc+DOC_ENTRY
        bne.s   .done
        move.w  #OWN_BYTE,d0
.done:  rts

; Curve D0's scale in the diagram → D1 what is at its bottom, D2 at its top: X's and Y's are one, Z's its own,
; with its own size in the middle at least
span:   move.l  all_low,d1
        move.l  all_high,d2
        cmp.l   #CURVE_Z,d0
        bne.s   .done
        move.l  d0,d1
        bsr.s   own_size
        exg     d0,d1
        move.l  d1,d2
        add.l   d2,d2
        moveq   #0,d1
        cmp.l   mades+(CURVE_Z*MK_SIZE)+MK_HIGH,d2
        bge.s   .done
        move.l  mades+(CURVE_Z*MK_SIZE)+MK_HIGH,d2
.done:  rts

; A change is about to be made: what there is kept, to be taken back (the oldest let go)
remember:
        movem.l d0/a0-a1,-(sp)
        move.w  #1,modified
        clr.l   said
        cmp.w   #UNDO_N,undo_n
        blo.s   .room
        lea     undos,a1
        lea     undos+DOC_LEN,a0
        move.w  #((UNDO_N-1)*DOC_LEN/4)-1,d0
.down:  move.l  (a0)+,(a1)+
        dbf     d0,.down
        subq.w  #1,undo_n
.room:  moveq   #0,d0
        move.w  undo_n,d0
        mulu.w  #DOC_LEN,d0
        lea     undos,a1
        add.l   d0,a1
        lea     doc,a0
        move.w  #(DOC_LEN/4)-1,d0
.keep:  move.l  (a0)+,(a1)+
        dbf     d0,.keep
        addq.w  #1,undo_n
        movem.l (sp)+,d0/a0-a1
        rts

; The last change taken back
undo:   clr.l   said
        tst.w   undo_n
        bne.s   .has
        move.l  #txt_noundo,said
        bra     redraw
.has:   subq.w  #1,undo_n
        moveq   #0,d0
        move.w  undo_n,d0
        mulu.w  #DOC_LEN,d0
        lea     undos,a0
        add.l   d0,a0
        lea     doc,a1
        move.w  #(DOC_LEN/4)-1,d0
.back:  move.l  (a0)+,(a1)+
        dbf     d0,.back
        move.w  #1,modified
        bsr     make_all
        bra     redraw

; All made of what is chosen, and what they have together
make_all:
        move.l  d0,-(sp)
        moveq   #0,d0
        bsr     make
        moveq   #CURVE_Y,d0
        bsr     make
        moveq   #CURVE_Z,d0
        bsr     make
        bsr     together
        move.l  (sp)+,d0
        rts

; What they have together: the steps of the longest (steps), the least and the most of X and Y
; (all_low, all_high), the frames until all begin again together (period); and what the form shows
together:
        movem.l d0-d5/a1-a4,-(sp)
        lea     mades,a4
        move.l  MK_LOW(a4),d0
        cmp.l   MK_SIZE+MK_LOW(a4),d0
        ble.s   .low
        move.l  MK_SIZE+MK_LOW(a4),d0
.low:   move.l  d0,all_low
        move.l  MK_HIGH(a4),d0
        cmp.l   MK_SIZE+MK_HIGH(a4),d0
        bge.s   .high
        move.l  MK_SIZE+MK_HIGH(a4),d0
.high:  move.l  d0,all_high
        clr.l   steps
        moveq   #1,d5                           ; (D5 the frames, of those so far)
        moveq   #0,d4
.each:  move.l  d4,d0
        bsr     curve_at
        move.l  CV_COUNT(a2),d0                 ; its own: its entries ÷ what they and its step share
        move.l  CV_STEP(a2),d1
        bsr     shared
        move.l  CV_COUNT(a2),d3
        divu.l  d0,d3
        move.l  d3,MK_PERIOD(a4)
        move.l  d4,d0
        bsr     is_there
        beq.s   .next
        move.l  CV_COUNT(a2),d0
        cmp.l   steps,d0
        bls.s   .long
        move.l  d0,steps
.long:  move.l  d3,d0                           ; all's: the one × the other ÷ what they share
        move.l  d5,d1
        bsr     shared
        divu.l  d0,d3
        mulu.l  d3,d0:d5
        tst.l   d0
        bne.s   .never
        cmp.l   #NEVER,d5
        bls.s   .next
.never: move.l  #NEVER,d5
.next:  addq.l  #1,d4
        cmp.l   #CURVES,d4
        blo.s   .each
        move.l  d5,period
        cmp.l   step,d5
        bhi.s   .in
        clr.l   step
.in:    clr.l   way_line
        bsr     show_values
        movem.l (sp)+,d0-d5/a1-a4
        rts

; What divides both D0 and D1, the most → D0
shared: movem.l d1-d2,-(sp)
.gcd:   tst.l   d1
        beq.s   .both
        divul.l d1,d2:d0
        move.l  d1,d0
        move.l  d2,d1
        bra.s   .gcd
.both:  movem.l (sp)+,d1-d2
        rts

; The form's values: the curve chosen's
show_values:
        movem.l d0-d1/a0-a3,-(sp)
        bsr     chosen_at
        move.l  CV_SHAPE(a2),shape              ; (its menu closed)
        move.l  CV_RANGE(a2),range
        move.l  CV_PHASE(a2),phase
        move.l  doc+DOC_ENTRY,size
        move.l  doc+DOC_AS,as
        lea     steppers,a3
.each:  move.w  SP_ID(a3),d1
        beq.s   .done
        move.l  SP_TEXT(a3),a1
        lea     values,a0
        ext.l   d1
        move.l  a1,-4(a0,d1.l*4)
        move.w  SP_AT(a3),d0
        move.l  (a2,d0.w),d0
        cmp.w   #ID_HEIGHT2,d1                  ; (no second wave, no Z: said)
        beq.s   .may
        cmp.w   #ID_HEIGHT,d1
        bne.s   .put
.may:
        tst.l   d0
        bne.s   .put
        lea     txt_none2,a0
        bsr     copy
        bra.s   .next
.put:   bsr     put_value
        cmp.w   #ID_STEP,d1
        bne.s   .next
        lea     txt_one,a0
        cmp.l   #1,d0
        beq.s   .unit
        lea     txt_many,a0
.unit:  bsr     copy
.next:  lea     SP_SIZE(a3),a3
        bra     .each
.done:  lea     form,a0                         ; what the range is round: 0, or Z's own size
        lea     txt_range,a1
        cmp.l   #CURVE_Z,which
        bne.s   .range
        lea     txt_rangez,a1
        tst.l   doc+DOC_ENTRY
        bne.s   .range
        lea     txt_rangeb,a1
.range: moveq   #ID_RANGE,d1
        rom     ROM_FORMTEXT
        lea     txt_both,a1                     ; Copy Both, or Copy All
        move.l  #txt_m_both,m_both
        moveq   #CURVE_Z,d0
        bsr     is_there
        beq.s   .both
        lea     txt_all,a1
        move.l  #txt_m_all,m_both
.both:  lea     form,a0
        moveq   #ID_BOTH,d1
        rom     ROM_FORMTEXT
        movem.l (sp)+,d0-d1/a0-a3
        rts

; The stepper A3's number D0 at A1 (A1 at its 0): waves are quarters
put_value:
        cmp.w   #ID_WAVES,SP_ID(a3)
        beq     quarters
        cmp.w   #ID_WAVES2,SP_ID(a3)
        beq     quarters
        bra     number

; ── The table ───────────────────────────────────────────────────────────────

; Curve D0's table made of what makes it: its entries, a long each; the least and the most one may
; be; and whether its heights had to be cut to what an entry holds (the second wave's first). Z's are
; round its own size, and never nothing: 1 at least
make:   movem.l d0-d7/a0-a4,-(sp)
        bsr     curve_at
        move.l  d0,d3                           ; (D3 which curve)
        clr.l   MK_CUT(a4)
        move.l  CV_HEIGHT(a2),d5
        move.l  CV_HEIGHT2(a2),d6
        moveq   #1,d2                           ; (D2 why they are cut)
        move.l  #4*MAX_HEIGHT,d1                ; D1 the most they may be: in a long, what is asked for
        move.l  doc+DOC_ENTRY,d0
        cmp.l   #2,d0
        beq.s   .size
        move.l  #32767,d1
        tst.l   d0
        bne.s   .size
        moveq   #127,d1
.size:  cmp.l   #CURVE_Z,d3
        bne.s   .most
        tst.l   CV_RANGE(a2)
        bne.s   .most
        bsr     own_size
        subq.l  #1,d0
        cmp.l   d0,d1
        bls.s   .most
        move.l  d0,d1
        moveq   #2,d2
.most:  cmp.l   d1,d5
        bls.s   .first
        move.l  d1,d5
        move.l  d2,MK_CUT(a4)
.first: sub.l   d5,d1
        cmp.l   d1,d6
        bls.s   .fits
        move.l  d1,d6
        move.l  d2,MK_CUT(a4)
.fits:  move.l  d5,d1                           ; round 0: −both to both; from 0: 0 to twice both
        add.l   d6,d1
        moveq   #0,d0                           ; (D2 what 0 is moved to)
        cmp.l   #CURVE_Z,d3
        bne.s   .middle
        bsr     own_size
.middle:
        move.l  d0,d2
        move.l  d1,d0
        tst.l   CV_RANGE(a2)
        beq.s   .round
        tst.l   d0                              ; (no height: its own size)
        beq.s   .round
        move.l  d0,d2
.round: move.l  d2,d1
        sub.l   d0,d1
        move.l  d1,MK_LOW(a4)
        move.l  d2,d1
        add.l   d0,d1
        move.l  d1,MK_HIGH(a4)
        move.l  CV_COUNT(a2),d7
        moveq   #0,d4
.entry: bsr     value
        fmove.l fp0,d0                          ; (the nearest whole number)
        add.l   d2,d0
        cmp.l   #CURVE_Z,d3
        bne.s   .put
        tst.l   d0
        bgt.s   .put
        moveq   #1,d0
.put:   move.l  d0,(a3)+
        addq.l  #1,d4
        cmp.l   d7,d4
        blo.s   .entry
        movem.l (sp)+,d0-d7/a0-a4
        rts

; Entry D4 of D7 of the curve A2 (its points A1), D5 high, its second wave D6 → FP0, round 0
value:  movem.l d0-d3,-(sp)
        move.l  CV_SHAPE(a2),d3
        move.l  d7,d1                           ; its waves go over the entries; what goes from one
        cmp.l   #SH_DROP,d3                     ; place to another once, to the last of them
        blo.s   .over
        cmp.l   #SH_DRAWN,d3
        bhs.s   .over
        subq.l  #1,d1
.over:  move.l  CV_WAVES(a2),d0
        bsr     turn
        cmp.l   d1,d4                           ; (the last: the wave's end, not the next one's start)
        blo.s   .in
        ftst.x  fp0
        fbne    .in
        fmove.l #1,fp0
.in:    bsr     shaped
        fmul.l  d5,fp0
        tst.l   d6
        beq.s   .one
        fmove.x fp0,fp2
        move.l  CV_WAVES2(a2),d0
        move.l  d7,d1
        bsr     turn
        fmul.d  #6.283185307179586,fp0
        fsin.x  fp0,fp0
        fmul.l  d6,fp0
        fadd.x  fp2,fp0
.one:   movem.l (sp)+,d0-d3
        rts

; Of D0 quarter waves over D1 entries, begun where the curve A2 does: where in its wave entry D4 is,
; 0 up to 1 → FP0
turn:   move.l  d0,-(sp)
        mulu.l  d4,d0
        fmove.l d0,fp0
        move.l  d1,d0
        lsl.l   #2,d0
        fdiv.l  d0,fp0
        fmove.l CV_PHASE(a2),fp1
        fdiv.l  #1000,fp1
        fadd.x  fp1,fp0
        fintrz.x fp0,fp1
        fsub.x  fp1,fp0
        move.l  (sp)+,d0
        rts

; FP0 = where in a wave (0 to 1), D3 = the shape, A1 = a drawn one's points → FP0 = the shape there,
; −1 to 1
shaped: move.l  d3,d0
        beq.s   .sine
        subq.l  #1,d0
        beq     .triangle
        subq.l  #1,d0
        beq     .saw
        subq.l  #1,d0
        beq     .square
        subq.l  #1,d0
        beq     .bounce
        subq.l  #1,d0
        beq     .drop
        subq.l  #1,d0
        beq     .easein
        subq.l  #1,d0
        beq     .easeout
        subq.l  #1,d0
        beq     .easeboth
        bra     .drawn
.sine:  fmul.d  #6.283185307179586,fp0
        fsin.x  fp0,fp0
        rts
.square:                                        ; up the first half, down the second
        fcmp.d  #0.5,fp0
        fblt    .up
        fmove.l #-1,fp0
        rts
.up:    fmove.l #1,fp0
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
.bounce:                                        ; thrown up from the floor and down on it: 1 − 8t(1 − t)
        fmove.l #1,fp1
        fsub.x  fp0,fp1
        fmul.x  fp1,fp0
        fmul.l  #-8,fp0
        fadd.l  #1,fp0
        rts
.drop:  fmul.d  #2.75,fp0                       ; down to the floor, and three bounces, each lower
        fcmp.l  #1,fp0
        fblt    .fall
        fcmp.l  #2,fp0
        fblt    .second
        fcmp.d  #2.5,fp0
        fblt    .third
        fsub.d  #2.625,fp0
        fmul.x  fp0,fp0
        fadd.d  #0.984375,fp0
        bra.s   .whole
.third: fsub.d  #2.25,fp0
        fmul.x  fp0,fp0
        fadd.d  #0.9375,fp0
        bra.s   .whole
.second:
        fsub.d  #1.5,fp0
        fmul.x  fp0,fp0
        fadd.d  #0.75,fp0
        bra.s   .whole
.fall:  fmul.x  fp0,fp0
.whole:                                         ; (0 to 1, as −1 to 1)
.saw:   fmul.l  #2,fp0                          ; from −1 up to 1
        fsub.l  #1,fp0
        rts
.easein:                                        ; slowly off: t³
        fmove.x fp0,fp1
        fmul.x  fp0,fp0
        fmul.x  fp1,fp0
        bra.s   .whole
.easeout:                                       ; slowly there: 1 − (1 − t)³
        fmove.l #1,fp1
        fsub.x  fp0,fp1
        fmove.x fp1,fp0
        fmul.x  fp1,fp0
        fmul.x  fp1,fp0
        fmul.l  #-2,fp0
        fadd.l  #1,fp0
        rts
.easeboth:                                      ; the first half slowly off, the second slowly there
        fcmp.d  #0.5,fp0
        fbge    .there
        fmove.x fp0,fp1
        fmul.x  fp0,fp0
        fmul.x  fp1,fp0
        fmul.l  #8,fp0
        fsub.l  #1,fp0
        rts
.there: fmove.l #1,fp1
        fsub.x  fp0,fp1
        fmove.x fp1,fp0
        fmul.x  fp1,fp0
        fmul.x  fp1,fp0
        fmul.l  #-8,fp0
        fadd.l  #1,fp0
        rts
.drawn: movem.l d1-d2,-(sp)                     ; between the two points it is between (the last: itself)
        fmul.l  #POINTS,fp0
        fintrz.x fp0,fp1
        fmove.l fp1,d0
        cmp.l   #POINTS-1,d0
        bhs.s   .hold
        fsub.x  fp1,fp0
        move.w  (a1,d0.l*2),d1
        ext.l   d1
        move.w  2(a1,d0.l*2),d2
        ext.l   d2
        sub.l   d1,d2
        fmul.l  d2,fp0
        fadd.l  d1,fp0
        bra.s   .part
.hold:  move.w  ((POINTS-1)*2)(a1),d1
        ext.l   d1
        fmove.l d1,fp0
.part:  fdiv.l  #POINT_MAX,fp0
        movem.l (sp)+,d1-d2
        rts

; ── Drawn by hand ───────────────────────────────────────────────────────────

; Curve D0 made one drawn by hand, as it is: its points read off it, one wave of them, from the
; beginning, as high as its two waves were together
bake:   movem.l d0-d7/a0-a4,-(sp)
        bsr     curve_at
        move.l  CV_HEIGHT(a2),d5
        move.l  CV_HEIGHT2(a2),d6
        move.l  #POINTS,d7
        lea     new_points,a0
        move.l  d5,d2
        add.l   d6,d2
        moveq   #0,d4
.point: bsr     value
        fdiv.l  d2,fp0
        fmul.l  #POINT_MAX,fp0
        fmove.l fp0,d0
        move.w  d0,(a0)+
        addq.l  #1,d4
        cmp.l   d7,d4
        blo.s   .point
        lea     new_points,a0
        move.w  #POINTS-1,d0
.copy:  move.w  (a0)+,(a1)+
        dbf     d0,.copy
        cmp.l   #MAX_HEIGHT,d2
        bls.s   .high
        move.l  #MAX_HEIGHT,d2
.high:  move.l  d2,CV_HEIGHT(a2)
        clr.l   CV_HEIGHT2(a2)
        move.l  #SH_DRAWN,CV_SHAPE(a2)
        move.l  #4,CV_WAVES(a2)
        clr.l   CV_PHASE(a2)
        move.l  #1,CV_DRAWN(a2)
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The curve chosen's shape Drawn, just one wave of it from its beginning? → Z set if so
is_drawn:
        cmp.l   #SH_DRAWN,CV_SHAPE(a2)
        bne.s   .no
        cmp.l   #4,CV_WAVES(a2)
        bne.s   .no
        tst.l   CV_PHASE(a2)
        bne.s   .no
        tst.l   CV_HEIGHT2(a2)
.no:    rts

; Z, drawn, made as high as its scale in the diagram is at least, so that the pen reaches all of it; its
; points are lower instead, and its entries as they were
z_whole:
        movem.l d0-d3/a1-a4,-(sp)
        moveq   #CURVE_Z,d0
        bsr     curve_at
        bsr     own_size
        move.l  d0,d1                           ; (its middle and its height then: D1, D2)
        move.l  d0,d2
        subq.l  #1,d2
        tst.l   CV_RANGE(a2)
        beq.s   .most
        move.l  d0,d2                           ; (from 0: 0 to twice its own size)
.most:  cmp.l   CV_HEIGHT(a2),d2
        bls.s   .done
        fmove.l CV_HEIGHT(a2),fp1               ; what a point is now: FP1 of FP2 round its middle, FP0
        fmove.l d1,fp0
        tst.l   CV_RANGE(a2)
        beq.s   .now
        fmove.l CV_HEIGHT(a2),fp0
.now:   fsub.l  d1,fp0                          ; (its middle now, from what it will be)
        fmul.l  #POINT_MAX,fp0
        move.l  d2,CV_HEIGHT(a2)
        move.w  #POINTS-1,d3
.point: move.w  (a1),d0
        ext.l   d0
        fmove.l d0,fp2
        fmul.x  fp1,fp2
        fadd.x  fp0,fp2
        fdiv.l  d2,fp2
        fmove.l fp2,d0
        move.w  d0,(a1)+
        dbf     d3,.point
        moveq   #CURVE_Z,d0
        bsr     make
        bsr     together
.done:  movem.l (sp)+,d0-d3/a1-a4
        rts

; A press at D1, D2 in the diagram: the curve chosen drawn there, as it goes on being while the
; button is held
pen_down:
        bsr     remember
        move.l  which,d0
        bsr     is_there
        bne.s   .there
        move.l  #Z_HEIGHT,doc+DOC_Z+CV_HEIGHT
        bsr     make_all
.there: bsr     curve_at
        bsr     is_drawn
        beq.s   .ready
        bsr     bake
.ready: cmp.l   #CURVE_Z,which
        bne.s   .begin
        bsr     z_whole
.begin: move.w  #1,pen
        move.l  d1,pen_x
        move.l  d2,pen_y
        bra.s   pen_line
; … and moved to D1, D2: a line from where it was
pen_move:
        cmp.l   pen_x,d1
        bne.s   pen_line
        cmp.l   pen_y,d2
        beq     none
pen_line:
        movem.l d2-d7/a2-a4,-(sp)
        move.l  which,d0
        bsr     curve_at
        move.l  d1,d3                           ; where it is now, in the diagram
        move.l  d2,d4
        bsr     .inside
        move.l  d3,d6
        move.l  d4,d7
        move.l  pen_x,d3                        ; where it was
        move.l  pen_y,d4
        bsr     .inside
        move.l  d1,pen_x
        move.l  d2,pen_y
        cmp.l   d6,d3                           ; from D3, D4 at the left to D6, D7
        ble.s   .right
        exg     d3,d6
        exg     d4,d7
.right: move.l  d3,d0                           ; the points: from the left's first …
        bsr     .point
        move.l  d0,d3
        move.l  d6,d0                           ; … to the right's last
        addq.l  #1,d0
        bsr     .point
        subq.l  #1,d0
        cmp.l   d3,d0
        bge.s   .any
        move.l  d3,d0
.any:   move.l  d0,d6
        move.l  d4,d0                           ; what they are there
        bsr     .worth
        move.l  d0,d4
        move.l  d7,d0
        bsr     .worth
        move.l  d0,d7
        move.l  d3,d5                           ; (a shorter curve's own points come again: the last)
        move.l  d6,d0
        sub.l   #POINTS-1,d0
        cmp.l   d0,d5
        bge.s   .put
        move.l  d0,d5
.put:   move.l  d6,d1                           ; between the two, in a straight line
        sub.l   d3,d1
        beq.s   .end
        move.l  d5,d0
        sub.l   d3,d0
        move.l  d7,d2
        sub.l   d4,d2
        fmove.l d0,fp0
        fmul.l  d2,fp0
        fdiv.l  d1,fp0
        fadd.l  d4,fp0
        fmove.l fp0,d0
        bra.s   .set
.end:   move.l  d7,d0
.set:   move.l  d5,d1
        and.l   #POINTS-1,d1
        move.w  d0,(a1,d1.l*2)
        addq.l  #1,d5
        cmp.l   d6,d5
        ble.s   .put
        move.l  which,d0
        bsr     make
        bsr     together
        movem.l (sp)+,d2-d7/a2-a4
        bra     redraw
; D3, D4 no further than the diagram's inside; from its left and its top
.inside:
        sub.l   #IN_X,d3
        bpl.s   .notleft
        moveq   #0,d3
.notleft:
        cmp.l   #IN_W,d3
        blt.s   .notright
        move.l  #IN_W-1,d3
.notright:
        sub.l   #IN_Y,d4
        bpl.s   .notover
        moveq   #0,d4
.notover:
        cmp.l   #IN_H,d4
        blt.s   .notunder
        move.l  #IN_H-1,d4
.notunder:
        rts
; Column D0 → the first point there: its step, in the curve's own entries, in points (the diagram is
; the longer curve's; a shorter one's points go on past its end, over again)
.point: movem.l d1-d2,-(sp)
        mulu.l  steps,d0
        mulu.l  #POINTS,d0
        move.l  CV_COUNT(a2),d1
        mulu.l  #IN_W,d1
        divu.l  d1,d0
        movem.l (sp)+,d1-d2
        rts
; Row D0 → the point there: the number, of what the curve's height is, −POINT_MAX to POINT_MAX
.worth: movem.l d1-d3,-(sp)
        move.l  d0,d3
        move.l  which,d0
        bsr     span
        move.l  d2,d0
        sub.l   d1,d0
        mulu.l  d3,d0
        divu.l  #IN_H-1,d0
        move.l  d2,d1
        sub.l   d0,d1
        add.l   d1,d1                           ; (twice as far as it is from its middle, over twice half)
        sub.l   MK_LOW(a4),d1
        sub.l   MK_HIGH(a4),d1
        fmove.l d1,fp0
        move.l  MK_HIGH(a4),d1
        sub.l   MK_LOW(a4),d1
        fdiv.l  d1,fp0
        fmul.l  #POINT_MAX,fp0
        fmove.l fp0,d0
        cmp.l   #POINT_MAX,d0
        ble.s   .notmore
        move.l  #POINT_MAX,d0
.notmore:
        cmp.l   #-POINT_MAX,d0
        bge.s   .notless
        move.l  #-POINT_MAX,d0
.notless:
        movem.l (sp)+,d1-d3
        rts

; The curve chosen's points smoothed, if it is drawn: each made what it and those SMOOTH_FAR to each
; side of it are, SMOOTH_N times over (its two ends stay): a corner is round, a leap a slope
SMOOTH_FAR      equ     3
SMOOTH_N        equ     24
smooth: clr.l   said
        move.l  which,d0
        bsr     curve_at
        cmp.l   #SH_DRAWN,CV_SHAPE(a2)
        beq.s   .drawn
        move.l  #txt_nosmooth,said
        bra     redraw
.drawn: bsr     remember
        moveq   #SMOOTH_N-1,d7
.again: lea     new_points,a0                   ; (from as they are in new_points)
        move.w  #POINTS-1,d6
.copy:  move.w  (a1,d6.w*2),(a0,d6.w*2)
        dbf     d6,.copy
        move.w  #POINTS-2,d6
.point: move.w  d6,d1
        sub.w   #SMOOTH_FAR,d1
        bpl.s   .before
        moveq   #0,d1
.before:
        move.w  d6,d3
        add.w   #SMOOTH_FAR,d3
        cmp.w   #POINTS-1,d3
        bls.s   .after
        move.w  #POINTS-1,d3
.after: move.w  (a0,d6.w*2),d0
        ext.l   d0
        add.l   d0,d0
        move.w  (a0,d1.w*2),d2
        ext.l   d2
        add.l   d2,d0
        move.w  (a0,d3.w*2),d2
        ext.l   d2
        add.l   d2,d0
        addq.l  #2,d0
        asr.l   #2,d0
        move.w  d0,(a1,d6.w*2)
        subq.w  #1,d6
        bne.s   .point
        dbf     d7,.again
        bsr     make_all
        bra     redraw

; ── Its contents drawn ──────────────────────────────────────────────────────

draw:   suba.l  a0,a0                           ; the look's colours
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
        cmp.l   #CURVE_Z,which                  ; a line across: Z's own size …
        bne.s   .round0
        moveq   #CURVE_Z,d0
        bsr     span
        move.l  d2,d1
        bsr     own_size
        mulu.l  #IN_H-1,d0
        divu.l  d1,d0
        move.l  #IN_Y+IN_H-1,d2
        sub.l   d0,d2
        bra.s   .across
.round0:
        move.l  #IN_Y+(IN_H/2),d2               ; … or where 0 is, if both sides of it are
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
        moveq   #CURVES-1,d0                    ; the curves: the one chosen last, over the others
.other: cmp.l   which,d0
        beq.s   .later
        bsr     is_there
        beq.s   .later
        bsr     plot
.later: subq.l  #1,d0
        bpl.s   .other
        move.l  which,d0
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
        bra.s   .called
.plain: move.l  d7,d0                           ; (not there: dim)
        bsr     is_there
        bne.s   .called
        move.b  TH_TEXTDIM(a5),d3
.called:
        rom     ROM_GFXTEXT
        addq.l  #1,d7
        cmp.l   #CURVES,d7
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
.curve: move.l  which,d0
        bsr     describe
.say:   lea     line,a0
        bsr     fit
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
        move.l  which,d0                        ; before it), as far as there is room
        moveq   #0,d4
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
        moveq   #0,d1                           ; a number being typed: a field in its stepper's place
        move.w  editing,d1
        beq     none
        lea     form,a0
        rom     ROM_FORMFIND
        tst.l   d0
        beq     none
        move.l  d0,a1
        movem.w CTL_X(a1),d1-d4
        lea     typed,a0
        move.l  typed_at,d5
        rom     ROM_GUIFIELD
        bra     none

; The text A0 cut to the diagram's width, ".." at its end if it was
fit:    movem.l d0-d1/a1,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   #PLOT_W,d0
        bls.s   .fits
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
.cut:   subq.l  #1,a1                           ; a letter less, until it fits with them
        move.b  #'.',(a1)
        move.b  #'.',1(a1)
        clr.b   2(a1)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   #PLOT_W,d0
        bhi.s   .cut
.fits:  movem.l (sp)+,d0-d1/a1
        rts

; Curve D0's colour → D0 (A5 the look's)
ink_of: tst.l   d0
        bne.s   .y
        move.b  TH_ACCENT(a5),d0
        and.l   #$FF,d0
        rts
.y:     cmp.l   #CURVE_Z,d0
        beq.s   .z
        move.l  #C_Y,d0
        rts
.z:     move.l  #C_Z,d0
        rts

; Curve D0 drawn in its colour: a column at a time, its entry at the step there (the steps of the
; longer curve across; a shorter one over again), joined to the one before
plot:   movem.l d0-d7/a1-a4,-(sp)
        bsr     curve_at
        bsr     ink_of
        move.l  d0,d5
        move.l  (sp),d0
        bsr     span                            ; from the bottom of its scale (A1) to the top
        move.l  d1,a1
        move.l  d2,d6
        sub.l   d1,d6
        bne.s   .span
        moveq   #1,d6
.span:  moveq   #0,d7
.column:
        move.l  d7,d0
        mulu.l  steps,d0
        divu.l  #IN_W,d0
        divul.l CV_COUNT(a2),d1:d0
        move.l  (a3,d1.l*4),d0
        sub.l   a1,d0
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
        movem.l (sp)+,d0-d7/a1-a4
        rts

; ── The test ────────────────────────────────────────────────────────────────

; The ball and its way (A5 the look's colours): a cross through the middle, a dot for each frame of
; its way (as many as MAX_DOTS), put straight into the canvas, and the ball where it is now
draw_test:
        movem.l d0-d7/a0-a4,-(sp)
        lea     mades,a2                        ; a pixel a number; smaller, if they are too high to
        move.l  #65536,d2                       ; fit: scale, 16.16
        move.l  MK_HIGH(a2),d0
        sub.l   MK_LOW(a2),d0
        cmp.l   #ROOM_W,d0
        bls.s   .down
        move.l  #ROOM_W*65536,d2
        divu.l  d0,d2
.down:  move.l  MK_SIZE+MK_HIGH(a2),d0
        sub.l   MK_SIZE+MK_LOW(a2),d0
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
.way:   cmp.l   way_line,d6                     ; (where its dots lie in the canvas: worked out when the
        beq.s   .known                          ; curves change, not each frame)
        move.l  d6,way_line
        bsr     find_way
.known: lea     way,a0
        move.b  TH_TEXTDIM(a5),d4
        subq.w  #1,d7
.dot:   move.l  (a0)+,d0
        move.b  d4,(a4,d0.l)
        dbf     d7,.dot
        moveq   #CURVE_Z,d0                     ; the ball: as large as Z says …
        bsr     is_there
        beq.s   .nine
        move.l  step,d0
        bsr     place
        bsr     ball_size
        bsr     draw_ball
        bra.s   .done
.nine:  move.l  step,d0                         ; … or round, nine pixels across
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

; How large the ball is in frame D0: Z's entry then, of its own size → FP0 its radius
ball_size:
        movem.l d0/d3-d4/a1-a4,-(sp)
        move.l  d0,d4
        moveq   #CURVE_Z,d0
        bsr     curve_at
        bsr     entry_then
        fmove.l d0,fp0
        bsr     own_size
        fdiv.l  d0,fp0
        fmul.l  #Z_BALL,fp0
        fcmp.l  #Z_BALLMAX,fp0
        fble    .done
        fmove.l #Z_BALLMAX,fp0
.done:  movem.l (sp)+,d0/d3-d4/a1-a4
        rts

; The ball, its middle at D1, D2, its radius FP0, in the look's accent, with a light on it up at the left
draw_ball:
        movem.l d1-d2/d5,-(sp)
        moveq   #0,d5
        move.b  TH_ACCENT(a5),d5
        bsr.s   disc
        fcmp.l  #3,fp0                          ; (a small one: none)
        fblt    .done
        fmove.x fp0,fp1
        fmul.d  #0.35,fp1
        fmove.l fp1,d5
        sub.l   d5,d1
        sub.l   d5,d2
        fmul.d  #0.3,fp0
        move.l  #C_SHINE,d5
        bsr.s   disc
.done:  movem.l (sp)+,d1-d2/d5
        rts

; A round of colour D5, its middle at D1, D2, its radius FP0, as much of it as is in the diagram
disc:   movem.l d0-d4/d6-d7/a0-a1,-(sp)
        move.l  d1,a0
        move.l  d2,a1
        fmove.l fp0,d6                          ; the rows, from −D6 to D6
        move.l  d6,d7
        neg.l   d7
.row:   move.l  a1,d2
        add.l   d7,d2
        cmp.l   #IN_Y,d2
        blt.s   .next
        cmp.l   #IN_Y+IN_H,d2
        bge.s   .next
        move.l  d7,d0                           ; half of it there: √(r² − y²)
        muls.l  d0,d0
        fmove.x fp0,fp1
        fmul.x  fp1,fp1
        fsub.l  d0,fp1
        fmove.l fp1,d0
        tst.l   d0
        bpl.s   .some
        moveq   #0,d0
.some:  fmove.l d0,fp1
        fsqrt.x fp1,fp1
        fmove.l fp1,d0
        move.l  a0,d1
        sub.l   d0,d1
        move.l  a0,d3
        add.l   d0,d3
        addq.l  #1,d3
        cmp.l   #IN_X,d1
        bge.s   .left
        moveq   #IN_X,d1
.left:  cmp.l   #IN_X+IN_W,d3
        ble.s   .right
        move.l  #IN_X+IN_W,d3
.right: sub.l   d1,d3
        ble.s   .next
        moveq   #1,d4
        rom     ROM_GFXFILL
.next:  addq.l  #1,d7
        cmp.l   d6,d7
        ble.s   .row
        movem.l (sp)+,d0-d4/d6-d7/a0-a1
        rts

; The places of the first D7 dots of the ball's way in a canvas of D6 bytes a line, in way: as
; place gives them, thousands of them at once
find_way:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d7,d5
        lea     doc+DOC_CURVES,a2               ; each one's step, no more than its entries, and what
        lea     mades,a3                        ; is taken from twice an entry: twice its middle
        move.l  CV_STEP(a2),d0
        divul.l CV_COUNT(a2),d1:d0
        move.l  d1,step_x
        move.l  CV_SIZE+CV_STEP(a2),d0
        divul.l CV_SIZE+CV_COUNT(a2),d1:d0
        move.l  d1,step_y
        move.l  MK_LOW(a3),d0
        add.l   MK_HIGH(a3),d0
        move.l  MK_SIZE+MK_LOW(a3),d1
        add.l   MK_SIZE+MK_HIGH(a3),d1
        move.l  d0,a2
        move.l  d1,a3
        lea     tables,a0
        lea     tables+(MAX_ENTRIES*4),a1
        move.l  scale,d2
        lea     way,a4
        moveq   #17,d7
        moveq   #0,d0                           ; (the entries X and Y are at)
        moveq   #0,d3
.dot:   move.l  (a0,d0.l*4),d1
        add.l   d1,d1
        sub.l   a2,d1
        muls.l  d2,d1
        add.l   #65536+(MID_X*131072),d1
        asr.l   d7,d1
        move.l  (a1,d3.l*4),d4
        add.l   d4,d4
        sub.l   a3,d4
        muls.l  d2,d4
        add.l   #65536+(MID_Y*131072),d4
        asr.l   d7,d4
        mulu.l  d6,d4
        add.l   d1,d4
        move.l  d4,(a4)+
        add.l   step_x,d0
        cmp.l   doc+DOC_CURVES+CV_COUNT,d0
        blo.s   .inx
        sub.l   doc+DOC_CURVES+CV_COUNT,d0
.inx:   add.l   step_y,d3
        cmp.l   doc+DOC_CURVES+CV_SIZE+CV_COUNT,d3
        blo.s   .iny
        sub.l   doc+DOC_CURVES+CV_SIZE+CV_COUNT,d3
.iny:   subq.l  #1,d5
        bne.s   .dot
        movem.l (sp)+,d0-d7/a0-a4
        rts

; Frame D0 → D1, D2 where the ball's middle is then, in its contents: X's entry across and Y's
; down, from the middle of what each may be, at scale
place:  movem.l d0/d3-d4/a1-a4,-(sp)
        move.l  d0,d4
        moveq   #0,d0
        bsr     curve_at
        bsr     .off
        move.l  d0,d1
        add.l   #MID_X,d1
        moveq   #1,d0
        bsr     curve_at
        bsr     .off
        move.l  d0,d2
        add.l   #MID_Y,d2
        movem.l (sp)+,d0/d3-d4/a1-a4
        rts
; (the curve A2–A4's entry in frame D4, as far from its middle as it is drawn → D0)
.off:   bsr.s   entry_then
        add.l   d0,d0                           ; (twice as far as it is from its middle)
        sub.l   MK_LOW(a4),d0
        sub.l   MK_HIGH(a4),d0
        muls.l  scale,d0
        add.l   #65536,d0
        asr.l   #8,d0
        asr.l   #8,d0
        asr.l   #1,d0
        rts

; Frame D4's entry in the table A3 of the curve A2 → D0 (D3 lost)
entry_then:
        move.l  d4,d0
        divul.l CV_COUNT(a2),d3:d0              ; (its frames begin again with its entries: a small number first)
        move.l  d3,d0
        mulu.l  CV_STEP(a2),d0
        divul.l CV_COUNT(a2),d3:d0
        move.l  (a3,d3.l*4),d0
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

press:  tst.w   editing                         ; (a number being typed: that is it)
        beq.s   .typed
        bsr     accept
.typed: clr.w   pen
        clr.w   sliding
        lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT                     ; → its id, and in the upper word the part
        move.l  d0,d3
        swap    d3
        ext.l   d3                              ; (a stepper's side: −1 or 1)
        tst.w   shape                           ; the shapes' menu open: a shape, or closed again
        beq.s   .closed
        clr.w   shape
        cmp.w   #ID_SHAPE,d0
        bne     redraw
        tst.l   d3
        bmi     redraw
        bra     choose_shape
.closed:
        tst.w   d0
        bne.s   .control
        tst.w   testing                         ; the diagram: drawn in
        bne     redraw
        cmp.l   #IN_X,d1
        blt     redraw
        cmp.l   #IN_X+IN_W,d1
        bge     redraw
        cmp.l   #IN_Y,d2
        blt     redraw
        cmp.l   #IN_Y+IN_H,d2
        bge     redraw
        bra     pen_down
.control:
        cmp.w   #ID_SHAPE,d0
        bne.s   .notshape
        move.w  #1,shape                        ; (its value's upper word: its menu open)
        bra     redraw
.notshape:
        cmp.w   #ID_COPY,d0
        beq     copy_one
        cmp.w   #ID_BOTH,d0
        beq     copy_both
        cmp.w   #ID_TEST,d0
        beq     test
        cmp.w   #ID_WHICH,d0
        beq     .which
        lea     steppers,a3
.each:  tst.w   SP_ID(a3)
        beq.s   .notstep
        cmp.w   SP_ID(a3),d0
        beq     .step
        lea     SP_SIZE(a3),a3
        bra.s   .each
.notstep:
        and.l   #$FFFF,d3                       ; one of several, or the slider's value
        move.w  d0,d4
        bsr     chosen_at
        lea     CV_RANGE(a2),a0
        cmp.w   #ID_RANGE,d4
        beq.s   .set
        lea     doc+DOC_ENTRY,a0
        cmp.w   #ID_SIZE,d4
        beq.s   .set
        lea     doc+DOC_AS,a0
        cmp.w   #ID_AS,d4
        beq.s   .set
        cmp.w   #ID_EXAMPLE,d4
        beq.s   .example
        cmp.w   #ID_PHASE,d4
        bne     redraw
        move.w  #1,sliding                      ; the slider, its value going with the pointer
        bsr     remember
        move.l  d3,CV_PHASE(a2)
        bra.s   .made
.set:   cmp.l   (a0),d3
        beq     redraw
        bsr     remember
        move.l  d3,(a0)
.made:  bsr     make_all
        bra     redraw
.example:
        move.l  d3,example
        clr.l   said
        bra     redraw
.which: and.l   #$FFFF,d3                       ; another curve's controls
        cmp.l   #CURVE_Z,d3
        bhi     none
        clr.l   said
        move.l  d3,d0
        bsr     is_there
        bne.s   .there
        bsr     remember                        ; Z, not there yet: it is now
        move.l  #Z_HEIGHT,doc+DOC_Z+CV_HEIGHT
        move.l  #txt_z,said
.there: move.l  d3,which
        bsr     make_all
        bra     redraw
.step:  move.l  d1,d4                           ; < or >, as wide as they are high at its ends: the
        moveq   #0,d1                           ; choice before or after what it is
        move.w  d0,d1
        lea     form,a0
        rom     ROM_FORMFIND
        move.l  d0,a0
        movem.w CTL_X(a0),d0-d2/d5              ; (its place, its width, its height)
        sub.l   d0,d4
        cmp.l   d5,d4
        blt.s   .arrow
        sub.l   d5,d2
        cmp.l   d2,d4
        blt.s   .type
.arrow: bsr     stepped
        bra     redraw
.type:  move.w  SP_ID(a3),editing               ; between them: typed
        bsr     type_at
        bra     redraw

; Shape D3 chosen: Drawn is the curve as it was drawn before, or as it is, to be drawn on
choose_shape:
        bsr     chosen_at
        cmp.l   CV_SHAPE(a2),d3
        beq     redraw
        cmp.l   #SHAPES,d3
        bhs     redraw
        bsr     remember
        cmp.l   #SH_DRAWN,d3
        bne.s   .set
        tst.l   CV_DRAWN(a2)
        bne.s   .set
        move.l  which,d0
        bsr     bake
.set:   move.l  d3,CV_SHAPE(a2)
        bsr     make_all
        cmp.l   #SH_DRAWN,d3
        bne     redraw
        move.l  #txt_draw,said
        bra     redraw

; The button held after a press: the curve drawn on, or the slider's value following the pointer
drag:   tst.w   pen
        bne     pen_move
        tst.w   sliding
        beq     none
        lea     form,a0
        lea     values,a1
        rom     ROM_FORMHIT
        cmp.w   #ID_PHASE,d0
        bne     none
        swap    d0
        and.l   #$FFFF,d0
        move.l  d0,d3
        bsr     chosen_at
        cmp.l   CV_PHASE(a2),d3
        beq     none
        move.l  d3,CV_PHASE(a2)
        bsr     make_all
        bra     redraw

; ── The steppers ────────────────────────────────────────────────────────────

; The stepper A3 a choice on (D3 > 0) or back: the nearest of its list past what it is
stepped:
        movem.l d0-d2/a0/a2,-(sp)
        bsr     chosen_at
        move.w  SP_AT(a3),d1
        move.l  (a2,d1.w),d1                    ; (what it is)
        move.l  SP_LIST(a3),a0
        bsr     z_height
        bne.s   .list
        lea     height2_list,a0                 ; (Z's height: none too)
.list:  move.l  d1,d0
        tst.l   d3
        bmi.s   .back
.on:    move.l  (a0)+,d2                        ; the first above it
        bmi.s   .done
        cmp.l   d1,d2
        bls.s   .on
        move.l  d2,d0
        bra.s   .done
.back:  move.l  (a0)+,d2                        ; the last below it
        bmi.s   .done
        cmp.l   d1,d2
        bhs.s   .done
        move.l  d2,d0
        bra.s   .back
.done:  bsr     set_number
        movem.l (sp)+,d0-d2/a0/a2
        rts

; Is the stepper A3 Z's height, which may be none? → Z set if it is
z_height:
        cmp.l   #CURVE_Z,which
        bne.s   .no
        cmp.w   #ID_HEIGHT,SP_ID(a3)
.no:    rts

; The stepper A3's number of the curve chosen set to D0, if it is another
set_number:
        movem.l d1/a2,-(sp)
        move.w  SP_AT(a3),d1
        bsr     chosen_at
        cmp.l   (a2,d1.w),d0
        beq.s   .same
        bsr     remember
        move.l  d0,(a2,d1.w)
        bsr     make_all
.same:  movem.l (sp)+,d1/a2
        rts

; The stepper A3's number to be typed: as it is, its cursor at its end; the first letter typed
; replaces it
type_at:
        movem.l d0-d1/a1-a2,-(sp)
        bsr     chosen_at
        move.w  SP_AT(a3),d1
        move.l  (a2,d1.w),d0
        lea     typed,a1
        bsr     put_value
        move.l  a1,d0
        sub.l   #typed,d0
        move.l  d0,typed_at
        move.w  #1,fresh
        clr.l   said
        movem.l (sp)+,d0-d1/a1-a2
        rts

; What is typed is the number, as near as it may be (nothing typed: as it was) → A3 its stepper
accept: movem.l d0-d2/a0,-(sp)
        lea     steppers,a3
.each:  move.w  SP_ID(a3),d0
        beq.s   .done
        cmp.w   editing,d0
        beq.s   .this
        lea     SP_SIZE(a3),a3
        bra.s   .each
.this:  lea     typed,a0
        bsr     read_number
        bmi.s   .done
        cmp.w   #ID_WAVES,SP_ID(a3)
        beq.s   .quarters
        cmp.w   #ID_WAVES2,SP_ID(a3)
        beq.s   .quarters
        divu.l  #100,d0                         ; (hundredths: a whole number)
        bra.s   .limits
.quarters:
        lsl.l   #2,d0
        add.l   #50,d0
        divu.l  #100,d0
.limits:
        bsr     z_height
        beq.s   .least
        cmp.l   SP_LEAST(a3),d0
        bhs.s   .least
        move.l  SP_LEAST(a3),d0
.least: cmp.l   SP_MOST(a3),d0
        bls.s   .most
        move.l  SP_MOST(a3),d0
.most:  bsr     set_number
.done:  clr.w   editing
        movem.l (sp)+,d0-d2/a0
        rts

; The number A0 begins with, in hundredths: "12", "2.5", "1/4" → D0, −1 (and N) if there is none
read_number:
        movem.l d1-d4,-(sp)
        moveq   #0,d0
        moveq   #0,d2                           ; (its digits)
.digit: moveq   #0,d1
        move.b  (a0)+,d1
        cmp.b   #' ',d1
        beq.s   .digit
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .after
        addq.l  #1,d2
        cmp.l   #4000000,d0                     ; (more than any may be)
        bhs.s   .digit
        mulu.l  #10,d0
        add.l   d1,d0
        bra.s   .digit
.after: tst.l   d2
        beq.s   .not
        mulu.l  #100,d0
        cmp.b   #'/'-'0',d1
        beq.s   .over
        cmp.b   #'.'-'0',d1
        beq.s   .point
        cmp.b   #','-'0',d1
        bne.s   .done
.point: moveq   #10,d3
.part:  moveq   #0,d1                           ; tenths, hundredths
        move.b  (a0)+,d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .done
        mulu.l  d3,d1
        add.l   d1,d0
        divu.l  #10,d3
        bne.s   .part
        bra.s   .done
.over:  moveq   #0,d1                           ; a part of one: over a digit
        move.b  (a0)+,d1
        sub.b   #'0',d1
        beq.s   .done
        cmp.b   #9,d1
        bhi.s   .done
        divu.l  d1,d0
.done:  movem.l (sp)+,d1-d4
        tst.l   d0
        rts
.not:   moveq   #-1,d0
        movem.l (sp)+,d1-d4
        tst.l   d0
        rts

; ── Keys ────────────────────────────────────────────────────────────────────

; Cmd+C copies the curve chosen, Shift+Cmd+C both; Cmd+Z takes a change back; Space starts and stops
; the test
key:    tst.w   editing
        bne     typing
        btst    #3,d3
        bne.s   .cmd
        cmp.l   #' ',d1
        beq     test
        cmp.l   #KEY_ESC,d2                     ; Esc: the shapes' menu closed, the test stopped
        bne     none
        tst.w   shape
        beq.s   .notopen
        clr.w   shape
        bra     redraw
.notopen:
        tst.w   testing
        bne     test
        bra     none
.cmd:   tst.l   d1
        bne     none
        cmp.l   #KEY_C,d2
        bne.s   .notc
        btst    #0,d3
        bne     copy_both
        bra     copy_one
.notc:  cmp.l   #KEY_S,d2
        bne.s   .nots
        btst    #0,d3
        bne     menu_saveas
        bra     menu_save
.nots:  cmp.l   #KEY_Z,d2
        beq     undo
        cmp.l   #KEY_N,d2
        beq     menu_new
        cmp.l   #KEY_O,d2
        beq     menu_open
        cmp.l   #KEY_E,d2
        beq     menu_source
        bra     none

; … while a number is typed: Return is it, Tab too and goes on to the next, Esc lets it be
typing: cmp.l   #KEY_RETURN,d2
        beq     .return
        cmp.l   #KEY_PADENTER,d2
        beq     .return
        cmp.l   #13,d1
        beq     .return
        cmp.l   #KEY_TAB,d2
        beq     .tab
        cmp.l   #9,d1
        beq     .tab
        cmp.l   #KEY_ESC,d2
        beq     .esc
        cmp.l   #27,d1
        beq     .esc
        tst.w   fresh                           ; (the first letter, or Backspace: what was there gone)
        beq.s   .key
        btst    #3,d3
        bne.s   .key
        clr.w   fresh
        cmp.l   #' ',d1
        bhs.s   .clear
        cmp.l   #KEY_BACKSPACE,d2
        bne.s   .key
.clear: clr.b   typed
        clr.l   typed_at
.key:   lea     typed,a0
        moveq   #TYPED_MAX,d4
        move.l  typed_at,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi.s   .other
        and.l   #$FFFF,d0
        move.l  d0,typed_at
        bra     redraw
.other: btst    #3,d3                           ; (a command: with what is typed)
        beq     none
        bsr     accept
        bra     key
.return:
        bsr     accept
        bra     redraw
.esc:   clr.w   editing
        bra     redraw
.tab:   bsr     accept
        lea     SP_SIZE(a3),a3                  ; (a row's own order; after the last, the first)
        tst.w   SP_ID(a3)
        bne.s   .next
        lea     steppers,a3
.next:  move.w  SP_ID(a3),editing
        bsr     type_at
        bra     redraw

; ── Copied, exported ────────────────────────────────────────────────────────

; The curve chosen onto the clipboard, as a source reads it
copy_one:
        moveq   #EX_X,d0
        move.l  which,d1
        lsl.l   d1,d0
        bsr     put_curves
        move.l  #txt_copied,said
        bra.s   copied

; … or all there are, X, Y and then Z
copy_both:
        bsr.s   all_there
        bsr     put_curves
        move.l  #txt_copied2,said
        btst    #CURVE_Z,d0
        beq.s   copied
        move.l  #txt_copiedz,said
copied: tst.l   example
        beq.s   .put
        move.l  #txt_copied3,said
.put:   move.l  a1,d0
        sub.l   #out,d0
        move.l  #out,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     redraw

; → D0 the curves there are (EX_…)
all_there:
        moveq   #CURVE_Z,d0
        bsr     is_there
        beq.s   .two
        moveq   #EX_X|EX_Y|EX_Z,d0
        rts
.two:   moveq   #EX_X|EX_Y,d0
        rts

; The curves D0 (EX_…, those that are to be there) in out, X, Y and Z, after the example if one is wanted (A1
; at the end)
put_curves:
        movem.l d0/d2,-(sp)
        move.l  d0,d2
        lea     out,a1
        tst.l   example
        beq.s   .across
        bsr     put_example
.across:
        btst    #0,d2
        beq.s   .down
        moveq   #0,d0
        bsr     put_curve
.down:  btst    #1,d2
        beq.s   .large
        moveq   #CURVE_Y,d0
        bsr     put_curve
.large: btst    #2,d2
        beq.s   .done
        moveq   #CURVE_Z,d0
        bsr     put_curve
.done:  movem.l (sp)+,d0/d2
        rts

        include "curves_example.i"

; Curve D0 at A1 (A1 at its end), as a source reads it: what it is, as a remark; its name on a line
; (assembler); its numbers, A_LINE a line
put_curve:
        movem.l d0-d1/d4/a0/a2-a4,-(sp)
        lea     txt_remark,a0
        tst.l   doc+DOC_AS
        beq.s   .what
        lea     txt_rem,a0
.what:  bsr     copy
        bsr     describe
        move.b  #10,(a1)+
        tst.l   doc+DOC_AS
        bne.s   .lines
        lea     txt_names,a0
        bsr     nth
        bsr     copy
        move.b  #10,(a1)+
.lines: moveq   #0,d4
        move.l  a1,a0
        bsr     curve_at
        move.l  a0,a1
        move.l  CV_COUNT(a2),d1
.line:  bsr     put_line
        move.b  #10,(a1)+
        cmp.l   d1,d4
        blo.s   .line
        clr.b   (a1)
        movem.l (sp)+,d0-d1/d4/a0/a2-a4
        rts

; The numbers of the curve chosen alone in out, as they lie in memory → D2 their bytes
put_table:
        movem.l d0-d1/a0-a4,-(sp)
        move.l  which,d0
        bsr     curve_at
        lea     out,a0
        move.l  CV_COUNT(a2),d1
        move.l  doc+DOC_ENTRY,d2
.each:  move.l  (a3)+,d0
        tst.l   d2
        beq.s   .byte
        cmp.l   #1,d2
        beq.s   .word
        move.l  d0,(a0)+
        bra.s   .next
.word:  move.w  d0,(a0)+
        bra.s   .next
.byte:  move.b  d0,(a0)+
.next:  subq.l  #1,d1
        bne.s   .each
        move.l  a0,d2
        sub.l   #out,d2
        movem.l (sp)+,d0-d1/a0-a4
        rts

; ── Text ────────────────────────────────────────────────────────────────────

; Curve D0 at A1 (A1 at its 0): "X: Sine: 256 entries, 1 wave, -127 to 127, 512 bytes", with a second
; wave "…, 1 wave, 3 waves 20 high, …"
describe:
        movem.l d0-d2/a0/a2-a4,-(sp)
        lea     txt_xy,a0
        lea     (a0,d0.l*2),a0
        bsr     copy
        lea     txt_colon,a0
        bsr     copy
        bsr     is_there                        ; (Z, not there)
        bne.s   .there
        lea     txt_noz,a0
        bsr     copy
        movem.l (sp)+,d0-d2/a0/a2-a4
        rts
.there: cmp.l   #CURVE_Z,d0                     ; (D2 the least there may be: Z's entries are over 0)
        seq     d2
        ext.w   d2
        ext.l   d2
        neg.l   d2
        move.l  a1,a0
        bsr     curve_at
        move.l  a0,a1
        lea     shape_names,a0
        move.l  CV_SHAPE(a2),d0
        bsr     nth
        bsr     copy
        lea     txt_colon,a0
        bsr     copy
        move.l  CV_COUNT(a2),d0
        bsr     number
        lea     txt_entries,a0
        bsr     copy
        move.l  CV_WAVES(a2),d0
        bsr     waves
        lea     txt_comma,a0
        bsr     copy
        tst.l   CV_HEIGHT2(a2)
        beq.s   .one
        move.l  CV_WAVES2(a2),d0
        bsr     waves
        move.b  #' ',(a1)+
        move.l  CV_HEIGHT2(a2),d0
        bsr     number
        lea     txt_high,a0
        bsr     copy
.one:   move.l  MK_LOW(a4),d0
        bne.s   .low
        move.l  d2,d0
.low:   bsr     number
        lea     txt_to,a0
        bsr     copy
        move.l  MK_HIGH(a4),d0
        bsr     number
        lea     txt_comma,a0
        bsr     copy
        move.l  CV_COUNT(a2),d0
        move.l  doc+DOC_ENTRY,d1
        lsl.l   d1,d0
        bsr     number
        lea     txt_bytes,a0
        bsr     copy
        tst.l   MK_CUT(a4)                      ; its height cut to what an entry holds: said
        beq.s   .done
        lea     txt_over0,a0
        cmp.l   #2,MK_CUT(a4)
        beq.s   .which
        lea     txt_cut,a0
        bsr     copy
        lea     txt_byte,a0
        tst.l   doc+DOC_ENTRY
        beq.s   .which
        lea     txt_word,a0
.which: bsr     copy
.done:  movem.l (sp)+,d0-d2/a0/a2-a4
        rts

; D0 quarters of waves in words at A1: "1/2 wave", "1 wave", "2.5 waves"
waves:  move.l  a0,-(sp)
        bsr     quarters
        lea     txt_wave,a0
        cmp.l   #4,d0
        bls.s   .one
        lea     txt_waves,a0
.one:   bsr     copy
        move.l  (sp)+,a0
        rts

; D0 quarters as a number at A1 (A1 at its 0): "1/4", "1/2", "3/4", "1", "2.25", "2.5"
quarters:
        movem.l d0-d1/a0,-(sp)
        move.l  d0,d1
        and.l   #3,d1
        lsr.l   #2,d0
        bne.s   .whole
        lea     txt_parts,a0
        move.l  d1,d0
        bsr     nth
        bra.s   .put
.whole: bsr     number
        lea     txt_after,a0
        move.l  d1,d0
        bsr     nth
.put:   bsr     copy
        movem.l (sp)+,d0-d1/a0
        rts

; The test, at A1 (A1 at its 0): "A step a frame: round again in 256 frames (4.3 s)", or, if they do not
; take one entry a frame each, "X 2 and Y 3 entries a frame: …", with Z "X 2, Y 3 and Z 1 a frame: …"
describe_test:
        movem.l d0-d2/a0/a2,-(sp)
        lea     doc+DOC_CURVES,a2
        lea     txt_step,a0
        move.l  CV_STEP(a2),d0
        move.l  CV_SIZE+CV_STEP(a2),d1
        moveq   #0,d2                           ; (Z's, if it is there)
        tst.l   doc+DOC_Z+CV_HEIGHT
        bne.s   .z
        tst.l   doc+DOC_Z+CV_HEIGHT2
        beq.s   .noz
.z:     move.l  doc+DOC_Z+CV_STEP,d2
.noz:   cmp.l   #1,d0
        bne.s   .steps
        cmp.l   #1,d1
        bne.s   .steps
        cmp.l   #1,d2
        bls.s   .round
.steps: lea     txt_stepx,a0
        bsr     copy
        bsr     number
        lea     txt_stepy,a0
        tst.l   d2
        beq.s   .y
        lea     txt_stepy3,a0
.y:     bsr     copy
        move.l  d1,d0
        bsr     number
        lea     txt_steps,a0
        tst.l   d2
        beq.s   .round
        lea     txt_stepz,a0
        bsr     copy
        move.l  d2,d0
        bsr     number
        lea     txt_steps3,a0
.round: bsr     copy
        cmp.l   #NEVER,period
        bne.s   .again
        lea     txt_never,a0
        bsr     copy
        movem.l (sp)+,d0-d2/a0/a2
        rts
.again: lea     txt_round,a0
        bsr     copy
        move.l  period,d0
        bsr     number
        lea     txt_frames,a0
        bsr     copy
        move.l  period,d0                       ; (tenths of a second)
        addq.l  #FRAMES/20,d0
        divu.l  #FRAMES/10,d0
        moveq   #0,d1
        divul.l #10,d1:d0
        bsr     number
        move.b  #'.',(a1)+
        add.b   #'0',d1
        move.b  d1,(a1)+
        lea     txt_seconds,a0
        bsr     copy
        movem.l (sp)+,d0-d2/a0/a2
        rts

; A line of curve D0's table at A1 (A1 at its end), from entry D4 (D4 at the next line's first):
; what it begins with, then its numbers with commas between
put_line:
        movem.l d0-d3/a0/a2-a4,-(sp)
        move.l  a1,a0
        bsr     curve_at
        move.l  a0,a1
        tst.l   doc+DOC_AS
        beq.s   .asm
        lea     txt_data,a0
        bsr     copy
        bra.s   .numbers
.asm:   lea     txt_indent,a0
        bsr     copy
        lea     txt_sizes,a0                    ; dc.b, dc.w or dc.l
        move.l  doc+DOC_ENTRY,d0
        bsr     nth
        bsr     copy
.numbers:
        moveq   #A_LINE-1,d3
.number:
        move.l  (a3,d4.l*4),d0
        bsr     number
        addq.l  #1,d4
        cmp.l   CV_COUNT(a2),d4
        bhs.s   .done
        move.b  #',',(a1)+
        dbf     d3,.number
        subq.l  #1,a1                           ; (no comma after a line's last)
.done:  clr.b   (a1)
        movem.l (sp)+,d0-d3/a0/a2-a4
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
nth:    move.l  d0,-(sp)
        and.w   #$FF,d0
        bra.s   .count
.skip:  tst.b   (a0)+
        bne.s   .skip
.count: dbf     d0,.skip
        move.l  (sp)+,d0
        rts

; The text A0 at A1, A1 at its 0
copy:   move.b  (a0)+,(a1)+
        bne.s   copy
        subq.l  #1,a1
        rts

; → A0 the path A0's last part (after its last /)
last_part:
        move.l  a1,-(sp)
        move.l  a0,a1
.scan:  tst.b   (a1)
        beq.s   .done
        cmp.b   #'/',(a1)+
        bne.s   .scan
        move.l  a1,a0
        bra.s   .scan
.done:  move.l  (sp)+,a1
        rts

; The window's title: the file's name (a star before it when it is changed and not saved)
make_title:
        movem.l a0-a1,-(sp)
        lea     title,a1
        lea     doc_path,a0
        bsr     last_part
        tst.b   (a0)
        bne.s   .named
        lea     txt_title,a0
        bra.s   .put
.named: tst.w   modified
        beq.s   .put
        move.b  #'*',(a1)+
        move.b  #' ',(a1)+
.put:   bsr     copy
        movem.l (sp)+,a0-a1
        rts

; ── The menu, files ─────────────────────────────────────────────────────────

menu_chosen:
        tst.w   editing
        beq.s   .typed
        bsr     accept
.typed: cmp.w   #M_NEW,d1
        beq     menu_new
        cmp.w   #M_OPEN,d1
        beq     menu_open
        cmp.w   #M_SAVE,d1
        beq     menu_save
        cmp.w   #M_SAVEAS,d1
        beq     menu_saveas
        cmp.w   #M_SOURCE,d1
        beq     menu_source
        cmp.w   #M_TABLE,d1
        beq     menu_table
        cmp.w   #M_UNDO,d1
        beq     undo
        cmp.w   #M_COPY,d1
        beq     copy_one
        cmp.w   #M_BOTH,d1
        beq     copy_both
        cmp.w   #M_SMOOTH,d1
        beq     smooth
        cmp.w   #M_TEST,d1
        beq     test
        bra     none

menu_new:
        bsr     thrown_away
        bne     redraw
        bsr     new_doc
        bra     redraw

menu_open:
        bsr     thrown_away
        bne     redraw
        moveq   #FS_OPEN,d0
        moveq   #M_OPEN,d1
        lea     doc_path,a0
        tst.b   (a0)
        bne.s   .from
        sub.l   a0,a0
.from:  lea     kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; What would be lost asked about → Z set if it may be
thrown_away:
        bsr     to_ask
        beq.s   .may
        lea     txt_asknew,a0
        lea     txt_asknew_buttons,a1
        lea     txt_title,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT                       ; → 1 Throw Away, 2 Cancel
        cmp.l   #1,d0
.may:   rts

menu_save:
        lea     doc_path,a0
        tst.b   (a0)
        beq.s   menu_saveas
        bsr     save_doc
        bra     saved
menu_saveas:
        bsr     ask_save_as
        bra     redraw

; The file sheet to save as (where it is, or curves.curves at the drive's top)
ask_save_as:
        lea     doc_path,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_untitled,a0
.named: moveq   #FS_SAVE,d0
        moveq   #M_SAVEAS,d1
        lea     kinds,a1
        lea     txt_t_save,a2
        bra     fs_start

; Export Source: all there are, as Copy Both gives them, in a file: .s, or .bas
menu_source:
        lea     txt_dot_s,a2
        lea     kinds_s,a3
        tst.l   doc+DOC_AS
        beq.s   .asm
        lea     txt_dot_bas,a2
        lea     kinds_bas,a3
.asm:   moveq   #0,d0
        bsr     name_beside
        moveq   #M_SOURCE,d1
        lea     txt_t_source,a2
        bra.s   ask_export
; Export Table: the numbers of the curve chosen, for incbin
menu_table:
        lea     txt_dot_bin,a2
        lea     kinds_bin,a3
        moveq   #1,d0
        bsr     name_beside
        moveq   #M_TABLE,d1
        lea     txt_t_table,a2
ask_export:
        moveq   #FS_SAVE,d0
        lea     export_path,a0
        move.l  a3,a1
        bsr     fs_start
        bra     redraw

; In export_path, the file's own path (or /curve) with the ending A2 in place of its own; D0 = 1: the
; curve chosen's name before it (curve_x.bin)
name_beside:
        movem.l d0-d1/a0-a2,-(sp)
        lea     export_path,a1
        lea     doc_path,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_curve,a0
.named: bsr     copy
        lea     export_path,a0
        bsr     last_part
        move.l  a0,d1                           ; back to its last dot, if it has one
        move.l  a1,a0
.dot:   cmp.l   d1,a0
        bls.s   .cut
        cmp.b   #'.',-(a0)
        bne.s   .dot
        move.l  a0,a1
.cut:   tst.l   d0
        beq.s   .end
        move.b  #'_',(a1)+
        move.b  #'x',(a1)
        move.l  which,d0
        add.b   d0,(a1)+
.end:   move.l  a2,a0
        bsr     copy
        movem.l (sp)+,d0-d1/a0-a2
        rts

; The file sheet's path chosen (A0, D1 what for)
fs_chosen:
        cmp.w   #M_OPEN,d1
        bne.s   .notopen
        bsr     load_doc
        bra     redraw
.notopen:
        cmp.w   #M_SAVEAS,d1
        beq.s   .saveas
        move.l  a0,-(sp)
        cmp.w   #M_SOURCE,d1
        bne.s   .table
        bsr     all_there
        bsr     put_curves
        move.l  a1,d2
        sub.l   #out,d2
        bra.s   .write
.table: bsr     put_table
.write: move.l  (sp)+,a0
        lea     out,a2
        bsr     write_file
        bne     redraw
        lea     told,a1                         ; "Saved: curve_x.bin"
        move.l  a0,-(sp)
        lea     txt_saved,a0
        bsr     copy
        move.l  (sp)+,a0
        bsr     last_part
        bsr     copy
        move.l  #told,said
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.saveas:
        bsr     save_doc
saved:  bne     redraw
        tst.w   after_save                      ; (saved as it was to close: closed)
        beq.s   .stay
        clr.w   after_save
        moveq   #APP_CLOSE,d0
        rts
.stay:  bsr     make_title
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; What there is saved at A0, its file from then on → Z set if it was
save_doc:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     doc_file
        bsr     write_file
        bne.s   .done
        lea     doc_path,a1
        cmp.l   a0,a1
        beq.s   .same
        bsr     copy
.same:  clr.w   modified
        move.l  #txt_saved_own,said
        moveq   #0,d0
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; What a file of it is: → A2, D2 its bytes. Without Z it is one that Curves before 0.18.0 opens too
doc_file:
        lea     doc,a2
        move.l  #DOC_LEN1,d2
        move.l  #1,DOC_VERSION(a2)
        tst.l   DOC_Z+CV_HEIGHT(a2)
        bne.s   .z
        tst.l   DOC_Z+CV_HEIGHT2(a2)
        beq.s   .done
.z:     move.l  #DOC_LEN,d2
        move.l  #2,DOC_VERSION(a2)
.done:  rts

; D2 bytes from A2 written to the file A0 → Z set if they were (else said)
write_file:
        movem.l d0-d4/a0,-(sp)
        move.l  d2,d4
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  a2,a0
        move.l  d4,d2
        rom     ROM_WRITE
        move.l  d0,d2
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d4,d2
        beq.s   .done
.fail:  move.l  #txt_notsaved,said
        moveq   #1,d0
.done:  movem.l (sp)+,d0-d4/a0
        rts

; The file A0 opened: what it has in place of what there was → Z set if it was
load_doc:
        movem.l d0-d4/a0-a3,-(sp)
        lea     out,a1                          ; (a byte more than it may be)
        move.l  #DOC_LEN+1,d1
        rom     ROM_LOAD
        lea     out,a1
        moveq   #1,d3                           ; (its version by its length)
        cmp.l   #DOC_LEN1,d0
        beq.s   .long
        moveq   #2,d3
        cmp.l   #DOC_LEN,d0
        bne     .not
.long:  cmp.l   #"CRVS",(a1)
        bne     .not
        cmp.l   DOC_VERSION(a1),d3
        bne     .not
        cmp.l   #2,DOC_ENTRY(a1)
        bhi     .not
        cmp.l   #1,DOC_AS(a1)
        bhi     .not
        lea     DOC_CURVES(a1),a2
        lea     limits,a3
        moveq   #2-1,d1
.curve: bsr     .may
        bne     .not
        dbf     d1,.curve
        move.w  #(2*POINTS)-1,d1
        bsr     .points
        cmp.l   #1,d3
        beq.s   .copied
        lea     limits_z,a3                     ; Z and its points
        bsr     .may
        bne     .not
        move.w  #POINTS-1,d1
        bsr     .points
.copied:
        bsr     no_z
        lea     doc,a2
        move.w  #(DOC_LEN1/4)-1,d1
        cmp.l   #1,d3
        beq.s   .copy
        move.w  #(DOC_LEN/4)-1,d1
.copy:  move.l  (a1)+,(a2)+
        dbf     d1,.copy
        lea     doc_path,a1
        cmp.l   a0,a1
        beq.s   .path
        bsr     copy
.path:  clr.w   modified
        clr.w   undo_n
        clr.w   editing
        clr.l   which
        clr.l   said
        bsr     make_all
        movem.l (sp)+,d0-d4/a0-a3
        cmp.w   d0,d0
        rts
.not:   move.l  #txt_notcurves,said
        movem.l (sp)+,d0-d4/a0-a3
        moveq   #1,d0
        rts
; (the curve A2's numbers what each may be, as A3 has it? → Z set if so, A2 after them)
.may:   movem.l d2/a3,-(sp)
        moveq   #(CV_SIZE/4)-1,d2
.number:
        move.l  (a2)+,d0
        cmp.l   (a3)+,d0
        blo.s   .cannot
        cmp.l   (a3)+,d0
        bhi.s   .cannot
        dbf     d2,.number
        moveq   #0,d0
.cannot:
        movem.l (sp)+,d2/a3
        rts
; (D1 + 1 points from A2 on: −32768 is not one)
.points:
        cmp.w   #-32768,(a2)
        bne.s   .right
        addq.w  #1,(a2)
.right: addq.l  #2,a2
        dbf     d1,.points
        rts

; The file sheet
        include "../files.s"

        data

menu:   dc.l    txt_m_file
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    0
        dc.l    0
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_SOURCE
        dc.l    txt_m_source
        dc.w    M_TABLE
        dc.l    txt_m_table
        dc.w    MENU_MORE
        dc.l    txt_m_edit
        dc.w    M_UNDO
        dc.l    txt_m_undo
        dc.w    0
        dc.l    0
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    M_BOTH
m_both: dc.l    txt_m_both                      ; (or txt_m_all)
        dc.w    0
        dc.l    0
        dc.w    M_SMOOTH
        dc.l    txt_m_smooth
        dc.w    0
        dc.l    0
        dc.w    M_TEST
        dc.l    txt_m_test
        dc.w    -1

; A stepper: its control, the number it is of (CV_…), the least and the most it may be, the choices its
; < and > go through, its text
SP_ID           equ     0
SP_AT           equ     2
SP_LEAST        equ     4
SP_MOST         equ     8
SP_LIST         equ     12
SP_TEXT         equ     16
SP_SIZE         equ     20
steppers:
        dc.w    ID_ENTRIES,CV_COUNT
        dc.l    2,MAX_ENTRIES,entries_list,entries_text
        dc.w    ID_WAVES,CV_WAVES
        dc.l    1,MAX_WAVES,waves_list,waves_text
        dc.w    ID_HEIGHT,CV_HEIGHT
        dc.l    1,MAX_HEIGHT,height_list,height_text
        dc.w    ID_WAVES2,CV_WAVES2
        dc.l    1,MAX_WAVES,waves_list,waves2_text
        dc.w    ID_HEIGHT2,CV_HEIGHT2
        dc.l    0,MAX_HEIGHT,height2_list,height2_text
        dc.w    ID_STEP,CV_STEP
        dc.l    1,MAX_STEP,step_list,step_text
        dc.w    0,0
; What each number of a curve may be, in a file (CV_…)
limits:         dc.l    0,SHAPES-1, 0,1, 0,1000, 2,MAX_ENTRIES, 1,MAX_WAVES, 1,MAX_HEIGHT
                dc.l    1,MAX_WAVES, 0,MAX_HEIGHT, 1,MAX_STEP, 0,1
limits_z:       dc.l    0,SHAPES-1, 0,1, 0,1000, 2,MAX_ENTRIES, 1,MAX_WAVES, 0,MAX_HEIGHT
                dc.l    1,MAX_WAVES, 0,MAX_HEIGHT, 1,MAX_STEP, 0,1
entries_list:   dc.l    16,32,64,128,256,360,512,720,1024,2048,4096,-1
waves_list:     dc.l    1,2,4,8,12,16,20,24,28,32,48,64,-1      ; (quarters)
height2_list:   dc.l    0
height_list:    dc.l    1,3,7,15,31,63,100,127,255,511,1000,1023,2047,4095,16383,32767,-1
step_list:      dc.l    1,2,3,4,5,6,7,8,12,16,24,32,48,64,-1
; What a new one is (DOC_…)
first_doc:      dc.b    "CRVS"
                dc.l    1, 1, 0
                dc.l    SH_SINE,0,0,256,4,127, 12,0,1,0
                dc.l    SH_SINE,0,250,256,4,63, 12,0,1,0
first_z:        dc.l    SH_SINE,0,0,256,4,0, 12,0,1,0
icon_pic:       incbin  "curves_icon.bin"
form:           incbin  "curves.form"           ; its controls (the form designer's)
                even
app_kinds:      dc.b    "curves",0,0            ; (what NovaOS opens with it)
kinds:          dc.b    ".curves",0,0           ; (what the file sheet shows)
kinds_s:        dc.b    ".s",0,0
kinds_bas:      dc.b    ".bas",0,0
kinds_bin:      dc.b    ".bin",0,0
txt_dot_s:      dc.b    ".s",0
txt_dot_bas:    dc.b    ".bas",0
txt_dot_bin:    dc.b    ".bin",0
txt_untitled:   dc.b    "/untitled.curves",0
txt_curve:      dc.b    "/curve",0
kept_path:      dc.b    "/system/curves.kept",0
txt_title:      dc.b    "Curves",0
txt_none:       dc.b    0
shape_names:    dc.b    "Sine",0,"Triangle",0,"Saw",0,"Square",0,"Bounce",0,"Drop",0,"Ease in",0
                dc.b    "Ease out",0,"Ease in and out",0,"Drawn",0
txt_parts:      dc.b    "0",0,"1/4",0,"1/2",0,"3/4",0
txt_after:      dc.b    0,".25",0,".5",0,".75",0
txt_none2:      dc.b    "none",0
txt_one:        dc.b    " entry",0
txt_many:       dc.b    " entries",0
txt_sizes:      dc.b    "dc.b    ",0,"dc.w    ",0,"dc.l    ",0
txt_names:      dc.b    "curve_x:",0,"curve_y:",0,"curve_z:",0
txt_xy:         dc.b    "X",0,"Y",0,"Z",0
txt_range:      dc.b    "Round 0",0,"From 0",0,0
txt_rangez:     dc.b    "Round 256",0,"From 0",0,0
txt_rangeb:     dc.b    "Round 128",0,"From 0",0,0
txt_both:       dc.b    "Copy Both",0
txt_all:        dc.b    "Copy All",0
txt_indent:     dc.b    "        ",0
txt_data:       dc.b    "DATA ",0
txt_remark:     dc.b    "; ",0
txt_rem:        dc.b    "' ",0
txt_test:       dc.b    "Test",0
txt_stop:       dc.b    "Stop",0
txt_step:       dc.b    "A step a frame",0
txt_stepx:      dc.b    "X ",0
txt_stepy:      dc.b    " and Y ",0
txt_steps:      dc.b    " entries a frame",0
txt_stepy3:     dc.b    ", Y ",0
txt_stepz:      dc.b    " and Z ",0
txt_steps3:     dc.b    " a frame",0
txt_never:      dc.b    ": not round again this year",0
txt_round:      dc.b    ": round again in ",0
txt_frames:     dc.b    " frames (",0
txt_seconds:    dc.b    " s)",0
txt_dots:       dc.b    "A dot a frame: far apart where it is fast",0
txt_small:      dc.b    "A dot a frame. Drawn smaller than it is, to fit",0
; The ball: rectangles about its middle, each half as wide and half as high (0 ends them)
ball:           dc.b    4,1, 3,3, 1,4, 0
txt_colon:      dc.b    ": ",0
txt_entries:    dc.b    " entries, ",0
txt_wave:       dc.b    " wave",0
txt_waves:      dc.b    " waves",0
txt_high:       dc.b    " high, ",0
txt_to:         dc.b    " to ",0
txt_comma:      dc.b    ", ",0
txt_bytes:      dc.b    " bytes",0
txt_cut:        dc.b    ", cut to fit a ",0
txt_byte:       dc.b    "byte",0
txt_word:       dc.b    "word",0
txt_over0:      dc.b    ", cut to stay over 0",0
txt_noz:        dc.b    "none, always its own size",0
txt_z:          dc.b    "Z is how large it is. Height none: without it",0
txt_hello:      dc.b    "Draw in the diagram for a curve of your own",0
txt_draw:       dc.b    "Drawn: press in the diagram and draw",0
txt_nosmooth:   dc.b    "Smooth is for a curve drawn by hand",0
txt_noundo:     dc.b    "Nothing to take back",0
txt_copied:     dc.b    "Copied: paste it into a source",0
txt_copied2:    dc.b    "Copied, X and then Y: paste them into a source",0
txt_copiedz:    dc.b    "Copied, X, Y and Z: paste them into a source",0
txt_copied3:    dc.b    "Copied: a program with a ball, to paste and run",0
txt_saved:      dc.b    "Saved: ",0
txt_saved_own:  dc.b    "Saved",0
txt_notsaved:   dc.b    "It could not be saved there",0
txt_notcurves:  dc.b    "That is not a file of curves",0
txt_savefirst:  dc.b    "These are not saved: save them first (Cmd+S)",0
txt_ask:        dc.b    "The curves are not saved.",10,"Save them before closing?",0
txt_ask_buttons: dc.b   "Save|Don't Save|Cancel",0
txt_asknew:     dc.b    "The curves are not saved.",10,"Throw them away?",0
txt_asknew_buttons: dc.b "Throw Away|Cancel",0
txt_t_open:     dc.b    "Open curves",0
txt_t_save:     dc.b    "Save the curves as",0
txt_t_source:   dc.b    "Export the curves as source",0
txt_t_table:    dc.b    "Export the table, for incbin",0
txt_m_file:     dc.b    "File",0
txt_m_new:      dc.b    "New",9,"Cmd+N",0
txt_m_open:     dc.b    "Open...",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As...",9,"Shift+Cmd+S",0
txt_m_source:   dc.b    "Export Source...",9,"Cmd+E",0
txt_m_table:    dc.b    "Export Table...",0
txt_m_edit:     dc.b    "Edit",0
txt_m_undo:     dc.b    "Undo",9,"Cmd+Z",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_both:     dc.b    "Copy Both",9,"Shift+Cmd+C",0
txt_m_all:      dc.b    "Copy All",9,"Shift+Cmd+C",0
txt_m_smooth:   dc.b    "Smooth",0
txt_m_test:     dc.b    "Test",9,"Space",0
        even

        bss

values:                                         ; a long for each id, as its form has them:
shape:          ds.l    1                       ; 1 the shape chosen (the upper word: its menu open)
entries_shown:  ds.l    1                       ; 2 the entries, as text
waves_shown:    ds.l    1                       ; 3 the waves
height_shown:   ds.l    1                       ; 4 the height
range:          ds.l    1                       ; 5 0 round 0, 1 from 0
phase:          ds.l    1                       ; 6 where it begins, 0–1000 of a wave
size:           ds.l    1                       ; 7 0 bytes, 1 words, 2 longs (both curves')
as:             ds.l    1                       ; 8 0 assembler, 1 Basic
copy_shown:     ds.l    1                       ; 9 Copy (the form's text)
which:          ds.l    1                       ; 10 the curve chosen: CURVE_…
test_shown:     ds.l    1                       ; 11 Test (its text: ROM_FORMTEXT)
both_shown:     ds.l    1                       ; 12 Copy Both
waves2_shown:   ds.l    1                       ; 13 the second wave's waves
height2_shown:  ds.l    1                       ; 14 and its height
step_shown:     ds.l    1                       ; 15 the entries a frame takes in the test
example:        ds.l    1                       ; 16 0 the curves alone, 1 a program with a ball
said:           ds.l    1                       ; what was done with it (0: what it is)
steps:          ds.l    1                       ; the entries of the longest of them
all_low:        ds.l    1                       ; the least and the most of X and Y
all_high:       ds.l    1
period:         ds.l    1                       ; the frames until all begin again together, or NEVER
step:           ds.l    1                       ; the test: the frame the ball is at
scale:          ds.l    1                       ; … and how large a number is drawn (16.16: 65536 a pixel)
step_x:         ds.l    1                       ; its dots: the entries on a frame, less than there are
step_y:         ds.l    1
way_line:       ds.l    1                       ; … and the canvas's bytes a line their places are for, 0: none
ex_shift:       ds.l    1                       ; the times the example halves the curves, to fit the screen
typed_at:       ds.l    1                       ; the cursor in what is typed
pen_x:          ds.l    1                       ; where the pen was last
pen_y:          ds.l    1
testing:        ds.w    1                       ; the ball shown, moving
editing:        ds.w    1                       ; the stepper whose number is typed (its id), or 0
fresh:          ds.w    1                       ; … nothing typed yet: the first letter replaces it
pen:            ds.w    1                       ; the button held after a press in the diagram: drawing
sliding:        ds.w    1                       ; … or on the slider
modified:       ds.w    1                       ; changed since it was saved
undo_n:         ds.w    1                       ; the changes that can be taken back
after_save:     ds.w    1                       ; saved to close
TYPED_MAX       equ     12
typed:          ds.b    TYPED_MAX+4
entries_text:   ds.b    20
waves_text:     ds.b    20
height_text:    ds.b    20
waves2_text:    ds.b    20
height2_text:   ds.b    20
step_text:      ds.b    20
digits:         ds.b    14
digits_end:
                ds.b    2
line:           ds.b    256
told:           ds.b    256
title:          ds.b    PATH
doc_path:       ds.b    PATH
export_path:    ds.b    PATH+16
keep_block:     ds.b    APP_KEEPSIZE
mades:          ds.b    CURVES*MK_SIZE          ; what X, Y and Z are
doc:            ds.b    DOC_LEN                 ; what is saved
new_points:     ds.w    POINTS
tables:         ds.l    CURVES*MAX_ENTRIES      ; the curves' entries, a long each
way:            ds.l    MAX_DOTS                ; the places of the ball's dots
undos:          ds.b    UNDO_N*DOC_LEN
out:            ds.b    OUT_MAX
