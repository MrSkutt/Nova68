; WICK – the last light in the keep. An isometric game in the spirit of the mid-eighties' castle mazes, where you are
; the light: a small stub of a candle in a keep gone dark, and the braziers in it are to be lit again.
;
; Everything on the screen is lit as it is drawn, pixel by pixel. The pieces the keep is built of (pieces.bin, made by
; make_graphics.cs) are not pictures but what pictures are made of: each pixel has its colour, its depth, which way it
; faces and which small cube of the room it is in.
;
;   the picture   640 x 360 in RGB565: the pieces put together by their depth, so nothing has to be sorted, and Wick
;                 passes behind, before and through all there is. A room is built once; what moves is put into it anew
;                 each frame, the blitter putting back what was there
;   the light     tile layer 0, over the picture: every pixel of it is a number, 24 levels of your light x 8 of the
;                 room's, and the palette makes darkness of it, so the braziers flicker by 192 colours changed
;   your light    11 cycles a pixel: where it is and which way it faces, looked up in 11 MB of light worked out as the
;                 game starts (TABLE: 44 distances in depth x 32 directions x 64 x 64 places)
;   the shadows   a ray from your flame to each small cube (16 units a side) that has something to see in it, 60 times a
;                 second, past whatever stands in its way (SOLID). A cube in shadow has its light looked up where there
;                 is no memory at all, which reads as 0: no test for each pixel
;
; His flame is his life, and its strength how far he sees: water drips on it (a crate over the pool takes the drops), a
; draught from a window tears at it (not in the lee of a crate or a pillar), and shades creep up from behind and blow at
; it, but shrink from him when he looks their way, and melt in a brazier's light. It grows again by a fire that burns, and
; when it goes out he wakes by the last one.
;
; The second floor stands under water: tile layer 1, between the picture and the light, has for each pixel how high in the
; room it is, and the palette covers what lies under the surface, so a tide costs 34 colours a frame. Rafts and crates
; float on it, the flames are seen again in it, and Wick had better not fall in.
;
; On the third, among books and under the roof, bats are drawn to the strongest light there is: his, till a brazier burns.
; A bell sends them home, and the shades with them; loose planks bear him but a moment.
;
; On the fourth the floors are ice, and its light is cold: he slides on it and stops but slowly, a crate pushed on it
; goes on till something stops it, and a gust from a window drives him before it.
;
; And over it all is the top of the tower, under the open sky, with a storm and a beacon.
;
; When all the braziers of a floor burn the keep is awake: its rooms turn warm, the song goes over into major, and a gate
; of stone sinks before the stairs to the next floor. The floors are a list (floor_list): another one is its rooms, how
; many braziers they have, where he starts and which room has the gate. The last one has none.
;
; Left, right, left, right, up, up, down on the title opens the operator's menu, as an arcade machine's: how hard the
; game is, which floor it starts on, each danger by itself, a sound test. Kept in wick.cfg.
;
; The arrows walk along the room's sides (up is up and right), Space (or A) jumps; walk into a crate to push it. Go
; near a brazier to light it. Esc leaves.
;
; Build:  dotnet run tools/assets/examples/asm/wick/make_graphics.cs     (the pieces, already made)
;         python3 tools/assets/examples/asm/wick/make_song.py            (the song, too)
;         rmac -p -m68040 -i../../../../sdk -o wick.n68 wick.s

        include "nova68.i"

SW              equ     640
SH              equ     360
SROWS           equ     368                     ; (whole tiles down)
OX              equ     320                     ; where the room's far corner is
OY              equ     92
TILES_X         equ     40
TILES_Y         equ     23
TILES_N         equ     (TILES_X*TILES_Y)
ROOM            equ     512                     ; a room's side, units
CELL            equ     64

; The light's table: for each depth, direction and place, twice the level (a byte a pixel, two at once)
TABLE           equ     $04000000               ; full light …
HALF            equ     $01000000               ; … half of it, this much after …
DARK            equ     $10000000               ; … and none: past the end of the memory
LEVELS          equ     24
AS_IT_IS        equ     254                     ; the light number of what shines by itself
PLANES          equ     44                      ; 8 pixels of depth each
MIDPLANE        equ     22
REACH           equ     128                     ; pixels
NEAR            equ     64                      ; … within this many the light is worked out every frame
ROWS64          equ     (64*2)                  ; bytes a row of it
PLANE           equ     (64*64*2)

; The small cubes: 40 x 40 x 16, the room's own from 4, 4
CUBES_X         equ     40
CUBES_L         equ     (CUBES_X*CUBES_X)
CUBES_N         equ     (CUBES_L*16)
CUBE_LIT        equ     0                       ; (two of them outside the room: always lit, never)
CUBE_DARK       equ     1
CUBE_HALF       equ     2
SEE             equ     12                      ; how far your light is followed, cubes
SEE_N           equ     ((SEE*2)+1)

; An object: what moves, or changes
O_ON            equ     0                       ; W
O_KIND          equ     2                       ; W  OK_…
O_X             equ     4                       ; L  units, 24.8
O_Y             equ     8
O_Z             equ     12
O_PIECE         equ     16                      ; L
O_MOVED         equ     20                      ; W  to be drawn anew
O_LEFT          equ     22                      ; W  where it is on the screen …
O_TOP           equ     24
O_RIGHT         equ     26
O_BOTTOM        equ     28
O_WLEFT         equ     30                      ; W  … and was
O_WTOP          equ     32
O_WRIGHT        equ     34
O_WBOTTOM       equ     36
O_SX            equ     38                      ; W  its own point there, …
O_SY            equ     40
O_DEPTH         equ     42                      ; W  … depth …
O_CUBE          equ     44                      ; W  … and cube
O_BOX           equ     46                      ; L  its box, or 0
O_OLDBOX        equ     52                      ; 6 W  its box as the light has it
O_SHADE         equ     64                      ; 32 bytes: the room's light on each direction
O_SIZE          equ     96
OK_PIECE        equ     0
OK_FLAME        equ     1                       ; shines by itself
OK_SHADOW       equ     2
OK_WICK         equ     3
OK_WATER        equ     4
OK_NIGHT        equ     5                       ; no fire's light on it: a shade, but for its eyes; a window's pane
OBJECTS         equ     32                      ; (a power of 2)
OBJ_THINGS      equ     0                       ; crates and lifts
OBJ_FIRES       equ     8
OBJ_SMALL       equ     12                      ; drops and their rings, shades, a window's pane
OBJ_SHADOW      equ     29
OBJ_WICK        equ     30
OBJ_FLAME       equ     31

; A box that stops you
B_X0            equ     0                       ; W
B_Y0            equ     2
B_Z0            equ     4
B_X1            equ     6
B_Y1            equ     8
B_Z1            equ     10
B_OBJ           equ     12                      ; L  what it is of, or 0
B_FLAGS         equ     16                      ; W  BF_…
B_SIZE          equ     20
BF_PUSH         equ     1
BF_LIFT         equ     2
BF_RAFT         equ     4
BF_LOOSE        equ     8
BOXES           equ     64

; A brazier
Z_X             equ     0                       ; W  its fire's middle, units
Z_Y             equ     2
Z_Z             equ     4
Z_LIT           equ     6                       ; W  0, 1 its light is on its way (Z_ROW), 2 spreading, 3 there
Z_SX            equ     8                       ; W  on the screen
Z_SY            equ     10
Z_D             equ     12                      ; W  its depth / 16
Z_ROW           equ     14                      ; W
Z_SEEN          equ     16                      ; L  a byte a cube: seen from it
Z_OBJ           equ     20                      ; L  its fire
Z_NUMBER        equ     24                      ; W
Z_COL           equ     26                      ; W  (how far in its row Z_ROW of cubes the rays have come)
Z_SIZE          equ     32
BRAZIERS        equ     4
RING_MOST       equ     8                       ; tiles of a new light in a frame

HALF_W          equ     11                      ; Wick's: half his width, and how high he is
TALL            equ     54
FLAME_Z         equ     58                      ; where his light is
RUN             equ     600                     ; units a frame, 24.8
JUMP            equ     1830
GRAVITY         equ     80
ICE_GRIP        equ     5                       ; on ice his speed comes and goes by 1/32 of what is wanted a frame …
ICE_SNAP        equ     40                      ; … till it is this near
ICE_WIND        equ     450                     ; a gust on the ice drives him on, so fast at most
SLIDES          equ     4                       ; crates sliding on the ice at once
SL_BOX          equ     0                       ; L  its box (0: none)
SL_X            equ     4                       ; L  how fast, 24.8 along x …
SL_Y            equ     8                       ; L  … and along y
SL_SIZE         equ     12
DOOR_AT         equ     224                     ; the doorways' middles
DOOR_ROOM       equ     10

; Four pixels across and two down of the light layer: two of the 2 x 2 ones
        macro   LIGHT4
        move.l  (a0)+,d0
        move.w  (a2)+,d2
        add.l   (a3,d2.l*4),d0
        move.w  (a1,d0.l),d4
        swap    d4
        move.l  (a0)+,d0
        move.w  (a2)+,d2
        add.l   (a3,d2.l*4),d0
        move.w  (a1,d0.l),d4
        addq.l  #2,a1
        move.l  d4,d5
        add.l   (a6)+,d4
        add.l   SW-4(a6),d5
        move.l  d4,(a5)+
        move.l  d5,12(a5)
        endm

        text
        bra     start
        include "assets.i"
        even

start:  lea     VID,a6
        move.w  #2,VID_MODE(a6)                 ; 640 x 360, RGB565
        move.l  #pic,VID_BITMAP(a6)
        clr.w   VID_CTRL(a6)
        clr.l   VID_BACKDROP(a6)
        lea     VID_SPRITE(a6),a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        lea     tile_map,a0                     ; tile layer 0: each tile its own
        moveq   #0,d0
.map:   move.w  d0,(a0)+
        addq.w  #1,d0
        cmp.w   #TILES_N,d0
        bne.s   .map
        lea     VID_TILE(a6),a0
        move.w  #TILES_X,TL_MAPW(a0)
        move.w  #TILES_Y,TL_MAPH(a0)
        move.l  #tile_map,TL_MAP(a0)
        move.l  #lit,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        clr.l   TL_SCROLLY(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        move.l  #$1D872B41,seed
        lea     normals,a0                      ; the night's light: more on what faces up, some on the right
        lea     sky,a1
        moveq   #NORMALS-1,d7
.sky:   move.w  6(a0),d0
        bpl.s   .up
        moveq   #0,d0
.up:    mulu.w  #5,d0
        moveq   #14,d1
        lsr.l   d1,d0
        addq.w  #1,d0
        cmp.w   #7000,(a0)
        blt.s   .left
        addq.w  #2,d0
.left:  move.b  d0,(a1)+
        addq.l  #8,a0
        dbf     d7,.sky
        lea     txt_match,a0                    ; (three seconds: said)
        move.w  #216,d1
        move.w  #170,d2
        move.w  #$FD8A,d3
        bsr     say
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL
        move.l  #TABLE,d0                       ; the light's table cleared, meanwhile …
        bsr     clear_table
        bsr     make_paths
        move.l  #TABLE+HALF,d0
        bsr     clear_table
        bsr     make_light
        move.l  #room_light,night_light
        bsr     load_options                    ; (and the night's palettes)
        bsr     make_levels
        lea     palettes_awake,a0
        move.l  #room_light_awake,light_from
        bsr     make_palettes
        lea     palettes_dawn,a0
        move.l  #room_light_dawn,light_from
        bsr     make_palettes
        bsr     fixed_colours
        clr.w   VID+VID_CTRL
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL

; --- The title: a room with the name in it --------------------------------------

title:  bsr     new_state
        moveq   #0,d0
        bsr     night_of
        lea     song,a0
        bsr     play_song
        move.l  #1,burning                      ; (the title's own brazier)
        move.w  #1,on_title
        clr.w   room
        bsr     enter_room
        bra     loop

; D0 = the light at night (a room_light, 0 the keep's own): the night's palettes made of it if it is another
night_of:
        tst.l   d0
        bne.s   .own
        move.l  #room_light,d0
.own:   cmp.l   night_light,d0
        beq.s   .same
        move.l  d0,night_light
        move.w  #-1,dark_now
        bsr     use_options
.same:  rts

new_game:
        moveq   #0,d0
        move.b  opts+OPT_START,d0
        move.w  d0,floor
        clr.l   total_time
        clr.w   total_outs
; Floor `floor`, from its start
start_floor:
        bsr     new_state
        move.w  floor,d0
        lea     floor_list,a0
        move.l  (a0,d0.w*4),a0
        move.l  a0,floor_at
        move.l  FL_LIGHT(a0),d0                 ; its own light at night
        bsr     night_of
        moveq   #0,d0
        move.w  FL_X(a0),d0
        lsl.l   #8,d0
        move.l  d0,wick_x
        move.l  d0,safe_x                       ; (until a brazier burns he wakes here)
        moveq   #0,d0
        move.w  FL_Y(a0),d0
        lsl.l   #8,d0
        move.l  d0,wick_y
        move.l  d0,safe_y
        moveq   #0,d0
        move.w  FL_Z(a0),d0
        lsl.l   #8,d0
        move.l  d0,wick_z
        move.l  d0,safe_z
        move.w  FL_FACING(a0),facing
        move.w  FL_ROOM(a0),room
        move.w  room,safe_room
        lea     song,a0
        bsr     play_song
        bsr     enter_room
        bra     loop

; The stairs up from it
climb:  clr.w   go_to
        move.l  floor_time,d0                   ; (the whole keep's)
        add.l   d0,total_time
        move.w  outs,d0
        add.w   d0,total_outs
        clr.w   stairs_end
        clr.w   stairs_time
        move.w  #1,on_stairs
        move.w  #STAIRS,room
        move.l  #1<<(STAIRS*4),burning          ; (a brazier of their own)
        move.l  #(484<<8),wick_x
        move.l  #(32<<8),wick_y
        clr.l   wick_z
        move.w  #4,facing
        bsr     enter_room
        bra     loop
; Up there: the next floor, or the title if there is none yet
climbed: clr.w  go_to
        bsr     next_floor
        beq     title
        addq.w  #1,floor
        bra     start_floor

; Nothing burns, nothing is open
new_state:
        clr.w   on_title
        clr.w   on_stairs
        clr.w   awake
        clr.w   dawn
        clr.w   waking
        clr.w   away
        clr.w   gate_goes
        clr.w   gate_open
        clr.l   gate
        clr.l   burning
        clr.l   floor_time
        clr.w   outs
        clr.w   go_to
        bra     full_flame

; --- Every frame ------------------------------------------------------------------

loop:   rom     ROM_WAITVBL
        bsr     colours
        bsr     read_input
        tst.w   on_title
        beq.s   .play
        bsr     title_walk
        tst.w   service                         ; the operator's menu, or its code?
        beq.s   .code
        bsr     service_frame
        bra     .both
.code:  bsr     new_keys
        bsr     code_step
        beq     .both
        bsr     service_open
        bra     .both
.play:  tst.w   on_stairs
        beq.s   .floor
        bsr     stairs_walk
        bsr     walk
        bra     .both
.floor: tst.w   waking
        beq.s   .plays
        bsr     wakes
        tst.w   away
        beq.s   .here
        bsr     drips                           ; (the gate's room is looked at, he is not in it)
        bra     .both
.plays: addq.l  #1,floor_time
.here:  tst.w   out                             ; (in the dark he stands still)
        beq.s   .burns
        clr.w   joy_x
        clr.w   joy_y
        clr.w   jump_new
.burns: bsr     walk
        bsr     wade
        tst.w   out
        bne.s   .out
        bsr     braziers_near
.out:   bsr     dangers
.both:  bsr     tide
        bsr     floats
        bsr     slides
        bsr     planks
        bsr     bell
        bsr     lifts
        bsr     gates
        bsr     place_wick
        bsr     fires
        bsr     draw_objects
        bsr     spreading
        bsr     see
        bsr     shine
        bsr     dust
        bsr     sounds
        addq.w  #1,clock
        tst.w   quit
        bne     bye
        tst.w   on_title
        beq.s   .game
        tst.w   jump_new                        ; the title: jump starts
        beq     loop
        bra     new_game
.game:  move.w  go_to,d0
        beq     loop
        tst.w   outdoors                        ; (from the tower's top only one way leads, but for going out)
        beq.s   .on_goes
        tst.w   awake
        bne     title
.on_goes:
        tst.w   on_stairs
        bne     climbed
        tst.w   d0
        bmi     climb                           ; (UP)
        clr.w   go_to
        cmp.w   #2,away                         ; from the gate back to him
        bne.s   .stays
        clr.w   away
        move.l  was_x,wick_x
        move.l  was_y,wick_y
        move.l  was_z,wick_z
        move.w  d0,room
        bsr     enter_room
        bsr     put_things
        bra     loop
.stays: tst.w   out                             ; it went out: he wakes by the last fire
        beq.s   .walks
        move.l  safe_x,wick_x
        move.l  safe_y,wick_y
        move.l  safe_z,wick_z
        move.w  safe_room,d0
.walks: move.w  d0,room
        bsr     enter_room
        bra     loop
bye:    rom     ROM_MUSICSTOP
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        moveq   #SFX_VOICES-1,d0
.quiet: move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.quiet
        lea     VID+VID_SPRITE,a0
        move.w  #SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        moveq   #0,d1
        rom     ROM_EXIT

; --- Input -------------------------------------------------------------------------

; joy_x, joy_y: along the room's sides, -256 – 256; jump_new: pressed just now
read_input:
        lea     INP,a0
        clr.w   joy_x
        clr.w   joy_y
        lea     INP_KEYS(a0),a1
        move.w  INP_PAD+PAD_BUTTONS(a0),d2      ; (the controller's cross does as the arrows)
        btst    #($4F&7),$4F>>3(a1)             ; right: along x
        sne     d0
        btst    #13,d2
        sne     d1
        or.b    d1,d0
        beq.s   .lft
        add.w   #256,joy_x
.lft:   btst    #($50&7),$50>>3(a1)
        sne     d0
        btst    #12,d2
        sne     d1
        or.b    d1,d0
        beq.s   .dwn
        sub.w   #256,joy_x
.dwn:   btst    #($51&7),$51>>3(a1)             ; down: along y
        sne     d0
        btst    #11,d2
        sne     d1
        or.b    d1,d0
        beq.s   .up
        add.w   #256,joy_y
.up:    btst    #($52&7),$52>>3(a1)
        sne     d0
        btst    #10,d2
        sne     d1
        or.b    d1,d0
        beq.s   .pad
        sub.w   #256,joy_y
.pad:   moveq   #0,d4                           ; for the menu: 1 left, 2 right, 4 up, 8 down
        tst.w   joy_x
        beq.s   .nox
        bpl.s   .rgt
        addq.w  #1,d4
        bra.s   .nox
.rgt:   addq.w  #2,d4
.nox:   tst.w   joy_y
        beq.s   .noy
        bpl.s   .dwnw
        addq.w  #4,d4
        bra.s   .noy
.dwnw:  addq.w  #8,d4
.noy:   move.w  INP_PAD+PAD_LX(a0),d0           ; a stick walks the way it points on the screen
        move.w  INP_PAD+PAD_LY(a0),d1
        cmp.w   #16000,d0
        ble.s   .sleft
        or.w    #2,d4
        bra.s   .stick
.sleft: cmp.w   #-16000,d0
        bge.s   .sup
        or.w    #1,d4
        bra.s   .stick
.sup:   cmp.w   #-16000,d1
        bge.s   .sdown
        or.w    #4,d4
        bra.s   .stick
.sdown: cmp.w   #16000,d1
        ble.s   .stick
        or.w    #8,d4
.stick: move.w  d4,arrows
        ext.l   d0
        ext.l   d1
        move.l  d0,d2
        bpl.s   .ax
        neg.l   d2
.ax:    move.l  d1,d3
        bpl.s   .ay
        neg.l   d3
.ay:    add.l   d3,d2
        cmp.l   #9000,d2
        blt.s   .still
        move.l  d0,d2                           ; x = right + down, y = down - right
        add.l   d1,d0
        sub.l   d2,d1
        asr.l   #7,d0
        asr.l   #7,d1
        bsr     .limit
        move.w  d0,joy_x
        exg     d0,d1
        bsr     .limit
        move.w  d0,joy_y
.still: moveq   #0,d1
        btst    #($2C&7),$2C>>3(a1)
        beq.s   .notsp
        moveq   #1,d1
.notsp: move.w  INP_PAD+PAD_BUTTONS(a0),d0
        and.w   #PAD_A,d0
        or.w    d0,d1
        move.w  jump_held,d0
        move.w  d1,jump_held
        eor.w   #1,d0
        and.w   d1,d0
        move.w  d0,jump_new
        btst    #($29&7),$29>>3(a1)             ; Esc: to the title, and from there out
        sne     d0
        and.w   #1,d0
        move.w  esc_held,d1
        move.w  d0,esc_held
        eor.w   #1,d1
        and.w   d0,d1
        beq.s   .done
        tst.w   on_title
        beq.s   .title
        tst.w   service                         ; (or from the operator's menu back)
        bne     service_close
        move.w  #1,quit
.done:  rts
.title: addq.l  #4,sp                           ; (out of the loop)
        bsr     fade_out
        bra     title
.limit: cmp.w   #256,d0
        ble.s   .low
        move.w  #256,d0
.low:   cmp.w   #-256,d0
        bge.s   .in
        move.w  #-256,d0
.in:    rts

; --- Wick ---------------------------------------------------------------------------

walk:   move.w  joy_x,d0
        or.w    joy_y,d0
        beq.s   .stand
        move.w  joy_x,d0                        ; which way he looks: one of eight
        move.w  joy_y,d1
        bsr     eighth
        move.w  d0,facing
        addq.w  #1,steps
        bra.s   .speed
.stand: clr.w   steps
.speed: move.w  joy_x,d0                        ; how fast he would go
        muls.w  #RUN,d0
        asr.l   #8,d0
        move.w  joy_y,d1
        muls.w  #RUN,d1
        asr.l   #8,d1
        tst.w   joy_x
        beq.s   .straight
        tst.w   joy_y
        beq.s   .straight
        muls.w  #182,d0                         ; (aslant: no faster)
        asr.l   #8,d0
        muls.w  #182,d1
        asr.l   #8,d1
.straight:
        tst.w   ice_on                          ; on ice (not on what stands on it) that comes but slowly, and goes so
        beq.s   .grip
        tst.l   on_box
        bne.s   .grip
        tst.w   blown                           ; (a gust drives him from the window: he can but hold against it)
        beq.s   .calm
        cmp.w   #1,wind_kind
        bne.s   .gusty
        add.l   #ICE_WIND,d0
        bra.s   .calm
.gusty: add.l   #ICE_WIND,d1
.calm:  lea     vel_x,a0
        bsr     slide
        exg     d0,d1
        lea     vel_y,a0
        bsr     slide
        exg     d0,d1
.grip:  move.l  d0,vel_x
        move.l  d1,vel_y
        ; along x, then along y: what is in the way stops only that
        tst.l   vel_x
        beq.s   .y
        move.l  vel_x,move_x
        clr.l   move_y
        move.l  wick_x,-(sp)
        bsr     go
        move.l  (sp)+,d0
        cmp.l   wick_x,d0
        bne.s   .y
        clr.l   vel_x
.y:     tst.l   vel_y
        beq.s   .up
        clr.l   move_x
        move.l  vel_y,move_y
        move.l  wick_y,-(sp)
        bsr     go
        move.l  (sp)+,d0
        cmp.l   wick_y,d0
        bne.s   .up
        clr.l   vel_y
.up:    tst.w   jump_new
        beq.s   .fall
        tst.w   on_ground
        beq.s   .fall
        move.l  #JUMP,speed_z
        moveq   #SFX_JUMP,d0
        bsr     sfx
.fall:  sub.l   #GRAVITY,speed_z
        cmp.l   #-2600,speed_z
        bge.s   .fast
        move.l  #-2600,speed_z
.fast:  move.w  on_ground,was_ground
        clr.w   on_ground
        move.l  wick_z,d0
        add.l   speed_z,d0
        bpl.s   .above
        moveq   #0,d0                           ; the floor
        clr.l   on_box
        bsr     .land
.above: move.l  wick_z,d7
        move.l  d0,wick_z
        bsr     hit_box
        beq.s   .free
        tst.l   speed_z
        bpl.s   .head
        moveq   #0,d0                           ; on top of it
        move.w  B_Z1(a0),d0
        lsl.l   #8,d0
        move.l  d0,wick_z
        move.l  a0,on_box
        bsr     .land
        bra.s   .free
.head:  move.l  d7,wick_z                       ; his head against it
        clr.l   speed_z
.free:  tst.w   on_ground                       ; his steps are heard
        beq.s   .done
        move.w  steps,d0
        beq.s   .done
        divu.w  #14,d0
        swap    d0
        cmp.w   #3,d0
        bne.s   .done
        moveq   #SFX_STEP,d0
        bsr     sfx
.done:  rts
.land:  tst.w   was_ground
        bne.s   .soft
        cmp.l   #-700,speed_z
        bgt.s   .soft
        move.l  d0,-(sp)
        moveq   #SFX_LAND,d0
        bsr     sfx
        move.l  (sp)+,d0
.soft:  clr.l   speed_z
        move.w  #1,on_ground
        rts

; D0 = the speed he would go, A0 = the speed he has (vel_x, vel_y): on ice it comes and goes slowly → D0
slide:  movem.l d2-d3,-(sp)
        move.l  d0,d2
        sub.l   (a0),d2
        move.l  d2,d3
        bpl.s   .near
        neg.l   d3
.near:  cmp.l   #ICE_SNAP,d3
        blo.s   .there
        asr.l   #ICE_GRIP,d2
        add.l   (a0),d2
        move.l  d2,d0
.there: movem.l (sp)+,d2-d3
        rts

; Wick goes move_x, move_y (one of them 0) if nothing is in the way; a crate is pushed; the walls, and the ways out
go:     move.l  wick_x,d5
        move.l  wick_y,d6
        move.l  d5,d0
        add.l   move_x,d0
        move.l  d0,wick_x
        move.l  d6,d0
        add.l   move_y,d0
        move.l  d0,wick_y
        bsr     walls                           ; (Z clear: a wall)
        bne     .back
        bsr     hit_box
        beq     .done
        tst.w   on_ground                       ; a low edge: he steps up
        beq.s   .tall
        move.w  B_Z1(a0),d0
        sub.w   wick_z+1,d0
        cmp.w   #9,d0
        bgt.s   .tall
        move.l  wick_z,d3
        moveq   #0,d0
        move.w  B_Z1(a0),d0
        lsl.l   #8,d0
        move.l  d0,wick_z
        bsr     hit_box
        beq     .done
        move.l  d3,wick_z
        bsr     hit_box
.tall:
        btst    #0,B_FLAGS+1(a0)                ; a crate: pushed, half as fast
        beq.s   .back
        tst.w   on_ground
        beq.s   .back
        move.l  move_x,d0
        asr.l   #1,d0
        move.l  move_y,d1
        asr.l   #1,d1
        move.l  a0,a2
        move.l  B_OBJ(a0),a1
        bsr     push
        bne.s   .back
        tst.w   ice_on                          ; on the ice it goes on by itself
        beq.s   .held
        tst.w   B_Z0(a2)
        bne.s   .held
        bsr     set_slide
.held:
        move.l  d5,d0
        move.l  move_x,d1
        asr.l   #1,d1
        add.l   d1,d0
        move.l  d0,wick_x
        move.l  d6,d0
        move.l  move_y,d1
        asr.l   #1,d1
        add.l   d1,d0
        move.l  d0,wick_y
        bsr     hit_box
        beq.s   .done
.back:  tst.l   move_x                          ; (only the way he went: a doorway may draw him the other)
        beq.s   .backy
        move.l  d5,wick_x
        rts
.backy: move.l  d6,wick_y
.done:  rts

; Crate box A2 pushed on the ice by move_x, move_y: it slides on that way, as fast as he went
set_slide:
        movem.l d0/a3,-(sp)
        lea     sliding,a3
        moveq   #SLIDES-1,d0
.find:  cmp.l   SL_BOX(a3),a2                   ; (one already sliding)
        beq.s   .got
        lea     SL_SIZE(a3),a3
        dbf     d0,.find
        lea     sliding,a3
        moveq   #SLIDES-1,d0
.free:  tst.l   SL_BOX(a3)
        beq.s   .new
        lea     SL_SIZE(a3),a3
        dbf     d0,.free
        bra.s   .done
.new:   move.l  a2,SL_BOX(a3)
        clr.l   SL_X(a3)
        clr.l   SL_Y(a3)
.got:   move.l  move_x,d0
        beq.s   .y
        move.l  d0,SL_X(a3)
.y:     move.l  move_y,d0
        beq.s   .done
        move.l  d0,SL_Y(a3)
.done:  movem.l (sp)+,d0/a3
        rts

; The crates that slide on the ice, each frame: on till something stops them, a wall, a box or Wick
slides: tst.w   ice_on
        beq     .done
        movem.l d0-d7/a0-a4,-(sp)
        lea     sliding,a4
        moveq   #SLIDES-1,d6
.one:   move.l  SL_BOX(a4),d0
        beq.s   .next
        move.l  d0,a2
        move.l  B_OBJ(a2),a1
        move.l  SL_X(a4),d0
        beq.s   .y
        moveq   #0,d1
        bsr     .move
        beq.s   .y
        clr.l   SL_X(a4)
.y:     move.l  SL_Y(a4),d1
        beq.s   .stops
        moveq   #0,d0
        bsr     .move
        beq.s   .stops
        clr.l   SL_Y(a4)
.stops: move.l  SL_X(a4),d0
        or.l    SL_Y(a4),d0
        bne.s   .next
        clr.l   SL_BOX(a4)                      ; (it stands)
        moveq   #SFX_LAND,d0
        bsr     sfx
.next:  lea     SL_SIZE(a4),a4
        dbf     d6,.one
        movem.l (sp)+,d0-d7/a0-a4
.done:  rts
.move:  movem.l d0-d1,-(sp)                     ; D0, D1 → Z clear if it is stopped
        bsr     push
        bne.s   .stopped
        bsr     .wick
        beq.s   .moved
        movem.l (sp),d0-d1                      ; (not through him: back)
        neg.l   d0
        neg.l   d1
        bsr     push
.stopped:
        movem.l (sp)+,d0-d1
        moveq   #1,d7
        rts
.moved: movem.l (sp)+,d0-d1
        moveq   #0,d7
        rts
.wick:  move.w  wick_x+1,d0                     ; does box A2 meet Wick? → Z clear if so
        move.w  d0,d1
        sub.w   #HALF_W,d0
        add.w   #HALF_W,d1
        cmp.w   B_X1(a2),d0
        bge.s   .apart
        cmp.w   B_X0(a2),d1
        ble.s   .apart
        move.w  wick_y+1,d0
        move.w  d0,d1
        sub.w   #HALF_W,d0
        add.w   #HALF_W,d1
        cmp.w   B_Y1(a2),d0
        bge.s   .apart
        cmp.w   B_Y0(a2),d1
        ble.s   .apart
        move.w  wick_z+1,d0
        move.w  d0,d1
        add.w   #TALL,d1
        cmp.w   B_Z1(a2),d0
        bge.s   .apart
        cmp.w   B_Z0(a2),d1
        ble.s   .apart
        moveq   #1,d0
        rts
.apart: moveq   #0,d0
        rts

; Crate A1, its box A2, moved D0, D1 → Z set if it was
push:   move.l  O_X(a1),d2
        move.l  O_Y(a1),d3
        add.l   d2,d0
        add.l   d3,d1
        move.l  d0,d4
        asr.l   #8,d4
        cmp.l   #4,d4                           ; the walls
        blt     .no
        cmp.l   #ROOM-60,d4
        bgt     .no
        move.w  d4,d7
        move.l  d1,d4
        asr.l   #8,d4
        cmp.l   #4,d4
        blt     .no
        cmp.l   #ROOM-60,d4
        bgt     .no
        movem.l d0-d1,-(sp)
        movem.w B_X0(a2),d0-d1                  ; its box there, and the others
        move.w  d7,B_X0(a2)
        move.w  d4,B_Y0(a2)
        add.w   #56,d7
        add.w   #56,d4
        move.w  d7,B_X1(a2)
        move.w  d4,B_Y1(a2)
        lea     boxes,a3
        move.w  boxes_n,d7
        bra.s   .next
.box:   cmp.l   a2,a3
        beq.s   .skip
        bsr     meet
        bne.s   .blocked
.skip:  lea     B_SIZE(a3),a3
.next:  dbf     d7,.box
        movem.l (sp)+,d0-d1
        move.l  d0,O_X(a1)
        move.l  d1,O_Y(a1)
        move.w  #1,O_MOVED(a1)
        move.w  clock,d0
        and.w   #7,d0
        bne.s   .quiet
        moveq   #SFX_PUSH,d0
        bsr     sfx
.quiet: moveq   #0,d0
        rts
.blocked:
        move.w  d0,B_X0(a2)
        move.w  d1,B_Y0(a2)
        add.w   #56,d0
        add.w   #56,d1
        move.w  d0,B_X1(a2)
        move.w  d1,B_Y1(a2)
        addq.l  #8,sp
.no:    moveq   #1,d0
        rts

; Do boxes A2 and A3 meet? → Z clear if they do. Changes D4, D3
meet:   move.w  B_X0(a2),d4
        cmp.w   B_X1(a3),d4
        bge.s   .no
        move.w  B_X1(a2),d4
        cmp.w   B_X0(a3),d4
        ble.s   .no
        move.w  B_Y0(a2),d4
        cmp.w   B_Y1(a3),d4
        bge.s   .no
        move.w  B_Y1(a2),d4
        cmp.w   B_Y0(a3),d4
        ble.s   .no
        move.w  B_Z0(a2),d4
        cmp.w   B_Z1(a3),d4
        bge.s   .no
        move.w  B_Z1(a2),d4
        cmp.w   B_Z0(a3),d4
        ble.s   .no
        moveq   #1,d4
        rts
.no:    moveq   #0,d4
        rts

; What Wick stands in → A0 = the box (Z clear), or Z set
hit_box:
        movem.l d0-d7,-(sp)
        move.w  wick_x+1,d0                     ; (24.8: the units are the word a byte in)
        move.w  wick_y+1,d1
        move.w  wick_z+1,d2
        move.w  d0,d3
        move.w  d1,d4
        sub.w   #HALF_W,d0
        sub.w   #HALF_W,d1
        add.w   #HALF_W,d3
        add.w   #HALF_W,d4
        move.w  d2,d5
        add.w   #TALL,d5
        lea     boxes,a0
        move.w  boxes_n,d7
        bra.s   .next
.box:   cmp.w   B_X1(a0),d0
        bge.s   .miss
        cmp.w   B_X0(a0),d3
        ble.s   .miss
        cmp.w   B_Y1(a0),d1
        bge.s   .miss
        cmp.w   B_Y0(a0),d4
        ble.s   .miss
        cmp.w   B_Z1(a0),d2
        bge.s   .miss
        cmp.w   B_Z0(a0),d5
        ble.s   .miss
        movem.l (sp)+,d0-d7
        andi.b  #$FB,ccr
        rts
.miss:  lea     B_SIZE(a0),a0
.next:  dbf     d7,.box
        movem.l (sp)+,d0-d7
        ori.b   #4,ccr
        rts

; The walls, and the ways out: Z clear if one stops him. A doorway draws him to its middle, and through
walls:  move.w  wick_x+1,d0
        move.w  wick_y+1,d1
        move.b  ways,d2
        cmp.w   edge_low,d0
        blt.s   .west
        cmp.w   edge_high,d0
        bgt.s   .east
        cmp.w   edge_low,d1
        blt     .north
        cmp.w   edge_high,d1
        bgt     .south
.free:  moveq   #0,d0
        rts
.west:  btst    #0,d2
        beq     .stop
        lea     wick_y,a0
        bsr     .doorway
        bne     .stop
        cmp.w   #-6,d0
        bgt.s   .free
        move.b  door_to,d0
        move.l  #((ROOM-14)<<8),wick_x
        bra     .out
.east:  btst    #1,d2
        beq     .stop
        lea     wick_y,a0
        bsr     .doorway
        bne.s   .stop
        cmp.w   #ROOM+6,d0
        blt.s   .free
        move.b  door_to+1,d0
        move.l  #(14<<8),wick_x
        bra.s   .out
.north: btst    #2,d2
        beq.s   .stop
        lea     wick_x,a0
        bsr     .doorway
        bne.s   .stop
        cmp.w   #-6,d1
        bgt.s   .free
        move.b  door_to+2,d0
        move.l  #((ROOM-14)<<8),wick_y
        bra.s   .out
.south: btst    #3,d2
        beq.s   .stop
        lea     wick_x,a0
        bsr     .doorway
        bne.s   .stop
        cmp.w   #ROOM+6,d1
        blt     .free
        move.b  door_to+3,d0
        move.l  #(14<<8),wick_y
.out:   ext.w   d0
        move.w  d0,go_to
        moveq   #0,d0
        rts
.stop:  moveq   #1,d0
        rts
; (A0 the other way's place: in the doorway → Z set; beside it, drawn to it)
.doorway:
        move.w  1(a0),d3
        sub.w   #DOOR_AT,d3
        move.w  d3,d4
        bpl.s   .side
        neg.w   d4
.side:  cmp.w   #DOOR_ROOM,d4
        ble.s   .in
        cmp.w   #40,d4
        bgt.s   .wall
        move.l  #-420,d4
        tst.w   d3
        bpl.s   .draw
        neg.l   d4
.draw:  add.l   d4,(a0)
.wall:  moveq   #1,d3
        rts
.in:    moveq   #0,d3
        rts

; D0, D1 = a way along x and y → D0 = which eighth, 0 along x, 2 along y
eighth: movem.l d2-d3,-(sp)
        moveq   #0,d2
        tst.w   d0
        beq.s   .nox
        bmi.s   .left
        tst.w   d1
        beq.s   .set                            ; 0
        moveq   #1,d2
        tst.w   d1
        bpl.s   .set
        moveq   #7,d2
        bra.s   .set
.left:  moveq   #4,d2
        tst.w   d1
        beq.s   .set
        moveq   #3,d2
        tst.w   d1
        bpl.s   .set
        moveq   #5,d2
        bra.s   .set
.nox:   moveq   #2,d2
        tst.w   d1
        bpl.s   .set
        moveq   #6,d2
.set:   move.w  d2,d0
        movem.l (sp)+,d2-d3
        rts

; The title: he goes round and round, and jumps now and then
title_walk:
        move.w  title_at,d0
        addq.w  #1,d0
        move.w  d0,title_at
        lea     title_way,a0
.leg:   move.w  (a0)+,d1                        ; frames, along x, along y (24.8 a frame), which way
        beq.s   .again
        cmp.w   d1,d0
        blo.s   .on
        sub.w   d1,d0
        addq.l  #6,a0
        bra.s   .leg
.again: clr.w   title_at
        rts
.on:    movem.w (a0),d1-d3
        ext.l   d1
        ext.l   d2
        add.l   d1,wick_x
        add.l   d2,wick_y
        move.w  d3,facing
        addq.w  #1,steps
        move.w  #1,on_ground
        rts

; His object, his flame's, his shadow's: where they are now
place_wick:
        lea     objects+(OBJ_WICK*O_SIZE),a0
        move.l  wick_x,O_X(a0)
        move.l  wick_y,O_Y(a0)
        move.l  wick_z,O_Z(a0)
        moveq   #0,d0                           ; his pose
        tst.w   on_ground
        bne.s   .ground
        moveq   #9,d0
        tst.l   speed_z
        bpl.s   .posed
        moveq   #10,d0
        bra.s   .posed
.ground: move.w steps,d1
        beq.s   .posed
        ext.l   d1
        divu.w  #28,d1
        clr.w   d1
        swap    d1
        lsl.w   #1,d1
        divu.w  #7,d1
        moveq   #1,d0
        add.w   d1,d0
.posed: move.w  facing,d1
        mulu.w  #WICK_POSES,d1
        add.w   d1,d0
        lea     wick_poses,a1
        move.l  (a1,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a0)
        move.w  #1,O_MOVED(a0)
        lea     objects+(OBJ_FLAME*O_SIZE),a1
        move.l  wick_x,O_X(a1)
        move.l  wick_y,O_Y(a1)
        move.l  wick_z,d0
        move.w  steps,d1                        ; (it goes up and down with him)
        beq.s   .flat
        and.w   #7,d1
        cmp.w   #4,d1
        blo.s   .flat
        add.l   #256,d0
.flat:  move.l  d0,O_Z(a1)
        move.w  clock,d0
        lsr.w   #2,d0
        and.w   #7,d0
        move.w  blown,d1                        ; blown to a side?
        beq.s   .upright
        move.w  clock,d0
        lsr.w   #1,d0
        and.w   #7,d0
.upright: addq.w #1,d1
        lsl.w   #3,d1
        add.w   d1,d0
        cmp.w   #160,flame_shown                ; its size
        bge.s   .big
        add.w   #24,d0
        cmp.w   #72,flame_shown
        bge.s   .big
        add.w   #24,d0
.big:   lea     flames,a2
        move.l  (a2,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        move.w  #1,O_MOVED(a1)
        ; his shadow lies on what is below him
        move.w  wick_x+1,d0
        move.w  wick_y+1,d1
        move.w  wick_z+1,d2
        addq.w  #2,d2
        moveq   #0,d3
        lea     boxes,a2
        move.w  boxes_n,d7
        bra.s   .next
.box:   cmp.w   B_X0(a2),d0
        blt.s   .not
        cmp.w   B_X1(a2),d0
        bgt.s   .not
        cmp.w   B_Y0(a2),d1
        blt.s   .not
        cmp.w   B_Y1(a2),d1
        bgt.s   .not
        move.w  B_Z1(a2),d4
        cmp.w   d2,d4
        bgt.s   .not
        cmp.w   d3,d4
        ble.s   .not
        move.w  d4,d3
.not:   lea     B_SIZE(a2),a2
.next:  dbf     d7,.box
        lea     objects+(OBJ_SHADOW*O_SIZE),a1
        move.l  wick_x,O_X(a1)
        move.l  wick_y,O_Y(a1)
        ext.l   d3
        lsl.l   #8,d3
        move.l  d3,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        ; where the light is: on the screen in fours, its depth in eights, its cube
        move.w  wick_z+1,d2
        add.w   #FLAME_Z,d2
        move.w  d0,d3
        sub.w   d1,d3
        asr.w   #1,d3
        add.w   #OX+2,d3
        and.w   #$FFFC,d3
        move.w  d3,light_x
        move.w  d0,d3
        add.w   d1,d3
        move.w  d3,d4
        asr.w   #2,d3
        move.w  d2,d5
        muls.w  #5,d5
        asr.l   #3,d5
        sub.w   d5,d3
        add.w   #OY+2,d3
        and.w   #$FFFC,d3
        move.w  d3,light_y
        muls.w  #7094,d4                        ; (x + y) x 0.433 x 4 …
        muls.w  #5793,d2                        ; … + z x 0.3536 x 4, in quarters of a pixel
        add.l   d2,d4
        moveq   #12,d2
        asr.l   d2,d4
        asr.l   #5,d4
        move.w  d4,light_d
        move.w  wick_z+1,d2
        add.w   #FLAME_Z,d2
        bsr     cube_of
        move.w  d3,light_cube
        asr.w   #4,d0
        addq.w  #4,d0
        move.w  d0,light_cx
        asr.w   #4,d1
        addq.w  #4,d1
        move.w  d1,light_cy
        lsr.w   #4,d2
        cmp.w   #15,d2
        bls.s   .low
        moveq   #15,d2
.low:   move.w  d2,light_cz
        rts

; D0, D1, D2 = a place, units → D3 = its cube
cube_of:
        movem.l d0-d2,-(sp)
        asr.w   #4,d0
        asr.w   #4,d1
        asr.w   #4,d2
        cmp.w   #15,d2
        ble.s   .z
        moveq   #15,d2
.z:     addq.w  #4,d0
        addq.w  #4,d1
        mulu.w  #CUBES_X,d1
        mulu.w  #CUBES_L,d2
        add.w   d1,d0
        add.w   d2,d0
        move.w  d0,d3
        movem.l (sp)+,d0-d2
        rts

; --- Lifts and fires ----------------------------------------------------------------

; A lift goes up and down by the clock, with a rest at each end; if a crate, or Wick, is under it, it waits there
lifts:  tst.l   lift_box
        beq     .done
        move.l  lift_box,a2
        move.l  B_OBJ(a2),a1
        move.w  clock,d0
        and.w   #511,d0
        cmp.w   #256,d0
        blo.s   .half
        eor.w   #511,d0
.half:  sub.w   #40,d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.w   #176,d0
        bls.s   .high
        move.w  #176,d0
.high:  mulu.w  #186,d0                         ; 0 – 128 units: where it should be
        lsr.l   #8,d0
        move.w  B_Z0(a2),d5                     ; … and is: one unit towards it
        move.w  d5,d6
        cmp.w   d5,d0
        beq     .done
        bgt.s   .rises
        subq.w  #1,d6
        bra.s   .go
.rises: addq.w  #1,d6
.go:    move.w  d6,B_Z0(a2)
        add.w   #32,d6
        move.w  d6,B_Z1(a2)
        lea     boxes,a3                        ; does it meet another?
        move.w  boxes_n,d7
        bra.s   .next
.box:   cmp.l   a2,a3
        beq.s   .itself
        bsr     meet
        bne.s   .waits
.itself: lea    B_SIZE(a3),a3
.next:  dbf     d7,.box
        bsr     hit_box                         ; or Wick?
        beq.s   .moved
        cmp.l   a0,a2
        bne.s   .moved
        cmp.w   B_Z0(a2),d5
        bgt.s   .waits                          ; (on its way down: he is under it)
        bsr.s   .carry
.moved: moveq   #0,d0
        move.w  B_Z0(a2),d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        tst.w   on_ground                       ; he who stands on it goes down with it
        beq.s   .done
        add.w   #32,d5
        cmp.w   wick_z+1,d5
        bne.s   .done
        cmp.w   d5,d6
        bge.s   .done
        subq.l  #1,wick_z
        bsr     hit_box
        bne.s   .held                           ; (something else holds him)
        bra.s   .carry
.held:  addq.l  #1,wick_z
.done:  rts
.waits: move.w  d5,B_Z0(a2)
        add.w   #32,d5
        move.w  d5,B_Z1(a2)
        rts
.carry: moveq   #0,d0
        move.w  d6,d0
        lsl.l   #8,d0
        move.l  d0,wick_z
        clr.l   speed_z
        move.w  #1,on_ground
        rts

; The fires of the braziers that burn
fires:  lea     braziers,a2
        moveq   #BRAZIERS-1,d7
.one:   tst.w   Z_LIT(a2)
        beq.s   .next
        move.l  Z_OBJ(a2),a1
        move.w  #1,O_ON(a1)
        move.w  clock,d0
        move.w  d7,d1
        mulu.w  #11,d1
        add.w   d1,d0
        move.w  d0,d1
        and.w   #3,d1
        bne.s   .next                           ; (a new picture every fourth frame, not all at once)
        lsr.w   #2,d0
        and.w   #7,d0
        lea     fires_pieces,a0
        tst.w   outdoors
        beq.s   .small
        lea     blazes,a0
        move.w  clock,d0
        lsr.w   #2,d0
        and.l   #$3FFF,d0
        divu.w  #6,d0
        swap    d0
.small: move.l  (a0,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        move.w  #1,O_MOVED(a1)
.next:  lea     Z_SIZE(a2),a2
        dbf     d7,.one
        rts

; --- What threatens the flame ---------------------------------------------------------------------

; His flame is his life: its strength (0 – 256) is how far his light reaches. Water that drips takes some of it, so
; does a draught, and the shades that creep up behind him blow at it. In peace it grows again, though not to its full:
; that takes a brazier that burns. When it goes out he wakes at the last one he stood by.
FLAME           equ     256
FLAME_ALONE     equ     200                     ; what it grows to by itself
OUT_TIME        equ     100                     ; frames in the dark

; A drip
D_X             equ     0                       ; W  units
D_Y             equ     2
D_T             equ     4                       ; W  frames since the last drop
D_RT            equ     6                       ; W  … since it made its rings, or 0
D_Z             equ     8                       ; L  the drop, 24.8 …
D_V             equ     12                      ; L  … and its speed
D_DROP          equ     16                      ; L  their objects
D_RING          equ     20
D_SIZE          equ     24
DRIPS           equ     4
DRIP_FROM       equ     224
; A shade
S_X             equ     0                       ; L  units, 24.8
S_Y             equ     4
S_HOME_X        equ     8                       ; W  the corner it lurks in
S_HOME_Y        equ     10
S_STATE         equ     12                      ; W  0 lurks and creeps, 1 flees, 2 is gone
S_T             equ     14                      ; W
S_LIT           equ     16                      ; W  for how long a brazier has shone on it
S_NEW           equ     18                      ; W  the room has just been entered
S_OBJ           equ     20                      ; L
S_SIZE          equ     24
SHADES          equ     3
full_flame:
        move.w  #FLAME,flame
        move.w  #FLAME,flame_shown
        clr.w   hurt_time
        clr.w   out
        clr.w   blown
        rts

dangers:
        bsr     tend_flame
        bsr     drips
        bsr     draught
        bsr     bats_fly
        bra     creep

tend_flame:
        move.w  out,d0
        beq.s   .burns
        addq.w  #1,out                          ; it is out: dark, and then he wakes
        cmp.w   #OUT_TIME,d0
        bne     .shown
        move.w  #1,go_to
        bra     .shown
.burns: lea     braziers,a1
        moveq   #BRAZIERS-1,d7
.one:   tst.w   Z_LIT(a1)
        beq.s   .not
        move.w  wick_x+1,d0
        sub.w   Z_X(a1),d0
        bpl.s   .acr
        neg.w   d0
.acr:   cmp.w   #72,d0
        bgt.s   .not
        move.w  wick_y+1,d0
        sub.w   Z_Y(a1),d0
        bpl.s   .dwn
        neg.w   d0
.dwn:   cmp.w   #72,d0
        bgt.s   .not
        move.w  wick_z+1,d0
        add.w   #FLAME_Z,d0
        sub.w   Z_Z(a1),d0
        bpl.s   .hgt
        neg.w   d0
.hgt:   cmp.w   #72,d0
        ble.s   .warm
.not:   lea     Z_SIZE(a1),a1
        dbf     d7,.one
        tst.w   hurt_time                       ; by itself
        beq.s   .peace
        subq.w  #1,hurt_time
        bra     .shown
.peace: moveq   #0,d1                           ; every fourth frame, second, or all
        move.b  opts+OPT_GROW,d1
        beq     .shown
        lea     grow_masks-1,a0
        move.b  (a0,d1.w),d1
        and.w   clock,d1
        bne.s   .shown
        cmp.w   #FLAME_ALONE,flame
        bge.s   .shown
        addq.w  #1,flame
        bra.s   .shown
.warm:  move.w  flame,d0                        ; by a fire
        addq.w  #4,d0
        cmp.w   #FLAME,d0
        ble.s   .most
        move.w  #FLAME,d0
.most:  move.w  d0,flame
        tst.w   on_ground
        beq.s   .shown
        tst.l   on_box                          ; (here he wakes; but not on what will not be there)
        beq.s   .firm
        move.l  on_box,a0
        tst.w   B_FLAGS(a0)
        bne.s   .shown
.firm:  move.l  wick_x,safe_x
        move.l  wick_y,safe_y
        move.l  wick_z,safe_z
        move.w  room,safe_room
.shown: move.w  flame,d0                        ; what is seen of it follows
        sub.w   flame_shown,d0
        cmp.w   #5,d0
        ble.s   .up
        moveq   #5,d0
.up:    cmp.w   #-5,d0
        bge.s   .less
        moveq   #-5,d0
.less:  add.w   d0,flame_shown
        rts

; D0 less of it
hurt:   movem.l d0-d3/a0,-(sp)
        move.w  out,d1
        or.w    awake,d1                        ; (in a keep that is awake nothing harms him)
        bne.s   .done
        tst.b   opts+OPT_GOD
        bne.s   .done
        moveq   #0,d1                           ; 50 – 200 % of it
        move.b  opts+OPT_LOSS,d1
        addq.w  #1,d1
        mulu.w  d1,d0
        lsr.w   #1,d0
        move.w  #90,hurt_time
        sub.w   d0,flame
        bgt.s   .done
        clr.w   flame
        move.w  #1,out
        addq.w  #1,outs
        lea     objects+(OBJ_FLAME*O_SIZE),a0
        move.w  #-1,O_ON(a0)
        moveq   #SFX_OUT,d0
        bsr     sfx
        moveq   #BURST_SMOKE,d0
        move.w  light_x,d1
        move.w  light_y,d2
        moveq   #9,d3
        bsr     burst
.done:  movem.l (sp)+,d0-d3/a0
        rts

; A blow at once: D0 less of it, and it flutters
blow:   bsr     hurt
        tst.w   awake
        bne.s   .done
        tst.b   opts+OPT_GOD
        bne.s   .done
        sub.w   #70,flame_shown
        bpl.s   .done
        clr.w   flame_shown
.done:  rts

; The drops: they fall, and stop at him, at what stands there, or in the pool
drips:  lea     dripping,a2
        move.w  drips_n,d7
        bra     .next
.one:   move.l  D_DROP(a2),a1
        moveq   #0,d0
        move.b  opts+OPT_DRIPS,d0
        beq.s   .falls
        lea     drip_times,a0
        move.w  (a0,d0.w*2),d0
        addq.w  #1,D_T(a2)
        cmp.w   D_T(a2),d0
        bhi.s   .falls
        clr.w   D_T(a2)
        move.l  #(DRIP_FROM<<8),D_Z(a2)
        clr.l   D_V(a2)
        move.w  #1,O_ON(a1)
.falls: tst.w   O_ON(a1)
        ble     .rings
        move.l  D_V(a2),d0
        add.l   #56,d0
        move.l  d0,D_V(a2)
        move.l  D_Z(a2),d2
        sub.l   d0,d2
        moveq   #0,d1                           ; the floor, or the water
        tst.w   water_on
        beq.s   .dry
        move.l  water,d1
        bpl.s   .dry
        moveq   #0,d1
.dry:   cmp.l   d1,d2
        blt     .floor
        move.l  d2,D_Z(a2)
        move.l  d2,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        asr.l   #8,d2
        tst.w   out
        bne.s   .past
        move.w  wick_x+1,d0
        sub.w   D_X(a2),d0
        bpl.s   .acr
        neg.w   d0
.acr:   cmp.w   #17,d0
        bgt.s   .past
        move.w  wick_y+1,d0
        sub.w   D_Y(a2),d0
        bpl.s   .dwn
        neg.w   d0
.dwn:   cmp.w   #17,d0
        bgt.s   .past
        move.w  d2,d0
        sub.w   wick_z+1,d0
        bmi.s   .past
        cmp.w   #66,d0
        bgt.s   .past
        moveq   #100,d0                         ; on his flame
        bsr     blow
        moveq   #SFX_HISS,d0
        bsr     sfx
        moveq   #BURST_SMOKE,d0
        move.w  light_x,d1
        move.w  light_y,d2
        moveq   #4,d3
        bsr     burst
        bra.s   .splash
.past:  move.w  D_X(a2),d0
        move.w  D_Y(a2),d1
        bsr     cube_of
        lea     solid,a0
        tst.b   (a0,d3.w)
        beq.s   .rings
        bra.s   .splash
.floor: move.l  d1,D_Z(a2)
        move.w  #1,D_RT(a2)
        move.l  D_RING(a2),a0
        move.l  d1,O_Z(a0)
        move.w  #1,O_ON(a0)
.splash: move.w #-1,O_ON(a1)
        move.w  D_X(a2),d0
        move.w  D_Y(a2),d1
        move.l  D_Z(a2),d2
        asr.l   #8,d2
        bsr     where
        move.w  d3,d1
        move.w  d4,d2
        moveq   #SFX_DRIP,d0
        bsr     sfx_at
        moveq   #BURST_WATER,d0
        moveq   #6,d3
        bsr     burst
.rings: move.w  D_RT(a2),d0
        beq.s   .still
        move.l  D_RING(a2),a1
        addq.w  #1,D_RT(a2)
        subq.w  #1,d0
        ext.l   d0
        divu.w  #5,d0
        cmp.w   #6,d0
        bhs.s   .over
        move.l  d0,d1
        swap    d1
        tst.w   d1
        bne.s   .still
        lea     rings,a0
        move.l  (a0,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        move.w  #1,O_MOVED(a1)
        bra.s   .still
.over:  clr.w   D_RT(a2)
        move.w  #-1,O_ON(a1)
.still: lea     D_SIZE(a2),a2
.next:  dbf     d7,.one
        rts

; The draught: a breath first, then the gust. Where he is in it, and nothing is between him and the window, it tears
; at his flame
draught:
        clr.w   blown
        tst.w   wind_kind
        beq     .done
        moveq   #0,d2
        move.b  opts+OPT_WIND,d2
        beq     .done
        lea     gusts,a0
        move.l  (a0,d2.w*4),d2                  ; when a gust is over, and when all begins again
        move.w  wind_time,d0
        addq.w  #1,d0
        cmp.w   d2,d0
        blo.s   .on
        moveq   #0,d0
.on:    move.w  d0,wind_time
        moveq   #0,d1                           ; how strong it is on its way to be
        tst.w   awake
        bne.s   .calm
        cmp.w   #150,d0
        blo.s   .calm
        bne.s   .sounds
        movem.l d0-d2,-(sp)
        moveq   #SFX_WIND,d0
        move.w  #180,d1                         ; (from the left wall, or the right)
        cmp.w   #1,wind_kind
        beq.s   .side
        move.w  #460,d1
.side:  bsr     sfx_at
        movem.l (sp)+,d0-d2
.sounds: moveq  #70,d1
        cmp.w   #205,d0
        blo.s   .calm
        move.w  #256,d1
        swap    d2
        cmp.w   d2,d0
        blo.s   .calm
        moveq   #0,d1
.calm:  move.w  wind,d0
        sub.w   d0,d1
        cmp.w   #5,d1
        ble.s   .rises
        moveq   #5,d1
.rises: cmp.w   #-5,d1
        bge.s   .falls
        moveq   #-5,d1
.falls: add.w   d1,d0
        move.w  d0,wind
        cmp.w   #110,d0
        blo     .done
        tst.w   out
        bne     .done
        move.w  wick_x+1,d0
        move.w  wick_y+1,d1
        move.w  d1,d4                           ; how far beside it he is; how far from the window
        move.w  d0,d5
        moveq   #1,d6                           ; (from cube to cube)
        cmp.w   #1,wind_kind
        beq.s   .alongx
        move.w  d0,d4
        move.w  d1,d5
        moveq   #CUBES_X,d6
        moveq   #0,d1
        bra.s   .beside
.alongx: moveq  #0,d0
.beside: sub.w  wind_at,d4
        bpl.s   .dist
        neg.w   d4
.dist:  tst.w   storm                           ; (a storm is everywhere)
        bne.s   .all
        cmp.w   #28,d4
        bgt.s   .done
.all:
        move.w  wick_z+1,d2
        add.w   #40,d2
        cmp.w   #150,d2
        bgt.s   .done
        bsr     cube_of
        lea     solid,a0
        add.w   d3,a0
        sub.w   #HALF_W,d5
        asr.w   #4,d5
        bmi.s   .bare
.cube:  tst.b   (a0)
        bne.s   .done                           ; (in the lee of something)
        add.w   d6,a0
        dbf     d5,.cube
.bare:  move.w  #1,blown                        ; to the right on the screen …
        cmp.w   #1,d6
        beq.s   .tears
        move.w  #-1,blown                       ; … or the left
.tears: moveq   #2,d0
        bsr     hurt
.done:  rts

; The shades: they shun the braziers' light, creep up on him when he looks another way, and shrink from him when he turns
creep:  lea     shades_at,a2
        move.w  shades_n,d7
        bra     .next
.one:   move.w  d7,-(sp)
        cmp.w   #2,S_STATE(a2)
        beq     .gone
        move.l  S_OBJ(a2),a1
        tst.w   awake                           ; no place for them in a keep that is awake
        beq.s   .night
        tst.w   outdoors
        beq.s   .away
        moveq   #3,d5                           ; (but up here: it looks; and then it comes, and sits down beside him)
        cmp.w   #END_SHADE,waking
        blo     .show
        move.w  wick_x+1,d2
        add.w   #46,d2
        sub.w   S_X+1(a2),d2
        move.w  wick_y+1,d3
        addq.w  #8,d3
        sub.w   S_Y+1(a2),d3
        move.w  d2,d0
        muls.w  d0,d0
        move.w  d3,d1
        muls.w  d1,d1
        add.l   d1,d0
        moveq   #0,d5
        move.w  #210,d4
        cmp.l   #40,d0
        bhs.s   .comes
        moveq   #2,d5                           ; (its eyes shut, mostly)
        move.w  clock,d0
        and.w   #255,d0
        cmp.w   #60,d0
        bhs     .show
        moveq   #0,d5
        bra     .show
.comes: bsr     glide
        bra     .show
.away:
        tst.w   S_NEW(a2)
        bne     .never
        cmp.w   #12,dawn
        bge     .melts
.night:
        move.w  S_X+1(a2),d0
        move.w  S_Y+1(a2),d1
        moveq   #8,d2
        bsr     cube_of
        move.w  d3,d6                           ; (the floor's cube there: what light reaches is known of what is seen)
        ; does a brazier shine on it?
        lea     braziers,a0
        moveq   #BRAZIERS-1,d7
.fire:  cmp.w   #2,Z_LIT(a0)
        blt.s   .dark
        move.l  Z_SEEN(a0),a3
        tst.b   (a3,d6.w)
        beq.s   .dark
        move.w  d0,d2
        sub.w   Z_X(a0),d2
        move.w  d1,d3
        sub.w   Z_Y(a0),d3
        move.w  d2,d4
        muls.w  d4,d4
        move.w  d3,d5
        muls.w  d5,d5
        add.l   d5,d4
        cmp.l   #210*210,d4
        blt.s   .lit
.dark:  lea     Z_SIZE(a0),a0
        dbf     d7,.fire
        clr.w   S_NEW(a2)
        tst.w   S_LIT(a2)
        beq.s   .hunts
        subq.w  #1,S_LIT(a2)
        bra.s   .hunts
.lit:   tst.w   S_NEW(a2)                       ; (it was lit when he came in: it is not here)
        bne     .never
        addq.w  #1,S_LIT(a2)
        cmp.w   #70,S_LIT(a2)
        bhs     .melts
        move.w  #560,d4                         ; away from it
        bsr     glide
        moveq   #3,d5
        bra     .show
.hunts: move.w  wick_x+1,d2                     ; to him
        sub.w   d0,d2
        move.w  wick_y+1,d3
        sub.w   d1,d3
        moveq   #0,d5                           ; (it looks at him: left or right on the screen)
        cmp.w   d3,d2
        blt.s   .looks
        moveq   #1,d5
.looks: move.w  d2,d4
        muls.w  d4,d4
        move.w  d3,d7
        muls.w  d7,d7
        add.l   d7,d4                           ; how far, squared
        tst.w   S_STATE(a2)
        beq.s   .bold
        subq.w  #1,S_T(a2)
        bne.s   .home
        clr.w   S_STATE(a2)
.home:  move.w  #640,d4
        bra     .to_home
.bold:  tst.w   out
        bne     .slow_home
        cmp.l   #270*270,d4
        bhs.s   .slow_home
        cmp.l   #25*25,d4                       ; at him?
        bhs.s   .near
        cmp.w   #36,wick_z+1
        bge     .waits
        move.w  #120,d0
        bsr     blow
        moveq   #SFX_SHADE,d0
        bsr     sfx
        move.w  #1,S_STATE(a2)
        move.w  #200,S_T(a2)
        bra     .show
.near:  move.w  facing,d0                       ; does he look at it, and is it in his light?
        lea     looks_x,a0
        move.w  (a0,d0.w*4),d1
        move.w  2(a0,d0.w*4),d7
        muls.w  d2,d1
        muls.w  d3,d7
        add.l   d7,d1                           ; (towards it: less than 0)
        bpl.s   .creeps
        lea     cube_level,a0
        tst.b   (a0,d6.w)
        beq.s   .creeps
        cmp.l   #150*150,d4
        bhs.s   .creeps
        neg.w   d2
        neg.w   d3
        move.w  #260,d4
        bsr     glide
        moveq   #3,d5
        bra.s   .show
.creeps: move.w #330,d4
        bsr     glide
        bra.s   .show
.slow_home:
        move.w  #300,d4
.to_home: move.w S_HOME_X(a2),d2
        sub.w   d0,d2
        move.w  S_HOME_Y(a2),d3
        sub.w   d1,d3
        move.w  d2,d0
        or.w    d3,d0
        addq.w  #3,d0
        and.w   #$FFF8,d0
        beq.s   .waits
        bsr     glide
.waits: move.w  clock,d0                        ; it blinks now and then
        add.w   S_HOME_X(a2),d0
        and.w   #127,d0
        cmp.w   #7,d0
        bhs.s   .show
        moveq   #2,d5
.show:  move.w  clock,d0                        ; its picture: how its hem hangs, its eyes
        lsr.w   #3,d0
        and.w   #3,d0
        move.w  d0,d1
        lsl.w   #2,d0
        add.w   d5,d0
        lea     shades,a0
        move.l  (a0,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        move.l  S_X(a2),O_X(a1)
        move.l  S_Y(a2),O_Y(a1)
        cmp.w   #3,d1
        bne.s   .bob
        moveq   #1,d1
.bob:   ext.l   d1
        lsl.l   #8,d1
        move.l  d1,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        bra.s   .gone
.melts: move.w  O_SX(a1),d1                     ; it is no more
        move.w  O_SY(a1),d2
        sub.w   #18,d2
        moveq   #SFX_MELT,d0
        bsr     sfx_at
        moveq   #BURST_SMOKE,d0
        moveq   #12,d3
        bsr     burst
.never: move.w  #2,S_STATE(a2)
        move.w  #-1,O_ON(a1)
.gone:  lea     S_SIZE(a2),a2
        move.w  (sp)+,d7
.next:  dbf     d7,.one
        rts

; Shade A2 goes the way D2, D3 points, D4 a frame (units, 24.8), round what stands there
glide:  movem.l d0-d7/a0,-(sp)
        move.w  d2,d0
        or.w    d3,d0
        beq     .done
        fmove.w d2,fp0
        fmove.w d3,fp1
        fmove.x fp0,fp2
        fmul.x  fp0,fp2
        fmove.x fp1,fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        moveq   #0,d0
        move.b  opts+OPT_SHADES,d0
        lea     shade_speeds,a0
        mulu.w  (a0,d0.w*2),d4
        divu.w  #100,d4
        fmove.w d4,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fmul.x  fp3,fp1
        fmove.l fp0,d6
        fmove.l fp1,d7
        move.l  S_X(a2),d0
        add.l   d6,d0
        asr.l   #8,d0
        move.w  S_Y+1(a2),d1
        bsr.s   .free
        bne.s   .nox
        add.l   d6,S_X(a2)
.nox:   move.w  S_X+1(a2),d0
        move.l  S_Y(a2),d1
        add.l   d7,d1
        asr.l   #8,d1
        bsr.s   .free
        bne.s   .done
        add.l   d7,S_Y(a2)
.done:  movem.l (sp)+,d0-d7/a0
        rts
; (is there room for it at D0, D1? → Z set)
.free:  cmp.w   edge_low,d0
        blt.s   .no
        cmp.w   edge_high,d0
        bgt.s   .no
        cmp.w   edge_low,d1
        blt.s   .no
        cmp.w   edge_high,d1
        bgt.s   .no
        lea     solid,a0
        moveq   #20,d2
        sub.w   #12,d0
        sub.w   #12,d1
        bsr     cube_of
        tst.b   (a0,d3.w)
        bne.s   .no
        add.w   #24,d0
        bsr     cube_of
        tst.b   (a0,d3.w)
        bne.s   .no
        add.w   #24,d1
        bsr     cube_of
        tst.b   (a0,d3.w)
        bne.s   .no
        sub.w   #24,d0
        bsr     cube_of
        tst.b   (a0,d3.w)
        rts
.no:    moveq   #1,d3
        rts

; Danger D0 of a room at D4, D5 (units)
add_danger:
        cmp.w   #DRAUGHT_X,d0
        beq     .windx
        cmp.w   #DRAUGHT_Y,d0
        beq     .windy
        cmp.w   #SHADE,d0
        beq     .shade
        cmp.w   #RAFT_X,d0
        bhs     add_water
        cmp.w   #GATE_W,d0
        bhs     add_gate
        cmp.w   #RUG,d0
        bhs     add_attic
        lea     dripping,a2
        move.w  drips_n,d0
        move.w  d0,d1
        mulu.w  #D_SIZE,d0
        add.l   d0,a2
        addq.w  #1,drips_n
        move.w  d4,D_X(a2)
        move.w  d5,D_Y(a2)
        mulu.w  #61,d1                          ; (not all at once)
        add.w   #60,d1
        move.w  d1,D_T(a2)
        clr.w   D_RT(a2)
        bsr       new_small
        move.l  a1,D_RING(a2)
        move.w  #OK_WATER,O_KIND(a1)
        bsr       new_small
        move.l  a1,D_DROP(a2)
        move.w  #OK_WATER,O_KIND(a1)
        lea     drop,a0
        move.l  (a0),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        tst.w   water_on                        ; (in water no pool)
        bne     .noshade
        lea     pieces+P_POOL,a0
        move.w  d4,d0
        move.w  d5,d1
        moveq   #0,d2
        bra     put
.windx: move.w  #1,wind_kind
        moveq   #0,d4
        lea     panes+4,a0
        move.w  d5,d0
        bra.s   .pane
.windy: move.w  #2,wind_kind
        moveq   #0,d5
        lea     panes,a0
        move.w  d4,d0
.pane:  add.w   #32,d0
        move.w  d0,wind_at
        bsr       new_small
        move.w  #OK_NIGHT,O_KIND(a1)
        move.w  #1,O_ON(a1)
        move.w  #1,O_MOVED(a1)
        move.l  (a0),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        rts
.shade: tst.b   opts+OPT_SHADES                 ; (none, says the operator)
        beq.s   .noshade
        lea     shades_at,a2
        move.w  shades_n,d0
        mulu.w  #S_SIZE,d0
        add.l   d0,a2
        addq.w  #1,shades_n
        bsr     new_small
        move.l  a1,S_OBJ(a2)
        move.l  O_X(a1),S_X(a2)
        move.l  O_Y(a1),S_Y(a2)
        move.w  d4,S_HOME_X(a2)
        move.w  d5,S_HOME_Y(a2)
        clr.w   S_STATE(a2)
        clr.w   S_LIT(a2)
        move.w  #1,S_NEW(a2)
        move.w  #OK_NIGHT,O_KIND(a1)
        move.w  #1,O_ON(a1)
        move.w  #1,O_MOVED(a1)
        lea     shades,a0
        move.l  (a0),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        rts
.noshade: rts
; (→ A1 = an object for it, at its place)
new_small:
        lea     objects+(OBJ_SMALL*O_SIZE),a1
        move.w  small_n,d0
        mulu.w  #O_SIZE,d0
        add.l   d0,a1
        addq.w  #1,small_n
        moveq   #0,d0
        move.w  d4,d0
        lsl.l   #8,d0
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  d5,d0
        lsl.l   #8,d0
        move.l  d0,O_Y(a1)
        clr.l   O_Z(a1)
        rts

; --- The keep awake, and the way up ----------------------------------------------------------------

; When the last brazier of a floor burns: its warmth comes into all the rooms, the song goes on in major, the shades melt
; and the wind lies down. Then the gate is seen as it opens, wherever it is, and he may climb.
DAWN            equ     32                      ; the warmth, all of it
WAKE_SONG       equ     30                      ; frames after the last brazier: the song …
WAKE_LOOKS      equ     190                     ; … to the gate's room, …
WAKE_OPENS      equ     240                     ; … it opens …
WAKE_BACK       equ     420                     ; … and back to him
GATE_DOWN       equ     (92<<8)                 ; how far it sinks

wakes:  tst.w   outdoors
        bne     the_end
        clr.w   joy_x                           ; (he stands and looks)
        clr.w   joy_y
        clr.w   jump_new
        move.w  waking,d0
        addq.w  #1,waking
        cmp.w   #WAKE_SONG,d0
        bne.s   .sung
        lea     song_awake,a0
        bsr     play_song
        tst.l   gate_box                        ; (is the gate here? its sign shines)
        beq.s   .sung
        move.l  gate_sign,a0
        move.w  #1,O_ON(a0)
        move.w  #1,O_MOVED(a0)
.sung:  move.w  d0,d1
        and.w   #3,d1
        bne.s   .warm
        cmp.w   #DAWN,dawn
        bge.s   .warm
        addq.w  #1,dawn
.warm:  cmp.w   #WAKE_LOOKS,d0
        beq.s   .looks
        cmp.w   #WAKE_OPENS,d0
        beq.s   .opens
        cmp.w   #WAKE_BACK,d0
        beq.s   .back
.done:  rts
.looks: move.l  floor_at,a0
        move.w  FL_GATE(a0),d1
        cmp.w   room,d1
        beq.s   .done                           ; (he is there already)
        move.l  wick_x,was_x
        move.l  wick_y,was_y
        move.l  wick_z,was_z
        move.w  room,was_room
        bsr     keep_things
        move.w  #1,away
        move.w  d1,go_to
        rts
.opens: move.w  #1,gate_goes
        moveq   #SFX_GATE,d0
        bra     sfx
.back:  clr.w   waking
        tst.w   away
        beq.s   .done
        move.w  #2,away
        move.w  was_room,go_to
        rts

; The gate sinks into the floor, and dust comes of it
gates:  tst.w   gate_goes
        beq     .done
        tst.l   gate_box
        beq     .done
        add.l   #170,gate
        move.l  gate_box,a2
        move.l  B_OBJ(a2),a1
        move.l  gate_sign,a3
        move.l  gate,d0
        neg.l   d0
        move.l  d0,O_Z(a1)
        move.l  d0,O_Z(a3)
        move.w  #1,O_MOVED(a1)
        move.w  #1,O_MOVED(a3)
        asr.l   #8,d0
        move.w  d0,B_Z0(a2)
        add.w   #88,d0
        move.w  d0,B_Z1(a2)
        move.w  clock,d0
        and.w   #7,d0
        bne.s   .nodust
        bsr     random
        and.w   #31,d0
        sub.w   #16,d0
        move.w  O_SX(a1),d1
        move.w  O_SY(a1),d2
        move.l  gate,d3                         ; (at the floor, wherever the slab is)
        lsr.l   #8,d3
        mulu.w  #5,d3
        lsr.l   #3,d3
        sub.w   d3,d2
        cmp.w   #GATE_W,gate_kind
        beq.s   .west
        add.w   #16,d1
        add.w   d0,d1
        asr.w   #1,d0
        add.w   d0,d2
        bra.s   .dust
.west:  sub.w   #16,d1
        sub.w   d0,d1
        asr.w   #1,d0
        add.w   d0,d2
.dust:  addq.w  #8,d2
        moveq   #BURST_SMOKE,d0
        moveq   #2,d3
        bsr     burst
.nodust: cmp.l  #GATE_DOWN,gate
        blt.s   .done
        clr.w   gate_goes
        move.w  #1,gate_open
        move.w  #-1,O_ON(a1)
        move.w  #-1,O_ON(a3)
        clr.l   gate_box
        move.b  doors,ways
        moveq   #SFX_THUD,d0
        bsr     sfx
.done:  rts

; The gate of the room: D0 which wall it is in. The stairs behind it are always there; the slab till it has sunk
add_gate:
        move.w  d0,gate_kind
        lea     gate_pieces,a3
        cmp.w   #GATE_W,d0
        beq.s   .which
        lea     12(a3),a3
.which: move.w  d4,d0
        move.w  d5,d1
        moveq   #0,d2
        move.l  8(a3),a0                        ; the stairs
        bsr     put
        tst.w   gate_open
        bne     .done
        lea     objects,a1                      ; the slab: an object with a box, as a crate is
        move.w  things_n,d0
        mulu.w  #O_SIZE,d0
        add.l   d0,a1
        addq.w  #1,things_n
        lea     boxes,a2
        move.w  boxes_n,d0
        mulu.w  #B_SIZE,d0
        add.l   d0,a2
        addq.w  #1,boxes_n
        move.w  #1,O_ON(a1)
        clr.w   O_KIND(a1)
        move.w  #1,O_MOVED(a1)
        move.l  (a3),O_PIECE(a1)
        move.l  a2,O_BOX(a1)
        move.l  a1,B_OBJ(a2)
        clr.w   B_FLAGS(a2)
        clr.w   B_Z0(a2)
        move.w  #88,B_Z1(a2)
        cmp.w   #GATE_W,gate_kind
        bne.s   .north
        move.w  #-16,B_X0(a2)
        clr.w   B_X1(a2)
        move.w  #DOOR_AT-16,B_Y0(a2)
        move.w  #DOOR_AT+16,B_Y1(a2)
        bclr    #0,ways
        bra.s   .boxed
.north: move.w  #DOOR_AT-16,B_X0(a2)
        move.w  #DOOR_AT+16,B_X1(a2)
        move.w  #-16,B_Y0(a2)
        clr.w   B_Y1(a2)
        bclr    #2,ways
.boxed: move.l  a2,gate_box
        moveq   #0,d0
        move.w  d4,d0
        lsl.l   #8,d0
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  d5,d0
        lsl.l   #8,d0
        move.l  d0,O_Y(a1)
        clr.l   O_Z(a1)
        bsr     new_small                       ; its sign, that shines when all burns
        move.l  a1,gate_sign
        move.w  #OK_NIGHT,O_KIND(a1)
        move.l  4(a3),O_PIECE(a1)
        tst.w   awake
        beq.s   .done
        move.w  #1,O_ON(a1)
        move.w  #1,O_MOVED(a1)
.done:  rts

; Where the crates and the lift stand kept, and put back when the same room has been built again
keep_things:
        movem.l d0-d2/d7/a0-a2,-(sp)
        lea     objects,a0
        lea     kept,a1
        move.w  things_n,d7
        bra.s   .next
.one:   movem.l O_X(a0),d0-d2
        movem.l d0-d2,(a1)
        move.l  O_BOX(a0),a2
        movem.l (a2),d0-d2
        movem.l d0-d2,12(a1)
        lea     24(a1),a1
        lea     O_SIZE(a0),a0
.next:  dbf     d7,.one
        movem.l (sp)+,d0-d2/d7/a0-a2
        rts
put_things:
        movem.l d0-d2/d7/a0-a2,-(sp)
        lea     objects,a0
        lea     kept,a1
        move.w  things_n,d7
        bra.s   .next
.one:   cmp.w   #OK_NIGHT,O_KIND(a0)
        beq.s   .not
        move.l  O_BOX(a0),a2
        cmp.l   gate_box,a2
        beq.s   .not                            ; (a gate knows itself where it is)
        movem.l (a1),d0-d2
        movem.l d0-d2,O_X(a0)
        movem.l 12(a1),d0-d2
        movem.l d0-d2,(a2)
        move.w  #1,O_MOVED(a0)
.not:   lea     24(a1),a1
        lea     O_SIZE(a0),a0
.next:  dbf     d7,.one
        movem.l (sp)+,d0-d2/d7/a0-a2
        rts

; Song A0, from its start if it is not the one that plays
play_song:
        tst.b   opts+OPT_MUSIC
        beq.s   .plays
        cmp.l   song_now,a0
        beq.s   .plays
        movem.l d0-d2/a0-a1,-(sp)
        move.l  a0,song_now
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        movem.l (sp)+,d0-d2/a0-a1
.plays: rts

; → D1 = how many braziers of the floor burn
count_fires:
        movem.l d0/d7,-(sp)
        move.l  burning,d0
        moveq   #0,d1
        moveq   #31,d7
.count: lsr.l   #1,d0
        bcc.s   .no
        addq.w  #1,d1
.no:    dbf     d7,.count
        movem.l (sp)+,d0/d7
        rts

; Between two floors: he climbs by himself, a jump at each step. Space goes on at once
STAIRS_SPEED    equ     -160
stairs_walk:
        move.w  jump_new,d6
        clr.w   jump_new
        clr.w   joy_y
        clr.w   joy_x
        addq.w  #1,stairs_time
        tst.w   d6
        beq.s   .climbs
        cmp.w   #30,stairs_time
        bhs.s   .on
.climbs: tst.w  stairs_end
        bne.s   .top
        bsr     next_floor
        beq.s   .last
        cmp.w   #44,wick_x+1                    ; on to the next floor
        ble.s   .on
        bra.s   .goes
.last:  cmp.w   #150,wick_x+1
        ble.s   .arrives
.goes:  move.w  #STAIRS_SPEED,joy_x
        tst.w   on_ground
        beq.s   .done
        sub.l   #(7<<8),wick_x                  ; a step before him?
        bsr     hit_box
        beq.s   .flat
        move.w  #1,jump_new
.flat:  add.l   #(7<<8),wick_x
.done:  rts
.arrives:
        move.w  #1,facing                       ; (he turns, and looks out)
        move.w  #1,stairs_end
        bra     write_texts
.top:   addq.w  #1,stairs_end                   ; (there are no more: he waits for Space)
        rts
.on:    move.w  #1,go_to
        rts

; → A0 = the floor after this one, Z set if there is none
next_floor:
        move.w  floor,d0
        lea     floor_list,a0
        move.l  4(a0,d0.w*4),d0
        move.l  d0,a0
        rts

; --- A room --------------------------------------------------------------------------

; Room `room` built: its pieces put together by depth, what stops you, what light can get past, its braziers' light
enter_room:
        bsr     fade_out
        lea     room_title,a0
        move.w  room,d0
        beq.s   .found
        lea     room_stairs,a0
        cmp.w   #STAIRS,d0
        beq.s   .found
        move.l  floor_at,a0
        move.l  FL_ROOMS(a0),a0
        move.l  -4(a0,d0.w*4),a0                ; (a floor's rooms are numbered from 1)
.found:
        move.l  (a0)+,room_name
        move.b  (a0)+,doors
        move.b  doors,ways
        move.b  (a0)+,style
        bsr     in_the_open
        move.l  (a0)+,door_to
        move.l  a0,-(sp)
        ; nothing in it
        lea     dep0,a0
        move.l  #(-32000<<16)|(-32000&$FFFF),d0
        move.w  #(SW*SROWS/2/8)-1,d1
.deep:  rept    8
        move.l  d0,(a0)+
        endr
        dbf     d1,.deep
        lea     pic0,a0
        move.w  #(SW*SROWS/2/8)-1,d1
.black: rept    8
        clr.l   (a0)+
        endr
        dbf     d1,.black
        tst.w   outdoors
        beq.s   .roofed
        bsr     paint_far
.roofed:
        lea     solid,a0
        move.w  #(CUBES_N/16)-1,d1
.open:  clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        dbf     d1,.open
        lea     used,a0
        move.w  #CUBES_L-1,d1
.none:  clr.w   (a0)+
        dbf     d1,.none
        lea     cube_level,a0
        move.w  #(CUBES_N/4)-1,d1
.dim:   clr.l   (a0)+
        dbf     d1,.dim
        lea     cube_light,a0
        move.l  #DARK,d0
        move.w  #CUBES_N-1,d1
.dark:  move.l  d0,(a0)+
        dbf     d1,.dark
        clr.l   cube_light+(CUBE_LIT*4)
        move.l  #HALF,cube_light+(CUBE_HALF*4)
        lea     objects,a0
        move.w  #(OBJECTS*O_SIZE/4)-1,d1
.obj:   clr.l   (a0)+
        dbf     d1,.obj
        lea     braziers,a0
        move.w  #(BRAZIERS*Z_SIZE/4)-1,d1
.bz:    clr.l   (a0)+
        dbf     d1,.bz
        clr.w   boxes_n
        clr.w   things_n
        clr.w   braziers_n
        clr.w   small_n
        clr.w   bats_n
        clr.w   planks_n
        clr.w   bell_on
        clr.w   water_on
        clr.w   rafts_n
        lea     flakes_at,a0                    ; (no snow of the last room's)
        moveq   #FLAKES-1,d1
.snow:  clr.w   F_ON(a0)
        lea     16(a0),a0
        dbf     d1,.snow
        move.b  style,d1                        ; a floor of ice
        and.b   #ICE,d1
        cmp.b   #ICE,d1
        seq     d1
        and.w   #1,d1
        move.w  d1,ice_on
        lea     sliding,a0                       ; (nothing slides yet)
        moveq   #SLIDES*SL_SIZE/4-1,d1
.nosl:  clr.l   (a0)+
        dbf     d1,.nosl
        clr.w   drips_n
        clr.w   shades_n
        clr.w   wind_kind
        clr.w   storm
        clr.w   wind
        clr.w   wind_time
        clr.l   lift_box
        clr.l   gate_box
        move.l  #dep0,put_dep                   ; the pieces go into the room itself
        clr.w   clip_x0
        clr.w   clip_y0
        move.w  #SW,clip_x1
        move.w  #SH,clip_y1
        ; the floor
        moveq   #0,d5
.fy:    moveq   #0,d4
.fx:    tst.w   outdoors                        ; (up on the tower only the middle)
        beq.s   .inside
        cmp.w   #2,d4
        blt     .nofloor
        cmp.w   #5,d4
        bgt     .nofloor
        cmp.w   #2,d5
        blt     .nofloor
        cmp.w   #5,d5
        bgt     .nofloor
.inside: move.w d4,d0
        mulu.w  #5,d0
        move.w  d5,d1
        mulu.w  #3,d1
        add.w   d1,d0
        move.w  d4,d1
        mulu.w  d5,d1
        add.w   d1,d0
        add.w   room,d0
        and.w   #7,d0
        lea     floors,a1
        btst    #4,style
        beq.s   .stones
        lea     floors_tiled,a1
        btst    #6,style
        beq.s   .laid
        lea     floors_ice,a1                   ; (tiles and boards: ice)
        bra.s   .laid
.stones: btst   #6,style
        beq.s   .laid
        lea     floors_boards,a1
.laid:
        move.l  (a1,d0.w*4),a0
        move.w  d4,d0
        lsl.w   #6,d0
        move.w  d5,d1
        lsl.w   #6,d1
        moveq   #0,d2
        bsr     put
.nofloor: addq.w #1,d4
        cmp.w   #8,d4
        bne     .fx
        addq.w  #1,d5
        cmp.w   #8,d5
        bne     .fy
        ; the two walls at the back, their doorways, and those that stand at the near edges
        tst.w   outdoors
        bne     .walls
        moveq   #0,d4
.wall:  move.w  d4,d0
        add.b   style,d0
        and.w   #7,d0
        lea     walls_r,a1
        btst    #5,style
        beq.s   .bricks
        lea     walls_r_pans,a1
.bricks: tst.b  style
        bpl.s   .builtr
        lea     walls_r_timber,a1
.builtr:
        move.l  (a1,d0.w*4),a0
        cmp.w   #3,d4
        bne.s   .r
        btst    #2,doors
        beq.s   .r
        lea     pieces+P_DOORR,a0
.r:     move.w  d4,d0
        lsl.w   #6,d0
        moveq   #0,d1
        moveq   #0,d2
        bsr     put
        move.w  d4,d0
        addq.w  #3,d0
        add.b   style,d0
        and.w   #7,d0
        lea     walls_l,a1
        btst    #5,style
        beq.s   .bricksl
        lea     walls_l_pans,a1
.bricksl: tst.b style
        bpl.s   .builtl
        lea     walls_l_timber,a1
.builtl:
        move.l  (a1,d0.w*4),a0
        cmp.w   #3,d4
        bne.s   .lft
        btst    #0,doors
        beq.s   .lft
        lea     pieces+P_DOORL,a0
.lft:     moveq   #0,d0
        move.w  d4,d1
        lsl.w   #6,d1
        moveq   #0,d2
        bsr     put
        addq.w  #1,d4
        cmp.w   #8,d4
        bne     .wall
        btst    #1,doors
        beq.s   .noeast
        lea     pieces+P_ARCHL,a0
        move.w  #ROOM,d0
        move.w  #192,d1
        moveq   #0,d2
        bsr     put
.noeast: btst   #3,doors
        beq.s   .nosouth
        lea     pieces+P_ARCHR,a0
        move.w  #192,d0
        move.w  #ROOM,d1
        moveq   #0,d2
        bsr     put
.nosouth:
        ; what light does not pass: the walls' cubes, but for the doorways
        moveq   #0,d5                           ; (the layer)
        lea     solid,a0
.layer: cmp.w   #9,d5
        bhs.s   .walls
        moveq   #0,d4
.along: moveq   #1,d3                           ; along y = 0, along x = 0
        moveq   #1,d2
        cmp.w   #5,d5
        bhs.s   .solid
        cmp.w   #17,d4
        blo.s   .solid
        cmp.w   #18,d4
        bhi.s   .solid
        btst    #2,doors
        beq.s   .nodoor
        moveq   #0,d3
.nodoor: btst   #0,doors
        beq.s   .solid
        moveq   #0,d2
.solid: move.b  d3,3*CUBES_X(a0,d4.w)
        move.w  d4,d0
        mulu.w  #CUBES_X,d0
        move.b  d2,3(a0,d0.w)
        addq.w  #1,d4
        cmp.w   #CUBES_X,d4
        bne.s   .along
        lea     CUBES_L(a0),a0
        addq.w  #1,d5
        bra.s   .layer
.walls: ; what is in it
        move.l  (sp)+,a4
.thing: moveq   #0,d0
        move.b  (a4)+,d0
        cmp.b   #255,d0
        beq     .built
        moveq   #0,d4                           ; where: halves of a cell
        moveq   #0,d5
        moveq   #0,d6
        move.b  (a4)+,d4
        move.b  (a4)+,d5
        move.b  (a4)+,d6
        lsl.w   #5,d4
        lsl.w   #5,d5
        lsl.w   #5,d6
        bsr     add_thing
        bra.s   .thing
.built: bsr     gather
        tst.w   outdoors                        ; (the land is in every tile)
        beq.s   .some
        lea     tile_has,a0
        move.w  #TILES_N-1,d0
.every: move.b  #1,(a0)+
        dbf     d0,.every
.some:
        ; the room's own light: a little from the sky, less in the corners, and the braziers that burn
        bsr     corners
        bsr     first_light
        lea     braziers,a2
        moveq   #BRAZIERS-1,d7
.burn:  tst.w   Z_LIT(a2)
        beq.s   .cold
        move.w  #3,Z_LIT(a2)
        clr.w   Z_ROW(a2)
.seen:  bsr     seen_rows
        bne.s   .seen
        moveq   #0,d6
.add:   move.w  d6,d0
        bsr     add_light
        addq.w  #1,d6
        cmp.w   #TILES_N,d6
        bne.s   .add
.cold:  lea     Z_SIZE(a2),a2
        dbf     d7,.burn
        moveq   #0,d6
.dither: move.w d6,d0
        bsr     dither
        addq.w  #1,d6
        cmp.w   #TILES_N,d6
        bne.s   .dither
        ; all of it into the picture that is shown
        lea     pic0,a0
        lea     pic,a1
        move.w  #SW,d0
        bsr     copy_all
        lea     dep0,a0
        lea     dep,a1
        bsr     copy_all
        lea     shade0,a0
        lea     shade,a1
        move.w  #SW/2,d0
        bsr     copy_all
        lea     way0,a0                         ; (a long for each 2 x 2 pixels)
        lea     way,a1
        bsr     copy_all
        lea     cube0,a0
        lea     cube,a1
        move.w  #SW/4,d0
        bsr     copy_all
        bsr     wait_blitter
        bsr     make_wet
        ; the objects that are always there
        lea     objects+(OBJ_SHADOW*O_SIZE),a0
        move.w  #1,O_ON(a0)
        move.w  #OK_SHADOW,O_KIND(a0)
        lea     objects+(OBJ_WICK*O_SIZE),a0
        move.w  #1,O_ON(a0)
        move.w  #OK_WICK,O_KIND(a0)
        lea     objects+(OBJ_FLAME*O_SIZE),a0
        move.w  #1,O_ON(a0)
        move.w  #OK_FLAME,O_KIND(a0)
        tst.w   away
        beq.s   .he_is
        clr.w   objects+(OBJ_SHADOW*O_SIZE)     ; (O_ON)
        clr.w   objects+(OBJ_WICK*O_SIZE)
        clr.w   objects+(OBJ_FLAME*O_SIZE)
.he_is: bsr     blank_tiles
        lea     tile_was,a0                     ; every tile shown anew
        lea     tile_new,a1
        move.w  #TILES_N-1,d0
.tiles: clr.b   (a0)+
        move.b  #1,(a1)+
        dbf     d0,.tiles
        tst.w   on_title
        beq.s   .playing
        move.l  #(100<<8),wick_x                ; the title: where his round starts
        move.l  #(330<<8),wick_y
        clr.l   wick_z
        clr.w   title_at
.playing:
        tst.w   out
        beq.s   .burns
        bsr     full_flame
.burns: clr.l   speed_z
        clr.l   vel_x
        clr.l   vel_y
        clr.w   go_to
        clr.w   was_ground
        move.w  #1,on_ground
        clr.w   steps
        bsr     place_wick
        bsr     write_texts
        moveq   #3,d7                           ; (the light settles)
.settle: move.w d7,-(sp)
        bsr     fires
        bsr     draw_objects
        bsr     see
        bsr     shine
        addq.w  #1,clock
        move.w  (sp)+,d7
        dbf     d7,.settle
        move.w  #16,fade
        move.w  #-1,fading
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL
        rts

; Is the room under the sky? How far one can walk in it
in_the_open:
        move.w  outdoors,d0
        clr.w   outdoors
        move.w  #HALF_W,edge_low
        move.w  #ROOM-HALF_W,edge_high
        btst    #3,style
        beq.s   .roofed
        move.w  #1,outdoors
        move.w  #144+HALF_W,edge_low
        move.w  #352-HALF_W,edge_high
        clr.w   end_text
        clr.w   far_lit
        rts
.roofed: tst.w  d0                              ; (back from there)
        beq.s   .done
        movem.l a0/a4,-(sp)
        bsr     sky_off
        movem.l (sp)+,a0/a4
.done:  rts

fade_out:
        tst.w   fade
        bne.s   .done                           ; (dark already)
        moveq   #7,d7
.step:  move.w  d7,-(sp)
        rom     ROM_WAITVBL
        addq.w  #2,fade
        clr.w   fading
        bsr     colours
        bsr     dust
        move.w  (sp)+,d7
        dbf     d7,.step
.done:  move.w  #16,fade
        clr.w   fading
        rts

; Thing D0 at D4, D5, D6 (units): its piece put there or made an object, its box, its cubes
add_thing:
        cmp.w   #DRIP,d0
        bhs     add_danger
        lea     kinds,a3
        mulu.w  #K_SIZE,d0
        add.l   d0,a3
        ; its box
        lea     boxes,a2
        move.w  boxes_n,d0
        mulu.w  #B_SIZE,d0
        add.l   d0,a2
        addq.w  #1,boxes_n
        movem.w K_X0(a3),d0-d3
        add.w   d4,d0
        add.w   d5,d1
        add.w   d6,d2
        add.w   d4,d3
        move.w  d0,B_X0(a2)
        move.w  d1,B_Y0(a2)
        move.w  d2,B_Z0(a2)
        move.w  d3,B_X1(a2)
        move.w  K_Y1(a3),d0
        add.w   d5,d0
        move.w  d0,B_Y1(a2)
        move.w  K_Z1(a3),d0
        add.w   d6,d0
        move.w  d0,B_Z1(a2)
        clr.l   B_OBJ(a2)
        move.w  K_FLAGS(a3),d0
        and.w   #3,d0
        move.w  d0,B_FLAGS(a2)
        btst    #3,K_FLAGS+1(a3)
        bne.s   .letter
        moveq   #1,d3
        bsr     fill_cubes
        move.w  K_FLAGS(a3),d3
        and.w   #3,d3
        bne     .moves
        tst.l   K_PIECE(a3)                     ; (only in the way)
        beq.s   .unseen
        move.l  K_PIECE(a3),a0
        move.w  d4,d0
        move.w  d5,d1
        move.w  d6,d2
        bsr     put
        btst    #2,K_FLAGS+1(a3)
        bne     .brazier
.unseen: rts
.letter: move.l a3,d0                           ; which of the four
        sub.l   #kinds+(BIG_W*K_SIZE),d0
        divu.w  #K_SIZE,d0
        lsl.w   #3,d0
        lea     cubes_W,a0
        add.w   d0,a0
        move.w  d4,d0                           ; its first cube
        lsr.w   #4,d0
        addq.w  #4,d0
        move.w  d5,d1
        lsr.w   #4,d1
        addq.w  #4,d1
        mulu.w  #CUBES_X,d1
        add.w   d1,d0
        lea     solid,a1
        add.w   d0,a1
        moveq   #7,d7
.up:    move.b  (a0)+,d1
        moveq   #7,d3
.across: add.b  d1,d1
        bcc.s   .hole
        move.b  #1,(a1)
.hole:  addq.l  #1,a1
        dbf     d3,.across
        lea     CUBES_L-8(a1),a1
        dbf     d7,.up
        move.l  K_PIECE(a3),a0
        move.w  d4,d0
        move.w  d5,d1
        move.w  d6,d2
        bra     put
.moves: lea     objects,a1                      ; a crate or a lift: an object
        move.w  things_n,d0
        mulu.w  #O_SIZE,d0
        add.l   d0,a1
        addq.w  #1,things_n
        move.w  #1,O_ON(a1)
        clr.w   O_KIND(a1)
        move.l  K_PIECE(a3),O_PIECE(a1)
        move.l  a2,O_BOX(a1)
        move.l  a1,B_OBJ(a2)
        moveq   #0,d0
        move.w  B_X0(a2),d0
        lsl.l   #8,d0
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  B_Y0(a2),d0
        lsl.l   #8,d0
        move.l  d0,O_Y(a1)
        moveq   #0,d0
        move.w  B_Z0(a2),d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        cmp.w   #BF_LIFT,d3
        bne.s   .done
        move.l  a2,lift_box
.done:  rts
.brazier:
        lea     braziers,a1
        move.w  braziers_n,d0
        move.w  d0,d7
        mulu.w  #Z_SIZE,d0
        add.l   d0,a1
        addq.w  #1,braziers_n
        move.w  d4,d0
        add.w   #32,d0
        move.w  d0,Z_X(a1)
        move.w  d5,d1
        add.w   #32,d1
        move.w  d1,Z_Y(a1)
        move.w  d6,d2
        add.w   #64,d2
        move.w  d2,Z_Z(a1)
        move.w  d0,d3                           ; on the screen
        sub.w   d1,d3
        asr.w   #1,d3
        add.w   #OX,d3
        move.w  d3,Z_SX(a1)
        add.w   d1,d0
        move.w  d0,d3
        asr.w   #2,d3
        move.w  d2,d1
        mulu.w  #5,d1
        lsr.l   #3,d1
        sub.w   d1,d3
        add.w   #OY,d3
        move.w  d3,Z_SY(a1)
        mulu.w  #7094,d0
        mulu.w  #5793,d2
        add.l   d2,d0
        moveq   #12,d2
        lsr.l   d2,d0
        lsr.l   #6,d0                           ; (quarters of a pixel -> 16 pixels)
        move.w  d0,Z_D(a1)
        move.w  d7,Z_NUMBER(a1)
        move.w  d7,d0
        mulu.w  #CUBES_N,d0
        add.l   #seen,d0
        move.l  d0,Z_SEEN(a1)
        move.w  d7,d0
        mulu.w  #O_SIZE,d0
        add.l   #objects+(OBJ_FIRES*O_SIZE),d0
        move.l  d0,Z_OBJ(a1)
        move.l  d0,a0
        move.w  #OK_FLAME,O_KIND(a0)
        moveq   #0,d0
        move.w  Z_X(a1),d0
        lsl.l   #8,d0
        move.l  d0,O_X(a0)
        moveq   #0,d0
        move.w  Z_Y(a1),d0
        lsl.l   #8,d0
        move.l  d0,O_Y(a0)
        moveq   #0,d0
        move.w  d6,d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a0)
        lea     fires_pieces,a3
        move.l  (a3),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a0)
        bsr     burn_bit                        ; does it burn since before?
        move.l  burning,d1
        btst    d0,d1
        beq.s   .cold
        move.w  #3,Z_LIT(a1)
        move.w  #1,O_ON(a0)
.cold:  rts

; → D0 = the bit of brazier A1 of this room in `burning`
burn_bit:
        move.w  room,d0
        lsl.w   #2,d0
        add.w   Z_NUMBER(a1),d0
        and.l   #31,d0
        rts

; The cubes whose middles are in box A2: D3 there (1 light does not pass, 0 it does)
fill_cubes:
        movem.l d0-d7/a0,-(sp)
        movem.w B_X0(a2),d0-d2/d4-d6
        addq.w  #7,d0
        addq.w  #7,d1
        addq.w  #7,d2
        asr.w   #4,d0
        asr.w   #4,d1
        asr.w   #4,d2
        addq.w  #7,d4
        addq.w  #7,d5
        addq.w  #7,d6
        asr.w   #4,d4
        asr.w   #4,d5
        asr.w   #4,d6
        cmp.w   #16,d6
        ble.s   .z
        moveq   #16,d6
.z:     tst.w   d2                              ; (what has sunk into the floor stops nothing)
        bpl.s   .above
        moveq   #0,d2
.above: cmp.w   d6,d2
        bge.s   .done
        move.w  d1,d7
.y:     cmp.w   d5,d7
        bge.s   .nextz
        movem.l d0/d7,-(sp)
.acr:     cmp.w   d4,d0
        bge.s   .nexty
        movem.l d0/d7,-(sp)
        addq.w  #4,d7
        mulu.w  #CUBES_X,d7
        add.w   d7,d0
        addq.w  #4,d0
        move.w  d2,d7
        mulu.w  #CUBES_L,d7
        add.w   d7,d0
        lea     solid,a0
        and.l   #$FFFF,d0
        move.b  d3,(a0,d0.l)
        movem.l (sp)+,d0/d7
        addq.w  #1,d0
        bra.s   .acr
.nexty: movem.l (sp)+,d0/d7
        addq.w  #1,d7
        bra.s   .y
.nextz: addq.w  #1,d2
        bra.s   .z
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Piece A0 put into the room at D0, D1, D2 (units), pixel by pixel where it is nearest
put:    movem.l d0-d7/a0-a6,-(sp)
        bsr     where                           ; -> D3, D4 = on the screen, D5 = its depth, D6 = its cube
        move.l  a0,a5
        add.w   (a0)+,d3
        add.w   (a0)+,d4
        addq.l  #2,a0
        move.w  (a0)+,d7                        ; its rows
        subq.w  #1,d7
.row:   move.w  (a0)+,d0                        ; from, how many, where they are
        move.w  (a0)+,d1
        move.l  (a0)+,d2
        cmp.w   clip_y0,d4
        blt     .next
        cmp.w   clip_y1,d4
        bge     .next
        subq.w  #1,d1
        bmi     .next
        movem.l d3-d4/d7/a0,-(sp)
        lea     (a5,d2.l),a0
        add.w   d3,d0
        move.w  d4,d2
        mulu.w  #SW,d2
        ext.l   d0
        add.l   d0,d2
        add.l   d2,d2
        lea     dep0,a1
        add.l   d2,a1
        lea     pic0,a2
        add.l   d2,a2
        lea     cube_px,a3
        add.l   d2,a3
        lea     way_px,a4
        add.l   d2,a4
        move.w  d1,d7
.px:    move.l  (a0)+,d0                        ; its colour, depth
        move.l  (a0)+,d1                        ; its cube, direction
        add.w   d5,d0
        cmp.w   (a1)+,d0
        ble.s   .behind
        move.w  d0,-2(a1)
        swap    d0
        move.w  d0,(a2)+
        move.w  d1,(a4)+
        swap    d1
        add.w   d6,d1
        move.w  d1,(a3)+
        dbf     d7,.px
        bra.s   .rowdone
.behind: addq.l #2,a2
        addq.l  #2,a3
        addq.l  #2,a4
        dbf     d7,.px
.rowdone:
        movem.l (sp)+,d3-d4/d7/a0
.next:  addq.w  #1,d4
        dbf     d7,.row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; D0, D1, D2 = a place in units → D3, D4 = where on the screen, D5 = its depth (quarters of a pixel), D6 = its cube
where:  movem.l d0-d2/d7,-(sp)
        move.w  d0,d3
        sub.w   d1,d3
        asr.w   #1,d3
        add.w   #OX,d3
        move.w  d0,d5
        add.w   d1,d5
        move.w  d5,d4
        asr.w   #2,d4
        move.w  d2,d7
        muls.w  #5,d7
        asr.l   #3,d7
        sub.w   d7,d4
        add.w   #OY,d4
        muls.w  #7094,d5
        move.w  d2,d7
        muls.w  #5793,d7
        add.l   d7,d5
        moveq   #12,d7
        asr.l   d7,d5
        asr.w   #4,d0
        asr.w   #4,d1
        asr.w   #4,d2
        addq.w  #4,d0
        addq.w  #4,d1
        muls.w  #CUBES_X,d1
        muls.w  #CUBES_L,d2
        add.w   d1,d0
        add.w   d2,d0
        move.w  d0,d6
        movem.l (sp)+,d0-d2/d7
        rts

; From the pieces' pixels, for each 2 x 2 of them: where in the light's table (way0) and in which cube (cube0);
; which cubes are seen at all (used); which tiles have something in them
gather: lea     dep0,a0
        lea     cube_px,a1
        lea     way_px,a2
        lea     way0,a3
        lea     cube0,a4
        moveq   #0,d6                           ; the row
.row:   move.w  d6,d0
        and.w   #3,d0
        lsl.w   #3,d0
        lea     jog,a5
        add.w   d0,a5
        move.w  #(SW/2)-1,d7
.px:    move.w  (a0),d0
        cmp.w   #-20000,d0
        ble.s   .empty
        move.w  d7,d1                           ; a little nearer or farther, so that eight pixels of depth do not show
        and.w   #3,d1
        add.w   (a5,d1.w*2),d0
        bpl.s   .deep
        moveq   #0,d0
.deep:  and.l   #$FFE0,d0                       ; (/ 32 x 32 directions)
        add.w   (a2),d0
        lsl.l   #8,d0
        lsl.l   #5,d0
        move.l  d0,(a3)+
        moveq   #0,d0
        move.w  (a1),d0
        move.w  d0,(a4)+
        divu.w  #CUBES_L,d0                     ; the layer, and where in it
        move.w  d0,d1
        swap    d0
        moveq   #15,d2
        sub.w   d1,d2
        lea     used,a6
        move.w  (a6,d0.w*2),d3
        bset    d2,d3
        move.w  d3,(a6,d0.w*2)
        bra.s   .next
.empty: clr.l   (a3)+
        move.w  #CUBE_DARK,(a4)+
.next:  addq.l  #4,a0
        addq.l  #4,a1
        addq.l  #4,a2
        dbf     d7,.px
        lea     SW*2(a0),a0
        lea     SW*2(a1),a1
        lea     SW*2(a2),a2
        addq.w  #1,d6
        cmp.w   #SROWS/2,d6
        bne     .row
        ; the tiles
        lea     tile_has,a3
        moveq   #0,d5
.ty:    moveq   #0,d4
.tx:    move.w  d5,d0
        mulu.w  #SW*8/2*2,d0
        move.w  d4,d1
        lsl.w   #4,d1
        ext.l   d1
        add.l   d1,d0
        lea     cube0,a0
        add.l   d0,a0
        moveq   #0,d2
        moveq   #7,d7
.tr:    moveq   #7,d6
.tc:    cmp.w   #CUBE_DARK,(a0)+
        beq.s   .t
        moveq   #1,d2
.t:     dbf     d6,.tc
        lea     SW/2*2-16(a0),a0
        dbf     d7,.tr
        move.b  d2,(a3)+
        addq.w  #1,d4
        cmp.w   #TILES_X,d4
        bne.s   .tx
        addq.w  #1,d5
        cmp.w   #TILES_Y,d5
        bne.s   .ty
        rts

; For each cube how open it is round it, 0 - 11: the corners are darker
corners:
        moveq   #0,d5                           ; the layer
        lea     solid,a0
        lea     open_at,a1
.layer: move.w  #CUBES_L-1,d7
.cube:  moveq   #22,d0
        moveq   #0,d1
        lea     round,a2
        moveq   #ROUND_N-1,d6
.near:  move.l  (a2)+,d2
        move.b  (a0,d2.l),d1
        add.w   d1,d1
        sub.w   d1,d0
        dbf     d6,.near
        tst.w   d5
        bne.s   .up
        subq.w  #3,d0                           ; (by the floor)
.up:    tst.w   d0
        bpl.s   .some
        moveq   #0,d0
.some:  lsr.w   #1,d0
        move.b  d0,(a1)+
        addq.l  #1,a0
        dbf     d7,.cube
        addq.w  #1,d5
        cmp.w   #16,d5
        bne.s   .layer
        rts

; The room's light with no fire in it → value, a byte for each 2 x 2 pixels, 0 - 63
first_light:
        lea     cube0,a0
        lea     way0,a1
        lea     value,a2
        lea     open_at,a3
        lea     sky,a4
        move.l  #(SW/2*SROWS/2)-1,d7
        moveq   #0,d0
.px:    move.w  (a0)+,d0
        move.l  (a1)+,d1
        cmp.w   #CUBE_DARK,d0
        bne.s   .there
        clr.b   (a2)+
        bra.s   .next
.there: moveq   #13,d2
        lsr.l   d2,d1
        and.w   #31,d1
        move.b  (a3,d0.l),d2
        add.b   (a4,d1.w),d2
        move.b  d2,(a2)+
.next:  subq.l  #1,d7
        bpl.s   .px
        rts

; Brazier A2: some more of the cubes looked at, whether its fire is seen from each → Z set when all are
seen_rows:
        movem.l d0-d7/a0-a6,-(sp)
        move.w  #30000,rays_left                ; so much of it at a time: all one can for a room being built, …
        tst.w   fade
        bne.s   .row
        move.w  #4200,rays_left                 ; … else a part of a frame, less where there is water
        tst.w   water_on
        beq.s   .row
        move.w  #2900,rays_left
.row:   move.w  Z_ROW(a2),d5
        cmp.w   #CUBES_X,d5
        bhs     .all
        move.w  Z_COL(a2),d4
.col:   move.w  d5,d0
        mulu.w  #CUBES_X,d0
        add.w   d4,d0
        move.w  d0,d3
        lea     used,a0
        move.w  (a0,d0.w*2),d6
        beq     .next
        moveq   #0,d7                           ; its layers
.z:     moveq   #15,d1
        sub.w   d7,d1
        btst    d1,d6
        beq     .nz
        ; from the fire to it, a cube at a time
        move.w  Z_X(a2),d0
        asr.w   #4,d0
        addq.w  #4,d0
        move.w  Z_Y(a2),d1
        asr.w   #4,d1
        addq.w  #4,d1
        move.w  Z_Z(a2),d2
        asr.w   #4,d2
        movem.l d3-d7/a2,-(sp)
        sub.w   d0,d4                           ; how far each way
        sub.w   d1,d5
        sub.w   d2,d7
        move.w  d4,d3                           ; the most of them: the steps
        bpl.s   .a
        neg.w   d3
.a:     move.w  d5,d6
        bpl.s   .bbb
        neg.w   d6
.bbb:     cmp.w   d3,d6
        ble.s   .c
        move.w  d6,d3
.c:     move.w  d7,d6
        bpl.s   .dwn
        neg.w   d6
.dwn:     cmp.w   d3,d6
        ble.s   .e
        move.w  d6,d3
.e:     move.w  d3,d6
        addq.w  #7,d6
        sub.w   d6,rays_left
        moveq   #1,d6                           ; (seen)
        cmp.w   #1,d3
        ble     .told
        ext.l   d4                              ; each step, 8.8
        lsl.l   #8,d4
        divs.w  d3,d4
        ext.l   d5
        lsl.l   #8,d5
        divs.w  d3,d5
        ext.l   d7
        lsl.l   #8,d7
        divs.w  d3,d7
        lsl.w   #8,d0
        lsl.w   #8,d1
        lsl.w   #8,d2
        add.w   #128,d0
        add.w   #128,d1
        add.w   #128,d2
        subq.w  #2,d3
        lea     solid,a0
        lea     times_l,a1
        lea     times_x,a3
.step:  add.w   d4,d0
        add.w   d5,d1
        add.w   d7,d2
        move.w  d2,d6
        lsr.w   #8,d6
        move.w  (a1,d6.w*2),a4
        move.w  d1,d6
        lsr.w   #8,d6
        add.w   (a3,d6.w*2),a4
        move.w  d0,d6
        lsr.w   #8,d6
        add.w   d6,a4
        move.l  a4,d6
        and.l   #$FFFF,d6
        tst.b   (a0,d6.l)
        bne.s   .shut
        dbf     d3,.step
        moveq   #1,d6
        bra.s   .told
.shut:  moveq   #0,d6
.told:  move.w  d6,d0
        movem.l (sp)+,d3-d7/a2
        move.w  d7,d1
        mulu.w  #CUBES_L,d1
        and.l   #$FFFF,d3
        add.l   d3,d1
        move.l  Z_SEEN(a2),a0
        move.b  d0,(a0,d1.l)
.nz:    addq.w  #1,d7
        cmp.w   #16,d7
        bne     .z
.next:  addq.w  #1,d4
        cmp.w   #CUBES_X,d4
        beq.s   .endrow
        tst.w   rays_left
        bgt     .col
        move.w  d4,Z_COL(a2)                    ; (on from here the next time)
        bra.s   .later
.endrow: clr.w  Z_COL(a2)
        addq.w  #1,Z_ROW(a2)
        tst.w   rays_left
        bgt     .row
.later: movem.l (sp)+,d0-d7/a0-a6
        andi.b  #$FB,ccr
        rts
.all:   movem.l (sp)+,d0-d7/a0-a6
        ori.b   #4,ccr
        rts

; Brazier A2's light added in tile D0. It reaches twice as far as yours: the same table, its places twice as large
add_light:
        movem.l d0-d7/a0-a6,-(sp)
        and.l   #$FFFF,d0
        lea     tile_has,a0
        tst.b   (a0,d0.l)
        beq     .done
        divu.w  #TILES_X,d0
        move.w  d0,d5                           ; its row
        swap    d0
        move.w  d0,d4                           ; its column
        move.w  d5,d1
        mulu.w  #(SW/2)*8,d1
        move.w  d4,d2
        lsl.w   #3,d2
        ext.l   d2
        add.l   d2,d1
        lea     value,a0
        add.l   d1,a0
        lea     cube0,a1
        add.l   d1,a1
        add.l   d1,a1
        lea     way0,a3
        lsl.l   #2,d1
        add.l   d1,a3
        lsl.w   #4,d4
        lsl.w   #4,d5
        sub.w   Z_SX(a2),d4                     ; from the fire
        sub.w   Z_SY(a2),d5
        cmp.w   #-250,d4
        blt     .done
        cmp.w   #234,d4
        bgt     .done
        cmp.w   #-250,d5
        blt     .done
        cmp.w   #234,d5
        bgt     .done
        move.w  d4,d0                           ; what is thrown back here: 7 near it – 0
        bpl.s   .rgt
        neg.w   d0
.rgt:   lsr.w   #1,d0
        move.w  d5,d1
        bpl.s   .blw
        neg.w   d1
.blw:   add.w   d1,d0
        neg.w   d0
        add.w   #255,d0
        bpl.s   .near
        moveq   #0,d0
.near:  lsr.w   #5,d0
        move.w  d0,thrown
        move.l  Z_SEEN(a2),a4
        moveq   #7,d7
.row:   move.w  d5,d0                           ; the table's row
        add.w   #256,d0
        lsr.w   #3,d0
        lsl.w   #7,d0
        ext.l   d0
        add.l   #TABLE,d0
        move.l  d0,a5
        moveq   #0,d6
.px:    moveq   #0,d0
        move.w  (a1)+,d0
        move.l  (a3)+,d1
        cmp.w   #CUBE_DARK,d0
        beq     .next
        lea     open_at,a6                      ; (thrown back by the walls: what is open gets some, seen or not)
        moveq   #0,d2
        move.b  (a6,d0.l),d2
        mulu.w  thrown,d2
        lsr.w   #4,d2
        add.b   d2,(a0,d6.w)
        tst.b   (a4,d0.l)
        beq     .next
        moveq   #13,d2
        lsr.l   d2,d1
        move.w  d1,d2
        and.w   #31,d2                          ; its direction
        lsr.w   #5,d1                           ; its depth from the fire's / 2
        move.w  Z_D(a2),d3
        add.w   d3,d3
        sub.w   d3,d1
        asr.w   #1,d1
        add.w   #MIDPLANE,d1
        bmi     .next
        cmp.w   #PLANES,d1
        bge     .next
        lsl.w   #5,d1
        add.w   d2,d1
        ext.l   d1
        lsl.l   #8,d1
        lsl.l   #5,d1
        move.w  d6,d2                           ; the table's column
        add.w   d2,d2
        add.w   d4,d2
        add.w   #256,d2
        lsr.w   #3,d2
        add.w   d2,d2
        ext.l   d2
        add.l   d2,d1
        moveq   #0,d0
        move.b  1(a5,d1.l),d0
        lsl.w   #2,d0
        add.b   (a0,d6.w),d0
        cmp.w   #63,d0
        bls.s   .most
        moveq   #63,d0
.most:  move.b  d0,(a0,d6.w)
.next:  addq.w  #1,d6
        cmp.w   #8,d6
        bne     .px
        lea     SW/2(a0),a0
        lea     SW/2*2-16(a1),a1
        lea     SW/2*4-32(a3),a3
        addq.w  #2,d5
        dbf     d7,.row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; Tile D0's light in eight levels, a pattern of 4 x 4 between them → shade0, each level x LEVELS
dither: movem.l d0-d7/a0-a4,-(sp)
        and.l   #$FFFF,d0
        divu.w  #TILES_X,d0
        move.w  d0,d1
        swap    d0
        move.w  d1,d2
        mulu.w  #SW*16,d1
        move.w  d0,d3
        lsl.w   #4,d3
        ext.l   d3
        add.l   d3,d1
        lea     shade0,a1
        add.l   d1,a1
        mulu.w  #(SW/2)*8,d2
        lsl.w   #3,d0
        ext.l   d0
        add.l   d0,d2
        lea     value,a0
        add.l   d2,a0
        lea     levels,a2
        moveq   #7,d7
        moveq   #0,d0
        moveq   #0,d6
.row:   lea     bayer,a3
        lea     (a3,d6.w),a3
        eor.w   #8,d6
        moveq   #7,d5
        moveq   #0,d4
.px:    move.b  (a0)+,d0
        lea     (a2,d0.w),a4
        moveq   #0,d1
        move.b  (a3,d4.w),d1
        move.b  (a4,d1.w),(a1)+
        move.b  1(a3,d4.w),d1
        move.b  (a4,d1.w),(a1)+
        move.b  4(a3,d4.w),d1
        move.b  (a4,d1.w),SW-2(a1)
        move.b  5(a3,d4.w),d1
        move.b  (a4,d1.w),SW-1(a1)
        eor.w   #2,d4
        dbf     d5,.px
        lea     SW/2-8(a0),a0
        lea     SW*2-16(a1),a1
        dbf     d7,.row
        tst.w   outdoors
        beq.s   .roofed
        lea     -(SW*16)(a1),a1
        bsr     sky_tile
.roofed: movem.l (sp)+,d0-d7/a0-a4
        rts

; --- Braziers lit -------------------------------------------------------------------------

; Is Wick's flame at one that does not burn?
braziers_near:
        lea     braziers,a1
        move.w  braziers_n,d7
        bra     .next
.one:   tst.w   Z_LIT(a1)
        bne     .not
        move.w  wick_x+1,d0
        sub.w   Z_X(a1),d0
        bpl.s   .acr
        neg.w   d0
.acr:     cmp.w   #50,d0
        bgt.s   .not
        move.w  wick_y+1,d0
        sub.w   Z_Y(a1),d0
        bpl.s   .y
        neg.w   d0
.y:     cmp.w   #50,d0
        bgt.s   .not
        move.w  wick_z+1,d0
        add.w   #FLAME_Z,d0
        sub.w   Z_Z(a1),d0
        bpl.s   .z
        neg.w   d0
.z:     cmp.w   #46,d0
        bgt.s   .not
        move.w  #1,Z_LIT(a1)
        clr.w   Z_ROW(a1)
        clr.w   Z_COL(a1)
        bsr     burn_bit
        move.l  burning,d1
        bset    d0,d1
        move.l  d1,burning
        moveq   #SFX_LIGHT,d0
        bsr     sfx
        bsr     count_fires                     ; the floor's last?
        move.l  floor_at,a0
        cmp.w   FL_FIRES(a0),d1
        blo.s   .more
        move.w  #1,awake
        move.w  #1,waking
.more:  move.l  a1,-(sp)
        bsr     sparks
        bsr     write_texts
        move.l  (sp)+,a1
.not:   lea     Z_SIZE(a1),a1
.next:  dbf     d7,.one
        rts

; The light of one just lit goes out over the room, a ring that grows
spreading:
        lea     braziers,a2
        moveq   #BRAZIERS-1,d7
.one:   move.w  Z_LIT(a2),d0
        cmp.w   #1,d0
        beq.s   .looks
        cmp.w   #2,d0
        beq.s   .grows
.next:  lea     Z_SIZE(a2),a2
        dbf     d7,.one
        rts
.looks: bsr     seen_rows
        bne     .next
        move.w  #2,Z_LIT(a2)
        clr.w   Z_ROW(a2)
        lea     tile_done,a0
        move.w  #TILES_N-1,d0
.clear: clr.b   (a0)+
        dbf     d0,.clear
        bra.s   .next
.grows: move.w  clock,d0                        ; (what stands there is drawn over it anew, one thing a frame)
        and.w   #OBJECTS-1,d0
        mulu.w  #O_SIZE,d0
        lea     objects,a1
        add.l   d0,a1
        move.w  #1,O_MOVED(a1)
        add.w   #9,Z_ROW(a2)                    ; (how far it has come)
        move.w  Z_ROW(a2),d6
        cmp.w   #380,d6
        blo.s   .ring
        move.w  #3,Z_LIT(a2)
        lea     objects,a1
        moveq   #OBJECTS-1,d0
.last:  move.w  #1,O_MOVED(a1)
        lea     O_SIZE(a1),a1
        dbf     d0,.last
        bra     .next
.ring:  mulu.w  d6,d6
        moveq   #RING_MOST,d2
        tst.w   water_on                        ; (with water there is more else to do)
        beq.s   .most
        moveq   #RING_MOST-3,d2
.most:
        lea     tile_done,a0
        moveq   #0,d5
        moveq   #0,d3
.ty:    moveq   #0,d4
.tx:    tst.b   (a0,d5.w)
        bne.s   .not
        move.w  d4,d0
        lsl.w   #4,d0
        addq.w  #8,d0
        sub.w   Z_SX(a2),d0
        muls.w  d0,d0
        move.w  d3,d1
        lsl.w   #4,d1
        addq.w  #8,d1
        sub.w   Z_SY(a2),d1
        muls.w  d1,d1
        add.l   d1,d0
        cmp.l   d6,d0
        bhi.s   .not
        move.b  #1,(a0,d5.w)
        move.w  d5,d0
        bsr     add_light
        bsr     dither
        bsr     retile
        subq.w  #1,d2
        beq.s   .enough
.not:   addq.w  #1,d5
        addq.w  #1,d4
        cmp.w   #TILES_X,d4
        bne.s   .tx
        addq.w  #1,d3
        cmp.w   #TILES_Y,d3
        bne.s   .ty
        bra     .next
.enough: sub.w  #9,Z_ROW(a2)                    ; (the ring waits)
        bra     .next

; Tile D0's light from shade0 to shade, and it is shown anew
retile: movem.l d0-d2/a0-a1,-(sp)
        and.l   #$FFFF,d0
        lea     tile_new,a0
        move.b  #1,(a0,d0.l)
        divu.w  #TILES_X,d0
        move.w  d0,d1
        swap    d0
        mulu.w  #SW*16,d1
        lsl.w   #4,d0
        ext.l   d0
        add.l   d0,d1
        lea     shade0,a0
        add.l   d1,a0
        lea     shade,a1
        add.l   d1,a1
        moveq   #15,d2
.row:   move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        move.l  (a0)+,(a1)+
        lea     SW-16(a0),a0
        lea     SW-16(a1),a1
        dbf     d2,.row
        movem.l (sp)+,d0-d2/a0-a1
        rts

; --- What moves ----------------------------------------------------------------------------

; Every object that has moved put into the picture anew: what was there put back by the blitter, then all that stand
; in those places drawn there again, each pixel where it is nearest
draw_objects:
        clr.w   places_n
        lea     objects,a1
        moveq   #OBJECTS-1,d7
.one:   tst.w   O_ON(a1)
        beq     .next
        bmi     .leaves
        tst.w   O_MOVED(a1)
        beq     .next
        clr.w   O_MOVED(a1)
        move.l  O_X(a1),d0
        asr.l   #8,d0
        move.l  O_Y(a1),d1
        asr.l   #8,d1
        move.l  O_Z(a1),d2
        asr.l   #8,d2
        bsr     where
        move.w  d3,O_SX(a1)
        move.w  d4,O_SY(a1)
        move.w  d5,O_DEPTH(a1)
        move.w  d6,O_CUBE(a1)
        move.w  O_KIND(a1),d0
        cmp.w   #OK_SHADOW,d0
        bne.s   .piece
        move.w  d3,d5
        move.w  d4,d6
        sub.w   #18,d3
        add.w   #18,d5
        sub.w   #10,d4
        add.w   #10,d6
        bra.s   .placed
.piece: move.l  O_PIECE(a1),a0
        add.w   (a0)+,d3
        add.w   (a0)+,d4
        move.w  d3,d5
        add.w   (a0)+,d5
        move.w  d4,d6
        add.w   (a0)+,d6
        cmp.w   #OK_FLAME,d0
        beq.s   .placed
        cmp.w   #OK_NIGHT,d0
        beq.s   .placed
        bsr     shade_object
        tst.w   O_KIND(a1)
        bne.s   .placed
        bsr     cubes_moved
.placed: and.w  #$FFFE,d3                       ; whole 2 x 2 pixels, on the screen
        and.w   #$FFFE,d4
        addq.w  #1,d5
        addq.w  #1,d6
        and.w   #$FFFE,d5
        and.w   #$FFFE,d6
        tst.w   d3
        bpl.s   .x0
        moveq   #0,d3
.x0:    tst.w   d4
        bpl.s   .y0
        moveq   #0,d4
.y0:    cmp.w   #SW,d5
        ble.s   .x1
        move.w  #SW,d5
.x1:    cmp.w   #SH,d6
        ble.s   .y1
        move.w  #SH,d6
.y1:    movem.w d3-d6,O_LEFT(a1)
        tst.w   O_WRIGHT(a1)                    ; and where it was
        beq.s   .new
        cmp.w   O_WLEFT(a1),d3
        ble.s   .u0
        move.w  O_WLEFT(a1),d3
.u0:    cmp.w   O_WTOP(a1),d4
        ble.s   .u1
        move.w  O_WTOP(a1),d4
.u1:    cmp.w   O_WRIGHT(a1),d5
        bge.s   .u2
        move.w  O_WRIGHT(a1),d5
.u2:    cmp.w   O_WBOTTOM(a1),d6
        bge.s   .new
        move.w  O_WBOTTOM(a1),d6
.new:   move.l  O_LEFT(a1),O_WLEFT(a1)
        move.l  O_RIGHT(a1),O_WRIGHT(a1)
        ; with the places there are already, if they meet
.merge: lea     places,a0
        move.w  places_n,d2
        bra.s   .nplace
.place: cmp.w   4(a0),d3
        bge.s   .apart
        cmp.w   (a0),d5
        ble.s   .apart
        cmp.w   6(a0),d4
        bge.s   .apart
        cmp.w   2(a0),d6
        ble.s   .apart
        cmp.w   (a0),d3
        bge.s   .m0
        move.w  d3,(a0)
.m0:    cmp.w   2(a0),d4
        bge.s   .m1
        move.w  d4,2(a0)
.m1:    cmp.w   4(a0),d5
        ble.s   .m2
        move.w  d5,4(a0)
.m2:    cmp.w   6(a0),d6
        ble.s   .next
        move.w  d6,6(a0)
        bra.s   .next
.apart: addq.l  #8,a0
.nplace: dbf    d2,.place
        movem.w d3-d6,(a0)
        addq.w  #1,places_n
.next:  lea     O_SIZE(a1),a1
        dbf     d7,.one

        lea     places,a5
        move.w  places_n,d7
        bra     .nregion
.leaves: clr.w  O_ON(a1)                        ; it is not there any more: only where it was
        movem.w O_WLEFT(a1),d3-d6
        clr.l   O_WLEFT(a1)
        clr.l   O_WRIGHT(a1)
        clr.l   O_LEFT(a1)
        clr.l   O_RIGHT(a1)
        cmp.w   d3,d5
        bgt     .merge
        bra     .next
.region: move.w d7,-(sp)
        movem.w (a5)+,d0-d3
        move.w  d0,clip_x0
        move.w  d1,clip_y0
        move.w  d2,clip_x1
        move.w  d3,clip_y1
        cmp.w   d0,d2
        ble.s   .nothing
        cmp.w   d1,d3
        ble.s   .nothing
        bsr     put_back
        bsr     new_tiles
        lea     objects,a1
        moveq   #OBJECTS-1,d7
.draw:  tst.w   O_ON(a1)
        beq.s   .skip
        movem.w O_LEFT(a1),d0-d3
        cmp.w   clip_x1,d0
        bge.s   .skip
        cmp.w   clip_x0,d2
        ble.s   .skip
        cmp.w   clip_y1,d1
        bge.s   .skip
        cmp.w   clip_y0,d3
        ble.s   .skip
        cmp.w   #OK_SHADOW,O_KIND(a1)
        bne.s   .solid
        bsr     draw_shadow
        bra.s   .skip
.solid: bsr     draw_piece
.skip:  lea     O_SIZE(a1),a1
        dbf     d7,.draw
        tst.w   water_on
        beq.s   .nothing
        bsr     wet_region
.nothing:
        move.w  (sp)+,d7
.nregion: dbf   d7,.region
        rts

; The clip's place put back as the room is without what moves: five copies
put_back:
        movem.l d0-d7/a0-a2,-(sp)
        moveq   #0,d4
        move.w  clip_x0,d4
        moveq   #0,d5
        move.w  clip_y0,d5
        move.w  clip_x1,d6
        sub.w   d4,d6                           ; pixels across, down
        move.w  clip_y1,d7
        sub.w   d5,d7
        mulu.w  #SW,d5
        add.l   d4,d5                           ; (the first)
        lea     shade0,a0
        lea     shade,a1
        move.l  d5,d0
        move.w  #SW,d1
        move.w  d6,d2
        lsr.w   #1,d2
        move.w  d7,d3
        bsr     .copy
        tst.w   water_on
        beq.s   .dry
        move.l  d5,d0
        lea     wet0,a0
        lea     wet,a1
        bsr     .copy
.dry:   move.l  d5,d0
        add.l   d0,d0
        move.w  #SW*2,d1
        move.w  d6,d2
        lea     pic0,a0
        lea     pic,a1
        bsr     .copy
        lea     dep0,a0
        lea     dep,a1
        bsr     .copy
        lsr.w   #1,d3                           ; the 2 x 2 ones: way a long each, cube a word
        moveq   #0,d0
        move.w  clip_y0,d0
        mulu.w  #SW,d0
        add.l   d4,d0
        add.l   d4,d0
        lea     way0,a0
        lea     way,a1
        bsr     .copy
        lsr.l   #1,d0
        move.w  #SW,d1
        lsr.w   #1,d2
        lea     cube0,a0
        lea     cube,a1
        bsr     .copy
        bsr     wait_blitter
        movem.l (sp)+,d0-d7/a0-a2
        rts
; (from A0 to A1, D0 bytes in; D1 bytes a row, D2 words across, D3 rows)
.copy:  lea     BLT,a2
.busy:  btst    #0,BLT_CMD+3(a2)
        bne.s   .busy
        add.l   d0,a0
        add.l   d0,a1
        move.l  a0,BLT_SRC(a2)
        move.l  a1,BLT_DST(a2)
        moveq   #0,d4
        move.w  d1,d4
        move.l  d4,BLT_SRC_STRIDE(a2)
        move.l  d4,BLT_DST_STRIDE(a2)
        move.w  clip_x0,d4
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.w   BLT_SRC_W(a2)
        clr.w   BLT_SRC_H(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        rts

; All of A0 to A1: D0 words a row (its stride twice that), as many rows as it has
copy_all:
        movem.l d0-d2/a2,-(sp)
        lea     BLT,a2
.busy:  btst    #0,BLT_CMD+3(a2)
        bne.s   .busy
        move.l  a0,BLT_SRC(a2)
        move.l  a1,BLT_DST(a2)
        moveq   #0,d1
        move.w  d0,d1
        add.l   d1,d1
        move.l  d1,BLT_SRC_STRIDE(a2)
        move.l  d1,BLT_DST_STRIDE(a2)
        move.w  d0,BLT_W(a2)
        move.w  #SROWS,BLT_H(a2)
        clr.w   BLT_SRC_W(a2)
        clr.w   BLT_SRC_H(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        movem.l (sp)+,d0-d2/a2
        rts

wait_blitter:
        btst    #0,BLT+BLT_CMD+3
        bne.s   wait_blitter
        rts

; The clip's tiles are to be shown anew
new_tiles:
        movem.l d0-d5/a0,-(sp)
        movem.w clip_x0,d0-d3
        subq.w  #1,d2
        subq.w  #1,d3
        lsr.w   #4,d0
        lsr.w   #4,d1
        lsr.w   #4,d2
        lsr.w   #4,d3
.y:     move.w  d1,d4
        mulu.w  #TILES_X,d4
        add.w   d0,d4
        lea     tile_new,a0
        add.l   d4,a0
        move.w  d2,d5
        sub.w   d0,d5
.acr:     move.b  #1,(a0)+
        dbf     d5,.acr
        addq.w  #1,d1
        cmp.w   d3,d1
        bls.s   .y
        movem.l (sp)+,d0-d5/a0
        rts

; Object A1 (a crate, a lift) has moved: its cubes stop the light there now, and are looked at
cubes_moved:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  O_BOX(a1),d0
        beq     .done
        move.l  d0,a3
        lea     O_OLDBOX(a1),a2
        moveq   #0,d3
        bsr     fill_cubes
        move.l  (a3),(a2)
        move.l  4(a3),4(a2)
        move.l  8(a3),8(a2)
        moveq   #1,d3
        bsr     fill_cubes
        movem.w (a3),d0-d2/d4-d6                ; the columns round it, a layer more each way
        asr.w   #4,d0
        asr.w   #4,d1
        asr.w   #4,d2
        asr.w   #4,d4
        asr.w   #4,d5
        asr.w   #4,d6
        addq.w  #1,d6
        subq.w  #1,d2
        bpl.s   .floor
        moveq   #0,d2
.floor: cmp.w   #15,d6
        ble.s   .roof
        moveq   #15,d6
.roof:  moveq   #0,d7                           ; the layers' bits
.bits:  moveq   #15,d3
        sub.w   d2,d3
        bset    d3,d7
        addq.w  #1,d2
        cmp.w   d6,d2
        ble.s   .bits
        addq.w  #3,d0                           ; (one before, + 4)
        addq.w  #3,d1
        addq.w  #5,d4
        addq.w  #5,d5
.y:     move.w  d1,d3
        mulu.w  #CUBES_X,d3
        add.w   d0,d3
        lea     used,a0
        add.l   d3,a0
        add.l   d3,a0
        move.w  d0,d2
.acr:     or.w    d7,(a0)+
        addq.w  #1,d2
        cmp.w   d4,d2
        ble.s   .acr
        addq.w  #1,d1
        cmp.w   d5,d1
        ble.s   .y
.done:  movem.l (sp)+,d0-d7/a0-a3
        rts

; The room's light on object A1, for each direction: from the braziers that its middle sees
shade_object:
        movem.l d0-d7/a0-a4,-(sp)
        lea     sums,a0
        moveq   #(NORMALS/2)-1,d0
.zero:  clr.l   (a0)+
        dbf     d0,.zero
        moveq   #28,d3                          ; its middle
        moveq   #28,d4
        moveq   #28,d5
        tst.w   O_KIND(a1)
        beq.s   .big
        moveq   #0,d3
        moveq   #0,d4
.big:   move.l  O_X(a1),d0
        asr.l   #8,d0
        add.w   d3,d0
        move.l  O_Y(a1),d1
        asr.l   #8,d1
        add.w   d4,d1
        move.l  O_Z(a1),d2
        asr.l   #8,d2
        add.w   d5,d2
        bsr     cube_of
        move.w  d3,-(sp)                        ; (its cube)
        bsr     where
        asr.w   #2,d5
        move.w  (sp)+,d6
        lea     braziers,a2
        moveq   #BRAZIERS-1,d7
.one:   cmp.w   #2,Z_LIT(a2)
        blt     .next
        move.l  Z_SEEN(a2),a0
        tst.b   (a0,d6.w)
        beq     .next
        move.w  Z_SX(a2),d0
        sub.w   d3,d0
        move.w  Z_SY(a2),d1
        sub.w   d4,d1
        move.w  Z_D(a2),d2
        lsl.w   #4,d2
        sub.w   d5,d2
        fmove.w d0,fp1
        fmove.w d1,fp2
        fmove.w d2,fp3
        fmove.x fp1,fp0
        fmul.x  fp1,fp0
        fmove.x fp2,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp0
        fmove.x fp3,fp4
        fmul.x  fp3,fp4
        fadd.x  fp4,fp0
        fsqrt.x fp0,fp0                         ; how far
        fcmp.s  #250.0,fp0
        fbgt    .next
        fmove.s #1.0,fp4
        fmove.x fp0,fp5
        fmul.s  #0.00390625,fp5
        fsub.x  fp5,fp4
        fmul.x  fp4,fp4
        fmul.s  #36.0,fp4                       ; (levels x 4)
        fadd.s  #1.0,fp0
        fdiv.x  fp0,fp4
        fmul.x  fp4,fp1
        fmul.x  fp4,fp2
        fmul.x  fp4,fp3
        fmove.w fp1,d0
        fmove.w fp2,d1
        fmove.w fp3,d2
        lea     normals,a3
        lea     sums,a4
        moveq   #NORMALS-1,d5
        movem.w d3-d4,-(sp)
.dir:   move.w  (a3)+,d3
        muls.w  d0,d3
        move.w  (a3)+,d4
        muls.w  d1,d4
        add.l   d4,d3
        move.w  (a3)+,d4
        muls.w  d2,d4
        add.l   d4,d3
        addq.l  #2,a3
        ble.s   .away
        swap    d3                              ; (/ 65536: levels)
        add.w   d3,(a4)
.away:  addq.l  #2,a4
        dbf     d5,.dir
        movem.w (sp)+,d3-d4
        move.w  O_DEPTH(a1),d5
        asr.w   #2,d5
        add.w   #24,d5
.next:  lea     Z_SIZE(a2),a2
        dbf     d7,.one
        lea     sums,a4
        lea     O_SHADE(a1),a0
        moveq   #1,d2                           ; the least of it: Wick's wax glows, water glitters
        cmp.w   #OK_WICK,O_KIND(a1)
        blo.s   .least
        moveq   #4,d2
        cmp.w   #OK_WATER,O_KIND(a1)
        beq.s   .least
        moveq   #6,d2
        tst.w   out
        beq.s   .least
        moveq   #1,d2
.least: moveq   #NORMALS-1,d5
.level: move.w  (a4)+,d0
        add.w   d2,d0
        cmp.w   #7,d0
        bls.s   .top
        moveq   #7,d0
.top:   mulu.w  #LEVELS,d0
        addq.w  #1,d0
        move.b  d0,(a0)+
        dbf     d5,.level
        movem.l (sp)+,d0-d7/a0-a4
        rts

; Object A1 drawn in the clip: into the picture, its depth, the room's light on it, and for each 2 x 2 pixels where in
; the light's table and which cube
draw_piece:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  O_PIECE(a1),a5
        lea     O_SHADE(a1),a4
        moveq   #-1,d3                          ; the cube: the piece's own, and the object's
        move.w  O_CUBE(a1),d6
        move.w  O_KIND(a1),d0
        beq.s   .own
        cmp.w   #OK_WATER,d0
        beq.s   .own
        moveq   #0,d3
        moveq   #CUBE_LIT,d6                    ; Wick holds the light: nothing is between
        cmp.w   #OK_WICK,d0
        beq.s   .own
        moveq   #CUBE_DARK,d6                   ; a flame needs none
        lea     bright,a4
        cmp.w   #OK_NIGHT,d0
        bne.s   .own
        lea     dusk,a4
.own:   move.w  d3,cube_mask
        move.w  d6,cube_base
        clr.w   above_water                     ; does the water ever reach it?
        clr.w   under_water
        tst.w   water_on
        beq.s   .noneof
        move.w  water_low,d0
        cmp.w   water_high,d0
        bge.s   .stands
        move.w  water_high,d0
.stands: ext.l  d0
        lsl.l   #8,d0
        cmp.l   O_Z(a1),d0
        bgt.s   .reaches
        move.w  #1,above_water
        bra.s   .noneof
.reaches: move.w #1,under_water
.noneof:
        move.w  O_DEPTH(a1),d5
        move.l  a5,a0
        move.w  O_SX(a1),d3
        move.w  O_SY(a1),d4
        add.w   (a0)+,d3
        add.w   (a0)+,d4
        addq.l  #2,a0
        move.w  (a0)+,d7
        subq.w  #1,d7
.row:   move.w  (a0)+,d0                        ; from, how many, where
        move.w  (a0)+,d1
        move.l  (a0)+,d2
        cmp.w   clip_y0,d4
        blt     .next
        cmp.w   clip_y1,d4
        bge     .done
        add.w   d3,d0
        add.w   d0,d1                           ; its end
        cmp.w   clip_x1,d1
        ble.s   .e
        move.w  clip_x1,d1
.e:     move.w  clip_x0,d6
        sub.w   d0,d6
        ble.s   .sta
        add.w   d6,d0
        ext.l   d6
        lsl.l   #3,d6
        add.l   d6,d2
.sta:     sub.w   d0,d1
        ble     .next
        movem.l d3-d4/d7/a0,-(sp)
        lea     (a5,d2.l),a0
        subq.w  #1,d1
        move.w  d4,d2
        mulu.w  #SW,d2
        ext.l   d0
        add.l   d0,d2
        lea     shade,a3
        add.l   d2,a3
        add.l   d2,d2
        lea     dep,a1
        add.l   d2,a1
        lea     pic,a2
        add.l   d2,a2
        movem.l d0-d1/a0-a1,-(sp)
        move.w  d1,d7
        tst.w   above_water
        bne     .pxwet
.px:    move.l  (a0)+,d0                        ; colour, depth
        add.w   d5,d0
        cmp.w   (a1)+,d0
        ble.s   .behind
        move.w  d0,-2(a1)
        swap    d0
        move.w  d0,(a2)+
        move.l  (a0)+,d1                        ; cube, direction
        move.b  (a4,d1.w),(a3)+
        dbf     d7,.px
        bra.s   .full
.behind: addq.l #4,a0
        addq.l  #2,a2
        addq.l  #1,a3
        dbf     d7,.px
        bra.s   .full
.pxwet: move.w  d4,d2                           ; (the same, and that no water is over it)
        mulu.w  #SW,d2
        ext.l   d0
        add.l   d0,d2
        lea     wet,a6
        add.l   d2,a6
.pw:    move.l  (a0)+,d0
        add.w   d5,d0
        cmp.w   (a1)+,d0
        ble.s   .pbehind
        move.w  d0,-2(a1)
        swap    d0
        move.w  d0,(a2)+
        move.l  (a0)+,d1
        move.b  (a4,d1.w),(a3)+
        clr.b   (a6)+
        dbf     d7,.pw
        bra.s   .full
.pbehind: addq.l #4,a0
        addq.l  #2,a2
        addq.l  #1,a3
        addq.l  #1,a6
        dbf     d7,.pw
.full:  movem.l (sp)+,d0-d1/a0-a1
        tst.w   under_water                     ; how high each of its pixels is, for the water
        beq.s   .dry
        movem.l d0-d3/a0-a3,-(sp)
        move.w  d4,d2
        mulu.w  #SW,d2
        ext.l   d0
        add.l   d0,d2
        lea     wet,a2
        add.l   d2,a2
        lea     level_of+LEVEL_OF,a3
        move.w  d4,d3
        sub.w   #OY,d3
        muls.w  #887,d3
        asr.l   #7,d3
        sub.w   d5,d3
.wp:    move.w  2(a0),d0
        move.w  d0,d2
        add.w   d5,d2
        cmp.w   (a1)+,d2
        bne.s   .wn
        sub.w   d3,d0
        bpl.s   .wpos
        moveq   #0,d0
.wpos:  cmp.w   #LEVEL_OF,d0
        bhs.s   .whigh
        move.b  (a3,d0.w),(a2)
        bra.s   .wn
.whigh: clr.b   (a2)
.wn:    addq.l  #8,a0
        addq.l  #1,a2
        dbf     d1,.wp
        movem.l (sp)+,d0-d3/a0-a3
.dry:   cmp.w   #CUBE_DARK,cube_base            ; a flame: nothing more on any of the 2 x 2 pixels it is in
        bne.s   .lit
        move.w  d4,d2
        lsr.w   #1,d2
        mulu.w  #SW,d2
        lea     cube,a3
        add.l   d2,a3
.fl:    move.w  2(a0),d2
        add.w   d5,d2
        cmp.w   (a1)+,d2
        bne.s   .nofl
        move.w  d0,d2
        and.w   #$FFFE,d2
        move.w  #CUBE_DARK,(a3,d2.w)
.nofl:  addq.l  #8,a0
        addq.w  #1,d0
        dbf     d1,.fl
        bra     .rowdone
.lit:   btst    #0,d4                           ; every other row: the 2 x 2 ones
        bne     .rowdone
        btst    #0,d0
        beq.s   .even
        addq.w  #1,d0
        addq.l  #8,a0
        addq.l  #2,a1
        subq.w  #1,d1
        bmi     .rowdone
.even:  lsr.w   #1,d1
        move.w  d1,d7
        move.w  d4,d2                           ; (row / 2) x 320 + x / 2
        lsr.w   #1,d2
        mulu.w  #SW/2,d2
        lsr.w   #1,d0
        ext.l   d0
        add.l   d0,d2
        lea     cube,a3
        add.l   d2,a3
        add.l   d2,a3
        lsl.l   #2,d2
        lea     way,a2
        add.l   d2,a2
        move.w  cube_mask,d3
        move.w  cube_base,d6
        move.l  #$00060016,d4
.hp:    move.w  2(a0),d0
        add.w   d5,d0
        cmp.w   (a1),d0
        bne.s   .hidden
        swap    d4
        add.w   d4,d0
        and.l   #$FFE0,d0
        add.w   6(a0),d0
        lsl.l   #8,d0
        lsl.l   #5,d0
        move.l  d0,(a2)
        move.w  4(a0),d1
        and.w   d3,d1
        add.w   d6,d1
        move.w  d1,(a3)
.hidden: lea    16(a0),a0
        addq.l  #4,a1
        addq.l  #4,a2
        addq.l  #2,a3
        dbf     d7,.hp
.rowdone:
        movem.l (sp)+,d3-d4/d7/a0
.next:  addq.w  #1,d4
        dbf     d7,.row
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; Object A1, the shadow under Wick: what lies at its height within an ellipse is darker, and his own light does not
; reach it
draw_shadow:
        movem.l d0-d7/a0-a6,-(sp)
        moveq   #-8,d7
.row:   move.w  O_SY(a1),d4
        add.w   d7,d4
        cmp.w   clip_y0,d4
        blt     .next
        cmp.w   clip_y1,d4
        bge     .next
        move.w  d7,d5                           ; the depth of the floor here: 6.93 quarters more a row
        muls.w  #111,d5
        asr.l   #4,d5
        add.w   O_DEPTH(a1),d5
        move.w  d7,d0
        bpl.s   .abs
        neg.w   d0
.abs:   lea     ellipse,a0
        move.b  (a0,d0.w),d0
        ext.w   d0
        move.w  O_SX(a1),d1
        move.w  d1,d2
        sub.w   d0,d1
        add.w   d0,d2
        cmp.w   clip_x0,d1
        bge.s   .lft
        move.w  clip_x0,d1
.lft:     cmp.w   clip_x1,d2
        ble.s   .r
        move.w  clip_x1,d2
.r:     sub.w   d1,d2
        ble     .next
        subq.w  #1,d2
        move.w  d4,d3
        mulu.w  #SW,d3
        ext.l   d1
        add.l   d1,d3
        lea     shade,a3
        add.l   d3,a3
        lea     dep,a2
        add.l   d3,a2
        add.l   d3,a2
        move.w  d4,d3
        lsr.w   #1,d3
        mulu.w  #SW/2,d3
        move.w  d1,d0
        lsr.w   #1,d0
        ext.l   d0
        add.l   d0,d3
        lea     cube,a4
        add.l   d3,a4
        add.l   d3,a4
.px:    move.w  (a2)+,d0
        sub.w   d5,d0
        cmp.w   #14,d0
        bgt.s   .not
        cmp.w   #-14,d0
        blt.s   .not
        move.b  (a3),d0
        sub.b   #LEVELS*2,d0
        bcc.s   .some
        moveq   #1,d0
.some:  move.b  d0,(a3)
        move.w  d4,d0
        or.w    d1,d0
        btst    #0,d0
        bne.s   .not
        move.w  #CUBE_HALF,(a4)
.not:   addq.l  #1,a3
        btst    #0,d1
        beq.s   .odd
        addq.l  #2,a4
.odd:   addq.w  #1,d1
        dbf     d2,.px
.next:  addq.w  #1,d7
        cmp.w   #9,d7
        bne     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

; --- The light --------------------------------------------------------------------------------

; Which cubes your light reaches: for each that is seen on the screen, the cubes on the way to it. Each goes from dark
; to light, or back, in two steps, and every other row of them has its turn
see:    move.w  light_cx,d4
        sub.w   #SEE,d4
        move.w  light_cy,d5
        sub.w   #SEE,d5
        lea     paths,a5
        moveq   #15,d0                          ; (a path for each height above, below: from where cube 0's is)
        sub.w   light_cz,d0
        lsl.w   #2,d0
        add.w   d0,a5
        lea     solid,a1
        moveq   #0,d0
        move.w  light_cube,d0
        add.l   d0,a1
        lea     cube_light,a2
        lea     cube_level,a3
        lea     times_l,a0
        moveq   #SEE_N-1,d6
.row:   move.w  d6,-(sp)
        cmp.w   #CUBES_X,d5
        bhs     .norow
        move.w  d5,d0                           ; (every other row, the others the next frame)
        add.w   clock,d0
        btst    #0,d0
        beq     .norow
        move.w  d5,d7
        mulu.w  #CUBES_X,d7
        move.w  d4,d6
        moveq   #SEE_N-1,d2
.col:   cmp.w   #CUBES_X,d6
        bhs     .nocol
        move.w  d7,d3
        add.w   d6,d3
        lea     used,a6
        move.w  (a6,d3.w*2),d1
        beq     .nocol
        movem.w d2/d6,-(sp)
        move.w  d3,d6                           ; (the column)
.cube:  lea     first_bit,a4                    ; the first bit: its layer
        moveq   #0,d2
        move.w  d1,d3
        lsr.w   #8,d3
        beq.s   .upper
        move.b  (a4,d3.w),d2
        bra.s   .layer
.upper: move.b  d1,d3
        move.b  (a4,d3.w),d2
        addq.w  #8,d2
.layer: moveq   #15,d3
        sub.w   d2,d3
        bclr    d3,d1
        move.w  (a0,d2.w*2),d3
        add.w   d6,d3                           ; its number
        move.l  (a5,d2.w*4),d0
        beq.s   .far
        move.l  d0,a4
.step:  move.w  (a4)+,d0
        beq.s   .lit
        tst.b   (a1,d0.w)
        beq.s   .step
        move.b  (a3,d3.w),d0                    ; something is in the way
        beq.s   .same
        subq.b  #1,d0
        bra.s   .set
.far:   tst.b   (a3,d3.w)
        beq.s   .same
        moveq   #0,d0
        bra.s   .set
.lit:   move.b  (a3,d3.w),d0
        cmp.b   #2,d0
        beq.s   .same
        addq.b  #1,d0
.set:   move.b  d0,(a3,d3.w)
        and.w   #3,d0
        lea     how_dark,a4
        move.l  (a4,d0.w*4),(a2,d3.w*4)
.same:  tst.w   d1
        bne.s   .cube
        movem.w (sp)+,d2/d6
.nocol: lea     31*4(a5),a5
        addq.w  #1,d6
        dbf     d2,.col
        bra.s   .rowdone
.norow: lea     SEE_N*31*4(a5),a5
.rowdone:
        addq.w  #1,d5
        move.w  (sp)+,d6
        dbf     d6,.row
        rts

; The light layer: the tiles your light reaches worked out anew, those it has left or that have changed copied
shine:  move.w  light_x,d6
        move.w  light_y,d7
        lea     lit,a5
        lea     tile_has,a4
        moveq   #0,d5                           ; the row
.ty:    moveq   #0,d4
        move.w  d5,d3
        lsl.w   #4,d3
        addq.w  #8,d3
        sub.w   d7,d3
        muls.w  d3,d3                           ; how far down, squared
.tx:    tst.b   (a4)
        beq     .next
        move.w  d4,d0
        lsl.w   #4,d0
        addq.w  #8,d0
        sub.w   d6,d0
        muls.w  d0,d0
        add.l   d3,d0
        cmp.l   #(REACH+8)*(REACH+8),d0
        bhs     .out
        cmp.l   #NEAR*NEAR,d0                   ; the farther ones every other frame, in a chequer: there the
        blo.s   .now                            ; light changes slowly
        move.w  d4,d0
        add.w   d5,d0
        add.w   clock,d0
        btst    #0,d0
        beq.s   .now
        tst.b   tile_was-tile_has(a4)
        beq.s   .now
        tst.b   tile_new-tile_has(a4)
        beq     .next
.now:
        move.b  #1,tile_was-tile_has(a4)
        clr.b   tile_new-tile_has(a4)
        movem.l d3-d7/a4-a5,-(sp)
        ; where it is in all of them
        move.w  d5,d0
        mulu.w  #SW*16,d0
        move.w  d4,d1
        lsl.w   #4,d1
        ext.l   d1
        lea     shade,a6
        add.l   d0,a6
        add.l   d1,a6
        lsr.l   #1,d0                           ; 8 rows of 640 bytes
        lea     cube,a2
        add.l   d0,a2
        add.l   d1,a2
        lea     way,a0
        add.l   d0,a0
        add.l   d0,a0
        add.l   d1,a0
        add.l   d1,a0
        ; and in the light's table
        moveq   #MIDPLANE,d0
        sub.w   light_d,d0
        ext.l   d0
        lsl.l   #8,d0                           ; x 32 directions x PLANE
        lsl.l   #8,d0
        lsl.l   #2,d0
        add.l   #TABLE,d0
        move.l  d0,a1
        move.w  d5,d0
        lsl.w   #4,d0
        sub.w   d7,d0
        add.w   #REACH,d0
        asr.w   #2,d0
        muls.w  #ROWS64,d0
        add.l   d0,a1
        move.w  d4,d0
        lsl.w   #4,d0
        sub.w   d6,d0
        add.w   #REACH,d0
        asr.w   #2,d0
        add.w   d0,d0
        ext.l   d0
        add.l   d0,a1
        lea     cube_light,a3
        moveq   #0,d2
        moveq   #3,d7
.rows:
        rept    4
        LIGHT4
        endr
        lea     SW/2*4-32(a0),a0
        lea     SW/2*2-16(a2),a2
        lea     SW*2-16(a6),a6
        lea     16(a5),a5
        subq.l  #8,a1                           ; (two such rows are one of the table's)
        rept    4
        LIGHT4
        endr
        lea     SW/2*4-32(a0),a0
        lea     SW/2*2-16(a2),a2
        lea     SW*2-16(a6),a6
        lea     16(a5),a5
        lea     ROWS64-8(a1),a1
        dbf     d7,.rows
        movem.l (sp)+,d3-d7/a4-a5
        bra.s   .next
.out:   move.b  tile_was-tile_has(a4),d0
        or.b    tile_new-tile_has(a4),d0
        beq.s   .next
        clr.b   tile_was-tile_has(a4)
        clr.b   tile_new-tile_has(a4)
        move.w  d5,d0
        mulu.w  #SW*16,d0
        move.w  d4,d1
        lsl.w   #4,d1
        ext.l   d1
        lea     shade,a6
        add.l   d0,a6
        add.l   d1,a6
        move.l  a5,a0
        moveq   #15,d0
.copy:  move.l  (a6)+,(a0)+
        move.l  (a6)+,(a0)+
        move.l  (a6)+,(a0)+
        move.l  (a6)+,(a0)+
        lea     SW-16(a6),a6
        dbf     d0,.copy
.next:  lea     256(a5),a5
        addq.l  #1,a4
        addq.w  #1,d4
        cmp.w   #TILES_X,d4
        bne     .tx
        addq.w  #1,d5
        cmp.w   #TILES_Y,d5
        bne     .ty
        rts

; The tiles with nothing in them: the picture there is seen as it is
blank_tiles:
        lea     tile_has,a0
        lea     lit,a1
        move.w  #TILES_N-1,d7
        moveq   #-1,d0
.one:   tst.b   (a0)+
        bne.s   .not
        moveq   #63,d1
        move.l  a1,a2
.fill:  move.l  d0,(a2)+
        dbf     d1,.fill
.not:   lea     256(a1),a1
        dbf     d7,.one
        rts

; --- Worked out as it starts --------------------------------------------------------------------

; paths: for each cube near the light, those between: words from the light's own cube, then 0
make_paths:
        lea     first_bit+1,a0                  ; the highest bit of a byte: 0 for 128 and more … 7 for 1
        moveq   #1,d0
.bits:  moveq   #7,d1
        move.w  d0,d2
.bit:   lsr.w   #1,d2
        beq.s   .top
        subq.w  #1,d1
        bra.s   .bit
.top:   move.b  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        bne.s   .bits
        lea     times_l,a0
        lea     times_x,a1
        moveq   #0,d0
        moveq   #0,d1
        moveq   #CUBES_X-1,d7
.times: move.w  d0,(a0)+
        move.w  d1,(a1)+
        add.w   #CUBES_L,d0
        add.w   #CUBES_X,d1
        dbf     d7,.times
        lea     paths,a0
        lea     path_words,a1
        moveq   #-SEE,d5
.y:     moveq   #-SEE,d4
.acr:     moveq   #-15,d6
.z:     move.w  d4,d0                           ; within reach?
        muls.w  d0,d0
        move.w  d5,d1
        muls.w  d1,d1
        add.l   d1,d0
        move.w  d6,d1
        muls.w  d1,d1
        add.l   d1,d0
        clr.l   (a0)+
        cmp.l   #(SEE*SEE)+4,d0
        bgt.s   .next
        move.l  a1,-4(a0)
        move.w  d4,d0                           ; the steps: the most of the three
        bpl.s   .a
        neg.w   d0
.a:     move.w  d5,d1
        bpl.s   .bbb
        neg.w   d1
.bbb:     cmp.w   d0,d1
        ble.s   .c
        move.w  d1,d0
.c:     move.w  d6,d1
        bpl.s   .dwn
        neg.w   d1
.dwn:     cmp.w   d0,d1
        ble.s   .e
        move.w  d1,d0
.e:     cmp.w   #2,d0
        blt.s   .end
        move.w  d0,d7
        moveq   #1,d3
.step:  move.w  d6,d1                           ; the cube a step on, the nearest
        bsr.s   .part
        muls.w  #CUBES_L,d1
        move.l  d1,d2
        move.w  d5,d1
        bsr.s   .part
        muls.w  #CUBES_X,d1
        add.l   d1,d2
        move.w  d4,d1
        bsr.s   .part
        ext.l   d1
        add.l   d1,d2
        beq.s   .own
        move.w  d2,(a1)+
.own:   addq.w  #1,d3
        cmp.w   d7,d3
        blt.s   .step
.end:   clr.w   (a1)+
.next:  addq.w  #1,d6
        cmp.w   #16,d6
        bne.s   .z
        addq.w  #1,d4
        cmp.w   #SEE+1,d4
        bne     .acr
        addq.w  #1,d5
        cmp.w   #SEE+1,d5
        bne     .y
        rts
; (D1 x D3 / D7, the nearest whole number)
.part:  muls.w  d3,d1
        add.l   d1,d1
        bmi.s   .neg
        add.w   d7,d1
        ext.l   d1
        divs.w  d7,d1
        asr.w   #1,d1
        rts
.neg:   sub.w   d7,d1
        ext.l   d1
        divs.w  d7,d1
        neg.w   d1
        asr.w   #1,d1
        neg.w   d1
        rts

; The blitter clears one of the light's two tables, from D0
clear_table:
        bsr     wait_blitter
        lea     BLT,a2
        move.l  d0,BLT_DST(a2)
        move.l  #2048,BLT_DST_STRIDE(a2)
        move.w  #1024,BLT_W(a2)
        move.w  #PLANES*NORMALS*4,BLT_H(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        clr.l   BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        rts

; TABLE and HALF: for a pixel so many eights nearer or farther than the light (44), facing so (32), so many fours to
; its side and below it (64 x 64): its level, 0 – 23
make_light:
        ; how strong it is by the distance squared, over the distance: (1 - (l / 128)²) ^ 1.25 x 27 / l, x 16384
        lea     strength,a0
        moveq   #0,d0
.str:   fmove.l d0,fp0
        fmove.x fp0,fp1
        fmul.s  #-0.00006103515625,fp1
        fadd.s  #1.0,fp1
        fble    .none
        fmove.x fp1,fp2
        fsqrt.x fp2,fp2
        fsqrt.x fp2,fp2
        fmul.x  fp2,fp1
        fmul.s  #442368.0,fp1
        fadd.s  #1.0,fp0
        fsqrt.x fp0,fp0
        fdiv.x  fp0,fp1
        fmove.l fp1,d1
        cmp.l   #65535,d1
        bls.s   .fits
        move.l  #65535,d1
.fits:  move.w  d1,(a0)+
        bra.s   .nstr
.none:  clr.w   (a0)+
.nstr:  addq.l  #1,d0
        cmp.l   #16384,d0
        bne.s   .str
        bsr     wait_blitter                    ; (the table is cleared)
        moveq   #0,d5                           ; the plane
.plane: move.w  d5,d6
        sub.w   #MIDPLANE,d6
        lsl.w   #3,d6
        addq.w  #4,d6
        neg.w   d6                              ; from the pixel to the light, in depth
        ; the rows of it the light reaches, and its strength there
        lea     spans,a0
        lea     strong,a1
        lea     strength,a2
        moveq   #0,d4
.srow:  move.w  d4,d0
        sub.w   #32,d0
        lsl.w   #2,d0
        addq.w  #2,d0
        muls.w  d0,d0
        move.w  d6,d1
        muls.w  d1,d1
        add.l   d1,d0
        move.w  #64,(a0)+                       ; (from, how many)
        clr.w   (a0)+
        moveq   #0,d3
.scol:  move.w  d3,d1
        sub.w   #32,d1
        lsl.w   #2,d1
        addq.w  #2,d1
        muls.w  d1,d1
        add.l   d0,d1
        cmp.l   #16384,d1
        bhs.s   .outside
        tst.w   -2(a0)
        bne.s   .more
        move.w  d3,-4(a0)
.more:  addq.w  #1,-2(a0)
        move.w  (a2,d1.l*2),(a1)+
        bra.s   .sn
.outside: clr.w (a1)+
.sn:    addq.w  #1,d3
        cmp.w   #64,d3
        bne.s   .scol
        addq.w  #1,d4
        cmp.w   #64,d4
        bne.s   .srow
        ; each direction
        moveq   #0,d4
.dir:   lea     normals,a3
        move.w  d4,d0
        lsl.w   #3,d0
        add.w   d0,a3
        moveq   #0,d0
        move.w  d5,d0
        lsl.w   #5,d0
        add.w   d4,d0
        lsl.l   #8,d0
        lsl.l   #5,d0
        add.l   #TABLE,d0
        move.l  d0,a4
        lea     spans,a5
        lea     strong,a6
        moveq   #0,d7
.lrow:  move.w  (a5)+,d0
        move.w  (a5)+,d1
        beq     .lnext
        movem.l d4-d7/a4-a6,-(sp)
        move.w  d7,d2                           ; towards the light at its first: (right, down, near) x that
        sub.w   #32,d2
        lsl.w   #2,d2
        addq.w  #2,d2
        neg.w   d2
        muls.w  2(a3),d2
        muls.w  4(a3),d6
        add.l   d6,d2
        move.w  d0,d3
        sub.w   #32,d3
        lsl.w   #2,d3
        addq.w  #2,d3
        neg.w   d3
        muls.w  (a3),d3
        add.l   d2,d3
        move.w  (a3),d6                         ; and less a place on
        ext.l   d6
        lsl.l   #2,d6
        move.w  d0,d2
        add.w   d2,d2
        add.w   d2,a4
        add.w   d2,a6
        move.w  d7,d2
        lsl.w   #7,d2
        ext.l   d2
        add.l   d2,a4
        add.l   d2,a6
        move.l  a4,a5
        add.l   #HALF,a5
        lea     twice,a0
        lea     twice_half,a1
        subq.w  #1,d1
        moveq   #0,d5
        move.w  #(LEVELS-1)*2,d7
.lpx:   move.l  d3,d0
        ble.s   .away
        asr.l   #8,d0
        asr.l   #6,d0
        mulu.w  (a6)+,d0
        moveq   #14,d2
        lsr.l   d2,d0                           ; its level
        cmp.w   #LEVELS-1,d0
        bls.s   .lev
        moveq   #LEVELS-1,d0
.lev:   move.w  (a0,d0.w*2),(a4)+
        move.w  (a1,d0.w*2),(a5)+
        sub.l   d6,d3
        dbf     d1,.lpx
        bra.s   .ldone
.away:  addq.l  #2,a6
        addq.l  #2,a4
        addq.l  #2,a5
        sub.l   d6,d3
        dbf     d1,.lpx
.ldone: movem.l (sp)+,d4-d7/a4-a6
.lnext: addq.w  #1,d7
        cmp.w   #64,d7
        bne     .lrow
        addq.w  #1,d4
        cmp.w   #NORMALS,d4
        bne     .dir
        addq.w  #1,d5
        cmp.w   #PLANES,d5
        bne     .plane
        rts

; The darkness's colours, sixteen moments of the flames' flicker: for each of the room's 8 levels each of your 24
make_palettes:                                  ; (to A0, the room's light from light_from)
        lea     flicker,a1
        moveq   #15,d7
.moment: move.w (a1)+,d5                        ; the braziers' strength, yours, of 256
        move.w  (a1)+,d6
        move.l  light_from,a2
        moveq   #7,d4
.level: moveq   #0,d3
.your:  movem.l d4/d7,-(sp)
        lea     your_light,a3
        lea     mixed,a4
        moveq   #2,d7
.part:  move.w  (a2)+,d0
        cmp.w   #3,d4                           ; (the darker ones are the night's: they do not flicker)
        bgt.s   .steady
        mulu.w  d5,d0
        lsr.l   #8,d0
.steady: move.w (a3)+,d1
        mulu.w  d3,d1
        divu.w  #LEVELS-1,d1
        mulu.w  d6,d1
        lsr.l   #8,d1
        add.w   d1,d0
        move.w  d0,(a4)+
        dbf     d7,.part
        subq.l  #6,a2
        move.w  mixed,d0                        ; too much of it: all three less, so that it keeps its hue
        cmp.w   mixed+2,d0
        bhs.s   .red
        move.w  mixed+2,d0
.red:   cmp.w   #255,d0
        bls.s   .fits
        lea     mixed,a4
        moveq   #2,d7
.less:  move.w  (a4),d1
        mulu.w  #255,d1
        divu.w  d0,d1
        move.w  d1,(a4)+
        dbf     d7,.less
.fits:
        ; what passes of the picture: between the least of the three and the most; the rest a haze of the light's colour
        movem.w mixed,d0-d2
        move.w  d0,d4
        cmp.w   d1,d4
        bhs.s   .m1
        move.w  d1,d4
.m1:    cmp.w   d2,d4
        bhs.s   .m2
        move.w  d2,d4
.m2:    move.w  d0,d7
        cmp.w   d1,d7
        bls.s   .l1
        move.w  d1,d7
.l1:    cmp.w   d2,d7
        bls.s   .l2
        move.w  d2,d7
.l2:    mulu.w  #3,d4
        mulu.w  #5,d7
        add.w   d7,d4
        lsr.w   #3,d4
        move.w  #255,d7
        sub.w   d4,d7                           ; the darkness's own cover
        swap    d3
        clr.w   d3
        bsr.s   .haze                           ; red, green, blue
        move.w  d1,d0
        bsr.s   .haze
        move.w  d2,d0
        bsr.s   .haze
        move.l  d3,d0                           ; (the count is in its upper word: put back)
        moveq   #0,d1
        move.b  hazes,d1
        move.w  d7,d0
        and.l   #$FF,d0
        lsl.l   #8,d0
        move.b  hazes,d0
        lsl.l   #8,d0
        move.b  hazes+1,d0
        lsl.l   #8,d0
        move.b  hazes+2,d0
        move.l  d0,(a0)+
        swap    d3
        movem.l (sp)+,d4/d7
        addq.w  #1,d3
        cmp.w   #LEVELS,d3
        bne     .your
        addq.l  #6,a2
        dbf     d4,.level
        dbf     d7,.moment
        rts
; (part D0 more than D4: in the haze, over its cover D7 → hazes at D3.w, D3.w on)
.haze:  movem.l d1-d2/a1,-(sp)
        sub.w   d4,d0
        bpl.s   .has
        moveq   #0,d0
.has:   mulu.w  #150,d0
        tst.w   d7
        beq.s   .none
        divu.w  d7,d0
        cmp.w   #255,d0
        bls.s   .ok
        move.w  #255,d0
        bra.s   .ok
.none:  moveq   #0,d0
.ok:    lea     hazes,a1
        move.b  d0,(a1,d3.w)
        addq.w  #1,d3
        movem.l (sp)+,d1-d2/a1
        rts

; The sprites' colours: the glow's, the dust's, the sparks'; and one that is not there (255)
fixed_colours:
        lea     VID+VID_PALETTE,a0
        move.w  #255,d0
.none:  clr.l   (a0)+
        dbf     d0,.none
        lea     VID+VID_PALETTE+(192*4),a0
        moveq   #0,d0
.glow:  move.w  d0,d1
        mulu.w  #6,d1
        swap    d1
        lsl.l   #8,d1
        or.l    #$00FFB050,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #16,d0
        bne.s   .glow
        move.l  #$C0FFE8B8,(a0)+                ; 208 dust
        move.l  #$60FFD090,(a0)+
        move.l  #$FFFFF6D0,(a0)+                ; 210 sparks
        move.l  #$FFFFC040,(a0)+
        move.l  #$FFFF7818,(a0)+
        move.l  #$F0F2F8FF,(a0)+                ; 213 snow
        move.l  #$98D8E8FF,(a0)+
        move.l  #$48B0D0FF,(a0)+
        move.l  #$E0B0E0FF,(a0)+                ; 216 water
        move.l  #$9070A8E8,(a0)+
        move.l  #$58B8B0C0,(a0)+                ; 218 smoke
        move.l  #$30908898,(a0)+
        rts

; Each frame: the darkness's colours for this moment, all the darker in and out of a room
colours:
        move.w  fading,d0
        beq.s   .held
        add.w   d0,fade
        bne.s   .held
        clr.w   fading
.held:  move.w  clock,d0
        lsr.w   #2,d0
        and.w   #31,d0
        lea     flicker_way,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        mulu.w  #LEVELS*8*4,d1
        lea     palettes,a0
        add.l   d1,a0
        move.w  dawn,d2                         ; the keep on its way to be awake: between two sets of colours
        beq.s   .night
        lea     palettes_awake-palettes(a0),a1
        tst.w   outdoors                        ; (up on the tower it is the sun)
        beq.s   .roofed
        lea     palettes_dawn-palettes(a0),a1
.roofed:
        cmp.w   #DAWN,d2
        blo.s   .between
        move.l  a1,a0
        bra.s   .night
.between:
        ext.l   d2
        moveq   #DAWN,d3
        sub.l   d2,d3
        move.l  #$00FF00FF,d6                   ; (two parts at a time)
        lea     palette_mixed,a2
        move.w  #(LEVELS*8)-1,d7
.mix:   move.l  (a0)+,d0
        move.l  (a1)+,d1
        move.l  d0,d4
        and.l   d6,d4
        mulu.l  d3,d4
        move.l  d1,d5
        and.l   d6,d5
        mulu.l  d2,d5
        add.l   d5,d4
        lsr.l   #5,d4
        and.l   d6,d4
        lsr.l   #8,d0
        and.l   d6,d0
        mulu.l  d3,d0
        lsr.l   #8,d1
        and.l   d6,d1
        mulu.l  d2,d1
        add.l   d1,d0
        lsr.l   #5,d0
        and.l   d6,d0
        lsl.l   #8,d0
        or.l    d4,d0
        move.l  d0,(a2)+
        dbf     d7,.mix
        lea     palette_mixed,a0
.night: move.w  #FLAME,d0                       ; a weaker flame: so many of your light's levels less, all over
        sub.w   flame_shown,d0
        mulu.w  #13,d0
        lsr.w   #8,d0
        move.w  out,d1
        lsr.w   #1,d1
        add.w   d1,d0
        tst.w   away                            ; (or not here at all)
        beq.s   .he_is
        moveq   #LEVELS-1,d0
.he_is: tst.w   d0
        beq.s   .strong
        cmp.w   #LEVELS-1,d0
        bls.s   .some
        moveq   #LEVELS-1,d0
.some:  lea     weaker,a1
        moveq   #7,d2
.level: moveq   #0,d1
        sub.w   d0,d1                           ; (from none, that many times)
        moveq   #LEVELS-1,d3
.your:  move.w  d1,d4
        bpl.s   .has
        moveq   #0,d4
.has:   move.l  (a0,d4.w*4),(a1)+
        addq.w  #1,d1
        dbf     d3,.your
        lea     LEVELS*4(a0),a0
        dbf     d2,.level
        lea     weaker,a0
.strong: lea    VID+VID_PALETTE+4,a1
        move.w  fade,d2
        move.w  d2,d0                           ; what shines by itself fades too
        lsl.w   #4,d0
        cmp.w   #255,d0
        bls.s   .fades
        move.w  #255,d0
.fades: ror.l   #8,d0
        and.l   #$FF000000,d0
        move.l  d0,VID+VID_PALETTE+(AS_IT_IS*4)
        bsr     water_colours
        bsr     veil
        tst.w   d2
        bne.s   .dark
        moveq   #(LEVELS*8/8)-1,d0
.eight: rept    8
        move.l  (a0)+,(a1)+
        endr
        dbf     d0,.eight
        rts
.dark:  moveq   #16,d3
        sub.w   d2,d3
        move.w  #(LEVELS*8)-1,d7
.one:   move.b  (a0)+,d0                        ; its cover: up to all
        and.w   #255,d0
        move.w  #255,d1
        sub.w   d0,d1
        mulu.w  d2,d1
        lsr.w   #4,d1
        add.w   d1,d0
        moveq   #2,d6
.part:  lsl.l   #8,d0
        moveq   #0,d1
        move.b  (a0)+,d1
        mulu.w  d3,d1
        lsr.w   #4,d1
        move.b  d1,d0
        dbf     d6,.part
        move.l  d0,(a1)+
        dbf     d7,.one
        rts

; --- Sprites: the glow round his flame, dust in the light, sparks ----------------------------------

DUST            equ     60
SPARKS          equ     24
SPR_GLOW        equ     0
SPR_DUST        equ     1
SPR_SPARKS      equ     (SPR_DUST+DUST)
FLAKES          equ     40
GLINTS          equ     35                      ; (lights seen in the water)
SPRITES         equ     (1+DUST+SPARKS+FLAKES+GLINTS)
; What flies off something
P_LIFE          equ     16                      ; W  (after its place and its way, 16.16)
P_WHAT          equ     18                      ; W  BURST_…
BURST_FIRE      equ     0
BURST_WATER     equ     1
BURST_SMOKE     equ     2
; A flake of snow in the draught
F_X             equ     0                       ; L  units, 24.8
F_Y             equ     4
F_Z             equ     8
F_SPEED         equ     12                      ; W
F_ON            equ     14                      ; W
dust:   lea     VID+VID_SPRITE,a0
        tst.w   fade
        beq.s   .on
        move.w  #SPRITES-1,d0                   ; (in the dark none)
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        rts
.on:    ; is his flame hidden behind something?
        move.w  light_x,d2
        move.w  light_y,d3
        move.w  d3,d0
        mulu.w  #SW,d0
        move.w  d2,d1
        ext.l   d1
        add.l   d1,d0
        lea     dep0,a1
        move.w  (a1,d0.l*2),d0
        move.w  light_d,d1
        lsl.w   #5,d1
        add.w   #40,d1
        move.w  glow_strength,d4
        cmp.w   d1,d0
        ble.s   .seen
        subq.w  #8,d4
        cmp.w   #60,d4
        bge.s   .glow
        moveq   #60,d4
        bra.s   .glow
.seen:  addq.w  #8,d4
        cmp.w   #200,d4
        ble.s   .glow
        move.w  #200,d4
.glow:  move.w  d4,glow_strength
        move.w  clock,d0
        lsr.w   #2,d0
        and.w   #31,d0
        lea     flicker_way,a1
        moveq   #0,d1
        move.b  (a1,d0.w),d1
        add.w   d1,d4
        mulu.w  flame_shown,d4
        lsr.l   #8,d4
        tst.w   away
        beq.s   .he_is
        moveq   #0,d4
.he_is: move.w  #255,d0
        sub.w   d4,d0
        move.w  d0,SPR_ALPHA(a0)
        sub.w   #32,d2
        sub.w   #32,d3
        swap    d2
        clr.w   d2
        swap    d3
        clr.w   d3
        move.l  d2,SPR_X(a0)
        move.l  d3,SPR_Y(a0)
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.l  #$2C000,SPR_SCALEX(a0)
        move.l  #$2C000,SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        ; the dust: seen the better the nearer his light it is
        lea     motes,a1
        moveq   #DUST-1,d7
.mote:  tst.w   (a1)                            ; (not yet anywhere)
        bne.s   .moves
        bsr     random
        and.l   #$FFFFFF,d0
        divu.w  #41000,d0
        add.w   #112,d0
        move.w  d0,(a1)
        bsr     random
        and.l   #$FFFFFF,d0
        divu.w  #64000,d0
        add.w   #60,d0
        move.w  d0,4(a1)
        bsr     random
        and.l   #$3FFF,d0
        sub.l   #$2000,d0
        move.l  d0,8(a1)
        bsr     random
        and.l   #$1FFF,d0
        neg.l   d0
        move.l  d0,12(a1)
.moves: move.l  8(a1),d0
        add.l   d0,(a1)
        move.l  12(a1),d0
        add.l   d0,4(a1)
        cmp.w   #40,4(a1)
        bge.s   .in
        clr.w   (a1)
.in:    move.w  (a1),d0
        sub.w   light_x,d0
        muls.w  d0,d0
        move.w  4(a1),d1
        sub.w   light_y,d1
        muls.w  d1,d1
        add.l   d1,d0
        cmp.l   #9000,d0
        bhs.s   .unseen
        divu.w  #46,d0
        add.w   #60,d0
        move.w  d0,SPR_ALPHA(a0)
        move.l  (a1),SPR_X(a0)
        move.l  4(a1),SPR_Y(a0)
        move.l  #mote,SPR_IMAGE(a0)
        move.w  #2,SPR_W(a0)
        move.w  #2,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        bra.s   .nm
.unseen: clr.w  SPR_CTRL(a0)
.nm:    lea     16(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.mote
        lea     sparks_at,a1
        moveq   #SPARKS-1,d7
.spark: move.w  P_LIFE(a1),d0
        beq     .gone
        subq.w  #1,P_LIFE(a1)
        move.w  P_WHAT(a1),d3
        mulu.w  #12,d3
        lea     bursts,a3
        add.l   d3,a3
        move.l  8(a1),d1
        add.l   d1,(a1)
        move.l  12(a1),d1
        add.l   d1,4(a1)
        move.l  (a3)+,d1                        ; what pulls it down, its picture
        add.l   d1,12(a1)
        move.l  (a1),SPR_X(a0)
        move.l  4(a1),SPR_Y(a0)
        move.l  (a3)+,SPR_IMAGE(a0)
        move.w  (a3),SPR_W(a0)
        move.w  (a3),SPR_H(a0)
        moveq   #0,d1
        cmp.w   #20,d0
        bhi.s   .full
        moveq   #20,d1
        sub.w   d0,d1
        mulu.w  #12,d1
.full:  move.w  d1,SPR_ALPHA(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        bra.s   .ns
.gone:  clr.w   SPR_CTRL(a0)
.ns:    lea     20(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.spark

; The snow a draught brings: each flake in the room's own three ways, till something stops it; behind what is nearer
; it is not seen
        lea     flakes_at,a1
        moveq   #FLAKES-1,d7
.flake: tst.w   F_ON(a1)
        bne     .flies
        tst.w   wind_kind
        beq     .none
        bsr     random
        lsr.l   #7,d0
        and.w   #4095,d0
        cmp.w   wind,d0                         ; (the harder it blows the more of them)
        bhs     .none
        move.w  #1,F_ON(a1)
        bsr     random
        move.l  d0,d1
        and.w   #511,d1
        add.w   #900,d1
        move.w  d1,F_SPEED(a1)
        tst.w   storm
        beq.s   .window
        lsr.l   #8,d0                           ; right over the tower, as low as he is
        and.l   #255,d0
        add.w   #128,d0
        lsl.l   #8,d0
        move.l  d0,F_Y(a1)
        move.l  #(90<<8),F_X(a1)
        moveq   #7,d0
        and.w   d7,d0
        mulu.w  #5*256,d0
        add.l   #20*256,d0
        move.l  d0,F_Z(a1)
        bra     .flies
.window:
        lsr.l   #8,d0
        moveq   #31,d1
        and.w   d0,d1
        sub.w   #16,d1
        add.w   wind_at,d1
        ext.l   d1
        lsl.l   #8,d1
        move.w  d0,d2
        lsr.w   #5,d0
        and.l   #31,d0
        add.w   #62,d0
        lsl.l   #8,d0
        move.l  d0,F_Z(a1)
        cmp.w   #1,wind_kind
        bne.s   .fromr
        move.l  #(4<<8),F_X(a1)
        move.l  d1,F_Y(a1)
        bra.s   .flies
.fromr: move.l  d1,F_X(a1)
        move.l  #(4<<8),F_Y(a1)
.flies: moveq   #0,d0
        move.w  F_SPEED(a1),d0
        cmp.w   #1,wind_kind
        bne.s   .alongy
        add.l   d0,F_X(a1)
        bra.s   .gone_on
.alongy: add.l  d0,F_Y(a1)
.gone_on: moveq #7,d0                           ; (each has its own height to come down to)
        and.w   d7,d0
        mulu.w  #5*256,d0
        add.l   #12*256,d0
        sub.l   F_Z(a1),d0
        asr.l   #4,d0
        add.l   d0,F_Z(a1)
        move.w  F_X+1(a1),d0
        move.w  F_Y+1(a1),d1
        move.w  F_Z+1(a1),d2
        cmp.w   #ROOM-2,d0
        bge.s   .lands
        cmp.w   #ROOM-2,d1
        bge.s   .lands
        bsr     cube_of
        lea     solid,a3
        tst.b   (a3,d3.w)
        beq.s   .shown
.lands: clr.w   F_ON(a1)
        bra.s   .none
.shown: bsr     where
        cmp.w   #SW-8,d3
        bhs.s   .none
        cmp.w   #SH-4,d4
        bhs.s   .none
        move.w  d4,d0
        mulu.w  #SW,d0
        ext.l   d3
        add.l   d3,d0
        lea     dep,a3
        cmp.w   (a3,d0.l*2),d5
        blt.s   .none
        swap    d3
        clr.w   d3
        swap    d4
        clr.w   d4
        move.l  d3,SPR_X(a0)
        move.l  d4,SPR_Y(a0)
        move.l  #streak,SPR_IMAGE(a0)
        move.w  #8,SPR_W(a0)
        move.w  #4,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  d7,d0
        and.w   #3,d0
        mulu.w  #34,d0
        move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),d0
        cmp.w   #1,wind_kind
        beq.s   .right
        or.w    #SPR_FLIPX,d0
.right: move.w  d0,SPR_CTRL(a0)
        bra.s   .nf
.none:  clr.w   SPR_CTRL(a0)
.nf:    lea     16(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.flake
        bsr     glints
        bra     sky_sprites

; D3 of BURST_… D0 fly from D1, D2 on the screen
burst:  movem.l d0-d7/a0,-(sp)
        move.w  d1,d4
        move.w  d2,d5
        move.w  d0,d6
        lea     sparks_at,a0
        moveq   #SPARKS-1,d7
.one:   tst.w   P_LIFE(a0)
        bne.s   .next
        move.w  d4,(a0)
        clr.w   2(a0)
        move.w  d5,4(a0)
        clr.w   6(a0)
        move.w  d6,P_WHAT(a0)
        bsr     random
        move.l  d0,d1
        and.l   #$1FFFF,d0
        sub.l   #$10000,d0
        rol.l   #8,d1
        and.l   #$FFFF,d1
        neg.l   d1
        sub.l   #$8000,d1
        cmp.w   #BURST_SMOKE,d6
        bne.s   .fast
        asr.l   #2,d0
        asr.l   #1,d1
.fast:  move.l  d0,8(a0)
        move.l  d1,12(a0)
        bsr     random
        and.w   #15,d0
        add.w   #18,d0
        cmp.w   #BURST_SMOKE,d6
        bne.s   .short
        add.w   d0,d0
.short: move.w  d0,P_LIFE(a0)
        subq.w  #1,d3
        ble.s   .done
.next:  lea     20(a0),a0
        dbf     d7,.one
.done:  movem.l (sp)+,d0-d7/a0
        rts

; Sparks fly from brazier A1
sparks: movem.l d0-d3/d7/a0,-(sp)
        lea     sparks_at,a0
        moveq   #SPARKS-1,d7
.one:   move.w  Z_SX(a1),(a0)
        clr.w   2(a0)
        move.w  Z_SY(a1),4(a0)
        clr.w   6(a0)
        bsr     random
        and.l   #$3FFFF,d0
        sub.l   #$20000,d0
        move.l  d0,8(a0)
        bsr     random
        and.l   #$2FFFF,d0
        neg.l   d0
        sub.l   #$8000,d0
        move.l  d0,12(a0)
        bsr     random
        and.w   #31,d0
        add.w   #24,d0
        move.w  d0,P_LIFE(a0)
        clr.w   P_WHAT(a0)
        lea     20(a0),a0
        dbf     d7,.one
        movem.l (sp)+,d0-d3/d7/a0
        rts

; → D0 = a random number (D1, D2 changed)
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

; --- Words ---------------------------------------------------------------------------------------------

; In the corners, where the room is not: the room's name and how many braziers burn; on the title what to press
write_texts:
        movem.l d0-d7/a0-a6,-(sp)
        tst.w   outdoors
        beq.s   .inside
        bsr     tower_words
        movem.l (sp)+,d0-d7/a0-a6
        rts
.inside:
        lea     pic+(8*SW*2)+(12*2),a0          ; the corners cleared
        bsr     .wipe
        lea     pic+(326*SW*2)+(12*2),a0
        bsr     .wipe
        lea     pic+(326*SW*2)+(420*2),a0
        bsr     .wipe
        tst.w   on_title
        bne     .title
        tst.w   on_stairs
        bne.s   .stairs
        move.l  room_name,a0
        move.w  #14,d1
        move.w  #8,d2
        move.w  #$DE98,d3
        bsr     say
        bsr     count_fires                     ; how many burn
        lea     txt_lit,a0
        add.b   #'0',d1
        move.b  d1,(a0)
        move.l  floor_at,a1
        move.w  FL_FIRES(a1),d1
        add.b   #'0',d1
        move.b  d1,5(a0)
        tst.w   awake
        beq.s   .some
        lea     txt_awake,a0
.some:  move.w  #14,d1
        move.w  #330,d2
        move.w  #$FD8A,d3
        bsr     say
        bra     .done
.stairs: move.l floor_at,a0                     ; between two floors: the one he leaves, how long it took, how often he
        move.l  FL_NAME(a0),a0                  ; went out
        move.w  #14,d1
        move.w  #8,d2
        move.w  #$DE98,d3
        bsr     say
        move.l  floor_time,d0
        move.w  outs,d1
        bsr     time_words
.outs:  tst.w   stairs_end                      ; (and no more floors: what then)
        beq.s   .told
        movem.l a0-a1,-(sp)
        bsr     next_floor
        movem.l (sp)+,a0-a1
        bne.s   .told
        lea     txt_more,a0
        lea     txt_press,a1
.told:  move.w  #14,d1
        move.w  #330,d2
        move.w  #$BDB6,d3
        bsr     say
        move.l  a1,a0
        move.w  #470,d1
        move.w  #$FD8A,d3
        bsr     say
        bra.s   .done
.title: lea     txt_last,a0
        move.w  #14,d1
        move.w  #330,d2
        move.w  #$BDB6,d3
        bsr     say
        lea     txt_press,a0
        move.w  #470,d1
        move.w  #330,d2
        move.w  #$FD8A,d3
        bsr     say
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts
.wipe:  moveq   #23,d0
.w1:    moveq   #(208/2)-1,d1
        move.l  a0,a1
.w2:    clr.l   (a1)+
        dbf     d1,.w2
        lea     SW*2(a0),a0
        dbf     d0,.w1
        rts

; D0 frames, D1 times out → A0, A1 = the words for them. Changes D0, D1
time_words:
        divu.l  #60,d0
        divu.w  #60,d0                          ; seconds : minutes
        lea     txt_time,a0
        lea     7(a0),a1
        cmp.w   #99,d0
        bls.s   .short
        move.w  #99,d0
.short: move.w  d0,-(sp)
        swap    d0
        move.w  d0,-(sp)
        move.w  2(sp),d0
        bsr.s   .number
        move.b  #':',(a1)+
        move.w  (sp)+,d0
        add.w   #100,d0                         ; (two figures of it always)
        bsr.s   .two
        clr.b   (a1)
        addq.l  #2,sp
        lea     txt_never,a1
        tst.w   d1
        beq.s   .done
        lea     txt_once,a1
        cmp.w   #1,d1
        beq.s   .done
        lea     txt_outs+4,a1
        move.w  d1,d0
        cmp.w   #99,d0
        bls.s   .few
        move.w  #99,d0
.few:   bsr.s   .number
        move.l  a0,-(sp)
        lea     txt_times,a0
.times: move.b  (a0)+,(a1)+
        bne.s   .times
        move.l  (sp)+,a0
        lea     txt_outs,a1
.done:  rts
.number: cmp.w  #10,d0
        blo.s   .one
.two:   and.l   #$FFFF,d0
        divu.w  #10,d0
        swap    d0
        move.w  d0,-(sp)
        swap    d0
        and.l   #$FFFF,d0
        divu.w  #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        move.w  (sp)+,d0
.one:   add.b   #'0',d0
        move.b  d0,(a1)+
        rts

; Text A0 at D1, D2 in colour D3, twice the size of the ROM's letters
say:    movem.l d0-d7/a0-a4,-(sp)
        movem.l d1-d3/a0,-(sp)
        lea     canvas,a0
        moveq   #0,d0
        move.w  #(200*12/4)-1,d1
.clear: move.l  d0,(a0)+
        dbf     d1,.clear
        lea     canvas,a0
        move.l  #200,d1
        move.l  #200,d2
        moveq   #12,d3
        rom     ROM_GFXCANVAS
        move.l  12(sp),a0
        moveq   #0,d1
        moveq   #1,d2
        moveq   #1,d3
        moveq   #1,d4                           ; (bold)
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d3/a0
        mulu.w  #SW,d2
        ext.l   d1
        add.l   d1,d2
        add.l   d2,d2
        lea     pic,a1
        add.l   d2,a1
        lea     canvas,a0
        moveq   #11,d7
.row:   move.w  #139,d6
        move.l  a1,a2
.px:    tst.b   (a0)+
        beq.s   .not
        move.w  d3,(a2)
        move.w  d3,2(a2)
        move.w  d3,SW*2(a2)
        move.w  d3,SW*2+2(a2)
.not:   addq.l  #4,a2
        dbf     d6,.px
        lea     60(a0),a0
        lea     SW*4(a1),a1
        dbf     d7,.row
        movem.l (sp)+,d0-d7/a0-a4
        rts

; --- Water -------------------------------------------------------------------------------------------
;
; Tile layer 1, between the picture and the light: each pixel of it is a number for how high in the room it is, worked out
; once from its depth (22 heights, 4 units each; the floor has 12 numbers instead, the moments of a wave going over it).
; Which of them are under the surface is up to the palette, so that the water rises and falls, with foam where it meets
; the stones, by 34 colours a frame. What moves has its own heights written into it as it is drawn.
WATER_C         equ     220                     ; its first colour: the waves', …
WATER_L         equ     232                     ; … then the heights'
WATER_LEVELS    equ     22
LEVEL_OF        equ     520                     ; (quarters of a pixel of depth: all the heights)
TIDE_TIME       equ     1280                    ; frames from one low water to the next
; A raft
R_BOX           equ     0                       ; L
R_STEP          equ     4                       ; W  units every other frame, along …
R_ALONG         equ     6                       ; W  … 0 x, 2 y (as B_X0, B_Y0)
R_FROM          equ     8                       ; W  between these
R_TO            equ     10
R_WAIT          equ     12                      ; W  frames of rest
R_SIZE          equ     14
RAFTS           equ     4
RAFT_DEEP       equ     6                       ; how far a raft, a crate sits in the water
CRATE_DEEP      equ     20

; Where the surface is now
tide:   tst.w   water_on
        beq     .done
        tst.w   water_high
        beq     .done
        tst.w   awake                           ; in a keep that is awake it falls, and stays
        beq.s   .goes
        moveq   #0,d0
        move.w  water_low,d0
        ext.l   d0
        lsl.l   #8,d0
        cmp.l   water,d0
        bge     .done
        sub.l   #80,water
        rts
.goes:  moveq   #0,d1
        move.b  opts+OPT_WATER,d1
        lea     tide_speeds,a0
        moveq   #0,d0
        move.w  (a0,d1.w*2),d0
        add.l   water_time,d0
        cmp.l   #TIDE_TIME*256,d0
        blo.s   .on
        sub.l   #TIDE_TIME*256,d0
.on:    move.l  d0,water_time
        move.w  water_low,d1
        ext.l   d1
        move.w  water_high,d2
        ext.l   d2
        sub.l   d1,d2                           ; (how far it rises)
        lsl.l   #8,d1
        sub.l   #240*256,d0                     ; a rest, up, a rest, down
        bmi.s   .low
        cmp.l   #400*256,d0
        blo.s   .part
        sub.l   #640*256,d0
        bmi.s   .high
        neg.l   d0
        add.l   #400*256,d0
        bmi.s   .low
.part:  muls.l  d2,d0
        divs.l  #400,d0
        add.l   d0,d1
.low:   move.l  d1,water
.done:  rts
.high:  lsl.l   #8,d2
        add.l   d2,d1
        move.l  d1,water
        rts

; The rafts go to and fro, crates float when it is deep enough
floats: tst.w   water_on
        beq     .done
        lea     rafts,a4
        move.w  rafts_n,d7
        bra     .nraft
.raft:  move.l  R_BOX(a4),a2
        moveq   #RAFT_DEEP,d3
        bsr     .height
        beq.s   .level
        moveq   #0,d0
        moveq   #0,d1
        bsr     move_box
.level: tst.w   R_WAIT(a4)
        beq.s   .sails
        subq.w  #1,R_WAIT(a4)
        bra.s   .next
.sails: move.w  clock,d0
        add.w   d7,d0
        btst    #0,d0
        bne.s   .next
        moveq   #0,d0
        moveq   #0,d1
        moveq   #0,d2
        move.w  R_STEP(a4),d0
        tst.w   R_ALONG(a4)
        beq.s   .alongx
        exg     d0,d1
.alongx: bsr    move_box
        bne.s   .turns                          ; (something is in its way)
        move.w  R_ALONG(a4),d0
        move.w  (a2,d0.w),d0
        tst.w   R_STEP(a4)
        bmi.s   .back
        cmp.w   R_TO(a4),d0
        blt.s   .next
        bra.s   .turns
.back:  cmp.w   R_FROM(a4),d0
        bgt.s   .next
.turns: neg.w   R_STEP(a4)
        move.w  #50,R_WAIT(a4)
.next:  lea     R_SIZE(a4),a4
.nraft: dbf     d7,.raft
        lea     objects,a4
        move.w  things_n,d7
        bra.s   .nthing
.thing: move.l  O_BOX(a4),d0
        beq.s   .nt
        move.l  d0,a2
        btst    #0,B_FLAGS+1(a2)
        beq.s   .nt
        moveq   #CRATE_DEEP,d3
        bsr     .height
        beq.s   .nt
        moveq   #0,d0
        moveq   #0,d1
        bsr     move_box
.nt:    lea     O_SIZE(a4),a4
.nthing: dbf    d7,.thing
.done:  rts
; (→ D2 = one unit up or down to where box A2 floats, D3 deep; Z set if it is there)
.height: move.l water,d2
        asr.l   #8,d2
        sub.w   d3,d2
        bpl.s   .afloat
        moveq   #0,d2                           ; on the floor
        bra.s   .there
.afloat: move.w clock,d0                        ; it bobs a little
        lsr.w   #5,d0
        add.w   d7,d0
        and.w   #3,d0
        bne.s   .there
        addq.w  #1,d2
.there: sub.w   B_Z0(a2),d2
        beq.s   .hdone
        bmi.s   .down
        moveq   #1,d2
        rts
.down:  moveq   #-1,d2
.hdone: rts

; Box A2 with its object goes D0, D1, D2 (units), and Wick with it if he stands on it; he is shoved if it runs into him
; → Z clear if it cannot
move_box:
        movem.l d0-d7/a0-a1/a3,-(sp)
        moveq   #0,d7                           ; does he stand on it?
        tst.w   on_ground
        beq.s   .hesnot
        move.w  wick_z+1,d3
        cmp.w   B_Z1(a2),d3
        bne.s   .hesnot
        move.w  wick_x+1,d3
        move.w  d3,d4
        sub.w   #HALF_W,d3
        cmp.w   B_X1(a2),d3
        bge.s   .hesnot
        add.w   #HALF_W,d4
        cmp.w   B_X0(a2),d4
        ble.s   .hesnot
        move.w  wick_y+1,d3
        move.w  d3,d4
        sub.w   #HALF_W,d3
        cmp.w   B_Y1(a2),d3
        bge.s   .hesnot
        add.w   #HALF_W,d4
        cmp.w   B_Y0(a2),d4
        ble.s   .hesnot
        moveq   #1,d7
.hesnot: bsr    .shift
        move.l  d7,-(sp)
        lea     boxes,a3                        ; does it meet another?
        move.w  boxes_n,d7
        bra.s   .nbox
.box:   cmp.l   a2,a3
        beq.s   .itself
        bsr     meet
        bne     .blocked
.itself: lea    B_SIZE(a3),a3
.nbox:  dbf     d7,.box
        move.l  (sp)+,d7
        move.l  wick_x,d5
        move.l  wick_y,d6
        tst.w   d7
        beq.s   .alone
        moveq   #0,d3                           ; he goes with it, if there is room for him
        move.w  B_Z1(a2),d3
        lsl.l   #8,d3
        move.l  d3,wick_z
        bsr     .along
        beq.s   .ok
        move.l  d5,wick_x
        move.l  d6,wick_y
        bra.s   .ok
.alone: bsr     hit_box
        beq.s   .ok
        cmp.l   a0,a2
        bne.s   .ok
        move.w  B_Z1(a2),d3                     ; it has come under his feet, or against him
        move.w  d3,d4
        sub.w   wick_z+1,d3
        cmp.w   #9,d3
        bgt.s   .shoved
        ext.l   d4
        lsl.l   #8,d4
        move.l  d4,wick_z
        bra.s   .ok
.shoved: bsr.s  .along
        beq.s   .ok
        move.l  d5,wick_x
        move.l  d6,wick_y
        bra.s   .cannot
.ok:    move.l  B_OBJ(a2),a1
        moveq   #0,d3
        move.w  B_X0(a2),d3
        lsl.l   #8,d3
        move.l  d3,O_X(a1)
        moveq   #0,d3
        move.w  B_Y0(a2),d3
        lsl.l   #8,d3
        move.l  d3,O_Y(a1)
        move.w  B_Z0(a2),d3
        ext.l   d3
        lsl.l   #8,d3
        move.l  d3,O_Z(a1)
        move.w  #1,O_MOVED(a1)
        moveq   #0,d0
        movem.l (sp)+,d0-d7/a0-a1/a3
        rts
.blocked: move.l (sp)+,d7
.cannot: neg.w  d0
        neg.w   d1
        neg.w   d2
        bsr.s   .shift
        moveq   #1,d0
        movem.l (sp)+,d0-d7/a0-a1/a3
        rts
.shift: add.w   d0,B_X0(a2)
        add.w   d0,B_X1(a2)
        add.w   d1,B_Y0(a2)
        add.w   d1,B_Y1(a2)
        add.w   d2,B_Z0(a2)
        add.w   d2,B_Z1(a2)
        rts
.along: move.w  d0,d3                           ; (Wick D0, D1 on → Z set if there is room)
        ext.l   d3
        lsl.l   #8,d3
        add.l   d3,wick_x
        move.w  d1,d3
        ext.l   d3
        lsl.l   #8,d3
        add.l   d3,wick_y
        bra     hit_box

; Is Wick in it? It takes a good part of his flame, and he leaps out again; one that is out bobs there like a cork
wade:   tst.w   water_on
        beq     .done
        move.l  water,d0
        sub.l   #(5<<8),d0
        cmp.l   wick_z,d0
        ble     .done
        tst.w   out
        bne.s   .bobs
        moveq   #SFX_SPLASH,d0
        bsr     sfx
        move.w  wick_x+1,d0
        move.w  wick_y+1,d1
        move.l  water,d2
        asr.l   #8,d2
        bsr     where
        move.w  d3,d1
        move.w  d4,d2
        moveq   #BURST_WATER,d0
        moveq   #14,d3
        bsr     burst
        move.w  #150,d0
        bsr     blow
        tst.w   out
        bne.s   .bobs
        moveq   #SFX_HISS,d0
        bsr     sfx
        move.l  water,d0
        sub.l   #(4<<8),d0
        move.l  d0,wick_z
        move.l  #1560,speed_z
        clr.w   on_ground
.done:  rts
.bobs:  move.l  water,d0
        sub.l   #(34<<8),d0
        bpl.s   .deep
        moveq   #0,d0
.deep:  move.l  d0,wick_z
        clr.l   speed_z
        move.w  #1,on_ground
        clr.l   on_box
        rts

; Water, a tide or a raft of a room: D0 at D4, D5, D6 (32 times what the room says)
add_water:
        cmp.w   #RAFT_X,d0
        beq.s   .raft
        cmp.w   #RAFT_Y,d0
        beq.s   .raft
        move.w  #1,water_on
        lsr.w   #5,d4
        lsr.w   #5,d5
        clr.w   water_high
        cmp.w   #TIDE,d0
        bne.s   .still
        sub.w   #16,d4                          ; (so that it can fall below the floor)
        move.w  d5,water_high
.still: move.w  d4,water_low
        ext.l   d4
        lsl.l   #8,d4
        move.l  d4,water
        clr.l   water_time
        rts
.raft:  lea     rafts,a3
        move.w  rafts_n,d1
        mulu.w  #R_SIZE,d1
        add.l   d1,a3
        addq.w  #1,rafts_n
        lea     objects,a1
        move.w  things_n,d1
        mulu.w  #O_SIZE,d1
        add.l   d1,a1
        addq.w  #1,things_n
        lea     boxes,a2
        move.w  boxes_n,d1
        mulu.w  #B_SIZE,d1
        add.l   d1,a2
        addq.w  #1,boxes_n
        move.l  a2,R_BOX(a3)
        move.w  #100,R_WAIT(a3)                 ; (it waits for him first)
        move.w  #3,R_STEP(a3)
        clr.w   R_ALONG(a3)
        move.w  d4,R_FROM(a3)
        cmp.w   #RAFT_X,d0
        beq.s   .isx
        move.w  #B_Y0,R_ALONG(a3)
        move.w  d5,R_FROM(a3)
.isx:    move.w  R_FROM(a3),d1
        add.w   d6,d1
        move.w  d1,R_TO(a3)
        move.w  #1,O_ON(a1)
        clr.w   O_KIND(a1)
        move.w  #1,O_MOVED(a1)
        move.l  #pieces+P_RAFT,O_PIECE(a1)
        move.l  a2,O_BOX(a1)
        move.l  a1,B_OBJ(a2)
        move.w  #BF_RAFT,B_FLAGS(a2)
        move.w  d4,B_X0(a2)
        move.w  d5,B_Y0(a2)
        add.w   #64,d4
        add.w   #64,d5
        move.w  d4,B_X1(a2)
        move.w  d5,B_Y1(a2)
        move.l  water,d1
        asr.l   #8,d1
        subq.w  #RAFT_DEEP,d1
        bpl.s   .afloat
        moveq   #0,d1
.afloat: move.w d1,B_Z0(a2)
        add.w   #18,d1
        move.w  d1,B_Z1(a2)
        moveq   #0,d1
        move.w  B_X0(a2),d1
        lsl.l   #8,d1
        move.l  d1,O_X(a1)
        moveq   #0,d1
        move.w  B_Y0(a2),d1
        lsl.l   #8,d1
        move.l  d1,O_Y(a1)
        moveq   #0,d1
        move.w  B_Z0(a2),d1
        lsl.l   #8,d1
        move.l  d1,O_Z(a1)
        rts

; Which number a depth has, less what a floor would have in that row: once, as the game starts
make_levels:
        lea     level_of,a0
        moveq   #0,d1
.one:   move.w  #WATER_C,d2                     ; the floor's: a wave's; for things the lowest height's
        move.w  #WATER_L,d3
        move.w  d1,d0
        sub.w   #12,d0
        bmi.s   .set
        mulu.w  #100,d0
        divu.w  #2298,d0
        moveq   #0,d2
        moveq   #0,d3
        cmp.w   #WATER_LEVELS,d0
        bhs.s   .set
        add.w   #WATER_L,d0
        move.w  d0,d2
        move.w  d0,d3
.set:   move.b  d3,LEVEL_OF(a0)
        move.b  d2,(a0)+
        addq.w  #1,d1
        cmp.w   #LEVEL_OF,d1
        blo.s   .one
        rts

; The room's heights, all of them, into its tiles; and the layer on, or off
make_wet:
        lea     VID+VID_TILE+VID_TILE_SIZE,a0
        clr.w   TL_CTRL(a0)
        tst.w   water_on
        bne.s   .wet
        rts
.wet:   movem.l d0-d7/a0-a5,-(sp)
        lea     dep0,a0
        lea     wet0,a1
        lea     level_of,a2
        lea     waves,a3
        moveq   #0,d7
.row:   move.w  d7,d5
        sub.w   #OY,d5
        move.w  d5,d3                           ; where on the floor: along x, along y
        add.w   d3,d3
        move.w  d3,d4
        sub.w   #OX,d3
        add.w   #OX,d4
        muls.w  #887,d5                         ; the floor's depth in this row
        asr.l   #7,d5
        lea     blur,a4
        move.w  d7,d0
        and.w   #3,d0
        lsl.w   #2,d0
        add.w   d0,a4
        move.w  #SW-1,d6
.px:    move.w  (a0)+,d0
        cmp.w   #-20000,d0
        ble.s   .none
        sub.w   d5,d0
        move.w  d6,d1
        and.w   #3,d1
        move.b  (a4,d1.w),d1
        ext.w   d1
        add.w   d1,d0
        bpl.s   .pos
        moveq   #0,d0
.pos:   cmp.w   #LEVEL_OF,d0
        bhs.s   .none
        move.b  (a2,d0.w),d0
        cmp.b   #WATER_C,d0
        bne.s   .set
        move.w  d4,d1
        asr.w   #2,d1
        and.w   #127,d1
        lsl.w   #7,d1
        move.w  d3,d2
        asr.w   #2,d2
        and.w   #127,d2
        add.w   d2,d1
        add.b   (a3,d1.w),d0
.set:   move.b  d0,(a1)+
        bra.s   .next
.none:  clr.b   (a1)+
.next:  addq.w  #1,d3
        subq.w  #1,d4
        dbf     d6,.px
        addq.w  #1,d7
        cmp.w   #SROWS,d7
        bne     .row
        lea     wet0,a0
        lea     wet,a1
        move.w  #SW/2,d0
        bsr     copy_all
        bsr     wait_blitter
        moveq   #0,d0
.tile:  bsr     wet_tile
        addq.w  #1,d0
        cmp.w   #TILES_N,d0
        bne.s   .tile
        bsr     wait_blitter
        lea     VID+VID_TILE+VID_TILE_SIZE,a0
        move.w  #TILES_X,TL_MAPW(a0)
        move.w  #TILES_Y,TL_MAPH(a0)
        move.l  #tile_map,TL_MAP(a0)
        move.l  #wet_tiles,TL_TILES(a0)
        clr.l   TL_SCROLLX(a0)
        clr.l   TL_SCROLLY(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        movem.l (sp)+,d0-d7/a0-a5
        rts

; Tile D0 of it from wet
wet_tile:
        movem.l d0-d1/a0,-(sp)
        and.l   #$FFFF,d0
        move.l  d0,d1
        lsl.l   #8,d1
        add.l   #wet_tiles,d1
        divu.w  #TILES_X,d0
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  d1,BLT_DST(a0)
        move.l  d0,d1
        swap    d1
        ext.l   d1
        lsl.l   #4,d1
        mulu.w  #SW*16,d0
        add.l   d1,d0
        add.l   #wet,d0
        move.l  d0,BLT_SRC(a0)
        move.l  #SW,BLT_SRC_STRIDE(a0)
        move.l  #16,BLT_DST_STRIDE(a0)
        move.w  #8,BLT_W(a0)
        move.w  #16,BLT_H(a0)
        clr.w   BLT_SRC_W(a0)
        clr.w   BLT_SRC_H(a0)
        move.w  #BLT_RGB565,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; The clip's tiles of it
wet_region:
        movem.l d0-d5,-(sp)
        movem.w clip_x0,d1-d4
        subq.w  #1,d3
        subq.w  #1,d4
        lsr.w   #4,d1
        lsr.w   #4,d2
        lsr.w   #4,d3
        lsr.w   #4,d4
.y:     move.w  d2,d0
        mulu.w  #TILES_X,d0
        add.w   d1,d0
        move.w  d3,d5
        sub.w   d1,d5
.acr:   bsr     wet_tile
        addq.w  #1,d0
        dbf     d5,.acr
        addq.w  #1,d2
        cmp.w   d4,d2
        bls.s   .y
        movem.l (sp)+,d0-d5
        rts

; Its colours this frame: the waves', and each height's by how deep it lies
water_colours:
        tst.w   water_on
        bne.s   .wet
        rts
.wet:   movem.l d0-d7/a0-a1,-(sp)
        lea     VID+VID_PALETTE+(WATER_C*4),a0
        move.l  water,d6                        ; quarters of a unit
        asr.l   #6,d6
        move.w  d6,d0
        bsr     .cover
        move.w  d0,d5                           ; how much it covers the floor
        lea     crests,a1
        moveq   #0,d7
.wave:  move.w  d7,d0
        mulu.w  #32,d0
        add.w   clock,d0
        and.l   #$FFFF,d0
        divu.w  #384,d0                         ; (12 moments, 32 frames each)
        swap    d0
        lsr.w   #2,d0
        moveq   #0,d4
        move.b  (a1,d0.w),d4                    ; its crest, 0 – 255
        move.w  d4,d1
        mulu.w  #80,d1
        lsr.w   #8,d1
        tst.w   d5
        beq.s   .dry
        add.w   d5,d1
.dry:   move.l  d1,d0
        lsl.l   #8,d0
        move.w  d4,d1
        mulu.w  #150,d1
        lsr.w   #8,d1
        add.w   #30,d1
        move.b  d1,d0
        lsl.l   #8,d0
        move.w  d4,d1
        mulu.w  #140,d1
        lsr.w   #8,d1
        add.w   #106,d1
        move.b  d1,d0
        lsl.l   #8,d0
        move.w  d4,d1
        mulu.w  #100,d1
        lsr.w   #8,d1
        add.w   #146,d1
        move.b  d1,d0
        tst.w   d5
        bne.s   .set
        moveq   #0,d0
.set:   move.l  d0,(a0)+
        addq.w  #1,d7
        cmp.w   #12,d7
        bne.s   .wave
        sub.w   #12,d6                          ; the heights
        moveq   #WATER_LEVELS-1,d7
.height: move.w d6,d0
        cmp.w   #-8,d0
        ble.s   .above
        cmp.w   #10,d0
        bge.s   .under
        subq.w  #1,d0                           ; at the surface: foam
        bpl.s   .abs
        neg.w   d0
.abs:   mulu.w  #15,d0
        move.w  #150,d1
        sub.w   d0,d1
        bpl.s   .foam
        moveq   #0,d1
.foam:  ext.l   d1
        ror.l   #8,d1
        or.l    #$00C8E6EA,d1
        move.l  d1,(a0)+
        bra.s   .nh
.under: bsr.s   .cover
        ext.l   d0
        ror.l   #8,d0
        or.l    #$001C6088,d0
        move.l  d0,(a0)+
        bra.s   .nh
.above: clr.l   (a0)+
.nh:    sub.w   #16,d6
        dbf     d7,.height
        movem.l (sp)+,d0-d7/a0-a1
        rts
; (D0 = quarters of a unit under it → D0 = how much of what lies there is covered)
.cover: tst.w   d0
        bgt.s   .some
        moveq   #0,d0
        rts
.some:  cmp.w   #8,d0
        bge.s   .more
        mulu.w  #11,d0
        rts
.more:  lsr.w   #1,d0
        add.w   #84,d0
        cmp.w   #186,d0
        bls.s   .most
        move.w  #186,d0
.most:  rts

; What shines, seen again in the water below it: short streaks that sway, where there is water. A0 = the sprites
glints: tst.w   water_on
        bne.s   .wet
        tst.w   glints_on
        beq.s   .done
        clr.w   glints_on
        moveq   #GLINTS-1,d7
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.off
.done:  rts
.wet:   move.w  #1,glints_on
        move.w  #GLINTS,glints_left
        move.w  out,d0
        or.w    away,d0
        bne.s   .fires
        move.w  light_x,d0
        move.w  light_y,d1
        move.w  wick_z+1,d2
        add.w   #FLAME_Z,d2
        moveq   #9,d3
        bsr.s   .one
.fires: lea     braziers,a2
        moveq   #BRAZIERS-1,d6
.fire:  cmp.w   #2,Z_LIT(a2)
        blt.s   .nf
        move.w  Z_SX(a2),d0
        move.w  Z_SY(a2),d1
        move.w  Z_Z(a2),d2
        moveq   #11,d3
        bsr.s   .one
.nf:    lea     Z_SIZE(a2),a2
        dbf     d6,.fire
        move.w  glints_left,d7
        beq.s   .full
        subq.w  #1,d7
.rest:  clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.rest
.full:  rts
; (a light at D0, D1 on the screen, D2 units high: D3 streaks)
.one:   movem.l d4-d7/a1-a3,-(sp)
        move.l  water,d4
        asr.l   #8,d4
        sub.w   d4,d2
        muls.w  #5,d2                           ; as far below the surface as it is above
        asr.w   #2,d2
        add.w   d2,d1
        move.w  d3,d4
        lsr.w   #1,d4
        neg.w   d4                              ; which one, from the middle
.streak: tst.w  glints_left
        beq     .out
        subq.w  #1,glints_left
        clr.w   SPR_CTRL(a0)
        move.w  d4,d5                           ; how far from it
        bpl.s   .abs
        neg.w   d5
.abs:   move.w  d4,d6
        mulu.w  #7,d6
        add.w   clock,d6
        lsr.w   #1,d6
        add.w   d4,d6
        and.w   #31,d6
        lea     sway,a1
        move.b  (a1,d6.w),d6
        ext.w   d6
        move.w  d5,d7
        addq.w  #2,d7
        muls.w  d7,d6
        asr.w   #4,d6
        add.w   d0,d6                           ; its place
        move.w  d4,d7
        lsl.w   #2,d7
        add.w   d1,d7
        cmp.w   #SW-16,d6
        bhs     .none
        cmp.w   #SH-2,d7
        bhs.s   .none
        move.w  d7,d3                           ; is there water?
        mulu.w  #SW,d3
        and.l   #$FFFF,d6
        add.l   d6,d3
        lea     wet,a1
        moveq   #0,d2
        move.b  (a1,d3.l),d2
        beq.s   .none
        sub.w   #WATER_L,d2
        bpl.s   .stone
        moveq   #-1,d2                          ; (the floor)
.stone: addq.w  #1,d2
        lsl.w   #2,d2
        ext.l   d2
        lsl.l   #8,d2
        cmp.l   water,d2
        bge.s   .none
        subq.w  #4,d6
        swap    d6
        clr.w   d6
        swap    d7
        clr.w   d7
        move.l  d6,SPR_X(a0)
        move.l  d7,SPR_Y(a0)
        move.l  #glint,SPR_IMAGE(a0)
        move.w  #8,SPR_W(a0)
        move.w  #2,SPR_H(a0)
        moveq   #11,d3                          ; the farther the shorter, and fainter
        sub.w   d5,d3
        ext.l   d3
        lsl.l   #8,d3
        lsl.l   #5,d3
        move.l  d3,SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        mulu.w  #24,d5
        add.w   #50,d5
        move.w  d5,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.none:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d4
        cmp.w   #5,d4
        ble     .streak
.out:   movem.l (sp)+,d4-d7/a1-a3
        rts

; --- The library and the attic: bats, a bell, loose planks -----------------------------------------------------

; Bats sleep under the beams till his light comes near. They are drawn to it, and fan it with their wings; but the
; strongest light is what draws them, so a brazier that burns has them all. A bell sends them home, and the shades too.
BA_X            equ     0                       ; L  units, 24.8
BA_Y            equ     4
BA_Z            equ     8
BA_VX           equ     12                      ; L  … a frame
BA_VY           equ     16
BA_VZ           equ     20
BA_HX           equ     24                      ; W  where it sleeps
BA_HY           equ     26
BA_HZ           equ     28
BA_STATE        equ     30                      ; W  0 sleeps, 1 flies, 2 flees home
BA_T            equ     32                      ; W  so long it sleeps at least
BA_OBJ          equ     34                      ; L
BA_SIZE         equ     38
BATS            equ     3
BAT_WAKES       equ     150                     ; his flame so near
BAT_FANS        equ     42
BAT_SLEEPS      equ     (8*4)                   ; (in bats)

bats_fly:
        lea     bats_at,a2
        move.w  bats_n,d7
        bra     .next
.one:   move.w  d7,-(sp)
        move.l  BA_OBJ(a2),a1
        move.w  BA_STATE(a2),d0
        beq     .sleeps
        ; where to: home, a brazier, his flame
        moveq   #0,d6                           ; (1: at his flame)
        cmp.w   #2,d0
        beq     .home
        lea     braziers,a0
        moveq   #BRAZIERS-1,d5
.fire:  cmp.w   #2,Z_LIT(a0)
        bge.s   .lured
        lea     Z_SIZE(a0),a0
        dbf     d5,.fire
        move.w  out,d0
        or.w    away,d0
        bne     .home
        move.w  wick_x+1,d0
        move.w  wick_y+1,d1
        move.w  wick_z+1,d2
        add.w   #FLAME_Z+8,d2
        moveq   #26,d3
        moveq   #1,d6
        bra.s   .round
.lured: move.w  Z_X(a0),d0
        move.w  Z_Y(a0),d1
        move.w  Z_Z(a0),d2
        add.w   #26,d2
        moveq   #48,d3
.round: move.w  clock,d4                        ; round and round it, each at its own place
        lsr.w   #1,d4
        move.w  d7,d5
        mulu.w  #21,d5
        add.w   d5,d4
        and.w   #63,d4
        lea     sines,a0
        move.b  (a0,d4.w),d5
        ext.w   d5
        muls.w  d3,d5
        asr.w   #7,d5
        add.w   d5,d1
        move.w  d4,d5
        add.w   d5,d5
        and.w   #63,d5
        move.b  (a0,d5.w),d5
        ext.w   d5
        asr.w   #4,d5
        add.w   d5,d2
        add.w   #16,d4
        and.w   #63,d4
        move.b  (a0,d4.w),d5
        ext.w   d5
        muls.w  d3,d5
        asr.w   #7,d5
        add.w   d5,d0
        bra.s   .steers
.home:  move.w  BA_HX(a2),d0
        move.w  BA_HY(a2),d1
        move.w  BA_HZ(a2),d2
        cmp.w   #2,BA_STATE(a2)
        bne.s   .steers
        move.w  BA_X+1(a2),d3                   ; (there: asleep)
        sub.w   d0,d3
        bpl.s   .hx
        neg.w   d3
.hx:    move.w  BA_Y+1(a2),d4
        sub.w   d1,d4
        bpl.s   .hy
        neg.w   d4
.hy:    add.w   d4,d3
        move.w  BA_Z+1(a2),d4
        sub.w   d2,d4
        bpl.s   .hz
        neg.w   d4
.hz:    add.w   d4,d3
        cmp.w   #12,d3
        bhs.s   .steers
        bsr     bat_sleeps
        bra     .done
.steers: moveq  #0,d5                           ; how fast it can be
        move.b  opts+OPT_SHADES,d5
        lea     shade_speeds,a0
        move.w  (a0,d5.w*2),d5
        mulu.w  #7,d5
        lea     (a2),a3
        bsr     .axis
        move.w  d1,d0
        lea     BA_Y(a2),a3
        bsr     .axis
        move.w  d2,d0
        lea     BA_Z(a2),a3
        bsr     .axis
        cmp.w   #24,BA_Z+1(a2)                  ; over what stands in its way
        bge.s   .high
        move.l  #(24<<8),BA_Z(a2)
.high:  move.w  BA_X+1(a2),d0
        move.w  BA_Y+1(a2),d1
        move.w  BA_Z+1(a2),d2
        sub.w   #10,d2
        cmp.w   #8,d0
        blt.s   .free
        cmp.w   #ROOM-8,d0
        bgt.s   .free
        cmp.w   #8,d1
        blt.s   .free
        cmp.w   #ROOM-8,d1
        bgt.s   .free
        bsr     cube_of
        lea     solid,a0
        tst.b   (a0,d3.w)
        beq.s   .free
        add.l   #(4<<8),BA_Z(a2)
        clr.l   BA_VZ(a2)
.free:  move.l  BA_X(a2),O_X(a1)
        move.l  BA_Y(a2),O_Y(a1)
        move.l  BA_Z(a2),O_Z(a1)
        move.w  #1,O_MOVED(a1)
        move.w  clock,d0                        ; its picture: its wings, to the left or the right
        move.w  (sp),d1
        mulu.w  #5,d1
        add.w   d1,d0
        lsr.w   #2,d0
        and.w   #3,d0
        move.l  BA_VX(a2),d1
        cmp.l   BA_VY(a2),d1
        blt.s   .left
        addq.w  #4,d0
.left:  lea     bats,a0
        move.l  (a0,d0.w*4),d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        tst.w   d6                              ; does it fan his flame?
        beq     .done
        bsr     .to_flame
        cmp.l   #BAT_FANS*BAT_FANS,d4
        bhs     .done
        move.w  BA_X+1(a2),d0                   ; (which way it blows, on the screen)
        sub.w   BA_Y+1(a2),d0
        sub.w   wick_x+1,d0
        add.w   wick_y+1,d0
        move.w  #1,blown
        tst.w   d0
        ble.s   .blows
        move.w  #-1,blown
.blows: move.w  clock,d0
        add.w   (sp),d0
        move.w  d0,d1
        and.w   #7,d0
        bne.s   .done
        moveq   #2,d0
        bsr     hurt
        and.w   #8,d1
        bne.s   .done
        moveq   #SFX_FLAP,d0
        bsr     sfx
        bra.s   .done
.sleeps: tst.w  BA_T(a2)
        beq.s   .light
        subq.w  #1,BA_T(a2)
        bra.s   .done
.light: move.w  out,d0
        or.w    away,d0
        bne.s   .done
        bsr     .to_flame
        cmp.l   #BAT_WAKES*BAT_WAKES,d4
        bhs.s   .done
        move.w  #1,BA_STATE(a2)
        moveq   #SFX_SQUEAK,d0
        bsr     sfx
.done:  move.w  (sp)+,d7
        lea     BA_SIZE(a2),a2
.next:  dbf     d7,.one
        rts
; (one axis, A3 its place, D0 where to: it turns towards it, D5 its most a frame, 24.8)
.axis:  ext.l   d0
        lsl.l   #8,d0
        sub.l   (a3),d0
        asr.l   #6,d0
        move.l  BA_VX(a3),d3
        add.l   d0,d3
        move.l  d3,d4
        asr.l   #4,d4
        sub.l   d4,d3
        moveq   #0,d4
        move.w  d5,d4
        cmp.l   d4,d3
        ble.s   .notmore
        move.l  d4,d3
.notmore: neg.l d4
        cmp.l   d4,d3
        bge.s   .notless
        move.l  d4,d3
.notless: move.l d3,BA_VX(a3)
        add.l   d3,(a3)
        rts
; (→ D4 = how far it is to his flame, squared)
.to_flame:
        move.w  BA_X+1(a2),d4
        sub.w   wick_x+1,d4
        muls.w  d4,d4
        move.w  BA_Y+1(a2),d3
        sub.w   wick_y+1,d3
        muls.w  d3,d3
        add.l   d3,d4
        move.w  BA_Z+1(a2),d3
        sub.w   wick_z+1,d3
        sub.w   #FLAME_Z,d3
        muls.w  d3,d3
        add.l   d3,d4
        rts

; Bat A2, object A1, hangs at home
bat_sleeps:
        clr.w   BA_STATE(a2)
        moveq   #0,d0
        move.w  BA_HX(a2),d0
        lsl.l   #8,d0
        move.l  d0,BA_X(a2)
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  BA_HY(a2),d0
        lsl.l   #8,d0
        move.l  d0,BA_Y(a2)
        move.l  d0,O_Y(a1)
        moveq   #0,d0
        move.w  BA_HZ(a2),d0
        lsl.l   #8,d0
        move.l  d0,BA_Z(a2)
        move.l  d0,O_Z(a1)
        clr.l   BA_VX(a2)
        clr.l   BA_VY(a2)
        clr.l   BA_VZ(a2)
        move.l  bats+BAT_SLEEPS,d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
        move.w  #1,O_MOVED(a1)
        rts

; The bell: a leap at its rope rings it, and all that shuns the light goes home a while
BELL_RINGS      equ     150
bell:   tst.w   bell_on
        beq     .done
        move.w  bell_time,d0
        beq.s   .still
        subq.w  #1,d0
        move.w  d0,bell_time
        and.w   #7,d0
        bne     .done
        move.w  bell_time,d0                    ; to and fro
        moveq   #1,d1
        cmp.w   #16,d0
        blo.s   .hangs
        lsr.w   #3,d0
        and.w   #3,d0
        lea     bell_swing,a0
        move.b  (a0,d0.w),d1
        ext.w   d1
.hangs: lea     bells,a0
        move.l  (a0,d1.w*4),d0
        add.l   #pieces,d0
        move.l  bell_obj,a1
        move.l  d0,O_PIECE(a1)
        move.w  #1,O_MOVED(a1)
.done:  rts
.still: move.w  out,d0
        or.w    away,d0
        bne.s   .done
        move.w  wick_x+1,d0
        sub.w   bell_x,d0
        bpl.s   .acr
        neg.w   d0
.acr:   cmp.w   #17,d0
        bgt.s   .done
        move.w  wick_y+1,d0
        sub.w   bell_y,d0
        bpl.s   .dwn
        neg.w   d0
.dwn:   cmp.w   #17,d0
        bgt.s   .done
        move.w  wick_z+1,d0
        add.w   #62,d0
        cmp.w   bell_low,d0
        blt.s   .done
        move.w  #BELL_RINGS,bell_time
        moveq   #SFX_BELL,d0
        bsr     sfx
        moveq   #SFX_BELL2,d0
        bsr     sfx
        lea     bats_at,a2
        move.w  bats_n,d7
        bra.s   .nbat
.bat:   move.w  #560,BA_T(a2)
        tst.w   BA_STATE(a2)
        beq.s   .asleep
        move.w  #2,BA_STATE(a2)
.asleep: lea    BA_SIZE(a2),a2
.nbat:  dbf     d7,.bat
        lea     shades_at,a2
        move.w  shades_n,d7
        bra.s   .nshade
.shade: cmp.w   #2,S_STATE(a2)
        beq.s   .melted
        move.w  #1,S_STATE(a2)
        move.w  #560,S_T(a2)
.melted: lea    S_SIZE(a2),a2
.nshade: dbf    d7,.shade
        rts

; Loose planks: a little while after he has stepped on one it goes, and later it is there again
L_BOX           equ     0                       ; L
L_HOME          equ     4                       ; W  its height
L_T             equ     6                       ; W  0 it lies there; frames since he stepped on it
L_Z             equ     8                       ; L  24.8, as it falls
L_V             equ     12                      ; L
L_SIZE          equ     16
PLANKS          equ     6
PLANK_GOES      equ     36
PLANK_LIES      equ     200
PLANK_BACK      equ     360
planks: lea     planks_at,a4
        move.w  planks_n,d7
        bra     .next
.one:   move.l  L_BOX(a4),a2
        move.l  B_OBJ(a2),a1
        move.w  L_T(a4),d6
        bne.s   .going
        tst.w   on_ground
        beq     .nx
        cmp.l   on_box,a2
        bne     .nx
        move.w  wick_z+1,d0
        cmp.w   B_Z1(a2),d0
        bne     .nx
        move.w  #1,L_T(a4)
        moveq   #SFX_CREAK,d0
        bsr     sfx
        bra     .nx
.going: addq.w  #1,d6
        move.w  d6,L_T(a4)
        cmp.w   #PLANK_GOES,d6
        bhi.s   .falls
        move.w  d6,d0                           ; it shakes
        and.w   #3,d0
        bne     .nx
        moveq   #0,d0
        move.w  B_X0(a2),d0
        btst    #2,d6
        beq.s   .this
        addq.w  #2,d0
.this:  lsl.l   #8,d0
        move.l  d0,O_X(a1)
        move.w  #1,O_MOVED(a1)
        cmp.w   #PLANK_GOES,d6
        bne     .nx
        moveq   #0,d0
        move.w  B_Z0(a2),d0
        lsl.l   #8,d0
        move.l  d0,L_Z(a4)
        clr.l   L_V(a4)
        bra     .nx
.falls: cmp.w   #PLANK_LIES,d6
        bhs.s   .lies
        add.l   #52,L_V(a4)
        move.l  L_V(a4),d0
        sub.l   d0,L_Z(a4)
        bpl.s   .above
        clr.l   L_Z(a4)
.above: move.l  L_Z(a4),d2
        asr.l   #8,d2
        sub.w   B_Z0(a2),d2
        beq.s   .low
        moveq   #0,d0
        moveq   #0,d1
        bsr     move_box
        bne.s   .lands                          ; (on something)
.low:   tst.l   L_Z(a4)
        bne.s   .nx
.lands: move.w  #PLANK_LIES,L_T(a4)
        moveq   #SFX_LAND,d0
        bsr     sfx
        bra.s   .nx
.lies:  cmp.w   #PLANK_BACK,d6
        blo.s   .nx
        move.w  #PLANK_BACK-20,L_T(a4)          ; (if he is where it was it waits)
        move.w  B_Z0(a2),d5
        move.w  L_HOME(a4),d0
        move.w  d0,B_Z0(a2)
        addq.w  #8,d0
        move.w  d0,B_Z1(a2)
        bsr     hit_box
        beq.s   .back
        cmp.l   a0,a2
        bne.s   .back
        move.w  d5,B_Z0(a2)
        addq.w  #8,d5
        move.w  d5,B_Z1(a2)
        bra.s   .nx
.back:  clr.w   L_T(a4)
        moveq   #0,d0
        move.w  B_X0(a2),d0
        lsl.l   #8,d0
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  L_HOME(a4),d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a1)
        move.w  #1,O_MOVED(a1)
.nx:    lea     L_SIZE(a4),a4
.next:  dbf     d7,.one
        rts

; A rug, a bat, a bell or a loose plank of a room: D0 at D4, D5, D6 (units)
add_attic:
        cmp.w   #BAT,d0
        beq     .bat
        cmp.w   #BELL,d0
        beq     .bell
        cmp.w   #LOOSE,d0
        beq     .plank
        cmp.w   #STORM,d0
        beq     .storm
        lea     pieces+P_HATCH,a0
        cmp.w   #HATCH,d0
        beq.s   .flat
        lea     pieces+P_RUG,a0
.flat:
        move.w  d4,d0
        move.w  d5,d1
        move.w  d6,d2
        bra     put
.storm: move.w  #1,wind_kind
        move.w  #256,wind_at
        move.w  #1,storm
        rts
.bat:   tst.b   opts+OPT_SHADES                 ; (none, says the operator)
        beq     .none
        lea     bats_at,a2
        move.w  bats_n,d0
        mulu.w  #BA_SIZE,d0
        add.l   d0,a2
        addq.w  #1,bats_n
        add.w   #12,d5                          ; (under the middle of a beam)
        move.w  d4,BA_HX(a2)
        move.w  d5,BA_HY(a2)
        move.w  d6,BA_HZ(a2)
        clr.w   BA_T(a2)
        bsr     new_small
        move.l  a1,BA_OBJ(a2)
        move.w  #1,O_ON(a1)
        move.w  #OK_NIGHT,O_KIND(a1)
        bra     bat_sleeps
.bell:  move.w  #1,bell_on
        clr.w   bell_time
        move.w  d4,bell_x
        move.w  d5,bell_y
        move.w  d6,d0
        sub.w   #112,d0
        move.w  d0,bell_low
        lea     pieces+P_ROPE,a0
        move.w  d0,d2
        move.w  d4,d0
        move.w  d5,d1
        bsr     put
        lea     pieces+P_BEAM,a0                ; what it hangs from
        move.w  d4,d0
        sub.w   #32,d0
        move.w  d5,d1
        sub.w   #12,d1
        move.w  d6,d2
        add.w   #48,d2
        bsr     put
        bsr     new_small
        move.l  a1,bell_obj
        moveq   #0,d0
        move.w  d6,d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a1)
        move.w  #1,O_ON(a1)
        move.w  #1,O_MOVED(a1)
        clr.w   O_KIND(a1)
        move.l  bells+4,d0
        add.l   #pieces,d0
        move.l  d0,O_PIECE(a1)
.none:  rts
.plank: lea     planks_at,a3
        move.w  planks_n,d0
        mulu.w  #L_SIZE,d0
        add.l   d0,a3
        addq.w  #1,planks_n
        lea     objects,a1
        move.w  things_n,d0
        mulu.w  #O_SIZE,d0
        add.l   d0,a1
        addq.w  #1,things_n
        lea     boxes,a2
        move.w  boxes_n,d0
        mulu.w  #B_SIZE,d0
        add.l   d0,a2
        addq.w  #1,boxes_n
        move.l  a2,L_BOX(a3)
        clr.w   L_T(a3)
        subq.w  #8,d6                           ; (its top there)
        move.w  d6,L_HOME(a3)
        move.w  #1,O_ON(a1)
        clr.w   O_KIND(a1)
        move.w  #1,O_MOVED(a1)
        move.l  #pieces+P_LOOSE,O_PIECE(a1)
        move.l  a2,O_BOX(a1)
        move.l  a1,B_OBJ(a2)
        move.w  #BF_LOOSE,B_FLAGS(a2)
        move.w  d4,B_X0(a2)
        move.w  d5,B_Y0(a2)
        move.w  d6,B_Z0(a2)
        moveq   #0,d0
        move.w  d4,d0
        lsl.l   #8,d0
        move.l  d0,O_X(a1)
        moveq   #0,d0
        move.w  d5,d0
        lsl.l   #8,d0
        move.l  d0,O_Y(a1)
        moveq   #0,d0
        move.w  d6,d0
        lsl.l   #8,d0
        move.l  d0,O_Z(a1)
        add.w   #64,d4
        add.w   #64,d5
        addq.w  #8,d6
        move.w  d4,B_X1(a2)
        move.w  d5,B_Y1(a2)
        move.w  d6,B_Z1(a2)
        rts

; --- The tower's top, and the end ------------------------------------------------------------------------

; Under the open sky there is no black round the room but the land far below (far.bin, painted as it is just before
; sunrise). The light layer has a number of its own for it, FAR_AWAY, whose colour is the night: a dark veil that lifts at
; the end. Your light may add up to 23 to it at the edges, so 24 colours are the same.
FAR_AWAY        equ     225
STARS           equ     60
STAR_SPRITE     equ     (256-STARS)
FAR_SPRITE      equ     (STAR_SPRITE-24)        ; (two for each fire)
WORD_SPRITE     equ     160                     ; (the words, up to there)

; The land into pic0
paint_far:
        movem.l d0-d1/a0-a2,-(sp)
        lea     far+512,a0
        lea     pic0,a1
        lea     far,a2
        move.l  #(SW*SH/4)-1,d1
.four:  rept    4
        moveq   #0,d0
        move.b  (a0)+,d0
        move.w  (a2,d0.w*2),(a1)+
        endr
        subq.l  #1,d1
        bpl.s   .four
        movem.l (sp)+,d0-d1/a0-a2
        rts

; Tile at A1 of shade0 (its first pixel): the pixels with nothing in them are the land's
sky_tile:
        movem.l d0-d7/a0-a1,-(sp)
        move.l  a1,d0
        sub.l   #shade0,d0
        lea     dep0,a0
        add.l   d0,a0
        add.l   d0,a0
        move.w  #-20000,d3
        move.b  #FAR_AWAY,d4
        moveq   #15,d7
.row:   moveq   #15,d6
.px:    cmp.w   (a0)+,d3
        blt.s   .solid
        move.b  d4,(a1)
.solid: addq.l  #1,a1
        dbf     d6,.px
        lea     SW*2-32(a0),a0
        lea     SW-16(a1),a1
        dbf     d7,.row
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The veil, its colours: the night's, the dawn's, the dark's as the picture fades
veil:   tst.w   outdoors
        bne.s   .open
        rts
.open:  movem.l d0-d7/a0-a1,-(sp)
        lea     .veils,a0
        moveq   #0,d0
        moveq   #3,d7
        move.w  dawn,d3
.part:  moveq   #0,d1
        move.b  (a0)+,d1                        ; night
        moveq   #0,d2
        move.b  (a0)+,d2                        ; dawn
        sub.w   d1,d2
        muls.w  d3,d2
        asr.w   #5,d2
        add.w   d2,d1
        move.w  fade,d4
        beq.s   .seen
        cmp.w   #3,d7
        bne.s   .colour
        move.w  #255,d2                         ; more and more cover …
        sub.w   d1,d2
        mulu.w  d4,d2
        lsr.w   #4,d2
        add.w   d2,d1
        bra.s   .seen
.colour: moveq  #16,d2                          ; … and less colour
        sub.w   d4,d2
        mulu.w  d2,d1
        lsr.w   #4,d1
.seen:  lsl.l   #8,d0
        move.b  d1,d0
        dbf     d7,.part
        lea     VID+VID_PALETTE+(FAR_AWAY*4),a1
        moveq   #23,d7
.set:   move.l  d0,(a1)+
        dbf     d7,.set
        movem.l (sp)+,d0-d7/a0-a1
        rts
.veils: dc.b    $C6,$0C, $05,$50, $09,$28, $22,$30

; Every frame up there: snow that falls, stars, the beacon's own glow, and the fires that have answered
sky_sprites:
        tst.w   outdoors
        bne.s   .open
        rts
.open:  movem.l d0-d7/a0-a3,-(sp)
        lea     VID+VID_SPRITE+(SPR_DUST*VID_SPRITE_SIZE),a0
        lea     motes,a1
        moveq   #DUST-1,d7
.flake: tst.l   8(a1)
        bne.s   .falls
        bsr     random                          ; (its first place, and how fast it is)
        move.l  d0,d1
        and.l   #$3FF,d1
        swap    d1
        move.l  d1,(a1)
        lsr.l   #8,d0
        move.l  d0,d1
        and.l   #$1FF,d1
        swap    d1
        move.l  d1,4(a1)
        and.l   #$FFFF,d0
        add.l   #$5800,d0
        move.l  d0,8(a1)
.falls: move.l  8(a1),d0
        add.l   d0,4(a1)
        asr.l   #1,d0
        moveq   #0,d1
        move.w  wind,d1                         ; (the wind takes it along)
        lsl.l   #8,d1
        lsl.l   #1,d1
        add.l   d1,d0
        add.l   d0,(a1)
        cmp.w   #SW,(a1)
        blt.s   .in
        sub.w   #SW,(a1)
.in:    cmp.w   #SH,4(a1)
        blt.s   .on
        clr.w   4(a1)
.on:    move.l  (a1),SPR_X(a0)
        move.l  4(a1),SPR_Y(a0)
        move.l  #snow_dot,SPR_IMAGE(a0)
        move.w  #2,SPR_W(a0)
        move.w  #2,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  d7,d0
        and.w   #7,d0
        mulu.w  #20,d0
        add.w   #50,d0
        move.w  dawn,d1
        lsl.w   #2,d1
        add.w   d1,d0
        cmp.w   #255,d0
        bls.s   .faint
        move.w  #255,d0
.faint: move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     16(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.flake
        ; the stars
        lea     VID+VID_SPRITE+(STAR_SPRITE*VID_SPRITE_SIZE),a0
        move.l  #$2F6E2B1,d3
        moveq   #STARS-1,d7
.star:  mulu.l  #1103515245,d3                  ; (the same every time)
        add.l   #12345,d3
        move.l  d3,d0
        lsr.l   #8,d0
        and.l   #$FFFF,d0
        mulu.w  #SW,d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.l  d3,d0
        swap    d0
        lsr.w   #3,d0
        and.l   #$FFF,d0
        mulu.w  #96,d0
        moveq   #12,d1
        lsr.l   d1,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #snow_dot,SPR_IMAGE(a0)
        move.w  #1,SPR_W(a0)
        move.w  #1,SPR_H(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        move.w  clock,d0                        ; they twinkle, and pale at dawn
        lsr.w   #2,d0
        add.w   d3,d0
        and.w   #63,d0
        lea     sines,a1
        move.b  (a1,d0.w),d0
        ext.w   d0
        asr.w   #2,d0
        add.w   #110,d0
        move.w  dawn,d1
        mulu.w  #6,d1
        add.w   d1,d0
        cmp.w   #255,d0
        bls.s   .pale
        move.w  #255,d0
.pale:  move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.star
        ; the beacon's glow
        lea     VID+VID_SPRITE+((SPRITES-GLINTS)*VID_SPRITE_SIZE),a0
        clr.w   SPR_CTRL(a0)
        lea     braziers,a2
        tst.w   Z_LIT(a2)
        beq.s   .cold
        move.w  Z_SX(a2),d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  Z_SY(a2),d0
        sub.w   #52,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.l  #$78000,SPR_SCALEX(a0)
        move.l  #$60000,SPR_SCALEY(a0)
        bsr     .flickers
        add.w   #40,d0
        move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.cold:  ; those far away
        lea     VID+VID_SPRITE+(FAR_SPRITE*VID_SPRITE_SIZE),a0
        lea     far_fires,a2
        move.w  far_lit,d6
        moveq   #11,d7
.fire:  clr.w   SPR_CTRL(a0)
        clr.w   VID_SPRITE_SIZE+SPR_CTRL(a0)
        tst.w   d6
        beq     .dark
        subq.w  #1,d6
        tst.w   (a2)
        bmi     .dark
        move.w  (a2)+,d0
        move.w  (a2)+,d1
        move.w  (a2)+,d2
        movem.w d0-d1,-(sp)
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        sub.w   #32,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        moveq   #0,d3
        move.w  d2,d3
        swap    d3
        lsr.l   #4,d3
        move.l  d3,SPR_SCALEX(a0)
        move.l  d3,SPR_SCALEY(a0)
        bsr.s   .flickers
        move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        movem.w (sp)+,d0-d1                     ; the fire itself
        subq.w  #1,d0
        subq.w  #2,d1
        swap    d0
        clr.w   d0
        swap    d1
        clr.w   d1
        move.l  d0,SPR_X(a0)
        move.l  d1,SPR_Y(a0)
        move.l  #spark,SPR_IMAGE(a0)
        move.w  #3,SPR_W(a0)
        move.w  #3,SPR_H(a0)
        move.l  d3,SPR_SCALEX(a0)
        add.l   d3,d3
        cmp.w   #12,d2
        bhs.s   .tall
        lsr.l   #1,d3
.tall:  move.l  d3,SPR_SCALEY(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .nf
.dark:  lea     2*VID_SPRITE_SIZE(a0),a0
.nf:    dbf     d7,.fire
        movem.l (sp)+,d0-d7/a0-a3
        rts
.flickers:                                      ; → D0 = how see-through a fire is just now
        move.w  clock,d0
        lsr.w   #2,d0
        add.w   d7,d0
        add.w   d7,d0
        and.w   #31,d0
        lea     flicker_way,a1
        move.b  (a1,d0.w),d0
        and.w   #15,d0
        lsl.w   #2,d0
        add.w   #14,d0
        rts

; The end: the beacon burns, and there is nothing for a while. Then one answers, far away; and another
END_TEXT        equ     170                     ; frames after it was lit: no one answers, …
END_FIRST       equ     540                     ; … then someone does …
END_SONG        equ     660
END_SHADE       equ     960                     ; … the shade comes to the warmth …
END_DAWN        equ     1240                    ; … it gets light …
END_WORDS       equ     1500
END_ALL         equ     2060                    ; … and that was it
the_end:
        move.w  jump_new,d6
        clr.w   joy_x
        clr.w   joy_y
        clr.w   jump_new
        move.w  waking,d0
        cmp.w   #END_ALL+10,d0
        bhs     .over
        addq.w  #1,waking
        cmp.w   #3,d0
        bne.s   .quiet
        rom     ROM_MUSICSTOP
        clr.l   song_now
        bra     .done
.quiet: cmp.w   #70,d0
        bne.s   .looks
        move.w  #5,facing                       ; (he turns to the hills)
        rts
.looks: cmp.w   #END_TEXT,d0
        bne.s   .nobody
        move.w  #1,end_text
        bra     write_texts
.nobody: cmp.w  #END_FIRST-60,d0
        bne.s   .waits
        clr.w   end_text
        bra     write_texts
.waits: cmp.w   #END_FIRST,d0
        blo     .done
        tst.w   d6                              ; Space: all of it at once
        beq.s   .one_by_one
        cmp.w   #END_ALL-1,d0
        bhs.s   .one_by_one
        move.w  #11,far_lit
        move.w  #DAWN,dawn
        move.w  #END_ALL-1,waking
        lea     song_awake,a0
        bra     play_song
.one_by_one:
        cmp.w   #END_SONG,d0
        bne.s   .sung
        lea     song_awake,a0
        bsr     play_song
.sung:  move.w  far_lit,d1                      ; the next fire
        cmp.w   #11,d1
        bhs.s   .alllit
        lea     answers,a0
        cmp.w   (a0,d1.w*2),d0
        blo.s   .alllit
        addq.w  #1,far_lit
        mulu.w  #6,d1
        lea     far_fires,a0
        move.w  (a0,d1.w),d1
        move.w  far_lit,d0
        lea     answer_notes-1,a0
        move.b  (a0,d0.w),d0
        ext.w   d0
        move.w  d0,sfx_tune
        moveq   #SFX_BELL2,d0
        bsr     sfx_at
        clr.w   sfx_tune
        rts
.alllit: cmp.w  #END_DAWN,d0
        blo.s   .words
        cmp.w   #DAWN,dawn
        bhs.s   .words
        move.w  d0,d1
        and.w   #15,d1
        bne.s   .words
        addq.w  #1,dawn
.words: cmp.w   #END_WORDS,d0
        bne.s   .told
        move.w  #2,end_text
        bra     write_texts
.told:  cmp.w   #END_ALL,d0
        bne.s   .done
        move.w  #3,end_text
        bra     write_texts
.done:  rts
.over:  tst.w   d6
        beq.s   .done
        move.w  #1,go_to                        ; (to the title)
        rts

; The words up there are sprites, so that the night does not lie over them
tower_words:
        move.l  #VID+VID_PALETTE+(C_TEXT*4),a0
        move.l  #$FFEDE2CC,(a0)+
        move.l  #$FFFFB848,(a0)+
        move.l  #VID+VID_SPRITE+(WORD_SPRITE*VID_SPRITE_SIZE),svc_next
        move.l  #svc_images,svc_image
        move.w  end_text,d7
        move.l  room_name,a0
        cmp.w   #3,d7
        bne.s   .name
        lea     txt_end,a0
.name:  moveq   #14,d1
        moveq   #8,d2
        moveq   #C_TEXT,d3
        moveq   #2,d4
        moveq   #0,d5
        bsr     svc_print
        cmp.w   #3,d7
        beq.s   .totals
        tst.w   d7
        bne.s   .middle
        lea     txt_beacon,a0
        tst.w   awake
        beq.s   .left
        bra     .rest
.middle: lea    txt_nobody,a0
        cmp.w   #1,d7
        beq.s   .says
        lea     txt_not_last,a0
.says:  move.w  #320,d1
        move.w  #330,d2
        moveq   #C_TEXT,d3
        moveq   #2,d4
        moveq   #1,d5
        bsr     svc_print
        bra.s   .rest
.totals: move.l floor_time,d0                   ; the whole keep
        add.l   total_time,d0
        move.w  outs,d1
        add.w   total_outs,d1
        bsr     time_words
        move.l  a1,-(sp)
        moveq   #14,d1
        move.w  #330,d2
        moveq   #C_TEXT,d3
        moveq   #2,d4
        moveq   #0,d5
        bsr     svc_print
        move.l  (sp)+,a0
        move.w  #320,d1
        moveq   #1,d5
        bsr     svc_print
        lea     txt_press,a0
        move.w  #626,d1
        moveq   #C_GOLD,d3
        moveq   #2,d5
        bsr     svc_print
        bra.s   .rest
.left:  moveq   #14,d1
        move.w  #330,d2
        moveq   #C_GOLD,d3
        moveq   #2,d4
        moveq   #0,d5
        bsr     svc_print
.rest:  move.l  svc_next,a0
.off:   cmp.l   #VID+VID_SPRITE+(FAR_SPRITE*VID_SPRITE_SIZE),a0
        bhs.s   .done
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .off
.done:  rts

; Leaving the tower: its sprites off
sky_off:
        lea     VID+VID_SPRITE+((SPRITES-GLINTS)*VID_SPRITE_SIZE),a0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        cmp.l   #VID+VID_SPRITE+(256*VID_SPRITE_SIZE),a0
        blo.s   .off
        lea     motes,a0                        ; (snow in the open is dust in a room: from the start)
        move.w  #(DUST*4)-1,d0
.motes: clr.l   (a0)+
        dbf     d0,.motes
        rts

; --- The operator's menu -----------------------------------------------------------------------------
;
; Left, right, left, right, up, up, down on the title, as in the other games. It lies over the title, which goes on behind
; it: up and down choose a line, left and right change it, Space does what it says (the sound test plays its sound); Esc,
; or EXIT, goes back. Kept in wick.cfg.

OPT_START       equ     0                       ; which floor a game starts on
OPT_GOD         equ     1                       ; 1: nothing hurts him
OPT_LOSS        equ     2                       ; what each danger takes: 50 + 50n %
OPT_GROW        equ     3                       ; how fast his flame grows by itself: never, slowly, as it comes, fast
OPT_DRIPS       equ     4                       ; how often they fall: never, seldom, as they come, often
OPT_WIND        equ     5                       ; how long the gusts are: none, short, as they come, long
OPT_SHADES      equ     6                       ; how fast the shades are: none, 75 %, 100 %, 125 %, 150 %
OPT_WATER       equ     7                       ; how fast it rises and falls: slowly, as it comes, fast
OPT_DARK        equ     8                       ; how dark the night is: dim, as it comes, dark, black
OPT_MUSIC       equ     9                       ; 1: heard
OPT_SOUND       equ     10                      ; the sound test's
OPTS            equ     12
OPTS_MAGIC      equ     $574B4F31               ; "WKO1"
LEVEL_FROM      equ     OPT_LOSS                ; a difficulty is these seven at once
LEVEL_N         equ     7
SVC_SPRITE      equ     WORD_SPRITE             ; the menu's sprites, from this one
SVC_SPRITES     equ     (256-SVC_SPRITE)
C_TEXT          equ     220                     ; (the water's colours, that the title does not need)
C_GOLD          equ     221
C_PANEL         equ     222

; → D0 = what was pressed just now: 1 left, 2 right, 4 up, 8 down, 16 Space. Changes D1
new_keys:
        move.w  arrows,d0
        move.w  arrows_were,d1
        move.w  d0,arrows_were
        not.w   d1
        and.w   d1,d0
        tst.w   jump_new
        beq.s   .done
        or.w    #16,d0
.done:  rts

; D0 = new_keys' → Z clear: the code has just been keyed. Changes D0 – D2, A0, A1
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

service_open:
        lea     code_keys,a0                    ; (next time from its start)
        moveq   #CODE_LEN-1,d0
.forget: clr.b  (a0)+
        dbf     d0,.forget
        clr.w   svc_line
        clr.w   svc_done
        move.w  #1,service
        lea     VID+VID_PALETTE+(C_TEXT*4),a0
        move.l  #$FFEDE2CC,(a0)+
        move.l  #$FFFFB848,(a0)+
        move.l  #$B80A0710,(a0)+
        moveq   #SFX_LIGHT,d0
        bsr     sfx
        bra     svc_text

service_close:
        clr.w   service
        lea     VID+VID_SPRITE+(SVC_SPRITE*VID_SPRITE_SIZE),a0
        move.w  #SVC_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        bra     save_options

; Every frame it is open
service_frame:
        tst.w   svc_done                        ; (DONE is seen a while)
        beq.s   .still
        subq.w  #1,svc_done
        bne.s   .still
        bsr     svc_text
.still: bsr     new_keys
        clr.w   jump_new                        ; (no game from here)
        move.w  d0,d5
        bne.s   .some
        rts
.some:  move.w  svc_line,d6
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
        moveq   #SFX_STEP,d0
        bsr     sfx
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
        beq     service_close
        move.l  d0,a0
        jsr     (a0)
        move.w  #60,svc_done
        moveq   #SFX_LIGHT,d0
        bsr     sfx
        bra.s   .text
.test:  cmp.w   #OPT_SOUND,MI_OPT(a2)
        bne.s   .text
        moveq   #0,d0
        move.b  opts+OPT_SOUND,d0
        bsr     sfx
.text:  bra     svc_text

; A2 = a line, D1 = 1 or -1: its setting one on or back. Changes D0 – D3, A0, A1
svc_change:
        cmp.w   #MK_ACTION,MI_KIND(a2)
        beq     .done
        cmp.w   #MK_LEVEL,MI_KIND(a2)
        beq.s   .level
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d2
        move.b  (a0),d2
        add.w   d1,d2
        move.w  MI_COUNT(a2),d0
        bne.s   .known
        bsr     count_floors                    ; (as many as there are)
.known: cmp.w   d0,d2                           ; (-1 is too large as well)
        bhs.s   .done
        move.b  d2,(a0)
        bra.s   .set
.level: bsr     which_level                     ; a difficulty: all it is made of
        tst.w   d0
        bpl.s   .from
        moveq   #1,d0                           ; (from a setting of one's own: to the normal one)
        moveq   #0,d1
.from:  add.w   d1,d0
        cmp.w   #LEVELS_N,d0
        bhs.s   .done
        mulu.w  #LEVEL_N,d0
        lea     level_opts,a0
        add.w   d0,a0
        lea     opts+LEVEL_FROM,a1
        moveq   #LEVEL_N-1,d2
.copy:  move.b  (a0)+,(a1)+
        dbf     d2,.copy
.set:   bsr     use_options
        moveq   #SFX_JUMP,d0
        bsr     sfx
.done:  rts

; → D0 = which difficulty the settings are, or -1. Changes A0, A1, D2, D3
which_level:
        lea     level_opts,a0
        moveq   #0,d0
.one:   lea     opts+LEVEL_FROM,a1
        moveq   #0,d3
        moveq   #LEVEL_N-1,d2
.same:  cmpm.b  (a0)+,(a1)+
        beq.s   .alike
        moveq   #1,d3
.alike: dbf     d2,.same
        tst.w   d3
        beq.s   .found
        addq.w  #1,d0
        cmp.w   #LEVELS_N,d0
        blo.s   .one
        moveq   #-1,d0
.found: rts

; → D0 = how many floors there are
count_floors:
        move.l  a0,-(sp)
        lea     floor_list,a0
        moveq   #-1,d0
.one:   addq.w  #1,d0
        tst.l   (a0)+
        bne.s   .one
        move.l  (sp)+,a0
        rts

svc_factory:
        lea     opts_default,a0
        lea     opts,a1
        moveq   #OPTS-1,d0
.copy:  move.b  (a0)+,(a1)+
        dbf     d0,.copy

; The settings into what the game goes by: the night's darkness, the song on or off
use_options:
        movem.l d0-d7/a0-a4,-(sp)
        moveq   #0,d0
        move.b  opts+OPT_DARK,d0
        cmp.w   dark_now,d0
        beq.s   .dark
        move.w  d0,dark_now
        lsl.w   #3,d0                           ; how much of its light each of the four darker levels has, %
        lea     darkness,a0
        add.w   d0,a0
        move.l  night_light,a1
        lea     light_now,a2
        moveq   #7,d7
.level: moveq   #100,d2
        cmp.w   #4,d7
        blt.s   .fire
        move.w  (a0)+,d2
.fire:  moveq   #2,d6
.part:  move.w  (a1)+,d1
        mulu.w  d2,d1
        divu.w  #100,d1
        move.w  d1,(a2)+
        dbf     d6,.part
        dbf     d7,.level
        lea     palettes,a0
        move.l  #light_now,light_from
        bsr     make_palettes
.dark:  tst.b   opts+OPT_MUSIC
        bne.s   .song
        rom     ROM_MUSICSTOP
        clr.l   song_now
        bra.s   .done
.song:  tst.w   on_title
        beq.s   .done
        lea     song,a0
        bsr     play_song
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The menu's words, as sprites. Changes D0 – D7, A0 – A4
svc_text:
        move.l  #VID+VID_SPRITE+(SVC_SPRITE*VID_SPRITE_SIZE),svc_next
        move.l  #svc_images,svc_image
        move.l  svc_next,a0                     ; the panel: one dark square as large as the screen (it grows from its
        clr.w   SPR_ALPHA(a0)                   ; middle)
        move.l  #((SW/2-4)<<16),SPR_X(a0)
        move.l  #((SH/2-4)<<16),SPR_Y(a0)
        move.l  #svc_panel,SPR_IMAGE(a0)
        move.w  #8,SPR_W(a0)
        move.w  #8,SPR_H(a0)
        move.l  #(80<<16),SPR_SCALEX(a0)
        move.l  #(45<<16),SPR_SCALEY(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        add.l   #VID_SPRITE_SIZE,svc_next
        lea     txt_service,a0
        move.w  #320,d1
        move.w  #14,d2
        moveq   #C_GOLD,d3
        moveq   #2,d4
        moveq   #1,d5                           ; (its middle there)
        bsr     svc_print
        lea     txt_svc_keys,a0
        move.w  #320,d1
        move.w  #334,d2
        moveq   #C_TEXT,d3
        moveq   #1,d4
        moveq   #1,d5
        bsr     svc_print
        lea     svc_items,a2
        moveq   #0,d7
.item:  move.w  d7,d6
        mulu.w  #20,d6
        add.w   #46,d6
        moveq   #C_TEXT,d3
        cmp.w   svc_line,d7
        bne.s   .plain
        moveq   #C_GOLD,d3                      ; the one chosen: gold, with >
        lea     txt_mark,a0
        move.w  #112,d1
        move.w  d6,d2
        moveq   #2,d4
        moveq   #0,d5
        bsr     svc_print
.plain: move.l  MI_LABEL(a2),a0
        move.w  #132,d1
        move.w  d6,d2
        moveq   #2,d4
        moveq   #0,d5
        bsr     svc_print
        bsr     svc_value                       ; A0: its value
        move.w  #528,d1
        move.w  d6,d2
        moveq   #2,d4
        moveq   #2,d5                           ; (its end there)
        bsr     svc_print
        lea     MI_SIZE(a2),a2
        addq.w  #1,d7
        cmp.w   #SVC_ITEMS,d7
        blo.s   .item
        move.l  svc_next,a0                     ; those not needed now
.rest:  cmp.l   #VID+VID_SPRITE+(256*VID_SPRITE_SIZE),a0
        bhs.s   .done
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .rest
.done:  rts

; A2 = a line, D7 = its number → A0 = its value's words. Changes D0 – D2, D4, A1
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
.set:   cmp.w   #MK_LEVEL,MI_KIND(a2)
        bne.s   .one
        move.l  d3,-(sp)
        bsr     which_level
        move.l  (sp)+,d3
        lea     sn_level,a0
        move.l  4(a0,d0.w*4),a0                 ; (-1: one's own)
        rts
.one:   lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d0
        move.b  (a0),d0
        cmp.w   #MK_FLOOR,MI_KIND(a2)
        bne.s   .names
        lea     floor_list,a0
        move.l  (a0,d0.w*4),a0
        move.l  FL_NAME(a0),a0
        rts
.names: cmp.w   #MK_NAMES,MI_KIND(a2)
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

; Text A0 at D1, D2 in colour D3, D4 times the size of the ROM's letters; D5: 0 it starts there, 1 has its middle there,
; 2 ends there. In as many sprites as it takes, 64 pixels each
svc_print:
        tst.b   (a0)
        bne.s   .some
        rts
.some:  movem.l d0-d7/a0-a4,-(sp)
        movem.l d1-d5/a0,-(sp)
        lea     svc_canvas,a0
        move.w  #(256*12/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        lea     svc_canvas,a0
        move.l  #256,d1
        move.l  #256,d2
        moveq   #12,d3
        rom     ROM_GFXCANVAS
        move.l  20(sp),a0
        move.l  8(sp),d3
        moveq   #0,d1
        moveq   #1,d2
        moveq   #1,d4                           ; (bold)
        rom     ROM_GFXTEXT
        movem.l (sp)+,d1-d5/a0
        move.w  #255,d6                         ; how wide it is
.column: lea    svc_canvas,a0
        add.w   d6,a0
        moveq   #11,d0
.look:  tst.b   (a0)
        bne.s   .wide
        lea     256(a0),a0
        dbf     d0,.look
        dbf     d6,.column
.wide:  addq.w  #1,d6
        move.w  d6,d0
        mulu.w  d4,d0
        subq.w  #1,d5
        bmi.s   .placed
        bne.s   .ends
        lsr.w   #1,d0
.ends:  sub.w   d0,d1
.placed: move.w d4,d0                           ; (each sprite grows from its middle)
        subq.w  #1,d0
        move.w  d0,d5
        lsl.w   #5,d0
        add.w   d0,d1
        mulu.w  #6,d5
        add.w   d5,d2
        swap    d1
        clr.w   d1
        swap    d2
        clr.w   d2
        swap    d4
        clr.w   d4
        lea     svc_canvas,a2
.piece: move.l  svc_next,a0
        cmp.l   #VID+VID_SPRITE+(256*VID_SPRITE_SIZE),a0
        bhs.s   .done
        move.l  svc_image,a1
        move.l  a1,SPR_IMAGE(a0)
        move.l  a2,a3
        moveq   #11,d0
.row:   moveq   #15,d7
.four:  move.l  (a3)+,(a1)+
        dbf     d7,.four
        lea     256-64(a3),a3
        dbf     d0,.row
        move.l  a1,svc_image
        clr.w   SPR_ALPHA(a0)
        move.l  d1,SPR_X(a0)
        move.l  d2,SPR_Y(a0)
        move.w  #64,SPR_W(a0)
        move.w  #12,SPR_H(a0)
        move.l  d4,SPR_SCALEX(a0)
        move.l  d4,SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  a0,svc_next
        lea     64(a2),a2
        move.l  d4,d0                           ; 64 of them on
        lsl.l   #6,d0
        add.l   d0,d1
        sub.w   #64,d6
        bgt.s   .piece
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; The settings from wick.cfg; none there, or not settings: as the game comes
load_options:
        move.w  #-1,dark_now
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
.item:  cmp.w   #MK_LEVEL,MI_KIND(a2)
        bhs.s   .next
        lea     opts,a0
        add.w   MI_OPT(a2),a0
        moveq   #0,d1
        move.b  (a0),d1
        move.w  MI_COUNT(a2),d0
        bne.s   .known
        bsr     count_floors
.known: cmp.w   d0,d1
        bhs.s   .new
.next:  lea     MI_SIZE(a2),a2
        dbf     d7,.item
        bra     use_options
.new:   bra     svc_factory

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

; --- Sounds ----------------------------------------------------------------------------------------------

SFX_STEP        equ     0
SFX_JUMP        equ     1
SFX_LAND        equ     2
SFX_PUSH        equ     3
SFX_LIGHT       equ     4
SFX_DRIP        equ     5
SFX_HISS        equ     6
SFX_WIND        equ     7
SFX_OUT         equ     8
SFX_SHADE       equ     9
SFX_MELT        equ     10
SFX_GATE        equ     11
SFX_THUD        equ     12
SFX_SPLASH      equ     13
SFX_FLAP        equ     14
SFX_SQUEAK      equ     15
SFX_CREAK       equ     16
SFX_BELL        equ     17
SFX_BELL2       equ     18
SFX_VOICES      equ     19
SFX_VOICE       equ     10                      ; (the song has the first 8)
X_WAVE          equ     0                       ; W
X_FRAMES        equ     2                       ; W  how long until it is let go
X_PITCH         equ     4                       ; L  semitones, 16.16
X_SLIDE         equ     8                       ; L  … and what it changes a frame
X_VOLUME        equ     12                      ; L  percent, 16.16
X_ATTACK        equ     16                      ; L  ms
X_DECAY         equ     20                      ; L  ms
X_CUTOFF        equ     24                      ; L  Hz
X_RELEASE       equ     28                      ; L  ms
X_SIZE          equ     32

; Sound D0, heard from where Wick is on the screen; or from D1 there
sfx:    move.w  light_x,sfx_x
        bra.s   sound
sfx_at: move.w  d1,sfx_x
sound:  movem.l d0-d2/a0-a2,-(sp)
        ext.l   d0
        move.l  d0,d2
        lsl.l   #8,d2
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        add.l   d2,a0
        move.l  d0,d2
        lsl.l   #5,d2
        lea     effects,a1
        add.l   d2,a1
        lea     sfx_left,a2
        move.w  X_FRAMES(a1),(a2,d0.l*2)
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.w  sfx_x,d1
        sub.w   #OX,d1
        muls.w  #13000,d1
        move.l  d1,AUD_PAN(a0)
        moveq   #0,d0
        move.w  X_WAVE(a1),d0
        move.l  d0,AUD_WAVE(a0)
        bsr     random                          ; (never quite the same twice)
        and.l   #$FFFF,d0
        move.w  sfx_tune,d1                     ; (and higher, if someone says so)
        swap    d1
        clr.w   d1
        add.l   d1,d0
        add.l   X_PITCH(a1),d0
        move.l  d0,AUD_PITCH(a0)
        move.l  X_VOLUME(a1),AUD_VOLUME(a0)
        move.l  X_ATTACK(a1),AUD_ATTACK(a0)
        move.l  X_DECAY(a1),AUD_DECAY(a0)
        move.l  X_CUTOFF(a1),AUD_CUTOFF(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  X_RELEASE(a1),AUD_RELEASE(a0)
        move.l  #45<<16,AUD_REVERB_SEND(a0)     ; it is a keep of stone
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; Every frame: the pitch of those that sound goes on sliding
sounds: lea     AUD+(SFX_VOICE*AUD_VOICE),a0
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
.next:  lea     AUD_VOICE(a0),a0
        lea     X_SIZE(a1),a1
        dbf     d7,.voice
        rts

        data

song:       incbin  "wick.n68s"
            even
song_awake: incbin  "awake.n68s"
            even
pieces:     incbin  "pieces.bin"
            even
normals:    incbin  "normals.bin"
glow:       incbin  "glow.bin"
mote:       dc.b    208,209,209,255
spark:      dc.b    212,211,212,211,210,211,212,211,212
droplet:    dc.b    217,216,216,217
smoke:      dc.b    255,219,219,219,255, 219,218,218,218,219, 219,218,218,218,219, 219,218,218,218,219, 255,219,219,219,255
streak:     dc.b    215,215,255,255,255,255,255,255
            dc.b    255,255,215,214,255,255,255,255
            dc.b    255,255,255,255,214,214,255,255
            dc.b    255,255,255,255,255,255,213,213
            even
waves:      incbin  "waves.bin"
far:        incbin  "far.bin"
snow_dot:   dc.b    213,214,214,215
answer_notes: dc.b  3,10,7,15,12,10,15,19,17,22,27,0
answers:    dc.w    END_FIRST,700,820,920,1000,1064,1112,1148,1174,1194,1210
glint:      dc.b    0,212,211,210,210,211,212,0, 0,0,212,211,211,212,0,0
; A crest as it goes by; how the streaks in the water sway
crests:     dc.b    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            dc.b    0,0,0,1,4,9,16,26,40,55,74,96,122,150,182,217,255,217,182,150,122,96,74,55,40,26,16,9,4,1,0,0
            dc.b    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
sway:       dc.b    6,10,13,15,15,15,13,12,10,9,8,8,8,8,8,7,6,4,1,-3,-8,-12,-16,-20,-22,-23,-22,-19,-15,-10,-5,1
blur:       dc.b    -11,1,-8,4, 7,-5,10,-2, -7,5,-10,2, 11,-1,8,-4
            even
tide_speeds: dc.w   170,256,370
sines:      dc.b    0,12,25,37,49,60,71,81,90,98,106,112,117,122,125,126,127,126,125,122,117,112,106,98,90,81,71,60,49,37,25,12
            dc.b    0,-12,-25,-37,-49,-60,-71,-81,-90,-98,-106,-112,-117,-122,-125,-126,-127,-126,-125,-122,-117,-112,-106,-98,-90,-81,-71,-60,-49,-37,-25,-12
bell_swing: dc.b    1,2,1,0
bursts:     dc.l    $1200,spark                 ; what pulls it down, its picture, how wide that is
            dc.w    3,0
            dc.l    $1800,droplet
            dc.w    2,0
            dc.l    -$100,smoke
            dc.w    5,0
; The eight ways he looks, along x and y
looks_x:    dc.w    10,0, 7,7, 0,10, -7,7, -10,0, -7,-7, 0,-10, 7,-7

; What a room can have in it: its piece, its box from its corner, and what it does
K_PIECE         equ     0                       ; L
K_X0            equ     4                       ; W
K_Y0            equ     6
K_Z0            equ     8
K_X1            equ     10
K_Y1            equ     12
K_Z1            equ     14
K_FLAGS         equ     16                      ; W  BF_PUSH, BF_LIFT, 4 a brazier, 8 a letter
K_SIZE          equ     18
kinds:      dc.l    pieces+P_BLOCK0
            dc.w    0,0,0,64,64,64,0
            dc.l    pieces+P_BLOCK1
            dc.w    0,0,0,64,64,64,0
            dc.l    pieces+P_BLOCK2
            dc.w    0,0,0,64,64,64,0
            dc.l    pieces+P_SLAB
            dc.w    0,0,0,64,64,32,0
            dc.l    pieces+P_CUBE
            dc.w    0,0,0,32,32,32,0
            dc.l    pieces+P_PILLAR
            dc.w    14,14,0,50,50,140,0
            dc.l    pieces+P_CRATE
            dc.w    0,0,0,56,56,56,BF_PUSH
            dc.l    pieces+P_BRAZIER
            dc.w    14,14,0,50,50,48,4
            dc.l    pieces+P_SLAB
            dc.w    0,0,0,64,64,32,BF_LIFT
            dc.l    pieces+P_BIG_W              ; (the title's letters: their cubes in cubes_W …, eight units in)
            dc.w    8,0,0,120,24,132,8
            dc.l    pieces+P_BIG_I
            dc.w    8,0,0,120,24,132,8
            dc.l    pieces+P_BIG_C
            dc.w    8,0,0,120,24,132,8
            dc.l    pieces+P_BIG_K
            dc.w    8,0,0,120,24,132,8
            dc.l    pieces+P_BARREL
            dc.w    8,8,0,56,56,52,0
            dc.l    pieces+P_TABLE
            dc.w    0,0,0,128,64,48,0
            dc.l    pieces+P_POT
            dc.w    12,12,0,52,52,38,0
            dc.l    pieces+P_CASE
            dc.w    0,0,0,64,64,128,0
            dc.l    pieces+P_CASELOW
            dc.w    0,0,0,64,64,64,0
            dc.l    pieces+P_BOOKS
            dc.w    0,0,0,32,32,32,0
            dc.l    pieces+P_DESK
            dc.w    0,0,0,128,64,48,0
            dc.l    pieces+P_GLOBE
            dc.w    14,14,0,50,50,58,0
            dc.l    pieces+P_TRUNK
            dc.w    0,0,0,64,64,32,0
            dc.l    pieces+P_BEAM
            dc.w    0,0,0,64,24,20,0
            dc.l    pieces+P_CRENELX
            dc.w    0,0,0,64,16,18,0
            dc.l    pieces+P_CRENELY
            dc.w    0,0,0,16,64,18,0
            dc.l    0
            dc.w    12,0,0,52,16,48,0
            dc.l    0
            dc.w    0,12,0,16,52,48,0
            dc.l    pieces+P_PYRE
            dc.w    0,0,0,64,64,60,4
BLOCK           equ     0
RIBBED          equ     1
CARVED          equ     2
SLAB            equ     3
CUBE            equ     4
PILLAR          equ     5
CRATE           equ     6
BRAZIER         equ     7
LIFT            equ     8
BIG_W           equ     9
BIG_I           equ     10
BIG_C           equ     11
BIG_K           equ     12
BARREL          equ     13
DINNER          equ     14                      ; (a table laid, two cells along x)
POT             equ     15
CASE            equ     16                      ; (a bookcase, as high as two blocks; …
CASELOW         equ     17                      ; … as one)
BOOKS           equ     18
DESK            equ     19                      ; (two cells along x)
GLOBE           equ     20
TRUNK           equ     21
BEAM            equ     22                      ; (along x)
CRENEL_X        equ     23                      ; a cell of a battlement along x: the low wall, …
CRENEL_Y        equ     24
MERLON_X        equ     25                      ; … and what stands up from it, that is in the way only
MERLON_Y        equ     26
PYRE            equ     27                      ; the beacon
DRIP            equ     28                      ; (dangers: a drip, its pool in the middle of the place given; …
DRAUGHT_X       equ     29                      ; … a draught from a window in the west wall, along x; …
DRAUGHT_Y       equ     30                      ; … from one in the north wall, along y; …
SHADE           equ     31                      ; … a shade, and where it lurks)
RUG             equ     32                      ; (it lies on the floor, four half cells by three)
BAT             equ     33                      ; a bat, asleep under a beam at the same place
BELL            equ     34                      ; a bell, its rope down from it
LOOSE           equ     35                      ; a loose plank, its top there
HATCH           equ     36                      ; a hatch in the floor
STORM           equ     37                      ; the wind right across, from the west
GATE_W          equ     38                      ; the way up, in the doorway of the west wall (at 0,6) …
GATE_N          equ     39                      ; … or of the north (at 6,0)
RAFT_X          equ     40                      ; a raft along x, along y
RAFT_Y          equ     41
WATER           equ     42
TIDE            equ     43
gate_pieces: dc.l   pieces+P_GATEL,pieces+P_SIGNL,pieces+P_STAIRL
            dc.l    pieces+P_GATER,pieces+P_SIGNR,pieces+P_STAIRR

; The rooms: the name; the doorways (1 west, 2 east, 4 north, 8 south), the walls' pattern; where each leads; and
; what is in it: a thing, and where in halves of a cell (0 – 15, 0 – 15, up from 0); 255 ends it
WEST            equ     1
EAST            equ     2
NORTH           equ     4
SOUTH           equ     8
OPEN            equ     8                       ; (with the pattern: no walls, only the sky; …
TILED           equ     16                      ; … a floor of glazed tiles, …
PANS            equ     32                      ; … shelves with pots and pans, …
WOOD            equ     64                      ; … a floor of boards, …
TIMBER          equ     128                     ; … walls of them)
ICE             equ     (TILED|WOOD)            ; (both: a floor of ice, which he slides on)
UP              equ     -1                      ; (where a gate leads)
STAIRS          equ     7                       ; the room between two floors; 0 is the title's

; The floors, one after another, as many as one likes; a 0 ends them. Of each: its name, its rooms (1 – 6 of them, with up
; to 4 braziers in each), how many braziers there are, where he starts (the room, units along x and y, which of the eight
; ways he looks), and the room that has the gate
FL_NAME         equ     0                       ; L
FL_ROOMS        equ     4                       ; L
FL_FIRES        equ     8                       ; W
FL_ROOM         equ     10
FL_X            equ     12
FL_Y            equ     14
FL_FACING       equ     16
FL_GATE         equ     18
FL_Z            equ     20                      ; W  (and how high he starts)
FL_LIGHT        equ     22                      ; L  its own light at night, or 0 for room_light
floor_list: dc.l    floor_1,floor_2,floor_3,floor_ice,floor_4
            dc.l    0
floor_1:    dc.l    txt_floor1,rooms_1
            dc.w    5, 1,256,330,1, 1, 0
            dc.l    0
floor_2:    dc.l    txt_floor2,rooms_2
            dc.w    6, 1,32,224,0, 1, 32
            dc.l    0
floor_3:    dc.l    txt_floor3,rooms_3
            dc.w    6, 1,60,224,0, 1, 0
            dc.l    0
floor_ice:  dc.l    txt_floor_ice,rooms_ice
            dc.w    9, 1,256,330,1, 1, 0
            dc.l    room_light_cold
floor_4:    dc.l    txt_floor4,rooms_4          ; (the top: no gate, and the end)
            dc.w    1, 1,192,288,0, 0, 0
            dc.l    0
rooms_1:    dc.l    room_hall,room_store,room_chapel,room_well

rooms_2:    dc.l    room_kitchen,room_pantry,room_bath,room_cistern

; The second floor has burst its cistern: water in all its rooms, and the doorways a step up. (WATER: how high it stands,
; units; TIDE: from – and 16 more –, to; a raft: where it starts, and how far it goes. These before all else.)
room_kitchen: dc.l  txt_kitchen
            dc.b    EAST|NORTH|WEST,1|TILED|PANS
            dc.b    UP,2,3,0
            dc.b    WATER,26,0,0, RAFT_X,2,6,10
            dc.b    SLAB,0,6,0, SLAB,14,6,0, SLAB,6,0,0, SLAB,6,3,0
            dc.b    DINNER,8,10,0, BRAZIER,12,10,0, BARREL,2,2,0, BARREL,3,12,0, BARREL,1,13,0, POT,12,1,0, CUBE,14,14,0
            dc.b    DRIP,10,4,0, GATE_W,0,6,0
            dc.b    255
            even
room_pantry: dc.l   txt_pantry
            dc.b    WEST|NORTH,3|TILED|PANS
            dc.b    1,0,4,0
            dc.b    WATER,26,0,0
            dc.b    SLAB,0,6,0, SLAB,6,0,0, CUBE,3,7,0, CUBE,5,8,0, BARREL,7,8,0, DINNER,9,5,0, CUBE,8,4,0
            dc.b    CUBE,11,8,0, BARREL,12,10,0, SLAB,12,13,0, BRAZIER,14,13,0
            dc.b    BLOCK,14,2,0, BRAZIER,14,2,2, SLAB,12,3,0
            dc.b    CRATE,3,12,0, BARREL,2,1,0, POT,14,8,0, SHADE,6,13,0
            dc.b    255
            even
room_bath:  dc.l    txt_bath
            dc.b    EAST|SOUTH,6|TILED
            dc.b    0,4,0,1
            dc.b    WATER,26,0,0, RAFT_Y,6,4,8
            dc.b    SLAB,14,6,0, CUBE,12,6,0, CUBE,10,7,0, SLAB,8,6,0, SLAB,6,14,0, SLAB,6,2,0, BRAZIER,8,2,0
            dc.b    PILLAR,3,7,0, PILLAR,3,11,0, PILLAR,11,11,0, PILLAR,11,2,0, CUBE,2,2,0, CUBE,14,14,0
            dc.b    DRAUGHT_X,0,8,0, DRIP,10,7,0
            dc.b    255
            even
room_cistern: dc.l  txt_cistern
            dc.b    WEST|SOUTH,4
            dc.b    3,0,0,2
            dc.b    TIDE,8,84,0, RAFT_X,2,8,8
            dc.b    SLAB,0,6,0, BLOCK,0,8,0, SLAB,6,14,0
            dc.b    SLAB,10,0,0, BLOCK,12,0,0, RIBBED,14,0,0, SLAB,14,0,2, RIBBED,14,2,0, BRAZIER,14,2,2
            dc.b    RIBBED,2,10,0, CARVED,2,10,2, BRAZIER,2,10,4
            dc.b    PILLAR,4,1,0, PILLAR,13,11,0, CUBE,14,14,0, DRIP,9,6,0
            dc.b    255
            even

rooms_3:    dc.l    room_library,room_reading,room_attic,room_loft

; The third floor: books, and the attic over them, with bats under its beams
room_library: dc.l  txt_library
            dc.b    EAST|NORTH|WEST,1|WOOD
            dc.b    UP,2,3,0
            dc.b    RUG,3,5,0
            dc.b    CASE,0,0,0, CASE,0,2,0, CASELOW,0,4,0, CASE,0,9,0, CASE,0,11,0, CASELOW,0,13,0
            dc.b    CASE,2,0,0, CASE,4,0,0, CASELOW,8,0,0, CASE,10,0,0, CASE,12,0,0, CASE,14,0,0
            dc.b    CASELOW,6,9,0, CASE,8,9,0, CASE,10,9,0, BRAZIER,10,9,4
            dc.b    DESK,3,13,0, GLOBE,13,12,0, BOOKS,9,13,0, BOOKS,14,3,0
            dc.b    BEAM,6,13,6, BAT,7,13,6, BEAM,11,5,6, BAT,12,5,6, GATE_W,0,6,0
            dc.b    255
            even
room_reading: dc.l  txt_reading
            dc.b    WEST|NORTH,6|WOOD
            dc.b    1,0,4,0
            dc.b    RUG,5,10,0
            dc.b    CASE,14,0,0, CASE,12,2,0, BRAZIER,12,2,4, CASELOW,10,2,0, BOOKS,9,3,0, CASE,8,0,0, CASE,0,0,0, CASE,2,0,0
            dc.b    DESK,9,6,0, GLOBE,1,3,0, CASE,0,13,0, CASELOW,2,14,0, BOOKS,4,15,0
            dc.b    CRATE,3,8,0, CASE,11,10,0, BRAZIER,13,13,0, BOOKS,15,11,0
            dc.b    DRAUGHT_X,0,8,0, SHADE,9,13,0, BEAM,5,5,6, BAT,6,5,6
            dc.b    255
            even
room_attic: dc.l    txt_attic
            dc.b    EAST|SOUTH,0|WOOD|TIMBER
            dc.b    0,4,0,1
            dc.b    TRUNK,1,11,0, CASELOW,1,9,0, CASELOW,1,7,0, TRUNK,1,7,2, LOOSE,3,7,3, LOOSE,5,7,3
            dc.b    CASELOW,7,7,0, TRUNK,7,7,2, LOOSE,7,5,3, LOOSE,7,3,3, LOOSE,9,3,3, LOOSE,11,3,3
            dc.b    CASELOW,13,3,0, TRUNK,13,3,2, CASELOW,13,1,0, TRUNK,13,1,2, BRAZIER,13,1,3
            dc.b    TRUNK,12,12,0, BARREL,14,12,0, CUBE,12,14,0, GLOBE,2,1,0, DRIP,10,11,0
            dc.b    BEAM,3,4,6, BAT,4,4,6, BEAM,10,6,6, BAT,11,6,6
            dc.b    255
            even
room_loft:  dc.l    txt_loft
            dc.b    WEST|SOUTH,1|WOOD|TIMBER
            dc.b    3,0,0,2
            dc.b    BELL,8,7,6
            dc.b    TRUNK,11,7,0, CASELOW,13,6,0, CASE,13,4,0, CASE,13,2,0, BRAZIER,13,2,4
            dc.b    BRAZIER,2,12,0, TRUNK,5,13,0, BOOKS,4,11,0, CASELOW,1,2,0, TRUNK,3,1,0, BARREL,12,12,0, BARREL,14,13,0
            dc.b    SHADE,3,9,0, SHADE,10,13,0
            dc.b    BEAM,5,3,6, BAT,6,3,6, BEAM,10,2,6, BAT,11,2,6, BEAM,10,10,6, BAT,11,10,6
            dc.b    255
            even

; The fourth floor is frozen: its floors are ice, where he slides and stops but slowly, and only on what stands on it
; (a slab, a crate) has he a hold. Icicles drip.
rooms_ice:  dc.l    room_frost,room_cellar,room_gallery,room_crypt

room_frost: dc.l    txt_frost
            dc.b    EAST|NORTH|WEST,1|ICE
            dc.b    UP,2,3,0
            dc.b    PILLAR,4,3,0, PILLAR,10,3,0, PILLAR,4,10,0, PILLAR,10,10,0
            dc.b    SLAB,5,13,0, SLAB,7,13,0, BRAZIER,7,13,1, BRAZIER,13,1,0, CUBE,14,14,0, CUBE,0,14,0
            dc.b    DRIP,7,7,0, DRIP,12,12,0, GATE_W,0,6,0
            dc.b    255
            even
room_cellar: dc.l   txt_cellar
            dc.b    WEST|NORTH,4|ICE
            dc.b    1,0,4,0
            dc.b    CRATE,3,4,0, CRATE,9,10,0, BARREL,13,13,0, CUBE,0,0,0, CUBE,1,0,0
            dc.b    BRAZIER,13,2,0, SLAB,2,12,0, SLAB,2,14,0, BRAZIER,2,14,1
            dc.b    DRAUGHT_Y,11,0,0, DRIP,10,6,0, SHADE,12,9,0
            dc.b    255
            even
; A window in the west wall: its gusts drive him over the ice, but a crate is a lee
room_gallery: dc.l  txt_gallery
            dc.b    EAST|SOUTH,6|ICE
            dc.b    0,4,0,1
            dc.b    PILLAR,3,2,0, PILLAR,11,2,0, PILLAR,11,11,0
            dc.b    BRAZIER,13,13,0, BRAZIER,2,12,0, BRAZIER,12,1,0, CRATE,5,8,0, CUBE,0,14,0, CUBE,0,15,0
            dc.b    DRAUGHT_X,0,8,0, SHADE,8,11,0, DRIP,8,4,0
            dc.b    255
            even
; Tombs, and a brazier up on a high stone: a crate pushed on the ice goes till it stops at the stone, and is a step up
room_crypt: dc.l    txt_crypt
            dc.b    WEST|SOUTH,3|ICE
            dc.b    3,0,0,2
            dc.b    CARVED,12,1,0, CARVED,12,1,2, BRAZIER,12,1,4, CRATE,12,8,0
            dc.b    SLAB,3,2,0, SLAB,3,10,0, SLAB,8,11,0, BRAZIER,2,13,0, CUBE,14,14,0, CUBE,15,14,0, CUBE,14,14,1
            dc.b    SHADE,9,8,0, SHADE,4,6,0, DRIP,7,6,0
            dc.b    255
            even

rooms_4:    dc.l    room_top

; The top of the tower, under the sky: a storm, a battlement to stand behind, and the beacon
room_top:   dc.l    txt_top
            dc.b    0,OPEN
            dc.b    0,0,0,0
            dc.b    CRENEL_X,4,4,0, MERLON_X,4,4,0, CRENEL_X,6,4,0, MERLON_X,6,4,0, CRENEL_X,8,4,0, MERLON_X,8,4,0, CRENEL_X,10,4,0, MERLON_X,10,4,0
            dc.b    CRENEL_Y,4,4,0, MERLON_Y,4,4,0, CRENEL_Y,4,6,0, MERLON_Y,4,6,0, CRENEL_Y,4,8,0, MERLON_Y,4,8,0, CRENEL_Y,4,10,0, MERLON_Y,4,10,0
            dc.b    CRENEL_X,4,11,0, MERLON_X,4,11,0, CRENEL_X,6,11,0, MERLON_X,6,11,0, CRENEL_X,8,11,0, MERLON_X,8,11,0, CRENEL_X,10,11,0, MERLON_X,10,11,0
            dc.b    CRENEL_Y,11,4,0, MERLON_Y,11,4,0, CRENEL_Y,11,6,0, MERLON_Y,11,6,0, CRENEL_Y,11,8,0, MERLON_Y,11,8,0, CRENEL_Y,11,10,0, MERLON_Y,11,10,0
            dc.b    BLOCK,7,5,0, PYRE,7,5,2, SLAB,7,7,0, HATCH,5,8,0, CUBE,5,5,0, BARREL,9,5,0
            dc.b    STORM,0,0,0, SHADE,10,9,0
            dc.b    255
            even

room_stairs: dc.l   txt_none
            dc.b    0,6
            dc.b    0,0,0,0
            dc.b    SLAB,10,0,0, BLOCK,8,0,0, RIBBED,6,0,0, SLAB,6,0,2, BLOCK,4,0,0, CARVED,4,0,2, RIBBED,2,0,0, BLOCK,2,0,2
            dc.b    BLOCK,0,0,0, RIBBED,0,0,2, BRAZIER,8,7,0, PILLAR,2,12,0, PILLAR,12,10,0, CUBE,4,14,0, CUBE,5,14,0, CUBE,4,14,1
            dc.b    DRAUGHT_X,0,8,0
            dc.b    255
            even

room_title: dc.l    txt_none
            dc.b    0,0
            dc.b    0,0,0,0
            dc.b    BRAZIER,2,12,0
            dc.b    BIG_W,0,7,0, BIG_I,4,7,0, BIG_C,8,7,0, BIG_K,12,7,0
            dc.b    255
            even
room_hall:  dc.l    txt_hall
            dc.b    EAST|NORTH|WEST,1
            dc.b    UP,2,3,0
            dc.b    PILLAR,2,2,0, PILLAR,10,2,0, PILLAR,4,12,0, PILLAR,10,10,0
            dc.b    BRAZIER,12,13,0, SLAB,0,12,0, BLOCK,0,14,0, CUBE,4,14,0, CRATE,12,4,0
            dc.b    DRIP,11,7,0, DRIP,7,4,0, GATE_W,0,6,0
            dc.b    255
            even
room_store: dc.l    txt_store
            dc.b    WEST|NORTH,4
            dc.b    1,0,4,0
            dc.b    CARVED,12,2,0, CARVED,12,2,2, BRAZIER,12,2,4
            dc.b    CRATE,8,8,0, CRATE,3,12,0, SLAB,14,10,0, RIBBED,14,12,0, CUBE,13,14,0, CUBE,12,14,0, CUBE,13,14,1
            dc.b    BRAZIER,2,2,0
            dc.b    SHADE,12,11,0
            dc.b    255
            even
room_chapel: dc.l   txt_chapel
            dc.b    EAST|SOUTH,6
            dc.b    0,4,0,1
            dc.b    SLAB,2,8,0, BLOCK,2,6,0, BLOCK,2,4,0, SLAB,2,4,2, CARVED,2,2,0, CARVED,2,2,2, BRAZIER,2,2,4
            dc.b    PILLAR,6,2,0, PILLAR,12,2,0, PILLAR,12,10,0, CUBE,8,12,0, CUBE,9,12,0, CUBE,8,12,1
            dc.b    DRAUGHT_X,0,8,0, SHADE,13,13,0, SHADE,5,13,0
            dc.b    255
            even
room_well:  dc.l    txt_well
            dc.b    WEST|SOUTH,6
            dc.b    3,0,0,2
            dc.b    LIFT,9,3,0
            dc.b    RIBBED,10,0,0, RIBBED,10,0,2, RIBBED,12,0,0, RIBBED,12,0,2, RIBBED,14,0,0, CARVED,14,0,2, BRAZIER,14,0,4
            dc.b    PILLAR,3,1,0, CRATE,3,10,0, PILLAR,13,8,0, SLAB,12,13,0, CUBE,14,14,0
            dc.b    DRAUGHT_X,0,8,0, DRIP,10,7,0
            dc.b    255
            even

txt_none:   dc.b    0
txt_match:  dc.b    "Striking a match",0
txt_hall:   dc.b    "The Hall",0
txt_store:  dc.b    "The Store",0
txt_chapel: dc.b    "The Chapel",0
txt_well:   dc.b    "The Well",0
txt_lit:    dc.b    "0 of 5 lit",0
txt_awake:  dc.b    "The keep is awake",0
txt_last:   dc.b    "The last light",0
txt_press:  dc.b    "Press Space",0
txt_floor1: dc.b    "The First Floor",0
txt_floor2: dc.b    "The Second Floor",0
txt_floor4: dc.b    "The Tower",0
txt_floor_ice: dc.b "The Fourth Floor",0
txt_frost:  dc.b    "The Frozen Hall",0
txt_cellar: dc.b    "The Ice Cellar",0
txt_gallery: dc.b   "The Frost Gallery",0
txt_crypt:  dc.b    "The Crypt",0
txt_top:    dc.b    "The Top of the Tower",0
txt_beacon: dc.b    "The beacon is cold",0
txt_nobody: dc.b    "Nobody answers",0
txt_not_last: dc.b  "It was not the last light",0
txt_end:    dc.b    "The End",0
txt_floor3: dc.b    "The Third Floor",0
txt_library: dc.b   "The Library",0
txt_reading: dc.b   "The Reading Room",0
txt_attic:  dc.b    "The Attic",0
txt_loft:   dc.b    "The Bell Loft",0
txt_kitchen: dc.b   "The Kitchen",0
txt_pantry: dc.b    "The Pantry",0
txt_bath:   dc.b    "The Bath House",0
txt_cistern: dc.b   "The Cistern",0
txt_time:   dc.b    "Lit in 00:00",0
txt_never:  dc.b    "Never out",0
txt_once:   dc.b    "Out once",0
txt_outs:   dc.b    "Out 00 times",0,0
txt_times:  dc.b    " times",0
txt_more:   dc.b    "More floors to come",0
            even
floors:     dc.l    pieces+P_FLOOR0,pieces+P_FLOOR1,pieces+P_FLOOR2,pieces+P_FLOOR0
            dc.l    pieces+P_FLOOR3,pieces+P_FLOOR2,pieces+P_FLOOR0,pieces+P_FLOOR2
floors_tiled: dc.l  pieces+P_TILED0,pieces+P_TILED1,pieces+P_TILED0,pieces+P_TILED0
            dc.l    pieces+P_TILED1,pieces+P_TILED0,pieces+P_TILED1,pieces+P_TILED0
floors_ice: dc.l    pieces+P_ICE0,pieces+P_ICE1,pieces+P_ICE1,pieces+P_ICE0
            dc.l    pieces+P_ICE0,pieces+P_ICE1,pieces+P_ICE0,pieces+P_ICE1
floors_boards: dc.l pieces+P_BOARDS0,pieces+P_BOARDS1,pieces+P_BOARDS1,pieces+P_BOARDS0
            dc.l    pieces+P_BOARDS1,pieces+P_BOARDS0,pieces+P_BOARDS0,pieces+P_BOARDS1
walls_r_timber: dc.l pieces+P_WALLR6,pieces+P_WALLR7,pieces+P_WALLR6,pieces+P_WALLR7
            dc.l    pieces+P_WALLR6,pieces+P_WALLR7,pieces+P_WALLR6,pieces+P_WALLR7
walls_l_timber: dc.l pieces+P_WALLL7,pieces+P_WALLL6,pieces+P_WALLL7,pieces+P_WALLL6
            dc.l    pieces+P_WALLL7,pieces+P_WALLL6,pieces+P_WALLL7,pieces+P_WALLL6
walls_r_pans: dc.l  pieces+P_WALLR0,pieces+P_WALLR5,pieces+P_WALLR1,pieces+P_WALLR3
            dc.l    pieces+P_WALLR5,pieces+P_WALLR2,pieces+P_WALLR5,pieces+P_WALLR1
walls_l_pans: dc.l  pieces+P_WALLL5,pieces+P_WALLL1,pieces+P_WALLL5,pieces+P_WALLL2
            dc.l    pieces+P_WALLL3,pieces+P_WALLL5,pieces+P_WALLL0,pieces+P_WALLL5
walls_r:    dc.l    pieces+P_WALLR0,pieces+P_WALLR3,pieces+P_WALLR1,pieces+P_WALLR2
            dc.l    pieces+P_WALLR0,pieces+P_WALLR4,pieces+P_WALLR1,pieces+P_WALLR2
walls_l:    dc.l    pieces+P_WALLL0,pieces+P_WALLL1,pieces+P_WALLL4,pieces+P_WALLL2
            dc.l    pieces+P_WALLL0,pieces+P_WALLL3,pieces+P_WALLL2,pieces+P_WALLL1

; The operator's menu: its lines (the words, the names of the values or a deed's routine, the setting, how it shows, how
; many values – 0 as many as there are floors –, a number's first and step)
MI_LABEL        equ     0
MI_NAMES        equ     4
MI_OPT          equ     8
MI_KIND         equ     10
MI_COUNT        equ     12
MI_BASE         equ     14
MI_STEP         equ     16
MI_SIZE         equ     18
MK_NUMBER       equ     0
MK_PERCENT      equ     1
MK_NAMES        equ     2
MK_FLOOR        equ     3
MK_LEVEL        equ     4                       ; (these two are not settings of their own)
MK_ACTION       equ     5
SVC_ITEMS       equ     14
svc_items:  dc.l    sl_level,0
            dc.w    -1,MK_LEVEL,0,0,0
            dc.l    sl_start,0
            dc.w    OPT_START,MK_FLOOR,0,0,0
            dc.l    sl_god,sn_yesno
            dc.w    OPT_GOD,MK_NAMES,2,0,0
            dc.l    sl_loss,0
            dc.w    OPT_LOSS,MK_PERCENT,4,50,50
            dc.l    sl_grow,sn_grow
            dc.w    OPT_GROW,MK_NAMES,4,0,0
            dc.l    sl_drips,sn_drips
            dc.w    OPT_DRIPS,MK_NAMES,4,0,0
            dc.l    sl_wind,sn_wind
            dc.w    OPT_WIND,MK_NAMES,4,0,0
            dc.l    sl_shades,sn_shades
            dc.w    OPT_SHADES,MK_NAMES,5,0,0
            dc.l    sl_water,sn_water
            dc.w    OPT_WATER,MK_NAMES,3,0,0
            dc.l    sl_dark,sn_dark
            dc.w    OPT_DARK,MK_NAMES,4,0,0
            dc.l    sl_music,sn_onoff
            dc.w    OPT_MUSIC,MK_NAMES,2,0,0
            dc.l    sl_sound,0
            dc.w    OPT_SOUND,MK_NUMBER,SFX_VOICES,0,1
            dc.l    sl_factory,svc_factory
            dc.w    -1,MK_ACTION,0,0,0
            dc.l    sl_exit,0
            dc.w    -1,MK_ACTION,0,0,0
; The difficulties: what each danger takes, how the flame grows, drips, draughts, shades, water, the night
LEVELS_N        equ     4
level_opts: dc.b    0,3,1,1,1,0,0
            dc.b    1,2,2,2,2,1,1
            dc.b    2,1,3,3,3,2,2
            dc.b    3,0,3,3,4,2,3
opts_default: dc.b  0,0, 1,2,2,2,2,1,1, 1,0,0
the_code:   dc.b    1,2,1,2,3,3,4               ; left, right, left, right, up, up, down
CODE_LEN        equ     7
            even
; What the settings are worth: frames between two drops; when a gust is over, and the next begins; a shade's speed, %;
; the four darker levels' light, %
drip_times: dc.w    0,255,170,112
gusts:      dc.w    0,340, 250,340, 310,340, 350,380
grow_masks: dc.b    3,1,0,0                     ; every fourth frame, second, or all
shade_speeds: dc.w  0,75,100,125,150
darkness:   dc.w    160,150,135,115, 100,100,100,100, 52,58,68,84, 6,12,30,62
sn_level:   dc.l    sv_own,sv_easy,sv_normal,sv_hard,sv_pitch
sn_yesno:   dc.l    sv_no,sv_yes
sn_onoff:   dc.l    sv_off,sv_on
sn_grow:    dc.l    sv_never,sv_slowly,sv_normal,sv_fast
sn_drips:   dc.l    sv_none,sv_seldom,sv_normal,sv_often
sn_wind:    dc.l    sv_none,sv_short,sv_normal,sv_long
sn_shades:  dc.l    sv_none,sv_75,sv_100,sv_125,sv_150
sn_water:   dc.l    sv_slow,sv_normal,sv_fast
sn_dark:    dc.l    sv_dim,sv_normal,sv_dark,sv_black
sl_level:   dc.b    "DIFFICULTY",0
sl_start:   dc.b    "START AT",0
sl_god:     dc.b    "NEVER GOES OUT",0
sl_loss:    dc.b    "DANGERS TAKE",0
sl_grow:    dc.b    "FLAME GROWS",0
sl_drips:   dc.b    "DRIPS",0
sl_wind:    dc.b    "GUSTS",0
sl_shades:  dc.b    "SHADES AND BATS",0
sl_water:   dc.b    "TIDE",0
sl_dark:    dc.b    "THE NIGHT",0
sl_music:   dc.b    "MUSIC",0
sl_sound:   dc.b    "SOUND TEST",0
sl_factory: dc.b    "FACTORY SETTINGS",0
sl_exit:    dc.b    "EXIT",0
sv_own:     dc.b    "YOUR OWN",0
sv_easy:    dc.b    "EASY",0
sv_normal:  dc.b    "NORMAL",0
sv_hard:    dc.b    "HARD",0
sv_pitch:   dc.b    "PITCH DARK",0
sv_no:      dc.b    "NO",0
sv_yes:     dc.b    "YES",0
sv_off:     dc.b    "OFF",0
sv_on:      dc.b    "ON",0
sv_never:   dc.b    "NEVER",0
sv_slowly:  dc.b    "SLOWLY",0
sv_fast:    dc.b    "FAST",0
sv_none:    dc.b    "NONE",0
sv_seldom:  dc.b    "SELDOM",0
sv_often:   dc.b    "OFTEN",0
sv_short:   dc.b    "SHORT",0
sv_long:    dc.b    "LONG",0
sv_75:      dc.b    "75%",0
sv_100:     dc.b    "100%",0
sv_125:     dc.b    "125%",0
sv_150:     dc.b    "150%",0
sv_slow:    dc.b    "SLOW",0
sv_dim:     dc.b    "DIM",0
sv_dark:    dc.b    "DARK",0
sv_black:   dc.b    "BLACK",0
txt_service: dc.b   "OPERATOR SETTINGS",0
txt_svc_keys: dc.b  "ARROWS: CHOOSE AND SET   ESC: BACK",0
txt_mark:   dc.b    ">",0
txt_done:   dc.b    "DONE",0
cfg_name:   dc.b    "wick.cfg",0
svc_panel:  dcb.b   64,C_PANEL
            even

; The title's round: frames, units along x and y a frame (24.8), which way he looks
title_way:  dc.w    230,330,0,0, 60,0,330,2, 230,-330,0,4, 60,0,-330,6, 0

; How far to a lighter, a darker cube: nothing, half, none
how_dark:   dc.l    DARK,HALF,0

; The cubes round one, for the corners
round:      dc.l    1,-1,CUBES_X,-CUBES_X,CUBES_L,-CUBES_L
            dc.l    CUBES_X+1,CUBES_X-1,1-CUBES_X,-1-CUBES_X
            dc.l    CUBES_L+1,CUBES_L-1,CUBES_L+CUBES_X,CUBES_L-CUBES_X
ROUND_N         equ     14

; Half the width of the shadow under him, by rows from its middle
ellipse:    dc.b    15,15,14,14,13,12,10,7,4,0
            even
bayer:      dc.b    0,4,1,5, 6,2,7,3, 1,5,0,4, 7,3,6,2
levels:     dcb.b   8,1                         ; (from 1: a tile's 0 is see-through)
            dcb.b   8,25
            dcb.b   8,49
            dcb.b   8,73
            dcb.b   8,97
            dcb.b   8,121
            dcb.b   8,145
            dcb.b   16,169
            even
jog:        dc.w    0,16,4,20, 24,8,28,12, 6,22,2,18, 30,14,26,10
bright:     dcb.b   NORMALS,192
dusk:       dc.b    AS_IT_IS                    ; (what is turned up in them shines, the rest is as dark as the night)
            dcb.b   NORMALS-1,25
            even
; Each level twice, for two pixels at once; and half of it
twice:      dc.w    $0000,$0101,$0202,$0303,$0404,$0505,$0606,$0707,$0808,$0909,$0A0A,$0B0B
            dc.w    $0C0C,$0D0D,$0E0E,$0F0F,$1010,$1111,$1212,$1313,$1414,$1515,$1616,$1717
twice_half: dc.w    $0000,$0000,$0101,$0101,$0202,$0202,$0303,$0303,$0404,$0404,$0505,$0505
            dc.w    $0606,$0606,$0707,$0707,$0808,$0808,$0909,$0909,$0A0A,$0A0A,$0B0B,$0B0B

; The light's colours, red, green, blue of 256: the room's eight levels (the night's, then the fires'), and yours
room_light: dc.w    30,34,54, 40,45,72, 54,58,88, 84,74,84, 132,96,68, 184,128,70, 234,164,82, 280,200,100
room_light_awake: dc.w 74,56,48, 98,76,60, 126,98,74, 152,118,86, 184,138,90, 218,162,94, 252,186,100, 290,210,108
room_light_cold: dc.w 24,36,64, 32,48,84, 44,62,104, 66,84,116, 108,112,116, 164,140,112, 222,172,112, 276,206,120
room_light_dawn: dc.w 132,112,132, 164,138,150, 200,166,166, 224,186,172, 238,196,164, 252,200,148, 266,206,132, 290,212,116
your_light: dc.w    272,212,130
flicker:    dc.w    256,256, 244,250, 262,240, 250,262, 236,254, 258,246, 246,234, 266,258
            dc.w    240,262, 254,238, 232,250, 262,266, 248,244, 258,256, 238,240, 252,252
flicker_way: dc.b   0,1,2,3,0,4,5,3,0,6,1,7,3,8,0,9,1,0,10,2,11,0,12,13,5,0,14,1,15,0,13,3
effects:    dc.w    WAVE_NOISE,3                ; a step
            dc.l    52<<16,0,5<<16,0,40<<16,900<<16,30<<16
            dc.w    WAVE_SINE,9                 ; a jump: up
            dc.l    57<<16,$C000,13<<16,4<<16,170<<16,3000<<16,60<<16
            dc.w    WAVE_NOISE,5                ; down on his feet
            dc.l    45<<16,-$8000,16<<16,0,90<<16,700<<16,60<<16
            dc.w    WAVE_NOISE,7                ; a crate over the stones
            dc.l    40<<16,$3000,15<<16,30<<16,150<<16,520<<16,90<<16
            dc.w    WAVE_NOISE,50               ; a brazier: it catches
            dc.l    50<<16,$2800,34<<16,140<<16,900<<16,2600<<16,700<<16
            dc.w    WAVE_SINE,10                ; a drop in its pool
            dc.l    88<<16,$9000,9<<16,1<<16,150<<16,8000<<16,120<<16
            dc.w    WAVE_NOISE,26               ; … on his flame
            dc.l    74<<16,-$3000,26<<16,3<<16,420<<16,7500<<16,200<<16
            dc.w    WAVE_NOISE,165              ; a gust
            dc.l    44<<16,$0500,16<<16,900<<16,2600<<16,900<<16,900<<16
            dc.w    WAVE_TRIANGLE,44            ; it goes out
            dc.l    62<<16,-$6000,20<<16,6<<16,900<<16,1800<<16,500<<16
            dc.w    WAVE_TRIANGLE,26            ; a shade blows
            dc.l    43<<16,-$5000,30<<16,40<<16,500<<16,900<<16,300<<16
            dc.w    WAVE_SINE,40                ; … and is no more
            dc.l    64<<16,$4000,12<<16,60<<16,800<<16,2400<<16,500<<16
            dc.w    WAVE_NOISE,130              ; a gate of stone sinks …
            dc.l    32<<16,0,30<<16,300<<16,3500<<16,420<<16,300<<16
            dc.w    WAVE_NOISE,8                ; … and is down
            dc.l    28<<16,-$4000,38<<16,2<<16,350<<16,380<<16,200<<16
            dc.w    WAVE_NOISE,16               ; into the water
            dc.l    58<<16,-$5000,30<<16,4<<16,420<<16,2600<<16,260<<16
            dc.w    WAVE_NOISE,5                ; a bat's wings
            dc.l    48<<16,$6000,12<<16,6<<16,80<<16,1300<<16,60<<16
            dc.w    WAVE_SINE,9                 ; it wakes
            dc.l    100<<16,-$9000,6<<16,3<<16,130<<16,12000<<16,80<<16
            dc.w    WAVE_SAW,24            ; a plank gives
            dc.l    37<<16,$2000,13<<16,30<<16,500<<16,700<<16,120<<16
            dc.w    WAVE_TRIANGLE,150           ; the bell …
            dc.l    55<<16,0,26<<16,2<<16,4200<<16,2400<<16,1800<<16
            dc.w    WAVE_SINE,150               ; … and what rings over it
            dc.l    $00471000,0,14<<16,2<<16,2600<<16,9000<<16,1500<<16

        bss

seed:       ds.l    1
sky:        ds.b    NORMALS                     ; the night's light by direction
            even
wick_x:     ds.l    1                           ; Wick, units 24.8
wick_y:     ds.l    1
wick_z:     ds.l    1
speed_z:    ds.l    1
vel_x:      ds.l    1                           ; how fast he goes, along x and y (on ice not at once what he would)
vel_y:      ds.l    1
ice_on:     ds.w    1                           ; 1: the room's floor is ice
sliding:    ds.b    SLIDES*SL_SIZE              ; the crates sliding on it
night_light: ds.l   1                           ; the floor's light at night (room_light, or its own)
move_x:     ds.l    1
move_y:     ds.l    1
burning:    ds.l    1                           ; the keep's braziers that burn, a bit each
room_name:  ds.l    1
floor_at:   ds.l    1                           ; the floor's FL_…
floor_time: ds.l    1                           ; frames
song_now:   ds.l    1
light_from: ds.l    1
gate:       ds.l    1                           ; how far down it is, 24.8
gate_box:   ds.l    1                           ; the room's gate, till it is down
gate_sign:  ds.l    1
was_x:      ds.l    1                           ; where he was before the gate was looked at
was_y:      ds.l    1
was_z:      ds.l    1
safe_x:     ds.l    1                           ; where he wakes
safe_y:     ds.l    1
safe_z:     ds.l    1
lift_box:   ds.l    1
put_dep:    ds.l    1
door_to:    ds.b    4
doors:      ds.b    1
ways:       ds.b    1                           ; … those that are open
style:      ds.b    1
            even
clock:      ds.w    1
room:       ds.w    1
go_to:      ds.w    1
on_title:   ds.w    1
title_at:   ds.w    1
quit:       ds.w    1
facing:     ds.w    1
steps:      ds.w    1
on_ground:  ds.w    1
was_ground: ds.w    1
arrows:     ds.w    1                           ; 1 left, 2 right, 4 up, 8 down: held …
arrows_were: ds.w   1                           ; … and a frame ago
service:    ds.w    1                           ; the operator's menu is open
svc_line:   ds.w    1
svc_done:   ds.w    1
svc_next:   ds.l    1                           ; its next sprite, …
svc_image:  ds.l    1                           ; … its picture
svc_word:   ds.b    8
code_keys:  ds.b    8
opts_file:  ds.l    1                           ; wick.cfg: OPTS_MAGIC …
opts:       ds.b    OPTS                        ; … and OPT_…
dark_now:   ds.w    1
light_now:  ds.w    8*3
joy_x:      ds.w    1
joy_y:      ds.w    1
jump_new:   ds.w    1
jump_held:  ds.w    1
esc_held:   ds.w    1
fade:       ds.w    1
fading:     ds.w    1
light_x:    ds.w    1                           ; where his light is
light_y:    ds.w    1
light_d:    ds.w    1
light_cube: ds.w    1
light_cx:   ds.w    1
light_cy:   ds.w    1
light_cz:   ds.w    1
glow_strength: ds.w 1
safe_room:  ds.w    1
outdoors:   ds.w    1                           ; the room is the tower's top
edge_low:   ds.w    1                           ; how far one can go in it
edge_high:  ds.w    1
storm:      ds.w    1
end_text:   ds.w    1
far_lit:    ds.w    1                           ; how many have answered
total_time: ds.l    1
total_outs: ds.w    1
rays_left:  ds.w    1
water_on:   ds.w    1                           ; the room has water: …
water_low:  ds.w    1                           ; … where it stands, or falls to, units …
water_high: ds.w    1                           ; … and rises to, 0 if it stands
water:      ds.l    1                           ; … now, 24.8
water_time: ds.l    1
on_box:     ds.l    1                           ; the box he stands on, or 0
rafts_n:    ds.w    1
rafts:      ds.b    RAFTS*R_SIZE
bats_n:     ds.w    1
planks_n:   ds.w    1
bell_on:    ds.w    1                           ; the room has a bell: …
bell_time:  ds.w    1                           ; … it rings, for so many frames yet
bell_x:     ds.w    1
bell_y:     ds.w    1
bell_low:   ds.w    1                           ; … how low its rope comes
bell_obj:   ds.l    1
bats_at:    ds.b    BATS*BA_SIZE
planks_at:  ds.b    PLANKS*L_SIZE
glints_on:  ds.w    1
glints_left: ds.w   1
level_of:   ds.b    LEVEL_OF*2
            even
floor:      ds.w    1                           ; from 0
on_stairs:  ds.w    1
stairs_end: ds.w    1                           ; up there: for so many frames
stairs_time: ds.w   1
outs:       ds.w    1                           ; how often he went out
awake:      ds.w    1                           ; all the floor's braziers burn: …
dawn:       ds.w    1                           ; … its warmth …
waking:     ds.w    1                           ; … and for how many frames, till he may go on
away:       ds.w    1                           ; 1 the gate's room is looked at, 2 back
was_room:   ds.w    1
gate_kind:  ds.w    1
gate_goes:  ds.w    1
gate_open:  ds.w    1
flame:      ds.w    1                           ; its strength …
flame_shown: ds.w   1                           ; … as it is seen
hurt_time:  ds.w    1                           ; until it grows again
out:        ds.w    1                           ; it is out: for so many frames
blown:      ds.w    1                           ; -1, 1: a draught has it
wind_kind:  ds.w    1                           ; 0 none, 1 along x, 2 along y …
wind_at:    ds.w    1                           ; … at this y, x
wind_time:  ds.w    1
wind:       ds.w    1                           ; 0 – 256
small_n:    ds.w    1
drips_n:    ds.w    1
shades_n:   ds.w    1
sfx_x:      ds.w    1
sfx_tune:   ds.w    1
boxes_n:    ds.w    1
things_n:   ds.w    1
braziers_n: ds.w    1
places_n:   ds.w    1
clip_x0:    ds.w    1                           ; (these four together)
clip_y0:    ds.w    1
clip_x1:    ds.w    1
clip_y1:    ds.w    1
cube_mask:  ds.w    1
above_water: ds.w   1                           ; what is drawn: the room has water, that never reaches it, …
under_water: ds.w   1                           ; … or that may
thrown:     ds.w    1
cube_base:  ds.w    1
sfx_left:   ds.w    SFX_VOICES
mixed:      ds.w    3
hazes:      ds.b    4
sums:       ds.w    NORMALS
places:     ds.w    4*(OBJECTS+1)
objects:    ds.b    OBJECTS*O_SIZE
kept:       ds.b    OBJ_FIRES*24
boxes:      ds.b    BOXES*B_SIZE
braziers:   ds.b    BRAZIERS*Z_SIZE
motes:      ds.b    DUST*16
sparks_at:  ds.b    SPARKS*20
flakes_at:  ds.b    FLAKES*16
dripping:   ds.b    DRIPS*D_SIZE
shades_at:  ds.b    SHADES*S_SIZE
weaker:     ds.l    LEVELS*8
canvas:     ds.b    200*12
svc_canvas: ds.b    256*12
svc_images: ds.b    SVC_SPRITES*64*12
first_bit:  ds.b    256
tile_map:   ds.w    TILES_N
tile_has:   ds.b    TILES_N
tile_was:   ds.b    TILES_N
tile_new:   ds.b    TILES_N
tile_done:  ds.b    TILES_N
times_l:    ds.w    CUBES_X
times_x:    ds.w    CUBES_X
palettes:   ds.l    16*LEVELS*8
palettes_awake: ds.l 16*LEVELS*8                ; (right after them)
palettes_dawn: ds.l 16*LEVELS*8
palette_mixed: ds.l LEVELS*8
strength:   ds.w    16384
spans:      ds.w    64*2
strong:     ds.w    64*64
paths:      ds.l    SEE_N*SEE_N*31
path_words: ds.w    160000
            ds.b    CUBES_L                     ; (looked at from the lowest layer, below it)
solid:      ds.b    CUBES_N
            ds.b    CUBES_L
open_at:    ds.b    CUBES_N
seen:       ds.b    CUBES_N*BRAZIERS
used:       ds.w    CUBES_L
cube_level: ds.b    CUBES_N
cube_light: ds.l    CUBES_N
value:      ds.b    SW/2*SROWS/2
way_px:     ds.w    SW*SROWS                    ; the room as it is built: each pixel's direction …
cube_px:    ds.w    SW*SROWS                    ; … and cube
pic0:       ds.w    SW*SROWS                    ; the room without what moves: its colours, …
dep0:       ds.w    SW*SROWS                    ; … its depth, …
shade0:     ds.b    SW*SROWS                    ; … its own light, …
way0:       ds.l    SW/2*SROWS/2                ; … and for each 2 x 2 pixels where in the light's table …
cube0:      ds.w    SW/2*SROWS/2                ; … and which cube
pic:        ds.w    SW*SROWS                    ; and with it
dep:        ds.w    SW*SROWS
shade:      ds.b    SW*SROWS
way:        ds.l    SW/2*SROWS/2
cube:       ds.w    SW/2*SROWS/2
lit:        ds.b    TILES_N*256                 ; the light layer's tiles
wet0:       ds.b    SW*SROWS                    ; how high each pixel is, for the water: the room's, …
wet:        ds.b    SW*SROWS                    ; … with what moves, …
wet_tiles:  ds.b    TILES_N*256                 ; … and as tiles
            even
