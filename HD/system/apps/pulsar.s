; Pulsar: a pulsing star bounced off a paddle into walls of crystal, each one hit breaking; a game,
; an app (see the manual's Apps).
;
; The pointer moves the paddle (or Left and Right, held), Space, Up or a click sends the pulsar off.
; Each crystal broken charges the pulse (the line over the field); full, Space or a click sends a
; pulse out from the pulsar that breaks the crystals around it. White crystals take two hits (the
; first cracks them), steel ones none (a level is cleared without them). The further from the
; paddle's middle the pulsar meets it, the wider it goes off. Eight levels, then again, faster;
; three pulsars, another every 5000 points. P pauses (as does another window in front), N or
; Return after the end starts again. The best score is kept with the window.
;
; Build:  rmac -p -m68040 -i../../../sdk -o pulsar.app pulsar.s

        include "nova68.i"

COLS            equ     13                      ; the crystals: a grid …
ROWS            equ     9
BW              equ     28                      ; … each this wide …
BH              equ     10                      ; … and high (a pixel between them)
FIELD_X         equ     10
FIELD_Y         equ     24
FIELD_W         equ     (COLS*BW)               ; 364
FIELD_H         equ     244
BRICKS_Y        equ     (FIELD_Y+20)
W               equ     (FIELD_X+FIELD_W+10)
H               equ     (FIELD_Y+FIELD_H+8)
PADDLE_W           equ     52                      ; the paddle
PADDLE_H           equ     7
PADDLE_Y        equ     (FIELD_Y+FIELD_H-16)
PADDLE_STEP        equ     6                       ; (a frame, Left or Right held)
BALL            equ     6                       ; the pulsar, square
LIVES           equ     3
LIFE_EVERY      equ     5000                    ; points for another
CHARGE          equ     12                      ; crystals that charge the pulse
PULSE_STEP      equ     5                       ; the pulse: its radius grows so much a frame …
PULSE_MAX       equ     72                      ; … to this
LEVELS          equ     8                       ; (a power of two)
SPEED0          equ     640                     ; the pulsar's speed, pixels a frame (8.8): at first …
SPEED_LEVEL     equ     32                      ; … more each level …
SPEED_MAX       equ     1280                    ; … at most
SPARK           equ     10                      ; frames a broken crystal flares

B_HARD          equ     7                       ; the crystals: 1–6 colours, white (two hits) …
B_CRACKED       equ     8                       ; … cracked …
B_STEEL         equ     9                       ; … and steel

S_SERVE         equ     0                       ; on the paddle, waiting
S_PLAY          equ     1
S_PAUSED        equ     2
S_CLEARED       equ     3                       ; a level cleared: the next soon
S_LOST          equ     4                       ; the pulsar lost: another soon
S_OVER          equ     5

; The colour cube's numbers (76 + r·30 + g·5 + b, worked out: rmac reads + and * left to right)
C_WHITE         equ     255                     ; (white in every look)
C_SPACE         equ     77
C_FIELD         equ     76
C_FRAME         equ     119
C_STARDIM       equ     149
C_DIMTEXT       equ     155
C_CYAN          equ     195
C_HALO          equ     155
C_HALO2         equ     119
C_PAD           equ     125
C_PADLIGHT      equ     195
C_PADDARK       equ     84
C_BAND          equ     83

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
        dc.l    keep
        dc.l    APPF_FILLS|APPK_GAMES

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

open:   move.w  #1,full
        tst.l   d1
        bne.s   .kept
        clr.l   keep                            ; (no file)
        clr.l   keep+K_BEST
.kept:  move.l  SYS+SYS_FRAME_COUNT,seed
        clr.l   HOST+HOST_ARG0                  ; (the time only)
        move.l  #HOST_TIME,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        eor.l   d0,seed
        or.l    #1,seed
        bsr     new_game
        bra     none

; ── The game ────────────────────────────────────────────────────────────────

new_game:
        clr.l   score
        move.l  #LIFE_EVERY,next_life
        move.w  #LIVES,lives
        clr.w   level
        clr.w   charge
        clr.w   new_best
        bra     start_level

; The level's crystals laid out, the pulsar's speed for it, the pulsar on the paddle
start_level:
        movem.l d0-d2/a0-a2,-(sp)
        move.w  level,d0
        and.w   #LEVELS-1,d0
        mulu.w  #COLS*ROWS,d0
        lea     layouts,a0
        add.l   d0,a0
        lea     bricks,a1
        lea     sparks,a2
        clr.w   left
        move.w  #(COLS*ROWS)-1,d1
.cell:  clr.b   (a2)+
        move.b  (a0)+,d0
        moveq   #0,d2
        cmp.b   #'.',d0
        beq.s   .put
        moveq   #B_STEEL,d2
        cmp.b   #'S',d0
        beq.s   .put
        moveq   #B_HARD,d2
        cmp.b   #'H',d0
        beq.s   .count
        move.b  d0,d2                           ; 1–6: a colour
        sub.b   #'0',d2
.count: addq.w  #1,left
.put:   move.b  d2,(a1)+
        dbf     d1,.cell
        move.w  level,d0                        ; faster each level
        mulu.w  #SPEED_LEVEL,d0
        add.l   #SPEED0,d0
        cmp.l   #SPEED_MAX,d0
        bls.s   .speed
        move.l  #SPEED_MAX,d0
.speed: move.w  d0,speed
        clr.w   hits
        move.w  #1,full
        movem.l (sp)+,d0-d2/a0-a2
        ; (on into serve)

; The pulsar on the paddle, the paddle in the middle, waiting to be sent off
serve:  move.w  #S_SERVE,state
        clr.w   pulse_r
        move.w  #FIELD_X+((FIELD_W-PADDLE_W)/2),paddle
        ; (on into on_paddle)

; The pulsar on the paddle's middle
on_paddle:
        move.l  d0,-(sp)
        moveq   #0,d0
        move.w  paddle,d0
        add.w   #(PADDLE_W-BALL)/2,d0
        swap    d0
        move.l  d0,bx
        move.l  #(PADDLE_Y-BALL)<<16,by
        move.l  (sp)+,d0
        rts

; Sent off the paddle, a little to one side or the other
launch: move.l  d0,-(sp)
        bsr     random
        and.w   #1,d0
        mulu.w  #3,d0
        addq.w  #6,d0                           ; (zone 6 or 9)
        bsr     set_dir
        move.w  #S_PLAY,state
        bsr     sound_launch
        move.l  (sp)+,d0
        rts

; → D0: a random number (xorshift)
random: move.l  seed,d0
        move.l  d1,-(sp)
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #8,d1
        lsr.l   #1,d1
        eor.l   d1,d0
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0
        move.l  d0,seed
        move.l  (sp)+,d1
        rts

; The pulsar goes way D0 (0–15, from far left to far right: dirs) at its speed
set_dir:
        movem.l d0-d1/a0,-(sp)
        lea     dirs,a0
        and.w   #15,d0
        lsl.w   #2,d0
        move.w  (a0,d0.w),d1                    ; (1.14 × 8.8: a 16.16 after six more)
        muls.w  speed,d1
        asr.l   #6,d1
        move.l  d1,vx
        move.w  2(a0,d0.w),d1
        muls.w  speed,d1
        asr.l   #6,d1
        move.l  d1,vy
        movem.l (sp)+,d0-d1/a0
        rts

; A frame of the pulsar's flight, in four steps (none of them more than two pixels): across, then
; down or up, each step off what it meets
fly:    movem.l d0/d7,-(sp)
        moveq   #3,d7
.step:  move.l  vx,d0
        asr.l   #2,d0
        add.l   d0,bx
        bsr     across
        cmp.w   #S_PLAY,state                   ; (the level cleared)
        bne.s   .done
        move.l  vy,d0
        asr.l   #2,d0
        add.l   d0,by
        bsr     upright
        cmp.w   #S_PLAY,state                   ; (lost, or the level cleared)
        bne.s   .done
        dbf     d7,.step
.done:  movem.l (sp)+,d0/d7
        rts

; The pulsar moved D0 across (16.16): off a wall, or a crystal hit (the step taken back, turned)
across: movem.l d0-d3,-(sp)
        move.l  bx,d1
        swap    d1
        ext.l   d1
        cmp.w   #FIELD_X,d1
        bge.s   .notleft
        move.l  #FIELD_X<<16,bx
        move.l  vx,d1
        bpl.s   .wall
        neg.l   d1
        bra.s   .wall
.notleft:
        cmp.w   #FIELD_X+FIELD_W-BALL,d1
        ble.s   .crystals
        move.l  #(FIELD_X+FIELD_W-BALL)<<16,bx
        move.l  vx,d1
        bmi.s   .wall
        neg.l   d1
.wall:  move.l  d1,vx
        bsr     sound_wall
        bra.s   .done
.crystals:
        tst.l   d0                              ; its edge that leads
        bmi.s   .lead
        addq.w  #BALL-1,d1
.lead:  move.l  by,d2
        swap    d2
        ext.l   d2
        bsr     brick_at                        ; at its top, or its bottom
        bpl.s   .hit
        addq.w  #BALL-1,d2
        bsr     brick_at
        bmi.s   .done
.hit:   sub.l   d0,bx
        neg.l   vx
        bsr     hit_brick
.done:  movem.l (sp)+,d0-d3
        rts

; The pulsar moved D0 down or up (16.16): off the top, the paddle or a crystal, or lost below
upright:
        movem.l d0-d4,-(sp)
        move.l  by,d2
        swap    d2
        ext.l   d2
        cmp.w   #FIELD_Y,d2
        bge.s   .nottop
        move.l  #FIELD_Y<<16,by
        move.l  vy,d1
        bpl.s   .top
        neg.l   d1
.top:   move.l  d1,vy
        bsr     sound_wall
        bra     .done
.nottop:
        tst.l   d0
        bmi.s   .crystals
        move.w  d2,d3                           ; down: on the paddle? (its bottom past the
        addq.w  #BALL,d3                        ; paddle's top now, not before)
        cmp.w   #PADDLE_Y,d3
        ble.s   .notpad
        move.l  by,d4
        sub.l   d0,d4
        swap    d4
        addq.w  #BALL,d4
        cmp.w   #PADDLE_Y,d4
        bgt.s   .notpad
        move.l  bx,d1                           ; and over it
        swap    d1
        move.w  d1,d4
        addq.w  #BALL,d4
        cmp.w   paddle,d4
        ble.s   .notpad
        move.w  paddle,d4
        add.w   #PADDLE_W,d4
        cmp.w   d4,d1
        bge.s   .notpad
        move.l  #(PADDLE_Y-BALL)<<16,by
        bsr     bounce
        bra.s   .done
.notpad:
        cmp.w   #FIELD_Y+FIELD_H,d2             ; below the field: gone
        blt.s   .crystals
        bsr     lose
        bra.s   .done
.crystals:
        move.l  bx,d1
        swap    d1
        ext.l   d1
        tst.l   d0                              ; its edge that leads
        bmi.s   .lead
        addq.w  #BALL-1,d2
.lead:  bsr     brick_at                        ; at its left, or its right
        bpl.s   .hit
        addq.w  #BALL-1,d1
        bsr     brick_at
        bmi.s   .done
.hit:   sub.l   d0,by
        neg.l   vy
        bsr     hit_brick
.done:  movem.l (sp)+,d0-d4
        rts

; Off the paddle, the pulsar at x D1: the further from its middle, the wider (one of 16 ways); a
; little faster every eighth time
bounce: movem.l d0-d1,-(sp)
        move.w  d1,d0
        sub.w   paddle,d0
        addq.w  #BALL-1,d0                      ; (0 to PADDLE_W+BALL−2)
        bpl.s   .in
        moveq   #0,d0
.in:    ext.l   d0
        lsl.l   #4,d0
        divu.w  #PADDLE_W+BALL-1,d0
        cmp.w   #15,d0
        bls.s   .zone
        moveq   #15,d0
.zone:  addq.w  #1,hits
        move.w  hits,d1
        and.w   #7,d1
        bne.s   .way
        move.w  speed,d1
        add.w   #16,d1
        cmp.w   #SPEED_MAX,d1
        bhi.s   .way
        move.w  d1,speed
.way:   bsr     set_dir
        bsr     sound_paddle
        movem.l (sp)+,d0-d1
        rts

; → D3: the crystal at D1, D2 in the window (its number, row × COLS + column), or −1 (N set)
brick_at:
        movem.l d1-d2/a0,-(sp)
        moveq   #-1,d3
        sub.w   #BRICKS_Y,d2
        bmi.s   .none
        ext.l   d2
        divu.w  #BH,d2
        cmp.w   #ROWS,d2
        bhs.s   .none
        sub.w   #FIELD_X,d1
        bmi.s   .none
        ext.l   d1
        divu.w  #BW,d1
        cmp.w   #COLS,d1
        bhs.s   .none
        mulu.w  #COLS,d2
        add.w   d1,d2
        lea     bricks,a0
        tst.b   (a0,d2.w)
        beq.s   .none
        moveq   #0,d3
        move.w  d2,d3
.none:  movem.l (sp)+,d1-d2/a0
        tst.l   d3
        rts

; Crystal D3 hit: steel rings, a white one cracks, the others break
hit_brick:
        movem.l d0/a0,-(sp)
        lea     bricks,a0
        move.b  (a0,d3.w),d0
        cmp.b   #B_STEEL,d0
        bne.s   .notsteel
        bsr     sound_steel
        bra.s   .done
.notsteel:
        cmp.b   #B_HARD,d0
        bne.s   .break
        move.b  #B_CRACKED,(a0,d3.w)
        lea     dirty,a0
        st      (a0,d3.w)
        bsr     sound_crack
        bra.s   .done
.break: bsr     break_brick
.done:  movem.l (sp)+,d0/a0
        rts

; Crystal D3 broken: its points, the pulse charged (not by those the pulse breaks); the last one
; clears the level
break_brick:
        movem.l d0-d1/a0,-(sp)
        lea     bricks,a0
        move.b  (a0,d3.w),d0
        clr.b   (a0,d3.w)
        lea     sparks,a0
        move.b  #SPARK,(a0,d3.w)
        lea     dirty,a0
        st      (a0,d3.w)
        moveq   #10,d1                          ; 10 points (a white one 30), times the level
        cmp.b   #B_HARD,d0
        blo.s   .points
        moveq   #30,d1
.points:
        move.w  level,d0
        addq.w  #1,d0
        mulu.w  d0,d1
        bsr     add_score
        tst.w   pulse_r
        bne.s   .charged
        cmp.w   #CHARGE,charge
        bhs.s   .charged
        addq.w  #1,charge
.charged:
        subq.w  #1,left
        bne.s   .sound
        move.w  #S_CLEARED,state                ; the last: the level cleared, a bonus
        move.w  #100,timer
        clr.w   pulse_r
        move.w  level,d1
        addq.w  #1,d1
        mulu.w  #100,d1
        bsr     add_score
        bsr     sound_cleared
        bra.s   .done
.sound: bsr     sound_brick
.done:  movem.l (sp)+,d0-d1/a0
        rts

; D1 points more: another pulsar every LIFE_EVERY
add_score:
        add.l   d1,score
        move.l  score,d1
        cmp.l   next_life,d1
        blo.s   .done
        add.l   #LIFE_EVERY,next_life
        cmp.w   #9,lives
        bhs.s   .done
        addq.w  #1,lives
        bsr     sound_life
.done:  rts

; The pulsar lost below the paddle: one fewer
lose:   subq.w  #1,lives
        move.w  #S_LOST,state
        move.w  #70,timer
        clr.w   pulse_r
        bra     sound_lost

; The end: the best kept
game_over:
        move.w  #S_OVER,state
        move.l  score,d0
        cmp.l   keep+K_BEST,d0
        bls.s   .sound
        move.l  d0,keep+K_BEST
        move.w  #1,new_best
.sound: bra     sound_over

; Space, Up or a click: the pulsar sent off, or (charged) a pulse sent out from it
action: move.w  state,d0
        cmp.w   #S_SERVE,d0
        beq     launch
        cmp.w   #S_PLAY,d0
        bne.s   .done
        cmp.w   #CHARGE,charge
        blo.s   .done
        tst.w   pulse_r
        bne.s   .done
        clr.w   charge
        move.l  bx,d0                           ; from the pulsar's middle
        swap    d0
        addq.w  #BALL/2,d0
        move.w  d0,pulse_x
        move.l  by,d0
        swap    d0
        addq.w  #BALL/2,d0
        move.w  d0,pulse_y
        move.w  #6,pulse_r
        bsr     sound_pulse
.done:  rts

; The pulse a frame further out: the crystals it reaches break (not steel)
pulse:  movem.l d0-d7/a0,-(sp)
        tst.w   pulse_r
        beq     .done
        add.w   #PULSE_STEP,pulse_r
        cmp.w   #PULSE_MAX,pulse_r
        bls.s   .out
        clr.w   pulse_r
        bra     .done
.out:   move.w  pulse_r,d7                      ; D7 = the radius squared
        mulu.w  d7,d7
        lea     bricks,a0
        moveq   #0,d3                           ; the crystal
.each:  move.b  (a0,d3.w),d0
        beq.s   .next
        cmp.b   #B_STEEL,d0
        beq.s   .next
        move.l  d3,d4                           ; its row and column
        divu.w  #COLS,d4
        move.l  d4,d5
        swap    d5                              ; (the column)
        mulu.w  #BH,d4
        add.w   #BRICKS_Y,d4                    ; its top …
        mulu.w  #BW,d5
        add.w   #FIELD_X,d5                     ; … and left
        move.w  pulse_x,d1                      ; the nearest point of it to the pulse's middle
        cmp.w   d5,d1
        bge.s   .x0
        move.w  d5,d1
.x0:    add.w   #BW-1,d5
        cmp.w   d5,d1
        ble.s   .x1
        move.w  d5,d1
.x1:    sub.w   pulse_x,d1
        move.w  pulse_y,d2
        cmp.w   d4,d2
        bge.s   .y0
        move.w  d4,d2
.y0:    add.w   #BH-1,d4
        cmp.w   d4,d2
        ble.s   .y1
        move.w  d4,d2
.y1:    sub.w   pulse_y,d2
        muls.w  d1,d1
        muls.w  d2,d2
        add.l   d2,d1
        cmp.l   d7,d1
        bhi.s   .next
        bsr     break_brick
        cmp.w   #S_PLAY,state                   ; (the last of them)
        bne.s   .done
.next:  addq.w  #1,d3
        cmp.w   #COLS*ROWS,d3
        blo.s   .each
.done:  movem.l (sp)+,d0-d7/a0
        rts

; ── Each frame ──────────────────────────────────────────────────────────────

; D1 = 1 with its window in front (another in front pauses it), D2, D3 = the pointer
tick:   addq.w  #1,phase
        lea     sparks,a0                       ; the broken crystals' flares fade
        lea     dirty,a1
        move.w  #(COLS*ROWS)-1,d0
.spark: tst.b   (a0,d0.w)
        beq.s   .nospark
        subq.b  #1,(a0,d0.w)
        st      (a1,d0.w)
.nospark:
        dbf     d0,.spark
        move.w  state,d0
        cmp.w   #S_PAUSED,d0
        beq     none
        cmp.w   #S_OVER,d0
        beq     none
        cmp.w   #S_CLEARED,d0
        beq.s   .cleared
        cmp.w   #S_LOST,d0
        beq.s   .lost
        tst.l   d1
        bne.s   .front
        move.w  d0,paused_from                  ; (another window in front: paused)
        move.w  #S_PAUSED,state
        bra     redraw
.front: bsr     move_paddle
        cmp.w   #S_SERVE,d0
        bne.s   .play
        bsr     on_paddle
        bra     redraw
.play:  bsr     fly
        bsr     pulse
        bra     redraw
.cleared:
        subq.w  #1,timer
        bne     redraw
        addq.w  #1,level
        bsr     start_level
        bra     redraw
.lost:  subq.w  #1,timer
        bne     redraw
        tst.w   lives
        bne.s   .again
        bsr     game_over
        bra     redraw
.again: bsr     serve
        bra     redraw

; The paddle: under the pointer when it moved over the window (D2, D3), else Left and Right held
move_paddle:
        movem.l d0-d1,-(sp)
        cmp.w   last_px,d2
        beq.s   .keys
        move.w  d2,last_px
        tst.l   d3
        bmi.s   .keys
        cmp.l   #H,d3
        bge.s   .keys
        tst.l   d2
        bmi.s   .keys
        cmp.l   #W,d2
        bge.s   .keys
        move.w  d2,d0
        sub.w   #PADDLE_W/2,d0
        bra.s   .clamp
.keys:  move.w  paddle,d0
        moveq   #KEY_LEFT,d1
        bsr     key_down
        beq.s   .noleft
        subq.w  #PADDLE_STEP,d0
.noleft:
        moveq   #KEY_RIGHT,d1
        bsr     key_down
        beq.s   .clamp
        addq.w  #PADDLE_STEP,d0
.clamp: cmp.w   #FIELD_X,d0
        bge.s   .low
        move.w  #FIELD_X,d0
.low:   cmp.w   #FIELD_X+FIELD_W-PADDLE_W,d0
        ble.s   .high
        move.w  #FIELD_X+FIELD_W-PADDLE_W,d0
.high:  move.w  d0,paddle
        movem.l (sp)+,d0-d1
        rts

; Z clear if key D1 is held now (the keyboard's own map)
key_down:
        movem.l d0-d1/a0,-(sp)
        lea     INP+INP_KEYS,a0
        move.w  d1,d0
        lsr.w   #3,d0
        and.w   #7,d1
        btst    d1,(a0,d0.w)
        movem.l (sp)+,d0-d1/a0
        rts

; Keys pressed: Space or Up sends the pulsar off (or a pulse), P pauses, N or Return again
key:    tst.l   d1
        beq.s   .key
        or.b    #$20,d1                         ; (letters as small ones)
        move.w  state,d0
        cmp.b   #'p',d1
        beq.s   .pause
        cmp.b   #'n',d1
        beq.s   .again
        cmp.b   #' ',d1
        bne     none
        bsr     action
        bra     redraw
.key:   move.w  state,d0
        cmp.w   #KEY_RETURN,d2
        bne.s   .notret
        cmp.w   #S_OVER,d0
        beq.s   .again
        cmp.w   #S_PAUSED,d0
        beq.s   .pause
        bra     none
.notret:
        cmp.w   #KEY_UP,d2
        bne     none
        bsr     action
        bra     redraw
.pause: cmp.w   #S_PAUSED,d0
        beq.s   .resume
        cmp.w   #S_PLAY,d0
        beq.s   .stop
        cmp.w   #S_SERVE,d0
        bne     none
.stop:  move.w  d0,paused_from
        move.w  #S_PAUSED,state
        bra     redraw
.resume:
        move.w  paused_from,state
        bra     redraw
.again: cmp.w   #S_OVER,d0
        bne     none
        bsr     new_game
        bra     redraw

; A click: on again if paused, else as Space
press:  cmp.w   #S_PAUSED,state
        bne.s   .act
        move.w  paused_from,state
        bra     redraw
.act:   bsr     action
        bra     redraw

; ── Drawn ───────────────────────────────────────────────────────────────────

; All of it drawn again when something new is shown (a level, another state); else only what
; changed, as the window keeps what was drawn on it: the field where the pulsar, the paddle and the
; pulse's ring were, the crystals marked (dirty), the bar if what it shows changed, then the paddle,
; the pulsar and the ring
draw:   tst.w   full
        bne.s   .all
        move.w  state,d0
        cmp.w   drawn_state,d0
        bne.s   .all
        bsr     draw_changes
        bra     none
.all:   bsr     draw_all
        bra     none

draw_all:
        lea     frame_rects,a1                  ; the field, framed, the window round it
.rect:  moveq   #0,d1
        move.w  (a1)+,d1
        bmi.s   .framed
        moveq   #0,d2
        move.w  (a1)+,d2
        moveq   #0,d3
        move.w  (a1)+,d3
        moveq   #0,d4
        move.w  (a1)+,d4
        moveq   #0,d5
        move.w  (a1)+,d5
        rom     ROM_GFXFILL
        bra.s   .rect
.framed:
        bsr     draw_stars
        bsr     draw_bar
        moveq   #0,d0                           ; each crystal
.cell:  bsr     draw_cell
        addq.w  #1,d0
        cmp.w   #COLS*ROWS,d0
        blo.s   .cell
        bsr     draw_paddle
        bsr     draw_ball
        bsr     draw_pulse
        bsr     draw_banner
        clr.w   full
        move.w  state,drawn_state
        bra     drawn

; What changed since it was drawn last
draw_changes:
        move.w  drawn_bx,d1                     ; the pulsar where it was: the field there
        bmi.s   .paddle
        move.w  drawn_by,d2
        subq.w  #1,d1
        subq.w  #1,d2
        moveq   #BALL+2,d3
        moveq   #BALL+2,d4
        bsr     clear_rect
.paddle:
        move.w  drawn_pad,d1                    ; the paddle where it was
        cmp.w   paddle,d1
        beq.s   .cells
        move.w  #PADDLE_Y,d2
        moveq   #PADDLE_W,d3
        moveq   #PADDLE_H,d4
        bsr     clear_rect
.cells: move.w  drawn_pulse,d7                  ; the pulse's ring where it was, a dot at a time
        beq.s   .stars
        lea     ring,a0
        moveq   #63,d6
.dot:   move.w  (a0)+,d1
        muls.w  d7,d1
        asr.l   #8,d1
        add.w   pulse_x,d1
        subq.w  #1,d1
        move.w  (a0)+,d2
        muls.w  d7,d2
        asr.l   #8,d2
        add.w   pulse_y,d2
        subq.w  #1,d2
        moveq   #3,d3
        moveq   #3,d4
        bsr     clear_rect
        dbf     d6,.dot
.stars: bsr     draw_stars
        lea     dirty,a2                        ; the crystals marked
        moveq   #0,d0
.cell:  tst.b   (a2,d0.w)
        beq.s   .next
        bsr     draw_cell
.next:  addq.w  #1,d0
        cmp.w   #COLS*ROWS,d0
        blo.s   .cell
        bsr     bar_sum                         ; the bar, if what it shows changed
        cmp.l   drawn_sum,d0
        beq.s   .bar
        bsr     draw_bar
.bar:   bsr     draw_paddle
        bsr     draw_ball
        bsr     draw_pulse
        ; (on into drawn)

; What was drawn, to be drawn over the next time: where the pulsar was (−1: not shown), the paddle,
; the pulse's ring, the bar's sum; no crystal marked
drawn:  move.w  pulse_r,drawn_pulse
        move.w  #-1,drawn_bx
        bsr     ball_shown
        beq.s   .noball
        move.l  bx,d0
        swap    d0
        move.w  d0,drawn_bx
        move.l  by,d0
        swap    d0
        move.w  d0,drawn_by
.noball:
        move.w  paddle,drawn_pad
        bsr     bar_sum
        move.l  d0,drawn_sum
        lea     dirty,a0
        move.w  #(COLS*ROWS)-1,d0
.clean: clr.b   (a0)+
        dbf     d0,.clean
        rts

; Z clear if the pulsar is shown (on the paddle, in flight, paused)
ball_shown:
        cmp.w   #S_LOST,state
        beq.s   .no
        cmp.w   #S_OVER,state
        beq.s   .no
        cmp.w   #S_CLEARED,state
.no:    rts

; → D0: a sum of what the bar shows (the score, the pulsars left, the charge and, full, its beat)
bar_sum:
        move.l  d1,-(sp)
        move.l  score,d0
        rol.l   #5,d0
        add.w   lives,d0
        rol.l   #5,d0
        add.w   charge,d0
        cmp.w   #CHARGE,charge
        blo.s   .sum
        moveq   #8,d1
        and.w   phase,d1
        rol.l   #5,d0
        add.w   d1,d0
.sum:   move.l  (sp)+,d1
        rts

; The field's black over D1, D2, D3 × D4 (words; cut to the field), the crystals under it marked
clear_rect:
        movem.l d0-d6/a0,-(sp)
        add.w   d1,d3                           ; its right and bottom (not in it)
        add.w   d2,d4
        cmp.w   #FIELD_X,d1
        bge.s   .left
        moveq   #FIELD_X,d1
.left:  cmp.w   #FIELD_Y,d2
        bge.s   .top
        moveq   #FIELD_Y,d2
.top:   cmp.w   #FIELD_X+FIELD_W,d3
        ble.s   .right
        move.w  #FIELD_X+FIELD_W,d3
.right: cmp.w   #FIELD_Y+FIELD_H,d4
        ble.s   .bottom
        move.w  #FIELD_Y+FIELD_H,d4
.bottom:
        cmp.w   d1,d3
        ble     .done
        cmp.w   d2,d4
        ble     .done
        movem.l d1-d4,-(sp)
        sub.w   d1,d3
        sub.w   d2,d4
        moveq   #C_FIELD,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d4
        sub.w   #BRICKS_Y,d2                    ; the rows it touched
        sub.w   #BRICKS_Y+1,d4
        bmi.s   .done                           ; (above the crystals)
        cmp.w   #ROWS*BH,d2
        bge.s   .done                           ; (below them)
        tst.w   d2
        bpl.s   .first
        moveq   #0,d2
.first: and.l   #$FFFF,d2
        divu.w  #BH,d2
        and.l   #$FFFF,d4
        divu.w  #BH,d4
        cmp.w   #ROWS-1,d4
        bls.s   .last
        moveq   #ROWS-1,d4
.last:  sub.w   #FIELD_X,d1                     ; and the columns
        and.l   #$FFFF,d1
        divu.w  #BW,d1
        sub.w   #FIELD_X+1,d3
        and.l   #$FFFF,d3
        divu.w  #BW,d3
        lea     dirty,a0
.row:   move.w  d2,d5
        mulu.w  #COLS,d5
        add.w   d1,d5
        move.w  d1,d6
.col:   st      (a0,d5.w)
        addq.w  #1,d5
        addq.w  #1,d6
        cmp.w   d3,d6
        bls.s   .col
        addq.w  #1,d2
        cmp.w   d4,d2
        bls.s   .row
.done:  movem.l (sp)+,d0-d6/a0
        rts

; A few stars in the field
draw_stars:
        movem.l d1-d5/a1,-(sp)
        lea     stars,a1
.star:  moveq   #0,d1
        move.w  (a1)+,d1
        bmi.s   .done
        moveq   #0,d2
        move.w  (a1)+,d2
        moveq   #1,d3
        moveq   #1,d4
        move.l  #C_STARDIM,d5
        rom     ROM_GFXFILL
        bra.s   .star
.done:  movem.l (sp)+,d1-d5/a1
        rts

; Over the field: the score, the best, the level, the pulsars left; the pulse's charge as a line
draw_bar:
        moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        moveq   #FIELD_Y-2,d4
        moveq   #C_SPACE,d5
        rom     ROM_GFXFILL
        moveq   #FIELD_X,d1
        lea     txt_score,a0
        move.l  score,d0
        bsr     stat
        move.l  #FIELD_X+124,d1
        lea     txt_best,a0
        move.l  keep+K_BEST,d0
        bsr     stat
        move.l  #FIELD_X+244,d1
        lea     txt_level,a0
        moveq   #0,d0
        move.w  level,d0
        addq.l  #1,d0
        bsr     stat
        move.w  lives,d7                        ; a small pulsar for each one left, from the right
        subq.w  #1,d7
        bmi.s   .charge
        move.l  #FIELD_X+FIELD_W-6,d1
.life:  moveq   #6,d2
        moveq   #5,d3
        moveq   #5,d4
        move.l  #C_CYAN,d5
        rom     ROM_GFXFILL
        sub.l   #9,d1
        dbf     d7,.life
.charge:
        moveq   #0,d3                           ; the charge: as far along as it is charged
        move.w  charge,d3
        beq.s   .done
        mulu.w  #FIELD_W,d3
        divu.w  #CHARGE,d3
        and.l   #$FFFF,d3
        moveq   #FIELD_X,d1
        moveq   #FIELD_Y-6,d2
        moveq   #3,d4
        move.l  #C_PAD,d5
        cmp.w   #CHARGE,charge                  ; (full: it beats)
        blo.s   .bar
        move.l  #C_CYAN,d5
        btst    #3,phase+1
        beq.s   .bar
        move.l  #C_WHITE,d5
.bar:   rom     ROM_GFXFILL
.done:  rts

; Its name A0 at x D1 (dim), the number D0 after it (white)
stat:   movem.l d0-d1,-(sp)
        moveq   #4,d2
        move.l  #C_DIMTEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT                     ; → D0, the x after it
        move.l  d0,d1
        addq.l  #6,d1
        move.l  (sp),d0
        lea     line_buf,a1
        bsr     put_num
        lea     line_buf,a0
        move.l  #C_WHITE,d3
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d1
        rts

; Crystal D0's place (row × COLS + column): the field's black, then the crystal, or where one broke
; its flare, smaller as it fades
draw_cell:
        movem.l d0-d7/a0-a1,-(sp)
        lea     bricks,a0                       ; (read before the ROM's calls, which use D0)
        moveq   #0,d4
        move.b  (a0,d0.w),d4
        move.l  d4,a1                           ; A1 its crystal …
        lea     sparks,a0
        move.b  (a0,d0.w),d4
        move.l  d4,a0                           ; … A0 its flare
        moveq   #0,d6
        move.w  d0,d6
        divu.w  #COLS,d6                        ; D6 its row …
        move.l  d6,d7
        swap    d7                              ; … D7 its column
        moveq   #0,d1
        move.w  d7,d1
        mulu.w  #BW,d1
        add.l   #FIELD_X,d1
        moveq   #0,d2
        move.w  d6,d2
        mulu.w  #BH,d2
        add.l   #BRICKS_Y,d2
        moveq   #BW,d3
        moveq   #BH,d4
        moveq   #C_FIELD,d5
        rom     ROM_GFXFILL
        move.l  a1,d4
        tst.w   d4
        beq.s   .spark
        bsr     brick
        bra.s   .done
.spark: move.l  a0,d4
        tst.w   d4
        beq.s   .done
        add.l   #BW/2,d1                        ; (its middle)
        add.l   #BH/2,d2
        move.l  d4,d3                           ; half its width: 4 to SPARK+3
        addq.l  #3,d3
        sub.l   d3,d1
        add.l   d3,d3
        move.l  #C_WHITE,d5
        cmp.w   #SPARK/2,d4
        bhi.s   .white
        move.l  #C_CYAN,d5
.white: lsr.l   #1,d4                           ; half its height: 1 to BH/2
        bne.s   .high
        moveq   #1,d4
.high:  sub.l   d4,d2
        add.l   d4,d4
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; Crystal D4 (B_…) at column D7, row D6: its colour, a light edge (its top, its left) and a dark
; one (its right, its bottom); a cracked one its crack, a steel one its rivets
brick:  movem.l d0-d7/a0,-(sp)
        move.w  d4,d0
        subq.w  #1,d0
        mulu.w  #3,d0
        lea     colours,a0
        add.w   d0,a0
        move.w  d7,d1
        mulu.w  #BW,d1
        add.l   #FIELD_X,d1
        move.w  d6,d2
        mulu.w  #BH,d2
        add.l   #BRICKS_Y,d2
        move.l  d4,d7
        moveq   #0,d5
        move.b  1(a0),d5                        ; the light edge
        moveq   #BW-2,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        moveq   #1,d3
        moveq   #BH-2,d4
        rom     ROM_GFXFILL
        move.b  2(a0),d5                        ; the dark one
        movem.l d1-d2,-(sp)
        add.l   #BW-2,d1
        moveq   #1,d3
        moveq   #BH-1,d4
        rom     ROM_GFXFILL
        move.l  (sp),d1
        add.l   #BH-2,d2
        moveq   #BW-1,d3
        moveq   #1,d4
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        addq.l  #1,d1                           ; itself
        addq.l  #1,d2
        moveq   #BW-3,d3
        moveq   #BH-3,d4
        move.b  (a0),d5
        rom     ROM_GFXFILL
        cmp.w   #B_CRACKED,d7
        bne.s   .steel
        moveq   #1,d3                           ; a crack across it
        moveq   #1,d4
        move.b  2(a0),d5
        lea     crack,a0
.crack: move.b  (a0)+,d6
        bmi.s   .done
        movem.l d1-d2,-(sp)
        ext.w   d6
        add.w   d6,d1
        move.b  (a0)+,d6
        ext.w   d6
        add.w   d6,d2
        rom     ROM_GFXFILL
        movem.l (sp)+,d1-d2
        bra.s   .crack
.steel: cmp.w   #B_STEEL,d7
        bne.s   .done
        move.b  1(a0),d5                        ; two rivets
        addq.l  #2,d1
        addq.l  #2,d2
        moveq   #2,d3
        moveq   #2,d4
        rom     ROM_GFXFILL
        add.l   #BW-9,d1
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Drawing kept within the field; and on all the window again
clip_field:
        moveq   #FIELD_X,d1
        moveq   #FIELD_Y,d2
        move.l  #FIELD_X+FIELD_W,d3
        move.l  #FIELD_Y+FIELD_H,d4
        rom     ROM_GFXCLIP
        rts

unclip: moveq   #0,d1
        moveq   #0,d2
        move.l  #W,d3
        move.l  #H,d4
        rom     ROM_GFXCLIP
        rts

; The paddle: its colour between a light edge and a dark one, its ends glowing
draw_paddle:
        moveq   #0,d1
        move.w  paddle,d1
        move.l  #PADDLE_Y,d2
        moveq   #PADDLE_W,d3
        moveq   #PADDLE_H,d4
        moveq   #C_PADDARK,d5
        rom     ROM_GFXFILL
        moveq   #PADDLE_W-1,d3
        moveq   #PADDLE_H-1,d4
        move.l  #C_PADLIGHT,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #PADDLE_W-2,d3
        moveq   #PADDLE_H-2,d4
        moveq   #C_PAD,d5
        rom     ROM_GFXFILL
        moveq   #3,d3                           ; its ends
        moveq   #PADDLE_H-3,d4
        move.l  #C_PADLIGHT,d5
        rom     ROM_GFXFILL
        add.l   #PADDLE_W-5,d1
        rom     ROM_GFXFILL
        rts

; The pulsar, round, its light beating (eight frames bright, eight less), a halo round it (within
; the field: none on its frame)
draw_ball:
        bsr     ball_shown
        beq     .done
        bsr     clip_field
        move.l  bx,d1
        swap    d1
        ext.l   d1
        move.l  by,d2
        swap    d2
        ext.l   d2
        move.l  #C_HALO,d5
        btst    #3,phase+1
        beq.s   .halo
        move.l  #C_HALO2,d5
.halo:  subq.l  #1,d1                           ; the halo: a round 8 × 8
        addq.l  #1,d2
        moveq   #BALL+2,d3
        moveq   #BALL-2,d4
        rom     ROM_GFXFILL
        addq.l  #2,d1
        subq.l  #2,d2
        moveq   #BALL-2,d3
        moveq   #BALL+2,d4
        rom     ROM_GFXFILL
        move.l  #C_WHITE,d5                     ; the pulsar: a round 6 × 6
        btst    #3,phase+1
        beq.s   .core
        move.l  #C_CYAN,d5
.core:  subq.l  #1,d1
        addq.l  #2,d2
        moveq   #BALL,d3
        moveq   #BALL-2,d4
        rom     ROM_GFXFILL
        addq.l  #1,d1
        subq.l  #1,d2
        moveq   #BALL-2,d3
        moveq   #BALL,d4
        rom     ROM_GFXFILL
        bsr     unclip
.done:  rts

; The pulse: a ring of dots at its radius round where it was sent out, within the field
draw_pulse:
        tst.w   pulse_r
        beq.s   .done
        bsr     clip_field
        lea     ring,a0
        moveq   #63,d7
.dot:   move.w  (a0)+,d1
        muls.w  pulse_r,d1
        asr.l   #8,d1
        add.w   pulse_x,d1
        subq.w  #1,d1
        ext.l   d1
        move.w  (a0)+,d2
        muls.w  pulse_r,d2
        asr.l   #8,d2
        add.w   pulse_y,d2
        subq.w  #1,d2
        ext.l   d2
        moveq   #3,d3
        moveq   #3,d4
        move.l  #C_WHITE,d5
        cmp.w   #PULSE_MAX-20,pulse_r           ; (fading at its end)
        blo.s   .bright
        move.l  #C_CYAN,d5
.bright:
        rom     ROM_GFXFILL
        dbf     d7,.dot
        bsr     unclip
.done:  rts

; Under the crystals: what to do, paused, a level cleared, a pulsar lost, the end
draw_banner:
        move.w  state,d0
        cmp.w   #S_SERVE,d0
        bne.s   .notserve
        lea     line_buf,a1                     ; "Level 3: Spiral Arms"
        lea     txt_levelis,a0
        bsr     append
        moveq   #0,d0
        move.w  level,d0
        addq.l  #1,d0
        bsr     put_num
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        move.w  level,d0
        and.w   #LEVELS-1,d0
        lea     level_names,a0
.name:  subq.w  #1,d0
        bmi.s   .named
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .name
.named: bsr     append
        lea     line_buf,a0
        lea     txt_serve,a1
        bra     .show
.notserve:
        cmp.w   #S_PAUSED,d0
        bne.s   .notpaused
        lea     txt_paused,a0
        lea     txt_paused2,a1
        bra.s   .show
.notpaused:
        cmp.w   #S_CLEARED,d0
        bne.s   .notcleared
        lea     txt_cleared,a0
        lea     txt_cleared2,a1
        bra.s   .show
.notcleared:
        cmp.w   #S_LOST,d0
        bne.s   .notlost
        tst.w   lives
        beq     .done
        lea     txt_lost,a0
        lea     txt_lost2,a1
        cmp.w   #1,lives
        bne.s   .show
        lea     txt_lost1,a1
        bra.s   .show
.notlost:
        cmp.w   #S_OVER,d0
        bne     .done
        lea     txt_over,a0
        lea     txt_over2,a1
        tst.w   new_best
        beq.s   .show
        lea     txt_newbest,a1
.show:  movem.l a0-a1,-(sp)
        moveq   #FIELD_X,d1
        move.l  #FIELD_Y+150,d2
        move.l  #FIELD_W,d3
        moveq   #40,d4
        moveq   #C_BAND,d5
        rom     ROM_GFXFILL
        movem.l (sp)+,a0-a1
        move.l  a1,-(sp)
        moveq   #STYLE_BOLD,d1
        bsr     centred
        move.l  #FIELD_Y+156,d2
        move.l  #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  (sp)+,a0
        moveq   #0,d1
        bsr     centred
        move.l  #FIELD_Y+172,d2
        move.l  #C_DIMTEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; → D1: the x at which the text A0, in style D1, stands in the field's middle
centred:
        move.l  d0,-(sp)
        rom     ROM_GFXTEXTW
        move.l  #FIELD_W,d1
        sub.l   d0,d1
        lsr.l   #1,d1
        add.l   #FIELD_X,d1
        move.l  (sp)+,d0
        rts

; ── Sounds ──────────────────────────────────────────────────────────────────

sound_wall:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #72<<16,d2
        moveq   #10,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_paddle:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_SQUARE,d1
        move.l  #67<<16,d2
        moveq   #14,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_launch:
        movem.l d0-d3/a0,-(sp)
        moveq   #31,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #79<<16,d2
        moveq   #16,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

; A crystal breaks: the higher its row, the higher its note (D3 its number)
sound_brick:
        movem.l d0-d3/a0,-(sp)
        move.l  d3,d2
        divu.w  #COLS,d2                        ; (its row)
        neg.w   d2
        add.w   #ROWS-1,d2
        add.w   d2,d2
        add.w   #72,d2
        swap    d2
        clr.w   d2
        moveq   #30,d0
        moveq   #WAVE_PULSE,d1
        moveq   #16,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_crack:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_NOISE,d1
        move.l  #74<<16,d2
        moveq   #14,d3
        bsr     blip
        movem.l (sp)+,d0-d3/a0
        rts

sound_steel:
        movem.l d0-d3/a0,-(sp)
        moveq   #30,d0
        moveq   #WAVE_TRIANGLE,d1
        move.l  #96<<16,d2
        moveq   #12,d3
        bsr     blip
        move.l  #250<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_pulse:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_NOISE,d1
        move.l  #50<<16,d2
        moveq   #22,d3
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        moveq   #29,d0
        moveq   #WAVE_SINE,d1
        move.l  #55<<16,d2
        moveq   #26,d3
        bsr     blip
        move.l  #500<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_cleared:
        movem.l d0-d3/a0,-(sp)
        moveq   #28,d0
        moveq   #WAVE_PULSE,d1
        move.l  #84<<16,d2
        moveq   #20,d3
        bsr     blip
        move.l  #500<<16,AUD_DECAY(a0)
        moveq   #29,d0
        move.l  #91<<16,d2
        bsr     blip
        move.l  #700<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_life:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SINE,d1
        move.l  #91<<16,d2
        moveq   #22,d3
        bsr     blip
        move.l  #400<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_lost:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SAW,d1
        move.l  #45<<16,d2
        moveq   #22,d3
        bsr     blip
        move.l  #600<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

sound_over:
        movem.l d0-d3/a0,-(sp)
        moveq   #27,d0
        moveq   #WAVE_SAW,d1
        move.l  #38<<16,d2
        moveq   #26,d3
        bsr     blip
        move.l  #900<<16,AUD_DECAY(a0)
        movem.l (sp)+,d0-d3/a0
        rts

; Voice D0 sounds wave D1 at note D2 (16.16), at volume D3, short → A0 the voice
blip:   move.l  d0,-(sp)
        lea     AUD,a0
        mulu.w  #AUD_VOICE,d0
        add.l   d0,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  d1,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  d2,AUD_PITCH(a0)
        move.l  d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #80<<16,AUD_DECAY(a0)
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

; The text A0 at A1 (its 0 too), A1 left at that 0
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

        data

; The ways off the paddle, from far left to far right: x, y (1.14), 60° each side of straight up
dirs:   dc.w    -14189,-8192, -12911,-10087, -11381,-11786, -9630,-13255
        dc.w    -7692,-14466, -5604,-15396, -3406,-16026, -1143,-16344
        dc.w    1143,-16344, 3406,-16026, 5604,-15396, 7692,-14466
        dc.w    9630,-13255, 11381,-11786, 12911,-10087, 14189,-8192

; The pulse's ring: 64 points, x, y (× 256)
ring:   dc.w    256,0, 255,25, 251,50, 245,74, 237,98, 226,121, 213,142, 198,162
        dc.w    181,181, 162,198, 142,213, 121,226, 98,237, 74,245, 50,251, 25,255
        dc.w    0,256, -25,255, -50,251, -74,245, -98,237, -121,226, -142,213, -162,198
        dc.w    -181,181, -198,162, -213,142, -226,121, -237,98, -245,74, -251,50, -255,25
        dc.w    -256,0, -255,-25, -251,-50, -245,-74, -237,-98, -226,-121, -213,-142, -198,-162
        dc.w    -181,-181, -162,-198, -142,-213, -121,-226, -98,-237, -74,-245, -50,-251, -25,-255
        dc.w    0,-256, 25,-255, 50,-251, 74,-245, 98,-237, 121,-226, 142,-213, 162,-198
        dc.w    181,-181, 198,-162, 213,-142, 226,-121, 237,-98, 245,-74, 251,-50, 255,-25

; Each crystal's colours: itself, its light edge, its dark one (the colour cube's numbers)
colours:
        dc.b    232,243,136                     ; 1 red
        dc.b    236,248,171                     ; 2 orange
        dc.b    246,253,176                     ; 3 gold
        dc.b    127,193,86                      ; 4 green
        dc.b    100,165,89                      ; 5 cyan
        dc.b    175,215,108                     ; 6 violet
        dc.b    219,255,148                     ; white: two hits …
        dc.b    183,219,112                     ; … cracked
        dc.b    148,220,112                     ; steel
        even

; A crack across a white crystal, from inside its top left: x, y a dot, −1 after
crack:  dc.b    5,0, 6,1, 7,2, 8,2, 9,3, 10,4, 11,4, 12,5, 13,5, 14,5, 15,4, 16,3, 17,3, 18,2
        dc.b    -1
        even

; The levels: COLS × ROWS each, a row a line; . none, 1–6 a colour, H white (two hits), S steel
layouts:
        dc.b    "............."                 ; First Light
        dc.b    "............."
        dc.b    "1111111111111"
        dc.b    "2222222222222"
        dc.b    "3333333333333"
        dc.b    "4444444444444"
        dc.b    "5555555555555"
        dc.b    "............."
        dc.b    "............."

        dc.b    "......5......"                 ; Pulsar
        dc.b    "......5......"
        dc.b    "...66.5.66..."
        dc.b    "....6HHH6...."
        dc.b    "5555H333H5555"
        dc.b    "....6HHH6...."
        dc.b    "...66.5.66..."
        dc.b    "......5......"
        dc.b    "......5......"

        dc.b    "1111........."                 ; Spiral Arms
        dc.b    "...2222......"
        dc.b    "......3333..."
        dc.b    ".........4444"
        dc.b    "......5555..."
        dc.b    "...6666......"
        dc.b    "1111........."
        dc.b    "...2222......"
        dc.b    "......3333..."

        dc.b    "......1......"                 ; Diamond
        dc.b    ".....121....."
        dc.b    "....12321...."
        dc.b    "...1234321..."
        dc.b    "..123454321.."
        dc.b    "...1234321..."
        dc.b    "....12321...."
        dc.b    ".....121....."
        dc.b    "......1......"

        dc.b    "3333333333333"                 ; Steel Gate
        dc.b    "HHHHHHHHHHHHH"
        dc.b    "4444444444444"
        dc.b    "SSSS.....SSSS"
        dc.b    "............."
        dc.b    "5555555555555"
        dc.b    "6666666666666"
        dc.b    "............."
        dc.b    "SS...SSS...SS"

        dc.b    "1.2.3.4.5.6.1"                 ; Checkers
        dc.b    ".H.H.H.H.H.H."
        dc.b    "2.3.4.5.6.1.2"
        dc.b    ".H.H.H.H.H.H."
        dc.b    "3.4.5.6.1.2.3"
        dc.b    ".H.H.H.H.H.H."
        dc.b    "4.5.6.1.2.3.4"
        dc.b    "............."
        dc.b    "............."

        dc.b    "5...H...3...6"                 ; Scattered Stars
        dc.b    "..2.....5...."
        dc.b    "H.....1...H.."
        dc.b    "...4.....H..2"
        dc.b    ".6...3......."
        dc.b    "....H...4..1."
        dc.b    "2.......6...."
        dc.b    "...5..H....3."
        dc.b    ".H.....2....."

        dc.b    "5555555555555"                 ; The Core
        dc.b    "5HHHHHHHHHHH5"
        dc.b    "5H444444444H5"
        dc.b    "5H4SSSSSSS4H5"
        dc.b    "5H4.......4H5"
        dc.b    "5H444444444H5"
        dc.b    "5HHHHHHHHHHH5"
        dc.b    "5555555555555"
        dc.b    "............."

level_names:
        dc.b    "First Light",0
        dc.b    "Pulsar",0
        dc.b    "Spiral Arms",0
        dc.b    "Diamond",0
        dc.b    "Steel Gate",0
        dc.b    "Checkers",0
        dc.b    "Scattered Stars",0
        dc.b    "The Core",0

; The window round the field, the frame and the field: x, y, width, height, colour, −1 after (the
; bar over it draw_bar fills)
frame_rects:
        dc.w    0,FIELD_Y-2,FIELD_X-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X+FIELD_W+2,FIELD_Y-2,W-FIELD_X-FIELD_W-2,H-FIELD_Y+2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H+2,FIELD_W+4,H-FIELD_Y-FIELD_H-2,C_SPACE
        dc.w    FIELD_X-2,FIELD_Y-2,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y+FIELD_H,FIELD_W+4,2,C_FRAME
        dc.w    FIELD_X-2,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    FIELD_X+FIELD_W,FIELD_Y,2,FIELD_H,C_FRAME
        dc.w    FIELD_X,FIELD_Y,FIELD_W,FIELD_H,C_FIELD
        dc.w    -1

; A few stars in the field: x.w, y.w, −1 after
stars:  dc.w    30,170, 70,230, 120,190, 180,255, 240,160, 300,215, 350,180, 95,150
        dc.w    210,205, 330,250, 50,260, 270,145, -1

title:          dc.b    "Pulsar",0
txt_score:      dc.b    "SCORE",0
txt_best:       dc.b    "BEST",0
txt_level:      dc.b    "LEVEL",0
txt_levelis:    dc.b    "Level ",0
txt_serve:      dc.b    "Space or a click sends the pulsar off",0
txt_paused:     dc.b    "Paused",0
txt_paused2:    dc.b    "P, Return or a click: on",0
txt_cleared:    dc.b    "Level cleared!",0
txt_cleared2:   dc.b    "The next one comes",0
txt_lost:       dc.b    "The pulsar is lost",0
txt_lost2:      dc.b    "Another comes",0
txt_lost1:      dc.b    "The last one comes",0
txt_over:       dc.b    "Game over",0
txt_over2:      dc.b    "N: another game",0
txt_newbest:    dc.b    "Best yet! N: again",0
        even
icon_pic:       incbin  "pulsar_icon.bin"

        bss

K_BEST          equ     4                       ; in the keep block (no file before): the best score

keep:           ds.b    APP_KEEPSIZE
seed:           ds.l    1
score:          ds.l    1
next_life:      ds.l    1
bx:             ds.l    1                       ; the pulsar: its top left (16.16) …
by:             ds.l    1
vx:             ds.l    1                       ; … and how far it goes a frame (16.16)
vy:             ds.l    1
paddle:         ds.w    1                       ; the paddle's left
speed:          ds.w    1                       ; the pulsar's speed (8.8)
hits:           ds.w    1                       ; times off the paddle this level
level:          ds.w    1                       ; (from 0)
lives:          ds.w    1                       ; pulsars left, the one in play too
state:          ds.w    1
paused_from:    ds.w    1
timer:          ds.w    1
left:           ds.w    1                       ; crystals to break
charge:         ds.w    1                       ; the pulse's, to CHARGE
pulse_r:        ds.w    1                       ; the pulse: its radius (0: none) …
pulse_x:        ds.w    1                       ; … and where it was sent out
pulse_y:        ds.w    1
phase:          ds.w    1                       ; frames, for the pulsar's beat
last_px:        ds.w    1                       ; the pointer's x the frame before
new_best:       ds.w    1
full:           ds.w    1                       ; 1: all of it drawn the next time …
drawn_state:    ds.w    1                       ; … else what changed since: the state drawn …
drawn_pulse:    ds.w    1                       ; … the pulse's radius …
drawn_bx:       ds.w    1                       ; … where the pulsar was (−1 not shown) …
drawn_by:       ds.w    1
drawn_pad:      ds.w    1                       ; … and the paddle …
drawn_sum:      ds.l    1                       ; … and what the bar showed (bar_sum)
bricks:         ds.b    COLS*ROWS
sparks:         ds.b    COLS*ROWS               ; frames each broken one flares yet
dirty:          ds.b    COLS*ROWS               ; each to be drawn again
num_buf:        ds.b    16
line_buf:       ds.b    64
        even
