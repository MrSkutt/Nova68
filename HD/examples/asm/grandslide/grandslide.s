; Grand Slide: a racing game seen from above, in 68040 assembler.
;
; Four cars, three laps, on one of eight tracks bigger than the screen, which scrolls with your car
; several screens each way: the docks, a pine forest, a red desert, a figure eight that crosses itself on
; a bridge, a canyon with a tunnel, a gravel rally through fields, a snowy forest with ice on its road, and a
; meadow with a river the way crosses four times, a big jump over it each time (no bridges).
; Each road's grip is its own (surfaces): on gravel the cars slide more and throw dust, on snow more still,
; slower off the line, and on ice they hardly steer. Oil on the road spins a car going fast round by itself
; (CR_SPIN) as it slides on; a puddle slows it with a splash. The computer drives the other three round the
; track's way (a point every 16 pixels, with the speed each corner can be taken at); bump them, slide in the
; corners, mind the grass and the sand traps, fly off the jumps.
;
; Every car wins points by its place (3, 2, 1) and spends them in the garage after the results: tyres (more
; grip), an engine (quicker off the mark) and a gearbox (a higher top speed), four levels each, the next costing
; its level + 2. The computer's cars spend theirs too, so the winner gets ahead (tune makes the surface's gas,
; drag and grip each car's). A season is eight races, its points the standings, its champion shown after the
; last; it is kept in grandslide.sav, so the game goes on where it was left. On the title N starts a new
; season, G turns the ghost on or off, Delete twice clears the track's records, R makes it wet or dry (wet one
; time in four as a track is chosen): in the rain the road is darker and holds less, spray flies and rain falls
; over the screen (sprites over all), heard; on the snow snow falls. Drawn in layers, back to front:
;
;   the ground        tile layer 1: the road, the kerbs, the grass, the walls and the land around
;   the cars          sprites, priority 2, each turned by the video chip to the way it faces, its shadow
;                     under it and smoke where it slides
;   over them         tile layer 0: a bridge, the trees' crowns and their shadows, a tunnel's roof (the
;                     cars go under them, dimly seen in the tunnel), and a stretch of road raised over the
;                     way where it crosses itself: the cars up there are drawn over it (priority 3) and meet
;                     its own walls (a second map: collup), as a car flying off a jump is drawn over all
;   the HUD           sprites, priority 3: the lap, the place, the time, the start's lights and a map
;
; Each track's records, its fastest lap and race by a player, are kept in grandslide.rec beside the game (on the
; web in the browser's drive): shown on the title, told when one is broken, saved at the results. Deleting the
; file starts them again. The record lap is kept too, as it was driven (a place a frame, ghost<n>.gsg): it
; drives again beside you on each lap, a see-through car (the ghost); with two players each has its own, in its
; own half (one sprite, moved at the bar by the line list).
;
; A big jump (all but Crossways have one) is a big ramp before a gap across the way, water or a chasm, the road
; on a causeway through it: off the ramp a car flies fwd / 16 frames, over the gap at 4/5 of the top speed.
; Too slow, or off the causeway (not going straight), and it falls in: it goes down, smaller and turning, and
; comes back standing on the way LEAP_RUN points before the jump, blinking a while.
;
; The title and the results have a tune (grandslide.n68s, made by make_song.py), played by the ROM's player on
; the chip's first eight voices; in the race only the engines, the tyres and the bumps are heard.
;
; Two can race, on a screen split in two: the line list scrolls the layers to the second player's camera at
; the bar between the halves and moves the cars there to where it sees them (build_split).
;
; Up to four can race over the internet (or on one computer, a window each), each on a machine and a screen of
; their own: ONLINE on the title, where a name, a room and a server are given (online.i, kept in grandslide.net).
; Every machine works out the whole race from everybody's controls, so only those are sent. The computer drives
; the cars nobody has. No garage, records, ghost or season there: all cars are alike.
;
; The arrow keys (or a controller) steer, Up or Z is the gas, Down or X the brake (backing up when
; stopped), Esc gives up the race; the second player W, A, S and D, or a second controller. A controller's
; left stick steers as far as it is pushed, and its triggers are the gas (right) and the brake (left) as far
; as they are pressed. On the title, Left and Right choose the track, Up and Down one player, two or online, Space,
; Return or Z starts the race.
;
; A car's speed is kept along the way it faces and across it: the gas and the brake work along it, and
; across it the tyres take the slide away a little each frame (less on grass and sand), so a car turned
; hard slides out of the corner. The cars bounce off the walls and off each other.
;
; Build:  python3 tools/assets/examples/asm/grandslide/make_assets.py   (the data, already made)
;         python3 tools/assets/examples/asm/grandslide/make_song.py     (the tune, already made)
;         rmac -p -m68040 -i../../../../sdk -o grandslide.n68 grandslide.s

        include "nova68.i"
        include "assets.i"

SW              equ     320
SH              equ     180
NCARS           equ     4
LAPS            equ     3               ; (as it comes: the operator's menu sets laps, 1–9)

; a car
CR_X            equ     0               ; L  where it is, 1/256 pixels
CR_Y            equ     4               ; L
CR_VX           equ     8               ; L  how fast, 1/256 pixels a frame
CR_VY           equ     12              ; L
CR_FWD          equ     16              ; L  its speed along the way it faces …
CR_SIDE         equ     20              ; L  … and across it (its slide), this frame
CR_DIR          equ     24              ; W  the way it faces: 65536ths of a turn, clockwise from the right
CR_STEER        equ     26              ; W  the wheel: −256 (left) – 256 (right)
CR_GAS          equ     28              ; B  the gas …
CR_BRAKE        equ     29              ; B  … and the brake, held
CR_SURF         equ     30              ; W  what it is on: 0 the road, 1 grass (deep snow), 2 sand (gravel, a
                                        ;    snowdrift), 3 ice, 4 oil, 5 a puddle
CR_WAY          equ     32              ; W  the point of the way it is nearest
CR_LAP          equ     34              ; W  the lap it is on: 0 before the line, LAPS+1 finished
CR_HALF         equ     36              ; W  half way round this lap: the line then counts
CR_PLACE        equ     38              ; W  its place now, 1–4
CR_DONE         equ     40              ; W  its place at the finish, 0 = racing
CR_SKILL        equ     42              ; W  the computer's: its speed, 256ths of what the way says
CR_LANE         equ     44              ; W  where across the road it aims, pixels (+ to the right)
CR_STUCK        equ     46              ; W  frames it has hardly moved
CR_BACK         equ     48              ; W  frames left of backing out
CR_HIT          equ     50              ; W  frames left of its bump's sound being kept from playing again
CR_LAPAT        equ     52              ; L  when its lap began (race frames)
CR_BEST         equ     56              ; L  its best lap, frames (0 = none yet)
CR_TIME         equ     60              ; L  when it finished
CR_PUFF         equ     64              ; W  frames to its next puff of smoke
CR_MINE         equ     66              ; W  1 or 2: the first's or the second's of those playing here (its view, its
                                        ;    sounds and words); as CR_HUMAN, but online 0 of the others'
CR_HUMAN        equ     68              ; W  whose it is: 1 or 2 a player's (online 1–4), 0 the computer's
CR_LEVEL        equ     70              ; W  1 on a stretch raised over the way, 0 on the ground
CR_AIR          equ     72              ; W  frames left in the air after a jump
CR_AIRT         equ     74              ; W  how many the jump had
CR_CRASH        equ     76              ; W  fallen in at a big jump: frames since (then −BLINK, blinking, to 0)
CR_SPIN         equ     78              ; W  turning by itself (65536ths of a turn a frame): spun on oil
CR_SIZE         equ     80

; what the ground is (coll): 0 road, 1 grass, 2 sand, 3 a wall, and
CL_RAMP         equ     4               ; a jump's ramp
CL_BIGRAMP      equ     5               ; a big jump's ramp
CL_PIT          equ     6               ; the water or the chasm it goes over: a car there falls in
CL_ICE          equ     7               ; ice on the road
CL_OIL          equ     8               ; oil on it
CL_WATER        equ     9               ; a puddle on it (mud on gravel)
SINK            equ     40              ; frames a car fallen in takes to go down …
CRASH_T         equ     100             ; … and until it is back on the way, LEAP_RUN points before the jump …
BLINK           equ     60              ; … blinking a while, passing through the others

; a player's view of the track: the whole screen, or with two players a half each
VW_CAR          equ     0               ; L  the car it follows
VW_CAMX         equ     4               ; L  where it looks from, 1/256 pixels
VW_CAMY         equ     8               ; L
VW_TOP          equ     12              ; W  its first line on the screen
VW_H            equ     14              ; W  its lines
VW_MSG          equ     16              ; L  a message in its middle …
VW_MSGT         equ     20              ; W  … for so many frames more
VW_SIZE         equ     24
SPLIT           equ     119             ; two players (320 × 240): the bar between the halves, two lines
HALF            equ     119             ; each half's lines

; a track, in the table of tracks
TK_MAP          equ     0               ; L  the ground's map …
TK_TILES        equ     4               ; L  … and tiles
TK_OMAP         equ     8               ; L  what is over the cars: its map …
TK_OTILES       equ     12              ; L  … and tiles
TK_COLL         equ     16              ; L  what the ground is, a byte for 8 × 8 pixels
TK_WAY          equ     20              ; L  the way round
TK_GRID         equ     24              ; L  the four places on the grid
TK_MINI         equ     28              ; L  the minimap
TK_NAME         equ     32              ; L
TK_W            equ     36              ; W  tiles across …
TK_H            equ     38              ; W  … and down
TK_WAYS         equ     40              ; W  points of the way
TK_MINIW        equ     42              ; W
TK_MINIH        equ     44              ; W
TK_COLLUP       equ     48              ; L  what the raised stretch is (its road; the rest walls)
TK_UP0          equ     52              ; W  its first point of the way (−1: none) …
TK_UP1          equ     54              ; W  … and its last
TK_DUST         equ     56              ; W  1: its big jumps are over chasms (dust), 0: over water (a splash)
TK_GROUND       equ     58              ; W  its road: 0 tarmac, 1 gravel, 2 snow (surfaces)
TK_LEAPS        equ     60              ; W  × LEAPS: its big jumps' ramps, their points of the way (−1: none)
LEAPS           equ     4
TK_SIZE         equ     60+(2*LEAPS)
REC_TRACKS      equ     16              ; room in grandslide.rec for this many tracks (more can come)
REC_SIZE        equ     4+(REC_TRACKS*8)
REC_MAGIC       equ     $47535231       ; "GSR1"
TRACKS          equ     8

; a point of the way
WP_X            equ     0               ; W
WP_Y            equ     2               ; W
WP_NX           equ     4               ; B  the normal × 100, to the right of the way
WP_NY           equ     5               ; B
WP_SPEED        equ     6               ; B  0–255 of the top speed
WP_DIR          equ     7               ; B
WP_SIZE         equ     8

; how a car goes: on the road, on grass, on sand
TURN            equ     560             ; 65536ths of a turn a frame, the wheel full over
TURN_SPEED      equ     128             ; slower than this it turns less
BRAKE           equ     36
REVERSE         equ     260             ; the fastest backwards
CAR_R           equ     10              ; two cars touch nearer than twice this (pixels)
LEAD            equ     22              ; the camera looks this many frames ahead of the car

; a puff of smoke or dust
PT_X            equ     0               ; L  1/256 pixels
PT_Y            equ     4
PT_AGE          equ     8               ; W  frames; 0 = none
PT_KIND         equ     10              ; W  0 smoke, 1 dust
PT_SIZE         equ     12
MAX_PUFF        equ     32
PUFF_LIFE       equ     28

; the sprites, back to front
SPR_PUFF        equ     0               ; MAX_PUFF smoke and dust, priority 2
SPR_SHADOW      equ     32              ; the cars' shadows
SPR_CAR         equ     36              ; the cars
SPR_LIGHT       equ     40              ; the start's three lights, priority 3
SPR_MAP         equ     44              ; the minimap …
SPR_DOT         equ     45              ; … and the cars on it
SPR_PANEL       equ     49              ; eight dark panels behind words
SPR_TITLE       equ     57              ; the title's big letters (GRAND SLIDE: 11, the space one)
SPR_GHOST       equ     SPR_TITLE       ; (in a race) the record lap's ghost
SPR_TEXT        equ     68              ; the little letters
SPR_RAIN        equ     200             ; (in a race, far above its words) rain or snow falling, DROPS of it
DROPS           equ     48
SPR_END         equ     255
SPR_DIVIDER     equ     255             ; two players: the bar between the halves

; the garage: three upgrades a car can have, each to UP_MAX levels, the next costing its level + 2 points
UP_TYRES        equ     0               ; grip: 1/8 more a level
UP_ENGINE       equ     1               ; gas 6/64, drag 4/64 more a level: quicker off the mark, a little faster
UP_GEARBOX      equ     2               ; drag 3/64 less a level: a higher top speed
UP_MAX          equ     4

; the operator's settings (the secret menu: ← → ← → ↑ ↑ ↓ on the title), a byte each, kept in grandslide.cfg
OPT_LAPS        equ     0               ; laps − 1
OPT_SPEED       equ     1               ; your top speed: 70 + 10 · n %
OPT_RIVALS      equ     2               ; the computer's: the same
OPT_SKILL       equ     3               ; the computer's skill: easy, normal, hard, maniac
OPT_CATCHUP     equ     4               ; how much faster it is behind you, slower ahead: off, low, normal, high
OPT_GRIP        equ     5               ; every car's grip: 60 + 10 · n %
OPT_AIR         equ     6               ; how long a jump: 50 + 25 · n %
OPT_BUMP        equ     7               ; 1: the cars bump each other (0: they pass through)
OPT_WEATHER     equ     8               ; random, dry, wet
OPT_OIL         equ     9               ; 1: oil spins a car round (0: it is road)
OPT_MUSIC       equ     10              ; 1: the title's tune
OPT_SIZE        equ     11              ; the cars drawn 100, 125, 150 % big
OPT_SOUND       equ     12              ; the sound test's sound
OPTS            equ     16
OPTS_MAGIC      equ     $47534F31      ; "GSO1"
SERVICE_LINES   equ     8               ; the menu's lines shown at once

; a season: TRACKS races, the points of each and the upgrades bought kept in grandslide.sav (season … totals)
SAVE_MAGIC      equ     $47535331       ; "GSS1"
SAVE_SIZE       equ     4+2+2+(NCARS*4)+(NCARS*2)+(NCARS*2)

; a ghost: the record lap, a sample a frame from the line on (ghost<n>.gsg holds the track's)
GH_MAGIC        equ     0               ; L  "GSG1"
GH_LAP          equ     4               ; L  the lap's frames: the track's record
GH_N            equ     8               ; L  samples
GH_HEAD         equ     12
GS_X            equ     0               ; W  pixels
GS_Y            equ     2               ; W
GS_DIR          equ     4               ; W
GS_H            equ     6               ; B  how high in the air, 255: not there (fallen in)
GS_LEVEL        equ     7               ; B
GS_SIZE         equ     8
GHOST_MAX       equ     3600            ; a lap of a minute at the most
GHOST_MAGIC     equ     $47534731       ; "GSG1"
GHOST_ALPHA     equ     120             ; see-through

PRIO2           equ     SPR_ON|(2<<SPR_PRIO)
PRIO3           equ     SPR_ON|(3<<SPR_PRIO)

; the controls, bit numbers in joy and joy_new
IN_LEFT         equ     0
IN_RIGHT        equ     1
IN_GAS          equ     2
IN_BRAKE        equ     3
IN_FIRE         equ     4
IN_ESC          equ     5
IN_UP           equ     6
IN_DOWN         equ     7

; the game's states
ST_TITLE        equ     0               ; the cars race by themselves; choose a track
ST_COUNT        equ     1               ; three red lights, then green
ST_RACE         equ     2
ST_FINISH       equ     3               ; you are over the line: the others finish
ST_RESULTS      equ     4

V_ENGINE        equ     20              ; your engine
V_SKID          equ     21              ; your tyres sliding
V_OTHERS        equ     22              ; the nearest other car's engine (two players: the second's)
V_SKID2         equ     23              ; two players: the second's tyres
V_RAIN          equ     19              ; rain falling

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        clr.w   VID_CTRL(a5)                    ; no bitmap: the tiles cover the screen
        move.l  #$FF203020,VID_BACKDROP(a5)
        lea     palette,a0
        lea     VID_PALETTE(a5),a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        bsr     clear_sprites
        bsr     init_sound
        bsr     load_records
        bsr     load_season
        bsr     load_options
        bsr     net_load
        move.w  #-1,ghost_track
        move.l  #$1986,seed
        clr.w   track_no
        move.w  #1,players

; ════════════════════════════════════════════════════════════════════════
; The title: the four cars race by themselves on the track chosen
; ════════════════════════════════════════════════════════════════════════

title:  move.w  #ST_TITLE,state
        move.l  #-1,ghost_pos
        bsr     clear_sprites
        bsr     music
        moveq   #1,d0
        bsr     set_screen
        move.w  track_no,d0
        bsr     load_track
        bsr     grid_cars
        bsr     quiet
        bsr     random                          ; the weather: wet one time in four
        moveq   #0,d1
        and.w   #3,d0
        bne.s   .dry
        moveq   #1,d1
.dry:   move.w  d1,weather
        move.b  opts+OPT_WEATHER,d0             ; (the operator's: always dry, always wet)
        beq.s   .rolled
        subq.b  #1,d0
        ext.w   d0
        move.w  d0,weather
.rolled:
        bsr     paint_weather
        clr.w   title_t
.loop:  bsr     next_frame
        addq.w  #1,title_t
        move.b  joy_new,d0                      ; the operator's code (← → ← → ↑ ↑ ↓): the secret menu
        bsr     code_step
        beq.s   .nocode
        moveq   #2,d1                           ; (its two ups: the players as they were)
        bsr     choose_mode
        bra     service
.nocode:
        btst    #IN_LEFT,joy_new
        beq.s   .noleft
        subq.w  #1,track_no
        bpl.s   .other
        move.w  #TRACKS-1,track_no
        bra.s   .other
.noleft:
        btst    #IN_RIGHT,joy_new
        beq.s   .noright
        addq.w  #1,track_no
        cmp.w   #TRACKS,track_no
        blo.s   .other
        clr.w   track_no
.other: moveq   #6,d0
        bsr     sfx
        bra     title
.noright:
        moveq   #1,d1                           ; up or down: one player, two, or online
        btst    #IN_DOWN,joy_new
        bne.s   .mode
        moveq   #2,d1
        btst    #IN_UP,joy_new
        beq.s   .same
.mode:  bsr     choose_mode
        moveq   #6,d0
        bsr     sfx
        bsr     grid_cars
.same:  bsr     title_keys                      ; N, G, Del
        move.l  d0,d4
        btst    #0,d4                           ; N: a new season
        beq.s   .season
        bsr     new_season
        moveq   #6,d0
        bsr     sfx
.season:
        btst    #1,d4                           ; G: the ghost on or off
        beq.s   .ghost
        eor.w   #1,sv_ghost
        bsr     save_season
        moveq   #6,d0
        bsr     sfx
.ghost: btst    #2,d4                           ; R: wet or dry
        beq.s   .weather
        eor.w   #1,weather
        bsr     paint_weather
        moveq   #6,d0
        bsr     sfx
.weather:
        tst.w   del_armed
        beq.s   .unarmed
        subq.w  #1,del_armed
.unarmed:
        btst    #3,d4                           ; Del, Del: this track's records cleared
        beq.s   .keep
        tst.w   del_armed
        bne.s   .clear
        move.w  #150,del_armed
        bra.s   .keep
.clear: clr.w   del_armed
        bsr     clear_records
        moveq   #2,d0
        bsr     sfx
.keep:  btst    #IN_FIRE,joy_new
        beq.s   .stay
        cmp.w   #2,title_mode
        bne     race
        bsr     quiet
        bra     online
.stay:
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        bsr     title_text
        bra     .loop

; D1 = how many further on (1, or 2: one back) in one player, two, online: chosen
choose_mode:
        add.w   title_mode,d1
        cmp.w   #3,d1
        blo.s   .in
        subq.w  #3,d1
.in:    move.w  d1,title_mode
        move.w  #1,players
        cmp.w   #1,d1
        bne.s   .one
        move.w  #2,players
.one:   rts

title_text:
        movem.l d0-d7/a0-a2,-(sp)
        lea     txt_title(pc),a2                ; the big letters, rocking
        moveq   #0,d6
.letter:
        moveq   #0,d0
        move.b  (a2,d6.w),d0
        beq.s   .letters
        move.w  d6,d0
        mulu.w  #S_TITLE_1-S_TITLE_0,d0
        lea     sprites+S_TITLE_0,a0
        add.l   d0,a0
        move.w  title_t,d0
        lsl.w   #2,d0
        move.w  d6,d1
        mulu.w  #24,d1
        add.w   d1,d0
        lsl.w   #8,d0
        bsr     sincos                          ; D2 = sin · 16384
        asr.l   #8,d2
        asr.l   #4,d2                           ; ±4
        add.l   #24,d2
        move.l  d6,d1
        mulu.w  #24,d1
        add.l   #(SW-(TITLE_LETTERS*24))/2,d1
        move.l  #(S_TITLE_0_W<<16)|S_TITLE_0_H,d3
        move.l  #PRIO3,d4
        move.l  d6,d0
        add.l   #SPR_TITLE,d0
        bsr     put_sprite
        addq.w  #1,d6
        bra.s   .letter
.letters:
        bsr     clear_text
        lea     line_buf,a1                     ; < THE TRACK'S NAME >
        move.b  #'<',(a1)+
        move.b  #' ',(a1)+
        move.l  track,a0
        move.l  TK_NAME(a0),a0
.name:  move.b  (a0)+,(a1)+
        bne.s   .name
        move.b  #' ',-1(a1)
        move.b  #'>',(a1)+
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|78,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #0,d0                           ; the words over dark panels
        move.l  #((SW/2-108)<<16)|63,d1
        move.l  #(216<<16)|61,d2
        bsr     panel
        moveq   #1,d0
        move.l  #(16<<16)|130,d1
        move.l  #(288<<16)|44,d2
        bsr     panel
        lea     line_buf,a1                     ; RACE 3 OF 7: the season's
        lea     txt_racen(pc),a0
        bsr     copy
        move.w  sv_race,d0
        addq.w  #1,d0
        moveq   #1,d1
        bsr     digits
        lea     txt_of(pc),a0
        bsr     copy
        moveq   #TRACKS,d0
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|67,d1
        moveq   #0,d2
        bsr     text_centred
        lea     txt_one(pc),a0                  ; one player, two, or online
        move.w  title_mode,d0
        beq.s   .players
        lea     txt_two(pc),a0
        subq.w  #1,d0
        beq.s   .players
        lea     txt_online(pc),a0
.players:
        move.l  #(SW/2)<<16|89,d1
        moveq   #0,d2
        bsr     text_centred
        lea     line_buf,a1                     ; the track's records
        lea     txt_records(pc),a0
        bsr     copy
        moveq   #0,d4
        bsr     record_time
        lea     txt_race(pc),a0
        bsr     copy
        moveq   #1,d4
        bsr     record_time
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|100,d1
        moveq   #0,d2
        bsr     text_centred
        move.w  weather,d0                      ; R WEATHER: DRY (RAIN; on snow CLEAR, SNOW)
        cmp.w   #2,ground
        bne.s   .wet
        addq.w  #2,d0
.wet:   lsl.w   #2,d0
        lea     txt_weathers(pc),a0
        move.l  (a0,d0.w),a0
        move.l  #(SW/2)<<16|111,d1
        moveq   #0,d2
        bsr     text_centred
        move.w  title_t,d0
        and.w   #32,d0
        bne.s   .blink
        lea     txt_press(pc),a0
        move.l  #(SW/2)<<16|135,d1
        moveq   #1,d2
        bsr     text_centred
.blink: lea     txt_keys(pc),a0
        move.l  #(SW/2)<<16|148,d1
        moveq   #0,d2
        bsr     text_centred
        lea     txt_options(pc),a0              ; G GHOST: ON - N NEW SEASON - DEL RECORDS
        tst.w   sv_ghost
        bne.s   .on
        lea     txt_options0(pc),a0
.on:    moveq   #0,d2
        tst.w   del_armed
        beq.s   .opts
        lea     txt_delagain(pc),a0
        moveq   #1,d2
.opts:  move.l  #(SW/2)<<16|161,d1
        bsr     text_centred
        movem.l (sp)+,d0-d7/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; A race
; ════════════════════════════════════════════════════════════════════════
race:   bsr     clear_sprites
        rom     ROM_MUSICSTOP                   ; the race: only the engines
        clr.w   music_on
        clr.w   net_run                         ; online: as the host's word to start says
        tst.w   net_go
        beq.s   .here
        bsr     net_setup
.here:  clr.b   rec_new
        moveq   #0,d0                           ; the laps the operator set
        move.b  opts+OPT_LAPS,d0
        addq.w  #1,d0
        move.w  d0,laps
        move.l  #-1,ghost_pos
        clr.l   lap_n
        tst.w   net_run                         ; (no ghost there)
        bne.s   .noghost
        bsr     load_ghost
.noghost:
        move.w  players,d0
        bsr     set_screen
        bsr     grid_cars
        tst.w   net_run
        beq.s   .view
        bsr     net_my_car
        move.l  a0,views+VW_CAR
.view:
        clr.l   race_t
        clr.w   places_done
        move.w  #ST_COUNT,state
        clr.w   count_t
        bsr     snap_camera
        bsr     start_weather
.count: bsr     race_frame
        btst    #IN_ESC,joy_new
        bne     .giveup
        lea     cars,a0                         ; held at the line: only the players' engines rev
        moveq   #NCARS-1,d7
.held:  tst.w   CR_HUMAN(a0)
        beq.s   .ai0
        bsr     player_controls
        clr.w   CR_STEER(a0)
.ai0:   lea     CR_SIZE(a0),a0
        dbf     d7,.held
        move.w  count_t,d0
        ext.l   d0
        divu.w  #60,d0
        swap    d0
        tst.w   d0                              ; a light each second, a beep with it
        bne.s   .nobeep
        swap    d0
        cmp.w   #3,d0
        bhs.s   .go
        moveq   #0,d0
        bsr     sfx
        bra.s   .nobeep
.go:    moveq   #1,d0
        bsr     sfx
        move.w  #ST_RACE,state
        lea     txt_go(pc),a0
        bsr     message
        bra.s   .racing
.nobeep:
        addq.w  #1,count_t
        bsr     draw_world
        bsr     race_text
        bsr     net_tags
        bsr     draw_weather
        bra.s   .count

.racing:
        bsr     race_frame
        btst    #IN_ESC,joy_new
        bne     .giveup
        addq.l  #1,race_t
        cmp.w   #ST_RESULTS,state
        beq     results
        lea     cars,a0                         ; the players drive theirs, the computer the rest (and
        moveq   #NCARS-1,d7                     ; a player's once over the line)
.drive: tst.w   CR_HUMAN(a0)
        beq.s   .ai
        tst.w   CR_DONE(a0)
        bne.s   .ai
        bsr     player_controls
        bra.s   .driven
.ai:    bsr     ai_drive
.driven:
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     record_laps
        bsr     check_finish
        bsr     draw_world
        bsr     race_text
        bsr     net_tags
        bsr     draw_weather
        bra.s   .racing
.giveup:
        tst.w   net_run
        bne     net_ended
        bsr     keep_records                    ; (a record broken before giving up kept)
        bra     title

; A race's next frame: here at once, online when everyone's controls for it have come
race_frame:
        tst.w   net_run
        beq     next_frame
        bra     net_frame

; Every player over the line: the others finish too (or 8 seconds pass), then the results
check_finish:
        movem.l d0/a0,-(sp)
        cmp.w   #ST_RACE,state
        bne.s   .after
        lea     cars,a0
        moveq   #NCARS-1,d0
.each:  tst.w   CR_HUMAN(a0)
        beq.s   .next
        tst.w   CR_DONE(a0)
        beq.s   .racing                         ; (a player still racing)
.next:  lea     CR_SIZE(a0),a0
        dbf     d0,.each
        move.w  #ST_FINISH,state
        move.w  #8*60,finish_t
        bra.s   .done
.racing:
        tst.w   net_run
        beq.s   .done
        bsr     net_hurry
        bra.s   .done
.after: cmp.w   #ST_FINISH,state
        bne.s   .done
        subq.w  #1,finish_t
        beq.s   .show
        cmp.w   #NCARS,places_done
        blo.s   .done
        cmp.w   #6*60,finish_t                  ; all in: a moment more, then the results
        bls.s   .show
        move.w  #6*60,finish_t
        bra.s   .done
.show:  move.w  #ST_RESULTS,state
.done:  movem.l (sp)+,d0/a0
        rts

; The places at the end, then on to the next track
results:
        tst.w   net_run
        bne     net_results
        bsr     clear_sprites
        bsr     quiet
        bsr     music
        move.l  #-1,ghost_pos
        bsr     keep_records
        bsr     award
        moveq   #1,d0                           ; (the whole screen again)
        bsr     set_screen
.loop:  bsr     next_frame
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        bsr     results_text
        btst    #IN_FIRE,joy_new
        beq.s   .loop
        bra     garage

; The title's tune, round and round (on from where it is if it plays already: a track chosen does not start it
; again); the music has the chip's first eight voices
music:  movem.l d0-d1/a0,-(sp)
        tst.w   music_on
        bne.s   .on
        tst.b   opts+OPT_MUSIC                  ; (the operator's: no tune)
        beq.s   .on
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        move.w  #1,music_on
.on:    movem.l (sp)+,d0-d1/a0
        rts

; D0 = 1: one view, the whole of a 320 × 180 screen; 2: two, a half each of a 320 × 240 one, the line list
; splitting it (build_split) with a bar between them
set_screen:
        movem.l d0/a0/a5,-(sp)
        lea     VID,a5
        move.w  d0,views_on
        lea     views,a0
        move.l  #cars,VW_CAR(a0)
        clr.w   VW_TOP(a0)
        clr.w   VW_MSGT(a0)
        clr.w   VW_SIZE+VW_MSGT(a0)
        cmp.w   #2,d0
        beq.s   .two
        clr.w   VID_MODE(a5)
        move.w  #SH,scr_h
        move.w  #SH,VW_H(a0)
        clr.w   VID_CTRL(a5)
        clr.w   VID_SPRITE+(SPR_DIVIDER*VID_SPRITE_SIZE)+SPR_CTRL(a5)
        bra.s   .done
.two:   move.w  #4,VID_MODE(a5)                 ; 320 × 240
        move.w  #240,scr_h
        move.w  #HALF,VW_H(a0)
        lea     VW_SIZE(a0),a0
        move.l  #cars+CR_SIZE,VW_CAR(a0)
        move.w  #SPLIT+2,VW_TOP(a0)
        move.w  #HALF,VW_H(a0)
        move.w  #COP_END,split
        move.l  #split,VID_COPPER(a5)
        move.w  #VID_CTRL_COPPER,VID_CTRL(a5)
        lea     VID_SPRITE+(SPR_DIVIDER*VID_SPRITE_SIZE)(a5),a0
        move.l  #sprites+S_BAR,SPR_IMAGE(a0)
        move.l  #(S_BAR_W<<16)|S_BAR_H,SPR_W(a0)
        move.l  #(SW/8)<<16,SPR_SCALEX(a0)      ; across the screen …
        move.l  #$4000,SPR_SCALEY(a0)           ; … two lines high
        move.l  #((SW/2)-4)<<16,SPR_X(a0)
        move.l  #(SPLIT+1-4)<<16,SPR_Y(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
.done:  movem.l (sp)+,d0/a0/a5
        rts

; ════════════════════════════════════════════════════════════════════════
; The track
; ════════════════════════════════════════════════════════════════════════

; D0 = which: its tiles in the two layers, and what the cars need of it
load_track:
        movem.l d0-d1/a0-a1/a5,-(sp)
        lea     VID,a5
        lea     tracks,a0
        mulu.w  #TK_SIZE,d0
        add.l   d0,a0
        move.l  a0,track
        move.w  TK_WAYS(a0),ways_n
        move.l  TK_WAY(a0),ways
        move.l  TK_COLL(a0),coll
        move.l  TK_COLL(a0),coll_cur
        move.l  TK_COLLUP(a0),collup
        move.w  TK_UP0(a0),up0
        move.w  TK_UP1(a0),up1
        move.l  TK_LEAPS(a0),leaps
        move.l  TK_LEAPS+4(a0),leaps+4
        move.w  TK_GROUND(a0),ground
        move.w  TK_W(a0),d0
        add.w   d0,d0
        move.w  d0,coll_w                       ; 8 × 8 cells across
        move.w  TK_H(a0),d0
        add.w   d0,d0
        move.w  d0,coll_h
        moveq   #0,d0
        move.w  TK_W(a0),d0
        lsl.l   #4,d0
        sub.l   #SW,d0
        lsl.l   #8,d0
        move.l  d0,cam_maxx
        moveq   #0,d0
        move.w  TK_H(a0),d0
        lsl.l   #4,d0
        sub.l   #SH,d0
        lsl.l   #8,d0
        move.l  d0,cam_maxy
        lea     VID_TILE(a5),a1                 ; layer 0: what is over the cars
        move.w  TK_W(a0),TL_MAPW(a1)
        move.w  TK_H(a0),TL_MAPH(a1)
        move.l  TK_OMAP(a0),TL_MAP(a1)
        move.l  TK_OTILES(a0),TL_TILES(a1)
        move.w  #TL_ON|TL_16,TL_CTRL(a1)
        lea     VID_TILE+VID_TILE_SIZE(a5),a1   ; layer 1: the ground
        move.w  TK_W(a0),TL_MAPW(a1)
        move.w  TK_H(a0),TL_MAPH(a1)
        move.l  TK_MAP(a0),TL_MAP(a1)
        move.l  TK_TILES(a0),TL_TILES(a1)
        move.w  #TL_ON|TL_16,TL_CTRL(a1)
        movem.l (sp)+,d0-d1/a0-a1/a5
        rts

; The cars on the grid, still, before the line; you in the second row
grid_cars:
        movem.l d0-d7/a0-a3,-(sp)
        lea     cars,a0
        move.w  #NCARS*CR_SIZE/2-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        lea     cars,a0
        move.l  track,a1
        move.l  TK_GRID(a1),a1
        lea     grid_order(pc),a2
        cmp.w   #2,players
        bne.s   .order
        lea     grid_order2(pc),a2
.order: tst.w   net_run
        beq.s   .places
        bsr     net_order
.places:
        moveq   #0,d7
.car:   moveq   #0,d0
        move.b  (a2,d7.w),d0
        lsl.w   #3,d0                           ; 8 bytes a place
        move.w  (a1,d0.w),d1
        ext.l   d1
        lsl.l   #8,d1
        add.l   #128,d1
        move.l  d1,CR_X(a0)
        move.w  2(a1,d0.w),d1
        ext.l   d1
        lsl.l   #8,d1
        add.l   #128,d1
        move.l  d1,CR_Y(a0)
        move.w  4(a1,d0.w),CR_DIR(a0)
        move.w  #1,CR_HALF(a0)                  ; the line ahead begins lap 1
        move.w  d7,d0
        add.w   d0,d0
        lea     skills(pc),a3
        move.w  (a3,d0.w),CR_SKILL(a0)
        move.w  d7,d0
        addq.w  #1,d0
        move.w  d0,CR_PLACE(a0)
        move.w  d7,d0
        mulu.w  #7,d0
        move.w  d0,CR_PUFF(a0)
        bsr     nearest_way
        lea     CR_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #NCARS,d7
        blo.s   .car
        tst.w   net_run
        beq.s   .here
        bsr     net_cars
        bra.s   .one
.here:  move.w  #1,cars+CR_HUMAN                ; the first car yours, the second the second player's
        move.w  #1,cars+CR_MINE
        cmp.w   #2,players
        bne.s   .one
        move.w  #2,cars+CR_SIZE+CR_HUMAN
        move.w  #2,cars+CR_SIZE+CR_MINE
.one:   movem.l (sp)+,d0-d7/a0-a3
        rts

; the computer's cars, how fast (256ths of what the way allows; yours is not used)
skills: dc.w    256,250,262,244
grid_order:
        dc.b    2,0,1,3                         ; you in the second row, the others round you
grid_order2:
        dc.b    2,3,0,1                         ; two players: the second row theirs
        even

; The point of the way nearest the car in A0, looked for all round (at the start)
nearest_way:
        movem.l d0-d6/a1,-(sp)
        move.l  ways,a1
        move.l  CR_X(a0),d4
        asr.l   #8,d4
        move.l  CR_Y(a0),d5
        asr.l   #8,d5
        move.l  #$7FFFFFFF,d6
        moveq   #0,d3
        move.w  ways_n,d2
        subq.w  #1,d2
.way:   move.w  WP_X(a1),d0
        ext.l   d0
        sub.l   d4,d0
        muls.l  d0,d0
        move.w  WP_Y(a1),d1
        ext.l   d1
        sub.l   d5,d1
        muls.l  d1,d1
        add.l   d1,d0
        cmp.l   d6,d0
        bhs.s   .far
        move.l  d0,d6
        move.w  ways_n,d0
        subq.w  #1,d0
        sub.w   d2,d0
        move.w  d0,d3
.far:   addq.l  #WP_SIZE,a1
        dbf     d2,.way
        move.w  d3,CR_WAY(a0)
        movem.l (sp)+,d0-d6/a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The drivers
; ════════════════════════════════════════════════════════════════════════

; A player's car (A0), from their controls: the first's or the second's
player_controls:
        tst.w   net_run
        bne     net_controls
        cmp.w   #2,CR_HUMAN(a0)
        beq.s   .two
        move.b  gas_in+1,CR_GAS(a0)             ; (0–255: a trigger's as far as it is pressed)
        move.b  brake_in+1,CR_BRAKE(a0)
        move.w  steer_in,CR_STEER(a0)
        rts
.two:   move.b  gas2+1,CR_GAS(a0)
        move.b  brake2+1,CR_BRAKE(a0)
        move.w  steer2,CR_STEER(a0)
        rts

; The computer drives the car in A0: it aims a little way ahead along the way (at its lane across the
; road), as fast as the corner coming allows
ai_drive:
        movem.l d0-d7/a1,-(sp)
        tst.w   CR_CRASH(a0)                    ; fallen in: nothing to drive
        ble.s   .whole
        clr.w   CR_STUCK(a0)
        clr.w   CR_BACK(a0)
        bra     .done
.whole: tst.w   CR_BACK(a0)                     ; backing out of where it got stuck
        beq.s   .ahead
        subq.w  #1,CR_BACK(a0)
        clr.b   CR_GAS(a0)
        st      CR_BRAKE(a0)
        neg.w   CR_STEER(a0)
        bra     .done
.ahead: move.l  ways,a1
        move.l  CR_FWD(a0),d0                   ; further ahead the faster it goes
        bpl.s   .fwd
        moveq   #0,d0
.fwd:   lsr.l   #8,d0
        addq.w  #2,d0
        add.w   CR_WAY(a0),d0
        bsr     way_at                          ; A1 = that point
        move.w  CR_LANE(a0),d1
        move.b  WP_NX(a1),d2
        ext.w   d2
        muls.w  d1,d2
        divs.w  #100,d2
        add.w   WP_X(a1),d2                     ; where it aims
        move.w  CR_LANE(a0),d1
        move.b  WP_NY(a1),d3
        ext.w   d3
        muls.w  d1,d3
        divs.w  #100,d3
        add.w   WP_Y(a1),d3
        move.l  CR_X(a0),d0
        asr.l   #8,d0
        ext.l   d2
        sub.l   d0,d2                           ; D2 = dx
        move.l  CR_Y(a0),d0
        asr.l   #8,d0
        ext.l   d3
        sub.l   d0,d3                           ; D3 = dy
        move.l  d2,d0
        move.l  d3,d1
        bsr     atan2                           ; D0 = the way to it
        sub.w   CR_DIR(a0),d0                   ; how far round from where it faces
        asr.w   #4,d0
        cmp.w   #256,d0
        ble.s   .notright
        move.w  #256,d0
.notright:
        cmp.w   #-256,d0
        bge.s   .notleft
        move.w  #-256,d0
.notleft:
        move.w  d0,CR_STEER(a0)
        ; how fast: what the way two points ahead says, by its skill
        move.w  CR_WAY(a0),d0
        addq.w  #2,d0
        bsr     way_at
        moveq   #0,d1
        move.b  WP_SPEED(a1),d1
        mulu.w  #TOP_SPEED,d1
        lsr.l   #8,d1
        move.w  CR_SKILL(a0),d2
        cmp.w   #ST_RACE,state                  ; racing: a little faster behind you, slower ahead
        blo.s   .skill
        bsr     catch_up
.skill: mulu.w  d2,d1
        lsr.l   #8,d1                           ; D1 = the speed it wants …
        move.l  a1,-(sp)                        ; … more on better tyres
        bsr     kit_of
        moveq   #0,d2
        move.b  UP_TYRES(a1),d2
        lsl.w   #2,d2
        add.w   #64,d2
        mulu.w  d2,d1
        lsr.l   #6,d1
        move.l  (sp)+,a1
        bsr     rival_pace                      ; (the operator's: its top speed, its skill)
        tst.w   weather                         ; (wet: 7/8 of it, but on snow)
        beq.s   .dry
        cmp.w   #2,ground
        beq.s   .dry
        move.l  d1,d2
        lsr.l   #3,d2
        sub.l   d2,d1
.dry:
        move.l  CR_FWD(a0),d0
        cmp.l   d1,d0
        slt     CR_GAS(a0)
        add.l   #90,d1
        cmp.l   d1,d0
        sgt     CR_BRAKE(a0)
        ; stuck against something: back out
        cmp.w   #ST_COUNT,state
        beq.s   .lane
        move.l  CR_FWD(a0),d0
        bpl.s   .abs
        neg.l   d0
.abs:   cmp.l   #40,d0
        bhs.s   .moving
        addq.w  #1,CR_STUCK(a0)
        cmp.w   #50,CR_STUCK(a0)
        blo.s   .lane
        clr.w   CR_STUCK(a0)
        move.w  #40,CR_BACK(a0)
        bra.s   .lane
.moving:
        clr.w   CR_STUCK(a0)
.lane:  move.l  frame,d0                        ; a new lane now and then
        add.w   CR_SKILL(a0),d0
        and.w   #255,d0
        bne.s   .done
        bsr     random
        and.w   #31,d0
        sub.w   #16,d0
        move.w  d0,CR_LANE(a0)
.done:  movem.l (sp)+,d0-d7/a1
        rts

; D2 = the car's skill → D2 changed by how far it is behind or ahead of the players' first (in points of the way)
catch_up:
        movem.l d0-d1/a1,-(sp)
        lea     cars,a1
        moveq   #-1,d1
.each:  tst.w   CR_HUMAN(a1)
        beq.s   .next
        bsr     progress_of                     ; (A1) → D0
        cmp.l   d1,d0
        ble.s   .next
        move.l  d0,d1
.next:  lea     CR_SIZE(a1),a1
        cmp.l   #cars+(NCARS*CR_SIZE),a1
        blo.s   .each
        tst.l   d1                              ; (no player left, online: as it is)
        bmi.s   .none
        move.l  a0,a1
        bsr     progress_of
        sub.l   d0,d1                           ; how far the players are ahead of it
        add.l   d1,d1
        moveq   #0,d0                           ; at most so much (the operator's catch-up)
        move.b  opts+OPT_CATCHUP,d0
        move.b  catchups(pc,d0.w),d0
        cmp.l   d0,d1
        ble.s   .most
        move.l  d0,d1
.most:  neg.l   d0
        cmp.l   d0,d1
        bge.s   .least
        move.l  d0,d1
.least: add.w   d1,d2
.none:  movem.l (sp)+,d0-d1/a1
        rts

catchups:
        dc.b    0,12,24,40
        even

; D1 = the speed the computer's car wants → D1 as the operator set its top speed and skill
rival_pace:
        movem.l d2,-(sp)
        moveq   #0,d2
        move.b  opts+OPT_RIVALS,d2
        mulu.w  #10,d2
        add.w   #70,d2
        mulu.w  d2,d1
        divu.w  #100,d1
        and.l   #$FFFF,d1
        moveq   #0,d2
        move.b  opts+OPT_SKILL,d2
        move.b  skills64(pc,d2.w),d2
        mulu.w  d2,d1
        lsr.l   #6,d1
        movem.l (sp)+,d2
        rts
skills64:
        dc.b    54,64,70,76                     ; easy, normal, hard, maniac: 64ths
        even

; A1 = a car → D0 = how far round it is: its lap and the point of the way
progress_of:
        move.l  d1,-(sp)
        moveq   #0,d0
        move.w  CR_LAP(a1),d0
        mulu.w  ways_n,d0
        moveq   #0,d1
        move.w  CR_WAY(a1),d1
        add.l   d1,d0
        move.l  (sp)+,d1
        rts

; D0 = a point of the way, perhaps beyond the last → A1 = it
way_at: move.l  d0,-(sp)
        ext.l   d0
.wrap:  cmp.w   ways_n,d0
        blt.s   .in
        sub.w   ways_n,d0
        bra.s   .wrap
.in:    tst.w   d0
        bpl.s   .pos
        add.w   ways_n,d0
        bra.s   .in
.pos:   move.l  ways,a1
        lsl.w   #3,d0
        add.w   d0,a1
        move.l  (sp)+,d0
        rts

; ════════════════════════════════════════════════════════════════════════
; How the cars move
; ════════════════════════════════════════════════════════════════════════

; Every car a frame on, then against each other, then round the way
move_cars:
        movem.l d7/a0,-(sp)
        lea     cars,a0
        moveq   #NCARS-1,d7
.car:   bsr     car_physics
        lea     CR_SIZE(a0),a0
        dbf     d7,.car
        bsr     collide_cars
        lea     cars,a0
        moveq   #NCARS-1,d7
.way:   bsr     follow_way
        bsr     car_puffs
        tst.w   CR_HIT(a0)
        beq.s   .nohit
        subq.w  #1,CR_HIT(a0)
.nohit: lea     CR_SIZE(a0),a0
        dbf     d7,.way
        bsr     update_puffs
        bsr     rank_cars
        movem.l (sp)+,d7/a0
        rts

; The car in A0: it turns, the gas and the brake work along it, the tyres take some of the slide away,
; and it moves as far as the walls let it
car_physics:
        movem.l d0-d7/a1-a2,-(sp)
        cmp.w   #ST_COUNT,state                 ; at the lights nothing moves
        beq     .done
        bsr     use_level
        move.w  CR_CRASH(a0),d0                 ; fallen in: going down, then back on the way
        beq.s   .whole
        bpl     .sinking
        addq.w  #1,CR_CRASH(a0)                 ; (back: blinking a while)
.whole: tst.w   CR_AIR(a0)                      ; in the air: it flies on as it was going
        bne     .flying
        move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        bsr     cell_at
        cmp.w   #CL_PIT,d0                      ; over the edge: into the water or the chasm
        beq     .fall
        moveq   #24,d1                          ; on a jump's ramp, fast enough: off it, into the air,
        moveq   #6,d2                           ; the faster the longer …
        cmp.w   #CL_RAMP,d0
        beq.s   .ramp
        cmp.w   #CL_BIGRAMP,d0                  ; … off a big jump's much longer: fwd / 16 frames, so
        bne     .ground                         ; fwd² / 4096 pixels (over its gap: 4/5 of the top speed)
        moveq   #16,d1
        moveq   #0,d2
.ramp:  move.l  CR_FWD(a0),d0
        cmp.l   #250,d0
        blt     .ground
        divu.w  d1,d0
        add.w   d2,d0
        and.l   #$FFFF,d0                       ; (the operator's jumps: 50 – 200 % as long)
        moveq   #0,d1
        move.b  opts+OPT_AIR,d1
        mulu.w  #25,d1
        add.w   #50,d1
        mulu.w  d1,d0
        divu.w  #100,d0
        tst.w   d0
        bne.s   .aloft
        moveq   #1,d0
.aloft: move.w  d0,CR_AIR(a0)
        move.w  d0,CR_AIRT(a0)
        bra     .move
.fall:  bsr     fall_in
        bra     .done
.sinking:
        addq.w  #1,CR_CRASH(a0)
        cmp.w   #CRASH_T,CR_CRASH(a0)
        blo.s   .drift
        bsr     respawn
        bra     .done
.drift: move.l  CR_VX(a0),d0                    ; on a little as it goes down, slowing
        asr.l   #3,d0
        sub.l   d0,CR_VX(a0)
        move.l  CR_VY(a0),d0
        asr.l   #3,d0
        sub.l   d0,CR_VY(a0)
        move.l  CR_VX(a0),d0
        add.l   d0,CR_X(a0)
        move.l  CR_VY(a0),d0
        add.l   d0,CR_Y(a0)
        bra     .done
.flying:
        subq.w  #1,CR_AIR(a0)
        bne     .move
        move.l  CR_VX(a0),d0                    ; down: a bump, a little speed lost
        asr.l   #3,d0
        sub.l   d0,CR_VX(a0)
        move.l  CR_VY(a0),d0
        asr.l   #3,d0
        sub.l   d0,CR_VY(a0)
        tst.w   CR_MINE(a0)
        beq     .move
        cmp.w   #ST_RACE,state
        blo     .move
        moveq   #3,d0
        bsr     sfx
        bra     .move
.ground:
        bsr     surface
        cmp.w   CR_SURF(a0),d0                  ; onto oil, into a puddle?
        beq.s   .same
        bsr     new_surface
.same:  move.w  d0,CR_SURF(a0)
        mulu.w  #6,d0
        lea     surfaces(pc),a2
        add.l   d0,a2
        move.w  ground,d0                       ; (the track's road: tarmac, gravel or snow; dry or wet)
        add.w   d0,d0
        add.w   weather,d0
        mulu.w  #6*6,d0
        add.l   d0,a2
        bsr     tune                            ; A2: its gas, drag and grip, as its upgrades make them
        ; the wheel turns it, less when slow, the other way backing up
        move.l  CR_FWD(a0),d3
        move.l  d3,d4
        bpl.s   .abs
        neg.l   d4
.abs:   move.l  #TURN,d5
        cmp.l   #TURN_SPEED,d4
        bhs.s   .full
        mulu.w  d4,d5
        lsr.l   #7,d5
.full:  move.w  CR_STEER(a0),d6
        ext.l   d6
        muls.l  d6,d5
        asr.l   #8,d5
        tst.l   d3
        bpl.s   .forward
        neg.l   d5
.forward:
        move.w  CR_DIR(a0),d0
        add.w   d5,d0
        move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        bsr     fits                            ; turned, would it hit a wall? then it does not turn
        bne.s   .turned
        move.w  d0,CR_DIR(a0)
.turned:
        move.w  CR_SPIN(a0),d1                  ; spun on oil: round by itself, less each frame, as far
        beq.s   .nospin                         ; as the walls let it
        move.w  CR_DIR(a0),d0
        add.w   d1,d0
        move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        bsr     fits
        bne.s   .stop
        move.w  d0,CR_DIR(a0)
        asr.w   #4,d1
        beq.s   .stop                           ; (all but stopped: stopped)
        sub.w   d1,CR_SPIN(a0)
        bra.s   .nospin
.stop:  clr.w   CR_SPIN(a0)
.nospin:
        ; its speed along and across the way it faces
        move.w  CR_DIR(a0),d0
        bsr     sincos                          ; D1 = cos, D2 = sin, · 16384
        move.l  CR_VX(a0),d3
        move.l  CR_VY(a0),d4
        move.l  d3,d5
        muls.l  d1,d5
        move.l  d4,d6
        muls.l  d2,d6
        add.l   d6,d5
        moveq   #14,d7
        asr.l   d7,d5                           ; D5 = along
        move.l  d4,d6
        muls.l  d1,d6
        move.l  d3,d0
        muls.l  d2,d0
        sub.l   d0,d6
        asr.l   d7,d6                           ; D6 = across
        ; the gas, the brake: as far as each is down (255 all the way)
        moveq   #0,d3
        move.b  CR_GAS(a0),d3
        beq.s   .nogas
        addq.w  #1,d3
        moveq   #0,d0
        move.w  (a2),d0                         ; (in 16ths)
        mulu.w  d3,d0
        lsr.l   #8,d0
        lsr.l   #4,d0
        add.l   d0,d5
.nogas: moveq   #0,d3
        move.b  CR_BRAKE(a0),d3
        beq.s   .nobrake
        addq.w  #1,d3
        cmp.l   #16,d5
        ble.s   .backup
        move.l  #BRAKE,d0
        mulu.w  d3,d0
        lsr.l   #8,d0
        sub.l   d0,d5
        bra.s   .nobrake
.backup:
        cmp.l   #-REVERSE,d5
        ble.s   .nobrake
        lsr.w   #5,d3                           ; (8 at the most)
        sub.l   d3,d5
.nobrake:
        tst.b   CR_GAS(a0)                      ; rolling: a little more drag
        bne.s   .drag
        tst.b   CR_BRAKE(a0)
        bne.s   .drag
        tst.l   d5
        beq.s   .drag
        bmi.s   .rollneg
        subq.l  #2,d5
        bpl.s   .drag
        moveq   #0,d5
        bra.s   .drag
.rollneg:
        addq.l  #2,d5
        ble.s   .drag
        moveq   #0,d5
.drag:  move.w  2(a2),d0                        ; drag: of 4096 a frame
        ext.l   d0
        move.l  d5,d3
        muls.l  d0,d3
        asr.l   #6,d3
        asr.l   #6,d3
        sub.l   d3,d5
        move.w  4(a2),d0                        ; the tyres take the slide: of 256 a frame
        ext.l   d0
        move.l  d6,d3
        muls.l  d0,d3
        asr.l   #8,d3
        sub.l   d3,d6
        cmp.l   #4,d6
        bgt.s   .slides
        cmp.l   #-4,d6
        blt.s   .slides
        moveq   #0,d6
.slides:
        move.l  d5,CR_FWD(a0)
        move.l  d6,CR_SIDE(a0)
        ; back to a speed across the map
        move.l  d5,d3
        muls.l  d1,d3
        move.l  d6,d0
        muls.l  d2,d0
        sub.l   d0,d3
        asr.l   d7,d3
        move.l  d3,CR_VX(a0)                    ; along · cos − across · sin
        move.l  d5,d4
        muls.l  d2,d4
        move.l  d6,d0
        muls.l  d1,d0
        add.l   d0,d4
        asr.l   d7,d4
        move.l  d4,CR_VY(a0)                    ; along · sin + across · cos
        ; moving: across, then down, each as far as the walls let it
.move:  move.w  CR_DIR(a0),d0
        move.l  CR_X(a0),d3
        add.l   CR_VX(a0),d3
        move.l  CR_Y(a0),d4
        bsr     fits
        bne.s   .wallx
        move.l  d3,CR_X(a0)
        bra.s   .movey
.wallx: move.l  CR_VX(a0),d1
        bsr     wall_hit
        neg.l   d1
        asr.l   #1,d1
        move.l  d1,CR_VX(a0)
.movey: move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        add.l   CR_VY(a0),d4
        bsr     fits
        bne.s   .wally
        move.l  d4,CR_Y(a0)
        bra.s   .done
.wally: move.l  CR_VY(a0),d1
        bsr     wall_hit
        neg.l   d1
        asr.l   #1,d1
        move.l  d1,CR_VY(a0)
.done:  movem.l (sp)+,d0-d7/a1-a2
        rts

; A0 = a car, D0 = the surface it is on now, another than before: onto oil going fast it spins round, the
; faster the more (either way); into a puddle a splash, heard if it is a player's
new_surface:
        movem.l d0-d1,-(sp)
        move.l  CR_FWD(a0),d1
        bpl.s   .abs
        neg.l   d1
.abs:   cmp.l   #200,d1
        blo.s   .done
        cmp.w   #4,d0
        bne.s   .water
        add.l   d1,d1                           ; (at the top speed about a third of a turn, all told)
        bsr     random
        btst    #3,d0
        beq.s   .way
        neg.l   d1
.way:   move.w  d1,CR_SPIN(a0)
        bra.s   .done
.water: cmp.w   #5,d0
        bne.s   .done
        tst.w   CR_MINE(a0)
        beq.s   .done
        cmp.w   #ST_RACE,state
        blo.s   .done
        moveq   #8,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d1
        rts

; a car's gas, drag (of 4096) and grip (of 256): on the road, beside it (grass, deep snow), in a trap (sand,
; loose gravel, a snowdrift), on ice, on oil (the wheels spin, it slides on) and in a puddle (it slows); on
; tarmac, on gravel (it slides more), on snow (more still, slower off the line); each dry and wet
surfaces:
        dc.w    18,90,44, 18,330,30, 16,560,22, 18,60,6, 4,50,3, 16,420,26        ; tarmac
        dc.w    18,96,28, 17,360,22, 15,600,18, 18,60,6, 4,50,3, 15,480,20        ; … wet
        dc.w    17,96,22, 17,330,24, 15,560,18, 18,60,6, 4,50,3, 14,520,18        ; gravel
        dc.w    16,110,15, 16,360,18, 13,640,14, 18,60,6, 4,50,3, 13,560,14       ; … wet: mud
        dc.w    15,90,14, 14,600,16, 12,900,14, 16,70,5, 4,50,3, 14,420,12        ; snow
        dc.w    15,90,14, 14,600,16, 12,900,14, 16,70,5, 4,50,3, 14,420,12        ; … snowing

; D1 = the speed into the wall: a thud if it is yours and hard enough
wall_hit:
        movem.l d0-d1,-(sp)
        tst.w   CR_MINE(a0)
        beq.s   .done
        cmp.w   #ST_RACE,state
        blo.s   .done
        tst.l   d1
        bpl.s   .abs
        neg.l   d1
.abs:   cmp.l   #120,d1
        blo.s   .done
        tst.w   CR_HIT(a0)
        bne.s   .done
        move.w  #10,CR_HIT(a0)
        moveq   #2,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d1
        rts

; A0 = a car: the walls it meets are its level's (cell_at looks at coll_cur)
use_level:
        move.l  coll,coll_cur
        tst.w   CR_LEVEL(a0)
        beq.s   .ground
        move.l  collup,coll_cur
.ground:
        rts

; A0 = a car → D0 = what it is on: 0 the road, 1 grass, 2 sand, 3 ice, 4 oil, 5 a puddle (a jump's ramp is road)
surface:
        movem.l d3-d4,-(sp)
        move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        bsr     cell_at
        cmp.w   #CL_RAMP,d0                     ; (a ramp is road)
        beq.s   .road
        cmp.w   #CL_BIGRAMP,d0
        beq.s   .road
        cmp.w   #CL_OIL,d0                      ; (oil turned off by the operator: road)
        bne.s   .slick
        tst.b   opts+OPT_OIL
        beq.s   .road
.slick: cmp.w   #CL_ICE,d0                      ; ice, oil, a puddle: 3, 4, 5
        blo.s   .low
        cmp.w   #CL_WATER,d0
        bhi.s   .low
        subq.w  #CL_ICE-3,d0
        bra.s   .ok
.low:   cmp.w   #3,d0
        blo.s   .ok
        moveq   #1,d0
        bra.s   .ok
.road:  moveq   #0,d0
.ok:    movem.l (sp)+,d3-d4
        rts

; D3, D4 = a place (1/256 pixels) → D0 = what is there (3: a wall, or off the map)
cell_at:
        movem.l d3-d4/a1,-(sp)
        asr.l   #8,d3
        asr.l   #8,d4
        asr.l   #3,d3
        bmi.s   .wall
        asr.l   #3,d4
        bmi.s   .wall
        cmp.w   coll_w,d3
        bhs.s   .wall
        cmp.w   coll_h,d4
        bhs.s   .wall
        mulu.w  coll_w,d4
        add.l   d3,d4
        move.l  coll_cur,a1
        moveq   #0,d0
        move.b  (a1,d4.l),d0
        movem.l (sp)+,d3-d4/a1
        rts
.wall:  moveq   #3,d0
        movem.l (sp)+,d3-d4/a1
        rts

; D3, D4 = where a car would be, D0.w = the way it would face → Z set if its four corners are off the walls
fits:   movem.l d0-d7/a0-a1,-(sp)
        move.l  d3,a0                           ; (its middle)
        move.l  d4,a1
        bsr     sincos
        moveq   #14,d0
        move.l  d1,d5                           ; its nose: 11 pixels along …
        muls.l  #11*256,d5
        asr.l   d0,d5
        move.l  d2,d6
        muls.l  #11*256,d6
        asr.l   d0,d6
        move.l  d2,d7                           ; … and 5 across
        muls.l  #-5*256,d7
        asr.l   d0,d7
        muls.l  #5*256,d1
        asr.l   d0,d1
        moveq   #3,d2
.corner:
        move.l  a0,d3
        move.l  a1,d4
        btst    #0,d2
        beq.s   .back
        add.l   d5,d3
        add.l   d6,d4
        bra.s   .side
.back:  sub.l   d5,d3
        sub.l   d6,d4
.side:  btst    #1,d2
        beq.s   .left
        add.l   d7,d3
        add.l   d1,d4
        bra.s   .test
.left:  sub.l   d7,d3
        sub.l   d1,d4
.test:  bsr     cell_at
        cmp.w   #3,d0
        beq.s   .no
        dbf     d2,.corner
        movem.l (sp)+,d0-d7/a0-a1
        ori.b   #4,ccr                          ; Z: it fits
        rts
.no:    movem.l (sp)+,d0-d7/a0-a1
        andi.b  #$FB,ccr
        rts

; The cars that touch pushed apart, and their speeds along the line between them shared out, as two
; balls would (in the FPU)
collide_cars:
        tst.b   opts+OPT_BUMP                   ; (the operator's: the cars pass through each other)
        bne.s   .bump
        rts
.bump:  movem.l d0-d7/a0-a1,-(sp)
        lea     cars,a0
        moveq   #0,d6
.outer: move.l  a0,a1
        move.w  d6,d7
.inner: lea     CR_SIZE(a1),a1
        addq.w  #1,d7
        cmp.w   #NCARS,d7
        bhs     .nexti
        move.w  CR_LEVEL(a0),d0                 ; one over the other, or one in the air: they pass
        cmp.w   CR_LEVEL(a1),d0
        bne.s   .inner
        move.w  CR_AIR(a0),d0
        or.w    CR_AIR(a1),d0
        or.w    CR_CRASH(a0),d0                 ; (fallen in, or back and blinking: they pass too)
        or.w    CR_CRASH(a1),d0
        bne.s   .inner
        move.l  CR_X(a1),d0
        sub.l   CR_X(a0),d0
        move.l  d0,d2
        bpl.s   .px
        neg.l   d2
.px:    cmp.l   #2*CAR_R*256,d2
        bge.s   .inner
        move.l  CR_Y(a1),d1
        sub.l   CR_Y(a0),d1
        move.l  d1,d2
        bpl.s   .py
        neg.l   d2
.py:    cmp.l   #2*CAR_R*256,d2
        bge.s   .inner
        fmove.l d0,fp0                          ; FP0, FP1: from this car to the other
        fmove.l d1,fp1
        fmove.x fp0,fp2
        fmul.x  fp0,fp2
        fmove.x fp1,fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fcmp.l  #(2*CAR_R*256)*(2*CAR_R*256),fp2
        fbge.w  .inner
        fsqrt.x fp2,fp2                         ; FP2: how far apart
        fcmp.l  #16,fp2
        fbge.w  .apart
        fmove.l #256,fp0                        ; (on top of each other: apart sideways)
        fmove.l #0,fp1
        fmove.l #256,fp2
.apart: fdiv.x  fp2,fp0                         ; the line between them, as one long
        fdiv.x  fp2,fp1
        fmove.l #2*CAR_R*256,fp3
        fsub.x  fp2,fp3
        fdiv.l  #2,fp3                          ; FP3: half how far they overlap
        fmove.x fp0,fp4
        fmul.x  fp3,fp4
        fmove.l fp4,d4                          ; D4, D5: the push
        fmove.x fp1,fp5
        fmul.x  fp3,fp5
        fmove.l fp5,d5
        move.l  a0,-(sp)                        ; this car back, where it fits
        move.l  CR_X(a0),d3
        sub.l   d4,d3
        move.l  CR_Y(a0),d2
        move.l  d4,-(sp)
        move.l  d2,d4
        sub.l   d5,d4
        bsr     use_level
        move.w  CR_DIR(a0),d0
        bsr     fits
        bne.s   .nopush0
        move.l  d3,CR_X(a0)
        move.l  d4,CR_Y(a0)
.nopush0:
        move.l  (sp)+,d4
        move.l  a1,a0                           ; the other on, where it fits
        bsr     use_level
        move.l  CR_X(a0),d3
        add.l   d4,d3
        move.l  CR_Y(a0),d4
        add.l   d5,d4
        move.w  CR_DIR(a0),d0
        bsr     fits
        bne.s   .nopush1
        move.l  d3,CR_X(a0)
        move.l  d4,CR_Y(a0)
.nopush1:
        move.l  (sp)+,a0
        move.l  CR_VX(a1),d0                    ; coming together along the line?
        sub.l   CR_VX(a0),d0
        fmove.l d0,fp4
        fmul.x  fp0,fp4
        move.l  CR_VY(a1),d0
        sub.l   CR_VY(a0),d0
        fmove.l d0,fp5
        fmul.x  fp1,fp5
        fadd.x  fp5,fp4
        ftst.x  fp4
        fbge.w  .inner
        fmul.l  #3,fp4                          ; three quarters of it, each way
        fdiv.l  #4,fp4
        fmove.x fp0,fp5
        fmul.x  fp4,fp5
        fmove.l fp5,d0
        add.l   d0,CR_VX(a0)
        sub.l   d0,CR_VX(a1)
        fmove.x fp1,fp5
        fmul.x  fp4,fp5
        fmove.l fp5,d0
        add.l   d0,CR_VY(a0)
        sub.l   d0,CR_VY(a1)
        fmove.l fp4,d0                          ; a bump of a player's, heard
        cmp.l   #-70,d0
        bgt     .inner
        cmp.w   #ST_RACE,state
        blo     .inner
        tst.w   CR_MINE(a0)
        bne.s   .theirs
        tst.w   CR_MINE(a1)
        beq     .inner
.theirs:
        tst.w   CR_HIT(a0)
        bne     .inner
        move.w  #12,CR_HIT(a0)
        moveq   #3,d0
        bsr     sfx
        bra     .inner
.nexti: lea     CR_SIZE(a0),a0
        addq.w  #1,d6
        cmp.w   #NCARS-1,d6
        blo     .outer
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The car in A0 round the way: to the next point when it is nearer than this one (or back to the one
; before); over the line forwards, half way round since, is a lap
follow_way:
        movem.l d0-d6/a1,-(sp)
        move.l  CR_X(a0),d4
        asr.l   #8,d4
        move.l  CR_Y(a0),d5
        asr.l   #8,d5
        moveq   #3,d6
.step:  move.w  CR_WAY(a0),d0
        bsr     dist_to
        move.l  d1,d2                           ; D2: from the point it is at
        move.w  CR_WAY(a0),d0
        addq.w  #1,d0
        bsr     dist_to
        cmp.l   d2,d1
        bhs.s   .back
        move.w  CR_WAY(a0),d0
        addq.w  #1,d0
        cmp.w   ways_n,d0
        blo.s   .on
        moveq   #0,d0
        move.w  d0,CR_WAY(a0)
        bsr     crossed_line
        bra.s   .next
.on:    move.w  d0,CR_WAY(a0)
.next:  dbf     d6,.step
        bra.s   .half
.back:  move.w  CR_WAY(a0),d0
        subq.w  #1,d0
        bsr     dist_to
        cmp.l   d2,d1
        bhs.s   .half
        move.w  CR_WAY(a0),d0
        subq.w  #1,d0
        bpl.s   .before
        move.w  ways_n,d0                       ; back over the line: that lap again
        subq.w  #1,d0
        move.w  d0,CR_WAY(a0)
        tst.w   CR_LAP(a0)
        beq.s   .unlap
        tst.w   CR_DONE(a0)
        bne.s   .unlap
        subq.w  #1,CR_LAP(a0)
.unlap: move.w  #1,CR_HALF(a0)
        bra.s   .half
.before:
        move.w  d0,CR_WAY(a0)
.half:  move.w  ways_n,d0                       ; round the middle of the way: half way round
        move.w  d0,d1
        lsr.w   #1,d0
        sub.w   CR_WAY(a0),d0
        bpl.s   .dist
        neg.w   d0
.dist:  ext.l   d1
        divu.w  #6,d1
        cmp.w   d1,d0
        bhs.s   .done
        move.w  #1,CR_HALF(a0)
.done:  move.w  up0,d0                          ; on the raised stretch's points: up there
        bmi.s   .flat
        moveq   #0,d1
        move.w  CR_WAY(a0),d2
        cmp.w   d0,d2
        blt.s   .level
        cmp.w   up1,d2
        bgt.s   .level
        moveq   #1,d1
.level: move.w  d1,CR_LEVEL(a0)
.flat:  movem.l (sp)+,d0-d6/a1
        rts

; D0 = a point of the way, D4, D5 = a place (pixels) → D1 = how far, squared
dist_to:
        move.l  a1,-(sp)
        bsr     way_at
        move.w  WP_X(a1),d1
        ext.l   d1
        sub.l   d4,d1
        muls.l  d1,d1
        move.l  d0,-(sp)
        move.w  WP_Y(a1),d0
        ext.l   d0
        sub.l   d5,d0
        muls.l  d0,d0
        add.l   d0,d1
        move.l  (sp)+,d0
        move.l  (sp)+,a1
        rts

; The car in A0 over the line, half way round since: a lap (in the title too, uncounted)
crossed_line:
        movem.l d0-d2/a1,-(sp)
        tst.w   CR_HALF(a0)
        beq     .done
        clr.w   CR_HALF(a0)
        tst.w   CR_DONE(a0)
        bne     .done
        addq.w  #1,CR_LAP(a0)
        cmp.w   #ST_RACE,state
        blo     .done
        moveq   #0,d1                           ; (no record broken)
        cmp.w   #2,CR_LAP(a0)                   ; a lap behind it: how long it took
        blo.s   .first
        move.l  race_t,d0
        sub.l   CR_LAPAT(a0),d0
        tst.w   CR_MINE(a0)                     ; a player's: faster than the track's record? (its ghost
        beq.s   .lap                            ; then this lap)
        bsr     beat_record
        bsr     keep_ghost
.lap:   tst.l   CR_BEST(a0)
        beq.s   .best
        cmp.l   CR_BEST(a0),d0
        bhs.s   .first
.best:  move.l  d0,CR_BEST(a0)
.first: move.l  race_t,CR_LAPAT(a0)
        bsr     new_lap
        move.w  laps,d0                         ; over the line for the last time?
        cmp.w   CR_LAP(a0),d0
        bhs.s   .going
        addq.w  #1,places_done                  ; over the line for the last time
        move.w  places_done,CR_DONE(a0)
        move.l  race_t,CR_TIME(a0)
        tst.w   CR_MINE(a0)                     ; a player's: the finish told and heard
        beq.s   .done
        move.l  d1,d2                           ; (the lap's record, told unless the race's is too)
        move.l  race_t,d0
        moveq   #1,d1
        bsr     beat_record
        tst.l   d1
        bne.s   .race
        move.l  d2,d1
.race:  lea     txt_finished(pc),a1
        tst.l   d1
        beq.s   .fin
        move.l  d1,a1
.fin:   bsr     message_car
        moveq   #5,d0
        bsr     sfx
        bra.s   .done
.going: tst.w   CR_MINE(a0)                     ; a player's: the lap told
        beq.s   .done
        cmp.w   #2,CR_LAP(a0)
        blo.s   .done
        bsr     lap_words                       ; LAP 2 … (A1), the last FINAL LAP!
        move.w  laps,d0
        cmp.w   CR_LAP(a0),d0
        bhi.s   .say
        lea     txt_final(pc),a1
.say:   tst.l   d1                              ; (or the record broken)
        beq.s   .tell
        move.l  d1,a1
.tell:  bsr     message_car
        moveq   #4,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d2/a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The records: the best lap and the best race on each track, kept in grandslide.rec beside the game (in the
; browser's drive on the web); deleting the file starts them again
; ════════════════════════════════════════════════════════════════════════

; D0 = a player's time in frames, D1 = 0 a lap, 1 the race: the track's record if it beats it (rec_new's bit
; D1 set) → D1 = the words to tell, or 0 (none: not faster, or no record before it to beat)
beat_record:
        bsr     fair                            ; (records only of the game as it came: the operator's
        bne.s   .unfair                         ; settings that make a car faster as they came, the race's
        cmp.w   #1,d1                           ; of three laps)
        bne.s   .any
        cmp.w   #LAPS,laps
        beq.s   .any
.unfair:
        moveq   #0,d1
        rts
.any:   movem.l d2/a1,-(sp)
        move.w  track_no,d2
        add.w   d2,d2
        add.w   d1,d2
        lsl.w   #2,d2
        lea     rec_times,a1
        add.w   d2,a1                           ; A1 = the record
        move.l  d1,d2                           ; D2 = which
        moveq   #0,d1
        tst.l   (a1)
        beq.s   .set                            ; none yet: this one, quietly
        cmp.l   (a1),d0
        bhs.s   .done
        move.l  #txt_laprec,d1
        tst.w   d2
        beq.s   .set
        move.l  #txt_racerec,d1
.set:   move.l  d0,(a1)
        bset    d2,rec_new
.done:  movem.l (sp)+,d2/a1
        rts

; → Z set: the operator's settings that make a car faster or slower are as they came (your top speed, the grip,
; the jumps, oil, bumps)
fair:
        movem.l d0/a0-a1,-(sp)
        lea     opts,a0
        lea     opts_default(pc),a1
        move.b  OPT_SPEED(a0),d0
        cmp.b   OPT_SPEED(a1),d0
        bne.s   .done
        move.b  OPT_GRIP(a0),d0
        cmp.b   OPT_GRIP(a1),d0
        bne.s   .done
        move.b  OPT_AIR(a0),d0
        cmp.b   OPT_AIR(a1),d0
        bne.s   .done
        move.b  OPT_OIL(a0),d0
        cmp.b   OPT_OIL(a1),d0
        bne.s   .done
        move.b  OPT_BUMP(a0),d0
        cmp.b   OPT_BUMP(a1),d0
        bne.s   .done
        tst.w   net_run                         ; (nor online: there the host's settings hold)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The records from grandslide.rec (none there, or not a records file: none yet)
load_records:
        movem.l d0-d1/a0-a1,-(sp)
        lea     rec_name(pc),a0
        lea     records,a1
        move.l  #REC_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #REC_SIZE,d0
        bne.s   .none
        cmp.l   #REC_MAGIC,records
        beq.s   .done
.none:  lea     records,a0
        move.w  #REC_SIZE/4-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        move.l  #REC_MAGIC,records
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The records to grandslide.rec (a drive that cannot be written: they last until the game ends)
save_records:
        movem.l d0-d2/a0,-(sp)
        lea     rec_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1                           ; D1 = the handle
        lea     records,a0
        move.l  #REC_SIZE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Both kept if this race broke them: the records in grandslide.rec, the record lap's ghost in ghost<n>.gsg
keep_records:
        tst.b   rec_new
        beq.s   .ghost
        bsr     save_records
.ghost: tst.w   ghost_new
        beq.s   .done
        bsr     save_ghost
        clr.w   ghost_new
.done:  rts

; ════════════════════════════════════════════════════════════════════════
; Upgrades: points for a place, spent in the garage between races (the computer's at once)
; ════════════════════════════════════════════════════════════════════════

; Each car's points for its place in the race just run (3, 2, 1 for the first three over the line), and the
; computer's cars spend theirs
award:
        movem.l d0-d3/a0-a1,-(sp)
        lea     cars,a0
        moveq   #0,d3
.car:   move.w  CR_DONE(a0),d0
        lea     prizes(pc),a1
        move.w  (a1,d0.w*2),d1
        lea     won,a1
        move.w  d1,(a1,d3.w*2)
        lea     points,a1
        add.w   d1,(a1,d3.w*2)
        lea     totals,a1
        add.w   d1,(a1,d3.w*2)
        tst.w   CR_HUMAN(a0)
        bne.s   .next
        move.w  d3,d0
        bsr     shop
.next:  lea     CR_SIZE(a0),a0
        addq.w  #1,d3
        cmp.w   #NCARS,d3
        blo.s   .car
        addq.w  #1,sv_race                      ; a race more of the season, kept
        bsr     save_season
        movem.l (sp)+,d0-d3/a0-a1
        rts
prizes: dc.w    0,3,2,1,0                       ; by its place (0: not over the line)

; D0 = a computer's car: its points spent, the upgrade it has least of first, while it can pay
shop:   movem.l d0-d3/a1,-(sp)
        move.w  d0,d3
.again: move.w  d3,d0
        bsr     kit_at                          ; A1: its levels
        moveq   #0,d1                           ; the least
        moveq   #1,d2
.least: move.b  (a1,d2.w),d0
        cmp.b   (a1,d1.w),d0
        bhs.s   .more
        move.w  d2,d1
.more:  addq.w  #1,d2
        cmp.w   #3,d2
        blo.s   .least
        move.w  d3,d0
        bsr     buy
        beq.s   .again
        movem.l (sp)+,d0-d3/a1
        rts

; D0 = a car, D1 = an upgrade (UP_…) → Z set: bought (its points paid, its level one more); Z clear: at the
; most already, or too few points
buy:    movem.l d0-d2/a1,-(sp)
        bsr     kit_at
        moveq   #0,d2
        move.b  (a1,d1.w),d2                    ; D2: its level
        cmp.w   #UP_MAX,d2
        bhs.s   .no
        addq.w  #2,d2                           ; the next costs its level + 2
        move.l  a1,-(sp)
        lea     points,a1
        cmp.w   (a1,d0.w*2),d2
        bhi.s   .poor
        sub.w   d2,(a1,d0.w*2)
        move.l  (sp)+,a1
        addq.b  #1,(a1,d1.w)
        movem.l (sp)+,d0-d2/a1
        ori.b   #4,ccr
        rts
.poor:  move.l  (sp)+,a1
.no:    movem.l (sp)+,d0-d2/a1
        andi.b  #$FB,ccr
        rts

; D0 = a car's number → A1 = its upgrades' levels (tyres, engine, gearbox)
kit_at: move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #2,d0
        lea     kits,a1
        add.l   d0,a1
        move.l  (sp)+,d0
        rts

; A0 = a car → A1 = its upgrades' levels
kit_of: move.l  d0,-(sp)
        move.l  a0,d0
        sub.l   #cars,d0
        divu.w  #CR_SIZE,d0
        bsr     kit_at
        move.l  (sp)+,d0
        rts

; A0 = a car, A2 = its surface's gas, drag and grip → A2 = them as its upgrades make them (the gas in 16ths)
tune:   movem.l d0-d2/a1,-(sp)
        bsr     kit_of
        moveq   #0,d1                           ; the engine: gas more (in 16ths: the gas is small) …
        move.b  UP_ENGINE(a1),d1
        mulu.w  #6,d1
        add.w   #64,d1
        move.w  (a2),d0
        mulu.w  d1,d0
        lsr.l   #2,d0
        move.w  d0,tuned
        moveq   #0,d1                           ; … and drag a little more
        move.b  UP_ENGINE(a1),d1
        lsl.w   #2,d1
        add.w   #64,d1
        move.w  2(a2),d0
        mulu.w  d1,d0
        lsr.l   #6,d0
        moveq   #0,d2                           ; the gearbox: drag less
        move.b  UP_GEARBOX(a1),d2
        mulu.w  #3,d2
        neg.w   d2
        add.w   #64,d2
        mulu.w  d2,d0
        lsr.l   #6,d0
        move.w  d0,tuned+2
        moveq   #0,d1                           ; the tyres: grip more
        move.b  UP_TYRES(a1),d1
        lsl.w   #3,d1
        add.w   #64,d1
        move.w  4(a2),d0
        mulu.w  d1,d0
        lsr.l   #6,d0
        move.w  d0,tuned+4
        moveq   #0,d1                           ; the operator's top speeds (drag less for more): a player's,
        move.b  opts+OPT_SPEED,d1               ; or the computer's
        tst.w   CR_HUMAN(a0)
        bne.s   .yours
        move.b  opts+OPT_RIVALS,d1
.yours: mulu.w  #10,d1
        add.w   #70,d1
        moveq   #0,d0
        move.w  tuned+2,d0
        mulu.w  #100,d0
        divu.w  d1,d0
        move.w  d0,tuned+2
        moveq   #0,d1                           ; … and every car's grip
        move.b  opts+OPT_GRIP,d1
        mulu.w  #10,d1
        add.w   #60,d1
        move.w  tuned+4,d0
        mulu.w  d1,d0
        divu.w  #100,d0
        move.w  d0,tuned+4
        lea     tuned,a2
        movem.l (sp)+,d0-d2/a1
        rts

; The garage, after the results: each player's points spent on its car (Up and Down choose, Space or Right
; buys; the second player W and S, D buys); RACE ON, or Esc, on to the next track
garage:
        bsr     clear_sprites
        moveq   #1,d0
        bsr     set_screen
        clr.l   garage_sel
        st      p2_prev                         ; (keys held from before are not presses)
.loop:  bsr     next_frame
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        btst    #IN_ESC,joy_new
        bne.s   .leave
        moveq   #0,d6
        move.b  joy_new,d5
        bsr.s   .player
        bmi.s   .leave
        cmp.w   #2,players
        bne.s   .text
        moveq   #1,d6
        bsr     p2_presses
        bsr.s   .player
.text:  bsr     garage_text
        bra.s   .loop
.leave: bsr     save_season
        cmp.w   #TRACKS,sv_race                 ; the season's last: its champion
        bhs     champion
        addq.w  #1,track_no
        cmp.w   #TRACKS,track_no
        blo     title
        clr.w   track_no
        bra     title
; D6 = a player (0, 1), D5 = its presses (IN_…) → N set: on to the next track
.player:
        lea     garage_sel,a1
        move.w  (a1,d6.w*2),d0
        moveq   #3,d1                           ; its rows: three upgrades, and the first's RACE ON
        tst.w   d6
        beq.s   .rows
        moveq   #2,d1
.rows:  btst    #IN_UP,d5
        beq.s   .noup
        subq.w  #1,d0
        bpl.s   .noup
        move.w  d1,d0
.noup:  btst    #IN_DOWN,d5
        beq.s   .nodown
        addq.w  #1,d0
        cmp.w   d1,d0
        bls.s   .nodown
        moveq   #0,d0
.nodown:
        move.w  d0,(a1,d6.w*2)
        btst    #IN_RIGHT,d5
        bne.s   .buy
        btst    #IN_FIRE,d5
        beq.s   .stay
        cmp.w   #3,d0
        beq.s   .go
.buy:   cmp.w   #3,d0
        bhs.s   .stay
        move.w  d0,d1
        move.w  d6,d0                           ; (player n drives car n)
        bsr     buy
        beq.s   .bought
        moveq   #2,d0
        bsr     sfx
        bra.s   .stay
.bought:
        moveq   #4,d0
        bsr     sfx
.stay:  moveq   #0,d0
        rts
.go:    moveq   #-1,d0
        rts

; → D5: the second player's presses, as the first's: W (its controller's gas) up, S (the brake) down, D (right)
p2_presses:
        moveq   #0,d0
        cmp.w   #128,gas2
        ble.s   .keyw
        bset    #IN_UP,d0
.keyw:  cmp.w   #128,brake2
        ble.s   .keys
        bset    #IN_DOWN,d0
.keys:  cmp.w   #128,steer2
        ble.s   .keyd
        bset    #IN_RIGHT,d0
.keyd:  move.b  p2_prev,d5
        move.b  d0,p2_prev
        not.b   d5
        and.b   d0,d5
        rts

; The garage's words: each player's points (+ what this race won), its three upgrades with their levels and
; the next one's cost, the one chosen in yellow
garage_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     clear_text
        moveq   #0,d0
        move.l  #(16<<16)|4,d1
        move.l  #(288<<16)|172,d2
        bsr     panel
        lea     txt_garage(pc),a0
        move.l  #(SW/2)<<16|10,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #0,d6                           ; D6: the player
.player:
        moveq   #88,d4                          ; D4: its column
        cmp.w   #2,players
        bne.s   .col
        moveq   #24,d4
        tst.w   d6
        beq.s   .col
        move.w  #172,d4
.col:   lea     line_buf,a1                     ; YOU  +3  7 POINTS
        move.w  d6,d0
        lsl.w   #2,d0
        lea     car_names(pc),a0
        cmp.w   #2,players
        bne.s   .name
        lea     car_names2(pc),a0
.name:  move.l  (a0,d0.w),a0
        bsr     copy
        move.b  #'+',(a1)+
        lea     won,a0
        move.w  (a0,d6.w*2),d0
        moveq   #1,d1
        bsr     digits
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        lea     points,a0
        move.w  (a0,d6.w*2),d0
        moveq   #1,d1
        cmp.w   #10,d0
        blo.s   .one
        moveq   #2,d1
.one:   bsr     digits
        lea     txt_points(pc),a0
        bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        move.l  d4,d1
        swap    d1
        move.w  #28,d1
        moveq   #1,d3
        bsr     text_line
        moveq   #0,d7                           ; D7: the row
.row:   lea     line_buf,a1
        lea     garage_sel,a0
        moveq   #0,d3                           ; (the one chosen: > and yellow)
        move.b  #' ',(a1)
        cmp.w   (a0,d6.w*2),d7
        bne.s   .mark
        move.b  #'>',(a1)
        moveq   #1,d3
.mark:  addq.l  #1,a1
        cmp.w   #3,d7
        bhs.s   .raceon
        bsr     kit_line
        bra.s   .put
.raceon:
        lea     txt_raceon(pc),a0
        bsr     copy
.put:   clr.b   (a1)
        move.w  d7,d0
        mulu.w  #12,d0
        add.w   #44,d0
        lea     line_buf,a0
        move.l  d4,d1
        swap    d1
        move.w  d0,d1
        bsr     text_line
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .row
        bhi.s   .rows
        tst.w   d6                              ; (RACE ON: the first player's)
        beq.s   .row
.rows:  addq.w  #1,d6
        cmp.w   players,d6
        blo     .player
        cmp.w   #2,players                      ; one player: what the one chosen does
        beq.s   .two
        move.w  garage_sel,d0
        lsl.w   #2,d0
        lea     txt_whats(pc),a0
        move.l  (a0,d0.w),a0
        move.l  #(SW/2)<<16|100,d1
        moveq   #0,d2
        bsr     text_centred
        lea     txt_keys1(pc),a0
        bra.s   .keys
.two:   lea     txt_keys2(pc),a0
.keys:  move.l  #(SW/2)<<16|156,d1
        moveq   #0,d2
        bsr     text_centred
        bsr     standings_line
        lea     line_buf,a0
        move.l  #(SW/2)<<16|126,d1
        moveq   #0,d2
        bsr     text_centred
        movem.l (sp)+,d0-d7/a0-a2
        rts

; D6 = a car, D7 = an upgrade → A1: TYRES    ##--- 4 (its name, its levels, the next one's cost or MAX)
kit_line:
        movem.l d0-d2/a0/a2,-(sp)
        move.w  d7,d0
        lsl.w   #2,d0
        lea     txt_kits(pc),a0
        move.l  (a0,d0.w),a0
        bsr     copy
        move.l  a1,a2
        move.w  d6,d0
        bsr     kit_at                          ; (A1 now its levels)
        moveq   #0,d2
        move.b  (a1,d7.w),d2
        move.l  a2,a1
        moveq   #0,d1
.bar:   move.b  #'#',(a1)
        cmp.w   d2,d1
        blo.s   .got
        move.b  #'-',(a1)
.got:   addq.l  #1,a1
        addq.w  #1,d1
        cmp.w   #UP_MAX,d1
        blo.s   .bar
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        cmp.w   #UP_MAX,d2
        bhs.s   .max
        move.w  d2,d0
        addq.w  #2,d0
        moveq   #1,d1
        bsr     digits
        bra.s   .done
.max:   lea     txt_max(pc),a0
        bsr     copy
.done:  movem.l (sp)+,d0-d2/a0/a2
        rts

; ════════════════════════════════════════════════════════════════════════
; The weather: dry or wet (rain, or on snow snow falling), chosen on the title
; ════════════════════════════════════════════════════════════════════════

; The road's colours as the weather makes them: wet, darker and the asphalt a little blue (the snow as it is)
paint_weather:
        movem.l d0-d3/a0-a2,-(sp)
        lea     wet_colours(pc),a2
.range: move.w  (a2)+,d2                        ; each range of colours
        bmi.s   .done
        move.w  (a2)+,d3
.col:   lea     palette,a0
        move.l  (a0,d2.w*4),d0
        tst.w   weather
        beq.s   .put
        cmp.w   #2,ground
        beq.s   .put
        lea     colour_tmp,a1                   ; each of red, green and blue 3/4, blue then 12 more
        move.l  d0,(a1)
        moveq   #1,d1
.chan:  moveq   #0,d0
        move.b  (a1,d1.w),d0
        mulu.w  #3,d0
        lsr.w   #2,d0
        cmp.w   #3,d1
        bne.s   .same
        add.w   #12,d0
        cmp.w   #255,d0
        bls.s   .same
        move.w  #255,d0
.same:  move.b  d0,(a1,d1.w)
        addq.w  #1,d1
        cmp.w   #4,d1
        blo.s   .chan
        move.l  (a1),d0
.put:   lea     VID+VID_PALETTE,a0
        move.l  d0,(a0,d2.w*4)
        addq.w  #1,d2
        cmp.w   d3,d2
        bls.s   .col
        bra.s   .range
.done:  movem.l (sp)+,d0-d3/a0-a2
        rts
wet_colours:
        dc.w    1,6,112,116,-1                  ; the asphalt's, the gravel's (from, to)

; A race begins: the drops anywhere on the screen; rain heard (snow falls quietly)
start_weather:
        movem.l d0-d2/a0,-(sp)
        clr.l   AUD+(V_RAIN*AUD_VOICE)+AUD_VOLUME
        tst.w   weather
        beq     .done
        lea     drops,a0
        moveq   #DROPS-1,d2
.drop:  bsr     random
        and.l   #$FFFF,d0
        divu.w  #SW,d0
        swap    d0
        move.w  d0,(a0)+
        bsr     random
        and.l   #$FFFF,d0
        divu.w  scr_h,d0
        swap    d0
        move.w  d0,(a0)+
        dbf     d2,.drop
        move.l  camx,last_camx
        move.l  camy,last_camy
        cmp.w   #2,ground
        beq.s   .done
        lea     AUD+(V_RAIN*AUD_VOICE),a0       ; a soft hiss
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #FILTER_HIGH,AUD_FILTER(a0)
        move.l  #3200<<16,AUD_CUTOFF(a0)
        clr.l   AUD_RESONANCE(a0)
        move.l  #60<<16,AUD_PITCH(a0)
        move.l  #300<<16,AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #300<<16,AUD_RELEASE(a0)
        move.l  #7<<16,AUD_VOLUME(a0)
        clr.l   AUD_PAN(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.done:  movem.l (sp)+,d0-d2/a0
        rts

; Rain or snow falling over the screen, a sprite a drop over all else; with one view the drops moved with
; the ground as the camera moves
draw_weather:
        movem.l d0-d7/a0-a2,-(sp)
        tst.w   weather
        beq     .done
        moveq   #0,d4                           ; D4, D5: how far the camera moved (one view only)
        moveq   #0,d5
        cmp.w   #1,views_on
        bne.s   .still
        move.l  camx,d4
        sub.l   last_camx,d4
        asr.l   #8,d4
        move.l  camy,d5
        sub.l   last_camy,d5
        asr.l   #8,d5
.still: move.l  camx,last_camx
        move.l  camy,last_camy
        moveq   #-2,d6                          ; D6, D7: how far a drop falls a frame
        moveq   #7,d7
        lea     sprites+S_RAIN,a1
        move.l  #(S_RAIN_W<<16)|S_RAIN_H,d3
        cmp.w   #2,ground
        bne.s   .rain
        moveq   #0,d6
        moveq   #1,d7
        lea     sprites+S_FLAKE,a1
        move.l  #(S_FLAKE_W<<16)|S_FLAKE_H,d3
.rain:  lea     drops,a0
        lea     VID+VID_SPRITE+(SPR_RAIN*VID_SPRITE_SIZE),a2
        moveq   #0,d2                           ; D2: the drop
.drop:  move.w  (a0),d0                         ; across
        add.w   d6,d0
        sub.w   d4,d0
        cmp.w   #2,ground                       ; (snow: a little side to side)
        bne.s   .wx1
        move.w  frame+2,d1
        and.w   #3,d1
        bne.s   .wx1
        move.w  frame+2,d1
        add.w   d2,d1
        add.w   d2,d1
        btst    #5,d1
        beq.s   .left
        addq.w  #2,d0
.left:  subq.w  #1,d0
.wx1:   tst.w   d0
        bpl.s   .wx2
        add.w   #SW,d0
        bra.s   .wx1
.wx2:   cmp.w   #SW,d0
        blt.s   .wx3
        sub.w   #SW,d0
        bra.s   .wx2
.wx3:   move.w  d0,(a0)
        move.w  2(a0),d1                        ; down
        add.w   d7,d1
        move.w  d2,d0
        and.w   #3,d0
        cmp.w   #2,ground
        beq.s   .slow
        add.w   d0,d1                           ; (rain: each its own speed)
.slow:  sub.w   d5,d1
.wy1:   tst.w   d1
        bpl.s   .wy2
        add.w   scr_h,d1
        bra.s   .wy1
.wy2:   cmp.w   scr_h,d1
        blt.s   .wy3
        sub.w   scr_h,d1
        bra.s   .wy2
.wy3:   move.w  d1,2(a0)
        moveq   #0,d0                           ; its sprite
        move.w  (a0),d0
        swap    d0
        move.l  d0,SPR_X(a2)
        moveq   #0,d0
        move.w  d1,d0
        swap    d0
        move.l  d0,SPR_Y(a2)
        move.l  a1,SPR_IMAGE(a2)
        move.l  d3,SPR_W(a2)
        clr.l   SPR_SCALEX(a2)
        clr.l   SPR_SCALEY(a2)
        clr.w   SPR_ANGLE(a2)
        clr.w   SPR_ALPHA(a2)
        move.w  #PRIO3,SPR_CTRL(a2)
        addq.l  #4,a0
        lea     VID_SPRITE_SIZE(a2),a2
        addq.w  #1,d2
        cmp.w   #DROPS,d2
        blo     .drop
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; The operator's menu, as an arcade machine's: ← → ← → ↑ ↑ ↓ on the title. Up and Down choose a setting, Left
; and Right change it, Space does what a line says (the sound test plays its sound); Esc, or EXIT, back
; ════════════════════════════════════════════════════════════════════════

; D0 = the keys pressed this frame (joy_new) → Z clear: the code has just been keyed. The code does nothing on
; the title before its last key, which the menu takes: as often left as right, the players changed twice
code_step:
        movem.l d0-d2/a0-a1,-(sp)
        and.b   #(1<<IN_LEFT)|(1<<IN_RIGHT)|(1<<IN_UP)|(1<<IN_DOWN),d0
        beq.s   .none
        moveq   #1,d1                           ; 1 left, 2 right, 3 up, 4 down
        btst    #IN_LEFT,d0
        bne.s   .key
        moveq   #2,d1
        btst    #IN_RIGHT,d0
        bne.s   .key
        moveq   #3,d1
        btst    #IN_UP,d0
        bne.s   .key
        moveq   #4,d1
.key:   lea     code_keys,a0                    ; the last CODE_LEN, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code(pc),a1
        moveq   #CODE_LEN-1,d2
.same:  cmpm.b  (a0)+,(a1)+
        dbne    d2,.same
        bne.s   .none
        lea     code_keys,a0                    ; (keyed: from nothing again)
        moveq   #CODE_LEN-1,d2
.clear: clr.b   (a0)+
        dbf     d2,.clear
        movem.l (sp)+,d0-d2/a0-a1
        andi.b  #$FB,ccr
        rts
.none:  movem.l (sp)+,d0-d2/a0-a1
        ori.b   #4,ccr
        rts
CODE_LEN        equ     7
the_code:
        dc.b    1,2,1,2,3,3,4                   ; ← → ← → ↑ ↑ ↓
        even

service:
        bsr     clear_sprites
        moveq   #1,d0
        bsr     set_screen
        moveq   #5,d0
        bsr     sfx
        clr.w   svc_sel
        clr.w   svc_top
        clr.w   svc_flash
.loop:  bsr     next_frame
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        tst.w   svc_flash
        beq.s   .still
        subq.w  #1,svc_flash
.still: move.b  joy_new,d5
        btst    #IN_ESC,d5
        bne     .leave
        move.w  svc_sel,d6
        btst    #IN_UP,d5
        beq.s   .noup
        subq.w  #1,d6
        bpl.s   .noup
        moveq   #0,d6
.noup:  btst    #IN_DOWN,d5
        beq.s   .nodown
        addq.w  #1,d6
        cmp.w   #SVC_ITEMS,d6
        blo.s   .nodown
        move.w  #SVC_ITEMS-1,d6
.nodown:
        move.w  d6,svc_sel
        move.w  svc_top,d0                      ; the lines shown: the one chosen among them
        cmp.w   d0,d6
        bhs.s   .below
        move.w  d6,svc_top
.below: move.w  d6,d0
        sub.w   #SERVICE_LINES-1,d0
        cmp.w   svc_top,d0
        ble.s   .shown
        move.w  d0,svc_top
.shown: lea     svc_items,a2
        move.w  d6,d0
        lsl.w   #4,d0
        add.w   d0,a2                           ; A2: its line
        moveq   #0,d1
        btst    #IN_LEFT,d5
        beq.s   .noleft
        moveq   #-1,d1
.noleft:
        btst    #IN_RIGHT,d5
        beq.s   .noright
        moveq   #1,d1
.noright:
        tst.w   d1
        beq.s   .unchanged
        bsr     svc_change
.unchanged:
        btst    #IN_FIRE,d5
        beq.s   .text
        cmp.b   #MK_ACTION,MI_KIND(a2)
        bne.s   .test
        move.l  MI_NAMES(a2),d0                 ; a deed: its routine (0: EXIT)
        beq.s   .leave
        move.l  d0,a0
        jsr     (a0)
        move.w  #60,svc_flash
        moveq   #4,d0
        bsr     sfx
        bra.s   .text
.test:  cmp.b   #OPT_SOUND,MI_OPT(a2)           ; the sound test: its sound
        bne.s   .text
        moveq   #0,d0
        move.b  opts+OPT_SOUND,d0
        bsr     sfx
.text:  bsr     service_text
        bra     .loop
.leave: bsr     save_options
        bra     title

; D1 = ±1, A2 = a line: its setting one on or back, within its values; the tune heard or not at once
svc_change:
        movem.l d0-d2/a0,-(sp)
        cmp.b   #MK_ACTION,MI_KIND(a2)
        beq.s   .done
        lea     opts,a0
        moveq   #0,d0
        move.b  MI_OPT(a2),d0
        move.b  (a0,d0.w),d2
        ext.w   d2
        add.w   d1,d2
        bmi.s   .done
        cmp.w   MI_COUNT(a2),d2
        bhs.s   .done
        move.b  d2,(a0,d0.w)
        moveq   #6,d0
        bsr     sfx
        cmp.b   #OPT_MUSIC,MI_OPT(a2)
        bne.s   .done
        tst.b   opts+OPT_MUSIC
        beq.s   .stop
        bsr     music
        bra.s   .done
.stop:  rom     ROM_MUSICSTOP
        clr.w   music_on
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The menu's words: its lines from the top one shown, each its name and its value (the one chosen in yellow,
; with >), a deed's DONE a moment once done
service_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     clear_text
        moveq   #0,d0
        move.l  #(16<<16)|4,d1
        move.l  #(288<<16)|172,d2
        bsr     panel
        lea     txt_service(pc),a0
        move.l  #(SW/2)<<16|10,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #0,d6                           ; D6: the line on the screen
.line:  move.w  svc_top,d7
        add.w   d6,d7                           ; D7: the line of the menu
        cmp.w   #SVC_ITEMS,d7
        bhs     .lines
        lea     svc_items,a2
        move.w  d7,d0
        lsl.w   #4,d0
        add.w   d0,a2
        moveq   #0,d3                           ; (the one chosen: > and yellow)
        lea     line_buf,a1
        move.b  #' ',(a1)
        cmp.w   svc_sel,d7
        bne.s   .mark
        move.b  #'>',(a1)
        moveq   #1,d3
.mark:  addq.l  #1,a1
        move.l  MI_LABEL(a2),a0
        bsr     copy
        clr.b   (a1)
        move.w  d6,d4
        mulu.w  #15,d4
        add.w   #30,d4                          ; D4: its y
        lea     line_buf,a0
        move.l  #26<<16,d1
        move.w  d4,d1
        bsr     text_line
        lea     line_buf,a1                     ; its value, to the right
        bsr     svc_value
        clr.b   (a1)
        move.l  a1,d0
        sub.l   #line_buf,d0
        beq.s   .next
        mulu.w  #6,d0
        move.l  #290,d1
        sub.l   d0,d1
        swap    d1
        move.w  d4,d1
        lea     line_buf,a0
        bsr     text_line
.next:  addq.w  #1,d6
        cmp.w   #SERVICE_LINES,d6
        blo     .line
.lines: lea     txt_svc_keys(pc),a0
        move.l  #(SW/2)<<16|156,d1
        moveq   #0,d2
        bsr     text_centred
        movem.l (sp)+,d0-d7/a0-a2
        rts

; A2 = a line, D7 = its number → A1: its value (a deed: DONE a moment after it is done, else nothing)
svc_value:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d0
        move.b  MI_KIND(a2),d0
        cmp.w   #MK_ACTION,d0
        bne.s   .set
        tst.w   svc_flash
        beq.s   .done
        cmp.w   svc_sel,d7
        bne.s   .done
        lea     txt_done(pc),a0
        bsr     copy
        bra.s   .done
.set:   lea     opts,a0
        moveq   #0,d1
        move.b  MI_OPT(a2),d1
        moveq   #0,d2
        move.b  (a0,d1.w),d2                    ; D2: its value
        cmp.w   #MK_NAMES,d0
        beq.s   .name
        move.w  MI_STEP(a2),d1                  ; a number or a percentage: base + step · value
        mulu.w  d2,d1
        add.w   MI_BASE(a2),d1
        move.w  d1,d0
        bsr     number
        cmp.b   #MK_PERCENT,MI_KIND(a2)
        bne.s   .done
        move.b  #'%',(a1)+
        bra.s   .done
.name:  move.l  MI_NAMES(a2),a0
        lsl.w   #2,d2
        move.l  (a0,d2.w),a0
        bsr     copy
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The deeds: the records cleared (the ghosts with them), a new season, the settings as they came
svc_records:
        movem.l d0/a0,-(sp)
        lea     rec_times,a0
        move.w  #REC_TRACKS*2-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        bsr     save_records
        move.w  #-1,ghost_track
        movem.l (sp)+,d0/a0
        rts

svc_season:
        bra     new_season

svc_factory:
        movem.l d0/a0-a1,-(sp)
        lea     opts_default(pc),a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        movem.l (sp)+,d0/a0-a1
        rts

; The settings from grandslide.cfg (none, or not settings: as they came)
load_options:
        movem.l d0-d1/a0-a1,-(sp)
        lea     cfg_name(pc),a0
        lea     opts_file,a1
        moveq   #4+OPTS,d1
        rom     ROM_LOAD
        cmp.l   #4+OPTS,d0
        bne.s   .new
        cmp.l   #OPTS_MAGIC,opts_file
        beq.s   .done
.new:   bsr     svc_factory
.done:  moveq   #0,d0
        move.b  opts+OPT_LAPS,d0
        addq.w  #1,d0
        move.w  d0,laps
        movem.l (sp)+,d0-d1/a0-a1
        rts

save_options:
        movem.l d0-d2/a0,-(sp)
        move.l  #OPTS_MAGIC,opts_file
        lea     cfg_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     opts_file,a0
        moveq   #4+OPTS,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

opts_default:
        dc.b    2,3,3,1,2,4,2,1,0,1,1,0,0,0,0,0 ; 3 laps, 100 %, 100 %, normal, normal, 100 %, 100 %, bumps, random,
                                                ; oil, the tune, 100 %, sound 0

; A0 = a car over the line for a lap after its first: A1 = LAP n (its player's own words, kept while shown)
lap_words:
        movem.l d0-d1/a0/a2,-(sp)
        move.l  a0,a2                           ; A2: the car
        moveq   #0,d0
        move.w  CR_MINE(a2),d0
        subq.w  #1,d0
        lsl.w   #3,d0
        lea     lap_msgs,a1
        add.l   d0,a1
        move.l  a1,-(sp)
        lea     txt_lap(pc),a0
        bsr     copy
        move.w  CR_LAP(a2),d0
        bsr     number
        clr.b   (a1)
        move.l  (sp)+,a1
        movem.l (sp)+,d0-d1/a0/a2
        rts

; → line_buf: STANDINGS  YOU 9  BLUE 7  YELLOW 4  GREEN 2 (the season's points, the most first)
standings_line:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     rank_season
        lea     line_buf,a1
        lea     txt_standings(pc),a0
        bsr     copy
        moveq   #0,d2
.car:   move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        lea     order,a2
        move.b  (a2,d2.w),d0
        bsr     name_of
        bsr     copy_name
        move.b  #' ',(a1)+
        lea     totals,a2
        move.w  (a2,d0.w*2),d0
        bsr     number
        addq.w  #1,d2
        cmp.w   #NCARS,d2
        blo.s   .car
        clr.b   (a1)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; D0 = a car → A0 = its name (YOU, BLUE …; P1, P2 with two players), padded with spaces
name_of:
        move.l  d0,-(sp)
        and.w   #3,d0
        lsl.w   #2,d0
        lea     car_names(pc),a0
        cmp.w   #2,players
        bne.s   .one
        lea     car_names2(pc),a0
.one:   move.l  (a0,d0.w),a0
        move.l  (sp)+,d0
        rts

; A0 = a name: copied to A1 up to its first space, A1 moved on
copy_name:
        movem.l d1/a0,-(sp)
.char:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   #' ',d1
        beq.s   .done
        move.b  d1,(a1)+
        bra.s   .char
.done:  movem.l (sp)+,d1/a0
        rts

; D0.w = a number 0–999: its digits (as few as it needs) to A1
number: movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        moveq   #1,d1
        cmp.w   #10,d0
        blo.s   .put
        moveq   #2,d1
        cmp.w   #100,d0
        blo.s   .put
        moveq   #3,d1
.put:   bsr     digits
        movem.l (sp)+,d0-d1
        rts

; → order: the cars' numbers, the most season's points first (the same: in order)
rank_season:
        movem.l d0-d4/a0-a1,-(sp)
        lea     order,a0
        moveq   #0,d0
.fill:  move.b  d0,(a0,d0.w)
        addq.w  #1,d0
        cmp.w   #NCARS,d0
        blo.s   .fill
        lea     totals,a1
        moveq   #NCARS-2,d4
.pass:  moveq   #0,d0
.pair:  moveq   #0,d1
        move.b  (a0,d0.w),d1
        moveq   #0,d2
        move.b  1(a0,d0.w),d2
        move.w  (a1,d2.w*2),d3
        cmp.w   (a1,d1.w*2),d3
        bls.s   .ok
        move.b  d2,(a0,d0.w)                    ; the next has more: before it
        move.b  d1,1(a0,d0.w)
.ok:    addq.w  #1,d0
        cmp.w   #NCARS-1,d0
        blo.s   .pair
        dbf     d4,.pass
        movem.l (sp)+,d0-d4/a0-a1
        rts

; The season from grandslide.sav (none, or not a season's: a new one, the ghost on)
load_season:
        movem.l d0-d1/a0-a1,-(sp)
        lea     sav_name(pc),a0
        lea     season,a1
        move.l  #SAVE_SIZE,d1
        rom     ROM_LOAD
        cmp.l   #SAVE_SIZE,d0
        bne.s   .new
        cmp.l   #SAVE_MAGIC,season
        bne.s   .new
        cmp.w   #TRACKS,sv_race                 ; (one over already: a new one)
        blo.s   .done
        bsr     new_season
        bra.s   .done
.new:   move.w  #1,sv_ghost
        bsr     new_season
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; A new season: no races run, no points, no upgrades (the ghost as it was), kept
new_season:
        movem.l d0/a0,-(sp)
        move.l  #SAVE_MAGIC,season
        clr.w   sv_race
        lea     kits,a0
        moveq   #(((NCARS*4)+(NCARS*2)+(NCARS*2))/2)-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        bsr     save_season
        movem.l (sp)+,d0/a0
        rts

; The season to grandslide.sav
save_season:
        movem.l d0-d2/a0,-(sp)
        lea     sav_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     season,a0
        move.l  #SAVE_SIZE,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The track's records cleared (its ghost no more, as it is not the record's), kept
clear_records:
        movem.l d0/a0,-(sp)
        move.w  track_no,d0
        lsl.w   #3,d0
        lea     rec_times,a0
        clr.l   (a0,d0.w)
        clr.l   4(a0,d0.w)
        bsr     save_records
        move.w  #-1,ghost_track
        movem.l (sp)+,d0/a0
        rts

; → D0: the title's keys pressed this frame: bit 0 N (a new season), 1 G (the ghost), 2 R (the weather),
; 3 Delete or Backspace (the records)
title_keys:
        movem.l d1/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        btst    #1,INP_KEYS+2(a0)               ; N ($11)
        beq.s   .keyg
        bset    #0,d0
.keyg:  btst    #2,INP_KEYS+1(a0)               ; G ($0A)
        beq.s   .keyr
        bset    #1,d0
.keyr:  btst    #5,INP_KEYS+2(a0)               ; R ($15)
        beq.s   .keydel
        bset    #2,d0
.keydel:
        btst    #4,INP_KEYS+9(a0)               ; Delete ($4C)
        bne.s   .del
        btst    #2,INP_KEYS+5(a0)               ; Backspace ($2A)
        beq.s   .new
.del:   bset    #3,d0
.new:   move.b  keys_prev,d1
        move.b  d0,keys_prev
        not.b   d1
        and.b   d1,d0
        movem.l (sp)+,d1/a0
        rts

; The season over: its champion and the standings, to a tune; Space a new season
champion:
        bsr     clear_sprites
        moveq   #1,d0
        bsr     set_screen
        bsr     music
.loop:  bsr     next_frame
        lea     cars,a0
        moveq   #NCARS-1,d7
.drive: bsr     ai_drive
        lea     CR_SIZE(a0),a0
        dbf     d7,.drive
        bsr     move_cars
        bsr     draw_world
        bsr     champion_text
        btst    #IN_FIRE,joy_new
        beq.s   .loop
        bsr     new_season
        clr.w   track_no
        bra     title

champion_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     clear_text
        moveq   #0,d0
        move.l  #(40<<16)|20,d1
        move.l  #(240<<16)|140,d2
        bsr     panel
        bsr     rank_season
        lea     txt_over(pc),a0
        move.l  #(SW/2)<<16|28,d1
        moveq   #1,d2
        bsr     text_centred
        lea     line_buf,a1                     ; CHAMPION: YOU
        lea     txt_champ(pc),a0
        bsr     copy
        moveq   #0,d0
        move.b  order,d0
        bsr     name_of
        bsr     copy_name
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|46,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #0,d6                           ; the standings, place by place
.row:   lea     line_buf,a1
        move.w  d6,d0
        addq.w  #1,d0
        bsr     ordinal
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        lea     order,a2
        move.b  (a2,d6.w),d0
        move.w  d0,d7
        bsr     name_of
        bsr     copy
        move.b  #' ',(a1)+
        lea     totals,a2
        move.w  (a2,d7.w*2),d0
        cmp.w   #10,d0
        bhs.s   .wide
        move.b  #' ',(a1)+
.wide:  bsr     number
        lea     txt_points(pc),a0
        bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        move.w  d6,d1
        mulu.w  #14,d1
        add.w   #70,d1
        add.l   #84<<16,d1
        moveq   #0,d3
        cmp.w   players,d7                      ; (the players in yellow)
        bhs.s   .white
        moveq   #1,d3
.white: bsr     text_line
        addq.w  #1,d6
        cmp.w   #NCARS,d6
        blo.s   .row
        move.l  frame,d0
        and.w   #32,d0
        bne.s   .done
        lea     txt_newseason(pc),a0
        move.l  #(SW/2)<<16|142,d1
        moveq   #0,d2
        bsr     text_centred
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; The ghost: the record lap as it was driven, see-through, beside you on your laps (two players: each its own)
; ════════════════════════════════════════════════════════════════════════

; The players' laps as they go, a sample a frame from the line on (one of them the record: the ghost)
record_laps:
        movem.l d0-d3/a0-a1,-(sp)
        cmp.w   #ST_RACE,state
        bne     .done
        tst.w   net_run
        bne     .done
        lea     cars,a0
        moveq   #0,d3                           ; D3: the player, 0 or 1
.car:   tst.w   CR_DONE(a0)
        bne.s   .next
        tst.w   CR_LAP(a0)
        beq.s   .next
        lea     lap_n,a1
        moveq   #0,d0
        move.w  (a1,d3.w*2),d0
        cmp.w   #GHOST_MAX,d0
        bhs.s   .next                           ; (a lap too long for one)
        addq.w  #1,(a1,d3.w*2)
        lea     lap_rec,a1
        move.l  d3,d1
        mulu.l  #GHOST_MAX*GS_SIZE,d1
        add.l   d1,a1
        lsl.l   #3,d0
        add.l   d0,a1                           ; A1: its sample
        move.l  CR_X(a0),d0
        asr.l   #8,d0
        move.w  d0,GS_X(a1)
        move.l  CR_Y(a0),d0
        asr.l   #8,d0
        move.w  d0,GS_Y(a1)
        move.w  CR_DIR(a0),GS_DIR(a1)
        move.b  CR_LEVEL+1(a0),GS_LEVEL(a1)
        st      GS_H(a1)                        ; (fallen in: not there)
        tst.w   CR_CRASH(a0)
        bgt.s   .next
        bsr     air_height
        cmp.w   #254,d2
        bls.s   .high
        move.w  #254,d2
.high:  move.b  d2,GS_H(a1)
.next:  lea     CR_SIZE(a0),a0
        addq.w  #1,d3
        cmp.w   players,d3
        blo     .car
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; A0 = a player's car over the line: its lap recorded from here, and its ghost from its start (once over the
; line for the last time: no more)
new_lap:
        movem.l d0-d1/a1,-(sp)
        tst.w   net_run
        bne.s   .done
        tst.w   CR_HUMAN(a0)
        beq.s   .done
        move.w  CR_HUMAN(a0),d1
        lea     lap_n,a1
        clr.w   -2(a1,d1.w*2)
        lea     ghost_pos,a1
        move.w  #-1,-2(a1,d1.w*2)
        tst.w   sv_ghost                        ; (turned off on the title: G)
        beq.s   .done
        move.w  laps,d0
        cmp.w   CR_LAP(a0),d0
        blo.s   .done
        tst.l   ghost+GH_N
        beq.s   .done
        move.w  ghost_track,d0
        cmp.w   track_no,d0
        bne.s   .done
        clr.w   -2(a1,d1.w*2)
.done:  movem.l (sp)+,d0-d1/a1
        rts

; D0 = a player's lap (frames), A0 = the car: if it is the track's record now, the lap as it was driven is the ghost
keep_ghost:
        movem.l d0-d2/a1-a2,-(sp)
        tst.w   net_run
        bne.s   .done
        move.w  track_no,d1
        lsl.w   #3,d1
        lea     rec_times,a1
        cmp.l   (a1,d1.w),d0
        bne.s   .done
        moveq   #0,d1
        move.w  CR_HUMAN(a0),d1
        subq.l  #1,d1                           ; D1: the player, 0 or 1
        lea     lap_n,a1
        moveq   #0,d2
        move.w  (a1,d1.w*2),d2                  ; D2: its samples
        move.w  track_no,ghost_track
        move.w  #1,ghost_new
        move.l  #GHOST_MAGIC,ghost+GH_MAGIC
        move.l  d0,ghost+GH_LAP
        clr.l   ghost+GH_N
        cmp.w   #GHOST_MAX,d2
        bhs.s   .done                           ; (too long to keep: no ghost)
        move.l  d2,ghost+GH_N
        lea     lap_rec,a1
        mulu.l  #GHOST_MAX*GS_SIZE,d1
        add.l   d1,a1
        lea     ghost+GH_HEAD,a2
        subq.l  #1,d2
        bmi.s   .done
.copy:  move.l  (a1)+,(a2)+
        move.l  (a1)+,(a2)+
        dbf     d2,.copy
.done:  movem.l (sp)+,d0-d2/a1-a2
        rts

; The track's ghost from its file, unless it is in memory already; not the record's (or none): no ghost
load_ghost:
        movem.l d0-d1/a0-a1,-(sp)
        move.w  track_no,d0
        cmp.w   ghost_track,d0
        beq.s   .done
        move.w  d0,ghost_track
        clr.w   ghost_new
        bsr     ghost_path
        lea     ghost,a1
        move.l  #GH_HEAD+(GHOST_MAX*GS_SIZE),d1
        rom     ROM_LOAD
        tst.l   d0
        bmi.s   .none
        cmp.l   #GH_HEAD,d0
        blo.s   .none
        cmp.l   #GHOST_MAGIC,ghost+GH_MAGIC
        bne.s   .none
        sub.l   #GH_HEAD,d0
        move.l  ghost+GH_N,d1
        lsl.l   #3,d1
        cmp.l   d1,d0
        bne.s   .none
        move.w  track_no,d0
        lsl.w   #3,d0
        lea     rec_times,a0
        move.l  (a0,d0.w),d1
        beq.s   .none
        cmp.l   ghost+GH_LAP,d1
        beq.s   .done
.none:  clr.l   ghost+GH_N
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The ghost to ghost<n>.gsg
save_ghost:
        movem.l d0-d2/a0,-(sp)
        bsr     ghost_path
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     ghost,a0
        move.l  ghost+GH_N,d2
        lsl.l   #3,d2
        add.l   #GH_HEAD,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; → A0 = the ghost's file for the track: ghost01.gsg …
ghost_path:
        movem.l d0-d1/a1,-(sp)
        lea     ghost_name,a1
        lea     txt_gname(pc),a0
        bsr     copy
        move.w  track_no,d0
        addq.w  #1,d0
        moveq   #2,d1
        bsr     digits
        lea     txt_gext(pc),a0
        bsr     copy
        clr.b   (a1)
        lea     ghost_name,a0
        movem.l (sp)+,d0-d1/a1
        rts

; The ghost where the record lap's car was as far into its lap as you are into yours: the frame's sample. With
; two players each has its own, in its own half: the second's registers written at the bar (build_split)
draw_ghost:
        movem.l d0-d4/a0-a3,-(sp)
        lea     VID+VID_SPRITE+(SPR_GHOST*VID_SPRITE_SIZE),a1
        cmp.w   #ST_COUNT,state                 ; (a race's: the title's letter otherwise)
        blo.s   .done
        cmp.w   #ST_RESULTS,state
        bhs.s   .done
        move.l  #sprites+S_CAR_0,SPR_IMAGE(a1)
        move.l  #(S_CAR_0_W<<16)|S_CAR_0_H,SPR_W(a1)
        lea     views,a3
        moveq   #0,d4
        bsr.s   .one
        cmp.w   #2,views_on
        bne.s   .done
        lea     ghost2,a1
        lea     views+VW_SIZE,a3
        moveq   #1,d4
        bsr.s   .one
.done:  movem.l (sp)+,d0-d4/a0-a3
        rts
; D4 = a player, A3 = its view, A1 = its ghost's sprite registers
.one:   clr.w   SPR_CTRL(a1)
        lea     ghost_pos,a2
        moveq   #0,d0
        move.w  (a2,d4.w*2),d0
        bmi     .none
        cmp.l   ghost+GH_N,d0
        blo.s   .on
        move.w  #-1,(a2,d4.w*2)                 ; its lap over (you are slower): gone
        bra     .none
.on:    addq.w  #1,(a2,d4.w*2)
        lea     ghost+GH_HEAD,a0
        lsl.l   #3,d0
        add.l   d0,a0
        moveq   #0,d2
        move.b  GS_H(a0),d2
        cmp.w   #255,d2
        beq     .none
        move.w  GS_X(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        sub.l   VW_CAMX(a3),d0
        lsl.l   #8,d0
        sub.l   #(S_CAR_0_W/2)<<16,d0
        move.l  d0,SPR_X(a1)
        move.w  GS_Y(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        sub.l   VW_CAMY(a3),d0
        lsl.l   #8,d0
        sub.l   #(S_CAR_0_H/2)<<16,d0
        moveq   #0,d1
        move.w  VW_TOP(a3),d1
        swap    d1
        add.l   d1,d0
        move.l  d0,SPR_Y(a1)
        move.w  GS_DIR(a0),SPR_ANGLE(a1)
        move.l  d2,d3                           ; bigger in the air
        mulu.w  #1638,d3
        add.l   #$10000,d3
        tst.w   d2
        bne.s   .scale
        moveq   #0,d3
.scale: move.l  d3,SPR_SCALEX(a1)
        move.l  d3,SPR_SCALEY(a1)
        move.w  #GHOST_ALPHA,SPR_ALPHA(a1)
        move.w  #PRIO2,d0
        tst.b   GS_LEVEL(a0)
        bne.s   .over
        tst.w   d2
        beq.s   .prio
.over:  move.w  #PRIO3,d0
.prio:  move.w  d0,SPR_CTRL(a1)
.none:  rts

; A0 = a car → D2.l = how high it is in the air, pixels: a jump's arc (4h t (T − t) / T², h = T/3)
air_height:
        movem.l d3-d4,-(sp)
        moveq   #0,d2
        move.w  CR_AIR(a0),d3
        beq.s   .low
        move.w  CR_AIRT(a0),d4
        sub.w   d3,d4
        mulu.w  d3,d4
        lsl.l   #2,d4
        move.w  CR_AIRT(a0),d3
        mulu.w  #3,d3
        divu.w  d3,d4
        move.w  d4,d2
.low:   movem.l (sp)+,d3-d4
        rts

; ════════════════════════════════════════════════════════════════════════
; A big jump missed: in the water or down the chasm, then back on the way well before it
; ════════════════════════════════════════════════════════════════════════

; A0 = a car over the edge: going down from now (CR_CRASH counts the frames), a splash or dust round it, a
; crash heard if it is a player's
fall_in:
        movem.l d0-d4/a1-a2,-(sp)
        move.w  #1,CR_CRASH(a0)
        clr.w   CR_AIR(a0)
        clr.l   CR_FWD(a0)
        clr.l   CR_SIDE(a0)
        move.l  track,a1
        move.w  TK_DUST(a1),d4                  ; D4: the puffs' kind
        lea     splash(pc),a2
        moveq   #5,d3
.puff:  bsr     new_puff
        move.w  (a2)+,d0
        ext.l   d0
        lsl.l   #8,d0
        add.l   CR_X(a0),d0
        move.l  d0,PT_X(a1)
        move.w  (a2)+,d0
        ext.l   d0
        lsl.l   #8,d0
        add.l   CR_Y(a0),d0
        move.l  d0,PT_Y(a1)
        move.w  d3,PT_AGE(a1)                   ; (a little older each: not all alike)
        addq.w  #1,PT_AGE(a1)
        move.w  d4,PT_KIND(a1)
        dbf     d3,.puff
        tst.w   CR_MINE(a0)
        beq.s   .quiet
        moveq   #7,d0
        bsr     sfx
.quiet: movem.l (sp)+,d0-d4/a1-a2
        rts
splash: dc.w    -8,-4,8,-4,0,8,-6,6,6,6,0,-8    ; where the puffs go round it, pixels

; A0 = a car gone down: back on the middle of the way LEAP_RUN points before the big jump it missed, standing,
; facing along the way, blinking a while; a player's view straight there
respawn:
        movem.l d0-d5/a1,-(sp)
        move.w  CR_WAY(a0),d0                   ; the jump nearest where it fell in
        move.w  leaps,d4                        ; D4: the nearest so far, D5 how far
        bmi.s   .none
        move.w  d4,d1
        bsr     apart
        move.w  d3,d5
        moveq   #1,d2
.near:  lea     leaps,a1
        move.w  (a1,d2.w*2),d1
        bmi.s   .back
        bsr     apart
        cmp.w   d5,d3
        bhs.s   .far
        move.w  d1,d4
        move.w  d3,d5
.far:   addq.w  #1,d2
        cmp.w   #LEAPS,d2
        blo.s   .near
.back:  move.w  d4,d0
        sub.w   #LEAP_RUN,d0
        bra.s   .at
.none:  subq.w  #4,d0                           ; (no big jump: a little back)
.at:    tst.w   d0
        bpl.s   .in
        add.w   ways_n,d0
.in:    move.w  d0,CR_WAY(a0)
        bsr     way_at                          ; A1: that point
        move.w  WP_X(a1),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,CR_X(a0)
        move.w  WP_Y(a1),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,CR_Y(a0)
        moveq   #0,d0
        move.b  WP_DIR(a1),d0
        lsl.w   #8,d0
        move.w  d0,CR_DIR(a0)
        clr.l   CR_VX(a0)
        clr.l   CR_VY(a0)
        clr.l   CR_FWD(a0)
        clr.l   CR_SIDE(a0)
        clr.w   CR_AIR(a0)
        clr.w   CR_SPIN(a0)
        move.w  #-BLINK,CR_CRASH(a0)
        lea     views,a1                        ; its view there at once
        move.w  views_on,d2
        subq.w  #1,d2
.view:  cmp.l   VW_CAR(a1),a0
        bne.s   .other
        bsr     camera_aim
        move.l  d0,VW_CAMX(a1)
        move.l  d1,VW_CAMY(a1)
.other: lea     VW_SIZE(a1),a1
        dbf     d2,.view
        move.l  views+VW_CAMX,camx
        move.l  views+VW_CAMY,camy
        movem.l (sp)+,d0-d5/a1
        rts

; D0, D1 = two points of the way → D3.w = how many points apart, round the shorter way
apart:  move.l  d4,-(sp)
        move.w  d0,d3
        sub.w   d1,d3
        bpl.s   .pos
        neg.w   d3
.pos:   move.w  ways_n,d4
        sub.w   d3,d4
        cmp.w   d3,d4
        bhs.s   .done
        move.w  d4,d3
.done:  move.l  (sp)+,d4
        rts

; D4 = 0 the lap, 1 the race: the track's record, "LAP RECORD 0:15.88" (with NEW before it if this race broke
; it, D3 = 1; else 0), to A1
record_text:
        movem.l d0/a0,-(sp)
        moveq   #0,d3
        btst    d4,rec_new
        beq.s   .old
        moveq   #1,d3
        lea     txt_new(pc),a0
        bsr     copy
.old:   lea     txt_rlap(pc),a0
        tst.w   d4
        beq.s   .which
        lea     txt_rrace(pc),a0
.which: bsr     copy
        bsr     record_time
        movem.l (sp)+,d0/a0
        rts

; D4 = 0 the lap, 1 the race: the track's record as a time, or -:--.-- when there is none, to A1
record_time:
        movem.l d0/a0,-(sp)
        move.w  track_no,d0
        add.w   d0,d0
        add.w   d4,d0
        lsl.w   #2,d0
        lea     rec_times,a0
        move.l  (a0,d0.w),d0
        beq.s   .none
        bsr     time_text
        bra.s   .done
.none:  lea     txt_dnf(pc),a0
        bsr     copy
.done:  movem.l (sp)+,d0/a0
        rts

; Each car's place: the finished in the order they finished, then the furthest round
rank_cars:
        movem.l d0-d7/a0-a1,-(sp)
        lea     cars,a1
        lea     prog,a0
        moveq   #NCARS-1,d7
.prog:  bsr     progress_of
        tst.w   CR_DONE(a1)
        beq.s   .racing
        move.l  #$100000,d0
        sub.w   CR_DONE(a1),d0
.racing:
        move.l  d0,(a0)+
        lea     CR_SIZE(a1),a1
        dbf     d7,.prog
        lea     cars,a1
        lea     prog,a0
        moveq   #0,d6                           ; this car …
.car:   moveq   #1,d2
        move.l  (a0,d6.w*4),d3
        moveq   #0,d5                           ; … against each other
.other: cmp.w   d6,d5
        beq.s   .skip
        move.l  (a0,d5.w*4),d4
        cmp.l   d3,d4
        bgt.s   .ahead
        bne.s   .skip
        cmp.w   d6,d5                           ; level: the first in the list ahead
        bhs.s   .skip
.ahead: addq.w  #1,d2
.skip:  addq.w  #1,d5
        cmp.w   #NCARS,d5
        blo.s   .other
        move.w  d2,CR_PLACE(a1)
        lea     CR_SIZE(a1),a1
        addq.w  #1,d6
        cmp.w   #NCARS,d6
        blo.s   .car
        movem.l (sp)+,d0-d7/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Smoke and dust
; ════════════════════════════════════════════════════════════════════════

; The car in A0 sliding on the road smokes; fast on grass or sand it throws dust
car_puffs:
        movem.l d0-d4/a1,-(sp)
        tst.w   CR_AIR(a0)
        bne     .done
        subq.w  #1,CR_PUFF(a0)
        bpl     .done
        move.w  #2,CR_PUFF(a0)
        moveq   #0,d4                           ; smoke …
        cmp.w   #3,CR_SURF(a0)                  ; (on ice or oil: nothing)
        beq     .done
        cmp.w   #4,CR_SURF(a0)
        beq     .done
        cmp.w   #5,CR_SURF(a0)                  ; (through a puddle: spray)
        beq.s   .spray
        tst.w   CR_SURF(a0)
        bne.s   .off
        tst.w   ground                          ; (a road of gravel or snow: thrown up as off it; a wet
        bne.s   .off                            ; one: spray)
        tst.w   weather
        bne.s   .off
        move.l  CR_SIDE(a0),d0
        bpl.s   .side
        neg.l   d0
.side:  cmp.l   #110,d0
        blo     .done
        bra.s   .puff
.off:   moveq   #1,d4                           ; … or dust (snow, wet: white)
        cmp.w   #2,ground
        beq.s   .spray
        tst.w   weather
        beq.s   .dust
.spray: moveq   #0,d4
.dust:
        move.l  CR_FWD(a0),d0
        bpl.s   .fwd
        neg.l   d0
.fwd:   cmp.l   #120,d0
        blo.s   .done
.puff:  bsr     new_puff
        move.w  CR_DIR(a0),d0                   ; behind it
        bsr     sincos
        muls.l  #12*256,d1
        moveq   #14,d0
        asr.l   d0,d1
        muls.l  #12*256,d2
        asr.l   d0,d2
        move.l  CR_X(a0),d3
        sub.l   d1,d3
        move.l  d3,PT_X(a1)
        move.l  CR_Y(a0),d3
        sub.l   d2,d3
        move.l  d3,PT_Y(a1)
        move.w  #1,PT_AGE(a1)
        move.w  d4,PT_KIND(a1)
.done:  movem.l (sp)+,d0-d4/a1
        rts

; → A1 = a puff to use: a free one, or an old one
new_puff:
        move.l  d1,-(sp)
        lea     puffs,a1
        moveq   #MAX_PUFF-1,d1
.free:  tst.w   PT_AGE(a1)
        beq.s   .use
        lea     PT_SIZE(a1),a1
        dbf     d1,.free
        lea     puffs,a1
        move.w  frame+2,d1
        and.w   #MAX_PUFF-1,d1
        mulu.w  #PT_SIZE,d1
        add.l   d1,a1
.use:   move.l  (sp)+,d1
        rts

update_puffs:
        movem.l d0/a1,-(sp)
        lea     puffs,a1
        moveq   #MAX_PUFF-1,d0
.puff:  tst.w   PT_AGE(a1)
        beq.s   .next
        addq.w  #1,PT_AGE(a1)
        cmp.w   #PUFF_LIFE,PT_AGE(a1)
        blo.s   .next
        clr.w   PT_AGE(a1)
.next:  lea     PT_SIZE(a1),a1
        dbf     d0,.puff
        movem.l (sp)+,d0/a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Drawing
; ════════════════════════════════════════════════════════════════════════

; Each view's camera after its car (in the title the first car), ahead of it the way it goes, easing there;
; the first's also in camx, camy
update_camera:
        movem.l d0-d2/a1,-(sp)
        lea     views,a1
        move.w  views_on,d2
        subq.w  #1,d2
.view:  bsr.s   camera_aim
        sub.l   VW_CAMX(a1),d0
        asr.l   #3,d0
        add.l   d0,VW_CAMX(a1)
        sub.l   VW_CAMY(a1),d1
        asr.l   #3,d1
        add.l   d1,VW_CAMY(a1)
        lea     VW_SIZE(a1),a1
        dbf     d2,.view
        move.l  views+VW_CAMX,camx
        move.l  views+VW_CAMY,camy
        movem.l (sp)+,d0-d2/a1
        rts
snap_camera:
        movem.l d0-d2/a1,-(sp)
        lea     views,a1
        move.w  views_on,d2
        subq.w  #1,d2
.view:  bsr.s   camera_aim
        move.l  d0,VW_CAMX(a1)
        move.l  d1,VW_CAMY(a1)
        lea     VW_SIZE(a1),a1
        dbf     d2,.view
        move.l  views+VW_CAMX,camx
        move.l  views+VW_CAMY,camy
        movem.l (sp)+,d0-d2/a1
        rts

; A1 = a view → D0, D1: where its camera wants to be (1/256 pixels), on the map
camera_aim:
        movem.l d2/a0,-(sp)
        move.l  VW_CAR(a1),a0
        move.l  CR_VX(a0),d0
        muls.l  #LEAD,d0
        add.l   CR_X(a0),d0
        sub.l   #(SW/2)<<8,d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.l   cam_maxx,d0
        ble.s   .x1
        move.l  cam_maxx,d0
.x1:    move.l  CR_VY(a0),d1
        muls.l  #LEAD,d1
        add.l   CR_Y(a0),d1
        moveq   #0,d2
        move.w  VW_H(a1),d2
        lsl.l   #7,d2                           ; (half its height, 1/256 pixels)
        sub.l   d2,d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    move.l  track,a0                        ; the map's foot less its height
        moveq   #0,d2
        move.w  TK_H(a0),d2
        lsl.l   #4,d2
        sub.w   VW_H(a1),d2
        lsl.l   #8,d2
        cmp.l   d2,d1
        ble.s   .y1
        move.l  d2,d1
.y1:    movem.l (sp)+,d2/a0
        rts

; The layers scrolled, the cars, their shadows and smoke, the minimap and the lights
draw_world:
        movem.l d0-d7/a0-a2/a5,-(sp)
        lea     VID,a5
        bsr     update_camera
        move.l  camx,d0
        asr.l   #8,d0
        move.l  camy,d1
        asr.l   #8,d1
        move.l  d0,VID_TILE+TL_SCROLLX(a5)
        move.l  d1,VID_TILE+TL_SCROLLY(a5)
        move.l  d0,VID_TILE+VID_TILE_SIZE+TL_SCROLLX(a5)
        move.l  d1,VID_TILE+VID_TILE_SIZE+TL_SCROLLY(a5)
        lea     cars,a0                         ; the cars, and under each its shadow
        moveq   #0,d7
.car:   lea     VID_SPRITE(a5),a1
        move.l  d7,d0
        add.l   #SPR_CAR,d0
        lsl.l   #5,d0
        add.l   d0,a1
        lea     VID_SPRITE(a5),a2
        move.l  d7,d0
        add.l   #SPR_SHADOW,d0
        lsl.l   #5,d0
        add.l   d0,a2
        move.l  CR_X(a0),d0
        sub.l   camx,d0
        lsl.l   #8,d0
        sub.l   #(S_CAR_0_W/2)<<16,d0
        move.l  CR_Y(a0),d1
        sub.l   camy,d1
        lsl.l   #8,d1
        sub.l   #(S_CAR_0_H/2)<<16,d1
        move.l  d0,SPR_X(a1)
        move.l  d1,SPR_Y(a1)
        bsr     air_height                      ; D2: how high it is
        move.l  d2,d3                           ; bigger the higher, its shadow further off …
        mulu.w  #1638,d3
        add.l   #$10000,d3
        moveq   #0,d4                           ; … and as big as the operator set (100, 125, 150 %), its
        move.b  opts+OPT_SIZE,d4                ; shadow too
        move.l  d3,d5
        lsr.l   #2,d5
        mulu.w  d4,d5
        add.l   d5,d3
        move.l  d3,SPR_SCALEX(a1)
        move.l  d3,SPR_SCALEY(a1)
        lsl.l   #8,d4
        lsl.l   #6,d4
        add.l   #$10000,d4
        move.l  d4,SPR_SCALEX(a2)
        move.l  d4,SPR_SCALEY(a2)
        move.l  d2,d3
        lsr.l   #1,d3
        addq.l  #2,d3
        swap    d3
        clr.w   d3
        add.l   d3,d0
        move.l  d2,d3
        add.l   d3,d3
        divu.w  #3,d3
        and.l   #$FFFF,d3
        addq.l  #3,d3
        swap    d3
        clr.w   d3
        add.l   d3,d1
        move.l  d0,SPR_X(a2)
        move.l  d1,SPR_Y(a2)
        move.l  d7,d0
        mulu.w  #S_CAR_1-S_CAR_0,d0
        add.l   #sprites+S_CAR_0,d0
        move.l  d0,SPR_IMAGE(a1)
        move.l  #sprites+S_CARSHADE,SPR_IMAGE(a2)
        move.l  #(S_CAR_0_W<<16)|S_CAR_0_H,d0
        move.l  d0,SPR_W(a1)
        move.l  d0,SPR_W(a2)
        move.w  CR_DIR(a0),SPR_ANGLE(a1)
        move.w  CR_DIR(a0),SPR_ANGLE(a2)
        move.w  #PRIO2,d0                       ; up on a raised stretch: over its deck, its shadow too;
        move.w  d0,d1                           ; in the air: over all but the words
        tst.w   CR_LEVEL(a0)
        beq.s   .ground
        move.w  #PRIO3,d0
        move.w  d0,d1
.ground:
        tst.w   CR_AIR(a0)
        beq.s   .prio
        move.w  #PRIO3,d0
.prio:  move.w  d0,SPR_CTRL(a1)
        move.w  d1,SPR_CTRL(a2)
        clr.w   SPR_ALPHA(a1)
        move.w  CR_CRASH(a0),d3                 ; fallen in: going down, smaller, turning, fading,
        beq.s   .nextcar                        ; its shadow gone; back: blinking
        bmi.s   .blink
        cmp.w   #SINK,d3
        bhs.s   .gone
        mulu.w  #1300,d3
        move.l  #$10000,d4
        sub.l   d3,d4
        move.l  d4,SPR_SCALEX(a1)
        move.l  d4,SPR_SCALEY(a1)
        move.w  CR_CRASH(a0),d3
        mulu.w  d3,d3
        mulu.w  #24,d3
        add.w   CR_DIR(a0),d3
        move.w  d3,SPR_ANGLE(a1)
        move.w  CR_CRASH(a0),d3
        mulu.w  #5,d3
        move.w  d3,SPR_ALPHA(a1)
        move.w  #PRIO2,SPR_CTRL(a1)
        clr.w   SPR_CTRL(a2)
        bra.s   .nextcar
.blink: and.w   #4,d3
        beq.s   .nextcar
.gone:  clr.w   SPR_CTRL(a1)
        clr.w   SPR_CTRL(a2)
.nextcar:
        lea     CR_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #NCARS,d7
        blo     .car
        bsr     draw_ghost
        lea     puffs,a0                        ; smoke and dust, fading as they grow
        lea     VID_SPRITE+(SPR_PUFF*VID_SPRITE_SIZE)(a5),a1
        moveq   #MAX_PUFF-1,d7
.puff:  move.w  PT_AGE(a0),d2
        bne.s   .on
        clr.w   SPR_CTRL(a1)
        bra.s   .nextpuff
.on:    moveq   #0,d0
        move.w  d2,d0
        divu.w  #10,d0                          ; bigger as it ages
        and.l   #3,d0
        cmp.w   #2,d0
        bls.s   .size
        moveq   #2,d0
.size:  mulu.w  #S_SMOKE_1-S_SMOKE_0,d0
        add.l   #sprites+S_SMOKE_0,d0
        tst.w   PT_KIND(a0)
        beq.s   .smoke
        add.l   #S_DUST_0-S_SMOKE_0,d0
.smoke: move.l  d0,SPR_IMAGE(a1)
        move.l  #(S_SMOKE_0_W<<16)|S_SMOKE_0_H,SPR_W(a1)
        move.l  PT_X(a0),d0
        sub.l   camx,d0
        lsl.l   #8,d0
        sub.l   #5<<16,d0
        move.l  d0,SPR_X(a1)
        move.l  PT_Y(a0),d0
        sub.l   camy,d0
        lsl.l   #8,d0
        sub.l   #5<<16,d0
        move.l  d0,SPR_Y(a1)
        mulu.w  #8,d2
        move.w  d2,SPR_ALPHA(a1)
        move.w  #PRIO2,SPR_CTRL(a1)
.nextpuff:
        lea     PT_SIZE(a0),a0
        lea     VID_SPRITE_SIZE(a1),a1
        dbf     d7,.puff
        bsr     draw_minimap
        bsr     draw_lights
        cmp.w   #2,views_on
        bne.s   .one
        bsr     build_split
.one:   bsr     engine_sound
        movem.l (sp)+,d0-d7/a0-a2/a5
        rts

; Two players: the line list for the second half. At the bar the layers are scrolled to its camera, and every
; car, shadow and puff of smoke moved to where it sees them (by how far its camera is from the first's), so a
; car is cut at the bar in either half, as on the Amiga a sprite was used again further down
build_split:
        movem.l d0-d5/a0-a2,-(sp)
        lea     split,a0
        lea     views+VW_SIZE,a1
        move.l  VW_CAMX(a1),d3
        asr.l   #8,d3
        move.l  VW_CAMY(a1),d4
        asr.l   #8,d4
        moveq   #0,d0
        move.w  VW_TOP(a1),d0
        sub.l   d0,d4
        move.w  #VID_TILE+TL_SCROLLX,d1
        bsr     .entry
        move.l  d3,(a0)+
        move.w  #VID_TILE+TL_SCROLLY,d1
        bsr     .entry
        move.l  d4,(a0)+
        move.w  #VID_TILE+VID_TILE_SIZE+TL_SCROLLX,d1
        bsr     .entry
        move.l  d3,(a0)+
        move.w  #VID_TILE+VID_TILE_SIZE+TL_SCROLLY,d1
        bsr     .entry
        move.l  d4,(a0)+
        move.l  views+VW_CAMX,d3                ; how far the second camera is from the first, 16.16
        sub.l   VW_CAMX(a1),d3
        lsl.l   #8,d3
        move.l  views+VW_CAMY,d4
        sub.l   VW_CAMY(a1),d4
        lsl.l   #8,d4
        moveq   #0,d0
        move.w  VW_TOP(a1),d0
        swap    d0
        add.l   d0,d4
        lea     VID+VID_SPRITE,a2
        move.w  #VID_SPRITE,d5                  ; the cars, their shadows and the smoke
        moveq   #SPR_CAR+NCARS-1,d2
.sprite:
        tst.w   SPR_CTRL(a2)
        beq.s   .off
        move.w  d5,d1
        add.w   #SPR_X,d1
        bsr.s   .entry
        move.l  SPR_X(a2),d0
        add.l   d3,d0
        move.l  d0,(a0)+
        move.w  d5,d1
        add.w   #SPR_Y,d1
        bsr.s   .entry
        move.l  SPR_Y(a2),d0
        add.l   d4,d0
        move.l  d0,(a0)+
.off:   lea     VID_SPRITE_SIZE(a2),a2
        add.w   #VID_SPRITE_SIZE,d5
        dbf     d2,.sprite
        lea     ghost2,a2                       ; the ghost: the second player's from here
        moveq   #0,d5
.ghost: move.w  ghost_regs(pc,d5.w),d1
        bmi.s   .ghosted
        move.w  d1,d0
        and.w   #$FF,d0
        add.w   #VID_SPRITE+(SPR_GHOST*VID_SPRITE_SIZE),d1
        bsr.s   .entry
        btst    #14,d1                          ; (COP_WORD: the value a word)
        beq.s   .long
        moveq   #0,d4
        move.w  (a2,d0.w),d4
        move.l  d4,(a0)+
        bra.s   .next
.long:  move.l  (a2,d0.w),(a0)+
.next:  addq.w  #2,d5
        bra.s   .ghost
.ghosted:
        move.w  #COP_END,(a0)
        movem.l (sp)+,d0-d5/a0-a2
        rts
; an entry's line and register (D1); its value next
.entry: move.w  #SPLIT,(a0)+
        move.w  d1,(a0)+
        rts
; the ghost's registers written at the bar (its control and alpha as one long)
ghost_regs:
        dc.w    SPR_CTRL,SPR_X,SPR_Y,SPR_SCALEX,SPR_SCALEY,SPR_ANGLE|COP_WORD,-1

; The track small in the bottom right corner, the cars on it (yours in front)
draw_minimap:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  track,a1
        moveq   #0,d5
        move.w  TK_MINIW(a1),d5
        moveq   #0,d6
        move.w  TK_MINIH(a1),d6
        move.l  #SW-4,d1
        sub.l   d5,d1                           ; D1, D2: its corner
        moveq   #0,d2
        move.w  scr_h,d2
        subq.l  #4,d2
        sub.l   d6,d2
        move.l  TK_MINI(a1),a0
        move.l  d5,d3
        swap    d3
        move.w  d6,d3
        move.l  #PRIO3,d4
        move.l  #SPR_MAP,d0
        bsr     put_sprite
        move.l  d1,d5
        move.l  d2,d6
        lea     cars+((NCARS-1)*CR_SIZE),a1
        moveq   #NCARS-1,d7
        moveq   #SPR_DOT,d0
.dot:   move.l  CR_X(a1),d1
        asr.l   #8,d1
        divs.w  #24,d1
        ext.l   d1
        add.l   d5,d1
        move.l  CR_Y(a1),d2
        asr.l   #8,d2
        divs.w  #24,d2
        ext.l   d2
        add.l   d6,d2
        move.l  d7,d3
        mulu.w  #S_DOT_1-S_DOT_0,d3
        lea     sprites+S_DOT_0,a0
        add.l   d3,a0
        move.l  #(S_DOT_0_W<<16)|S_DOT_0_H,d3
        bsr     put_sprite
        addq.l  #1,d0
        lea     -CR_SIZE(a1),a1
        dbf     d7,.dot
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The start's three lights: red one by one, then all green for a second
draw_lights:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7
.light: moveq   #0,d4
        cmp.w   #ST_COUNT,state
        bne.s   .green
        move.w  d7,d0
        mulu.w  #60,d0
        lea     sprites+S_LIGHT_OFF,a0
        cmp.w   count_t,d0
        bhi.s   .show
        lea     sprites+S_LIGHT_RED,a0
        bra.s   .show
.green: cmp.w   #ST_RACE,state
        bne.s   .put
        cmp.l   #60,race_t
        bhs.s   .put
        lea     sprites+S_LIGHT_GREEN,a0
.show:  move.l  #PRIO3,d4
.put:   move.l  d7,d1
        mulu.w  #20,d1
        add.l   #SW/2-28,d1
        moveq   #26,d2
        cmp.w   #2,views_on
        bne.s   .high
        move.l  #SPLIT-7,d2                     ; (two players: on the bar)
.high:  move.l  #(S_LIGHT_OFF_W<<16)|S_LIGHT_OFF_H,d3
        move.l  d7,d0
        add.l   #SPR_LIGHT,d0
        bsr     put_sprite
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .light
        movem.l (sp)+,d0-d7/a0
        rts

; The race's words, in each view: the lap and the player's place on the left, the time and their best lap on
; the right, a message in the middle, and their place when over the line
race_text:
        movem.l d0-d7/a0-a4,-(sp)
        bsr     clear_text
        lea     views,a4
        moveq   #0,d6                           ; the view
.view:  move.l  VW_CAR(a4),a3
        moveq   #0,d5
        move.w  VW_TOP(a4),d5                   ; its first line
        move.w  d6,d7
        lsl.w   #2,d7                           ; its first panel
        move.w  d7,d0                           ; dark panels under the corners' words
        move.l  #(2<<16)|2,d1
        add.l   d5,d1
        move.l  #(50<<16)|25,d2
        bsr     panel
        addq.w  #1,d0
        move.l  #((SW-80)<<16)|2,d1
        move.l  #(78<<16)|25,d2
        tst.l   CR_BEST(a3)
        bne.s   .twolines
        move.l  #((SW-50)<<16)|2,d1
        move.l  #(48<<16)|13,d2
.twolines:
        add.l   d5,d1
        bsr     panel
        lea     line_buf,a1                     ; the lap
        lea     txt_lap(pc),a0
        bsr     copy
        moveq   #0,d0
        move.w  CR_LAP(a3),d0
        bne.s   .lap
        moveq   #1,d0
.lap:   cmp.w   laps,d0
        bls.s   .laps
        move.w  laps,d0
.laps:  moveq   #1,d1
        bsr     digits
        move.b  #'/',(a1)+
        move.w  laps,d0
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(6<<16)|5,d1
        add.l   d5,d1
        moveq   #0,d3
        bsr     text_line
        move.w  CR_PLACE(a3),d0                 ; the place
        lea     line_buf,a1
        bsr     ordinal
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(6<<16)|16,d1
        add.l   d5,d1
        moveq   #1,d3
        bsr     text_line
        move.l  race_t,d0                       ; the time (theirs once over the line)
        tst.w   CR_DONE(a3)
        beq.s   .time
        move.l  CR_TIME(a3),d0
.time:  lea     line_buf,a1
        bsr     time_text
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #((SW-46)<<16)|5,d1
        add.l   d5,d1
        moveq   #0,d3
        bsr     text_line
        move.l  CR_BEST(a3),d0                  ; the best lap
        beq.s   .nobest
        lea     line_buf,a1
        lea     txt_best(pc),a0
        bsr     copy
        bsr     time_text
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #((SW-76)<<16)|16,d1
        add.l   d5,d1
        moveq   #1,d3
        bsr     text_line
.nobest:
        tst.w   VW_MSGT(a4)                     ; a message
        beq.s   .nomsg
        subq.w  #1,VW_MSGT(a4)
        move.w  d7,d0
        addq.w  #2,d0
        move.l  #((SW/2-50)<<16)|40,d1
        add.l   d5,d1
        move.l  #(100<<16)|15,d2
        bsr     panel
        move.l  VW_MSG(a4),a0
        move.l  #(SW/2)<<16|43,d1
        add.l   d5,d1
        moveq   #1,d2
        bsr     text_centred
.nomsg: tst.w   CR_DONE(a3)                     ; over the line: their place, big enough to see
        beq.s   .next
        lea     line_buf,a1
        lea     txt_you(pc),a0
        cmp.w   #2,views_on
        bne.s   .you
        lea     txt_p1(pc),a0
        tst.w   d6
        beq.s   .you
        lea     txt_p2(pc),a0
.you:   bsr     copy
        move.w  CR_DONE(a3),d0
        bsr     ordinal
        clr.b   (a1)
        move.w  d7,d0
        addq.w  #3,d0
        move.l  #((SW/2-50)<<16)|58,d1
        add.l   d5,d1
        move.l  #(100<<16)|15,d2
        bsr     panel
        lea     line_buf,a0
        move.l  #(SW/2)<<16|61,d1
        add.l   d5,d1
        moveq   #0,d2
        bsr     text_centred
.next:  lea     VW_SIZE(a4),a4
        addq.w  #1,d6
        cmp.w   views_on,d6
        blo     .view
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The places at the end: each car, its time and its best lap
results_text:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     clear_text
        lea     line_buf,a1
        lea     txt_results(pc),a0
        bsr     copy
        move.l  track,a0
        move.l  TK_NAME(a0),a0
        bsr     copy
        clr.b   (a1)
        moveq   #0,d0
        move.l  #(14<<16)|22,d1
        move.l  #(292<<16)|100,d2
        bsr     panel
        moveq   #1,d0
        move.l  #((SW/2-100)<<16)|146,d1
        move.l  #(200<<16)|15,d2
        bsr     panel
        lea     line_buf,a0
        move.l  #(SW/2)<<16|28,d1
        moveq   #1,d2
        bsr     text_centred
        moveq   #1,d6                           ; place by place
.place: lea     cars,a2
        moveq   #0,d7
.find:  cmp.w   CR_PLACE(a2),d6
        beq.s   .found
        lea     CR_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #NCARS,d7
        blo.s   .find
        bra     .next
.found: lea     line_buf,a1
        move.w  d6,d0
        bsr     ordinal
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.w  d7,d0
        tst.w   net_run
        beq.s   .here
        bsr     net_car_name
        bsr     copy
        moveq   #5+NET_NAME,d1
        bsr     pad_to
        bra.s   .named
.here:  lsl.w   #2,d0
        lea     car_names(pc),a0
        cmp.w   #2,players
        bne.s   .name
        lea     car_names2(pc),a0
.name:  move.l  (a0,d0.w),a0
        bsr     copy
.named: move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        tst.w   CR_DONE(a2)
        beq.s   .racing
        move.l  CR_TIME(a2),d0
        bsr     time_text
        bra.s   .best
.racing:
        lea     txt_dnf(pc),a0
        bsr     copy
.best:  move.l  CR_BEST(a2),d0
        beq.s   .end
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        lea     txt_best(pc),a0
        bsr     copy
        bsr     time_text
.end:   clr.b   (a1)
        lea     line_buf,a0
        moveq   #0,d1
        move.w  d6,d1
        mulu.w  #16,d1
        add.l   #34,d1
        add.l   #24<<16,d1
        moveq   #0,d3
        tst.w   CR_MINE(a2)
        beq.s   .white
        moveq   #1,d3                           ; the players in yellow
.white: bsr     text_line
.next:  addq.w  #1,d6
        cmp.w   #NCARS,d6
        bls     .place
        moveq   #0,d4                           ; the track's records, one this race broke in yellow
.rec:   lea     line_buf,a1
        bsr     record_text
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(14+73)<<16|110,d1
        tst.w   d4
        beq.s   .half
        move.l  #(14+219)<<16|110,d1
.half:  move.l  d3,d2
        bsr     text_centred
        addq.w  #1,d4
        cmp.w   #2,d4
        blo.s   .rec
        move.l  frame,d0
        and.w   #32,d0
        bne.s   .done
        lea     txt_next(pc),a0
        tst.w   net_run
        beq.s   .press
        lea     txt_toroom,a0
.press:
        move.l  #(SW/2)<<16|150,d1
        moveq   #0,d2
        bsr     text_centred
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; A0 = a message to show in the middle of every view for a second and a half
message:
        move.l  a0,views+VW_MSG
        move.w  #90,views+VW_MSGT
        move.l  a0,views+VW_SIZE+VW_MSG
        move.w  #90,views+VW_SIZE+VW_MSGT
        rts

; A0 = a player's car, A1 = a message for it: in the middle of its view
message_car:
        movem.l d0/a2,-(sp)
        lea     views,a2
        cmp.w   #2,CR_MINE(a0)
        bne.s   .first
        lea     VW_SIZE(a2),a2
.first: move.l  a1,VW_MSG(a2)
        move.w  #90,VW_MSGT(a2)
        movem.l (sp)+,d0/a2
        rts

; ════════════════════════════════════════════════════════════════════════
; Words, in the little font, as sprites
; ════════════════════════════════════════════════════════════════════════

; A0 = text, D1 = x << 16 | y, D3 = 0 white, 1 yellow: from the next free letter sprite
text_line:
        movem.l d2,-(sp)
        move.w  text_next,d2
        ext.l   d2
        bsr     text_at
        move.w  d2,text_next
        movem.l (sp)+,d2
        rts

; A0 = text, D1 = its middle x << 16 | y, D2 = 0 white, 1 yellow
text_centred:
        movem.l d0-d3/a0,-(sp)
        move.l  d2,d3
        move.l  a0,d2
.len:   tst.b   (a0)+
        bne.s   .len
        sub.l   d2,a0
        move.l  a0,d0
        subq.l  #1,d0
        mulu.w  #3,d0                           ; half of 6 pixels a letter
        swap    d0
        clr.w   d0
        sub.l   d0,d1
        move.l  d2,a0
        bsr     text_line
        movem.l (sp)+,d0-d3/a0
        rts

; A0 = text, D1 = x << 16 | y, D2 = the first sprite, D3 = 0 white, 1 yellow → D2 = the next one
text_at:
        movem.l d0-d1/d3-d7/a0-a2,-(sp)
        move.l  d1,d5
        swap    d5
        move.w  d1,d6
        lea     fontmap,a1
        lea     sprites+S_FONT,a2
        tst.w   d3
        beq.s   .char
        add.l   #FONT_CHARS*7*9,a2
.char:  moveq   #0,d0
        move.b  (a0)+,d0
        beq.s   .done
        cmp.w   #SPR_END,d2
        bhs.s   .done
        sub.w   #32,d0
        bmi.s   .space
        move.b  (a1,d0.w),d0
        cmp.b   #255,d0
        beq.s   .space
        and.l   #$FF,d0
        mulu.w  #7*9,d0
        movem.l d0-d2/a0,-(sp)
        lea     (a2,d0.l),a0
        move.l  d2,d0
        move.w  d5,d1
        ext.l   d1
        move.w  d6,d2
        ext.l   d2
        move.l  #(7<<16)|9,d3
        move.l  #PRIO3,d4
        bsr     put_sprite
        movem.l (sp)+,d0-d2/a0
        addq.l  #1,d2
.space: addq.w  #6,d5
        bra.s   .char
.done:  movem.l (sp)+,d0-d1/d3-d7/a0-a2
        rts

; D0 = which panel (0–3), D1 = its corner x << 16 | y, D2 = its width << 16 | height (pixels): a dark
; see-through box behind words, the 8 × 8 panel scaled to it
panel:  movem.l d0-d3/a0,-(sp)
        lea     VID+VID_SPRITE+(SPR_PANEL*VID_SPRITE_SIZE),a0
        and.l   #7,d0                           ; (a word of it is given)
        lsl.l   #5,d0
        add.l   d0,a0
        move.l  #sprites+S_PANEL,SPR_IMAGE(a0)
        move.l  #(S_PANEL_W<<16)|S_PANEL_H,SPR_W(a0)
        moveq   #0,d3
        move.w  d2,d3                           ; D3 = the height …
        swap    d2
        and.l   #$FFFF,d2                       ; … D2 = the width
        move.l  d2,d0
        moveq   #13,d1
        lsl.l   d1,d0                           ; (a width of 8 is 1.0)
        move.l  d0,SPR_SCALEX(a0)
        move.l  d3,d0
        lsl.l   d1,d0
        move.l  d0,SPR_SCALEY(a0)
        movem.l 4(sp),d1                        ; (the corner again)
        move.l  d1,d0
        swap    d0
        ext.l   d0
        lsr.l   #1,d2
        add.l   d2,d0
        subq.l  #4,d0                           ; scaled about its middle
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d1,d0
        ext.l   d0
        lsr.l   #1,d3
        add.l   d3,d0
        subq.l  #4,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
        movem.l (sp)+,d0-d3/a0
        rts

clear_text:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE+(SPR_PANEL*VID_SPRITE_SIZE),a0
        moveq   #7,d0
.panels:
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.panels
        lea     VID+VID_SPRITE+(SPR_TEXT*VID_SPRITE_SIZE),a0
        move.w  #SPR_END-SPR_TEXT-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        move.w  #SPR_TEXT,text_next
        movem.l (sp)+,d0/a0
        rts

; A0 = text: copied to A1, which moves on (without its 0)
copy:   move.l  a0,-(sp)
.char:  move.b  (a0)+,(a1)+
        bne.s   .char
        subq.l  #1,a1
        move.l  (sp)+,a0
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        and.l   #$FFFF,d0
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

; D0.w = a place 1–4: "1ST" … to A1
ordinal:
        movem.l d0-d1/a0,-(sp)
        moveq   #1,d1
        bsr     digits
        subq.w  #1,d0
        and.w   #3,d0
        lsl.w   #1,d0
        lea     suffixes(pc),a0
        move.b  (a0,d0.w),(a1)+
        move.b  1(a0,d0.w),(a1)+
        movem.l (sp)+,d0-d1/a0
        rts

; D0.l = frames: "M:SS.HH" to A1
time_text:
        movem.l d0-d2,-(sp)
        divul.l #60,d1:d0                       ; D0 seconds, D1 frames over
        move.l  d1,d2
        mulu.w  #100,d2
        divu.w  #60,d2                          ; hundredths
        divul.l #60,d1:d0                       ; D0 minutes, D1 seconds
        and.l   #$FFFF,d0
        cmp.l   #9,d0
        bls.s   .min
        moveq   #9,d0
.min:   move.l  d1,-(sp)
        moveq   #1,d1
        bsr     digits
        move.b  #':',(a1)+
        move.l  (sp)+,d0
        moveq   #2,d1
        bsr     digits
        move.b  #'.',(a1)+
        move.w  d2,d0
        moveq   #2,d1
        bsr     digits
        movem.l (sp)+,d0-d2
        rts

; ════════════════════════════════════════════════════════════════════════
; Sprites and tables
; ════════════════════════════════════════════════════════════════════════

; Puts a sprite: D0 = number, D1 = x, D2 = y (screen pixels), A0 = image,
; D3 = width << 16 | height, D4 = SPR_CTRL (0 = off)
put_sprite:
        movem.l d0-d2/a1,-(sp)
        lea     VID+VID_SPRITE,a1
        lsl.l   #5,d0                           ; × VID_SPRITE_SIZE
        add.l   d0,a1
        move.w  d4,SPR_CTRL(a1)
        beq.s   .off
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a1)
        swap    d2
        clr.w   d2
        move.l  d2,SPR_Y(a1)
        move.l  a0,SPR_IMAGE(a1)
        move.l  d3,SPR_W(a1)                    ; and SPR_H
.off:   movem.l (sp)+,d0-d2/a1
        rts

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
        move.w  #SPR_TEXT,text_next
        movem.l (sp)+,d0/a0
        rts

; D0.w = a direction (65536ths of a turn) → D1.l = its cosine, D2.l = its sine, · 16384
sincos: move.l  a0,-(sp)
        moveq   #0,d2
        move.w  d0,d2
        lsr.w   #6,d2
        add.w   d2,d2
        lea     sine,a0
        add.l   d2,a0
        move.w  (a0),d2
        ext.l   d2
        move.w  512(a0),d1
        ext.l   d1
        move.l  (sp)+,a0
        rts

; D0, D1 = a way across and down → D0.w = its direction (65536ths of a turn, clockwise from the right)
atan2:  movem.l d1-d4/a0,-(sp)
        move.l  d0,d3
        move.l  d1,d4
        tst.l   d0
        bpl.s   .ax
        neg.l   d0
.ax:    tst.l   d1
        bpl.s   .ay
        neg.l   d1
.ay:    move.l  d0,d2
        or.l    d1,d2
        beq.s   .zero
        lea     atan,a0
        cmp.l   d1,d0
        blo.s   .steep
        lsl.l   #8,d1                           ; flat: atan(dy / dx)
        divu.w  d0,d1
        and.l   #$FFFF,d1
        add.w   d1,d1
        move.w  (a0,d1.w),d0
        bra.s   .octant
.steep: lsl.l   #8,d0                           ; steep: a quarter turn less atan(dx / dy)
        divu.w  d1,d0
        and.l   #$FFFF,d0
        add.w   d0,d0
        move.w  (a0,d0.w),d2
        move.w  #16384,d0
        sub.w   d2,d0
.octant:
        tst.l   d3
        bpl.s   .right
        neg.w   d0
        add.w   #32768,d0
.right: tst.l   d4
        bpl.s   .done
        neg.w   d0
.done:  movem.l (sp)+,d1-d4/a0
        rts
.zero:  moveq   #0,d0
        bra.s   .done

; → D0.w = a random number
random: move.l  seed,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        swap    d0
        rts

; ════════════════════════════════════════════════════════════════════════
; The controls
; ════════════════════════════════════════════════════════════════════════

next_frame:
        rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     read_input
        bra     update_sfx

; joy = what is held, joy_new = what was pressed this frame, steer_in = the wheel (−256 – 256)
read_input:
        movem.l d0-d3/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1
        move.w  INP_PAD+PAD_LX(a0),d2
        moveq   #0,d3                           ; the wheel: the stick as far as it goes, or the keys full over
        cmp.w   #-6000,d2
        blt.s   .stick
        cmp.w   #6000,d2
        ble.s   .keys
.stick: move.w  d2,d3
        asr.w   #7,d3
.keys:  btst    #12,d1                          ; PAD_LEFT
        bne.s   .left
        cmp.w   #-12000,d2
        bgt.s   .noleft
.left:  bset    #IN_LEFT,d0
        tst.w   d3
        bne.s   .noleft
        move.w  #-256,d3
.noleft:
        btst    #13,d1                          ; PAD_RIGHT
        bne.s   .right
        cmp.w   #12000,d2
        blt.s   .noright
.right: bset    #IN_RIGHT,d0
        tst.w   d3
        bne.s   .noright
        move.w  #256,d3
.noright:
        move.w  d3,steer_in
        btst    #10,d1                          ; PAD_UP, PAD_DOWN: up and down in the title
        beq.s   .noup
        bset    #IN_UP,d0
.noup:  btst    #11,d1
        beq.s   .nodown
        bset    #IN_DOWN,d0
.nodown:
        move.w  INP_PAD+PAD_RT(a0),d2           ; the gas: the right trigger as far as it is pressed …
        move.w  d1,d3
        and.w   #PAD_A|PAD_UP,d3
        bsr     pedal
        move.w  d2,gas_in
        beq.s   .nogas
        bset    #IN_GAS,d0
.nogas: move.w  INP_PAD+PAD_LT(a0),d2           ; … the brake the left
        move.w  d1,d3
        and.w   #PAD_B|PAD_DOWN,d3
        bsr     pedal
        move.w  d2,brake_in
        beq.s   .nobrake
        bset    #IN_BRAKE,d0
.nobrake:
        move.w  d1,d2
        and.w   #PAD_A|PAD_START,d2
        bne.s   .fire
        btst    #4,INP_KEYS+5(a0)               ; Space ($2C)
        bne.s   .fire
        btst    #0,INP_KEYS+5(a0)               ; Return ($28)
        beq.s   .nofire
.fire:  bset    #IN_FIRE,d0
.nofire:
        btst    #1,INP_KEYS+5(a0)               ; Esc ($29)
        bne.s   .esc
        and.w   #PAD_BACK,d1
        beq.s   .noesc
.esc:   bset    #IN_ESC,d0
.noesc: move.b  joy,d1
        move.b  d0,joy
        not.b   d1
        and.b   d0,d1
        move.b  d1,joy_new
        bsr.s   read_second
        movem.l (sp)+,d0-d3/a0
        rts

; The second player: the second controller (its stick, triggers and buttons as the first's), or W, A, S and D
; (W the gas, S the brake, A and D steer)
read_second:
        moveq   #0,d3
        btst    #0,INP_PAD+INP_PAD_SIZE+PAD_CONNECTED+1(a0)
        beq.s   .keys
        move.w  INP_PAD+INP_PAD_SIZE+PAD_LX(a0),d2
        cmp.w   #-6000,d2
        blt.s   .stick
        cmp.w   #6000,d2
        ble.s   .pad
.stick: move.w  d2,d3
        asr.w   #7,d3
.pad:   move.w  INP_PAD+INP_PAD_SIZE+PAD_BUTTONS(a0),d1
        tst.w   d3
        bne.s   .wheel
        btst    #12,d1
        beq.s   .padr
        move.w  #-256,d3
.padr:  btst    #13,d1
        beq.s   .wheel
        move.w  #256,d3
.wheel: move.w  d3,steer2
        move.w  INP_PAD+INP_PAD_SIZE+PAD_RT(a0),d2
        move.w  d1,d3
        and.w   #PAD_A|PAD_UP,d3
        bsr     pedal
        move.w  d2,gas2
        move.w  INP_PAD+INP_PAD_SIZE+PAD_LT(a0),d2
        move.w  d1,d3
        and.w   #PAD_B|PAD_DOWN,d3
        bsr     pedal
        move.w  d2,brake2
        rts
.keys:  btst    #4,INP_KEYS+0(a0)               ; A ($04)
        beq.s   .nokeya
        move.w  #-256,d3
.nokeya:
        btst    #7,INP_KEYS+0(a0)               ; D ($07)
        beq.s   .nokeyd
        move.w  #256,d3
.nokeyd:
        move.w  d3,steer2
        clr.w   gas2
        btst    #2,INP_KEYS+3(a0)               ; W ($1A)
        beq.s   .nokeyw
        move.w  #255,gas2
.nokeyw:
        clr.w   brake2
        btst    #6,INP_KEYS+2(a0)               ; S ($16)
        beq.s   .nokeys
        move.w  #255,brake2
.nokeys:
        rts
; D2 = a trigger (0–32767), D3 ≠ 0: its button or key held → D2 = how far down, 0–255 (a little at the
; top of its travel left out)
pedal:  tst.w   d3
        bne.s   .full
        sub.w   #1500,d2
        bpl.s   .down
        moveq   #0,d2
        rts
.down:  mulu.w  #255,d2
        divu.w  #32767-1500,d2
        and.l   #$FFFF,d2
        rts
.full:  move.w  #255,d2
        rts

; ════════════════════════════════════════════════════════════════════════
; Sound: the engines and the tyres on voices 20–22, the effects on 24–27 (the voices are the chip's own)
; ════════════════════════════════════════════════════════════════════════

init_sound:
        movem.l d0/a0-a1,-(sp)
        lea     voices(pc),a1
        moveq   #3,d0
.voice: move.l  (a1)+,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  (a1)+,AUD_WAVE(a0)
        move.l  (a1)+,AUD_FILTER(a0)
        move.l  (a1)+,AUD_CUTOFF(a0)
        move.l  (a1)+,AUD_RESONANCE(a0)
        move.l  (a1)+,AUD_PULSEWIDTH(a0)
        clr.l   AUD_VOLUME(a0)
        move.l  #5<<16,AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #80<<16,AUD_RELEASE(a0)
        move.l  #40<<16,AUD_PITCH(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        dbf     d0,.voice
        movem.l (sp)+,d0/a0-a1
        rts

; each: the voice, its wave, filter, cut-off, resonance and pulse width
voices: dc.l    AUD+(V_ENGINE*AUD_VOICE),WAVE_PULSE,FILTER_LOW,1100<<16,25<<16,30<<16
        dc.l    AUD+(V_SKID*AUD_VOICE),WAVE_NOISE,FILTER_BAND,2600<<16,30<<16,50<<16
        dc.l    AUD+(V_OTHERS*AUD_VOICE),WAVE_PULSE,FILTER_LOW,800<<16,20<<16,40<<16
        dc.l    AUD+(V_SKID2*AUD_VOICE),WAVE_NOISE,FILTER_BAND,2600<<16,30<<16,50<<16

; The players' engines by their speed (higher with the gas on grass: the wheels spin) and their tyres by how far
; they slide; with one player the nearest other car's engine as loud as it is near
engine_sound:
        movem.l d0-d5/a0-a2,-(sp)
        cmp.w   #ST_COUNT,state                 ; quiet in the title and the results
        blo     .quiet
        cmp.w   #ST_RESULTS,state
        bhs     .quiet
        move.l  views+VW_CAR,a1
        lea     AUD+(V_ENGINE*AUD_VOICE),a0
        lea     AUD+(V_SKID*AUD_VOICE),a2
        bsr     .car
        cmp.w   #2,players
        bne.s   .nearest
        lea     cars+CR_SIZE,a1
        lea     AUD+(V_OTHERS*AUD_VOICE),a0
        lea     AUD+(V_SKID2*AUD_VOICE),a2
        bsr     .car
        movem.l (sp)+,d0-d5/a0-a2
        rts
.nearest:
        clr.l   AUD+(V_SKID2*AUD_VOICE)+AUD_VOLUME
        move.l  #-1,d5
        moveq   #0,d4
        lea     cars,a0
        moveq   #NCARS-1,d3
.other: cmp.l   a0,a1                           ; (yours is not one of the others)
        beq.s   .farther
        move.l  CR_X(a0),d0
        sub.l   CR_X(a1),d0
        bpl.s   .dx
        neg.l   d0
.dx:    move.l  CR_Y(a0),d1
        sub.l   CR_Y(a1),d1
        bpl.s   .dy
        neg.l   d1
.dy:    cmp.l   d1,d0
        bhs.s   .max
        move.l  d1,d0
.max:   cmp.l   d5,d0
        bhs.s   .farther
        move.l  d0,d5
        move.l  CR_FWD(a0),d4
.farther:
        lea     CR_SIZE(a0),a0
        dbf     d3,.other
        lea     AUD+(V_OTHERS*AUD_VOICE),a0
        asr.l   #8,d5                           ; pixels away
        divu.w  #12,d5
        moveq   #18,d0
        sub.w   d5,d0
        bpl.s   .near
        moveq   #0,d0
.near:  swap    d0
        clr.w   d0
        move.l  d0,AUD_VOLUME(a0)
        tst.l   d4
        bpl.s   .opos
        neg.l   d4
.opos:  mulu.l  #1400,d4
        add.l   #31<<16,d4
        move.l  d4,AUD_PITCH(a0)
        movem.l (sp)+,d0-d5/a0-a2
        rts
.quiet: bsr     quiet
        movem.l (sp)+,d0-d5/a0-a2
        rts
; A1 = a player's car, A0 its engine's voice, A2 its tyres'
.car:   move.l  CR_FWD(a1),d0
        bpl.s   .pos
        neg.l   d0
.pos:   cmp.w   #ST_COUNT,state                 ; at the lights: revved with the gas
        bne.s   .note
        moveq   #0,d0
        tst.b   CR_GAS(a1)
        beq.s   .note
        move.l  #TOP_SPEED*2/3,d0
.note:  mulu.l  #1400,d0                        ; 22 semitones from still to the top
        add.l   #33<<16,d0
        tst.b   CR_GAS(a1)
        beq.s   .spin
        tst.w   CR_SURF(a1)
        beq.s   .spin
        add.l   #3<<16,d0
.spin:  move.l  d0,AUD_PITCH(a0)
        move.l  #26<<16,AUD_VOLUME(a0)
        moveq   #0,d0
        tst.w   CR_SURF(a1)
        bne.s   .noskid
        tst.w   ground                          ; (gravel and snow do not squeal, nor the wet)
        bne.s   .noskid
        tst.w   weather
        bne.s   .noskid
        move.l  CR_SIDE(a1),d0
        bpl.s   .side
        neg.l   d0
.side:  sub.l   #80,d0
        bpl.s   .skid
        moveq   #0,d0
.skid:  lsr.l   #2,d0
        cmp.l   #24,d0
        bls.s   .noskid
        moveq   #24,d0
.noskid:
        swap    d0
        clr.w   d0
        move.l  d0,AUD_VOLUME(a2)
        rts

quiet:  clr.l   AUD+(V_RAIN*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_ENGINE*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_SKID*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_OTHERS*AUD_VOICE)+AUD_VOLUME
        clr.l   AUD+(V_SKID2*AUD_VOICE)+AUD_VOLUME
        rts

; D0 = which: 0 a red light, 1 green, 2 a wall, 3 a car, 4 a lap, 5 the finish, 6 a track chosen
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
        move.l  4(a2),AUD_PITCH(a0)
        move.l  12(a2),AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  16(a2),AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_RELEASE(a0)
        clr.l   AUD_PAN(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #15<<16,AUD_REVERB_SEND(a0)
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
        dc.w    24,WAVE_SQUARE
        dc.l    69<<16,0,30<<16,300<<16
        dc.w    14,0                            ; a red light
        dc.w    24,WAVE_SQUARE
        dc.l    81<<16,0,34<<16,700<<16
        dc.w    40,0                            ; green: go
        dc.w    25,WAVE_NOISE
        dc.l    42<<16,-$20000,44<<16,140<<16
        dc.w    8,0                             ; a wall
        dc.w    26,WAVE_NOISE
        dc.l    52<<16,-$10000,34<<16,110<<16
        dc.w    6,0                             ; a car
        dc.w    27,WAVE_PULSE
        dc.l    76<<16,$8000,26<<16,220<<16
        dc.w    14,0                            ; a lap
        dc.w    27,WAVE_PULSESAWTRI
        dc.l    72<<16,$6000,30<<16,1100<<16
        dc.w    60,0                            ; the finish
        dc.w    24,WAVE_TRIANGLE
        dc.l    79<<16,0,22<<16,90<<16
        dc.w    4,0                             ; a track chosen
        dc.w    25,WAVE_NOISE
        dc.l    66<<16,-$6000,48<<16,520<<16
        dc.w    36,0                            ; in the water, down the chasm
        dc.w    26,WAVE_NOISE
        dc.l    70<<16,-$8000,30<<16,200<<16
        dc.w    12,0                            ; through a puddle

; ════════════════════════════════════════════════════════════════════════
; Data
; ════════════════════════════════════════════════════════════════════════

txt_title:  dc.b    "GRAND SLIDE",0
txt_track:  dc.b    "TRACK",0
txt_press:  dc.b    "PRESS SPACE, RETURN OR Z TO RACE",0
txt_keys:   dc.b    "ARROWS STEER - Z GAS - X BRAKE",0
txt_one:    dc.b    "1 PLAYER - UP/DOWN FOR MORE",0
txt_two:    dc.b    "2 PLAYERS - P2: W A S D OR PAD 2",0
txt_online: dc.b    "ONLINE - UP TO 4 - SPACE: GO",0
txt_p1:     dc.b    "P1 ",0
txt_p2:     dc.b    "P2 ",0
txt_go:     dc.b    "GO!",0
txt_lap:    dc.b    "LAP ",0
txt_final:  dc.b    "FINAL LAP!",0
txt_best:   dc.b    "BEST ",0
txt_finished:
            dc.b    "FINISHED!",0
txt_you:    dc.b    "YOU ARE ",0
txt_results:
            dc.b    "RESULTS - ",0
txt_dnf:    dc.b    "-:--.--",0
txt_records:
            dc.b    "RECORDS  LAP ",0
txt_race:   dc.b    "  RACE ",0
txt_new:    dc.b    "NEW ",0
txt_rlap:   dc.b    "LAP RECORD ",0
txt_rrace:  dc.b    "RACE RECORD ",0
txt_laprec: dc.b    "LAP RECORD!",0
txt_racerec:
            dc.b    "TRACK RECORD!",0
rec_name:   dc.b    "grandslide.rec",0
txt_gname:  dc.b    "ghost",0
txt_garage: dc.b    "GARAGE",0
txt_points: dc.b    " POINTS",0
txt_raceon: dc.b    "RACE ON",0
txt_max:    dc.b    "MAX",0
txt_tyres:  dc.b    "TYRES    ",0
txt_engine: dc.b    "ENGINE   ",0
txt_gears:  dc.b    "GEARBOX  ",0
txt_wtyres: dc.b    "TYRES: MORE GRIP",0
txt_wengine:
            dc.b    "ENGINE: QUICKER OFF THE MARK",0
txt_wgears: dc.b    "GEARBOX: A HIGHER TOP SPEED",0
txt_wrace:  dc.b    "ON TO THE NEXT TRACK",0
txt_keys1:  dc.b    "UP/DOWN CHOOSE - SPACE OR RIGHT BUYS",0
txt_keys2:  dc.b    "P1 UP/DOWN SPACE - P2 W/S D",0
txt_standings:
            dc.b    "STANDINGS",0
txt_service:
            dc.b    "OPERATOR SETTINGS",0
txt_svc_keys:
            dc.b    "UP/DOWN - LEFT/RIGHT - SPACE",0
txt_done:   dc.b    "DONE",0
cfg_name:   dc.b    "grandslide.cfg",0
sl_laps:    dc.b    "LAPS",0
sl_speed:   dc.b    "YOUR TOP SPEED",0
sl_rivals:  dc.b    "RIVALS TOP SPEED",0
sl_skill:   dc.b    "RIVALS SKILL",0
sl_catch:   dc.b    "CATCH-UP",0
sl_grip:    dc.b    "GRIP",0
sl_air:     dc.b    "JUMP LENGTH",0
sl_bump:    dc.b    "CARS BUMP",0
sl_weather: dc.b    "WEATHER",0
sl_oil:     dc.b    "OIL SPINS CARS",0
sl_music:   dc.b    "TITLE MUSIC",0
sl_size:    dc.b    "CAR SIZE",0
sl_sound:   dc.b    "SOUND TEST",0
sl_records: dc.b    "CLEAR THE RECORDS",0
sl_season:  dc.b    "NEW SEASON",0
sl_factory: dc.b    "FACTORY SETTINGS",0
sl_exit:    dc.b    "EXIT",0
sv_easy:    dc.b    "EASY",0
sv_normal:  dc.b    "NORMAL",0
sv_hard:    dc.b    "HARD",0
sv_maniac:  dc.b    "MANIAC",0
sv_off:     dc.b    "OFF",0
sv_low:     dc.b    "LOW",0
sv_high:    dc.b    "HIGH",0
sv_no:      dc.b    "NO",0
sv_yes:     dc.b    "YES",0
sv_random:  dc.b    "RANDOM",0
sv_dry:     dc.b    "DRY",0
sv_wet:     dc.b    "WET",0
sv_on:      dc.b    "ON",0
            even
sn_skill:   dc.l    sv_easy,sv_normal,sv_hard,sv_maniac
sn_catch:   dc.l    sv_off,sv_low,sv_normal,sv_high
sn_yesno:   dc.l    sv_no,sv_yes
sn_weather: dc.l    sv_random,sv_dry,sv_wet
sn_onoff:   dc.l    sv_off,sv_on

; the menu's lines: its words, its setting (OPT_…), how its value shows, how many values, a number's first
; and step, names' table or a deed's routine (0: EXIT)
MI_LABEL        equ     0
MI_OPT          equ     4
MI_KIND         equ     5
MI_COUNT        equ     6
MI_BASE         equ     8
MI_STEP         equ     10
MI_NAMES        equ     12
MK_PERCENT      equ     0
MK_NUMBER       equ     1
MK_NAMES        equ     2
MK_ACTION       equ     3
SVC_ITEMS       equ     17
svc_items:
        dc.l    sl_laps
        dc.b    OPT_LAPS,MK_NUMBER
        dc.w    9,1,1
        dc.l    0
        dc.l    sl_speed
        dc.b    OPT_SPEED,MK_PERCENT
        dc.w    9,70,10
        dc.l    0
        dc.l    sl_rivals
        dc.b    OPT_RIVALS,MK_PERCENT
        dc.w    9,70,10
        dc.l    0
        dc.l    sl_skill
        dc.b    OPT_SKILL,MK_NAMES
        dc.w    4,0,0
        dc.l    sn_skill
        dc.l    sl_catch
        dc.b    OPT_CATCHUP,MK_NAMES
        dc.w    4,0,0
        dc.l    sn_catch
        dc.l    sl_grip
        dc.b    OPT_GRIP,MK_PERCENT
        dc.w    10,60,10
        dc.l    0
        dc.l    sl_air
        dc.b    OPT_AIR,MK_PERCENT
        dc.w    7,50,25
        dc.l    0
        dc.l    sl_bump
        dc.b    OPT_BUMP,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_yesno
        dc.l    sl_weather
        dc.b    OPT_WEATHER,MK_NAMES
        dc.w    3,0,0
        dc.l    sn_weather
        dc.l    sl_oil
        dc.b    OPT_OIL,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_yesno
        dc.l    sl_music
        dc.b    OPT_MUSIC,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_onoff
        dc.l    sl_size
        dc.b    OPT_SIZE,MK_PERCENT
        dc.w    3,100,25
        dc.l    0
        dc.l    sl_sound
        dc.b    OPT_SOUND,MK_NUMBER
        dc.w    9,0,1
        dc.l    0
        dc.l    sl_records
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    svc_records
        dc.l    sl_season
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    svc_season
        dc.l    sl_factory
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    svc_factory
        dc.l    sl_exit
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    0
txt_dry:    dc.b    "R WEATHER: DRY",0
txt_rain:   dc.b    "R WEATHER: RAIN",0
txt_clear:  dc.b    "R WEATHER: CLEAR",0
txt_snow:   dc.b    "R WEATHER: SNOW",0
            even
txt_weathers:
            dc.l    txt_dry,txt_rain,txt_clear,txt_snow
txt_racen:  dc.b    "RACE ",0
txt_of:     dc.b    " OF ",0
txt_options:
            dc.b    "G GHOST: ON - N NEW SEASON - DEL RECORDS",0
txt_options0:
            dc.b    "G GHOST: OFF - N NEW SEASON - DEL RECORDS",0
txt_delagain:
            dc.b    "PRESS DEL AGAIN TO CLEAR THE RECORDS",0
txt_over:   dc.b    "THE SEASON IS OVER",0
txt_champ:  dc.b    "CHAMPION: ",0
txt_newseason:
            dc.b    "PRESS SPACE FOR A NEW SEASON",0
sav_name:   dc.b    "grandslide.sav",0
            even
txt_kits:   dc.l    txt_tyres,txt_engine,txt_gears
txt_whats:  dc.l    txt_wtyres,txt_wengine,txt_wgears,txt_wrace
txt_gext:   dc.b    ".gsg",0
txt_next:   dc.b    "PRESS SPACE FOR THE NEXT TRACK",0
txt_t1:     dc.b    "DOCKSIDE",0
txt_t2:     dc.b    "PINE RIDGE",0
txt_t3:     dc.b    "RED MESA",0
txt_t4:     dc.b    "CROSSWAYS",0
txt_t5:     dc.b    "CANYON RUN",0
txt_t6:     dc.b    "HAYFIELDS",0
txt_t7:     dc.b    "FROSTBITE",0
txt_t8:     dc.b    "RIVERSIDE",0
name_you:   dc.b    "YOU   ",0
name_p1:    dc.b    "P1    ",0
name_p2:    dc.b    "P2    ",0
name_blue:  dc.b    "BLUE  ",0
name_yell:  dc.b    "YELLOW",0
name_green: dc.b    "GREEN ",0
suffixes:   dc.b    "STNDRDTH"
            even
car_names:  dc.l    name_you,name_blue,name_yell,name_green
car_names2: dc.l    name_p1,name_p2,name_yell,name_green

        data
        even
tracks: dc.l    t1_map,t1_tiles,t1_omap,t1_over,t1_coll,t1_way,t1_grid,t1_mini,txt_t1
        dc.w    T1_W,T1_H,T1_WAYS,T1_MINI_W,T1_MINI_H,0
        dc.l    t1_collup
        dc.w    T1_UP0,T1_UP1,0,T1_GROUND,T1_LEAP0,T1_LEAP1,T1_LEAP2,T1_LEAP3
        dc.l    t2_map,t2_tiles,t2_omap,t2_over,t2_coll,t2_way,t2_grid,t2_mini,txt_t2
        dc.w    T2_W,T2_H,T2_WAYS,T2_MINI_W,T2_MINI_H,0
        dc.l    t2_collup
        dc.w    T2_UP0,T2_UP1,0,T2_GROUND,T2_LEAP0,T2_LEAP1,T2_LEAP2,T2_LEAP3
        dc.l    t3_map,t3_tiles,t3_omap,t3_over,t3_coll,t3_way,t3_grid,t3_mini,txt_t3
        dc.w    T3_W,T3_H,T3_WAYS,T3_MINI_W,T3_MINI_H,0
        dc.l    t3_collup
        dc.w    T3_UP0,T3_UP1,1,T3_GROUND,T3_LEAP0,T3_LEAP1,T3_LEAP2,T3_LEAP3
        dc.l    t4_map,t4_tiles,t4_omap,t4_over,t4_coll,t4_way,t4_grid,t4_mini,txt_t4
        dc.w    T4_W,T4_H,T4_WAYS,T4_MINI_W,T4_MINI_H,0
        dc.l    t4_collup
        dc.w    T4_UP0,T4_UP1,0,T4_GROUND,T4_LEAP0,T4_LEAP1,T4_LEAP2,T4_LEAP3
        dc.l    t5_map,t5_tiles,t5_omap,t5_over,t5_coll,t5_way,t5_grid,t5_mini,txt_t5
        dc.w    T5_W,T5_H,T5_WAYS,T5_MINI_W,T5_MINI_H,0
        dc.l    t5_collup
        dc.w    T5_UP0,T5_UP1,1,T5_GROUND,T5_LEAP0,T5_LEAP1,T5_LEAP2,T5_LEAP3
        dc.l    t6_map,t6_tiles,t6_omap,t6_over,t6_coll,t6_way,t6_grid,t6_mini,txt_t6
        dc.w    T6_W,T6_H,T6_WAYS,T6_MINI_W,T6_MINI_H,0
        dc.l    t6_collup
        dc.w    T6_UP0,T6_UP1,0,T6_GROUND,T6_LEAP0,T6_LEAP1,T6_LEAP2,T6_LEAP3
        dc.l    t7_map,t7_tiles,t7_omap,t7_over,t7_coll,t7_way,t7_grid,t7_mini,txt_t7
        dc.w    T7_W,T7_H,T7_WAYS,T7_MINI_W,T7_MINI_H,0
        dc.l    t7_collup
        dc.w    T7_UP0,T7_UP1,0,T7_GROUND,T7_LEAP0,T7_LEAP1,T7_LEAP2,T7_LEAP3
        dc.l    t8_map,t8_tiles,t8_omap,t8_over,t8_coll,t8_way,t8_grid,t8_mini,txt_t8
        dc.w    T8_W,T8_H,T8_WAYS,T8_MINI_W,T8_MINI_H,0
        dc.l    t8_collup
        dc.w    T8_UP0,T8_UP1,0,T8_GROUND,T8_LEAP0,T8_LEAP1,T8_LEAP2,T8_LEAP3

palette:    incbin  "palette.bin"
sine:       incbin  "sine.bin"
atan:       incbin  "atan.bin"
fontmap:    incbin  "fontmap.bin"
        even
t1_map:     incbin  "track1_map.bin"
t1_omap:    incbin  "track1_omap.bin"
t1_coll:    incbin  "track1_coll.bin"
t1_collup:  incbin  "track1_collup.bin"
        even
t1_way:     incbin  "track1_way.bin"
t1_grid:    incbin  "track1_grid.bin"
t1_mini:    incbin  "track1_mini.bin"
t2_map:     incbin  "track2_map.bin"
t2_omap:    incbin  "track2_omap.bin"
t2_coll:    incbin  "track2_coll.bin"
t2_collup:  incbin  "track2_collup.bin"
        even
t2_way:     incbin  "track2_way.bin"
t2_grid:    incbin  "track2_grid.bin"
t2_mini:    incbin  "track2_mini.bin"
t3_map:     incbin  "track3_map.bin"
t3_omap:    incbin  "track3_omap.bin"
t3_coll:    incbin  "track3_coll.bin"
t3_collup:  incbin  "track3_collup.bin"
        even
t3_way:     incbin  "track3_way.bin"
t3_grid:    incbin  "track3_grid.bin"
t3_mini:    incbin  "track3_mini.bin"
t4_map:     incbin  "track4_map.bin"
t4_omap:    incbin  "track4_omap.bin"
t4_coll:    incbin  "track4_coll.bin"
t4_collup:  incbin  "track4_collup.bin"
        even
t4_way:     incbin  "track4_way.bin"
t4_grid:    incbin  "track4_grid.bin"
t4_mini:    incbin  "track4_mini.bin"
t5_map:     incbin  "track5_map.bin"
t5_omap:    incbin  "track5_omap.bin"
t5_coll:    incbin  "track5_coll.bin"
t5_collup:  incbin  "track5_collup.bin"
        even
t5_way:     incbin  "track5_way.bin"
t5_grid:    incbin  "track5_grid.bin"
t5_mini:    incbin  "track5_mini.bin"
t6_map:     incbin  "track6_map.bin"
t6_omap:    incbin  "track6_omap.bin"
t6_coll:    incbin  "track6_coll.bin"
t6_collup:  incbin  "track6_collup.bin"
        even
t6_way:     incbin  "track6_way.bin"
t6_grid:    incbin  "track6_grid.bin"
t6_mini:    incbin  "track6_mini.bin"
t7_map:     incbin  "track7_map.bin"
t7_omap:    incbin  "track7_omap.bin"
t7_coll:    incbin  "track7_coll.bin"
t7_collup:  incbin  "track7_collup.bin"
        even
t7_way:     incbin  "track7_way.bin"
t7_grid:    incbin  "track7_grid.bin"
t7_mini:    incbin  "track7_mini.bin"
t8_map:     incbin  "track8_map.bin"
t8_omap:    incbin  "track8_omap.bin"
t8_coll:    incbin  "track8_coll.bin"
t8_collup:  incbin  "track8_collup.bin"
        even
t8_way:     incbin  "track8_way.bin"
t8_grid:    incbin  "track8_grid.bin"
t8_mini:    incbin  "track8_mini.bin"
sprites:    incbin  "sprites.bin"
        even
song:       incbin  "grandslide.n68s"              ; the title's tune: make_song.py
        even
t1_tiles:   incbin  "track1_tiles.bin"
t1_over:    incbin  "track1_over.bin"
t2_tiles:   incbin  "track2_tiles.bin"
t2_over:    incbin  "track2_over.bin"
t3_tiles:   incbin  "track3_tiles.bin"
t3_over:    incbin  "track3_over.bin"
t4_tiles:   incbin  "track4_tiles.bin"
t4_over:    incbin  "track4_over.bin"
t5_tiles:   incbin  "track5_tiles.bin"
t5_over:    incbin  "track5_over.bin"
t6_tiles:   incbin  "track6_tiles.bin"
t6_over:    incbin  "track6_over.bin"
t7_tiles:   incbin  "track7_tiles.bin"
t7_over:    incbin  "track7_over.bin"
t8_tiles:   incbin  "track8_tiles.bin"
t8_over:    incbin  "track8_over.bin"

        bss
        even
frame:      ds.l    1
seed:       ds.l    1
race_t:     ds.l    1                           ; frames since the green light
camx:       ds.l    1                           ; 1/256 pixels
camy:       ds.l    1
cam_maxx:   ds.l    1
cam_maxy:   ds.l    1
track:      ds.l    1                           ; its entry in tracks
ways:       ds.l    1
coll:       ds.l    1
msg_ptr:    ds.l    1
prog:       ds.l    NCARS
state:      ds.w    1
track_no:   ds.w    1
ways_n:     ds.w    1
coll_w:     ds.w    1
coll_h:     ds.w    1
title_t:    ds.w    1
count_t:    ds.w    1
finish_t:   ds.w    1
msg_t:      ds.w    1
places_done:
            ds.w    1
steer_in:   ds.w    1
text_next:  ds.w    1
joy:        ds.b    1
joy_new:    ds.b    1
            even
sfx_state:  ds.b    4*12
line_buf:   ds.b    64
cars:       ds.b    NCARS*CR_SIZE
puffs:      ds.b    MAX_PUFF*PT_SIZE
gas_in:     ds.w    1                           ; the gas and the brake, 0–255
brake_in:   ds.w    1
players:    ds.w    1                           ; 1 or 2
views_on:   ds.w    1                           ; the views shown: 1 or 2
scr_h:      ds.w    1                           ; the screen's lines
steer2:     ds.w    1                           ; the second player's wheel, gas and brake
gas2:       ds.w    1
brake2:     ds.w    1
views:      ds.b    2*VW_SIZE
collup:     ds.l    1                           ; the raised stretch's map …
coll_cur:   ds.l    1                           ; … and the one the car moving now meets
up0:        ds.w    1                           ; its points of the way (−1: none)
up1:        ds.w    1
music_on:   ds.w    1
rec_new:    ds.w    1                           ; .b: bit 0 the lap record broken this race, bit 1 the race's
records:    ds.l    1                           ; grandslide.rec: REC_MAGIC, then a lap and a race for each track
rec_times:  ds.l    REC_TRACKS*2                ;   (frames, 0 = none yet)
split:      ds.b    8*(4+(2*(SPR_CAR+NCARS))+6+1)  ; the line list for two
leaps:      ds.w    LEAPS                       ; the big jumps' points of the way (−1: none)
ground:     ds.w    1                           ; the track's road: 0 tarmac, 1 gravel, 2 snow
season:                                         ; grandslide.sav, SAVE_SIZE bytes:
            ds.l    1                           ;   SAVE_MAGIC
sv_race:    ds.w    1                           ;   the races run this season
sv_ghost:   ds.w    1                           ;   1: the ghost shown
kits:       ds.b    NCARS*4                     ;   each car's upgrades' levels (UP_…), from race to race
points:     ds.w    NCARS                       ;   each car's points to spend
totals:     ds.w    NCARS                       ;   each car's points won this season: its standing
won:        ds.w    NCARS                       ; what the race just run won each car
order:      ds.b    NCARS                       ; the cars by their season's points
keys_prev:  ds.b    1                           ; the title's keys held last frame
            even
del_armed:  ds.w    1                           ; frames left to press Del again
weather:    ds.w    1                           ; 0 dry, 1 wet (raining; on snow snowing)
opts_file:  ds.l    1                           ; grandslide.cfg: OPTS_MAGIC …
opts:       ds.b    OPTS                        ; … and the operator's settings (OPT_…)
laps:       ds.w    1                           ; the race's laps
code_keys:  ds.b    8                           ; the title's last arrows (the operator's code)
svc_sel:    ds.w    1                           ; the menu's line chosen, …
svc_top:    ds.w    1                           ; … its first shown, …
svc_flash:  ds.w    1                           ; … and frames left of a deed's DONE
lap_msgs:   ds.b    2*8                         ; each player's LAP n, while it is shown
drops:      ds.w    DROPS*2                     ; each drop's place on the screen, pixels
last_camx:  ds.l    1                           ; where the camera was last frame (1/256 pixels)
last_camy:  ds.l    1
colour_tmp: ds.l    1
tuned:      ds.w    3                           ; the car moving now: its gas, drag and grip as upgraded
garage_sel: ds.w    2                           ; each player's row in the garage
p2_prev:    ds.b    1                           ; the second player's held last frame (IN_ bits)
            even
ghost_track:
            ds.w    1                           ; the track whose ghost is in memory (−1: none)
ghost_pos:  ds.w    2                           ; each player's sample of it now (−1: not shown)
ghost2:     ds.b    VID_SPRITE_SIZE             ; the second player's ghost's sprite registers (at the bar)
ghost_new:  ds.w    1                           ; 1: made this race, to be saved
lap_n:      ds.w    2                           ; each player's samples of its lap so far
ghost_name: ds.b    16
            even
ghost:      ds.b    GH_HEAD+(GHOST_MAX*GS_SIZE) ; the record lap
lap_rec:    ds.b    2*GHOST_MAX*GS_SIZE         ; the players' laps as they go

        include "online.i"                      ; two to four, each on a machine of their own
