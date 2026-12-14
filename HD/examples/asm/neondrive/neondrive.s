; Neon Drive: a racing game on the line list, in 68040 assembler.
;
; Drive a long road through a synthwave evening before the time runs out: each checkpoint,
; at the start line and halfway round, gives more time. Overtake the traffic, keep on the
; road (the ground beyond it is slow), and mind the palms and the signs.
;
; The road is drawn the way the arcade racers of the eighties drew theirs, a line at a time:
;
;   the road atlas   400 lines, each the road at one width (half-widths 0–399 pixels), with
;                    its rumble strips, lanes and the ground's grid lines, made at the start
;   the projection   each frame the road ahead, 180 segments of it, is projected: where each
;                    segment's edge falls on the screen and how wide the road is there. Hills
;                    hide what is behind them; curves bend it sideways, more and more
;   the line list    for every line of the road it points VID_BITMAP at the atlas line of
;                    the right width, scrolls it to where the road is, and sets the road's
;                    five colours (1–5): the stripes, the grid lines across, the haze far off
;   the sky          the bitmap above the road: the sun and the mountains, scrolled round
;                    the curves
;   the scenery      sprites, scaled to their distance; where a hill hides the foot of one,
;                    the line list turns it off from that line down
;
; The arrow keys or a controller steer; Up, Z or Space (A) accelerates, Down or X (B) brakes.
; The music is "Neon Drive" (../music/neon_drive.n68s), played by the ROM.
;
; Build:  python3 tools/assets/examples/asm/neondrive/make_assets.py   (the data, already made)
;         rmac -p -m68040 -i../../../../sdk -o neondrive.n68 neondrive.s

        include "nova68.i"
        include "assets.i"

SW              equ     320
SH              equ     180
ROW             equ     2048                    ; a line of the road's atlas
ATLAS_C         equ     1024                    ; the road's middle in it
ATLAS_ROWS      equ     400                     ; half-widths 0–399 pixels
MOD_ROAD        equ     (ROW-SW)
MOD_SKY         equ     (SKY_W-SW)
FOCAL           equ     160                     ; pixels: the screen's half-width is 90°
CAM_H           equ     1000                    ; the camera above the road
NEAR            equ     60
DRAW            equ     180                     ; segments drawn ahead
OBJ_DRAW        equ     140                     ; scenery as far as this
PLAYER_DZ       equ     1780                    ; the car, this far in front of the camera
TRACK_LEN       equ     (SEGMENTS*SEG_LEN)
FOG_STEP        equ     1150                    ; units of distance a level of haze

; speeds: units a frame × 256
MAX_SPEED       equ     (200*256)
OFF_SPEED       equ     (70*256)
ATTRACT_SPEED   equ     (150*256)
ACCEL           equ     110
BRAKE           equ     520
COAST           equ     50
OFF_DRAG        equ     600
STEER           equ     (44*256)                ; sideways, at full speed
X_LIMIT         equ     (ROAD_W*3)              ; how far off the road the car can go
CAR_HALF        equ     420                     ; the player's car, half its width
CAR_LEN         equ     420

; the time, in frames
START_TIME      equ     (45*60)
BONUS_TIME      equ     (24*60)
MIN_BONUS       equ     (12*60)
COUNTDOWN       equ     200

; sprites
SPR_WORLD       equ     150                     ; 0–149: the scenery and the traffic, far to near
SPR_MSG         equ     150                     ; 150–215: messages and the title
SPR_PLAYER      equ     216
SPR_HUD         equ     220                     ; 220–255: the time, the score, the speed
PRIO1           equ     SPR_ON|(1<<SPR_PRIO)
PRIO2           equ     SPR_ON|(2<<SPR_PRIO)
PRIO3           equ     SPR_ON|(3<<SPR_PRIO)
MIN_SCALE       equ     $1000                   ; smaller than 1/16: not drawn
MAX_SCALE       equ     (24<<16)

; the states
ST_TITLE        equ     0
ST_COUNT        equ     1
ST_PLAY         equ     2
ST_OVER         equ     3

; the input, bit numbers
IN_LEFT         equ     0
IN_RIGHT        equ     1
IN_GAS          equ     2
IN_BRAKE        equ     3
IN_START        equ     4

; a projected edge of a segment
E_SY            equ     0                       ; W  screen y
E_SX            equ     2                       ; W  screen x of the road's middle
E_HW            equ     4                       ; W  the road's half-width, pixels
E_CLIP          equ     6                       ; W  the lines from here down are nearer road; −1: not projected
E_S16           equ     8                       ; L  pixels a unit, 16.16 (FOCAL / distance)
E_SEG           equ     12                      ; W  the segment
E_FOG           equ     14                      ; W  the haze's level, 0–31
E_SIZE          equ     16

; a car of the traffic
C_Z             equ     0                       ; L  along the road, units × 256
C_SPEED         equ     4                       ; L  units a frame × 256
C_X             equ     8                       ; W  across, units
C_KIND          equ     10                      ; W  its kind (K_CAR…)
C_AHEAD         equ     12                      ; W  1 while in front of the player
C_HIT           equ     14                      ; W  frames before it can be hit again
C_SIZE          equ     16
CARS            equ     10

; what stands by the road (objects.bin): 8 bytes each
O_SEG           equ     0
O_KIND          equ     2
O_X             equ     4
O_FLIP          equ     6
O_SIZE          equ     8

; a kind of thing (kinds): 16 bytes
K_IMAGE         equ     0                       ; L  its sprite, from sprites
K_W             equ     4
K_H             equ     6
K_UNITS         equ     8                       ; W  world units a pixel of it
K_ELEV          equ     10                      ; W  units above the road
K_HIT           equ     12                      ; W  half its width for a crash, 0 = none
K_SIZE          equ     16
K_CAR           equ     7                       ; 7–10: the cars

; sound: the music has 0–9; the engine 20, the tyres 21, the effects 24–27
V_ENGINE        equ     20
V_TYRES         equ     21

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        lea     palette,a0
        lea     VID_PALETTE(a5),a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        bsr     build_atlas
        move.l  #sky,VID_BITMAP(a5)
        move.l  #MOD_SKY,VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        clr.l   VID_BACKDROP(a5)
        move.w  #COP_END,list0
        move.w  #COP_END,list1
        move.l  #list0,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        bsr     clear_sprites
        bsr     init_engine
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        bra     title

; ════════════════════════════════════════════════════════════════════════
; The title: the road drives itself, the name shines over it
; ════════════════════════════════════════════════════════════════════════

title:  move.w  #ST_TITLE,state
        bsr     reset_race
        move.l  #ATTRACT_SPEED,speed
        clr.w   title_t
.loop:  bsr     next_frame
        addq.w  #1,title_t
        bsr     attract_drive
        bsr     update_traffic
        bsr     render
        bsr     clear_hud
        bsr     draw_title
        bsr     update_engine
        btst    #IN_START,joy_new
        beq.s   .loop
        cmp.w   #30,title_t                     ; not the key that ended the last game
        blo.s   .loop

; ════════════════════════════════════════════════════════════════════════
; A race
; ════════════════════════════════════════════════════════════════════════

new_game:
        bsr     reset_race
        clr.l   speed
        clr.l   score
        move.w  #START_TIME,time_left
        move.w  #BONUS_TIME,bonus
        move.w  #COUNTDOWN,count_t
        move.w  #ST_COUNT,state
        clr.w   msg_t
        bsr     clear_messages
.loop:  bsr     next_frame
        move.w  state,d0
        cmp.w   #ST_COUNT,d0
        bne.s   .notcount
        bsr     update_count
        bra.s   .world
.notcount:
        cmp.w   #ST_PLAY,d0
        bne.s   .over
        bsr     drive
        bsr     update_time
        bra.s   .world
.over:  bsr     coast_out
        subq.w  #1,over_t
        bne.s   .world
        bsr     clear_messages
        bra     title
.world: bsr     update_traffic
        bsr     render
        bsr     draw_hud
        bsr     draw_messages
        bsr     update_engine
        bra.s   .loop

; The start: three beeps, then go
update_count:
        movem.l d0-d1,-(sp)
        move.w  count_t,d0
        moveq   #3,d1                           ; a beep at 200, 140 and 80
        cmp.w   #COUNTDOWN,d0
        beq.s   .beep
        cmp.w   #COUNTDOWN-60,d0
        beq.s   .beep
        cmp.w   #COUNTDOWN-120,d0
        beq.s   .beep
        cmp.w   #20,d0
        bne.s   .show
        moveq   #4,d0                           ; go!
        bsr     sfx
        move.w  #ST_PLAY,state
        lea     txt_go,a0
        move.l  a0,msg_big
        clr.l   msg_small
        move.w  #60,msg_t
        bra.s   .done
.beep:  move.l  d1,d0
        bsr     sfx
.show:  move.w  count_t,d0                      ; 3, 2, 1 as it counts
        lea     txt_3,a0
        cmp.w   #COUNTDOWN-60,d0
        bhi.s   .set
        lea     txt_2,a0
        cmp.w   #COUNTDOWN-120,d0
        bhi.s   .set
        lea     txt_1,a0
.set:   move.l  a0,msg_big
        clr.l   msg_small
        move.w  #2,msg_t
.done:  subq.w  #1,count_t
        bsr     rev_only
        movem.l (sp)+,d0-d1
        rts

; While waiting at the start the engine roars with the gas, but the car stays
rev_only:
        btst    #IN_GAS,joy
        beq.s   .idle
        cmp.w   #60,rev
        bhs.s   .done
        addq.w  #3,rev
        rts
.idle:  tst.w   rev
        beq.s   .done
        subq.w  #2,rev
        bpl.s   .done
        clr.w   rev
.done:  rts

; The time runs down; at nothing the race is over
update_time:
        tst.w   time_left
        beq.s   .up
        subq.w  #1,time_left
        move.w  time_left,d0
        cmp.w   #10*60,d0                       ; the last ten seconds tick
        bhs.s   .done
        ext.l   d0
        divu.w  #60,d0
        swap    d0
        tst.w   d0
        bne.s   .done
        moveq   #6,d0
        bsr     sfx
.done:  rts
.up:    move.w  #ST_OVER,state
        move.w  #300,over_t
        lea     txt_timeup,a0
        move.l  a0,msg_big
        lea     txt_final,a0
        move.l  a0,msg_small
        move.w  #300,msg_t
        move.l  score,d0
        cmp.l   hiscore,d0
        bls.s   .nohi
        move.l  d0,hiscore
        lea     txt_newhi,a0
        move.l  a0,msg_small
.nohi:  rts

; After the time: the car rolls to a stop
coast_out:
        move.l  speed,d0
        sub.l   #BRAKE/2,d0
        bpl.s   .set
        moveq   #0,d0
.set:   move.l  d0,speed
        bsr     move_on
        rts

; The race from its start: the car just before the start line, the traffic spread out
reset_race:
        movem.l d0-d3/a0,-(sp)
        move.l  #(TRACK_LEN-PLAYER_DZ-600)<<8,camz8
        clr.l   px
        clr.l   speed
        clr.w   crash_t
        clr.w   bump_t
        clr.w   lap
        clr.w   rev
        clr.w   steer
        move.w  #SEGMENTS-4,last_seg
        clr.l   sky_x
        lea     cars,a0
        moveq   #0,d0
.car:   move.l  d0,d1                           ; spread round the road
        mulu.l  #(TRACK_LEN/CARS),d1
        add.l   #6000,d1
        lsl.l   #8,d1
        move.l  d1,C_Z(a0)
        move.l  d0,d1                           ; a lane: left, middle, right
        divul.l #3,d2:d1
        move.w  d2,d1
        subq.w  #1,d1
        muls.w  #1060,d1
        move.w  d1,C_X(a0)
        move.l  d0,d1                           ; 90–150 units a frame
        mulu.w  #37,d1
        divul.l #61,d2:d1
        add.l   #90,d2
        lsl.l   #8,d2
        move.l  d2,C_SPEED(a0)
        move.l  d0,d1
        and.w   #3,d1
        add.w   #K_CAR,d1
        move.w  d1,C_KIND(a0)
        clr.w   C_AHEAD(a0)
        clr.w   C_HIT(a0)
        lea     C_SIZE(a0),a0
        addq.l  #1,d0
        cmp.l   #CARS,d0
        blo.s   .car
        movem.l (sp)+,d0-d3/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Each frame
; ════════════════════════════════════════════════════════════════════════

next_frame:
        rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     update_sfx
        bra     read_input

; joy = what is held, joy_new = what was pressed this frame
read_input:
        movem.l d0-d2/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1
        move.w  INP_PAD+PAD_LX(a0),d2
        btst    #12,d1                          ; PAD_LEFT
        bne.s   .left
        cmp.w   #-12000,d2
        bgt.s   .noleft
.left:  bset    #IN_LEFT,d0
.noleft:
        btst    #13,d1                          ; PAD_RIGHT
        bne.s   .right
        cmp.w   #12000,d2
        blt.s   .noright
.right: bset    #IN_RIGHT,d0
.noright:
        move.w  d1,d2
        and.w   #PAD_A|PAD_UP,d2
        bne.s   .gas
        btst    #4,INP_KEYS+5(a0)               ; Space ($2C)
        bne.s   .gas
        cmp.w   #8000,INP_PAD+PAD_RT(a0)
        blt.s   .nogas
.gas:   bset    #IN_GAS,d0
.nogas: move.w  d1,d2
        and.w   #PAD_B|PAD_DOWN,d2
        bne.s   .brake
        cmp.w   #8000,INP_PAD+PAD_LT(a0)
        blt.s   .nobrake
.brake: bset    #IN_BRAKE,d0
.nobrake:
        and.w   #PAD_A|PAD_START,d1
        bne.s   .start
        btst    #4,INP_KEYS+5(a0)               ; Space
        beq.s   .nostart
.start: bset    #IN_START,d0
.nostart:
        move.b  joy,d1
        move.b  d0,joy
        not.b   d1
        and.b   d0,d1
        move.b  d1,joy_new
        movem.l (sp)+,d0-d2/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Driving
; ════════════════════════════════════════════════════════════════════════

; The player's car: gas, brakes, steering, the curves pulling it outwards
drive:  movem.l d0-d3/a0,-(sp)
        tst.w   crash_t
        beq.s   .control
        subq.w  #1,crash_t                      ; spinning: it slows, then back on the road
        move.l  speed,d0
        move.l  d0,d1
        lsr.l   #3,d1
        sub.l   d1,d0
        move.l  d0,speed
        cmp.w   #1,crash_t
        bne     .moved
        move.l  px,d0                           ; set it down on the road, near its edge
        move.l  #(ROAD_W*256)/2,d1
        cmp.l   d1,d0
        ble.s   .notright
        move.l  d1,px
.notright:
        neg.l   d1
        cmp.l   d1,d0
        bge     .moved
        move.l  d1,px
        bra     .moved
.control:
        move.l  speed,d0
        btst    #IN_GAS,joy
        beq.s   .nogas
        ; faster, less so near the top
        move.l  #MAX_SPEED,d1
        sub.l   d0,d1
        lsr.l   #8,d1                           ; 0–200
        mulu.w  #ACCEL,d1
        divu.w  #160,d1
        and.l   #$FFFF,d1
        add.l   #20,d1
        add.l   d1,d0
        bra.s   .brakes
.nogas: sub.l   #COAST,d0
.brakes:
        btst    #IN_BRAKE,joy
        beq.s   .ground
        sub.l   #BRAKE,d0
.ground:
        move.l  px,d1                           ; off the road: slow
        bpl.s   .abs
        neg.l   d1
.abs:   cmp.l   #(ROAD_W+300)<<8,d1
        shi     offroad
        bls.s   .limit
        cmp.l   #OFF_SPEED,d0
        bls.s   .limit
        sub.l   #OFF_DRAG,d0
.limit: tst.l   d0
        bpl.s   .notneg
        moveq   #0,d0
.notneg:
        cmp.l   #MAX_SPEED,d0
        bls.s   .notmax
        move.l  #MAX_SPEED,d0
.notmax:
        move.l  d0,speed
        ; steering: as fast as the car goes, up to STEER
        clr.w   steer
        move.l  d0,d1
        lsr.l   #8,d1                           ; units a frame, 0–200
        mulu.w  #(STEER/200),d1
        btst    #IN_LEFT,joy
        beq.s   .noleft
        sub.l   d1,px
        move.w  #-1,steer
.noleft:
        btst    #IN_RIGHT,joy
        beq.s   .noright
        add.l   d1,px
        move.w  #1,steer
.noright:
        ; the curve pulls outwards: its bend × the speed squared
        move.w  cur_curve,d1
        ext.l   d1
        move.l  d0,d2
        lsr.l   #8,d2
        muls.l  d2,d1
        muls.l  d2,d1
        asr.l   #8,d1
        sub.l   d1,px
        bsr     clamp_x
        bsr     hit_scenery
.moved: bsr     move_on
        bsr     check_lap
        ; the score: the distance
        move.l  speed,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        add.l   d0,score
        movem.l (sp)+,d0-d3/a0
        rts

clamp_x:
        cmp.l   #X_LIMIT<<8,px
        ble.s   .lo
        move.l  #X_LIMIT<<8,px
.lo:    cmp.l   #(-X_LIMIT)<<8,px
        bge.s   .done
        move.l  #(-X_LIMIT)<<8,px
.done:  rts

; Along the road by the speed, round and round; the sky turns with the curves
move_on:
        movem.l d0-d1,-(sp)
        move.l  camz8,d0
        add.l   speed,d0
        cmp.l   #TRACK_LEN<<8,d0
        blo.s   .in
        sub.l   #TRACK_LEN<<8,d0
.in:    move.l  d0,camz8
        move.w  cur_curve,d0
        ext.l   d0
        move.l  speed,d1
        lsr.l   #4,d1
        muls.l  d1,d0
        asr.l   #8,d0
        add.l   d0,sky_x
        movem.l (sp)+,d0-d1
        rts

; The title's car keeps to the middle and needs no hands
attract_drive:
        move.l  px,d0
        asr.l   #5,d0
        sub.l   d0,px
        clr.w   steer
        bsr     move_on
        rts

; Past the start line or halfway: more time
check_lap:
        movem.l d0-d1/a0,-(sp)
        move.w  player_seg,d0
        move.w  last_seg,d1
        move.w  d0,last_seg
        cmp.w   d1,d0
        bhs.s   .forward
        ; round to the start again: a lap
        addq.w  #1,lap
        cmp.w   #1,lap
        beq.s   .done                           ; the first time is the start
        bra.s   .checkpoint
.forward:
        cmp.w   #HALFWAY,d1
        bhs.s   .done
        cmp.w   #HALFWAY,d0
        blo.s   .done
.checkpoint:
        move.w  bonus,d0
        add.w   d0,time_left
        sub.w   #120,bonus                      ; two seconds less each time
        cmp.w   #MIN_BONUS,bonus
        bhs.s   .keep
        move.w  #MIN_BONUS,bonus
.keep:  ext.l   d0
        divu.w  #60,d0
        lea     txt_bonus+1,a0                  ; "+24 SECONDS"
        and.l   #$FFFF,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)
        lea     txt_check,a0
        move.l  a0,msg_big
        lea     txt_bonus,a0
        move.l  a0,msg_small
        move.w  #120,msg_t
        moveq   #2,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d1/a0
        rts

; A palm, a sign or a post where the car is: it spins
hit_scenery:
        movem.l d0-d4/a0-a1,-(sp)
        tst.w   crash_t
        bne.s   .done
        move.w  player_seg,d0
        lea     segfirst,a0
        add.w   d0,d0
        move.w  (a0,d0.w),d1                    ; this segment's things
        move.w  2(a0,d0.w),d2
        lea     objects,a0
        lea     kinds,a1
.next:  cmp.w   d2,d1
        bhs.s   .done
        move.w  d1,d3
        lsl.w   #3,d3
        move.w  O_KIND(a0,d3.w),d4
        lsl.w   #4,d4
        move.w  K_HIT(a1,d4.w),d4
        beq.s   .skip
        add.w   #CAR_HALF,d4
        move.w  O_X(a0,d3.w),d0
        ext.l   d0
        move.l  px,d3
        asr.l   #8,d3
        sub.l   d3,d0
        bpl.s   .abs
        neg.l   d0
.abs:   cmp.w   d4,d0
        bhs.s   .skip
        move.w  #90,crash_t                     ; hit
        moveq   #0,d0
        bsr     sfx
        bra.s   .done
.skip:  addq.w  #1,d1
        bra.s   .next
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The traffic
; ════════════════════════════════════════════════════════════════════════

update_traffic:
        movem.l d0-d5/a0,-(sp)
        move.l  camz8,d4                        ; the player's place × 256
        add.l   #PLAYER_DZ<<8,d4
        cmp.l   #TRACK_LEN<<8,d4
        blo.s   .in
        sub.l   #TRACK_LEN<<8,d4
.in:    lea     cars,a0
        moveq   #CARS-1,d5
.car:   cmp.w   #ST_COUNT,state                 ; it waits for the start too
        beq.s   .still
        move.l  C_Z(a0),d0
        add.l   C_SPEED(a0),d0
        cmp.l   #TRACK_LEN<<8,d0
        blo.s   .zok
        sub.l   #TRACK_LEN<<8,d0
.zok:   move.l  d0,C_Z(a0)
.still: tst.w   C_HIT(a0)
        beq.s   .nohit
        subq.w  #1,C_HIT(a0)
.nohit: cmp.w   #ST_PLAY,state
        bne     .nextcar
        ; how far in front of the player, −half a lap … half a lap
        move.l  C_Z(a0),d0
        sub.l   d4,d0
        asr.l   #8,d0
        cmp.l   #TRACK_LEN/2,d0
        blt.s   .lo
        sub.l   #TRACK_LEN,d0
.lo:    cmp.l   #-TRACK_LEN/2,d0
        bge.s   .hi
        add.l   #TRACK_LEN,d0
.hi:    ; overtaken: it was in front, now it is behind
        tst.l   d0
        bpl.s   .front
        tst.w   C_AHEAD(a0)
        beq.s   .touch
        clr.w   C_AHEAD(a0)
        cmp.l   #-2000,d0
        blt.s   .touch
        add.l   #500,score
        moveq   #5,d1
        exg     d0,d1
        bsr     sfx
        exg     d0,d1
        bra.s   .touch
.front: move.w  #1,C_AHEAD(a0)
.touch: ; a bump: close behind it and side by side
        move.l  d0,d1
        bpl.s   .dabs
        neg.l   d1
.dabs:  cmp.l   #CAR_LEN,d1
        bhs.s   .nextcar
        tst.w   C_HIT(a0)
        bne.s   .nextcar
        tst.w   crash_t
        bne.s   .nextcar
        move.w  C_X(a0),d1
        ext.l   d1
        move.l  px,d2
        asr.l   #8,d2
        sub.l   d1,d2                           ; the player's x from the car's
        move.l  d2,d3
        bpl.s   .xabs
        neg.l   d3
.xabs:  cmp.l   #2*CAR_HALF,d3
        bhs.s   .nextcar
        move.w  #40,C_HIT(a0)
        move.l  C_SPEED(a0),d1                  ; slowed behind it, pushed aside
        sub.l   #30<<8,d1
        cmp.l   speed,d1
        bhs.s   .slower
        move.l  d1,speed
.slower:
        move.l  #500<<8,d1
        tst.l   d2
        bpl.s   .push
        neg.l   d1
.push:  add.l   d1,px
        bsr     clamp_x
        moveq   #1,d0
        bsr     sfx
.nextcar:
        lea     C_SIZE(a0),a0
        dbf     d5,.car
        movem.l (sp)+,d0-d5/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The road
; ════════════════════════════════════════════════════════════════════════

; Projects the road ahead, fills the lines it covers, places the scenery and builds the line list
render: movem.l d0-d7/a0-a6,-(sp)
        bsr     project
        bsr     place_sprites
        bsr     build_list
        bsr     draw_player
        lea     VID,a5                          ; the sky, scrolled round the curves
        move.l  sky_x,d0
        asr.l   #8,d0
        and.l   #SKY_PERIOD-1,d0
        move.l  d0,VID_SCROLLX(a5)
        movem.l (sp)+,d0-d7/a0-a6
        rts

project:
        lea     track,a6
        move.l  camz8,d0
        lsr.l   #8,d0
        move.l  d0,d6
        divul.l #SEG_LEN,d1:d0
        move.w  d0,base_seg
        move.w  d1,seg_frac
        ; the player's segment, its curve and the road's height there: the camera's height
        move.l  d6,d0
        add.l   #PLAYER_DZ,d0
        cmp.l   #TRACK_LEN,d0
        blo.s   .pin
        sub.l   #TRACK_LEN,d0
.pin:   divul.l #SEG_LEN,d1:d0
        move.w  d0,player_seg
        lsl.l   #3,d0
        move.w  (a6,d0.l),cur_curve
        move.l  4(a6,d0.l),d2                   ; y here
        addq.l  #8,d0
        cmp.l   #SEGMENTS*8,d0
        blo.s   .pnext
        moveq   #0,d0
.pnext: move.l  4(a6,d0.l),d3                   ; y at the next
        sub.l   d2,d3
        muls.l  d1,d3
        divs.l  #SEG_LEN,d3
        add.l   d3,d2
        add.l   #CAM_H,d2
        move.l  d2,cam_y
        move.l  px,d0
        asr.l   #8,d0
        move.l  d0,cam_x
        ; the curve: x and its change (× 16) from the camera's place in its segment
        moveq   #0,d0
        move.w  base_seg,d0
        lsl.l   #3,d0
        move.w  (a6,d0.l),d0
        ext.l   d0
        moveq   #0,d1
        move.w  seg_frac,d1
        muls.l  d1,d0
        divs.l  #SEG_LEN,d0
        neg.l   d0
        move.l  d0,d5                           ; dx16
        moveq   #0,d4                           ; x16
        move.w  #SH,maxy
        lea     edges,a2
        sub.l   a3,a3                           ; the edge before, none yet
        moveq   #0,d7                           ; n
        moveq   #0,d6
        move.w  base_seg,d6                     ; its segment
.edge:  move.w  d6,E_SEG(a2)
        ; dz = n · SEG_LEN − frac
        move.l  d7,d0
        mulu.w  #SEG_LEN,d0
        moveq   #0,d1
        move.w  seg_frac,d1
        sub.l   d1,d0
        cmp.l   #NEAR,d0
        bge.s   .infront
        move.w  #-1,E_CLIP(a2)                  ; behind the camera
        sub.l   a3,a3
        bra     .advance
.infront:
        move.l  d0,d3                           ; the haze, by the distance
        divul.l #FOG_STEP,d3
        cmp.l   #FOG_LEVELS-1,d3
        bls.s   .fogok
        moveq   #FOG_LEVELS-1,d3
.fogok: move.w  d3,E_FOG(a2)
        move.l  #FOCAL<<16,d1                   ; s16 = FOCAL / dz
        divul.l d0,d1
        move.l  d1,E_S16(a2)
        ; sy = HORIZON + (cam_y − y) · s16
        move.l  d6,d0
        lsl.l   #3,d0
        move.l  cam_y,d2
        sub.l   4(a6,d0.l),d2
        muls.l  d1,d2
        swap    d2
        ext.l   d2
        add.w   #HORIZON,d2
        bvc.s   .syok
        move.w  #$7FFF,d2
.syok:  move.w  d2,E_SY(a2)
        ; sx = 160 + (x − cam_x) · s16
        move.l  d4,d2
        asr.l   #4,d2
        sub.l   cam_x,d2
        muls.l  d1,d2
        swap    d2
        add.w   #SW/2,d2
        move.w  d2,E_SX(a2)
        ; the road's half-width
        move.l  #ROAD_W,d2
        mulu.l  d1,d2
        swap    d2
        move.w  d2,E_HW(a2)
        move.l  a3,d0
        beq.s   .first
        bsr     fill_rows
.first: move.w  maxy,E_CLIP(a2)
        move.l  a2,a3
.advance:
        add.l   d5,d4                           ; x += dx; dx += the curve
        move.l  d6,d0
        lsl.l   #3,d0
        move.w  (a6,d0.l),d0
        ext.l   d0
        add.l   d0,d5
        addq.w  #1,d6
        cmp.w   #SEGMENTS,d6
        blo.s   .wrap
        moveq   #0,d6
.wrap:  lea     E_SIZE(a2),a2
        addq.l  #1,d7
        cmp.l   #DRAW,d7
        bls     .edge
        rts

; The lines between edge A3 (nearer) and A2 (further), those not already covered by nearer road
fill_rows:
        movem.l d0-d7/a0-a1,-(sp)
        move.w  E_SY(a2),d4                     ; B, further
        cmp.w   maxy,d4
        bge     .done                           ; behind a hill
        move.w  E_SY(a3),d5                     ; A, nearer
        cmp.w   d5,d4
        bge     .done                           ; its back, over a crest
        move.w  maxy,d6                         ; the lowest line: min(A, maxy − 1)
        subq.w  #1,d6
        cmp.w   d5,d6
        ble.s   .bot
        move.w  d5,d6
.bot:   move.w  d4,d0                           ; the highest: max(B + 1, 0)
        addq.w  #1,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,maxy
        cmp.w   d0,d6
        blt     .done
        ; span and the steps a line, 16.16
        move.w  d5,d7
        sub.w   d4,d7
        ext.l   d7                              ; A.sy − B.sy > 0
        move.w  E_HW(a2),d1
        sub.w   E_HW(a3),d1
        ext.l   d1
        swap    d1
        clr.w   d1
        divs.l  d7,d1                           ; dhw
        move.w  E_SX(a2),d2
        sub.w   E_SX(a3),d2
        ext.l   d2
        swap    d2
        clr.w   d2
        divs.l  d7,d2                           ; dsx
        ; from line d6: k0 = A.sy − d6 lines up from A
        move.w  d5,d0
        sub.w   d6,d0
        ext.l   d0
        move.l  d1,d3
        muls.l  d0,d3
        move.w  E_HW(a3),d4
        swap    d4
        clr.w   d4
        add.l   d3,d4                           ; hw, 16.16
        move.l  d2,d3
        muls.l  d0,d3
        move.w  E_SX(a3),d5
        swap    d5
        clr.w   d5
        add.l   d3,d5                           ; sx, 16.16
        ; the colours: the stripe by the segment, the haze by A's distance
        move.w  E_SEG(a3),d0
        lsr.w   #1,d0
        and.w   #1,d0
        add.w   d0,d0
        move.w  E_FOG(a3),d3
        lsl.w   #2,d3
        or.w    d0,d3                           ; attr = fog << 2 | stripe << 1
        lea     rows,a0                         ; a line: half-width.w, middle.w
        move.w  d6,d0
        lsl.w   #2,d0
        add.w   d0,a0
        lea     rows_attr,a1
        move.w  d6,d0
.line:  move.l  d4,d7
        swap    d7
        move.w  d7,(a0)
        move.l  d5,d7
        swap    d7
        move.w  d7,2(a0)
        move.b  d3,(a1,d0.w)
        add.l   d1,d4
        add.l   d2,d5
        subq.l  #4,a0
        subq.w  #1,d0
        cmp.w   maxy,d0
        bge.s   .line
        ; a grid line across where B starts a block of four segments, thicker near
        move.w  E_SEG(a2),d1
        and.w   #3,d1
        bne.s   .done
        move.w  maxy,d0                         ; the top line
        move.w  E_SY(a3),d1
        sub.w   E_SY(a2),d1
        lsr.w   #4,d1                           ; and one more for every 16 lines of the segment
.grid:  bset    #0,(a1,d0.w)
        addq.w  #1,d0
        cmp.w   d6,d0
        bgt.s   .done
        dbf     d1,.grid
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; The line list: for each line of road its atlas line, its scroll and (when they change) its colours;
; the sprites cut by hills turned off where the hill starts
build_list:
        movem.l d0-d7/a0-a6,-(sp)
        lea     cut_n,a5
        lea     cut_s,a6
        lea     list0,a0
        tst.w   list_buf
        beq.s   .buf
        lea     list1,a0
.buf:   move.l  a0,a4
        move.w  maxy,d7                         ; the first line of road
        cmp.w   #SH,d7
        bhs     .end
        move.w  d7,(a0)+
        move.w  #VID_MODULO,(a0)+
        move.l  #MOD_ROAD,(a0)+
        lea     rows,a1
        lea     rows_attr,a2
        lea     fog,a3
        moveq   #-1,d6                          ; the colours set last
.line:  moveq   #0,d0
        move.w  d7,d1
        lsl.w   #2,d1
        move.w  (a1,d1.w),d0                    ; half-width
        bpl.s   .hwpos
        moveq   #0,d0
.hwpos: cmp.w   #ATLAS_ROWS-1,d0
        bls.s   .hwok
        move.w  #ATLAS_ROWS-1,d0
.hwok:  sub.w   d7,d0                           ; VID_BITMAP = atlas + (hw − y) · ROW
        ext.l   d0
        moveq   #11,d2
        asl.l   d2,d0
        add.l   #atlas,d0
        move.w  d7,(a0)+
        move.w  #VID_BITMAP,(a0)+
        move.l  d0,(a0)+
        move.w  2(a1,d1.w),d0                   ; scrolled to put the middle at sx
        ext.l   d0
        neg.l   d0
        add.l   #ATLAS_C,d0
        bpl.s   .sclo
        moveq   #0,d0
.sclo:  cmp.l   #ROW-SW,d0
        ble.s   .schi
        move.l  #ROW-SW,d0
.schi:  move.w  d7,(a0)+
        move.w  #VID_SCROLLX,(a0)+
        move.l  d0,(a0)+
        moveq   #0,d0                           ; the colours, if not as on the line above
        move.b  (a2,d7.w),d0
        cmp.w   d0,d6
        beq.s   .cuts
        move.w  d0,d6
        mulu.w  #20,d0
        lea     (a3,d0.l),a4
        move.w  #VID_PALETTE+(C_ROAD*4),d2
        moveq   #4,d3
.colour:
        move.w  d7,(a0)+
        move.w  d2,(a0)+
        move.l  (a4)+,(a0)+
        addq.w  #4,d2
        dbf     d3,.colour
.cuts:  moveq   #0,d0                           ; sprites to turn off from here
        move.b  (a5,d7.w),d0
        bra.s   .cutnext
.cut:   move.w  d7,d1
        lsl.w   #2,d1
        add.w   d0,d1
        moveq   #0,d2
        move.b  -1(a6,d1.w),d2
        lsl.w   #5,d2
        add.w   #VID_SPRITE+SPR_CTRL,d2
        move.w  d7,(a0)+
        or.w    #COP_WORD,d2
        move.w  d2,(a0)+
        clr.l   (a0)+
        subq.w  #1,d0
.cutnext:
        tst.w   d0
        bne.s   .cut
        addq.w  #1,d7
        cmp.w   #SH,d7
        blo     .line
.end:   move.w  #COP_END,(a0)+
        lea     list0,a0
        tst.w   list_buf
        beq.s   .show
        lea     list1,a0
.show:  move.l  a0,VID+VID_COPPER
        eor.w   #1,list_buf
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Adds sprite D0 to those turned off from line D1 (if there is room)
add_cut:
        movem.l d1-d2/a0,-(sp)
        cmp.w   #SH,d1
        bhs.s   .done
        lea     cut_n,a0
        moveq   #0,d2
        move.b  (a0,d1.w),d2
        cmp.w   #4,d2
        bhs.s   .done
        addq.b  #1,(a0,d1.w)
        lsl.w   #2,d1
        add.w   d2,d1
        lea     cut_s,a0
        move.b  d0,(a0,d1.w)
.done:  movem.l (sp)+,d1-d2/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The scenery and the traffic as sprites, far to near
; ════════════════════════════════════════════════════════════════════════

place_sprites:
        movem.l d0-d7/a0-a6,-(sp)
        lea     cut_n,a0                        ; no cuts yet
        moveq   #SH/4-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        ; where each car is: its segment from the camera's (n) and how far into it
        lea     cars,a0
        lea     car_n,a1
        move.l  camz8,d3
        lsr.l   #8,d3
        moveq   #0,d0
        move.w  seg_frac,d0
        sub.l   d0,d3                           ; the start of the camera's segment
        moveq   #CARS-1,d7
.where: move.l  C_Z(a0),d0
        lsr.l   #8,d0
        sub.l   d3,d0
        bpl.s   .wpos
        add.l   #TRACK_LEN,d0
.wpos:  divul.l #SEG_LEN,d1:d0
        cmp.l   #DRAW,d0
        blo.s   .wok
        moveq   #-1,d0
.wok:   move.w  d0,(a1)+
        move.w  d1,(a1)+
        lea     C_SIZE(a0),a0
        dbf     d7,.where
        ; far to near
        moveq   #0,d7                           ; the next sprite
        move.l  #DRAW-1,d6
.seg:   move.l  d6,d0
        lsl.l   #4,d0
        lea     edges,a2
        add.l   d0,a2
        tst.w   E_CLIP(a2)
        bmi     .nextseg
        ; the cars in this segment, between this edge and the next
        tst.w   E_CLIP+E_SIZE(a2)
        bmi.s   .objects
        lea     cars,a0
        lea     car_n,a1
        moveq   #CARS-1,d5
.car:   cmp.w   (a1),d6
        bne.s   .nocar
        bsr     place_car
.nocar: lea     C_SIZE(a0),a0
        addq.l  #4,a1
        dbf     d5,.car
.objects:
        cmp.l   #OBJ_DRAW,d6
        bhs.s   .nextseg
        lea     segfirst,a0
        move.w  E_SEG(a2),d0
        add.w   d0,d0
        move.w  (a0,d0.w),d4
        move.w  2(a0,d0.w),d5
        lea     objects,a4
.obj:   cmp.w   d5,d4
        bhs.s   .nextseg
        move.w  d4,d0
        lsl.w   #3,d0
        lea     (a4,d0.w),a0
        move.w  O_KIND(a0),d0
        move.w  O_X(a0),d1
        ext.l   d1
        move.w  O_FLIP(a0),d2
        move.l  E_S16(a2),d3
        move.w  E_SX(a2),a5
        move.w  E_SY(a2),a6
        bsr     place_thing
        addq.w  #1,d4
        bra.s   .obj
.nextseg:
        subq.l  #1,d6
        bne     .seg
        ; the rest off
        move.w  d7,d0
.off:   cmp.w   last_count,d0
        bhs.s   .offdone
        move.l  d0,d1
        lsl.l   #5,d1
        lea     VID+VID_SPRITE,a0
        clr.w   SPR_CTRL(a0,d1.l)
        addq.w  #1,d0
        bra.s   .off
.offdone:
        move.w  d7,last_count
        movem.l (sp)+,d0-d7/a0-a6
        rts

; A car (A0) of segment D6, between edge A2 and the next: where in it, by A1's fraction
place_car:
        movem.l d0-d6/a5-a6,-(sp)
        moveq   #0,d4
        move.w  2(a1),d4                        ; units into the segment
        lea     E_SIZE(a2),a5                   ; the next edge
        ; s16, sy and sx between the two edges
        move.l  E_S16(a5),d3
        sub.l   E_S16(a2),d3
        muls.l  d4,d3
        divs.l  #SEG_LEN,d3
        add.l   E_S16(a2),d3
        move.w  E_SY(a5),d0
        sub.w   E_SY(a2),d0
        muls.w  d4,d0
        divs.w  #SEG_LEN,d0
        add.w   E_SY(a2),d0
        move.w  d0,a6
        move.w  E_SX(a5),d0
        sub.w   E_SX(a2),d0
        muls.w  d4,d0
        divs.w  #SEG_LEN,d0
        add.w   E_SX(a2),d0
        move.w  d0,a5
        move.w  C_KIND(a0),d0
        move.w  C_X(a0),d1
        ext.l   d1
        moveq   #0,d2
        bsr     place_thing
        movem.l (sp)+,d0-d6/a5-a6
        rts

; Puts a thing of kind D0 at x D1 (units) from the road's middle, as sprite D7 (which moves on):
; D2 = flipped, D3 = s16, A5.w = the road's middle on the screen, A6.w = the road's line, A2 = its edge
place_thing:
        movem.l d0-d6/a0-a1/a3,-(sp)
        lea     kinds,a1
        lsl.w   #4,d0
        add.w   d0,a1
        cmp.w   #SPR_WORLD,d7
        bhs     .done
        ; its scale: world units a pixel × pixels a unit
        moveq   #0,d4
        move.w  K_UNITS(a1),d4
        mulu.l  d3,d4
        cmp.l   #MIN_SCALE,d4
        blo     .done
        cmp.l   #MAX_SCALE,d4
        bhi     .done
        ; across: the middle of it on the screen
        muls.l  d3,d1
        swap    d1
        ext.l   d1
        move.w  a5,d0
        ext.l   d0
        add.l   d0,d1                           ; x, pixels
        ; its width on the screen, half: off the screen to the sides?
        moveq   #0,d0
        move.w  K_W(a1),d0
        mulu.l  d4,d0
        clr.w   d0
        swap    d0
        lsr.l   #1,d0
        move.l  d1,d5
        add.l   d0,d5
        bmi     .done
        move.l  d1,d5
        sub.l   d0,d5
        cmp.l   #SW,d5
        bge     .done
        ; its foot: the road's line, raised by its height above the road
        moveq   #0,d5
        move.w  K_ELEV(a1),d5
        mulu.l  d3,d5
        swap    d5
        move.w  a6,d6
        sub.w   d5,d6                           ; the foot, a line
        ; its height on the screen; hidden behind a hill altogether?
        moveq   #0,d0
        move.w  K_H(a1),d0
        mulu.l  d4,d0                           ; H · scale, 16.16
        move.l  d0,d5
        swap    d5                              ; whole pixels
        move.w  d6,d3
        sub.w   d5,d3                           ; the top
        cmp.w   E_CLIP(a2),d3
        bge     .done
        tst.w   d6
        bmi     .done
        ; the sprite
        move.l  d7,d5
        lsl.l   #5,d5
        lea     VID+VID_SPRITE,a3
        add.l   d5,a3
        move.l  K_IMAGE(a1),SPR_IMAGE(a3)
        move.w  K_W(a1),SPR_W(a3)
        move.w  K_H(a1),SPR_H(a3)
        move.l  d4,SPR_SCALEX(a3)
        move.l  d4,SPR_SCALEY(a3)
        clr.w   SPR_ANGLE(a3)
        clr.w   SPR_ALPHA(a3)
        ; X = x − W/2, Y = foot − H·scale/2 − H/2 (it is scaled about its middle)
        swap    d1
        clr.w   d1
        moveq   #0,d5
        move.w  K_W(a1),d5
        swap    d5
        lsr.l   #1,d5
        sub.l   d5,d1
        move.l  d1,SPR_X(a3)
        move.w  d6,d1
        swap    d1
        clr.w   d1
        lsr.l   #1,d0
        sub.l   d0,d1
        moveq   #0,d5
        move.w  K_H(a1),d5
        swap    d5
        lsr.l   #1,d5
        sub.l   d5,d1
        move.l  d1,SPR_Y(a3)
        move.w  #PRIO1,d0
        tst.w   d2
        beq.s   .noflip
        or.w    #SPR_FLIPX,d0
.noflip:
        move.w  d0,SPR_CTRL(a3)
        ; its foot behind a hill: off from the hill's line down
        move.w  E_CLIP(a2),d1
        cmp.w   d1,d6
        ble.s   .whole
        move.l  d7,d0
        bsr     add_cut
.whole: addq.w  #1,d7
.done:  movem.l (sp)+,d0-d6/a0-a1/a3
        rts

; The player's car at the bottom, turned as it steers, shaken off the road, spinning when hit
draw_player:
        movem.l d0-d2/a0-a1,-(sp)
        lea     VID+VID_SPRITE+(SPR_PLAYER*VID_SPRITE_SIZE),a1
        lea     sprites+S_PLAYER,a0
        move.w  steer,d0
        beq.s   .pic
        lea     sprites+S_PLAYER_L,a0
        bmi.s   .pic
        lea     sprites+S_PLAYER_R,a0
.pic:   move.l  a0,SPR_IMAGE(a1)
        move.w  #S_PLAYER_W,SPR_W(a1)
        move.w  #S_PLAYER_H,SPR_H(a1)
        move.l  #$14000,SPR_SCALEX(a1)
        move.l  #$14000,SPR_SCALEY(a1)
        move.l  #(SW/2-(S_PLAYER_W/2))<<16,d0
        move.l  #(176-((S_PLAYER_H*5)/8)-(S_PLAYER_H/2))<<16,d1
        tst.b   offroad
        beq.s   .still
        tst.l   speed
        beq.s   .still
        move.l  frame,d2                        ; the rough ground shakes it
        and.w   #2,d2
        swap    d2
        clr.w   d2
        add.l   d2,d1
.still: move.l  d0,SPR_X(a1)
        move.l  d1,SPR_Y(a1)
        moveq   #0,d0
        move.w  crash_t,d0
        beq.s   .angle
        cmp.w   #40,d0                          ; spinning, two turns
        blo.s   .angle0
        sub.w   #40,d0
        mulu.w  #1311,d0
        bra.s   .angle
.angle0:
        moveq   #0,d0
.angle: move.w  d0,SPR_ANGLE(a1)
        move.w  #PRIO2,SPR_CTRL(a1)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The road's atlas: a line for each half-width, the road in its middle
; ════════════════════════════════════════════════════════════════════════

build_atlas:
        movem.l d0-d7/a0-a1,-(sp)
        lea     atlas,a0
        moveq   #0,d7                           ; the half-width
.row:   move.l  a0,a1                           ; the ground
        move.l  #(C_GROUND<<24)|(C_GROUND<<16)|(C_GROUND<<8)|C_GROUND,d0
        move.w  #ROW/4-1,d1
.fill:  move.l  d0,(a1)+
        dbf     d1,.fill
        ; the rumble strips' width: 14 %, at least a pixel
        move.l  d7,d6
        mulu.w  #14,d6
        divu.w  #100,d6
        and.l   #$FFFF,d6
        bne.s   .rw
        moveq   #1,d6
.rw:    ; the ground's lines along the road, every 3/4 of the half-width beyond the strips
        move.l  d7,d5
        mulu.w  #3,d5
        lsr.l   #2,d5                           ; spacing
        cmp.l   #4,d5
        blo.s   .nogrid
        move.l  d7,d4                           ; their width: 1/48 of the half-width, at least 1
        divu.w  #48,d4
        and.l   #$FFFF,d4
        bne.s   .gw
        moveq   #1,d4
.gw:    move.l  d7,d3
        add.l   d6,d3
        move.l  d5,d0
        lsr.l   #1,d0
        add.l   d0,d3                           ; the first, from the middle
.gline: cmp.l   #ATLAS_C,d3
        bhs.s   .nogrid
        move.l  #ATLAS_C,d0
        add.l   d3,d0
        move.l  d4,d1
        moveq   #C_GRID,d2
        bsr     span
        move.l  #ATLAS_C,d0
        sub.l   d3,d0
        sub.l   d4,d0
        addq.l  #1,d0
        bsr     span
        add.l   d5,d3
        bra.s   .gline
.nogrid:
        ; the rumble strips, then the road
        move.l  #ATLAS_C,d0
        sub.l   d7,d0
        sub.l   d6,d0
        move.l  d6,d1
        moveq   #C_RUMBLE,d2
        bsr     span
        move.l  #ATLAS_C,d0
        add.l   d7,d0
        bsr     span
        move.l  #ATLAS_C,d0
        sub.l   d7,d0
        move.l  d7,d1
        add.l   d1,d1
        moveq   #C_ROAD,d2
        bsr     span
        ; two lanes' lines, a third of the way out
        cmp.l   #6,d7
        blo.s   .nolanes
        move.l  d7,d4
        divu.w  #40,d4
        and.l   #$FFFF,d4
        bne.s   .lw
        moveq   #1,d4
.lw:    move.l  d7,d3
        divu.w  #3,d3
        and.l   #$FFFF,d3
        move.l  d4,d1
        moveq   #C_LANE,d2
        move.l  #ATLAS_C,d0
        add.l   d3,d0
        move.l  d4,d5
        lsr.l   #1,d5
        sub.l   d5,d0
        bsr     span
        move.l  #ATLAS_C,d0
        sub.l   d3,d0
        sub.l   d5,d0
        bsr     span
.nolanes:
        lea     ROW(a0),a0
        addq.l  #1,d7
        cmp.l   #ATLAS_ROWS,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a1
        rts

; D1 pixels of colour D2 from x = D0 on the atlas line A0, kept within it
span:   movem.l d0-d1/a1,-(sp)
        tst.l   d0
        bpl.s   .left
        add.l   d0,d1
        moveq   #0,d0
.left:  move.l  d0,a1
        add.l   d1,a1
        cmp.l   #ROW,a1
        bls.s   .right
        move.l  #ROW,d1
        sub.l   d0,d1
.right: tst.l   d1
        ble.s   .done
        lea     (a0,d0.l),a1
        subq.l  #1,d1
.put:   move.b  d2,(a1)+
        dbf     d1,.put
.done:  movem.l (sp)+,d0-d1/a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Text, the title and the HUD, as sprites
; ════════════════════════════════════════════════════════════════════════

; A0 = text, D1 = x << 16 | y (its top left), D2 = the first sprite, D3 = 0 white, 1 yellow,
; D4 = its scale, 16.16 (0 = 1) → D2 = the next sprite
text_at:
        movem.l d0-d1/d3-d7/a0-a4,-(sp)
        tst.l   d4
        bne.s   .scaled
        move.l  #$10000,d4
.scaled:
        lea     font,a2
        tst.w   d3
        beq.s   .white
        lea     FONT_CHARS*63(a2),a2
.white: move.l  d1,d5
        swap    d5
        ext.l   d5
        swap    d5
        clr.w   d5                              ; x, 16.16
        move.w  d1,d6
        ext.l   d6
        swap    d6
        clr.w   d6                              ; y, 16.16
        ; it is scaled about its middle: the top left is the middle less 3.5 and 4.5 pixels
        move.l  d4,d0
        mulu.l  #7,d0
        lsr.l   #1,d0
        add.l   d0,d5
        sub.l   #$38000,d5
        move.l  d4,d0
        mulu.l  #9,d0
        lsr.l   #1,d0
        add.l   d0,d6
        sub.l   #$48000,d6
        move.l  d4,d7                           ; the step: 6 pixels × scale
        mulu.l  #6,d7
        lea     fontmap,a1
.char:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .done
        sub.w   #32,d0
        bmi.s   .space
        move.b  (a1,d0.w),d0
        cmp.b   #255,d0
        beq.s   .space
        and.l   #$FF,d0
        mulu.w  #63,d0
        lea     (a2,d0.l),a3
        move.l  d2,d0
        lsl.l   #5,d0
        lea     VID+VID_SPRITE,a4
        add.l   d0,a4
        move.l  a3,SPR_IMAGE(a4)
        move.l  #(7<<16)|9,SPR_W(a4)
        move.l  d5,SPR_X(a4)
        move.l  d6,SPR_Y(a4)
        move.l  d4,SPR_SCALEX(a4)
        move.l  d4,SPR_SCALEY(a4)
        clr.w   SPR_ANGLE(a4)
        clr.w   SPR_ALPHA(a4)
        move.w  #PRIO3,SPR_CTRL(a4)
        addq.l  #1,d2
.space: add.l   d7,d5
        bra.s   .char
.done:  movem.l (sp)+,d0-d1/d3-d7/a0-a4
        rts

; A0 = text, D1 = its middle x << 16 | y, D2 = the first sprite, D3, D4 as text_at
text_centred:
        movem.l d0-d1/d5/a0,-(sp)
        move.l  a0,d5
.len:   tst.b   (a0)+
        bne.s   .len
        sub.l   d5,a0
        move.l  a0,d0
        subq.l  #1,d0                           ; letters
        mulu.w  #6,d0
        subq.l  #1,d0
        move.l  d4,d5                           ; × the scale, halved
        bne.s   .sc
        move.l  #$10000,d5
.sc:    mulu.l  d5,d0
        lsr.l   #1,d0
        clr.w   d0
        sub.l   d0,d1                           ; the left edge
        move.l  12(sp),a0                       ; the text again
        bsr     text_at
        movem.l (sp)+,d0-d1/d5/a0
        rts

; Sprites D0 to D1 − 1 off
sprites_off:
        movem.l d0/a0,-(sp)
.off:   cmp.w   d1,d0
        bhs.s   .done
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #5,d0
        lea     VID+VID_SPRITE,a0
        clr.w   SPR_CTRL(a0,d0.l)
        move.l  (sp)+,d0
        addq.w  #1,d0
        bra.s   .off
.done:  movem.l (sp)+,d0/a0
        rts

clear_hud:
        move.w  #SPR_HUD,d0
        move.w  #256,d1
        bra.s   sprites_off

clear_messages:
        move.w  #SPR_MSG,d0
        move.w  #SPR_PLAYER,d1
        bra.s   sprites_off

clear_sprites:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.w   SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        clr.w   last_count
        movem.l (sp)+,d0/a0
        rts

; The title: the name, the high score, the keys; "press space" blinks
draw_title:
        movem.l d0-d4/a0-a1,-(sp)
        bsr     clear_messages
        move.w  #SPR_MSG,d2
        ; NEON and DRIVE, two and three pieces of 64, gently bobbing
        moveq   #0,d0
        move.w  title_t,d0
        lsl.w   #2,d0
        bsr     sin256
        asr.l   #6,d0                           ; ±4 pixels
        move.l  d0,d4
        lea     logo_parts(pc),a1
.part:  move.l  (a1)+,d0
        beq.s   .texts
        lea     sprites,a0
        add.l   d0,a0
        move.l  (a1)+,d1                        ; x << 16 | y
        move.l  (a1)+,d3                        ; w << 16 | h
        move.l  d2,d0
        lsl.l   #5,d0
        movem.l a0,-(sp)
        lea     VID+VID_SPRITE,a0
        add.l   d0,a0
        move.l  (sp)+,SPR_IMAGE(a0)
        move.l  d3,SPR_W(a0)
        move.l  d1,d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d1,d0
        add.w   d4,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
        addq.w  #1,d2
        bra.s   .part
.texts: moveq   #0,d3
        moveq   #0,d4
        move.w  title_t,d0
        and.w   #32,d0
        bne.s   .nopress
        lea     txt_press,a0
        move.l  #((SW/2)<<16)|118,d1
        bsr     text_centred
.nopress:
        lea     line_buf,a1                     ; the high score
        lea     txt_hi,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        move.l  hiscore,d0
        moveq   #7,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #1,d3
        move.l  #((SW/2)<<16)|134,d1
        bsr     text_centred
        moveq   #0,d3
        lea     txt_keys,a0
        move.l  #((SW/2)<<16)|150,d1
        bsr     text_centred
        movem.l (sp)+,d0-d4/a0-a1
        rts

; the title's pieces: offset in sprites, x << 16 | y, w << 16 | h
logo_parts:
        dc.l    S_LOGO_A0,((SW/2-64)<<16)|14,(S_LOGO_A0_W<<16)|S_LOGO_A0_H
        dc.l    S_LOGO_A1,((SW/2)<<16)|14,(S_LOGO_A1_W<<16)|S_LOGO_A1_H
        dc.l    S_LOGO_B0,((SW/2-80)<<16)|56,(S_LOGO_B0_W<<16)|S_LOGO_B0_H
        dc.l    S_LOGO_B1,((SW/2-16)<<16)|56,(S_LOGO_B1_W<<16)|S_LOGO_B1_H
        dc.l    S_LOGO_B2,((SW/2+48)<<16)|56,(S_LOGO_B2_W<<16)|S_LOGO_B2_H
        dc.l    0

; The time, the score, the lap and the speed
draw_hud:
        movem.l d0-d4/a0-a1,-(sp)
        bsr     clear_hud
        move.w  #SPR_HUD,d2
        moveq   #0,d3
        moveq   #0,d4
        lea     txt_time,a0
        move.l  #(8<<16)|5,d1
        bsr     text_at
        moveq   #0,d0                           ; the seconds left, big and yellow
        move.w  time_left,d0
        add.l   #59,d0
        divu.w  #60,d0
        and.l   #$FFFF,d0
        lea     line_buf,a1
        moveq   #2,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #1,d3
        move.l  #$20000,d4
        move.l  #(8<<16)|16,d1
        bsr     text_at
        moveq   #0,d3
        moveq   #0,d4
        lea     txt_score,a0
        move.l  #((SW-50)<<16)|5,d1
        bsr     text_at
        lea     line_buf,a1
        move.l  score,d0
        moveq   #7,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #((SW-50)<<16)|16,d1
        bsr     text_at
        lea     line_buf,a1                     ; the lap
        lea     txt_lap,a0
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        moveq   #0,d0
        move.w  lap,d0
        bne.s   .lapok
        moveq   #1,d0
.lapok: moveq   #1,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #((SW/2)<<16)|5,d1
        bsr     text_centred
        ; the speed: km/h, 290 at the top
        move.l  speed,d0
        lsr.l   #8,d0
        mulu.w  #29,d0
        divu.w  #20,d0
        and.l   #$FFFF,d0
        lea     line_buf,a1
        moveq   #3,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #1,d3
        move.l  #$20000,d4
        move.l  #((SW-72)<<16)|158,d1
        bsr     text_at
        moveq   #0,d3
        moveq   #0,d4
        lea     txt_kmh,a0
        move.l  #((SW-34)<<16)|167,d1
        bsr     text_at
        movem.l (sp)+,d0-d4/a0-a1
        rts

; The messages in the middle: a big line and a small one under it, while msg_t lasts
draw_messages:
        movem.l d0-d4/a0,-(sp)
        bsr     clear_messages
        tst.w   msg_t
        beq.s   .done
        subq.w  #1,msg_t
        move.w  #SPR_MSG,d2
        move.l  msg_big,d0
        beq.s   .small
        move.l  d0,a0
        moveq   #1,d3
        move.l  #$30000,d4
        move.l  #((SW/2)<<16)|46,d1
        bsr     text_centred
.small: move.l  msg_small,d0
        beq.s   .done
        move.l  d0,a0
        cmp.l   #txt_final,a0
        beq.s   .score
        cmp.l   #txt_newhi,a0
        bne.s   .text
.score: lea     line_buf,a1                     ; with the score after it
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        move.l  score,d0
        moveq   #7,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
.text:  moveq   #0,d3
        moveq   #0,d4
        move.l  #((SW/2)<<16)|78,d1
        bsr     text_centred
.done:  movem.l (sp)+,d0-d4/a0
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        add.l   d1,a1
        move.l  a1,d3
        subq.w  #1,d1
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  d3,a1
        movem.l (sp)+,d0-d3
        rts

; D0 = an angle (0–255 a turn) → D0.l = sin · 256
sin256: movem.l d1,-(sp)
        and.l   #255,d0
        fmove.l d0,fp0
        fmul.d  #0.02454369260617,fp0           ; 2π / 256
        fsin.x  fp0,fp0
        fmul.d  #256.0,fp0
        fmove.l fp0,d0
        movem.l (sp)+,d1
        rts

; ════════════════════════════════════════════════════════════════════════
; Sound: the engine, the tyres, and the effects on voices 24–27
; ════════════════════════════════════════════════════════════════════════

init_engine:
        movem.l d0/a0,-(sp)
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SAW,AUD_WAVE(a0)
        move.l  #(WAVE_SQUARE+1),AUD_OSC2(a0)   ; a square an octave down under it
        move.l  #(-1200)<<16,AUD_OSC2_PITCH(a0)
        move.l  #45<<16,AUD_OSC2_MIX(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #900<<16,AUD_CUTOFF(a0)
        move.l  #35<<16,AUD_RESONANCE(a0)
        move.l  #20<<16,AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #150<<16,AUD_RELEASE(a0)
        clr.l   AUD_VOLUME(a0)
        clr.l   AUD_PAN(a0)
        move.l  #30<<16,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD+(V_TYRES*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #700<<16,AUD_CUTOFF(a0)
        clr.l   AUD_RESONANCE(a0)
        move.l  #20<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #100<<16,AUD_RELEASE(a0)
        clr.l   AUD_VOLUME(a0)
        move.l  #60<<16,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

; Each frame: the engine's note and brightness by the speed (or the revs at the start), quiet
; on the title; the tyres' rumble off the road
update_engine:
        movem.l d0-d2/a0,-(sp)
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        cmp.w   #ST_TITLE,state
        bne.s   .race
        clr.l   AUD_VOLUME(a0)
        lea     AUD+(V_TYRES*AUD_VOICE),a0
        clr.l   AUD_VOLUME(a0)
        bra     .done
.race:  move.l  speed,d0                        ; 0–51200
        lsr.l   #8,d0                           ; 0–200
        moveq   #0,d1
        move.w  rev,d1                          ; revving at the start
        add.l   d1,d0
        move.l  d0,d1
        mulu.w  #(26<<8)/200,d1                 ; 26 semitones up at the top, 8.8
        lsl.l   #8,d1
        add.l   #29<<16,d1
        move.l  d1,AUD_PITCH(a0)
        move.l  d0,d1
        mulu.w  #12,d1
        add.l   #500,d1
        swap    d1
        clr.w   d1
        move.l  d1,AUD_CUTOFF(a0)
        move.l  #7<<16,d1
        btst    #IN_GAS,joy
        beq.s   .vol
        add.l   #3<<16,d1
.vol:   cmp.w   #ST_OVER,state
        bne.s   .setvol
        move.l  speed,d1                        ; fading out with the speed
        mulu.l  #9,d1
.setvol:
        move.l  d1,AUD_VOLUME(a0)
        lea     AUD+(V_TYRES*AUD_VOICE),a0
        moveq   #0,d1
        tst.b   offroad
        beq.s   .tyres
        cmp.w   #ST_PLAY,state
        bne.s   .tyres
        move.l  speed,d1
        lsr.l   #4,d1                           ; up to 3200 → 12 %
        divu.w  #270,d1
        and.l   #$FFFF,d1
        swap    d1
.tyres: move.l  d1,AUD_VOLUME(a0)
.done:  movem.l (sp)+,d0-d2/a0
        rts

; D0 = which: 0 crash, 1 bump, 2 checkpoint, 3 beep, 4 go, 5 overtaken, 6 a tick
sfx:    movem.l d0-d1/a0-a2,-(sp)
        mulu.w  #SFX_SIZE,d0
        lea     sfx_table(pc),a2
        add.l   d0,a2
        move.w  (a2),d0                         ; the voice
        lea     AUD,a0
        move.w  d0,d1
        mulu.w  #AUD_VOICE,d1
        add.l   d1,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        moveq   #0,d1
        move.w  2(a2),d1
        move.l  d1,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  4(a2),AUD_PITCH(a0)
        move.l  12(a2),AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  16(a2),AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        clr.l   AUD_PAN(a0)
        move.l  #20<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     sfx_state,a1                    ; the sweep, frame by frame
        sub.w   #24,d0
        mulu.w  #12,d0
        add.l   d0,a1
        move.l  a0,(a1)
        move.l  8(a2),4(a1)
        move.w  20(a2),8(a1)
        movem.l (sp)+,d0-d1/a0-a2
        rts

update_sfx:
        movem.l d0-d1/a0-a1,-(sp)
        lea     sfx_state,a1
        moveq   #3,d0
.next:  tst.w   8(a1)
        beq.s   .skip
        move.l  (a1),a0
        subq.w  #1,8(a1)
        bne.s   .sweep
        move.l  #CMD_KEYOFF,AUD_CMD(a0)
        bra.s   .skip
.sweep: move.l  4(a1),d1
        add.l   d1,AUD_PITCH(a0)
.skip:  lea     12(a1),a1
        dbf     d0,.next
        movem.l (sp)+,d0-d1/a0-a1
        rts

; voice.w, wave.w, pitch.l (semitones 16.16), sweep.l (a frame), volume.l, decay.l, frames.w
SFX_SIZE        equ     24
sfx_table:
        dc.w    24,WAVE_NOISE
        dc.l    50<<16,-$8000,45<<16,900<<16
        dc.w    50,0                            ; a crash
        dc.w    25,WAVE_SQUARE
        dc.l    40<<16,-$8000,30<<16,180<<16
        dc.w    10,0                            ; a bump
        dc.w    26,WAVE_PULSE
        dc.l    76<<16,$4000,26<<16,600<<16
        dc.w    36,0                            ; a checkpoint
        dc.w    26,WAVE_SINE
        dc.l    69<<16,0,30<<16,250<<16
        dc.w    12,0                            ; a beep
        dc.w    26,WAVE_SINE
        dc.l    81<<16,0,34<<16,600<<16
        dc.w    24,0                            ; go
        dc.w    27,WAVE_TRIANGLE
        dc.l    86<<16,-$10000,14<<16,120<<16
        dc.w    6,0                             ; overtaken
        dc.w    27,WAVE_SQUARE
        dc.l    88<<16,0,10<<16,60<<16
        dc.w    4,0                             ; a tick

; ════════════════════════════════════════════════════════════════════════
; The kinds of thing by the road
; ════════════════════════════════════════════════════════════════════════

kinds:  dc.l    sprites+S_PALM
        dc.w    S_PALM_W,S_PALM_H,36,0,260,0
        dc.l    sprites+S_LAMP
        dc.w    S_LAMP_W,S_LAMP_H,40,0,160,0
        dc.l    sprites+S_SIGN
        dc.w    S_SIGN_W,S_SIGN_H,27,0,640,0
        dc.l    sprites+S_BILLBOARD
        dc.w    S_BILLBOARD_W,S_BILLBOARD_H,38,0,1100,0
        dc.l    sprites+S_PYRAMID
        dc.w    S_PYRAMID_W,S_PYRAMID_H,78,0,0,0
        dc.l    sprites+S_GATEPOST
        dc.w    S_GATEPOST_W,S_GATEPOST_H,40,0,160,0
        dc.l    sprites+S_BANNER
        dc.w    S_BANNER_W,S_BANNER_H,58,1840,0,0
        dc.l    sprites+S_CAR_CYAN
        dc.w    S_CAR_CYAN_W,S_CAR_CYAN_H,19,0,0,0
        dc.l    sprites+S_CAR_YELLOW
        dc.w    S_CAR_YELLOW_W,S_CAR_YELLOW_H,19,0,0,0
        dc.l    sprites+S_CAR_WHITE
        dc.w    S_CAR_WHITE_W,S_CAR_WHITE_H,19,0,0,0
        dc.l    sprites+S_CAR_GREEN
        dc.w    S_CAR_GREEN_W,S_CAR_GREEN_H,19,0,0,0

txt_press:  dc.b    "PRESS SPACE TO DRIVE",0
txt_hi:     dc.b    "HI-SCORE ",0
txt_keys:   dc.b    "ARROWS STEER - Z GAS - X BRAKE",0
txt_time:   dc.b    "TIME",0
txt_score:  dc.b    "SCORE",0
txt_lap:    dc.b    "LAP ",0
txt_kmh:    dc.b    "KM/H",0
txt_3:      dc.b    "3",0
txt_2:      dc.b    "2",0
txt_1:      dc.b    "1",0
txt_go:     dc.b    "GO!",0
txt_check:  dc.b    "CHECKPOINT",0
txt_bonus:  dc.b    "+24 SECONDS",0
txt_timeup: dc.b    "TIME UP",0
txt_final:  dc.b    "SCORE ",0
txt_newhi:  dc.b    "NEW HI-SCORE ",0
        even

        data
palette:    incbin  "palette.bin"
fog:        incbin  "fog.bin"
track:      incbin  "track.bin"
objects:    incbin  "objects.bin"
segfirst:   incbin  "segfirst.bin"
fontmap:    incbin  "fontmap.bin"
        even
font:       incbin  "font.bin"
        even
sprites:    incbin  "sprites.bin"
sky:        incbin  "sky.bin"
song:       incbin  "../music/neon_drive.n68s"
        even

        bss
frame:      ds.l    1
camz8:      ds.l    1                           ; the camera along the road, units × 256
px:         ds.l    1                           ; the car across it, units × 256
speed:      ds.l    1
score:      ds.l    1
hiscore:    ds.l    1
sky_x:      ds.l    1
cam_y:      ds.l    1
cam_x:      ds.l    1
msg_big:    ds.l    1
msg_small:  ds.l    1
state:      ds.w    1
joy:        ds.b    1
joy_new:    ds.b    1
offroad:    ds.b    1
            ds.b    1
title_t:    ds.w    1
count_t:    ds.w    1
over_t:     ds.w    1
time_left:  ds.w    1
bonus:      ds.w    1
lap:        ds.w    1
last_seg:   ds.w    1
player_seg: ds.w    1
cur_curve:  ds.w    1
base_seg:   ds.w    1
seg_frac:   ds.w    1
maxy:       ds.w    1
crash_t:    ds.w    1
bump_t:     ds.w    1
steer:      ds.w    1
rev:        ds.w    1
msg_t:      ds.w    1
list_buf:   ds.w    1
cut_n:      ds.b    SH                          ; sprites cut by hills, by line: how many (up to 4)
cut_s:      ds.b    SH*4                        ; and which
last_count: ds.w    1
sfx_state:  ds.b    4*12
line_buf:   ds.b    64
cars:       ds.b    CARS*C_SIZE
car_n:      ds.l    CARS                        ; segment.w, units into it.w
edges:      ds.b    (DRAW+2)*E_SIZE
rows:       ds.l    SH                          ; each line of road: half-width.w, middle.w
rows_attr:  ds.b    SH
            ds.b    4
list0:      ds.b    16384
list1:      ds.b    16384
atlas:      ds.b    ATLAS_ROWS*ROW
