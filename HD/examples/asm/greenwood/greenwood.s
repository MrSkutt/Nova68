; Greenwood: a platform game in a forest, in 68040 assembler.
;
; Pip the gnome walks through the Greenwood to the elder's door, collecting acorns and
; jumping on beetles and bees: from the morning, through the dusk (where big mushrooms
; throw him high) to the night, three levels, each with a door at its end. The forest is
; drawn in many layers, back to front:
;
;   the sky             a line list writes colour 0 on every line (a gradient)
;   the mountains       \
;   the pines            > the bitmap, drawn each frame by the blitter from three strips,
;   the far forest      /  each scrolled at its own speed: 1/16, 1/8 and 1/4
;   light motes         sprites, priority 1
;   the trees behind    tile layer 1, at half the speed, with shafts of light
;   Pip and the rest    sprites, priority 2
;   the playfield       tile layer 0, at full speed
;   ferns and leaves    sprites, priority 3, faster than the playfield
;
; The arrow keys (or a controller) walk, Space, Up or Z jumps; holding it jumps higher, and
; holding it on a mushroom bounces higher.
; Every 20 acorns give back a heart; a lantern you pass is where you start again.
;
; Build:  python3 tools/assets/examples/asm/greenwood/make_assets.py && python3 tools/assets/examples/asm/greenwood/make_song.py
;         (the data, already made)
;         rmac -p -m68040 -i../../../../sdk -o greenwood.n68 greenwood.s

        include "nova68.i"
        include "assets.i"

SW              equ     320
SH              equ     180
MAX_CAMX        equ     (LEVEL_W*16)-SW
MAX_CAMY        equ     (LEVEL_H*16)-SH

; Pip's movement, in pixels 16.16 a frame
ACCEL           equ     $3000
AIR_ACCEL       equ     $2400
FRICTION        equ     $4000
MAX_RUN         equ     $1C000
GRAVITY         equ     $4000
GRAVITY_HOLD    equ     $2C00                   ; lighter while jump is held and Pip rises
MAX_FALL        equ     $48000
JUMP_V          equ     $48000
CUT_V           equ     $18000                  ; jump let go: rise no faster than this
STOMP_V         equ     $38000
SPRING_V        equ     $68000                  ; a mushroom: about 5 tiles up, 7½ with jump held
HURT_VX         equ     $18000
HURT_VY         equ     $30000
COYOTE          equ     6                       ; frames after the edge a jump still works
BUFFER          equ     6                       ; frames a jump pressed early is kept
HALF_W          equ     5
BODY_H          equ     20
INVULN          equ     90
HEARTS          equ     3

; the input, bit numbers
IN_LEFT         equ     0
IN_RIGHT        equ     1
IN_JUMP         equ     2

; what a tile is
C_SOLID         equ     1
C_PLAT          equ     2
C_THORN         equ     3
C_SPRING        equ     4                       ; a mushroom: solid, and it throws Pip up

; a level, in the table of levels
LV_MAP          equ     0                       ; L  its map
LV_OBJ          equ     4                       ; L  the things in it
LV_SKY          equ     8                       ; L  its sky, a colour a line
LV_PAL          equ     12                      ; L  its palette: the light of its time of day
LV_NAME         equ     16                      ; L  "LEVEL 2 - DUSK"
LV_X            equ     20                      ; W  where Pip starts
LV_Y            equ     22                      ; W
LV_SIZE         equ     24

; the things in the level
O_ACORN         equ     1
O_BEETLE        equ     2
O_BEE           equ     3
O_LANTERN       equ     4
O_DOOR          equ     5
OB_TYPE         equ     0                       ; W  0 = gone
OB_STATE        equ     2                       ; W
OB_X            equ     4                       ; L  16.16
OB_Y            equ     8                       ; L
OB_VX           equ     12                      ; L
OB_VY           equ     16                      ; L
OB_T            equ     20                      ; W  a clock
OB_HOME         equ     22                      ; W  pixels: where a bee turns about
OB_BASE         equ     24                      ; L  16.16: a bee's or an acorn's middle height
OB_SIZE         equ     32
MAX_OBJ         equ     80

; particles
PT_TYPE         equ     0                       ; W  0 = none, 1 sparkle, 2 puff
PT_LIFE         equ     2                       ; W
PT_X            equ     4
PT_Y            equ     8
PT_VX           equ     12
PT_VY           equ     16
PT_SIZE         equ     20
MAX_PART        equ     24

; the sprites, in drawing order (later ones in front)
SPR_MOTE        equ     0                       ; 8 light motes, priority 1
SPR_LEAFB       equ     8                       ; 6 leaves behind, priority 1
SPR_HALO        equ     16                      ; the door's glow
SPR_OBJ         equ     20                      ; MAX_OBJ things, priority 2
SPR_PLAYER      equ     100
SPR_PART        equ     104                     ; MAX_PART particles
SPR_FERN        equ     130                     ; 5 ferns, priority 3
SPR_LEAFF       equ     136                     ; 8 leaves in front, priority 3
SPR_HUD         equ     150                     ; 16 for the hearts, the acorns and the score
SPR_TITLE       equ     176                     ; 9 big letters
SPR_TEXT        equ     190                     ; 60 small letters
SPR_END         equ     250

N_MOTES         equ     8
N_LEAFB         equ     6
N_FERNS         equ     5
N_LEAFF         equ     8

PRIO1           equ     SPR_ON|(1<<SPR_PRIO)
PRIO2           equ     SPR_ON|(2<<SPR_PRIO)
PRIO3           equ     SPR_ON|(3<<SPR_PRIO)

; the game's states
ST_TITLE        equ     0
ST_PLAY         equ     1
ST_DYING        equ     2
ST_WON          equ     3
ST_OVER         equ     4

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        clr.w   level
        bsr     set_level                       ; the morning's light and map, for the title
        move.l  #screen,VID_BITMAP(a5)
        clr.l   VID_BACKDROP(a5)
        ; tile layer 0: the playfield
        lea     VID_TILE(a5),a0
        move.w  #LEVEL_W,TL_MAPW(a0)
        move.w  #LEVEL_H,TL_MAPH(a0)
        move.l  cur_map,TL_MAP(a0)
        move.l  #tiles0,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        ; tile layer 1: the trees behind
        lea     VID_TILE+VID_TILE_SIZE(a5),a0
        move.w  #BG_W,TL_MAPW(a0)
        move.w  #BG_H,TL_MAPH(a0)
        move.l  #map1,TL_MAP(a0)
        move.l  #tiles1,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        ; the sky's line list, and the bitmap above the mountains
        bsr     build_copper
        move.l  #copper,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        bsr     clear_sprites
        bsr     init_ambient
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        bra     title

; ════════════════════════════════════════════════════════════════════════
; The title: the forest drifts by, the name waves
; ════════════════════════════════════════════════════════════════════════

title:  move.w  #ST_TITLE,state
        clr.w   level                           ; the title is in the morning
        bsr     set_level
        bsr     clear_sprites
        bsr     reset_objects
        clr.l   camx
        move.l  #20<<16,camy
        clr.w   title_t
        lea     txt_press(pc),a0
        move.l  #(SW/2)<<16|134,d1              ; centred at y 134
        bsr     text_centred
        lea     txt_keys(pc),a0
        move.l  #(SW/2)<<16|150,d1
        bsr     text_centred
.loop:  bsr     next_frame
        add.l   #$8000,camx                     ; half a pixel a frame
        cmp.l   #MAX_CAMX<<16,camx
        blo.s   .keep
        clr.l   camx
.keep:  bsr     draw_world
        bsr     draw_objects
        bsr     title_letters
        addq.w  #1,title_t
        btst    #IN_JUMP,joy_new
        beq.s   .loop
        bsr     clear_sprites
        bra     new_game

; The big letters of GREENWOOD, in the classic font, waving
title_letters:
        movem.l d0-d7/a0-a2,-(sp)
        lea     txt_title(pc),a2
        moveq   #0,d6                           ; the letter
.letter:
        moveq   #0,d0
        move.b  (a2,d6.w),d0
        beq.s   .done
        sub.w   #32,d0
        mulu.w  #32*25,d0
        lea     bigfont,a0
        add.l   d0,a0
        move.w  title_t,d0
        lsl.w   #2,d0
        move.w  d6,d1
        mulu.w  #22,d1
        add.w   d1,d0
        bsr     sin256                          ; D0 = sin · 256
        asr.l   #6,d0                           ; ±4
        move.l  d0,d2
        add.l   #34,d2
        move.l  d6,d1
        lsl.l   #5,d1
        add.l   #16,d1
        move.l  #(32<<16)|25,d3
        move.l  #PRIO3,d4
        move.l  d6,d0
        add.l   #SPR_TITLE,d0
        bsr     put_sprite
        addq.w  #1,d6
        bra.s   .letter
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; ════════════════════════════════════════════════════════════════════════
; A game
; ════════════════════════════════════════════════════════════════════════

new_game:
        move.w  #HEARTS,hearts
        clr.l   score
        clr.w   acorns
        clr.w   level
        bsr     start_level

play:   bsr     next_frame
        tst.w   banner                          ; the level's name, for a while
        beq.s   .named
        subq.w  #1,banner
        bne.s   .named
        bsr     clear_text
.named: cmp.w   #ST_PLAY,state
        bne.s   .other
        bsr     update_player
        bsr     update_objects
        bra.s   .move
.other: cmp.w   #ST_DYING,state
        bne.s   .won
        bsr     update_dying
        bra.s   .move
.won:   bsr     update_won
.move:  bsr     update_particles
        bsr     update_camera
        bsr     draw_world
        bsr     draw_objects
        bsr     draw_player
        bsr     draw_particles
        bsr     draw_hud
        cmp.w   #ST_OVER,state
        bne.s   play
        bra     game_over

; The level in LEVEL: its light, its map and its things, Pip at its start, its name shown
start_level:
        bsr     set_level
        move.l  a0,-(sp)
        move.l  level_ptr,a0
        moveq   #0,d0
        move.w  LV_X(a0),d0
        swap    d0
        move.l  d0,check_x
        moveq   #0,d0
        move.w  LV_Y(a0),d0
        swap    d0
        move.l  d0,check_y
        bsr     clear_text
        move.l  LV_NAME(a0),a0
        move.l  #(SW/2)<<16|60,d1
        bsr     text_centred
        move.l  (sp)+,a0
        move.w  #150,banner
        bsr     reset_objects
        bsr     spawn
        move.w  #ST_PLAY,state
        rts

; The level's palette, map, things and sky put in place
set_level:
        movem.l d0/a0-a1,-(sp)
        lea     levels,a0
        move.w  level,d0
        mulu.w  #LV_SIZE,d0
        add.l   d0,a0
        move.l  a0,level_ptr
        move.l  LV_MAP(a0),cur_map
        move.l  LV_OBJ(a0),cur_objects
        move.l  LV_SKY(a0),cur_sky
        move.l  LV_MAP(a0),VID+VID_TILE+TL_MAP
        move.l  LV_PAL(a0),a0
        lea     VID+VID_PALETTE+4,a1            ; (colour 0 is the sky's, from the line list)
        addq.l  #4,a0
        move.w  #255-1,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
        movem.l (sp)+,d0/a0-a1
        rts

; Pip at the last lantern, the camera with him
spawn:  move.l  check_x,px
        move.l  check_y,py
        clr.l   pvx
        clr.l   pvy
        clr.w   coyote
        clr.w   jbuf
        clr.w   facing
        clr.w   anim
        move.w  #60,invuln
        clr.w   fade
        move.l  px,d0
        sub.l   #140<<16,d0
        bsr     clamp_camx
        move.l  d0,camx
        move.l  py,d0
        sub.l   #140<<16,d0
        move.l  d0,camy
        rts

game_over:
        move.w  #240,d7
        tst.w   won                             ; home: its words are up already
        bne.s   wait_title
        bsr     clear_text
        lea     txt_over(pc),a0
        move.l  #(SW/2)<<16|70,d1
        bsr     text_centred
        bsr     score_text

; Shown for a while (D7 frames, or until jump), then the title
wait_title:
.loop:  bsr     next_frame
        bsr     update_particles
        bsr     draw_world
        bsr     draw_objects
        bsr     draw_player
        bsr     draw_particles
        bsr     draw_hud
        cmp.w   #200,d7
        bhi.s   .wait                           ; not too soon
        btst    #IN_JUMP,joy_new
        bne.s   .go
.wait:  subq.w  #1,d7
        bne.s   .loop
.go:    bsr     clear_text
        bra     title

; "SCORE 012345" under the message
score_text:
        lea     txt_score(pc),a0
        lea     line_buf,a1
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        move.l  score,d0
        moveq   #6,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(SW/2)<<16|90,d1
        bra     text_centred

; ════════════════════════════════════════════════════════════════════════
; Each frame
; ════════════════════════════════════════════════════════════════════════

; Waits for the vertical blank, then reads the controller and moves the sound effects on
next_frame:
        rom     ROM_WAITVBL
        addq.l  #1,frame
        bsr     read_input
        bra     update_sfx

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
        and.w   #PAD_A|PAD_B,d1
        bne.s   .jump
        btst    #4,INP_KEYS+5(a0)               ; Space ($2C)
        bne.s   .jump
        btst    #2,INP_KEYS+10(a0)              ; Up ($52)
        beq.s   .nojump
.jump:  bset    #IN_JUMP,d0
.nojump:
        move.b  joy,d1
        move.b  d0,joy
        not.b   d1
        and.b   d0,d1
        move.b  d1,joy_new
        movem.l (sp)+,d0-d2/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Pip
; ════════════════════════════════════════════════════════════════════════

update_player:
        movem.l d0-d7/a0,-(sp)
        tst.w   invuln
        beq.s   .side
        subq.w  #1,invuln

        ; walking: speed up towards the direction held, or slow down
.side:  move.l  pvx,d0
        move.b  joy,d1
        move.l  #ACCEL,d2
        tst.w   ground
        bne.s   .onground
        move.l  #AIR_ACCEL,d2
.onground:
        btst    #IN_LEFT,d1
        beq.s   .notleft
        sub.l   d2,d0
        cmp.l   #-MAX_RUN,d0
        bge.s   .lok
        move.l  #-MAX_RUN,d0
.lok:   move.w  #1,facing
        bra.s   .walked
.notleft:
        btst    #IN_RIGHT,d1
        beq.s   .stop
        add.l   d2,d0
        cmp.l   #MAX_RUN,d0
        ble.s   .rok
        move.l  #MAX_RUN,d0
.rok:   clr.w   facing
        bra.s   .walked
.stop:  tst.w   ground
        beq.s   .walked                         ; in the air: keep going
        tst.l   d0
        beq.s   .walked
        bmi.s   .slowl
        sub.l   #FRICTION,d0
        bpl.s   .walked
        moveq   #0,d0
        bra.s   .walked
.slowl: add.l   #FRICTION,d0
        bmi.s   .walked
        moveq   #0,d0
.walked:
        move.l  d0,pvx

        ; jumping: a press is kept a few frames, and works a few frames after an edge
        btst    #IN_JUMP,joy_new
        beq.s   .nopress
        move.w  #BUFFER,jbuf
.nopress:
        tst.w   jbuf
        beq.s   .gravity
        subq.w  #1,jbuf
        tst.w   coyote
        beq.s   .gravity
        move.l  #-JUMP_V,pvy
        clr.w   coyote
        clr.w   jbuf
        clr.w   ground
        moveq   #0,d0
        bsr     sfx
        moveq   #2,d0                           ; a puff of dust
        bsr     feet_puff

.gravity:
        move.l  pvy,d0
        move.l  #GRAVITY,d1
        tst.l   d0
        bpl.s   .down
        btst    #IN_JUMP,joy
        bne.s   .held
        tst.b   bounce                          ; thrown by a mushroom: all the way up
        bne.s   .falling
.held:  btst    #IN_JUMP,joy
        beq.s   .cut
        move.l  #GRAVITY_HOLD,d1
        bra.s   .falling
.down:  sf      bounce
        bra.s   .falling
.cut:   cmp.l   #-CUT_V,d0                      ; let go: no higher
        bge.s   .falling
        move.l  #-CUT_V,d0
.falling:
        add.l   d1,d0
        cmp.l   #MAX_FALL,d0
        ble.s   .fallok
        move.l  #MAX_FALL,d0
.fallok:
        move.l  d0,pvy

        bsr     move_x
        bsr     move_y

        ; the coyote's time: full on the ground, counting down in the air
        tst.w   ground
        beq.s   .air
        move.w  #COYOTE,coyote
        bra.s   .hazards
.air:   tst.w   coyote
        beq.s   .hazards
        subq.w  #1,coyote

        ; thorns hurt; falling out of the world costs a heart and starts again
.hazards:
        move.l  px,d0
        asr.l   #8,d0
        asr.l   #8,d0
        move.l  py,d1
        asr.l   #8,d1
        asr.l   #8,d1
        subq.l  #3,d1
        bsr     coll_at
        cmp.w   #C_THORN,d0
        bne.s   .pit
        bsr     hurt
.pit:   move.l  py,d0
        cmp.l   #((LEVEL_H*16)+40)<<16,d0
        blt.s   .anim
        bsr     fell

        ; the picture: standing, running, jumping or falling
.anim:  addq.w  #1,anim
        moveq   #0,d0                           ; idle
        move.w  anim,d1
        and.w   #32,d1
        beq.s   .idle
        moveq   #1,d0
.idle:  tst.w   ground
        beq.s   .inair
        move.l  pvx,d1
        bpl.s   .absx
        neg.l   d1
.absx:  cmp.l   #$4000,d1
        blt.s   .pic
        move.w  anim,d0                         ; running, faster the faster he goes
        lsr.w   #2,d0
        ext.l   d0
        divu.w  #6,d0
        swap    d0
        addq.w  #2,d0
        bra.s   .pic
.inair: moveq   #8,d0                           ; jumping
        tst.l   pvy
        bmi.s   .pic
        moveq   #9,d0                           ; falling
.pic:   tst.w   invuln
        beq.s   .set
        cmp.w   #INVULN-20,invuln
        blo.s   .set
        moveq   #10,d0                          ; just hurt
.set:   move.w  d0,pic
        movem.l (sp)+,d0-d7/a0
        rts

; Moves Pip sideways, stopping at walls
move_x: move.l  px,d6
        add.l   pvx,d6
        cmp.l   #8<<16,d6                       ; the level's left edge
        bge.s   .inl
        move.l  #8<<16,d6
        clr.l   pvx
.inl:   move.l  pvx,d0
        beq.s   .done
        move.l  d6,d5
        asr.l   #8,d5
        asr.l   #8,d5                           ; x in pixels
        moveq   #HALF_W,d4
        tst.l   d0
        bpl.s   .right
        neg.l   d4
        subq.l  #1,d4
.right: add.l   d5,d4                           ; the edge that leads
        ; at the feet, the middle and the head
        move.l  py,d3
        asr.l   #8,d3
        asr.l   #8,d3
        moveq   #2,d7
.probe: move.l  d4,d0
        move.l  d3,d1
        subq.l  #1,d1
        move.w  d7,d2
        mulu.w  #(BODY_H-2)/2,d2
        sub.l   d2,d1
        bsr     coll_at
        cmp.w   #C_SOLID,d0
        beq.s   .wall
        cmp.w   #C_SPRING,d0
        beq.s   .wall
        dbf     d7,.probe
.done:  move.l  d6,px
        rts
.wall:  move.l  d4,d0                           ; against the tile
        and.l   #-16,d0
        tst.l   pvx
        bmi.s   .wleft
        sub.l   #HALF_W+1,d0
        bra.s   .wset
.wleft: add.l   #16+HALF_W+1,d0
.wset:  swap    d0
        clr.w   d0
        move.l  d0,px
        clr.l   pvx
        rts

; Moves Pip up or down: lands on ground and logs, bumps his head
move_y: move.l  py,d7                           ; where his feet were
        move.l  d7,d6
        add.l   pvy,d6
        clr.w   ground
        clr.b   on_spring
        move.l  px,d5
        asr.l   #8,d5
        asr.l   #8,d5
        tst.l   pvy
        bmi     .up
        ; down: the line under his feet
        move.l  d6,d3
        asr.l   #8,d3
        asr.l   #8,d3
        moveq   #-HALF_W+1,d4
        bsr.s   .foot
        beq.s   .land
        moveq   #HALF_W-1,d4
        bsr.s   .foot
        beq.s   .land
        move.l  d6,py
        rts
.land:  and.l   #-16,d3                         ; stands on the tile's top
        swap    d3
        clr.w   d3
        move.l  d3,py
        tst.b   on_spring                       ; a mushroom: up he goes again
        beq.s   .ground
        move.l  #-SPRING_V,pvy
        st      bounce
        moveq   #0,d0
        bsr     sfx
        moveq   #3,d0
        bra     feet_puff
.ground:
        tst.l   pvy
        beq.s   .stand
        cmp.l   #$30000,pvy                     ; a real landing: dust
        blt.s   .stand
        moveq   #2,d0
        bsr     feet_puff
.stand: clr.l   pvy
        move.w  #1,ground
        rts
        ; Z set if the tile under D5 + D4, D3 holds him (ground, or a log from above)
.foot:  move.l  d5,d0
        add.l   d4,d0
        move.l  d3,d1
        bsr     coll_at
        cmp.w   #C_SOLID,d0
        beq.s   .yes
        cmp.w   #C_SPRING,d0
        bne.s   .nospring
        st      on_spring
        bra.s   .yes
.nospring:
        cmp.w   #C_PLAT,d0
        bne.s   .no
        move.l  d7,d0                           ; a log: only if he was above its top
        asr.l   #8,d0
        asr.l   #8,d0
        move.l  d3,d1
        and.l   #-16,d1
        cmp.l   d1,d0
        bgt.s   .no
.yes:   moveq   #0,d0                           ; Z
        rts
.no:    moveq   #1,d0
        rts
.up:    move.l  d6,d3
        asr.l   #8,d3
        asr.l   #8,d3
        sub.l   #BODY_H,d3                      ; his head
        moveq   #-HALF_W+1,d4
        bsr.s   .head
        beq.s   .bump
        moveq   #HALF_W-1,d4
        bsr.s   .head
        beq.s   .bump
        move.l  d6,py
        rts
.bump:  and.l   #-16,d3
        add.l   #16+BODY_H,d3
        swap    d3
        clr.w   d3
        move.l  d3,py
        clr.l   pvy
        rts
.head:  move.l  d5,d0
        add.l   d4,d0
        move.l  d3,d1
        bsr     coll_at
        cmp.w   #C_SPRING,d0                    ; a mushroom is solid from below too
        bne.s   .hsolid
        moveq   #C_SOLID,d0
.hsolid:
        cmp.w   #C_SOLID,d0
        rts

; D0 = x, D1 = y (world pixels) → D0 = what the tile there is (0–3). Outside the level's
; sides is wall, above and below is air.
coll_at:
        tst.l   d0
        bmi.s   .wall
        cmp.l   #LEVEL_W*16,d0
        bge.s   .wall
        tst.l   d1
        bmi.s   .air
        cmp.l   #LEVEL_H*16,d1
        bge.s   .air
        move.l  a0,-(sp)
        move.l  d1,-(sp)
        asr.l   #4,d0
        asr.l   #4,d1
        mulu.w  #LEVEL_W,d1
        add.l   d0,d1
        add.l   d1,d1
        move.l  cur_map,a0
        move.w  (a0,d1.l),d0
        lea     coll,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        move.l  (sp)+,d1
        move.l  (sp)+,a0
        rts
.wall:  moveq   #C_SOLID,d0
        rts
.air:   moveq   #0,d0
        rts

; A hit: a heart less, a jump back, a while to blink. The last heart: down he goes.
hurt:   tst.w   invuln
        bne.s   .safe
        moveq   #3,d0
        bsr     sfx
        subq.w  #1,hearts
        beq.s   .dead
        move.w  #INVULN,invuln
        move.l  #-HURT_VY,pvy
        move.l  #-HURT_VX,pvx
        tst.w   facing
        beq.s   .safe
        neg.l   pvx
.safe:  rts
.dead:  move.w  #ST_DYING,state
        move.w  #10,pic
        move.l  #-$50000,pvy
        clr.l   pvx
        move.w  #150,dying
        rts

; Fell out of the world: a heart, and back to the lantern
fell:   moveq   #3,d0
        bsr     sfx
        subq.w  #1,hearts
        beq.s   .dead
        bsr     spawn
        rts
.dead:  move.w  #ST_DYING,state
        move.w  #90,dying
        rts

; The last heart: Pip jumps up and falls through everything
update_dying:
        move.l  pvy,d0
        add.l   #GRAVITY,d0
        move.l  d0,pvy
        add.l   d0,py
        move.w  #10,pic
        subq.w  #1,dying
        bne.s   .on
        move.w  #ST_OVER,state
.on:    rts

; At a door: the score counts the hearts left; then on to the next level, or after the last,
; home and the title
update_won:
        subq.w  #1,dying
        bne.s   .on
        cmp.w   #LEVELS-1,level
        bhs.s   .home
        addq.w  #1,level
        bra     start_level
.home:  move.w  #ST_OVER,state
        move.w  #1,won
.on:    clr.w   pic
        cmp.w   #252,fade                       ; Pip fades into the light
        bhs.s   .faded
        addq.w  #3,fade
.faded: rts

; ════════════════════════════════════════════════════════════════════════
; The things in the level
; ════════════════════════════════════════════════════════════════════════

; All of them back where the level puts them
reset_objects:
        movem.l d0-d2/a0-a1,-(sp)
        lea     objects,a1
        move.l  cur_objects,a0
        move.w  #MAX_OBJ-1,d2
.clear: clr.w   OB_TYPE(a1)
        lea     OB_SIZE(a1),a1
        dbf     d2,.clear
        lea     objects,a1
        move.w  #MAX_OBJ-1,d2
.next:  move.w  (a0)+,d0                        ; the type
        beq.s   .done
        move.w  d0,OB_TYPE(a1)
        clr.w   OB_STATE(a1)
        moveq   #0,d1
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,OB_X(a1)
        swap    d1
        move.w  d1,OB_HOME(a1)
        moveq   #0,d1
        move.w  (a0)+,d1
        swap    d1
        move.l  d1,OB_Y(a1)
        move.l  d1,OB_BASE(a1)
        clr.l   OB_VY(a1)
        move.l  #-$8000,OB_VX(a1)               ; beetles walk left, half a pixel a frame
        cmp.w   #O_BEE,d0
        bne.s   .notbee
        move.l  #$9000,OB_VX(a1)
.notbee:
        move.w  d2,d1
        mulu.w  #37,d1
        move.w  d1,OB_T(a1)                     ; each its own phase
        lea     OB_SIZE(a1),a1
        dbf     d2,.next
.done:  clr.w   won
        movem.l (sp)+,d0-d2/a0-a1
        rts

update_objects:
        movem.l d0-d7/a0-a1,-(sp)
        lea     objects,a1
        move.w  #MAX_OBJ-1,d7
.next:  move.w  OB_TYPE(a1),d0
        beq     .skip
        addq.w  #1,OB_T(a1)
        ; only those near the screen move
        move.l  OB_X(a1),d1
        sub.l   camx,d1
        cmp.l   #-80<<16,d1
        blt     .skip
        cmp.l   #(SW+80)<<16,d1
        bgt     .skip
        cmp.w   #O_ACORN,d0
        beq     .acorn
        cmp.w   #O_BEETLE,d0
        beq     .beetle
        cmp.w   #O_BEE,d0
        beq     .bee
        cmp.w   #O_LANTERN,d0
        beq     .lantern
        cmp.w   #O_DOOR,d0
        beq     .door
        bra     .skip

.acorn: moveq   #7,d2                           ; picked up when Pip touches it
        moveq   #-6,d3
        moveq   #8,d4
        bsr     touches
        beq     .skip
        clr.w   OB_TYPE(a1)
        add.l   #100,score
        addq.w  #1,acorns
        moveq   #1,d0
        bsr     sfx
        move.l  OB_X(a1),d1
        move.l  OB_Y(a1),d2
        moveq   #4,d0
.spark: bsr     sparkle
        dbf     d0,.spark
        cmp.w   #20,acorns                      ; twenty give back a heart
        blo     .skip
        clr.w   acorns
        cmp.w   #HEARTS,hearts
        bhs.s   .bonus
        addq.w  #1,hearts
        bra     .skip
.bonus: add.l   #1000,score
        bra     .skip

.beetle:
        tst.w   OB_STATE(a1)
        bne     .flat
        move.l  OB_X(a1),d1                     ; walks, turning at walls and edges
        add.l   OB_VX(a1),d1
        move.l  d1,d5
        asr.l   #8,d5
        asr.l   #8,d5
        moveq   #8,d4
        tst.l   OB_VX(a1)
        bpl.s   .bright
        moveq   #-8,d4
.bright:
        move.l  d5,d0
        add.l   d4,d0
        move.l  OB_Y(a1),d1
        swap    d1
        ext.l   d1
        subq.l  #6,d1
        bsr     coll_at
        cmp.w   #C_SOLID,d0
        beq.s   .turn
        move.l  d5,d0
        add.l   d4,d0
        move.l  OB_Y(a1),d1
        swap    d1
        ext.l   d1
        addq.l  #1,d1
        bsr     coll_at
        tst.w   d0
        beq.s   .turn
        cmp.w   #C_THORN,d0
        beq.s   .turn
        move.l  OB_VX(a1),d0
        add.l   d0,OB_X(a1)
        bra.s   .bhit
.turn:  neg.l   OB_VX(a1)
.bhit:  moveq   #8,d2
        moveq   #-10,d3
        moveq   #0,d4
        bsr     touches
        beq     .skip
        bsr     stomp_or_hurt
        bra     .skip
.flat:  subq.w  #1,OB_STATE(a1)                 ; squashed: gone after a while
        cmp.w   #1,OB_STATE(a1)
        bne     .skip
        clr.w   OB_TYPE(a1)
        bra     .skip

.bee:   tst.w   OB_STATE(a1)
        bne.s   .beefall
        move.l  OB_X(a1),d1                     ; to and fro about its home, bobbing
        add.l   OB_VX(a1),d1
        move.l  d1,OB_X(a1)
        swap    d1
        sub.w   OB_HOME(a1),d1
        cmp.w   #40,d1
        bgt.s   .beeturn
        cmp.w   #-40,d1
        bge.s   .beebob
.beeturn:
        neg.l   OB_VX(a1)
.beebob:
        move.w  OB_T(a1),d0
        lsl.w   #2,d0
        bsr     sin256
        muls.w  #3072,d0                        ; ±12 pixels in 16.16
        add.l   OB_BASE(a1),d0
        move.l  d0,OB_Y(a1)
        moveq   #8,d2
        moveq   #-6,d3
        moveq   #6,d4
        bsr     touches
        beq     .skip
        bsr     stomp_or_hurt
        bra     .skip
.beefall:
        add.l   #GRAVITY,OB_VY(a1)              ; stunned: falls out of sight
        move.l  OB_VY(a1),d0
        add.l   d0,OB_Y(a1)
        cmp.l   #((LEVEL_H*16)+40)<<16,OB_Y(a1)
        blt     .skip
        clr.w   OB_TYPE(a1)
        bra     .skip

.lantern:
        tst.w   OB_STATE(a1)
        bne     .skip
        move.l  px,d0                           ; passed: lit, and where he starts again
        cmp.l   OB_X(a1),d0
        blt     .skip
        move.w  #1,OB_STATE(a1)
        move.l  OB_X(a1),check_x
        move.l  OB_Y(a1),check_y
        moveq   #4,d0
        bsr     sfx
        move.l  OB_X(a1),d1
        move.l  OB_Y(a1),d2
        sub.l   #22<<16,d2
        moveq   #5,d0
.lspark:
        bsr     sparkle
        dbf     d0,.lspark
        bra     .skip

.door:  move.l  px,d0                           ; at the door: home
        sub.l   OB_X(a1),d0
        bpl.s   .dpos
        neg.l   d0
.dpos:  cmp.l   #12<<16,d0
        bgt.s   .skip
        tst.w   ground
        beq.s   .skip
        move.w  #ST_WON,state
        move.w  #180,dying
        clr.l   pvx
        moveq   #5,d0
        bsr     sfx
        moveq   #0,d0
        move.w  hearts,d0
        mulu.w  #1000,d0
        add.l   d0,score
        move.l  OB_X(a1),d1
        move.l  OB_Y(a1),d2
        sub.l   #30<<16,d2
        moveq   #12,d0
.dspark:
        bsr     sparkle
        dbf     d0,.dspark
        bsr     clear_text
        cmp.w   #LEVELS-1,level
        bhs.s   .home
        lea     txt_onward(pc),a0               ; a door on the way
        move.l  #(SW/2)<<16|60,d1
        bsr     text_centred
        bra.s   .skip
.home:  lea     txt_home(pc),a0
        move.l  #(SW/2)<<16|60,d1
        bsr     text_centred
        bsr     score_text

.skip:  lea     OB_SIZE(a1),a1
        dbf     d7,.next
        movem.l (sp)+,d0-d7/a0-a1
        rts

; Does Pip touch the thing at A1? D2 = half its width, D3/D4 = its top and bottom from
; its y (pixels). → Z clear if so.
touches:
        movem.l d0-d5,-(sp)
        cmp.w   #ST_PLAY,state
        bne.s   .no
        move.l  px,d0
        sub.l   OB_X(a1),d0
        swap    d0
        ext.l   d0
        bpl.s   .pos
        neg.l   d0
.pos:   addq.l  #HALF_W,d2
        cmp.l   d2,d0
        bge.s   .no
        move.l  OB_Y(a1),d5
        swap    d5
        ext.l   d5
        move.l  py,d1                           ; Pip's feet
        swap    d1
        ext.l   d1
        add.l   d5,d3                           ; the thing's top
        add.l   d5,d4                           ; and bottom
        cmp.l   d3,d1                           ; feet above its top: no
        ble.s   .no
        sub.l   #BODY_H,d1                      ; head below its bottom: no
        cmp.l   d4,d1
        bge.s   .no
        movem.l (sp)+,d0-d5
        moveq   #1,d0                           ; Z clear
        rts
.no:    movem.l (sp)+,d0-d5
        moveq   #0,d0                           ; Z set
        rts

; Pip touches a beetle or a bee: from above it is squashed and he bounces, otherwise he is hurt
stomp_or_hurt:
        tst.l   pvy
        ble     .hurt
        move.l  OB_Y(a1),d0                     ; its top, and a little more
        sub.l   #6<<16,d0
        cmp.w   #O_BEE,OB_TYPE(a1)
        beq.s   .top
        sub.l   #4<<16,d0
.top:   move.l  py,d1                           ; where his feet were a frame ago
        sub.l   pvy,d1
        cmp.l   d0,d1                           ; above it then: a stomp
        bgt.s   .hurt
        move.l  #-STOMP_V,pvy
        btst    #IN_JUMP,joy
        beq.s   .low
        move.l  #-JUMP_V,pvy
.low:   add.l   #200,score
        moveq   #2,d0
        bsr     sfx
        move.w  #40,OB_STATE(a1)                ; a beetle stays flat 40 frames
        cmp.w   #O_BEE,OB_TYPE(a1)
        bne.s   .puff
        move.w  #1,OB_STATE(a1)
        move.l  #-$10000,OB_VY(a1)
.puff:  move.l  OB_X(a1),d1
        move.l  OB_Y(a1),d2
        moveq   #3,d0
        bra     puff
.hurt:  bra     hurt

; ════════════════════════════════════════════════════════════════════════
; Particles: sparkles and dust
; ════════════════════════════════════════════════════════════════════════

; A sparkle at D1, D2 (16.16), flying out in a direction picked from the frame and D0
sparkle:
        movem.l d0-d3/a0,-(sp)
        bsr     new_particle
        beq.s   .none
        move.w  #1,PT_TYPE(a0)
        move.w  #24,PT_LIFE(a0)
        move.l  d1,PT_X(a0)
        move.l  d2,PT_Y(a0)
        move.l  frame,d3
        lsl.l   #5,d3
        mulu.w  #53,d0
        add.w   d3,d0
        move.l  d0,d3
        bsr     sin256
        lsl.l   #8,d0                           ; ±1 pixel a frame
        move.l  d0,PT_VX(a0)
        move.l  d3,d0
        add.w   #64,d0
        bsr     sin256
        lsl.l   #8,d0
        sub.l   #$8000,d0
        move.l  d0,PT_VY(a0)
.none:  movem.l (sp)+,d0-d3/a0
        rts

; Dust at D1, D2 (16.16)
puff:   movem.l d0/a0,-(sp)
        bsr     new_particle
        beq.s   .none
        move.w  #2,PT_TYPE(a0)
        move.w  #15,PT_LIFE(a0)
        move.l  d1,PT_X(a0)
        sub.l   #4<<16,d2
        move.l  d2,PT_Y(a0)
        clr.l   PT_VX(a0)
        move.l  #-$4000,PT_VY(a0)
.none:  movem.l (sp)+,d0/a0
        rts

; Dust at Pip's feet
feet_puff:
        movem.l d1-d2,-(sp)
        move.l  px,d1
        move.l  py,d2
        bsr     puff
        movem.l (sp)+,d1-d2
        rts

; → A0 = a free particle, Z set if there is none
new_particle:
        move.l  d0,-(sp)
        lea     particles,a0
        moveq   #MAX_PART-1,d0
.find:  tst.w   PT_TYPE(a0)
        beq.s   .found
        lea     PT_SIZE(a0),a0
        dbf     d0,.find
        movem.l (sp)+,d0                        ; (movem leaves the flags alone)
        ori.b   #4,ccr                          ; Z set: none free
        rts
.found: movem.l (sp)+,d0
        andi.b  #$FB,ccr                        ; Z clear
        rts

update_particles:
        movem.l d0-d1/a0,-(sp)
        lea     particles,a0
        moveq   #MAX_PART-1,d0
.next:  tst.w   PT_TYPE(a0)
        beq.s   .skip
        subq.w  #1,PT_LIFE(a0)
        bne.s   .live
        clr.w   PT_TYPE(a0)
        bra.s   .skip
.live:  move.l  PT_VX(a0),d1
        add.l   d1,PT_X(a0)
        move.l  PT_VY(a0),d1
        add.l   d1,PT_Y(a0)
        cmp.w   #1,PT_TYPE(a0)
        bne.s   .skip
        add.l   #$1800,PT_VY(a0)                ; sparkles fall a little
.skip:  lea     PT_SIZE(a0),a0
        dbf     d0,.next
        movem.l (sp)+,d0-d1/a0
        rts

; ════════════════════════════════════════════════════════════════════════
; The camera
; ════════════════════════════════════════════════════════════════════════

update_camera:
        movem.l d0-d1,-(sp)
        cmp.w   #ST_PLAY,state
        bne.s   .done
        ; ahead of Pip in the way he faces
        move.l  px,d0
        sub.l   #136<<16,d0
        tst.w   facing
        bne.s   .left
        add.l   #24<<16,d0
        bra.s   .ahead
.left:  sub.l   #24<<16,d0
.ahead: bsr.s   clamp_camx
        sub.l   camx,d0
        asr.l   #3,d0                           ; an eighth of the way each frame
        add.l   d0,camx
        move.l  py,d0
        sub.l   #140<<16,d0                     ; his feet about 140 down
        bpl.s   .ypos
        moveq   #0,d0
.ypos:  cmp.l   #MAX_CAMY<<16,d0
        ble.s   .yok
        move.l  #MAX_CAMY<<16,d0
.yok:   sub.l   camy,d0
        asr.l   #3,d0
        add.l   d0,camy
.done:  movem.l (sp)+,d0-d1
        rts

clamp_camx:
        tst.l   d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.l   #MAX_CAMX<<16,d0
        ble.s   .ok
        move.l  #MAX_CAMX<<16,d0
.ok:    rts

; ════════════════════════════════════════════════════════════════════════
; Drawing
; ════════════════════════════════════════════════════════════════════════

; The layers' scrolling, the bitmap, the sky, the motes, leaves and ferns
draw_world:
        movem.l d0-d7/a0-a1/a5,-(sp)
        lea     VID,a5
        move.l  camx,d6
        swap    d6
        ext.l   d6                              ; the camera in whole pixels
        move.l  camy,d7
        swap    d7
        ext.l   d7
        move.w  d6,cam_px
        move.w  d7,cam_py
        lea     VID_TILE(a5),a0
        move.l  d6,TL_SCROLLX(a0)
        move.l  d7,TL_SCROLLY(a0)
        lea     VID_TILE+VID_TILE_SIZE(a5),a0
        move.l  d6,d0
        asr.l   #1,d0
        move.l  d0,TL_SCROLLX(a0)
        move.l  d7,d0
        asr.l   #1,d0
        add.l   #BG_GROUND-150,d0
        move.l  d0,TL_SCROLLY(a0)
        bsr     draw_far
        bsr     build_copper
        bsr     draw_ambient
        movem.l (sp)+,d0-d7/a0-a1/a5
        rts

; The bitmap: the mountains (opaque), then the pines and the far forest over them
draw_far:
        lea     BLT,a0
        ; the sky above the mountains, colour 0
        move.l  #screen,BLT_DST(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        move.w  #34,BLT_H(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        clr.l   BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
        lea     far,a1
        moveq   #16,d1                          ; 1/16 of the camera
        moveq   #34,d2                          ; its top
        move.w  #FAR0_H,d3
        moveq   #0,d4                           ; no mask
        bsr.s   .strip
        lea     far+(FAR_W*FAR0_H),a1
        moveq   #8,d1
        moveq   #58,d2
        move.w  #FAR1_H,d3
        moveq   #BLT_MASK,d4
        bsr.s   .strip
        lea     far+(FAR_W*(FAR0_H+FAR1_H)),a1
        moveq   #4,d1
        moveq   #78,d2
        move.w  #FAR2_H,d3
        moveq   #BLT_MASK,d4
        ; A1 = the strip, D1 = how much slower than the camera, D2 = its top on the
        ; screen with the camera at the top, D3 = its height, D4 = the flags
.strip: moveq   #0,d0
        move.w  cam_px,d0
        divu.w  d1,d0
        and.l   #$FFFF,d0
        divu.w  #FAR_W/2,d0
        swap    d0                              ; the offset in the 320-pixel period
        and.l   #$FFFF,d0
        add.l   d0,a1
        moveq   #0,d0
        move.w  cam_py,d0
        lsr.w   #1,d1
        divu.w  d1,d0                           ; half as slow up and down
        and.l   #$FFFF,d0
        sub.l   d0,d2                           ; the top on the screen
        bpl.s   .top
        moveq   #0,d2
.top:   move.l  #SH,d0                          ; clipped at the bottom
        sub.l   d2,d0
        cmp.w   d0,d3
        bls.s   .high
        move.w  d0,d3
.high:  mulu.w  #SW,d2
        add.l   #screen,d2
        move.l  a1,BLT_SRC(a0)
        move.l  #FAR_W,BLT_SRC_STRIDE(a0)
        move.l  d2,BLT_DST(a0)
        move.w  d3,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)                   ; and BLT_SRC_H: no scaling
        move.w  d4,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        rts

; The sky: colour 0 on each line, from the gradient, a little lower as the camera rises
build_copper:
        movem.l d0-d2/a0-a1,-(sp)
        lea     copper,a0
        move.l  cur_sky,a1
        moveq   #0,d1
        move.w  cam_py,d1
        lsr.w   #2,d1
        lsl.w   #2,d1
        add.l   d1,a1
        moveq   #0,d0
.line:  move.w  d0,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  (a1)+,(a0)+
        addq.w  #1,d0
        cmp.w   #SH,d0
        blo.s   .line
        move.w  #COP_END,(a0)+
        movem.l (sp)+,d0-d2/a0-a1
        rts

; The light motes, the leaves and the ferns: they live on the screen, and drift with
; the camera at their own speeds
init_ambient:
        movem.l d0-d2/a0,-(sp)
        lea     ambient,a0
        moveq   #N_MOTES+N_LEAFB+N_LEAFF-1,d0
        moveq   #0,d1
.next:  move.w  d1,d2
        mulu.w  #97,d2
        and.l   #$FFFF,d2
        divu.w  #SW,d2
        swap    d2
        move.w  d2,(a0)+                        ; x
        move.w  d1,d2
        mulu.w  #61,d2
        and.l   #$FFFF,d2
        divu.w  #SH,d2
        swap    d2
        move.w  d2,(a0)+                        ; y
        addq.w  #1,d1
        dbf     d0,.next
        movem.l (sp)+,d0-d2/a0
        rts

draw_ambient:
        movem.l d0-d7/a0-a2,-(sp)
        ; how far the camera moved since the last frame
        move.w  cam_px,d5
        sub.w   last_cx,d5
        move.w  cam_px,last_cx
        cmp.w   #32,d5                          ; a jump (a new start): no drift
        blt.s   .small
        moveq   #0,d5
.small: cmp.w   #-32,d5
        bgt.s   .small2
        moveq   #0,d5
.small2:
        lea     ambient,a2
        ; the motes: wander slowly, drift at a third of the camera
        moveq   #0,d7
.mote:  move.w  d7,d3
        mulu.w  #37,d3                          ; each its own phase
        move.l  frame,d0
        add.w   d3,d0
        bsr     sin256
        asr.l   #5,d0                           ; ±8 pixels
        move.w  (a2),d1
        move.w  d5,d2
        ext.l   d2
        divs.w  #3,d2
        sub.w   d2,d1
        bsr     wrap_x
        move.w  d1,(a2)
        add.w   d0,d1
        move.l  frame,d0
        lsr.l   #1,d0
        add.w   d3,d0
        add.w   d3,d0
        bsr     sin256
        asr.l   #5,d0
        move.w  2(a2),d2
        lsr.w   #1,d2                           ; the upper half of the screen
        add.w   #24,d2
        add.w   d0,d2
        lea     sprites+S_MOTE,a0
        move.l  #(S_MOTE_W<<16)|S_MOTE_H,d3
        move.l  #PRIO1,d4
        move.l  d7,d0
        add.l   #SPR_MOTE,d0
        ext.l   d1
        ext.l   d2
        bsr     put_sprite
        addq.l  #4,a2
        addq.w  #1,d7
        cmp.w   #N_MOTES,d7
        blo     .mote
        ; leaves behind (slow, small drift) and in front (faster)
        moveq   #0,d7
.leaf:  moveq   #1,d6                           ; how fast they fall, and drift
        move.l  #PRIO1,d4
        move.l  d7,d0
        add.l   #SPR_LEAFB,d0
        cmp.w   #N_LEAFB,d7
        blo.s   .back
        moveq   #2,d6
        move.l  #PRIO3,d4
        move.l  d7,d0
        add.l   #SPR_LEAFF-N_LEAFB,d0
.back:  move.l  d0,-(sp)
        move.w  (a2),d1
        move.w  d5,d2
        muls.w  d6,d2
        asr.w   #1,d2
        sub.w   d2,d1
        move.l  frame,d0                        ; the breeze
        and.w   #1,d0
        add.w   d0,d1
        bsr     wrap_x
        move.w  d1,(a2)
        move.w  2(a2),d2
        move.l  frame,d0
        and.w   #1,d0
        beq.s   .stay
        add.w   d6,d2
.stay:  cmp.w   #SH+8,d2
        blt.s   .in
        moveq   #-8,d2
.in:    move.w  d2,2(a2)
        ; a swing from side to side
        move.l  frame,d0
        lsl.w   #2,d0
        move.w  d7,d3
        mulu.w  #40,d3
        add.w   d3,d0
        move.w  d0,d3
        bsr     sin256
        asr.l   #6,d0
        add.w   d0,d1
        lea     sprites+S_LEAF0_0,a0
        btst    #6,d3                           ; turning over
        beq.s   .flat
        lea     sprites+S_LEAF0_1,a0
.flat:  btst    #0,d7
        beq.s   .colour
        add.l   #S_LEAF1_0-S_LEAF0_0,a0
.colour:
        move.l  #(S_LEAF0_0_W<<16)|S_LEAF0_0_H,d3
        move.l  (sp)+,d0
        ext.l   d1
        ext.l   d2
        bsr     put_sprite
        addq.l  #4,a2
        addq.w  #1,d7
        cmp.w   #N_LEAFB+N_LEAFF,d7
        blo     .leaf
        ; ferns along the bottom, faster than the playfield
        moveq   #0,d7
.fern:  move.w  cam_px,d1
        mulu.w  #5,d1
        lsr.l   #2,d1                           ; 1.25 × the camera
        neg.l   d1
        move.w  d7,d0
        mulu.w  #136,d0
        add.l   d0,d1
        and.l   #$3FF,d1                        ; a 1024-pixel round
        sub.l   #80,d1
        cmp.l   #SW+70,d1
        bgt.s   .fernoff
        move.l  #SH-30,d2
        move.w  cam_py,d0
        sub.w   #MAX_CAMY,d0
        neg.w   d0
        ext.l   d0
        add.l   d0,d2                           ; lower when the camera is up
        lea     sprites+S_FERN_0,a0
        btst    #0,d7
        beq.s   .f0
        lea     sprites+S_FERN_1,a0
.f0:    move.l  #(S_FERN_0_W<<16)|S_FERN_0_H,d3
        move.l  #PRIO3,d4
        bra.s   .fput
.fernoff:
        moveq   #0,d4
.fput:  move.l  d7,d0
        add.l   #SPR_FERN,d0
        bsr     put_sprite
        addq.w  #1,d7
        cmp.w   #N_FERNS,d7
        blo.s   .fern
        movem.l (sp)+,d0-d7/a0-a2
        rts

; D1.w kept within -16 … SW+16
wrap_x: cmp.w   #-16,d1
        bge.s   .low
        add.w   #SW+32,d1
.low:   cmp.w   #SW+16,d1
        blt.s   .ok
        sub.w   #SW+32,d1
.ok:    rts

; Every thing in the level as a sprite, where the camera sees it
draw_objects:
        movem.l d0-d7/a0-a2,-(sp)
        lea     objects,a1
        moveq   #0,d7
.next:  move.w  OB_TYPE(a1),d5
        beq     .off
        move.l  OB_X(a1),d1
        swap    d1
        ext.l   d1
        sub.w   cam_px,d1
        cmp.w   #-48,d1
        blt     .off
        cmp.w   #SW+48,d1
        bgt     .off
        move.l  OB_Y(a1),d2
        swap    d2
        ext.l   d2
        sub.w   cam_py,d2
        move.l  #PRIO2,d4
        cmp.w   #O_ACORN,d5
        bne.s   .beetle
        move.w  OB_T(a1),d0                     ; bobbing, and now and then a glint
        lsl.w   #2,d0
        move.w  d0,d6
        bsr     sin256
        asr.l   #7,d0
        add.l   d0,d2
        lea     sprites+S_ACORN_0,a0
        and.w   #$1C0,d6
        bne.s   .dull
        lea     sprites+S_ACORN_1,a0
.dull:  subq.l  #S_ACORN_0_W/2,d1
        subq.l  #S_ACORN_0_H/2,d2
        move.l  #(S_ACORN_0_W<<16)|S_ACORN_0_H,d3
        bra     .put
.beetle:
        cmp.w   #O_BEETLE,d5
        bne.s   .bee
        lea     sprites+S_BEETLE_0,a0
        move.w  OB_T(a1),d0
        btst    #3,d0
        beq.s   .bf
        lea     sprites+S_BEETLE_1,a0
.bf:    tst.w   OB_STATE(a1)
        beq.s   .walk
        lea     sprites+S_BEETLE_FLAT,a0
.walk:  tst.l   OB_VX(a1)                       ; the picture faces right
        bpl.s   .bright
        or.w    #SPR_FLIPX,d4
.bright:
        sub.l   #S_BEETLE_0_W/2,d1
        sub.l   #S_BEETLE_0_H-1,d2
        move.l  #(S_BEETLE_0_W<<16)|S_BEETLE_0_H,d3
        bra     .put
.bee:   cmp.w   #O_BEE,d5
        bne.s   .lantern
        lea     sprites+S_BEE_0,a0
        move.w  OB_T(a1),d0
        btst    #1,d0
        beq.s   .wing
        lea     sprites+S_BEE_1,a0
.wing:  tst.l   OB_VX(a1)
        bpl.s   .beeright
        or.w    #SPR_FLIPX,d4
.beeright:
        tst.w   OB_STATE(a1)
        beq.s   .alive
        or.w    #SPR_FLIPY,d4
.alive: sub.l   #S_BEE_0_W/2,d1
        sub.l   #S_BEE_0_H/2,d2
        move.l  #(S_BEE_0_W<<16)|S_BEE_0_H,d3
        bra     .put
.lantern:
        cmp.w   #O_LANTERN,d5
        bne.s   .door
        lea     sprites+S_LANTERN_OFF,a0
        tst.w   OB_STATE(a1)
        beq.s   .unlit
        lea     sprites+S_LANTERN_ON,a0
.unlit: sub.l   #S_LANTERN_OFF_W/2,d1
        sub.l   #S_LANTERN_OFF_H,d2
        move.l  #(S_LANTERN_OFF_W<<16)|S_LANTERN_OFF_H,d3
        bra     .put
.door:  lea     sprites+S_DOOR,a0
        sub.l   #S_DOOR_W/2,d1
        sub.l   #S_DOOR_H,d2
        move.l  #(S_DOOR_W<<16)|S_DOOR_H,d3
        ; and its glow, breathing
        movem.l d0-d4/a0,-(sp)
        add.l   #(S_DOOR_W-S_HALO_W)/2,d1
        add.l   #18,d2
        move.l  frame,d0
        lsl.w   #2,d0
        bsr     sin256
        asr.l   #2,d0
        add.l   #128,d0                         ; 64–192
        move.l  #SPR_HALO,d5
        lea     VID+VID_SPRITE+(SPR_HALO*VID_SPRITE_SIZE),a2
        move.w  d0,SPR_ALPHA(a2)
        move.l  #$20000,SPR_SCALEX(a2)
        move.l  #$20000,SPR_SCALEY(a2)
        sub.l   #S_HALO_W/2,d1
        sub.l   #S_HALO_H/2,d2
        lea     sprites+S_HALO,a0
        move.l  #(S_HALO_W<<16)|S_HALO_H,d3
        move.l  #PRIO2,d4
        move.l  d5,d0
        bsr     put_sprite
        movem.l (sp)+,d0-d4/a0
        bra.s   .put
.off:   moveq   #0,d4
.put:   move.l  d7,d0                           ; its sprite (D0 was used on the way)
        add.l   #SPR_OBJ,d0
        bsr     put_sprite
        lea     OB_SIZE(a1),a1
        addq.w  #1,d7
        cmp.w   #MAX_OBJ,d7
        blo     .next
        movem.l (sp)+,d0-d7/a0-a2
        rts

draw_player:
        movem.l d0-d4/a0,-(sp)
        move.l  px,d1
        swap    d1
        ext.l   d1
        sub.w   cam_px,d1
        sub.l   #S_PIP_IDLE0_W/2,d1
        move.l  py,d2
        swap    d2
        ext.l   d2
        sub.w   cam_py,d2
        sub.l   #S_PIP_IDLE0_H-1,d2
        move.w  pic,d0
        lsl.w   #2,d0
        lea     pip_pics(pc),a0
        move.l  (a0,d0.w),a0
        add.l   #sprites,a0
        move.l  #(S_PIP_IDLE0_W<<16)|S_PIP_IDLE0_H,d3
        move.l  #PRIO2,d4
        tst.w   facing
        beq.s   .right
        or.w    #SPR_FLIPX,d4
.right: cmp.w   #ST_TITLE,state
        bne.s   .shown
        moveq   #0,d4
.shown: tst.w   invuln                          ; blinking while he cannot be hurt
        beq.s   .put
        move.l  frame,d0
        btst    #2,d0
        beq.s   .put
        moveq   #0,d4
.put:   move.l  #SPR_PLAYER,d0
        bsr     put_sprite
        move.w  fade,VID+VID_SPRITE+(SPR_PLAYER*VID_SPRITE_SIZE)+SPR_ALPHA
        movem.l (sp)+,d0-d4/a0
        rts

draw_particles:
        movem.l d0-d7/a0-a1,-(sp)
        lea     particles,a1
        moveq   #0,d7
.next:  move.l  d7,d0
        add.l   #SPR_PART,d0
        moveq   #0,d4
        move.w  PT_TYPE(a1),d5
        beq.s   .put
        move.l  PT_X(a1),d1
        swap    d1
        ext.l   d1
        sub.w   cam_px,d1
        move.l  PT_Y(a1),d2
        swap    d2
        ext.l   d2
        sub.w   cam_py,d2
        move.w  PT_LIFE(a1),d6
        cmp.w   #1,d5
        bne.s   .dust
        lsr.w   #3,d6                           ; 2, 1, 0 as it fades: the big one first
        neg.w   d6
        addq.w  #3,d6
        mulu.w  #S_SPARKLE_1-S_SPARKLE_0,d6
        lea     sprites+S_SPARKLE_0,a0
        add.l   d6,a0
        subq.l  #S_SPARKLE_0_W/2,d1
        subq.l  #S_SPARKLE_0_H/2,d2
        move.l  #(S_SPARKLE_0_W<<16)|S_SPARKLE_0_H,d3
        move.l  #PRIO3,d4
        bra.s   .put
.dust:  divu.w  #6,d6                           ; 2, 1, 0
        neg.w   d6
        addq.w  #2,d6
        and.l   #$FFFF,d6
        mulu.w  #S_PUFF_1-S_PUFF_0,d6
        lea     sprites+S_PUFF_0,a0
        add.l   d6,a0
        subq.l  #S_PUFF_0_W/2,d1
        subq.l  #S_PUFF_0_H/2,d2
        move.l  #(S_PUFF_0_W<<16)|S_PUFF_0_H,d3
        move.l  #PRIO2,d4
.put:   bsr     put_sprite
        lea     PT_SIZE(a1),a1
        addq.w  #1,d7
        cmp.w   #MAX_PART,d7
        blo     .next
        movem.l (sp)+,d0-d7/a0-a1
        rts

; The hearts and the acorns at the top left, the score at the top right
draw_hud:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d7                           ; three hearts, empty ones hidden
.heart: lea     sprites+S_HEART,a0
        move.l  d7,d1
        mulu.w  #13,d1
        addq.l  #6,d1
        moveq   #5,d2
        move.l  #(S_HEART_W<<16)|S_HEART_H,d3
        move.l  #PRIO3,d4
        cmp.w   hearts,d7
        blo.s   .full
        moveq   #0,d4
.full:  move.l  d7,d0
        add.l   #SPR_HUD,d0
        bsr     put_sprite
        addq.w  #1,d7
        cmp.w   #HEARTS,d7
        blo.s   .heart
        lea     sprites+S_ACORN_0,a0            ; the acorns
        moveq   #48,d1
        moveq   #4,d2
        move.l  #(S_ACORN_0_W<<16)|S_ACORN_0_H,d3
        move.l  #PRIO3,d4
        move.l  #SPR_HUD+3,d0
        bsr     put_sprite
        lea     line_buf,a1
        move.b  #'x',(a1)+
        moveq   #0,d0
        move.w  acorns,d0
        moveq   #2,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #(62<<16)|7,d1
        move.l  #SPR_HUD+4,d2
        bsr     text_at
        lea     line_buf,a1                     ; the score
        move.l  score,d0
        moveq   #6,d1
        bsr     digits
        clr.b   (a1)
        lea     line_buf,a0
        move.l  #((SW-48)<<16)|7,d1
        move.l  #SPR_HUD+8,d2
        bsr     text_at
        movem.l (sp)+,d0-d7/a0-a1
        rts

; ════════════════════════════════════════════════════════════════════════
; Text in the little font, as sprites
; ════════════════════════════════════════════════════════════════════════

; A0 = text, D1 = x << 16 | y, D2 = the first sprite → D2 = the next one
text_at:
        movem.l d0-d1/d3-d7/a0-a2,-(sp)
        move.l  d1,d5
        swap    d5                              ; x
        move.w  d1,d6                           ; y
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
        mulu.w  #7*9,d0
        movem.l d0-d2/a0,-(sp)
        lea     smallfont,a0
        add.l   d0,a0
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

; A0 = text, D1 = the middle x << 16 | y: from the next free text sprite
text_centred:
        movem.l d0-d2/a0,-(sp)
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
        move.w  text_next,d2
        ext.l   d2
        bsr     text_at
        move.w  d2,text_next
        movem.l (sp)+,d0-d2/a0
        rts

clear_text:
        movem.l d0-d4,-(sp)
        move.l  #SPR_TEXT,d0
.off:   moveq   #0,d4
        bsr     put_sprite
        addq.l  #1,d0
        cmp.l   #SPR_END,d0
        blo.s   .off
        move.w  #SPR_TEXT,text_next
        movem.l (sp)+,d0-d4
        rts

; D0 = a number, D1 = how many digits: written to A1, which moves on
digits: movem.l d0-d3,-(sp)
        add.l   d1,a1
        move.l  a1,d3
        subq.w  #1,d1
.digit: divul.l #10,d2:d0                       ; D0 = the rest, D2 = the remainder
        add.b   #'0',d2
        move.b  d2,-(a1)
        dbf     d1,.digit
        move.l  d3,a1
        movem.l (sp)+,d0-d3
        rts

; ════════════════════════════════════════════════════════════════════════
; Sprites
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
        movem.l d0-d1/a0,-(sp)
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
        movem.l (sp)+,d0-d1/a0
        rts

; D0 = an angle (0–255 a turn) → D0.l = sin · 256
sin256: move.l  a0,-(sp)
        and.l   #255,d0
        add.w   d0,d0
        lea     sine,a0
        move.w  (a0,d0.w),d0
        ext.l   d0
        move.l  (sp)+,a0
        rts

; ════════════════════════════════════════════════════════════════════════
; Sound effects, on voices 24–27 (the music uses the first eight)
; ════════════════════════════════════════════════════════════════════════

; D0 = which: 0 jump, 1 acorn, 2 stomp, 3 hurt, 4 lantern, 5 the door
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
        dc.w    24,WAVE_SQUARE
        dc.l    62<<16,$C000,22<<16,160<<16
        dc.w    10,0                            ; the jump: rising
        dc.w    25,WAVE_PULSE
        dc.l    83<<16,$10000,20<<16,180<<16
        dc.w    6,0                             ; an acorn: a bright blip up
        dc.w    26,WAVE_TRIANGLE
        dc.l    55<<16,-$30000,40<<16,120<<16
        dc.w    8,0                             ; a stomp: a drop
        dc.w    27,WAVE_SAW
        dc.l    58<<16,-$18000,26<<16,300<<16
        dc.w    16,0                            ; hurt
        dc.w    25,WAVE_SINE
        dc.l    72<<16,$8000,28<<16,500<<16
        dc.w    24,0                            ; a lantern lit
        dc.w    24,WAVE_PULSESAWTRI
        dc.l    67<<16,$6000,30<<16,1200<<16
        dc.w    80,0                            ; the door

pip_pics:
        dc.l    S_PIP_IDLE0,S_PIP_IDLE1,S_PIP_RUN0,S_PIP_RUN1,S_PIP_RUN2,S_PIP_RUN3
        dc.l    S_PIP_RUN4,S_PIP_RUN5,S_PIP_JUMP,S_PIP_FALL,S_PIP_HURT

txt_title:  dc.b    "GREENWOOD",0
txt_press:  dc.b    "PRESS SPACE OR Z TO START",0
txt_keys:   dc.b    "ARROWS WALK - SPACE JUMPS - HOLD TO JUMP HIGHER",0
txt_over:   dc.b    "THE FOREST SLEEPS - GAME OVER",0
txt_home:   dc.b    "PIP IS HOME!",0
txt_onward: dc.b    "ON INTO THE WOOD!",0
txt_level1: dc.b    "LEVEL 1 - MORNING",0
txt_level2: dc.b    "LEVEL 2 - DUSK",0
txt_level3: dc.b    "LEVEL 3 - NIGHT",0
txt_score:  dc.b    "SCORE ",0
        even

; ════════════════════════════════════════════════════════════════════════
; Data
; ════════════════════════════════════════════════════════════════════════

        data
        even
palette:    incbin  "palette.bin"              ; the day's
palette_2:  incbin  "palette_2.bin"             ; dusk
palette_3:  incbin  "palette_3.bin"             ; night

; the levels: map, things, sky, palette, name; where Pip starts
levels: dc.l    map_1,objects_1,sky_1,palette,txt_level1
        dc.w    START1_X,START1_Y
        dc.l    map_2,objects_2,sky_2,palette_2,txt_level2
        dc.w    START2_X,START2_Y
        dc.l    map_3,objects_3,sky_3,palette_3,txt_level3
        dc.w    START3_X,START3_Y
sky_1:      incbin  "sky_1.bin"
sky_2:      incbin  "sky_2.bin"
sky_3:      incbin  "sky_3.bin"
sine:       incbin  "sine.bin"
coll:       incbin  "coll.bin"
map_1:      incbin  "map_1.bin"
map_2:      incbin  "map_2.bin"
map_3:      incbin  "map_3.bin"
        even
map1:       incbin  "map1.bin"
objects_1:  incbin  "objects_1.bin"
objects_2:  incbin  "objects_2.bin"
objects_3:  incbin  "objects_3.bin"
fontmap:    incbin  "fontmap.bin"
        even
tiles0:     incbin  "tiles0.bin"
tiles1:     incbin  "tiles1.bin"
far:        incbin  "far.bin"
sprites:    incbin  "sprites.bin"
smallfont:  incbin  "font.bin"
        even
bigfont:    incbin  "../demo/font.bin"
song:       incbin  "greenwood.n68s"

        bss
        even
frame:      ds.l    1
state:      ds.w    1
joy:        ds.b    1
joy_new:    ds.b    1
camx:       ds.l    1                           ; 16.16
camy:       ds.l    1
cam_px:     ds.w    1                           ; whole pixels, this frame
cam_py:     ds.w    1
last_cx:    ds.w    1
px:         ds.l    1                           ; Pip's feet, 16.16
py:         ds.l    1
pvx:        ds.l    1
pvy:        ds.l    1
ground:     ds.w    1
coyote:     ds.w    1
jbuf:       ds.w    1
facing:     ds.w    1                           ; 0 right, 1 left
anim:       ds.w    1
pic:        ds.w    1
invuln:     ds.w    1
hearts:     ds.w    1
acorns:     ds.w    1
score:      ds.l    1
check_x:    ds.l    1
check_y:    ds.l    1
dying:      ds.w    1
fade:       ds.w    1                           ; Pip's see-through, at the door
won:        ds.w    1
level:      ds.w    1                           ; 0 the morning, 1 dusk, 2 night
level_ptr:  ds.l    1
cur_map:    ds.l    1
cur_objects: ds.l   1
cur_sky:    ds.l    1
banner:     ds.w    1                           ; frames the level's name is still shown
on_spring:  ds.b    1
bounce:     ds.b    1                           ; thrown by a mushroom: no cut until the top
title_t:    ds.w    1
text_next:  ds.w    1
sfx_state:  ds.b    4*12
line_buf:   ds.b    64
ambient:    ds.l    N_MOTES+N_LEAFB+N_LEAFF
objects:    ds.b    MAX_OBJ*OB_SIZE
particles:  ds.b    MAX_PART*PT_SIZE
copper:     ds.l    (SH+1)*2
screen:     ds.b    SW*SH
