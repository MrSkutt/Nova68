; Dark Corners: a horror game seen from above, in 68040 assembler. A shell to build a game of your own on.
;
; Thirty years after the sky burned, in a bunker under a mountain where something was dug up that should have been
; left there. You wake in a cell and do not know who you are. Seen from straight above, the walls rise towards you
; as the room turns round you (the nearer the screen's edge, the more of their sides you see). All is dark but what
; your torch lights: a beam the way you face and a little round you; and the tanks and the consoles, which shine of
; themselves. The walls throw shadows, so what is behind a corner stays black, and so does whatever waits there.
;
; The creatures move only in the dark: in your light they stop where they are, but you can light only one way at a
; time. On level 3 is another, the listener: it is blind, so the light is nothing to it, but it goes to what it
; hears, a step, a door or a shot. Creep, and it does not know you are there; or throw a bottle, and it goes where
; that smashes. All their steps are heard from the side they are on, nearer and louder. Hide in a locker or under a
; bunk, and they do not find you: they look about there a while and go, unless one was so near that it saw you hide.
; A shot breaks a tank in its way: it goes dark, the creatures near come to drink and mind nothing else, but what
; slept in it wakes in a while.
;
; The director's card is on level 1, and the hatch it opens on level 3 is the way out. Ten logs lie about, their
; lights blinking, and tell what happened, and who you are; the last is in the ship they dug up, which lies in the
; mine there, its heart beating. That one is a splinter of the ship, and the listener hears it in your hand: it
; comes after you wherever you are, up the stairs too and through shut doors, when it has knocked; shot down it gets
; up again. Give it back to the heart, or take it out with you: the end is another. A fuse lies on level 1, for the
; box of whichever floor you choose: its lamps come on, and in their light the creatures stand still, but the power
; is failing, and each time it does for a second or two they move. The torch's battery runs down (the beam shorter
; and shorter, flickering at the end): batteries lie about.
;
; The bunker has three floors, a map each below (map_level1, map_level2, map_level3): change them and build. # is a
; concrete wall, = a steel one, . deck plates, , tiles, ~ linoleum, : rock, * blood on the deck; P is where you
; start, K the card, X the way out, B a battery, A a box of bullets, O a bottle, 1 – 9 and 0 the logs (their words:
; log1 …), M a creature, L the listener, D a door (you open it by walking into it, or E or A facing it, which shuts
; it again; the creatures cannot), W a locker, S and s a bunk's head and foot (side by side), T a tank, t a broken
; one, C a console, F the fuse, E a fuse box, R a radio, H the ship's hull, i its floor, Q its heart, < stairs up and > stairs
; down (each < with a > at the same place on the floor above). A floor's size is MAP_COLS × MAP_ROWS; the grid
; (MAP_W × MAP_H) has walls round it. The floor you leave is kept as it is, its doors, its things, its dead and
; their blood.
;
; How it is drawn, each frame, into the bitmap (two of them, one shown while the other is drawn):
;
;   the floor      drawn once at the start into floor_buf, the whole floor; the blitter copies the part
;                  in sight to the screen while the CPU works out the light
;   the light      256 rays from you through the grid (cast_rays) say how far you see each way; a grid of
;                  4 × 4 pixel cells over the screen (light_grid) gets each a level, 0 bright to 3 dark, from
;                  its distance and its direction against the torch's (cone, made by make_cone)
;   the walls      their sides facing you (draw_walls), from the farthest to the nearest, then their tops: a
;                  wall's top is its foot 1/4 farther from the screen's middle (ROOF_SHIFT), which is where
;                  you are and where you look down from
;   the darkness   the palette is 64 colours four times, each time darker, so a pixel 64 on is the same
;                  thing darker: darken adds 64 × the cell's level to each pixel, four pixels at a time
;   the rest       you, the creatures and the things are sprites over the bitmap (priority 1), turned by the
;                  video chip, as see-through as the light where they are (none behind a wall); the words
;                  and bars over it all are drawn with the ROM's drawing calls
;
; The arrows or W, A, S and D move (with Shift creeping, without a sound), or a controller's left stick, any way and
; as fast as it is pushed (a little: as quietly); the torch points the way you go, or at the mouse when it moves, or
; the way a controller's right stick is pushed (and stays so when it is let go). Space (or the left mouse button, or
; the right trigger) shoots the way the torch points: two shots kill a creature, its flash lights the room a moment;
; bullets are few, boxes of them (A) lie about. F (or the right mouse button, or the right shoulder button) turns
; the torch off and on, E (or A) opens a door or shuts it, hides you in a locker or a bunk beside you and lets you
; out. Q (or X, the left trigger, the middle mouse button) throws a bottle the way the torch points. R (or the left
; shoulder button) turns the radio off and on, once you have found it: it hisses, and now and then a voice from
; outside comes through, which the listener hears as well as you. A creature that has lost your way, at a shut door with you
; near behind it, stays there and scratches at it. Tab (or Y)
; reads the logs you have found again. M (or B) takes up the map of what you have seen of the floor, and all goes on
; while you look: your torch is on the paper then, and not on what is there. Space starts, Esc goes back to the
; title.
;
; ← → ← → ↑ ↑ ↓ on the title opens the operator's menu, as an arcade machine's: the creatures' speed, the shots that
; kill one, the bullets, your lives, the battery, the torch's reach, the darkness, whether the creatures stand still
; in the light, how near they sense you, the listener's ears, the heartbeat, the hum, invincible, a sound test; kept
; in darkcorners.cfg beside the game. The fastest way out is kept in darkcorners.hi, and shown on the title.
;
; Build:  python3 tools/assets/examples/asm/darkcorners/make_assets.py   (the graphics and tables, already made)
;         rmac -p -m68040 -i../../../../sdk -o darkcorners.n68 darkcorners.s

        include "nova68.i"
        include "assets.i"

SW              equ     320
SH              equ     180
CX              equ     160             ; the screen's middle: where you are, and where the eye is
CY              equ     90
CELL            equ     16
MAP_W           equ     64              ; the grid: the bunker in it, walls round it
MAP_H           equ     48
MAP_SH          equ     6               ; (MAP_W is 1 << MAP_SH)
PADX            equ     12              ; where the bunker starts in the grid
PADY            equ     11
MAP_COLS        equ     40              ; the bunker as drawn below: its columns and rows
MAP_ROWS        equ     26
FLOOR_W         equ     (MAP_W*CELL)
FLOOR_H         equ     (MAP_H*CELL)
WALL            equ     $80             ; a cell: bit 7 a wall (its kind in bits 0–3), else the floor's tile
ROOF_SHIFT      equ     2               ; the walls' height: their tops 1/4 farther out than their feet (3: lower
                                        ; walls, 1: much higher)
RAYS            equ     256
RAY_MAX         equ     230             ; how far the light can reach, pixels
BAND            equ     4               ; the light's cells, pixels each way

SPEED           equ     300             ; yours, 1/256 pixels a frame
CREEP           equ     150             ; … with Shift held
QUIET           equ     170             ; … and so slow you are not heard (the left stick pushed a little)
CR_SPEED        equ     230             ; a creature's, hunting you
CR_WANDER       equ     90              ; … wandering
LS_SPEED        equ     265             ; the listener's, going to a sound
LS_CHASE        equ     275             ; … after the splinter in your hand
KNOCK_T         equ     110             ; frames it knocks at a shut door before it opens it
DOWN_T          equ     210             ; frames it lies when shot down, with the splinter to follow
HEARD_T         equ     150             ; frames it waits there, once it has come
STEP_NOISE      equ     6               ; how far (cells, the way round the walls) it hears a step of yours …
OPEN_NOISE      equ     5               ; … a door opened …
SHUT_NOISE      equ     6               ; … a door shut …
HIDE_NOISE      equ     2               ; … you hiding, or coming out …
BOTTLE_NOISE    equ     24              ; … a bottle smashed …
TANK_NOISE      equ     30              ; … a tank shot to pieces …
SHOT_NOISE      equ     30              ; … and a shot
HURT_T          equ     120             ; frames you cannot be hurt again after a creature's touch
DRAIN           equ     8               ; frames the torch takes to use a thousandth of its battery
LOW             equ     150             ; a battery this low flickers
AMMO_MAX        equ     24              ; the most bullets you carry
SHOT_T          equ     16              ; frames between shots
START_T         equ     30              ; … and to the first
MOUSE_MOVED     equ     4               ; pixels the mouse is moved before it aims
SHOT_REACH      equ     8               ; how far off the line of a shot a creature is hit, pixels

BOTTLES_START   equ     2               ; the bottles you start with …
BOTTLES_MAX     equ     5               ; … and the most you carry
THROW_REACH     equ     150             ; how far you throw one, pixels (the mouse: to its cross, if nearer)
THROW_SH        equ     2               ; its speed: 1 << THROW_SH pixels a frame
DRINK           equ     24              ; how far (cells) the creatures come from to drink from a broken tank …
DRINK_T         equ     480             ; … and how many frames they do
WAKE_T          equ     150             ; frames what slept in it takes to wake
SEEK_T          equ     240             ; frames the creatures look for you where you hid
POWER_NOISE     equ     30              ; how far the listener hears the power come on
SAW_CELLS       equ     4               ; a creature this near saw where you hid
SCRATCH_CELLS   equ     4               ; one at a shut door scratches at it when you are this near behind it
RECORD_MAGIC    equ     $44435231       ; "DCR1": darkcorners.hi, the fastest way out

FT_SOLID        equ     FT_TANK         ; a cell from here on: no one walks there (furniture, then the walls)
LOCKER          equ     WALL+3

TITLE_COL       equ     8               ; where the title is seen from (on the floor with P in it)
TITLE_ROW       equ     17

; the lamps: what shines of itself in the dark, the tanks and the consoles
LAMPS_MAX       equ     24
LAMP_SIZE       equ     6               ; x.w, y.w (its middle, pixels), its reach's place in lamp_reach.w

; things
TH_X            equ     0               ; W  pixels
TH_Y            equ     2               ; W
TH_KIND         equ     4               ; W  0 none, 1 a battery, 2 the card, 3 bullets, 5 a bottle, 6 the fuse,
                                        ;    7 a radio, 16 – a log
TH_SIZE         equ     6
MAX_THINGS      equ     16
KIND_BATTERY    equ     1
KIND_KEY        equ     2
KIND_AMMO       equ     3
KIND_BOTTLE     equ     5
KIND_FUSE       equ     6
KIND_RADIO      equ     7
KIND_LOG        equ     16              ; … and on: log 1, 2 …
LOGS            equ     10              ; (the last: the splinter, in the ship)

; floors: level 3, the deepest, level 2 and level 1
FLOORS          equ     3
STAIRS_T        equ     36              ; frames the stairs take: the dark closing, then opening

; creatures
CR_X            equ     0               ; L  1/256 pixels
CR_Y            equ     4               ; L
CR_DIR          equ     8               ; W  the way it faces, 65536ths of a turn
CR_ON           equ     10              ; W
CR_T            equ     12              ; W  frames left of its wandering way, or of backing off after a touch
CR_BACK         equ     14              ; W  1: backing off
CR_LEVEL        equ     16              ; W  the light where it is, 0–3
CR_SEEN         equ     18              ; W  1: it has been seen near (its scream heard)
CR_STEP         equ     20              ; W  its frame of walking
CR_HP           equ     22              ; W  shots it takes yet
CR_KIND         equ     24              ; W  0 a creature that the light holds, 1 the listener
CR_HEARD        equ     26              ; W  the listener: frames left of going to what it heard
CR_SAW          equ     28              ; W  1: it saw you hide
CR_ASLEEP       equ     30              ; W  frames until it wakes (come out of a broken tank)
CR_SIZE         equ     32
MAX_CREATURES   equ     8

; a floor you are not on, kept as you left it (floors_kept)
FK_GRID         equ     0
FK_CREATURES    equ     (FK_GRID+(MAP_W*MAP_H))
FK_THINGS       equ     (FK_CREATURES+(MAX_CREATURES*CR_SIZE))
FK_EXIT         equ     (FK_THINGS+(MAX_THINGS*TH_SIZE))
FK_SIZE         equ     (FK_EXIT+4)

; the map in your hand: a paper of four sprites side by side, each cell of the floor three pixels
PAPER_W         equ     64              ; one of the four
PAPER_H         equ     46
PAPER_SIZE      equ     (PAPER_W*PAPER_H)
PAPER_X         equ     186             ; where it is on the screen when it is up
PAPER_Y         equ     60
PAPER_UP        equ     8               ; frames it takes to raise it
PAPER_COL       equ     4               ; the first cell's place on it (20 cells to the middle, 12 rows)
PAPER_ROW       equ     10

; sprites
SPR_AIM         equ     0               ; the mouse's cross
SPR_YOU         equ     1
SPR_CREATURES   equ     2
SPR_THINGS      equ     (SPR_CREATURES+MAX_CREATURES)
SPR_BOTTLE      equ     (SPR_THINGS+MAX_THINGS) ; the bottle in the air
SPR_EYES        equ     (SPR_BOTTLE+1)  ; yours, where you hide
SPR_PAPER       equ     (SPR_EYES+1)    ; the map in your hand, four …
SPR_HERE        equ     (SPR_PAPER+4)   ; … and you on it
NSPR            equ     (SPR_HERE+1)
PRIO1           equ     SPR_ON|(1<<SPR_PRIO)
PRIO3           equ     SPR_ON|(3<<SPR_PRIO)

; states
ST_TITLE        equ     0
ST_PLAY         equ     1
ST_DEAD         equ     2
ST_OUT          equ     3

; the controls (joy, joy_new)
IN_LEFT         equ     0
IN_RIGHT        equ     1
IN_UP           equ     2
IN_DOWN         equ     3
IN_FIRE         equ     4
IN_ESC          equ     5
IN_TORCH        equ     6
IN_SHOOT        equ     7

; the operator's settings (the secret menu: ← → ← → ↑ ↑ ↓ on the title), a byte each, kept in darkcorners.cfg
OPT_SPEED       equ     0               ; the creatures' speed: 50 + 25 · n %
OPT_SHOTS       equ     1               ; shots a creature takes: n + 1
OPT_AMMO        equ     2               ; bullets you start with: 6 · n
OPT_BOX         equ     3               ; bullets in a box: 3 + 3 · n
OPT_HEALTH      equ     4               ; your lives: n + 1
OPT_DRAIN       equ     5               ; the battery: never runs down, slowly, as it comes, fast
OPT_BEAM        equ     6               ; the torch's reach: 60 + 20 · n %
OPT_DARK        equ     7               ; the darkness: dim, dark, black
OPT_FREEZE      equ     8               ; 1: the creatures stand still in the beam (0: they do not)
OPT_HUNT        equ     9               ; how near they know you are there: 6 + 4 · n cells
OPT_HEART       equ     10              ; 1: your heart heard
OPT_HUM         equ     11              ; 1: the bunker's hum
OPT_GOD         equ     12              ; 1: nothing hurts you
OPT_SOUND       equ     13              ; the sound test's sound
OPT_EARS        equ     14              ; the listener's ears: as they come, sharp, dull, deaf
OPTS            equ     16
OPTS_MAGIC      equ     $44434F31       ; "DCO1"
SERVICE_LINES   equ     8               ; the menu's lines shown at once

; the sounds' voices
V_DRONE         equ     0               ; a low hum under it all …
V_DRONE2        equ     1               ; … and a second, breathing
V_SHIP          equ     2               ; … and the ship's heart, near it
V_STEPS         equ     16              ; the creatures' steps, a voice each, 16–23
SFX_FIRST       equ     24              ; the sound effects' voices, 24–31
V_RADIO         equ     3               ; the radio: a voice from outside …
V_STATIC        equ     4               ; … and its hiss

; the radio
RADIO_FIRST     equ     300             ; frames after it is found that the first voice comes
RADIO_GAP       equ     1800            ; frames between two voices …
RADIO_GAP_R     equ     1200            ; … and up to so many more, by chance
RADIO_NOISE     equ     9               ; how far (cells) the listener hears a voice from it
RADIO_ROOM      equ     512*1024        ; its buffer: a voice of up to 11 s (HOST_SAY)
RL_SIZE         equ     20              ; a line of radio_lines: its words.l, then the voice: pitch, speed, throat,
                                        ; melody (16.16, as HOST_SAY's speech block has them)

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        move.l  #screen1,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        clr.l   VID_BACKDROP(a5)
        bsr     load_options
        bsr     load_record
        bsr     set_palette
        move.l  #screen2,back                   ; drawn into while screen1 is shown
        bsr     clear_sprites
        bsr     init_sound
        move.w  #INP_HIDEPOINTER,INP+INP_CTRL   ; (the mouse aims: a cross of ours over the picture; and the keys are
                                                ; keys here, they do not play a controller)
        move.l  #$2601,seed
        bsr     make_sides

; ════════════════════════════════════════════════════════════════════════
; The title: the bunker as you will find it, your torch sweeping round
; ════════════════════════════════════════════════════════════════════════

title:  move.w  #ST_TITLE,state
        bsr     new_game
        move.l  #(((PADX+TITLE_COL)*CELL)+(CELL/2))<<8,px       ; (you stand in the tank hall)
        move.l  #(((PADY+TITLE_ROW)*CELL)+(CELL/2))<<8,py
.loop:  bsr     show
        move.b  joy_new,d0                      ; the operator's code (← → ← → ↑ ↑ ↓): the secret menu
        bsr     code_step
        bne     service
        add.w   #170,pdir                       ; the torch sweeps round by itself
        bsr     creatures
        bsr     render
        bsr     title_text
        btst    #IN_FIRE,joy_new
        beq.s   .loop
        moveq   #2,d0
        bsr     sfx

; ════════════════════════════════════════════════════════════════════════
; The game
; ════════════════════════════════════════════════════════════════════════

play:   move.w  #ST_PLAY,state
        bsr     new_game
        lea     txt_wake(pc),a0
        move.l  a0,msg
        move.w  #300,msg_t
.loop:  bsr     show
        btst    #IN_ESC,joy_new
        bne     title
        addq.l  #1,play_t
        bsr     stairs                          ; between two floors all else waits
        bne.s   .between
        bsr     you
        bsr     torch
        bsr     shoot
        bsr     throw
        bsr     power
        bsr     map_hand
        bsr     creatures
        bsr     things
        bsr     radio
        bsr     heartbeat
.between:
        bsr     render
        bsr     draw_tracer
        bsr     hud
        bsr     read_logs                       ; (one just found, or asked for: all waits while it is read)
        tst.w   health
        beq.s   .dead
        tst.w   got_out
        beq.s   .loop
        move.w  #ST_OUT,state                   ; out: the end
        bsr     keep_record
        bra.s   ended
.dead:  move.w  #ST_DEAD,state
ended:  clr.w   hurt_t
        bsr     radio_quiet
        clr.l   words_for                       ; (the end's words made for this one)
.loop:  bsr     show
        bsr     creatures
        bsr     render
        bsr     end_text
        btst    #IN_FIRE,joy_new
        beq.s   .loop
        bra     title

; The bunker as it was: its things and creatures where the map has them, you at P, a full battery
new_game:
        clr.w   floor_no                        ; each floor made from its map and drawn (the blood of the last
.floor: bsr     floor_place                     ; game gone, its doors shut), and kept
        bsr     parse_map
        bsr     draw_floor
        moveq   #0,d1
        bsr     move_floor
        addq.w  #1,floor_no
        cmp.w   #FLOORS,floor_no
        blo.s   .floor
        move.w  home,floor_no                   ; the one with P in it: where you start
        moveq   #1,d1
        bsr     move_floor
        clr.w   stairs_t
        clr.w   on_stairs
        clr.w   dim
        clr.w   deep_told
        clr.w   ship_told
        clr.w   splinter
        clr.w   put_told
        clr.w   fuse
        clr.w   lights
        clr.w   scratch_told
        clr.w   has_radio                       ; (no radio yet)
        clr.w   radio_next
        bsr     radio_quiet
        clr.w   map_open                        ; (nothing seen yet)
        clr.w   map_rise
        move.w  #-1,map_floor
        lea     seen,a0
        move.w  #((MAP_W*MAP_H*FLOORS)/4)-1,d0
.unseen:
        clr.l   (a0)+
        dbf     d0,.unseen
        lea     lgrid,a0                        ; (and no light yet: that there is the title's)
        move.w  #((GRID_W+1)*(GRID_H+1))-1,d0
.unlit: move.b  #3,(a0)+
        dbf     d0,.unlit
        move.w  #3,ambient
        clr.w   follow_t
        clr.w   knock_t
        clr.w   calls
        clr.b   flood_doors
        move.w  #$7FFF,chase_d
        move.w  #-1,chase_cell
        clr.w   hidden
        clr.w   hide_told
        clr.w   logs_found
        clr.w   log_now
        clr.w   log_last
        clr.w   bottle_t
        move.w  #BOTTLES_START,bottles
        bsr     ambience
        moveq   #0,d0                           ; the bullets, your lives, how near the creatures know you
        move.b  opts+OPT_AMMO,d0
        mulu.w  #6,d0
        move.w  d0,ammo
        moveq   #0,d0
        move.b  opts+OPT_HEALTH,d0
        addq.w  #1,d0
        move.w  d0,lives
        moveq   #0,d0
        move.b  opts+OPT_HUNT,d0
        lsl.w   #2,d0
        addq.w  #6,d0
        move.w  d0,hunt_cells
        move.w  #START_T,shot_t                 ; (the Space that started it is no shot)
        clr.w   muzzle_t
        clr.w   tracer_t
        move.w  #1000,battery
        move.w  lives,health
        move.w  #1,torch_on
        move.w  #DRAIN,drain_t
        clr.w   has_key
        clr.w   got_out
        clr.w   hurt_t
        clr.w   msg_t
        bsr     mouse_left
        clr.w   flicker
        clr.w   locked_said
        clr.l   play_t
        move.w  #-1,cone_b                      ; (the torch's table made anew)
        move.w  #-1,flow_cell
        bsr     build_flow
        rts

; ════════════════════════════════════════════════════════════════════════
; The bunker
; ════════════════════════════════════════════════════════════════════════

; This floor's map (floor_no) made into the grid, a wall all round it, with its things, its creatures and where
; you start
parse_map:
        movem.l d0-d7/a0-a4,-(sp)
        lea     grid,a0
        move.w  #(MAP_W*MAP_H)-1,d0
.fill:  move.b  #WALL,(a0)+
        dbf     d0,.fill
        lea     creature_list,a0
        move.w  #((MAX_CREATURES*CR_SIZE)/2)-1,d0
.nocr:  clr.w   (a0)+
        dbf     d0,.nocr
        lea     thing_list,a0
        move.w  #((MAX_THINGS*TH_SIZE)/2)-1,d0
.noth:  clr.w   (a0)+
        dbf     d0,.noth
        lea     creature_list,a3                ; A3: the next creature, A4: the next thing
        lea     thing_list,a4
        move.w  #-1,exit_cell                   ; (no way out, on most floors)
        lea     maps,a1
        move.w  floor_no,d0
        move.l  (a1,d0.w*4),a1
        moveq   #0,d7                           ; D7: the row
.row:   moveq   #0,d6                           ; D6: the column
.col:   moveq   #0,d0
        move.b  (a1)+,d0
        beq     .rowend
        move.w  d7,d1                           ; D1: its cell in the grid
        add.w   #PADY,d1
        lsl.w   #MAP_SH,d1
        add.w   d6,d1
        add.w   #PADX,d1
        lea     grid,a2
        add.w   d1,a2
        move.w  d6,d4                           ; D4, D5: the middle of the cell, pixels
        add.w   #PADX,d4
        lsl.w   #4,d4
        addq.w  #CELL/2,d4
        move.w  d7,d5
        add.w   #PADY,d5
        lsl.w   #4,d5
        addq.w  #CELL/2,d5
        lea     map_kinds(pc),a0                ; what the letter is
.kind:  move.b  (a0),d2
        beq.s   .unknown
        cmp.b   d0,d2
        beq.s   .found
        addq.l  #4,a0
        bra.s   .kind
.unknown:
        lea     map_kinds(pc),a0                ; (anything else: the wooden floor)
.found: move.b  1(a0),d2                        ; the cell
        cmp.b   #FT_WOOD,d2                     ; boards: one way or the other, as the place says
        bne.s   .stone
        move.w  d6,d3
        mulu.w  #7,d3
        add.w   d7,d3
        add.w   d7,d3
        add.w   d7,d3
        and.w   #3,d3
        bne.s   .put
        moveq   #FT_WOOD2,d2
        bra.s   .put
.stone: cmp.b   #FT_STONE,d2                    ; flagstones: now and then a cracked one
        bne.s   .put
        move.w  d6,d3
        add.w   d7,d3
        add.w   d7,d3
        and.w   #3,d3
        bne.s   .put
        moveq   #FT_STONE2,d2
.put:   move.b  d2,(a2)
        moveq   #0,d2
        move.b  2(a0),d2                        ; and what is there
        beq     .next
        cmp.b   #3,d2                           ; (on the same floor as the cell to its left has, if it has one)
        beq.s   .laid
        move.b  -1(a2),d3
        bmi.s   .laid
        cmp.b   #FT_SHIP,d3
        beq.s   .same
        cmp.b   #FT_BLOOD,d3
        bhs.s   .laid
.same:
        move.b  d3,(a2)
.laid:  cmp.b   #1,d2
        bne.s   .notyou
        move.w  d4,d3                           ; you
        ext.l   d3
        lsl.l   #8,d3
        move.l  d3,px
        move.w  d5,d3
        ext.l   d3
        lsl.l   #8,d3
        move.l  d3,py
        move.w  #-16384,pdir                    ; (facing up)
        move.w  floor_no,home
        bra     .next
.notyou:
        cmp.b   #7,d2                           ; 7 the listener
        beq.s   .creature
        cmp.b   #2,d2
        bne.s   .notcr
.creature:
        cmp.l   #creature_list+(MAX_CREATURES*CR_SIZE),a3
        bhs     .next
        moveq   #0,d3                           ; a creature
        move.w  d4,d3
        lsl.l   #8,d3
        move.l  d3,CR_X(a3)
        moveq   #0,d3
        move.w  d5,d3
        lsl.l   #8,d3
        move.l  d3,CR_Y(a3)
        move.w  #1,CR_ON(a3)
        move.w  #3,CR_LEVEL(a3)
        moveq   #0,d3                           ; (as many shots as the operator says)
        move.b  opts+OPT_SHOTS,d3
        addq.w  #1,d3
        cmp.b   #7,d2                           ; (the listener twice as many)
        bne.s   .shots
        move.w  #1,CR_KIND(a3)
        add.w   d3,d3
.shots: move.w  d3,CR_HP(a3)
        lea     CR_SIZE(a3),a3
        bra.s   .next
.notcr: cmp.b   #3,d2
        bne.s   .notout
        move.w  d1,exit_cell                    ; the way out
        bra.s   .next
.notout:
        cmp.l   #thing_list+(MAX_THINGS*TH_SIZE),a4
        bhs.s   .next
        move.w  d4,TH_X(a4)                     ; a thing: 4 a battery, 5 the card, 6 bullets, 8 a bottle, 19 – a log
        move.w  d5,TH_Y(a4)
        subq.w  #3,d2
        move.w  d2,TH_KIND(a4)
        addq.l  #TH_SIZE,a4
.next:  addq.w  #1,d6
        bra     .col
.rowend:
        addq.w  #1,d7
        cmp.w   #MAP_ROWS,d7
        blo     .row
        movem.l (sp)+,d0-d7/a0-a4
        rts

; each letter of the map: the cell (a floor's tile, or WALL + a wall's kind) and what is there (1 you, 2 a creature,
; 3 the way out, 4 a battery, 5 the card, 6 a box of bullets, 7 the listener, 8 a bottle, 9 the fuse, 10 a radio,
; 19 – 28 the logs)
map_kinds:
        dc.b    '.',FT_WOOD,0,0
        dc.b    ',',FT_STONE,0,0
        dc.b    '~',FT_RUG,0,0
        dc.b    ':',FT_DIRT,0,0
        dc.b    '*',FT_BLOOD,0,0
        dc.b    '#',WALL,0,0
        dc.b    '=',WALL+1,0,0
        dc.b    ' ',WALL,0,0
        dc.b    'P',FT_WOOD,1,0
        dc.b    'M',FT_WOOD,2,0
        dc.b    'X',FT_HATCH,3,0
        dc.b    'D',WALL+2,0,0
        dc.b    '<',FT_UP,0,0
        dc.b    '>',FT_DOWN,0,0
        dc.b    'L',FT_DIRT,7,0
        dc.b    'O',FT_WOOD,8,0
        dc.b    'W',LOCKER,0,0
        dc.b    'F',FT_WOOD,9,0
        dc.b    'E',FT_BOX,0,0
        dc.b    'T',FT_TANK,0,0
        dc.b    't',FT_TANK2,0,0
        dc.b    'C',FT_CONSOLE,0,0
        dc.b    '1',FT_WOOD,19,0                ; the logs
        dc.b    '2',FT_WOOD,20,0
        dc.b    '3',FT_WOOD,21,0
        dc.b    '4',FT_WOOD,22,0
        dc.b    '5',FT_WOOD,23,0
        dc.b    '6',FT_WOOD,24,0
        dc.b    '7',FT_WOOD,25,0
        dc.b    '8',FT_WOOD,26,0
        dc.b    '9',FT_WOOD,27,0
        dc.b    '0',FT_SHIP,28,0
        dc.b    'H',WALL+4,0,0
        dc.b    'i',FT_SHIP,0,0
        dc.b    'Q',FT_CORE,0,0
        dc.b    'S',FT_BED,0,0
        dc.b    's',FT_BED2,0,0
        dc.b    'A',FT_WOOD,6,0
        dc.b    'R',FT_WOOD,10,0
        dc.b    'B',FT_WOOD,4,0
        dc.b    'K',FT_RUG,5,0
        dc.b    0,0,0,0

; ── Floors ───────────────────────────────────────────────────────────────

; → A2 = where this floor (floor_no) is kept; floor_now = its picture (floor_buf has one for each)
floor_place:
        movem.l d0,-(sp)
        move.w  floor_no,d0
        mulu.w  #FK_SIZE,d0
        lea     floors_kept,a2
        add.l   d0,a2
        moveq   #0,d0
        move.w  floor_no,d0
        mulu.l  #(FLOOR_W*FLOOR_H),d0
        add.l   #floor_buf,d0
        move.l  d0,floor_now
        movem.l (sp)+,d0
        rts

; D1 = 0: this floor's grid, creatures, things and way out kept; 1: brought back as they were
move_floor:
        movem.l d0/a0-a2,-(sp)
        bsr.s   floor_place
        lea     grid,a0
        lea     FK_GRID(a2),a1
        move.w  #((MAP_W*MAP_H)/4)-1,d0
        bsr.s   .move
        lea     creature_list,a0
        lea     FK_CREATURES(a2),a1
        move.w  #((MAX_CREATURES*CR_SIZE)/4)-1,d0
        bsr.s   .move
        lea     thing_list,a0
        lea     FK_THINGS(a2),a1
        move.w  #((MAX_THINGS*TH_SIZE)/4)-1,d0
        bsr.s   .move
        tst.w   d1
        bne.s   .back
        move.w  exit_cell,FK_EXIT(a2)
        bra.s   .done
.back:  move.w  FK_EXIT(a2),exit_cell
        lea     creature_list,a0                ; the creatures: unseen until they have looked for you, and what
        moveq   #MAX_CREATURES-1,d0             ; the listener heard forgotten
.cr:    move.w  #3,CR_LEVEL(a0)
        clr.w   CR_HEARD(a0)
        lea     CR_SIZE(a0),a0
        dbf     d0,.cr
        move.w  #-1,flow_cell
        bsr     find_lamps
.done:  movem.l (sp)+,d0/a0-a2
        rts
.move:  tst.w   d1
        beq.s   .long
        exg     a0,a1
.long:  move.l  (a0)+,(a1)+
        dbf     d0,.long
        rts

; This floor's lamps (lamp_list, lamp_n): its tanks, its consoles and the ship's heart (core_cell too)
find_lamps:
        movem.l d0-d3/a0-a1,-(sp)
        lea     grid,a0
        lea     lamp_list,a1
        moveq   #0,d3                           ; D3: how many
        moveq   #0,d0                           ; D0: the cell
        clr.w   core_cell
.cell:  move.b  (a0)+,d2
        moveq   #0,d1
        cmp.b   #FT_TANK,d2
        beq.s   .lamp
        moveq   #lamp_console-lamp_reach,d1
        cmp.b   #FT_CONSOLE,d2
        beq.s   .lamp
        cmp.b   #FT_BOX,d2                      ; (a fuse box's little lamp)
        beq.s   .lamp
        cmp.b   #FT_BOX2,d2
        beq.s   .lamp
        moveq   #lamp_core-lamp_reach,d1
        cmp.b   #FT_CORE,d2
        bne.s   .next
        move.w  d0,core_cell
.lamp:  cmp.w   #LAMPS_MAX,d3
        bhs.s   .done
        move.w  d0,d2
        and.w   #MAP_W-1,d2
        lsl.w   #4,d2
        addq.w  #CELL/2,d2
        move.w  d2,(a1)+
        move.w  d0,d2
        lsr.w   #MAP_SH,d2
        lsl.w   #4,d2
        addq.w  #CELL/2,d2
        move.w  d2,(a1)+
        move.w  d1,(a1)+
        addq.w  #1,d3
.next:  addq.w  #1,d0
        cmp.w   #MAP_W*MAP_H,d0
        blo.s   .cell
.done:  move.w  d3,lamp_n
        movem.l (sp)+,d0-d3/a0-a1
        rts

; The stairs: as you step onto them the dark closes, you are at the same place a floor up (<) or down (>), and it
; opens again; they take you back once you have stepped off them. → Z clear while they do (all else waits)
stairs: movem.l d0-d1/a0,-(sp)
        tst.w   stairs_t
        bne.s   .going
        bsr     your_cell
        lea     grid,a0
        move.b  (a0,d1.w),d0
        moveq   #1,d1
        cmp.b   #FT_UP,d0
        beq.s   .on
        moveq   #-1,d1
        cmp.b   #FT_DOWN,d0
        beq.s   .on
        clr.w   on_stairs
        bra.s   .still
.on:    tst.w   on_stairs                       ; (just come by them)
        bne.s   .still
        move.w  #1,on_stairs
        move.w  d1,stairs_way
        move.w  #STAIRS_T,stairs_t
.going: subq.w  #1,stairs_t
        move.w  stairs_t,d0
        and.w   #7,d0                           ; steps on them
        bne.s   .nostep
        moveq   #0,d0
        bsr     sfx
.nostep:
        move.w  stairs_t,d0
        cmp.w   #STAIRS_T/2,d0
        bne.s   .dim
        bsr.s   change_floor
.dim:   sub.w   #STAIRS_T/2,d0                  ; all dark in the middle
        bpl.s   .half
        neg.w   d0
.half:  neg.w   d0
        add.w   #STAIRS_T/2,d0
        lsr.w   #2,d0
        cmp.w   #3,d0
        bls.s   .set
        moveq   #3,d0
.set:   move.w  d0,dim
        movem.l (sp)+,d0-d1/a0
        andi.b  #$FB,ccr
        rts
.still: clr.w   dim
        movem.l (sp)+,d0-d1/a0
        ori.b   #4,ccr
        rts

; This floor kept, the next one (stairs_way: 1 up, −1 down) brought back, you in the middle of the stairs there
change_floor:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     leave_it
        moveq   #0,d1
        bsr     move_floor
        move.w  stairs_way,d0
        add.w   d0,floor_no
        moveq   #1,d1
        bsr     move_floor
        move.l  px,d0
        and.l   #$FFFFF000,d0
        add.l   #$800,d0
        move.l  d0,px
        move.l  py,d0
        and.l   #$FFFFF000,d0
        add.l   #$800,d0
        move.l  d0,py
        clr.w   tracer_t
        clr.w   bottle_t
        move.w  #-1,chase_cell
        bsr     power                           ; (this floor's lamps, or none)
        clr.w   knock_t
        lea     floor_names,a0                  ; where you are
        move.w  floor_no,d0
        move.l  (a0,d0.w*4),a1
        bne.s   .named
        tst.w   deep_told                       ; the first time on level 3: what is there
        bne.s   .named
        move.w  #1,deep_told
        lea     txt_listens,a1
.named: move.l  a1,msg
        move.w  #200,msg_t
        movem.l (sp)+,d0-d1/a0-a1
        rts

; You leave this floor by the stairs with the splinter: the listener comes after you by them, in the time it has to go to
; them (follow_t); if it is on its way already, by these
leave_it:
        movem.l d0-d1/d7/a2-a3,-(sp)
        tst.w   splinter
        beq.s   .done
        bsr     your_cell
        tst.w   follow_t
        beq.s   .here
        move.w  d1,follow_cell
        cmp.w   #90,follow_t
        bhs.s   .done
        move.w  #90,follow_t
        bra.s   .done
.here:  lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d7
.each:  tst.w   CR_ON(a2)
        beq.s   .next
        tst.w   CR_KIND(a2)
        bne.s   .it
.next:  lea     CR_SIZE(a2),a2
        dbf     d7,.each
        bra.s   .done
.it:    move.w  d1,follow_cell
        bsr     its_cell
        bsr     its_ears
        move.w  (a3,d1.w*2),d0                  ; how far behind you it is, cells
        cmp.w   #50,d0
        bls.s   .far
        moveq   #50,d0
.far:   lsl.w   #4,d0
        add.w   #60,d0
        add.w   CR_ASLEEP(a2),d0
        move.w  d0,follow_t
        clr.w   CR_ON(a2)
        clr.w   CR_KIND(a2)
.done:  movem.l (sp)+,d0-d1/d7/a2-a3
        rts

; … and here it is: its feet on the stairs, then itself (once you have gone from them)
come_after:
        movem.l d0-d3/a0/a2,-(sp)
        tst.w   follow_t
        beq     .done
        cmp.w   #ST_PLAY,state
        bne     .done
        subq.w  #1,follow_t
        beq.s   .now
        move.w  follow_t,d0
        cmp.w   #96,d0
        bhi     .done
        and.w   #31,d0
        bne     .done
        moveq   #20,d0
        bsr     sfx
        bra     .done
.now:   move.w  follow_cell,d3                  ; D0, D1: the stairs' middle
        moveq   #0,d0
        move.w  d3,d0
        and.w   #MAP_W-1,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        lsl.l   #8,d0
        moveq   #0,d1
        move.w  d3,d1
        lsr.w   #MAP_SH,d1
        lsl.w   #4,d1
        addq.w  #CELL/2,d1
        lsl.l   #8,d1
        move.l  d0,d2                           ; are you there yet?
        sub.l   px,d2
        bpl.s   .ax
        neg.l   d2
.ax:    cmp.l   #28<<8,d2
        bhi.s   .clear
        move.l  d1,d2
        sub.l   py,d2
        bpl.s   .ay
        neg.l   d2
.ay:    cmp.l   #28<<8,d2
        bhi.s   .clear
        move.w  #20,follow_t
        bra.s   .done
.clear: lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d2
.slot:  tst.w   CR_ON(a2)
        beq.s   .free
        lea     CR_SIZE(a2),a2
        dbf     d2,.slot
        move.w  #60,follow_t                    ; (no place for it yet)
        bra.s   .done
.free:  move.l  a2,a0
        moveq   #(CR_SIZE/2)-1,d2
.none:  clr.w   (a0)+
        dbf     d2,.none
        move.l  d0,CR_X(a2)
        move.l  d1,CR_Y(a2)
        move.w  #1,CR_ON(a2)
        move.w  #1,CR_KIND(a2)
        move.w  #3,CR_LEVEL(a2)
        bsr     its_shots
        move.w  #-1,chase_cell
        moveq   #14,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d3/a0/a2
        rts

; A2 = a creature: as many shots as it takes (the operator's; the listener twice that)
its_shots:
        movem.l d0,-(sp)
        moveq   #0,d0
        move.b  opts+OPT_SHOTS,d0
        addq.w  #1,d0
        tst.w   CR_KIND(a2)
        beq.s   .set
        add.w   d0,d0
.set:   move.w  d0,CR_HP(a2)
        movem.l (sp)+,d0
        rts

; ── The splinter ────────────────────────────────────────────────────────

; Taken: it hums in your hand, and the listener hears it wherever you are, and comes; if it was dead it gets up
take_splinter:
        movem.l d0-d1/a0/a2,-(sp)
        move.w  #1,splinter
        move.w  #-1,chase_cell
        clr.w   knock_t
        lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d1
.each:  tst.w   CR_KIND(a2)
        beq.s   .next
        clr.w   CR_HEARD(a2)
        clr.w   CR_BACK(a2)
        tst.w   CR_ON(a2)
        bne.s   .next
        move.w  #1,CR_ON(a2)
        bsr     its_shots
        move.w  #WAKE_T,CR_ASLEEP(a2)
.next:  lea     CR_SIZE(a2),a2
        dbf     d1,.each
        lea     txt_hums(pc),a0
        move.l  a0,msg
        move.w  #240,msg_t
        moveq   #14,d0
        bsr     sfx
        movem.l (sp)+,d0-d1/a0/a2
        rts

; Given back to the ship's heart: the listener forgets you
put_back:
        movem.l d0-d1/a0/a2,-(sp)
        clr.w   splinter
        move.w  #$7FFF,chase_d
        clr.w   knock_t
        tst.w   follow_t                        ; (on its way here: here)
        beq.s   .here
        move.w  #1,follow_t
.here:  lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d1
.each:  tst.w   CR_KIND(a2)
        beq.s   .next
        clr.w   CR_SAW(a2)
        clr.w   CR_HEARD(a2)
.next:  lea     CR_SIZE(a2),a2
        dbf     d1,.each
        lea     txt_given(pc),a0
        move.l  a0,msg
        move.w  #240,msg_t
        moveq   #7,d0
        bsr     sfx
        movem.l (sp)+,d0-d1/a0/a2
        rts

; A0 = the listener's map: the way to you from everywhere, through shut doors too, made anew when you are in another cell
chase_map:
        movem.l d1/d6,-(sp)
        bsr     your_cell
        cmp.w   chase_cell,d1
        beq.s   .done
        move.w  d1,chase_cell
        move.w  #400,d6
        move.b  #1,flood_doors
        bsr     flood
        clr.b   flood_doors
.done:  movem.l (sp)+,d1/d6
        rts

; A2 = the listener, D2, D3 = the middle of the cell it goes to next → Z clear if that is a shut door and it stands at it:
; it knocks, three times, and opens it
knock:  movem.l d0-d4/a0,-(sp)
        move.l  d2,d0
        move.l  d3,d1
        bsr     cell_of                         ; D2: the cell
        lea     grid,a0
        cmp.b   #WALL+2,(a0,d2.w)
        bne     .open
        sub.l   CR_X(a2),d0
        bpl.s   .ax
        neg.l   d0
.ax:    sub.l   CR_Y(a2),d1
        bpl.s   .ay
        neg.l   d1
.ay:    cmp.l   d1,d0
        bhs.s   .longer
        move.l  d1,d0
.longer:
        cmp.l   #14<<8,d0
        bhi.s   .on
        move.w  knock_t,d1
        addq.w  #1,knock_t
        tst.w   d1
        bne.s   .again
        lea     txt_letin(pc),a0
        move.l  a0,msg
        move.w  #KNOCK_T,msg_t
        bra.s   .thud
.again: cmp.w   #KNOCK_T/3,d1
        beq.s   .thud
        cmp.w   #(KNOCK_T/3)*2,d1
        beq.s   .thud
        cmp.w   #KNOCK_T,d1
        blo.s   .stand
        clr.w   knock_t
        move.w  d2,d0
        bsr     open_door
        bra.s   .stand
.thud:  moveq   #20,d0                          ; heard from the side it is on
        bsr     sfx
        move.l  CR_X(a2),d0
        sub.l   px,d0
        asr.l   #8,d0
        bsr     pan_of
        move.l  d0,AUD+(30*AUD_VOICE)+AUD_PAN
.stand: movem.l (sp)+,d0-d4/a0
        andi.b  #$FB,ccr
        rts
.open:  clr.w   knock_t
.on:    movem.l (sp)+,d0-d4/a0
        ori.b   #4,ccr
        rts

; → D1 = your cell (in the grid)
your_cell:
        movem.l d0,-(sp)
        move.l  px,d0
        asr.l   #8,d0
        asr.l   #4,d0
        move.l  py,d1
        asr.l   #8,d1
        asr.l   #4,d1
        lsl.w   #MAP_SH,d1
        add.w   d0,d1
        movem.l (sp)+,d0
        rts

; The floor of the whole grid drawn into its picture (floor_now), a tile a cell; not under the stone walls, which are
; most of it and never anything but black (a wall's the void, which its sides and top cover)
draw_floor:
        movem.l d0-d4/a0-a3,-(sp)
        lea     grid,a0
        move.l  floor_now,a1
        moveq   #0,d4                           ; D4: the row of cells
.row:   moveq   #0,d3                           ; D3: the column
.cell:  moveq   #0,d0
        move.b  (a0)+,d0
        bpl.s   .floor
        cmp.b   #WALL,d0
        beq.s   .drawn
        moveq   #FT_VOID,d0
.floor: lsl.l   #8,d0                           ; × 256 bytes a tile
        lea     floor_tiles,a2
        add.l   d0,a2
        move.l  a1,a3
        moveq   #CELL-1,d1
.line:  move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        move.l  (a2)+,(a3)+
        lea     FLOOR_W-CELL(a3),a3
        dbf     d1,.line
.drawn: lea     CELL(a1),a1
        addq.w  #1,d3
        cmp.w   #MAP_W,d3
        blo.s   .cell
        lea     (FLOOR_W*(CELL-1))(a1),a1       ; on to the next row of cells
        addq.w  #1,d4
        cmp.w   #MAP_H,d4
        blo.s   .row
        movem.l (sp)+,d0-d4/a0-a3
        rts

; ── Doors ────────────────────────────────────────────────────────────────

; D0 = a door's cell (in the grid): opened, its doorway's floor drawn where it was, the way through it open to
; the creatures too, heard
open_door:
        movem.l d0/a0,-(sp)
        lea     grid,a0
        move.b  #FT_DOORWAY,(a0,d0.w)
        bsr     floor_cell
        move.w  #-1,flow_cell                   ; (the ways made anew)
        moveq   #8,d0
        bsr     sfx
        moveq   #OPEN_NOISE,d0
        bsr     noise
        movem.l (sp)+,d0/a0
        rts

; D0 = a doorway's cell: shut, unless you or a creature are in it (then not)
close_door:
        movem.l d0-d4/a0,-(sp)
        move.w  d0,d1                           ; its middle, 1/256 pixels
        and.w   #MAP_W-1,d1
        lsl.w   #4,d1
        addq.w  #CELL/2,d1
        ext.l   d1
        lsl.l   #8,d1
        move.w  d0,d2
        lsr.w   #MAP_SH,d2
        lsl.w   #4,d2
        addq.w  #CELL/2,d2
        ext.l   d2
        lsl.l   #8,d2
        move.l  px,d3                           ; you in it?
        move.l  py,d4
        bsr.s   .near
        beq.s   .done
        lea     creature_list,a0                ; a creature?
        moveq   #MAX_CREATURES-1,d4
.cr:    tst.w   CR_ON(a0)
        beq.s   .nextcr
        movem.l d4,-(sp)
        move.l  CR_X(a0),d3
        move.l  CR_Y(a0),d4
        bsr.s   .near
        movem.l (sp)+,d4
        beq.s   .done
.nextcr:
        lea     CR_SIZE(a0),a0
        dbf     d4,.cr
        lea     grid,a0                         ; shut
        move.b  #WALL+2,(a0,d0.w)
        move.w  #-1,flow_cell
        moveq   #9,d0
        bsr     sfx
        moveq   #SHUT_NOISE,d0
        bsr     noise
.done:  movem.l (sp)+,d0-d4/a0
        rts
; D1, D2 = the doorway's middle, D3, D4 = a body's → Z set if the body is in it
.near:  movem.l d3-d4,-(sp)
        sub.l   d1,d3
        bpl.s   .nx
        neg.l   d3
.nx:    cmp.l   #(13*256),d3
        bhs.s   .far
        sub.l   d2,d4
        bpl.s   .ny
        neg.l   d4
.ny:    cmp.l   #(13*256),d4
        bhs.s   .far
        movem.l (sp)+,d3-d4
        ori.b   #4,ccr
        rts
.far:   movem.l (sp)+,d3-d4
        andi.b  #$FB,ccr
        rts

; D0 = a cell: its floor's tile drawn into the floor's picture where it is
floor_cell:
        movem.l d0-d2/a0-a1,-(sp)
        lea     grid,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        bpl.s   .floor
        moveq   #FT_VOID,d1
.floor: lsl.l   #8,d1
        lea     floor_tiles,a0
        add.l   d1,a0
        moveq   #0,d1
        move.w  d0,d1
        lsr.w   #MAP_SH,d1                      ; its row …
        moveq   #14,d2
        lsl.l   d2,d1                           ; … × 16 lines of FLOOR_W
        and.w   #MAP_W-1,d0
        lsl.w   #4,d0
        add.w   d0,d1
        move.l  floor_now,a1
        add.l   d1,a1
        moveq   #CELL-1,d2
.line:  move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        lea     FLOOR_W-CELL(a1),a1
        dbf     d2,.line
        movem.l (sp)+,d0-d2/a0-a1
        rts

; D2 = how far (pixels), D0.w = which way → D0 = the cell that far from you that way
cell_ahead:
        movem.l d1-d3,-(sp)
        move.l  d2,d3
        bsr     sincos
        muls.w  d3,d1
        asr.l   #6,d1                           ; (·16384 → 1/256 pixels)
        muls.w  d3,d2
        asr.l   #6,d2
        add.l   px,d1
        add.l   py,d2
        asr.l   #8,d1
        asr.l   #4,d1
        asr.l   #8,d2
        asr.l   #4,d2
        lsl.l   #MAP_SH,d2
        add.l   d2,d1
        move.l  d1,d0
        movem.l (sp)+,d1-d3
        rts

; The way to you from every cell as far as the creatures hunt (flow, in cells round the walls, $FFFF: none or
; farther), made anew when you are in another cell or a door opens or shuts: the creatures hunting you go down it
build_flow:
        movem.l d1/d6/a0,-(sp)
        bsr     your_cell
        cmp.w   flow_cell,d1
        beq.s   .done
        move.w  d1,flow_cell
        lea     flow,a0
        move.w  hunt_cells,d6
        bsr.s   flood
.done:  movem.l (sp)+,d1/d6/a0
        rts

; D1 = a cell, D6 = how far (cells), A0 = a map of words, one a cell: the steps to that cell from every other so
; near, the way round the walls ($FFFF: none, or farther)
flood:  movem.l d0-d5/a0-a2,-(sp)
        move.l  a0,a1
        move.w  #((MAP_W*MAP_H)/2)-1,d0
        moveq   #-1,d4
.clear: move.l  d4,(a1)+
        dbf     d0,.clear
        lea     grid,a1
        lea     queue,a2
        clr.w   (a0,d1.w*2)
        move.w  d1,(a2)
        moveq   #0,d2                           ; D2: the queue's head, D3: its tail
        moveq   #1,d3
.take:  cmp.w   d3,d2
        bhs.s   .done
        move.w  (a2,d2.w*2),d0                  ; the next cell …
        addq.w  #1,d2
        move.w  (a0,d0.w*2),d4
        cmp.w   d6,d4                           ; (no farther than asked)
        bhs.s   .take
        addq.w  #1,d4                           ; … its neighbours one farther
        move.w  d0,d5
        subq.w  #1,d5
        bsr.s   .visit
        addq.w  #2,d5
        bsr.s   .visit
        sub.w   #MAP_W+1,d5
        bsr.s   .visit
        add.w   #MAP_W*2,d5
        bsr.s   .visit
        bra.s   .take
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts
.visit: cmp.b   #FT_SOLID,(a1,d5.w)             ; a wall, or furniture: no way through …
        blo.s   .free
        tst.b   flood_doors                     ; (… but a shut door, for the listener after the splinter)
        beq.s   .skip
        cmp.b   #WALL+2,(a1,d5.w)
        bne.s   .skip
.free:  cmp.w   #$FFFF,(a0,d5.w*2)
        bne.s   .skip
        move.w  d4,(a0,d5.w*2)
        move.w  d5,(a2,d3.w*2)
        addq.w  #1,d3
.skip:  rts

; D0 = how far (cells, the way round the walls) a sound carries, made where you are (noise) or in the cell D1
; (noise_at): a listener it reaches goes to where it was made (ears: a map of the way there for each), not to you
noise:  movem.l d1,-(sp)
        bsr     your_cell
        bsr.s   noise_at
        movem.l (sp)+,d1
        rts
noise_at:
        move.w  #1,lured
        bra.s   lure
; … or how far (D0) and from where (D1) a broken tank draws the others, who drink there and mind nothing else
drink_at:
        clr.w   lured
lure:   movem.l d0-d7/a0-a3,-(sp)
        move.w  d0,d6
        move.w  d1,d5
        tst.w   lured
        beq.s   .ears
        tst.w   splinter                        ; (with that to listen to, only what smashes takes it from you)
        beq.s   .listens
        tst.w   calls
        beq     .done
.listens:
        moveq   #0,d0                           ; the operator's ears: as they come, sharp, dull, deaf
        move.b  opts+OPT_EARS,d0
        subq.w  #1,d0
        bmi.s   .ears
        bne.s   .dull
        move.w  d6,d0
        lsr.w   #1,d0
        add.w   d0,d6
        bra.s   .ears
.dull:  subq.w  #1,d0
        bne     .done
        lsr.w   #1,d6
.ears:  lea     creature_list,a2                ; is there one here?
        moveq   #MAX_CREATURES-1,d7
.any:   tst.w   CR_ON(a2)
        beq.s   .notone
        move.w  CR_KIND(a2),d0
        cmp.w   lured,d0
        beq.s   .one
.notone:
        lea     CR_SIZE(a2),a2
        dbf     d7,.any
        bra     .done
.one:   move.w  d5,d1
        lea     sound,a0                        ; how the sound spreads
        bsr     flood
        lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d7
.each:  tst.w   CR_ON(a2)
        beq.s   .next
        move.w  CR_KIND(a2),d0
        cmp.w   lured,d0
        bne     .next
        bsr     its_cell
        cmp.w   #$FFFF,(a0,d1.w*2)
        beq     .next                           ; (it does not hear it)
        tst.w   lured
        beq.s   .already
        tst.w   CR_HEARD(a2)
        bne.s   .already
        moveq   #14,d0                          ; it growls, and comes
        bsr     sfx
.already:
        move.w  (a0,d1.w*2),d0                  ; (the time it takes to go there, and to wait)
        mulu.w  #(CELL*256/LS_SPEED)+2,d0
        add.w   #HEARD_T,d0
        tst.w   lured
        bne.s   .long
        add.w   #DRINK_T-HEARD_T,d0
.long:  tst.w   splinter                        ; (and not for long)
        beq.s   .waits
        tst.w   lured
        beq.s   .waits
        sub.w   #(HEARD_T*2)/3,d0
.waits:
        move.w  d0,CR_HEARD(a2)
        move.l  a0,a1                           ; the way there its own
        bsr     its_ears
        move.w  #((MAP_W*MAP_H)/2)-1,d0
.copy:  move.l  (a1)+,(a3)+
        dbf     d0,.copy
.next:  lea     CR_SIZE(a2),a2
        dbf     d7,.each
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; A2 = a creature → D1 = its cell (in the grid)
its_cell:
        movem.l d0,-(sp)
        move.l  CR_X(a2),d0
        asr.l   #8,d0
        asr.l   #4,d0
        move.l  CR_Y(a2),d1
        asr.l   #8,d1
        asr.l   #4,d1
        lsl.w   #MAP_SH,d1
        add.w   d0,d1
        movem.l (sp)+,d0
        rts

; D7 = a creature's number (as the lists are gone through: the last 0) → A3 = its map of the way to what it heard
its_ears:
        movem.l d0,-(sp)
        move.w  d7,d0
        mulu.w  #(MAP_W*MAP_H*2),d0
        lea     ears,a3
        add.l   d0,a3
        movem.l (sp)+,d0
        rts

; ════════════════════════════════════════════════════════════════════════
; Drawing a frame
; ════════════════════════════════════════════════════════════════════════

; The frame drawn shown at the next vblank, with its sprites; then the input read
show:   movem.l d0/a0-a1,-(sp)
        rom     ROM_WAITVBL
        move.l  back,VID+VID_BITMAP
        lea     spr_shadow,a0
        lea     VID+VID_SPRITE,a1
        move.w  #((NSPR*VID_SPRITE_SIZE)/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        cmp.l   #screen1,back                   ; now draw into the other one
        beq.s   .two
        move.l  #screen1,back
        bra.s   .drawn
.two:   move.l  #screen2,back
.drawn: addq.l  #1,frame
        bsr     read_input
        bsr     update_sfx
        bsr     red_flash
        movem.l (sp)+,d0/a0-a1
        rts

; The bunker as you see it, into the back buffer: the floor, the light, the sprites (to be shown with it), the
; walls, the darkness; and the back buffer made the ROM's canvas, for the words over it
render: bsr     camera
        bsr     start_floor
        bsr     cast_rays
        bsr     make_cone
        bsr     light_grid
        bsr     lamp_light
        bsr     place_sprites
.busy:  btst    #0,BLT+BLT_CMD+3                ; (the floor in place)
        bne.s   .busy
        bsr     draw_walls
        bsr     darken                          ; (and on to canvas)
; The back buffer the ROM's canvas; A0 = another picture of that size (canvas_at)
canvas: movem.l a0,-(sp)
        move.l  back,a0
        bsr.s   canvas_at
        movem.l (sp)+,a0
        rts
canvas_at:
        movem.l d0-d3,-(sp)
        move.l  #SW,d1
        move.l  #SW,d2
        move.l  #SH,d3
        rom     ROM_GFXCANVAS
        movem.l (sp)+,d0-d3
        rts

; Words that stand still are drawn once, into a picture of their own (words), and laid over the back buffer by the
; blitter each frame: drawing them letter by letter takes the CPU longer. D0 = which they are (any number not 0)
; → Z set if they are there already; else the picture is empty and the canvas, for them to be drawn (then: canvas)
words_new:
        cmp.l   words_for,d0
        beq.s   .there
        movem.l d0/a0,-(sp)
        move.l  d0,words_for
        lea     words,a0
        move.w  #((SW*SH)/16)-1,d0
.clear: clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        dbf     d0,.clear
        lea     words,a0
        bsr.s   canvas_at
        movem.l (sp)+,d0/a0
        andi.b  #$FB,ccr
.there: rts

; The words' lines D0 to D1 (not included) laid over the back buffer
words_show:
        movem.l d0-d2/a0,-(sp)
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        sub.w   d0,d1
        move.w  d1,BLT_H(a0)
        move.w  #SW,BLT_W(a0)
        mulu.w  #SW,d0
        move.l  d0,d2
        add.l   #words,d2
        move.l  d2,BLT_SRC(a0)
        add.l   back,d0
        move.l  d0,BLT_DST(a0)
        move.l  #SW,BLT_SRC_STRIDE(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        clr.l   BLT_SRC_W(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.l   BLT_MASK_COLOR(a0)              ; (what is not a letter is not laid)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.lay:   btst    #0,BLT_CMD+3(a0)
        bne.s   .lay
        movem.l (sp)+,d0-d2/a0
        rts

; Where the screen is (cam_x, cam_y: its top left in the bunker, pixels), with you in its middle, and your cell
camera: move.l  d0,-(sp)
        move.l  px,d0
        asr.l   #8,d0
        sub.l   #CX,d0
        move.l  d0,cam_x
        move.l  py,d0
        asr.l   #8,d0
        sub.l   #CY,d0
        move.l  d0,cam_y
        move.l  px,d0
        asr.l   #8,d0
        asr.l   #4,d0
        move.w  d0,pcx
        move.l  py,d0
        asr.l   #8,d0
        asr.l   #4,d0
        move.w  d0,pcy
        move.l  (sp)+,d0
        rts

; The blitter copies the floor in sight into the back buffer (while the CPU works out the light)
start_floor:
        movem.l d0-d1/a0,-(sp)
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  cam_y,d0
        moveq   #10,d1
        lsl.l   d1,d0                           ; × FLOOR_W (1024)
        add.l   cam_x,d0
        add.l   floor_now,d0
        move.l  d0,BLT_SRC(a0)
        move.l  #FLOOR_W,BLT_SRC_STRIDE(a0)
        move.l  back,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        move.w  #SH,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)                   ; (and BLT_SRC_H: as it is)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; ── The light ───────────────────────────────────────────────────────────

; 256 rays from you through the grid, each to the first wall (hit, pixels; RAY_MAX if none so near), and how far
; the light goes that way on the screen (limit: past the wall's foot, over its side facing you, to its top's edge)
cast_rays:
        movem.l d0-d7/a0-a5,-(sp)
        lea     rays,a0
        lea     hit,a1
        lea     limit,a2
        lea     grid,a3
        move.l  px,d0                           ; where you are in your cell (1/256 pixels) …
        and.l   #4095,d0
        move.l  d0,ray_fx
        move.l  py,d0
        and.l   #4095,d0
        move.l  d0,ray_fy
        moveq   #0,d0                           ; … and the cell
        move.w  pcy,d0
        lsl.w   #MAP_SH,d0
        add.w   pcx,d0
        move.l  d0,ray_cell
        move.w  #RAYS-1,ray_n
.ray:   moveq   #0,d2                           ; D2: 1/16 pixels along the ray for a cell across …
        move.w  (a0),d2
        moveq   #0,d3                           ; … D3: down
        move.w  2(a0),d3
        move.b  4(a0),d5                        ; the steps
        ext.w   d5
        ext.l   d5
        move.b  5(a0),d6
        ext.w   d6
        ext.l   d6
        addq.l  #8,a0
        move.l  #$7FFFFFFF,d0                   ; D0: how far to the next line across …
        tst.l   d5
        beq.s   .flatx
        bmi.s   .left
        move.l  #4096,d4
        sub.l   ray_fx,d4
        bra.s   .xdist
.left:  move.l  ray_fx,d4
.xdist: mulu.l  d2,d4
        moveq   #12,d0
        lsr.l   d0,d4
        move.l  d4,d0
        bra.s   .ydone0
.flatx: moveq   #0,d2
.ydone0:
        move.l  #$7FFFFFFF,d1                   ; D1: … and down
        tst.l   d6
        beq.s   .flaty
        bmi.s   .up
        move.l  #4096,d4
        sub.l   ray_fy,d4
        bra.s   .ydist
.up:    move.l  ray_fy,d4
.ydist: mulu.l  d3,d4
        moveq   #12,d1
        lsr.l   d1,d4
        move.l  d4,d1
        bra.s   .march0
.flaty: moveq   #0,d3
.march0:
        lsl.l   #MAP_SH,d6                      ; a step down is a row of the grid
        move.l  ray_cell,d4                     ; D4: the cell the ray is in
.march: cmp.l   d1,d0
        bhs.s   .ystep
        move.l  d0,d7                           ; across: into the cell beside
        add.l   d2,d0
        add.l   d5,d4
        bra.s   .test
.ystep: move.l  d1,d7                           ; down (or up)
        add.l   d3,d1
        add.l   d6,d4
.test:  cmp.l   #(RAY_MAX*16),d7
        bhs.s   .far
        tst.b   (a3,d4.l)
        bpl.s   .march
        lsr.l   #4,d7                           ; a wall, this far
        bra.s   .hit
.far:   move.l  #RAY_MAX,d7
.hit:   move.w  d7,(a1)+
        move.l  d7,d4                           ; the light: past its foot to its top's edge
        lsr.l   #ROOF_SHIFT,d4
        add.l   d7,d4
        addq.l  #2,d4
        cmp.l   #255,d4
        bls.s   .lim
        move.l  #255,d4
.lim:   move.b  d4,(a2)+
        subq.w  #1,ray_n
        bpl     .ray
        movem.l (sp)+,d0-d7/a0-a5
        rts

; The torch's light (cone): three rows of 64 distances (4 pixels a step), 0 bright – 3 dark: in its beam, at
; the beam's edge, and outside it (only round you); cone_side says which row each direction from the torch's
; takes (256ths of a turn). The beam is as long as the battery has in it: made anew when that changes by 8 pixels
make_cone:
        movem.l d0-d7/a0,-(sp)
        moveq   #0,d7                           ; D7: the beam's length, pixels (0: off)
        tst.w   hidden
        bne.s   .length
        tst.w   map_open                        ; (it lights the map you look at)
        bne.s   .length
        tst.w   torch_on
        beq.s   .length
        move.w  battery,d7
        beq.s   .length
        mulu.w  #170,d7
        divu.w  #1000,d7
        add.w   #40,d7
        moveq   #0,d0                           ; (the operator's reach: 60 – 140 %)
        move.b  opts+OPT_BEAM,d0
        mulu.w  #20,d0
        add.w   #60,d0
        mulu.w  d0,d7
        divu.w  #100,d7
        cmp.w   #250,d7
        bls.s   .reach
        move.w  #250,d7
.reach: and.w   #$FFF8,d7
.length:
        tst.w   muzzle_t                        ; (a shot's flash: another table)
        beq.s   .noflash
        addq.w  #1,d7
.noflash:
        cmp.w   cone_b,d7
        beq     .done
        move.w  d7,cone_b
        and.w   #$FFF8,d7
        lea     cone,a0
        moveq   #0,d6                           ; D6: the row (0 the beam, 1 its edge, 2 outside)
.side:  moveq   #0,d4                           ; D4: the distance step
.dist:  move.w  d4,d0
        lsl.w   #2,d0
        addq.w  #2,d0                           ; D0: its distance, pixels
        moveq   #3,d1                           ; D1: the light
        tst.w   d7
        beq.s   .round
        tst.w   d6
        bne.s   .edge
        move.w  d7,d2                           ; in the beam: bright to half its length, dimmer on
        lsr.w   #1,d2
        cmp.w   d2,d0
        bhs.s   .core1
        moveq   #0,d1
        bra.s   .round
.core1: move.w  d7,d2
        mulu.w  #13,d2
        lsr.w   #4,d2
        cmp.w   d2,d0
        bhs.s   .core2
        moveq   #1,d1
        bra.s   .round
.core2: cmp.w   d7,d0
        bhs.s   .round
        moveq   #2,d1
        bra.s   .round
.edge:  cmp.w   #1,d6                           ; its edge, dimmer and shorter
        bne.s   .round
        move.w  d7,d2
        mulu.w  #7,d2
        lsr.w   #4,d2
        cmp.w   d2,d0
        bhs.s   .edge2
        moveq   #1,d1
        bra.s   .round
.edge2: move.w  d7,d2
        mulu.w  #3,d2
        lsr.w   #2,d2
        cmp.w   d2,d0
        bhs.s   .round
        moveq   #2,d1
.round: tst.w   muzzle_t                        ; a shot's flash: the room round you lit
        beq.s   .glow
        cmp.w   #90,d0
        bhs.s   .flash2
        cmp.w   #1,d1
        bls.s   .glow
        moveq   #1,d1
        bra.s   .glow
.flash2:
        cmp.w   #140,d0
        bhs.s   .glow
        cmp.w   #2,d1
        bls.s   .glow
        moveq   #2,d1
.glow:  cmp.w   #20,d0                          ; and a little round you, whichever way
        bhs.s   .round2
        cmp.w   #1,d1
        bls.s   .put
        moveq   #1,d1
        bra.s   .put
.round2:
        cmp.w   #42,d0
        bhs.s   .put
        cmp.w   #2,d1
        bls.s   .put
        moveq   #2,d1
.put:   move.b  d1,(a0)+
        addq.w  #1,d4
        cmp.w   #64,d4
        blo     .dist
        addq.w  #1,d6
        cmp.w   #3,d6
        blo     .side
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Which of the torch's rows each direction from its own takes: within 13/256 of a turn the beam, to 21 its
; edge, else outside (made once)
make_sides:
        movem.l d0-d1/a0,-(sp)
        lea     cone_side,a0
        moveq   #0,d0
.dir:   move.w  d0,d1
        cmp.w   #128,d1
        blo.s   .half
        neg.w   d1
        add.w   #256,d1                         ; how far off it, either way
.half:  cmp.w   #13,d1
        bhi.s   .notbeam
        clr.b   (a0)+
        bra.s   .next
.notbeam:
        cmp.w   #21,d1
        bhi.s   .out
        move.b  #64,(a0)+                       ; (the row's start in cone)
        bra.s   .next
.out:   move.b  #128,(a0)+
.next:  addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .dir
        movem.l (sp)+,d0-d1/a0
        rts

; The light's grid (lgrid): each corner of the screen's 4 × 4 cells 0 bright – 3 dark, by its distance and
; direction from you, dark past where the ray that way stopped (the walls' shadows); one darker when the torch
; flickers; with the floor's lamps on, all you see at least as bright as they make it (ambient)
light_grid:
        movem.l d0-d7/a0-a4,-(sp)
        lea     cells,a0
        lea     lgrid,a1
        lea     limit,a2
        lea     cone,a3
        lea     cone_side,a4
        move.w  pdir,d5
        lsr.w   #8,d5                           ; D5: the way you face, 256ths of a turn
        move.w  flicker,d7
        add.w   dim,d7                          ; (and on the stairs)
        move.w  ambient,d3                      ; D3: no darker than this where you see (3: the lamps are out)
        add.w   dim,d3
        cmp.w   #3,d3
        bls.s   .lamps
        moveq   #3,d3
.lamps:
        move.w  #((GRID_W+1)*(GRID_H+1))-1,d6
.cell:  moveq   #0,d0
        move.b  (a0)+,d0                        ; its direction …
        moveq   #0,d1
        move.b  (a0)+,d1                        ; … and distance
        cmp.b   (a2,d0.w),d1
        bhi.s   .dark
        sub.b   d5,d0                           ; the way from the torch's: its row
        move.b  (a4,d0.w),d0
        lsr.w   #2,d1
        add.w   d1,d0
        move.b  (a3,d0.w),d2
        add.b   d7,d2
        cmp.b   d3,d2
        bls.s   .put
        move.b  d3,(a1)+
        dbf     d6,.cell
        bra.s   .done
.dark:  moveq   #3,d2
.put:   move.b  d2,(a1)+
        dbf     d6,.cell
.done:
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The lamps' light, into the light's grid: round each in sight the corners as bright as it makes them (bright nearest,
; then 1, then 2: lamp_reach), if they were darker; not where a wall is between it and you
lamp_light:
        movem.l d0-d7/a0-a6,-(sp)
        lea     lamp_list,a5
        move.w  lamp_n,d7
        beq     .done
        subq.w  #1,d7
.lamp:  move.w  (a5)+,d0                        ; D0, D1: where it is on the screen
        sub.w   cam_x+2,d0
        move.w  (a5)+,d1
        sub.w   cam_y+2,d1
        lea     lamp_reach(pc),a4
        move.w  (a5)+,d6
        add.w   d6,a4                           ; A4: how far it lights
        cmp.w   #lamp_core-lamp_reach,d6
        bne.s   .steady
        move.l  frame,d6                        ; (the ship's heart: beating)
        lsr.w   #3,d6
        and.w   #15,d6
        lea     beats(pc),a3
        move.b  (a3,d6.w),d6
        ext.w   d6
        add.w   d6,a4
.steady:
        move.w  (a4),d6                         ; D6: … at the most, pixels
        move.w  d0,d2                           ; D2: the first corner across, D3: the last
        sub.w   d6,d2
        bpl.s   .l0
        moveq   #0,d2
.l0:    lsr.w   #2,d2
        move.w  d0,d3
        add.w   d6,d3
        bmi     .next
        lsr.w   #2,d3
        cmp.w   #GRID_W,d3
        bls.s   .r0
        move.w  #GRID_W,d3
.r0:    sub.w   d2,d3
        bmi     .next                           ; (D3: how many − 1)
        move.w  d1,d4                           ; D4: the first down, D5: the last
        sub.w   d6,d4
        bpl.s   .t0
        moveq   #0,d4
.t0:    lsr.w   #2,d4
        move.w  d1,d5
        add.w   d6,d5
        bmi     .next
        lsr.w   #2,d5
        cmp.w   #GRID_H,d5
        bls.s   .b0
        move.w  #GRID_H,d5
.b0:    sub.w   d4,d5
        bmi     .next
        move.w  d5,lamp_rows
        move.w  d4,d6                           ; A0: the first corner in the grid, A1: in cells
        mulu.w  #GRID_W+1,d6
        add.w   d2,d6
        lea     lgrid,a0
        add.w   d6,a0
        lea     cells,a1
        add.w   d6,a1
        add.w   d6,a1
        lsl.w   #2,d2                           ; D2: across from the lamp, pixels; D4: down
        sub.w   d0,d2
        lsl.w   #2,d4
        sub.w   d1,d4
        lea     limit,a2
.row:   move.w  d4,d5
        muls.w  d5,d5                           ; D5: down, squared
        move.w  d2,a3                           ; A3: across
        move.l  a0,a6
        move.l  a1,-(sp)
        move.w  d3,d6
.corner:
        move.w  a3,d0
        muls.w  d0,d0
        add.w   d5,d0                           ; D0: how far, squared
        cmp.w   6(a4),d0
        bhs.s   .past
        moveq   #0,d1
        move.b  (a1),d1
        move.b  (a2,d1.w),d1
        cmp.b   1(a1),d1                        ; (not past where the ray that way stopped)
        blo.s   .past
        move.w  dim,d1
        cmp.w   2(a4),d0
        blo.s   .lit
        addq.w  #1,d1
        cmp.w   4(a4),d0
        blo.s   .lit
        addq.w  #1,d1
.lit:   cmp.b   (a6),d1
        bhs.s   .past
        move.b  d1,(a6)
.past:  addq.l  #1,a6
        addq.l  #2,a1
        addq.w  #4,a3
        dbf     d6,.corner
        move.l  (sp)+,a1
        lea     GRID_W+1(a0),a0
        lea     ((GRID_W+1)*2)(a1),a1
        addq.w  #4,d4
        subq.w  #1,lamp_rows
        bpl.s   .row
.next:  dbf     d7,.lamp
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
lamp_reach:
        dc.w    30,11*11,18*18,29*29            ; a tank: how far at the most, bright to, dimmer to, dimmest to (squared)
lamp_console:
        dc.w    20,6*6,12*12,19*19
lamp_core:
        dc.w    40,8*8,20*20,38*38
        dc.w    40,12*12,24*24,39*39
        dc.w    40,17*17,28*28,40*40
beats:  dc.b    0,0,8,16,8,0,8,16,8,0,0,0,0,0,0,0       ; two beats, and a rest
        even

; D0, D1 = a place from you (pixels) → D0 = the light there as you see it, the lamps' too, 0 bright – 3 dark or unseen
; (light_at has only your torch's); in_sight 1 if no wall is between
lit_at: movem.l d1-d3/a0,-(sp)
        move.l  d0,d2
        move.l  d1,d3
        bsr.s   light_at
        tst.w   in_sight
        beq.s   .done
        add.w   #CX+2,d2                        ; the nearest corner of the light's grid
        bmi.s   .done
        lsr.w   #2,d2
        cmp.w   #GRID_W,d2
        bhi.s   .done
        add.w   #CY+2,d3
        bmi.s   .done
        lsr.w   #2,d3
        cmp.w   #GRID_H,d3
        bhi.s   .done
        mulu.w  #GRID_W+1,d3
        add.w   d2,d3
        lea     lgrid,a0
        moveq   #0,d2
        move.b  (a0,d3.w),d2
        cmp.w   d0,d2
        bhs.s   .done
        move.w  d2,d0
.done:  movem.l (sp)+,d1-d3/a0
        rts

; D0, D1 = a place from you (pixels) → D0 = the light there, 0 bright – 3 dark (3 behind a wall: unseen),
; D1 = its distance (pixels); in_beam 1 if the torch's beam lights it (not only the glow round you)
light_at:
        clr.w   in_beam
        clr.w   in_sight
        movem.l d2-d4/a0,-(sp)
        move.l  d0,d2
        bpl.s   .ax
        neg.l   d2
.ax:    move.l  d1,d3
        bpl.s   .ay
        neg.l   d3
.ay:    cmp.l   d3,d2                           ; its distance: the longer way + 3/8 of the shorter
        bhs.s   .longer
        exg     d2,d3
.longer:
        mulu.w  #3,d3
        lsr.l   #3,d3
        add.l   d3,d2
        cmp.l   #RAY_MAX,d2
        bhs     .dark
        bsr     atan2                           ; its direction
        lsr.w   #8,d0
        and.w   #$FF,d0
        lea     hit,a0
        cmp.w   (a0,d0.w*2),d2                  ; behind the wall that way?
        bhi     .dark
        move.w  #1,in_sight
        move.w  pdir,d3
        lsr.w   #8,d3
        sub.b   d3,d0
        and.w   #$FF,d0
        lea     cone_side,a0
        move.b  (a0,d0.w),d0                    ; its row
        and.w   #$FF,d0
        cmp.w   #128,d0                         ; (in the beam or at its edge)
        sne     in_beam+1
        and.b   #1,in_beam+1
        move.w  d2,d3
        lsr.w   #2,d3
        cmp.w   #63,d3
        bls.s   .near
        moveq   #63,d3
.near:  add.w   d3,d0
        lea     cone,a0
        moveq   #0,d4
        move.b  (a0,d0.w),d4
        add.w   flicker,d4
        add.w   dim,d4
        cmp.w   #3,d4
        bls.s   .got
        moveq   #3,d4
.got:   cmp.w   #1,d4                           ; lit by the beam: bright or dim, the torch on
        bls.s   .lit
        clr.w   in_beam
.lit:   tst.w   cone_b
        bne.s   .on
        clr.w   in_beam
.on:    move.l  d4,d0
        move.l  d2,d1
        movem.l (sp)+,d2-d4/a0
        rts
.dark:  moveq   #3,d0
        move.l  d2,d1
        movem.l (sp)+,d2-d4/a0
        rts

; Each pixel of the back buffer darker by the light: each 4 × 4 cell's light blended across it from its four
; corners and dithered (dither: for each four corners four longs, 64 × each pixel's level), added to its pixels,
; so the light's edges are soft
darken: movem.l d0-d7/a0-a6,-(sp)
        move.l  back,a0
        lea     lgrid,a1                        ; A1: a row of corners, A2: the next
        lea     GRID_W+1(a1),a2
        lea     dither,a3
        moveq   #0,d2
        moveq   #0,d5
        move.l  #$C0C0C0C0,d7                   ; (a cell all dark)
        move.l  #$03030303,a5
        move.l  #$01010101,a6
        moveq   #GRID_H-1,d4                    ; D4: the rows of cells, and in its other half the fours in a row
.band:  swap    d4
        move.w  #(GRID_W/4)-1,d4
        moveq   #0,d0
        move.b  (a1)+,d0                        ; D0: the cell's top left corner, D1: its bottom left
        moveq   #0,d1
        move.b  (a2)+,d1
.four:  moveq   #3,d3
        cmp.l   (a1),a5                         ; four cells all dark, as most are: the darkest over them at once
        bne.s   .dim
        cmp.l   (a2),a5
        bne.s   .cell
        cmp.b   d3,d0
        bne.s   .cell
        cmp.b   d3,d1
        bne.s   .cell
        move.l  d7,d6
        bra.s   .same
.dim:   cmp.l   (a1),a6                         ; … or all as the floor's lamps make them
        bne.s   .cell
        cmp.l   (a2),a6
        bne.s   .cell
        cmp.b   #1,d0
        bne.s   .cell
        cmp.b   #1,d1
        bne.s   .cell
        move.l  #$40404040,d6
.same:
        add.l   d6,(a0)+
        add.l   d6,(a0)+
        add.l   d6,(a0)+
        add.l   d6,(a0)+
        add.l   d6,(SW-16)(a0)
        add.l   d6,(SW-12)(a0)
        add.l   d6,(SW-8)(a0)
        add.l   d6,(SW-4)(a0)
        add.l   d6,((SW*2)-16)(a0)
        add.l   d6,((SW*2)-12)(a0)
        add.l   d6,((SW*2)-8)(a0)
        add.l   d6,((SW*2)-4)(a0)
        add.l   d6,((SW*3)-16)(a0)
        add.l   d6,((SW*3)-12)(a0)
        add.l   d6,((SW*3)-8)(a0)
        add.l   d6,((SW*3)-4)(a0)
        addq.l  #4,a1
        addq.l  #4,a2
        dbf     d4,.four
        bra.s   .row
.cell:  move.b  (a1)+,d2                        ; D2: its top right, D5: its bottom right
        move.b  (a2)+,d5
        move.w  d5,d6                           ; the four: one of 256
        lsl.w   #2,d6
        or.w    d1,d6
        lsl.w   #2,d6
        or.w    d2,d6
        lsl.w   #2,d6
        or.w    d0,d6
        beq.s   .bright                         ; (all bright: nothing to add)
        cmp.w   #255,d6
        bne.s   .blend
        add.l   d7,(a0)                         ; all dark: the darkest all over
        add.l   d7,SW(a0)
        add.l   d7,(SW*2)(a0)
        add.l   d7,(SW*3)(a0)
        bra.s   .bright
.blend: lsl.w   #4,d6
        lea     (a3,d6.w),a4
        move.l  (a4)+,d6
        add.l   d6,(a0)
        move.l  (a4)+,d6
        add.l   d6,SW(a0)
        move.l  (a4)+,d6
        add.l   d6,(SW*2)(a0)
        move.l  (a4)+,d6
        add.l   d6,(SW*3)(a0)
.bright:
        addq.l  #4,a0
        move.w  d2,d0                           ; on: its right is the next one's left
        move.w  d5,d1
        dbf     d3,.cell
        dbf     d4,.four
.row:   lea     (SW*3)(a0),a0
        swap    d4
        dbf     d4,.band
        movem.l (sp)+,d0-d7/a0-a6
        rts

; ── The walls ───────────────────────────────────────────────────────────

; The walls in sight: first the sides facing you, of the cells round you from the farthest to the nearest (each
; covers what is behind it), then the tops, which nothing covers. A wall's top is its foot moved out from the
; screen's middle by 1/4 (ROOF_SHIFT); its sides join the two
draw_walls:
        movem.l d0-d7/a0-a4,-(sp)
        lea     order,a4
        move.w  #ORDER_N-1,d7
.cell:  move.b  (a4)+,d0                        ; this cell, from yours
        ext.w   d0
        move.b  (a4)+,d1
        ext.w   d1
        add.w   pcx,d0
        add.w   pcy,d1
        move.w  d1,d2
        lsl.w   #MAP_SH,d2
        add.w   d0,d2                           ; D2: the cell in the grid
        lea     grid,a0
        add.w   d2,a0
        move.b  (a0),d3
        bpl     .next                           ; the floor: nothing to draw
        and.w   #$0F,d3                         ; D3: the wall's kind
        bsr     wall_corners                    ; its foot and top on the screen
        beq     .next                           ; (not in sight)
        lea     wall_colours(pc),a1
        lsl.w   #3,d3
        add.w   d3,a1                           ; A1: its colours
        move.w  wx1,d0                          ; its right side, if left of the middle and the floor beside it
        cmp.w   #CX,d0
        bgt.s   .noright
        tst.b   1(a0)
        bmi.s   .noright
        move.w  rx1,d1
        move.b  3(a1),d2
        bsr     fill_ew
.noright:
        move.w  wx0,d0                          ; its left side, if right of the middle
        cmp.w   #CX,d0
        blt.s   .noleft
        tst.b   -1(a0)
        bmi.s   .noleft
        move.w  rx0,d1
        move.b  3(a1),d2
        bsr     fill_ew
.noleft:
        move.w  wy1,d0                          ; its bottom, if above the middle
        cmp.w   #CY,d0
        bgt.s   .nobottom
        tst.b   MAP_W(a0)
        bmi.s   .nobottom
        move.w  ry1,d0                          ; from its top down to its foot
        move.w  wy1,d1
        lea     rx0,a2
        lea     wx0,a3
        move.b  2(a1),d2
        bsr     fill_ns
.nobottom:
        move.w  wy0,d0                          ; its top side, if below the middle
        cmp.w   #CY,d0
        blt.s   .next
        tst.b   -MAP_W(a0)
        bmi.s   .next
        move.w  wy0,d0                          ; from its foot down to its top
        move.w  ry0,d1
        lea     wx0,a2
        lea     rx0,a3
        move.b  2(a1),d2
        bsr     fill_ns
.next:  dbf     d7,.cell
        bsr     draw_tops
        movem.l (sp)+,d0-d7/a0-a4
        rts

; D0, D1 = a cell (column, row) → its foot (wx0, wy0 – wx1, wy1) and top (rx0, ry0 – rx1, ry1) on the screen;
; Z set if it is not in sight
wall_corners:
        movem.l d0-d2,-(sp)
        lsl.w   #4,d0
        sub.w   cam_x+2,d0
        sub.w   #CX,d0                          ; D0: its left, from the middle
        lsl.w   #4,d1
        sub.w   cam_y+2,d1
        sub.w   #CY,d1                          ; D1: its top
        cmp.w   #CX,d0                          ; off the screen: its sides and top are farther off still
        bge     .out
        cmp.w   #-CX-CELL,d0
        ble     .out
        cmp.w   #CY,d1
        bge     .out
        cmp.w   #-CY-CELL,d1
        ble.s   .out
        move.w  d0,d2
        add.w   #CX,d2
        move.w  d2,wx0
        add.w   #CELL,d2
        move.w  d2,wx1
        move.w  d1,d2
        add.w   #CY,d2
        move.w  d2,wy0
        add.w   #CELL,d2
        move.w  d2,wy1
        move.w  d0,d2                           ; the top: 1/4 farther out
        asr.w   #ROOF_SHIFT,d2
        add.w   d0,d2
        add.w   #CX,d2
        move.w  d2,rx0
        add.w   #CELL,d0
        move.w  d0,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d0,d2
        add.w   #CX,d2
        move.w  d2,rx1
        move.w  d1,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d1,d2
        add.w   #CY,d2
        move.w  d2,ry0
        add.w   #CELL,d1
        move.w  d1,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d1,d2
        add.w   #CY,d2
        move.w  d2,ry1
        movem.l (sp)+,d0-d2
        andi.b  #$FB,ccr                        ; (Z clear: in sight)
        rts
.out:   movem.l (sp)+,d0-d2
        ori.b   #4,ccr
        rts

; The walls' tops, row by row of cells: each run of one kind one rectangle, then a lighter edge where a top meets
; the floor's side (so a wall's shape shows in the light)
draw_tops:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  pcy,d7
        subq.w  #8,d7                           ; D7: the row of cells
.row:   move.w  pcx,d6
        sub.w   #12,d6                          ; D6: the column
.find:  move.w  d7,d2
        lsl.w   #MAP_SH,d2
        add.w   d6,d2
        lea     grid,a0
        move.b  (a0,d2.w),d3
        bpl     .on                             ; the floor
        move.w  d6,d5                           ; a run of walls of one kind from here: D5 its last
.run:   addq.w  #1,d5
        move.w  pcx,d0
        add.w   #12,d0
        cmp.w   d0,d5
        bgt.s   .ended
        move.b  1(a0,d2.w),d4
        cmp.b   d3,d4
        bne.s   .ended
        addq.w  #1,d2
        bra.s   .run
.ended: subq.w  #1,d5
        move.w  d6,d0                           ; its first cell's corners …
        move.w  d7,d1
        bsr     corners_any
        move.w  rx0,d4
        move.w  d5,d0                           ; … and its last's
        move.w  d7,d1
        bsr     corners_any
        move.w  d4,d0                           ; the top, from the first's left to the last's right
        move.w  ry0,d1
        move.w  rx1,d2
        move.w  ry1,d4
        lea     wall_colours(pc),a1
        and.w   #$0F,d3
        lsl.w   #3,d3
        add.w   d3,a1
        moveq   #0,d3
        move.b  (a1),d3
        exg     d3,d4                           ; (D3 = the bottom, D4 = the colour)
        bsr     fill_rect
        move.b  1(a1),d4                        ; the edges by the floor, cell by cell
        move.w  d6,d0
.edges: move.w  d7,d1
        bsr     corners_any
        move.w  d7,d2
        lsl.w   #MAP_SH,d2
        add.w   d0,d2
        movem.l d0-d3,-(sp)
        tst.b   MAP_W(a0,d2.w)                  ; the floor below: its bottom edge
        bmi.s   .nb
        move.w  rx0,d0
        move.w  ry1,d1
        subq.w  #1,d1
        move.w  rx1,d2
        move.w  ry1,d3
        bsr     fill_rect
.nb:    movem.l (sp),d0-d3
        tst.b   -MAP_W(a0,d2.w)                 ; above: its top edge
        bmi.s   .na
        move.w  rx0,d0
        move.w  ry0,d1
        move.w  rx1,d2
        move.w  d1,d3
        addq.w  #1,d3
        bsr     fill_rect
.na:    movem.l (sp),d0-d3
        tst.b   -1(a0,d2.w)                     ; to its left
        bmi.s   .nl
        move.w  rx0,d0
        move.w  ry0,d1
        move.w  d0,d2
        addq.w  #1,d2
        move.w  ry1,d3
        bsr     fill_rect
.nl:    movem.l (sp),d0-d3
        tst.b   1(a0,d2.w)                      ; to its right
        bmi.s   .nr
        move.w  rx1,d0
        subq.w  #1,d0
        move.w  ry0,d1
        move.w  rx1,d2
        move.w  ry1,d3
        bsr     fill_rect
.nr:    movem.l (sp)+,d0-d3
        addq.w  #1,d0
        cmp.w   d5,d0
        ble     .edges
        move.w  d5,d6
.on:    addq.w  #1,d6
        move.w  pcx,d0
        add.w   #12,d0
        cmp.w   d0,d6
        ble     .find
        addq.w  #1,d7
        move.w  pcy,d0
        addq.w  #8,d0
        cmp.w   d0,d7
        ble     .row
        movem.l (sp)+,d0-d7/a0-a2
        rts

; D0, D1 = a cell: its corners (as wall_corners), in sight or not
corners_any:
        movem.l d0-d2,-(sp)
        lsl.w   #4,d0
        sub.w   cam_x+2,d0
        sub.w   #CX,d0
        lsl.w   #4,d1
        sub.w   cam_y+2,d1
        sub.w   #CY,d1
        move.w  d0,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d0,d2
        add.w   #CX,d2
        move.w  d2,rx0
        add.w   #CELL,d0
        move.w  d0,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d0,d2
        add.w   #CX,d2
        move.w  d2,rx1
        move.w  d1,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d1,d2
        add.w   #CY,d2
        move.w  d2,ry0
        add.w   #CELL,d1
        move.w  d1,d2
        asr.w   #ROOF_SHIFT,d2
        add.w   d1,d2
        add.w   #CY,d2
        move.w  d2,ry1
        movem.l (sp)+,d0-d2
        rts

; each kind of wall: its top, its top's edge, its sides facing up and down, those facing left and right
wall_colours:
        dc.b    C_ST_TOP,C_ST_EDGE,C_ST_NS,C_ST_EW,0,0,0,0
        dc.b    C_WD_TOP,C_WD_EDGE,C_WD_NS,C_WD_EW,0,0,0,0
        dc.b    C_DR_TOP,C_DR_EDGE,C_DR_NS,C_DR_EW,0,0,0,0             ; a door, shut
        dc.b    C_WR_TOP,C_WR_NS,C_WR_NS,C_WR_TOP,0,0,0,0              ; a locker
        dc.b    C_CR0,C_SLIME,C_CR1,C_BATDARK,0,0,0,0                  ; the ship's hull

; ── Filling ─────────────────────────────────────────────────────────────

; A wall's side facing up or down, colour D2: its upper edge on line D0, from (A2) to 4(A2), its lower on line D1, from
; (A3) to 4(A3)
fill_ns:
        movem.l d0-d7/a0/a3,-(sp)
        moveq   #0,d6
        move.b  d2,d6
        mulu.l  #$01010101,d6                   ; the colour in all four bytes
        move.w  d1,d7
        sub.w   d0,d7                           ; D7: how many lines down
        ext.l   d7
        bsr.s   .bound
        move.l  d2,d4                           ; (the right: D4, D5 …)
        move.l  d3,d5
        subq.l  #4,a2
        subq.l  #4,a3
        bsr.s   .again                          ; (… the left: D2, D3)
        bsr     fill_lines
        movem.l (sp)+,d0-d7/a0/a3
        rts
.bound: addq.l  #4,a2
        addq.l  #4,a3
.again: move.w  (a2),d2                         ; a bound: D2 its x (16.16, rounded), D3 its step a line
        move.w  (a3),d3
        sub.w   d2,d3
        swap    d3
        clr.w   d3
        tst.l   d7
        beq.s   .flat
        divs.l  d7,d3
.flat:  swap    d2
        move.w  #$8000,d2
        rts

; A wall's side facing left or right, colour D2, from its foot at x D0 (wy0 to wy1) to its top at x D1 (ry0 to ry1):
; a wedge opening, the lines that go all the way across, a wedge closing
fill_ew:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d6
        move.b  d2,d6
        move.w  d0,a1                           ; A1: the foot's x, A2: the top's
        move.w  d1,a2
        move.w  wy0,d2                          ; from the foot's corner down, or the top's, whichever is higher
        move.w  ry0,d3
        move.w  wy1,d4
        move.w  ry1,d5
        move.w  d2,d0                           ; D0: the last line of the upper slope, D1: the first of the lower
        cmp.w   d3,d0
        bge.s   .m1
        move.w  d3,d0
.m1:    move.w  d4,d1
        cmp.w   d5,d1
        ble.s   .m2
        move.w  d5,d1
.m2:    cmp.w   d1,d0                           ; (the slopes side by side, far from the middle: the long way)
        bgt     .long
        mulu.l  #$01010101,d6
        movem.w d0-d1,-(sp)
        cmp.w   d3,d2                           ; the wedge opening: from its corner …
        beq.s   .whole
        move.l  a2,d2                           ; … the top's
        move.l  a1,d7
        move.w  ry0,d0
        cmp.w   wy0,d0
        blt.s   .open
        exg     d2,d7                           ; … or the foot's
        move.w  wy0,d0
.open:  move.w  (sp),d1
        move.w  d2,a3                           ; (A3: the bound that stays)
        bsr     .slope                          ; D2, D3: the bound that moves
        subq.w  #1,d1
        moveq   #0,d7
        bsr     .wedge
.whole: movem.w (sp),d0-d1                      ; all the way across
        move.l  a1,d2
        move.l  a2,d4
        cmp.l   d2,d4
        bge.s   .lr
        exg     d2,d4
.lr:    swap    d2
        clr.w   d2
        swap    d4
        clr.w   d4
        moveq   #0,d3
        moveq   #0,d5
        bsr     fill_lines
        move.w  2(sp),d0                        ; the wedge closing: to its corner, the foot's …
        move.w  wy1,d1
        move.l  a2,d2
        move.l  a1,d7
        cmp.w   ry1,d1
        beq.s   .closed
        bgt.s   .close
        move.w  ry1,d1                          ; … or the top's
        exg     d2,d7
.close: move.w  d7,a3
        bsr     .slope
        add.l   d3,d2                           ; (from the line after)
        addq.w  #1,d0
        moveq   #1,d7
        bsr     .wedge
.closed:
        addq.l  #4,sp
        movem.l (sp)+,d0-d7/a0-a4
        rts
; D0 – D1 = the lines, D2 = x on the first, D7 = x on the last → D2 = x (16.16, rounded), D3 = its step a line
.slope: move.w  d7,d3
        sub.w   d2,d3
        swap    d3
        clr.w   d3
        move.w  d1,d7
        sub.w   d0,d7
        ext.l   d7
        divs.l  d7,d3
        swap    d2
        move.w  #$8000,d2
        rts
; the lines D0 – D1 filled between the bound that moves (D2, D3) and the one that stays (A3), D7 = 0: the first to the
; right of the other if it moves right, 1: to its left
.wedge: move.w  a3,d4
        swap    d4
        clr.w   d4
        moveq   #0,d5
        tst.w   d7
        bne.s   .closes
        tst.l   d3
        bpl.s   .swap
        bra.s   .sorted
.closes:
        tst.l   d3
        bpl.s   .sorted
.swap:  exg     d2,d4
        exg     d3,d5
.sorted:
        bra     fill_lines
.long:  lea     quad_pts,a3
        move.w  a1,(a3)+
        move.w  d2,(a3)+
        move.w  a2,(a3)+
        move.w  d3,(a3)+
        move.w  a2,(a3)+
        move.w  d5,(a3)+
        move.w  a1,(a3)+
        move.w  d4,(a3)+
        move.b  d6,d0
        bsr     fill_quad
        movem.l (sp)+,d0-d7/a0-a4
        rts

; The lines D0 – D1 (the last too) filled from x D2, moving D3 a line, to x D4 (it too), moving D5 a line (all 16.16),
; with colour D6 (in all four bytes), cut to the screen. D0–D5, D7, A0 and A3 changed
fill_lines:
        cmp.w   #SH-1,d1
        ble.s   .below
        move.w  #SH-1,d1
.below: tst.w   d0
        bpl.s   .above
        neg.w   d0                              ; (the lines over the screen gone past)
        ext.l   d0
        move.l  d3,d7
        muls.l  d0,d7
        add.l   d7,d2
        move.l  d5,d7
        muls.l  d0,d7
        add.l   d7,d4
        moveq   #0,d0
.above: sub.w   d0,d1
        bmi.s   .none
        move.l  back,a3
        mulu.w  #SW,d0
        add.l   d0,a3                           ; A3: the line's start
.line:  move.l  d2,d7
        swap    d7
        tst.w   d7
        bpl.s   .left
        moveq   #0,d7
.left:  move.l  d4,d0
        swap    d0
        cmp.w   #SW-1,d0
        ble.s   .right
        move.w  #SW-1,d0
.right: sub.w   d7,d0
        bmi.s   .skip
        lea     (a3,d7.w),a0
        subq.w  #3,d0                           ; four bytes at a time, the last four over some of those before
        bmi.s   .few
        move.w  d0,d7
        lsr.w   #2,d7
.long:  move.l  d6,(a0)+
        dbf     d7,.long
        and.w   #3,d0
        beq.s   .skip
        move.l  d6,-4(a0,d0.w)
.skip:  lea     SW(a3),a3
        add.l   d3,d2
        add.l   d5,d4
        dbf     d1,.line
.none:  rts
.few:   addq.w  #3,d0                           ; (three or fewer)
.byte:  move.b  d6,(a0)+
        dbf     d0,.byte
        bra.s   .skip

; A four-cornered shape (quad_pts: four corners, x and y words each, in order round it) filled with colour D0
fill_quad:
        movem.l d0-d7/a0-a3,-(sp)
        move.b  d0,quad_colour
        lea     quad_pts,a0
        move.w  2(a0),d0                        ; its top and bottom lines
        move.w  d0,d1
        moveq   #2,d2
.minmax:
        lea     4(a0),a0
        move.w  2(a0),d3
        cmp.w   d0,d3
        bge.s   .notmin
        move.w  d3,d0
.notmin:
        cmp.w   d1,d3
        ble.s   .notmax
        move.w  d3,d1
.notmax:
        dbf     d2,.minmax
        tst.w   d0
        bpl.s   .top
        moveq   #0,d0
.top:   cmp.w   #SH-1,d1
        ble.s   .bottom
        move.w  #SH-1,d1
.bottom:
        cmp.w   d1,d0
        bgt     .none
        move.w  d0,q_top
        move.w  d1,q_bottom
        lea     span_l,a1                       ; the lines' ends, none yet
        lea     span_r,a2
        move.w  d0,d2
.clear: move.w  #32767,(a1,d2.w*2)
        move.w  #-32768,(a2,d2.w*2)
        addq.w  #1,d2
        cmp.w   d1,d2
        ble.s   .clear
        lea     quad_pts,a3                     ; each edge's x on each line
        moveq   #3,d7
.edge:  move.w  (a3),d0
        move.w  2(a3),d1
        cmp.w   #1,d7
        bge.s   .notlast
        move.w  quad_pts,d2                     ; (the last edge back to the first corner)
        move.w  quad_pts+2,d3
        bra.s   .got
.notlast:
        move.w  4(a3),d2
        move.w  6(a3),d3
.got:   bsr     edge_spans
        addq.l  #4,a3
        dbf     d7,.edge
        moveq   #0,d6                           ; and each line filled between its ends: the colour in all
        move.b  quad_colour,d6                  ; four bytes …
        move.l  d6,d5
        lsl.l   #8,d5
        or.l    d5,d6
        move.l  d6,d5
        swap    d5
        or.l    d5,d6
        move.w  q_top,d4
        move.l  back,a3                         ; … A3: the line's start
        move.w  d4,d5
        mulu.w  #SW,d5
        add.l   d5,a3
.line:  move.w  (a1,d4.w*2),d0
        move.w  (a2,d4.w*2),d2
        tst.w   d0
        bpl.s   .l0
        moveq   #0,d0
.l0:    cmp.w   #SW-1,d2
        ble.s   .r0
        move.w  #SW-1,d2
.r0:    sub.w   d0,d2
        bmi.s   .skip
        addq.w  #1,d2
        lea     (a3,d0.w),a0
        bsr     span
.skip:  lea     SW(a3),a3
        addq.w  #1,d4
        cmp.w   q_bottom,d4
        ble.s   .line
.none:  movem.l (sp)+,d0-d7/a0-a3
        rts

; An edge from D0, D1 to D2, D3: its x on each line it crosses, widening that line's ends (span_l, span_r)
edge_spans:
        movem.l d0-d7,-(sp)
        cmp.w   d1,d3
        bge.s   .down
        exg     d0,d2
        exg     d1,d3
.down:  move.w  d2,d4
        sub.w   d0,d4
        ext.l   d4
        swap    d4
        clr.w   d4                              ; D4: x moved, 16.16 …
        move.w  d3,d5
        sub.w   d1,d5                           ; … over D5 lines
        beq.s   .flat
        ext.l   d5
        divs.l  d5,d4                           ; D4: x a line
        bra.s   .walk
.flat:  moveq   #0,d4
.walk:  move.w  d0,d6
        ext.l   d6
        swap    d6
        clr.w   d6
        add.l   #$8000,d6                       ; D6: x, 16.16 (rounded)
.line:  cmp.w   q_top,d1
        blt.s   .next
        cmp.w   q_bottom,d1
        bgt.s   .done
        move.l  d6,d7
        swap    d7
        cmp.w   (a1,d1.w*2),d7
        bge.s   .notl
        move.w  d7,(a1,d1.w*2)
.notl:  cmp.w   (a2,d1.w*2),d7
        ble.s   .notr
        move.w  d7,(a2,d1.w*2)
.notr:  tst.w   d5                              ; (a flat edge: its other end too)
        bne.s   .next
        cmp.w   (a1,d1.w*2),d2
        bge.s   .fl
        move.w  d2,(a1,d1.w*2)
.fl:    cmp.w   (a2,d1.w*2),d2
        ble.s   .done
        move.w  d2,(a2,d1.w*2)
        bra.s   .done
.next:  add.l   d4,d6
        addq.w  #1,d1
        cmp.w   d3,d1
        ble.s   .line
.done:  movem.l (sp)+,d0-d7
        rts

; A rectangle from D0, D1 to D2, D3 (not included) filled with colour D4, cut to the screen, into the back buffer
fill_rect:
        movem.l d0-d7/a0-a1,-(sp)
        tst.w   d0
        bpl.s   .clipl
        moveq   #0,d0
.clipl:     tst.w   d1
        bpl.s   .clipt
        moveq   #0,d1
.clipt:     cmp.w   #SW,d2
        ble.s   .clipr
        move.w  #SW,d2
.clipr:     cmp.w   #SH,d3
        ble.s   .clipb
        move.w  #SH,d3
.clipb:     sub.w   d0,d2                           ; D2: the width
        ble.s   .none
        sub.w   d1,d3                           ; D3: the height
        ble.s   .none
        and.l   #$FF,d4                         ; the colour in all four bytes
        move.l  d4,d5
        lsl.l   #8,d5
        or.l    d5,d4
        move.l  d4,d5
        swap    d5
        or.l    d5,d4
        move.l  back,a0
        mulu.w  #SW,d1
        add.l   d1,a0
        ext.l   d0
        add.l   d0,a0                           ; A0: its top left
        move.l  d4,d6
        subq.w  #1,d3
        move.w  d2,d7                           ; (D7: the width, kept)
.row:   move.l  a0,-(sp)
        move.w  d7,d2
        bsr.s   span
        move.l  (sp)+,a0
        lea     SW(a0),a0
        dbf     d3,.row
.none:  movem.l (sp)+,d0-d7/a0-a1
        rts

; A0 = where, D2 = how many bytes (a word, 1 or more), D6 = the colour in all four bytes: filled, sixteen at a
; time, then four, the last four over some of those before (A0, D2 and D5 changed)
span:   cmp.w   #4,d2
        blt.s   .few
        move.w  d2,d5
        lsr.w   #4,d5
        beq.s   .fours
        subq.w  #1,d5
.line:  move.l  d6,(a0)+
        move.l  d6,(a0)+
        move.l  d6,(a0)+
        move.l  d6,(a0)+
        dbf     d5,.line
        and.w   #15,d2
        beq.s   .done
.fours: move.w  d2,d5
        lsr.w   #2,d5
        beq.s   .last
        subq.w  #1,d5
.four:  move.l  d6,(a0)+
        dbf     d5,.four
.last:  and.w   #3,d2
        beq.s   .done
        move.l  d6,-4(a0,d2.w)
.done:  rts
.few:   subq.w  #1,d2
        bmi.s   .done
.byte:  move.b  d6,(a0)+
        dbf     d2,.byte
        rts

; ════════════════════════════════════════════════════════════════════════
; You, your torch, the creatures and the things
; ════════════════════════════════════════════════════════════════════════

; A controller's left stick moves you any way, as far as it is pushed (a little: slowly, and without a sound), or
; the keys and the d-pad (with Shift: creeping, as quiet); the walls in the way, a door pushed open as you walk into
; it. E (or A) opens the door ahead of you, or shuts it. The torch: aim
you:    movem.l d0-d5/a0,-(sp)
        tst.w   hurt_t
        beq.s   .unhurt
        subq.w  #1,hurt_t
.unhurt:
        clr.w   walking
        tst.w   hidden                          ; in hiding: E (or A) and you are out, nothing else
        beq.s   .free
        tst.w   seek_t
        beq.s   .sought
        subq.w  #1,seek_t
        bne.s   .sought
        bsr     give_up
.sought:
        tst.b   use_new
        beq     .hid
        bsr     come_out
        bra     .hid
.free:
        move.w  INP+INP_PAD+PAD_LX,d0           ; the left stick
        ext.l   d0
        move.w  INP+INP_PAD+PAD_LY,d1
        ext.l   d1
        move.l  d0,d2                           ; how far it is pushed: the longer way + 3/8 of the shorter
        bpl.s   .ax
        neg.l   d2
.ax:    move.l  d1,d3
        bpl.s   .ay
        neg.l   d3
.ay:    cmp.l   d3,d2
        bhs.s   .long
        exg     d2,d3
.long:  mulu.w  #3,d3
        lsr.l   #3,d3
        add.l   d3,d2
        sub.l   #7000,d2                        ; (the middle: none)
        ble.s   .keys
        cmp.l   #21000,d2
        bls.s   .far
        move.l  #21000,d2
.far:   mulu.w  #SPEED,d2                       ; D2: how fast
        divu.w  #21000,d2
        and.l   #$FFFF,d2
        bsr     atan2                           ; which way
        bra.s   .go
.keys:  moveq   #0,d0                           ; the keys, the d-pad
        moveq   #0,d1
        move.b  joy,d2
        btst    #IN_LEFT,d2
        beq.s   .nl
        moveq   #-1,d0
.nl:    btst    #IN_RIGHT,d2
        beq.s   .nr
        moveq   #1,d0
.nr:    btst    #IN_UP,d2
        beq.s   .nu
        moveq   #-1,d1
.nu:    btst    #IN_DOWN,d2
        beq.s   .nd
        moveq   #1,d1
.nd:    move.w  d0,d3
        or.w    d1,d3
        beq     .still
        bsr     atan2
        move.l  #SPEED,d2
        btst    #0,INP+INP_MODS+1               ; (Shift: creeping)
        beq.s   .go
        move.l  #CREEP,d2
.go:    move.w  d0,walk_dir                     ; D0: the way, D2: how fast
        move.w  #1,walking
        move.l  d2,d4
        bsr     sincos
        muls.w  d4,d1
        asr.l   #8,d1
        asr.l   #6,d1
        muls.w  d4,d2
        asr.l   #8,d2
        asr.l   #6,d2
        move.l  d1,d0
        move.l  d2,d1
        lea     px,a0
        moveq   #5,d2
        bsr     move_body
        move.w  walk_dir,d0                     ; a door in the way: pushed open
        moveq   #8,d2
        bsr     cell_ahead
        lea     grid,a0
        cmp.b   #WALL+2,(a0,d0.w)
        bne.s   .nodoor
        bsr     open_door
.nodoor:
        cmp.w   #QUIET,d4                       ; so slow: not a sound
        bls.s   .still
        subq.w  #1,step_t                       ; footsteps, heard
        bgt.s   .act
        move.w  #17,step_t
        moveq   #0,d0
        bsr     sfx
        moveq   #STEP_NOISE,d0
        bsr     noise
        bra.s   .act
.still: move.w  #4,step_t
.act:   tst.w   splinter                        ; the ship's heart, the splinter in your hand: said once
        beq.s   .nocore
        tst.w   put_told
        bne.s   .nocore
        move.w  pdir,d0
        moveq   #14,d2
        bsr     cell_ahead
        lea     grid,a0
        cmp.b   #FT_CORE,(a0,d0.w)
        bne.s   .nocore
        move.w  #1,put_told
        lea     txt_give(pc),a0
        move.l  a0,msg
        move.w  #240,msg_t
.nocore:
        move.w  pdir,d0                         ; the first place to hide in you stand at: said
        tst.w   hide_told
        bne.s   .told
        moveq   #14,d2
        bsr     cell_ahead
        bsr     hides
        bne.s   .told
        move.w  #1,hide_told
        lea     txt_hide(pc),a0
        move.l  a0,msg
        move.w  #240,msg_t
.told:  tst.b   use_new                         ; E or A: the door ahead opened or shut, or into hiding; ahead the
        beq.s   .aim                            ; way the torch points, or else the way you last went
        move.w  pdir,d0
        bsr     use_ahead
        bne.s   .aim
        move.w  walk_dir,d0
        bsr     use_ahead
.aim:   bsr     aim
.hid:   movem.l (sp)+,d0-d5/a0
        rts

; D0 = a way: what is there beside you used, a door opened or shut, a locker or a bunk hidden in → Z clear if
; there was something
use_ahead:
        movem.l d0/d2/a0,-(sp)
        moveq   #14,d2
        bsr     cell_ahead
        lea     grid,a0
        cmp.b   #WALL+2,(a0,d0.w)
        bne.s   .shut
        bsr     open_door
        bra.s   .used
.shut:  cmp.b   #FT_DOORWAY,(a0,d0.w)
        bne.s   .hide
        bsr     close_door
        bra.s   .used
.hide:  cmp.b   #FT_BOX,(a0,d0.w)
        beq.s   .box
        cmp.b   #FT_BOX2,(a0,d0.w)
        bne.s   .nobox
.box:   bsr     use_box
        bra.s   .used
.nobox: cmp.b   #FT_CORE,(a0,d0.w)
        bne.s   .nocore
        tst.w   splinter
        beq.s   .none
        bsr     put_back
        bra.s   .used
.nocore:
        bsr     hides
        bne.s   .none
        bsr     go_in
.used:  movem.l (sp)+,d0/d2/a0
        andi.b  #$FB,ccr
        rts
.none:  movem.l (sp)+,d0/d2/a0
        ori.b   #4,ccr
        rts

; ── The power ───────────────────────────────────────────────────────────

; D0 = a fuse box's cell (in the grid): the fuse put in, or taken out, or it is said that it is gone
use_box:
        movem.l d0-d1/a0-a1,-(sp)
        lea     grid,a0
        cmp.b   #FT_BOX2,(a0,d0.w)
        beq.s   .out
        lea     txt_nofuse(pc),a1
        cmp.w   #1,fuse
        bne.s   .say
        move.b  #FT_BOX2,(a0,d0.w)              ; in: the lamps come on in a moment, and that is heard
        bsr     floor_cell
        move.w  #2,fuse
        move.w  floor_no,fuse_floor
        move.w  #2,power_st
        move.w  #40,power_t
        lea     txt_power(pc),a1
        moveq   #21,d0
        bsr     sfx
        moveq   #POWER_NOISE,d0
        bsr     noise
        bra.s   .said
.out:   move.b  #FT_BOX,(a0,d0.w)
        bsr     floor_cell
        move.w  #1,fuse
        lea     txt_pulled(pc),a1
        moveq   #21,d0
        bsr     sfx
        bra.s   .said
.say:   moveq   #6,d0
        bsr     sfx
.said:  move.l  a1,msg
        move.w  #200,msg_t
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The floor's lamps, on the floor with the fuse in its box: on for five to thirteen seconds, two dips, then out for one
; to two (the power is failing), when all that stood still in the light may move. lights: 1 while they are on, ambient: how
; bright (3 out)
power:  movem.l d0-d1,-(sp)
        cmp.w   #2,fuse
        bne     .none
        move.w  fuse_floor,d0
        cmp.w   floor_no,d0
        bne     .none
        subq.w  #1,power_t
        bgt.s   .same
        bsr     random
        move.w  d0,d1
        addq.w  #1,power_st
        cmp.w   #1,power_st
        beq.s   .dips
        cmp.w   #2,power_st
        beq.s   .out
        clr.w   power_st                        ; on
        and.w   #511,d1
        add.w   #300,d1
        bra.s   .clunk
.dips:  moveq   #44,d1
        moveq   #22,d0
        bra.s   .heard
.out:   and.w   #63,d1
        add.w   #60,d1
.clunk: moveq   #21,d0
.heard: move.w  d1,power_t
        bsr     sfx
.same:  cmp.w   #2,power_st
        beq.s   .none
        moveq   #1,d0
        tst.w   power_st
        beq.s   .set
        move.w  power_t,d1                      ; (the dips: two, slow enough for the eye)
        and.w   #31,d1
        cmp.w   #10,d1
        bhs.s   .set
        moveq   #2,d0
.set:   move.w  d0,ambient
        move.w  #1,lights
        bra.s   .done
.none:  move.w  #3,ambient
        clr.w   lights
.done:  movem.l (sp)+,d0-d1
        rts

; ── Hiding ──────────────────────────────────────────────────────────────

; D0 = a cell (in the grid) → Z set if you can hide in it: a locker, or a bunk (under it)
hides:  movem.l a0,-(sp)
        lea     grid,a0
        cmp.b   #LOCKER,(a0,d0.w)
        beq.s   .yes
        cmp.b   #FT_BED,(a0,d0.w)
        beq.s   .yes
        cmp.b   #FT_BED2,(a0,d0.w)
.yes:   movem.l (sp)+,a0
        rts

; D0 = a locker's or a bunk's cell: into it. The torch is out while you are there, and the creatures do not find you,
; though they look for you about there a while (seek_t); but one so near that it saw you go in (SAW_CELLS) does
go_in:  movem.l d0-d3/a0-a2,-(sp)
        move.w  d0,hide_cell
        move.w  #1,hidden
        move.w  #SEEK_T,seek_t
        clr.w   muzzle_t
        clr.w   tracer_t
        moveq   #0,d3                           ; D3: 1 if one saw you
        lea     flow,a0
        lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d2
.each:  clr.w   CR_SAW(a2)
        tst.w   CR_ON(a2)
        beq.s   .next
        tst.w   CR_KIND(a2)                     ; (the listener is blind)
        bne.s   .next
        tst.w   CR_BACK(a2)
        bne.s   .next
        bsr     its_cell
        cmp.w   #SAW_CELLS,(a0,d1.w*2)
        bhi.s   .next
        move.w  #1,CR_SAW(a2)
        moveq   #1,d3
.next:  lea     CR_SIZE(a2),a2
        dbf     d2,.each
        lea     txt_hidden(pc),a1
        tst.w   d3
        beq.s   .say
        lea     txt_saw(pc),a1
.say:   tst.w   splinter                        ; (no use with that)
        beq.s   .told
        lea     txt_hums(pc),a1
.told:   move.l  a1,msg
        move.w  #150,msg_t
        bsr.s   hide_sound
        movem.l (sp)+,d0-d3/a0-a2
        rts

; Out of hiding, where you stood
come_out:
        movem.l d0/a0,-(sp)
        clr.w   hidden
        clr.w   msg_t
        lea     creature_list,a0
        moveq   #MAX_CREATURES-1,d0
.each:  clr.w   CR_SAW(a0)
        lea     CR_SIZE(a0),a0
        dbf     d0,.each
        move.w  #START_T/2,shot_t
        bsr.s   hide_sound
        movem.l (sp)+,d0/a0
        rts

; a locker's door creaks, a bunk's blankets rustle
hide_sound:
        movem.l d0-d1/a0,-(sp)
        moveq   #18,d0
        lea     grid,a0
        move.w  hide_cell,d1
        tst.b   (a0,d1.w)
        bpl.s   .bed
        moveq   #8,d0
.bed:   bsr     sfx
        moveq   #HIDE_NOISE,d0
        bsr     noise
        movem.l (sp)+,d0-d1/a0
        rts

; The creatures near that have not found you give up, and go
give_up:
        movem.l d0-d2/a0/a2,-(sp)
        lea     flow,a0
        lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d2
.each:  tst.w   CR_ON(a2)
        beq.s   .next
        tst.w   CR_KIND(a2)
        bne.s   .next
        tst.w   CR_SAW(a2)
        bne.s   .next
        bsr     its_cell
        cmp.w   #6,(a0,d1.w*2)
        bhi.s   .next
        move.w  #1,CR_BACK(a2)                  ; (as after a touch: up the way from you)
        move.w  #260,CR_T(a2)
.next:  lea     CR_SIZE(a2),a2
        dbf     d2,.each
        movem.l (sp)+,d0-d2/a0/a2
        rts

; Which way the torch points: the right stick while it is pushed (and where it was let go), the mouse from when it is
; moved until a stick is, or the way you go
aim:    movem.l d0-d4,-(sp)
        move.w  INP+INP_PAD+PAD_RX,d0
        move.w  INP+INP_PAD+PAD_RY,d1
        bsr     pushed
        blo.s   .mouse
        ext.l   d0
        ext.l   d1
        bsr     atan2
        move.w  d0,pdir
        move.w  #1,stick_aim                    ; (kept that way when let go)
        bsr     mouse_left
        bra     .done
.mouse: move.w  INP+INP_MOUSE_X,d0              ; the mouse moved: a little (a nudge of the table) is not enough
        move.w  INP+INP_MOUSE_Y,d1
        move.w  d0,d2
        sub.w   mouse_x,d2
        bpl.s   .mx
        neg.w   d2
.mx:    move.w  d1,d3
        sub.w   mouse_y,d3
        bpl.s   .my
        neg.w   d3
.my:    add.w   d3,d2
        beq.s   .rests
        tst.w   mouse_t
        bne.s   .moved
        cmp.w   #MOUSE_MOVED,d2
        blo.s   .rests
.moved: move.w  d0,mouse_x
        move.w  d1,mouse_y
        move.w  #240,mouse_t
        clr.w   stick_aim
        bra.s   .aims
.rests: tst.w   mouse_t
        beq.s   .walk
        move.w  INP+INP_PAD+PAD_LX,d0           ; at rest, and the left stick pushed: you have the controller
        move.w  INP+INP_PAD+PAD_LY,d1
        bsr     pushed
        blo.s   .rests2
        bsr     mouse_left
        bra.s   .walk
.rests2:
        subq.w  #1,mouse_t
.aims:  move.w  mouse_x,d0
        move.w  mouse_y,d1
        ext.l   d0
        ext.l   d1
        sub.l   #CX,d0
        sub.l   #CY,d1
        move.l  d0,d2
        or.l    d1,d2
        beq.s   .done
        bsr     atan2
        move.w  d0,pdir
        bra.s   .done
.walk:  tst.b   keys_dir                        ; the keys: the stick's aim no longer kept
        beq.s   .kept
        clr.w   stick_aim
.kept:  tst.w   stick_aim
        bne.s   .done
        tst.w   walking                         ; the way you go: turned to, smoothly
        beq.s   .done
        move.w  walk_dir,d0
        sub.w   pdir,d0
        cmp.w   #3000,d0
        ble.s   .lo
        move.w  #3000,d0
.lo:    cmp.w   #-3000,d0
        bge.s   .hi
        move.w  #-3000,d0
.hi:    add.w   d0,pdir
.done:  movem.l (sp)+,d0-d4
        rts

; D0, D1 = a stick's way across and down → carry clear (bhs) if it is pushed
pushed: movem.l d2-d3,-(sp)
        move.w  d0,d2
        bpl.s   .ax
        neg.w   d2
.ax:    move.w  d1,d3
        bpl.s   .ay
        neg.w   d3
.ay:    add.w   d3,d2
        cmp.w   #9000,d2
        movem.l (sp)+,d2-d3
        rts

; The mouse no longer aims, from where it is now
mouse_left:
        clr.w   mouse_t
        move.w  INP+INP_MOUSE_X,mouse_x
        move.w  INP+INP_MOUSE_Y,mouse_y
        rts

; A0 = a body's place (x.l, y.l, 1/256 pixels), D0, D1 = its move, D2 = its size from its middle (pixels):
; moved across, then down, each only if the walls let it (so it slides along them)
move_body:
        movem.l d3-d5,-(sp)
        move.l  (a0),d3
        add.l   d0,d3
        move.l  4(a0),d4
        bsr.s   fits
        bne.s   .noacross
        move.l  d3,(a0)
.noacross:
        move.l  (a0),d3
        move.l  4(a0),d4
        add.l   d1,d4
        bsr.s   fits
        bne.s   .nodown
        move.l  d4,4(a0)
.nodown:
        movem.l (sp)+,d3-d5
        rts

; D3, D4 = a place (1/256 pixels), D2 = a size → Z set if a body there that size touches no wall, nor furniture
fits:   movem.l d0-d1/d5-d6/a1,-(sp)
        lea     grid,a1
        move.l  d3,d5
        asr.l   #8,d5
        move.l  d4,d6
        asr.l   #8,d6
        moveq   #3,d0                           ; its four corners
.corner:
        move.l  d5,d1
        btst    #0,d0
        beq.s   .xl
        add.l   d2,d1
        bra.s   .xd
.xl:    sub.l   d2,d1
.xd:    asr.l   #4,d1
        move.l  d6,-(sp)
        btst    #1,d0
        beq.s   .yu
        add.l   d2,d6
        bra.s   .yd
.yu:    sub.l   d2,d6
.yd:    asr.l   #4,d6
        lsl.l   #MAP_SH,d6
        add.l   d6,d1
        move.l  (sp)+,d6
        cmp.b   #FT_SOLID,(a1,d1.l)
        bhs.s   .wall
        dbf     d0,.corner
        movem.l (sp)+,d0-d1/d5-d6/a1
        ori.b   #4,ccr
        rts
.wall:  movem.l (sp)+,d0-d1/d5-d6/a1
        andi.b  #$FB,ccr
        rts

; The torch: F (or the right mouse button, the right shoulder) turns it off and on; on, it uses its battery, and
; low it flickers
torch:  movem.l d0/a0,-(sp)
        tst.w   hidden                          ; (in hiding it is out, and uses nothing)
        beq.s   .out
        clr.w   flicker
        bra     .done
.out:   btst    #IN_TORCH,joy_new
        beq.s   .on
        eor.w   #1,torch_on
        moveq   #2,d0
        bsr     sfx
.on:    clr.w   flicker
        tst.w   torch_on
        beq.s   .done
        tst.w   battery
        beq.s   .done
        moveq   #0,d0                           ; (the operator's: never, slowly, as it comes, fast)
        move.b  opts+OPT_DRAIN,d0
        beq.s   .low
        subq.w  #1,drain_t
        bgt.s   .low
        lea     drains(pc),a0
        move.b  (a0,d0.w),d0
        move.w  d0,drain_t
        subq.w  #1,battery
.low:   tst.w   splinter                        ; the listener near, after the splinter: the light shivers
        beq.s   .steady
        cmp.w   #7,chase_d
        bhs.s   .steady
        bsr     random
        and.w   #7,d0
        bne.s   .steady
        move.w  #1,flicker
        bra.s   .done
.steady:
        cmp.w   #LOW,battery
        bhs.s   .done
        bsr     random                          ; the lower, the more often a flicker
        and.w   #$FF,d0
        add.w   battery,d0
        cmp.w   #LOW+20,d0
        bhs.s   .done
        move.w  #1,flicker
.done:  movem.l (sp)+,d0/a0
        rts

; A shot (Space, the left mouse button, the right trigger), the way the torch points, if there is a bullet: the
; first creature on its line before the wall that way is hit: knocked back, and dead when it has had as many as the
; operator says (two), its blood left on the floor. The flash lights the room a moment, the trace is drawn. Empty:
; a click
shoot:  movem.l d0-d7/a0-a3,-(sp)
        tst.w   muzzle_t                        ; the flash fading (its table made anew at the end)
        beq.s   .flashed
        subq.w  #1,muzzle_t
        bne.s   .flashed
        move.w  #-1,cone_b
.flashed:
        tst.w   tracer_t
        beq.s   .traced
        subq.w  #1,tracer_t
.traced:
        tst.w   shot_t
        beq.s   .ready
        subq.w  #1,shot_t
        bra     .done
.ready: tst.w   hidden
        bne     .done
        btst    #IN_SHOOT,joy
        beq     .done
        clr.w   map_open                        ; (the map away)
        move.w  #SHOT_T,shot_t
        tst.w   ammo
        bne.s   .loaded
        moveq   #11,d0                          ; empty
        bsr     sfx
        bra     .done
.loaded:
        subq.w  #1,ammo
        moveq   #10,d0
        bsr     sfx
        moveq   #SHOT_NOISE,d0
        bsr     noise
        move.w  #4,muzzle_t
        move.w  #-1,cone_b
        move.w  pdir,d0                         ; D6, D7: the shot's way (· 16384)
        bsr     sincos
        move.l  d1,d6
        move.l  d2,d7
        move.w  pdir,d0                         ; D5: how far it goes, to the wall that way
        lsr.w   #8,d0
        lea     hit,a0
        moveq   #0,d5
        move.w  (a0,d0.w*2),d5
        sub.l   a2,a2                           ; A2: the creature hit, none yet
        lea     creature_list,a1
        moveq   #MAX_CREATURES-1,d4
.each:  tst.w   CR_ON(a1)
        beq.s   .next
        move.l  CR_X(a1),d0                     ; where it is from you, pixels
        sub.l   px,d0
        asr.l   #8,d0
        move.l  CR_Y(a1),d1
        sub.l   py,d1
        asr.l   #8,d1
        move.l  d0,d2                           ; how far along the shot's line …
        muls.w  d6,d2
        move.l  d1,d3
        muls.w  d7,d3
        add.l   d3,d2
        asr.l   #8,d2
        asr.l   #6,d2
        ble.s   .next                           ; (behind you)
        cmp.l   d5,d2
        bhs.s   .next                           ; (past the wall, or the one already hit)
        muls.w  d7,d0                           ; … and how far off it
        muls.w  d6,d1
        sub.l   d1,d0
        bpl.s   .off
        neg.l   d0
.off:   asr.l   #8,d0
        asr.l   #6,d0
        cmp.l   #SHOT_REACH,d0
        bhi.s   .next
        move.l  d2,d5                           ; the nearest so far
        move.l  a1,a2
.next:  lea     CR_SIZE(a1),a1
        dbf     d4,.each
        sub.l   a3,a3                           ; A3: a tank in the way before that (what is behind it is safe)
        lea     lamp_list,a1
        move.w  lamp_n,d4
        beq.s   .aimed
        subq.w  #1,d4
.tank:  tst.w   4(a1)                           ; (not a console)
        bne.s   .notank
        moveq   #0,d0
        move.w  (a1),d0
        move.l  px,d1
        asr.l   #8,d1
        sub.l   d1,d0
        moveq   #0,d1
        move.w  2(a1),d1
        move.l  py,d2
        asr.l   #8,d2
        sub.l   d2,d1
        move.l  d0,d2                           ; how far along the line …
        muls.w  d6,d2
        move.l  d1,d3
        muls.w  d7,d3
        add.l   d3,d2
        asr.l   #8,d2
        asr.l   #6,d2
        ble.s   .notank
        subq.l  #6,d2                           ; (to its glass)
        bpl.s   .before
        moveq   #0,d2
.before:
        cmp.l   d5,d2
        bhs.s   .notank
        muls.w  d7,d0                           ; … and how far off it
        muls.w  d6,d1
        sub.l   d1,d0
        bpl.s   .aside
        neg.l   d0
.aside: asr.l   #8,d0
        asr.l   #6,d0
        cmp.l   #7,d0
        bhi.s   .notank
        move.l  d2,d5
        sub.l   a2,a2
        move.l  a1,a3
.notank:
        addq.l  #LAMP_SIZE,a1
        dbf     d4,.tank
.aimed:
        move.l  d6,d0                           ; the trace: to the wall, or the creature
        muls.w  d5,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.w   #CX,d0
        move.w  d0,tracer_x
        move.l  d7,d0
        muls.w  d5,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.w   #CY,d0
        move.w  d0,tracer_y
        move.w  #3,tracer_t
        move.l  a3,d0
        beq.s   .whole
        bsr     break_tank
        bra     .done
.whole: move.l  a2,d0
        beq     .done
        clr.w   CR_HEARD(a2)                    ; (one that drank does no longer)
        subq.w  #1,CR_HP(a2)                    ; hit
        bgt     .hurt
        tst.w   CR_KIND(a2)
        beq.s   .dies
        tst.w   splinter
        beq.s   .dies
        move.w  #DOWN_T,CR_ASLEEP(a2)           ; (the listener, after the splinter: down, and up again)
        move.w  #2,CR_HP(a2)
        bsr     splat
        moveq   #12,d0
        bsr     sfx
        bra     .done
.dies:  clr.w   CR_ON(a2)                       ; dead: its blood where it was
        bsr     splat
        moveq   #13,d0
        bsr     sfx
        bra.s   .done
.hurt:  move.l  d6,d0                           ; knocked back along the shot (a pixel a step), made to
        asr.l   #6,d0                           ; back off
        move.l  d7,d1
        asr.l   #6,d1
        move.l  a2,a0
        moveq   #4,d2
        moveq   #11,d3
.push:  bsr     move_body
        dbf     d3,.push
        move.w  #1,CR_BACK(a2)
        move.w  #60,CR_T(a2)
        moveq   #12,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; A3 = a tank in lamp_list: to pieces. Its light goes out, its liquid and its glass run out on the floor, loud; what slept in
; it is on the floor beside it, and wakes in a while (one shot is enough until it has); the others come to drink
break_tank:
        movem.l d0-d7/a0-a3,-(sp)
        moveq   #0,d0
        move.w  (a3),d0
        move.l  d0,d1
        lsl.l   #8,d1
        move.l  d1,gush_x
        lsr.w   #4,d0
        moveq   #0,d1
        move.w  2(a3),d1
        move.l  d1,d2
        lsl.l   #8,d2
        move.l  d2,gush_y
        lsr.w   #4,d1
        lsl.w   #MAP_SH,d1
        add.w   d1,d0
        move.w  d0,d7                           ; D7: its cell
        lea     grid,a0
        move.b  #FT_TANK2,(a0,d0.w)
        bsr     floor_cell
        bsr     find_lamps
        lea     gush_x,a2                       ; the floor round it
        lea     .round(pc),a1
        moveq   #7,d3
        move.w  #(C_SLIME<<8)|C_TEETH,d5
.gush:  move.b  (a1)+,d0
        ext.w   d0
        ext.l   d0
        lsl.l   #8,d0
        move.b  (a1)+,d1
        ext.w   d1
        ext.l   d1
        lsl.l   #8,d1
        add.l   d0,gush_x
        add.l   d1,gush_y
        moveq   #15,d4
        bsr     spatter
        sub.l   d0,gush_x
        sub.l   d1,gush_y
        move.w  #(C_SLIME<<8)|C_BATDARK,d5
        dbf     d3,.gush
        moveq   #16,d0                          ; the glass, its ring, and the liquid
        bsr     sfx
        moveq   #17,d0
        bsr     sfx
        moveq   #19,d0
        bsr     sfx
        move.w  #1,calls
        moveq   #TANK_NOISE,d0
        move.w  d7,d1
        bsr     noise_at
        clr.w   calls
        moveq   #DRINK,d0
        bsr     drink_at
        lea     creature_list,a2                ; a place for one more
        moveq   #MAX_CREATURES-1,d2
.slot:  tst.w   CR_ON(a2)
        bne.s   .taken
        tst.w   CR_KIND(a2)                     ; (the listener's is kept: it may get up)
        beq.s   .free
.taken: lea     CR_SIZE(a2),a2
        dbf     d2,.slot
        bra     .done
.free:  lea     .steps(pc),a1                   ; on the floor beside the tank
        moveq   #3,d2
        lea     grid,a0
.side:  move.w  d7,d3
        add.w   (a1)+,d3
        cmp.b   #FT_SOLID,(a0,d3.w)
        blo.s   .there
        dbf     d2,.side
        bra.s   .done
.there: move.l  a2,a0
        moveq   #(CR_SIZE/2)-1,d0
.none:  clr.w   (a0)+
        dbf     d0,.none
        moveq   #0,d0
        move.w  d3,d0
        and.w   #MAP_W-1,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        lsl.l   #8,d0
        move.l  d0,CR_X(a2)
        moveq   #0,d0
        move.w  d3,d0
        lsr.w   #MAP_SH,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        lsl.l   #8,d0
        move.l  d0,CR_Y(a2)
        bsr     random
        move.w  d0,CR_DIR(a2)
        move.w  #1,CR_ON(a2)
        move.w  #1,CR_HP(a2)
        move.w  #3,CR_LEVEL(a2)
        move.w  #WAKE_T,CR_ASLEEP(a2)
        lea     txt_asleep(pc),a0
        move.l  a0,msg
        move.w  #150,msg_t
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
.steps: dc.w    MAP_W,1,-1,-MAP_W
.round: dc.b    0,0,9,2,-8,4,3,9,-3,-9,8,-7,-9,-5,11,9
        even

; The ship's heart, heard the louder the nearer you are
ship_hum:
        movem.l d0-d3,-(sp)
        moveq   #0,d3                           ; D3: how loud, percent
        cmp.w   #ST_PLAY,state
        bne     .vol
        tst.b   opts+OPT_HUM
        beq     .vol
        move.w  core_cell,d0
        beq.s   .set                            ; (not on this floor)
        moveq   #0,d1
        move.w  d0,d1
        lsr.w   #MAP_SH,d1
        lsl.w   #4,d1
        addq.w  #CELL/2,d1
        and.l   #MAP_W-1,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        move.l  px,d2
        asr.l   #8,d2
        sub.l   d2,d0
        bpl.s   .ax
        neg.l   d0
.ax:    move.l  py,d2
        asr.l   #8,d2
        sub.l   d2,d1
        bpl.s   .ay
        neg.l   d1
.ay:    cmp.l   d1,d0
        bhs.s   .longer
        exg     d0,d1
.longer:
        lsr.l   #1,d1
        add.l   d1,d0
        move.l  #300,d3
        sub.l   d0,d3
        bpl.s   .near
        moveq   #0,d3
.near:  lsr.l   #3,d3
.set:   tst.w   splinter                        ; (the splinter hums in your hand)
        beq.s   .vol
        cmp.w   #14,d3
        bhs.s   .vol
        moveq   #14,d3
.vol:   swap    d3
        clr.w   d3
        move.l  d3,AUD+(V_SHIP*AUD_VOICE)+AUD_VOLUME
        movem.l (sp)+,d0-d3
        rts

; A bottle (Q, X, the left trigger, the middle mouse button) thrown the way the torch points, over the furniture, to the
; mouse's cross while it aims and else THROW_REACH, or to the wall: smashed there, its glass left on the floor and
; heard from there, so the listener goes there and not to you
throw:  movem.l d0-d5/a0-a2,-(sp)
        tst.w   bottle_t
        bne     .flying
        tst.w   hidden
        bne     .done
        tst.b   throw_new
        beq     .done
        clr.w   map_open
        tst.w   bottles
        bne.s   .some
        moveq   #11,d0                          ; none
        bsr     sfx
        bra     .done
.some:  subq.w  #1,bottles
        move.w  #THROW_REACH,d5                 ; D5: how far
        tst.w   mouse_t
        beq.s   .far
        move.w  mouse_x,d0                      ; the cross: the longer way + 3/8 of the shorter
        sub.w   #CX,d0
        bpl.s   .ax
        neg.w   d0
.ax:    move.w  mouse_y,d1
        sub.w   #CY,d1
        bpl.s   .ay
        neg.w   d1
.ay:    cmp.w   d1,d0
        bhs.s   .longer
        exg     d0,d1
.longer:
        mulu.w  #3,d1
        lsr.w   #3,d1
        add.w   d1,d0
        cmp.w   d5,d0
        bhs.s   .far
        move.w  d0,d5
.far:   lsr.w   #THROW_SH,d5                    ; … in frames
        addq.w  #1,d5
        move.w  d5,bottle_t
        move.w  d5,bottle_n
        move.w  pdir,d0
        bsr     sincos
        asr.l   #6-THROW_SH,d1                  ; (·16384 → 1/256 pixels a frame)
        asr.l   #6-THROW_SH,d2
        move.l  d1,bottle_dx
        move.l  d2,bottle_dy
        move.l  px,bottle_x
        move.l  py,bottle_y
        moveq   #15,d0
        bsr     sfx
        bra     .done
.flying:
        move.l  bottle_x,d0                     ; on, if there is no wall
        add.l   bottle_dx,d0
        move.l  bottle_y,d1
        add.l   bottle_dy,d1
        bsr     cell_of
        lea     grid,a0
        tst.b   (a0,d2.w)
        bmi.s   .smash
        move.l  d0,bottle_x
        move.l  d1,bottle_y
        subq.w  #1,bottle_t
        bne     .done
.smash: clr.w   bottle_t
        lea     bottle_x,a2                     ; (a place as a creature's: x, y)
        move.w  #(C_HATCH1<<8)|C_BAT,d5
        moveq   #27,d4
        bsr     spatter
        moveq   #16,d0                          ; heard from there: the glass, and its ring
        bsr     sfx
        moveq   #17,d0
        bsr     sfx
        move.l  bottle_x,d0
        sub.l   px,d0
        asr.l   #8,d0
        bsr     pan_of
        move.l  d0,AUD+(30*AUD_VOICE)+AUD_PAN
        move.l  d0,AUD+(26*AUD_VOICE)+AUD_PAN
        move.l  bottle_x,d0
        move.l  bottle_y,d1
        bsr     cell_of
        move.w  d2,d1
        move.w  #1,calls
        moveq   #BOTTLE_NOISE,d0
        bsr     noise_at
        clr.w   calls
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts

; D0, D1 = a place (1/256 pixels) → D2 = its cell (in the grid)
cell_of:
        movem.l d0-d1,-(sp)
        asr.l   #8,d0
        asr.l   #4,d0
        asr.l   #8,d1
        asr.l   #4,d1
        lsl.w   #MAP_SH,d1
        add.w   d0,d1
        moveq   #0,d2
        move.w  d1,d2
        movem.l (sp)+,d0-d1
        rts

; D0 = how far to your right something is (pixels) → D0 = its AUD_PAN: from 80 pixels away and on all the way there
pan_of: cmp.l   #80,d0
        ble.s   .r
        moveq   #80,d0
.r:     cmp.l   #-80,d0
        bge.s   .pan
        moveq   #-80,d0
.pan:   muls.w  #5,d0
        asr.l   #2,d0
        swap    d0
        clr.w   d0
        rts

; A2 = a creature: its blood spattered on the floor where it is
splat:  movem.l d4-d5,-(sp)
        moveq   #59,d4
        move.w  #(C_BLOOD0<<8)|C_BLOOD1,d5
        tst.w   CR_KIND(a2)                     ; (red in the listener; the others have something else)
        bne.s   .red
        move.w  #(C_SLIME<<8)|C_BATDARK,d5
.red:   bsr.s   spatter
        movem.l (sp)+,d4-d5
        rts

; A2 = a place (x.l, y.l, 1/256 pixels), D4 = how many drops − 1, D5 = their two colours (a byte each): spattered on the
; floor there (into the floor's picture, so they stay)
spatter:
        movem.l d0-d5/a0,-(sp)
.drop:  bsr     random                          ; a drop: within 5 pixels, more of them near the middle
        move.w  d0,d3
        and.w   #7,d0
        move.w  d3,d1
        lsr.w   #3,d1
        and.w   #3,d1
        sub.w   d1,d0
        subq.w  #2,d0
        lsr.w   #5,d3
        and.w   #7,d3
        lsr.w   #5,d1
        and.w   #3,d1
        sub.w   d1,d3
        subq.w  #2,d3
        move.l  CR_X(a2),d1
        asr.l   #8,d1
        add.w   d0,d1
        move.l  CR_Y(a2),d2
        asr.l   #8,d2
        add.w   d3,d2
        and.l   #$FFFF,d2
        moveq   #10,d0
        lsl.l   d0,d2                           ; × FLOOR_W
        and.l   #$FFFF,d1
        add.l   d1,d2
        move.l  floor_now,a0
        move.w  d5,d0
        btst    #0,d4
        bne.s   .dark
        lsr.w   #8,d0
.dark:  tst.b   (a0,d2.l)                       ; (not on the walls' void, colour 0)
        beq.s   .skip
        move.b  d0,(a0,d2.l)
.skip:  dbf     d4,.drop
        movem.l (sp)+,d0-d5/a0
        rts

; The shot's trace, from you to where it stopped, a few frames, bright over the darkness
draw_tracer:
        movem.l d0-d7/a0,-(sp)
        tst.w   tracer_t
        beq    .done
        move.w  tracer_x,d2                     ; from the middle: D6, D7 x and y 16.16, D5 steps
        sub.w   #CX,d2
        move.w  tracer_y,d3
        sub.w   #CY,d3
        move.w  d2,d0
        bpl.s   .ax
        neg.w   d0
.ax:    move.w  d3,d1
        bpl.s   .ay
        neg.w   d1
.ay:    cmp.w   d1,d0
        bhs.s   .steps
        move.w  d1,d0
.steps: move.w  d0,d5
        beq.s   .done
        ext.l   d2
        swap    d2
        clr.w   d2
        divs.l  d5,d2                           ; x a step …
        ext.l   d3
        swap    d3
        clr.w   d3
        divs.l  d5,d3                           ; … y a step
        move.l  #(CX<<16)+$8000,d6
        move.l  #(CY<<16)+$8000,d7
        move.l  back,a0
        subq.w  #1,d5
        moveq   #0,d4
.dot:   add.l   d2,d6
        add.l   d3,d7
        addq.w  #1,d4                           ; (not over you: from 9 pixels out)
        cmp.w   #8,d4
        bls.s   .plot
        move.l  d6,d0
        swap    d0
        move.l  d7,d1
        swap    d1
        cmp.w   #SW,d0
        bhs.s   .off
        cmp.w   #SH,d1
        bhs.s   .off
        mulu.w  #SW,d1
        add.w   d0,d1
        and.l   #$FFFF,d1
        move.b  #C_YELLOW,(a0,d1.l)
.off:
.plot:  dbf     d5,.dot
.done:  movem.l (sp)+,d0-d7/a0
        rts

drains: dc.b    0,DRAIN*2,DRAIN,DRAIN/2         ; frames a thousandth of the battery lasts
        even

; The creatures: in the light (bright or dim, and seen) each stands still; in the dark it hunts you down the way
; round the walls (flow) when it is near enough, else wanders; one that touches you hurts you and backs off. The
; listener is blind: the light is nothing to it and it does not know where you are, but it goes to what it hears
; (noise) and waits there a while
creatures:
        movem.l d0-d7/a0-a3,-(sp)
        bsr     ship_hum
        bsr     come_after
        bsr     build_flow
        lea     creature_list,a2
        moveq   #MAX_CREATURES-1,d7
.each:  tst.w   CR_ON(a2)
        beq     .next
        move.l  CR_X(a2),d0                     ; the light where it is
        sub.l   px,d0
        asr.l   #8,d0
        move.l  CR_Y(a2),d1
        sub.l   py,d1
        asr.l   #8,d1
        move.l  d0,d4
        move.l  d1,d5
        bsr     light_at
        move.w  d0,CR_LEVEL(a2)
        tst.w   CR_ASLEEP(a2)                   ; one out of a tank: not awake yet
        beq.s   .awake
        subq.w  #1,CR_ASLEEP(a2)
        bne     .next
        bsr     its_shots
        move.w  #1,CR_SEEN(a2)
        moveq   #5,d0
        tst.w   CR_KIND(a2)
        beq.s   .cries
        moveq   #14,d0
.cries: bsr     sfx
        bra     .next
.awake: tst.w   CR_KIND(a2)                     ; (the listener: the light does not hold it)
        bne.s   .dark
        tst.b   opts+OPT_FREEZE                 ; in the torch's beam: still (if the operator lets it)
        beq.s   .dark
        tst.w   lights                          ; (and wherever it is while the floor's lamps are on)
        bne     .lit
        tst.w   in_beam
        beq.s   .dark
        cmp.w   #ST_PLAY,state                  ; seen near for the first time: its scream
        bne.s   .lit
        tst.w   CR_SEEN(a2)
        bne.s   .lit
        cmp.w   #90,d1
        bhs.s   .lit
        move.w  #1,CR_SEEN(a2)
        moveq   #5,d0
        bsr     sfx
.lit:   bra     .touch                          ; in the light: still
.dark:  bsr     its_cell                        ; D1: its cell
        lea     flow,a0
        tst.w   CR_BACK(a2)
        beq.s   .forward
        subq.w  #1,CR_T(a2)                     ; backing off after a touch: up the way, slowly
        bgt.s   .back
        clr.w   CR_BACK(a2)
.back:  move.w  #CR_WANDER,d6
        bsr     pace
        bsr     uphill
        bra     .towards
.forward:
        cmp.w   #ST_PLAY,state
        bne     .wander
        tst.w   CR_HEARD(a2)                    ; the listener: to what it heard, by its own map of the way; the
        beq.s   .unlured                        ; others so to a tank that leaks
        subq.w  #1,CR_HEARD(a2)
        bne.s   .hears
        move.w  #-1,chase_cell                  ; (then after you again)
.hears: bsr     its_ears
        move.l  a3,a0
        move.w  (a0,d1.w*2),d0
        beq     .touch                          ; there: it stands and listens
        cmp.w   #$FFFF,d0
        beq     .wander
        move.w  #LS_SPEED,d6
        tst.w   CR_KIND(a2)
        bne.s   .go_there
        move.w  #CR_SPEED,d6
        cmp.w   #1,d0                           ; (beside it: they drink)
        bls     .touch
.go_there:
        bsr     pace
        bsr     downhill
        bra     .towards
.unlured:
        tst.w   CR_KIND(a2)
        beq     .sees
        tst.w   splinter                        ; the listener: after the splinter in your hand, hidden or not
        beq     .wander
        cmp.b   #3,opts+OPT_EARS                ; (deaf: the operator's)
        beq     .wander
        move.w  #1,CR_SAW(a2)
        bsr     its_ears
        move.l  a3,a0
        bsr     chase_map
        move.w  (a0,d1.w*2),d0
        move.w  d0,chase_d
        cmp.w   #$FFFF,d0
        beq     .wander
        move.w  #LS_CHASE,d6
        bsr     pace
        tst.w   d0
        bne.s   .after
        move.l  px,d2
        move.l  py,d3
        bra     .towards
.after: bsr     downhill
        bsr     knock
        bne     .touch
        bra     .towards
.sees:  move.w  (a0,d1.w*2),d0
        cmp.w   hunt_cells,d0
        bhs.s   .wander
        tst.w   hidden                          ; hidden: one that did not see where goes about there, and waits, then
        beq.s   .knows                          ; gives up (give_up)
        tst.w   CR_SAW(a2)
        bne.s   .knows
        tst.w   seek_t
        beq.s   .wander
        cmp.w   #1,d0
        bls     .touch
.knows: tst.w   d0                              ; in your cell: straight at you
        bne.s   .down
        move.l  px,d2
        move.l  py,d3
        move.w  #CR_SPEED,d6
        bsr     pace
        bra     .towards
.down:  move.w  #CR_SPEED,d6                    ; hunting: down the way to you
        bsr     pace
        bsr     downhill
        bra.s   .towards
.wander:
        tst.w   CR_KIND(a2)                     ; one that has lost your way, at a shut door with you behind it:
        bne.s   .roam                           ; it stays there and scratches
        cmp.w   #ST_PLAY,state
        bne.s   .roam
        bsr     scratch
        bne     .touch
.roam:  subq.w  #1,CR_T(a2)                     ; wandering: a new way now and then
        bgt.s   .same
        bsr     random
        move.w  d0,CR_DIR(a2)
        bsr     random
        and.w   #63,d0
        add.w   #50,d0
        move.w  d0,CR_T(a2)
.same:  move.w  #CR_WANDER,d6
        bsr     pace
        move.w  CR_DIR(a2),d0
        bsr     sincos
        muls.w  d6,d1
        asr.l   #8,d1
        asr.l   #6,d1
        muls.w  d6,d2
        asr.l   #8,d2
        asr.l   #6,d2
        move.l  d1,d0
        move.l  d2,d1
        move.l  a2,a0
        moveq   #4,d2
        move.l  CR_X(a2),d3
        move.l  CR_Y(a2),d4
        bsr     move_body
        cmp.l   CR_X(a2),d3                     ; stopped by a wall: another way soon
        bne.s   .walked
        cmp.l   CR_Y(a2),d4
        bne.s   .walked
        move.w  #1,CR_T(a2)
.walked:
        bra.s   .stepped
; D2, D3 = where to (1/256 pixels), D6 = how fast: it turns that way and goes
.towards:
        move.l  d2,d0
        sub.l   CR_X(a2),d0
        move.l  d3,d1
        sub.l   CR_Y(a2),d1
        move.l  d0,d2
        or.l    d1,d2
        beq.s   .stepped
        bsr     atan2
        move.w  d0,CR_DIR(a2)
        bsr     sincos
        muls.w  d6,d1
        asr.l   #8,d1
        asr.l   #6,d1
        muls.w  d6,d2
        asr.l   #8,d2
        asr.l   #6,d2
        move.l  d1,d0
        move.l  d2,d1
        move.l  a2,a0
        moveq   #4,d2
        bsr     move_body
.go:
.stepped:
        addq.w  #1,CR_STEP(a2)
        bsr     its_step
.touch: cmp.w   #ST_PLAY,state                  ; touching you?
        bne     .next
        tst.w   hurt_t
        bne     .next
        tst.b   opts+OPT_GOD                    ; (nothing hurts you: the operator's)
        bne     .next
        tst.w   hidden                          ; (hidden: only one that saw where)
        beq.s   .found
        tst.w   CR_SAW(a2)
        beq.s   .next
.found:
        move.l  CR_X(a2),d0
        sub.l   px,d0
        asr.l   #8,d0
        bpl.s   .tx
        neg.l   d0
.tx:    cmp.l   #10,d0
        bge.s   .next
        move.l  CR_Y(a2),d0
        sub.l   py,d0
        asr.l   #8,d0
        bpl.s   .ty
        neg.l   d0
.ty:    cmp.l   #10,d0
        bge.s   .next
        tst.w   hidden                          ; hurt, and dragged out
        beq.s   .hurt
        bsr     come_out
.hurt:  clr.w   map_open                        ; (it drops the map from your hand)
        subq.w  #1,health
        move.w  #HURT_T,hurt_t
        move.w  #1,CR_BACK(a2)
        move.w  #150,CR_T(a2)
        tst.w   CR_KIND(a2)                     ; (the listener after the splinter: not for long)
        beq.s   .backs
        tst.w   splinter
        beq.s   .backs
        move.w  #55,CR_T(a2)
.backs:
        moveq   #4,d0
        bsr     sfx
        move.w  #24,flash_t
.next:  lea     CR_SIZE(a2),a2
        dbf     d7,.each
        movem.l (sp)+,d0-d7/a0-a3
        rts

; A2 = a creature that has moved, D7 = its number: its steps heard, from the side it is on, fainter and duller the
; farther off (200 pixels: not at all): a creature's legs pattering, the listener's feet slow and heavy
; A2 = a creature that does not know the way to you: beside a shut door, and you near behind it (and not hidden),
; it stays and scratches at the door, heard now and then from its side → NE; else EQ
scratch:
        movem.l d1-d3/a0,-(sp)
        moveq   #0,d0
        bsr     its_cell                        ; D1: its cell
        lea     grid,a0
        cmp.b   #WALL+2,-1(a0,d1.w)             ; a door beside it, shut
        beq.s   .door
        cmp.b   #WALL+2,1(a0,d1.w)
        beq.s   .door
        cmp.b   #WALL+2,-MAP_W(a0,d1.w)
        beq.s   .door
        cmp.b   #WALL+2,MAP_W(a0,d1.w)
        bne     .done
.door:  tst.w   hidden
        bne     .done
        move.w  d1,d2                           ; you near
        and.w   #MAP_W-1,d2
        sub.w   pcx,d2
        bpl.s   .across
        neg.w   d2
.across:     move.w  d1,d3
        lsr.w   #MAP_SH,d3
        sub.w   pcy,d3
        bpl.s   .down
        neg.w   d3
.down:     add.w   d3,d2
        cmp.w   #SCRATCH_CELLS,d2
        bhi     .done
        moveq   #1,d0
        move.l  a2,d2                           ; its claws now and then, each its own time
        lsr.l   #5,d2
        mulu.w  #13,d2
        add.l   frame,d2
        and.w   #31,d2
        bne.s   .done
        move.l  d0,-(sp)
        moveq   #23,d0
        bsr     sfx
        move.l  CR_X(a2),d0                     ; from its side
        sub.l   px,d0
        asr.l   #8,d0
        bsr     pan_of
        move.l  d0,AUD+(29*AUD_VOICE)+AUD_PAN
        tst.w   scratch_told
        bne.s   .told
        move.w  #1,scratch_told
        lea     txt_scratch(pc),a0
        move.l  a0,msg
        move.w  #180,msg_t
.told:  move.l  (sp)+,d0
.done:  movem.l (sp)+,d1-d3/a0
        tst.w   d0
        rts

its_step:
        movem.l d0-d4/a0,-(sp)
        cmp.w   #ST_PLAY,state
        bne     .done
        moveq   #7,d4                           ; a step every so many frames
        tst.w   CR_KIND(a2)
        beq.s   .often
        moveq   #23,d4
.often: move.w  CR_STEP(a2),d0
        and.w   d4,d0
        bne     .done
        move.l  CR_X(a2),d0                     ; D0: to your right, D3: how far off
        sub.l   px,d0
        asr.l   #8,d0
        move.l  d0,d2
        bpl.s   .ax
        neg.l   d2
.ax:    move.l  CR_Y(a2),d3
        sub.l   py,d3
        asr.l   #8,d3
        bpl.s   .ay
        neg.l   d3
.ay:    cmp.l   d3,d2
        bls.s   .long
        exg     d2,d3
.long:  mulu.w  #3,d2
        lsr.l   #3,d2
        add.l   d2,d3
        move.l  #200,d2
        sub.l   d3,d2                           ; D2: how near, 1–200
        ble     .done
        moveq   #0,d3
        move.w  d7,d3
        add.w   #V_STEPS,d3
        mulu.w  #AUD_VOICE,d3
        lea     AUD,a0
        add.l   d3,a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        bsr     pan_of                          ; from the side it is on
        move.l  d0,AUD_PAN(a0)
        move.w  d2,d3                           ; duller the farther
        lsl.w   #4,d3
        add.w   #400,d3
        swap    d3
        clr.w   d3
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  d3,AUD_CUTOFF(a0)
        clr.l   AUD_RESONANCE(a0)
        clr.l   AUD_ATTACK(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #40<<16,AUD_REVERB_SEND(a0)
        tst.w   CR_KIND(a2)
        bne.s   .heavy
        mulu.w  #5243,d2                        ; (to 16 %, 16.16)
        move.l  #98<<16,AUD_PITCH(a0)
        move.l  #22<<16,AUD_DECAY(a0)
        bra.s   .play
.heavy: mulu.w  #19661,d2                       ; (to 60 %)
        move.l  #52<<16,AUD_PITCH(a0)
        move.l  #150<<16,AUD_DECAY(a0)
.play:  move.l  d2,AUD_VOLUME(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
.done:  movem.l (sp)+,d0-d4/a0
        rts

; D6 = a creature's speed → D6 as the operator's 50 – 200 %
pace:   movem.l d0,-(sp)
        moveq   #0,d0
        move.b  opts+OPT_SPEED,d0
        mulu.w  #25,d0
        add.w   #50,d0
        mulu.w  d0,d6
        divu.w  #100,d6
        movem.l (sp)+,d0
        rts

; D1 = a creature's cell, A0 = flow → D2, D3 = the middle (1/256 pixels) of the neighbour nearest you
; (downhill), or farthest (uphill)
downhill:
        movem.l d0-d1/d4-d5/a1,-(sp)
        moveq   #0,d5                           ; (nearest)
        bra.s   neighbour
uphill: movem.l d0-d1/d4-d5/a1,-(sp)
        moveq   #1,d5                           ; (farthest)
neighbour:
        move.w  (a0,d1.w*2),d2                  ; D2: the best so far, D3: its cell
        move.w  d1,d3
        lea     .steps(pc),a1
        moveq   #3,d4
.try:   move.w  d1,d0
        add.w   (a1)+,d0
        cmp.w   #$FFFF,(a0,d0.w*2)
        beq.s   .not
        tst.w   d5
        bne.s   .far
        cmp.w   (a0,d0.w*2),d2
        bls.s   .not
        bra.s   .better
.far:   cmp.w   (a0,d0.w*2),d2
        bhs.s   .not
.better:
        move.w  (a0,d0.w*2),d2
        move.w  d0,d3
.not:   dbf     d4,.try
        move.w  d3,d0                           ; that cell's middle
        and.w   #MAP_W-1,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        move.w  d3,d1
        lsr.w   #MAP_SH,d1
        lsl.w   #4,d1
        addq.w  #CELL/2,d1
        moveq   #0,d2
        move.w  d0,d2
        lsl.l   #8,d2
        moveq   #0,d3
        move.w  d1,d3
        lsl.l   #8,d3
        movem.l (sp)+,d0-d1/d4-d5/a1
        rts
.steps: dc.w    -1,1,-MAP_W,MAP_W

; The things: a battery (half a battery more), the card, bullets, a bottle, a log; and the way out, open with the card
things: movem.l d0-d3/a0-a1,-(sp)
        lea     thing_list,a0
        moveq   #MAX_THINGS-1,d3
.each:  move.w  TH_KIND(a0),d2
        beq     .next
        move.w  TH_X(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        sub.l   px,d0
        asr.l   #8,d0
        bpl.s   .ax
        neg.l   d0
.ax:    cmp.l   #10,d0
        bge    .next
        move.w  TH_Y(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        sub.l   py,d0
        asr.l   #8,d0
        bpl.s   .ay
        neg.l   d0
.ay:    cmp.l   #10,d0
        bge     .next
        clr.w   TH_KIND(a0)                     ; taken
        cmp.w   #KIND_LOG,d2
        blo.s   .battery
        sub.w   #KIND_LOG-1,d2                  ; a log: read at once (read_logs)
        move.w  d2,log_now
        cmp.w   #LOGS,d2
        bne.s   .log
        bsr     take_splinter
.log:
        moveq   #3,d0
        bsr     sfx
        bra     .next
.battery:
        cmp.w   #KIND_BATTERY,d2
        bne.s   .key
        add.w   #500,battery
        cmp.w   #1000,battery
        bls.s   .full
        move.w  #1000,battery
.full:  lea     txt_battery(pc),a1
        bra     .say
.key:   cmp.w   #KIND_AMMO,d2
        beq.s   .ammo
        cmp.w   #KIND_BOTTLE,d2
        beq.s   .bottle
        cmp.w   #KIND_FUSE,d2
        beq.s   .fuse
        cmp.w   #KIND_RADIO,d2
        beq.s   .radio
        move.w  #1,has_key
        lea     txt_key(pc),a1
        bra.s   .say
.ammo:  moveq   #0,d2                           ; (as many as the operator puts in a box)
        move.b  opts+OPT_BOX,d2
        mulu.w  #3,d2
        addq.w  #3,d2
        add.w   d2,ammo
        cmp.w   #AMMO_MAX,ammo
        bls.s   .boxed
        move.w  #AMMO_MAX,ammo
.boxed: lea     txt_ammo(pc),a1
        bra.s   .say
.bottle:
        cmp.w   #BOTTLES_MAX,bottles
        bhs.s   .carry
        addq.w  #1,bottles
.carry: lea     txt_bottle(pc),a1
        bra.s   .say
.fuse:  move.w  #1,fuse
        lea     txt_fuse(pc),a1
        bra.s   .say
.radio: move.w  #1,has_radio
        move.w  #1,radio_on
        move.w  #RADIO_FIRST,radio_t
        bsr     radio_switch                    ; on, hissing
        lea     txt_radio(pc),a1
.say:   move.l  a1,msg
        move.w  #150,msg_t
        moveq   #3,d0
        bsr     sfx
.next:  addq.l  #TH_SIZE,a0
        dbf     d3,.each
        bsr     your_cell                       ; the first time in the ship
        lea     grid,a0
        cmp.b   #FT_SHIP,(a0,d1.w)
        bne.s   .notin
        tst.w   ship_told
        bne.s   .notin
        move.w  #1,ship_told
        lea     txt_ship(pc),a1
        move.l  a1,msg
        move.w  #200,msg_t
.notin: move.w  pcy,d0                          ; at the way out?
        lsl.w   #MAP_SH,d0
        add.w   pcx,d0
        cmp.w   exit_cell,d0
        beq.s   .out
        clr.w   locked_said
        bra.s   .done
.out:   tst.w   has_key
        beq.s   .locked
        move.w  #1,got_out
        moveq   #7,d0
        bsr     sfx
        bra.s   .done
.locked:
        tst.w   locked_said
        bne.s   .done
        move.w  #1,locked_said
        lea     txt_locked(pc),a1
        move.l  a1,msg
        move.w  #180,msg_t
        moveq   #6,d0
        bsr     sfx
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ── The map ─────────────────────────────────────────────────────────────

; The map in your hand (M, or B on a controller: up, and away again): what you have seen of this floor. All goes on while
; you look, your torch on the paper and not on what is there; a hurt drops it, a shot or a throw puts it away
map_hand:
        movem.l d0-d1,-(sp)
        tst.b   map_new
        beq.s   .kept
        eor.w   #1,map_open
        moveq   #18,d0
        bsr     sfx
.kept:  move.l  frame,d0                        ; what you see now, every fourth frame
        and.w   #3,d0
        bne.s   .seen
        bsr.s   see
.seen:  tst.w   map_open
        beq.s   .down
        move.w  floor_no,d0                     ; (another floor, or the first time: a new paper)
        cmp.w   map_floor,d0
        beq.s   .up
        bsr     new_paper
.up:    cmp.w   #PAPER_UP,map_rise
        bhs.s   .draw
        addq.w  #1,map_rise
        bra.s   .draw
.down:  tst.w   map_rise
        beq.s   .done
        subq.w  #1,map_rise
.draw:  bsr     map_rows
.done:  movem.l (sp)+,d0-d1
        rts

; The cells in the light now marked as seen (seen: a byte a cell, floor by floor)
see:    movem.l d0-d7/a0-a2,-(sp)
        tst.w   dim
        bne     .done
        bsr     seen_here                       ; A2: this floor's
        bsr     your_cell
        move.b  #1,(a2,d1.w)
        lea     grid,a1
        move.l  cam_y,d6                        ; D6: the row of cells, D4: its middle on the screen
        asr.l   #4,d6
        moveq   #11,d7
.row:   move.w  d6,d4
        lsl.w   #4,d4
        addq.w  #CELL/2,d4
        sub.w   cam_y+2,d4
        bmi.s   .nextrow
        cmp.w   #SH,d4
        bhs.s   .nextrow
        lsr.w   #2,d4                           ; A0: the light's corners there
        mulu.w  #GRID_W+1,d4
        lea     lgrid,a0
        add.w   d4,a0
        move.l  cam_x,d5                        ; D5: the column
        asr.l   #4,d5
        move.w  d6,d3                           ; D3: the cell
        lsl.w   #MAP_SH,d3
        add.w   d5,d3
        move.w  d5,d2                           ; D2: its middle on the screen
        lsl.w   #4,d2
        addq.w  #CELL/2,d2
        sub.w   cam_x+2,d2
        moveq   #20,d5
.cell:  tst.w   d2
        bmi.s   .next
        cmp.w   #SW,d2
        bhs.s   .nextrow
        tst.b   (a1,d3.w)
        bmi.s   .next
        move.w  d2,d0
        lsr.w   #2,d0
        cmp.b   #3,(a0,d0.w)
        bhs.s   .next
        move.b  #1,(a2,d3.w)
.next:  addq.w  #1,d3
        add.w   #CELL,d2
        dbf     d5,.cell
.nextrow:
        addq.w  #1,d6
        dbf     d7,.row
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; → A2 = what you have seen of this floor
seen_here:
        movem.l d0,-(sp)
        move.w  floor_no,d0
        mulu.w  #MAP_W*MAP_H,d0
        lea     seen,a2
        add.l   d0,a2
        movem.l (sp)+,d0
        rts

; A new paper for this floor: empty, its folds, which level it is
new_paper:
        movem.l d0-d4/a0-a1,-(sp)
        move.w  floor_no,map_floor
        clr.w   map_row
        lea     paper,a0
        move.l  #$01010101*C_PALE2,d1
        move.w  #((PAPER_SIZE*4)/4)-1,d0
.fill:  move.l  d1,(a0)+
        dbf     d0,.fill
        lea     paper+PAPER_W-1,a0              ; folded in four: down the middle …
        lea     (PAPER_SIZE*2)(a0),a1
        moveq   #PAPER_H-1,d0
.down:  move.b  #C_ST_NS,(a0)
        move.b  #C_ST_NS,(a1)
        lea     PAPER_W(a0),a0
        lea     PAPER_W(a1),a1
        dbf     d0,.down
        lea     paper+(PAPER_W*(PAPER_H-1)),a0  ; … and across
        lea     PAPER_SIZE(a0),a1
        moveq   #(PAPER_W/4)-1,d0
.across:
        move.l  #$01010101*C_ST_NS,(a0)+
        move.l  #$01010101*C_ST_NS,(a1)+
        dbf     d0,.across
        lea     paper,a0
        move.l  #PAPER_W,d1
        move.l  #PAPER_W,d2
        move.l  #PAPER_H,d3
        rom     ROM_GFXCANVAS
        lea     paper_names(pc),a0
        move.w  floor_no,d0
        mulu.w  #8,d0
        add.w   d0,a0
        moveq   #5,d1
        moveq   #1,d2
        moveq   #C_INK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d4/a0-a1
        rts
paper_names:
        dc.b    "LEVEL 3",0
        dc.b    "LEVEL 2",0
        dc.b    "LEVEL 1",0
        even

; Four rows of the floor drawn on it (and the next four the next frame, round and round): the cells you have seen, and the
; walls beside them
map_rows:
        movem.l d0-d7/a0-a5,-(sp)
        moveq   #3,d7
.row:   move.w  map_row,d6
        lea     paper,a4                        ; A4: its line on the left half
        move.w  d6,d4
        sub.w   #12,d4
        bpl.s   .low
        move.w  d6,d4
        mulu.w  #3,d4
        add.w   #PAPER_ROW,d4
        bra.s   .line
.low:   mulu.w  #3,d4
        lea     (PAPER_SIZE*2)(a4),a4
.line:  lsl.w   #6,d4                           ; × PAPER_W
        add.w   d4,a4
        move.w  d6,d5                           ; its first cell
        add.w   #PADY,d5
        lsl.w   #MAP_SH,d5
        add.w   #PADX,d5
        lea     grid,a0
        add.w   d5,a0
        bsr     seen_here
        lea     (a2,d5.w),a1
        lea     PAPER_COL(a4),a2
        bsr.s   .half
        lea     PAPER_SIZE(a4),a2
        bsr.s   .half
        addq.w  #1,d6
        cmp.w   #MAP_ROWS,d6
        blo.s   .on
        moveq   #0,d6
.on:    move.w  d6,map_row
        dbf     d7,.row
        movem.l (sp)+,d0-d7/a0-a5
        rts
; twenty cells from A0 (seen: A1) at A2
.half:  moveq   #19,d3
.cell:  moveq   #0,d0
        move.b  (a0)+,d0
        bmi.s   .wall
        tst.b   (a1)+
        beq.s   .skip
        lea     map_floors(pc),a3
        move.b  (a3,d0.w),d1
        bra.s   .put
.wall:  move.b  -1(a1),d1                       ; a wall: if any cell round it is seen
        or.b    1(a1),d1
        or.b    -MAP_W(a1),d1
        or.b    MAP_W(a1),d1
        or.b    (-MAP_W-1)(a1),d1
        or.b    (-MAP_W+1)(a1),d1
        or.b    MAP_W-1(a1),d1
        or.b    MAP_W+1(a1),d1
        addq.l  #1,a1
        tst.b   d1
        beq.s   .skip
        and.w   #$0F,d0
        lea     map_walls(pc),a3
        move.b  (a3,d0.w),d1
.put:   move.b  d1,(a2)
        move.b  d1,1(a2)
        move.b  d1,2(a2)
        move.b  d1,PAPER_W(a2)
        move.b  d1,PAPER_W+1(a2)
        move.b  d1,PAPER_W+2(a2)
        move.b  d1,(PAPER_W*2)(a2)
        move.b  d1,((PAPER_W*2)+1)(a2)
        move.b  d1,((PAPER_W*2)+2)(a2)
.skip:  addq.l  #3,a2
        dbf     d3,.cell
        rts
; the colours on the map: the walls by their kinds (concrete, steel, a door, a locker, the ship), the floor by its tiles
; (FT_…: the stairs blue, the way out green, what you can hide in as the lockers, a fuse box yellow)
map_walls:
        dc.b    C_INK,C_INK,C_DR_EW,C_WR_NS,C_CR0,0
map_floors:
        dc.b    C_PALE,C_PALE,C_PALE,C_PALE,C_PALE,C_PALE,C_PALE,C_HATCH1,C_PALE,C_DR_NS,C_COAT2,C_COAT2,C_ST_EW
        dc.b    C_BAT,C_BATDARK,C_WD_EDGE,C_SLIME,C_KEY,C_KEY,C_WR_NS,C_WR_NS
        even

; Its sprites, as high as it is raised, and you on it, a red arrow the way you face
map_sprites:
        movem.l d0-d4/a0-a1,-(sp)
        move.w  map_rise,d3
        beq     .done
        mulu.w  #(SH-PAPER_Y)/PAPER_UP,d3
        neg.w   d3
        add.w   #SH,d3                          ; D3: its top
        tst.w   walking                         ; (swaying a little as you walk)
        beq.s   .still
        move.l  frame,d0
        lsr.w   #3,d0
        and.w   #1,d0
        add.w   d0,d3
.still: moveq   #0,d4                           ; D4: how well it is seen: with no light but the night's, badly
        tst.w   lights
        bne.s   .light
        tst.w   torch_on
        beq.s   .dark
        tst.w   battery
        bne.s   .light
.dark:  move.w  #150,d4
.light: lea     spr_shadow+(SPR_PAPER*VID_SPRITE_SIZE),a0
        lea     paper,a1
        moveq   #0,d2
.part:  move.l  a1,SPR_IMAGE(a0)
        move.l  #(PAPER_W<<16)|PAPER_H,SPR_W(a0)
        move.w  d2,d0
        and.w   #1,d0
        lsl.w   #6,d0
        add.w   #PAPER_X,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  d2,d0
        lsr.w   #1,d0
        mulu.w  #PAPER_H,d0
        add.w   d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  d4,SPR_ALPHA(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        lea     PAPER_SIZE(a1),a1
        addq.w  #1,d2
        cmp.w   #4,d2
        blo.s   .part
        move.l  frame,d0                        ; you (A0: SPR_HERE): blinking
        and.w   #31,d0
        cmp.w   #7,d0
        blo.s   .done
        move.w  floor_no,d0                     ; (on this floor's paper)
        cmp.w   map_floor,d0
        bne.s   .done
        move.l  #sprites+S_HERE,SPR_IMAGE(a0)
        move.l  #(S_HERE_W<<16)|S_HERE_H,SPR_W(a0)
        move.l  px,d0                           ; × 3/16 of a pixel's place in the bunker
        asr.l   #8,d0
        sub.l   #PADX*CELL,d0
        mulu.w  #3,d0
        lsr.l   #4,d0
        add.w   #PAPER_X+PAPER_COL-(S_HERE_W/2),d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.l  py,d0
        asr.l   #8,d0
        sub.l   #PADY*CELL,d0
        mulu.w  #3,d0
        lsr.l   #4,d0
        add.w   #PAPER_ROW-(S_HERE_H/2),d0
        add.w   d3,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  pdir,SPR_ANGLE(a0)
        move.w  d4,SPR_ALPHA(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; Your heart: beating faster the nearer a creature is (the way round the walls), when one is near
heartbeat:
        movem.l d0-d3/a0-a1,-(sp)
        move.w  #$7FFF,d2                       ; D2: the nearest
        lea     creature_list,a0
        lea     flow,a1
        moveq   #MAX_CREATURES-1,d3
.each:  tst.w   CR_ON(a0)
        beq.s   .next
        move.l  CR_X(a0),d0
        asr.l   #8,d0
        asr.l   #4,d0
        move.l  CR_Y(a0),d1
        asr.l   #8,d1
        asr.l   #4,d1
        lsl.w   #MAP_SH,d1
        add.w   d0,d1
        move.w  (a1,d1.w*2),d0
        cmp.w   d2,d0
        bhs.s   .next
        move.w  d0,d2
.next:  lea     CR_SIZE(a0),a0
        dbf     d3,.each
        cmp.w   #10,d2
        bhi.s   .calm
        subq.w  #1,beat_t
        bgt.s   .done
        mulu.w  #6,d2                           ; the next beat: sooner the nearer
        add.w   #16,d2
        move.w  d2,beat_t
        tst.b   opts+OPT_HEART
        beq.s   .done
        moveq   #1,d0
        bsr     sfx
        bra.s   .done
.calm:  move.w  #8,beat_t
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; The sprites, the words over the picture
; ════════════════════════════════════════════════════════════════════════

; The sprites as they are to be shown with the frame being drawn (spr_shadow; show puts them in place): you, the
; creatures and the things where they are on the screen, as see-through as the light there (none if dark)
place_sprites:
        movem.l d0-d7/a0-a3,-(sp)
        lea     spr_shadow,a0
        move.w  #((NSPR*VID_SPRITE_SIZE)/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
        lea     spr_shadow+(SPR_YOU*VID_SPRITE_SIZE),a0     ; you
        move.l  #sprites+S_PLAYER,SPR_IMAGE(a0)
        move.l  #(S_PLAYER_W<<16)|S_PLAYER_H,SPR_W(a0)
        move.l  #(CX-(S_PLAYER_W/2))<<16,SPR_X(a0)
        move.l  #(CY-(S_PLAYER_H/2))<<16,SPR_Y(a0)
        move.w  pdir,SPR_ANGLE(a0)
        move.w  #PRIO1,SPR_CTRL(a0)
        move.w  hurt_t,d0                       ; hurt: blinking
        and.w   #4,d0
        beq.s   .seen
        move.w  #170,SPR_ALPHA(a0)
.seen:  move.w  dim,d0                          ; on the stairs: into the dark
        beq.s   .lit
        mulu.w  #75,d0
        move.w  d0,SPR_ALPHA(a0)
.lit:   tst.w   hidden                          ; in hiding: only your eyes, blinking now and then
        beq.s   .seenyou
        clr.w   SPR_CTRL(a0)
        move.l  frame,d0
        and.w   #127,d0
        cmp.w   #6,d0
        blo.s   .seenyou
        lea     spr_shadow+(SPR_EYES*VID_SPRITE_SIZE),a0
        move.l  #sprites+S_EYES,SPR_IMAGE(a0)
        move.l  #(S_EYES_W<<16)|S_EYES_H,SPR_W(a0)
        moveq   #0,d0                           ; 3/4 of the way to its middle: at its front
        move.w  hide_cell,d0
        move.w  d0,d1
        and.w   #MAP_W-1,d0
        lsl.w   #4,d0
        addq.w  #CELL/2,d0
        lsl.l   #8,d0
        ext.l   d1
        lsr.w   #MAP_SH,d1
        lsl.w   #4,d1
        addq.w  #CELL/2,d1
        lsl.l   #8,d1
        sub.l   px,d0
        move.l  d0,d2
        asr.l   #2,d2
        sub.l   d2,d0
        add.l   px,d0
        sub.l   py,d1
        move.l  d1,d2
        asr.l   #2,d2
        sub.l   d2,d1
        add.l   py,d1
        moveq   #S_EYES_W/2,d2
        bsr     sprite_at
        move.w  #60,SPR_ALPHA(a0)
        move.w  #PRIO1,SPR_CTRL(a0)
.seenyou:
        move.w  bottle_t,d3                     ; a bottle in the air: spinning, nearer the eye midway
        beq.s   .landed
        lea     spr_shadow+(SPR_BOTTLE*VID_SPRITE_SIZE),a0
        move.l  #sprites+S_BOTTLE,SPR_IMAGE(a0)
        move.l  #(S_BOTTLE_W<<16)|S_BOTTLE_H,SPR_W(a0)
        move.l  bottle_x,d0
        move.l  bottle_y,d1
        moveq   #S_BOTTLE_W/2,d2
        bsr     sprite_at
        move.w  d3,d0
        mulu.w  #5200,d0
        move.w  d0,SPR_ANGLE(a0)
        move.w  bottle_n,d0                     ; frames flown × frames left: 0 at the ends
        sub.w   d3,d0
        mulu.w  d3,d0
        lsl.l   #7,d0
        add.l   #$10000,d0
        move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        move.w  #70,SPR_ALPHA(a0)
        move.w  #PRIO1,SPR_CTRL(a0)
.landed:
        lea     creature_list,a1                ; the creatures
        lea     spr_shadow+(SPR_CREATURES*VID_SPRITE_SIZE),a0
        moveq   #MAX_CREATURES-1,d7
.cr:    tst.w   CR_ON(a1)
        beq     .crnext
        move.l  CR_X(a1),d0                     ; the light on it, the torch's or a lamp's
        sub.l   px,d0
        asr.l   #8,d0
        move.l  CR_Y(a1),d1
        sub.l   py,d1
        asr.l   #8,d1
        bsr     lit_at
        cmp.w   #3,d0
        bhs     .crnext                         ; in the dark: not seen
        lea     alphas(pc),a2
        move.w  (a2,d0.w*2),SPR_ALPHA(a0)
        tst.w   CR_KIND(a1)
        beq.s   .legs
        move.l  #sprites+S_LISTENER_0,SPR_IMAGE(a0)     ; the listener, its arms reaching in turn
        move.w  CR_STEP(a1),d0
        and.w   #16,d0
        beq.s   .l0
        move.l  #sprites+S_LISTENER_1,SPR_IMAGE(a0)
.l0:    move.l  #(S_LISTENER_0_W<<16)|S_LISTENER_0_H,SPR_W(a0)
        moveq   #S_LISTENER_0_W/2,d2
        bra.s   .crat
.legs:  move.w  CR_STEP(a1),d0                  ; its legs
        and.w   #8,d0
        beq.s   .f0
        move.l  #sprites+S_CREATURE_1,SPR_IMAGE(a0)
        bra.s   .f1
.f0:    move.l  #sprites+S_CREATURE_0,SPR_IMAGE(a0)
.f1:    move.l  #(S_CREATURE_0_W<<16)|S_CREATURE_0_H,SPR_W(a0)
        moveq   #S_CREATURE_0_W/2,d2
.crat:  move.l  CR_X(a1),d0
        move.l  CR_Y(a1),d1
        bsr     sprite_at
        move.w  CR_DIR(a1),SPR_ANGLE(a0)
        move.w  #PRIO1,SPR_CTRL(a0)
.crnext:
        lea     CR_SIZE(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.cr
        lea     thing_list,a1                   ; the things
        lea     spr_shadow+(SPR_THINGS*VID_SPRITE_SIZE),a0
        moveq   #MAX_THINGS-1,d7
.th:    move.w  TH_KIND(a1),d6
        beq    .thnext
        move.w  TH_X(a1),d0
        ext.l   d0
        lsl.l   #8,d0
        move.w  TH_Y(a1),d1
        ext.l   d1
        lsl.l   #8,d1
        movem.l d0-d1,-(sp)
        sub.l   px,d0
        asr.l   #8,d0
        sub.l   py,d1
        asr.l   #8,d1
        bsr     lit_at
        move.l  d0,d3
        movem.l (sp)+,d0-d1
        cmp.w   #3,d3
        blo.s   .thlit
        cmp.w   #KIND_LOG,d6                    ; in the dark: not seen, but a log's light blinks
        blo     .thnext
        tst.w   in_sight
        beq     .thnext
        tst.w   dim
        bne     .thnext
        move.l  frame,d3
        and.w   #63,d3
        cmp.w   #7,d3
        bhs     .thnext
        moveq   #1,d3
.thlit:
        lea     alphas(pc),a2
        move.w  (a2,d3.w*2),SPR_ALPHA(a0)
        cmp.w   #KIND_LOG,d6
        bhs.s   .log
        cmp.w   #KIND_KEY,d6
        beq     .key
        cmp.w   #KIND_AMMO,d6
        beq.s   .box
        cmp.w   #KIND_BOTTLE,d6
        beq     .glass
        cmp.w   #KIND_FUSE,d6
        beq.s   .fuse
        cmp.w   #KIND_RADIO,d6
        beq.s   .radio
        move.l  #sprites+S_BATTERY,SPR_IMAGE(a0)
        move.l  #(S_BATTERY_W<<16)|S_BATTERY_H,SPR_W(a0)
        bra     .placed
.box:   move.l  #sprites+S_AMMO,SPR_IMAGE(a0)
        move.l  #(S_AMMO_W<<16)|S_AMMO_H,SPR_W(a0)
        bra.s   .placed
.log:   cmp.w   #KIND_LOG+LOGS-1,d6
        bne.s   .note
        move.l  #sprites+S_SPLINTER,SPR_IMAGE(a0)
        move.l  #(S_SPLINTER_W<<16)|S_SPLINTER_H,SPR_W(a0)
        bra.s   .placed
.note:  move.l  #sprites+S_NOTE,SPR_IMAGE(a0)
        move.l  #(S_NOTE_W<<16)|S_NOTE_H,SPR_W(a0)
        bra.s   .placed
.fuse:  move.l  #sprites+S_FUSE,SPR_IMAGE(a0)
        move.l  #(S_FUSE_W<<16)|S_FUSE_H,SPR_W(a0)
        bra.s   .placed
.radio: move.l  #sprites+S_RADIO,SPR_IMAGE(a0)
        move.l  #(S_RADIO_W<<16)|S_RADIO_H,SPR_W(a0)
        bra.s   .placed
.glass: move.l  #sprites+S_BOTTLE,SPR_IMAGE(a0)
        move.l  #(S_BOTTLE_W<<16)|S_BOTTLE_H,SPR_W(a0)
        bra.s   .placed
.key:   move.l  #sprites+S_KEY,SPR_IMAGE(a0)
        move.l  #(S_KEY_W<<16)|S_KEY_H,SPR_W(a0)
.placed:
        moveq   #6,d2
        bsr     sprite_at
        move.w  #PRIO1,SPR_CTRL(a0)
.thnext:
        addq.l  #TH_SIZE,a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.th
        bsr     map_sprites
        tst.w   mouse_t                         ; the mouse's cross, while it aims
        beq.s   .done
        lea     spr_shadow+(SPR_AIM*VID_SPRITE_SIZE),a0
        move.l  #sprites+S_AIM,SPR_IMAGE(a0)
        move.l  #(S_AIM_W<<16)|S_AIM_H,SPR_W(a0)
        move.w  mouse_x,d0
        subq.w  #S_AIM_W/2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  mouse_y,d0
        subq.w  #S_AIM_H/2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  #90,SPR_ALPHA(a0)
        move.w  #PRIO3,SPR_CTRL(a0)
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts
alphas: dc.w    0,110,200,255                   ; the light 0–3: how see-through

; A0 = a sprite (in spr_shadow), D0, D1 = its middle in the bunker (1/256 pixels), D2 = half its width (its
; height's half taken as the same): its corner on the screen
sprite_at:
        movem.l d0-d1,-(sp)
        asr.l   #8,d0
        sub.l   cam_x,d0
        sub.l   d2,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        asr.l   #8,d1
        sub.l   cam_y,d1
        sub.l   d2,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        movem.l (sp)+,d0-d1
        rts

; ── The logs ────────────────────────────────────────────────────────────

; One just found (log_now: 1 –), or the last read again (Tab, or Y on a controller): over the picture, all else waiting,
; Left and Right to the others found, until E, A, Space or Esc
read_logs:
        movem.l d0-d3/a0,-(sp)
        move.w  log_now,d2                      ; D2: which
        beq.s   .again
        clr.w   log_now
        move.w  logs_found,d0
        move.w  d2,d1
        subq.w  #1,d1
        bset    d1,d0
        move.w  d0,logs_found
        bra.s   .read
.again: tst.b   log_new
        beq     .done
        move.w  log_last,d2
        beq     .done
        moveq   #3,d0
        bsr     sfx
.read:  move.w  d2,log_last
        lea     spr_shadow,a0                   ; (no sprites over it)
        move.w  #((NSPR*VID_SPRITE_SIZE)/4)-1,d0
.clear: clr.l   (a0)+
        dbf     d0,.clear
.loop:  move.l  back,a0                         ; drawn over the last picture there
        move.l  #SW,d1
        move.l  d2,-(sp)
        move.l  #SW,d2
        move.l  #SH,d3
        rom     ROM_GFXCANVAS
        move.l  (sp)+,d2
        bsr     draw_log
        bsr     show
        moveq   #-1,d1
        btst    #IN_LEFT,joy_new
        bne.s   .turn
        moveq   #1,d1
        btst    #IN_RIGHT,joy_new
        beq.s   .stay
.turn:  move.w  logs_found,d0                   ; the next one found that way, round from the last to the first
.step:  add.w   d1,d2
        bne.s   .notfirst
        moveq   #LOGS,d2
.notfirst:
        cmp.w   #LOGS,d2
        bls.s   .notlast
        moveq   #1,d2
.notlast:
        bsr.s   .found
        beq.s   .step
        move.w  d2,log_last
        moveq   #2,d0
        bsr     sfx
.stay:  tst.b   use_new
        bne.s   .close
        tst.b   log_new
        bne.s   .close
        move.b  joy_new,d0
        and.b   #(1<<IN_FIRE)|(1<<IN_ESC),d0
        beq.s   .loop
.close: move.w  #START_T/2,shot_t               ; (the Space that closed it is no shot)
        clr.b   use_new
        clr.b   joy_new
.done:  movem.l (sp)+,d0-d3/a0
        rts
; Z clear if log D2 is among those in D0
.found: movem.l d2,-(sp)
        subq.w  #1,d2
        btst    d2,d0
        movem.l (sp)+,d2
        rts

; Log D2 on the canvas: its heading, its lines, how many of them you have
draw_log:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  d2,d7
        move.l  #4,d1
        move.l  #4,d2
        move.l  #SW-8,d3
        move.l  #SH-8,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        moveq   #C_GREEN,d5
        rom     ROM_GFXFRAME
        lea     logs,a2
        move.l  -4(a2,d7.w*4),a0
        move.l  #18,d1                          ; its heading
        move.l  #14,d2
        moveq   #C_YELLOW,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        move.l  #32,d6                          ; D6: the line's top
.line:  tst.b   (a0)+                           ; on to the next, the last an empty one
        bne.s   .line
        tst.b   (a0)
        beq.s   .foot
        move.l  #18,d1
        move.l  d6,d2
        moveq   #C_WHITE,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        add.l   #12,d6
        bra.s   .line
.foot:  lea     line_buf,a1
        lea     txt_log(pc),a0
        bsr     copy
        move.w  d7,d0
        bsr     number
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #18,d1
        move.l  #SH-20,d2
        moveq   #C_GREEN,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     line_buf,a1
        bsr     logs_count
        lea     txt_turn(pc),a0
        bsr     copy
        clr.b   (a1)
        lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #SW-18,d1
        sub.l   d0,d1
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d7/a0-a2
        rts

; How many logs you have found, "3 of 9", written at A1, which moves on; → D0 = how many
logs_count:
        movem.l d1-d2/a0,-(sp)
        move.w  logs_found,d1
        moveq   #0,d0
        moveq   #LOGS-1,d2
.bit:   btst    d2,d1
        beq.s   .none
        addq.w  #1,d0
.none:  dbf     d2,.bit
        bsr     number
        lea     txt_of(pc),a0
        bsr     copy
        move.l  d0,-(sp)
        moveq   #LOGS,d0
        bsr     number
        move.l  (sp)+,d0
        movem.l (sp)+,d1-d2/a0
        rts

; The bars and words over the picture: the battery, your health, the key, a message
hud:    movem.l d0-d5/a0,-(sp)
        move.l  #8,d1                           ; the battery: a bar
        move.l  #7,d2
        move.l  #54,d3
        move.l  #7,d4
        moveq   #C_GREY,d5
        rom     ROM_GFXFRAME
        moveq   #0,d3
        move.w  battery,d3
        mulu.w  #52,d3
        divu.w  #1000,d3
        and.l   #$FFFF,d3
        beq.s   .empty
        move.l  #9,d1
        move.l  #8,d2
        move.l  #5,d4
        moveq   #C_YELLOW,d5
        cmp.w   #200,battery
        bhs.s   .bright
        moveq   #C_RED,d5
.bright:
        tst.b   opts+OPT_DRAIN                  ; (never runs down: green)
        bne.s   .drains
        moveq   #C_GREEN,d5
.drains:
        tst.w   torch_on
        bne.s   .fill
        moveq   #C_GREY,d5
.fill:  rom     ROM_GFXFILL
.empty: moveq   #0,d0                           ; the bullets: a little bar each, twelve a row
.bullet:
        cmp.w   ammo,d0
        bhs.s   .bullets
        move.l  d0,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        divu.w  #12,d1
        moveq   #0,d2
        move.w  d1,d2                           ; its row …
        swap    d1
        and.l   #$FFFF,d1                       ; … and place in it
        mulu.w  #4,d1
        addq.l  #8,d1
        mulu.w  #7,d2
        add.l   #17,d2
        moveq   #2,d3
        moveq   #5,d4
        moveq   #C_YELLOW,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        addq.w  #1,d0
        bra.s   .bullet
.bullets:
        moveq   #0,d0                           ; the bottles: beside the battery
.glass: cmp.w   bottles,d0
        bhs.s   .bottles
        move.l  d0,-(sp)
        moveq   #0,d1
        move.w  d0,d1
        mulu.w  #6,d1
        add.l   #68,d1
        move.l  #9,d2
        moveq   #4,d3
        moveq   #5,d4
        moveq   #C_GREEN,d5
        rom     ROM_GFXFILL
        addq.l  #1,d1                           ; its neck
        move.l  #7,d2
        moveq   #2,d3
        moveq   #2,d4
        rom     ROM_GFXFILL
        move.l  (sp)+,d0
        addq.w  #1,d0
        bra.s   .glass
.bottles:
        moveq   #0,d0                           ; your health: three squares
.heart: move.l  d0,-(sp)
        move.l  #SW-8,d1                        ; (from the right: the last at its edge)
        move.w  lives,d2
        sub.w   d0,d2
        mulu.w  #10,d2
        sub.l   d2,d1
        move.l  #7,d2
        move.l  #7,d3
        move.l  #7,d4
        moveq   #C_DARKRED,d5
        move.l  (sp),d0
        cmp.w   health,d0
        bhs.s   .lost
        moveq   #C_RED,d5
.lost:  rom     ROM_GFXFILL
        move.l  (sp)+,d0
        addq.w  #1,d0
        cmp.w   lives,d0
        blo.s   .heart
        tst.w   has_key                         ; the key
        beq.s   .nokey
        lea     txt_hkey(pc),a0
        move.l  #SW-76,d1
        move.l  #5,d2
        moveq   #C_YELLOW,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
.nokey: cmp.w   #1,fuse                         ; the fuse, in your hand
        bne.s   .nofuse
        lea     txt_hfuse(pc),a0
        move.l  #SW-112,d1
        move.l  #5,d2
        moveq   #C_WHITE,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
.nofuse:
        tst.w   has_radio                       ; the radio: green when it is on
        beq.s   .noradio
        lea     txt_hradio(pc),a0
        move.l  #SW-156,d1
        move.l  #5,d2
        moveq   #C_GREY,d3
        tst.w   radio_on
        beq.s   .off
        moveq   #C_GREEN,d3
.off:   moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
.noradio:
        tst.w   msg_t                           ; a message
        beq.s   .done
        subq.w  #1,msg_t
        move.l  msg,a0
        move.l  a0,d0
        bsr     words_new
        beq.s   .drawn
        moveq   #C_WHITE,d3
        move.l  #156,d2
        bsr     centred
        bsr     canvas
.drawn: move.l  #154,d0
        move.l  #172,d1
        bsr     words_show
.done:  movem.l (sp)+,d0-d5/a0
        rts

; A0 = words, D2 = their top, D3 = their colour: drawn across the middle of the screen (bold), a shadow under them
centred:
        movem.l d0-d5,-(sp)
        move.l  d3,d5
        moveq   #STYLE_BOLD,d1
        rom     ROM_GFXTEXTW
        move.l  #SW,d1
        sub.l   d0,d1
        asr.l   #1,d1
        moveq   #STYLE_BOLD,d4
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #C_INK,d3
        rom     ROM_GFXTEXT
        subq.l  #1,d1
        subq.l  #1,d2
        move.l  d5,d3
        rom     ROM_GFXTEXT
        movem.l (sp)+,d0-d5
        rts

title_text:
        movem.l d0-d3/a0,-(sp)
        moveq   #1,d0                           ; (its words with a controller, or without)
        btst    #0,INP+INP_PAD+PAD_CONNECTED+1
        beq.s   .which
        moveq   #2,d0
.which: bsr     words_new
        beq     .drawn
        lea     txt_title(pc),a0
        move.l  #22,d2
        moveq   #C_BLOOD_T,d3
        bsr     centred
        lea     txt_story(pc),a0
        move.l  #38,d2
        moveq   #C_GREEN,d3
        bsr     centred
        lea     txt_tagline(pc),a0
        move.l  #50,d2
        moveq   #C_GREY,d3
        bsr     centred
        lea     txt_keys(pc),a0                 ; the keys, or a controller's buttons if there is one
        btst    #0,INP+INP_PAD+PAD_CONNECTED+1
        beq.s   .keys
        lea     txt_pad(pc),a0
.keys:  move.l  #122,d2
        moveq   #C_GREY,d3
        bsr     centred
.word:  tst.b   (a0)+                           ; (the next line of them)
        bne.s   .word
        move.l  #133,d2
        moveq   #C_GREY,d3
        bsr     centred
.word2: tst.b   (a0)+
        bne.s   .word2
        move.l  #144,d2
        moveq   #C_GREY,d3
        bsr     centred
        lea     line_buf,a1                     ; the fastest way out yet
        bsr     best_text
        beq.s   .nobest
        lea     line_buf,a0
        move.l  #66,d2
        moveq   #C_YELLOW,d3
        bsr     centred
.nobest:
        bsr     canvas
.drawn: move.l  #16,d0
        move.l  #158,d1
        bsr     words_show
        move.l  frame,d0                        ; blinking
        and.w   #32,d0
        bne.s   .done
        lea     txt_start(pc),a0
        move.l  #160,d2
        moveq   #C_WHITE,d3
        bsr     centred
.done:  movem.l (sp)+,d0-d3/a0
        rts

end_text:
        movem.l d0-d3/a0-a1,-(sp)
        moveq   #3,d0
        bsr     words_new
        beq     .drawn
        lea     txt_dead(pc),a0
        moveq   #C_BLOOD_T,d3
        cmp.w   #ST_DEAD,state
        beq.s   .said
        lea     txt_out(pc),a0
        moveq   #C_GREEN,d3
.said:  move.l  #36,d2
        bsr     centred
        cmp.w   #ST_OUT,state                   ; out: how long it took
        bne     .again
        lea     line_buf,a1
        lea     txt_time(pc),a0
        bsr     copy
        move.l  play_t,d0
        bsr     time_text
        lea     line_buf,a0
        move.l  #50,d2
        moveq   #C_WHITE,d3
        bsr     centred
        lea     txt_record(pc),a0               ; the fastest yet, or the fastest there is
        moveq   #C_YELLOW,d3
        tst.w   record_new
        bne.s   .rec
        lea     line_buf,a1
        bsr     best_text
        beq.s   .norec
        lea     line_buf,a0
        moveq   #C_GREY,d3
.rec:   move.l  #74,d2
        bsr     centred
.norec:
        lea     line_buf,a1                     ; the logs; with all of them you know what you go out to
        bsr     logs_count
        lea     txt_logs(pc),a0
        bsr     copy
        clr.b   (a1)
        tst.w   splinter                        ; with the splinter you do not go alone
        bne.s   .hums
        lea     txt_end(pc),a0
        cmp.w   #LOGS,d0
        blo.s   .some
        lea     txt_end_free(pc),a0
        bra.s   .some
.hums:  lea     txt_end_hum(pc),a0
        cmp.w   #LOGS,d0
        blo.s   .some
        lea     txt_end_all(pc),a0
.some:  move.l  #116,d2
        moveq   #C_GREY,d3
        bsr     centred
.word:  tst.b   (a0)+
        bne.s   .word
        move.l  #128,d2
        bsr     centred
        lea     line_buf,a0
        move.l  #62,d2
        bsr     centred
.again: bsr     canvas
.drawn: move.l  #30,d0
        move.l  #146,d1
        bsr     words_show
        move.l  frame,d0
        and.w   #32,d0
        bne.s   .done
        lea     txt_again(pc),a0
        move.l  #160,d2
        moveq   #C_WHITE,d3
        bsr     centred
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts

; D0 = frames: as minutes and seconds (3:07) at A1, which moves on, a 0 after
time_text:
        movem.l d0-d1,-(sp)
        divu.l  #60,d0                          ; seconds
        divu.w  #60,d0
        move.l  d0,d1
        and.l   #$FFFF,d0                       ; minutes …
        bsr     number
        move.b  #':',(a1)+
        swap    d1                              ; … seconds
        and.l   #$FFFF,d1
        move.l  d1,d0
        divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        clr.b   (a1)
        movem.l (sp)+,d0-d1
        rts

; "Best 3:07" at A1 → NE; EQ if there is none yet
best_text:
        movem.l d0/a0,-(sp)
        move.l  record+4,d0
        beq.s   .none
        lea     txt_best(pc),a0
        bsr     copy
        bsr     time_text
        moveq   #1,d0
.none:  movem.l (sp)+,d0/a0
        rts

; The fastest way out, from darkcorners.hi (none if it is not there)
load_record:
        movem.l d0-d1/a0-a1,-(sp)
        lea     rec_name(pc),a0
        lea     record,a1
        moveq   #8,d1
        rom     ROM_LOAD
        cmp.l   #8,d0
        bne.s   .none
        cmp.l   #RECORD_MAGIC,record
        beq.s   .done
.none:  clr.l   record+4
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; Out: this time kept if it is the fastest (record_new 1), but not when nothing could hurt you (the operator's)
keep_record:
        movem.l d0-d2/a0,-(sp)
        clr.w   record_new
        tst.b   opts+OPT_GOD
        bne.s   .done
        move.l  play_t,d0
        tst.l   record+4
        beq.s   .new
        cmp.l   record+4,d0
        bhs.s   .done
.new:   move.l  d0,record+4
        move.l  #RECORD_MAGIC,record
        move.w  #1,record_new
        lea     rec_name(pc),a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     record,a0
        moveq   #8,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0
        rts

; A0 = words: copied to A1, which moves on (without the 0)
copy:   move.l  a0,-(sp)
.char:  move.b  (a0)+,(a1)+
        bne.s   .char
        subq.l  #1,a1
        move.l  (sp)+,a0
        rts

; D0 = a number (word): written at A1 in as few digits as it needs, A1 moved on
number: movem.l d0-d2,-(sp)
        and.l   #$FFFF,d0
        moveq   #0,d2                           ; how many digits
.digit: divu.w  #10,d0
        swap    d0
        move.w  d0,-(sp)
        clr.w   d0
        swap    d0
        addq.w  #1,d2
        tst.w   d0
        bne.s   .digit
        subq.w  #1,d2
.put:   move.w  (sp)+,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        dbf     d2,.put
        movem.l (sp)+,d0-d2
        rts

; Hurt: the palette red for a moment, fading back
red_flash:
        movem.l d0-d4/a0-a1,-(sp)
        tst.w   flash_t
        beq.s   .done
        subq.w  #1,flash_t
        move.w  flash_t,d4                      ; D4: how much red, fading
        lsl.w   #3,d4
        lea     pal_now,a0
        lea     VID+VID_PALETTE,a1
        move.w  #255,d3
.col:   move.l  (a0)+,d0
        move.l  d0,d1
        swap    d1
        and.w   #$FF,d1
        add.w   d4,d1
        cmp.w   #255,d1
        bls.s   .red
        move.w  #255,d1
.red:   swap    d0
        move.b  d1,d0
        swap    d0
        move.l  d0,(a1)+
        dbf     d3,.col
.done:  movem.l (sp)+,d0-d4/a0-a1
        rts

; The palette (pal_now) as made, its darkest copy (192 on) as dark as the operator says: dim, dark, black
set_palette:
        movem.l d0-d5/a0-a2,-(sp)
        lea     palette,a0
        lea     pal_now,a1
        move.w  #255,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        moveq   #0,d4                           ; D4: how bright the darkest is, %
        move.b  opts+OPT_DARK,d4
        move.b  darkness(pc,d4.w),d4
        lea     palette,a0                      ; each of the 64 colours …
        lea     pal_now+(192*4),a1
        moveq   #63,d5
.dark:  move.l  (a0)+,d0
        moveq   #2,d3                           ; … its blue, green and red that bright
        moveq   #0,d2
.chan:  move.l  d0,d1
        and.l   #$FF,d1
        mulu.w  d4,d1
        divu.w  #100,d1
        and.l   #$FF,d1
        ror.l   #8,d2
        or.l    d1,d2
        lsr.l   #8,d0
        dbf     d3,.chan
        ror.l   #8,d2
        or.l    #$FF000000,d2
        move.l  d2,(a1)+
        dbf     d5,.dark
        clr.l   pal_now+(192*4)                 ; (0 see-through in sprites: the void's)
        lea     pal_now,a0
        lea     VID+VID_PALETTE,a1
        move.w  #255,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        movem.l (sp)+,d0-d5/a0-a2
        rts
darkness:
        dc.b    14,7,0                          ; dim, dark, black: the darkest's brightness, %
        even

clear_sprites:
        movem.l d0/a0,-(sp)
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        dbf     d0,.off
        lea     spr_shadow,a0
        move.w  #((NSPR*VID_SPRITE_SIZE)/4)-1,d0
.shadow:
        clr.l   (a0)+
        dbf     d0,.shadow
        movem.l (sp)+,d0/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The operator's menu, as an arcade machine's: ← → ← → ↑ ↑ ↓ on the title. Up and Down choose a setting, Left
; and Right change it, Space does what a line says (the sound test plays its sound); Esc, or EXIT, back
; ════════════════════════════════════════════════════════════════════════

; D0 = the keys pressed this frame (joy_new) → Z clear: the code has just been keyed (its last arrow)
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
        moveq   #3,d0
        bsr     sfx
        clr.w   svc_sel
        clr.w   svc_top
        clr.w   svc_flash
.loop:  bsr     show
        add.w   #120,pdir                       ; (the bunker behind it, the torch sweeping, no sprites
        bsr     creatures                       ; over the menu)
        bsr     render
        lea     spr_shadow,a0
        move.w  #((NSPR*VID_SPRITE_SIZE)/4)-1,d0
.nospr: clr.l   (a0)+
        dbf     d0,.nospr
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
        moveq   #3,d0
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

; D1 = ±1, A2 = a line: its setting one on or back, within its values; the darkness and the hum at once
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
        moveq   #2,d0
        bsr     sfx
        bsr     set_palette
        bsr     ambience
        move.w  #-1,cone_b
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The menu over the bunker: its lines from the top one shown, each its name and its value (the one chosen in
; yellow, with >), a deed's DONE a moment once done
service_text:
        movem.l d0-d7/a0-a2,-(sp)
        move.l  #16,d1
        move.l  #4,d2
        move.l  #SW-32,d3
        move.l  #SH-8,d4
        moveq   #C_INK,d5
        rom     ROM_GFXFILL
        moveq   #C_GREY,d5
        rom     ROM_GFXFRAME
        lea     txt_service(pc),a0
        move.l  #9,d2
        moveq   #C_BLOOD_T,d3
        bsr     centred
        moveq   #0,d6                           ; D6: the line on the screen
.line:  move.w  svc_top,d7
        add.w   d6,d7                           ; D7: the line of the menu
        cmp.w   #SVC_ITEMS,d7
        bhs     .lines
        lea     svc_items,a2
        move.w  d7,d0
        lsl.w   #4,d0
        add.w   d0,a2
        moveq   #C_WHITE,d3                     ; (the one chosen: > and yellow)
        lea     line_buf,a1
        move.b  #' ',(a1)
        cmp.w   svc_sel,d7
        bne.s   .mark
        move.b  #'>',(a1)
        moveq   #C_YELLOW,d3
.mark:  addq.l  #1,a1
        move.l  MI_LABEL(a2),a0
        bsr     copy
        clr.b   (a1)
        move.w  d6,d2
        mulu.w  #15,d2
        add.l   #28,d2                          ; D2: its top
        lea     line_buf,a0
        move.l  #26,d1
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     line_buf,a1                     ; its value, to the right
        bsr     svc_value
        clr.b   (a1)
        cmp.l   #line_buf,a1
        beq.s   .next
        lea     line_buf,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  #SW-26,d1
        sub.l   d0,d1
        moveq   #0,d4
        rom     ROM_GFXTEXT
.next:  addq.w  #1,d6
        cmp.w   #SERVICE_LINES,d6
        blo     .line
.lines: lea     txt_svc_keys(pc),a0
        move.l  #SH-24,d2
        moveq   #C_GREY,d3
        bsr     centred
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

; The settings as they came
svc_factory:
        movem.l d0/a0-a1,-(sp)
        lea     opts_default(pc),a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        bsr     set_palette
        bsr     ambience
        move.w  #-1,cone_b
        movem.l (sp)+,d0/a0-a1
        rts

; The settings from darkcorners.cfg (none, or not settings: as they came)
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
.done:  movem.l (sp)+,d0-d1/a0-a1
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
        dc.b    2,1,1,1,2,2,2,1,1,3,1,1,0,0,0,0 ; 100 %, 2 shots, 6 bullets, 6 a box, 3 lives, the battery as it
                                                ; comes, 100 %, dark, still in the beam, 18 cells, the heart,
                                                ; the hum, hurt, sound 0
        even

; ════════════════════════════════════════════════════════════════════════
; Maths
; ════════════════════════════════════════════════════════════════════════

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

; joy = what is held (IN_…), joy_new = what was pressed this frame: the arrows or W, A, S and D, a controller's
; d-pad, Space, Return or A (start), Esc or Back, F or the right mouse button or the right shoulder (the torch),
; Space or the left mouse button or the right trigger (a shot); use_new: E or A pressed (a door,
; a place to hide), throw_new: Q, X, the left trigger or the middle mouse button, log_new: Tab
; or Y, map_new: M or B, radio_new: R or the left shoulder button
read_input:
        movem.l d0-d3/a0,-(sp)
        lea     INP,a0
        moveq   #0,d0
        move.w  INP_PAD+PAD_BUTTONS(a0),d1
        move.w  INP_PAD+PAD_LX(a0),d2
        move.w  INP_PAD+PAD_LY(a0),d3
        btst    #12,d1                          ; PAD_LEFT
        bne.s   .left
        btst    #0,INP_KEYS+10(a0)              ; the left arrow ($50)
        bne.s   .left
        btst    #4,INP_KEYS(a0)                 ; A ($04)
        beq.s   .noleft
.left:  bset    #IN_LEFT,d0
.noleft:
        btst    #13,d1                          ; PAD_RIGHT
        bne.s   .right
        btst    #7,INP_KEYS+9(a0)               ; the right arrow ($4F)
        bne.s   .right
        btst    #7,INP_KEYS(a0)                 ; D ($07)
        beq.s   .noright
.right: bset    #IN_RIGHT,d0
.noright:
        btst    #10,d1                          ; PAD_UP
        bne.s   .up
        btst    #2,INP_KEYS+10(a0)              ; the up arrow ($52)
        bne.s   .up
        btst    #2,INP_KEYS+3(a0)               ; W ($1A)
        beq.s   .noup
.up:    bset    #IN_UP,d0
.noup:  btst    #11,d1                          ; PAD_DOWN
        bne.s   .down
        btst    #1,INP_KEYS+10(a0)              ; the down arrow ($51)
        bne.s   .down
        btst    #6,INP_KEYS+2(a0)               ; S ($16)
        beq.s   .nodown
.down:  bset    #IN_DOWN,d0
.nodown:
        move.b  INP_KEYS(a0),d2                 ; the keyboard's own: A, D …
        and.b   #$90,d2
        move.b  INP_KEYS+3(a0),d3               ; … W, S …
        and.b   #$04,d3
        or.b    d3,d2
        move.b  INP_KEYS+2(a0),d3
        and.b   #$40,d3
        or.b    d3,d2
        move.b  INP_KEYS+9(a0),d3               ; … and the arrows ($4F–$52)
        and.b   #$80,d3
        or.b    d3,d2
        move.b  INP_KEYS+10(a0),d3
        and.b   #$07,d3
        or.b    d3,d2
        move.b  d2,keys_dir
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
        btst    #6,d1                           ; PAD_BACK
        beq.s   .noesc
.esc:   bset    #IN_ESC,d0
.noesc: btst    #1,INP_KEYS+1(a0)               ; F ($09)
        bne.s   .torch
        btst    #5,d1                           ; PAD_RB
        bne.s   .torch
        btst    #1,INP_MOUSE_BTN+1(a0)          ; the right mouse button
        beq.s   .notorch
.torch: bset    #IN_TORCH,d0
.notorch:
        btst    #4,INP_KEYS+5(a0)               ; shooting: Space …
        bne.s   .shoot
        btst    #0,INP_MOUSE_BTN+1(a0)          ; … the left mouse button …
        bne.s   .shoot
        cmp.w   #12000,INP_PAD+PAD_RT(a0)       ; … the right trigger
        blt.s   .noshoot
.shoot: bset    #IN_SHOOT,d0
.noshoot:
        moveq   #0,d2                           ; using (a door): E or A
        btst    #0,INP_KEYS+1(a0)               ; E ($08)
        bne.s   .use
        btst    #0,d1                           ; PAD_A
        beq.s   .nouse
.use:   moveq   #1,d2
.nouse: move.b  use_held,d3
        move.b  d2,use_held
        not.b   d3
        and.b   d2,d3
        move.b  d3,use_new
        moveq   #0,d2                           ; throwing: Q, X, the left trigger or the middle mouse button
        btst    #4,INP_KEYS+2(a0)               ; Q ($14)
        bne.s   .throw
        btst    #2,INP_MOUSE_BTN+1(a0)
        bne.s   .throw
        btst    #2,INP_PAD+PAD_BUTTONS+1(a0)    ; PAD_X
        bne.s   .throw
        cmp.w   #12000,INP_PAD+PAD_LT(a0)
        blt.s   .nothrow
.throw: moveq   #1,d2
.nothrow:
        move.b  throw_held,d3
        move.b  d2,throw_held
        not.b   d3
        and.b   d2,d3
        move.b  d3,throw_new
        moveq   #0,d2                           ; the logs: Tab or Y
        btst    #3,INP_KEYS+5(a0)               ; Tab ($2B)
        bne.s   .log
        btst    #3,INP_PAD+PAD_BUTTONS+1(a0)    ; PAD_Y
        beq.s   .nolog
.log:   moveq   #1,d2
.nolog: move.b  log_held,d3
        move.b  d2,log_held
        not.b   d3
        and.b   d2,d3
        move.b  d3,log_new
        moveq   #0,d2                           ; the map: M or B
        btst    #0,INP_KEYS+2(a0)               ; M ($10)
        bne.s   .map
        btst    #1,INP_PAD+PAD_BUTTONS+1(a0)    ; PAD_B
        beq.s   .nomap
.map:   moveq   #1,d2
.nomap: move.b  map_held,d3
        move.b  d2,map_held
        not.b   d3
        and.b   d2,d3
        move.b  d3,map_new
        moveq   #0,d2                           ; the radio: R or the left shoulder button
        btst    #5,INP_KEYS+2(a0)               ; R ($15)
        bne.s   .radio
        btst    #4,INP_PAD+PAD_BUTTONS+1(a0)    ; PAD_LB
        beq.s   .noradio
.radio: moveq   #1,d2
.noradio:
        move.b  radio_held,d3
        move.b  d2,radio_held
        not.b   d3
        and.b   d2,d3
        move.b  d3,radio_new
        move.b  joy,d1
        move.b  d0,joy
        not.b   d1
        and.b   d0,d1
        move.b  d1,joy_new
        movem.l (sp)+,d0-d3/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Sound
; ════════════════════════════════════════════════════════════════════════

; The bunker's hum: a low saw through a slowly opening and closing filter, and a sine breathing over it
init_sound:
        movem.l d0/a0,-(sp)
        lea     AUD+AUD_GLOBAL,a0
        move.l  #85<<16,AUD_REVERB_SIZE(a0)     ; a big, empty place
        move.l  #40<<16,AUD_REVERB_DAMP(a0)
        lea     AUD+(V_DRONE*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SAW,AUD_WAVE(a0)
        move.l  #33<<16,AUD_PITCH(a0)           ; A1
        move.l  #11<<16,AUD_VOLUME(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #260<<16,AUD_CUTOFF(a0)
        move.l  #45<<16,AUD_RESONANCE(a0)
        move.l  #(LFO_SINE|(LFOT_CUTOFF<<8)),AUD_LFO1(a0)
        move.l  #$1400,AUD_LFO1_RATE(a0)        ; 0.08 Hz
        move.l  #14<<16,AUD_LFO1_DEPTH(a0)
        move.l  #3000<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #2000<<16,AUD_RELEASE(a0)
        move.l  #40<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD+(V_DRONE2*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_SINE,AUD_WAVE(a0)
        move.l  #40<<16,AUD_PITCH(a0)           ; E2, a fifth over it, wavering
        move.l  #7<<16,AUD_VOLUME(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #(LFO_SINE|(LFOT_VOLUME<<8)),AUD_LFO1(a0)
        move.l  #$4CCC,AUD_LFO1_RATE(a0)        ; 0.3 Hz
        move.l  #80<<16,AUD_LFO1_DEPTH(a0)
        move.l  #12<<16,AUD_VIB_DEPTH(a0)
        move.l  #$8000,AUD_VIB_RATE(a0)
        move.l  #4000<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #2000<<16,AUD_RELEASE(a0)
        move.l  #60<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD+(V_SHIP*AUD_VOICE),a0       ; the ship's heart (its volume: ship_hum)
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        move.l  #35<<16,AUD_PITCH(a0)           ; B1, against the hum's A
        clr.l   AUD_VOLUME(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #(LFO_SINE|(LFOT_VOLUME<<8)),AUD_LFO1(a0)
        move.l  #$E000,AUD_LFO1_RATE(a0)        ; 0.9 Hz
        move.l  #70<<16,AUD_LFO1_DEPTH(a0)
        move.l  #20<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #400<<16,AUD_RELEASE(a0)
        move.l  #60<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     AUD+(V_RADIO*AUD_VOICE),a0      ; the radio's voice: speech, thin, as through a small speaker
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #2,AUD_SMP_FORMAT(a0)
        move.l  #60<<16,AUD_PITCH(a0)
        move.l  #60<<16,AUD_SMP_NOTE(a0)
        move.l  #80<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        clr.l   AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #80<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #2600<<16,AUD_CUTOFF(a0)
        move.l  #40<<16,AUD_RESONANCE(a0)
        move.l  #12<<16,AUD_REVERB_SEND(a0)
        lea     AUD+(V_STATIC*AUD_VOICE),a0     ; its hiss, crackling
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_NOISE,AUD_WAVE(a0)
        move.l  #88<<16,AUD_PITCH(a0)
        move.l  #5<<16,AUD_VOLUME(a0)
        move.l  #FILTER_BAND,AUD_FILTER(a0)
        move.l  #2400<<16,AUD_CUTOFF(a0)
        move.l  #15<<16,AUD_RESONANCE(a0)
        move.l  #(LFO_RANDOM|(LFOT_VOLUME<<8)),AUD_LFO1(a0)
        move.l  #11<<16,AUD_LFO1_RATE(a0)
        move.l  #70<<16,AUD_LFO1_DEPTH(a0)
        move.l  #300<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #300<<16,AUD_RELEASE(a0)
        move.l  #8<<16,AUD_REVERB_SEND(a0)
        movem.l (sp)+,d0/a0
        rts

; The bunker's hum heard, or not (the operator's)
ambience:
        movem.l d0,-(sp)
        moveq   #0,d0
        tst.b   opts+OPT_HUM
        beq.s   .set
        moveq   #11,d0
.set:   swap    d0
        move.l  d0,AUD+(V_DRONE*AUD_VOICE)+AUD_VOLUME
        lsr.l   #1,d0
        and.l   #$FFFF0000,d0
        move.l  d0,AUD+(V_DRONE2*AUD_VOICE)+AUD_VOLUME
        movem.l (sp)+,d0
        rts

; ── The radio ──────────────────────────────────────────────────────────

; Each frame: R or LB turns it off and on; while it is on it hisses, and in a while the next voice comes through
; (the host speaks it into radio_buf: HOST_SAY), its words under the picture as it speaks, and the listener hears
; it. Its lines in turn, the last over and over
radio:  movem.l d0-d2/a0-a2,-(sp)
        tst.w   has_radio
        beq     .done
        tst.b   radio_new
        beq.s   .kept
        moveq   #2,d0                           ; (its click)
        bsr     sfx
        eor.w   #1,radio_on
        bsr     radio_switch
        tst.w   radio_on
        bne.s   .kept
        tst.w   radio_talk                      ; off in the middle of a voice: its words go too
        beq.s   .kept
        clr.w   radio_talk
        clr.w   msg_t
.kept:  tst.w   radio_on
        beq     .done
        tst.w   radio_talk                      ; a voice speaking
        beq.s   .quiet
        subq.w  #1,radio_talk
        bra     .done
.quiet: subq.w  #1,radio_t
        bgt     .done
        move.w  radio_next,d0                   ; the next line (the last again and again)
        move.w  d0,d1
        addq.w  #1,d1
        cmp.w   #RADIO_LINES,d1
        bhs.s   .last
        move.w  d1,radio_next
.last:  lea     radio_lines(pc),a1
        mulu.w  #RL_SIZE,d0
        add.l   d0,a1
        move.l  (a1),a0                         ; its words …
        lea     radio_block,a2
        move.l  a0,SPK_TEXT(a2)
        moveq   #-1,d1
.len:   addq.l  #1,d1
        tst.b   (a0,d1.l)
        bne.s   .len
        move.l  d1,SPK_LENGTH(a2)
        move.l  4(a1),SPK_PITCH(a2)             ; … and its voice
        move.l  8(a1),SPK_SPEED(a2)
        move.l  12(a1),SPK_THROAT(a2)
        move.l  16(a1),SPK_MELODY(a2)
        move.l  a2,HOST+HOST_ARG0
        move.l  #radio_buf,HOST+HOST_ARG1
        move.l  #RADIO_ROOM,HOST+HOST_ARG2
        move.l  #HOST_SAY,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        ble.s   .again                          ; (nothing came through)
        lea     AUD+(V_RADIO*AUD_VOICE),a2
        move.l  #CMD_CUT,AUD_CMD(a2)
        move.l  #radio_buf+8,AUD_SMP_ADDR(a2)
        move.l  radio_buf,AUD_SMP_LENGTH(a2)
        move.l  radio_buf+4,AUD_SMP_RATE(a2)
        clr.l   AUD_LOOP_START(a2)
        clr.l   AUD_LOOP_END(a2)
        move.l  #CMD_KEYON,AUD_CMD(a2)
        move.l  radio_buf,d1                    ; as long as it speaks, and a little after: its words shown
        mulu.l  #60,d1
        divu.l  radio_buf+4,d1
        add.l   #40,d1
        move.w  d1,radio_talk
        move.l  a0,msg
        move.w  d1,msg_t
        moveq   #RADIO_NOISE,d0                 ; and it is heard
        bsr     noise
.again: bsr     random                          ; the next in a while
        and.l   #$FFFF,d0
        divu.w  #RADIO_GAP_R,d0
        swap    d0
        add.w   #RADIO_GAP,d0
        move.w  d0,radio_t
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Its hiss on or off, as radio_on says (a voice speaking stops with it)
radio_switch:
        tst.w   radio_on
        beq.s   radio_quiet
        move.l  #CMD_KEYON,AUD+(V_STATIC*AUD_VOICE)+AUD_CMD
        rts
; Silent: its hiss and its voice
radio_quiet:
        tst.w   has_radio
        bne.s   .found
        clr.w   radio_on
.found: clr.w   radio_talk
        move.l  #CMD_KEYOFF,AUD+(V_STATIC*AUD_VOICE)+AUD_CMD
        move.l  #CMD_CUT,AUD+(V_RADIO*AUD_VOICE)+AUD_CMD
        rts

; What comes through, in turn: the words (they are also shown, at most some 48 letters), and the voice
radio_lines:
        dc.l    rl_1,185<<16,$10000,$12666,$10000       ; a woman, far off
        dc.l    rl_2,92<<16,$F333,$F333,$10000          ; a man
        dc.l    rl_3,185<<16,$10000,$12666,$10000
        dc.l    rl_4,92<<16,$F333,$F333,$13333
        dc.l    rl_5,185<<16,$E666,$12666,$10000
        dc.l    rl_6,100<<16,$D999,$E666,$4CCC          ; it, in Tomas's voice
        dc.l    rl_7,120<<16,$10000,$10000,-1           ; a beacon, over and over
RADIO_LINES     equ     7

; D0 = which: 0 a footstep, 1 a heartbeat, 2 the torch's click, 3 a thing taken, 4 hurt, 5 a creature seen near,
; 6 locked, 7 out, 8 a door opening, 9 a door shut, 10 a shot, 11 empty, 12 a creature hit, 13 a creature dead,
; 14 the listener's growl, 15 a bottle thrown, 16 a bottle smashed, 17 its ring, 18 a bunk's blankets, 19 a tank's liquid, 20 a knock, 21 the power, 22 it dips,
; 23 claws at a door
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
        move.l  #60<<16,AUD_RELEASE(a0)
        clr.l   AUD_PAN(a0)
        move.l  #FILTER_OFF,AUD_FILTER(a0)
        move.l  #35<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        lea     sfx_state,a1                    ; its sweep, frame by frame
        sub.w   #SFX_FIRST,d0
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
        moveq   #7,d0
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

; voice.w, wave.w, pitch.l (semitones 16.16), sweep.l (a frame), volume.l, decay.l (ms), frames.w
SFX_SIZE        equ     24
sfx_table:
        dc.w    24,WAVE_NOISE
        dc.l    84<<16,-$20000,9<<16,45<<16
        dc.w    2,0                             ; a footstep
        dc.w    25,WAVE_SINE
        dc.l    38<<16,-$8000,70<<16,160<<16
        dc.w    7,0                             ; a heartbeat
        dc.w    26,WAVE_SQUARE
        dc.l    96<<16,0,10<<16,25<<16
        dc.w    1,0                             ; the torch's click
        dc.w    27,WAVE_TRIANGLE
        dc.l    76<<16,$6000,26<<16,380<<16
        dc.w    14,0                            ; a thing taken
        dc.w    28,WAVE_NOISE
        dc.l    66<<16,-$10000,60<<16,600<<16
        dc.w    30,0                            ; hurt
        dc.w    29,WAVE_SAWTRI
        dc.l    90<<16,-$C000,36<<16,800<<16
        dc.w    40,0                            ; a creature seen near: its scream
        dc.w    26,WAVE_SQUARE
        dc.l    45<<16,0,28<<16,220<<16
        dc.w    10,0                            ; locked
        dc.w    27,WAVE_PULSESAWTRI
        dc.l    64<<16,$4000,32<<16,1400<<16
        dc.w    60,0                            ; out
        dc.w    30,WAVE_SAWTRI
        dc.l    50<<16,$2800,18<<16,700<<16
        dc.w    26,0                            ; a door opening: its creak
        dc.w    30,WAVE_NOISE
        dc.l    38<<16,-$8000,44<<16,220<<16
        dc.w    8,0                             ; a door shut
        dc.w    31,WAVE_NOISE
        dc.l    56<<16,-$30000,95<<16,300<<16
        dc.w    6,0                             ; a shot
        dc.w    26,WAVE_SQUARE
        dc.l    100<<16,0,12<<16,12<<16
        dc.w    1,0                             ; empty: a click
        dc.w    29,WAVE_SAWTRI
        dc.l    82<<16,-$14000,34<<16,260<<16
        dc.w    10,0                            ; a creature hit
        dc.w    29,WAVE_NOISE
        dc.l    74<<16,-$A000,48<<16,700<<16
        dc.w    30,0                            ; a creature dead
        dc.w    29,WAVE_SAWTRI
        dc.l    31<<16,$1800,55<<16,1100<<16
        dc.w    50,0                            ; the listener has heard you: its growl
        dc.w    27,WAVE_NOISE
        dc.l    62<<16,$8000,16<<16,160<<16
        dc.w    9,0                             ; a bottle thrown
        dc.w    30,WAVE_NOISE
        dc.l    108<<16,-$4000,64<<16,240<<16
        dc.w    12,0                            ; smashed …
        dc.w    26,WAVE_TRIANGLE
        dc.l    109<<16,-$3000,24<<16,420<<16
        dc.w    16,0                            ; … and its ring
        dc.w    30,WAVE_NOISE
        dc.l    70<<16,$3000,16<<16,260<<16
        dc.w    12,0                            ; a bunk's blankets
        dc.w    28,WAVE_NOISE
        dc.l    72<<16,-$9000,58<<16,900<<16
        dc.w    44,0                            ; a tank's liquid
        dc.w    30,WAVE_NOISE
        dc.l    34<<16,-$C000,90<<16,150<<16
        dc.w    7,0                             ; a knock, a heavy foot on the stairs
        dc.w    31,WAVE_SQUARE
        dc.l    26<<16,-$6000,46<<16,260<<16
        dc.w    12,0                            ; the power, on or out
        dc.w    31,WAVE_SAW
        dc.l    43<<16,$0800,16<<16,900<<16
        dc.w    40,0                            ; … dipping
        dc.w    29,WAVE_NOISE
        dc.l    100<<16,-$40000,30<<16,70<<16
        dc.w    4,0                             ; claws at a door

; ════════════════════════════════════════════════════════════════════════
; The bunker, a map a floor: change them and build (the letters are in the header). A < must have a > at the same
; place a floor up, and a > a < a floor down
; ════════════════════════════════════════════════════════════════════════

map_level3:     dc.b    "########################################",0
                dc.b    "#B:::::::::::W###,A,,,,,,,,,,##E,,,,,,,#",0
                dc.b    "#:::HHHHHiHH::###,,==,==,==,O##,,,,,,<,#",0
                dc.b    "#:HHiiiiiiiHH:###,,==,==,==,,##,,,,,,,,#",0
                dc.b    "#:HiiiiQiiiiH:###,,==,==,==,,##,,,,,,,,#",0
                dc.b    "#:Hiii0iiiMiH:###,O,,,,B,,,M,##,,7,,,,,#",0
                dc.b    "#::HHiiiiiHH::###,,==,==,==,,##,,,,,,,W#",0
                dc.b    "#:::HHiiHHH:::###,,==,==,==,O#####::####",0
                dc.b    "#:::::::::::::###,,==,==,==,,#####::####",0
                dc.b    "#######::########W,,,,,,O,,,,#####::####",0
                dc.b    "#######::#############D###########::####",0
                dc.b    "#######::#############::##########::####",0
                dc.b    "#######:::::::::::::::::::::*:::::::####",0
                dc.b    "#######:::::::::::::*:::::::::::::::####",0
                dc.b    "##################:#######:#######::####",0
                dc.b    "##############W:::::::::::::::##,,,,,,W#",0
                dc.b    "#W,,,C,,,,####:::::t::::::::::##,C,,,,,#",0
                dc.b    "#,,,,,,,,,####:::#:::#:::#::::##,,,,,,,#",0
                dc.b    "#,O,,,,,,,D:*:::*:::L:::::::::##,,==,,,#",0
                dc.b    "#,,,,,,*,,#:::::::::::::::::::D:,,,,,,,#",0
                dc.b    "#,,,,,*,,,####:8:#:::#:::#:t::##,,,,,=,#",0
                dc.b    "#,,,,,,,,,####::t::::::T::::::##,,=,,,,#",0
                dc.b    "#,,X,,,,,,####:::::::::::::::W##,,,,,,,#",0
                dc.b    "#,,,,,9,,W######################,A,,,M,#",0
                dc.b    "#,,,,,,,,,######################,,,,,,,#",0
                dc.b    "########################################",0

map_level2:     dc.b    "########################################",0
                dc.b    "#~~~~CCC~~W=..CC...W=,,,,O,,,,#,,,,,,,,#",0
                dc.b    "#~~~~~~~~~~=........=,,t,,,,,,#,,,,,,>,#",0
                dc.b    "#~~~<~~~~~~=....M...D,,,,,,B,,#,,,,,,,,#",0
                dc.b    "#~~~~~~~~~~D........=,,,,,,,,,#,,,,,,,,#",0
                dc.b    "#~~~~~O~~~~=........=,,,T,,,,,#,,,,,,,,#",0
                dc.b    "#~~~~~~~M~~=.A...2..=,,,,,,,A,#,,,,,,,,#",0
                dc.b    "#W~~~~~~~~~=........=W,,,,,,,,#,,,,,,,W#",0
                dc.b    "#====.=========.=========.=====,,,,,,,,#",0
                dc.b    "#.........*....................###D#####",0
                dc.b    "#.......**..........A..................#",0
                dc.b    "#=====D===========D============.=======#",0
                dc.b    "#W~~~~~~~~~~~=C,,,,,,,,=E.............W#",0
                dc.b    "#~~~~~~~~~~~~=,,,,M*,T,=......O.....A..#",0
                dc.b    "#~~T~~T~~~t~~=,,*,,,,,,=...............#",0
                dc.b    "#~~~~~~~~M~~~=,,,*,,,,,=....#.....#....#",0
                dc.b    "#~~~~~~~~~~~~D,,,,,,,,,=...............#",0
                dc.b    "#~~T~~T~~~T~~=,,,,,,,,,=...............#",0
                dc.b    "#~~~~~~~~~~~~=,,,,,,,,,=W..............#",0
                dc.b    "#~~~~~~~~~~~~=====D=====............R..#",0
                dc.b    "#~~T~~t~~~T~~=,,,,,,,,W=....#.=====....#",0
                dc.b    "#~~~~~~~~~~~~=,,,,,,,,,=....1.=...=....#",0
                dc.b    "#~~B~~~~~~~~~=,,,,,,,,,D......D.P.=....#",0
                dc.b    "#~~~~~~~3~~~~=,,,,,,B,,=......=...=..<.#",0
                dc.b    "#~~~~~~~~~~~W=,,,,,,,,,=......=.Ss=....#",0
                dc.b    "########################################",0

map_level1:     dc.b    "########################################",0
                dc.b    "#~~~~~~~~~W=O,,,,,,=..........=~~~~C~~W#",0
                dc.b    "#~~~~~~~~~~=,,,,,B,=..M.....5.=~~~~~~~~#",0
                dc.b    "#~~~>~~~~~~=,,*,,,,=...~~~~~..=~~~~~B~~#",0
                dc.b    "#~~~~~~~~~~=,,,*,,,=...~~K~~..=Ss~~~~~~#",0
                dc.b    "#~~~~~~~~~~=,,,,,,,=...~~~~~..=Ss~~~~~~#",0
                dc.b    "#~~~~~~~~~~=,M,*,,,=Ss......M.=~~~~~~~~#",0
                dc.b    "#~~~~~~~~~~=,,,,,,,=..........=~~~~~~~~#",0
                dc.b    "#====D=========D=========D=====~~~~~~6~#",0
                dc.b    "#W.............*........*.....=~~~~~~~~#",0
                dc.b    "#.................*...........D~~~~~~~~#",0
                dc.b    "#====.==========D=========.============#",0
                dc.b    "#........W=~~~~~~~~~~O=W..............E#",0
                dc.b    "#.........=Ss~~~~~~~4~=................#",0
                dc.b    "#..==..=..=~~A~~~~~~~~=................#",0
                dc.b    "#.........=~~~~~~~~~M~=.....======.....#",0
                dc.b    "#.........=Ss~~~~~~~~~=.....======.....#",0
                dc.b    "#..=..==..=~~~~~~~~~~~=.....======....W#",0
                dc.b    "#.........======D======.....======.....#",0
                dc.b    "#.........=W,,,,,,,,,,=.....======.....#",0
                dc.b    "#...=..=..=,,,,,,,,,,,=.....======.....#",0
                dc.b    "#......=..D,,,,,,,,,,,D................#",0
                dc.b    "#.=...M...=,,,,,,,,,,,=................#",0
                dc.b    "#.......F.=,,,,,,,,,,,=..............>.#",0
                dc.b    "#.A.......=,,,,,,,,,,,=..........O.....#",0
                dc.b    "########################################",0

txt_title:      dc.b    "D A R K   C O R N E R S",0
txt_tagline:    dc.b    "Find the card. Get out. Keep your light on them.",0
txt_story:      dc.b    "Thirty years after the sky burned",0
txt_keys:       dc.b    "WASD move - mouse aims - Space shoots",0
                dc.b    "Shift creeps - E opens doors and hides",0
                dc.b    "Q throws - F torch - Tab logs - M map",0
txt_pad:        dc.b    "Left stick moves - right aims - RT shoots",0
                dc.b    "Push it a little to creep - A opens, hides",0
                dc.b    "X throws - RB torch - Y logs - B map",0
txt_start:      dc.b    "Space or A to start",0
txt_battery:    dc.b    "A battery",0
txt_ammo:       dc.b    "Bullets",0
txt_bottle:     dc.b    "A bottle",0
txt_asleep:     dc.b    "It was only asleep.",0
txt_ship:       dc.b    "Older than the mountain. It is warm.",0
txt_wake:       dc.b    "You wake in a cell. The door is not locked.",0
txt_log:        dc.b    "LOG ",0
txt_of:         dc.b    " of ",0
txt_logs:       dc.b    " logs read",0
txt_turn:       dc.b    " found - Left/Right - E or A closes",0
txt_end:        dc.b    "The hill is green, and you do not know why",0
                dc.b    "that makes you want to cry.",0
txt_end_free:   dc.b    "The hill is green. You were never the last one.",0
                dc.b    "Behind you the tunnel is silent.",0
txt_end_hum:    dc.b    "The hill is green. It hums in your hand,",0
                dc.b    "and in the tunnel something hums back.",0
txt_end_all:    dc.b    "You were never the last one. Nor is he, now.",0
                dc.b    "In the tunnel behind you, Tomas says thank you.",0
txt_hums:       dc.b    "It hums. He hears it wherever you are.",0
txt_give:       dc.b    "E or A: give it back",0
txt_given:      dc.b    "The heart takes it back. He has lost you.",0
txt_letin:      dc.b    '"Let me in."',0
txt_hide:       dc.b    "E or A: hide",0
txt_hidden:     dc.b    "Hidden. E or A: come out",0
txt_saw:        dc.b    "It saw you.",0
txt_key:        dc.b    "The director's card. The way out is on level 3.",0
txt_level3:     dc.b    "Level 3: the mine",0
txt_listens:    dc.b    "Level 3. It is blind. It listens.",0
txt_level2:     dc.b    "Level 2: the laboratories",0
txt_level1:     dc.b    "Level 1: the quarters",0
txt_locked:     dc.b    "Locked. It wants the director's card.",0
txt_hkey:       dc.b    "CARD",0
txt_hfuse:      dc.b    "FUSE",0
txt_fuse:       dc.b    "A fuse. There is a box on every level.",0
txt_radio:      dc.b    "A radio. It hisses. R or LB turns it off.",0
txt_hradio:     dc.b    "RADIO",0
rl_1:           dc.b    "Mountain station, this is Valley Camp. Over.",0
rl_2:           dc.b    "The air up here is clean. It has been for years.",0
rl_3:           dc.b    "Our runner went to your door. Are they with you?",0
rl_4:           dc.b    "Director Hale. We know you hear us. Open up.",0
rl_5:           dc.b    "The old mine comes out on the green hillside.",0
rl_6:           dc.b    "Hello? It is Tomas. I can hear you breathing.",0
rl_7:           dc.b    "Valley Camp. Food and doctors. Follow the river.",0
txt_nofuse:     dc.b    "The fuse is gone.",0
txt_power:      dc.b    "The power hums. It will not hold for long.",0
txt_pulled:     dc.b    "You take the fuse. Dark again.",0
txt_dead:       dc.b    "You did not get out",0
txt_out:        dc.b    "You got out",0
txt_time:       dc.b    "in ",0
txt_again:      dc.b    "Space or A",0
txt_service:    dc.b    "OPERATOR SETTINGS",0
txt_svc_keys:   dc.b    "Up/Down - Left/Right - Space - Esc",0
txt_done:       dc.b    "DONE",0
cfg_name:       dc.b    "darkcorners.cfg",0
rec_name:       dc.b    "darkcorners.hi",0
txt_best:       dc.b    "Best ",0
txt_record:     dc.b    "The fastest yet",0
txt_scratch:    dc.b    "Something scratches at the door.",0

; the logs: each its heading and its lines (at most ten, of some 45 letters), an empty one last
log1:           dc.b    "NOTICE TO ALL STAFF",0
                dc.b    "The power is failing. Carry a torch, always.",0
                dc.b    "They stand still in the light. We do not",0
                dc.b    "know why. Do not turn your back on one.",0
                dc.b    " ",0
                dc.b    "The main door on level 1 is welded shut, and",0
                dc.b    "it stays shut. There is nothing out there.",0
                dc.b    " ",0
                dc.b    "- Hale, director",0,0
log2:           dc.b    "DR LIND, DAY 1",0
                dc.b    "Thirty years since the sky burned, and we",0
                dc.b    "still live like moles. We dug for water and",0
                dc.b    "hit metal. It is a ship, older than the",0
                dc.b    "mountain on top of it.",0
                dc.b    " ",0
                dc.b    "Something inside it was only asleep. Hale",0
                dc.b    "says it will save what is left of us, and",0
                dc.b    "looked hungry saying it.",0,0
log3:           dc.b    "DR LIND, DAY 40",0
                dc.b    "The tanks are full. They grow from nothing,",0
                dc.b    "a pinch of black dust and some warmth.",0
                dc.b    " ",0
                dc.b    "There is no sun where they come from. Light",0
                dc.b    "does not hurt them. It makes them wait, and",0
                dc.b    "they are very good at waiting.",0
                dc.b    " ",0
                dc.b    "If a tank leaks they all come to drink, and",0
                dc.b    "see nothing else. I ran past six of them.",0
                dc.b    "I have begun to sleep with the lamp on.",0,0
log4:           dc.b    "TOMAS, SOUND TECHNICIAN",0
                dc.b    "I play them tones through the glass. Last",0
                dc.b    "night one of them answered, in my voice.",0
                dc.b    " ",0
                dc.b    "Lind wants me to stop. Hale wants me to go",0
                dc.b    "on. My eyes hurt in the light now, and I can",0
                dc.b    "hear people breathing in other rooms.",0
                dc.b    " ",0
                dc.b    "I have not told anyone.",0,0
log5:           dc.b    "A CHILD'S DRAWING",0
                dc.b    "A yellow sun over a green hill. Four people",0
                dc.b    "holding hands, and behind them a fifth, who",0
                dc.b    "has no eyes.",0
                dc.b    " ",0
                dc.b    "On the back, in a grown-up's hand:",0
                dc.b    "She was born down here. Who told her that",0
                dc.b    "the hill is green?",0,0
log6:           dc.b    "HALE, PRIVATE",0
                dc.b    "Someone knocked on the main door today. From",0
                dc.b    "the outside. No mask, no burns. Healthy.",0
                dc.b    " ",0
                dc.b    "If the others hear that the air is clean",0
                dc.b    "they will leave, and the work is not done.",0
                dc.b    "The door is welded now. The stranger is in",0
                dc.b    "the cell on level 2, and remembers nothing",0
                dc.b    "after what I gave them.",0,0
log7:           dc.b    "DR LIND, DAY 97",0
                dc.b    "Tomas is gone, and he is not gone. It still",0
                dc.b    "wears his ring.",0
                dc.b    " ",0
                dc.b    "It cannot see me, but it comes if I drop a",0
                dc.b    "spoon. So I carry my shoes in my hand, and",0
                dc.b    "when it is near I throw something far away",0
                dc.b    "and tell him I am sorry.",0,0
log8:           dc.b    "WATCH LOG, LEVEL 3",0
                dc.b    "22.10  Lights out. The fuse is gone.",0
                dc.b    "22.11  Glass breaking.",0
                dc.b    "22.14  All doors shut. They cannot open them.",0
                dc.b    "22.31  They stand outside and wait.",0
                dc.b    "22.40  Something knocks and asks to be let",0
                dc.b    "in. It sounds just like Tomas.",0
                dc.b    "22.41",0,0
log9:           dc.b    "TO THE STRANGER IN THE CELL",0
                dc.b    "It was I who unlocked your door. The old mine",0
                dc.b    "goes from this hatch to the hillside, but it",0
                dc.b    "wants the director's card.",0
                dc.b    " ",0
                dc.b    "You came from outside, so there are others.",0
                dc.b    "Go and tell them we are here. And do not let",0
                dc.b    "anything follow you out.",0
                dc.b    " ",0
                dc.b    "- Mara Lind",0,0
log10:          dc.b    "A BLACK SPLINTER, WARM IN YOUR HAND",0
                dc.b    "You hear it, but not with your ears.",0
                dc.b    " ",0
                dc.b    "we are seed. we fell asleep in the dark to",0
                dc.b    "wait for a sun to go out, as we do.",0
                dc.b    "they woke us early. we are hungry, and your",0
                dc.b    "sun still burns.",0
                dc.b    " ",0
                dc.b    "one of us has a voice now. it is called",0
                dc.b    "Tomas. it would like to go up with you.",0,0
sl_speed:       dc.b    "CREATURES' SPEED",0
sl_shots:       dc.b    "SHOTS TO KILL ONE",0
sl_ammo:        dc.b    "BULLETS AT THE START",0
sl_box:         dc.b    "BULLETS IN A BOX",0
sl_health:      dc.b    "LIVES",0
sl_drain:       dc.b    "BATTERY",0
sl_beam:        dc.b    "TORCH'S REACH",0
sl_dark:        dc.b    "DARKNESS",0
sl_freeze:      dc.b    "STILL IN THE LIGHT",0
sl_hunt:        dc.b    "THEY SENSE YOU AT",0
sl_heart:       dc.b    "HEARTBEAT",0
sl_hum:         dc.b    "THE BUNKER'S HUM",0
sl_god:         dc.b    "INVINCIBLE",0
sl_sound:       dc.b    "SOUND TEST",0
sl_ears:        dc.b    "THE LISTENER'S EARS",0
sl_factory:     dc.b    "FACTORY SETTINGS",0
sl_exit:        dc.b    "EXIT",0
sv_never:       dc.b    "NEVER RUNS DOWN",0
sv_slow:        dc.b    "SLOW",0
sv_normal:      dc.b    "NORMAL",0
sv_fast:        dc.b    "FAST",0
sv_sharp:       dc.b    "SHARP",0
sv_dull:        dc.b    "DULL",0
sv_deaf:        dc.b    "DEAF",0
sv_dim:         dc.b    "DIM",0
sv_darkest:     dc.b    "DARK",0
sv_black:       dc.b    "PITCH BLACK",0
sv_no:          dc.b    "NO",0
sv_yes:         dc.b    "YES",0
sv_off:         dc.b    "OFF",0
sv_on:          dc.b    "ON",0
        even
sn_drain:       dc.l    sv_never,sv_slow,sv_normal,sv_fast
sn_dark:        dc.l    sv_dim,sv_darkest,sv_black
sn_ears:        dc.l    sv_normal,sv_sharp,sv_dull,sv_deaf
maps:           dc.l    map_level3,map_level2,map_level1
logs:           dc.l    log1,log2,log3,log4,log5,log6,log7,log8,log9,log10
floor_names:    dc.l    txt_level3,txt_level2,txt_level1
sn_yesno:       dc.l    sv_no,sv_yes
sn_onoff:       dc.l    sv_off,sv_on

; the menu's lines: its words, its setting (OPT_…), how its value shows, how many values, a number's first and
; step, names' table or a deed's routine (0: EXIT)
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
        dc.l    sl_speed
        dc.b    OPT_SPEED,MK_PERCENT
        dc.w    7,50,25
        dc.l    0
        dc.l    sl_shots
        dc.b    OPT_SHOTS,MK_NUMBER
        dc.w    5,1,1
        dc.l    0
        dc.l    sl_ammo
        dc.b    OPT_AMMO,MK_NUMBER
        dc.w    5,0,6
        dc.l    0
        dc.l    sl_box
        dc.b    OPT_BOX,MK_NUMBER
        dc.w    4,3,3
        dc.l    0
        dc.l    sl_health
        dc.b    OPT_HEALTH,MK_NUMBER
        dc.w    5,1,1
        dc.l    0
        dc.l    sl_drain
        dc.b    OPT_DRAIN,MK_NAMES
        dc.w    4,0,0
        dc.l    sn_drain
        dc.l    sl_beam
        dc.b    OPT_BEAM,MK_PERCENT
        dc.w    5,60,20
        dc.l    0
        dc.l    sl_dark
        dc.b    OPT_DARK,MK_NAMES
        dc.w    3,0,0
        dc.l    sn_dark
        dc.l    sl_freeze
        dc.b    OPT_FREEZE,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_yesno
        dc.l    sl_hunt
        dc.b    OPT_HUNT,MK_NUMBER
        dc.w    7,6,4
        dc.l    0
        dc.l    sl_ears
        dc.b    OPT_EARS,MK_NAMES
        dc.w    4,0,0
        dc.l    sn_ears
        dc.l    sl_heart
        dc.b    OPT_HEART,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_onoff
        dc.l    sl_hum
        dc.b    OPT_HUM,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_onoff
        dc.l    sl_god
        dc.b    OPT_GOD,MK_NAMES
        dc.w    2,0,0
        dc.l    sn_yesno
        dc.l    sl_sound
        dc.b    OPT_SOUND,MK_NUMBER
        dc.w    23,0,1
        dc.l    0
        dc.l    sl_factory
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    svc_factory
        dc.l    sl_exit
        dc.b    -1,MK_ACTION
        dc.w    0,0,0
        dc.l    0

        data
        even
palette:        incbin  "palette.bin"
floor_tiles:    incbin  "floor.bin"
sprites:        incbin  "sprites.bin"
        even
sine:           incbin  "sine.bin"
atan:           incbin  "atan.bin"
rays:           incbin  "rays.bin"
cells:          incbin  "cells.bin"
dither:         incbin  "dither.bin"
order:          incbin  "order.bin"

        bss
        even
frame:          ds.l    1
seed:           ds.l    1
play_t:         ds.l    1                       ; frames played
back:           ds.l    1                       ; the screen drawn into
px:             ds.l    1                       ; you: where (1/256 pixels) …
py:             ds.l    1
pdir:           ds.w    1                       ; … the way the torch points (65536ths of a turn) …
walk_dir:       ds.w    1                       ; … and the way you last went
pcx:            ds.w    1                       ; your cell
pcy:            ds.w    1
cam_x:          ds.l    1                       ; the screen's top left in the bunker, pixels
cam_y:          ds.l    1
state:          ds.w    1
battery:        ds.w    1                       ; 0–1000
torch_on:       ds.w    1
drain_t:        ds.w    1
flicker:        ds.w    1                       ; 1: the torch flickers this frame (one darker)
health:         ds.w    1                       ; 0–3
hurt_t:         ds.w    1
flash_t:        ds.w    1
has_key:        ds.w    1
got_out:        ds.w    1
locked_said:    ds.w    1
exit_cell:      ds.w    1
msg:            ds.l    1
msg_t:          ds.w    1
step_t:         ds.w    1
beat_t:         ds.w    1
mouse_x:        ds.w    1
mouse_y:        ds.w    1
mouse_t:        ds.w    1                       ; frames the mouse still aims the torch
cone_b:         ds.w    1                       ; the beam's length the torch's table is for
flow_cell:      ds.w    1                       ; the cell flow is to
in_beam:        ds.w    1                       ; light_at: 1 if the torch's beam lights the place
walking:        ds.w    1                       ; 1: you walked this frame
stick_aim:      ds.w    1                       ; 1: the right stick aims the torch (kept where it was let go)
keys_dir:       ds.b    1                       ; ≠ 0: the keyboard's arrows or W, A, S, D held
use_held:       ds.b    1                       ; E or A held …
use_new:        ds.b    1                       ; … and pressed this frame
        even
ammo:           ds.w    1                       ; your bullets
shot_t:         ds.w    1                       ; frames to the next shot
muzzle_t:       ds.w    1                       ; frames left of a shot's flash
tracer_t:       ds.w    1                       ; … and of its trace, to here on the screen:
tracer_x:       ds.w    1
tracer_y:       ds.w    1
joy:            ds.b    1
joy_new:        ds.b    1
quad_colour:    ds.b    1
        even
q_top:          ds.w    1
q_bottom:       ds.w    1
quad_pts:       ds.w    8
wx0:            ds.w    1                       ; a wall's foot …
wy0:            ds.w    1
wx1:            ds.w    1
wy1:            ds.w    1
rx0:            ds.w    1                       ; … and top, on the screen
ry0:            ds.w    1
rx1:            ds.w    1
ry1:            ds.w    1
ray_fx:         ds.l    1
ray_fy:         ds.l    1
ray_cell:       ds.l    1
ray_n:          ds.w    1
line_buf:       ds.b    64
        even
sfx_state:      ds.b    12*8
creature_list:  ds.b    MAX_CREATURES*CR_SIZE
thing_list:     ds.b    MAX_THINGS*TH_SIZE
        even
hit:            ds.w    RAYS                    ; how far each ray went, pixels
limit:          ds.b    RAYS                    ; how far the light goes that way on the screen
cone:           ds.b    3*64
cone_side:      ds.b    256
lgrid:          ds.b    (GRID_W+1)*(GRID_H+1)
        even
span_l:         ds.w    SH
span_r:         ds.w    SH
spr_shadow:     ds.b    NSPR*VID_SPRITE_SIZE
grid:           ds.b    MAP_W*MAP_H
        even
flow:           ds.w    MAP_W*MAP_H
queue:          ds.w    MAP_W*MAP_H
screen1:        ds.b    SW*SH
screen2:        ds.b    SW*SH
floor_buf:      ds.b    FLOOR_W*FLOOR_H*FLOORS  ; each floor's picture, the blood on it too
floors_kept:    ds.b    FK_SIZE*FLOORS          ; each floor as you left it
floor_now:      ds.l    1                       ; this floor's picture (in floor_buf)
floor_no:       ds.w    1                       ; the floor you are on: 0 level 3, the deepest, 1 level 2, 2 level 1
home:           ds.w    1                       ; the floor you start on
stairs_t:       ds.w    1                       ; frames left on the stairs
stairs_way:     ds.w    1                       ; 1 up, −1 down
on_stairs:      ds.w    1                       ; 1: just come by the stairs you are on
dim:            ds.w    1                       ; all so much darker (0–3): on the stairs
deep_told:      ds.w    1                       ; 1: you know what is on level 3
hidden:         ds.w    1                       ; 1: you are in hiding …
hide_cell:      ds.w    1                       ; … in this cell (a locker's or a bunk's)
hide_told:      ds.w    1                       ; 1: you know that you can
seek_t:         ds.w    1                       ; frames left that the creatures look for you there
bottles:        ds.w    1                       ; the bottles you carry
bottle_t:       ds.w    1                       ; one in the air: frames left …
bottle_n:       ds.w    1                       ; … of so many, …
bottle_x:       ds.l    1                       ; … where (1/256 pixels) …
bottle_y:       ds.l    1
bottle_dx:      ds.l    1                       ; … and its way a frame
bottle_dy:      ds.l    1
gush_x:         ds.l    1                       ; where a tank runs out (1/256 pixels)
gush_y:         ds.l    1
scratch_told:   ds.w    1                       ; 1: you have heard one scratch at a door
record:         ds.l    2                       ; darkcorners.hi: RECORD_MAGIC, the fastest way out (frames, 0 none)
record_new:     ds.w    1                       ; 1: this time was the fastest
has_radio:      ds.w    1                       ; 1: the radio found …
radio_on:       ds.w    1                       ; … 1: on
radio_t:        ds.w    1                       ; frames until the next voice
radio_talk:     ds.w    1                       ; frames left of the one speaking
radio_next:     ds.w    1                       ; the next of radio_lines
radio_block:    ds.b    SPK_SIZE                ; what HOST_SAY is asked to speak
radio_buf:      ds.b    RADIO_ROOM              ; … and what it spoke: [frames.l][rate.l][16-bit samples]
fuse:           ds.w    1                       ; 0 not found, 1 in your hand, 2 in a box …
fuse_floor:     ds.w    1                       ; … on this floor
power_st:       ds.w    1                       ; the lamps there: 0 on, 1 dipping, 2 out …
power_t:        ds.w    1                       ; … so many frames yet
lights:         ds.w    1                       ; 1: this floor's lamps are on
ambient:        ds.w    1                       ; the light where you see at the least (3: none)
splinter:       ds.w    1                       ; 1: the ship's splinter in your hand
chase_cell:     ds.w    1                       ; the cell the listener's way is to
chase_d:        ds.w    1                       ; how far it is from you, cells
knock_t:        ds.w    1                       ; frames it has knocked
follow_t:       ds.w    1                       ; frames until it comes by the stairs …
follow_cell:    ds.w    1                       ; … in this cell
calls:          ds.w    1                       ; 1: this noise takes it from the splinter
put_told:       ds.w    1                       ; 1: you know you can give it back
flood_doors:    ds.b    1                       ; 1: flood goes through shut doors
        even
lured:          ds.w    1                       ; whom a noise or a smell draws: the listener (1) or the others (0)
core_cell:      ds.w    1                       ; the ship's heart's cell on this floor, 0 none
ship_told:      ds.w    1                       ; 1: you have been in the ship
words_for:      ds.l    1                       ; which words are in words
words:          ds.b    SW*SH                   ; words that stand still, over the picture
logs_found:     ds.w    1                       ; the logs you have found, a bit each
log_now:        ds.w    1                       ; one to be read now (1 –), or 0
log_last:       ds.w    1                       ; the last one read
in_sight:       ds.w    1                       ; light_at: 1 if no wall is between you and the place
lamp_n:         ds.w    1                       ; this floor's lamps
lamp_rows:      ds.w    1
lamp_list:      ds.b    LAMPS_MAX*LAMP_SIZE
log_held:       ds.b    1
map_held:       ds.b    1
map_new:        ds.b    1
        even
map_open:       ds.w    1                       ; 1: the map in your hand
map_rise:       ds.w    1                       ; how high it is raised (0 away – PAPER_UP)
map_floor:      ds.w    1                       ; the floor on the paper (−1 none)
map_row:        ds.w    1                       ; the row drawn next
paper:          ds.b    PAPER_SIZE*4            ; its picture, four sprites
seen:           ds.b    MAP_W*MAP_H*FLOORS      ; the cells you have seen, floor by floor
log_new:        ds.b    1
radio_held:     ds.b    1                       ; R held …
radio_new:      ds.b    1                       ; … and pressed this frame
throw_held:     ds.b    1                       ; Q held …
throw_new:      ds.b    1                       ; … and pressed this frame
        even
sound:          ds.w    MAP_W*MAP_H             ; how a sound of yours spreads (steps from where it was made)
ears:           ds.w    MAP_W*MAP_H*MAX_CREATURES       ; each listener's way to what it heard
opts_file:      ds.l    1                       ; darkcorners.cfg: OPTS_MAGIC …
opts:           ds.b    OPTS                    ; … and the operator's settings (OPT_…)
code_keys:      ds.b    8                       ; the title's last arrows (the operator's code)
        even
svc_sel:        ds.w    1                       ; the menu's line chosen, …
svc_top:        ds.w    1                       ; … its first shown, …
svc_flash:      ds.w    1                       ; … and frames left of a deed's DONE
lives:          ds.w    1                       ; the lives a game starts with
hunt_cells:     ds.w    1                       ; how near the creatures know you are there, cells
pal_now:        ds.l    256                     ; the palette as it is (the darkest as the operator says)
