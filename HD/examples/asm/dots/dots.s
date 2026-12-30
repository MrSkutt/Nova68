; DOTS – how many dots can move on the screen at once? On the Atari ST it is a contest, and 8,500 a frame was the number
; to beat when this was written. This counts what Nova 68 does at 640 × 480, sixty times a second: it begins at about
; the ST's number and puts more in until the frame is full.
;
; Every dot is put on the screen by the CPU, one at a time, in every frame, at a new place. The blitter clears a screen
; meanwhile, and there are four: the one shown, the one that was shown and is cleared, the one that is drawn, and the one
; drawn last, which comes next.
;
; Scenes 1 to 3, the weaves: dot (u, v) is at P(u) + Q(v), where P and Q are curves in space that turn and change. A place
; on the screen is an address, and addresses can be added too: P's points are addresses, and Q's points are written into
; the program as the displacements of a row of instructions (Nova 68 has no instruction cache that must be told),
;       addq.b  #1,displacement(a1)             ; 9 cycles, and the dots that meet shine brighter
; which is run once for each point of P. In scene 3 it is move.b, 5 cycles: more dots, but none adds to another.
;
; Scene 4, the planet: every dot has a place in space of its own, which is turned about all three axes. The turn is done
; for each step along x, y and z on its own, once a frame, and a dot adds the three it has:
;       move.l  x(a2),d0                        ; (four dots share one)
;       movea.l y(a3),a0
;       adda.l  z(a4),a0
;       addq.b  #1,(a0,d0.l)                    ; 27 cycles a dot
;
; A dot's number is how many dots there are at that place, so the sum of all the bytes of a finished screen is the number
; of dots: the counter does not cheat, and tests/Nova68.Tests/DotsTests.cs adds them up.
;
; The colours are the line list's: every second line has its own twenty, from a dark one for a single dot to white, and
; they wander down the screen. All the lists are made at the start, one for each step.
;
; Space or a mouse button: the next scene. Esc: the end.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o dots.n68 dots.s

        include "nova68.i"

SW              equ     640
SH              equ     480
MIDDLE          equ     (218*SW)+(SW/2)         ; where the shapes are, from a screen's top left
GUARD           equ     32*SW                   ; room above and below the screens, should a shape reach too far
BUFFERS         equ     4
BAND            equ     100*SW                  ; from one address register to the next: what a displacement reaches

LEVELS          equ     20                      ; the brightnesses with colours of their own on each pair of lines
HUES            equ     240                     ; the pairs of lines, and the colours down them
PHASES          equ     120                     ; the lists: how far the colours have wandered
LETTERS         equ     241                     ; the big letters' colours: six of the bevel, then the core
CORE            equ     247
SMALL           equ     248                     ; the counter's

TOP_Y           equ     10                      ; the counter's lines
TEXT_Y          equ     440                     ; the scroller's
LIST_SIZE       equ     ((HUES*LEVELS)+64)*8
BIG             equ     VID_TILE                ; the tile layers: the scroller and the counter
COUNTER         equ     VID_TILE+VID_TILE_SIZE

GLOW            equ     0                       ; the kinds of scene
PLAIN           equ     1
PLANET          equ     2
SCENE_LENGTH    equ     1792                    ; frames: 16 bars of the tune
FIRST           equ     92                      ; a weave begins with 92 × 92 dots
FIRST_GROUPS    equ     2125                    ; the planet with 8,500
MOST_U          equ     1000
GROUPS          equ     20000                   ; the planet's dots, in fours
GROUP_SIZE      equ     52                      ; a four's instructions in bytes
BALL            equ     112                     ; the planet, and its ring from … to
RING_IN         equ     142
RING_OUT        equ     210

; a scene
SC_KIND         equ     0                       ; W
SC_STEPS        equ     2                       ; 6 × W: how many times each part of P and of Q goes round
SC_SIZES        equ     14                      ; 6 × W: how far, in pixels
SC_DRIFT        equ     26                      ; 6 × W: how fast their beginnings wander
SC_TURN         equ     38                      ; 3 × W: how fast it turns
SC_SIZE         equ     44

        text

start:  lea     VID,a5
        clr.w   VID_CTRL(a5)
        move.w  #5,VID_MODE(a5)                 ; 640 × 480, a byte a pixel
        clr.l   VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        move.w  #1,held
        bsr     make_sines
        bsr     make_rows
        bsr     make_lists
        bsr     make_planet
        bsr     make_text
        move.l  #screens,d0                     ; the four screens
        lea     screen,a0
        moveq   #BUFFERS-1,d1
.each:  move.l  d0,(a0)+
        add.l   #SW*SH,d0
        dbf     d1,.each
        moveq   #0,d0
        bsr     begin_scene
        bsr     start_music
        rom     ROM_WAITVBL
        move.l  d0,last_vbl
        move.l  SYS+SYS_IDLE_COUNT,last_idle
        move.l  screen,VID+VID_BITMAP
        move.l  #lists,VID+VID_COPPER
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID+VID_CTRL

frame:  rom     ROM_WAITVBL
        move.l  d0,d1
        sub.l   last_vbl,d1                     ; more than one since last time: a frame was missed
        move.l  d0,last_vbl
        subq.l  #1,d1
        add.l   d1,missed
        move.l  d1,late
        move.l  SYS+SYS_IDLE_COUNT,d0
        move.l  d0,d1
        sub.l   last_idle,d0                    ; the cycles that were over in the last frame
        move.l  d1,last_idle
        move.l  d0,idle

        bsr     swap_screens
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne     quit
        bsr     next_scene
        bsr     more
        bsr     scroller
        bsr     count
        bsr     turn
        cmp.w   #PLANET,kind
        beq.s   .planet
        bsr     weave
        bra.s   frame
.planet:
        bsr     planet
        bra     frame

quit:   sub.l   a0,a0
        rom     ROM_SETVBLHOOK
        lea     AUD+AUD_YM,a0                   ; the YM silent, its effects off
        clr.l   8*4(a0)
        clr.l   9*4(a0)
        clr.l   10*4(a0)
        move.l  #$3F,7*4(a0)
        clr.l   AUD_YM_FX-AUD_YM(a0)
        clr.l   AUD_YM_FX-AUD_YM+$20(a0)
        clr.l   AUD_YM_PAN-AUD_YM(a0)
        clr.l   AUD_YM_PAN-AUD_YM+4(a0)
        lea     VID,a5
        clr.w   VID_CTRL(a5)
        clr.w   BIG+TL_CTRL(a5)
        clr.w   COUNTER+TL_CTRL(a5)
        clr.w   VID_MODE(a5)
        moveq   #0,d1
        rom     ROM_EXIT

; --- The frame -------------------------------------------------------------------------------------------------------

; The screen drawn last is shown from the next frame on, and the one shown before the one that is shown now is cleared
swap_screens:
        lea     screen,a0
        movem.l (a0),d0-d3                      ; (the shown one, the next, the one drawn now, the one cleared now)
        movem.l d1-d3,(a0)
        move.l  d0,12(a0)
        lea     VID,a5
        move.l  d2,VID_BITMAP(a5)
        lea     BLT,a1
        move.l  d0,BLT_DST(a1)
        move.l  #SW,BLT_DST_STRIDE(a1)
        move.w  #SW,BLT_W(a1)
        move.w  #SH,BLT_H(a1)
        clr.w   BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        clr.l   BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
        move.w  phase,d0                        ; the colours wander
        addq.w  #1,d0
        cmp.w   #PHASES,d0
        blo.s   .in
        moveq   #0,d0
.in:    move.w  d0,phase
        mulu.w  #LIST_SIZE/8,d0
        lsl.l   #3,d0
        add.l   #lists,d0
        move.l  d0,VID_COPPER(a5)
        rts

; The next scene, when this one has been shown for long enough or a key or a button says so
next_scene:
        moveq   #0,d2
        move.w  INP+INP_MOUSE_BTN,d2
        btst    #4,INP+INP_KEYS+5               ; Space ($2C)
        beq.s   .mouse
        moveq   #1,d2
.mouse: tst.w   d2
        beq.s   .up
        tst.w   held
        bne.s   .time
        move.w  #1,held
        bra.s   .next
.up:    clr.w   held
.time:  addq.w  #1,scene_time
        cmp.w   #SCENE_LENGTH,scene_time
        blo.s   .done
.next:  move.w  scene,d0
        addq.w  #1,d0
        cmp.w   #SCENES,d0
        blo.s   begin_scene
        moveq   #0,d0
        bra.s   begin_scene
.done:  rts

begin_scene:                                    ; D0 = which
        move.w  d0,scene
        mulu.w  #SC_SIZE,d0
        add.l   #scenes,d0
        move.l  d0,scene_at
        move.l  d0,a0
        move.w  SC_KIND(a0),kind
        clr.w   scene_time
        clr.w   full
        lea     angles,a1                       ; each scene goes the same way every time
        moveq   #(3+6)-1,d0
.still: clr.w   (a1)+
        dbf     d0,.still
        move.w  #FIRST,nu
        move.w  #FIRST,nv
        move.l  #FIRST_GROUPS,groups
        moveq   #9,d0                           ; the cycles a dot takes
        cmp.w   #PLAIN,kind
        bne.s   .set
        moveq   #5,d0
.set:   move.w  d0,dot_cycles
        rts

; More dots, as long as there is time over for them: a few every second frame, when the last change has been measured
more:   tst.l   late                            ; too many: some fewer, and that is all there is room for
        beq.s   .intime
        cmp.w   #30,scene_time                  ; (not the first frame's fault)
        blo     .done
        move.w  #1,full
        subq.w  #4,nu
        sub.l   #64,groups
        rts
.intime:
        tst.w   full
        bne     .done
        cmp.w   #90,scene_time                  ; the first number stands for a while
        blo     .done
        btst    #0,scene_time+1
        bne     .done
        cmp.w   #PLANET,kind
        beq.s   .groups
        move.w  nu,d0                           ; four more points on the shorter curve: what they cost
        cmp.w   nv,d0
        bls.s   .short
        move.w  nv,d0
.short: move.w  nu,d1
        add.w   nv,d1
        sub.w   d0,d1                           ; (the longer one's points)
        mulu.w  dot_cycles,d1
        lsl.l   #2,d1
        add.l   #3000,d1
        cmp.l   idle,d1
        bhi.s   .full
        move.w  nu,d0
        cmp.w   #MOST_U,d0
        bhs.s   .full
        cmp.w   nv,d0
        bls.s   .u
        addq.w  #4,nv
        rts
.u:     addq.w  #4,nu
        rts
.groups:
        cmp.l   #(64*110)+3000,idle
        blo.s   .few
        cmp.l   #GROUPS-64,groups
        bhs.s   .full
        add.l   #64,groups
        rts
.few:   cmp.l   #(8*110)+3000,idle
        blo.s   .full
        addq.l  #8,groups
        rts
.full:  move.w  #1,full
.done:  rts

; How it is turned: the three angles go on, and the screen's x and y of the three axes, 1.15, in matrix
turn:   move.l  scene_at,a1
        lea     SC_TURN(a1),a1
        lea     angles,a2
        lea     sine,a0
        lea     sines3,a3
        moveq   #3-1,d7
.angle: move.w  (a1)+,d0
        add.w   d0,(a2)
        move.w  (a2)+,d0
        move.w  (a0,d0.w*2),(a3)+
        add.w   #16384,d0
        move.w  (a0,d0.w*2),(a3)+
        dbf     d7,.angle
        lea     sines3,a3                       ; sin a, cos a, sin b, cos b, sin c, cos c
        lea     matrix,a4
        move.w  4(a3),d2
        muls.w  0(a3),d2
        add.l   d2,d2
        swap    d2                              ; sin b · sin a
        move.w  4(a3),d3
        muls.w  2(a3),d3
        add.l   d3,d3
        swap    d3                              ; sin b · cos a
        move.w  10(a3),d0                       ; the x axis's x: cos c · cos b
        muls.w  6(a3),d0
        add.l   d0,d0
        swap    d0
        move.w  d0,0(a4)
        move.w  10(a3),d0                       ; the y axis's: cos c · sin b · sin a − sin c · cos a
        muls.w  d2,d0
        move.w  8(a3),d1
        muls.w  2(a3),d1
        sub.l   d1,d0
        add.l   d0,d0
        swap    d0
        move.w  d0,2(a4)
        move.w  10(a3),d0                       ; the z axis's: cos c · sin b · cos a + sin c · sin a
        muls.w  d3,d0
        move.w  8(a3),d1
        muls.w  0(a3),d1
        add.l   d1,d0
        add.l   d0,d0
        swap    d0
        move.w  d0,4(a4)
        move.w  8(a3),d0                        ; and their y: sin c · cos b
        muls.w  6(a3),d0
        add.l   d0,d0
        swap    d0
        move.w  d0,6(a4)
        move.w  8(a3),d0                        ; sin c · sin b · sin a + cos c · cos a
        muls.w  d2,d0
        move.w  10(a3),d1
        muls.w  2(a3),d1
        add.l   d1,d0
        add.l   d0,d0
        swap    d0
        move.w  d0,8(a4)
        move.w  8(a3),d0                        ; sin c · sin b · cos a − cos c · sin a
        muls.w  d3,d0
        move.w  10(a3),d1
        muls.w  0(a3),d1
        sub.l   d1,d0
        add.l   d0,d0
        swap    d0
        move.w  d0,10(a4)
        rts

; --- The weaves ------------------------------------------------------------------------------------------------------

weave:  move.l  scene_at,a1                     ; where the curves' parts begin now
        lea     SC_DRIFT(a1),a2
        lea     drift,a3
        moveq   #6-1,d7
.drift: move.w  (a2)+,d0
        add.w   d0,(a3)+
        dbf     d7,.drift

        moveq   #0,d6                           ; P: its points as addresses in the screen that is drawn
        move.w  nu,d7
        bsr     knots
        move.l  screen+8,a5
        add.l   #MIDDLE,a5
        lea     rows_p,a4
        lea     points,a3
        lea     knot,a1
        move.w  curve_shift,d4
.p_part:
        movem.l (a1)+,d0/d1                     ; x and y, 16.16, and a step to the next
        movem.l (a1),d5/d6
        sub.l   d0,d5
        sub.l   d1,d6
        asr.l   d4,d5
        asr.l   d4,d6
        move.w  curve_each,d7
.p_point:
        move.l  d1,d2
        swap    d2
        move.l  (a4,d2.w*4),a6
        move.l  d0,d3
        swap    d3
        add.w   d3,a6
        add.l   a5,a6
        move.l  a6,(a3)+
        add.l   d5,d0
        add.l   d6,d1
        dbf     d7,.p_point
        subq.w  #1,curve_parts
        bne.s   .p_part

        moveq   #6,d6                           ; Q: its points as instructions
        move.w  nv,d7
        bsr     knots
        lea     rows_glow,a4
        cmp.w   #PLAIN,kind
        bne.s   .table
        lea     rows_plain,a4
.table: lea     code,a3
        lea     pass_head(pc),a2
        moveq   #(pass_end-pass_head)/2-1,d0
.head:  move.w  (a2)+,(a3)+
        dbf     d0,.head
        lea     knot,a1
        move.w  curve_shift,d4
.q_part:
        movem.l (a1)+,d0/d1
        movem.l (a1),d5/d6
        sub.l   d0,d5
        sub.l   d1,d6
        asr.l   d4,d5
        asr.l   d4,d6
        move.w  curve_each,d7
.q_point:
        move.l  d1,d2
        swap    d2
        move.l  (a4,d2.w*4),d2                  ; the instruction, and the line's displacement
        move.l  d0,d3
        swap    d3
        add.w   d3,d2
        move.l  d2,(a3)+
        add.l   d5,d0
        add.l   d6,d1
        dbf     d7,.q_point
        subq.w  #1,curve_parts
        bne.s   .q_part
        move.w  #$51CF,(a3)+                    ; dbf d7,code
        move.l  #code,d0
        sub.l   a3,d0
        move.w  d0,(a3)+
        move.w  #$4E75,(a3)+                    ; rts

        lea     points,a3                       ; all of Q at each point of P
        lea     shades,a4
        move.l  #BAND,d5
        move.w  nu,d7
        subq.w  #1,d7
        jmp     code

; What the row of instructions begins with: the address, and those 100 lines above and below it
pass_head:
        move.l  (a3)+,a1
        move.l  a1,a0
        sub.l   d5,a0
        move.l  a1,a2
        add.l   d5,a2
        move.b  (a4)+,d0                        ; scene 3: this row's brightness
pass_end:

; Points along a curve: D6 = 0 for P, 6 for Q, D7 = how many the curve has. Every fourth is computed (every one when they
; are few), and one more, into knot; those between lie on a line, which is a fraction of a pixel off.
knots:  moveq   #2,d0
        cmp.w   #256,d7
        bhs.s   .shift
        moveq   #1,d0
        cmp.w   #160,d7
        bhs.s   .shift
        moveq   #0,d0
.shift: move.w  d0,curve_shift
        moveq   #1,d1
        lsl.w   d0,d1
        subq.w  #1,d1
        move.w  d1,curve_each
        move.w  d7,d1
        lsr.w   d0,d1
        move.w  d1,curve_parts
        move.w  d1,d4
        ext.l   d4
        move.l  scene_at,a1
        lea     (a1,d6.w),a1
        lea     drift,a2
        lea     (a2,d6.w),a2
        lea     matrix,a3
        lea     sizes6,a4
        moveq   #3-1,d5
.part:  move.w  (a3),d0                         ; how far this part of the curve goes in x and in y: × 128
        muls.w  SC_SIZES(a1),d0
        asr.l   #8,d0
        move.w  d0,(a4)
        move.w  6(a3),d0
        addq.l  #2,a3
        muls.w  SC_SIZES(a1),d0
        asr.l   #8,d0
        move.w  d0,6(a4)
        move.w  SC_STEPS(a1),d0                 ; and its step from knot to knot
        ext.l   d0
        swap    d0
        divs.l  d4,d0
        move.w  d0,12(a4)
        move.w  (a2)+,18(a4)
        addq.l  #2,a1
        addq.l  #2,a4
        dbf     d5,.part
        lea     sizes6,a1
        move.w  12(a1),a2
        move.w  14(a1),a3
        move.w  16(a1),a4
        movem.w 18(a1),d0-d2
        lea     sine,a0
        lea     knot,a5
        move.w  curve_parts,d7                  ; (one more than the parts)
.knot:  move.w  (a0,d0.w*2),d3
        move.w  d3,d4
        muls.w  0(a1),d3
        muls.w  6(a1),d4
        move.w  (a0,d1.w*2),d5
        move.w  d5,d6
        muls.w  2(a1),d5
        muls.w  8(a1),d6
        add.l   d5,d3
        add.l   d6,d4
        move.w  (a0,d2.w*2),d5
        move.w  d5,d6
        muls.w  4(a1),d5
        muls.w  10(a1),d6
        add.l   d5,d3
        add.l   d6,d4
        asr.l   #6,d3
        asr.l   #6,d4
        move.l  d3,(a5)+
        move.l  d4,(a5)+
        add.w   a2,d0
        add.w   a3,d1
        add.w   a4,d2
        dbf     d7,.knot
        rts

; --- The planet ------------------------------------------------------------------------------------------------------

; The three tables: where each half pixel along an axis is on the screen, as an address from the middle; x's have the
; middle's own address too. Then the dots
planet: lea     rows_p,a4
        lea     matrix,a1
        move.l  screen+8,a5
        add.l   #MIDDLE,a5
        lea     along_x+((256-BALL)*2*4),a3
        move.w  #BALL*4,d7
        bsr     .axis
        sub.l   a5,a5
        lea     along_y+((256-RING_OUT)*2*4),a3
        move.w  #RING_OUT*4,d7
        bsr     .axis
        lea     along_z+((256-RING_OUT)*2*4),a3
        move.w  #RING_OUT*4,d7
        bsr     .axis
        move.l  groups,d0                       ; an RTS after the last four that there is time for
        mulu.l  #GROUP_SIZE,d0
        lea     planet_code,a0
        add.l   d0,a0
        move.w  (a0),-(sp)
        move.l  a0,-(sp)
        move.w  #$4E75,(a0)
        lea     along_x+(256*2*4),a2
        lea     along_y+(256*2*4),a3
        lea     along_z+(256*2*4),a4
        jsr     planet_code
        move.l  (sp)+,a0
        move.w  (sp)+,(a0)
        rts

.axis:  move.w  (a1),d5                         ; half a pixel along the axis, 16.16
        ext.l   d5
        move.w  6(a1),d6
        ext.l   d6
        addq.l  #2,a1
        move.w  d7,d2                           ; the first: as many back as half the table
        lsr.w   #1,d2
        neg.w   d2
        ext.l   d2
        move.l  d5,d0
        muls.l  d2,d0
        move.l  d6,d1
        muls.l  d2,d1
.level: move.l  d1,d2
        swap    d2
        move.l  (a4,d2.w*4),a6
        move.l  d0,d3
        swap    d3
        add.w   d3,a6
        add.l   a5,a6
        move.l  a6,(a3)+
        add.l   d5,d0
        add.l   d6,d1
        dbf     d7,.level
        rts

; --- What is made at the start ---------------------------------------------------------------------------------------

; A whole turn of 65536 sines, 1.15, the first quarter by the FPU
make_sines:
        lea     sine,a0                         ; (the middle of the table: an angle is −32768 – 32767)
        lea     (a0),a1
        fmove.s #0.0,fp0
        fmove.d #0.0000958737992428525768,fp2   ; 2π / 65536
        move.w  #16384,d7
.quarter:
        fmove.x fp0,fp1
        fsin.x  fp1,fp1
        fmul.s  #32767.0,fp1
        fmove.w fp1,d0
        move.w  d0,(a1)+                        ; up …
        fadd.x  fp2,fp0
        dbf     d7,.quarter
        moveq   #0,d1                           ; … down again, and the other half below
        move.l  #16384,d2
.mirror:
        move.w  (a0,d1.l*2),d0
        move.l  #32768,d3
        sub.l   d1,d3
        cmp.l   #32768,d3                       ; (half a turn is −32768's place, which is 0)
        beq.s   .zero
        move.w  d0,(a0,d3.l*2)
.zero:  neg.w   d0
        move.l  d1,d3
        neg.l   d3
        move.w  d0,(a0,d3.l*2)
        move.l  d1,d3
        sub.l   #32768,d3
        move.w  d0,(a0,d3.l*2)
        addq.l  #1,d1
        cmp.l   d2,d1
        bls.s   .mirror
        rts

; For each line from the middle: its bytes from there; and the instruction that draws a dot there, with its displacement
make_rows:
        move.l  #-240,d0
        lea     rows_p_first,a0
        lea     rows_glow_first,a1
        lea     rows_plain_first,a2
.row:   move.l  d0,d1
        muls.l  #SW,d1
        move.l  d1,(a0)+
        moveq   #1,d2                           ; A1, or A0 100 lines up, or A2 100 down
        cmp.w   #-50,d0
        bge.s   .notup
        moveq   #0,d2
        add.l   #BAND,d1
.notup: cmp.w   #50,d0
        ble.s   .notdown
        moveq   #2,d2
        sub.l   #BAND,d1
.notdown:
        move.w  #$5228,d3                       ; addq.b #1,d16(An)
        add.w   d2,d3
        move.w  d3,(a1)+
        move.w  d1,(a1)+
        move.w  #$1140,d3                       ; move.b d0,d16(An)
        ror.w   #7,d2
        add.w   d2,d3
        move.w  d3,(a2)+
        move.w  d1,(a2)+
        addq.l  #1,d0
        cmp.w   #240,d0
        ble.s   .row
        lea     shades,a0                       ; the rows' brightness in scene 3: waves of it
        lea     sine,a1
        move.w  #MOST_U+3,d7
        moveq   #0,d0
.shade: move.w  (a1,d0.w*2),d1
        muls.w  #7,d1
        swap    d1
        addq.w  #5,d1
        move.b  d1,(a0)+
        add.w   #65536/60,d0
        dbf     d7,.shade
        rts

; The planet's dots as instructions, in any order: so any number of them, from the first on, is a whole planet
make_planet:
        lea     planet_code,a6
        lea     sine,a5
        move.l  #GROUPS,d7
.group: moveq   #-1,d6                          ; four of the ball, or four of the ring (no circle of their own)?
        bsr     random
        cmp.w   #26000,d0
        bhs.s   .ring
        move.w  #(BALL*4)-1,d1                  ; the ball: any x but its two ends, and the circle it has there
        bsr     below
        sub.w   #(BALL*2)-1,d0
        move.w  d0,d5
        muls.w  d0,d0
        move.l  #BALL*2*BALL*2,d1
        sub.l   d0,d1
        fmove.l d1,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d6
        bra.s   .across
.ring:  moveq   #0,d5                           ; the ring: flat
.across:
        move.w  #$202A,(a6)+                    ; move.l d16(a2),d0
        move.w  d5,d0
        lsl.w   #2,d0
        move.w  d0,(a6)+
        moveq   #4-1,d4
.dot:   move.w  d6,d3
        bpl.s   .round
.again: move.w  #RING_OUT*2,d1                  ; how far out in the ring: the more dots the longer the way round
        bsr     below
        cmp.w   #RING_IN*2,d0
        blo.s   .again
        cmp.w   #179*2,d0                       ; and an opening in it
        blo.s   .in
        cmp.w   #185*2,d0
        blo.s   .again
.in:    move.w  d0,d3
        bsr     random
        and.l   #$FFFF,d0
        divu.w  #65535/(RING_OUT*2),d0
        cmp.w   d3,d0
        bhi.s   .again
.round: bsr     random
        move.w  (a5,d0.w*2),d1
        muls.w  d3,d1
        add.l   d1,d1
        swap    d1
        lsl.w   #2,d1
        move.w  #$206B,(a6)+                    ; movea.l d16(a3),a0
        move.w  d1,(a6)+
        add.w   #16384,d0
        move.w  (a5,d0.w*2),d1
        muls.w  d3,d1
        add.l   d1,d1
        swap    d1
        lsl.w   #2,d1
        move.w  #$D1EC,(a6)+                    ; adda.l d16(a4),a0
        move.w  d1,(a6)+
        move.l  #$52300800,(a6)+                ; addq.b #1,(a0,d0.l)
        dbf     d4,.dot
        subq.l  #1,d7
        bne     .group
        move.w  #$4E75,(a6)+
        rts

random: move.l  seed,d0                         ; → D0.W, any of 65536
        mulu.l  #1664525,d0
        add.l   #1013904223,d0
        move.l  d0,seed
        swap    d0
        rts

below:  bsr.s   random                          ; D1.W = how many → D0.W = 0 … that − 1
        mulu.w  d1,d0
        clr.w   d0
        swap    d0
        rts

; The line lists: a pair of lines after the other, twenty colours for each, and in between what the letters want
make_lists:
        lea     hues,a0                         ; first the colours: for each of 240 hues its twenty
        lea     sine,a1
        moveq   #0,d6                           ; (the hue)
.hue:   move.l  d6,d0
        mulu.w  #65536/HUES,d0
        moveq   #3-1,d5
        lea     rgb,a2
.part:  move.w  (a1,d0.w*2),d1
        muls.w  #122,d1
        add.l   d1,d1
        swap    d1
        add.w   #132,d1                         ; 10 – 254
        move.w  d1,(a2)+
        add.w   #-21845,d0                      ; a third of a turn
        dbf     d5,.part
        moveq   #1,d5                           ; (the level)
.level: move.w  d5,d2                           ; how much of the hue, of 256 …
        mulu.w  #26,d2
        add.w   #88,d2
        cmp.w   #256,d2
        bls.s   .most
        move.w  #256,d2
.most:  move.w  d5,d3                           ; … and of white
        subq.w  #6,d3
        bpl.s   .white
        moveq   #0,d3
.white: mulu.w  #16,d3
        moveq   #0,d4
        lea     rgb,a2
        moveq   #3-1,d7
.mix:   move.w  (a2)+,d0
        mulu.w  d2,d0
        lsr.l   #8,d0
        move.w  #255,d1
        sub.w   d0,d1
        mulu.w  d3,d1
        lsr.l   #8,d1
        add.w   d1,d0
        lsl.l   #8,d4
        move.b  d0,d4
        dbf     d7,.mix
        or.l    #$FF000000,d4
        move.l  d4,(a0)+
        addq.w  #1,d5
        cmp.w   #LEVELS,d5
        bls.s   .level
        addq.w  #1,d6
        cmp.w   #HUES,d6
        blo     .hue

        lea     lists,a6                        ; then the lists
        moveq   #0,d6                           ; (the phase)
.list:  move.l  a6,a0
        moveq   #0,d5                           ; (the line)
.line:  btst    #0,d5
        bne.s   .odd
        move.w  d5,d0                           ; which hue: that of the pair, less how far they have wandered
        lsr.w   #1,d0
        sub.w   d6,d0
        sub.w   d6,d0
        bpl.s   .in
        add.w   #HUES,d0
.in:    mulu.w  #LEVELS*4,d0
        lea     hues,a1
        add.l   d0,a1
        move.w  #VID_PALETTE+4,d1
        moveq   #LEVELS-1,d7
.colour:
        move.w  d5,(a0)+
        move.w  d1,(a0)+
        move.l  (a1)+,(a0)+
        addq.w  #4,d1
        dbf     d7,.colour
.odd:   bsr     .letters
        addq.w  #1,d5
        cmp.w   #SH,d5
        blo.s   .line
        move.w  #COP_END,(a0)+
        add.l   #LIST_SIZE,a6
        addq.w  #1,d6
        cmp.w   #PHASES,d6
        blo.s   .list
        lea     VID+VID_PALETTE,a0              ; the colours that stay: black, then white for the brightest
        move.l  #$FF000010,(a0)+
        move.w  #LETTERS-2,d0
.stay:  move.l  #$FFFFFFFF,(a0)+
        dbf     d0,.stay
        lea     bevel(pc),a1
        moveq   #6-1,d0
.bevel: move.l  (a1)+,(a0)+
        dbf     d0,.bevel
        rts

.letters:                                       ; the tile layers on and off, and the letters' colours down the lines
        cmp.w   #TOP_Y,d5
        beq.s   .top_on
        cmp.w   #TOP_Y+16,d5
        beq.s   .top_off
        cmp.w   #TEXT_Y,d5
        beq.s   .text_on
        cmp.w   #TEXT_Y+32,d5
        beq.s   .text_off
        bra.s   .shades
.top_on:
        move.l  #COP_WORD|(COUNTER+TL_CTRL),d1
        move.l  #TL_ON|TL_16,d2
        bsr.s   .put
        bra.s   .shades
.top_off:
        move.l  #COP_WORD|(COUNTER+TL_CTRL),d1
        moveq   #0,d2
        bra.s   .put
.text_on:
        move.l  #COP_WORD|(BIG+TL_CTRL),d1
        move.l  #TL_ON|TL_16,d2
        bsr.s   .put
        bra.s   .shades
.text_off:
        move.l  #COP_WORD|(BIG+TL_CTRL),d1
        moveq   #0,d2
.put:   move.w  d5,(a0)+
        move.w  d1,(a0)+
        move.l  d2,(a0)+
        rts
.shades:
        move.w  d5,d0
        sub.w   #TOP_Y,d0
        cmp.w   #16,d0
        bhs.s   .big
        move.l  #VID_PALETTE+(SMALL*4),d1
        lsl.w   #2,d0
        lea     small_shades(pc),a1
        move.l  (a1,d0.w),d2
        bra.s   .put
.big:   move.w  d5,d0
        sub.w   #TEXT_Y,d0
        cmp.w   #32,d0
        bhs.s   .none
        lsl.w   #2,d0                           ; the scroller's core: eight hues a line, wandering the other way
        add.w   d6,d0
        add.w   d6,d0
        ext.l   d0
        divu.w  #HUES,d0
        swap    d0
        mulu.w  #LEVELS*4,d0
        lea     hues,a1
        add.l   d0,a1
        move.l  9*4(a1),d2
        move.l  #VID_PALETTE+(CORE*4),d1
        bra.s   .put
.none:  rts

bevel:  dc.l    $FFC8D8F8,$FF8898D0,$FF5868A8,$FF384880,$FF202C58,$FF101834
small_shades:
        dc.l    $FFFFFFFF,$FFFFFFFF,$FFF0F8FF,$FFE0F0FF,$FFD0E8FF,$FFC0E0FF,$FFB0D8FF,$FFA0D0FF
        dc.l    $FF98C4FF,$FF90B8FF,$FF90ACFF,$FF98A0FF,$FFA098FF,$FFB090FF,$FFC090FF,$FFD090FF

; The letters: the big ones are tiles already, the counter's are the ROM's, twice as large
make_text:
        move.l  ROM_BASE+$10,a0
        lea     small_tiles,a1
        move.w  #128-1,d7
.char:  moveq   #8-1,d6
.row:   move.b  (a0)+,d0
        moveq   #2-1,d5
.twice: move.b  d0,d1
        moveq   #8-1,d4
.pixel: moveq   #0,d2
        add.b   d1,d1
        bcc.s   .off
        move.b  #SMALL,d2
.off:   move.b  d2,(a1)+
        move.b  d2,(a1)+
        dbf     d4,.pixel
        dbf     d5,.twice
        dbf     d6,.row
        dbf     d7,.char
        lea     VID,a5
        lea     COUNTER(a5),a0
        clr.w   TL_CTRL(a0)
        move.w  #40,TL_MAPW(a0)
        move.w  #1,TL_MAPH(a0)
        move.l  #small_map,TL_MAP(a0)
        move.l  #small_tiles,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        move.l  #-TOP_Y,TL_SCROLLY(a0)
        lea     BIG(a5),a0
        clr.w   TL_CTRL(a0)
        move.w  #64,TL_MAPW(a0)                 ; 32 letters, of which 20 are seen
        move.w  #2,TL_MAPH(a0)
        move.l  #big_map,TL_MAP(a0)
        move.l  #font,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        move.l  #-TEXT_Y,TL_SCROLLY(a0)
        move.l  #message,text_at
        rts

; --- The words -------------------------------------------------------------------------------------------------------

; The scroller: three pixels a frame, a new letter to the right of the picture every 32
scroller:
        move.l  scrolled,d0
        move.l  d0,d1
        addq.l  #3,d0
        move.l  d0,scrolled
        move.l  d0,d2
        and.l   #1023,d2
        move.l  d2,VID+BIG+TL_SCROLLX
        lsr.l   #5,d0
        lsr.l   #5,d1
        cmp.l   d0,d1
        beq.s   .done
        move.l  text_at,a0
        moveq   #0,d1
        move.b  (a0)+,d1
        bne.s   .letter
        lea     message(pc),a0
        move.b  (a0)+,d1
.letter:
        move.l  a0,text_at
        sub.w   #32,d1
        lsl.w   #2,d1                           ; its four tiles
        add.w   #21,d0
        and.w   #31,d0
        lsl.w   #2,d0
        lea     big_map,a0
        lea     (a0,d0.w),a0
        move.w  d1,(a0)
        addq.w  #1,d1
        move.w  d1,2(a0)
        addq.w  #1,d1
        move.w  d1,128(a0)
        addq.w  #1,d1
        move.w  d1,130(a0)
.done:  rts

; The counter: how many dots, and how many times the ST's number that is
count:  moveq   #0,d0
        move.w  nu,d0
        mulu.w  nv,d0
        cmp.w   #PLANET,kind
        bne.s   .dots
        move.l  groups,d0
        lsl.l   #2,d0
.dots:  cmp.l   dots,d0
        beq.s   .done
        move.l  d0,dots
        lea     small_map,a0                    ; "172,224 DOTS"
        moveq   #40-1,d1
.clear: move.w  #32,(a0)+
        dbf     d1,.clear
        lea     small_map+(8*2),a0
        bsr     number
        lea     small_map+(9*2),a0
        lea     word_dots(pc),a1
        bsr     word
        move.l  dots,d0                         ; "20 X 8,500"
        add.l   #4250,d0
        divu.l  #8500,d0
        lea     small_map+(30*2),a0
        bsr     number
        lea     small_map+(31*2),a0
        lea     word_times(pc),a1
        bsr     word
.done:  rts

number: moveq   #0,d2                           ; D0's digits, to the left from A0, with commas
.digit: divul.l #10,d1:d0
        cmp.w   #3,d2
        bne.s   .nocomma
        move.w  #',',-(a0)
        moveq   #0,d2
.nocomma:
        addq.w  #1,d2
        add.w   #'0',d1
        move.w  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        rts

word:   moveq   #0,d1
        move.b  (a1)+,d1
        beq.s   .end
        move.w  d1,(a0)+
        bra.s   word
.end:   rts

word_dots:
        dc.b    "DOTS",0
word_times:
        dc.b    "X 8,500",0
message:
        dc.b    "                    @ NOVA 68 @   HOW MANY DOTS CAN MOVE AT ONCE?      ON THE ATARI ST THE NUMBER TO BEAT IS 8500 "
        dc.b    "...      HERE THE COUNTER GOES ON UNTIL THE FRAME IS FULL.      640 BY 480, SIXTY TIMES A SECOND, EVERY DOT DRAWN "
        dc.b    "BY THE CPU, EVERY DOT AT A NEW PLACE EVERY FRAME!      THE THIRD ONE HAS MORE THAN 300000 ...      THE PLANET'S "
        dc.b    "DOTS HAVE EACH THEIR OWN PLACE IN SPACE.      TO BE FAIR: A 68040 AT 100 MHZ HAS IT EASIER THAN A 68000 AT 8, SO "
        dc.b    "HATS OFF TO EVERYONE WHO DOES THIS ON AN ST  #      THE TUNE IS PLAYED BY A YM2149, THE COLOURS BY THE LINE LIST.  "
        dc.b    "    GREETINGS TO THE WHOLE ATARI SCENE!  %  %  %      SPACE: THE NEXT SHAPE ...      ",0
        even

; --- The tune --------------------------------------------------------------------------------------------------------

start_music:
        lea     AUD+AUD_YM,a0
        clr.l   8*4(a0)
        clr.l   9*4(a0)
        clr.l   10*4(a0)
        move.l  #2000000,AUD_YM_CLOCK-AUD_YM(a0)
        move.l  #-30<<16,AUD_YM_PAN-AUD_YM(a0)
        move.l  #30<<16,AUD_YM_PAN-AUD_YM+4(a0)
        move.l  #YMFX_SID,AUD_YM_FX-AUD_YM(a0)
        move.l  #tune,tune_at
        lea     music(pc),a0
        rom     ROM_SETVBLHOOK
        rts

; A frame of the tune, from the vertical blank: a bit for each register that changes, and their values
music:  movem.l d0-d1/a0-a2,-(sp)
        move.l  tune_at,a0
        cmp.l   #tune_end,a0
        blo.s   .on
        lea     tune,a0
.on:    move.w  (a0)+,d0
        move.l  a0,a2
        lea     AUD+AUD_YM,a1
        moveq   #0,d1
        bclr    #14,d0
        sne     tune_rate
        bclr    #15,d0
        sne     tune_drum
.each:  lsr.w   #1,d0
        bcc.s   .same
        move.b  (a0)+,d1
        move.l  d1,(a1)
.same:  addq.l  #4,a1
        tst.w   d0
        bne.s   .each
        move.l  a0,d1                           ; (the next is at an even address)
        addq.l  #1,d1
        and.w   #-2,d1
        move.l  d1,a0
        lea     AUD+AUD_YM_FX,a1
        tst.b   tune_rate
        beq.s   .norate
        move.l  (a0)+,AUD_YM_FX_RATE-AUD_YM_FX(a1)
.norate:
        tst.b   tune_drum
        beq.s   .nodrum
        lea     $20(a1),a1                      ; the drums are on C, over the bass
        cmp.w   #1,(a0)+
        bne.s   .snare
        move.l  #drums,AUD_YM_FX_ADDR-AUD_YM_FX(a1)
        move.l  #1100,AUD_YM_FX_LEN-AUD_YM_FX(a1)
        bra.s   .hit
.snare: move.l  #drums+1100,AUD_YM_FX_ADDR-AUD_YM_FX(a1)
        move.l  #1000,AUD_YM_FX_LEN-AUD_YM_FX(a1)
.hit:   move.l  #8000<<16,AUD_YM_FX_RATE-AUD_YM_FX(a1)
        move.l  #YMFX_DRUM,(a1)
.nodrum:
        move.l  a0,tune_at
        movem.l (sp)+,d0-d1/a0-a2
        rts

        data

SCENES          equ     4
scenes: dc.w    GLOW,  1,1,2, 1,2,3,   98,98,54,  61,61,47,   61,-43,29, 37,-71,53,   97,131,59
        dc.w    GLOW,  1,2,1, 1,1,5,   70,60,70,  72,72,24,   -53,37,71, 83,29,-47,   -71,113,89
        dc.w    PLAIN, 1,2,3, 1,3,2,   87,61,61,  70,48,53,   47,59,-31, -67,41,73,   83,-101,67
        dc.w    PLANET,0,0,0, 0,0,0,   0,0,0,     0,0,0,      0,0,0,     0,0,0,       109,71,37

seed:   dc.l    680040
font:   incbin  "font.bin"
        even
tune:   incbin  "music.bin"
tune_end:
        even
drums:  incbin  "drums.bin"
        even

        bss

screen: ds.l    BUFFERS
scene_at: ds.l  1
last_vbl: ds.l  1
last_idle: ds.l 1
idle:   ds.l    1
missed: ds.l    1
late:   ds.l    1
groups: ds.l    1
dots:   ds.l    1
scrolled: ds.l  1
text_at: ds.l   1
tune_at: ds.l   1
tune_rate: ds.b 1
tune_drum: ds.b 1
held:   ds.w    1
kind:   ds.w    1
scene:  ds.w    1
scene_time: ds.w 1
full:   ds.w    1
nu:     ds.w    1
nv:     ds.w    1
dot_cycles: ds.w 1
phase:  ds.w    1
angles: ds.w    3                               ; (and the drift after them: begin_scene)
drift:  ds.w    6
sines3: ds.w    6
matrix: ds.w    6
sizes6: ds.w    12
curve_shift: ds.w 1
curve_each: ds.w 1
curve_parts: ds.w 1
rgb:    ds.w    3
        even
small_map: ds.w 40
big_map: ds.w   64*2
        even
shades: ds.b    MOST_U+8
        even
points: ds.l    MOST_U+8
knot:   ds.l    (MOST_U+8)*2
rows_p_first: ds.l 240
rows_p: ds.l    241
rows_glow_first: ds.l 240
rows_glow: ds.l 241
rows_plain_first: ds.l 240
rows_plain: ds.l 241
along_x: ds.l   1026
along_y: ds.l   1026
along_z: ds.l   1026
code:   ds.l    MOST_U+32
sine_first: ds.w 32768
sine:   ds.w    32770
hues:   ds.l    HUES*LEVELS
small_tiles: ds.b 128*256
planet_code: ds.b (GROUPS*GROUP_SIZE)+8
        even
lists:  ds.b    PHASES*LIST_SIZE
        even
        ds.b    GUARD
screens: ds.b   BUFFERS*SW*SH
        ds.b    GUARD
