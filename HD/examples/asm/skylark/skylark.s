; SKYLARK – a small ship over the islands, with the post for nine villages, or through twelve rings against the clock.
;
; The post: fly to the village the arrow is over and throw the bag down (a ring on the ground shows where it would land).
; Then one reads the postcard, and there is another one for somebody else. The day goes by, and the weather changes.
; The rings: the next one is the orange one. The ship keeps itself off the ground and the sea, so nothing is ever hit.
;
;   the arrow keys (or a controller)      turn, climb and dive; the menu can turn up and down round, and so does I
;   Z (A)                                 faster
;   X (B)                                 slower
;   Space (X, Y)                          throws the post down
;   Esc                                   back to the start, and there the end
;
; land.i is the land and what stands on it, day.i the light, the weather and the sky, post.i the post, menu.i the start and all
; the words, tune.i the music. The postcards are in postcards.txt: write your own. The ship is an object from Solid, drawn
; by solid.i: open skylark.n68m there, change it, and fly it (its nose is to be at the far end, away from you).
;
; Three pages: one is shown, one is drawn and one is cleared by the blitter meanwhile. The colour behind it all is another on
; every line, by the line list: the sky down to the horizon and the sea from there on, so neither is drawn.
;
; Build:  python3 tools/assets/examples/asm/skylark/make_assets.py        (the data, already made)
;         rmac -p -m68040 -i../../../../sdk -o skylark.n68 skylark.s

        include "nova68.i"

SW              equ     640
SH              equ     360
ABOVE           equ     180                     ; lines a page has above and below what is seen: solid.i draws there when
BELOW           equ     130                     ;   something is only partly on the screen
PAGE            equ     SW*(ABOVE+SH+BELOW)
OBJECT_H        equ     480                     ; solid.i's window: as wide, and its middle is at the horizon
SHIP_COLOURS    equ     176                     ; the ship's colours, …
SHIP_USED       equ     64
RING_COLOURS    equ     248                     ; … and the rings': four for the next one and four for those after it

SUN_AT          equ     $2222                   ; 48 degrees to the left of north
SUN_UP          equ     44                      ; pixels above the horizon

RINGS           equ     12
RING_R          equ     4700                    ; so near its middle is through it
RING_OUT        equ     5000                    ; how large it is, outside …
RING_IN         equ     4250                    ; … and inside, and half as deep as this
RING_DEEP       equ     420
SEGMENTS        equ     16
ASIDE           equ     $0B000000               ; 2³² once round
BEHIND          equ     12000                   ; the camera from the ship
OVER            equ     2600
FLOOR           equ     1100                    ; the ship from the ground at least
CEILING         equ     46000
CRUISE          equ     950                     ; a frame
FAST            equ     1700
SLOW            equ     520
ROLL_MOST       equ     8800                    ; 48 degrees
PITCH_MOST      equ     4300                    ; 24

HUD             equ     VID_TILE                ; the tile layer with the words
HUD_W           equ     40
HUD_Y           equ     10

V_ENGINE        equ     20                      ; the voices
V_WIND          equ     21
V_RAIN          equ     22
V_WHOOSH        equ     23
V_BELL          equ     24                      ; … and the three after it
V_TICK          equ     28

        text
start:  lea     VID,a5
        clr.w   VID_CTRL(a5)
        move.w  #1,VID_MODE(a5)                 ; 640 × 360, a byte a pixel
        clr.l   VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        lea     colours,a0
        lea     VID_PALETTE(a5),a1
        move.w  #256-1,d0
.colour:
        move.l  (a0)+,(a1)+
        dbf     d0,.colour
        bsr     land_init
        bsr     objects_init
        tst.l   d0
        beq     quit
        bsr     day_init
        bsr     settings_load
        bsr     post_init
        bsr     words_init
        bsr     sound_init
        bsr     tune_init
        lea     pages+(ABOVE*SW),a0             ; the three pages
        lea     shown,a1
        moveq   #3-1,d0
.page:  move.l  a0,(a1)+
        add.l   #PAGE,a0
        dbf     d0,.page
        bsr     begin
        bsr     over_a_village
        bsr     to_title
        bsr     day_now
        rom     ROM_WAITVBL
        move.l  d0,last_vbl

frame:  bsr     controls
        tst.w   leaving
        bne     quit
        bsr     fly
        bsr     post
        bsr     camera
        bsr     day
        bsr     lines_list
        move.l  drawn,page
        bsr     far_off
        bsr     far_ring
        bsr     land
        bsr     shadow
        bsr     sight
        bsr     bag
        bsr     ship
        bsr     pointer
        bsr     rain
        bsr     card
        bsr     name_out
        bsr     words
        bsr     sound
        bsr     tune
        move.l  SYS+SYS_IDLE_COUNT,d2
        rom     ROM_WAITVBL
        move.l  d0,d1                           ; (more than one since last time: a frame was missed)
        sub.l   last_vbl,d1
        move.l  d0,last_vbl
        subq.l  #1,d1
        add.l   d1,missed
        move.l  SYS+SYS_IDLE_COUNT,d0
        sub.l   d2,d0
        move.l  d0,idle
        lea     reach,a0                        ; how far one sees: less at once if a frame was missed, or almost, …
        tst.l   d1
        bne.s   .less
        cmp.l   #100000,d0
        blo.s   .less
        cmp.l   #240000,d0                      ; … and more again when there has been time for it for a while
        blo.s   .same
        addq.w  #1,calm
        cmp.w   #20,calm
        blo.s   .seen
        move.l  reach_most,d0
        cmp.l   (a0),d0
        beq.s   .same
        blo.s   .hazy
        addq.l  #1,(a0)
        bra.s   .same
.hazy:  subq.l  #1,(a0)                         ; (the weather is such that one does not see so far)
        bra.s   .same
.less:  cmp.l   #REACH_LEAST,(a0)
        bls.s   .same
        subq.l  #1,(a0)
.same:  clr.w   calm
.seen:
        addq.l  #1,clock
        bsr     turn_pages
        bra     frame

quit:   bsr     sprites_off
        bsr     tune_off
        lea     VID,a5
        clr.w   VID_CTRL(a5)
        clr.w   HUD+TL_CTRL(a5)
        clr.w   HUD+VID_TILE_SIZE+TL_CTRL(a5)
        clr.l   AUD+(V_ENGINE*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_WIND*AUD_VOICE)+AUD_VOLUME
        move.l  #CMD_CUT,AUD+(V_ENGINE*AUD_VOICE)+AUD_CMD
        move.l  #CMD_CUT,AUD+(V_WIND*AUD_VOICE)+AUD_CMD
        move.l  #CMD_CUT,AUD+(V_RAIN*AUD_VOICE)+AUD_CMD
        moveq   #0,d1
        rom     ROM_EXIT

; The page just drawn is shown, the one cleared meanwhile is drawn next, and the one that was shown is cleared
turn_pages:
        movem.l shown,d0-d2                     ; shown, drawn, cleared
        move.l  d1,shown
        move.l  d2,drawn
        move.l  d0,cleared
        lea     VID,a5
        move.l  d1,VID_BITMAP(a5)
        move.l  list_drawn,d1                   ; each picture with its own colours down the lines
        move.l  list_shown,list_drawn
        move.l  d1,list_shown
        move.l  d1,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        lea     BLT,a1                          ; three bytes a pixel: a third of the time
.busy:  btst    #0,BLT_CMD+3(a1)
        bne.s   .busy
        move.l  d0,BLT_DST(a1)
        move.l  #3072,BLT_DST_STRIDE(a1)
        move.w  #1024,BLT_W(a1)
        move.w  #(SW*SH)/3072,BLT_H(a1)
        move.w  #BLT_RGB888,BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        clr.l   BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
        rts

; ── The start ──────────────────────────────────────────────────────────────────

; When the program starts: on the way in over one of the villages
over_a_village:
        bsr     random
        and.l   #$FFFF,d0
        divu.w  #VILLAGES,d0
        swap    d0
        move.w  d0,auto_to
        lsl.w   #4,d0
        lea     villages,a0
        movem.l (a0,d0.w),d0-d2
        move.l  d0,pos_x
        move.l  d1,pos_y
        add.l   #5200,d2
        move.l  d2,pos_z
        move.l  d2,last_z
        move.l  d2,cam_z
        rts

; Behind the first ring, on the way to it
begin:  clr.w   next_ring
        move.l  #16,reach
        clr.l   taken
        lea     course,a0
        moveq   #0,d0
        move.w  12(a0),d0
        swap    d0
        move.l  d0,yaw
        move.l  d0,cam_yaw
        clr.l   look_aside
        bsr     way
        fmove.d way_sin,fp0                     ; three tiles before it
        fmul.l  #3*TILE,fp0
        fmove.l fp0,d0
        add.l   (a0),d0
        and.l   #(MAP*TILE)-1,d0
        move.l  d0,pos_x
        fmove.d way_cos,fp0
        fmul.l  #-3*TILE,fp0
        fmove.l fp0,d1
        add.l   4(a0),d1
        and.l   #(MAP*TILE)-1,d1
        move.l  d1,pos_y
        move.l  8(a0),pos_z
        clr.l   roll
        clr.l   pitch
        clr.l   cam_pitch
        move.l  #CRUISE<<8,speed
        move.l  8(a0),d0
        add.l   #OVER,d0
        move.l  d0,cam_z
        move.l  #list_1,list_shown
        move.l  #list_2,list_drawn
        bra     put_rings

; The sine and cosine of the angle D0 (its upper word)
way:    move.l  d0,-(sp)
        swap    d0
        ext.l   d0
        fmove.l d0,fp0
        fmul.d  so_angle,fp0
        fcos.x  fp0,fp1
        fsin.x  fp0,fp0
        fmove.d fp0,way_sin
        fmove.d fp1,way_cos
        move.l  (sp)+,d0
        rts

; ── Flying ─────────────────────────────────────────────────────────────────────

fly:    move.w  buttons,d7
        move.w  stick_x,d0                      ; D0 to the right, D1 up is less than 0, −256 … 256
        move.w  stick_y,d1
        ; it leans towards where it is turned, and turns by how much it leans
        muls.w  #-ROLL_MOST,d0
        lsl.l   #8,d0                           ; (of 256, and into the upper word)
        sub.l   roll,d0
        asr.l   #4,d0
        add.l   d0,roll
        move.l  roll,d0
        asr.l   #6,d0
        add.l   d0,yaw
        neg.w   d1                              ; (up is less than 0 on a stick)
        muls.w  #PITCH_MOST,d1
        lsl.l   #8,d1
        ; near the ground it does not dive
        move.l  pos_x,d2
        move.l  pos_y,d3
        bsr     ground
        move.l  pos_z,d3
        sub.l   d2,d3                           ; D3 how high above the ground
        move.l  d2,under
        sub.l   #FLOOR,d3
        bpl.s   .over
        moveq   #0,d3
.over:  cmp.l   #6000,d3
        bhs.s   .free
        neg.l   d3                              ; (the nearer the less, and at last a little up)
        add.l   #1500,d3
        muls.l  #35000,d3
        cmp.l   d3,d1
        bge.s   .free
        move.l  d3,d1
.free:  move.l  #CEILING,d3                     ; and near the ceiling it does not climb
        sub.l   pos_z,d3
        cmp.l   #8000,d3
        bge.s   .low
        muls.l  #35000,d3
        cmp.l   d3,d1
        ble.s   .low
        move.l  d3,d1
.low:   sub.l   pitch,d1
        asr.l   #4,d1
        add.l   d1,pitch
        ; how fast
        move.l  #CRUISE<<8,d0
        btst    #0,d7
        beq.s   .not_fast
        move.l  #FAST<<8,d0
.not_fast:
        btst    #1,d7
        beq.s   .not_slow
        move.l  #SLOW<<8,d0
.not_slow:
        sub.l   speed,d0
        asr.l   #5,d0
        add.l   d0,speed
        ; and on
        move.l  pitch,d0
        bsr     way
        fmove.l speed,fp2
        fmul.d  a_256th,fp2
        fmove.x fp2,fp3
        fmul.x  fp0,fp3                         ; up
        fmove.l fp3,d0
        add.l   d0,pos_z
        fmul.x  fp1,fp2
        fmove.d fp2,forwards
        move.l  yaw,d0
        bsr     way
        fmul.d  forwards,fp0
        fmove.l fp0,d0
        neg.l   d0
        add.l   pos_x,d0
        and.l   #(MAP*TILE)-1,d0
        move.l  d0,pos_x
        fmul.d  forwards,fp1
        fmove.l fp1,d1
        add.l   pos_y,d1
        and.l   #(MAP*TILE)-1,d1
        move.l  d1,pos_y
        ; never into the ground
        move.l  d0,d2
        move.l  d1,d3
        bsr     ground
        move.l  d2,under
        add.l   #FLOOR,d2
        sub.l   pos_z,d2
        ble.s   .above
        move.l  d2,d3
        asr.l   #2,d3
        add.l   d3,pos_z                        ; (softly, but at once if it is much)
        sub.l   d3,d2
        sub.l   #FLOOR*2/3,d2
        ble.s   .above
        add.l   d2,pos_z
.above: cmp.w   #M_RINGS,mode                   ; through the ring?
        bne     .not_yet
        lea     course,a0
        move.w  next_ring,d0
        lsl.w   #4,d0
        lea     (a0,d0.w),a0
        movem.l (a0),d1-d3
        sub.l   pos_x,d1
        sub.l   pos_y,d2
        sub.l   pos_z,d3
        moveq   #11,d4                          ; (the shortest way round the map)
        lsl.l   d4,d1
        asr.l   d4,d1
        lsl.l   d4,d2
        asr.l   d4,d2
        fmove.l d1,fp0
        fmul.x  fp0,fp0
        fmove.l d2,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fmove.l d3,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        fcmp.l  #RING_R*RING_R,fp0
        fbgt    .not_yet
        bsr     bell
        addq.w  #1,next_ring
        cmp.w   #RINGS,next_ring
        blo.s   .more
        clr.w   next_ring                       ; all of them: the time stands, and again
        move.l  taken,d0
        move.l  d0,last_time
        tst.l   best
        beq.s   .best
        cmp.l   best,d0
        bhs.s   .again
.best:  move.l  d0,best
.again: clr.l   taken
        bsr     settings_save
.more:  bsr     put_rings
.not_yet:
        addq.l  #1,taken
        rts

; How high the land is at D2, D3 → D2 (all others kept)
ground: movem.l d0-d1/d3-d7/a0,-(sp)
        moveq   #14,d7
        move.l  d2,d0
        lsr.l   d7,d0
        and.l   #MAP-1,d0
        move.l  d3,d1
        lsr.l   d7,d1
        and.l   #MAP-1,d1
        lsl.l   #8,d1
        add.l   d0,d1
        lea     heights,a0
        lea     (a0,d1.l*2),a0
        and.l   #TILE-1,d2
        and.l   #TILE-1,d3
        move.w  (a0),d0                         ; between the two in the south, and those in the north …
        ext.l   d0
        move.w  2(a0),d1
        ext.l   d1
        sub.l   d0,d1
        muls.l  d2,d1
        asr.l   d7,d1
        add.l   d1,d0
        move.w  WIDE*2(a0),d4
        ext.l   d4
        move.w  WIDE*2+2(a0),d1
        ext.l   d1
        sub.l   d4,d1
        muls.l  d2,d1
        asr.l   d7,d1
        add.l   d1,d4
        sub.l   d0,d4                           ; … and between those
        muls.l  d3,d4
        asr.l   d7,d4
        add.l   d0,d4
        move.l  d4,d2
        movem.l (sp)+,d0-d1/d3-d7/a0
        rts

; The camera follows: behind the ship, a little late in the turns
camera: moveq   #0,d0                           ; (behind the menu it looks to the left of the ship, so that there is room)
        cmp.w   #M_TITLE,mode
        bne.s   .ahead
        move.l  #ASIDE,d0
.ahead: sub.l   look_aside,d0
        asr.l   #5,d0
        add.l   d0,look_aside
        move.l  yaw,d0
        add.l   look_aside,d0
        sub.l   cam_yaw,d0
        asr.l   #4,d0
        add.l   d0,cam_yaw
        move.l  cam_yaw,d0
        sub.l   look_aside,d0
        bsr     way
        move.l  speed,d0                        ; further behind the faster it is
        lsr.l   #8,d0
        add.l   d0,d0
        add.l   #BEHIND-(CRUISE*2),d0
        fmul.l  d0,fp0
        fmove.l fp0,d1
        add.l   pos_x,d1
        and.l   #(MAP*TILE)-1,d1
        move.l  d1,cam_x
        fmul.l  d0,fp1
        fmove.l fp1,d2
        neg.l   d2
        add.l   pos_y,d2
        and.l   #(MAP*TILE)-1,d2
        move.l  d2,cam_y
        move.l  pos_z,d0
        add.l   #OVER,d0
        sub.l   cam_z,d0
        asr.l   #3,d0
        add.l   d0,cam_z
        move.l  d2,d3
        move.l  d1,d2
        bsr     ground
        add.l   #1900,d2                        ; (never under the ground)
        cmp.l   cam_z,d2
        ble.s   .over
        move.l  d2,cam_z
.over:  move.l  pitch,d0                        ; it looks a little up and down with the ship: the horizon is lower and higher
        sub.l   cam_pitch,d0
        asr.l   #4,d0
        add.l   d0,cam_pitch
        move.w  cam_pitch,d0
        muls.w  #64,d0
        divs.w  #PITCH_MOST,d0
        ext.l   d0
        add.l   #134,d0
        move.l  d0,horizon
        rts

; ── The sky and the sea ────────────────────────────────────────────────────────

; Colour 0 on every line: the sky from the horizon up; the sea as far away as it is on that line
lines_list:
        move.l  list_drawn,a0
        lea     sky,a1
        move.l  #VID_PALETTE,d5                 ; D5 the line and the register
        move.l  horizon,d7
        move.l  d7,d6
        subq.w  #1,d6
.sky:   move.l  d5,(a0)+
        move.l  (a1,d6.w*4),(a0)+
        add.l   #$10000,d5
        dbf     d6,.sky
        lea     sky+(256*4),a1
        move.l  cam_z,d1                        ; cam_z · LENS / (lines below the horizon), in eighths of a tile
        mulu.l  #LENS*2,d1
        moveq   #11,d0
        lsr.l   d0,d1
        moveq   #1,d2                           ; (twice the lines, to their middles)
        move.w  #SH,d6
        sub.w   d7,d6
        subq.w  #1,d6
.sea:   move.l  d1,d0
        divu.w  d2,d0
        bvs.s   .far
        cmp.w   #255,d0
        bls.s   .near
.far:   move.w  #255,d0
.near:  move.l  d5,(a0)+
        move.l  (a1,d0.w*4),(a0)+
        add.l   #$10000,d5
        addq.w  #2,d2
        dbf     d6,.sea
        move.l  #COP_END<<16,(a0)+
        clr.l   (a0)+
        rts

; The sun and the clouds, if one looks that way: at the angle D0 → D0 where on the screen, in sixteenths; D1 = 0: nowhere
far_x:  sub.w   cam_yaw,d0
        ext.l   d0
        move.l  d0,d1
        bpl.s   .positive
        neg.l   d1
.positive:
        cmp.l   #8000,d1
        bhs.s   .no
        fmove.l d0,fp0
        fmul.d  so_angle,fp0
        ftan.x  fp0,fp0
        fmul.l  #-LENS*16,fp0
        fmove.l fp0,d0
        add.l   #SW*8,d0
        moveq   #1,d1
        rts
.no:    moveq   #0,d1
        rts

far_off:
        bsr     stars_out
        bsr     sun_or_moon
        beq.s   .clouds
        move.l  d2,-(sp)
        bsr     far_x
        movem.l (sp)+,d2                        ; (the flags are kept)
        beq.s   .clouds
        move.l  horizon,d1
        sub.l   d2,d1
        lsl.l   #4,d1
        move.l  horizon,d3                      ; (what is below the horizon is not seen)
        lsl.l   #4,d3
        lea     round,a0
        lea     shape,a1
        moveq   #16-1,d7
.point: move.w  (a0)+,d2
        ext.l   d2
        add.l   d0,d2
        move.l  d2,(a1)+
        move.w  (a0)+,d2
        ext.l   d2
        add.l   d1,d2
        cmp.l   d3,d2
        ble.s   .up
        move.l  d3,d2
.up:    move.l  d2,(a1)+
        dbf     d7,.point
        moveq   #16,d7
        move.l  #$02020202,a5
        bsr     polygon
.clouds:
        lea     clouds,a4
.cloud: move.w  (a4)+,d0                        ; the way, pixels above the horizon, how wide and high, the colour
        beq.s   .done
        move.l  clock,d1                        ; (they drift)
        lsr.l   #2,d1
        add.w   d1,d0
        movem.w (a4)+,d3-d6
        bsr     far_x
        beq.s   .cloud
        move.l  horizon,d1
        sub.l   d3,d1
        lsl.l   #4,d1
        lsl.l   #4,d4
        lsl.l   #4,d5
        lea     fours,a0
        move.l  (a0,d6.w*4),a5
        lea     shape,a1
        move.l  d0,d2                           ; its left end, along its level foot, its right end, and over its top
        sub.l   d4,d2
        move.l  d2,(a1)+
        move.l  d1,(a1)+
        add.l   d4,d2
        add.l   d4,d2
        move.l  d2,(a1)+
        move.l  d1,(a1)+
        move.l  d4,d3
        lsr.l   #1,d3
        sub.l   d3,d2
        sub.l   d5,d1
        move.l  d2,(a1)+
        move.l  d1,(a1)+
        sub.l   d4,d2
        move.l  d2,(a1)+
        move.l  d5,d3
        lsr.l   #2,d3
        add.l   d3,d1
        move.l  d1,(a1)+
        moveq   #4,d7
        move.l  a4,-(sp)
        bsr     polygon
        move.l  (sp)+,a4
        bra.s   .cloud
.done:  rts

; ── The rings and the ship ─────────────────────────────────────────────────────

; The ship is read from its file, so that one changed in Solid is seen here; if it is not there, as it was made
objects_init:                                   ; → D0 = 0: no
        lea     name_ship,a0
        lea     file,a1
        move.l  #FILE_MOST,d1
        rom     ROM_LOAD
        lea     file,a0
        tst.l   d0
        ble.s   .own
        bsr     so_open
        tst.l   d0
        bne.s   .have
.own:   lea     own_ship,a0
        move.l  #own_ship_end-own_ship,d0
        bsr     so_open
.have:  move.l  d0,ship_object
        beq.s   .no
        move.l  #SW,d0
        move.l  #OBJECT_H,d1
        move.l  #SW,d2
        bsr     so_window
        tst.l   d0
        bne.s   .no
        move.l  #LENS,so_lens
        move.l  #SHIP_COLOURS,d0
        moveq   #SHIP_USED,d1
        bsr     so_palette
        move.w  #-10470,so_lamp                 ; the light: from the sun, low in the north-west
        move.w  #8356,so_lamp+2
        move.w  #9430,so_lamp+4
        move.w  #19,so_gain                     ; (a soft light: much of it from the sky)
        move.l  #12*16384,so_base
        move.l  #SW*OBJECT_H*4,d1               ; how near each pixel is, a second time: every 254th picture they change
        bsr     so_take                         ;   places, and the one not used is cleared a little each time
        move.l  d0,spare_z
        beq.s   .no
        clr.l   spare_at
        moveq   #1,d0
        rts
.no:    moveq   #0,d0
        rts

; The rings on the map: the next one and the two after it stand on their tiles
put_rings:
        movem.l d0-d7/a0-a3,-(sp)
        lea     tile_map,a0
        lea     tiles,a1
        lea     course,a2
        moveq   #0,d7                           ; D7 which
.ring:  movem.l (a2),d0-d1
        moveq   #14,d2
        lsr.l   d2,d0
        and.l   #MAP-1,d0
        lsr.l   d2,d1
        and.l   #MAP-1,d1
        move.l  d1,d3
        lsl.l   #7,d3
        add.l   d0,d3
        move.l  (a0,d3.l*4),d4                  ; what stands there …
        move.w  d7,d5
        sub.w   next_ring,d5
        bpl.s   .round
        add.w   #RINGS,d5
.round: cmp.w   #3,d5
        bhs.s   .put
        cmp.w   #M_RINGS,mode                   ; (none when there is no race)
        bne.s   .put
        move.b  d7,d4                           ; … or the ring
        add.b   #RING,d4
.put:   lsl.l   #8,d1
        add.l   d0,d1
        lea     (a1,d1.l*4),a3
        move.l  d4,(a3)
        move.l  d4,MAP*4(a3)
        add.l   #MAP*WIDE*4,a3
        move.l  d4,(a3)
        move.l  d4,MAP*4(a3)
        lea     16(a2),a2
        addq.w  #1,d7
        cmp.w   #RINGS,d7
        blo.s   .ring
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The next ring when it is further away than there is land to be seen: behind all of it
far_ring:
        cmp.w   #M_RINGS,mode
        bne.s   .no
        bsr     whole_turn
        lea     course,a0
        move.w  next_ring,d7
        move.w  d7,d0
        lsl.w   #4,d0
        lea     (a0,d0.w),a0
        movem.l (a0),d0-d2
        bsr     on_screen
        tst.l   d2
        beq.s   .no
        move.l  reach,d0
        subq.l  #2,d0
        moveq   #14,d1
        lsl.l   d1,d0
        cmp.l   d0,d3
        blt.s   .no
        add.w   #RING,d7
        bra.s   ring_here
.no:    rts

; The ring D7 − RING, when the land has come to its tile: a flat band to the front and one to the back, and its two rims, each
; of flat pieces; those that look away from us are not drawn
ring_here:
        sub.w   #RING,d7
        lea     course,a4
        move.w  d7,d0
        lsl.w   #4,d0
        lea     (a4,d0.w),a4                    ; A4 the ring
        moveq   #0,d6                           ; D6 its colours
        cmp.w   next_ring,d7
        beq.s   .next_one
        moveq   #4,d6
.next_one:
        movem.l (a4),d0-d2                      ; is any of it on the screen?
        bsr     on_screen
        cmp.l   #-RING_OUT,d3
        blt     .no
        cmp.l   #3*RING_OUT,d3
        blt.s   .near
        tst.l   d2
        beq     .no
        fmove.l #LENS*16*RING_OUT,fp0
        fdiv.l  d3,fp0
        fmove.l fp0,d1
        add.l   #SW*8,d1
        sub.l   #SW*8,d0
        bpl.s   .right
        neg.l   d0
.right: cmp.l   d1,d0
        bgt     .no
.near:  move.l  d6,-(sp)
        moveq   #0,d0                           ; its four circles: in front inside and outside, and behind
        move.w  12(a4),d0
        swap    d0
        bsr     way
        lea     circles,a2
        lea     ring_points,a3
        moveq   #4-1,d7
.circle:
        fmove.w (a2)+,fp6                       ; how large, and how far ahead of the middle
        fmove.w (a2)+,fp7
        lea     sines,a1
        moveq   #SEGMENTS-1,d6
.point: fmove.s (a1)+,fp2                       ; to the right …
        fmul.x  fp6,fp2
        fmove.s (a1)+,fp3                       ; … and up
        fmul.x  fp6,fp3
        fmove.l fp3,d2
        add.l   8(a4),d2
        fmove.x fp2,fp0                         ; x: right · cos − ahead · sin
        fmul.d  way_cos,fp0
        fmove.x fp7,fp1
        fmul.d  way_sin,fp1
        fsub.x  fp1,fp0
        fmove.l fp0,d0
        add.l   (a4),d0
        fmul.d  way_sin,fp2                     ; y: right · sin + ahead · cos
        fmove.x fp7,fp1
        fmul.d  way_cos,fp1
        fadd.x  fp1,fp2
        fmove.l fp2,d1
        add.l   4(a4),d1
        bsr     on_screen
        tst.l   d2
        bne.s   .there
        move.l  #$80000000,d0                   ; (too near: what has this corner is not drawn)
.there: move.l  d0,(a3)+
        move.l  d1,(a3)+
        dbf     d6,.point
        dbf     d7,.circle
        move.l  (sp)+,d6
        lea     bands,a4                        ; the bands between two circles: the inner rim, both faces, the outer rim
        moveq   #4-1,d7
.band:  move.w  (a4)+,d0
        lea     ring_points,a2
        lea     (a2,d0.w),a2                    ; A2 one circle, A3 the other
        move.w  (a4)+,d0
        lea     ring_points,a3
        lea     (a3,d0.w),a3
        movem.w (a4)+,d4-d5                     ; its colours: the upper half's and the lower half's
        moveq   #0,d3                           ; D3 which piece
.piece: moveq   #1,d2
        add.w   d3,d2
        and.w   #SEGMENTS-1,d2
        lea     shape,a1
        move.l  (a2,d3.w*8),(a1)+
        move.l  4(a2,d3.w*8),(a1)+
        move.l  (a3,d3.w*8),(a1)+
        move.l  4(a3,d3.w*8),(a1)+
        move.l  (a3,d2.w*8),(a1)+
        move.l  4(a3,d2.w*8),(a1)+
        move.l  (a2,d2.w*8),(a1)+
        move.l  4(a2,d2.w*8),(a1)+
        moveq   #4-1,d1
.seen:  subq.l  #8,a1
        cmp.l   #$80000000,(a1)
        beq.s   .on
        dbf     d1,.seen
        move.l  8(a1),d0                        ; does it look at us?
        sub.l   (a1),d0
        move.l  20(a1),d1
        sub.l   4(a1),d1
        muls.l  d1,d0
        move.l  16(a1),d1
        sub.l   (a1),d1
        move.l  12(a1),d2
        sub.l   4(a1),d2
        muls.l  d2,d1
        cmp.l   d1,d0
        bge     .on
        move.w  d4,d0
        cmp.w   #SEGMENTS/2,d3
        blo.s   .upper
        move.w  d5,d0
.upper: add.w   d6,d0
        lea     fours,a0
        move.l  (a0,d0.w*4),a5
        movem.l d3-d7/a2-a4,-(sp)
        moveq   #4,d7
        bsr     polygon
        movem.l (sp)+,d3-d7/a2-a4
.on:    addq.w  #1,d3
        cmp.w   #SEGMENTS,d3
        blo     .piece
        dbf     d7,.band
.no:    rts

; The object A0 at D0, D1, D2, turned by D3, D4, D5
object: tst.w   objects_ready                   ; the first in this picture?
        bne     .ready
        move.w  #1,objects_ready
        movem.l d0-d7/a0-a1,-(sp)
        cmp.b   #$FF,so_age                     ; the other one, all cleared by now
        bne.s   .same
        cmp.l   #OBJECT_H*SW*4,spare_at
        blo.s   .same
        move.l  so_z,d0
        move.l  spare_z,so_z
        move.l  d0,spare_z
        clr.l   so_age
        clr.l   spare_at
.same:  move.l  page,a0                         ; its middle line at the horizon
        move.l  horizon,d0
        sub.l   #OBJECT_H/2,d0
        muls.l  #SW,d0
        add.l   d0,a0
        bsr     so_frame
        moveq   #0,d0                           ; the camera is where x and y begin
        moveq   #0,d1
        move.l  cam_z,d2
        moveq   #0,d3
        move.w  cam_yaw,d3
        moveq   #0,d4
        moveq   #0,d5
        bsr     so_camera
        movem.l (sp)+,d0-d7/a0-a1
.ready: move.w  d7,-(sp)
        sub.l   cam_x,d0
        sub.l   cam_y,d1
        moveq   #11,d7
        lsl.l   d7,d0
        asr.l   d7,d0
        lsl.l   d7,d1
        asr.l   d7,d1
        bsr     so_draw
        move.w  (sp)+,d7
        rts

ship:   move.l  ship_object,a0
        movem.l pos_x,d0-d2
        moveq   #0,d3
        move.w  yaw,d3
        moveq   #0,d4
        move.w  pitch,d4
        moveq   #0,d5
        move.w  roll,d5
        bsr     object
        clr.w   objects_ready
        ; two lines of the other depths are cleared
        move.l  spare_at,d0
        cmp.l   #OBJECT_H*SW*4,d0
        bhs.s   .clear
        move.l  spare_z,a0
        add.l   d0,a0
        add.l   #SW*2*4,d0
        move.l  d0,spare_at
        move.w  #(SW*2/8)-1,d1
        moveq   #0,d0
.eight: move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        move.l  d0,(a0)+
        dbf     d1,.eight
.clear: rts

; The ship's shadow on the land under it: its nose, its wings' ends and its tail
shadow: move.l  yaw,d0
        bsr     way
        move.l  roll,d0                         ; (its wings look shorter when it leans)
        swap    d0
        ext.l   d0
        fmove.l d0,fp2
        fmul.d  so_angle,fp2
        fcos.x  fp2,fp2
        fmove.d fp2,forwards
        lea     shadow_points,a2
        lea     shape,a3
        moveq   #4-1,d7
.point: fmove.d way_sin,fp0
        fmove.d way_cos,fp1
        fmove.w (a2)+,fp2                       ; to the right
        fmul.d  forwards,fp2
        fmove.w (a2)+,fp3                       ; ahead
        fmove.x fp2,fp4                         ; x: right · cos − ahead · sin
        fmul.x  fp1,fp4
        fmove.x fp3,fp5
        fmul.x  fp0,fp5
        fsub.x  fp5,fp4
        fmove.l fp4,d0
        add.l   pos_x,d0
        fmul.x  fp0,fp2                         ; y: right · sin + ahead · cos
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fmove.l fp2,d1
        add.l   pos_y,d1
        move.l  d0,d2
        move.l  d1,d3
        and.l   #(MAP*TILE)-1,d2
        and.l   #(MAP*TILE)-1,d3
        bsr     ground
        bsr.s   on_screen
        beq.s   .no
        move.l  d0,(a3)+
        move.l  d1,(a3)+
        dbf     d7,.point
        moveq   #4,d7
        bra     polygon_dark
.no:    rts

; The place D0, D1, D2 → D0, D1 on the screen, in sixteenths, D3 how far away and D4 how far to the right; D2 = 0: too near
; or behind (D5, FP0–FP5 lost)
on_screen:
        sub.l   cam_x,d0
        sub.l   cam_y,d1
        moveq   #11,d5
        lsl.l   d5,d0
        asr.l   d5,d0
        lsl.l   d5,d1
        asr.l   d5,d1
        fmove.l d0,fp0
        fmove.l d1,fp1
        fmove.x fp1,fp2                         ; away: y · cos − x · sin
        fmul.d  cam_cos,fp2
        fmove.x fp0,fp3
        fmul.d  cam_sin,fp3
        fsub.x  fp3,fp2
        fmul.d  cam_cos,fp0                     ; to the right: x · cos + y · sin
        fmul.d  cam_sin,fp1
        fadd.x  fp1,fp0
        fmove.l fp2,d3
        fmove.l fp0,d4
        cmp.l   #CUT,d3
        blt.s   .no
        fmove.l #LENS*16,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fmove.l fp0,d0
        cmp.l   #20000,d0
        bgt.s   .no
        cmp.l   #-20000,d0
        blt.s   .no
        add.l   #SW*8,d0
        move.l  cam_z,d1
        sub.l   d2,d1
        fmul.l  d1,fp3
        fmove.l fp3,d1
        move.l  horizon,d2
        lsl.l   #4,d2
        add.l   d2,d1
        moveq   #1,d2
        rts
.no:    moveq   #0,d2
        rts

; The way to the next ring, or to the village: a small arrow over it, or at the side of the screen it is to
pointer:
        cmp.w   #M_TITLE,mode
        beq     .none
        cmp.w   #M_POST,mode
        bne.s   .ring
        movem.l goal,d0-d2
        bra.s   .there
.ring:  lea     course,a0
        move.w  next_ring,d0
        lsl.w   #4,d0
        lea     (a0,d0.w),a0
        movem.l (a0),d0-d2
        add.l   #6000,d2
.there: bsr     on_screen
        beq.s   .aside
        cmp.l   #24*16,d0
        blt.s   .aside
        cmp.l   #(SW-24)*16,d0
        bgt.s   .aside
        cmp.l   #40*16,d1
        bge.s   .low
        move.l  #40*16,d1
.low:   cmp.l   #(SH-30)*16,d1
        ble.s   .high
        move.l  #(SH-30)*16,d1
.high:  move.l  clock,d2                        ; (it nods)
        and.l   #31,d2
        cmp.w   #16,d2
        blo.s   .up
        neg.w   d2
        add.w   #31,d2
.up:    lsl.l   #2,d2
        sub.l   d2,d1
        lea     arrow_down,a0
        bra.s   .draw
.aside: move.l  #(SH/2)*16,d1
        move.l  #24*16,d0
        lea     arrow_left,a0
        tst.l   d4
        bmi.s   .draw
        move.l  #(SW-24)*16,d0
        lea     arrow_right,a0
.draw:  lea     shape,a1
        moveq   #3-1,d7
.point: move.w  (a0)+,d2
        ext.l   d2
        add.l   d0,d2
        move.l  d2,(a1)+
        move.w  (a0)+,d2
        ext.l   d2
        add.l   d1,d2
        move.l  d2,(a1)+
        dbf     d7,.point
        moveq   #3,d7
        move.l  #$01010101,a5
        bra     polygon
.none:  rts

; ── The words ──────────────────────────────────────────────────────────────────

; The ROM's letters twice as large, with a shadow, as tiles
words_init:
        move.l  ROM_BASE+$10,a0
        lea     letters,a1
        move.w  #128-1,d7
.char:  moveq   #8-1,d6
.row:   move.b  (a0)+,d0
        moveq   #2-1,d5
.twice: move.b  d0,d1
        moveq   #8-1,d4
.pixel: moveq   #0,d2
        add.b   d1,d1
        bcc.s   .off
        moveq   #1,d2
.off:   move.b  d2,(a1)+
        move.b  d2,(a1)+
        dbf     d4,.pixel
        dbf     d5,.twice
        dbf     d6,.row
        dbf     d7,.char
        lea     letters,a0                      ; the shadow: a pixel down and to the right
        move.w  #128-1,d7
.shaded:
        moveq   #15-1,d6
.lines: moveq   #15-1,d5
.each:  cmp.b   #1,(a0)
        bne.s   .none
        tst.b   17(a0)
        bne.s   .none
        move.b  #7,17(a0)
.none:  addq.l  #1,a0
        dbf     d5,.each
        addq.l  #1,a0
        dbf     d6,.lines
        lea     16(a0),a0
        dbf     d7,.shaded
        lea     letters,a0                      ; the same once more, in the colour of what is chosen
        lea     letters+(128*256),a1
        move.w  #(128*256)-1,d7
.again: move.b  (a0)+,d0
        cmp.b   #1,d0
        bne.s   .as_is
        move.b  #240,d0
.as_is: move.b  d0,(a1)+
        dbf     d7,.again
        lea     VID+HUD,a0
        move.l  #hud_map,d0
        moveq   #-HUD_Y,d1
        bsr.s   .layer
        lea     VID+HUD+VID_TILE_SIZE,a0        ; the other one is half a row further down
        move.l  #hud_map_2,d0
        moveq   #-(HUD_Y+8),d1
.layer: move.w  #HUD_W,TL_MAPW(a0)
        move.w  #23,TL_MAPH(a0)
        move.l  d0,TL_MAP(a0)
        move.l  #letters,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        move.l  d1,TL_SCROLLY(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        rts

; ── The sound ──────────────────────────────────────────────────────────────────

sound_init:
        lea     AUD+(V_ENGINE*AUD_VOICE),a0     ; the engine: a soft hum
        lea     engine_sound,a1
        bsr     voice_set
        lea     AUD+(V_WIND*AUD_VOICE),a0       ; the wind
        lea     wind_sound,a1
        bsr     voice_set
        lea     AUD+(V_BELL*AUD_VOICE),a0       ; the bells
        moveq   #4-1,d1
.bell:  lea     bell_sound,a1
        bsr     voice_set
        lea     AUD_VOICE(a0),a0
        dbf     d1,.bell
        lea     AUD+(V_RAIN*AUD_VOICE),a0
        lea     rain_sound,a1
        bsr     voice_set
        lea     AUD+(V_WHOOSH*AUD_VOICE),a0
        lea     whoosh_sound,a1
        bsr     voice_set
        lea     AUD+(V_TICK*AUD_VOICE),a0
        lea     tick_sound,a1
        bsr     voice_set
        move.l  #CMD_KEYON,AUD+(V_RAIN*AUD_VOICE)+AUD_CMD
        move.l  #CMD_KEYON,AUD+(V_ENGINE*AUD_VOICE)+AUD_CMD
        move.l  #CMD_KEYON,AUD+(V_WIND*AUD_VOICE)+AUD_CMD
        rts
sound:  move.l  speed,d0                        ; higher and brighter the faster, and a little when it climbs
        lsr.l   #8,d0
        move.l  d0,d1
        lsl.l   #8,d1
        lsl.l   #2,d1
        add.l   #33<<16,d1
        move.l  pitch,d2
        asr.l   #8,d2
        asr.l   #2,d2
        add.l   d2,d1
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        move.l  d1,AUD_PITCH(a0)
        move.l  d0,d1
        lsr.l   #1,d1
        add.l   #260,d1
        swap    d1
        clr.w   d1
        move.l  d1,AUD_CUTOFF(a0)
        move.l  #11<<16,AUD_VOLUME(a0)
        lea     AUD+(V_WIND*AUD_VOICE),a0
        move.l  d0,d1
        add.l   #200,d1
        swap    d1
        clr.w   d1
        move.l  d1,AUD_CUTOFF(a0)
        mulu.w  #330,d0                         ; (to about 8 %)
        move.l  d0,AUD_VOLUME(a0)
        moveq   #0,d0                           ; the rain (to 9 %)
        move.w  rain_now,d0
        mulu.w  #2304,d0
        move.l  d0,AUD+(V_RAIN*AUD_VOICE)+AUD_VOLUME
        tst.w   whoosh                          ; a bag thrown
        beq.s   .thrown
        cmp.w   #20,whoosh
        bne.s   .falls
        move.l  #CMD_KEYON,AUD+(V_WHOOSH*AUD_VOICE)+AUD_CMD
.falls: subq.w  #1,whoosh
.thrown:
        tst.w   bells                           ; the bells' notes, one after another
        beq.s   .quiet
        subq.w  #1,bells
        move.w  bells,d0
        move.w  d0,d1
        and.w   #7,d1
        bne.s   .quiet
        lsr.w   #3,d0
        moveq   #3,d1
        sub.w   d0,d1                           ; D1 which: 0 … 3
        moveq   #5,d2
        cmp.w   #M_RINGS,mode
        bne.s   .post
        move.w  next_ring,d2                    ; higher from ring to ring
.post:
        add.w   d1,d2
        add.w   d1,d2
        lea     notes,a1
        moveq   #0,d3
        move.b  (a1,d2.w),d3
        swap    d3
        mulu.w  #AUD_VOICE,d1
        lea     AUD+(V_BELL*AUD_VOICE),a0
        add.l   d1,a0
        move.l  d3,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.quiet: rts

bell:   move.w  #(4*8)+1,bells
        rts

; A small sound for a choice
tick:   move.l  #CMD_KEYON,AUD+(V_TICK*AUD_VOICE)+AUD_CMD
        rts

        data
        even
a_256th:        dc.d    0.00390625
colours:        incbin  "colours.bin"
course:         incbin  "course.bin"
round:          dc.w    0,-400, -153,-370, -283,-283, -370,-153, -400,0, -370,153, -283,283, -153,370
                dc.w    0,400, 153,370, 283,283, 370,153, 400,0, 370,-153, 283,-283, 153,-370
clouds:         dc.w    $1500,96,150,9,4,  $1A00,82,90,6,5, $2A80,112,120,8,5, $3300,70,170,7,4,  $4600,104,140,10,5
                dc.w    $5E00,78,110,6,5,  $6A00,120,160,9,5, $8200,88,130,7,5, $9800,108,170,9,5, $A900,72,90,5,5
                dc.w    $BC00,100,150,9,5, $D200,84,120,7,5, $E400,116,140,8,5, $F300,76,160,7,5, $0600,110,100,8,5, 0
circles:        dc.w    RING_IN,-RING_DEEP, RING_OUT,-RING_DEEP, RING_IN,RING_DEEP, RING_OUT,RING_DEEP
; from one circle to another, against the clock from the side it is seen from, and the colours of its upper and lower halves
CIRCLE          equ     SEGMENTS*8
bands:          dc.w    0*CIRCLE,2*CIRCLE,RING_COLOURS+3,RING_COLOURS+1
                dc.w    1*CIRCLE,0*CIRCLE,RING_COLOURS,RING_COLOURS
                dc.w    2*CIRCLE,3*CIRCLE,RING_COLOURS,RING_COLOURS
                dc.w    3*CIRCLE,1*CIRCLE,RING_COLOURS+1,RING_COLOURS+2
sines:
                dc.s    1.00000,0.00000, 0.92388,0.38268, 0.70711,0.70711, 0.38268,0.92388
                dc.s    0.00000,1.00000, -0.38268,0.92388, -0.70711,0.70711, -0.92388,0.38268
                dc.s    -1.00000,0.00000, -0.92388,-0.38268, -0.70711,-0.70711, -0.38268,-0.92388
                dc.s    0.00000,-1.00000, 0.38268,-0.92388, 0.70711,-0.70711, 0.92388,-0.38268
shadow_points:  dc.w    0,1700, -1750,-600, 0,-1300, 1750,-600
arrow_down:     dc.w    0,96, 128,-96, -128,-96
arrow_left:     dc.w    -128,0, 96,160, 96,-160
arrow_right:    dc.w    128,0, -96,-160, -96,160
engine_sound:   dc.w    AUD_WAVE
                dc.l    WAVE_TRIANGLE
                dc.w    AUD_OSC2
                dc.l    WAVE_SAW+1
                dc.w    AUD_OSC2_PITCH
                dc.l    7<<16
                dc.w    AUD_OSC2_MIX
                dc.l    40<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_LOW
                dc.w    AUD_RESONANCE
                dc.l    10<<16
                dc.w    AUD_ATTACK
                dc.l    400<<16
                dc.w    AUD_SUSTAIN
                dc.l    100<<16
                dc.w    AUD_RELEASE
                dc.l    200<<16
                dc.w    AUD_VIB_DEPTH
                dc.l    6<<16
                dc.w    AUD_VIB_RATE
                dc.l    5<<16
                dc.w    -1
wind_sound:     dc.w    AUD_WAVE
                dc.l    WAVE_NOISE
                dc.w    AUD_OSC2
                dc.l    0
                dc.w    AUD_FILTER
                dc.l    FILTER_BAND
                dc.w    AUD_RESONANCE
                dc.l    20<<16
                dc.w    AUD_PITCH
                dc.l    72<<16
                dc.w    AUD_ATTACK
                dc.l    600<<16
                dc.w    AUD_SUSTAIN
                dc.l    100<<16
                dc.w    AUD_RELEASE
                dc.l    200<<16
                dc.w    -1
rain_sound:     dc.w    AUD_WAVE
                dc.l    WAVE_NOISE
                dc.w    AUD_OSC2
                dc.l    0
                dc.w    AUD_FILTER
                dc.l    FILTER_BAND
                dc.w    AUD_CUTOFF
                dc.l    3400<<16
                dc.w    AUD_RESONANCE
                dc.l    5<<16
                dc.w    AUD_PITCH
                dc.l    100<<16
                dc.w    AUD_ATTACK
                dc.l    600<<16
                dc.w    AUD_SUSTAIN
                dc.l    100<<16
                dc.w    AUD_VOLUME
                dc.l    0
                dc.w    -1
whoosh_sound:   dc.w    AUD_WAVE
                dc.l    WAVE_NOISE
                dc.w    AUD_OSC2
                dc.l    0
                dc.w    AUD_FILTER
                dc.l    FILTER_BAND
                dc.w    AUD_CUTOFF
                dc.l    1300<<16
                dc.w    AUD_RESONANCE
                dc.l    30<<16
                dc.w    AUD_PITCH
                dc.l    84<<16
                dc.w    AUD_ATTACK
                dc.l    50<<16
                dc.w    AUD_DECAY
                dc.l    420<<16
                dc.w    AUD_SUSTAIN
                dc.l    0
                dc.w    AUD_RELEASE
                dc.l    200<<16
                dc.w    AUD_VOLUME
                dc.l    16<<16
                dc.w    -1
tick_sound:     dc.w    AUD_WAVE
                dc.l    WAVE_TRIANGLE
                dc.w    AUD_OSC2
                dc.l    0
                dc.w    AUD_FILTER
                dc.l    FILTER_OFF
                dc.w    AUD_PITCH
                dc.l    79<<16
                dc.w    AUD_ATTACK
                dc.l    1<<16
                dc.w    AUD_DECAY
                dc.l    120<<16
                dc.w    AUD_SUSTAIN
                dc.l    0
                dc.w    AUD_RELEASE
                dc.l    60<<16
                dc.w    AUD_REVERB_SEND
                dc.l    30<<16
                dc.w    AUD_VOLUME
                dc.l    12<<16
                dc.w    -1
bell_sound:     dc.w    AUD_WAVE
                dc.l    WAVE_SINE
                dc.w    AUD_OSC2
                dc.l    WAVE_SINE+1
                dc.w    AUD_OSC2_PITCH
                dc.l    1902<<16
                dc.w    AUD_OSC2_MIX
                dc.l    22<<16
                dc.w    AUD_FILTER
                dc.l    FILTER_OFF
                dc.w    AUD_ATTACK
                dc.l    2<<16
                dc.w    AUD_DECAY
                dc.l    900<<16
                dc.w    AUD_SUSTAIN
                dc.l    0
                dc.w    AUD_RELEASE
                dc.l    500<<16
                dc.w    AUD_REVERB_SEND
                dc.l    45<<16
                dc.w    AUD_VOLUME
                dc.l    20<<16
                dc.w    -1
notes:          dc.b    62,64,67,69,71,74,76,79,81,83,86,88,91,93,95,98,100,103,105,107
txt_ring:       dc.b    "RING ",0
txt_of:         dc.b    "/12",0
txt_best:       dc.b    "BEST ",0
txt_keys:       dc.b    "ARROWS FLY  Z FASTER  X SLOWER  ESC",0
name_ship:      dc.b    "skylark.n68m",0
                even
own_ship:       incbin  "skylark.n68m"
own_ship_end:
                even

FILE_MOST       equ     262144
LIST            equ     (SH+2)*8

        bss
        even
shown:          ds.l    1                       ; the pages
drawn:          ds.l    1
cleared:        ds.l    1
list_shown:     ds.l    1
list_drawn:     ds.l    1
last_vbl:       ds.l    1
missed:         ds.l    1
idle:           ds.l    1
pos_x:          ds.l    1                       ; the ship
pos_y:          ds.l    1
pos_z:          ds.l    1
yaw:            ds.l    1                       ; its angles: 2³² once round
pitch:          ds.l    1
roll:           ds.l    1
speed:          ds.l    1                       ; 24.8 a frame
under:          ds.l    1                       ; the ground under it
cam_pitch:      ds.l    1
look_aside:     ds.l    1                       ; how far to the left of the ship it looks
taken:          ds.l    1                       ; frames since the first ring
last_time:      ds.l    1
way_sin:        ds.l    2
way_cos:        ds.l    2
forwards:       ds.l    2
next_ring:      ds.w    1
objects_ready:  ds.w    1
bells:          ds.w    1
calm:           ds.w    1
ship_object:    ds.l    1
ring_points:    ds.l    2*4*SEGMENTS
spare_z:        ds.l    1
spare_at:       ds.l    1
list_1:         ds.b    LIST
list_2:         ds.b    LIST
hud_map:        ds.w    HUD_W*23
hud_map_2:      ds.w    HUD_W*23                ; (right after it)
letters:        ds.b    2*128*256
file:           ds.b    FILE_MOST
pages:          ds.b    PAGE*3

        text
        include "menu.i"
        include "post.i"
        include "day.i"
        include "tune.i"
        include "land.i"
        include "solid.i"
