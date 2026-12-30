; solid_light.i — the light on what Solid shows, and how far away its eye is: three lamps, what there is without
; them, the lens, and what a picture of it has behind it, under it and on it. All of it is 22 bytes of the .n68m's
; first 32 (0 in a file from before: as at first), so it is saved with the objects and Undo has it back.
;
; A lamp is where it is round the object (degrees from the viewer, to the right) and how high up, seen by the
; viewer; or, if they stay with the object, seen from its front. The panel (View → Lamps) has a ball lit by them:
; a lamp's dot is dragged over it, out on the ring round it to come from behind.
;
; The flat views keep the light they had.

SCENE           equ     10                      ; where it is in a .n68m
SC_THERE        equ     0                       ; B  1: the rest says something
SC_LENS         equ     1                       ; B  0 as usual, 1 wide, 2 long
SC_BASE         equ     2                       ; B  the light there is without lamps, percent
SC_FLAGS        equ     3                       ; B  SCF_…
SC_BACK         equ     4                       ; B  a picture's: what is behind …
SC_FLOOR        equ     5                       ; B  … and under the object …
SC_SHINE        equ     6                       ; B  … and how it shines
SC_LAMPS        equ     8                       ; 3 × round.w, height.b, strength.b (percent, LAMP_OFF)
SC_COLOURS      equ     20                      ; W  four bits each, the first lamp's the lowest
SCENE_SIZE      equ     22
SCF_STAY        equ     1                       ; the lamps stay with the object
LAMP_OFF        equ     $80
LAMPS           equ     MS_LAMPS
LAMP_COLOURS    equ     8
LIGHT_LONGS     equ     21                      ; ms_lamp, ms_gain, ms_base, ms_nlamp, ms_fixed

PL_W            equ     200                     ; the panel, at the bottom right of the camera's view
PL_H            equ     116
PL_CX           equ     42                      ; … its ball's middle and radius, and its ring's
PL_CY           equ     62
PL_BALL         equ     26
PL_RING         equ     37
PL_SIDE         equ     (2*PL_RING+1)
PL_ROW          equ     20                      ; … its three rows, 20 apart
PL_ON_X         equ     88
PL_SL_X         equ     118
PL_SL_W         equ     56
PL_COL_X        equ     180
PL_COL_W        equ     13
PL_BASE_Y       equ     (PL_ROW+60)
PL_BASE_W       equ     75
PL_STAY_Y       equ     (PL_ROW+79)
PL_SHUT_X       equ     184

        text

; ── What is kept ─────────────────────────────────────────────────────────────

; The objects' own scene, or as at first → scene, and the light it makes
scene_read:
        movem.l d0-d2/a0-a2,-(sp)
        lea     std_scene,a0
        move.l  doc,a1
        cmp.l   #0,a1
        beq.s   .take
        cmp.b   #1,SCENE+SC_THERE(a1)
        bne.s   .take
        lea     SCENE(a1),a0
.take:  lea     scene,a1
        moveq   #(SCENE_SIZE/2)-1,d0
.copy:  move.w  (a0)+,(a1)+
        dbf     d0,.copy
        lea     scene,a1                        ; (from a file: nothing there may be out of bounds)
        lea     scene_most,a0
        moveq   #SC_SHINE-SC_LENS,d0
.each:  move.b  (a0)+,d1
        cmp.b   1(a1),d1
        bhs.s   .fine
        move.b  d1,1(a1)
.fine:  addq.l  #1,a1
        dbf     d0,.each
        lea     scene+SC_LAMPS,a1
        moveq   #LAMPS-1,d0
.lamp:  moveq   #0,d1
        move.w  (a1),d1
        divu.w  #360,d1
        swap    d1
        move.w  d1,(a1)
        move.b  2(a1),d1
        cmp.b   #90,d1
        ble.s   .high
        moveq   #90,d1
.high:  cmp.b   #-90,d1
        bge.s   .low
        moveq   #-90,d1
.low:   move.b  d1,2(a1)
        move.b  3(a1),d1
        moveq   #LAMP_OFF-256,d2
        and.b   d1,d2
        and.b   #$7F,d1
        cmp.b   #100,d1
        bls.s   .strong
        moveq   #100,d1
.strong:
        or.b    d2,d1
        move.b  d1,3(a1)
        addq.l  #4,a1
        dbf     d0,.lamp
        movem.l (sp)+,d0-d2/a0-a2
; What scene says → light_there (as mesh.s's lamps), the lens, and the panel's ball to be drawn again
scene_apply:
        movem.l d0-d5/a0-a3,-(sp)
        lea     light_there,a2
        moveq   #0,d5                           ; D5 how many are lit
        moveq   #0,d4
.lamp:  lea     scene+SC_LAMPS,a0
        move.b  3(a0,d4.w*4),d1
        bmi.s   .next
        and.l   #$7F,d1
        beq.s   .next
        lea     lamp_of,a1
        move.w  d4,(a1,d5.w*2)
        lsl.l   #5,d1                           ; its strength: 100 is 32 shades
        add.l   #50,d1
        divu.w  #100,d1
        lea     light_there+(9*8),a1
        move.w  d1,(a1,d5.w*2)
        move.l  d4,d0
        bsr     lamp_way                        ; → FP0 to the right, FP1 up, FP2 away
        btst    #0,scene+SC_FLAGS
        beq.s   .viewer
        fmove.d fp0,(a2)+                       ; (with the object: x, y, z)
        fmove.d fp2,(a2)+
        fmove.d fp1,(a2)+
        bra.s   .one
.viewer:
        fmove.d fp0,(a2)+
        fmove.d fp1,(a2)+
        fmove.d fp2,(a2)+
.one:   addq.w  #1,d5
.next:  addq.w  #1,d4
        cmp.w   #LAMPS,d4
        bne.s   .lamp
        lea     light_there+(9*8)+6,a1
        moveq   #0,d0
        move.b  scene+SC_BASE,d0
        mulu.w  #31,d0
        add.l   #50,d0
        divu.w  #100,d0
        move.w  d0,(a1)+                        ; ms_base
        move.w  d5,(a1)+                        ; ms_nlamp
        moveq   #0,d0
        move.b  scene+SC_FLAGS,d0
        and.w   #SCF_STAY,d0
        move.w  d0,(a1)+                        ; ms_fixed
        moveq   #0,d0
        move.b  scene+SC_LENS,d0
        lsl.w   #4,d0
        lea     lenses,a0
        add.w   d0,a0
        move.l  (a0)+,ms_eye
        move.l  (a0)+,ms_eye+4
        move.l  (a0)+,ms_lens
        move.l  (a0)+,ms_lens+4
        move.w  #1,ball_stale
        movem.l (sp)+,d0-d5/a0-a3
        rts

; mesh.s's light as it is made, for the flat views (once, before anything else)
light_first:
        lea     ms_lamp,a0
        lea     light_std,a1
        moveq   #LIGHT_LONGS-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        rts

; The light at A0 is mesh.s's now
light_set:
        movem.l d0/a0-a1,-(sp)
        lea     ms_lamp,a1
        moveq   #LIGHT_LONGS-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0/a0-a1
        rts

; What scene says is the objects' from now on: a step for Undo
scene_keep:
        movem.l d0-d3/a0-a2,-(sp)
        move.b  #1,scene+SC_THERE
        move.l  doc,d0
        beq.s   .done
        move.l  d0,a2
        move.l  doc_len,d1
        addq.l  #4,d1
        moveq   #0,d2
        rom     ROM_MEMALLOC
        tst.l   d0
        beq.s   .none
        move.l  d0,a1
        move.l  doc_len,d1
        lsr.l   #1,d1
.copy:  move.w  (a2)+,(a1)+
        subq.l  #1,d1
        bne.s   .copy
        move.l  d0,a1
        lea     SCENE(a1),a1
        lea     scene,a0
        moveq   #(SCENE_SIZE/2)-1,d1
.scene: move.w  (a0)+,(a1)+
        dbf     d1,.scene
        move.l  doc_len,d1
        jsr     hist_put
        tst.w   untouched                       ; (the stone: nothing to be asked about)
        bne.s   .done
        move.w  #1,modified
        jsr     make_title
        bra.s   .done
.none:  moveq   #MSE_MEMORY,d0
        jsr     say_error
.done:  jsr     ticks
        movem.l (sp)+,d0-d3/a0-a2
        rts

; ── Which way a lamp is ──────────────────────────────────────────────────────

; Lamp D0 as it is kept → FP0, FP1, FP2: to the right, up and away (16384 long)
lamp_way:
        movem.l d0/a0,-(sp)
        lea     scene+SC_LAMPS,a0
        lea     (a0,d0.w*4),a0
        moveq   #0,d0
        move.w  (a0),d0
        fmove.l d0,fp0
        fmul.d  one_degree,fp0
        move.b  2(a0),d0
        extb.l  d0
        fmove.l d0,fp1
        fmul.d  one_degree,fp1
        fcos.x  fp0,fp2
        fsin.x  fp0,fp0
        fcos.x  fp1,fp3
        fsin.x  fp1,fp1
        fmul.l  #16384,fp1
        fmul.l  #16384,fp3
        fmul.x  fp3,fp0
        fmul.x  fp3,fp2
        fneg.x  fp2,fp2
        movem.l (sp)+,d0/a0
        rts

; … as the viewer sees it now, whichever they stay with (ms_m the camera's)
lamp_seen:
        bsr.s   lamp_way
        btst    #0,scene+SC_FLAGS
        beq.s   .done
        move.l  a0,-(sp)
        fmove.d fp0,lw_x                        ; x, y (away), z (up): turned as the object is
        fmove.d fp2,lw_y
        fmove.d fp1,lw_z
        lea     ms_m,a0
        bsr.s   .row
        fmove.x fp3,fp0
        bsr.s   .row
        fmove.x fp3,fp1
        bsr.s   .row
        fmove.x fp3,fp2
        move.l  (sp)+,a0
.done:  rts
.row:   fmove.d (a0)+,fp3
        fmul.d  lw_x,fp3
        fmove.d (a0)+,fp4
        fmul.d  lw_y,fp4
        fadd.x  fp4,fp3
        fmove.d (a0)+,fp4
        fmul.d  lw_z,fp4
        fadd.x  fp4,fp3
        rts

; Lamp D0 is where the viewer sees FP0, FP1, FP2 (any length but 0)
lamp_put:
        movem.l d0-d2/a0,-(sp)
        btst    #0,scene+SC_FLAGS
        beq.s   .angles
        fmove.d fp0,lw_x
        fmove.d fp1,lw_y
        fmove.d fp2,lw_z
        lea     ms_m,a0
        bsr.s   .column
        fmove.x fp3,fp0
        bsr.s   .column
        fmove.x fp3,fp2
        bsr.s   .column
        fmove.x fp3,fp1
.angles:
        lea     scene+SC_LAMPS,a0
        lea     (a0,d0.w*4),a0
        fmove.x fp0,fp3                         ; how far from the upright: √(x² + away²)
        fmul.x  fp3,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3
        fmove.x fp1,fp5                         ; its height
        fmove.x fp3,fp6
        bsr.s   .angle
        move.b  d1,2(a0)
        fmove.l #1,fp4                          ; (right above: it stays where it was round it)
        fcmp.x  fp4,fp3
        fblt    .done
        fmove.x fp0,fp5
        fmove.x fp2,fp6
        fneg.x  fp6,fp6
        bsr.s   .angle
        tst.l   d1
        bpl.s   .round
        add.l   #360,d1
.round: cmp.l   #360,d1
        blo.s   .less
        sub.l   #360,d1
.less:  move.w  d1,(a0)
.done:  movem.l (sp)+,d0-d2/a0
        rts
.column:
        fmove.d (a0),fp3
        fmul.d  lw_x,fp3
        fmove.d 24(a0),fp4
        fmul.d  lw_y,fp4
        fadd.x  fp4,fp3
        fmove.d 48(a0),fp4
        fmul.d  lw_z,fp4
        fadd.x  fp4,fp3
        addq.l  #8,a0
        rts
.angle:                                         ; the angle whose sine is as FP5 and cosine as FP6 → D1, degrees
        fmove.l #0,fp7
        fcmp.x  fp7,fp6
        fbne    .some
        moveq   #90,d1
        fcmp.x  fp7,fp5
        fbge    .is
        moveq   #-90,d1
.is:    rts
.some:  moveq   #0,d2
        fbgt    .front
        move.w  #180,d2
.front: fdiv.x  fp6,fp5
        fatan.x fp5,fp7
        fdiv.d  one_degree,fp7
        fmove.l fp7,d1
        add.l   d2,d1
        rts

; They go with the viewer, or stay with the object: the light as it is just then
stay_or_go:
        movem.l d0-d1/a0,-(sp)
        jsr     camera_turn
        moveq   #LAMPS-1,d0
.each:  bsr     lamp_seen
        lea     ln_ways,a0
        move.w  d0,d1
        mulu.w  #24,d1
        add.l   d1,a0
        fmove.d fp0,(a0)+
        fmove.d fp1,(a0)+
        fmove.d fp2,(a0)+
        dbf     d0,.each
        bchg    #0,scene+SC_FLAGS
        moveq   #LAMPS-1,d0
.put:   lea     ln_ways,a0
        move.w  d0,d1
        mulu.w  #24,d1
        add.l   d1,a0
        fmove.d (a0)+,fp0
        fmove.d (a0)+,fp1
        fmove.d (a0)+,fp2
        bsr     lamp_put
        dbf     d0,.put
        movem.l (sp)+,d0-d1/a0
        rts

; mesh.s's numbers as the camera has them (ms_m)
camera_turn:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #P_CAMERA,d7
        jsr     pane_set
        jsr     ms_turn
        jsr     pane_unset
        movem.l (sp)+,d0-d7/a0-a6
        rts

; ── The panel ────────────────────────────────────────────────────────────────

; Lamps: its panel there, or away
menu_lamps:
        eor.w   #1,panel
        jsr     ticks
        jmp     redraw

; Where it is: pl_x, pl_y (Z set: it is not there). With four views it is over the right one's, so that what the
; lamps light is seen
panel_where:
        movem.l d0-d1/d7,-(sp)
        moveq   #0,d0
        tst.w   panel
        beq.s   .no
        moveq   #P_CAMERA,d7
        tst.w   four
        beq.s   .view
        tst.w   big
        bne.s   .view
        moveq   #P_RIGHT,d7
.view:  jsr     pane_where
        move.l  pn_x,d0
        add.l   pn_w,d0
        sub.l   #PL_W+4,d0
        bpl.s   .left
        moveq   #0,d0
.left:  move.l  pn_y,d1
        add.l   pn_h,d1
        sub.l   #PL_H+4,d1
        cmp.l   #BAND_H,d1
        bge.s   .top
        moveq   #BAND_H,d1
.top:   move.l  d0,pl_x
        move.l  d1,pl_y
        moveq   #1,d0
.no:    movem.l (sp)+,d0-d1/d7                  ; (the flags kept)
        rts

draw_panel:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     panel_where
        beq     .done
        bsr     camera_turn
        move.l  pl_x,d1
        move.l  pl_y,d2
        move.l  #PL_W,d3
        moveq   #PL_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFRAME
        lea     txt_m_lamps_plain,a0
        addq.l  #8,d1
        addq.l  #5,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_shut,a0
        move.l  pl_x,d1
        add.l   #PL_SHUT_X,d1
        moveq   #C_TEXTDIM,d3
        rom     ROM_GFXTEXT
        bsr     draw_ball
        ; the three of them: lit or not, how strong, what colour
        moveq   #0,d7
.row:   lea     scene+SC_LAMPS,a3
        lea     (a3,d7.l*4),a3
        move.l  d7,d2
        mulu.w  #20,d2
        add.l   #PL_ROW,d2
        add.l   pl_y,d2
        cmp.w   lamp_now,d7                     ; the one in hand: on grey
        bne.s   .plain
        move.l  pl_x,d1
        add.l   #PL_ON_X-4,d1
        subq.l  #2,d2
        moveq   #PL_COL_X+PL_COL_W+4-(PL_ON_X-4),d3
        moveq   #18,d4
        move.w  #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        addq.l  #2,d2
.plain: move.l  pl_x,d1
        add.l   #PL_ON_X,d1
        lea     line,a0
        move.b  d7,d0
        add.b   #'1',d0
        move.b  d0,(a0)
        clr.b   1(a0)
        moveq   #1,d5
        tst.b   3(a3)
        bpl.s   .on
        moveq   #0,d5
.on:    rom     ROM_GUICHECKBOX
        move.l  pl_x,d1
        add.l   #PL_SL_X,d1
        moveq   #PL_SL_W,d3
        moveq   #0,d5
        move.b  3(a3),d5
        and.w   #$7F,d5
        mulu.w  #10,d5
        rom     ROM_GUISLIDER
        move.l  pl_x,d1
        add.l   #PL_COL_X,d1
        moveq   #PL_COL_W,d3
        moveq   #14,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        subq.l  #2,d3
        subq.l  #2,d4
        move.l  d7,d0
        bsr     lamp_ink
        move.l  d0,d5
        rom     ROM_GFXFILL
        addq.l  #1,d7
        cmp.l   #LAMPS,d7
        bne     .row
        lea     txt_base,a0                     ; what there is without them
        move.l  pl_x,d1
        add.l   #PL_ON_X,d1
        move.l  pl_y,d2
        add.l   #PL_BASE_Y+3,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  pl_x,d1
        add.l   #PL_SL_X,d1
        subq.l  #3,d2
        moveq   #PL_BASE_W,d3
        moveq   #0,d5
        move.b  scene+SC_BASE,d5
        mulu.w  #10,d5
        rom     ROM_GUISLIDER
        lea     txt_stay,a0
        move.l  pl_x,d1
        add.l   #PL_ON_X,d1
        move.l  pl_y,d2
        add.l   #PL_STAY_Y,d2
        moveq   #0,d5
        btst    #0,scene+SC_FLAGS
        beq.s   .goes
        moveq   #1,d5
.goes:  rom     ROM_GUICHECKBOX
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; Lamp D0's colour: its number of eight, and NovaOS's nearest ink → D0
lamp_colour:
        move.l  d1,-(sp)
        move.w  d0,d1
        lsl.w   #2,d1
        move.w  scene+SC_COLOURS,d0
        lsr.w   d1,d0
        and.l   #LAMP_COLOURS-1,d0
        move.l  (sp)+,d1
        rts
lamp_ink:
        movem.l d1-d3/a0,-(sp)
        bsr.s   lamp_colour
        lea     lamp_rgb,a0
        move.l  (a0,d0.l*4),d0
        moveq   #0,d3
        move.b  d0,d3
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        lsr.l   #8,d0
        moveq   #0,d1
        move.b  d0,d1
        jsr     ms_nearest
        and.l   #255,d0
        movem.l (sp)+,d1-d3/a0
        rts

; The ball as the lamps light it, and those that are lit on it
draw_ball:
        movem.l d0-d7/a0-a3,-(sp)
        tst.w   ball_stale
        bne.s   .make
        btst    #0,scene+SC_FLAGS               ; (they stay with the object: it may have been turned)
        beq.s   .made
.make:  bsr     make_ball
.made:  lea     ball,a0
        move.l  pl_x,d1
        add.l   #PL_CX-PL_RING,d1
        move.l  pl_y,d2
        add.l   #PL_CY-PL_RING,d2
        moveq   #PL_SIDE,d3
        moveq   #PL_SIDE,d4
        rom     ROM_GFXPICTURE
        moveq   #LAMPS-1,d7
.lamp:  move.l  d7,d0
        bsr     lamp_dot
        beq.s   .next
        subq.l  #5,d1
        subq.l  #5,d2
        moveq   #11,d3                          ; a dot of its colour, its number in it
        moveq   #11,d4
        moveq   #C_TEXT,d5
        addq.l  #1,d1
        subq.l  #2,d3
        rom     ROM_GFXFILL
        subq.l  #1,d1
        addq.l  #1,d2
        addq.l  #2,d3
        subq.l  #2,d4
        rom     ROM_GFXFILL
        addq.l  #1,d1
        subq.l  #2,d3
        move.l  d7,d0
        bsr     lamp_ink
        move.l  d0,d5
        rom     ROM_GFXFILL
        lea     line,a0
        move.b  d7,d0
        add.b   #'1',d0
        move.b  d0,(a0)
        clr.b   1(a0)
        addq.l  #2,d1
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.next:  dbf     d7,.lamp
        movem.l (sp)+,d0-d7/a0-a3
        rts

; Where lamp D0's dot is in the window → D1, D2; Z set: it is not lit
lamp_dot:
        movem.l d0/a0,-(sp)
        lea     scene+SC_LAMPS,a0
        tst.b   3(a0,d0.w*4)
        bpl.s   .lit
        moveq   #0,d0
        bra     .done
.lit:   bsr     lamp_seen                       ; its way, 1 long
        fdiv.l  #16384,fp0
        fdiv.l  #16384,fp1
        fdiv.l  #16384,fp2
        fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3                         ; FP3 how far from the middle, a ball of 1
        fmove.x fp3,fp4
        fmul.l  #PL_BALL,fp4                    ; FP4 so many pixels …
        fmove.l #0,fp5
        fcmp.x  fp5,fp2
        fble    .front
        fcmp.d  most_sine,fp2                   ; … or from behind: on the ring, right behind on its rim
        fble    .sine
        fmove.d most_sine,fp2
.sine:  fasin.x fp2,fp4
        fdiv.d  one_degree,fp4
        fmul.l  #PL_RING-PL_BALL,fp4
        fdiv.l  #90,fp4
        fadd.l  #PL_BALL,fp4
.front: fcmp.d  least_sine,fp3
        fbgt    .side
        fmove.l #0,fp0                          ; (right in front or behind: up)
        fmove.l #1,fp1
        bra.s   .put
.side:  fdiv.x  fp3,fp0
        fdiv.x  fp3,fp1
.put:   fmul.x  fp4,fp0
        fmul.x  fp4,fp1
        fmove.l fp0,d1
        fmove.l fp1,d2
        neg.l   d2
        add.l   #PL_CX,d1
        add.l   pl_x,d1
        add.l   #PL_CY,d2
        add.l   pl_y,d2
        moveq   #1,d0
.done:  movem.l (sp)+,d0/a0                     ; (the flags kept)
        rts

; Lamp D0 goes to D1, D2 of the panel
lamp_there:
        movem.l d0-d2,-(sp)
        sub.l   #PL_CX,d1
        sub.l   #PL_CY,d2
        neg.l   d2
        fmove.l d1,fp0
        fmove.l d2,fp1
        fmove.x fp0,fp3
        fmul.x  fp3,fp3
        fmove.x fp1,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3                         ; FP3 pixels from the middle
        fcmp.l  #PL_BALL,fp3
        fbgt    .ring
        fmove.l #PL_BALL*PL_BALL,fp2            ; on the ball: straight towards us from there
        fmul.x  fp3,fp3
        fsub.x  fp3,fp2
        fsqrt.x fp2,fp2
        fneg.x  fp2,fp2
        bra.s   .put
.ring:  fdiv.x  fp3,fp0
        fdiv.x  fp3,fp1
        fcmp.l  #PL_RING,fp3
        fble    .within
        fmove.l #PL_RING,fp3
.within:
        fsub.l  #PL_BALL,fp3                    ; from the side, up to right behind
        fmul.l  #90,fp3
        fdiv.l  #PL_RING-PL_BALL,fp3
        fmul.d  one_degree,fp3
        fsin.x  fp3,fp2
        fcos.x  fp3,fp3
        fmul.x  fp3,fp0
        fmul.x  fp3,fp1
        fmul.l  #1000,fp0
        fmul.l  #1000,fp1
        fmul.l  #1000,fp2
.put:   movem.l (sp)+,d0-d2
        bra     lamp_put

; The ball's pixels: how a white one is lit, and the ring round it
make_ball:
        movem.l d0-d7/a0-a6,-(sp)
        clr.w   ball_stale
        tst.w   ball_shades_made
        bne.s   .shades
        move.w  #1,ball_shades_made
        move.w  #236,ms_r
        move.w  #236,ms_g
        move.w  #236,ms_b
        lea     ball_shades,a0
        jsr     ms_shades
.shades:
        lea     ball_light,a2                   ; the lamps as the viewer sees them
        moveq   #0,d6
.lamp:  cmp.w   light_there+(9*8)+8,d6          ; (ms_nlamp)
        bhs.s   .lamps
        lea     lamp_of,a0
        move.w  (a0,d6.w*2),d0
        ext.l   d0
        bsr     lamp_seen
        fmove.w fp0,(a2)+
        fmove.w fp1,(a2)+
        fmove.w fp2,(a2)+
        lea     light_there+(9*8),a0
        move.w  (a0,d6.w*2),(a2)+
        addq.w  #1,d6
        bra.s   .lamp
.lamps: lea     light_there,a0
        jsr     light_set
        lea     ball,a3
        moveq   #-PL_RING,d6                    ; D6 down, D3 to the right
.row:   moveq   #-PL_RING,d3
.pixel: move.l  d3,d0
        muls.w  d0,d0
        move.l  d6,d1
        muls.w  d1,d1
        add.l   d1,d0
        moveq   #0,d1
        cmp.l   #PL_RING*PL_RING+PL_RING,d0
        bhi.s   .put
        move.w  #C_SEPARATOR,d1
        cmp.l   #PL_BALL*PL_BALL+PL_BALL,d0
        bhi.s   .put
        fmove.l #PL_BALL*PL_BALL+PL_BALL+1,fp0  ; which way it looks there
        fsub.l  d0,fp0
        fsqrt.x fp0,fp0
        fmul.l  #16384/PL_BALL,fp0
        fmove.l fp0,d2
        movem.l d3/d6,-(sp)
        exg     d2,d3                           ; (D1 right, D2 up, D3 away)
        move.l  d2,d1
        muls.w  #16384/PL_BALL,d1
        move.l  d6,d2
        muls.w  #-(16384/PL_BALL),d2
        neg.l   d3
        lea     ball_light,a4
        jsr     ms_shade
        movem.l (sp)+,d3/d6
        lsl.l   #4,d0
        lea     ball_shades,a0
        add.l   d0,a0
        move.l  d6,d0
        and.l   #3,d0
        lsl.l   #2,d0
        move.l  d3,d1
        and.l   #3,d1
        add.l   d1,d0
        moveq   #0,d1
        move.b  (a0,d0.l),d1
.put:   move.b  d1,(a3)+
        addq.l  #1,d3
        cmp.l   #PL_RING,d3
        ble   .pixel
        addq.l  #1,d6
        cmp.l   #PL_RING,d6
        ble     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Pressed at D1, D2 in the window: on the panel? → Z clear, and D0 the answer
panel_press:
        bsr     panel_where
        bne.s   .there
        rts
.there: movem.l d1-d7/a0-a3,-(sp)
        sub.l   pl_x,d1
        bmi     .not
        cmp.l   #PL_W,d1
        bge     .not
        sub.l   pl_y,d2
        bmi     .not
        cmp.l   #PL_H,d2
        bge     .not
        clr.w   doing
        cmp.l   #PL_ROW-4,d2
        bge.s   .in
        cmp.l   #PL_SHUT_X-6,d1
        blt     .nothing
        clr.w   panel
        jsr     ticks
        movem.l (sp)+,d1-d7/a0-a3
        jsr     redraw                          ; (what was under it)
        bra     .taken
.in:    cmp.l   #PL_CX+PL_RING+4,d1
        bge     .right
        bsr     camera_turn                     ; the ball: the dot there, or the one in hand comes
        move.l  d1,d5
        move.l  d2,d6
        moveq   #0,d7
.dot:   move.l  d7,d0
        bsr     lamp_dot
        beq.s   .next
        sub.l   pl_x,d1
        sub.l   d5,d1
        muls.w  d1,d1
        sub.l   pl_y,d2
        sub.l   d6,d2
        muls.w  d2,d2
        add.l   d2,d1
        cmp.l   #49,d1
        bhi.s   .next
        move.w  d7,lamp_now
        bra.s   .hold
.next:  addq.l  #1,d7
        cmp.l   #LAMPS,d7
        bne.s   .dot
        move.l  d5,d1
        sub.l   #PL_CX,d1
        muls.w  d1,d1
        move.l  d6,d2
        sub.l   #PL_CY,d2
        muls.w  d2,d2
        add.l   d2,d1
        cmp.l   #(PL_RING+3)*(PL_RING+3),d1
        bhi     .nothing
        move.w  lamp_now,d0
        ext.l   d0
        lea     scene+SC_LAMPS,a0
        and.b   #$7F,3(a0,d0.w*4)
        move.l  d5,d1
        move.l  d6,d2
        bsr     lamp_there
        bsr     scene_apply
.hold:  moveq   #D_LAMP,d0
        bra     .doing
.right: move.l  d2,d0
        sub.l   #PL_ROW-3,d0
        divu.w  #20,d0
        ext.l   d0
        cmp.l   #LAMPS,d0
        blo.s   .row
        cmp.l   #LAMPS,d0
        bne.s   .under
        cmp.l   #PL_SL_X-4,d1                   ; how much there is without them
        blt     .nothing
        moveq   #D_BASE,d0
        bra     .slide
.under: bsr     stay_or_go
        bra   .kept
.row:   move.w  d0,lamp_now
        lea     scene+SC_LAMPS,a0
        lea     (a0,d0.w*4),a0
        cmp.l   #PL_SL_X-4,d1
        blt.s   .on_off
        cmp.l   #PL_COL_X-3,d1
        bge.s   .colour
        and.b   #$7F,3(a0)
        moveq   #D_STRENGTH,d0
.slide: move.w  d0,doing
        bsr     panel_slide
        move.w  doing,d0
.doing: move.w  d0,doing
        move.w  #1,held
        move.w  #1,dragged
        bra.s   .all
.on_off:
        eor.b   #LAMP_OFF,3(a0)
        bra.s   .kept
.colour:
        move.l  d0,d4                           ; the next of the eight (Shift: the one before)
        bsr     lamp_colour
        addq.w  #1,d0
        btst    #0,d3
        beq.s   .forward
        subq.w  #2,d0
.forward:
        and.w   #LAMP_COLOURS-1,d0
        lsl.w   #2,d4
        lsl.w   d4,d0
        moveq   #15,d1
        lsl.w   d4,d1
        not.w   d1
        and.w   scene+SC_COLOURS,d1
        or.w    d0,d1
        move.w  d1,scene+SC_COLOURS
        move.l  #txt_h_colour,msg
.kept:  bsr     scene_apply
        bsr     scene_keep
.all:   movem.l (sp)+,d1-d7/a0-a3
        jsr     redraw_camera
        bra.s   .taken
.nothing:
        movem.l (sp)+,d1-d7/a0-a3
        moveq   #0,d0
.taken: move.w  #0,ccr
        rts
.not:   movem.l (sp)+,d1-d7/a0-a3
        cmp.w   d0,d0
        rts

; Held (doing D_LAMP …), the pointer at D1, D2 in the window
panel_drag:
        move.w  #1,held
        cmp.l   at_x,d1
        bne.s   .moved
        cmp.l   at_y,d2
        beq.s   .same
.moved: move.l  d1,at_x
        move.l  d2,at_y
        bsr     panel_where
        beq.s   .same
        sub.l   pl_x,d1
        sub.l   pl_y,d2
        cmp.w   #D_LAMP,doing
        bne.s   .slide
        bsr     camera_turn
        move.w  lamp_now,d0
        ext.l   d0
        bsr     lamp_there
        bsr     scene_apply
        bra.s   .shown
.slide: bsr.s   panel_slide
.shown: jmp     redraw_camera
.same:  jmp     none

; The slider in hand (doing) to D1 of the panel
panel_slide:
        movem.l d0-d2/a0,-(sp)
        moveq   #PL_SL_W-10,d2
        cmp.w   #D_BASE,doing
        bne.s   .wide
        moveq   #PL_BASE_W-10,d2
.wide:  sub.l   #PL_SL_X+5,d1
        bpl.s   .least
        moveq   #0,d1
.least: cmp.l   d2,d1
        ble.s   .most
        move.l  d2,d1
.most:  mulu.w  #100,d1
        move.l  d2,d0
        lsr.l   #1,d0
        add.l   d0,d1
        divu.w  d2,d1
        cmp.w   #D_BASE,doing
        beq.s   .base
        lea     scene+SC_LAMPS,a0
        move.w  lamp_now,d0
        move.b  d1,3(a0,d0.w*4)
        bra.s   .set
.base:  move.b  d1,scene+SC_BASE
.set:   bsr     scene_apply
        movem.l (sp)+,d0-d2/a0
        rts

; Let go: a step for Undo
panel_let_go:
        bsr     scene_keep
        jmp     redraw_camera

; The lens D1 of the menu's three
set_lens:
        move.b  lens_of(pc,d1.w),d1
        move.b  d1,scene+SC_LENS
        bsr     scene_apply
        bsr     scene_keep
        jmp     redraw
lens_of:        dc.b    1,0,2,0                 ; (Wide, As Usual, Long: SC_LENS; and the other way round)

        data
        even
one_degree:     dc.d    0.017453292519943295
most_sine:      dc.d    0.99999
least_sine:     dc.d    0.02
lenses:         dc.d    3.4,3.2496153618543843  ; ms_eye, ms_lens: as usual …
                dc.d    1.7,1.3747727084867520  ; … wide: near, and what is farther away much smaller …
                dc.d    9.0,8.9442719099991590  ; … long: far away
std_scene:      dc.b    1,0,23,0,0,2,1,0        ; a floor of checks, a little shine; one lamp, over the viewer's left
                dc.w    328                     ;   shoulder, two that may be lit: from the right, from behind
                dc.b    33,75
                dc.w    65
                dc.b    12,30+LAMP_OFF
                dc.w    205
                dc.b    35,70+LAMP_OFF
                dc.w    $0510
scene_most:     dc.b    2,100,1,BACKS-1,FLOORS-1,SHINES-1
lamp_rgb:       dc.l    $FFFFFF,$FFE2B0,$FFA040,$FF5040,$FF60D0,$7088FF,$A0D8FF,$88FF90
menu_lens:      dc.l    txt_m_lens
menu_lenses:    dc.w    M_LENS
                dc.l    txt_l_wide
                dc.w    M_LENS+1
                dc.l    txt_l_usual
                dc.w    M_LENS+2
                dc.l    txt_l_long
                dc.w    -1
txt_m_lamps:    dc.b    "Lamps",9,"Cmd+L",0
txt_m_lamps_plain:
                dc.b    "Lamps",0
txt_shut:       dc.b    "×",0
txt_base:       dc.b    "Base",0
txt_stay:       dc.b    "Stay with It",0
txt_h_colour:   dc.b    "A lamp's colour is seen in the picture (Cmd+Return)",0
txt_m_lens:     dc.b    "Lens",0
txt_l_wide:     dc.b    "Wide",0
txt_l_usual:    dc.b    "As Usual",0
txt_l_long:     dc.b    "Long",0
        even

        bss
        even
scene:          ds.b    SCENE_SIZE
light_std:      ds.l    LIGHT_LONGS             ; mesh.s's as it was made, for the flat views …
light_there:    ds.l    LIGHT_LONGS             ; … and the scene's
lamp_of:        ds.w    LAMPS                   ; which of the three each of ms_nlamp is
lamp_now:       ds.w    1                       ; the one in hand in the panel
panel:          ds.w    1                       ; it is there
pl_x:           ds.l    1
pl_y:           ds.l    1
lw_x:           ds.l    2
lw_y:           ds.l    2
lw_z:           ds.l    2
ln_ways:        ds.l    2*3*LAMPS
ball_stale:     ds.w    1
ball_shades_made: ds.w  1
ball_light:     ds.w    4*LAMPS
ball_shades:    ds.b    MS_SHADES*MS_TILE
ball:           ds.b    PL_SIDE*PL_SIDE
        even

        text
