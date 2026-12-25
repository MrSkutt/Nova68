; Updraft: a shoot 'em up in a mountain, where the tunnel bends and right becomes up.
;
; Three levels, over and over. The mountain: a tunnel flown to the right, a bend and a shaft
; flown upwards. The deep ice: left, down, aslant, right, and then round in a circle and
; down across the tunnel you came through. The circuits: a board of square corridors, flown
; every way, with chips standing in them. Each has its own song (make_song.py) that knows
; when the big turn comes, and ends in a cave with a boss: the camera stops there until it
; is gone. Its core is shut while either of its two guns is left. What a level is made of
; is a record in the table levels.
;
; The camera flies along a path worked out beforehand (path.bin): for every frame where the
; screen's middle is, and which way is forwards. The ship's place is kept as how far it is
; ahead of the middle and how far to the side, seen along the path, so when the path turns,
; the ship and its shots turn with it. The code knows no right or up: a level is only
; another path. The arrows are always the screen's: up is up before the bend and after it.
;
; The enemies fly the same path the other way, so they come round the bend too: drones
; swinging in lines and hunters that go for you; cannons sit on the rock (enemies.bin says
; when each comes and where, see make_assets.py). A hunter whose swing is 1 is a chaser: it
; comes from behind, straight on, and can be shot when it has passed you.
;
; Tile layer 0 is the rock, and a pixel of it is a pixel that stops you; tile layer 1 is
; the mountain far behind, at half the speed.
;
; The last drone of some lines is gold and carries a power: shot down it leaves a capsule for
; you to fly into. W: three shots at a time; R: they come faster; S: a shield that takes one
; blow. One you have already becomes one you have not. A lost ship takes them with it.
;
; You have three ships, and one more for every 10,000 points (as the game comes).
;
; The arrow keys (or a controller) fly, Space or Z (A) shoots, Esc goes back to the title
; and from there quits. Behind the title the camera flies the level by itself.
;
; Left, right, left, right, up, up, down on the title opens the operator's menu, as an arcade
; machine's: how hard the game is, where it starts, a sound test. Kept in updraft.cfg.
;
; Build:  python3 tools/assets/examples/asm/updraft/make_assets.py   (the data, already made)
;         python3 tools/assets/examples/asm/updraft/make_song.py     (the song, too)
;         rmac -p -m68040 -i../../../../sdk -o updraft.n68 updraft.s

        include "nova68.i"
        include "assets.i"

SW              equ     320
SH              equ     240

; The ship's place and speed are in 64ths of a pixel, so that they fit in words
SPEED           equ     144                     ; 2.25 pixels a frame
EDGE_X          equ     ((SW/2)-16)*64          ; how far from the middle the ship can be
EDGE_Y          equ     ((SH/2)-16)*64
START           equ     -80*64                  ; behind the middle, where a ship starts
LEAN            equ     1100                    ; how far it leans to the side (65536 a turn)

SHOTS           equ     24
WIDE_ANGLE      equ     1500                    ; between a wide shot's three, 65536 a turn
SHOT_SPEED      equ     7                       ; pixels a frame, on top of the camera's
RELOAD          equ     8                       ; frames between shots
SPARKS          equ     96
MOST_LIVES      equ     6
LEVEL_POINTS    equ     1000                    ; for flying the level to its end
OVER_TIME       equ     60                      ; frames before the next game can start
TITLE_TIME      equ     720                     ; frames until the title comes back
LOGO            equ     7                       ; its letters
LOGO_STEP       equ     41                      ; pixels from one to the next
TEXTS           equ     64                      ; letters on the screen at most
ICONS           equ     (MOST_LIVES-1)
ENEMIES         equ     24
BALLS           equ     32                      ; the enemies' shots
POWERS          equ     4                       ; capsules at once
POWER_LIFE      equ     720                     ; frames until a capsule is gone
POWER_NEAR      equ     24                      ; pixels
POWER_POINTS    equ     200
SHIELD_TIME     equ     60                      ; frames nothing hurts when it has taken a blow
WORDS_TIME      equ     75                      ; frames the power's name is shown
DEAD_TIME       equ     60                      ; frames until the next ship
SAFE_TIME       equ     120                     ; frames it cannot be hurt
FADE            equ     32                      ; frames to and from black

; Sprites: the flame, the ship, the shots, the sparks
SPR_FLAME       equ     0
SPR_SHIP        equ     1
SPR_SHOT        equ     2
SPR_BOSS        equ     (SPR_SHOT+SHOTS)        ; its two halves, behind its guns
SPR_ENEMY       equ     (SPR_BOSS+2)
SPR_BALL        equ     (SPR_ENEMY+ENEMIES)
SPR_SPARK       equ     (SPR_BALL+BALLS)
SPR_ICON        equ     (SPR_SPARK+SPARKS)
SPR_TEXT        equ     (SPR_ICON+ICONS)
SPR_LOGO        equ     (SPR_TEXT+TEXTS)        ; the title's; in a game they are …
SPR_POWER       equ     SPR_LOGO                ; … the capsules …
SPR_BUBBLE      equ     (SPR_POWER+POWERS)      ; … and the shield

; The powers
WIDE            equ     1
RAPID           equ     2
SHIELD          equ     3

; The enemies
DRONE           equ     0
HUNTER          equ     1
TURRET          equ     2
POD             equ     3                       ; the boss's guns, …
SHUT            equ     4                       ; … its core that nothing hurts, …
CORE            equ     5                       ; … and when it can be
DRONE_SPEED     equ     $C000                   ; along the path, 16.16 (the camera flies 1.0)
HUNTER_SPEED    equ     $24000
HUNTER_AIM      equ     44                      ; how fast it goes your way across, 64ths
SWING           equ     1000                    ; the drones' swinging, 65536 a turn
BALL_SPEED      equ     $1C000                  ; 1.75 pixels a frame on the screen
TOO_NEAR        equ     56                      ; no shooting at you closer than this
HIT_SIZE        equ     $B0000                  ; your shot hits this near, 16.16: be kind

O_LIFE          equ     0                       ; W  frames left, 0 = free
O_ANGLE         equ     2                       ; W
O_X             equ     4                       ; L  in the level, 16.16
O_Y             equ     8                       ; L
O_VX            equ     12                      ; L
O_VY            equ     16                      ; L
O_SIZE          equ     20

; The boss: what it is doing, and its numbers
B_NONE          equ     0
B_COMES         equ     1
B_FIGHTS        equ     2
B_DIES          equ     3
B_GONE          equ     4                       ; the text, then dark
BOSS_Y          equ     62                      ; its middle, when it has come down
BOSS_SWAY       equ     58                      ; how far it goes to each side
SWAY_SPEED      equ     210                     ; 65536 a turn
SWAY_FAST       equ     290                     ; … when its guns are gone
POD_X           equ     43                      ; its parts, from its middle
POD_Y           equ     24
CORE_Y          equ     22
FAN_STEP        equ     3000                    ; between them, 65536 a turn
FAN_TIME        equ     88                      ; frames between fans
DYING           equ     150
GONE_TIME       equ     150                     ; frames of text before the dark

; The operator's settings, a byte each
OPT_LIVES       equ     0                       ; ships - 1
OPT_BONUS       equ     1                       ; another ship: never, every 5,000, 10,000, 20,000
OPT_GOD         equ     2                       ; 1: nothing hurts you
OPT_SPEED       equ     3                       ; your ship's: 70 + 10n %
OPT_RATE        equ     4                       ; how fast you shoot: slow, normal, fast, maniac
OPT_FOES        equ     5                       ; the enemies' speed: 50 + 25n %
OPT_HITS        equ     6                       ; how much they take: 50 + 50n %
OPT_FIRE        equ     7                       ; how often they shoot: never, low, normal, high, maniac
OPT_BALLS       equ     8                       ; how fast their shots are: 50 + 25n %
OPT_BOSSHITS    equ     9                       ; what the boss takes: 50 + 50n %
OPT_BOSS        equ     10                      ; its speed: 50 + 25n %
OPT_FAN         equ     11                      ; the balls in its fan: 3 + 2n
OPT_START       equ     12                      ; where a game starts, see starts
OPT_MUSIC       equ     13                      ; 1: heard
OPT_SOUND       equ     14                      ; the sound test's
OPT_NOPOWER     equ     15                      ; 1: no powers (0 in a file from before them)
OPTS            equ     16
OPTS_MAGIC      equ     $55444F31               ; "UDO1"

; The sound effects; each has a voice, after the music's eight
SFX_SHOT        equ     0
SFX_HIT         equ     1
SFX_BOOM        equ     2
SFX_CRASH       equ     3
SFX_BALL        equ     4
SFX_READY       equ     5
SFX_VOICE       equ     24                      ; the first of their voices
SFX_POWER       equ     6
SFX_VOICES      equ     7

; A shot, a ball or a spark is that; an enemy is this
E_HP            equ     0                       ; W  hits left, 0 = free
E_KIND          equ     2                       ; W
E_X             equ     4                       ; L  in the level, 16.16
E_Y             equ     8                       ; L
E_ALONG         equ     12                      ; L  where on the path, 16.16
E_ACROSS        equ     16                      ; W  how far to its side, 64ths
E_BASE          equ     18                      ; W  the middle of its swinging, 64ths
E_SWING         equ     20                      ; W  how far it swings, 64ths
E_PHASE         equ     22                      ; W
E_FIRE          equ     24                      ; W  frames until it shoots, 0 = never
E_FLASH         equ     26                      ; W  frames it shows that it was hit
E_ANGLE         equ     28                      ; W
E_DROP          equ     30                      ; W  the power it carries, 0 = none
E_SIZE          equ     32

; A row of enemies.bin
F_AT            equ     0
F_KIND          equ     2
F_ACROSS        equ     4
F_SWING         equ     6
F_FIRE          equ     8
F_X             equ     10
F_Y             equ     12
F_ANGLE         equ     14
F_SIZE          equ     16

; A level
LV_PATH         equ     0                       ; L  path.bin …
LV_FOES         equ     4                       ; L  … enemies.bin and the others
LV_MAP          equ     8                       ; L
LV_TILES        equ     12                      ; L
LV_FARMAP       equ     16                      ; L
LV_FARTILES     equ     20                      ; L
LV_PALETTE      equ     24                      ; L
LV_SONG         equ     28                      ; L
LV_NAME         equ     32                      ; L  21 letters
LV_CLEAR        equ     36                      ; L  the words when it is flown, 14 letters
LV_HULL         equ     40                      ; L  how its boss looks
LV_LOOKS        equ     44                      ; L  how its enemies look
LV_LAST         equ     48                      ; W  the path's last place
LV_SIZE         equ     50                      ; W  tiles across the map, and down
LV_PIXELS       equ     52                      ; W  pixels
LV_BOSSX        equ     54                      ; W  where the boss's places are counted from, …
LV_BOSSY        equ     56                      ; W
LV_TURN         equ     58                      ; W  … 32768 = upside down: it comes from below,
                                                ;    16384 = from the right
LV_BOB          equ     60                      ; W  how far it goes up and down, pixels
LV_EARLY        equ     62                      ; W  1 = it shoots small fans from the start, half as often
LV_PULSE        equ     64                      ; W  1 = lights run along its traces (see pulses)
LV_LONG         equ     68
LEVELS          equ     3

        text

start:  lea     VID,a6
        move.w  #4,VID_MODE(a6)                 ; 320 x 240
        clr.w   VID_CTRL(a6)                    ; no bitmap: only tiles and sprites
        move.l  #$FF000000,VID_BACKDROP(a6)

        clr.w   level
        bsr     set_level
        lea     VID_SPRITE(a6),a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ALPHA(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        move.l  #$2F6E2B1,seed
        clr.l   record
        move.w  #1,esc_held
        bsr     load_options

; The title: the game with no ship, and its texts in place of the points
titles: move.w  #1,title
        bsr     no_powers
        clr.w   level
        clr.w   title_time
        move.w  #OVER_TIME,over                 ; the button starts a game
        move.w  #1,fire
        bsr     tune
        lea     title_song,a0
        bsr     music
        lea     palette+(80*4),a0               ; the letters are not dimmed with the rest
        lea     VID+VID_PALETTE+(80*4),a1
        move.w  #(256-80)-1,d0
.bright: move.l (a0)+,(a1)+
        dbf     d0,.bright
        bra     fly

new_game:
        clr.w   title
        lea     VID+VID_SPRITE+(SPR_LOGO*VID_SPRITE_SIZE),a0
        moveq   #LOGO-1,d0
.letter: clr.w  SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.letter
        clr.l   score
        bsr     no_powers
        bsr     tune
        move.l  v_bonus,next_bonus
        moveq   #0,d0
        move.b  opts+OPT_LIVES,d0
        addq.w  #1,d0
        move.w  d0,lives
        moveq   #0,d0                           ; where it starts
        move.b  opts+OPT_START,d0
        lea     starts,a0
        move.w  (a0,d0.w*4),level
        move.w  2(a0,d0.w*4),start_at
        clr.w   over
        move.w  #1,fire                         ; (let the button go before the first shot)

; --- From the start of the path ----------------------------------------------

fly:    move.w  start_at,at                     ; (only a game's first time from there)
        clr.w   start_at
        bsr     set_level
        clr.w   kills
        clr.w   dead
        tst.w   over
        beq.s   .playing
        move.w  #1,dead                         ; no ship: only the mountain flies by
.playing:
        clr.w   reload
        clr.w   boss
        clr.w   ending
        clr.w   VID+VID_SPRITE+(SPR_BOSS*VID_SPRITE_SIZE)+SPR_CTRL
        clr.w   VID+VID_SPRITE+((SPR_BOSS+1)*VID_SPRITE_SIZE)+SPR_CTRL
        move.l  lv_foes,a0                      ; the first enemy not passed already
        move.w  at,d0
.passed: cmp.w  F_AT(a0),d0
        bls.s   .ahead
        lea     F_SIZE(a0),a0
        bra.s   .passed
.ahead: move.l  a0,next_enemy
        lea     shots,a0                        ; no shots, sparks or enemies
        move.w  #((things_end-shots)/2)-1,d0
.clear: clr.w   (a0)+
        dbf     d0,.clear
        bsr     new_ship
        tst.w   title                           ; (the title's own goes on)
        bne.s   loop
        move.l  lv_song,a0                      ; the song starts with the level: it knows
        bsr     music                           ; when the big turn comes

loop:   rom     ROM_WAITVBL
        addq.w  #1,clock
        bsr     fade
        bsr     pulses
        bsr     camera
        bsr     read_input
        bsr     ship
        bsr     shoot
        bsr     move_shots
        bsr     arrivals
        bsr     boss_moves
        bsr     enemies
        bsr     boss_hull
        bsr     move_balls
        bsr     move_sparks
        bsr     move_powers
        bsr     update_sfx
        bsr     show_score
        bsr     esc_pressed
        beq.s   .stay
        tst.w   title
        bne     quit
        bra     titles
.stay:  tst.w   over
        beq.s   .on
        tst.w   title
        beq.s   .lost
        bsr     new_keys                        ; the operator's code?
        bsr     code_step
        bne     service
        bra.s   .may
.lost:  addq.w  #1,over
        cmp.w   #TITLE_TIME,over
        bhs     titles
        cmp.w   #OVER_TIME,over
        blo.s   .on
.may:   tst.w   pressed
        bne     new_game
.on:    tst.w   ending                          ; it gets dark, and then from the start
        beq.s   .light
        addq.w  #1,ending
        cmp.w   #FADE+2,ending
        blo     loop
        tst.w   over
        bne     fly
        move.l  #LEVEL_POINTS,d0
        bsr     points
        addq.w  #1,level                        ; on to the next one
        cmp.w   #LEVELS,level
        blo     fly
        clr.w   level
        bra     fly
.light: move.w  lv_last,d0                      ; the path's last place: here is the boss
        cmp.w   at,d0
        bls.s   .there
        addq.w  #1,at
        bra     loop
.there: tst.w   boss
        bne     loop
        tst.w   title
        beq.s   .boss
        move.w  #1,ending                       ; the title goes round without it
        bra     loop
.boss:  bsr     boss_comes
        bra     loop

; → Z clear: Esc was pressed just now. Changes D0, D1.
esc_pressed:
        moveq   #0,d0
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        beq.s   .up
        moveq   #1,d0
.up:    move.w  esc_held,d1
        move.w  d0,esc_held
        eor.w   #1,d1
        and.w   d1,d0
        rts

; Level number level: what it is made of, to lv_..., and on the screen. Changes D0-D3, D7, A0, A1.
set_level:
        move.w  level,d0
        mulu.w  #LV_LONG,d0
        lea     levels,a0
        add.l   d0,a0
        lea     lv_path,a1
        moveq   #(LV_LONG/4)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        move.w  #-1,light                       ; its colours are new too
        bsr     layers
        bsr     camera
        bra     fade

; The two tile layers: the rock, and the mountain behind it
layers:
        lea     VID+VID_TILE,a0                 ; the rock
        move.w  lv_size,TL_MAPW(a0)
        move.w  lv_size,TL_MAPH(a0)
        move.l  lv_map,TL_MAP(a0)
        move.l  lv_tiles,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        lea     VID_TILE_SIZE(a0),a0            ; far behind
        move.w  #FAR_SIZE,TL_MAPW(a0)
        move.w  #FAR_SIZE,TL_MAPH(a0)
        move.l  lv_far_map,TL_MAP(a0)
        move.l  lv_far_tiles,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        rts

; The song A0 from its start, round and round, if the operator wants it. Changes D0, D1.
music:  tst.b   opts+OPT_MUSIC
        beq.s   .quiet
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        rts
.quiet: rom     ROM_MUSICSTOP
        rts

quit:   rom     ROM_MUSICSTOP
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        moveq   #SFX_VOICES-1,d0
.quiet: move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.quiet
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        moveq   #0,d1
        rom     ROM_EXIT

; The palette, darker at the path's start and when the level ends
fade:   move.w  at,d0
        cmp.w   #FADE,d0
        bls.s   .start
        moveq   #FADE,d0
.start: sub.w   ending,d0
        bpl.s   .dark
        moveq   #0,d0
.dark:  cmp.w   light,d0
        beq.s   .same
        move.w  d0,light
        move.l  lv_palette,a0
        lea     VID+VID_PALETTE,a1
        move.w  #256-1,d7
        tst.w   title
        beq.s   .colour
        moveq   #80-1,d7                        ; all but the letters'
.colour: move.l (a0)+,d1
        bsr.s   dim
        move.l  d1,(a1)+
        dbf     d7,.colour
.same:  rts

; The colour D1 as light as D0 says, 0 = black to FADE. Changes D2.
dim: move.l  d1,d2
        and.l   #$FF00FF,d1                     ; red and blue together
        mulu.l  d0,d1
        lsr.l   #5,d1
        and.l   #$FF00FF,d1
        and.l   #$00FF00,d2
        mulu.l  d0,d2
        lsr.l   #5,d2
        and.l   #$00FF00,d2
        or.l    d2,d1
        or.l    #$FF000000,d1
        rts

; Level 3's lights: eight colours at 5 (the board) and at 40 (far behind), sent round one
; place every fourth frame. The traces are drawn in them in turn, so the lights run along.
pulses: tst.w   lv_pulse
        beq.s   .none
        move.w  light,d0
        moveq   #5,d5
        bsr.s   .eight
        moveq   #40,d5
.eight: moveq   #8-1,d6
.one:   move.w  clock,d3
        lsr.w   #2,d3
        neg.w   d3
        add.w   d6,d3
        and.w   #7,d3
        add.w   d5,d3
        move.l  lv_palette,a0
        move.l  (a0,d3.w*4),d1
        bsr.s   dim
        move.w  d5,d3
        add.w   d6,d3
        lea     VID+VID_PALETTE,a0
        move.l  d1,(a0,d3.w*4)
        dbf     d6,.one
.none:  rts

; --- The camera: this frame's place on the path ------------------------------

camera: move.l  lv_path,a0
        moveq   #0,d0
        move.w  at,d0
        lsl.l   #3,d0
        add.l   d0,a0
        moveq   #0,d0
        moveq   #0,d1
        move.w  (a0)+,d0                        ; the screen's middle in the level
        move.w  (a0)+,d1
        move.l  d0,mid_x
        move.l  d1,mid_y
        move.w  (a0),d2
        move.w  d2,heading
        sub.l   #SW/2,d0                        ; its top left corner
        sub.l   #SH/2,d1
        move.l  d0,cam_x
        move.l  d1,cam_y
        lea     VID+VID_TILE,a0
        move.l  d0,TL_SCROLLX(a0)
        move.l  d1,TL_SCROLLY(a0)
        lsr.l   #1,d0
        lsr.l   #1,d1
        move.l  d0,VID_TILE_SIZE+TL_SCROLLX(a0)
        move.l  d1,VID_TILE_SIZE+TL_SCROLLY(a0)
        move.w  d2,d0
        bsr     sincos
        move.w  d1,head_cos
        move.w  d2,head_sin
        rts

; D0.W = an angle, 65536 a turn → D1.W = cosine, D2.W = sine, times 16384. Changes D0.
sincos: move.l  a0,-(sp)
        lea     sine,a0
        lsr.w   #6,d0
        move.w  (a0,d0.w*2),d2
        add.w   #256,d0
        and.w   #1023,d0
        move.w  (a0,d0.w*2),d1
        move.l  (sp)+,a0
        rts

; Turns (D3, D4) by the angle whose cosine is D1 and sine D2 → (D5, D6), words. Changes D0.
turn:   move.w  d3,d5
        muls.w  d1,d5
        move.w  d4,d0
        muls.w  d2,d0
        sub.l   d0,d5                           ; x cos - y sin
        move.w  d3,d6
        muls.w  d2,d6
        move.w  d4,d0
        muls.w  d1,d0
        add.l   d0,d6                           ; x sin + y cos
        moveq   #14,d0
        add.l   #8192,d5
        add.l   #8192,d6
        asr.l   d0,d5
        asr.l   d0,d6
        rts

; --- The controller: joy_x, joy_y = -1, 0 or 1, fire = shooting --------------

read_input:
        lea     INP,a0
        move.w  INP_PAD+PAD_BUTTONS(a0),d0
        moveq   #0,d1
        moveq   #0,d2
        btst    #12,d0                          ; PAD_LEFT
        bne.s   .left
        cmp.w   #-12000,INP_PAD+PAD_LX(a0)
        bge.s   .noleft
.left:  subq.w  #1,d1
.noleft: btst   #13,d0                          ; PAD_RIGHT
        bne.s   .right
        cmp.w   #12000,INP_PAD+PAD_LX(a0)
        ble.s   .noright
.right: addq.w  #1,d1
.noright: btst  #10,d0                          ; PAD_UP
        bne.s   .up
        cmp.w   #-12000,INP_PAD+PAD_LY(a0)
        bge.s   .noup
.up:    subq.w  #1,d2
.noup:  btst    #11,d0                          ; PAD_DOWN
        bne.s   .down
        cmp.w   #12000,INP_PAD+PAD_LY(a0)
        ble.s   .nodown
.down:  addq.w  #1,d2
.nodown: move.w d1,joy_x
        move.w  d2,joy_y
        and.w   #PAD_A,d0
        btst    #4,INP_KEYS+5(a0)               ; Space ($2C)
        beq.s   .nospace
        moveq   #1,d0
.nospace: clr.w pressed                       ; pressed = it was not held a frame ago
        tst.w   d0
        beq.s   .held
        tst.w   fire
        bne.s   .held
        move.w  #1,pressed
.held:  move.w  d0,fire
        rts

; --- The ship ----------------------------------------------------------------

new_ship:
        move.w  #START,ahead
        clr.w   aside
        clr.w   lean
        move.w  #SAFE_TIME,safe
        rts

ship:   tst.w   dead
        beq.s   .alive
        tst.w   over
        bne     .hide
        subq.w  #1,dead
        bne     .hide
        bsr     new_ship
        moveq   #SFX_READY,d0
        moveq   #0,d1
        bsr     sfx
.alive: tst.w   safe
        beq.s   .steer
        subq.w  #1,safe

        ; The arrows are the screen's: turned back by the heading they are ahead and aside
.steer: move.w  joy_x,d3
        muls.w  v_speed,d3
        move.w  joy_y,d4
        muls.w  v_speed,d4
        move.w  head_cos,d1
        move.w  head_sin,d2
        neg.w   d2
        bsr     turn
        add.w   d5,ahead
        add.w   d6,aside

        ; It leans the way it goes to the side, a little more each frame
        muls.w  #LEAN,d6
        divs.w  v_speed,d6
        sub.w   lean,d6
        asr.w   #2,d6
        add.w   d6,lean

        ; Where it is on the screen, from the middle; kept inside the edges
        move.w  ahead,d3
        move.w  aside,d4
        neg.w   d2
        bsr     turn
        moveq   #0,d7
        cmp.w   #EDGE_X,d5
        ble.s   .notright
        move.w  #EDGE_X,d5
        moveq   #1,d7
.notright: cmp.w #-EDGE_X,d5
        bge.s   .notleft
        move.w  #-EDGE_X,d5
        moveq   #1,d7
.notleft: cmp.w #EDGE_Y,d6
        ble.s   .notlow
        move.w  #EDGE_Y,d6
        moveq   #1,d7
.notlow: cmp.w  #-EDGE_Y,d6
        bge.s   .nothigh
        move.w  #-EDGE_Y,d6
        moveq   #1,d7
.nothigh: move.w d5,ship_x
        move.w  d6,ship_y
        tst.w   d7
        beq.s   .inside
        move.w  d5,d3                           ; at an edge: ahead and aside from there
        move.w  d6,d4
        neg.w   d2
        bsr     turn
        move.w  d5,ahead
        move.w  d6,aside

.inside: move.w heading,d0
        add.w   lean,d0
        move.w  d0,ship_angle
        bsr     sincos
        move.w  d1,ship_cos
        move.w  d2,ship_sin

        tst.w   safe
        bne.s   .show
        tst.b   opts+OPT_GOD
        bne.s   .show
        lea     corners,a2                      ; does any of its corners touch the rock?
        moveq   #CORNERS-1,d7
.corner: move.w (a2)+,d3
        move.w  (a2)+,d4
        bsr     ship_point
        bsr     solid
        bne     crash
        dbf     d7,.corner

.show:  moveq   #0,d3
        moveq   #0,d4
        bsr     ship_point
        move.l  d0,ship_lx
        move.l  d1,ship_ly
        move.w  safe,d2                         ; flashing while it cannot be hurt
        and.w   #4,d2
        bne.s   .hide
        lea     VID+VID_SPRITE+(SPR_SHIP*VID_SPRITE_SIZE),a0
        move.w  ship_angle,d2
        lea     look_ship,a1
        bsr     put
        lea     VID+VID_SPRITE+(SPR_FLAME*VID_SPRITE_SIZE),a0
        move.w  #-22*64,d3                      ; the flame, behind it
        moveq   #0,d4
        bsr     ship_point
        move.w  ship_angle,d2
        lea     look_flame,a1
        bsr     put
        bsr     random                          ; flickering
        and.l   #$3FFF,d0
        add.l   #$C000,d0
        move.l  d0,SPR_SCALEX(a0)
        rts
.hide:  clr.w   VID+VID_SPRITE+(SPR_SHIP*VID_SPRITE_SIZE)+SPR_CTRL
        clr.w   VID+VID_SPRITE+(SPR_FLAME*VID_SPRITE_SIZE)+SPR_CTRL
        rts

; (D3, D4) = a point of the ship, from its middle, 64ths → D0.L, D1.L = where in the
; level, 16.16. Changes D2-D6.
ship_point:
        move.w  ship_cos,d1
        move.w  ship_sin,d2
        bsr     turn
        ext.l   d5
        ext.l   d6
        move.w  ship_x,d0
        ext.l   d0
        add.l   d5,d0
        move.w  ship_y,d1
        ext.l   d1
        add.l   d6,d1
        moveq   #10,d2
        lsl.l   d2,d0
        lsl.l   d2,d1
        move.l  mid_x,d2
        swap    d2
        add.l   d2,d0
        move.l  mid_y,d2
        swap    d2
        add.l   d2,d1
        rts

; Is there rock at (D0, D1), 16.16 in the level? → Z clear if so. Changes D2, D3, A0.
solid:  move.l  d0,d2
        swap    d2
        move.l  d1,d3
        swap    d3
        cmp.w   lv_pixels,d2                   ; outside the level is rock too
        bhs.s   .rock
        cmp.w   lv_pixels,d3
        bhs.s   .rock
        movem.l d0-d1,-(sp)
        move.w  d3,d0
        lsr.w   #4,d0
        mulu.w  lv_size,d0
        moveq   #0,d1
        move.w  d2,d1
        lsr.w   #4,d1
        add.l   d1,d0
        move.l  lv_map,a0
        moveq   #0,d1
        move.w  (a0,d0.l*2),d1                  ; the tile
        lsl.l   #8,d1
        and.w   #15,d3
        lsl.w   #4,d3
        and.w   #15,d2
        add.w   d2,d3
        add.w   d3,d1                           ; its pixel
        move.l  lv_tiles,a0
        add.l   d1,a0
        movem.l (sp)+,d0-d1
        tst.b   (a0)
        rts
.rock:  moveq   #1,d2
        rts

crash:  tst.w   shield
        beq.s   .real
        clr.w   shield                          ; it takes the blow
        move.w  #SHIELD_TIME,safe
        moveq   #SFX_BOOM,d0
        move.w  ship_x,d1
        asr.w   #6,d1
        bsr     sfx
        moveq   #0,d3
        moveq   #0,d4
        bsr     ship_point
        moveq   #16-1,d7
        bra     burst
.real:  bsr     no_powers
        move.w  #DEAD_TIME,dead
        subq.w  #1,lives
        bne.s   .more
        move.w  #1,over
.more:
        moveq   #SFX_CRASH,d0
        move.w  ship_x,d1
        asr.w   #6,d1
        bsr     sfx
        moveq   #0,d3
        moveq   #0,d4
        bsr     ship_point
        moveq   #28-1,d7
        bsr     burst
        clr.w   VID+VID_SPRITE+(SPR_SHIP*VID_SPRITE_SIZE)+SPR_CTRL
        clr.w   VID+VID_SPRITE+(SPR_FLAME*VID_SPRITE_SIZE)+SPR_CTRL
        rts

; Shows sprite A0 with its middle at (D0, D1) in the level, 16.16, turned D2.
; A1 = its look: the image, W, H. Changes D0, D1, D3.
put:    move.l  (a1),SPR_IMAGE(a0)
        move.w  4(a1),SPR_W(a0)
        move.w  6(a1),SPR_H(a0)
        move.l  cam_x,d3
        swap    d3
        sub.l   d3,d0
        move.l  cam_y,d3
        swap    d3
        sub.l   d3,d1
        moveq   #0,d3
        move.w  4(a1),d3
        swap    d3
        lsr.l   #1,d3
        sub.l   d3,d0
        moveq   #0,d3
        move.w  6(a1),d3
        swap    d3
        lsr.l   #1,d3
        sub.l   d3,d1
        move.l  d0,SPR_X(a0)
        move.l  d1,SPR_Y(a0)
        move.w  d2,SPR_ANGLE(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        rts

; --- Shots -------------------------------------------------------------------

shoot:  tst.w   reload
        beq.s   .ready
        subq.w  #1,reload
        rts
.ready: tst.w   fire
        beq.s   .none
        tst.w   dead
        bne.s   .none
        move.w  v_reload,d0
        tst.w   rapid
        beq.s   .slower
        mulu.w  #5,d0                           ; five eighths of the time
        lsr.w   #3,d0
.slower: move.w d0,reload
        moveq   #SFX_SHOT,d0
        move.w  ship_x,d1
        asr.w   #6,d1
        bsr     sfx
        move.w  heading,d6                      ; the way the tunnel goes, however it leans
        bsr.s   .one
        tst.w   wide
        beq.s   .none
        move.w  heading,d6
        add.w   #WIDE_ANGLE,d6
        bsr.s   .one
        move.w  heading,d6
        sub.w   #WIDE_ANGLE,d6
.one:   lea     shots,a3                        ; one, the way D6
        moveq   #SHOTS-1,d7
.find:  tst.w   O_LIFE(a3)
        beq.s   .found
        lea     O_SIZE(a3),a3
        dbf     d7,.find
.none:  rts
.found: move.w  #90,O_LIFE(a3)
        move.w  d6,O_ANGLE(a3)
        move.w  d6,-(sp)
        move.w  #18*64,d3                       ; from its nose
        moveq   #0,d4
        bsr     ship_point
        move.l  d0,O_X(a3)
        move.l  d1,O_Y(a3)
        move.w  (sp)+,d0
        bsr     sincos
        muls.w  #(SHOT_SPEED+1)*4,d1            ; 16384ths to 16.16 is times 4
        move.l  d1,O_VX(a3)
        muls.w  #(SHOT_SPEED+1)*4,d2
        move.l  d2,O_VY(a3)
        rts

move_shots:
        lea     shots,a3
        lea     VID+VID_SPRITE+(SPR_SHOT*VID_SPRITE_SIZE),a4
        moveq   #SHOTS-1,d7
.shot:  tst.w   O_LIFE(a3)
        beq.s   .gone
        subq.w  #1,O_LIFE(a3)
        beq.s   .gone
        bsr     half_step                       ; in two steps, so as not to jump over a spur
        bsr     solid
        bne.s   .hit
        bsr     half_step
        bsr     solid
        bne.s   .hit
        move.l  d0,d2                           ; off the screen: free for the next
        swap    d2
        sub.w   mid_x+2,d2
        add.w   #(SW/2)+24,d2
        cmp.w   #SW+48,d2
        bhs.s   .out
        move.l  d1,d2
        swap    d2
        sub.w   mid_y+2,d2
        add.w   #(SH/2)+24,d2
        cmp.w   #SH+48,d2
        bhs.s   .out
        move.w  O_ANGLE(a3),d2
        move.l  a4,a0
        lea     look_shot,a1
        bsr     put
        bra.s   .next
.hit:   clr.w   O_LIFE(a3)
        move.l  d7,-(sp)
        moveq   #4-1,d7
        bsr     burst
        move.l  (sp)+,d7
        bra.s   .gone
.out:   clr.w   O_LIFE(a3)
.gone:  clr.w   SPR_CTRL(a4)
.next:  lea     O_SIZE(a3),a3
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d7,.shot
        rts

; Half a frame's flight of A3 → D0, D1 = where it is
half_step:
        move.l  O_VX(a3),d0
        asr.l   #1,d0
        add.l   O_X(a3),d0
        move.l  d0,O_X(a3)
        move.l  O_VY(a3),d1
        asr.l   #1,d1
        add.l   O_Y(a3),d1
        move.l  d1,O_Y(a3)
        rts

; --- Enemies -----------------------------------------------------------------

; The ones whose time has come
arrivals:
        move.l  next_enemy,a2
.row:   move.w  F_AT(a2),d0
        cmp.w   at,d0
        bhi     .done                           ; (the last row's is $FFFF)
        lea     enemy,a3
        moveq   #ENEMIES-1,d7
.find:  tst.w   E_HP(a3)
        beq.s   .found
        lea     E_SIZE(a3),a3
        dbf     d7,.find
        bra     .next                           ; no room: it stays away
.found: move.w  F_KIND(a2),d0
        move.w  d0,E_KIND(a3)
        bsr     toughness
        move.w  d0,E_HP(a3)
        moveq   #0,d0
        move.w  at,d0
        cmp.w   #HUNTER,E_KIND(a3)
        bne.s   .before
        tst.w   F_SWING(a2)                     ; a chaser: from behind
        beq.s   .before
        sub.w   #2*COMES,d0
.before: add.w  #COMES,d0
        swap    d0
        move.l  d0,E_ALONG(a3)
        move.w  F_ACROSS(a2),d0
        lsl.w   #6,d0
        move.w  d0,E_BASE(a3)
        move.w  d0,E_ACROSS(a3)
        move.w  F_SWING(a2),d0
        lsl.w   #6,d0
        move.w  d0,E_SWING(a3)
        clr.w   E_PHASE(a3)
        clr.w   E_FLASH(a3)
        move.w  F_FIRE(a2),d0
        bsr     fire_time
        move.w  d0,E_FIRE(a3)
        moveq   #0,d0
        move.w  F_X(a2),d0
        swap    d0
        move.l  d0,E_X(a3)
        moveq   #0,d0
        move.w  F_Y(a2),d0
        swap    d0
        move.l  d0,E_Y(a3)
        move.w  F_ANGLE(a2),E_ANGLE(a3)
        clr.w   E_DROP(a3)
        tst.w   E_KIND(a3)                      ; a drone may carry a power
        bne.s   .next
        tst.b   opts+OPT_NOPOWER
        bne.s   .next
        move.w  F_ANGLE(a2),E_DROP(a3)
.next:  lea     F_SIZE(a2),a2
        bra     .row
.done:  move.l  a2,next_enemy
        rts

enemies:
        lea     enemy,a3
        lea     VID+VID_SPRITE+(SPR_ENEMY*VID_SPRITE_SIZE),a4
        move.w  #SPR_ENEMY,d6                   ; its sprite's number
        moveq   #ENEMIES-1,d7
.enemy: tst.w   E_HP(a3)
        beq     .gone
        move.w  E_KIND(a3),d0
        beq.s   .drone
        cmp.w   #TURRET,d0
        bhs     .placed                         ; (the boss puts its own parts in their places)

        ; A hunter: fast, and across the tunnel to where you are
        move.l  v_hunter,d0
        tst.w   E_SWING(a3)
        beq.s   .hunts
        add.l   d0,E_ALONG(a3)                  ; (a chaser)
        bra.s   .on_path
.hunts: sub.l   d0,E_ALONG(a3)
        move.w  aside,d0
        sub.w   E_ACROSS(a3),d0
        cmp.w   #HUNTER_AIM,d0
        ble.s   .notmore
        move.w  #HUNTER_AIM,d0
.notmore: cmp.w #-HUNTER_AIM,d0
        bge.s   .notless
        move.w  #-HUNTER_AIM,d0
.notless: add.w d0,E_ACROSS(a3)
        bra.s   .on_path

.drone: move.l  v_drone,d0
        sub.l   d0,E_ALONG(a3)
        move.w  v_swing,d0
        add.w   d0,E_PHASE(a3)
        move.w  E_PHASE(a3),d0
        bsr     sincos
        muls.w  E_SWING(a3),d2
        moveq   #14,d0
        asr.l   d0,d2
        add.w   E_BASE(a3),d2
        move.w  d2,E_ACROSS(a3)

        ; Its place in the level: along the path, and that far to the path's side there
.on_path:
        moveq   #0,d0
        move.w  E_ALONG(a3),d0                  ; whole pixels
        cmp.w   lv_last,d0
        bhi     .away
        move.l  lv_path,a0
        lea     (a0,d0.l*8),a0
        move.w  4(a0),d0
        move.w  d0,d3
        cmp.w   #HUNTER,E_KIND(a3)
        bne.s   .other
        tst.w   E_SWING(a3)
        bne.s   .same
.other: add.w   #32768,d3                       ; flying the other way
.same:
        move.w  d3,E_ANGLE(a3)
        bsr     sincos
        muls.w  E_ACROSS(a3),d2
        asr.l   #4,d2                           ; 64ths x 16384ths to 16.16
        muls.w  E_ACROSS(a3),d1
        asr.l   #4,d1
        moveq   #0,d0
        move.w  (a0),d0
        swap    d0
        sub.l   d2,d0
        move.l  d0,E_X(a3)
        moveq   #0,d0
        move.w  2(a0),d0
        swap    d0
        add.l   d1,d0
        move.l  d0,E_Y(a3)

        ; How far from the screen's middle, D4 and D5 in pixels
.placed: move.w E_X(a3),d4
        sub.w   mid_x+2,d4
        bpl.s   .xplus
        neg.w   d4
.xplus: move.w  E_Y(a3),d5
        sub.w   mid_y+2,d5
        bpl.s   .yplus
        neg.w   d5
.yplus: cmp.w   #COMES+30,d4
        bhi     .away
        cmp.w   #COMES+30,d5
        bhi     .away

        move.l  E_X(a3),d0
        move.l  E_Y(a3),d1
        move.w  E_ANGLE(a3),d2
        move.w  E_KIND(a3),d3
        move.l  lv_looks,a1
        lea     (a1,d3.w*8),a1
        tst.w   E_DROP(a3)
        beq.s   .plain
        lea     6*8(a1),a1                      ; in gold (it is a drone: the first)
.plain: move.l  a4,a0
        bsr     put
        clr.l   SPR_SCALEX(a4)
        clr.l   SPR_SCALEY(a4)
        cmp.w   #TURRET,E_KIND(a3)
        beq.s   .onrock
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a4) ; behind the spurs of rock
.onrock: tst.w  E_FLASH(a3)
        beq.s   .whole
        subq.w  #1,E_FLASH(a3)
        move.l  #$14000,SPR_SCALEX(a4)
        move.l  #$14000,SPR_SCALEY(a4)
.whole: cmp.w   #(SW/2)+4,d4                    ; only what you see can shoot and be shot
        bhi.s   .next
        cmp.w   #(SH/2)+4,d5
        bhi.s   .next
        bsr     enemy_shoots
        bsr     enemy_hit
        tst.w   E_HP(a3)
        beq.s   .next
        move.w  d6,d0
        bsr     hits_ship
        beq.s   .next
        cmp.w   #POD,E_KIND(a3)
        bhs.s   .next
        clr.w   E_HP(a3)                        ; it goes too
        bra.s   .next
.away:  clr.w   E_HP(a3)
.gone:  clr.w   SPR_CTRL(a4)
.next:  addq.w  #1,d6
        lea     E_SIZE(a3),a3
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d7,.enemy
        rts

; Does sprite D0 touch the ship? Then it crashes, and Z is clear. Changes D0-D5, A0.
hits_ship:
        tst.w   dead
        bne.s   .no
        tst.w   safe
        bne.s   .no
        tst.b   opts+OPT_GOD
        bne.s   .no
        swap    d0
        move.w  #SPR_SHIP,d0
        move.l  d0,VID+VID_HIT
        tst.l   VID+VID_HIT
        beq.s   .out
        movem.l d6-d7,-(sp)
        bsr     crash
        movem.l (sp)+,d6-d7
        moveq   #1,d0
.out:   rts
.no:    moveq   #0,d0
        rts

; Is enemy A3 hit by one of your shots? Changes D0-D3, A0, A2.
enemy_hit:
        lea     shots,a2
        moveq   #SHOTS-1,d3
.shot:  tst.w   O_LIFE(a2)
        beq     .next
        move.l  O_X(a2),d0
        sub.l   E_X(a3),d0
        bpl.s   .xplus
        neg.l   d0
.xplus: cmp.l   #HIT_SIZE,d0
        bhi.s   .next
        move.l  O_Y(a2),d0
        sub.l   E_Y(a3),d0
        bpl.s   .yplus
        neg.l   d0
.yplus: cmp.l   #HIT_SIZE,d0
        bhi.s   .next
        clr.w   O_LIFE(a2)
        movem.l d4-d7,-(sp)
        moveq   #3-1,d7
        moveq   #SFX_HIT,d0
        cmp.w   #SHUT,E_KIND(a3)
        beq.s   .lives
        move.w  #4,E_FLASH(a3)
        subq.w  #1,E_HP(a3)
        bne.s   .lives
        addq.w  #1,kills
        move.w  E_KIND(a3),d1
        lea     worth,a0
        moveq   #0,d0
        move.w  (a0,d1.w*2),d0
        bsr     points
        tst.w   E_DROP(a3)
        beq.s   .empty
        bsr     drop
.empty: moveq   #SFX_BOOM,d0
        clr.w   SPR_CTRL(a4)
        moveq   #18-1,d7
.lives: bsr     enemy_sfx
        move.l  E_X(a3),d0
        move.l  E_Y(a3),d1
        bsr     burst
        movem.l (sp)+,d4-d7
        rts
.next:  lea     O_SIZE(a2),a2
        dbf     d3,.shot
        rts

; Enemy A3 shoots at the ship when its time comes. Changes D0-D3, A0, FP0-FP3.
enemy_shoots:
        tst.w   E_FIRE(a3)
        beq     .no
        subq.w  #1,E_FIRE(a3)
        bne     .no
        move.w  E_KIND(a3),d0                   ; the guns go on, a drone shoots once
        lea     reloads,a0
        move.w  (a0,d0.w*2),d0
        bsr     fire_time
        move.w  d0,E_FIRE(a3)
        tst.w   dead
        bne     .no
        lea     balls,a0
        moveq   #BALLS-1,d3
.find:  tst.w   O_LIFE(a0)
        beq.s   .found
        lea     O_SIZE(a0),a0
        dbf     d3,.find
        rts
.found: move.w  ship_lx,d0                      ; whole pixels from it to the ship
        sub.w   E_X(a3),d0
        ext.l   d0
        move.w  ship_ly,d1
        sub.w   E_Y(a3),d1
        ext.l   d1
        fmove.l d0,fp0
        fmove.l d1,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2                         ; how far
        fmove.l fp2,d2
        cmp.l   #TOO_NEAR,d2
        blt.s   .no
        fmove.l v_ball,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fmul.x  fp3,fp1
        fmove.l fp0,d0
        fmove.l fp1,d1
        move.w  lv_last,d2
        cmp.w   at,d2
        bls.s   .still
        move.w  head_cos,d2                     ; and along with the camera, while it flies
        ext.l   d2
        lsl.l   #2,d2
        add.l   d2,d0
        move.w  head_sin,d2
        ext.l   d2
        lsl.l   #2,d2
        add.l   d2,d1
.still: move.l  d0,O_VX(a0)
        move.l  d1,O_VY(a0)
        move.l  E_X(a3),O_X(a0)
        move.l  E_Y(a3),O_Y(a0)
        move.w  #240,O_LIFE(a0)
        moveq   #SFX_BALL,d0
        bra     enemy_sfx
.no:    rts

move_balls:
        lea     balls,a3
        lea     VID+VID_SPRITE+(SPR_BALL*VID_SPRITE_SIZE),a4
        move.w  #SPR_BALL,d6
        moveq   #BALLS-1,d7
.ball:  tst.w   O_LIFE(a3)
        beq.s   .gone
        subq.w  #1,O_LIFE(a3)
        beq.s   .gone
        bsr     half_step
        bsr     half_step
        cmp.w   #240-14,O_LIFE(a3)              ; out of the cannon's own rock first
        bhi.s   .free
        bsr     solid
        bne.s   .rock
.free:  moveq   #0,d2
        move.l  a4,a0
        lea     look_ball,a1
        bsr     put
        move.w  d6,d0
        bsr     hits_ship
        beq.s   .next
.rock:  clr.w   O_LIFE(a3)
.gone:  clr.w   SPR_CTRL(a4)
.next:  addq.w  #1,d6
        lea     O_SIZE(a3),a3
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d7,.ball
        rts

; --- The powers --------------------------------------------------------------

no_powers:
        clr.w   wide
        clr.w   rapid
        clr.w   shield
        clr.w   words_time
        rts

; Enemy A3 leaves a capsule: its own power, or one you have not. Changes D0-D2, A0, A1.
drop:   move.w  E_DROP(a3),d0
        lea     wide-2,a1                       ; (wide, rapid, shield: in the powers' order)
        moveq   #3-1,d1
.have:  tst.w   (a1,d0.w*2)
        beq.s   .this
        addq.w  #1,d0
        cmp.w   #SHIELD,d0
        bls.s   .on
        moveq   #WIDE,d0
.on:    dbf     d1,.have                        ; (all of them: points then)
.this:  lea     powers,a0
        moveq   #POWERS-1,d1
.find:  tst.w   O_LIFE(a0)
        beq.s   .found
        lea     O_SIZE(a0),a0
        dbf     d1,.find
        rts
.found: move.w  #POWER_LIFE,O_LIFE(a0)
        move.w  d0,O_ANGLE(a0)                  ; (which it is)
        move.l  E_X(a3),O_X(a0)
        move.l  E_Y(a3),O_Y(a0)
        rts

; The capsules stay where they were left, afloat, and the tunnel brings them to you
move_powers:
        lea     powers,a3
        lea     VID+VID_SPRITE+(SPR_POWER*VID_SPRITE_SIZE),a4
        moveq   #POWERS-1,d7
.power: tst.w   O_LIFE(a3)
        beq     .gone
        subq.w  #1,O_LIFE(a3)
        beq     .gone
        move.w  O_X(a3),d0                      ; left behind?
        sub.w   mid_x+2,d0
        add.w   #(SW/2)+40,d0
        cmp.w   #SW+80,d0
        bhs     .lost
        move.w  O_Y(a3),d0
        sub.w   mid_y+2,d0
        add.w   #(SH/2)+40,d0
        cmp.w   #SH+80,d0
        bhs     .lost
        tst.w   dead
        bne.s   .show
        move.w  O_X(a3),d0
        sub.w   ship_lx,d0
        add.w   #POWER_NEAR,d0
        cmp.w   #2*POWER_NEAR,d0
        bhs.s   .show
        move.w  O_Y(a3),d0
        sub.w   ship_ly,d0
        add.w   #POWER_NEAR,d0
        cmp.w   #2*POWER_NEAR,d0
        bhs.s   .show
        move.w  O_ANGLE(a3),d0                  ; yours
        lea     wide-2,a0
        move.w  #1,(a0,d0.w*2)
        move.w  d0,words
        move.w  #WORDS_TIME,words_time
        move.l  #POWER_POINTS,d0
        bsr     points
        moveq   #SFX_POWER,d0
        move.w  ship_x,d1
        asr.w   #6,d1
        bsr     sfx
        bra.s   .lost
.show:  cmp.w   #120,O_LIFE(a3)                 ; flashing before it goes
        bhs.s   .steady
        btst    #2,O_LIFE+1(a3)
        bne.s   .off
.steady: move.w clock,d0
        mulu.w  #900,d0
        bsr     sincos
        muls.w  #3*4,d2                         ; 3 pixels up and down
        move.l  O_X(a3),d0
        move.l  O_Y(a3),d1
        add.l   d2,d1
        moveq   #0,d2
        move.w  O_ANGLE(a3),d3
        lea     look_power-8,a1
        lea     (a1,d3.w*8),a1
        move.l  a4,a0
        bsr     put
        bra.s   .next
.lost:  clr.w   O_LIFE(a3)
.gone:
.off:   clr.w   SPR_CTRL(a4)
.next:  lea     O_SIZE(a3),a3
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d7,.power

        lea     VID+VID_SPRITE+(SPR_BUBBLE*VID_SPRITE_SIZE),a0  ; the shield round the ship
        clr.w   SPR_CTRL(a0)
        tst.w   shield
        beq.s   .none
        tst.w   dead
        bne.s   .none
        move.l  ship_lx,d0
        move.l  ship_ly,d1
        move.w  clock,d2
        mulu.w  #400,d2
        lea     look_bubble,a1
        bsr     put
.none:  rts

; --- Sparks ------------------------------------------------------------------

; D7 + 1 sparks fly from (D0, D1), as many as there is room for. Changes D0-D7, A0.
burst:  move.l  d0,d5
        move.l  d1,d6
        lea     sparks,a0
        moveq   #SPARKS-1,d4
.find:  tst.w   O_LIFE(a0)
        bne.s   .next
        move.l  d5,O_X(a0)
        move.l  d6,O_Y(a0)
        bsr     random
        and.w   #15,d0
        add.w   #12,d0
        move.w  d0,O_LIFE(a0)
        bsr     random                          ; any way, at 0.5-2.5 pixels a frame
        move.w  d0,d3
        bsr     sincos
        and.w   #7,d3
        addq.w  #2,d3
        muls.w  d3,d1
        muls.w  d3,d2
        move.l  d1,O_VX(a0)
        move.l  d2,O_VY(a0)
        subq.w  #1,d7
        bmi.s   .done
.next:  lea     O_SIZE(a0),a0
        dbf     d4,.find
.done:  rts

move_sparks:
        lea     sparks,a3
        lea     VID+VID_SPRITE+(SPR_SPARK*VID_SPRITE_SIZE),a4
        moveq   #SPARKS-1,d7
.spark: tst.w   O_LIFE(a3)
        beq.s   .gone
        subq.w  #1,O_LIFE(a3)
        beq.s   .gone
        bsr     half_step
        bsr     half_step
        moveq   #0,d2
        move.l  a4,a0
        lea     look_spark,a1
        bsr     put
        move.w  O_LIFE(a3),d0                   ; smaller and smaller
        moveq   #0,d1
        move.w  d0,d1
        lsl.l   #8,d1
        lsl.l   #4,d1
        add.l   #$2000,d1
        move.l  d1,SPR_SCALEX(a4)
        move.l  d1,SPR_SCALEY(a4)
        bra.s   .next
.gone:  clr.w   SPR_CTRL(a4)
.next:  lea     O_SIZE(a3),a3
        lea     VID_SPRITE_SIZE(a4),a4
        dbf     d7,.spark
        rts

; --- The boss ----------------------------------------------------------------
;
; Its guns and its core are enemies like the others, that it moves with it; its hull is two
; sprites, and stops your shots. Its place, boss_x and boss_y, is counted from the cave's own
; point (lv_bossx, lv_bossy) as if it came from above; boss_point turns that upside down in a
; level flown downwards, and on its side in one flown to the right.

; (D0, D1) from the boss's middle, 16.16 → where in the level
boss_point:
        add.l   boss_x,d0
        add.l   boss_y,d1
        tst.w   lv_turn
        beq.s   .upright
        bmi.s   .below
        exg     d0,d1                           ; from the right: its down is the screen's left
        neg.l   d0
        bra.s   .upright
.below: neg.l   d0
        neg.l   d1
.upright:
        swap    d0
        add.w   lv_bossx,d0
        swap    d0
        swap    d1
        add.w   lv_bossy,d1
        swap    d1
        rts

boss_comes:
        move.w  #B_COMES,boss
        clr.w   boss_time
        clr.w   boss_phase
        clr.l   boss_x
        move.l  #-40<<16,boss_y
        lea     boss_song,a0
        bsr     music

        lea     parts,a1
        lea     enemy,a3
        lea     boss_parts,a2
        moveq   #3-1,d7
.part:  tst.w   E_HP(a3)
        beq.s   .free
.next:  lea     E_SIZE(a3),a3                   ; (nearly all are free: the path is at its end)
        bra.s   .part
.free:  move.w  (a1)+,d0
        move.w  d0,E_KIND(a3)
        bsr     toughness
        move.w  d0,E_HP(a3)
        move.w  (a1)+,d0
        bsr     fire_time
        move.w  d0,E_FIRE(a3)
        clr.w   E_FLASH(a3)
        move.w  lv_turn,E_ANGLE(a3)
        clr.w   E_DROP(a3)
        move.l  a3,(a2)+
        lea     E_SIZE(a3),a3
        dbf     d7,.part
        rts

boss_moves:
        move.w  boss,d0
        beq     .done
        cmp.w   #B_GONE,d0
        beq     .gone
        cmp.w   #B_DIES,d0
        beq     .dies
        addq.w  #1,boss_time
        cmp.w   #B_FIGHTS,d0
        beq.s   .fights
        add.l   #$10000,boss_y                  ; down out of the roof
        cmp.l   #BOSS_Y<<16,boss_y
        blt     .place
        move.w  #B_FIGHTS,boss
        clr.w   boss_time

        ; It sways from side to side, faster when its guns are gone
.fights: move.w v_sway,d1
        move.l  boss_parts+8,a3
        cmp.w   #CORE,E_KIND(a3)
        bne.s   .slow
        move.w  v_sway_fast,d1
.slow:  add.w   d1,boss_phase
        move.w  boss_phase,d0
        bsr     sincos
        muls.w  #BOSS_SWAY*4,d2                 ; 16384ths to 16.16
        move.l  d2,boss_x
        move.w  boss_phase,d0                   ; and a little up and down, twice as fast
        add.w   d0,d0
        bsr     sincos
        muls.w  lv_bob,d2
        lsl.l   #2,d2
        add.l   #BOSS_Y<<16,d2
        move.l  d2,boss_y

        cmp.w   #CORE,E_KIND(a3)
        beq.s   .open
        move.l  boss_parts,a0                   ; both guns gone: the core opens
        move.l  boss_parts+4,a1
        move.w  E_HP(a0),d0
        or.w    E_HP(a1),d0
        bne     .shut
        move.w  #CORE,E_KIND(a3)
        moveq   #CORE,d0
        bsr     toughness
        move.w  d0,E_HP(a3)
        moveq   #60,d0
        bsr     fire_time
        move.w  d0,E_FIRE(a3)
        clr.w   boss_time
        moveq   #SFX_READY,d0
        moveq   #0,d1
        bsr     sfx
        bra.s   .place
.open:  tst.w   E_HP(a3)
        beq.s   .beaten
        move.w  v_fan_time,d0                   ; (0: no fans)
        beq.s   .place
        cmp.w   boss_time,d0
        bhi.s   .place
        clr.w   boss_time
        moveq   #0,d7
        move.b  opts+OPT_FAN,d7
        bsr     boss_fan

        ; Its parts go with it
.place: lea     boss_parts,a2
        lea     places,a1
        moveq   #3-1,d7
.part:  move.l  (a2)+,a3
        move.w  (a1)+,d0
        swap    d0
        clr.w   d0
        move.w  (a1)+,d1
        swap    d1
        clr.w   d1
        bsr     boss_point
        move.l  d0,E_X(a3)
        move.l  d1,E_Y(a3)
        dbf     d7,.part
.done:  rts

.shut:  tst.w   lv_early                        ; fans although the core is shut?
        beq.s   .place
        move.w  v_fan_time,d0
        beq.s   .place
        add.w   d0,d0
        cmp.w   boss_time,d0
        bhi.s   .place
        clr.w   boss_time
        moveq   #0,d7                           ; (a small one)
        bsr     boss_fan
        bra     .place

.beaten: move.w #B_DIES,boss
        move.w  #DYING,boss_time
        rom     ROM_MUSICSTOP

        ; It sinks, blowing up here and there; its balls are gone and it hurts no more
.dies:  add.l   #$5000,boss_y
        lea     balls,a0
        moveq   #BALLS-1,d0
.ball:  clr.w   O_LIFE(a0)
        lea     O_SIZE(a0),a0
        dbf     d0,.ball
        subq.w  #1,boss_time
        beq.s   .last
        move.w  boss_time,d0
        and.w   #7,d0
        bne.s   .done
        bsr     random
        move.l  d0,d3
        and.w   #63,d0                          ; anywhere on its hull
        sub.w   #32,d0
        move.w  d0,d1                           ; (heard from there)
        add.w   d0,d0
        swap    d0
        clr.w   d0
        swap    d3
        and.w   #31,d3
        sub.w   #16,d3
        swap    d3
        clr.w   d3
        move.l  d0,-(sp)
        moveq   #SFX_BOOM,d0
        bsr     sfx
        move.l  (sp)+,d0
        move.l  d3,d1
        bsr     boss_point
        moveq   #10-1,d7
        bra     burst

.last:  move.w  #B_GONE,boss
        move.w  #GONE_TIME,boss_time
        moveq   #SFX_CRASH,d0
        moveq   #0,d1
        bsr     sfx
        moveq   #0,d0
        moveq   #0,d1
        bsr     boss_point
        moveq   #SPARKS-1,d7
        bra     burst

.gone:  tst.w   boss_time
        beq     .done
        subq.w  #1,boss_time
        bne     .done
        move.w  #1,ending
        rts

; A fan of 3 + 2 x D7 balls from the core, the way it looks. Changes D0-D7, A0.
boss_fan:
        move.w  d7,d6
        addq.w  #1,d6
        mulu.w  #FAN_STEP,d6
        neg.w   d6
        add.w   #16384,d6                       ; the first one's way
        add.w   lv_turn,d6
        add.w   d7,d7
        addq.w  #3-1,d7                         ; how many, less one
        lea     balls,a0
        moveq   #BALLS-1,d5
.find:  tst.w   O_LIFE(a0)
        bne.s   .next
        move.l  E_X(a3),O_X(a0)
        move.l  E_Y(a3),O_Y(a0)
        move.w  d6,d0
        bsr     sincos
        muls.w  v_fan_ball,d1
        muls.w  v_fan_ball,d2
        asr.l   #8,d1
        asr.l   #8,d2
        move.l  d1,O_VX(a0)
        move.l  d2,O_VY(a0)
        move.w  #240,O_LIFE(a0)
        add.w   #FAN_STEP,d6
        subq.w  #1,d7
        bmi.s   .done
.next:  lea     O_SIZE(a0),a0
        dbf     d5,.find
.done:  moveq   #SFX_BALL,d0
        bra     enemy_sfx

; The hull: shown, stops your shots, and is not to be flown into
boss_hull:
        move.w  boss,d0
        beq     .none
        cmp.w   #B_GONE,d0
        bhs     .none
        lea     VID+VID_SPRITE+(SPR_BOSS*VID_SPRITE_SIZE),a0
        move.l  lv_hull,a1
        move.l  #-(HULL_W/2)<<16,d0
        moveq   #0,d1
        bsr     boss_point
        move.w  lv_turn,d2
        bsr     put
        move.w  #SPR_ON|(2<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  #(HULL_W/2)<<16,d0
        moveq   #0,d1
        bsr     boss_point
        bsr     put
        move.w  #SPR_ON|SPR_FLIPX|(2<<SPR_PRIO),SPR_CTRL(a0)
        cmp.w   #B_DIES,boss
        beq.s   .out

        moveq   #0,d0
        moveq   #0,d1
        bsr     boss_point
        move.l  d0,d5                           ; its middle, whole pixels
        move.l  d1,d6
        swap    d5
        swap    d6
        lea     shots,a3
        moveq   #SHOTS-1,d7
.shot:  tst.w   O_LIFE(a3)
        beq.s   .next
        move.w  O_X(a3),d0
        sub.w   d5,d0
        move.w  O_Y(a3),d1
        sub.w   d6,d1
        tst.w   lv_turn
        ble.s   .level
        exg     d0,d1                           ; (it is on its side)
.level: add.w   #58,d0
        cmp.w   #2*58,d0                        ; within 58 pixels to either side
        bhs.s   .next
        add.w   #20,d1
        cmp.w   #2*20,d1                        ; and 20 up or down
        bhs.s   .next
        clr.w   O_LIFE(a3)
        move.l  O_X(a3),d0
        move.l  O_Y(a3),d1
        movem.l d5-d7,-(sp)
        moveq   #2-1,d7
        bsr     burst
        movem.l (sp)+,d5-d7
.next:  lea     O_SIZE(a3),a3
        dbf     d7,.shot
        moveq   #SPR_BOSS,d0
        bsr     hits_ship
        bne.s   .out
        moveq   #SPR_BOSS+1,d0
        bra     hits_ship
.out:   rts
.none:  clr.w   VID+VID_SPRITE+(SPR_BOSS*VID_SPRITE_SIZE)+SPR_CTRL
        clr.w   VID+VID_SPRITE+((SPR_BOSS+1)*VID_SPRITE_SIZE)+SPR_CTRL
        rts

; --- Points, ships and the texts ---------------------------------------------

; D0.L more points, and another ship for every so many of them. Changes D0, D1.
points: add.l   score,d0
        move.l  d0,score
        cmp.l   record,d0
        bls.s   .lower
        move.l  d0,record
.lower: cmp.l   next_bonus,d0
        blo.s   .done
        move.l  v_bonus,d0
        add.l   d0,next_bonus
        cmp.w   #MOST_LIVES,lives
        bhs.s   .done
        addq.w  #1,lives
        moveq   #SFX_READY,d0
        moveq   #0,d1
        bsr     sfx
.done:  rts

show_score:
        move.l  #VID+VID_SPRITE+(SPR_TEXT*VID_SPRITE_SIZE),text_at
        clr.w   big
        tst.w   title
        bne     show_title
        move.l  score,d0
        moveq   #6,d1
        moveq   #5,d2
        bsr     number
        lea     txt_high,a0
        move.w  #124,d1
        moveq   #5,d2
        bsr     print
        move.l  record,d0
        move.w  #148,d1
        moveq   #5,d2
        bsr     number

        ; The ships you have left, small, from the right
        lea     VID+VID_SPRITE+(SPR_ICON*VID_SPRITE_SIZE),a0
        move.w  lives,d3
        subq.w  #2,d3                           ; (not the one that flies)
        move.l  #(SW-6-24)<<16,d1
        moveq   #ICONS-1,d0
.icon:  clr.w   SPR_CTRL(a0)
        tst.w   d3
        bmi.s   .none
        move.l  look_ship,SPR_IMAGE(a0)
        move.w  #SHIP_W,SPR_W(a0)
        move.w  #SHIP_H,SPR_H(a0)
        move.l  d1,SPR_X(a0)
        clr.l   SPR_Y(a0)
        move.l  #$8000,SPR_SCALEX(a0)
        move.l  #$8000,SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  subq.w  #1,d3
        sub.l   #18<<16,d1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.icon

        tst.w   words_time                      ; what you just took
        beq.s   .noword
        subq.w  #1,words_time
        move.w  words,d0
        lea     power_words-4,a0
        move.l  (a0,d0.w*4),a0
        move.w  #(SW-(10*8))/2,d1
        move.w  #226,d2
        bsr     print
.noword:
        tst.w   over
        bne     .lost
        cmp.w   #B_GONE,boss
        beq.s   .clear
        move.w  at,d0                           ; the level's name, as it starts
        sub.w   #FADE,d0
        cmp.w   #150,d0
        bhs     texts_end
        move.l  lv_name,a0
        move.w  #(SW-(21*8))/2,d1
        moveq   #28,d2
        bsr     print
        bra     texts_end
.clear: move.w  #1,big
        move.l  lv_clear,a0
        move.w  #(SW-(14*16))/2,d1
        move.w  #92,d2
        bsr     print
        clr.w   big
        bra     texts_end
.lost:
        move.w  #1,big
        lea     txt_over,a0
        move.w  #(SW-(9*16))/2,d1
        move.w  #92,d2
        bsr     print
        clr.w   big
        cmp.w   #OVER_TIME,over
        blo     texts_end
        move.w  clock,d0                        ; flashing
        and.w   #32,d0
        bne     texts_end
        lea     txt_again,a0
        move.w  #(SW-(18*8))/2,d1
        move.w  #124,d2
        bsr     print

texts_end:
        move.l  text_at,a0                      ; the letters not used
.off:   cmp.l   #VID+VID_SPRITE+((SPR_TEXT+TEXTS)*VID_SPRITE_SIZE),a0
        bhs.s   .done
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .off
.done:  rts

; The title: its letters rise one after the other, as if on the wind, and stay afloat
show_title:
        addq.w  #1,title_time
        bpl.s   .counted
        move.w  #$4000,title_time
.counted: lea   VID+VID_SPRITE+(SPR_ICON*VID_SPRITE_SIZE),a0
        moveq   #ICONS-1,d0
.icon:  clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.icon

        lea     VID+VID_SPRITE+(SPR_LOGO*VID_SPRITE_SIZE),a0
        move.l  #logo,d5
        move.l  #((SW-(6*LOGO_STEP)-LOGO_W)/2)<<16,d4
        move.w  title_time,d6                   ; this letter's time
        moveq   #0,d7
.letter: clr.w  SPR_CTRL(a0)
        tst.w   d6
        bmi.s   .next
        moveq   #0,d3
        moveq   #44,d0                          ; how far below: slower and slower
        sub.w   d6,d0
        bmi.s   .arrived
        mulu.w  d0,d0
        lsr.l   #3,d0
        move.w  d0,d3
.arrived: move.w clock,d0
        mulu.w  #500,d0
        move.w  d7,d1
        mulu.w  #6000,d1
        sub.w   d1,d0
        bsr     sincos
        muls.w  #4*4,d2                         ; 4 pixels up and down
        swap    d3
        clr.w   d3
        add.l   d2,d3
        add.l   #44<<16,d3
        move.l  d5,SPR_IMAGE(a0)
        move.w  #LOGO_W,SPR_W(a0)
        move.w  #LOGO_H,SPR_H(a0)
        clr.w   SPR_ANGLE(a0)                   ; (the shield's sprite turns)
        move.l  d4,SPR_X(a0)
        move.l  d3,SPR_Y(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.next:  subq.w  #7,d6                           ; the next one a little later
        add.l   #LOGO_W*LOGO_H,d5
        add.l   #LOGO_STEP<<16,d4
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #LOGO,d7
        blo.s   .letter

        lea     txt_high,a0
        move.w  #124,d1
        moveq   #5,d2
        bsr     print
        move.l  record,d0
        move.w  #148,d1
        moveq   #5,d2
        bsr     number
        cmp.w   #100,title_time                 ; then the rest
        blo     texts_end
        lea     txt_line,a0
        move.w  #(SW-(22*8))/2,d1
        move.w  #112,d2
        bsr     print
        lea     txt_keys,a0
        move.w  #(SW-(27*8))/2,d1
        move.w  #226,d2
        bsr     print
        move.w  clock,d0
        and.w   #32,d0
        bne     texts_end
        lea     txt_start,a0
        move.w  #(SW-(10*8))/2,d1
        move.w  #160,d2
        bsr     print
        bra     texts_end

; D0.L as six digits at (D1, D2). Changes D0-D4, A0-A2.
number: lea     digits+6,a0
        moveq   #6-1,d4
.digit: divul.l #10,d3:d0
        add.b   #'0',d3
        move.b  d3,-(a0)
        dbf     d4,.digit

; The text A0 at (D1, D2), twice as large if big. Changes D0-D4, A0-A2.
print:  move.l  text_at,a1
        ext.l   d1
        swap    d1
        ext.l   d2
        swap    d2
        move.l  #8<<16,d3                       ; from one letter to the next
        moveq   #0,d4                           ; its scale, 0 = as it is
        tst.w   big
        beq.s   .letter
        add.l   d3,d3
        move.l  #$20000,d4
        add.l   #$48000,d1                      ; it grows from its middle
        add.l   #$48000,d2
.letter: moveq  #0,d0
        move.b  (a0)+,d0
        beq.s   .end
        sub.w   #' ',d0
        beq.s   .space
        mulu.w  #9*9,d0
        lea     font,a2
        add.l   d0,a2
        move.l  a2,SPR_IMAGE(a1)
        move.w  #9,SPR_W(a1)
        move.w  #9,SPR_H(a1)
        move.l  d1,SPR_X(a1)
        move.l  d2,SPR_Y(a1)
        move.l  d4,SPR_SCALEX(a1)
        move.l  d4,SPR_SCALEY(a1)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a1)
        lea     VID_SPRITE_SIZE(a1),a1
.space: add.l   d3,d1
        bra.s   .letter
.end:   move.l  a1,text_at
        rts

; --- What the settings make of the game --------------------------------------

; The game's numbers as the operator has them. Changes D0-D2, A0.
tune:   moveq   #OPT_SPEED,d2
        move.l  #SPEED,d0
        bsr     tuned
        move.w  d0,v_speed
        moveq   #OPT_FOES,d2
        move.l  #DRONE_SPEED,d0
        bsr     tuned
        move.l  d0,v_drone
        move.l  #HUNTER_SPEED,d0
        bsr     tuned
        move.l  d0,v_hunter
        move.l  #SWING,d0
        bsr     tuned
        move.w  d0,v_swing
        moveq   #OPT_BALLS,d2
        move.l  #BALL_SPEED,d0
        bsr     tuned
        move.l  d0,v_ball
        move.l  #6*256,d0                       ; the fan's: 1.5 pixels a frame
        bsr     tuned
        move.w  d0,v_fan_ball
        moveq   #OPT_BOSS,d2
        move.l  #SWAY_SPEED,d0
        bsr     tuned
        move.w  d0,v_sway
        move.l  #SWAY_FAST,d0
        bsr     tuned
        move.w  d0,v_sway_fast
        moveq   #FAN_TIME,d0
        bsr     fire_time
        move.w  d0,v_fan_time
        moveq   #0,d0
        move.b  opts+OPT_RATE,d0
        lea     rates,a0
        move.w  (a0,d0.w*2),v_reload
        moveq   #0,d0
        move.b  opts+OPT_BONUS,d0
        lea     bonuses,a0
        move.l  (a0,d0.w*4),v_bonus
        rts

; D0.L as much as setting D2 says, a percentage. Changes D1, A0.
tuned:  moveq   #0,d1
        lea     opts,a0
        move.b  (a0,d2.w),d1
        cmp.w   #OPT_SPEED,d2                   ; yours: 70 + 10n %, the others' 50 + 25n %
        bne.s   .theirs
        mulu.w  #10,d1
        add.w   #70,d1
        bra.s   percent
.theirs: mulu.w #25,d1
        add.w   #50,d1

; D0.L x D1.L / 100
percent: muls.l d1,d0
        divs.l  #100,d0
        rts

; D0.W = an enemy's kind → D0.W = the hits it takes, at least one. Changes D1.
toughness:
        move.l  a0,-(sp)
        moveq   #0,d1
        move.b  opts+OPT_HITS,d1
        cmp.w   #POD,d0
        blo.s   .small
        move.b  opts+OPT_BOSSHITS,d1
.small: mulu.w  #50,d1
        add.w   #50,d1
        lea     hits,a0
        move.w  (a0,d0.w*2),d0
        ext.l   d0
        mulu.w  d0,d1
        add.l   #50,d1
        divu.w  #100,d1
        move.w  d1,d0
        bne.s   .done
        moveq   #1,d0
.done:  move.l  (sp)+,a0
        rts

; D0.W = frames until a shot, 0 = none → D0.W as the operator has it. Changes D1.
fire_time:
        move.l  a0,-(sp)
        moveq   #0,d1
        move.b  opts+OPT_FIRE,d1
        lea     waits,a0
        move.w  (a0,d1.w*2),d1
        mulu.w  d1,d0
        divu.w  #100,d0
        and.l   #$FFFF,d0
        move.l  (sp)+,a0
        rts

; --- The operator's menu -----------------------------------------------------
;
; Left, right, left, right, up, up, down on the title, as in the other games. Up and down
; choose a line, left and right change it, the button does what it says (the sound test
; plays its sound); Esc, or EXIT, goes back to the title.

; → D0 = what was pressed just now: 1 left, 2 right, 4 up, 8 down, 16 the button. Changes D1.
new_keys:
        moveq   #0,d0
        tst.w   joy_x
        beq.s   .nox
        bpl.s   .right
        or.w    #1,d0
        bra.s   .nox
.right: or.w    #2,d0
.nox:   tst.w   joy_y
        beq.s   .noy
        bpl.s   .down
        or.w    #4,d0
        bra.s   .noy
.down:  or.w    #8,d0
.noy:   move.w  keys_were,d1
        move.w  d0,keys_were
        not.w   d1
        and.w   d1,d0
        tst.w   pressed
        beq.s   .done
        or.w    #16,d0
.done:  rts

; D0 = new_keys' → Z clear: the code has just been keyed. Changes D1, D2, A0, A1.
code_step:
        moveq   #1,d1
        lsr.w   #1,d0
        bcs.s   .key
        moveq   #2,d1
        lsr.w   #1,d0
        bcs.s   .key
        moveq   #3,d1
        lsr.w   #1,d0
        bcs.s   .key
        moveq   #4,d1
        lsr.w   #1,d0
        bcs.s   .key
        moveq   #0,d1
        rts
.key:   lea     code_keys,a0                    ; the last ones, the newest last
        moveq   #CODE_LEN-2,d2
.shift: move.b  1(a0),(a0)+
        dbf     d2,.shift
        move.b  d1,(a0)
        lea     code_keys,a0
        lea     the_code,a1
        moveq   #CODE_LEN-1,d2
.same:  cmpm.b  (a0)+,(a1)+
        bne.s   .no
        dbf     d2,.same
        moveq   #1,d1
        rts
.no:    moveq   #0,d1
        rts

service:
        lea     code_keys,a0                    ; (next time from its start)
        moveq   #CODE_LEN-1,d0
.forget: clr.b  (a0)+
        dbf     d0,.forget
        clr.w   svc_line
        clr.w   svc_done
        clr.w   ending
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        bsr     svc_text

        ; The rows of the map are 8 lines high and the menu's lines want air between them, so
        ; a line list says which line of the map each line of the screen shows
        lea     svc_list,a0
        lea     svc_heights,a1
        moveq   #0,d0                           ; the screen's line
        moveq   #0,d1                           ; the row's first line in the map
.row:   moveq   #0,d2
        move.b  (a1)+,d2                        ; how high it is here
        beq.s   .listed
        moveq   #0,d3
.line:  move.l  d1,d4
        add.l   d3,d4
        cmp.w   #8,d3
        blo.s   .drawn
        moveq   #0,d4                           ; the air: the empty row at the top
.drawn: sub.l   d0,d4
        move.w  d0,(a0)+
        move.w  #VID_TILE+TL_SCROLLY,(a0)+
        move.l  d4,(a0)+
        addq.w  #1,d0
        addq.w  #1,d3
        cmp.w   d2,d3
        blo.s   .line
        addq.l  #8,d1
        bra.s   .row
.listed: move.w #COP_END,(a0)+
        move.l  #svc_list,VID+VID_COPPER
        move.w  #VID_CTRL_COPPER,VID+VID_CTRL

        lea     VID+VID_TILE,a0                 ; the menu in front, the rock behind it
        clr.w   TL_CTRL(a0)
        move.w  #40,TL_MAPW(a0)
        move.w  #30,TL_MAPH(a0)
        move.l  #svc_map,TL_MAP(a0)
        move.l  #menu_font,TL_TILES(a0)
        move.w  #TL_ON,TL_CTRL(a0)
        lea     VID_TILE_SIZE(a0),a0
        move.w  lv_size,TL_MAPW(a0)
        move.w  lv_size,TL_MAPH(a0)
        move.l  lv_map,TL_MAP(a0)
        move.l  lv_tiles,TL_TILES(a0)
        moveq   #SFX_READY,d0
        moveq   #0,d1
        bsr     sfx
        bra.s   .move

.loop:  rom     ROM_WAITVBL
        bsr     fade
        addq.w  #1,at                           ; the camera flies on, round and round
        move.w  lv_last,d0
        cmp.w   at,d0
        bhs.s   .move
        clr.w   at
.move:  bsr     camera
        lea     VID+VID_TILE,a0
        clr.l   TL_SCROLLX(a0)
        clr.l   TL_SCROLLY(a0)
        move.l  cam_x,VID_TILE_SIZE+TL_SCROLLX(a0)
        move.l  cam_y,VID_TILE_SIZE+TL_SCROLLY(a0)
        bsr     update_sfx
        tst.w   svc_done
        beq.s   .still
        subq.w  #1,svc_done
        bne.s   .still
        bsr     svc_text
.still: bsr     read_input
        bsr     esc_pressed
        bne     .leave
        bsr     new_keys
        move.w  d0,d5
        beq.s   .loop
        move.w  svc_line,d6
        btst    #2,d5
        beq.s   .noup
        subq.w  #1,d6
        bpl.s   .noup
        moveq   #SVC_ITEMS-1,d6                 ; round to the last
.noup:  btst    #3,d5
        beq.s   .nodown
        addq.w  #1,d6
        cmp.w   #SVC_ITEMS,d6
        blo.s   .nodown
        moveq   #0,d6
.nodown: cmp.w  svc_line,d6
        beq.s   .same
        move.w  d6,svc_line
        clr.w   svc_done
.same:  mulu.w  #MI_SIZE,d6
        lea     svc_items,a2
        add.l   d6,a2                           ; A2: its line
        moveq   #-1,d1
        btst    #0,d5
        bne.s   .change
        moveq   #1,d1
        btst    #1,d5
        beq.s   .nochange
.change: bsr    svc_change
.nochange: btst #4,d5
        beq.s   .text
        cmp.w   #MK_ACTION,MI_KIND(a2)
        bne.s   .test
        move.l  MI_NAMES(a2),d0                 ; a deed: its routine (0: EXIT)
        beq.s   .leave
        move.l  d0,a0
        jsr     (a0)
        move.w  #60,svc_done
        moveq   #SFX_READY,d0
        moveq   #0,d1
        bsr     sfx
        bra.s   .text
.test:  cmp.w   #OPT_SOUND,MI_OPT(a2)
        bne.s   .text
        moveq   #0,d0
        move.b  opts+OPT_SOUND,d0
        moveq   #0,d1
        bsr     sfx
.text:  bsr     svc_text
        bra     .loop
.leave: clr.w   VID+VID_CTRL                    ; the line list off
        bsr     save_options
        bsr     layers
        clr.w   start_at
        bra     titles

; A2 = a line, D1 = 1 or -1: its setting one on or back. Changes D0-D2, A0.
svc_change:
        cmp.w   #MK_ACTION,MI_KIND(a2)
        beq.s   .done
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d2
        move.b  (a0),d2
        add.w   d1,d2
        cmp.w   MI_COUNT(a2),d2                 ; (-1 is too large as well)
        bhs.s   .done
        move.b  d2,(a0)
        cmp.w   #OPT_MUSIC,MI_OPT(a2)
        bne.s   .tick
        lea     title_song,a0
        bsr     music
.tick:  moveq   #SFX_HIT,d0
        moveq   #0,d1
        bra     sfx
.done:  rts

; The deeds
svc_record:
        clr.l   record
        rts
svc_factory:
        lea     opts_default,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        lea     title_song,a0                   ; (it may have been off)
        bra     music

; The menu's words. Changes D0-D7, A0-A3.
svc_text:
        lea     svc_map,a0                      ; the panel
        move.w  #(40*30)-1,d0
.panel: move.w  #1,(a0)+
        dbf     d0,.panel
        lea     txt_service,a0
        move.w  #(2*40)+11,d1
        moveq   #60,d3
        bsr     svc_print
        lea     txt_svc_keys,a0
        move.w  #(28*40)+3,d1
        moveq   #1,d3
        bsr     svc_print
        lea     svc_items,a2
        moveq   #0,d7
.item:  move.w  MI_ROW(a2),d6
        mulu.w  #40,d6
        moveq   #1,d3
        cmp.w   svc_line,d7
        bne.s   .plain
        moveq   #60,d3                          ; the one chosen: gold, with >
        lea     txt_mark,a0
        move.w  d6,d1
        addq.w  #3,d1
        bsr     svc_print
.plain: move.l  MI_LABEL(a2),a0
        move.w  d6,d1
        addq.w  #5,d1
        bsr     svc_print
        bsr     svc_value                       ; A0: its value, ending in column 36
        move.l  a0,a3
        move.w  d6,d1
        add.w   #36,d1
.length: tst.b  (a3)+
        beq.s   .known
        subq.w  #1,d1
        bra.s   .length
.known: bsr     svc_print
        lea     MI_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #SVC_ITEMS,d7
        blo.s   .item
        rts

; A2 = a line, D7 = its number → A0 = its value's words. Changes D0-D2, D4.
svc_value:
        cmp.w   #MK_ACTION,MI_KIND(a2)
        bne.s   .set
        lea     txt_none,a0
        tst.w   svc_done
        beq.s   .out
        cmp.w   svc_line,d7
        bne.s   .out
        lea     txt_done,a0
.out:   rts
.set:   lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d0
        move.b  (a0),d0
        cmp.w   #MK_NAMES,MI_KIND(a2)
        bne.s   .number
        move.l  MI_NAMES(a2),a0
        move.l  (a0,d0.w*4),a0
        rts
.number: mulu.w MI_STEP(a2),d0
        moveq   #0,d1
        move.w  MI_BASE(a2),d1
        add.l   d1,d0
        lea     svc_word+6,a0
        clr.b   (a0)
        cmp.w   #MK_PERCENT,MI_KIND(a2)
        bne.s   .digit
        move.b  #'%',-(a0)
.digit: divul.l #10,d4:d0
        add.b   #'0',d4
        move.b  d4,-(a0)
        tst.l   d0
        bne.s   .digit
        rts

; The text A0 at the place D1 of the map, D3 = its letters' space (1, or 60 for gold).
; Changes D0, D1, A0, A1.
svc_print:
        lea     svc_map,a1
        add.w   d1,d1
        add.w   d1,a1
.letter: moveq  #0,d0
        move.b  (a0)+,d0
        beq.s   .end
        sub.w   #' ',d0
        add.w   d3,d0
        move.w  d0,(a1)+
        bra.s   .letter
.end:   rts

; The settings from updraft.cfg; none there, or not settings: as the game comes
load_options:
        lea     cfg_name,a0
        lea     opts_file,a1
        moveq   #4+OPTS,d1
        rom     ROM_LOAD
        cmp.l   #4+OPTS,d0
        bne.s   .new
        cmp.l   #OPTS_MAGIC,opts_file
        bne.s   .new
        lea     svc_items,a2                    ; each within its values?
        moveq   #SVC_ITEMS-1,d7
.item:  cmp.w   #MK_ACTION,MI_KIND(a2)
        beq.s   .next
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d0
        move.b  (a0),d0
        cmp.w   MI_COUNT(a2),d0
        bhs.s   .new
.next:  lea     MI_SIZE(a2),a2
        dbf     d7,.item
        rts
.new:   lea     opts_default,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy
        rts

save_options:
        move.l  #OPTS_MAGIC,opts_file
        lea     cfg_name,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        lea     opts_file,a0
        moveq   #4+OPTS,d2
        rom     ROM_WRITE
        rom     ROM_CLOSE
.done:  rts

; --- Sound effects -----------------------------------------------------------

; Effect D0, from where enemy A3 is. Changes D0, D1.
enemy_sfx:
        move.w  E_X(a3),d1
        sub.w   mid_x+2,d1

; Effect D0, D1.W pixels to the right of the screen's middle. Changes D0, D1.
sfx:    movem.l d2/a0-a2,-(sp)
        ext.l   d0
        move.l  d0,d2
        lsl.l   #8,d2                           ; its voice (AUD_VOICE is 256)
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        add.l   d2,a0
        move.l  d0,d2
        lsl.l   #5,d2
        lea     effects,a1
        add.l   d2,a1
        lea     sfx_left,a2
        move.w  X_FRAMES(a1),(a2,d0.l*2)
        move.l  #CMD_CUT,AUD_CMD(a0)
        muls.w  #26214,d1                       ; 0.4 percent a pixel, 16.16
        move.l  d1,AUD_PAN(a0)
        moveq   #0,d0
        move.w  X_WAVE(a1),d0
        move.l  d0,AUD_WAVE(a0)
        move.l  X_PITCH(a1),AUD_PITCH(a0)
        move.l  X_VOLUME(a1),AUD_VOLUME(a0)
        move.l  X_DECAY(a1),AUD_DECAY(a0)
        move.l  X_CUTOFF(a1),AUD_CUTOFF(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        clr.l   AUD_ATTACK(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #30<<16,AUD_RELEASE(a0)
        move.l  #40<<16,AUD_PULSEWIDTH(a0)
        move.l  #18<<16,AUD_REVERB_SEND(a0)     ; it is a cave
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d2/a0-a2
        rts

; Every frame: the pitch and the filter of those that sound go on sliding
update_sfx:
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        lea     effects,a1
        lea     sfx_left,a2
        moveq   #SFX_VOICES-1,d7
.voice: tst.w   (a2)+
        beq.s   .next
        subq.w  #1,-2(a2)
        bne.s   .slide
        move.l  #CMD_KEYOFF,AUD_CMD(a0)
        bra.s   .next
.slide: move.l  AUD_PITCH(a0),d0
        add.l   X_SLIDE(a1),d0
        move.l  d0,AUD_PITCH(a0)
        move.l  AUD_CUTOFF(a0),d0               ; down a sixteenth a frame
        move.l  d0,d1
        lsr.l   #4,d1
        sub.l   d1,d0
        move.l  d0,AUD_CUTOFF(a0)
.next:  lea     AUD_VOICE(a0),a0
        lea     X_SIZE(a1),a1
        dbf     d7,.voice
        rts

; → D0.L = a random number (xorshift). Changes D1, D2.
random: move.l  seed,d0
        move.l  d0,d1
        moveq   #13,d2
        lsl.l   d2,d1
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

        data

look_ship:  dc.l    sprites+SHIP_AT
            dc.w    SHIP_W,SHIP_H
look_flame: dc.l    sprites+FLAME_AT
            dc.w    FLAME_W,FLAME_H
look_shot:  dc.l    sprites+SHOT_AT
            dc.w    SHOT_W,SHOT_H
look_spark: dc.l    sprites+SPARK_AT
            dc.w    SPARK_W,SPARK_H

look_ball:  dc.l    sprites+BALL_AT
            dc.w    BALL_W,BALL_H
look_enemy: dc.l    sprites+DRONE_AT            ; in their kinds' order
            dc.w    DRONE_W,DRONE_H
            dc.l    sprites+HUNTER_AT
            dc.w    HUNTER_W,HUNTER_H
            dc.l    sprites+TURRET_AT
            dc.w    TURRET_W,TURRET_H
            dc.l    sprites+POD_AT
            dc.w    POD_W,POD_H
            dc.l    sprites+SHUT_AT
            dc.w    SHUT_W,SHUT_H
            dc.l    sprites+CORE_AT
            dc.w    CORE_W,CORE_H
            dc.l    sprites+CARRIER_AT          ; and the drone that carries a power
            dc.w    CARRIER_W,CARRIER_H
look_enemy3:dc.l    sprites+PACKET_AT
            dc.w    PACKET_W,PACKET_H
            dc.l    sprites+DART_AT
            dc.w    DART_W,DART_H
            dc.l    sprites+DIODE_AT
            dc.w    DIODE_W,DIODE_H
            dc.l    sprites+POD_AT
            dc.w    POD_W,POD_H
            dc.l    sprites+SHUT_AT
            dc.w    SHUT_W,SHUT_H
            dc.l    sprites+CORE_AT
            dc.w    CORE_W,CORE_H
            dc.l    sprites+PACKETG_AT
            dc.w    PACKETG_W,PACKETG_H
hits:       dc.w    1,2,3,16,1,32               ; how many each takes
worth:      dc.w    100,250,500,1000,0,5000     ; the points for each
reloads:    dc.w    0,0,95,75,0,50              ; frames between its shots, 0 = no more
starts:     dc.w    0,0,0,AT_BEND,0,AT_SHAFT,0,AT_BOSS ; the operator's: where a game starts
            dc.w    1,0,1,AT_LOOP,1,AT_BOSS2,2,0,2,AT_CROSS,2,AT_BOSS3 ; (the level and the place in it), …
rates:      dc.w    13,RELOAD,5,3               ; … frames between your shots, …
waits:      dc.w    0,160,100,65,40             ; … theirs, percent (0: they do not shoot), …
bonuses:    dc.l    $7FFFFFFF,5000,10000,20000  ; … and the points for another ship
opts_default: dc.b  2,2,0,3,1,2,1,2,2,1,2,2,0,1,0,0
the_code:   dc.b    1,2,1,2,3,3,4               ; left, right, left, right, up, up, down
CODE_LEN    equ     7
            even

; The menu's lines: the words, the names of the values (or a deed's routine, 0: EXIT), the
; setting, how it shows, how many values, a number's first and step, its row
MI_LABEL        equ     0
MI_NAMES        equ     4
MI_OPT          equ     8
MI_KIND         equ     10
MI_COUNT        equ     12
MI_BASE         equ     14
MI_STEP         equ     16
MI_ROW          equ     18
MI_SIZE         equ     20
MK_NUMBER       equ     0
MK_PERCENT      equ     1
MK_NAMES        equ     2
MK_ACTION       equ     3
SVC_ITEMS       equ     19
svc_items:
        dc.l    sl_0,0
        dc.w    OPT_LIVES,MK_NUMBER,6,1,1,4
        dc.l    sl_1,sn_bonus
        dc.w    OPT_BONUS,MK_NAMES,4,0,0,5
        dc.l    sl_2,sn_yesno
        dc.w    OPT_GOD,MK_NAMES,2,0,0,6
        dc.l    sl_3,0
        dc.w    OPT_SPEED,MK_PERCENT,9,70,10,7
        dc.l    sl_4,sn_rate
        dc.w    OPT_RATE,MK_NAMES,4,0,0,8
        dc.l    sl_power,sn_offon
        dc.w    OPT_NOPOWER,MK_NAMES,2,0,0,9
        dc.l    sl_5,0
        dc.w    OPT_FOES,MK_PERCENT,7,50,25,11
        dc.l    sl_6,0
        dc.w    OPT_HITS,MK_PERCENT,6,50,50,12
        dc.l    sl_7,sn_fire
        dc.w    OPT_FIRE,MK_NAMES,5,0,0,13
        dc.l    sl_8,0
        dc.w    OPT_BALLS,MK_PERCENT,7,50,25,14
        dc.l    sl_9,0
        dc.w    OPT_BOSSHITS,MK_PERCENT,6,50,50,16
        dc.l    sl_10,0
        dc.w    OPT_BOSS,MK_PERCENT,7,50,25,17
        dc.l    sl_11,0
        dc.w    OPT_FAN,MK_NUMBER,5,3,2,18
        dc.l    sl_12,sn_start
        dc.w    OPT_START,MK_NAMES,10,0,0,20
        dc.l    sl_13,sn_onoff
        dc.w    OPT_MUSIC,MK_NAMES,2,0,0,21
        dc.l    sl_14,0
        dc.w    OPT_SOUND,MK_NUMBER,7,0,1,22
        dc.l    sl_15,svc_record
        dc.w    -1,MK_ACTION,0,0,0,24
        dc.l    sl_16,svc_factory
        dc.w    -1,MK_ACTION,0,0,0,25
        dc.l    sl_17,0
        dc.w    -1,MK_ACTION,0,0,0,26

svc_heights: dc.b   2,2,12,4,10,10,10,10,10,10,3,10,10,10,10,3,10,10,10,3,10,10,10,3,10,10,10,4,10,2,0
            even
sn_bonus:   dc.l    sv_never,sv_5000,sv_10000,sv_20000
sn_yesno:   dc.l    sv_no,sv_yes
sn_onoff:   dc.l    sv_off,sv_on
sn_offon:   dc.l    sv_on,sv_off
sn_rate:    dc.l    sv_slow,sv_normal,sv_fast,sv_maniac
sn_fire:    dc.l    sv_off,sv_low,sv_normal,sv_high,sv_maniac
sn_start:   dc.l    sv_tunnel,sv_bend,sv_shaft,sv_boss,sv_ice,sv_loop,sv_iceboss
            dc.l    sv_board,sv_cross,sv_boardboss
sl_power:   dc.b    "POWERS",0
sl_0:       dc.b    "SHIPS",0
sl_1:       dc.b    "EXTRA SHIP EVERY",0
sl_2:       dc.b    "INVINCIBLE",0
sl_3:       dc.b    "YOUR SPEED",0
sl_4:       dc.b    "YOUR FIRE RATE",0
sl_5:       dc.b    "ENEMY SPEED",0
sl_6:       dc.b    "ENEMY HITS",0
sl_7:       dc.b    "ENEMY FIRE",0
sl_8:       dc.b    "ENEMY SHOT SPEED",0
sl_9:       dc.b    "BOSS HITS",0
sl_10:      dc.b    "BOSS SPEED",0
sl_11:      dc.b    "BOSS FAN SHOTS",0
sl_12:      dc.b    "START AT",0
sl_13:      dc.b    "MUSIC",0
sl_14:      dc.b    "SOUND TEST",0
sl_15:      dc.b    "CLEAR THE RECORD",0
sl_16:      dc.b    "FACTORY SETTINGS",0
sl_17:      dc.b    "EXIT",0
sv_never:   dc.b    "NEVER",0
sv_5000:    dc.b    "5000",0
sv_10000:   dc.b    "10000",0
sv_20000:   dc.b    "20000",0
sv_no:      dc.b    "NO",0
sv_yes:     dc.b    "YES",0
sv_off:     dc.b    "OFF",0
sv_on:      dc.b    "ON",0
sv_slow:    dc.b    "SLOW",0
sv_normal:  dc.b    "NORMAL",0
sv_fast:    dc.b    "FAST",0
sv_maniac:  dc.b    "MANIAC",0
sv_low:     dc.b    "LOW",0
sv_high:    dc.b    "HIGH",0
sv_tunnel:  dc.b    "THE TUNNEL",0
sv_bend:    dc.b    "THE BEND",0
sv_shaft:   dc.b    "THE SHAFT",0
sv_boss:    dc.b    "THE BOSS",0
sv_ice:     dc.b    "2: THE ICE",0
sv_loop:    dc.b    "2: THE CIRCLE",0
sv_iceboss: dc.b    "2: THE BOSS",0
sv_board:   dc.b    "3: THE BOARD",0
sv_cross:   dc.b    "3: CROSSING",0
sv_boardboss: dc.b  "3: THE BOSS",0
txt_service: dc.b   "OPERATOR SETTINGS",0
txt_svc_keys: dc.b  "ARROWS: CHOOSE AND SET   ESC: BACK",0
txt_mark:   dc.b    ">",0
txt_none:   dc.b    0
txt_done:   dc.b    "DONE",0
cfg_name:   dc.b    "updraft.cfg",0
            even
look_power: dc.l    sprites+WIDE_AT             ; in the powers' order
            dc.w    WIDE_W,WIDE_H
            dc.l    sprites+RAPID_AT
            dc.w    RAPID_W,RAPID_H
            dc.l    sprites+SHLD_AT
            dc.w    SHLD_W,SHLD_H
look_bubble: dc.l   sprites+BUBBLE_AT
            dc.w    BUBBLE_W,BUBBLE_H
power_words: dc.l   txt_wide,txt_rapid,txt_shield
look_hull:  dc.l    sprites+HULL_AT
            dc.w    HULL_W,HULL_H
look_hull2: dc.l    sprites+HULL2_AT
            dc.w    HULL2_W,HULL2_H
look_hull3: dc.l    sprites+HULL3_AT
            dc.w    HULL3_W,HULL3_H
parts:      dc.w    POD,140,POD,177,SHUT,0      ; the boss's: what, frames until it shoots
places:     dc.w    -POD_X,POD_Y,POD_X,POD_Y,0,CORE_Y

txt_wide:   dc.b    "WIDE SHOTS",0             ; ten letters each
txt_rapid:  dc.b    "RAPID FIRE",0
txt_shield: dc.b    " SHIELD ON",0
txt_high:   dc.b    "HI",0
txt_line:   dc.b    "WHERE RIGHT BECOMES UP",0
txt_start:  dc.b    "PRESS FIRE",0
txt_keys:   dc.b    "ARROWS FLY  -  SPACE SHOOTS",0
txt_clear:  dc.b    "MOUNTAIN CLEAR",0
txt_clear2: dc.b    "DEEP ICE CLEAR",0
txt_clear3: dc.b    "CIRCUITS CLEAR",0
txt_name:   dc.b    "LEVEL 1  THE MOUNTAIN",0
txt_name2:  dc.b    "LEVEL 2  THE DEEP ICE",0
txt_name3:  dc.b    "LEVEL 3  THE CIRCUITS",0
txt_over:   dc.b    "GAME OVER",0
txt_again:  dc.b    "FIRE TO PLAY AGAIN",0
            even

; An effect
X_WAVE          equ     0                       ; W
X_FRAMES        equ     2                       ; W  how long until it is let go
X_PITCH         equ     4                       ; L  semitones, 16.16
X_SLIDE         equ     8                       ; L  ... and what it changes a frame
X_VOLUME        equ     12                      ; L  percent, 16.16
X_DECAY         equ     16                      ; L  ms, 16.16
X_CUTOFF        equ     20                      ; L  Hz, 16.16
X_SIZE          equ     32

effects:    dc.w    WAVE_PULSE,6                ; your shot: a short zap down
            dc.l    81<<16,-$20000,9<<16,90<<16,7000<<16,0,0
            dc.w    WAVE_SQUARE,4               ; a hit: a tick of metal
            dc.l    88<<16,-$8000,12<<16,60<<16,9000<<16,0,0
            dc.w    WAVE_NOISE,24               ; an enemy blown up
            dc.l    66<<16,-$C000,30<<16,380<<16,6500<<16,0,0
            dc.w    WAVE_NOISE,56               ; you are
            dc.l    58<<16,-$6000,42<<16,1000<<16,9000<<16,0,0
            dc.w    WAVE_TRIANGLE,10            ; they shoot: a drop
            dc.l    70<<16,-$14000,22<<16,160<<16,5000<<16,0,0
            dc.w    WAVE_SINE,24                ; a new ship: up
            dc.l    60<<16,$8000,24<<16,420<<16,12000<<16,0,0
            dc.w    WAVE_PULSE,18               ; a power: up, brightly
            dc.l    67<<16,$10000,16<<16,300<<16,9000<<16,0,0

; The points of the ship that must not touch rock, from its middle, flying right
corners:    dc.w    14*64,0
            dc.w    2*64,-5*64
            dc.w    2*64,5*64
            dc.w    -9*64,-9*64
            dc.w    -9*64,9*64
            dc.w    -14*64,0
CORNERS         equ     6

; The levels (LV_...)
levels:     dc.l    path,enemy_list,map,tiles,far_map,far_tiles,palette,song,txt_name,txt_clear,look_hull,look_enemy
            dc.w    PATH_LEN-1,MAP_SIZE,MAP_SIZE*16,CAVE_X,0,0,7,0,0,0
            dc.l    path2,enemy_list2,map2,tiles2,far_map2,far_tiles2,palette2,song2,txt_name2,txt_clear2,look_hull2,look_enemy
            dc.w    PATH2_LEN-1,MAP2_SIZE,MAP2_SIZE*16,ICE_X,ICE_Y,32768,12,1,0,0
            dc.l    path3,enemy_list3,map3,tiles3,far_map3,far_tiles3,palette3,song3,txt_name3,txt_clear3,look_hull3,look_enemy3
            dc.w    PATH3_LEN-1,MAP3_SIZE,MAP3_SIZE*16,CHIP_X,CHIP_Y,16384,10,1,1,0

path:       incbin  "path.bin"
path2:      incbin  "path2.bin"
enemy_list2: incbin "enemies2.bin"
palette2:   incbin  "palette2.bin"
map2:       incbin  "map2.bin"
far_map2:   incbin  "far_map2.bin"
tiles2:     incbin  "tiles2.bin"
far_tiles2: incbin  "far_tiles2.bin"
path3:      incbin  "path3.bin"
enemy_list3: incbin "enemies3.bin"
palette3:   incbin  "palette3.bin"
map3:       incbin  "map3.bin"
far_map3:   incbin  "far_map3.bin"
tiles3:     incbin  "tiles3.bin"
far_tiles3: incbin  "far_tiles3.bin"
enemy_list: incbin  "enemies.bin"
sine:       incbin  "sine.bin"
palette:    incbin  "palette.bin"
map:        incbin  "map.bin"
far_map:    incbin  "far_map.bin"
tiles:      incbin  "tiles.bin"
far_tiles:  incbin  "far_tiles.bin"
sprites:    incbin  "sprites.bin"
font:       incbin  "font.bin"
menu_font:  incbin  "menu_font.bin"
logo:       incbin  "logo.bin"
        even
song:       incbin  "updraft.n68s"
            even
song2:      incbin  "ice.n68s"
            even
song3:      incbin  "circuits.n68s"
            even
boss_song:  incbin  "boss.n68s"
            even
title_song: incbin  "title.n68s"
        even

        bss

at:         ds.w    1                       ; the frame of the path
heading:    ds.w    1                       ; which way is forwards, 65536 a turn
ahead:      ds.w    1                       ; the ship from the screen's middle, along the path …
aside:      ds.w    1                       ; … and across it, 64ths
ship_x:     ds.w    1                       ; the same on the screen
ship_y:     ds.w    1
dead:       ds.w    1                       ; frames until the next ship, 0 = flying
safe:       ds.w    1                       ; frames it cannot be hurt
kills:      ds.w    1                       ; enemies shot down
mid_x:      ds.l    1                       ; the screen's middle in the level
mid_y:      ds.l    1
cam_x:      ds.l    1                       ; its top left corner
cam_y:      ds.l    1
seed:       ds.l    1
next_enemy: ds.l    1                       ; the row of enemies.bin that comes next
ship_lx:    ds.l    1                       ; the ship in the level, 16.16
ship_ly:    ds.l    1
head_cos:   ds.w    1
head_sin:   ds.w    1
ship_angle: ds.w    1
ship_cos:   ds.w    1
ship_sin:   ds.w    1
lean:       ds.w    1
reload:     ds.w    1
joy_x:      ds.w    1
joy_y:      ds.w    1
fire:       ds.w    1
light:      ds.w    1
score:      ds.l    1
record:     ds.l    1                       ; the best since the program started
next_bonus: ds.l    1                       ; the points for the next ship
text_at:    ds.l    1                       ; the next letter's sprite
lives:      ds.w    1                       ; ships, the one that flies too
over:       ds.w    1                       ; 0 = playing, else frames since the game was lost
pressed:    ds.w    1
big:        ds.w    1
digits:     ds.b    8
clock:      ds.w    1
title:      ds.w    1                       ; 1 = the title is shown
title_time: ds.w    1                       ; frames of it
esc_held:   ds.w    1
start_at:   ds.w    1                       ; the frame of the path the next flight starts at
keys_were:  ds.w    1                       ; the arrows held a frame ago
svc_line:   ds.w    1                       ; the menu's line chosen
svc_done:   ds.w    1                       ; frames that DONE is shown
v_speed:    ds.w    1                       ; the game's numbers, as the operator has them (tune)
v_reload:   ds.w    1
v_swing:    ds.w    1
v_fan_ball: ds.w    1
v_fan_time: ds.w    1
v_sway:     ds.w    1
v_sway_fast: ds.w   1
v_drone:    ds.l    1
v_hunter:   ds.l    1
v_ball:     ds.l    1
v_bonus:    ds.l    1
opts_file:  ds.l    1                       ; updraft.cfg: OPTS_MAGIC …
opts:       ds.b    OPTS                    ; … and the settings (OPT_…)
code_keys:  ds.b    8                       ; the title's last arrows
svc_word:   ds.b    8
level:      ds.w    1                       ; 0, 1 or 2
lv_path:    ds.l    1                       ; what it is made of: as in the table levels
lv_foes:    ds.l    1
lv_map:     ds.l    1
lv_tiles:   ds.l    1
lv_far_map: ds.l    1
lv_far_tiles: ds.l  1
lv_palette: ds.l    1
lv_song:    ds.l    1
lv_name:    ds.l    1
lv_clear:   ds.l    1
lv_hull:    ds.l    1
lv_looks:   ds.l    1
lv_last:    ds.w    1
lv_size:    ds.w    1
lv_pixels:  ds.w    1
lv_bossx:   ds.w    1
lv_bossy:   ds.w    1
lv_turn:    ds.w    1
lv_bob:     ds.w    1
lv_early:   ds.w    1
lv_pulse:   ds.w    2
wide:       ds.w    1                       ; the powers you have, in their order
rapid:      ds.w    1
shield:     ds.w    1
words:      ds.w    1                       ; the one you just took, …
words_time: ds.w    1                       ; … and frames its name is still shown
svc_map:    ds.w    40*30
svc_list:   ds.l    2*(SH+1)
ending:     ds.w    1                       ; 0, or frames since it began to get dark
boss:       ds.w    1                       ; B_...
boss_time:  ds.w    1
boss_phase: ds.w    1                       ; where in its swaying, 65536 a turn
boss_x:     ds.l    1                       ; its middle in the level, 16.16
boss_y:     ds.l    1
boss_parts: ds.l    3                       ; the enemies that are its guns and its core
sfx_left:   ds.w    SFX_VOICES              ; frames left of each effect
shots:      ds.b    SHOTS*O_SIZE
sparks:     ds.b    SPARKS*O_SIZE
balls:      ds.b    BALLS*O_SIZE
enemy:      ds.b    ENEMIES*E_SIZE
powers:     ds.b    POWERS*O_SIZE           ; O_ANGLE: which it is
things_end:
