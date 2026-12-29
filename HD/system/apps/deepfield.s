; Deep Field: black holes hidden in a field of stars, found by scanning around them, an app (see the
; manual's Apps).
;
; A click scans a sector: a number tells how many black holes lie in the eight around it, an empty
; one scans its neighbours by itself. The right button (or Ctrl+click) sets a beacon where a hole
; must be, and takes it away again; a click on a number whose holes all have beacons scans the rest
; around it. The first scan is never a hole. Every sector without a hole scanned: the field is
; charted. Small (10 × 10, 12 holes), Medium (16 × 12, 30) and Large (24 × 13, 60); the best time
; of each is kept with the window. Space or N: a new field; 1, 2 and 3 the sizes.
;
; Build:  rmac -p -m68040 -i../../../sdk -o deepfield.app deepfield.s

        include "nova68.i"

CELL            equ     18                      ; a sector's size
PAD             equ     8
BAR_H           equ     38
MSG_H           equ     20
SEG_W           equ     64
SEG_X           equ     PAD
BTN_X           equ     (PAD+(3*SEG_W)+10)
BTN_W           equ     60
MIN_W           equ     440
COLS_MAX        equ     24
ROWS_MAX        equ     13
CELLS_MAX       equ     (COLS_MAX*ROWS_MAX)

; A sector: its holes around it (0–8), and these
F_HOLE          equ     7                       ; (bits)
F_OPEN          equ     6
F_BEACON        equ     5
F_COUNT         equ     $0F

S_READY         equ     0                       ; no holes yet: the first scan places them
S_PLAYING       equ     1
S_WON           equ     2
S_LOST          equ     3

; NovaOS's palette (system/assets.i), and its colour cube: 76 + r·30 + g·5 + b (worked out here:
; rmac reads + and * from left to right)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_RED           equ     19
C_YELLOW        equ     36
C_YELLOWDARK    equ     37
C_SPACE         equ     83                      ; an unscanned sector (r 0, g 1, b 2) …
C_SPACELIGHT    equ     119                     ; … its light edge (1, 2, 3) …
C_SPACEDARK     equ     77                      ; … and its dark one (0, 0, 1)
C_STAR          equ     255                     ; (white, in every look)
C_SCANNED       equ     225                     ; a scanned one (4, 5, 4)
C_GRID          equ     190                     ; (3, 4, 4)
C_HOLE          equ     76                      ; (0, 0, 0)
C_RING          equ     241                     ; (5, 3, 0)

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    MIN_W,BAR_H+PAD+(10*CELL)+PAD+MSG_H
        dc.l    title
        dc.l    0
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    keep
        dc.l    APPF_RIGHT|APPK_GAMES

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: the size played last (kept), a new field, the window its size
open:   tst.l   d1
        bne.s   .kept
        clr.l   keep                            ; (no file)
        clr.w   keep+K_LEVEL
        clr.l   keep+K_BEST
        clr.w   keep+K_BEST+4
.kept:  move.w  keep+K_LEVEL,d0
        cmp.w   #3,d0
        blo.s   .level
        moveq   #0,d0
.level: move.l  SYS+SYS_FRAME_COUNT,seed        ; (each field another)
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d1
        eor.l   d1,seed
        or.l    #1,seed
        bra     set_level

; ── The field ───────────────────────────────────────────────────────────────

; The size D0 (0 Small, 1 Medium, 2 Large): a new field, the window as large as it
set_level:
        move.w  d0,keep+K_LEVEL
        mulu.w  #6,d0
        lea     levels,a0
        add.l   d0,a0
        move.w  (a0)+,cols
        move.w  (a0)+,rows
        move.w  (a0)+,holes
        bsr     new_field
        bsr     window_size                     ; → D0 width, D1 height
        swap    d0
        move.w  d1,d0
        move.l  d0,a1
        move.l  #APP_REDRAW|APP_RESIZE,d0
        rts

; → D0, D1: the window's contents' size for the field
window_size:
        move.w  cols,d0
        mulu.w  #CELL,d0
        add.l   #PAD*2,d0
        cmp.l   #MIN_W,d0
        bge.s   .wide
        move.l  #MIN_W,d0
.wide:  move.w  rows,d1
        mulu.w  #CELL,d1
        add.l   #BAR_H+PAD+PAD+MSG_H,d1
        rts

; A new field: all unscanned, its holes placed at the first scan
new_field:
        lea     field,a0
        move.w  #CELLS_MAX-1,d0
.clr:   clr.b   (a0)+
        dbf     d0,.clr
        move.w  cols,d0
        mulu.w  rows,d0
        move.w  d0,cells
        clr.w   beacons
        clr.w   opened
        clr.l   frames
        move.w  #-1,hit
        move.w  #S_READY,state
        rts

; The holes placed, none at sector D0 or around it, and each sector's count of them
place_holes:
        movem.l d0-d7/a0,-(sp)
        move.w  d0,d7                           ; (the first one scanned: its x, y)
        ext.l   d7
        divu.w  cols,d7
        move.l  d7,d6
        swap    d6                              ; D6 x, D7 y
        lea     field,a0
        move.w  holes,d5
.place: bsr     random                          ; → D0
        moveq   #0,d1
        move.w  cells,d1
        divul.l d1,d2:d0                        ; (D2 the sector)
        tst.b   (a0,d2.l)
        bmi.s   .place                          ; (one there already)
        move.l  d2,d3
        divu.w  cols,d3
        move.l  d3,d4
        swap    d4                              ; D4 x, D3 y
        sub.w   d6,d4
        bpl.s   .dx
        neg.w   d4
.dx:    sub.w   d7,d3
        bpl.s   .dy
        neg.w   d3
.dy:    cmp.w   #1,d4                           ; (not by the first)
        bgt.s   .far
        cmp.w   #1,d3
        ble.s   .place
.far:   bset    #F_HOLE,(a0,d2.l)
        subq.w  #1,d5
        bne.s   .place
        moveq   #0,d7                           ; each one's count
.count: cmp.w   cells,d7
        bhs.s   .done
        move.w  d7,d0
        bsr     neighbours                      ; → nb_list, D0 how many
        moveq   #0,d2
        lea     nb_list,a1
        bra.s   .ntest
.nb:    move.w  (a1)+,d1
        tst.b   (a0,d1.w)
        bpl.s   .ntest
        addq.b  #1,d2
.ntest: dbf     d0,.nb
        or.b    d2,(a0,d7.w)
        addq.w  #1,d7
        bra.s   .count
.done:  movem.l (sp)+,d0-d7/a0
        rts

; → nb_list: sector D0's neighbours (words), D0 how many
neighbours:
        movem.l d1-d6/a1,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        divu.w  cols,d1
        move.l  d1,d2
        swap    d2                              ; D2 x, D1 y
        lea     nb_list,a1
        moveq   #0,d0
        moveq   #-1,d4                          ; dy
.row:   moveq   #-1,d3                          ; dx
.col:   move.w  d3,d5
        or.w    d4,d5
        beq.s   .next                           ; (itself)
        move.w  d2,d5
        add.w   d3,d5
        bmi.s   .next
        cmp.w   cols,d5
        bge.s   .next
        move.w  d1,d6
        add.w   d4,d6
        bmi.s   .next
        cmp.w   rows,d6
        bge.s   .next
        mulu.w  cols,d6
        add.w   d5,d6
        move.w  d6,(a1)+
        addq.w  #1,d0
.next:  addq.w  #1,d3
        cmp.w   #1,d3
        ble.s   .col
        addq.w  #1,d4
        cmp.w   #1,d4
        ble.s   .row
        movem.l (sp)+,d1-d6/a1
        rts

; → D0: a random long (xorshift)
random: move.l  seed,d0
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,seed
        rts

; Sector D0 scanned: a hole ends it; an empty one scans those around it (as long as there are);
; every sector without a hole scanned charts the field
scan:   movem.l d0-d3/a0-a2,-(sp)
        lea     field,a0
        move.b  (a0,d0.w),d1
        btst    #F_OPEN,d1
        bne     .done
        btst    #F_BEACON,d1
        bne     .done
        tst.b   d1
        bpl.s   .safe
        bset    #F_OPEN,(a0,d0.w)               ; a hole: lost
        move.w  d0,hit
        move.w  #S_LOST,state
        bsr     sound_lost
        bra     .done
.safe:  lea     stack,a2                        ; the sectors to scan
        move.w  d0,(a2)+
        bset    #F_OPEN,(a0,d0.w)
        addq.w  #1,opened
.pop:   cmp.l   #stack,a2
        beq.s   .end
        move.w  -(a2),d0
        move.b  (a0,d0.w),d1
        and.b   #F_COUNT,d1
        bne.s   .pop                            ; (a number: it stops there)
        bsr     neighbours
        lea     nb_list,a1
        bra.s   .ntest
.nb:    move.w  (a1)+,d2
        move.b  (a0,d2.w),d3
        btst    #F_OPEN,d3
        bne.s   .ntest
        btst    #F_BEACON,d3
        bne.s   .ntest
        bset    #F_OPEN,(a0,d2.w)
        addq.w  #1,opened
        move.w  d2,(a2)+
.ntest: dbf     d0,.nb
        bra.s   .pop
.end:   move.w  cells,d0                        ; all without a hole scanned: won
        sub.w   holes,d0
        cmp.w   opened,d0
        bne.s   .done
        bsr     won
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts

; The field charted: a beacon on every hole, the time kept if it is the best
won:    movem.l d0-d1/a0,-(sp)
        move.w  #S_WON,state
        lea     field,a0
        move.w  cells,d0
        bra.s   .test
.each:  tst.b   (a0,d0.w)
        bpl.s   .test
        bset    #F_BEACON,(a0,d0.w)
.test:  dbf     d0,.each
        move.w  holes,beacons
        bsr     seconds                         ; → D0
        bne.s   .time
        moveq   #1,d0                           ; (under a second: 0 is no best time at all)
.time:  lea     keep+K_BEST,a0
        move.w  keep+K_LEVEL,d1
        add.w   d1,d1
        add.w   d1,a0
        clr.w   new_best
        tst.w   (a0)
        beq.s   .best
        cmp.w   (a0),d0
        bhs.s   .sound
.best:  move.w  d0,(a0)
        move.w  #1,new_best
.sound: bsr     sound_won
        movem.l (sp)+,d0-d1/a0
        rts

; → D0: the seconds played (at most 999), Z set if none yet
seconds:
        move.l  frames,d0
        divu.w  #60,d0
        and.l   #$FFFF,d0
        cmp.l   #999,d0
        bls.s   .done
        move.l  #999,d0
.done:  tst.l   d0
        rts

; ── Each frame: the clock ───────────────────────────────────────────────────

tick:   cmp.w   #S_PLAYING,state
        bne     none
        addq.l  #1,frames
        move.l  frames,d0
        divul.l #60,d1:d0
        tst.l   d1                              ; (drawn again each second)
        beq     redraw
        bra     none

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        moveq   #0,d1                           ; the bar
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #BAR_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     txt_levels,a0
        moveq   #SEG_X,d1
        moveq   #8,d2
        moveq   #SEG_W,d3
        moveq   #22,d4
        moveq   #0,d5
        move.w  keep+K_LEVEL,d5
        rom     ROM_GUISEGMENTS
        lea     txt_new,a0
        move.l  #BTN_X,d1
        moveq   #BTN_W,d3
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     draw_counters
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     draw_field
        bsr     draw_message
        bra     none

; At the bar's right: the holes not marked, and the time
draw_counters:
        lea     line_buf,a1
        lea     txt_holes,a0
        bsr     copy_str
        moveq   #0,d0
        move.w  holes,d0
        sub.w   beacons,d0
        bpl.s   .left
        moveq   #0,d0
.left:  bsr     put_num
        lea     txt_time,a0
        bsr     copy_str
        bsr     seconds
        bsr     put_num
        lea     txt_s,a0
        bsr     copy_str
        lea     line_buf,a0
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   d0,d1
        sub.l   #PAD,d1
        moveq   #14,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        rts

; → D1, D2: the field's top left
field_at:
        moveq   #0,d1
        move.w  win_w,d1
        move.w  cols,d0
        mulu.w  #CELL,d0
        sub.l   d0,d1
        lsr.l   #1,d1
        moveq   #BAR_H+PAD,d2
        rts

; Every sector
draw_field:
        moveq   #0,d7
.each:  cmp.w   cells,d7
        bhs.s   .done
        bsr     draw_cell
        addq.w  #1,d7
        bra.s   .each
.done:  rts

; Sector D7: unscanned (its stars, a beacon), or scanned (its number, a hole)
draw_cell:
        movem.l d0-d7/a0-a1,-(sp)
        bsr     field_at                        ; its top left: cell_x, cell_y
        moveq   #0,d0
        move.w  d7,d0
        divu.w  cols,d0
        move.l  d0,d3
        swap    d3
        mulu.w  #CELL,d3
        add.l   d3,d1
        mulu.w  #CELL,d0
        add.l   d0,d2
        move.l  d1,cell_x
        move.l  d2,cell_y
        lea     field,a0
        move.b  (a0,d7.w),flags
        btst    #F_OPEN,flags
        bne     .open
        cmp.w   #S_LOST,state                   ; lost: every hole shown
        bne.s   .shut
        tst.b   flags
        bmi     .hole
.shut:  bsr     cell_xy                         ; unscanned: deep blue, lit at its top left
        moveq   #CELL,d3
        moveq   #CELL,d4
        move.l  #C_SPACEDARK,d5
        rom     ROM_GFXFILL
        moveq   #CELL-1,d3
        moveq   #CELL-1,d4
        move.l  #C_SPACELIGHT,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #CELL-2,d3
        moveq   #CELL-2,d4
        move.l  #C_SPACE,d5
        rom     ROM_GFXFILL
        moveq   #0,d0                           ; a star, where its number puts one
        move.w  d7,d0
        mulu.w  #31153,d0
        move.l  d0,d4
        lsr.l   #3,d0
        and.l   #15,d0
        lsr.l   #8,d4
        and.l   #15,d4
        cmp.w   #13,d0
        bhi.s   .nostar
        cmp.w   #13,d4
        bhi.s   .nostar
        bsr     cell_xy
        add.l   d0,d1
        add.l   d4,d2
        addq.l  #2,d1
        addq.l  #2,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_STAR,d5
        rom     ROM_GFXFILL
.nostar:
        btst    #F_BEACON,flags
        beq     .done
        cmp.w   #S_LOST,state                   ; lost: a beacon where there was no hole crossed
        bne.s   .beacon
        tst.b   flags
        bmi.s   .beacon
        bsr     cell_xy
        lea     txt_x,a0
        addq.l  #6,d1
        addq.l  #4,d2
        moveq   #C_RED,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        bra     .done
.beacon:
        bsr     cell_xy                         ; a beacon: a pole, a yellow pennant, a foot
        addq.l  #5,d1
        addq.l  #3,d2
        moveq   #1,d3
        moveq   #12,d4
        move.l  #C_STAR,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        moveq   #5,d6                           ; (the pennant: rows narrowing to its tip; D0 is
        moveq   #8,d3                           ; the ROM's)
.pen:   moveq   #1,d4
        moveq   #C_YELLOW,d5
        rom     ROM_GFXFILL
        addq.l  #1,d2
        subq.l  #1,d3
        dbf     d6,.pen
        bsr     cell_xy
        addq.l  #3,d1
        add.l   #14,d2
        moveq   #6,d3
        moveq   #2,d4
        moveq   #C_YELLOWDARK,d5
        rom     ROM_GFXFILL
        bra     .done
.open:  tst.b   flags
        bmi     .hole
        bsr     cell_xy                         ; scanned: pale, a line round it
        moveq   #CELL,d3
        moveq   #CELL,d4
        move.l  #C_GRID,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #CELL-1,d3
        moveq   #CELL-1,d4
        move.l  #C_SCANNED,d5
        rom     ROM_GFXFILL
        moveq   #0,d0
        move.b  flags,d0
        and.b   #F_COUNT,d0
        beq     .done
        lea     digits,a0                       ; its number, in its colour, in its middle
        move.l  d0,d1
        add.l   d1,d1
        add.l   d1,a0
        lea     colours,a1
        moveq   #0,d6
        move.b  -1(a1,d0.w),d6
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        bsr     cell_xy
        add.l   #CELL/2+1,d1
        lsr.l   #1,d0
        sub.l   d0,d1
        addq.l  #4,d2
        move.l  d6,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        bra.s   .done
.hole:  bsr     cell_xy                         ; a black hole: its ring, the dark in it
        moveq   #CELL,d3
        moveq   #CELL,d4
        move.l  #C_SPACE,d5
        cmp.w   hit,d7
        bne.s   .ground
        moveq   #C_RED,d5                       ; (the one that ended it)
.ground:
        rom     ROM_GFXFILL
        lea     disc_outer,a0
        move.l  #C_RING,d5
        bsr     disc
        lea     disc_inner,a0
        move.l  #C_HOLE,d5
        bsr     disc
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; → D1, D2: the sector being drawn's top left
cell_xy:
        move.l  cell_x,d1
        move.l  cell_y,d2
        rts

; A disc in the middle of the sector being drawn, colour D5: its rows' half widths at A0, from its
; top, −1 after the last
disc:   movem.l d0-d6/a0,-(sp)
        moveq   #0,d6                           ; its rows
.count: tst.b   (a0,d6.w)
        bmi.s   .counted
        addq.w  #1,d6
        bra.s   .count
.counted:
        move.l  cell_y,d2
        moveq   #CELL,d0
        sub.l   d6,d0
        lsr.l   #1,d0
        add.l   d0,d2
.row:   moveq   #0,d0
        move.b  (a0)+,d0
        bmi.s   .done
        move.l  cell_x,d1
        add.l   #CELL/2,d1
        sub.l   d0,d1
        move.l  d0,d3
        add.l   d3,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        addq.l  #1,d2
        bra.s   .row
.done:  movem.l (sp)+,d0-d6/a0
        rts

; ── Pressed and typed ───────────────────────────────────────────────────────

; Pressed at D1, D2 (D3 the keys held): a size, New, or a sector (the right button: a beacon)
press:  move.l  d1,d5
        move.l  d2,d6
        move.w  d3,mods
        cmp.l   #BAR_H,d6
        bge.s   .field
        moveq   #2,d7                           ; Small, Medium, Large
.seg:   move.l  d7,d1
        mulu.w  #SEG_W,d1
        add.l   #SEG_X,d1
        moveq   #8,d2
        moveq   #SEG_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .level
        dbf     d7,.seg
        move.l  #BTN_X,d1                       ; New
        moveq   #8,d2
        moveq   #BTN_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq     none
        bsr     new_field
        bra     redraw
.level: move.l  d7,d0
        bra     set_level
.field: bsr     field_at                        ; which sector
        sub.l   d1,d5
        bmi     none
        sub.l   d2,d6
        bmi     none
        divu.w  #CELL,d5
        cmp.w   cols,d5
        bhs     none
        divu.w  #CELL,d6
        cmp.w   rows,d6
        bhs     none
        mulu.w  cols,d6
        add.w   d5,d6                           ; D6 the sector
        cmp.w   #S_WON,state
        bhs     none
        lea     field,a0
        btst    #5,mods+1                       ; the right button: a beacon set or taken away
        bne     beacon
        move.b  (a0,d6.w),d1
        btst    #F_BEACON,d1
        bne     none
        cmp.w   #S_READY,state                  ; the first scan: the holes placed round it
        bne.s   .playing
        move.w  d6,d0
        bsr     place_holes
        move.w  #S_PLAYING,state
.playing:
        btst    #F_OPEN,(a0,d6.w)
        bne.s   .chord
        move.w  d6,d0
        bsr     scan
        bsr     sound_scan
        bra     redraw
.chord: move.b  (a0,d6.w),d1                    ; a number whose holes all have beacons: the rest
        and.b   #F_COUNT,d1                     ; around it scanned
        beq     none
        move.w  d6,d0
        bsr     neighbours
        lea     nb_list,a1
        move.w  d0,d3
        moveq   #0,d2
        bra.s   .ctest
.count: move.w  (a1)+,d4
        btst    #F_BEACON,(a0,d4.w)
        beq.s   .ctest
        addq.b  #1,d2
.ctest: dbf     d0,.count
        cmp.b   d1,d2
        bne     none
        lea     nb_list,a1
        move.w  d3,d0
        bra.s   .stest
.scan:  move.w  (a1)+,d0
        bsr     scan
.stest: dbf     d3,.scan
        bsr     sound_scan
        bra     redraw

; A beacon set on sector D6 (A0 the field), or taken away
beacon: cmp.w   #S_READY,state
        beq     none
        btst    #F_OPEN,(a0,d6.w)
        bne     none
        bchg    #F_BEACON,(a0,d6.w)
        bne.s   .off
        addq.w  #1,beacons
        bra.s   .sound
.off:   subq.w  #1,beacons
.sound: bsr     sound_beacon
        bra     redraw

; Keys: Space or N a new field, 1, 2, 3 the sizes
key:    tst.l   d1
        beq     none
        cmp.l   #' ',d1
        beq.s   .new
        or.b    #$20,d1
        cmp.b   #'n',d1
        beq.s   .new
        moveq   #0,d0
        move.b  d1,d0
        sub.b   #'1',d0
        bmi     none
        cmp.b   #2,d0
        bhi     none
        bra     set_level
.new:   bsr     new_field
        bra     redraw

; The line under the field: how to play, or how it ended
draw_message:
        lea     txt_m_ready,a0
        move.w  state,d0
        cmp.w   #S_PLAYING,d0
        bne.s   .notplay
        lea     txt_m_play,a0
.notplay:
        cmp.w   #S_LOST,d0
        bne.s   .notlost
        lea     txt_m_lost,a0
.notlost:
        lea     line_buf,a1
        bsr     copy_str
        cmp.w   #S_WON,state
        bne.s   .say
        lea     line_buf,a1                     ; "Field charted in 42 s. Best: 37 s"
        lea     txt_m_won,a0
        bsr     copy_str
        bsr     seconds
        bsr     put_num
        lea     txt_s,a0
        bsr     copy_str
        lea     txt_m_newbest,a0
        tst.w   new_best
        bne.s   .best
        lea     txt_m_best,a0
        bsr     copy_str
        lea     keep+K_BEST,a0
        move.w  keep+K_LEVEL,d0
        add.w   d0,d0
        moveq   #0,d1
        move.w  (a0,d0.w),d1
        move.l  d1,d0
        bsr     put_num
        lea     txt_s,a0
.best:  bsr     copy_str
.say:   lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #MSG_H-4,d2
        moveq   #C_TEXTDIM,d3
        cmp.w   #S_WON,state
        blo.s   .colour
        moveq   #C_TEXT,d3
.colour:
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; ── Sounds ──────────────────────────────────────────────────────────────────

sound_scan:
        movem.l d0-d2,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #84<<16,d2
        bsr     blip
        movem.l (sp)+,d0-d2
        rts

sound_beacon:
        movem.l d0-d2,-(sp)
        moveq   #31,d0
        moveq   #WAVE_SQUARE,d1
        move.l  #72<<16,d2
        bsr     blip
        movem.l (sp)+,d0-d2
        rts

sound_lost:
        movem.l d0-d2/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_NOISE,d1
        move.l  #40<<16,d2
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)          ; (a long rumble)
        movem.l (sp)+,d0-d2/a0
        rts

sound_won:                                      ; a chord, three voices
        movem.l d0-d2/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_SINE,d1
        move.l  #72<<16,d2
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        moveq   #29,d0
        move.l  #76<<16,d2
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        moveq   #30,d0
        move.l  #79<<16,d2
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d2/a0
        rts

; Voice D0 sounds wave D1 at note D2 (16.16), short → A0 the voice
blip:   move.l  d0,-(sp)
        lea     AUD,a0
        mulu.w  #AUD_VOICE,d0
        add.l   d0,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  d1,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  d2,AUD_PITCH(a0)
        move.l  #28<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #90<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        move.l  (sp)+,d0
        rts

; ── Small things ────────────────────────────────────────────────────────────

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d2/a0
        rts

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

        data

; Each size: columns, rows, holes
levels: dc.w    10,10,12
        dc.w    16,12,30
        dc.w    24,13,60

; The numbers' colours (1–8), from the cube
colours:
        dc.b    90                              ; 1 blue (0, 2, 4)
        dc.b    92                              ; 2 green (0, 3, 1)
        dc.b    226                             ; 3 red (5, 0, 0)
        dc.b    139                             ; 4 purple (2, 0, 3)
        dc.b    166                             ; 5 maroon (3, 0, 0)
        dc.b    94                              ; 6 teal (0, 3, 3)
        dc.b    C_TEXT                          ; 7
        dc.b    C_TEXTDIM                       ; 8
digits: dc.b    "0",0,"1",0,"2",0,"3",0,"4",0,"5",0,"6",0,"7",0,"8",0

; Discs, their rows' half widths from the top (−1 after the last)
disc_outer:
        dc.b    2,4,5,6,6,7,7,7,7,6,6,5,4,2,-1
disc_inner:
        dc.b    1,3,4,4,5,5,4,4,3,1,-1

title:          dc.b    "Deep Field",0
txt_levels:     dc.b    "Small",0,"Medium",0,"Large",0,0
txt_new:        dc.b    "New",0
txt_holes:      dc.b    "Holes ",0
txt_time:       dc.b    "    Time ",0
txt_s:          dc.b    " s",0
txt_x:          dc.b    "x",0
txt_m_ready:    dc.b    "Click a sector to scan it; the right button (or Ctrl+click) sets a beacon.",0
txt_m_play:     dc.b    "A number: the black holes in the eight around it.",0
txt_m_lost:     dc.b    "Swallowed by a black hole. Space or New: another field.",0
txt_m_won:      dc.b    "The field is charted, in ",0
txt_m_best:     dc.b    ". Best: ",0
txt_m_newbest:  dc.b    ": the best yet!",0
        even
icon_pic:       incbin  "deepfield_icon.bin"

        bss

K_LEVEL         equ     4                       ; in the keep block (no file before): the size …
K_BEST          equ     6                       ; … and each size's best time (0 none)

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
frames:         ds.l    1
cell_x:         ds.l    1                       ; the sector being drawn: its top left
cell_y:         ds.l    1
cols:           ds.w    1
rows:           ds.w    1
holes:          ds.w    1
cells:          ds.w    1
beacons:        ds.w    1
opened:         ds.w    1
state:          ds.w    1
hit:            ds.w    1                       ; the hole scanned that ended it, −1 none
new_best:       ds.w    1
mods:           ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
flags:          ds.b    1
        even
nb_list:        ds.w    8
num_buf:        ds.b    16
line_buf:       ds.b    128
field:          ds.b    CELLS_MAX
        even
stack:          ds.w    CELLS_MAX+8
