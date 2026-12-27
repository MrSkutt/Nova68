; Controllers: tries the game controllers, an app (see the manual's Apps and Keyboard, mouse and controllers).
;
; The controller chosen at the top, 1 – 4, is drawn as it is held: its buttons light up while they are down, its sticks
; move and its triggers fill as far as they are pulled. What has worked is ticked off, so when all is ticked the
; controller is whole. Beside it, for each stick, where it has been and the eight ways to the edge it has reached, and
; its place and the triggers' in percent. A stick let go that does not come back to the middle is told of.
;
; The first that is there is shown until another is chosen. The keyboard plays controller 1 too, unless that is unticked
; (that goes for the machine as long as the window is open, and is put back as it was); the chip then says that controller
; 1 is there, so it is asked with the keyboard's part off.
;
; Build:  rmac -p -m68040 -i../../../sdk -o controllers.app controllers.s

        include "nova68.i"
        include "controllers_pics.i"

PAD             equ     10
W               equ     452
BAND_H          equ     34                      ; the light band at the top
TOP             equ     7                       ; what is in it
SEG_W           equ     44
SEG_H           equ     20
RESET_W         equ     84
FIELD_Y         equ     (BAND_H+1)              ; the dark ground with the controller
FIELD_H         equ     186
PIC_X           equ     ((W-PIC_W)/2)
PIC_Y           equ     (FIELD_Y+3)
SIDE            equ     10                      ; the sticks' plots, from the edges
PLOT_Y          equ     (FIELD_Y+102)
BAR_Y           equ     (FIELD_Y+12)            ; the triggers' bars
BAR_W           equ     12
BAR_H           equ     60
FOOT_Y          equ     (FIELD_Y+FIELD_H)
H               equ     (FOOT_Y+70)             ; (two lines of what to do, in a look's wide letters)
KEYS_Y          equ     (H-20)                  ; the keyboard's box

LT              equ     15                      ; the triggers' and the sticks' bits, after PAD_BUTTONS'
RT              equ     16
LROUND          equ     17
RROUND          equ     18
NEEDED          equ     $7BFFF                  ; all but PAD_GUIDE (14), which the computer may keep for itself
NEEDED_N        equ     18
PULLED          equ     30000                   ; a trigger pulled all the way, nearly
EDGE            equ     27000                   ; a stick pushed to the edge
SLANT           equ     17000                   ; … and to a corner, on both axes
ASTRAY          equ     3300                    ; a stick let go farther from the middle than this (a tenth) …
ASTRAY_MOST     equ     16000
ASTRAY_FRAMES   equ     120                     ; … and as still for so long

C_WHITE         equ     2                       ; NovaOS's palette, as in the mixer
C_TITLE         equ     3
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_GREYDARK      equ     22
C_SEPARATOR     equ     12
C_GREEN         equ     24
C_GREENDARK     equ     25
C_REDDARK       equ     20
C_GROUND        equ     (76+1)                  ; dark blue
C_SLOT          equ     (76+0+0+2)
C_LABEL         equ     (76+120+20+4)
C_CYAN          equ     (76+30+20+4)
C_BEEN          equ     (76+0+10+3)             ; where a stick has been
C_DOT           equ     (76+150+20+0)

; what is kept of each controller
T_TRIED         equ     0                       ; L  the bits of what has worked
T_LEFTWAYS      equ     4                       ; B  the eight ways the left stick has reached the edge
T_RIGHTWAYS     equ     5                       ; B
T_STILL         equ     6                       ; W  frames the left stick has been still, off the middle
T_STILL2        equ     8                       ; W  the right
T_WAS           equ     10                      ; 4 W: where the sticks were
T_SEEN          equ     18                      ; W  1: it has been there
T_SIZE          equ     20
PLOT_SIZE       equ     (PLOT*PLOT)+1           ; (even)

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    0
        dc.l    icon_pic
        dc.l    0
        dc.l    0
        dc.l    APPF_FILLS|APPK_SYSTEM

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_OPEN,d0
        beq.s   open
        cmp.l   #EV_CLOSE,d0
        beq.s   close
        cmp.l   #EV_LEAVE,d0
        beq.s   close
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   move.w  INP+INP_CTRL,d0
        and.w   #INP_KEYPAD,d0
        move.w  d0,keys_were
        bsr     forget
        bra.s   none

close:  move.w  INP+INP_CTRL,d0                 ; the keyboard as it was
        and.w   #~INP_KEYPAD,d0
        or.w    keys_were,d0
        move.w  d0,INP+INP_CTRL
        bra.s   none

; Nothing tried yet
forget: movem.l d0/a0,-(sp)
        lea     tries,a0
        move.w  #((T_SIZE*4)+(PLOT_SIZE*8))/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        movem.l (sp)+,d0/a0
        rts

; ── Each frame ─────────────────────────────────────────────────────────────

tick:   movem.l d2-d7/a2-a4,-(sp)
        moveq   #0,d6                           ; (anything new?)
        move.w  INP+INP_CTRL,d2                 ; which are there, the keyboard not counted
        move.w  d2,d0
        and.w   #~INP_KEYPAD,d0
        move.w  d0,INP+INP_CTRL
        lea     INP+INP_PAD+PAD_CONNECTED,a0
        lea     real,a1
        moveq   #3,d1
.real:  move.w  (a0),d0
        cmp.w   (a1),d0
        beq.s   .asitwas
        move.w  d0,(a1)
        moveq   #1,d6
.asitwas:
        addq.l  #2,a1
        lea     INP_PAD_SIZE(a0),a0
        dbf     d1,.real
        move.w  d2,INP+INP_CTRL
        moveq   #0,d7
        lea     tries,a2
        lea     INP+INP_PAD,a3
        lea     been,a4
.pad:   bsr     look
        lea     T_SIZE(a2),a2
        lea     INP_PAD_SIZE(a3),a3
        add.l   #PLOT_SIZE*2,a4
        addq.w  #1,d7
        cmp.w   #4,d7
        blo.s   .pad
        ; the one shown is not there: the first that is, unless it was chosen by hand, but then one that is used
        lea     real,a1
        move.w  chosen,d0
        tst.w   (a1,d0.w*2)
        bne.s   .shown
        lea     INP+INP_PAD,a3
        moveq   #0,d0
.look:  move.w  (a1,d0.w*2),d1
        beq.s   .not
        tst.w   by_hand
        beq.s   .take
        tst.w   PAD_BUTTONS(a3)
        beq.s   .not
.take:  move.w  d0,chosen
        clr.w   by_hand
        moveq   #1,d6
        bra.s   .shown
.not:   lea     INP_PAD_SIZE(a3),a3
        addq.w  #1,d0
        cmp.w   #4,d0
        blo.s   .look
.shown: lea     INP+INP_PAD,a0                  ; as last frame? (all four: the lights at the top too)
        lea     seen,a1
        moveq   #(INP_PAD_SIZE*4)/2-1,d0
.same:  move.w  (a0)+,d1
        cmp.w   (a1),d1
        beq.s   .next
        move.w  d1,(a1)
        moveq   #1,d6
.next:  addq.l  #2,a1
        dbf     d0,.same
        move.l  d6,d0
        movem.l (sp)+,d2-d7/a2-a4
        tst.l   d0
        bne     redraw
        bra     none

; D0 = a controller → A3 its registers, A2 what is kept of it, A4 where its sticks have been
pad_at: movem.l d0-d1,-(sp)
        ext.l   d0
        move.l  d0,d1
        lsl.l   #4,d1
        lea     INP+INP_PAD,a3
        add.l   d1,a3
        move.l  d0,d1
        mulu.w  #T_SIZE,d1
        lea     tries,a2
        add.l   d1,a2
        mulu.l  #PLOT_SIZE*2,d0
        lea     been,a4
        add.l   d0,a4
        movem.l (sp)+,d0-d1
        rts

; Controller A3: what works, ticked off in A2; where its sticks are, marked in A4. D6 set if there is something new to tell
look:   movem.l d0-d5/a0,-(sp)
        move.l  T_TRIED(a2),d5
        moveq   #0,d0
        move.w  PAD_BUTTONS(a3),d0
        and.l   #$7FFF,d0
        or.l    d0,d5
        cmp.w   #PULLED,PAD_LT(a3)
        blt.s   .nolt
        bset    #LT,d5
.nolt:  cmp.w   #PULLED,PAD_RT(a3)
        blt.s   .nort
        bset    #RT,d5
.nort:  lea     real,a0
        tst.w   (a0,d7.w*2)
        beq     .nothere
        move.w  #1,T_SEEN(a2)
        move.w  PAD_LX(a3),d0
        move.w  PAD_LY(a3),d1
        bsr     way
        or.b    d2,T_LEFTWAYS(a2)
        cmp.b   #$FF,T_LEFTWAYS(a2)
        bne.s   .notround
        bset    #LROUND,d5
.notround:
        move.l  a4,a0
        bsr     mark
        lea     T_STILL(a2),a0
        bsr     still
        move.w  PAD_RX(a3),d0
        move.w  PAD_RY(a3),d1
        bsr     way
        or.b    d2,T_RIGHTWAYS(a2)
        cmp.b   #$FF,T_RIGHTWAYS(a2)
        bne.s   .notround2
        bset    #RROUND,d5
.notround2:
        lea     PLOT_SIZE(a4),a0
        bsr     mark
        lea     T_STILL2(a2),a0
        addq.l  #4,a2
        bsr     still
        subq.l  #4,a2
        bra.s   .done
.nothere:
        clr.l   T_STILL(a2)
.done:  cmp.l   T_TRIED(a2),d5
        beq.s   .old
        move.l  d5,T_TRIED(a2)
        moveq   #1,d6
.old:   movem.l (sp)+,d0-d5/a0
        rts

; A stick at D0, D1 → D2 = the bit of the way it is pushed to the edge (0 right, 1 down and right, … round), 0 if it is not
way:    movem.l d0-d1/d3-d4,-(sp)
        move.w  d0,d3
        bpl.s   .gotx
        neg.w   d3
        bpl.s   .gotx
        move.w  #32767,d3
.gotx:  move.w  d1,d4                           ; D3, D4: how far, across and down
        bpl.s   .goty
        neg.w   d4
        bpl.s   .goty
        move.w  #32767,d4
.goty:  moveq   #0,d2
        cmp.w   #SLANT,d3
        blt.s   .straight
        cmp.w   #SLANT,d4
        blt.s   .straight
        moveq   #1,d2                           ; to a corner: 1, 3, 5, 7
        tst.w   d1
        bmi.s   .up
        tst.w   d0
        bpl.s   .set
        moveq   #3,d2
        bra.s   .set
.up:    moveq   #7,d2
        tst.w   d0
        bpl.s   .set
        moveq   #5,d2
        bra.s   .set
.straight:
        cmp.w   #EDGE,d3
        blt.s   .down
        moveq   #0,d2
        tst.w   d0
        bpl.s   .set
        moveq   #4,d2
        bra.s   .set
.down:  cmp.w   #EDGE,d4
        blt.s   .no
        moveq   #2,d2
        tst.w   d1
        bpl.s   .set
        moveq   #6,d2
.set:   moveq   #1,d3
        lsl.w   d2,d3
        move.w  d3,d2
        bra.s   .done
.no:    moveq   #0,d2
.done:  movem.l (sp)+,d0-d1/d3-d4
        rts

; Where a stick at D0, D1 is, marked in its plot A0
mark:   movem.l d0-d2,-(sp)
        bsr     plot_place
        mulu.w  #PLOT,d1
        add.w   d0,d1
        move.b  #C_BEEN,(a0,d1.l)
        movem.l (sp)+,d0-d2
        rts
; A stick at D0, D1 → D0, D1 its place in a plot, 3 – 53
plot_place:
        muls.w  #25,d0
        add.l   #(28<<15)+$4000,d0
        lsr.l   #8,d0
        lsr.l   #7,d0
        muls.w  #25,d1
        add.l   #(28<<15)+$4000,d1
        lsr.l   #8,d1
        lsr.l   #7,d1
        rts

; A stick at D0, D1, and T_WAS(A2) where it was: how long it has been still off the middle, counted in (A0)
still:  movem.l d0-d3,-(sp)
        move.w  d0,d2
        sub.w   T_WAS(a2),d2                    ; moved more than a little?
        bpl.s   .gotx
        neg.w   d2
.gotx:  cmp.w   #400,d2
        bhi.s   .moved
        move.w  d1,d2
        sub.w   T_WAS+2(a2),d2
        bpl.s   .goty
        neg.w   d2
.goty:  cmp.w   #400,d2
        bhi.s   .moved
        move.w  d0,d2                           ; how far off, the longer way
        bpl.s   .ax
        neg.w   d2
.ax:    move.w  d1,d3
        bpl.s   .ay
        neg.w   d3
.ay:    cmp.w   d3,d2
        bhs.s   .most
        move.w  d3,d2
.most:  cmp.w   #ASTRAY,d2
        blo.s   .rest
        cmp.w   #ASTRAY_MOST,d2
        bhi.s   .rest
        cmp.w   #ASTRAY_FRAMES,(a0)
        bhs.s   .done
        addq.w  #1,(a0)
        cmp.w   #ASTRAY_FRAMES,(a0)
        bne.s   .done
        moveq   #1,d6
        bra.s   .done
.moved: move.w  d0,T_WAS(a2)
        move.w  d1,T_WAS+2(a2)
.rest:  clr.w   (a0)
.done:  movem.l (sp)+,d0-d3
        rts

; ── Drawn ──────────────────────────────────────────────────────────────────

draw:   movem.l d2-d7/a2-a5,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        moveq   #BAND_H,d4
        moveq   #C_WHITE,d5                     ; (the window's colour, as every app's bar: the
        rom     ROM_GFXFILL                     ; buttons' corners are of it)
        move.l  #BAND_H,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  #FIELD_Y,d2
        move.l  #FIELD_H,d4
        moveq   #C_GROUND,d5
        rom     ROM_GFXFILL
        move.l  #FOOT_Y,d2
        move.l  #H-FOOT_Y,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     txt_pads,a0
        moveq   #PAD,d1
        moveq   #TOP,d2
        moveq   #SEG_W,d3
        moveq   #SEG_H,d4
        moveq   #0,d5
        move.w  chosen,d5
        rom     ROM_GUISEGMENTS
        lea     txt_reset,a0
        move.l  #W-PAD-RESET_W,d1
        moveq   #TOP,d2
        move.l  #RESET_W,d3
        moveq   #SEG_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     real,a3                         ; a light in each that is there
        moveq   #PAD+SEG_W-10,d1
        moveq   #3,d7
.lamp:  tst.w   (a3)+
        beq.s   .dark
        moveq   #TOP+7,d2
        moveq   #5,d3
        moveq   #5,d4
        moveq   #C_GREEN,d5
        rom     ROM_GFXFILL
.dark:  add.l   #SEG_W,d1
        dbf     d7,.lamp

        move.w  chosen,d0
        bsr     pad_at
        lea     pics+PIC_AT,a0                  ; the controller
        move.l  #PIC_X,d1
        move.l  #PIC_Y,d2
        move.l  #PIC_W,d3
        move.l  #PIC_H,d4
        rom     ROM_GFXPICTURE
        lea     parts,a5                        ; its buttons that are down, and what has worked ticked
        moveq   #0,d7
.part:  move.l  8(a5),d0
        beq     .cap
        bsr     part_box                        ; → D1–D4, its place in the window
        lea     pics,a0
        add.l   d0,a0
        cmp.w   #LT,d7
        bhs.s   .pulled
        move.w  PAD_BUTTONS(a3),d5
        btst    d7,d5
        beq.s   .tick
        rom     ROM_GFXPICTURE
        bra.s   .tick
.pulled:                                        ; a trigger: from below, as far as it is pulled
        moveq   #0,d5
        move.w  PAD_LT(a3),d5
        cmp.w   #LT,d7
        beq.s   .left
        move.w  PAD_RT(a3),d5
.left:  mulu.w  d4,d5
        add.l   #16384,d5
        lsr.l   #8,d5
        lsr.l   #7,d5
        beq.s   .tick
        move.l  d4,d6
        sub.l   d5,d6                           ; D6: its lines that are not
        bpl.s   .some
        moveq   #0,d6
        move.l  d4,d5
.some:  move.l  d6,d0
        mulu.w  d3,d0
        add.l   d0,a0
        movem.l d2/d4,-(sp)
        add.l   d6,d2
        move.l  d5,d4
        rom     ROM_GFXPICTURE
        movem.l (sp)+,d2/d4
.tick:  move.l  T_TRIED(a2),d5
        btst    d7,d5
        beq.s   .cap
        add.l   d3,d1                           ; at its lower right corner
        subq.l  #6,d1
        add.l   d4,d2
        subq.l  #6,d2
        moveq   #TICK,d3
        moveq   #TICK,d4
        lea     pics+TICK_AT,a0
        rom     ROM_GFXPICTURE
.cap:   lea     12(a5),a5
        addq.w  #1,d7
        cmp.w   #RT,d7
        bls     .part

        ; the sticks: their caps, moved; their plots and numbers
        move.w  PAD_LX(a3),d0
        move.w  PAD_LY(a3),d1
        move.l  #PIC_X+LEFT_X,d2
        move.l  #PIC_Y+LEFT_Y,d3
        moveq   #8,d7
        bsr     draw_cap
        move.l  #SIDE,d2
        move.b  T_LEFTWAYS(a2),d4
        move.l  a4,a0
        lea     txt_left,a1
        bsr     draw_plot
        move.w  PAD_RX(a3),d0
        move.w  PAD_RY(a3),d1
        move.l  #PIC_X+RIGHT_X,d2
        move.l  #PIC_Y+RIGHT_Y,d3
        moveq   #9,d7
        bsr     draw_cap
        move.l  #W-SIDE-PLOT,d2
        move.b  T_RIGHTWAYS(a2),d4
        lea     PLOT_SIZE(a4),a0
        lea     txt_right,a1
        bsr     draw_plot
        ; the triggers' bars
        moveq   #0,d0
        move.w  PAD_LT(a3),d0
        move.l  #SIDE,d1
        lea     txt_lt,a0
        bsr     draw_bar
        moveq   #0,d0
        move.w  PAD_RT(a3),d0
        move.l  #W-SIDE-BAR_W,d1
        lea     txt_rt,a0
        bsr     draw_bar

        bsr     draw_words
        lea     txt_keys,a0
        moveq   #PAD,d1
        move.l  #KEYS_Y,d2
        moveq   #0,d5
        move.w  INP+INP_CTRL,d5
        and.w   #INP_KEYPAD,d5
        rom     ROM_GUICHECKBOX
        movem.l (sp)+,d2-d7/a2-a5
        bra     none

; The part at A5 → D1–D4 its place in the window and its size
part_box:
        moveq   #0,d1
        move.w  (a5),d1
        add.l   #PIC_X,d1
        moveq   #0,d2
        move.w  2(a5),d2
        add.l   #PIC_Y,d2
        moveq   #0,d3
        move.w  4(a5),d3
        moveq   #0,d4
        move.w  6(a5),d4
        rts

; A stick at D0, D1 (kept), its well's middle D2, D3 in the window, its button's bit D7: its cap
draw_cap:
        movem.l d0-d6/a0,-(sp)
        muls.w  #9,d0
        add.l   #$4000,d0
        asr.l   #8,d0
        asr.l   #7,d0
        muls.w  #9,d1
        add.l   #$4000,d1
        asr.l   #8,d1
        asr.l   #7,d1
        add.l   d2,d0
        add.l   d3,d1
        move.l  d1,d2
        move.l  d0,d1
        sub.l   #CAP/2,d1
        sub.l   #CAP/2,d2
        lea     pics+CAP_AT,a0
        move.w  PAD_BUTTONS(a3),d5
        btst    d7,d5
        beq.s   .up
        lea     pics+CAP_IN,a0
.up:    moveq   #CAP,d3
        moveq   #CAP,d4
        rom     ROM_GFXPICTURE
        move.l  T_TRIED(a2),d5
        btst    d7,d5
        beq.s   .done
        add.l   #CAP-13,d1
        add.l   #CAP-13,d2
        moveq   #TICK,d3
        moveq   #TICK,d4
        lea     pics+TICK_AT,a0
        rom     ROM_GFXPICTURE
.done:  movem.l (sp)+,d0-d6/a0
        rts

; A stick at D0, D1: its plot at x D2, A0 where it has been, D4 the ways it has reached the edge, A1 its name
draw_plot:
        movem.l d0-d7/a0-a5,-(sp)
        move.w  d0,d6                           ; D6, D7: where it is
        move.w  d1,d7
        move.b  d4,ways_now
        move.l  d2,a4                           ; A4: the plot's x
        move.l  a0,a5
        move.l  a4,d1
        move.l  #PLOT_Y,d2
        moveq   #PLOT,d3
        moveq   #PLOT,d4
        lea     pics+PLOT_AT,a0
        rom     ROM_GFXPICTURE
        move.l  a5,a0
        rom     ROM_GFXPICTURE
        move.w  d6,d0                           ; the stick itself
        move.w  d7,d1
        bsr     plot_place
        and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        move.l  d1,d2
        move.l  d0,d1
        add.l   a4,d1
        subq.l  #2,d1
        add.l   #PLOT_Y-2,d2
        moveq   #5,d3
        moveq   #5,d4
        move.l  #C_DOT,d5
        rom     ROM_GFXFILL
        moveq   #0,d5                           ; the eight ways, green when it has been there
        lea     ways_at(pc),a0
.way:   moveq   #0,d1
        move.b  (a0)+,d1
        add.l   a4,d1
        moveq   #0,d2
        move.b  (a0)+,d2
        add.l   #PLOT_Y,d2
        moveq   #4,d3
        moveq   #4,d4
        move.l  d5,-(sp)
        move.b  ways_now,d0
        btst    d5,d0
        beq.s   .notyet
        moveq   #C_GREEN,d5
        bra.s   .colour
.notyet:
        moveq   #C_TEXTDIM,d5
.colour:
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        addq.w  #1,d5
        cmp.w   #8,d5
        blo.s   .way
        ; its name over it, its place under it in percent
        move.l  a1,a0
        moveq   #PLOT_Y-13-FIELD_Y,d2
        add.l   #FIELD_Y,d2
        bsr     middle_text
        lea     line,a0
        move.w  d6,d0
        bsr     percent
        move.b  #' ',(a0)+
        move.b  #' ',(a0)+
        move.w  d7,d0
        bsr     percent
        clr.b   (a0)
        lea     line,a0
        move.l  #PLOT_Y+PLOT+4,d2
        bsr     middle_text
        movem.l (sp)+,d0-d7/a0-a5
        rts
; A0 in the middle of the plot at x A4, at y D2
middle_text:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        moveq   #PLOT,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   a4,d1
        move.l  #C_LABEL,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4
        rts
; where the eight ways are in a plot: right, down and right, down …
ways_at:        dc.b    53,27,45,45,27,53,8,45,0,27,8,8,27,0,45,8
        even

; D0 = −32768 – 32767 (or a trigger's 0 – 32767) as −100 – 100, written at A0 (moved on)
percent:
        movem.l d0-d1,-(sp)
        muls.w  #100,d0
        bpl.s   .plus
        neg.l   d0
        add.l   #$4000,d0
        lsr.l   #8,d0
        lsr.l   #7,d0
        beq.s   .digits
        move.b  #'-',(a0)+
        bra.s   .digits
.plus:  add.l   #$4000,d0
        lsr.l   #8,d0
        lsr.l   #7,d0
.digits:
        bsr.s   number
        movem.l (sp)+,d0-d1
        rts
; D0 (0 – 999) written at A0 (moved on)
number: movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        divu.w  #100,d0
        move.w  d0,d1
        beq.s   .tens
        add.b   #'0',d1
        move.b  d1,(a0)+
.tens:  move.w  d0,d1                           ; (D1: whether there was a hundred)
        clr.w   d0
        swap    d0
        divu.w  #10,d0
        or.w    d0,d1
        beq.s   .ones
        move.w  d0,d1
        add.b   #'0',d1
        move.b  d1,(a0)+
.ones:  swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        movem.l (sp)+,d0-d1
        rts

; A trigger's bar at x D1, D0 how far it is pulled, A0 its name
draw_bar:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  d0,d6
        move.l  d1,d7
        move.l  a0,a1
        move.l  #BAR_Y,d2
        moveq   #BAR_W,d3
        moveq   #BAR_H,d4
        moveq   #C_SLOT,d5
        rom     ROM_GFXFILL
        move.l  d6,d4
        mulu.w  #BAR_H,d4
        add.l   #$4000,d4
        lsr.l   #8,d4
        lsr.l   #7,d4
        beq.s   .none
        move.l  #BAR_Y+BAR_H,d2
        sub.l   d4,d2
        move.l  #C_CYAN,d5
        cmp.l   #PULLED,d6
        blt.s   .fill
        moveq   #C_GREEN,d5
.fill:  rom     ROM_GFXFILL
.none:  move.l  a1,a0                           ; its name beside it, and percent under that
        move.l  d7,d1
        cmp.l   #W/2,d7
        blt.s   .right
        sub.l   #22,d1
        bra.s   .name
.right: add.l   #BAR_W+6,d1
.name:  move.l  d1,d7
        move.l  #BAR_Y,d2
        move.l  #C_LABEL,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        lea     line,a0
        move.w  d6,d0
        bsr     percent
        clr.b   (a0)
        lea     line,a0
        move.l  d7,d1
        move.l  #BAR_Y+13,d2
        move.l  #C_LABEL,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Under it: whether it is there, how much has been tried, and what to do or what is wrong
draw_words:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  chosen,d0
        add.b   #'1',d0
        lea     line,a0
        lea     txt_controller,a1
        bsr     copy
        move.b  d0,(a0)+
        lea     txt_there,a1
        bsr     is_real
        bne.s   .there
        lea     txt_keyboard,a1                 ; only the keyboard plays it
        tst.w   chosen
        bne.s   .nokeys
        move.w  INP+INP_CTRL,d1
        and.w   #INP_KEYPAD,d1
        bne.s   .there
.nokeys:
        lea     txt_absent,a1
        tst.w   T_SEEN(a2)
        beq.s   .there
        lea     txt_gone,a1
.there: bsr     copy
        clr.b   (a0)
        lea     line,a0
        moveq   #PAD,d1
        move.l  #FOOT_Y+6,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT

        move.l  T_TRIED(a2),d6                  ; how many of them
        and.l   #NEEDED,d6
        moveq   #0,d7
        moveq   #RROUND,d0
.count: btst    d0,d6
        beq.s   .not
        addq.w  #1,d7
.not:   dbf     d0,.count
        lea     line,a0
        move.w  d7,d0
        bsr     number
        lea     txt_of,a1
        bsr     copy
        clr.b   (a0)
        lea     line,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #W-PAD,d1
        sub.l   d0,d1
        move.l  #FOOT_Y+6,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT

        lea     txt_wake,a0                     ; what to do …
        moveq   #C_TEXTDIM,d3
        bsr     is_real
        bne.s   .real
        tst.w   chosen                          ; (the keys that play it, if the keyboard does: the
        bne.s   .say                            ; headline has no room for them beside the count)
        move.w  INP+INP_CTRL,d0
        and.w   #INP_KEYPAD,d0
        beq.s   .say
        lea     txt_keyed,a0
        bra.s   .say
.real:
        lea     txt_try,a0
        cmp.w   #NEEDED_N,d7
        bne.s   .astray
        lea     txt_whole,a0                    ; … that all is well …
        moveq   #C_GREENDARK,d3
.astray:
        cmp.w   #ASTRAY_FRAMES,T_STILL(a2)      ; … or that a stick does not come back
        blo.s   .second
        lea     txt_astray_l,a0
        moveq   #C_REDDARK,d3
        bra.s   .say
.second:
        cmp.w   #ASTRAY_FRAMES,T_STILL2(a2)
        blo.s   .say
        lea     txt_astray_r,a0
        moveq   #C_REDDARK,d3
.say:   moveq   #PAD,d1
        move.l  #FOOT_Y+20,d2
        bsr     say_wrapped
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The text A0 at D1, D2 in colour D3. One too wide for the window (in a look's wide letters) is
; broken at a space, the rest on a line under it
say_wrapped:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  a0,a2                           ; (the text)
        lea     wrap,a1                         ; a copy, to cut
        move.l  a1,a3
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1                           ; (its end)
        move.l  d1,d5
        move.l  d2,d6
        move.l  d3,d7
.fit:   move.l  a3,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.l   #W-(2*PAD),d0
        ble.s   .draw
.back:  cmp.l   a3,a1                           ; a word shorter
        bls.s   .draw
        cmp.b   #' ',-(a1)
        bne.s   .back
        clr.b   (a1)
        bra.s   .fit
.draw:  move.l  a3,a0
        move.l  d5,d1
        move.l  d6,d2
        move.l  d7,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  a1,d0                           ; the rest of it, after the space
        sub.l   a3,d0
        lea     (a2,d0.l),a0
        tst.b   (a0)+
        beq.s   .done
        move.l  d5,d1
        move.l  d6,d2
        add.l   #12,d2
        move.l  d7,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
; Z clear if the one shown is a controller that is there
is_real:
        movem.l d0/a0,-(sp)
        lea     real,a0
        move.w  chosen,d0
        tst.w   (a0,d0.w*2)
        movem.l (sp)+,d0/a0
        rts
; the text A1 copied to A0 (moved on), without its 0
copy:   tst.b   (a1)
        beq.s   .done
        move.b  (a1)+,(a0)+
        bra.s   copy
.done:  rts

; ── Pressed ────────────────────────────────────────────────────────────────

press:  cmp.l   #BAND_H,d2
        bhs.s   .under
        cmp.l   #W-PAD-RESET_W,d1
        bhs.s   .reset
        sub.l   #PAD,d1
        bmi     none
        divu.w  #SEG_W,d1
        cmp.w   #4,d1
        bhs     none
        move.w  d1,chosen
        move.w  #1,by_hand
        bra     redraw
.reset: bsr     forget
        bra     redraw
.under: cmp.l   #KEYS_Y-2,d2
        blo     none
        cmp.l   #W/2,d1
        bhs     none
        eor.w   #INP_KEYPAD,INP+INP_CTRL
        bra     redraw

        data
title:          dc.b    "Controllers",0
txt_pads:       dc.b    "1",0,"2",0,"3",0,"4",0,0
txt_reset:      dc.b    "Start Over",0
txt_left:       dc.b    "Left",0
txt_right:      dc.b    "Right",0
txt_lt:         dc.b    "LT",0
txt_rt:         dc.b    "RT",0
txt_controller: dc.b    "Controller ",0
txt_there:      dc.b    " is connected",0
txt_absent:     dc.b    " is not connected",0
txt_keyboard:   dc.b    " is the keyboard",0
txt_gone:       dc.b    " has been disconnected",0
txt_of:         dc.b    " of 18 work",0
txt_wake:       dc.b    "Connect one by cable or Bluetooth, and press a button on it.",0
txt_keyed:      dc.b    "Arrows, Z, X, A, S, Return and Tab play it. Or connect one, and press a button on it.",0
txt_try:        dc.b    "Press every button, pull the triggers all the way, and turn each stick round its edge.",0
txt_whole:      dc.b    "Everything works.",0
txt_astray_l:   dc.b    "The left stick does not come back to the middle.",0
txt_astray_r:   dc.b    "The right stick does not come back to the middle.",0
txt_keys:       dc.b    "The keyboard plays controller 1 too",0
        even
        include "controllers_parts.i"
pics:           incbin  "controllers_pics.bin"
        even
icon_pic:       incbin  "controllers_icon.bin"

        bss
        even
chosen:         ds.w    1                       ; the controller shown, 0 – 3
by_hand:        ds.w    1                       ; it was chosen in the window
real:           ds.w    4                       ; which controllers are there
keys_were:      ds.w    1                       ; INP_KEYPAD as it was when the window opened
seen:           ds.w    (INP_PAD_SIZE*4)/2      ; the four as they were drawn last
ways_now:       ds.b    2
line:           ds.b    96
wrap:           ds.b    128                     ; (say_wrapped's: a text's first line)
tries:          ds.b    T_SIZE*4                ; (forget clears these two)
been:           ds.b    PLOT_SIZE*8             ; for each controller, where the left stick and the right have been
