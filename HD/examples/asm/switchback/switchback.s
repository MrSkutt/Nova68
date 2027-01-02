; SWITCHBACK – a race on a road up a mountain and down again, seen from above and behind. The land is in three
; dimensions, so the road climbs, falls and crosses crests: a car slows up the hills and runs away down them, and flies
; where the road drops away under it.
;
;   Z (or A on a controller, or Return)   a race: three laps against five others, from the back of the grid
;   the arrow keys (or a controller)      steer; Up (or Z, A, the right trigger) is the gas, Down (or X, B) the brake
;   Esc                                   back to the title, and there it ends
;
; In a race the little map in the corner is the road from above, north up, with a dot where each car is: yours in a
; white frame.
;
; Under the title the cars go round by themselves, heard from a little way off. The best lap and the best race are kept in switchback.rec (those
; driven with the engine, the tyres and the gravity the game came with). The setup sheet, which changes those and more,
; is opened under the title by the keys that open the other games' (the_code), and kept in switchback.cfg.
;
; ground.i is the land. The road is painted on it afterwards, a strip of flat pieces from one of its places to the next
; (road.bin; map.bin is the little map of it), and then the cars: each a picture of an object from Solid (car.n68m: open it there and change it), made
; at the start by solid.i as it is seen from 128 sides, the others' in their own paint, and put on the page by the
; blitter, as large as it is near, over a shadow. The words are the blitter's too: the ROM writes them where they are
; not seen, a few a frame, since its letters take their time.
;
; Three pages: one is shown, one is drawn and one is cleared by the blitter meanwhile.
;
; Build:  python3 tools/assets/examples/asm/switchback/make_assets.py     (the data, already made)
;         rmac -p -m68040 -i../../../../sdk -o switchback.n68 switchback.s

        include "nova68.i"

SW              equ     320
SH              equ     180
PAGE            equ     SW*SH
LENS            equ     400                     ; what is as far away as this is as many pixels wide as it is
CAM_BACK        equ     9000                    ; the camera: so far behind what it looks at, …
CAM_UP          equ     7000                    ; … so far above it, …
CAM_TILT        equ     -6900                   ; … and looking down at it: 38 degrees
LEAD            equ     900                     ; it looks this far ahead of the car, and further the faster it goes
ROAD_EDGE       equ     70                      ; a place of the road so many pixels outside the screen is not drawn

ROAD_STEP       equ     768                     ; from a place of the road to the next (the generator's STEP)
VERGE           equ     256                     ; so far outside the road's edge the car is on the land alone
HALF            equ     900                     ; the road's half width, …
LINE            equ     80                      ; … its white edges' …
DASH            equ     36                      ; … and half the width of the dashes in its middle
INK_SHADOW      equ     1
INK_LINE        equ     2
INK_WAY         equ     3                       ; and 4
TREE_SIDE       equ     14                      ; a tree whose foot is so many pixels outside the screen's sides, …
TREE_BELOW      equ     34                      ; … or so many below it, is not drawn
INK_TREE        equ     44                      ; the trees' three greens, the darkest first (the generator's TREES)

CARS            equ     6                       ; yours and five others
SPR             equ     64                      ; a car's pictures: so many pixels each way, …
SPR_BITS        equ     6
ANGLES          equ     128                     ; … one for each of so many ways it can be turned
SPR_LENS        equ     613                     ; they are drawn as the game's camera sees a car in front of it, but larger:
SPR_BACK        equ     7952                    ;   from so far behind it …
SPR_UP          equ     7160                    ;   … and above it (10700 away), …
SPR_TILT        equ     -7646                   ;   … looking down at it: 42 degrees
SPR_MID         equ     150                     ; a car's middle is this high above the ground it stands on
SHADOW_WIDE     equ     240                     ; half its shadow's width and length
SHADOW_LONG     equ     480
CAR_COLOURS     equ     64                      ; the car's colours: from here, …
CAR_LIGHTS      equ     8                       ; … each in so many lights, …
CAR_INKS        equ     7*CAR_LIGHTS            ; … seven of them
MAP_LIGHT       equ     6                       ; the light a car's paint is in on the little map
MAP_W           equ     0                       ; map.bin: how wide and high the little map is (pixels), …
MAP_H           equ     2
MAP_UNIT        equ     4                       ; … how many of the world's units a pixel of it is, …
MAP_LEFT        equ     8                       ; … the x of its left edge and the y of its top edge in the world, …
MAP_TOP         equ     12
MAP_PICTURE     equ     16                      ; … and its picture, a byte a pixel (0 is nothing)
STILL           equ     40                      ; a stick is never quite still: so much of it (of 256) is nothing, …
STICK_WHOLE     equ     304                     ; … and the rest all there is (65536 / (256 − STILL), rounded up)
PAINTS          equ     120                     ; the other cars' paint: its first two colours in other hues, from here
SPARE           equ     200                     ; colours nothing is drawn in
GRID_ASIDE      equ     380                     ; on the grid: so far to the left or the right of the road's middle

LAPS_MOST       equ     9
COUNT_FRAMES    equ     60                      ; on the grid: three, two and one are so long each
LOST            equ     2600                    ; a car so far from the road's middle …
LOST_FRAMES     equ     150                     ; … for so many frames is put back on it
BUMP            equ     580                     ; two cars nearer each other than this are against each other
INK_GOLD        equ     5
INK_RED         equ     6
BIG_W           equ     96                      ; the large words are written small here, and made large by the blitter
BIG_H           equ     12
STRIP           equ     12                      ; a line of words is so many rows
SLAB_W          equ     240                     ; what is told in the middle: so wide, and so many rows at most
SLAB_H          equ     4*STRIP
SHEET_W         equ     240                     ; the setup sheet
SHEET_H         equ     172

V_ENGINE        equ     20                      ; the voices: your engine, your tyres, the nearest other car's engine
V_TYRES         equ     21                      ;   and the air, …
V_OTHER         equ     22
V_AIR           equ     23
V_SFX           equ     24                      ; … and four for what happens now and then
SFX_SIZE        equ     24
GEARS           equ     5                       ; an engine's gears, and how much faster each is than the one before
GEAR            equ     38

ST_TITLE        equ     0                       ; the cars go round by themselves under the game's name
ST_SHEET        equ     1                       ; the setup sheet
ST_COUNT        equ     2                       ; on the grid: three, two, one
ST_RACE         equ     3
ST_DONE         equ     4                       ; you are over the line for the last time: how it went

SFX_COUNT       equ     0
SFX_GO          equ     1
SFX_LAP         equ     2
SFX_DONE        equ     3
SFX_BUMP        equ     4
SFX_LAND        equ     5
SFX_TICK        equ     6

OPTIONS         equ     10                      ; the setup sheet: its lines that are kept, a byte each
O_ENGINE        equ     0
O_TYRES         equ     1
O_GRAVITY       equ     2
O_RIVALS        equ     3
O_PACE          equ     4
O_LAPS          equ     5
O_CAMERA        equ     6
O_CATCH         equ     7
O_SOUND         equ     8
O_STICK         equ     9
SET_MAGIC       equ     $53574232               ; "SWB2"
SET_OLD         equ     $53574231               ; "SWB1": one from before the stick's line, …
OPTIONS_OLD     equ     9                       ; … with so many lines
SET_SIZE        equ     16
REC_MAGIC       equ     $53575231               ; "SWR1"
REC_SIZE        equ     12
SHEET_LINES     equ     OPTIONS+2
SHEET_RESET     equ     OPTIONS                 ; its last two lines: as it came, and close it
SHEET_CLOSE     equ     OPTIONS+1
CODE_LEN        equ     7

THRUST          equ     150                     ; what the engine adds to the speed a frame (1/256 a frame) …
BRAKE           equ     300                     ; … and the brake takes off it
GRAVITY         equ     270                     ; what a car in the air falls faster by each frame (1/256 a frame)
TURN            equ     480<<16                 ; how much it turns a frame at most (2³² once round)
HOLD            equ     2597500000              ; … and no more than this through its speed: what the tyres hold

P_X             equ     0                       ; a point on the screen, in sixteenths of a pixel, …
P_Y             equ     4
P_C             equ     8                       ; … and where it is outside: 1 left, 2 right, 4 below, 8 above, 16 not to be used
P_SIZE          equ     12

R_X             equ     0                       ; a place of the road: its middle, …
R_Y             equ     4
R_Z             equ     8
R_LEFT          equ     10                      ; … which way is to its left (x, y: 16384 long), …
R_LIMIT         equ     14                      ; … how fast it can be taken and what is painted there
R_PAINT         equ     15
R_SIZE          equ     16

C_PLACE         equ     0                       ; a car: the road's place it is nearest, …
C_ASIDE         equ     4                       ; … how far to the left of the road's middle it is, …
C_X             equ     8                       ; … where, in 256ths, …
C_Y             equ     12
C_Z             equ     16
C_SPEED         equ     20                      ; … how fast, in 256ths a frame, …
C_RISING        equ     24                      ; … and upwards, …
C_FLOOR         equ     28                      ; … how high the ground under it was the frame before, …
C_HEADING       equ     32                      ; … which way it goes: 2³² once round, against the clock from north, …
C_PITCH         equ     36                      ; … how it leans: 65536 once round, …
C_RISE          equ     40
C_THRUST        equ     44                      ; … its engine, …
C_WHEEL         equ     48                      ; … its steering: −256 to 256, more to the left, …
C_GAS           equ     50
C_BRAKE         equ     52
C_ALOFT         equ     54
C_PACE          equ     56                      ; … how much of what a place can be taken at its driver dares (of 256) …
C_LINE          equ     58                      ; … and how far to the left of the road's middle he aims
NOW_SIZE        equ     60                      ; (so much of it is copied to `now` while it is driven)
C_SHEET         equ     60                      ; its pictures
C_SX            equ     64                      ; where its middle is on the screen, …
C_SY            equ     66
C_SEEN          equ     68                      ; … and how many pixels wide its picture is there (0: it is not seen)
C_WANT          equ     70                      ; the line its driver likes
C_PROGRESS      equ     72                      ; how many of the road's places it has gone since the line (before it: less
C_LAPS          equ     76                      ;   than none), and how many laps
C_RANK          equ     78                      ; first, second …
C_LAP_AT        equ     80                      ; when its lap began, its best lap and its last (frames)
C_BEST          equ     84
C_LAST          equ     88
C_DONE          equ     92                      ; when it was over the line for the last time (0: not yet) …
C_PLACED        equ     96                      ; … and as which
C_AUTO          equ     98                      ; yours drove itself some of this lap
C_SCORE         equ     100
C_LOST          equ     104                     ; how long it has been far from the road
C_SIZE          equ     108

        text
start:  lea     VID,a5
        clr.w   VID_CTRL(a5)
        clr.w   VID_MODE(a5)                    ; 320 × 180, a byte a pixel
        clr.l   VID_MODULO(a5)
        clr.l   VID_SCROLLX(a5)
        lea     colours,a0
        lea     VID_PALETTE(a5),a1
        move.w  #256-1,d0
.colour:
        move.l  (a0)+,(a1)+
        dbf     d0,.colour
        bsr     ground_init
        bsr     settings_load
        bsr     records_load
        bsr     as_set
        bsr     sound_begin
        bsr     cars_make
        tst.l   d0
        bne     quit
        lea     pages,a0                        ; the three pages
        lea     shown,a1
        moveq   #3-1,d0
.page:  move.l  a0,(a1)+
        add.l   #PAGE,a0
        dbf     d0,.page
        bsr     title_new
        rom     ROM_WAITVBL
        move.l  d0,last_vbl

frame:  bsr     controls
        bsr     rules
        tst.w   leaving
        bne     quit
        bsr     cars_drive
        bsr     bumps
        bsr     ranks
        bsr     camera
        move.l  drawn,page
        bsr     patch
        bsr     corners
        bsr     tiles_draw
        bsr     road_draw
        bsr     trees_begin
        move.l  #tree,for_tile
        bsr     tiles_each
        bsr     cars_draw
        bsr     hud
        bsr     sounds
        rom     ROM_WAITVBL
        move.l  d0,d1                           ; (more than one since last time: a frame was missed)
        sub.l   last_vbl,d1
        move.l  d0,last_vbl
        subq.l  #1,d1
        add.l   d1,missed
        bsr     turn_pages
        addq.l  #1,pictures
        bra     frame

quit:   bsr     sound_end
        lea     VID,a5
        clr.w   VID_CTRL(a5)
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
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        lea     BLT,a1                          ; three bytes a pixel: a third of the time
.busy:  btst    #0,BLT_CMD+3(a1)
        bne.s   .busy
        move.l  d0,BLT_DST(a1)
        move.l  #SW*3,BLT_DST_STRIDE(a1)
        move.w  #SW,BLT_W(a1)
        move.w  #SH/3,BLT_H(a1)
        move.w  #BLT_RGB888,BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        clr.l   BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
        rts

; A race from its beginning: the cars two and two before the road's first place, yours the last
begin:  lea     road,a0
        move.l  (a0),d0
        move.l  d0,places
        lsl.l   #4,d0
        add.l   #road+8,d0
        move.l  d0,parts                        ; (where its sixteens are, after its places)
        lea     cars,a4
        moveq   #0,d7                           ; D7 which car
.car:   move.l  a4,a0
        moveq   #(C_SIZE/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        moveq   #0,d6
        move.w  cars_on,d6
        subq.l  #1,d6
        sub.l   d7,d6                           ; D6 its place on the grid, the first in front: yours is last
        bpl.s   .grid
        move.l  d7,d6                           ; (one that is not in the race: where it would be)
.grid:
        move.l  d6,d5
        lsr.l   #1,d5
        add.l   d5,d5
        addq.l  #1,d5                           ; D5 so many places before the line
        move.l  places,d0
        sub.l   d5,d0
        move.l  d0,C_PLACE(a4)
        neg.l   d5
        move.l  d5,C_PROGRESS(a4)
        bsr     there
        move.l  #GRID_ASIDE,d1                  ; to the left or the right of the middle
        btst    #0,d6
        beq.s   .side
        neg.l   d1
.side:  move.w  R_LEFT(a0),d2
        muls.w  d1,d2
        asr.l   #6,d2                           ; (16384 long, and in 256ths)
        move.l  R_X(a0),d0
        lsl.l   #8,d0
        add.l   d2,d0
        move.l  d0,C_X(a4)
        move.w  R_LEFT+2(a0),d2
        muls.w  d1,d2
        asr.l   #6,d2
        move.l  R_Y(a0),d0
        lsl.l   #8,d0
        add.l   d2,d0
        move.l  d0,C_Y(a4)
        move.w  R_Z(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,C_Z(a4)
        move.l  d0,C_FLOOR(a4)
        moveq   #0,d0
        move.w  road+4,d0                       ; the way the road sets out
        swap    d0
        move.l  d0,C_HEADING(a4)
        lea     drivers,a0                      ; how it is driven: the sheet's engine and tyres, and its driver's own
        move.l  set_thrust,d1
        move.w  2(a0,d7.l*8),d0
        mulu.w  set_grip,d0
        lsr.l   #8,d0
        tst.l   d7
        beq.s   .mine
        mulu.w  set_pace,d0                     ; (the others as hard as the sheet has them, in the bends and on the
        lsr.l   #8,d0                           ;   straights)
        mulu.w  set_pace,d1
        lsr.l   #8,d1
.mine:  move.w  d0,C_PACE(a4)
        move.w  (a0,d7.l*8),d0
        ext.l   d0
        add.l   d1,d0
        move.l  d0,C_THRUST(a4)
        move.w  4(a0,d7.l*8),d0
        move.w  d0,C_LINE(a4)
        move.w  d0,C_WANT(a4)
        move.l  d7,d0                           ; its pictures
        mulu.l  #ANGLES*SPR*SPR,d0
        add.l   #sheets,d0
        move.l  d0,C_SHEET(a4)
        lea     C_SIZE(a4),a4
        addq.l  #1,d7
        cmp.l   #CARS,d7
        blo     .car
        lea     cars,a4
        bsr     car_in
        move.l  heading,cam_yaw
        move.l  pos_z,d0
        asr.l   #8,d0
        move.l  d0,level
        clr.w   finished
        clr.w   race_auto
        clr.w   rec_new
        clr.w   msg_time
        clr.l   race_clock
        rts

; The title: they set off at once, yours by itself too
title_new:
        bsr     begin
        move.w  #ST_TITLE,state
        clr.l   clock
        move.w  #1,itself
        rts

; A race: on the grid
race_new:
        bsr     begin
        lea     hud_words,a0                    ; (its figures: none yet)
        move.w  #(2*STRIP*SW/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.w  #ST_COUNT,state
        clr.l   clock
        move.w  robot,itself                    ; (yours is yours, unless it is being tried by itself)
        rts

; What goes on: the title, the setup sheet, the grid, the race and how it went
rules:  addq.l  #1,clock
        move.w  pad_new,d6
        move.w  state,d0
        cmp.w   #ST_SHEET,d0
        beq     sheet
        cmp.w   #ST_TITLE,d0
        bne.s   .racing
        btst    #15,d6                          ; Esc: the game ends
        beq.s   .stays
        move.w  #1,leaving
        rts
.stays: bsr     code_step                       ; the code: the setup sheet
        beq.s   .no_code
        move.w  #ST_SHEET,state
        move.w  #1,sheet_new
        clr.w   sheet_line
        moveq   #SFX_TICK,d0
        bra     sfx
.no_code:
        move.w  d6,d0
        and.w   #PAD_A|PAD_START,d0
        bne     race_new
        rts
.racing:
        btst    #15,d6                          ; Esc: back to the title
        bne     title_new
        cmp.w   #ST_COUNT,d0
        bne.s   .not_grid
        move.l  clock,d0
        cmp.l   #3*COUNT_FRAMES,d0
        bhi.s   .go
        divu.w  #COUNT_FRAMES,d0
        swap    d0
        cmp.w   #1,d0
        bne.s   .done
        moveq   #SFX_COUNT,d0
        bra     sfx
.go:    move.w  #ST_RACE,state
        clr.l   clock
        clr.l   race_clock
        moveq   #SFX_GO,d0
        bra     sfx
.not_grid:
        addq.l  #1,race_clock
        cmp.w   #ST_DONE,d0
        bne.s   .done
        cmp.l   #100,clock                      ; (not at once: the gas is still down)
        blo.s   .done
        move.w  d6,d0
        and.w   #PAD_A|PAD_START,d0
        bne     race_new
        cmp.l   #30*60,clock
        bhs     title_new
.done:  rts

; The car at A4 has gone from the road's place D0 to the one it is at now: how far round it has come, and its laps
gone:   move.l  place,d1
        sub.l   d0,d1
        move.l  places,d2
        lsr.l   #1,d2
        cmp.l   d2,d1
        ble.s   .not_back
        sub.l   places,d1                       ; (back over the line)
.not_back:
        neg.l   d2
        cmp.l   d2,d1
        bge.s   .not_over
        add.l   places,d1                       ; (over the line)
.not_over:
        add.l   C_PROGRESS(a4),d1
        move.l  d1,C_PROGRESS(a4)
        cmp.w   #ST_RACE,state                  ; a lap more? (they are not counted under the title)
        blo     .done
        tst.l   C_DONE(a4)
        bne     .done
        moveq   #0,d0
        move.w  C_LAPS(a4),d0
        addq.l  #1,d0
        mulu.l  places,d0
        addq.l  #1,d0                           ; (the line is painted from the first place to the second)
        cmp.l   d0,d1
        blt     .done
        addq.w  #1,C_LAPS(a4)
        move.l  race_clock,d0
        move.l  d0,d1
        sub.l   C_LAP_AT(a4),d1                 ; D1 the lap's time
        move.l  d0,C_LAP_AT(a4)
        move.l  d1,C_LAST(a4)
        tst.l   C_BEST(a4)
        beq.s   .best
        cmp.l   C_BEST(a4),d1
        bhs.s   .not_best
.best:  move.l  d1,C_BEST(a4)
.not_best:
        cmp.l   #cars,a4
        bne.s   .not_mine
        bsr     lap_mine
.not_mine:
        move.w  C_LAPS(a4),d0
        cmp.w   laps,d0
        blo.s   .done
        move.l  race_clock,C_DONE(a4)           ; over the line for the last time
        addq.w  #1,finished
        move.w  finished,C_PLACED(a4)
        cmp.l   #cars,a4
        bne.s   .done
        bsr     race_mine
.done:  rts

; Yours has gone a lap, in D1 frames: told, and kept if none was quicker
lap_mine:
        movem.l d0-d2/a0-a1,-(sp)
        lea     msg,a1
        lea     txt_lap,a0
        bsr     put
        move.l  d1,d0
        bsr     time_out
        clr.b   (a1)
        move.w  #150,msg_time
        addq.w  #1,msg_serial
        move.w  #INK_LINE,msg_ink
        moveq   #SFX_LAP,d0
        bsr     sfx
        tst.w   C_AUTO(a4)                      ; (not one it drove itself, nor with another engine, tyres or gravity
        bne.s   .not                            ;   than it came with)
        tst.w   fair
        beq.s   .not
        tst.l   rec_lap
        beq.s   .record
        cmp.l   rec_lap,d1
        bhs.s   .not
.record:
        move.l  d1,rec_lap
        move.w  #INK_GOLD,msg_ink
        bset    #0,rec_new+1
        bsr     records_save
.not:   move.w  itself,C_AUTO(a4)
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Yours is over the line for the last time
race_mine:
        move.w  #ST_DONE,state
        clr.l   clock
        moveq   #SFX_DONE,d0
        bsr     sfx
        tst.w   race_auto
        bne.s   .not
        tst.w   fair
        beq.s   .not
        cmp.b   #1,options+O_LAPS               ; (three laps, as it came)
        bne.s   .not
        move.l  C_DONE(a4),d0
        tst.l   rec_race
        beq.s   .record
        cmp.l   rec_race,d0
        bhs.s   .not
.record:
        move.l  d0,rec_race
        bset    #1,rec_new+1
        bsr     records_save
.not:   move.w  #1,itself                       ; and on it goes by itself
        rts

; Who is first, second …: the ones over the line as they came, then the others by how far they have gone
ranks:  lea     cars,a0
        move.w  cars_on,d7
        subq.w  #1,d7
.score: move.l  C_PROGRESS(a0),d0
        tst.l   C_DONE(a0)
        beq.s   .going
        move.l  #$40000000,d0
        moveq   #0,d1
        move.w  C_PLACED(a0),d1
        sub.l   d1,d0
.going: move.l  d0,C_SCORE(a0)
        lea     C_SIZE(a0),a0
        dbf     d7,.score
        lea     cars,a0
        moveq   #0,d6                           ; D6 which car
.rank:  moveq   #1,d5
        lea     cars,a1
        moveq   #0,d4
.other: cmp.l   d4,d6
        beq.s   .next
        move.l  C_SCORE(a1),d0
        cmp.l   C_SCORE(a0),d0
        blt.s   .next
        bgt.s   .ahead
        cmp.l   d6,d4                           ; (as far: the one later in the table, as on the grid)
        bls.s   .next
.ahead: addq.w  #1,d5
.next:  lea     C_SIZE(a1),a1
        addq.l  #1,d4
        cmp.w   cars_on,d4
        blo.s   .other
        move.w  d5,C_RANK(a0)
        lea     C_SIZE(a0),a0
        addq.l  #1,d6
        cmp.w   cars_on,d6
        blo.s   .rank
        rts

; Two cars against each other are pushed apart, and the one that ran into the other gives it some of its speed
bumps:  lea     cars,a0
        moveq   #0,d6
.one:   lea     C_SIZE(a0),a1
        move.l  d6,d5
.two:   addq.l  #1,d5
        cmp.w   cars_on,d5
        bhs     .next
        move.l  C_X(a1),d0
        sub.l   C_X(a0),d0
        asr.l   #8,d0                           ; D0, D1 from the one to the other
        move.l  C_Y(a1),d1
        sub.l   C_Y(a0),d1
        asr.l   #8,d1
        move.l  d0,d2
        bpl.s   .wide
        neg.l   d2
.wide:  cmp.l   #BUMP,d2
        bhs     .apart
        move.l  d1,d2
        bpl.s   .deep
        neg.l   d2
.deep:  cmp.l   #BUMP,d2
        bhs     .apart
        move.l  C_Z(a1),d2                      ; (one that flies over the other does not touch it)
        sub.l   C_Z(a0),d2
        bpl.s   .high
        neg.l   d2
.high:  cmp.l   #300*256,d2
        bhs     .apart
        move.l  d0,d2
        muls.l  d2,d2
        move.l  d1,d3
        muls.l  d3,d3
        add.l   d3,d2
        cmp.l   #BUMP*BUMP,d2
        bhs     .apart
        fmove.l d2,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d2                          ; D2 how far apart
        tst.l   d2
        bne.s   .some
        moveq   #1,d2
        moveq   #1,d0
.some:  move.l  #BUMP,d3
        sub.l   d2,d3                           ; D3 so much too near: each is pushed half of it
        move.l  d0,d4
        muls.l  d3,d4
        asl.l   #7,d4
        divs.l  d2,d4
        move.l  d1,d7
        muls.l  d3,d7
        asl.l   #7,d7
        divs.l  d2,d7
        sub.l   d4,C_X(a0)
        sub.l   d7,C_Y(a0)
        add.l   d4,C_X(a1)
        add.l   d7,C_Y(a1)
        movem.l d0-d1,-(sp)                     ; which of them is behind, the way the first is going?
        move.l  C_HEADING(a0),d0
        bsr     way
        movem.l (sp)+,d0-d1
        fmove.l d1,fp2
        fmul.x  fp1,fp2
        fmove.l d0,fp3
        fmul.x  fp0,fp3
        fsub.x  fp3,fp2                         ; (so far ahead of the first the second is)
        fmove.l fp2,d0
        move.l  a0,a2                           ; A2 the one behind and A3 the one ahead
        move.l  a1,a3
        tst.l   d0
        bpl.s   .behind
        exg     a2,a3
        neg.l   d0
.behind:
        cmp.l   #BUMP/2,d0                      ; side by side they rub, and lose a little
        bhs.s   .into
        move.l  C_SPEED(a0),d0
        asr.l   #8,d0
        sub.l   d0,C_SPEED(a0)
        move.l  C_SPEED(a1),d0
        asr.l   #8,d0
        sub.l   d0,C_SPEED(a1)
        bra.s   .apart
.into:  move.l  C_SPEED(a2),d0
        sub.l   C_SPEED(a3),d0                  ; D0 how much faster
        ble.s   .apart
        move.l  d0,d1
        asr.l   #2,d1
        add.l   d1,C_SPEED(a3)
        sub.l   d1,d0
        sub.l   d0,C_SPEED(a2)
        cmp.l   #cars,a0                        ; (yours is heard)
        bne.s   .apart
        cmp.l   #3*256,d0
        blo.s   .apart
        move.w  #1,bump_mine
.apart: lea     C_SIZE(a1),a1
        bra     .two
.next:  lea     C_SIZE(a0),a0
        addq.l  #1,d6
        move.w  cars_on,d0
        subq.w  #1,d0
        cmp.w   d0,d6
        blo     .one
        rts


; The sine and cosine of the angle D0 (2³² once round) → way_sin and way_cos, and FP0 and FP1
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

; ── The keys ───────────────────────────────────────────────────────────────────

controls:
        lea     INP+INP_PAD,a0
        move.w  PAD_BUTTONS(a0),d7
        clr.w   pad_gas
        clr.w   pad_brake
        moveq   #0,d0
        move.w  PAD_LX(a0),d0                   ; the stick: how far it is turned, of 256, …
        asr.w   #7,d0
        move.w  d0,d2                           ; (D2 which way)
        bpl.s   .positive
        neg.w   d0
.positive:
        sub.w   #STILL,d0
        bpl.s   .turned
        moveq   #0,d0
.turned:
        mulu.w  #STICK_WHOLE,d0
        lsr.l   #8,d0
        tst.w   stick_curve                     ; … as sharply as the sheet has it: gently is little of it near the
        beq.s   .straight                       ;   middle, sharply is all of it before the stick is all the way over
        mulu.w  d0,d0
        lsr.l   #8,d0
.straight:
        mulu.w  stick_gain,d0
        lsr.l   #8,d0
        cmp.l   #256,d0
        bls.s   .whole
        move.l  #256,d0
.whole: tst.w   d2
        bpl.s   .signed
        neg.w   d0
.signed:
        btst    #12,d7
        beq.s   .not_left
        move.w  #-256,d0
.not_left:
        btst    #13,d7
        beq.s   .not_right
        move.w  #256,d0
.not_right:
        neg.w   d0                              ; to the left is more
        move.w  d0,pad_wheel
        move.w  d7,d0
        and.w   #PAD_UP|PAD_A,d0
        bne.s   .gas
        cmp.w   #8000,PAD_RT(a0)
        blt.s   .no_gas
.gas:   move.w  #1,pad_gas
.no_gas:
        move.w  d7,d0
        and.w   #PAD_DOWN|PAD_B,d0
        bne.s   .brake
        cmp.w   #8000,PAD_LT(a0)
        blt.s   .no_brake
.brake: move.w  #1,pad_brake
.no_brake:
        btst    #1,INP+INP_KEYS+5               ; Esc: as a button of its own
        beq.s   .no_esc
        bset    #15,d7
.no_esc:
        move.w  pad_was,d0                      ; and what is pressed just now
        move.w  d7,pad_was
        not.w   d0
        and.w   d7,d0
        move.w  d0,pad_new
        rts

; ── Driving ────────────────────────────────────────────────────────────────────

drive:  bsr     nearest
        bsr     here                            ; A0 the road's place nearest
        move.l  pos_x,d0                        ; how far to the left of its middle
        asr.l   #8,d0
        sub.l   R_X(a0),d0
        move.l  pos_y,d1
        asr.l   #8,d1
        sub.l   R_Y(a0),d1
        move.w  R_LEFT(a0),d2
        ext.l   d2
        muls.l  d0,d2
        move.w  R_LEFT+2(a0),d3
        ext.l   d3
        muls.l  d1,d3
        add.l   d3,d2
        asr.l   #8,d2
        asr.l   #6,d2
        move.l  d2,aside
        move.l  heading,d0
        bsr     way
        bsr     steer
        move.l  speed,d1                        ; how much it turns: more the faster, up to a most, and no more than
        bpl.s   .ahead                          ;   the tyres hold
        neg.l   d1
.ahead: asr.l   #8,d1
        move.l  #TURN,d2
        cmp.l   #48,d1
        bhs.s   .most
        move.l  #TURN/48,d2
        mulu.l  d1,d2
        bra.s   .held
.most:  move.l  hold,d2                         ; (all it can turn, until the tyres hold no more)
        divu.l  d1,d2
        cmp.l   #TURN,d2
        bls.s   .held
        move.l  #TURN,d2
.held:  asr.l   #8,d2
        move.w  wheel,d3
        ext.l   d3
        muls.l  d3,d2
        tst.l   speed
        bpl.s   .forwards
        neg.l   d2
.forwards:
        tst.w   aloft
        bne.s   .no_turn
        add.l   d2,heading
.no_turn:
        move.l  heading,d0
        bsr     way
        move.l  #300,d0                         ; how much the ground rises from behind it to ahead of it
        moveq   #0,d1
        bsr     ground_at
        move.l  d2,d4
        move.l  #-300,d0
        bsr     ground_at
        sub.l   d2,d4
        move.l  d4,rise
        move.l  speed,d0
        tst.w   aloft
        bne     .flies
        tst.w   gas
        beq.s   .no_gas
        add.l   thrust,d0
        move.w  catch,d1                        ; (one far behind you or far ahead: a little more or less of it)
        ext.l   d1
        asr.l   #1,d1
        add.l   d1,d0
.no_gas:
        tst.w   brake
        beq.s   .no_brake
        tst.l   d0
        ble.s   .reverse
        sub.l   #BRAKE,d0
        bpl.s   .no_brake
        moveq   #0,d0
        bra.s   .no_brake
.reverse:
        cmp.l   #-24*256,d0
        ble.s   .no_brake
        sub.l   #60,d0
.no_brake:
        move.l  rise,d1                         ; the hill
        muls.l  #6,d1
        asr.l   #8,d1
        sub.l   d1,d0
        move.l  d0,d1                           ; the air
        asr.l   #8,d1
        sub.l   d1,d0
        move.l  aside,d1                        ; and off the road the ground holds it back
        bpl.s   .left
        neg.l   d1
.left:  cmp.l   #HALF+120,d1
        ble.s   .on_it
        move.l  d0,d1
        asr.l   #7,d1
        sub.l   d1,d0
.on_it: tst.w   gas                             ; it does not roll by itself on what is nearly level
        bne.s   .rolled
        tst.l   d0
        beq.s   .rolled
        bmi.s   .rolls_back
        subq.l  #8,d0
        bpl.s   .rolled
        moveq   #0,d0
        bra.s   .rolled
.rolls_back:
        addq.l  #8,d0
        bmi.s   .rolled
        moveq   #0,d0
        bra.s   .rolled
.flies: move.l  d0,d1
        asr.l   #8,d1
        asr.l   #2,d1
        sub.l   d1,d0
.rolled:
        move.l  d0,speed
        fmove.l d0,fp2                          ; and on it goes
        fmove.x fp2,fp3
        fmul.d  way_sin,fp3
        fmove.l fp3,d0
        sub.l   d0,pos_x
        fmul.d  way_cos,fp2
        fmove.l fp2,d0
        add.l   d0,pos_y
        lea     pos_x,a0                        ; (not off the map)
        bsr     .inside
        lea     pos_y,a0
        bsr     .inside
        moveq   #0,d0                           ; the ground under it
        moveq   #0,d1
        bsr     ground_at
        lsl.l   #4,d2
        move.l  d2,d4                           ; D4 how much the ground rose under it this frame
        sub.l   floor_was,d4
        move.l  d2,floor_was
        move.l  rising,d0                       ; as it would fall …
        sub.l   gravity,d0
        move.l  pos_z,d1
        add.l   d0,d1
        tst.w   aloft
        bne.s   .falls
        move.l  d2,d3
        add.l   #96,d3
        cmp.l   d3,d1
        bgt.s   .off                            ; … and the ground drops away faster: it flies
        move.l  d2,d0
        sub.l   pos_z,d0                        ; it follows the ground
        move.l  d0,rising
        move.l  d2,pos_z
        bra.s   .stands
.off:   move.w  #1,aloft
.falls: cmp.l   d2,d1
        bgt.s   .still
        clr.w   aloft                           ; down again, and on as the ground goes
        cmp.l   #cars,a4                        ; (yours is heard and felt, if it fell fast)
        bne.s   .landed
        cmp.l   #-1400,d0
        bgt.s   .landed
        move.w  #1,land_mine
        move.w  #10,shake
.landed:
        move.l  d2,d1
        move.l  d4,d0
.still: move.l  d0,rising
        move.l  d1,pos_z
.stands:
        tst.w   aloft                           ; it leans as the ground does
        bne.s   .leant
        move.l  rise,d0
        neg.l   d0
        sub.l   pitch,d0
        asr.l   #2,d0
        add.l   d0,pitch
.leant: rts
.inside:
        cmp.l   #4*TILE*256,(a0)
        bge.s   .in_1
        move.l  #4*TILE*256,(a0)
        clr.l   speed
.in_1:  cmp.l   #(MAP-5)*TILE*256,(a0)
        ble.s   .in_2
        move.l  #(MAP-5)*TILE*256,(a0)
        clr.l   speed
.in_2:  rts

; Who drives the car at A4: you do yours, unless it drives itself
steer:  clr.w   catch
        cmp.l   #cars,a4
        bne.s   .other
        tst.w   itself
        bne.s   .robot
        move.w  pad_wheel,wheel
        move.w  pad_gas,gas
        move.w  pad_brake,brake
        rts
.robot: move.w  #1,C_AUTO(a4)
        move.w  #1,race_auto
        bsr     traffic
        bra     chauffeur
.other: tst.w   set_catch                       ; one far ahead of yours waits a little, one far behind hurries
        beq.s   .even
        cmp.w   #ST_RACE,state
        blo.s   .even
        move.l  C_PROGRESS(a4),d0
        sub.l   cars+C_PROGRESS,d0
        moveq   #0,d1
        cmp.l   #4,d0
        ble.s   .not_ahead
        subq.l  #4,d0
        mulu.w  #3,d0
        cmp.l   #44,d0
        ble.s   .waits
        moveq   #44,d0
.waits: neg.l   d0
        move.l  d0,d1
        bra.s   .not_behind
.not_ahead:
        cmp.l   #-4,d0
        bge.s   .not_behind
        neg.l   d0
        subq.l  #4,d0
        add.l   d0,d0
        cmp.l   #20,d0
        ble.s   .hurries
        moveq   #20,d0
.hurries:
        move.l  d0,d1
.not_behind:
        move.w  d1,catch
.even:  bsr     traffic
        bra     chauffeur

; The car driven and the others: one close ahead of it and in its way is gone round, on the side it is not, and not run
; into (way_sin and way_cos are its heading's)
traffic:
        move.w  C_WANT(a4),d6                   ; D6 the line it takes, …
        ext.l   d6
        move.l  #-(HALF-230),a2                 ; … A2 to A3 where it may be: on the road, and beside no car
        move.l  #HALF-230,a3
        clr.w   lift
        lea     cars,a1
        move.w  cars_on,d7
        subq.w  #1,d7
.other: cmp.l   a1,a4
        beq     .next
        move.l  C_X(a1),d0
        sub.l   pos_x,d0
        asr.l   #8,d0
        move.l  C_Y(a1),d1
        sub.l   pos_y,d1
        asr.l   #8,d1
        fmove.l d0,fp2
        fmove.l d1,fp3
        fmove.x fp3,fp4
        fmul.d  way_cos,fp4
        fmove.x fp2,fp5
        fmul.d  way_sin,fp5
        fsub.x  fp5,fp4
        fmove.l fp4,d2                          ; D2 how far ahead of it the other is
        cmp.l   #-760,d2
        blt     .next
        cmp.l   #2400,d2
        bgt     .next
        fmul.d  way_cos,fp2
        fmul.d  way_sin,fp3
        fadd.x  fp3,fp2
        fneg.x  fp2,fp2
        fmove.l fp2,d3                          ; D3 how far to its left
        move.l  d3,d4
        bpl.s   .left
        neg.l   d4
.left:  cmp.l   #760,d2
        bgt.s   .ahead
        cmp.l   #800,d4                         ; one beside it: no nearer
        bgt     .next
        move.l  C_ASIDE(a1),d5
        tst.l   d3
        bmi.s   .on_right
        sub.l   #720,d5
        cmp.l   a3,d5
        bge     .next
        move.l  d5,a3
        bra     .next
.on_right:
        add.l   #720,d5
        cmp.l   a2,d5
        ble     .next
        move.l  d5,a2
        bra     .next
.ahead: cmp.l   #540,d4                         ; one ahead and in its way: round it, where there is more road
        bgt     .next
        move.l  C_ASIDE(a1),d5
        bmi.s   .to_left
        sub.l   #680,d5
        bra.s   .round
.to_left:
        add.l   #680,d5
.round: move.l  d5,d6
        cmp.l   #1100,d2                        ; and not into it
        bgt.s   .next
        cmp.l   #420,d4
        bgt.s   .next
        move.l  speed,d0
        cmp.l   C_SPEED(a1),d0
        ble.s   .next
        move.w  #1,lift
.next:  lea     C_SIZE(a1),a1
        dbf     d7,.other
        cmp.l   a3,d6
        ble.s   .not_left
        move.l  a3,d6
.not_left:
        cmp.l   a2,d6
        bge.s   .not_right
        move.l  a2,d6
.not_right:
        cmp.l   #HALF-230,d6                    ; (and on the road, whoever is beside it)
        ble.s   .on_1
        move.l  #HALF-230,d6
.on_1:  cmp.l   #-(HALF-230),d6
        bge.s   .on_2
        move.l  #-(HALF-230),d6
.on_2:
        move.w  line,d0                         ; to that line little by little
        sub.w   d0,d6
        asr.w   #3,d6
        add.w   d6,d0
        move.w  d0,line
        rts

; A0 the road's place the car is nearest
here:   move.l  place,d0
; … and A0 the place D0
there:  lea     road+8,a0
        lsl.l   #4,d0
        add.l   d0,a0
        rts

; Which of the road's places the car is nearest: one or a few on from last time, or back
nearest:
        moveq   #8-1,d7
.again: move.l  place,d0
        bsr     .far
        move.l  d1,d2                           ; D2 how far it is from where it was nearest
        move.l  place,d0
        addq.l  #1,d0
        cmp.l   places,d0
        blo.s   .next
        moveq   #0,d0
.next:  move.l  d0,d4
        bsr     .far
        cmp.l   d2,d1
        bhs.s   .behind
        move.l  d4,place
        dbf     d7,.again
        rts
.behind:
        move.l  place,d0
        subq.l  #1,d0
        bpl.s   .before
        move.l  places,d0
        subq.l  #1,d0
.before:
        move.l  d0,d4
        bsr     .far
        cmp.l   d2,d1
        bhs.s   .done
        move.l  d4,place
        dbf     d7,.again
.done:  rts
; the place D0 → D1 how far from the car, squared (in sixteens)
.far:   bsr     there
        move.l  pos_x,d1
        asr.l   #8,d1
        sub.l   R_X(a0),d1
        asr.l   #4,d1
        muls.l  d1,d1
        move.l  pos_y,d3
        asr.l   #8,d3
        sub.l   R_Y(a0),d3
        asr.l   #4,d3
        muls.l  d3,d3
        add.l   d3,d1
        rts

; The car by itself: towards a place of the road some way on, and no faster than the road can be taken there
chauffeur:
        move.l  speed,d0
        asr.l   #8,d0
        bpl.s   .forwards
        moveq   #0,d0
.forwards:
        divu.w  #44,d0                          ; (further on the faster it goes, but not so far that it cuts a bend)
        ext.l   d0
        addq.l  #2,d0
        add.l   place,d0
        cmp.l   places,d0
        blo.s   .on
        sub.l   places,d0
.on:    bsr     there
        move.w  line,d2                         ; (so far to the left of its middle, as this driver likes it)
        move.w  R_LEFT(a0),d1
        muls.w  d2,d1
        asr.l   #8,d1
        asr.l   #6,d1
        add.l   R_X(a0),d1
        move.l  pos_x,d0
        asr.l   #8,d0
        sub.l   d0,d1
        fmove.l d1,fp2                          ; FP2, FP3 the way to it
        move.w  R_LEFT+2(a0),d1
        muls.w  d2,d1
        asr.l   #8,d1
        asr.l   #6,d1
        add.l   R_Y(a0),d1
        move.l  pos_y,d0
        asr.l   #8,d0
        sub.l   d0,d1
        fmove.l d1,fp3
        fmove.x fp3,fp4                         ; how far to the left of straight ahead it is: the sine of the angle
        fmul.d  way_sin,fp4
        fneg.x  fp4,fp4
        fmove.x fp2,fp5
        fmul.d  way_cos,fp5
        fsub.x  fp5,fp4
        fmul.x  fp2,fp2
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fdiv.x  fp2,fp4
        fmul.l  #900,fp4
        fmove.l fp4,d0
        cmp.l   #256,d0
        ble.s   .in_1
        move.l  #256,d0
.in_1:  cmp.l   #-256,d0
        bge.s   .in_2
        move.l  #-256,d0
.in_2:  move.w  d0,wheel
        move.l  place,d0
        addq.l  #1,d0
        cmp.l   places,d0
        blo.s   .on_2
        sub.l   places,d0
.on_2:  bsr     there
        moveq   #0,d1
        move.b  R_LIMIT(a0),d1
        move.w  pace,d2                         ; (as much of it as this driver dares)
        add.w   catch,d2
        mulu.w  d2,d1
        clr.w   gas
        clr.w   brake
        move.l  speed,d2
        cmp.l   d2,d1
        bgt.s   .faster
        sub.l   d1,d2
        cmp.l   #3*256,d2
        blt.s   .coasts
        move.w  #1,brake
.coasts:
        rts
.faster:
        tst.w   lift                            ; (not with a car just ahead in the way)
        bne.s   .coasts
        move.w  #1,gas
        rts

; The place D0 ahead of the car and D1 to its left (way_sin and way_cos its heading's) → D0, D1 where that is and D2 how
; high the ground is there, in sixteenths
place_at:
        move.l  d3,-(sp)
        fmove.l d0,fp0
        fmove.l d1,fp1
        fmove.x fp0,fp2                         ; x: −ahead · sin − left · cos
        fmul.d  way_sin,fp2
        fmove.x fp1,fp3
        fmul.d  way_cos,fp3
        fadd.x  fp3,fp2
        fmove.l fp2,d2
        neg.l   d2
        move.l  pos_x,d0
        asr.l   #8,d0
        add.l   d0,d2
        fmul.d  way_cos,fp0                     ; y: ahead · cos − left · sin
        fmul.d  way_sin,fp1
        fsub.x  fp1,fp0
        fmove.l fp0,d3
        move.l  pos_y,d0
        asr.l   #8,d0
        add.l   d0,d3
        move.l  d2,d0
        move.l  d3,d1
        bsr     ground
        move.l  (sp)+,d3
        rts
; … and only how high the car's floor is there, D0 and D1 kept
ground_at:
        movem.l d0-d1,-(sp)
        bsr     floor_at
        movem.l (sp)+,d0-d1
        rts

; The place D0 ahead of the car and D1 to its left → D0, D1 where that is and D2 how high the car's floor is there, in
; sixteenths: on the road the road's own height, which goes evenly from a line across it at one of its places to the line at
; the next, as it is drawn (the land under it has an edge wherever two tiles meet, and a car would leave the ground at
; each); beside the road the land's; and for a little way outside the road's edge something between the two
floor_at:
        movem.l d3-d7/a0-a1,-(sp)
        bsr     place_at
        movem.l d0-d1,-(sp)
        move.l  d2,d6                           ; D6 the land there
        bsr     here
        move.l  a0,a1
        bsr     .along
        move.l  d0,d3                           ; D3 how far past the nearest place's line it is, …
        move.l  d5,d7                           ; … and D7 how far to the left of the road's middle
        move.l  place,d1
        tst.l   d3
        bmi.s   .back
        addq.l  #1,d1                           ; between that place and the next
        cmp.l   places,d1
        blo.s   .next
        moveq   #0,d1
.next:  lsl.l   #4,d1
        lea     road+8,a1
        add.l   d1,a1
        bsr     .along
        neg.l   d0                              ; D0 so far short of the second line, D4 so far past the first
        move.l  d3,d4
        move.w  R_Z(a0),d1
        move.w  R_Z(a1),d2
        bra.s   .mix
.back:  subq.l  #1,d1                           ; between the place before it and it
        bpl.s   .prev
        move.l  places,d1
        subq.l  #1,d1
.prev:  lsl.l   #4,d1
        lea     road+8,a1
        add.l   d1,a1
        bsr     .along
        move.l  d0,d4
        move.l  d3,d0
        neg.l   d0
        move.w  R_Z(a1),d1
        move.w  R_Z(a0),d2
.mix:   ext.l   d1                              ; from D1 high at the first line to D2 high at the second
        ext.l   d2
        sub.l   d1,d2
        asl.l   #4,d1
        asl.l   #4,d2
        tst.l   d4
        ble.s   .from                           ; (before the first: as high as it)
        add.l   d4,d0
        cmp.l   d4,d0
        ble.s   .to                             ; (past the second: as high as that)
        muls.l  d4,d2
        divs.l  d0,d2
.to:    add.l   d2,d1
.from:  tst.l   d7
        bpl.s   .left
        neg.l   d7
.left:  sub.l   #HALF,d7                        ; so far outside the road's edge
        ble.s   .road
        cmp.l   #VERGE,d7
        bge.s   .land
        sub.l   d6,d1
        move.l  #VERGE,d0
        sub.l   d7,d0
        muls.l  d0,d1
        asr.l   #8,d1
        add.l   d6,d1
        bra.s   .road
.land:  move.l  d6,d1
.road:  move.l  d1,d2
        movem.l (sp)+,d0-d1
        movem.l (sp)+,d3-d7/a0-a1
        rts
; the place on the stack and the road's place A1 → D0 how far past the line across the road there it is, D5 how far to the
; left of the road's middle (D1, D2 and D4 lost)
.along: move.l  4(sp),d0
        sub.l   R_X(a1),d0
        move.l  8(sp),d1
        sub.l   R_Y(a1),d1
        move.w  R_LEFT(a1),d2
        ext.l   d2
        move.w  R_LEFT+2(a1),d5
        ext.l   d5
        move.l  d0,d4
        muls.l  d2,d4
        muls.l  d5,d0
        muls.l  d1,d2
        muls.l  d5,d1
        sub.l   d2,d0
        add.l   d1,d4
        move.l  d4,d5
        asr.l   #8,d0
        asr.l   #6,d0
        asr.l   #8,d5
        asr.l   #6,d5
        rts

; ── The camera ─────────────────────────────────────────────────────────────────

; Behind the car and above it, turning after it, and looking a little ahead of it
camera: move.l  heading,d0
        sub.l   cam_yaw,d0
        asr.l   #5,d0
        add.l   d0,cam_yaw
        move.l  pos_z,d0
        asr.l   #8,d0
        sub.l   level,d0
        asr.l   #3,d0
        add.l   d0,level
        move.l  cam_yaw,d0
        bsr     way
        move.l  speed,d0
        bpl.s   .ahead
        moveq   #0,d0
.ahead: asr.l   #5,d0                           ; (eight times its speed)
        add.l   #LEAD,d0
        sub.l   cam_back,d0
        fmove.l d0,fp2
        fmul.x  fp2,fp0
        fmove.l fp0,d0
        neg.l   d0
        move.l  pos_x,d3
        asr.l   #8,d3
        add.l   d3,d0
        fmul.x  fp2,fp1
        fmove.l fp1,d1
        move.l  pos_y,d3
        asr.l   #8,d3
        add.l   d3,d1
        move.l  level,d2
        add.l   cam_up,d2
        move.w  shake,d3                        ; (down hard: shaken)
        beq.s   .steady
        subq.w  #1,shake
        ext.l   d3
        mulu.w  #22,d3
        btst    #0,shake+1
        beq.s   .shaken
        neg.l   d3
.shaken:
        add.l   d3,d2
.steady:
        moveq   #0,d3
        move.w  cam_yaw,d3
        move.l  #CAM_TILT,d4
        moveq   #0,d5
        bra     so_camera

; ── The road ───────────────────────────────────────────────────────────────────

; Its places that are among the tiles drawn, each with the one before it: the way between them, its edges and its dashes
road_draw:
        movem.l d0-d7/a0-a6,-(sp)
        lea     over,a6
        moveq   #TILE_BITS,d1
        move.l  tile_i0,d0
        lsl.l   d1,d0
        sub.l   #HALF,d0
        move.l  d0,see_x0
        move.l  tile_i1,d0
        addq.l  #1,d0
        lsl.l   d1,d0
        add.l   #HALF,d0
        move.l  d0,see_x1
        move.l  tile_j0,d0
        lsl.l   d1,d0
        sub.l   #HALF,d0
        move.l  d0,see_y0
        move.l  tile_j1,d0
        addq.l  #1,d0
        lsl.l   d1,d0
        add.l   #HALF,d0
        move.l  d0,see_y1
        clr.w   had
        moveq   #0,d6                           ; D6 the place: all of them, and the first once more
.part:  cmp.l   places,d6                       ; sixteen of them at a time: is any of them where the tiles drawn are?
        bhs.s   .place
        move.l  d6,d0
        add.l   parts,d0
        move.l  d0,a0
        move.l  (a0)+,d0
        cmp.l   see_x1,d0
        bgt.s   .none
        move.l  (a0)+,d0
        cmp.l   see_y1,d0
        bgt.s   .none
        move.l  (a0)+,d0
        cmp.l   see_x0,d0
        blt.s   .none
        move.l  (a0)+,d0
        cmp.l   see_y0,d0
        bge.s   .place
.none:  clr.w   had
        add.l   #16,d6
        bra.s   .part
.place: move.l  d6,d0
        cmp.l   places,d0
        blo.s   .in
        moveq   #0,d0
.in:    bsr     there
        move.l  R_X(a0),d0
        cmp.l   see_x0,d0
        blt     .unseen
        cmp.l   see_x1,d0
        bgt     .unseen
        move.l  R_Y(a0),d0
        cmp.l   see_y0,d0
        blt     .unseen
        cmp.l   see_y1,d0
        bgt     .unseen
        move.l  d6,-(sp)
        move.l  a0,-(sp)
        bsr     across_road
        move.w  d0,seen
        beq.s   .first
        tst.w   had
        beq.s   .first
        bsr     stretch
.first: move.l  (sp)+,a0
        move.l  (sp)+,d6
        tst.w   seen
        beq.s   .unseen
        move.b  R_PAINT(a0),painted
        lea     road_this,a1                    ; this place is the one before the next
        lea     road_last,a2
        moveq   #(6*P_SIZE/4)-1,d0
.keep:  move.l  (a1)+,(a2)+
        dbf     d0,.keep
        move.w  #1,had
        bra.s   .next
.unseen:
        clr.w   had
.next:  addq.l  #1,d6
        cmp.l   places,d6
        bhi.s   .all
        moveq   #15,d0
        and.l   d6,d0
        beq     .part                           ; the next sixteen
        bra     .place
.all:   clr.w   cut_sides
        movem.l (sp)+,d0-d7/a0-a6
        rts

; Six points across the road at its place A0 → at road_this: its left edge, the inside of the line there, the dash's two
; sides, the inside of the right line and the right edge; D0 0 if its middle is too far outside the screen for any of it
; to be seen. Its middle and its two edges are put where they are seen; the others are between those on the screen
across_road:
        move.l  R_X(a0),d0
        sub.l   so_eye,d0
        fmove.l d0,fp3
        move.l  R_Y(a0),d0
        sub.l   so_eye+4,d0
        fmove.l d0,fp4
        move.w  R_Z(a0),d0
        ext.l   d0
        sub.l   so_eye+8,d0
        fmove.l d0,fp5
        fmove.x fp3,fp0                         ; its middle: FP0 to the right,
        fmul.d  so_cam,fp0
        fmove.x fp4,fp6
        fmul.d  so_cam+24,fp6
        fadd.x  fp6,fp0
        fmove.x fp5,fp6
        fmul.d  so_cam+48,fp6
        fadd.x  fp6,fp0
        fmove.x fp3,fp1                         ; FP1 up
        fmul.d  so_cam+16,fp1
        fmove.x fp4,fp6
        fmul.d  so_cam+40,fp6
        fadd.x  fp6,fp1
        fmove.x fp5,fp6
        fmul.d  so_cam+64,fp6
        fadd.x  fp6,fp1
        fmove.x fp3,fp2                         ; and FP2 away
        fmul.d  so_cam+8,fp2
        fmul.d  so_cam+32,fp4
        fadd.x  fp4,fp2
        fmul.d  so_cam+56,fp5
        fadd.x  fp5,fp2
        fcmp.l  #NEAR,fp2                       ; is its middle on the screen, or nearly?
        fblt    .unseen
        fmove.d lens_16,fp5
        fdiv.x  fp2,fp5
        fmove.x fp0,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d4
        cmp.l   #(SW/2+ROAD_EDGE)*16,d4
        bgt     .unseen
        cmp.l   #-(SW/2+ROAD_EDGE)*16,d4
        blt     .unseen
        fmove.x fp1,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d5
        cmp.l   #(SH/2+ROAD_EDGE)*16,d5
        bgt     .unseen
        cmp.l   #-(SH/2+ROAD_EDGE)*16,d5
        blt     .unseen
        add.l   #SW*8,d4                        ; D4, D5 its middle on the screen
        neg.l   d5
        add.l   #SH*8,d5
        fmove.w R_LEFT(a0),fp3                  ; a step to its left: to the right, up and away
        fmove.w R_LEFT+2(a0),fp4
        fmove.x fp3,fp6
        fmul.d  so_cam,fp6
        fmove.x fp4,fp7
        fmul.d  so_cam+24,fp7
        fadd.x  fp7,fp6
        fmul.d  half_16384ths,fp6
        fmove.d fp6,left_r
        fmove.x fp3,fp6
        fmul.d  so_cam+16,fp6
        fmove.x fp4,fp7
        fmul.d  so_cam+40,fp7
        fadd.x  fp7,fp6
        fmul.d  half_16384ths,fp6
        fmove.d fp6,left_u
        fmul.d  so_cam+8,fp3
        fmul.d  so_cam+32,fp4
        fadd.x  fp4,fp3
        fmul.d  half_16384ths,fp3               ; (FP3 away, left_r and left_u: from its middle to its left edge)
        lea     road_this,a1
        fmove.x fp2,fp7                         ; its left edge
        fadd.x  fp3,fp7
        fcmp.l  #NEAR,fp7
        fblt    .unseen
        fmove.d lens_16,fp5
        fdiv.x  fp7,fp5
        fmove.x fp0,fp6
        fadd.d  left_r,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d0
        add.l   #SW*8,d0
        fmove.x fp1,fp6
        fadd.d  left_u,fp6
        fmul.x  fp5,fp6
        fmove.l fp6,d1
        neg.l   d1
        add.l   #SH*8,d1
        bsr     coded
        move.l  d0,(a1)
        move.l  d1,P_Y(a1)
        move.l  d2,P_C(a1)
        move.l  d2,d7                           ; D7 whether any of it is outside the screen
        fsub.x  fp3,fp2                         ; and its right edge
        fcmp.l  #NEAR,fp2
        fblt    .unseen
        fmove.d lens_16,fp5
        fdiv.x  fp2,fp5
        fsub.d  left_r,fp0
        fmul.x  fp5,fp0
        fmove.l fp0,d0
        add.l   #SW*8,d0
        fsub.d  left_u,fp1
        fmul.x  fp5,fp1
        fmove.l fp1,d1
        neg.l   d1
        add.l   #SH*8,d1
        bsr     coded
        move.l  d0,5*P_SIZE+P_X(a1)
        move.l  d1,5*P_SIZE+P_Y(a1)
        move.l  d2,5*P_SIZE+P_C(a1)
        or.l    d2,d7
        lea     between,a2                      ; the four between them: from an edge or the middle, so much of the way
        lea     P_SIZE(a1),a3                   ;   to the middle or an edge
        moveq   #4-1,d6
.point: move.w  (a2)+,d2                        ; from the middle (−1), or from the edge at …
        bmi.s   .middle
        move.l  P_X(a1,d2.w),d0
        move.l  P_Y(a1,d2.w),d1
        move.l  d4,d2
        sub.l   d0,d2
        move.l  d5,d3
        sub.l   d1,d3
        bra.s   .part
.middle:
        move.w  (a2),d3                         ; … to the edge at
        move.l  P_X(a1,d3.w),d2
        move.l  P_Y(a1,d3.w),d3
        move.l  d4,d0
        move.l  d5,d1
        sub.l   d0,d2
        sub.l   d1,d3
.part:  addq.l  #2,a2
        muls.w  (a2),d2                         ; (so much of the way: of 32768)
        add.l   d2,d2
        swap    d2
        ext.l   d2
        add.l   d2,d0
        muls.w  (a2)+,d3
        add.l   d3,d3
        swap    d3
        ext.l   d3
        add.l   d3,d1
        moveq   #0,d2
        tst.l   d7
        beq.s   .inside
        bsr     coded
.inside:
        move.l  d0,(a3)+
        move.l  d1,(a3)+
        move.l  d2,(a3)+
        dbf     d6,.point
        moveq   #1,d0
        rts
.unseen:
        moveq   #0,d0
        rts

; The road from the place before (its points at road_last) to this one
stretch:
        lea     road_last+(2*P_SIZE),a1         ; the dash ends half way: its two corners there
        lea     road_this+(2*P_SIZE),a2
        lea     road_this+(6*P_SIZE),a3
        moveq   #2-1,d3
.half:  move.l  P_X(a1),d0
        add.l   P_X(a2),d0
        asr.l   #1,d0
        move.l  P_Y(a1),d1
        add.l   P_Y(a2),d1
        asr.l   #1,d1
        bsr     coded
        move.l  d0,(a3)+
        move.l  d1,(a3)+
        move.l  d2,(a3)+
        lea     P_SIZE(a1),a1
        lea     P_SIZE(a2),a2
        dbf     d3,.half
        lea     stretch_parts,a0
.part:  moveq   #0,d0
        move.b  (a0)+,d0                        ; 0 the way, 1 a line, 2 a dash; and then no more
        bmi.s   .done
        moveq   #INK_LINE,d1
        cmp.b   #2,d0
        bne.s   .not_dash
        btst    #0,painted
        beq.s   .no_dash
        btst    #2,painted                      ; (on the line it is dark)
        beq.s   .ink
        moveq   #INK_SHADOW,d1
        bra.s   .ink
.no_dash:
        addq.l  #3,a0
        bra.s   .part
.not_dash:
        tst.b   d0
        bne.s   .ink
        moveq   #INK_LINE,d1                    ; the line they start at and go round to: white across the way
        btst    #2,painted
        bne.s   .ink
        moveq   #INK_WAY,d1
        btst    #1,painted
        beq.s   .ink
        addq.l  #1,d1
.ink:   lea     fours,a1
        move.l  (a1,d1.l*4),a5
        lea     road_last,a4
        moveq   #0,d0
        move.b  (a0)+,d0
        lea     (a4,d0.w),a1
        move.b  (a0)+,d0
        lea     (a4,d0.w),a2
        move.b  (a0)+,d0
        lea     (a4,d0.w),a3
        move.l  a0,-(sp)
        bsr     tri
        move.l  (sp)+,a0
        bra.s   .part
.done:  rts

; ── The trees ──────────────────────────────────────────────────────────────────

; The trees on the tile at A3 (its south-west corner's point at A2): one in each of its quarters that has one, four sides
; up to a point, each in its own shade. They are drawn after the land and the road, the furthest tile's first
tree:   moveq   #15,d0
        and.b   3(a3),d0                        ; in which of its quarters a tree stands
        beq     .none
        move.l  north,d6
        lea     (a2,d6.l),a4
        move.l  P_C(a2),d1                      ; not those of a tile outside the screen at a side or above it (below
        and.l   P_SIZE+P_C(a2),d1               ;   it a tree's top may still be seen)
        and.l   P_C(a4),d1
        and.l   P_SIZE+P_C(a4),d1
        and.w   #1+2+8,d1
        bne     .none
        movem.l a2-a3,-(sp)
        move.w  d0,tree_bits
        move.l  a3,d0                           ; where the tile is
        sub.l   #tiles,d0
        lsr.l   #2,d0
        move.l  d0,d4
        and.l   #MAP-1,d4
        move.l  d0,d5
        lsr.l   #MAP_BITS,d5
        move.l  d4,d0                           ; (a number of its own: its trees are not all alike)
        mulu.w  #7,d0
        move.l  d5,d1
        mulu.w  #13,d1
        add.l   d1,d0
        move.w  d0,tree_seed
        moveq   #TILE_BITS,d1
        lsl.l   d1,d4
        lsl.l   d1,d5
        move.l  d4,tile_x
        move.l  d5,tile_y
        clr.w   tree_q
.quarter:
        move.w  tree_q,d7
        move.w  tree_bits,d0
        btst    d7,d0
        beq     .next
        move.w  tree_seed,d6
        add.w   d7,d6
        add.w   d7,d6
        add.w   d7,d6
        moveq   #7,d0
        and.w   d6,d0
        lea     tree_places,a0
        move.w  (a0,d0.w*4),d4                  ; D4, D5 where it stands: in its quarter, not in the middle of it
        ext.l   d4
        move.w  2(a0,d0.w*4),d5
        ext.l   d5
        add.l   tile_x,d4
        add.l   tile_y,d5
        btst    #0,d7
        beq.s   .west
        add.l   #TILE/2,d4
.west:  btst    #1,d7
        beq.s   .south
        add.l   #TILE/2,d5
.south: move.l  d4,d2
        move.l  d5,d3
        bsr     ground
        asr.l   #4,d2
        sub.l   #50,d2                          ; (a little into the ground)
        move.l  d4,d0
        move.l  d5,d1
        bsr     project                         ; where its foot is on the screen, and FP5 how large a thing is there
        btst    #4,d2
        bne     .next
        cmp.l   #-TREE_SIDE*16,d0               ; not one outside the screen
        blt     .next
        cmp.l   #(SW+TREE_SIDE)*16,d0
        bgt     .next
        tst.l   d1
        bmi     .next
        cmp.l   #(SH+TREE_BELOW)*16,d1
        bgt     .next
        move.l  d0,d4                           ; D4, D5 its foot on the screen
        move.l  d1,d5
        lsr.w   #3,d6
        and.l   #3,d6
        cmp.w   #3,d6
        bne.s   .size
        moveq   #1,d6
.size:  lea     tree_sizes,a0
        fmove.w (a0,d6.l*4),fp0                 ; D3 half its width and D7 its height, as they are seen there
        fmul.x  fp5,fp0
        fmove.l fp0,d3
        fmove.w 2(a0,d6.l*4),fp0
        fmul.x  fp5,fp0
        fmove.l fp0,d7
        lea     tree_k,a0                       ; on the screen from its middle to its east side: D0, D1, …
        move.w  (a0)+,d0
        muls.w  d3,d0
        asr.l   #8,d0
        asr.l   #6,d0
        move.w  (a0)+,d1
        muls.w  d3,d1
        asr.l   #8,d1
        asr.l   #6,d1
        move.w  (a0)+,d2                        ; … and to its north side: D2, D3
        muls.w  d3,d2
        asr.l   #8,d2
        asr.l   #6,d2
        muls.w  (a0)+,d3
        asr.l   #8,d3
        asr.l   #6,d3
        lea     tree_points,a4
        move.l  d4,d6                           ; its corners: south-west,
        sub.l   d0,d6
        sub.l   d2,d6
        move.l  d6,P_X(a4)
        move.l  d5,d6
        sub.l   d1,d6
        sub.l   d3,d6
        move.l  d6,P_Y(a4)
        move.l  d4,d6                           ; south-east,
        add.l   d0,d6
        sub.l   d2,d6
        move.l  d6,P_SIZE+P_X(a4)
        move.l  d5,d6
        add.l   d1,d6
        sub.l   d3,d6
        move.l  d6,P_SIZE+P_Y(a4)
        move.l  d4,d6                           ; north-east
        add.l   d0,d6
        add.l   d2,d6
        move.l  d6,2*P_SIZE+P_X(a4)
        move.l  d5,d6
        add.l   d1,d6
        add.l   d3,d6
        move.l  d6,2*P_SIZE+P_Y(a4)
        move.l  d4,d6                           ; and north-west
        sub.l   d0,d6
        add.l   d2,d6
        move.l  d6,3*P_SIZE+P_X(a4)
        move.l  d5,d6
        sub.l   d1,d6
        add.l   d3,d6
        move.l  d6,3*P_SIZE+P_Y(a4)
        move.w  (a0)+,d0                        ; and its top
        muls.w  d7,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.l   d4,d0
        move.l  d0,4*P_SIZE+P_X(a4)
        muls.w  (a0)+,d7
        asr.l   #8,d7
        asr.l   #6,d7
        add.l   d5,d7
        move.l  d7,4*P_SIZE+P_Y(a4)
        moveq   #5-1,d7
.code:  move.l  (a4)+,d0
        move.l  (a4)+,d1
        bsr     coded
        move.l  d2,(a4)+
        dbf     d7,.code
        addq.l  #1,trees_drawn
        lea     tree_sides,a4                   ; its four sides: those turned away are not drawn
        moveq   #4-1,d7
.side:  lea     fours,a0
        moveq   #0,d0
        move.b  (a4)+,d0
        move.l  (a0,d0.l*4),a5
        lea     tree_points,a0
        moveq   #0,d0
        move.b  (a4)+,d0
        lea     (a0,d0.l),a1
        move.b  (a4)+,d0
        lea     (a0,d0.l),a2
        lea     4*P_SIZE(a0),a3
        addq.l  #1,a4
        movem.l d7/a4,-(sp)
        bsr     tri
        movem.l (sp)+,d7/a4
        dbf     d7,.side
.next:  addq.w  #1,tree_q
        cmp.w   #4,tree_q
        blo     .quarter
        movem.l (sp)+,a2-a3
.none:  rts

; Before the trees of a picture: how a step east, north and upwards in the world is seen on the screen (of 16384)
trees_begin:
        lea     tree_k,a0
        fmove.d so_cam,fp0
        fmul.l  #16384,fp0
        fmove.w fp0,(a0)+
        fmove.d so_cam+16,fp0
        fmul.l  #-16384,fp0
        fmove.w fp0,(a0)+
        fmove.d so_cam+24,fp0
        fmul.l  #16384,fp0
        fmove.w fp0,(a0)+
        fmove.d so_cam+40,fp0
        fmul.l  #-16384,fp0
        fmove.w fp0,(a0)+
        fmove.d so_cam+48,fp0
        fmul.l  #16384,fp0
        fmove.w fp0,(a0)+
        fmove.d so_cam+64,fp0
        fmul.l  #-16384,fp0
        fmove.w fp0,(a0)+
        rts

; ── The cars ───────────────────────────────────────────────────────────────────

; Each of them a frame on: the one driven is copied to `now`, which is what the driving is written for, and back again
cars_drive:
        lea     cars,a4
        move.w  cars_on,d7
        subq.w  #1,d7
.car:   move.l  d7,-(sp)
        bsr     car_in
        cmp.w   #ST_COUNT,state                 ; (on the grid they wait)
        beq.s   .held
        move.l  place,-(sp)
        bsr     drive
        move.l  (sp)+,d0
        bsr     gone
        move.l  aside,d0                        ; far from the road a while (or where the map ends): back on it
        bpl.s   .side
        neg.l   d0
.side:  cmp.l   #LOST,d0
        bhi.s   .lost
        clr.w   C_LOST(a4)
        bra.s   .held
.lost:  addq.w  #1,C_LOST(a4)
        cmp.w   #LOST_FRAMES,C_LOST(a4)
        blo.s   .held
        bsr     rescue
.held:  bsr     car_out
        move.l  (sp)+,d7
        lea     C_SIZE(a4),a4
        dbf     d7,.car
        lea     cars,a4                         ; and yours is the one the camera follows
; The car at A4 → `now`
car_in: move.l  a4,a0
        lea     now,a1
        moveq   #(NOW_SIZE/4)-1,d0
.long:  move.l  (a0)+,(a1)+
        dbf     d0,.long
        rts
; … and `now` → the car at A4
car_out:
        lea     now,a0
        move.l  a4,a1
        moveq   #(NOW_SIZE/4)-1,d0
.long:  move.l  (a0)+,(a1)+
        dbf     d0,.long
        rts

; The car in `now` is put back on the road, in the middle of it where it left it, at rest and the way the road goes
rescue: clr.w   C_LOST(a4)
        move.l  place,d0
        bsr     there
        move.l  R_X(a0),d0
        lsl.l   #8,d0
        move.l  d0,pos_x
        move.l  R_Y(a0),d0
        lsl.l   #8,d0
        move.l  d0,pos_y
        move.w  R_Z(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,pos_z
        move.l  d0,floor_was
        clr.l   aside
        clr.l   speed
        clr.l   rising
        clr.l   pitch
        clr.w   aloft
        clr.w   line
        move.w  R_LEFT(a0),d0                   ; (its left is at a right angle to the way it goes: the way's cosine and
        ext.l   d0                              ;   sine are those with the other sign)
        neg.l   d0
        bne.s   .slope
        moveq   #1,d0
.slope: move.w  R_LEFT+2(a0),d1
        ext.l   d1
        neg.l   d1
        fmove.l d1,fp0
        fmove.l d0,fp1
        fdiv.x  fp1,fp0
        fatan.x fp0,fp0
        tst.l   d0
        bpl.s   .east
        fadd.d  half_turn,fp0
.east:  fdiv.d  so_angle,fp0
        fmove.l fp0,d0
        swap    d0
        clr.w   d0
        move.l  d0,heading
        cmp.l   #cars,a4                        ; (yours is told)
        bne.s   .told
        cmp.w   #ST_RACE,state
        bne.s   .told
        lea     msg,a1
        lea     txt_back,a0
        bsr     put
        clr.b   (a1)
        move.w  #100,msg_time
        addq.w  #1,msg_serial
        move.w  #INK_LINE,msg_ink
.told:  rts

; All of them as they are seen: their shadows on the ground, and then their pictures by the blitter, the furthest first
cars_draw:
        movem.l d0-d7/a0-a6,-(sp)
        lea     over,a6
        lea     cars,a4
        lea     order,a3
        move.w  cars_on,d7
        subq.w  #1,d7
.where: clr.w   C_SEEN(a4)
        move.l  C_X(a4),d0                      ; its middle on the screen, and how large a thing is there
        asr.l   #8,d0
        move.l  C_Y(a4),d1
        asr.l   #8,d1
        move.l  C_Z(a4),d2
        asr.l   #8,d2
        add.l   #SPR_MID,d2
        bsr     project
        btst    #4,d2
        bne.s   .next
        fmul.d  spr_size,fp5
        fmove.l fp5,d3
        cmp.l   #4,d3
        blt.s   .next
        cmp.l   #SPR*3,d3
        bgt.s   .next
        asr.l   #4,d0
        asr.l   #4,d1
        move.w  d0,C_SX(a4)
        move.w  d1,C_SY(a4)
        move.w  d3,C_SEEN(a4)
        bsr     shadow
.next:  move.l  a4,(a3)+
        lea     C_SIZE(a4),a4
        dbf     d7,.where
        clr.w   cut_sides
        lea     order,a0                        ; the furthest first: the smallest
        moveq   #1,d0
        cmp.w   #1,cars_on
        beq.s   .alone
.sort:  move.l  (a0,d0.l*4),a1
        move.l  d0,d1
.shift: tst.l   d1
        beq.s   .put
        move.l  -4(a0,d1.l*4),a2
        move.w  C_SEEN(a2),d2
        cmp.w   C_SEEN(a1),d2
        bls.s   .put
        move.l  a2,(a0,d1.l*4)
        subq.l  #1,d1
        bra.s   .shift
.put:   move.l  a1,(a0,d1.l*4)
        addq.l  #1,d0
        cmp.w   cars_on,d0
        blo.s   .sort
.alone: lea     order,a3
        move.w  cars_on,d7
        subq.w  #1,d7
.draw:  move.l  (a3)+,a4
        tst.w   C_SEEN(a4)
        beq.s   .unseen
        bsr     car_put
.unseen:
        dbf     d7,.draw
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The shadow of the car at A4 on the ground under it: four corners round where it stands. A6 is over
shadow: movem.l d0-d7/a0-a4,-(sp)
        move.l  C_HEADING(a4),d0
        bsr     way
        move.l  C_X(a4),d0
        asr.l   #8,d0
        move.l  C_Y(a4),d1
        asr.l   #8,d1
        move.l  C_FLOOR(a4),d2
        asr.l   #8,d2
        addq.l  #8,d2
        bsr     project                         ; FP5 how large a thing is there
        btst    #4,d2
        bne     .none
        move.l  d0,d4                           ; D4, D5 its middle
        move.l  d1,d5
        fmove.d way_cos,fp0                     ; half its width to the right, as that is on the screen
        fmul.d  so_cam,fp0
        fmove.d way_sin,fp1
        fmul.d  so_cam+24,fp1
        fadd.x  fp1,fp0
        fmul.x  fp5,fp0
        fmul.l  #SHADOW_WIDE,fp0
        fmove.l fp0,d0
        move.l  d0,a1
        fmove.d way_cos,fp0
        fmul.d  so_cam+16,fp0
        fmove.d way_sin,fp1
        fmul.d  so_cam+40,fp1
        fadd.x  fp1,fp0
        fmul.x  fp5,fp0
        fmul.l  #-SHADOW_WIDE,fp0
        fmove.l fp0,d0
        move.l  d0,a2
        fmove.d way_cos,fp0                     ; and half its length ahead
        fmul.d  so_cam+24,fp0
        fmove.d way_sin,fp1
        fmul.d  so_cam,fp1
        fsub.x  fp1,fp0
        fmul.x  fp5,fp0
        fmul.l  #SHADOW_LONG,fp0
        fmove.l fp0,d0
        move.l  d0,a3
        fmove.d way_cos,fp0
        fmul.d  so_cam+40,fp0
        fmove.d way_sin,fp1
        fmul.d  so_cam+16,fp1
        fsub.x  fp1,fp0
        fmul.x  fp5,fp0
        fmul.l  #-SHADOW_LONG,fp0
        fmove.l fp0,d0
        move.l  d0,a4
        lea     shape,a0
        move.l  d4,d0                           ; its corners: behind to the right,
        add.l   a1,d0
        sub.l   a3,d0
        move.l  d5,d1
        add.l   a2,d1
        sub.l   a4,d1
        bsr     .corner
        move.l  d4,d0                           ; ahead to the right,
        add.l   a1,d0
        add.l   a3,d0
        move.l  d5,d1
        add.l   a2,d1
        add.l   a4,d1
        bsr     .corner
        move.l  d4,d0                           ; ahead to the left
        sub.l   a1,d0
        add.l   a3,d0
        move.l  d5,d1
        sub.l   a2,d1
        add.l   a4,d1
        bsr     .corner
        move.l  d4,d0                           ; and behind to the left
        sub.l   a1,d0
        sub.l   a3,d0
        move.l  d5,d1
        sub.l   a2,d1
        sub.l   a4,d1
        bsr     .corner
        lea     fours,a0
        move.l  INK_SHADOW*4(a0),a5
        lea     shape,a1
        lea     shape+P_SIZE,a2
        lea     shape+(2*P_SIZE),a3
        bsr     tri
        lea     shape,a1
        lea     shape+(2*P_SIZE),a2
        lea     shape+(3*P_SIZE),a3
        bsr     tri
.none:  movem.l (sp)+,d0-d7/a0-a4
        rts
.corner:
        bsr     coded
        move.l  d0,(a0)+
        move.l  d1,(a0)+
        move.l  d2,(a0)+
        rts

; The picture of the car at A4, C_SEEN pixels each way with its middle at C_SX, C_SY: the one of its turnings that is
; nearest how it is seen from here, by the blitter, and as much of it as is on the page
car_put:
        movem.l d3/d7/a3,-(sp)
        move.w  C_SX(a4),d0
        ext.l   d0
        move.l  d0,d4
        sub.l   #SW/2,d4                        ; (to the right of the middle more of its left side is seen: so many pixels
        muls.w  #417,d4                         ;   through the lens are an angle, 65536 once round: 26 each)
        asr.l   #4,d4
        add.w   C_HEADING(a4),d4
        sub.w   cam_yaw,d4
        add.w   #256,d4
        lsr.w   #8,d4
        lsr.w   #1,d4
        and.l   #ANGLES-1,d4
        moveq   #SPR_BITS*2,d1
        lsl.l   d1,d4
        add.l   C_SHEET(a4),d4                  ; D4 the picture
        moveq   #0,d3
        move.w  C_SEEN(a4),d3
        move.l  d3,d1
        lsr.l   #1,d1
        sub.l   d1,d0                           ; D0, D1 its top left corner on the page
        move.w  C_SY(a4),d1
        ext.l   d1
        move.l  d3,d2
        lsr.l   #1,d2
        sub.l   d2,d1
        move.l  d3,d2                           ; D2 wide and D3 high
        tst.l   d0                              ; over the left edge: so many fewer, and as much of the picture
        bpl.s   .left
        add.l   d0,d2
        ble     .none
        neg.l   d0
        lsl.l   #SPR_BITS,d0
        divu.w  C_SEEN(a4),d0
        and.l   #$FFFF,d0
        add.l   d0,d4
        moveq   #0,d0
.left:  move.l  d0,d7                           ; over the right
        add.l   d2,d7
        sub.l   #SW,d7
        ble.s   .right
        sub.l   d7,d2
        ble     .none
.right: tst.l   d1                              ; over the top
        bpl.s   .top
        add.l   d1,d3
        ble     .none
        neg.l   d1
        lsl.l   #SPR_BITS,d1
        divu.w  C_SEEN(a4),d1
        and.l   #$FFFF,d1
        lsl.l   #SPR_BITS,d1                    ; (rows of the picture)
        add.l   d1,d4
        moveq   #0,d1
.top:   move.l  d1,d7                           ; and below the foot
        add.l   d3,d7
        sub.l   #SH,d7
        ble.s   .foot
        sub.l   d7,d3
        ble     .none
.foot:  move.l  d2,d5                           ; D5 and D6 as much of the picture as of the car is on the page
        lsl.l   #SPR_BITS,d5
        divu.w  C_SEEN(a4),d5
        and.l   #$FFFF,d5
        bne.s   .wide
        moveq   #1,d5
.wide:  move.l  d3,d6
        lsl.l   #SPR_BITS,d6
        divu.w  C_SEEN(a4),d6
        and.l   #$FFFF,d6
        bne.s   .high
        moveq   #1,d6
.high:  mulu.w  #SW,d1
        add.l   d1,d0
        add.l   page,d0
        lea     BLT,a0
        move.l  d4,BLT_SRC(a0)
        move.l  #SPR,BLT_SRC_STRIDE(a0)
        move.l  d0,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  d2,BLT_W(a0)
        move.w  d3,BLT_H(a0)
        move.w  d5,BLT_SRC_W(a0)
        move.w  d6,BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.none:  movem.l (sp)+,d3/d7/a3
        rts

; The cars' pictures, made when the game begins: the car, an object from Solid, is drawn by solid.i in each of its
; ANGLES turnings, as the game's camera sees a car in front of it, and the other cars' are made from those, the same in
; their own paint → D0 = 0, or not 0 if it cannot be done
cars_make:
        moveq   #SPR,d0
        moveq   #SPR,d1
        moveq   #SPR,d2
        bsr     so_window
        tst.l   d0
        bne     .no
        move.l  #SPR_LENS,so_lens
        move.w  #-9200,so_lamp                  ; the light: from the left, behind and above
        move.w  #8800,so_lamp+2
        move.w  #10300,so_lamp+4
        lea     car_file,a0
        move.l  #car_end-car_file,d0
        bsr     so_open
        move.l  d0,car
        beq     .no
        moveq   #CAR_COLOURS,d0
        moveq   #CAR_INKS,d1
        bsr     so_palette
        moveq   #0,d0
        move.l  #-SPR_BACK,d1
        move.l  #SPR_UP+SPR_MID,d2
        moveq   #0,d3
        move.l  #SPR_TILT,d4
        moveq   #0,d5
        bsr     so_camera
        clr.l   turning
.turn:  move.l  turning,d0
        moveq   #SPR_BITS*2,d1
        lsl.l   d1,d0
        add.l   #sheets,d0
        move.l  d0,a0
        bsr     so_frame
        move.l  car,a0
        moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        move.l  turning,d3
        lsl.l   #8,d3
        add.l   d3,d3                           ; (65536 once round)
        moveq   #0,d4
        moveq   #0,d5
        bsr     so_draw
        addq.l  #1,turning
        cmp.l   #ANGLES,turning
        blo.s   .turn
        lea     paint_at,a1                     ; the car's paint: the first two colours of its file. Which of solid.i's
        lea     car_file+32,a2                  ;   are they?
        moveq   #2-1,d3
.which: move.l  (a2)+,d0
        and.l   #$FFFFFF,d0
        lea     so_rgb,a0
        moveq   #0,d1
.look:  cmp.l   (a0)+,d0
        beq.s   .found
        addq.l  #1,d1
        cmp.l   so_colours,d1
        blo.s   .look
        moveq   #0,d1
.found: move.l  d1,(a1)+
        lea     so_rgb,a0
        move.l  (a0,d1.l*4),4(a1)               ; (and what they are)
        dbf     d3,.which
        lea     hues,a2                         ; the others: the paint in their hues, …
        moveq   #1,d7                           ; D7 which car
.paint: lea     so_rgb,a0
        move.l  paint_was,d0
        bsr     .hue
        move.l  paint_at,d0
        move.l  d1,(a0,d0.l*4)
        move.l  paint_was+4,d0
        bsr     .hue
        move.l  paint_at+4,d0
        move.l  d1,(a0,d0.l*4)
        move.l  #SPARE,d0                       ; (all the car's colours so, where nothing else is, and the two of them
        moveq   #CAR_INKS,d1                    ;   from there to where this car's paint is)
        bsr     so_palette
        lea     table,a0                        ; … and its pictures the first car's with those colours for the paint
        moveq   #0,d0
.same:  move.b  d0,(a0)+
        addq.b  #1,d0
        bne.s   .same
        move.l  d7,d6
        subq.l  #1,d6
        mulu.w  #CAR_LIGHTS*2,d6
        add.l   #PAINTS,d6                      ; D6 where its paint is in the palette
        lea     paint_at,a3
        moveq   #2-1,d5
.ramp:  move.l  (a3)+,d0
        lsl.l   #3,d0                           ; (CAR_LIGHTS of each)
        lea     VID+VID_PALETTE+(SPARE*4),a0
        lea     (a0,d0.l*4),a0
        lea     VID+VID_PALETTE,a1
        lea     (a1,d6.l*4),a1
        lea     table+CAR_COLOURS,a4
        add.l   d0,a4
        moveq   #CAR_LIGHTS-1,d1
.light: move.l  (a0)+,(a1)+
        move.b  d6,(a4)+
        addq.l  #1,d6
        dbf     d1,.light
        dbf     d5,.ramp
        lea     sheets,a0
        move.l  d7,d0
        mulu.l  #ANGLES*SPR*SPR,d0
        lea     (a0,d0.l),a1
        lea     table,a3
        move.l  #(ANGLES*SPR*SPR/4)-1,d1
        moveq   #0,d0
.byte:  move.l  (a0)+,d2                        ; (four at a time: most of a picture is nothing)
        beq.s   .put
        rol.l   #8,d2
        move.b  d2,d0
        move.b  (a3,d0.w),d2
        rol.l   #8,d2
        move.b  d2,d0
        move.b  (a3,d0.w),d2
        rol.l   #8,d2
        move.b  d2,d0
        move.b  (a3,d0.w),d2
        rol.l   #8,d2
        move.b  d2,d0
        move.b  (a3,d0.w),d2
.put:   move.l  d2,(a1)+
        subq.l  #1,d1
        bpl.s   .byte
        lea     6(a2),a2
        addq.l  #1,d7
        cmp.l   #CARS,d7
        blo     .paint
        lea     so_rgb,a0                       ; and the first car's as they were
        move.l  paint_at,d0
        move.l  paint_was,(a0,d0.l*4)
        move.l  paint_at+4,d0
        move.l  paint_was+4,(a0,d0.l*4)
        moveq   #CAR_COLOURS,d0
        moveq   #CAR_INKS,d1
        bsr     so_palette
        move.l  #LENS,so_lens
        moveq   #0,d0
        rts
.no:    moveq   #-1,d0
        rts
; the colour D0 in the hue at A2 (which of its red, green and blue each of the new one's is made of, and how much of
; it, of 256) → D1
.hue:   moveq   #0,d1
        moveq   #0,d3
.gun:   moveq   #0,d2
        move.b  (a2,d3.w),d2                    ; 0 its red, 1 its green, 2 its blue
        lsl.w   #3,d2
        moveq   #16,d4
        sub.w   d2,d4
        move.l  d0,d5
        lsr.l   d4,d5
        and.l   #255,d5
        moveq   #0,d2
        move.b  3(a2,d3.w),d2
        addq.w  #1,d2
        mulu.w  d2,d5
        lsr.l   #8,d5
        lsl.l   #8,d1
        or.l    d5,d1
        addq.w  #1,d3
        cmp.w   #3,d3
        blo.s   .gun
        rts

; ── The words ──────────────────────────────────────────────────────────────────

; What is written over the picture. The ROM's letters take their time, so the words are written where they are not seen,
; a few of them a frame and only those that have changed, and the blitter puts them on the page each frame: two strips
; for the race's figures (above: the lap, the time and the place; below: the best lap and the speed) and a slab for
; what is told in the middle
hud:    movem.l d0-d7/a0-a6,-(sp)
        cmp.w   #ST_SHEET,state
        beq     .sheet
        bsr     large
        cmp.w   #ST_COUNT,state
        blo     .no_strips
        bsr     figures
        lea     BLT,a0
        move.l  #hud_words,BLT_SRC(a0)
        move.l  #SW,BLT_SRC_STRIDE(a0)
        move.l  page,d0
        add.l   #3*SW,d0
        move.l  d0,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        move.w  #STRIP,BLT_H(a0)
        move.w  #SW,BLT_SRC_W(a0)
        move.w  #STRIP,BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        move.l  #hud_words+(STRIP*SW),BLT_SRC(a0)
        move.l  page,d0
        add.l   #(SH-STRIP-3)*SW,d0
        move.l  d0,BLT_DST(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        bsr     minimap
.no_strips:
        bsr     slab
        movem.l (sp)+,d0-d7/a0-a6
        rts
.sheet: tst.w   sheet_new                       ; the sheet: written anew when it has changed
        beq.s   .same
        clr.w   sheet_new
        lea     sheet_paper,a0
        move.w  #(SHEET_W*SHEET_H/4)-1,d0
.paper: move.l  #INK_SHADOW*$01010101,(a0)+
        dbf     d0,.paper
        lea     sheet_paper,a0
        move.l  #SHEET_W,d1
        move.l  #SHEET_W,d2
        move.l  #SHEET_H,d3
        rom     ROM_GFXCANVAS
        bsr     sheet_words
.same:  lea     BLT,a0
        move.l  #sheet_paper,BLT_SRC(a0)
        move.l  #SHEET_W,BLT_SRC_STRIDE(a0)
        move.l  page,d0
        add.l   #((SH-SHEET_H)/2*SW)+((SW-SHEET_W)/2),d0
        move.l  d0,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SHEET_W,BLT_W(a0)
        move.w  #SHEET_H,BLT_H(a0)
        move.w  #SHEET_W,BLT_SRC_W(a0)
        move.w  #SHEET_H,BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The little map, in the corner over the speed: the road from above, and a dot where each car is, the last car first
; and yours last of all, in a white frame. All of it is the blitter's
minimap:
        lea     BLT,a0
        lea     map,a1
        moveq   #0,d5
        move.w  MAP_W(a1),d5                    ; D5, D6 how wide and high it is
        moveq   #0,d6
        move.w  MAP_H(a1),d6
        move.l  #SH-STRIP-6,d0
        sub.l   d6,d0
        mulu.w  #SW,d0
        add.l   #SW-4,d0
        sub.l   d5,d0
        add.l   page,d0
        move.l  d0,a2                           ; A2 its corner in the page
        lea     MAP_PICTURE(a1),a3
        move.l  a3,BLT_SRC(a0)
        move.l  d5,BLT_SRC_STRIDE(a0)
        move.l  a2,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  d5,BLT_W(a0)
        move.w  d6,BLT_H(a0)
        move.w  d5,BLT_SRC_W(a0)
        move.w  d6,BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        clr.w   BLT_FLAGS(a0)
        subq.l  #3,d5                           ; (a dot is five pixels each way: its middle no nearer the edge)
        subq.l  #3,d6
        moveq   #0,d7
        move.w  cars_on,d7                      ; D7 which car
        subq.l  #1,d7
.dot:   move.l  d7,d0
        mulu.w  #C_SIZE,d0
        lea     cars,a4
        add.l   d0,a4
        move.l  C_X(a4),d0                      ; D0, D1 where it is on the map
        asr.l   #8,d0
        sub.l   MAP_LEFT(a1),d0
        bpl.s   .east
        moveq   #0,d0
.east:  divu.w  MAP_UNIT(a1),d0
        and.l   #$FFFF,d0
        cmp.l   #2,d0
        bhs.s   .in_1
        moveq   #2,d0
.in_1:  cmp.l   d5,d0
        bls.s   .in_2
        move.l  d5,d0
.in_2:  move.l  C_Y(a4),d2
        asr.l   #8,d2
        move.l  MAP_TOP(a1),d1
        sub.l   d2,d1
        bpl.s   .south
        moveq   #0,d1
.south: divu.w  MAP_UNIT(a1),d1
        and.l   #$FFFF,d1
        cmp.l   #2,d1
        bhs.s   .in_3
        moveq   #2,d1
.in_3:  cmp.l   d6,d1
        bls.s   .in_4
        move.l  d6,d1
.in_4:  subq.l  #2,d1                           ; its frame: dark, yours white
        mulu.w  #SW,d1
        add.l   d0,d1
        subq.l  #2,d1
        add.l   a2,d1
        move.l  d1,BLT_DST(a0)
        move.w  #5,BLT_W(a0)
        move.w  #5,BLT_H(a0)
        moveq   #INK_SHADOW,d0
        tst.l   d7
        bne.s   .framed
        moveq   #INK_LINE,d0
.framed:
        move.l  d0,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
        add.l   #SW+1,d1                        ; and in it its paint
        move.l  d1,BLT_DST(a0)
        move.w  #3,BLT_W(a0)
        move.w  #3,BLT_H(a0)
        move.l  d7,d0
        beq.s   .mine
        subq.l  #1,d0
        mulu.w  #CAR_LIGHTS*2,d0
        add.l   #PAINTS+MAP_LIGHT,d0
        bra.s   .paint
.mine:  move.l  paint_at,d0
        lsl.l   #3,d0                           ; (CAR_LIGHTS of each)
        add.l   #CAR_COLOURS+MAP_LIGHT,d0
.paint: move.l  d0,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
        subq.l  #1,d7
        bpl     .dot
        rts

; The race's figures: one of them written anew each frame, the time every other
figures:
        lea     hud_words,a0
        move.l  #SW,d1
        move.l  #SW,d2
        move.l  #2*STRIP,d3
        rom     ROM_GFXCANVAS
        addq.w  #1,hud_turn
        move.w  hud_turn,d0
        moveq   #1,d7                           ; D7 which: 0 the lap, 1 the time, 2 the place, 3 the best lap, 4 the speed
        btst    #0,d0
        beq.s   .this
        lsr.w   #1,d0
        and.w   #3,d0
        lea     .others,a0
        move.b  (a0,d0.w),d7
.this:  lea     cells,a2
        lea     (a2,d7.w*8),a2                  ; A2 where it is: x, how wide, y, the x it is written from, to or round
        moveq   #0,d1
        move.w  (a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        moveq   #0,d3
        move.w  2(a2),d3
        moveq   #STRIP,d4
        moveq   #0,d5
        rom     ROM_GFXFILL
        lea     text,a1
        move.w  .each(pc,d7.w*2),d0
        jmp     .each(pc,d0.w)
.others:
        dc.b    0,2,4,3
.each:  dc.w    .lap-.each,.time-.each,.place-.each,.best-.each,.speed-.each
.lap:   lea     txt_lap,a0
        bsr     put
        moveq   #0,d0
        move.w  cars+C_LAPS,d0
        addq.w  #1,d0
        cmp.w   laps,d0
        bls.s   .lap_1
        move.w  laps,d0
.lap_1: bsr     digits
        move.b  #"/",(a1)+
        moveq   #0,d0
        move.w  laps,d0
        bsr     digits
        bra.s   .left
.time:  move.l  race_clock,d0
        tst.l   cars+C_DONE
        beq.s   .going
        move.l  cars+C_DONE,d0
.going: bsr     time_out
        clr.b   (a1)
        lea     text,a0
        moveq   #0,d1
        move.w  6(a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        addq.l  #1,d2
        moveq   #INK_LINE,d3
        bra     write_mid
.place: lea     txt_pos,a0
        bsr     put
        moveq   #0,d0
        move.w  cars+C_RANK,d0
        bsr     digits
        move.b  #"/",(a1)+
        moveq   #0,d0
        move.w  cars_on,d0
        bsr     digits
        bra.s   .right
.best:  tst.l   cars+C_BEST
        beq.s   .none
        lea     txt_best,a0
        bsr     put
        move.l  cars+C_BEST,d0
        bsr     time_out
.left:  clr.b   (a1)
        lea     text,a0
        moveq   #0,d1
        move.w  6(a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        addq.l  #1,d2
        moveq   #INK_LINE,d3
        bra     write
.speed: move.l  cars+C_SPEED,d0
        bpl.s   .ahead
        neg.l   d0
.ahead: mulu.l  #435,d0                         ; (1.7 km/h for each of the world's measures a frame)
        clr.w   d0
        swap    d0
        bsr     digits
        lea     txt_kmh,a0
        bsr     put
.right: clr.b   (a1)
        lea     text,a0
        moveq   #0,d1
        move.w  6(a2),d1
        moveq   #0,d2
        move.w  4(a2),d2
        addq.l  #1,d2
        moveq   #INK_LINE,d3
        bra     write_right
.none:  rts

; What is told in the middle: under the title what to press and the best there have been, in a race what there is to
; tell, and after it how it went. Written anew when it is another than it was
slab:   move.w  state,d0
        moveq   #0,d7                           ; D7 which it is (0: nothing)
        cmp.w   #ST_TITLE,d0
        bne.s   .not_title
        moveq   #1,d7
        btst    #5,clock+3                      ; (what to press: now and then)
        beq.s   .which
        moveq   #2,d7
        bra.s   .which
.not_title:
        cmp.w   #ST_DONE,d0
        bne.s   .not_done
        moveq   #3,d7
        cmp.l   #100,clock
        blo.s   .which
        moveq   #4,d7
        bra.s   .which
.not_done:
        tst.w   msg_time
        beq.s   .which
        subq.w  #1,msg_time
        moveq   #15,d7
        and.w   msg_serial,d7
        add.w   #16,d7
.which: cmp.w   slab_was,d7
        beq     .put
        move.w  d7,slab_was
        lea     slab_words,a0                   ; (the lines it had: nothing)
        move.w  slab_rows,d0
        mulu.w  #SLAB_W/4,d0
        bra.s   .clear
.none:  clr.l   (a0)+
.clear: dbf     d0,.none
        clr.w   slab_rows
        tst.w   d7
        beq     .put
        lea     slab_words,a0
        move.l  #SLAB_W,d1
        move.l  #SLAB_W,d2
        move.l  #SLAB_H,d3
        rom     ROM_GFXCANVAS
        cmp.w   #16,d7
        bhs     .told
        cmp.w   #3,d7
        bhs     .went
        move.w  #104,slab_y                     ; the title
        move.w  #2*STRIP,slab_rows
        cmp.w   #1,d7
        bne.s   .no_press
        lea     txt_press,a0
        moveq   #0,d2
        moveq   #INK_LINE,d3
        bsr     .line
.no_press:
        lea     text,a1
        tst.l   rec_lap
        beq.s   .no_lap
        lea     txt_best_lap,a0
        bsr     put
        move.l  rec_lap,d0
        bsr     time_out
        move.b  #" ",(a1)+
        move.b  #" ",(a1)+
        move.b  #" ",(a1)+
.no_lap:
        tst.l   rec_race
        beq.s   .no_race
        lea     txt_best_race,a0
        bsr     put
        move.l  rec_race,d0
        bsr     time_out
.no_race:
        clr.b   (a1)
        lea     text,a0
        moveq   #STRIP,d2
        moveq   #INK_GOLD,d3
        bsr     .line
        bra     .put
.went:  move.w  #94,slab_y                      ; how it went
        move.w  #4*STRIP,slab_rows
        lea     text,a1
        lea     txt_race,a0
        bsr     put
        move.l  cars+C_DONE,d0
        bsr     time_out
        clr.b   (a1)
        lea     text,a0
        moveq   #0,d2
        moveq   #INK_LINE,d3
        bsr     .line
        lea     text,a1
        lea     txt_best_lap,a0
        bsr     put
        move.l  cars+C_BEST,d0
        bsr     time_out
        clr.b   (a1)
        lea     text,a0
        moveq   #STRIP,d2
        moveq   #INK_LINE,d3
        bsr     .line
        tst.w   rec_new
        beq.s   .no_record
        lea     txt_record,a0
        moveq   #2*STRIP,d2
        moveq   #INK_GOLD,d3
        bsr     .line
.no_record:
        cmp.w   #4,d7
        bne.s   .put
        lea     txt_again,a0
        moveq   #3*STRIP,d2
        moveq   #INK_LINE,d3
        bsr     .line
        bra.s   .put
.told:  move.w  #20,slab_y                      ; what there is to tell
        move.w  #STRIP,slab_rows
        lea     msg,a0
        moveq   #0,d2
        moveq   #0,d3
        move.w  msg_ink,d3
        bsr     .line
.put:   tst.w   slab_rows
        beq.s   .done
        lea     BLT,a0
        move.l  #slab_words,BLT_SRC(a0)
        move.l  #SLAB_W,BLT_SRC_STRIDE(a0)
        moveq   #0,d0
        move.w  slab_y,d0
        mulu.w  #SW,d0
        add.l   #(SW-SLAB_W)/2,d0
        add.l   page,d0
        move.l  d0,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SLAB_W,BLT_W(a0)
        move.w  slab_rows,BLT_H(a0)
        move.w  #SLAB_W,BLT_SRC_W(a0)
        move.w  slab_rows,BLT_SRC_H(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.done:  rts
; the words at A0 in the colour D3 in the slab's middle, D2 rows down
.line:  move.l  #SLAB_W/2,d1
        addq.l  #1,d2
        bra     write_mid

; The large words: written small where nothing is seen, once, and put on the page larger by the blitter
large:  move.w  state,d0
        lea     txt_name,a0                     ; the game's name,
        moveq   #3,d5
        moveq   #26,d6
        cmp.w   #ST_TITLE,d0
        beq     .these
        cmp.w   #ST_COUNT,d0
        bne.s   .not_grid
        move.l  clock,d1                        ; three, two, one,
        divu.w  #COUNT_FRAMES,d1
        cmp.w   #2,d1
        bls.s   .count
        moveq   #2,d1
.count: lea     txt_counts,a0
        lea     (a0,d1.w*2),a0
        moveq   #5,d5
        moveq   #18,d6
        bra.s   .these
.not_grid:
        cmp.w   #ST_RACE,d0
        bne.s   .not_go
        cmp.l   #50,clock                       ; go,
        bhs     .none
        lea     txt_go,a0
        moveq   #5,d5
        moveq   #18,d6
        bra.s   .these
.not_go:
        cmp.w   #ST_DONE,d0
        bne     .none
        moveq   #0,d1                           ; and as which you came
        move.w  cars+C_PLACED,d1
        subq.w  #1,d1
        lea     txt_places,a0
        lea     (a0,d1.w*4),a0
        moveq   #5,d5
        moveq   #28,d6
.these: cmp.l   large_was,a0
        beq.s   .made
        move.l  a0,large_was
        lea     large_words,a1
        move.w  #(BIG_W*BIG_H/4)-1,d0
.clear: clr.l   (a1)+
        dbf     d0,.clear
        movem.l d5-d6/a0,-(sp)
        lea     large_words,a0
        move.l  #BIG_W,d1
        move.l  #BIG_W,d2
        moveq   #BIG_H,d3
        rom     ROM_GFXCANVAS
        move.l  8(sp),a0
        moveq   #1,d1
        moveq   #1,d2
        moveq   #INK_SHADOW,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  8(sp),a0
        moveq   #0,d1
        moveq   #0,d2
        moveq   #INK_LINE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        addq.l  #1,d0
        move.w  d0,large_wide
        movem.l (sp)+,d5-d6/a0
.made:  moveq   #0,d2
        move.w  large_wide,d2
        move.l  d2,d3
        mulu.w  d5,d3                           ; D3 as wide on the page: in its middle
        move.l  #SW,d0
        sub.l   d3,d0
        bmi.s   .none
        lsr.l   #1,d0
        mulu.w  #SW,d6
        add.l   d6,d0
        add.l   page,d0
        lea     BLT,a1
        move.l  #large_words,BLT_SRC(a1)
        move.l  #BIG_W,BLT_SRC_STRIDE(a1)
        move.l  d0,BLT_DST(a1)
        move.l  #SW,BLT_DST_STRIDE(a1)
        move.w  d3,BLT_W(a1)
        moveq   #BIG_H,d0
        mulu.w  d5,d0
        move.w  d0,BLT_H(a1)
        move.w  d2,BLT_SRC_W(a1)
        move.w  #BIG_H,BLT_SRC_H(a1)
        move.w  #BLT_8BIT,BLT_FORMAT(a1)
        move.w  #BLT_MASK,BLT_FLAGS(a1)
        clr.l   BLT_MASK_COLOR(a1)
        move.l  #BLT_COPY,BLT_CMD(a1)
.none:  rts

; The words at A0 from D1, D2 on in colour D3, with a dark edge under them and to their right; or to D1, or round D1
write_mid:
        movem.l d0/d5,-(sp)
        move.l  d1,d5
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        lsr.l   #1,d0
        sub.l   d0,d5
        move.l  d5,d1
        movem.l (sp)+,d0/d5
        bra.s   write
write_right:
        movem.l d0/d5,-(sp)
        move.l  d1,d5
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        sub.l   d0,d5
        move.l  d5,d1
        movem.l (sp)+,d0/d5
write:  movem.l d0-d4/a0-a1,-(sp)
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #INK_SHADOW,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp),d0-d4/a0-a1
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts

; The words at A0 → at A1, which is after them
put:    move.b  (a0)+,(a1)+
        bne.s   put
        subq.l  #1,a1
        rts
; The number D0 → at A1
digits: movem.l d0-d2,-(sp)
        moveq   #0,d2
.digit: divul.l #10,d1:d0
        move.w  d1,-(sp)
        addq.w  #1,d2
        tst.l   d0
        bne.s   .digit
.out:   move.w  (sp)+,d1
        add.b   #"0",d1
        move.b  d1,(a1)+
        subq.w  #1,d2
        bne.s   .out
        movem.l (sp)+,d0-d2
        rts
; D0 frames as minutes, seconds and hundredths → at A1
time_out:
        movem.l d0-d2,-(sp)
        divul.l #60,d2:d0                       ; D2 sixtieths and D0 seconds
        divul.l #60,d1:d0                       ; D1 seconds and D0 minutes
        bsr     digits
        move.b  #":",(a1)+
        move.l  d1,d0
        bsr.s   .two
        move.b  #".",(a1)+
        move.l  d2,d0
        mulu.w  #100,d0
        divu.w  #60,d0
        and.l   #$FFFF,d0
        bsr.s   .two
        movem.l (sp)+,d0-d2
        rts
.two:   divu.w  #10,d0
        add.b   #"0",d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #"0",d0
        move.b  d0,(a1)+
        rts

; ── The setup sheet ────────────────────────────────────────────────────────────

; D6 = what was pressed just now → not equal if the code has been keyed: left, right, left, right, up, up, down, as in
; the other games
code_step:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d1                           ; 1 left, 2 right, 3 up, 4 down
        btst    #12,d6
        bne.s   .key
        moveq   #2,d1
        btst    #13,d6
        bne.s   .key
        moveq   #3,d1
        btst    #10,d6
        bne.s   .key
        moveq   #4,d1
        btst    #11,d6
        beq.s   .no
.key:   lea     code_keys,a0                    ; the last seven, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code,a1
        moveq   #CODE_LEN-1,d2
.same:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .no
        dbf     d2,.same
        clr.b   code_keys+CODE_LEN-1            ; (from nothing again)
        moveq   #1,d0
        bra.s   .done
.no:    moveq   #0,d0
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts                                     ; (movem leaves the flags as they are)

; A frame with the sheet open: D6 = what was pressed. Up and down choose a line, left and right change it, Esc closes it
sheet:  btst    #15,d6
        bne     .close
        moveq   #0,d5
        move.w  sheet_line,d5
        btst    #10,d6
        beq.s   .not_up
        subq.w  #1,d5
        bpl.s   .not_up
        moveq   #SHEET_LINES-1,d5
.not_up:
        btst    #11,d6
        beq.s   .not_down
        addq.w  #1,d5
        cmp.w   #SHEET_LINES,d5
        blo.s   .not_down
        moveq   #0,d5
.not_down:
        cmp.w   sheet_line,d5
        beq.s   .same
        move.w  #1,sheet_new
        move.w  d5,sheet_line
        moveq   #SFX_TICK,d0
        bsr     sfx
.same:  moveq   #0,d4                           ; D4 one more, one less or nothing
        move.w  d6,d0
        and.w   #PAD_RIGHT|PAD_A|PAD_START,d0
        beq.s   .not_more
        moveq   #1,d4
.not_more:
        btst    #12,d6
        beq.s   .not_less
        moveq   #-1,d4
.not_less:
        tst.w   d4
        beq     .done
        move.w  #1,sheet_new
        moveq   #SFX_TICK,d0
        bsr     sfx
        cmp.w   #SHEET_CLOSE,d5
        beq.s   .close
        cmp.w   #SHEET_RESET,d5
        bne.s   .change
        lea     options,a0                      ; as it came
        lea     as_built,a1
        moveq   #OPTIONS-1,d0
.came:  move.b  (a1)+,(a0)+
        dbf     d0,.came
        bra     as_set
.change:
        lea     options,a0                      ; the next of its choices, or the one before: round
        lea     choices,a1
        moveq   #0,d0
        move.b  (a0,d5.w),d0
        add.w   d4,d0
        bpl.s   .not_under
        moveq   #0,d0
        move.b  (a1,d5.w),d0
        subq.w  #1,d0
.not_under:
        cmp.b   (a1,d5.w),d0
        blo.s   .not_over
        moveq   #0,d0
.not_over:
        move.b  d0,(a0,d5.w)
        bra     as_set
.close: bsr     settings_save
        bsr     as_set
        bra     title_new
.done:  rts

; Its words
sheet_words:
        lea     txt_sheet,a0
        moveq   #16,d1
        moveq   #6,d2
        moveq   #INK_GOLD,d3
        bsr     write
        moveq   #0,d7                           ; D7 which line
.line:  lea     sheet_names,a0
        move.l  (a0,d7.l*4),a0
        moveq   #16,d1
        move.l  d7,d2
        mulu.w  #STRIP,d2
        add.l   #24,d2
        moveq   #INK_LINE,d3
        cmp.w   sheet_line,d7
        bne.s   .plain
        moveq   #INK_GOLD,d3
.plain: bsr     write
        cmp.w   #OPTIONS,d7
        bhs.s   .next
        lea     sheet_first,a0                  ; and what it is set to
        moveq   #0,d0
        move.b  (a0,d7.l),d0
        lea     options,a0
        moveq   #0,d4
        move.b  (a0,d7.l),d4
        add.l   d4,d0
        lea     sheet_values,a0
        move.l  (a0,d0.l*4),a0
        move.l  #SHEET_W-16,d1
        bsr     write_right
.next:  addq.l  #1,d7
        cmp.l   #SHEET_LINES,d7
        blo.s   .line
        rts

; What the sheet says is done: the engine, the tyres, the gravity, who is in the race, the camera, the sound and the stick
as_set: movem.l d0-d2/a0-a1,-(sp)
        lea     options,a0
        moveq   #0,d0
        move.b  O_ENGINE(a0),d0
        lea     engines,a1
        moveq   #0,d1
        move.w  (a1,d0.w*2),d1
        move.l  d1,set_thrust
        move.b  O_TYRES(a0),d0
        lea     tyres,a1
        move.l  (a1,d0.w*8),hold
        move.l  4(a1,d0.w*8),d1
        move.w  d1,set_grip
        move.b  O_GRAVITY(a0),d0
        lea     gravities,a1
        moveq   #0,d1
        move.w  (a1,d0.w*2),d1
        move.l  d1,gravity
        move.b  O_RIVALS(a0),d0
        lea     fields,a1
        move.w  (a1,d0.w*2),cars_on
        move.b  O_PACE(a0),d0
        lea     paces,a1
        move.w  (a1,d0.w*2),set_pace
        move.b  O_LAPS(a0),d0
        lea     lap_counts,a1
        move.w  (a1,d0.w*2),laps
        move.b  O_CAMERA(a0),d0
        lea     cameras,a1
        moveq   #0,d1
        move.w  (a1,d0.w*2),d1
        move.l  d1,d2
        mulu.l  #CAM_BACK,d2
        lsr.l   #8,d2
        move.l  d2,cam_back
        mulu.l  #CAM_UP,d1
        lsr.l   #8,d1
        move.l  d1,cam_up
        moveq   #0,d1
        move.b  O_CATCH(a0),d1
        move.w  d1,set_catch
        move.b  O_SOUND(a0),d0
        lea     loudness,a1
        move.w  (a1,d0.w*2),set_sound
        move.b  O_STICK(a0),d0
        lea     sticks,a1
        move.w  (a1,d0.w*4),stick_gain
        move.w  2(a1,d0.w*4),stick_curve
        clr.w   fair                            ; a record is one with the engine, the tyres and the gravity it came with
        cmp.b   #1,O_ENGINE(a0)
        bne.s   .done
        cmp.b   #1,O_TYRES(a0)
        bne.s   .done
        cmp.b   #1,O_GRAVITY(a0)
        bne.s   .done
        move.w  #1,fair
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The sheet from switchback.cfg (none there, or not one: as it came) …
settings_load:
        lea     cfg_name,a0
        lea     settings,a1
        moveq   #SET_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #SET_SIZE,d0
        bne.s   .none
        cmp.l   #SET_MAGIC,settings
        beq.s   .whole
        cmp.l   #SET_OLD,settings               ; one from before the stick's line: that as it came
        bne.s   .none
        move.l  #SET_MAGIC,settings
        lea     options+OPTIONS_OLD,a0
        lea     as_built+OPTIONS_OLD,a1
        moveq   #OPTIONS-OPTIONS_OLD-1,d0
.newer: move.b  (a1)+,(a0)+
        dbf     d0,.newer
.whole: lea     options,a0
        lea     choices,a1
        moveq   #OPTIONS-1,d0
.check: move.b  (a0)+,d1
        cmp.b   (a1)+,d1
        bhs.s   .none
        dbf     d0,.check
        rts
.none:  move.l  #SET_MAGIC,settings
        lea     options,a0
        lea     as_built,a1
        moveq   #OPTIONS-1,d0
.came:  move.b  (a1)+,(a0)+
        dbf     d0,.came
        rts
; … and to it (on a drive that cannot be written it lasts until the game ends)
settings_save:
        movem.l d0-d2/a0,-(sp)
        lea     cfg_name,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     settings,a0
        moveq   #SET_SIZE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts
; The best lap and the best race from switchback.rec …
records_load:
        lea     rec_name,a0
        lea     records,a1
        moveq   #REC_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #REC_SIZE,d0
        bne.s   .none
        cmp.l   #REC_MAGIC,records
        beq.s   .done
.none:  move.l  #REC_MAGIC,records
        clr.l   rec_lap
        clr.l   rec_race
.done:  rts
; … and to it
records_save:
        movem.l d0-d2/a0,-(sp)
        lea     rec_name,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     records,a0
        moveq   #REC_SIZE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; ── The sound ──────────────────────────────────────────────────────────────────

; Your engine, your tyres, the nearest other car's engine and the air are four voices that sound all the time, as loud
; as there is reason to; what happens now and then is on four more
sound_begin:
        movem.l d0/a0-a1,-(sp)
        lea     voices,a1
        moveq   #4-1,d0
.voice: move.l  (a1)+,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  (a1)+,AUD_WAVE(a0)
        move.l  (a1)+,AUD_FILTER(a0)
        move.l  (a1)+,AUD_CUTOFF(a0)
        move.l  (a1)+,AUD_RESONANCE(a0)
        move.l  (a1)+,AUD_PULSEWIDTH(a0)
        clr.l   AUD_VOLUME(a0)
        clr.l   AUD_PAN(a0)
        move.l  #5<<16,AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #80<<16,AUD_RELEASE(a0)
        move.l  #40<<16,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        dbf     d0,.voice
        movem.l (sp)+,d0/a0-a1
        rts
sound_end:
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        moveq   #8-1,d0
.cut:   move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.cut
        rts

; A frame of it
sounds: movem.l d0-d7/a0-a4,-(sp)
        bsr     sfx_on
        move.w  state,d7
        tst.w   bump_mine                       ; what yours has run into, and the ground it came down on
        beq.s   .no_bump
        clr.w   bump_mine
        cmp.w   #ST_RACE,d7
        blo.s   .no_bump
        moveq   #SFX_BUMP,d0
        bsr     sfx
.no_bump:
        tst.w   land_mine
        beq.s   .no_land
        clr.w   land_mine
        cmp.w   #ST_RACE,d7
        blo.s   .no_land
        moveq   #SFX_LAND,d0
        bsr     sfx
.no_land:
        move.w  #256,hush                       ; under the title the cars are heard from further off, and under the
        cmp.w   #ST_COUNT,d7                    ;   sheet not at all
        bhs.s   .heard
        move.w  #96,hush
        cmp.w   #ST_TITLE,d7
        beq.s   .heard
        clr.l   AUD+(V_ENGINE*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_TYRES*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_OTHER*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_AIR*AUD_VOICE)+AUD_VOLUME
        bra     .done
.heard: lea     cars,a4
        move.l  C_SPEED(a4),d0                  ; your engine: higher the faster, gear by gear, …
        cmp.w   #ST_COUNT,d7
        bne.s   .runs
        moveq   #0,d0                           ; (on the grid: as the gas is pressed)
        tst.w   pad_gas
        beq.s   .runs
        move.l  #70*256,d0
.runs:  bsr     note
        tst.w   C_GAS(a4)
        beq.s   .eased
        add.l   #$18000,d0                      ; … a little more with the gas down, and with the wheels in the air
.eased: tst.w   C_ALOFT(a4)
        beq.s   .grounded
        add.l   #$38000,d0
.grounded:
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        move.l  d0,AUD_PITCH(a0)
        moveq   #17,d0
        tst.w   C_GAS(a4)
        beq.s   .soft
        moveq   #24,d0
.soft:  cmp.w   #ST_DONE,d7
        bne.s   .loud
        lsr.l   #1,d0
.loud:  bsr     volume
        move.l  C_SPEED(a4),d1                  ; your tyres: when they are asked for all they hold, and when it brakes
        bpl.s   .forward
        neg.l   d1
.forward:
        asr.l   #8,d1                           ; D1 how fast
        moveq   #0,d0
        tst.w   C_ALOFT(a4)
        bne.s   .no_tyres
        tst.w   C_BRAKE(a4)
        beq.s   .no_brake
        cmp.l   #40,d1
        blo.s   .no_brake
        moveq   #15,d0
.no_brake:
        move.l  hold,d2                         ; (the tyres hold no more than what the wheel asks above this speed)
        divu.l  #TURN,d2
        move.l  d1,d3
        sub.l   d2,d3
        ble.s   .no_tyres
        move.w  C_WHEEL(a4),d2
        bpl.s   .turned
        neg.w   d2
.turned:
        mulu.w  d2,d3
        lsr.l   #8,d3
        lsr.l   #1,d3
        cmp.l   #24,d3
        bls.s   .squeal
        moveq   #24,d3
.squeal:
        cmp.l   d3,d0
        bhs.s   .no_tyres
        move.l  d3,d0
.no_tyres:
        lea     AUD+(V_TYRES*AUD_VOICE),a0
        bsr     volume
        lea     AUD+(V_AIR*AUD_VOICE),a0        ; the air: the wind by its speed, more of it off the ground, and the
        move.l  d1,d0                           ;   rough ground beside the road
        lsr.l   #4,d0
        move.l  d1,d2
        lsl.l   #3,d2
        add.l   #700,d2                         ; D2 how bright
        tst.w   C_ALOFT(a4)
        beq.s   .not_aloft
        addq.l  #8,d0
        add.l   #1200,d2
        bra.s   .air
.not_aloft:
        move.l  C_ASIDE(a4),d3
        bpl.s   .aside
        neg.l   d3
.aside: cmp.l   #HALF+120,d3
        ble.s   .air
        move.l  d1,d0
        lsr.l   #2,d0
        addq.l  #4,d0
        cmp.l   #30,d0
        bls.s   .rough
        moveq   #30,d0
.rough: move.l  #240,d2
.air:   swap    d2
        clr.w   d2
        move.l  d2,AUD_CUTOFF(a0)
        bsr     volume
        move.l  #$7FFFFFFF,d5                   ; the nearest other car: its engine, as loud as it is near and on the
        sub.l   a3,a3                           ;   side it is
        lea     cars+C_SIZE,a1
        move.w  cars_on,d6
        subq.w  #2,d6
        bmi.s   .alone
.other: move.l  C_X(a1),d0
        sub.l   C_X(a4),d0
        bpl.s   .dx
        neg.l   d0
.dx:    move.l  C_Y(a1),d1
        sub.l   C_Y(a4),d1
        bpl.s   .dy
        neg.l   d1
.dy:    cmp.l   d1,d0
        bhs.s   .most
        move.l  d1,d0
.most:  cmp.l   d5,d0
        bhs.s   .further
        move.l  d0,d5
        move.l  a1,a3
.further:
        lea     C_SIZE(a1),a1
        dbf     d6,.other
.alone: lea     AUD+(V_OTHER*AUD_VOICE),a0
        moveq   #0,d0
        move.l  a3,d1
        beq.s   .none
        asr.l   #8,d5
        divu.w  #230,d5
        moveq   #18,d0
        sub.w   d5,d0
        bpl.s   .near
        moveq   #0,d0
.near:  ext.l   d0
        move.l  d0,d4
        move.l  C_SPEED(a3),d0
        bsr     note
        sub.l   #$30000,d0
        move.l  d0,AUD_PITCH(a0)
        move.w  C_SX(a3),d0                     ; (where it is on the screen: so far to a side)
        sub.w   #SW/2,d0
        ext.l   d0
        asl.l   #1,d0
        divs.w  #3,d0
        cmp.w   #80,d0
        ble.s   .pan_1
        moveq   #80,d0
.pan_1: cmp.w   #-80,d0
        bge.s   .pan_2
        moveq   #-80,d0
.pan_2: swap    d0
        clr.w   d0
        move.l  d0,AUD_PAN(a0)
        move.l  d4,d0
.none:  bsr     volume
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The voice at A0 as loud as D0 (of 100), by how loud the sheet has the game (and how near the cars are heard from)
volume: mulu.w  hush,d0
        lsr.l   #8,d0
        mulu.w  set_sound,d0
        lsl.l   #8,d0
        move.l  d0,AUD_VOLUME(a0)
        rts

; An engine at the speed D0 → D0 its note: up through a gear, and down to the next
note:   tst.l   d0
        bpl.s   .ahead
        neg.l   d0
.ahead: divu.w  #GEAR*256/64,d0                 ; (64ths of a gear)
        and.l   #$FFFF,d0
        move.l  d0,d1
        lsr.l   #6,d1                           ; D1 which gear
        cmp.l   #GEARS-1,d1
        bls.s   .gear
        moveq   #GEARS-1,d1
.gear:  move.l  d1,d2
        lsl.l   #6,d2
        sub.l   d2,d0                           ; D0 how far through it
        mulu.l  #10*1024,d0                     ; ten semitones from its bottom to its top, …
        lsl.l   #1,d1
        swap    d1
        clr.w   d1
        add.l   d1,d0                           ; … two higher each gear, …
        add.l   #34<<16,d0                      ; … from a low note
        rts

; D0 = which of the sounds that happen now and then (SFX_…)
sfx:    movem.l d0-d1/a0-a2,-(sp)
        mulu.w  #SFX_SIZE,d0
        lea     sfx_table,a2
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
        move.l  4(a2),AUD_PITCH(a0)
        move.l  12(a2),d1
        lsr.l   #8,d1
        mulu.w  set_sound,d1
        move.l  d1,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  16(a2),AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        clr.l   AUD_PAN(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #15<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     sfx_state,a1                    ; its sweep, frame by frame
        sub.w   #V_SFX,d0
        mulu.w  #12,d0
        add.l   d0,a1
        move.l  a0,(a1)
        move.l  8(a2),4(a1)
        move.w  20(a2),8(a1)
        movem.l (sp)+,d0-d1/a0-a2
        rts
sfx_on: lea     sfx_state,a1
        moveq   #4-1,d0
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
        rts

        data
half_16384ths:  dc.d    0.054931640625                  ; HALF / 16384: the road's half width of a step to its left
between:        dc.w    0,0,2913                        ; from the left edge towards the middle: LINE of HALF (of 32768),
                dc.w    -1,0,1311                       ;   from the middle towards the left edge: DASH of HALF,
                dc.w    -1,5*P_SIZE,1311                ;   towards the right edge,
                dc.w    5*P_SIZE,0,2913                 ;   and from the right edge towards the middle
spr_size:       dc.d    69.82                           ; a car's picture is so many pixels wide where a thing is a
                                                        ;   sixteenth of a pixel large: SPR × 10700 / (16 × SPR_LENS)
drivers:        dc.w    0,244,0,0                       ; each car's engine (more or less than the sheet's), how much of
                dc.w    -6,232,-330,0                   ;   what the road can be taken at its driver dares (of 256) and
                dc.w    -3,238,300,0                    ;   the line he likes: yours when it drives itself, and the
                dc.w    0,242,-200,0                    ;   others, the slowest first
                dc.w    2,246,240,0
                dc.w    4,250,-80,0
; the voices that sound all the time: each its wave, filter, where the filter is, how much it rings and a pulse's width
voices:         dc.l    AUD+(V_ENGINE*AUD_VOICE),WAVE_PULSE,FILTER_LOW,1300<<16,25<<16,30<<16
                dc.l    AUD+(V_TYRES*AUD_VOICE),WAVE_NOISE,FILTER_BAND,2600<<16,30<<16,50<<16
                dc.l    AUD+(V_OTHER*AUD_VOICE),WAVE_PULSE,FILTER_LOW,800<<16,20<<16,40<<16
                dc.l    AUD+(V_AIR*AUD_VOICE),WAVE_NOISE,FILTER_LOW,700<<16,5<<16,50<<16
; those that happen: voice.w, wave.w, pitch.l (semitones), what is added to it a frame, how loud.l, how soon gone.l,
; frames.w and a word of nothing
sfx_table:      dc.w    24,WAVE_SQUARE
                dc.l    69<<16,0,30<<16,300<<16
                dc.w    14,0                            ; three, two, one
                dc.w    24,WAVE_SQUARE
                dc.l    81<<16,0,34<<16,700<<16
                dc.w    40,0                            ; go
                dc.w    27,WAVE_PULSE
                dc.l    76<<16,$8000,26<<16,220<<16
                dc.w    14,0                            ; a lap
                dc.w    27,WAVE_PULSESAWTRI
                dc.l    72<<16,$6000,30<<16,1100<<16
                dc.w    50,0                            ; over the line for the last time
                dc.w    26,WAVE_NOISE
                dc.l    52<<16,-$10000,34<<16,110<<16
                dc.w    6,0                             ; a car
                dc.w    25,WAVE_NOISE
                dc.l    40<<16,-$20000,40<<16,170<<16
                dc.w    9,0                             ; the ground
                dc.w    24,WAVE_SQUARE
                dc.l    84<<16,0,16<<16,60<<16
                dc.w    4,0                             ; a line of the sheet
half_turn:      dc.d    3.141592653589793
as_built:       dc.b    1,1,1,2,1,1,1,1,2,1             ; the setup sheet as it came, …
choices:        dc.b    4,3,3,3,3,4,3,2,3,4             ; … how many choices each of its lines has, …
sheet_first:    dc.b    0,4,7,10,13,16,20,23,25,28      ; … and where among sheet_values they begin
the_code:       dc.b    1,2,1,2,3,3,4
                even
engines:        dc.w    110,THRUST,185,230              ; what they do: the engine,
tyres:          dc.l    1818250000,214,HOLD,256,3376750000,292  ; what the tyres hold, and how fast a driver then dares go,
gravities:      dc.w    140,GRAVITY,480
fields:         dc.w    1,4,6                           ; how many cars,
paces:          dc.w    200,226,256                     ; how hard the others drive (of 256),
lap_counts:     dc.w    1,3,5,9
cameras:        dc.w    200,256,330                     ; how far off the camera is (of 256)
loudness:       dc.w    0,128,256
sticks:         dc.w    256,1,256,0,400,0,640,0         ; how much of the stick is the steering (of 256), and whether little
                                                        ;   of it near the middle
sheet_names:    dc.l    txt_o_engine,txt_o_tyres,txt_o_gravity,txt_o_rivals,txt_o_pace,txt_o_laps,txt_o_camera
                dc.l    txt_o_catch,txt_o_sound,txt_o_stick,txt_o_reset,txt_o_close
sheet_values:   dc.l    txt_gentle,txt_as_built,txt_strong,txt_wild
                dc.l    txt_worn,txt_as_built,txt_sticky
                dc.l    txt_light,txt_as_built,txt_heavy
                dc.l    txt_none,txt_three,txt_five
                dc.l    txt_easy,txt_as_built,txt_hard
                dc.l    txt_1,txt_3,txt_5,txt_9
                dc.l    txt_near,txt_as_built,txt_far
                dc.l    txt_off,txt_on
                dc.l    txt_off,txt_soft,txt_as_built
                dc.l    txt_gently,txt_as_built,txt_sharply,txt_sharpest
cells:          dc.w    4,104,0,6                       ; the race's figures: where each is in the strips (x, how wide, y)
                dc.w    110,100,0,SW/2                  ;   and the x it is written from, round or to: the lap, the
                dc.w    212,104,0,SW-6                  ;   time, the place, the best lap and the speed
                dc.w    4,130,STRIP,6
                dc.w    212,104,STRIP,SW-6
txt_places:     dc.b    "1ST",0,"2ND",0,"3RD",0,"4TH",0,"5TH",0,"6TH",0
txt_counts:     dc.b    "3",0,"2",0,"1",0
txt_go:         dc.b    "GO!",0
txt_name:       dc.b    "SWITCHBACK",0
txt_press:      dc.b    "Z OR A: RACE     ESC: END",0
txt_again:      dc.b    "Z OR A: AGAIN     ESC: THE TITLE",0
txt_lap:        dc.b    "LAP ",0
txt_pos:        dc.b    "POS ",0
txt_kmh:        dc.b    " KM/H",0
txt_best:       dc.b    "BEST ",0
txt_race:       dc.b    "RACE ",0
txt_best_lap:   dc.b    "BEST LAP ",0
txt_best_race:  dc.b    "BEST RACE ",0
txt_record:     dc.b    "A NEW RECORD",0
txt_back:       dc.b    "BACK ON THE ROAD",0
txt_sheet:      dc.b    "THE SETUP SHEET",0
txt_o_engine:   dc.b    "ENGINE",0
txt_o_tyres:    dc.b    "TYRES",0
txt_o_gravity:  dc.b    "GRAVITY",0
txt_o_rivals:   dc.b    "OTHER CARS",0
txt_o_pace:     dc.b    "THEIR DRIVERS",0
txt_o_laps:     dc.b    "LAPS",0
txt_o_camera:   dc.b    "SEEN FROM",0
txt_o_catch:    dc.b    "CATCHING UP",0
txt_o_sound:    dc.b    "SOUND",0
txt_o_stick:    dc.b    "THE STICK STEERS",0
txt_o_reset:    dc.b    "AS IT CAME",0
txt_o_close:    dc.b    "CLOSE IT",0
txt_gentle:     dc.b    "GENTLE",0
txt_as_built:   dc.b    "AS BUILT",0
txt_strong:     dc.b    "STRONG",0
txt_wild:       dc.b    "WILD",0
txt_worn:       dc.b    "WORN",0
txt_sticky:     dc.b    "STICKY",0
txt_light:      dc.b    "THE MOON'S",0
txt_heavy:      dc.b    "HEAVY",0
txt_none:       dc.b    "NONE",0
txt_three:      dc.b    "THREE",0
txt_five:       dc.b    "FIVE",0
txt_easy:       dc.b    "EASY",0
txt_hard:       dc.b    "HARD",0
txt_1:          dc.b    "1",0
txt_3:          dc.b    "3",0
txt_5:          dc.b    "5",0
txt_9:          dc.b    "9",0
txt_near:       dc.b    "NEARER",0
txt_far:        dc.b    "FURTHER OFF",0
txt_off:        dc.b    "OFF",0
txt_on:         dc.b    "ON",0
txt_soft:       dc.b    "SOFT",0
txt_gently:     dc.b    "GENTLY",0
txt_sharply:    dc.b    "SHARPLY",0
txt_sharpest:   dc.b    "SHARPEST",0
cfg_name:       dc.b    "switchback.cfg",0
rec_name:       dc.b    "switchback.rec",0
                even
hues:           dc.b    2,1,0,255,255,255               ; the others' paint, from the first car's: blue,
                dc.b    0,0,2,255,205,255               ;   yellow,
                dc.b    2,0,1,255,216,255               ;   green,
                dc.b    0,0,0,255,255,255               ;   white
                dc.b    0,1,0,160,255,230               ;   and purple
                even
tree_places:    dc.w    300,320, 700,360, 520,690, 380,560, 640,540, 330,740, 720,700, 500,300  ; where in its quarter
tree_sizes:     dc.w    200,700, 250,880, 300,1050                      ; half as wide as it is, and as high
tree_sides:     dc.b    INK_TREE+1,0*P_SIZE,1*P_SIZE,0                  ; a side's colour and its two corners: south,
                dc.b    INK_TREE,1*P_SIZE,2*P_SIZE,0                    ;   east,
                dc.b    INK_TREE+1,2*P_SIZE,3*P_SIZE,0                  ;   north
                dc.b    INK_TREE+2,3*P_SIZE,0*P_SIZE,0                  ;   and west, where the light is from
stretch_parts:  dc.b    0,4*P_SIZE,12*P_SIZE,9*P_SIZE, 0,4*P_SIZE,9*P_SIZE,1*P_SIZE     ; what it is, and its three
                dc.b    1,1*P_SIZE,9*P_SIZE,8*P_SIZE, 1,1*P_SIZE,8*P_SIZE,0*P_SIZE      ;   points: those of the place
                dc.b    1,5*P_SIZE,13*P_SIZE,12*P_SIZE, 1,5*P_SIZE,12*P_SIZE,4*P_SIZE   ;   before, and 8 more those of
                dc.b    2,3*P_SIZE,15*P_SIZE,14*P_SIZE, 2,3*P_SIZE,14*P_SIZE,2*P_SIZE   ;   this one (14 and 15 the
                dc.b    $FF                                                             ;   dash's end, half way)
                even
colours:        incbin  "colours.bin"
road:           incbin  "road.bin"
                even
map:            incbin  "map.bin"
                even
car_file:       incbin  "car.n68m"
car_end:
                even
heights:        incbin  "height.bin"
tiles:          incbin  "tiles.bin"

        bss
shown:          ds.l    1                       ; the pages
drawn:          ds.l    1
cleared:        ds.l    1
last_vbl:       ds.l    1
missed:         ds.l    1
pictures:       ds.l    1                       ; how many have been drawn
car:            ds.l    1                       ; the car, as solid.i has it
turning:        ds.l    1
paint_at:       ds.l    2                       ; which of solid.i's colours the car's paint is, …
paint_was:      ds.l    2                       ; … and what they are
places:         ds.l    1                       ; the road's
parts:          ds.l    1
now:                                            ; the car that is driven, copied from its C_… and back:
place:          ds.l    1                       ;   the road's place it is nearest,
aside:          ds.l    1                       ;   how far to the left of the road's middle it is,
pos_x:          ds.l    1                       ;   where, in 256ths,
pos_y:          ds.l    1
pos_z:          ds.l    1
speed:          ds.l    1                       ;   how fast, in 256ths a frame,
rising:         ds.l    1                       ;   and upwards,
floor_was:      ds.l    1                       ;   how high the ground under it was the frame before,
heading:        ds.l    1                       ;   which way it goes: 2³² once round, against the clock from north,
pitch:          ds.l    1                       ;   how it leans: 65536 once round,
rise:           ds.l    1
thrust:         ds.l    1                       ;   its engine,
wheel:          ds.w    1                       ;   the steering: −256 to 256, more to the left,
gas:            ds.w    1
brake:          ds.w    1
aloft:          ds.w    1
pace:           ds.w    1                       ;   how much of what a place can be taken at its driver dares,
line:           ds.w    1                       ;   and how far to the left of the road's middle he aims
cars:           ds.b    CARS*C_SIZE
order:          ds.l    CARS                    ; they as they are drawn: the furthest first
cam_yaw:        ds.l    1
way_sin:        ds.l    2
way_cos:        ds.l    2
left_r:         ds.l    2
left_u:         ds.l    2
see_x0:         ds.l    1                       ; the part of the world the tiles drawn are in
see_x1:         ds.l    1
see_y0:         ds.l    1
see_y1:         ds.l    1
road_last:      ds.b    8*P_SIZE                ; six points across the road at the place before, …
road_this:      ds.b    8*P_SIZE                ; … and at this one, and the dash's two ends between them
seen:           ds.w    1
shape:          ds.b    4*P_SIZE
tree_points:    ds.b    5*P_SIZE
tile_x:         ds.l    1                       ; the tile whose trees are drawn: where it is, …
tile_y:         ds.l    1
tree_bits:      ds.w    1                       ; … which of its quarters have a tree, …
tree_seed:      ds.w    1                       ; … a number of its own, …
tree_q:         ds.w    1                       ; … and the quarter one has come to
tree_k:         ds.w    6                       ; a step east, north and upwards as it is seen on the screen
trees_drawn:    ds.l    1                       ; (counted)
pad_wheel:      ds.w    1                       ; what you do: the steering, −256 to 256, more to the left, …
pad_gas:        ds.w    1
pad_brake:      ds.w    1
pad_was:        ds.w    1                       ; … the buttons the frame before (Esc is bit 15) …
pad_new:        ds.w    1                       ; … and those pressed just now
itself:         ds.w    1                       ; yours drives itself
robot:          ds.w    1                       ; … in a race too (for trying the game: nothing sets it)
state:          ds.w    1                       ; ST_…
clock:          ds.l    1                       ; frames of it
race_clock:     ds.l    1                       ; frames of the race
finished:       ds.w    1                       ; how many are over the line for the last time
race_auto:      ds.w    1                       ; yours drove itself some of the race
rec_new:        ds.w    1                       ; bit 0 the best lap ever was gone in this race, bit 1 it is the best race
fair:           ds.w    1                       ; the sheet is as it came where it matters for a record
catch:          ds.w    1                       ; how much more (or less) the car driven dares, far behind you (or ahead)
lift:           ds.w    1                       ; a car is just ahead of it, in its way
bump_mine:      ds.w    1                       ; yours has run into a car, or a car into it …
land_mine:      ds.w    1                       ; … or come down on the ground: to be heard
msg_time:       ds.w    1                       ; what there is to tell: for so many frames more, …
msg_ink:        ds.w    1
msg:            ds.b    32
text:           ds.b    64
settings:       ds.l    1                       ; switchback.cfg: SET_MAGIC and the sheet's lines
options:        ds.b    SET_SIZE-4
records:        ds.l    1                       ; switchback.rec: REC_MAGIC, …
rec_lap:        ds.l    1                       ; … the best lap and the best race (frames, 0: none yet)
rec_race:       ds.l    1
set_thrust:     ds.l    1                       ; what the sheet comes to: the engine,
hold:           ds.l    1                       ;   what the tyres hold,
gravity:        ds.l    1
cam_back:       ds.l    1                       ;   where the camera is,
cam_up:         ds.l    1
set_grip:       ds.w    1                       ;   how fast a driver dares go with those tyres (of 256),
set_pace:       ds.w    1                       ;   how hard the others drive,
set_catch:      ds.w    1
stick_gain:     ds.w    1                       ;   how much of the stick is the steering (of 256) and whether little of
stick_curve:    ds.w    1                       ;   it near the middle,
set_sound:      ds.w    1                       ;   how loud it is (of 256),
cars_on:        ds.w    1                       ;   how many cars there are
laps:           ds.w    1                       ;   and how many laps
sheet_line:     ds.w    1
large_wide:     ds.w    1                       ; the large words: how wide they are written, …
large_was:      ds.l    1                       ; … which they are …
large_words:    ds.b    BIG_W*BIG_H             ; … and they
code_keys:      ds.b    CODE_LEN+1
hud_turn:       ds.w    1                       ; which of the race's figures is written anew this frame
msg_serial:     ds.w    1                       ; what there is to tell: which in order
slab_was:       ds.w    1                       ; what is told in the middle: which it is, …
slab_rows:      ds.w    1                       ; … how many rows, …
slab_y:         ds.w    1                       ; … and where on the page
sheet_new:      ds.w    1                       ; the setup sheet is to be written anew
sheet_paper:    ds.b    SHEET_W*SHEET_H
hud_words:      ds.b    2*STRIP*SW              ; the two strips of figures
slab_words:     ds.b    SLAB_H*SLAB_W
hush:           ds.w    1                       ; how much of the cars' sound is heard (of 256)
shake:          ds.w    1                       ; the camera is shaken: so many frames more
sfx_state:      ds.b    4*12                    ; the sounds that happen: each its voice.l, what is added a frame.l, frames.w
leaving:        ds.w    1
had:            ds.w    1
painted:        ds.b    1
                even
table:          ds.b    256
pages:          ds.b    PAGE*3
sheets:         ds.b    CARS*ANGLES*SPR*SPR     ; the cars' pictures

        text
        include "ground.i"
        include "solid.i"
