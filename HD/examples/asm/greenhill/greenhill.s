; THE HILL IS GREEN. A point and click adventure in the bunker of Dark Corners, the evening before it: you are June, the
; child who drew a green hill, and was born where nobody has seen one.
;
; The mouse is June's torch: where it points she shines, and what is there can be seen. The left button walks there, and
; tries what is there; the right one looks at it. What she takes is in her pocket: a click there and it is in her hand, and
; the next one says what it is to be used with. Her drawings are there too: they are what she tells people things with.
; Everybody's words, and everything's names, are in script.txt, read when the game starts. (A controller's stick moves the
; pointer too, A and B are the buttons.) Esc leaves. The title is a room like any other, with nobody in it but the torch.
;
; How the evening goes on is in `story` and the scenes (sq_…): lists of who goes where, says what, and what changes.
;
; How it is drawn. A room is not a picture but what one is made of (make_graphics.cs models it and sees it by rays): each
; pixel's colour with no light on it, how far away it is, and how much the room's own lamps give it; and for each 2 × 2
; pixels which way it faces, and which small cube of the room it is in.
;
;   the picture   640 × 360, RGB565. June is put into it by the blitter, larger the nearer she is, and what of the room is
;                 nearer than she over her again
;   the light     tile layer 0, over the picture: every pixel of it is a number, 24 levels of the torch × 8 of the room's,
;                 and the palette makes darkness of it
;   the torch     a cone from her hand to where the mouse points: round on a wall she faces, long over a floor. How it lies
;                 on what is there is worked out by the FPU once a frame, and then each 2 × 2 pixels look up how near the
;                 beam's middle they are, how they face it, and whether something stands between
;   the shadows   a ray from the torch to each cube (10 units a side) in the beam, through those that are solid
;
; Level two, where some lamps go out: a room's two lights are then that with power and that without (room_light).
;
; The rooms (.room), June (june.bin) and the words are files beside the program, read when they are needed.
;
; Build:  dotnet run -c Release tools/assets/examples/asm/greenhill/make_graphics.cs     (all but the words, already made)
;         rmac -p -m68040 -i../../../../sdk -o greenhill.n68 greenhill.s

        include "nova68.i"

SW              equ     640
SH              equ     360
SROWS           equ     368                     ; (whole tiles down)
TILES_X         equ     40
TILES_Y         equ     23
TILES_N         equ     (TILES_X*TILES_Y)
LEVELS          equ     24                      ; of the torch
AS_IT_IS        equ     254                     ; the light number of what shines by itself

; Two that are to lie at whole sixteens, for MOVE16: high up in the memory
shade           equ     $02000000               ; the room's own light, with June in it: a byte a pixel
lit             equ     $02100000               ; the light layer's tiles
; … and what is read from files
room_file       equ     $02200000
june_file       equ     $02400000
mara_file       equ     $02800000
drawing_file    equ     $02C00000
sixten_file     equ     $02D00000

; The small cubes of a room, 10 units a side, from x = -20, y = -150, z = 0
CUBES_X         equ     64
CUBES_Y         equ     38
CUBES_Z         equ     25
CUBES_L         equ     (CUBES_X*CUBES_Y)
CUBES_N         equ     (CUBES_L*CUBES_Z)
BUCKETS_X       equ     20                      ; (32 pixels each)
BUCKETS_Y       equ     12
LIST_AT         equ     ((BUCKETS_X*BUCKETS_Y+1)*2) ; (where their cubes begin, after where each one's do)

; The floor in squares of 10 units, from x = 0, y = -110
WALK_X          equ     60
WALK_Y          equ     26
WALK_N          equ     (WALK_X*WALK_Y)
FLOOR_Y         equ     -110

; Somebody's file: how they look
PF_SCALE        equ     0                       ; L  65536 / the pixels a unit
PF_TALL         equ     4                       ; L  how high over their feet their words are
PF_LENSES       equ     8                       ; where the torch's glass is: eight ways, three arms, W x, y, z, 0, sixteenths
PF_PICTURES     equ     200                     ; L  where each is: eight ways, POSES
PI_LEFT         equ     0                       ; a picture: W left and top, from their feet, wide, high
PI_TOP          equ     2
PI_WIDE         equ     4
PI_HIGH         equ     6
PI_COLOURS      equ     8                       ; L  where in the file: a word a pixel, NOTHING none
PI_WAYS         equ     12                      ; L  which way each faces: a byte, 31 it shines, 255 none
PI_HALVES       equ     16                      ; L  for each 2 x 2: 31, 255 none
PI_ROWS         equ     20                      ; L  each row: W from, W how many
NOTHING         equ     $F81F
POSES           equ     13
POSE_WALK       equ     3
POSE_BLINK      equ     11
POSE_TALK       equ     12
TORCH_ON        equ     (128*128*2)             ; (from cookie to torch_on)
NO_TORCH        equ     31                      ; (a way to face that the torch does not light)

; The rooms
R_TITLE         equ     0
R_JUNE          equ     1
R_CORRIDOR      equ     2
R_CANTEEN       equ     3
R_WORKSHOP      equ     4
R_GATE          equ     5
R_HALL          equ     6                       ; (from here on: level two)
R_CELLS         equ     7
R_QUIET         equ     8
R_OFFICE        equ     9

; A thing (RO_STANDS)
TH_X            equ     0                       ; W  where she stands for it
TH_Y            equ     2
TH_WAY          equ     4                       ; W
TH_NAME         equ     6                       ; ten bytes, as in script.txt
TH_SIZE         equ     16
DOOR            equ     5                       ; (in June's room)
MOLE            equ     7
PIPE            equ     8
STRIPE          equ     11                      ; (in the corridor)
TIN             equ     4                       ; (in the canteen)
STOVE           equ     7
FUSEBOX         equ     3                       ; (in the hall)
GLASSES         equ     8
WHITE_HALL      equ     10
FOUR            equ     2                       ; (in the cells)
TRAY            equ     4
VENT            equ     5
WIRELESS        equ     6
WHITE_CELLS     equ     9
BENCH           equ     11
LOUD_LAMP       equ     3                       ; (in the quiet room)
JAR             equ     4                       ; (in Hale's)
DOME            equ     5
SOMEBODY        equ     12                      ; whoever is there, in every room
ITEMS           equ     16                      ; from here: what can be in her pocket
IT_KNOCKER      equ     16
IT_BLOCK        equ     17
IT_CUP          equ     18
IT_LEAVES       equ     19
IT_TEA          equ     20
IT_AID          equ     21
IT_HILL         equ     22
IT_CRAYONS      equ     23
IT_SPOON        equ     24
IT_BLUE         equ     25
IT_JAR          equ     26
IT_VALVE        equ     27
IT_FUSE         equ     28
IT_OURS         equ     29

; The rooms' places that change (RO_PLACES), and how they can look
PL_DOOR         equ     0                       ; June's: 0 shut, 1 open, 2 open with the block in the gap, 3 ajar
PL_PILE         equ     1                       ; 0 all the blocks, 1 without the uppermost
PL_ONLY         equ     0                       ; the canteen's mug, what is on Tomas's tray, Sixten's gate: 0, 1 gone or open;
                                                ; … the light round the big door, the glass before the yellow lamp, the title's end
PL_FUSE         equ     0                       ; the hall's: 1 gone
PL_BLUE         equ     1
PL_FOUR         equ     0                       ; the cells': 0 shut, 1 the hatch open, 2 open, 3 with the block in the gap, 4 asleep
PL_TRAY         equ     1                       ; (1 no spoon, 1 the grating down, 1 lit)
PL_VENT         equ     2
PL_SET          equ     3
PL_JAR          equ     0                       ; the office's: 1 gone
PL_VALVE        equ     1

; Sprites
SPR_BEAM        equ     0
SPR_HALO        equ     1
SPR_LAMP        equ     2
SPR_PANE        equ     3
SPR_BULBS       equ     4
BULBS           equ     13
SPR_DUST        equ     (SPR_BULBS+BULBS)
DUST            equ     36
SPR_WORDS       equ     64                      ; what she says
WORDS_N         equ     24
SPR_LABEL       equ     (SPR_WORDS+WORDS_N)     ; what is pointed at
LABEL_N         equ     8
SPR_ITEMS       equ     (SPR_LABEL+LABEL_N)     ; what is in her pocket, …
POCKET_N        equ     6
SPR_POCKET      equ     (SPR_ITEMS+POCKET_N)    ; … the pocket, …
SPR_HELD        equ     (SPR_POCKET+(POCKET_N/2)) ; … (there are three) … and what is in her hand
SPR_POINTER     equ     (SPR_HELD+1)
SPRITES         equ     (SPR_POINTER+1)

; Colours for them
C_GLOW          equ     193                     ; 16 of a warm light (1 – 192 are the darkness)
C_BULB          equ     209                     ; 7 each of the small lamps' five
C_DUST          equ     244
C_INK           equ     245                     ; the words' edge, …
C_JUNE          equ     246                     ; … hers, …
C_NAME          equ     247                     ; … a thing's name
C_POINT         equ     248
C_MARA          equ     249                     ; Mara's words
C_POINT2        equ     C_JUNE
C_ITEMS         equ     250                     ; what is in the pocket: paper, red, green, denim; and at 255 wood

        text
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
        or.w    #INP_HIDEPOINTER,INP+INP_CTRL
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
        move.w  #320,ptr_x
        move.w  #150,ptr_y
        lea     script_name,a0                  ; the words
        lea     script,a1
        move.l  #SCRIPT_MOST-2,d1
        rom     ROM_LOAD
        tst.l   d0
        bpl.s   .read
        moveq   #0,d0
.read:  lea     script,a0
        clr.b   (a0,d0.l)
        bsr     list_sections
        lea     june_name,a0                    ; June
        lea     june_file,a1
        move.l  #$00400000,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     bye
        move.l  #june_file,p_file
        move.l  #made_june,p_made
        move.w  #1,p_here
        lea     mara_name,a0                    ; Mara
        lea     mara_file,a1
        move.l  #$00400000,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     bye
        move.l  #mara_file,other+(p_file-who)
        move.l  #made_mara,other+(p_made-who)
        lea     sixten_name,a0                  ; Sixten
        lea     sixten_file,a1
        move.l  #$00100000,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     bye
        bsr     look_for_save
        lea     palettes,a5                     ; the darkness's colours, one lot for each kind of light
.light: move.l  (a5)+,d0
        beq.s   .lights
        move.l  d0,a0
        move.l  (a5)+,a2
        move.w  (a5)+,room_share
        bsr     make_palette
        bra.s   .light
.lights:
        bsr     fixed_colours
        bsr     make_bulbs
        lea     torch,a0
        lea     cookie,a1
        move.w  #(128*128/2)-1,d1
.torch: move.l  (a0)+,(a1)+
        dbf     d1,.torch
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        move.w  #1,title
        clr.w   room
        bsr     enter_room
        move.w  #VID_CTRL_BITMAP,VID+VID_CTRL

loop:   rom     ROM_WAITVBL
        bsr     colours
        bsr     read_input
        tst.w   quit
        bne     bye
        tst.w   title
        bne     on_title
        bsr     point
        bsr     act
        bsr     story
        bsr     scene
        tst.w   title                           ; (it has come to its end)
        bne     loop
        tst.l   leaving                         ; through a door: when it is dark, the other room
        beq.s   .stays
        cmp.w   #16,fade
        bne.s   .stays
        bsr     go_in
        bra     loop
.stays:
        bsr     june
        bsr     mara
        bsr     aim
        tst.w   showing                         ; (a drawing lies over it all)
        bne.s   .shows
        bsr     draw_people
        bsr     shadows
.shows: bsr     light
        bsr     sprites
        bsr     pockets
        bsr     sounds
        bsr     hum
        addq.w  #1,clock
        bra     loop

; The title: the torch over the drawing, till one clicks; then June's room, or where one was (the left half, when there is a
; saved evening)
on_title:
        bsr     aim
        bsr     shadows
        bsr     light
        lea     VID+VID_SPRITE+(SPR_HALO*VID_SPRITE_SIZE),a0
        bsr     halo
        bsr     pointer
        bsr     sounds
        bsr     hum
        addq.w  #1,clock
        cmp.w   #260,clock                      ; (what to do, for who has only looked)
        bne.s   .click
        lea     id_title,a1
        lea     key_say,a2
        tst.w   ended
        beq.s   .begins
        lea     key_end,a2
        bra.s   .tells
.begins: tst.w  saved
        beq.s   .tells
        lea     key_go_on,a2
.tells: moveq   #0,d0
        bsr     find_line
        move.l  a0,d0
        beq.s   .click
        bsr     label
.click: tst.w   left_new
        beq.s   .stays
        tst.w   fading
        bne.s   .stays
        move.w  #1,fading
        clr.w   goes_on
        tst.w   saved
        beq.s   .stays
        tst.w   ended
        bne.s   .stays
        cmp.w   #SW/2,ptr_x
        bge.s   .stays
        move.w  #1,goes_on
.stays: tst.w   fading
        ble     loop
        cmp.w   #16,fade
        bne     loop
        clr.w   title
        clr.w   ended
        lea     now_vars,a0                     ; the evening from its beginning
        move.w  #((story_end-now_vars)/2)-1,d0
.anew:  clr.w   (a0)+
        dbf     d0,.anew
        clr.w   start_wait
        tst.w   goes_on
        beq.s   .new
        lea     saved_story,a0                  ; … or as it was
        lea     story_vars,a1
        move.w  #((story_end-story_vars)/2)-1,d0
.again: move.w  (a0)+,(a1)+
        dbf     d0,.again
        bra.s   .in
.new:   move.w  #R_JUNE,room
        move.l  #326<<8,at_x
        move.l  #20<<8,at_y
        move.w  #6,at_way
        move.w  #110,start_wait
.in:    bsr     enter_room
        bra     loop

bye:    rom     ROM_MUSICSTOP
        lea     AUD+(SFX_VOICE*AUD_VOICE),a0
        moveq   #SFX_VOICES-1,d0
.quiet: move.l  #CMD_CUT,AUD_CMD(a0)
        lea     AUD_VOICE(a0),a0
        dbf     d0,.quiet
        move.l  #CMD_CUT,AUD+(HUM_VOICE*AUD_VOICE)+AUD_CMD
        lea     VID+VID_SPRITE,a0
        move.w  #SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        and.w   #$FFFF-INP_HIDEPOINTER,INP+INP_CTRL
        moveq   #0,d1
        rom     ROM_EXIT

; --- The mouse -------------------------------------------------------------------------------

; ptr_x, ptr_y; left_new, right_new: pressed just now
read_input:
        lea     INP,a0
        move.w  INP_MOUSE_X(a0),d0
        move.w  INP_MOUSE_Y(a0),d1
        cmp.w   mouse_x,d0                      ; (the one that moved last leads)
        bne.s   .mouse
        cmp.w   mouse_y,d1
        beq.s   .stick
.mouse: move.w  d0,mouse_x
        move.w  d1,mouse_y
        move.w  d0,ptr_x
        move.w  d1,ptr_y
.stick: move.w  INP_PAD+PAD_LX(a0),d0
        bsr     .pull
        add.w   d0,ptr_x
        move.w  INP_PAD+PAD_LY(a0),d0
        bsr     .pull
        add.w   d0,ptr_y
        move.w  ptr_x,d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   #SW-1,d0
        ble.s   .x1
        move.w  #SW-1,d0
.x1:    move.w  d0,ptr_x
        move.w  ptr_y,d0
        bpl.s   .y0
        moveq   #0,d0
.y0:    cmp.w   #SH-1,d0
        ble.s   .y1
        move.w  #SH-1,d0
.y1:    move.w  d0,ptr_y
        move.w  INP_MOUSE_BTN(a0),d0            ; the buttons: the mouse's, Space, the controller's A and B
        and.w   #3,d0
        lea     INP_KEYS(a0),a1
        btst    #($2C&7),$2C>>3(a1)
        beq.s   .nospc
        or.w    #1,d0
.nospc: move.w  INP_PAD+PAD_BUTTONS(a0),d1
        and.w   #PAD_A|PAD_B,d1
        or.w    d1,d0
        move.w  buttons,d1
        move.w  d0,buttons
        not.w   d1
        and.w   d0,d1
        move.w  d1,d0
        and.w   #1,d0
        move.w  d0,left_new
        lsr.w   #1,d1
        move.w  d1,right_new
        btst    #($29&7),$29>>3(a1)
        beq.s   .stays
        move.w  #1,quit
.stays: rts
.pull:  ext.l   d0                              ; a stick, -32768 – 32767, to pixels a frame: slow near its middle
        move.l  d0,d2
        bpl.s   .pos
        neg.l   d2
.pos:   cmp.l   #5000,d2
        bge.s   .far
        moveq   #0,d0
        rts
.far:   lsr.l   #8,d2
        muls.w  d2,d0
        moveq   #19,d2
        asr.l   d2,d0
        rts

; Which thing is pointed at; its name below
point:  moveq   #0,d1
        tst.w   showing
        bne     .is
        move.w  ptr_y,d0                        ; in the pocket?
        cmp.w   #ITEM_Y,d0
        blt.s   .room
        move.w  ptr_x,d2
        lea     pocket,a0
        moveq   #0,d3
        moveq   #ITEM_X,d4
.slot:  cmp.w   d4,d2
        blt.s   .room
        add.w   #ITEM_WIDE,d4
        cmp.w   d4,d2
        bge.s   .nslot
        move.w  (a0,d3.w*2),d1
        beq.s   .room
        cmp.w   held,d1
        beq     .is
        bra     .is
.nslot: addq.w  #1,d3
        cmp.w   #POCKET_N,d3
        bne.s   .slot
.room:  bsr     on_mara
        tst.w   d1
        bne     .is
        move.w  ptr_y,d0
        lsr.w   #2,d0
        mulu.w  #SW/4,d0
        move.w  ptr_x,d1
        lsr.w   #2,d1
        add.w   d1,d0
        lea     room_things,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
.is:    move.w  d1,pointed
        cmp.w   labelled,d1
        beq.s   .same
        move.w  d1,labelled
        bsr     show_label
.same:  rts

; Is the pointer on Mara? → D1 = MARA, or 0
on_mara:
        moveq   #0,d1
        tst.w   other+(p_here-who)
        beq.s   .no
        move.l  other+(p_piece-who),d0
        beq.s   .no
        move.l  d0,a0
        movem.w other+(p_rect-who),d2-d5
        move.w  ptr_x,d0
        cmp.w   d2,d0
        blt.s   .no
        cmp.w   d4,d0
        bge.s   .no
        sub.w   d2,d0
        move.w  ptr_y,d6
        cmp.w   d3,d6
        blt.s   .no
        cmp.w   d5,d6
        bge.s   .no
        sub.w   d3,d6
        ext.l   d0
        mulu.l  other+(unsize-who),d0           ; which pixel of her picture that is
        swap    d0
        ext.l   d6
        mulu.l  other+(unsize-who),d6
        swap    d6
        mulu.w  PI_WIDE(a0),d6
        ext.l   d0
        add.l   d6,d0
        move.l  PI_WAYS(a0),a1
        add.l   other+(p_file-who),a1
        cmp.b   #255,(a1,d0.l)
        beq.s   .no
        moveq   #SOMEBODY,d1
.no:    rts

; --- What a click does ---------------------------------------------------------------------------

act:    tst.w   start_wait                      ; the first words, by themselves
        beq.s   .started
        subq.w  #1,start_wait
        bne.s   .started
        lea     id_start,a1
        lea     key_say,a2
        moveq   #0,d0
        bsr     say_line
.started:
        bsr     knocks                          ; (the pipe has its own time)
        tst.w   knock_time
        bne     .done
        move.w  left_new,d0
        or.w    right_new,d0
        beq     .done
        clr.w   idle
        tst.w   speech_time                     ; a click while somebody speaks: enough of that
        beq.s   .listens
        cmp.w   #8,speech_age
        blo     .done
        bsr     hush
        bra     .done
.listens: tst.l seq                             ; (a scene goes on by itself)
        bne     .done
        tst.l   leaving
        bne     .done
        move.w  pointed,d7
        tst.w   right_new
        beq.s   .goes
        tst.w   held                            ; what is in her hand back into the pocket; or look, from where she is
        bne.s   .back
        tst.w   d7
        beq     .done
        clr.w   walking
        clr.w   to_do
        cmp.w   #ITEMS,d7
        bhs.s   .hers
        bsr     face_pointer
.hers:  cmp.w   #STRIPE,d7                      ; (what she has seen she can think of)
        bne.s   .seen
        cmp.w   #R_CORRIDOR,room
        bne.s   .seen
        move.w  #1,stripe_seen
.seen:  bsr     look_key
        moveq   #0,d6
        bra     say_thing
.goes:  tst.w   d7
        beq.s   .floor
        cmp.w   #ITEMS,d7                       ; out of the pocket, or back
        blo.s   .thing
        cmp.w   held,d7
        beq.s   .back
        move.w  d7,held
        bra.s   .click
.back:  clr.w   held
.click: move.w  #-1,labelled
        moveq   #SFX_PAPER,d0
        bra     sfx
.thing: move.w  held,with                       ; try it, or what is in her hand with it: there, and then
        clr.w   held
        move.w  #-1,labelled
        move.w  d7,to_do
        bsr     thing_at
        move.w  TH_X(a1),d0
        move.w  TH_Y(a1),d1
        bra     go_to
.floor: clr.w   to_do                           ; go there: the floor under the pointer, or the nearest to it
        bsr     pointer_place
        fmove.s place,fp0
        fmove.w fp0,d0
        fmove.s place+4,fp0
        fmove.w fp0,d1
        bra     go_to
.done:  rts

; → A2 = which kind of line there is when thing D7 is looked at: another, for some, when something has happened to them
look_key:
        lea     key_then,a2
        lea     changes,a0
.each:  move.w  (a0)+,d0
        bmi.s   .as_ever
        move.w  (a0)+,d1
        move.l  (a0)+,a1
        cmp.w   room,d0
        bne.s   .each
        cmp.w   d1,d7
        bne.s   .each
        tst.w   (a1)
        bne.s   .is
.as_ever: lea   key_look,a2
.is:    rts

; → A1 = thing D7: one of the room's, somebody, or what is in the pocket
thing_at:
        cmp.w   #ITEMS,d7
        bhs.s   .item
        cmp.w   #SOMEBODY,d7
        beq.s   .mara
        move.w  d7,d0
        subq.w  #1,d0
        mulu.w  #TH_SIZE,d0
        move.l  room_stands,a1
        add.l   d0,a1
        rts
.item:  move.w  d7,d0
        sub.w   #ITEMS,d0
        mulu.w  #TH_SIZE,d0
        lea     items,a1
        add.l   d0,a1
        rts
.mara:  lea     mara_stand,a1
        cmp.w   #R_GATE,room                    ; (Sixten sits)
        bne.s   .hers
        move.w  #226,TH_X(a1)
        move.w  #92,TH_Y(a1)
        clr.w   TH_WAY(a1)
        rts
.hers:  ; a step from her, on the side where there is room
        movem.l d1-d3,-(sp)
        move.w  other+(june_x+1-who),d2
        move.w  other+(june_y+1-who),d3
        moveq   #-42,d0
        cmp.w   #400,d2
        bge.s   .side
        moveq   #42,d0
.side:  add.w   d2,d0
        move.w  d0,TH_X(a1)
        moveq   #-32,d1
        add.w   d3,d1
        move.w  d1,TH_Y(a1)
        sub.w   d0,d2
        sub.w   d1,d3
        move.w  d2,d0
        move.w  d3,d1
        bsr     eighth
        move.w  d0,TH_WAY(a1)
        movem.l (sp)+,d1-d3
        rts

; She has come to thing `to_do`
arrived:
        move.w  to_do,d7
        beq.s   .none
        clr.w   to_do
        bsr     thing_at
        move.w  TH_WAY(a1),facing
        move.w  #30,facing_held
        moveq   #1,d0                           ; (is it Mara, or something else?)
        cmp.w   #SOMEBODY,d7
        bne.s   .else
        moveq   #0,d0
.else:  move.w  d0,not_her
        move.w  with,d0
        bne     use_with
        move.w  room,d0                         ; by the room, and then by the thing
        lea     uses,a0
        move.l  (a0,d0.w*4),a0
        move.l  (a0,d7.w*4),a0
        jmp     (a0)
.none:  rts

; Just what she says of it
use_says:
        lea     key_use,a2
        moveq   #1,d6
        bra     say_thing

; Through a door (doors)
use_way:
        tst.w   end_is                          ; (somebody is at the big door)
        bne     waits_there
        lea     doors,a0
.look:  move.w  (a0),d0
        bmi     use_says
        cmp.w   room,d0
        bne.s   .not
        cmp.w   2(a0),d7
        beq.s   go_through
.not:   lea     WY_SIZE(a0),a0
        bra.s   .look
; (A0: which)
go_through:
        move.l  a0,leaving
        move.w  #1,fading
        clr.w   coloured
        clr.w   held
        moveq   #SFX_OPEN,d0
        bra     sfx

; On the other side of it
go_in:  move.l  leaving,a0
        clr.l   leaving
        move.w  WY_TO(a0),room
        move.w  WY_X(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,at_x
        move.w  WY_Y(a0),d0
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,at_y
        move.w  WY_WAY(a0),at_way
        bsr     hush
        bsr     enter_room
        bra     save

; --- What is kept -----------------------------------------------------------------------------------

; The evening as it is, in a file: when she comes into a room, and after a scene. Its first long says for which version of
; the game it is: SAVE_IS, and how large it is
SAVE_IS         equ     $47480000               ; "GH"
save:   tst.w   room
        beq.s   .no
        tst.w   ended
        bne.s   .no
        move.l  #SAVE_IS+(story_end-story_vars),save_mark
        move.l  june_x,at_x
        move.l  june_y,at_y
        move.w  facing,at_way
        lea     save_name,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .kept
        move.l  d0,-(sp)
        move.l  d0,d1
        lea     story_vars,a0
        move.l  #(story_end-story_vars),d2
        rom     ROM_WRITE
        move.l  (sp)+,d1
        rom     ROM_CLOSE
.kept:
        lea     story_vars,a0                   ; (and for the title, if one comes back there)
        lea     saved_story,a1
        move.w  #((story_end-story_vars)/2)-1,d0
.keep:  move.w  (a0)+,(a1)+
        dbf     d0,.keep
        move.w  #1,saved
.no:    rts
look_for_save:
        clr.w   saved
        lea     save_name,a0
        lea     saved_story,a1
        move.l  #(story_end-story_vars),d1
        rom     ROM_LOAD
        lea     saved_story,a1
        cmp.l   #(story_end-story_vars),d0
        bne.s   .older
        cmp.l   #SAVE_IS+(story_end-story_vars),(a1)
        bne.s   .none
.is:    move.w  #1,saved
        cmp.w   #2,end_is-story_vars(a1)        ; (it had come to its end: the title is as it was then)
        bne.s   .none
        clr.w   saved
        move.w  #1,ended
.none:  rts
; (one from when there was only the first chapter: four pockets, and less had been said. The rest is as when nothing has
; happened)
FIRST_SIZE      equ     448
FIRST_POCKETS   equ     4
FIRST_SAID      equ     (128*3)
.older: cmp.l   #FIRST_SIZE,d0
        bne.s   .none
        cmp.l   #SAVE_IS+FIRST_SIZE,(a1)
        bne.s   .none
        lea     FIRST_SIZE(a1),a0
        lea     said-story_vars+FIRST_SAID(a1),a2
        move.w  #(FIRST_SAID/2)-1,d0
.said:  move.w  -(a0),-(a2)
        dbf     d0,.said
        lea     pocket-story_vars+(FIRST_POCKETS*2)(a1),a0
        moveq   #POCKET_N-FIRST_POCKETS-1,d0
.empty: clr.w   (a0)+
        dbf     d0,.empty
        lea     said-story_vars+FIRST_SAID(a1),a0
        move.w  #((story_end-said-FIRST_SAID)/2)-1,d0
.rest:  clr.w   (a0)+
        dbf     d0,.rest
        bra.s   .is

; --- June's room ---

use_lamp:
        cmp.w   #2,mara_is                      ; (she needs it to see by)
        beq.s   .not
        moveq   #SFX_CLICK,d0
        bsr     sfx
        eor.w   #1,lamp_on
        bsr     room_light
        clr.w   lamp_since
        lea     key_on,a2
        tst.w   lamp_on
        bne.s   .says
        lea     sq_night,a0                     ; out: then Mara goes to her own
        cmp.w   #1,mara_is
        beq     play
        lea     key_off,a2
.says:  moveq   #2,d6
        bra     say_thing
.not:   lea     key_not,a2
        bra.s   .says

use_door:
        lea     sq_out,a0
        cmp.w   #3,mara_is
        bne.s   .in
        lea     way_out,a0                      ; (she has been out: it is open)
        cmp.w   #1,door_is
        beq     go_through
        lea     sq_out,a0
        bra     play
.in:
        lea     sq_where,a0
        cmp.w   #1,mara_is
        beq     play
        lea     key_sneak,a2
        moveq   #2,d6
        cmp.w   #2,mara_is
        beq     say_thing
        moveq   #SFX_DOOR,d0
        bsr     sfx
        lea     key_use,a2
        moveq   #1,d6
        bra     say_thing

use_mole:
        lea     key_use,a2
        moveq   #1,d6
        cmp.w   #3,mara_is
        bne     say_thing
        lea     key_leave,a2
        moveq   #2,d6
        bra     say_thing

use_pipe:
        lea     sq_hush,a0
        cmp.w   #2,mara_is
        beq     play
        lea     key_quiet,a2
        moveq   #1,d6
        cmp.w   #1,mara_is
        beq     say_thing
        move.w  #1,knock_time
        rts

; The uppermost block: the A
use_blocks:
        moveq   #SFX_WOOD,d0
        bsr     sfx
        lea     key_use,a2
        moveq   #1,d6
        tst.w   block_is
        bne     say_thing
        move.w  #1,block_is
        moveq   #PL_PILE,d0
        moveq   #1,d1
        bsr     look_so
        moveq   #IT_BLOCK,d0
        bsr     give
        lea     key_take,a2
        moveq   #2,d6
        bra     say_thing

; She draws, when there is somebody to draw and light to do it by
use_crayons:
        moveq   #2,d6
        tst.w   hill_is                         ; the hill, if it is wanted
        beq.s   .knocks
        cmp.w   #1,hill_is
        bne.s   .done
        lea     key_dark,a2
        tst.w   lamp_on
        beq     say_thing
        lea     key_no_green,a2                 ; … and if she has seen how to do without the green one
        tst.w   stripe_seen
        beq     say_thing
        lea     sq_draws_hill,a0
        bra     play
.done:  lea     key_enough,a2
        bra     say_thing
.knocks: tst.w  answers                         ; the one who knocks, if somebody has
        beq     use_says
        lea     key_again,a2
        tst.w   drawn
        bne     say_thing
        lea     key_dark,a2
        tst.w   lamp_on
        beq     say_thing
        lea     sq_draws,a0
        bra     play

; Mara: another thing to talk about each time
use_mara:
        lea     sq_hush,a0
        cmp.w   #2,mara_is
        beq     play
        move.w  mara_talks,d0
        cmp.w   #3,d0
        bhs.s   .last
        addq.w  #1,mara_talks
        lea     talks,a0
        move.l  (a0,d0.w*4),a0
        bra     play
.last:  lea     sq_pipes,a0                     ; (about the pipe, if there is something about it; and then no more)
        tst.w   answers
        beq.s   .bed
        cmp.w   #3,d0
        bne.s   .bed
        addq.w  #1,mara_talks
        bra     play
.bed:   lea     sq_bed,a0
        bra     play

; --- The corridor ---

; The workshop: when the five lamps have been played as his song goes
use_shop:
        tst.w   shop_open
        bne     use_way
        bra     use_says

; One of the five
use_key:
        subq.w  #KEYS,d7
        move.w  d7,flash_key
        move.w  #28,flash
        lea     key_notes,a0
        moveq   #0,d0
        move.w  (a0,d7.w*2),d0
        bsr     note
        tst.w   shop_open
        bne.s   .done
        lea     key_order,a0
        move.w  lock_at,d1
        cmp.w   (a0,d1.w*2),d7
        bne.s   .wrong
        addq.w  #1,lock_at
        cmp.w   #5,lock_at
        bne.s   .done
        move.w  #1,shop_open
        lea     sq_unlock,a0
        bra     play
.wrong: clr.w   lock_at                         ; (it can be the first again)
        cmp.w   (a0),d7
        bne.s   .tries
        move.w  #1,lock_at
.tries: addq.w  #1,tries
        cmp.w   #9,tries                        ; (a hint now and then)
        bne.s   .done
        clr.w   tries
        lea     id_lock,a1
        lea     key_say,a2
        moveq   #0,d0
        bra     say_line
.done:  rts

; --- The canteen ---

use_cup:
        tst.w   cup_is
        bne     use_says
        move.w  #1,cup_is
        moveq   #PL_ONLY,d0
        moveq   #1,d1
        bsr     look_so
        moveq   #SFX_WOOD,d0
        bsr     sfx
        moveq   #IT_CUP,d0
        bsr     give
        lea     key_take,a2
        moveq   #2,d6
        bra     say_thing

; The tin with the tea, one block too high up
with_tin:
        lea     key_no_cup,a2
        move.w  cup_is,d0
        beq.s   .says
        lea     key_enough,a2
        cmp.w   #1,d0
        bne.s   .says
        lea     sq_tin,a0
        bra     play
.says:  moveq   #2,d6
        bra     say_thing
with_stove:
        move.w  #3,cup_is
        moveq   #IT_LEAVES,d0
        bsr     take
        moveq   #IT_TEA,d0
        bsr     give
        moveq   #SFX_STEAM,d0
        bsr     sfx
        lea     key_tea,a2
        moveq   #2,d6
        bra     say_thing

; --- The workshop ---

use_aid:
        tst.w   aid_is
        bne     use_says
        move.w  #1,aid_is
        moveq   #PL_ONLY,d0
        moveq   #1,d1
        bsr     look_so
        moveq   #SFX_CLICK,d0
        bsr     sfx
        moveq   #IT_AID,d0
        bsr     give
        lea     key_take,a2
        moveq   #2,d6
        bra     say_thing

; His voice on the tape: a piece each time
use_recorder:
        move.w  tapes,d0
        lea     tape_scenes,a0
        move.l  (a0,d0.w*4),a0
        addq.w  #1,tapes
        cmp.w   #3,tapes
        blo     play
        move.w  #2,tapes
        bra     play

; --- By the stairs ---

; Sixten: he hears nothing, then he is cold, then there is something that he cannot remember
use_sixten:
        lea     sq_sleeps,a0
        tst.w   gate_open
        bne     play
        tst.w   aid_given
        bne.s   .hears
        move.w  deaf,d0
        addq.w  #1,deaf
        cmp.w   #3,deaf
        blo.s   .deaf
        clr.w   deaf
.deaf:  lea     deaf_scenes,a0
        move.l  (a0,d0.w*4),a0
        bra     play
.hears: cmp.w   #4,cup_is
        beq.s   .warm
        lea     sq_cold,a0
        tst.w   told_cold
        beq     play
        lea     sq_cold_again,a0
        bra     play
.warm:  lea     sq_hill,a0
        tst.w   hill_is
        beq     play
        lea     sq_hill_again,a0
        bra     play
with_aid:
        lea     sq_aid,a0
        bra     play
with_tea:
        lea     sq_tea,a0
        tst.w   aid_given
        bne     play
        lea     sq_tea_deaf,a0
        bra     play
with_hill:
        lea     sq_sees,a0
        bra     play
use_bars:
        lea     sq_down,a0
        tst.w   gate_open
        beq.s   .shut
        tst.w   hall_seen                       ; (the first time)
        beq     play
        lea     way_down,a0
        bra     go_through
.shut:
        lea     sq_bars,a0
        tst.w   aid_given
        bne     play
        lea     sq_bars_deaf,a0
        bra     play

; --- Level two ----------------------------------------------------------------------------------------

; A talk and nothing more: the words under [A1]
talk_of:
        lea     just_talk,a0
        move.l  a1,2(a0)
        bra     play
; … the next of some, that are gone through once and then from a certain one again: A0 = W how many, W from which, L each;
; A2 = where it is kept how far one has come
next_talk:
        move.w  (a2),d0
        move.w  d0,d1
        addq.w  #1,d1
        cmp.w   (a0),d1
        blo.s   .more
        move.w  2(a0),d1
.more:  move.w  d1,(a2)
        move.l  4(a0,d0.w*4),a1
        bra.s   talk_of

; Into the pocket: item D0, and place D1 of the room without it
picks:  move.w  d1,-(sp)
        bsr     give
        move.w  (sp)+,d0
        moveq   #1,d1
        bsr     look_so
        moveq   #SFX_WOOD,d0
        bsr     sfx
        lea     key_take,a2
        moveq   #2,d6
        bra     say_thing
; … or a line of the kind A2 about thing D7
says_kind:
        moveq   #2,d6
        bra     say_thing

; --- The hall ---

use_up: lea     key_not_yet,a2
        tst.w   dark_is
        bne.s   says_kind
        bra     use_way
use_quiet:
        lea     key_shut,a2
        tst.w   dark_is
        bne.s   says_kind
        bra     use_way
use_glasses:
        tst.w   blue_is
        bne     use_says
        move.w  #1,blue_is
        moveq   #IT_BLUE,d0
        moveq   #PL_BLUE,d1
        bra.s   picks
; What hums: not till somebody has asked for it, and there is something in the gap of number four's door
use_fuse:
        lea     key_gone,a2
        tst.w   dark_is
        bne.s   says_kind
        tst.w   fuse_wanted
        beq     use_says
        lea     key_wait,a2
        cmp.w   #3,block_is
        bne.s   says_kind
        lea     sq_fuse,a0
        bra     play

; --- The cells ---

; Number four: a hatch, and somebody behind it; and then an open door
use_four:
        lea     sq_hatch,a0
        move.w  four_is,d0
        beq     play
        cmp.w   #2,d0
        beq.s   .open
        cmp.w   #2,jar_is
        bne.s   .lost
        lea     id_left,a1
        cmp.w   #2,radio_is
        bne     talk_of
        lea     id_needs_key,a1
        bra     talk_of
.lost:  lea     four_ids,a0
        lea     four_talks,a2
        bra     next_talk
.open:  lea     sq_torch,a0
        tst.w   dark_is
        bne     play
        lea     id_to_draw,a1
        tst.w   ours_is
        beq     talk_of
        lea     id_to_wedge,a1
        cmp.w   #3,block_is
        bne     talk_of
        lea     id_good,a1
        bra     talk_of
with_jar:
        lea     sq_hatch,a0
        tst.w   four_is
        beq     play
        lea     sq_grass,a0
        bra     play
with_crayons:
        cmp.w   #2,four_is
        bne     with_words
        tst.w   ours_is
        bne     with_words
        lea     sq_ours,a0
        bra     play
with_wedge:
        cmp.w   #2,four_is
        bne     with_words
        lea     sq_wedge,a0
        bra     play

use_tray:
        tst.w   spoon_is
        bne     use_says
        move.w  #1,spoon_is
        moveq   #IT_SPOON,d0
        moveq   #PL_TRAY,d1
        bra     picks
use_vent:
        tst.w   vent_is
        beq     use_says
        lea     key_dark,a2
        tst.w   dark_is
        bne     says_kind
        lea     way_vent,a0
        bra     go_through
with_spoon:
        lea     sq_vent,a0
        bra     play

; The radio: it says nothing without its valve, and only shhh till somebody knows where on it they are
use_wireless:
        move.w  radio_is,d0
        beq     use_says
        cmp.w   #2,d0
        beq.s   .calls
        lea     key_shhh,a2
        cmp.w   #2,jar_is
        bne     says_kind
        lea     sq_calls,a0
        bra     play
.calls: lea     call_ids,a0
        lea     calls,a2
        bra     next_talk
with_valve:
        lea     sq_valve,a0
        cmp.w   #2,jar_is
        bne     play
        lea     sq_valve_calls,a0
        bra     play

; Mara, when she has unlocked it
use_mara_here:
        lea     id_mara_draw,a1
        bra     talk_of

; --- The quiet room ---

use_tomas:
        move.w  mara_at,d0
        beq.s   .both
        lea     id_go_after,a1
        cmp.w   #1,d0
        beq     talk_of
        lea     sq_asks,a0
        tst.w   fuse_wanted
        beq     play
        lea     id_asks_door,a1
        cmp.w   #3,block_is
        bne     talk_of
        lea     id_asks_again,a1
        bra     talk_of
.both:  tst.w   loud_is
        bne.s   .quiet
        lea     tomas_ids,a0
        lea     tomas_talks,a2
        bra     next_talk
.quiet: lea     id_no_valve,a1                  ; what he hears now that it is quiet, and what he does not
        tst.w   radio_is
        beq     talk_of
        lea     id_no_wave,a1
        bra     talk_of
use_mara_there:
        lea     id_four_minutes,a1
        cmp.w   #2,mara_at
        beq     talk_of
        lea     quiet_ids,a0
        lea     quiet_talks,a2
        bra     next_talk
with_blue:
        lea     sq_green,a0
        bra     play

; --- Director Hale's ---

use_jar:
        tst.w   jar_is
        bne     use_says
        move.w  #1,jar_is
        moveq   #IT_JAR,d0
        moveq   #PL_JAR,d1
        bra     picks
use_dome:
        tst.w   valve_is
        bne     use_says
        move.w  #1,valve_is
        moveq   #IT_VALVE,d0
        moveq   #PL_VALVE,d1
        bra     picks

; --- The big door, at the end ---

use_big_door:
        cmp.w   #1,end_is
        bne     use_says
        lea     sq_end,a0
        bra     play
waits_there:
        lea     id_waits,a1
        lea     key_say,a2
        moveq   #0,d0
        bra     say_line

; What happens by itself outside June's room (D0: where), when nothing else does
BANGS           equ     640                     ; frames from one time somebody knocks on the big door to the next
story_below:
        tst.l   seq
        bne     .none
        move.w  speech_time,d1
        or.w    walking,d1
        or.w    to_do,d1
        or.w    fade,d1
        or.w    fading,d1
        bne     .none
        tst.l   leaving
        bne     .none
        cmp.w   #R_CORRIDOR,d0
        beq     .bangs
        cmp.w   #R_HALL,d0
        blo     .none
        move.w  d0,d1                           ; the first time she comes there
        sub.w   #R_HALL,d1
        lsl.w   #3,d1
        lea     first_times,a1
        move.l  (a1,d1.w),a2
        move.l  4(a1,d1.w),a0
        tst.w   (a2)
        bne.s   .been
        move.w  #1,(a2)
        bra     play
.been:  cmp.w   #R_CELLS,d0
        bne.s   .quiet
        cmp.w   #1,mara_at                      ; Mara is there, and has heard it
        bne.s   .none
        cmp.w   #2,four_is
        beq.s   .none
        lea     sq_unlocks,a0
        bra     play
.quiet: cmp.w   #R_QUIET,d0
        bne.s   .none
        lea     sq_asks,a0                      ; Tomas has one more thing to ask for
        cmp.w   #2,mara_at
        bne.s   .hears
        tst.w   fuse_wanted
        beq     play
        rts
.hears: tst.w   mara_at
        bne.s   .none
        tst.w   loud_is
        beq.s   .none
        lea     sq_hears,a0                     ; he hears them call, now that the lamp is quiet
        cmp.w   #2,radio_is
        beq     play
        tst.w   hears_not                       ; … or would, if the radio worked
        bne.s   .none
        move.w  #1,hears_not
        bra     use_tomas
.none:  rts
.bangs: cmp.w   #1,end_is
        bne.s   .none
        addq.w  #1,bang_time
        moveq   #SFX_BANG,d0
        cmp.w   #BANGS,bang_time
        beq     sfx
        cmp.w   #BANGS+30,bang_time
        beq     sfx
        cmp.w   #BANGS+60,bang_time
        bne.s   .none
        clr.w   bang_time
        bra     sfx

; A room as it has become (D2: which)
title_is:
        move.w  ended,d1                        ; (the last of them has eyes)
        moveq   #PL_ONLY,d0
; (place D0, if D1)
looks_gone:
        tst.w   d1
        beq.s   .no
        moveq   #1,d1
        bra     look_so
.no:    rts
below_is:
        cmp.w   #R_HALL,d2
        bne.s   .cells
        moveq   #PL_FUSE,d0
        move.w  dark_is,d1
        bsr.s   looks_gone
        moveq   #PL_BLUE,d0
        move.w  blue_is,d1
        bra.s   looks_gone
.cells: cmp.w   #R_CELLS,d2
        bne.s   .quiet
        moveq   #PL_TRAY,d0
        move.w  spoon_is,d1
        bsr.s   looks_gone
        moveq   #PL_VENT,d0
        move.w  vent_is,d1
        bsr.s   looks_gone
        moveq   #PL_SET,d0
        move.w  radio_is,d1
        bsr.s   looks_gone
        move.w  four_is,d1
        beq.s   .door
        cmp.w   #2,d1
        bne.s   .hatch
        cmp.w   #3,block_is
        bne.s   .hatch
        moveq   #3,d1
        tst.w   dark_is
        beq.s   .hatch
        moveq   #4,d1
.hatch: moveq   #PL_FOUR,d0
        bsr     look_so
.door:  cmp.w   #1,mara_at
        bne.s   .no
        move.w  #436,d0                         ; Mara: by the radio, or by the door
        moveq   #118,d1
        moveq   #2,d2
        cmp.w   #2,four_is
        bne.s   mara_stands
        move.w  #384,d0
        moveq   #100,d1
        moveq   #3,d2
        bra.s   mara_stands
.quiet: cmp.w   #R_QUIET,d2
        bne.s   .office
        moveq   #PL_ONLY,d0
        move.w  loud_is,d1
        bsr     looks_gone
        cmp.w   #1,mara_at
        beq.s   .no
        move.w  #206,d0
        moveq   #104,d1
        moveq   #0,d2
        bra.s   mara_stands
.office: moveq  #PL_JAR,d0
        move.w  jar_is,d1
        bsr     looks_gone
        moveq   #PL_VALVE,d0
        move.w  valve_is,d1
        bra     looks_gone
.no:    rts
; Mara stands at D0, D1, turned D2
mara_stands:
        move.w  #1,other+(p_here-who)
        ext.l   d0
        lsl.l   #8,d0
        move.l  d0,other+(june_x-who)
        ext.l   d1
        lsl.l   #8,d1
        move.l  d1,other+(june_y-who)
        move.w  d2,other+(facing-who)
        move.w  #90,other+(blink-who)
        move.w  #1,other+(p_moved-who)
        rts

; --- What is in her hand, D0, with thing D7 ---

use_with:
        clr.w   with
        lea     withs,a0                        ; something that happens
.look:  move.w  (a0),d1
        bmi.s   with_words
        cmp.w   d1,d0
        bne.s   .not
        move.w  room,d1
        cmp.w   2(a0),d1
        bne.s   .not
        cmp.w   4(a0),d7
        bne.s   .not
        move.l  6(a0),a0
        jmp     (a0)
.not:   lea     10(a0),a0
        bra.s   .look
with_words:
        move.w  d0,-(sp)                        ; or a line of its own for that thing, or for everything else
        bsr     thing_at
        lea     TH_NAME(a1),a2
        move.w  (sp)+,d7
        bsr     thing_at
        lea     TH_NAME(a1),a1
        moveq   #0,d0
        bsr     find_line
        move.l  a0,d0
        bne.s   .its
        lea     key_else,a2
        moveq   #0,d0
        bra     say_line
.its:   clr.w   speaker
        bra     say
with_mara:
        lea     sq_show,a0
        bra     play
with_door:
        lea     key_door,a2
        move.w  mara_is,d1
        beq.s   .says
        cmp.w   #3,d1
        beq.s   .says
        lea     key_watched,a2
        cmp.w   #1,d1
        beq.s   .says
        moveq   #SFX_WOOD,d0
        bsr     sfx
        move.w  #2,block_is
        moveq   #IT_BLOCK,d0
        bsr     take
        moveq   #PL_DOOR,d0
        moveq   #2,d1
        bsr     look_so
        lea     key_placed,a2
.says:  lea     id_block,a1
        moveq   #0,d0
        bra     say_line

; Item D0 into the pocket, or out of it
give:   lea     pocket,a0
        moveq   #POCKET_N-1,d1
.look:  tst.w   (a0)+
        beq.s   .here
        dbf     d1,.look
        rts
.here:  move.w  d0,-(a0)
        move.w  #40,pocket_new
        rts
take:   lea     pocket,a0
        moveq   #POCKET_N-1,d1
.look:  cmp.w   (a0)+,d0
        beq.s   .here
        dbf     d1,.look
        rts
.here:  tst.w   d1                              ; the others close up
        beq.s   .last
        subq.w  #1,d1
.close: move.w  (a0),-2(a0)
        addq.l  #2,a0
        dbf     d1,.close
.last:  clr.w   -2(a0)
        rts

; She knocks on the pipe, three times; and something does, far down
KNOCK_SAYS      equ     290
knocks: move.w  knock_time,d0
        beq.s   .done
        addq.w  #1,knock_time
        lea     knock_list,a0
.find:  move.w  (a0)+,d1
        bmi.s   .over
        move.w  (a0)+,d2
        cmp.w   d1,d0
        bne.s   .find
        cmp.w   #SFX_ANSWER4,d2                 ; (the fourth, but not the first time)
        bne.s   .each
        btst    #0,answers+1
        beq.s   .done
        moveq   #SFX_ANSWER,d2
.each:  move.w  d2,d0
        bra     sfx
.over:  cmp.w   #KNOCK_SAYS,d0
        blo.s   .done
        clr.w   knock_time
        clr.w   lamp_since
        moveq   #PIPE,d7
        lea     key_answer,a2
        moveq   #2,d6
        bsr     say_thing
        addq.w  #1,answers
.done:  rts

; --- The evening ------------------------------------------------------------------------------------

; What happens by itself, when nothing else does: Mara comes when there is light under the door; and with her ear to the pipe
; she stays till the block is in the gap
LIGHT_SEEN      equ     1100                    ; frames of light till she comes, …
SOONER          equ     200                     ; … when there is a drawing to show her
story:  move.w  room,d0
        cmp.w   #R_JUNE,d0
        bne     story_below
        tst.l   seq
        bne.s   .none
        move.w  speech_time,d0
        or.w    knock_time,d0
        or.w    walking,d0
        or.w    start_wait,d0
        bne.s   .none
        move.w  mara_is,d0
        beq.s   .alone
        cmp.w   #2,d0
        beq.s   .listens
.none:  rts
.alone: tst.w   lamp_on
        beq.s   .none
        addq.w  #1,lamp_since
        move.w  #LIGHT_SEEN,d0
        tst.w   drawn
        beq.s   .waits
        move.w  #SOONER,d0
.waits: cmp.w   lamp_since,d0
        bhi.s   .none
        lea     sq_comes,a0
        tst.w   visits
        beq.s   .first
        lea     sq_again,a0
.first: addq.w  #1,visits
        bra     play
.listens: addq.w #1,idle
        cmp.w   #2,block_is
        bne.s   .hints
        addq.w  #1,heard                        ; (not idle: a click does not make her stay)
        cmp.w   #100,heard
        blo.s   .none
        lea     sq_leaves,a0
        bra     play
.hints: cmp.w   #900,idle                       ; (a hint now and then, if she only stands there)
        blo.s   .none
        clr.w   idle
        lea     id_hint,a1
        lea     key_june,a2
        move.w  hints,d0
        addq.w  #1,hints
        bra     say_line

; A scene: words, each what is to happen and with what. It goes on till SQ_END; what takes time holds it up
SQ_END          equ     0
SQ_TALK         equ     1                       ; L  the words under that name in the script, one after the other
SQ_WAIT         equ     2                       ; W  frames
SQ_HERE         equ     3                       ; W  Mara: there or not, x, y, which way
SQ_WALK         equ     4                       ; W  x, y: she goes there
SQ_TURN         equ     5                       ; W  which way
SQ_POSE         equ     6                       ; W  0 as she stands, 1 her ear to the pipe, 2 reading
SQ_SFX          equ     7                       ; W
SQ_LOOK         equ     8                       ; W  a place of the room, and how it looks
SQ_SET          equ     9                       ; L  what, W to what
SQ_GIVE         equ     10                      ; W  item
SQ_TAKE         equ     11
SQ_JUNE         equ     12                      ; W  x, y: June goes there, and it goes on meanwhile
SQ_LEAD         equ     13                      ; W  x, y: … straight, and nothing else happens till she is there
SQ_DRAW         equ     14                      ; L  file, L the words under that name
SQ_LAMP         equ     15                      ; W  0 out
SQ_FADE         equ     16
SQ_TITLE        equ     17
SQ_GO           equ     18                      ; L  through that door (doors)
SQ_NOTE         equ     19                      ; W  one of the five lamps, and its note
SQ_MORE         equ     20                      ; as SQ_DRAW, but the drawing stays, for the next to go on with
SQ_LIFT         equ     21                      ; W  June so high over the floor
SQ_LIGHT        equ     22                      ; the room's light as it is now
SQ_ROOM         equ     23                      ; W  a room, x, y, which way: it goes on there, and it is dark at first

; Scene A0 begins
play:   move.l  a0,seq
        clr.w   seq_time
        clr.w   talk_line
        clr.w   held
        move.w  #-1,labelled
        rts

; Each frame: on with it
scene:  move.l  seq,d0
        beq.s   .none
        move.l  d0,a5
.next:  move.w  (a5)+,d0
        lea     .does,a0
        move.l  (a0,d0.w*4),a0
        jmp     (a0)
.none:  rts
.done:  move.l  a5,seq                          ; that is done: the next
        clr.w   seq_time
        clr.w   talk_line
        bra.s   .next
.waits: addq.w  #1,seq_time                     ; … not yet
        rts
.does:  dc.l    .end,.talk,.wait,.here,.walk,.turn,.pose,.sfx,.look,.set,.give,.take,.june,.lead,.draw,.lamp,.fade,.title,.go,.note,.more,.lift
        dc.l    .light,.room
.end:   clr.l   seq
        clr.w   idle
        clr.w   lamp_since
        bra     save
.go:    move.l  (a5)+,a0
        clr.l   seq
        bra     go_through
.note:  move.w  (a5)+,d0
        move.w  d0,flash_key
        move.w  #14,flash
        lea     key_notes,a0
        move.w  (a0,d0.w*2),d0
        ext.l   d0
        bsr     note
        bra     .done
.more:  move.w  #1,keeps
        bra     .draw
.light: bsr     room_light
        bra     .done
.room:  move.w  (a5)+,room
        moveq   #0,d0
        move.w  (a5)+,d0
        lsl.l   #8,d0
        move.l  d0,at_x
        moveq   #0,d0
        move.w  (a5)+,d0
        lsl.l   #8,d0
        move.l  d0,at_y
        move.w  (a5)+,at_way
        move.l  a5,-(sp)
        bsr     enter_room
        move.l  (sp)+,a5
        bra     .done
.lift:  move.w  (a5)+,d0
        fmove.w d0,fp0
        fmove.s fp0,june_fz
        move.w  #1,p_moved
        bra     .done
.talk:  move.l  (a5)+,a1
        tst.w   speech_time
        bne     .waits
        move.w  talk_line,d0
        addq.w  #1,talk_line
        bsr     talk
        tst.w   d0
        bne     .waits
        bra     .done
.wait:  move.w  (a5)+,d0
        cmp.w   seq_time,d0
        bhi     .waits
        bra     .done
.here:  move.w  (a5)+,d0
        move.w  d0,other+(p_here-who)
        moveq   #0,d1
        move.w  (a5)+,d1
        lsl.l   #8,d1
        move.l  d1,other+(june_x-who)
        moveq   #0,d1
        move.w  (a5)+,d1
        lsl.l   #8,d1
        move.l  d1,other+(june_y-who)
        move.w  (a5)+,other+(facing-who)
        clr.w   mara_walks
        clr.w   mara_pose
        move.w  #1,other+(p_moved-who)
        bra     .done
.walk:  tst.w   seq_time
        bne.s   .walks
        move.w  (a5),mara_to
        move.w  2(a5),mara_to+2
        move.w  #1,mara_walks
        clr.w   mara_steps
.walks: addq.l  #4,a5
        tst.w   mara_walks
        bne     .waits
        bra     .done
.turn:  move.w  (a5)+,other+(facing-who)
        move.w  #1,other+(p_moved-who)
        bra     .done
.pose:  move.w  (a5)+,mara_pose
        bra     .done
.sfx:   move.w  (a5)+,d0
        bsr     sfx
        bra     .done
.look:  move.w  (a5)+,d0
        move.w  (a5)+,d1
        bsr     look_so
        bra     .done
.set:   move.l  (a5)+,a0
        move.w  (a5)+,(a0)
        bra     .done
.give:  move.w  (a5)+,d0
        bsr     give
        bra     .done
.take:  move.w  (a5)+,d0
        bsr     take
        bra     .done
.june:  move.w  (a5)+,d0
        move.w  (a5)+,d1
        clr.w   to_do
        bsr     go_to
        bra     .done
.lead:  tst.w   seq_time
        bne.s   .leads
        move.w  (a5),led_to
        move.w  2(a5),led_to+2
        move.w  #1,led
        move.w  #1,walking
.leads: addq.l  #4,a5
        tst.w   led
        bne     .waits
        bra     .done
.draw:  move.l  (a5)+,a0
        move.l  (a5)+,a1
        bsr     draws                           ; → D0 = 0 when it is drawn, and looked at
        tst.w   d0
        bne     .waits
        bra     .done
.lamp:  move.w  (a5)+,d0
        cmp.w   lamp_on,d0
        beq     .done
        move.w  d0,lamp_on
        bsr     room_light
        moveq   #SFX_CLICK,d0
        bsr     sfx
        bra     .done
.fade:  tst.w   seq_time
        bne.s   .fades
        move.w  #1,fading
.fades: cmp.w   #16,fade
        bne     .waits
        bra     .done
.title: clr.l   seq                             ; the title again
        bsr     save
        move.w  #1,title
        move.w  #1,ended
        clr.w   clock
        bsr     hush
        clr.w   room
        bra     enter_room

; Line D0 of the words under [A1]: who says it is the word before the =, june or mara. → D0 = 0 when there are no more
talk:   movem.l d1-d7/a0-a4,-(sp)
        move.w  d0,d2
        bsr     find_section
        move.l  a0,d1
        beq.s   .no
        bra.s   .first
.found: bsr     to_end
.first: bsr     to_line
        move.b  (a0),d1
        beq.s   .no
        cmp.b   #'[',d1
        beq.s   .no
        dbf     d2,.found
        moveq   #0,d0
        cmp.b   #'j',d1
        beq.s   .junes
        lea     voices,a1                       ; (tomas, four, valley and hale are heard from somewhere: 2 …)
        moveq   #2,d0
.voice: cmp.b   (a1),d1
        beq.s   .junes
        addq.w  #1,d0
        tst.b   (a1)+
        bne.s   .voice
        moveq   #1,d0                           ; (mara, sixten)
.junes: move.w  d0,speaker
.equals: move.b (a0)+,d1                        ; past the =, and what is empty after it
        beq.s   .no
        cmp.b   #10,d1
        beq.s   .no
        cmp.b   #'=',d1
        bne.s   .equals
        bsr     say
        bsr     to_each_other
        moveq   #1,d0
        bra.s   .out
.no:    moveq   #0,d0
.out:   movem.l (sp)+,d1-d7/a0-a4
        rts
; (A0 to the next line with something on it; to the end of this one)
to_line: move.b (a0),d1
        cmp.b   #' ',d1
        beq.s   .empty
        cmp.b   #9,d1
        beq.s   .empty
        cmp.b   #10,d1
        beq.s   .empty
        cmp.b   #13,d1
        beq.s   .empty
        cmp.b   #'#',d1
        bne.s   .is
        bsr.s   to_end
        bra.s   to_line
.empty: addq.l  #1,a0
        bra.s   to_line
.is:    rts
to_end: move.b  (a0),d1
        beq.s   .is
        addq.l  #1,a0
        cmp.b   #10,d1
        bne.s   to_end
.is:    rts

; Where each [section] of the script is, once: SECTIONS longs, 0 after the last
SECTIONS        equ     320
list_sections:
        lea     script,a0
        lea     sections,a1
        move.w  #SECTIONS-2,d2
.next:  bsr     to_line
        move.b  (a0),d1
        beq.s   .all
        cmp.b   #'[',d1
        bne.s   .line
        move.l  a0,(a1)+
        subq.w  #1,d2
        bmi.s   .all
.line:  bsr     to_end
        bra.s   .next
.all:   clr.l   (a1)
        rts
; Section [A1] of the script → A0 = what is after its first line, or 0
find_section:
        movem.l d1/a2-a4,-(sp)
        lea     sections,a2
.next:  move.l  (a2)+,a0
        move.l  a0,d1
        beq.s   .none
        lea     1(a0),a3
        move.l  a1,a4
.name:  move.b  (a4)+,d1
        beq.s   .named
        cmp.b   (a3)+,d1
        beq.s   .name
        bra.s   .next
.named: cmp.b   #']',(a3)
        bne.s   .next
        bsr     to_end
.none:  movem.l (sp)+,d1/a2-a4
        rts

; They turn to each other
to_each_other:
        tst.w   other+(p_here-who)
        beq     .alone
        tst.w   showing
        bne     .alone
        cmp.w   #R_HALL,room                    ; (on level two there are others to talk to)
        blo.s   .hers2
        tst.w   not_her
        bne     .alone
.hers2: tst.w   walking
        bne.s   .hers
        move.w  other+(june_x+1-who),d0
        sub.w   june_x+1,d0
        move.w  other+(june_y+1-who),d1
        sub.w   june_y+1,d1
        bsr     eighth
        move.w  #80,facing_held
        cmp.w   facing,d0
        beq.s   .hers
        move.w  d0,facing
        move.w  #1,p_moved
.hers:  tst.w   mara_walks
        bne.s   .alone
        cmp.w   #R_GATE,room                    ; (Sixten sits)
        beq.s   .alone
        cmp.w   #1,mara_pose                    ; (not from the pipe)
        beq.s   .alone
        move.w  june_x+1,d0
        sub.w   other+(june_x+1-who),d0
        move.w  june_y+1,d1
        sub.w   other+(june_y+1-who),d1
        bsr     eighth
        cmp.w   other+(facing-who),d0
        beq.s   .alone
        move.w  d0,other+(facing-who)
        move.w  #1,other+(p_moved-who)
.alone: rts

; --- Mara ------------------------------------------------------------------------------------------

; Each frame: a step of hers, how she stands, her face
mara:   tst.w   other+(p_here-who)
        bne.s   .here
        rts
.here:  bsr     swap_who
        tst.w   mara_walks
        beq.s   .stands
        move.w  mara_to,d2
        move.w  mara_to+2,d1
        fmove.s #430.0,fp4                      ; (she does not make a sound)
        bsr     stride
        tst.w   d0
        beq.s   .goes
        clr.w   mara_walks
.goes:  addq.w  #1,mara_steps
        move.w  mara_steps,d1
        ext.l   d1
        divu.w  #36,d1
        swap    d1
        mulu.w  #8,d1
        divu.w  #36,d1
        addq.w  #POSE_WALK,d1
        bra.s   .posed
.stands: move.w mara_pose,d1
.posed: cmp.w   pose,d1
        beq.s   .asit
        move.w  d1,pose
        move.w  #1,p_moved
.asit:  fmove.l june_x,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fx
        fmove.l june_y,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fy
        moveq   #1,d1
        bsr     faces
        tst.w   mara_walks                      ; (her face is made for how she stands)
        bne.s   .still
        tst.w   mara_pose
        beq.s   .faced
.still: moveq   #0,d0
.faced: cmp.w   #R_GATE,room                    ; (Sixten rests his eyes)
        bne.s   .looks
        tst.w   gate_open
        beq.s   .looks
        moveq   #POSE_BLINK,d0
.looks: cmp.w   face,d0
        beq.s   .same
        move.w  d0,face
        move.w  #1,p_moved
.same:  bra     swap_who

; → D0 = the face of speaker D1 now: 0 as it is, POSE_BLINK, POSE_TALK
faces:  moveq   #0,d0
        tst.w   speech_time
        beq.s   .silent
        cmp.w   speaker,d1
        bne.s   .silent
        move.w  clock,d1
        lsr.w   #2,d1
        and.w   #15,d1
        lea     mouth,a0
        tst.b   (a0,d1.w)
        beq.s   .silent
        moveq   #POSE_TALK,d0
.silent: subq.w #1,blink
        bgt.s   .awake
        moveq   #POSE_BLINK,d0
        cmp.w   #-7,blink
        bgt.s   .awake
        bsr     random
        and.w   #255,d0
        add.w   #90,d0
        move.w  d0,blink
        moveq   #0,d0
.awake: rts

; Somebody a step straight to D2, D1 (units), FP4 long (24.8), turned that way → D0 = 1 they are there
stride: ext.l   d2
        lsl.l   #8,d2
        sub.l   june_x,d2
        ext.l   d1
        lsl.l   #8,d1
        sub.l   june_y,d1
        moveq   #0,d3
        fmove.l d2,fp0
        fmove.l d1,fp1
        fmove.x fp0,fp2
        fmul.x  fp0,fp2
        fmove.x fp1,fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fadd.s  #1.0,fp2
        fcmp.x  fp4,fp2
        fbgt    .far
        moveq   #1,d3
        add.l   d2,june_x
        add.l   d1,june_y
        bra.s   .there
.far:   fdiv.x  fp2,fp4
        fmul.x  fp4,fp0
        fmul.x  fp4,fp1
        fmove.l fp0,d2
        fmove.l fp1,d1
        add.l   d2,june_x
        add.l   d1,june_y
        move.w  d2,d0
        move.w  d3,-(sp)
        bsr     eighth
        move.w  (sp)+,d3
        move.w  d0,facing
.there: move.w  #1,p_moved
        move.w  d3,d0
        rts

; June's own things for Mara's, and back: what works on somebody works on her then
swap_who:
        movem.l d0/a0-a1,-(sp)
        lea     who,a0
        lea     other,a1
        moveq   #((who_end-who)/4)-1,d0
.each:  move.l  (a0),-(sp)
        move.l  (a1),(a0)+
        move.l  (sp)+,(a1)+
        dbf     d0,.each
        movem.l (sp)+,d0/a0-a1
        rts

; --- She draws ---------------------------------------------------------------------------------------

; The drawing in file A0 over the middle of the room, line by line, with the words under [A1] → D0 = 0 when it is over
PAPER_X         equ     192
PAPER_Y         equ     52
PAPER_W         equ     256
PAPER_H         equ     184
PAPER_LAST      equ     ((PAPER_W-1)*2)
HALF_ON         equ     ((SW-PAPER_W)/2)
PAPER_ON        equ     ((SW-PAPER_W)*2)
draws:  movem.l d1-d7/a0-a5,-(sp)
        tst.w   seq_time
        bne     .goes
        move.l  a1,-(sp)
        lea     drawing_file,a1
        move.l  #$00100000,d1
        rom     ROM_LOAD
        move.l  (sp)+,a1
        tst.l   d0
        ble     .over
        move.w  #1,showing
        move.w  #9,dim
        clr.w   drawn_to
        bsr     .paper
        lea     shade,a0                        ; it shines by itself, and the torch does nothing to it
        add.l   #(PAPER_Y*SW)+PAPER_X,a0
        move.w  #PAPER_H-1,d1
.srow:  moveq   #(PAPER_W/4)-1,d0
.shine: move.l  #(AS_IT_IS<<24)|(AS_IT_IS<<16)|(AS_IT_IS<<8)|AS_IT_IS,(a0)+
        dbf     d0,.shine
        lea     SW-PAPER_W(a0),a0
        dbf     d1,.srow
        lea     way,a0
        add.l   #(PAPER_Y/2*SW/2)+(PAPER_X/2),a0
        move.w  #(PAPER_H/2)-1,d1
.wrow:  moveq   #(PAPER_W/8)-1,d0
.dull:  move.l  #$1F1F1F1F,(a0)+
        dbf     d0,.dull
        lea     HALF_ON(a0),a0
        dbf     d1,.wrow
        bsr     new_tiles
        lea     pic,a0                          ; the paper
        add.l   #((PAPER_Y*SW)+PAPER_X)*2,a0
        move.w  #PAPER_H-1,d1
.empty: moveq   #(PAPER_W/2)-1,d0
.white: move.l  #$E719E719,(a0)+
        dbf     d0,.white
        lea     PAPER_ON(a0),a0
        dbf     d1,.empty
        moveq   #0,d4
        moveq   #0,d5
        bsr     .marks
        bra     .more
.goes:  tst.w   speech_time                     ; what she says meanwhile: the next when the last is said
        bne.s   .says
        move.w  talk_line,d0
        bsr     talk
        tst.w   d0
        beq.s   .says
        addq.w  #1,talk_line
.says:  move.w  drawn_to,d4
        cmp.w   #250,d4
        bhs.s   .ready
        moveq   #1,d5                           ; how much at a time: more when there is a click
        tst.w   buttons
        beq.s   .slow
        moveq   #7,d5
        bra.s   .now
.slow:  btst    #0,seq_time+1
        bne.s   .more
.now:   move.w  d4,d0
        add.w   d5,d0
        cmp.w   #250,d0
        bls.s   .most
        move.w  #250,d0
.most:  move.w  d0,drawn_to
        addq.w  #1,d4
        subq.w  #1,d5
        bsr     .marks
        move.w  seq_time,d0                     ; the crayon
        ext.l   d0
        divu.w  #11,d0
        swap    d0
        tst.w   d0
        bne.s   .more
        moveq   #SFX_CRAYON,d0
        bsr     sfx
.more:  moveq   #1,d0
        bra.s   .out
.ready: tst.w   speech_time                     ; looked at: till it is all said, and a while
        bne.s   .more
        tst.w   keeps
        bne.s   .over
        addq.w  #1,drawn_to
        cmp.w   #250+70,drawn_to
        blo.s   .more
.over:  moveq   #0,d0
        tst.w   keeps
        beq.s   .away
        clr.w   keeps
        bra.s   .out
.away:  clr.w   showing
        clr.w   dim
        bsr     .paper
        bsr     put_back
        bsr     new_tiles
        move.w  #1,p_moved
        move.w  #1,other+(p_moved-who)
        moveq   #0,d0
.out:   movem.l (sp)+,d1-d7/a0-a5
        rts
.paper: move.w  #PAPER_X,clip
        move.w  #PAPER_Y,clip+2
        move.w  #PAPER_X+PAPER_W,clip+4
        move.w  #PAPER_Y+PAPER_H,clip+6
        rts
; (what is drawn at D4 – D4 + D5)
.marks: lea     drawing_file+4,a1               ; its colours, and when each is drawn
        lea     drawing_file+4+(PAPER_W*PAPER_H*2),a0
        lea     pic,a2
        add.l   #((PAPER_Y*SW)+PAPER_X)*2,a2
        lea     PAPER_LAST(a1),a1               ; (each row's last)
        lea     PAPER_LAST(a2),a2
        move.w  #PAPER_H-1,d3
.row:   move.w  #PAPER_W-1,d1
.px:    move.b  (a0)+,d0
        sub.b   d4,d0
        cmp.b   d5,d0
        bls.s   .put
.on:    dbf     d1,.px
        lea     PAPER_W*2(a1),a1
        lea     SW*2(a2),a2
        dbf     d3,.row
        rts
.put:   move.w  d1,d2
        neg.w   d2
        move.w  (a1,d2.w*2),(a2,d2.w*2)
        bra.s   .on

; --- June -----------------------------------------------------------------------------------------

STEP            equ     460                     ; units a frame, 24.8
; She goes to D0, D1 (units), or as near as she can
go_to:  movem.l d0-d7/a0-a4,-(sp)
        bsr     square                          ; → D2 = its square, D0, D1 its column and row
        bsr     nearest
        tst.l   d2
        bmi     .no
        move.w  d2,goal
        ; how far each square is from the goal, wave after wave
        lea     far_off,a0
        move.w  #WALK_N-1,d3
.none:  move.w  #$7FFF,(a0)+
        dbf     d3,.none
        lea     far_off,a0
        lea     wave,a1
        move.l  a1,a2
        lea     room_walk,a3
        clr.w   (a0,d2.w*2)
        move.w  d2,(a2)+
.next:  cmp.l   a1,a2
        beq.s   .spread
        move.w  (a1)+,d2
        move.w  (a0,d2.w*2),d3
        addq.w  #1,d3
        lea     neighbours,a4
        moveq   #3,d4
.side:  move.w  (a4)+,d5
        add.w   d2,d5
        cmp.w   #WALK_N,d5
        bhs.s   .not
        tst.b   (a3,d5.w)
        beq.s   .not
        cmp.w   (a0,d5.w*2),d3
        bge.s   .not
        move.w  d3,(a0,d5.w*2)
        move.w  d5,(a2)+
.not:   dbf     d4,.side
        bra.s   .next
.spread: move.w #1,walking
        move.w  #-1,toward
.no:    movem.l (sp)+,d0-d7/a0-a4
        rts

; D0, D1 = a place (units) → D0, D1 = its column and row, kept on the floor; D2 = its square
square: ext.l   d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    divu.w  #10,d0
        cmp.w   #WALK_X-1,d0
        bls.s   .x1
        moveq   #WALK_X-1,d0
.x1:    sub.w   #FLOOR_Y,d1
        ext.l   d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    divu.w  #10,d1
        cmp.w   #WALK_Y-1,d1
        bls.s   .y1
        moveq   #WALK_Y-1,d1
.y1:    move.w  d1,d2
        mulu.w  #WALK_X,d2
        add.w   d0,d2
        and.l   #$FFFF,d2
        rts

; D0, D1 = a square → D2 = the one nearest to it that she can stand in, -1 none
nearest:
        lea     room_walk,a0
        moveq   #-1,d2
        move.l  #$7FFFFFFF,d3
        moveq   #0,d5
.row:   moveq   #0,d4
.col:   tst.b   (a0)+
        beq.s   .no
        move.w  d4,d6
        sub.w   d0,d6
        muls.w  d6,d6
        move.w  d5,d7
        sub.w   d1,d7
        muls.w  d7,d7
        add.l   d7,d6
        cmp.l   d3,d6
        bge.s   .no
        move.l  d6,d3
        move.l  a0,d2
        sub.l   #room_walk+1,d2
.no:    addq.w  #1,d4
        cmp.w   #WALK_X,d4
        bne.s   .col
        addq.w  #1,d5
        cmp.w   #WALK_Y,d5
        bne.s   .row
        rts

; Each frame: a step of her way, which way she looks, how she holds the torch
june:   tst.w   walking
        beq     .stands
        tst.w   led                             ; straight to where a scene wants her
        beq.s   .free
        move.w  led_to,d2
        move.w  led_to+2,d1
        fmove.s #460.0,fp4
        bsr     stride
        cmp.w   #R_GATE,room                    ; (13 down for each 22 in)
        bne.s   .level1
        fmove.l june_y,fp0
        fmul.s  #0.00390625,fp0
        fsub.s  #210.0,fp0
        ftst.x  fp0
        fble    .level1
        fmul.s  #-0.59,fp0
        fmove.s fp0,june_fz
.level1: addq.w #1,steps
        tst.w   d0
        beq     .poses
        clr.w   led
        clr.w   walking
        clr.w   steps
        bra     .poses
.free:  ; the farthest square on her way that she can go straight to
        move.w  june_x+1,d0
        move.w  june_y+1,d1
        bsr     square
        lea     far_off,a0
        move.w  (a0,d2.w*2),d3
        beq     .there
        cmp.w   #$7FFF,d3                       ; (she has cut a corner: on to where she was going, or, from the
        bne.s   .walks                          ;  start, to the nearest place that is free)
        move.w  toward,d2
        bpl     .straight
        move.w  june_x+1,d0
        move.w  june_y+1,d1
        bsr     square
        movem.l d3-d7,-(sp)
        bsr     nearest
        movem.l (sp)+,d3-d7
        bra     .straight
.walks:
        move.w  d2,d6                           ; down the slope, up to so many squares on, while the way is free
        move.w  d2,d7
        moveq   #19,d5
.along: bsr     .lower
        tst.w   d4
        bmi.s   .chosen
        move.w  d4,d6
        bsr     free_way                        ; from D2 to D6: Z set if it is
        bne.s   .chosen
        move.w  d6,d7
        dbf     d5,.along
.chosen: move.w d7,d2
        move.w  d2,toward
.straight: ext.l d2                             ; to the middle of square D2
        divu.w  #WALK_X,d2
        move.w  d2,d1
        swap    d2
        mulu.w  #10,d2
        addq.w  #5,d2
        mulu.w  #10,d1
        add.w   #FLOOR_Y+5,d1
        ext.l   d2
        lsl.l   #8,d2
        sub.l   june_x,d2
        ext.l   d1
        lsl.l   #8,d1
        sub.l   june_y,d1
        fmove.l d2,fp0                          ; one step long, a shorter one into the room
        fmove.l d1,fp1
        fmove.x fp0,fp2
        fmul.x  fp0,fp2
        fmove.x fp1,fp3
        fmul.x  fp1,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fcmp.s  #300.0,fp2
        fblt    .at_it
        fmove.s #460.0,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fmul.x  fp3,fp1
        fmul.s  #0.8,fp1
.at_it: fmove.l fp0,d2
        fmove.l fp1,d1
        add.l   d2,june_x
        add.l   d1,june_y
        move.w  #1,p_moved
        move.w  d2,d0                           ; which way she looks
        bsr     eighth
        move.w  d0,facing
        addq.w  #1,steps
        move.w  steps,d0
        ext.l   d0
        divu.w  #28,d0
        swap    d0
        tst.w   d0
        beq.s   .foot
        cmp.w   #14,d0
        bne.s   .quiet
.foot:  moveq   #SFX_STEP,d0
        bsr     sfx
.quiet: move.w  june_x+1,d0
        move.w  june_y+1,d1
        bsr     square
        cmp.w   goal,d2
        bne     .poses
.there: clr.w   walking
        clr.w   steps
        move.w  #1,p_moved
        bsr     arrived
        bra     .poses
; (→ D4 = the square next to D6 that is nearer the goal, or -1)
.lower: lea     far_off,a0
        lea     neighbours,a4
        move.w  (a0,d6.w*2),d3
        moveq   #-1,d4
        moveq   #3,d1                           ; (to its sides: those are free, whatever the corners are)
.look:  move.w  (a4)+,d0
        add.w   d6,d0
        cmp.w   #WALK_N,d0
        bhs.s   .higher
        cmp.w   (a0,d0.w*2),d3
        ble.s   .higher
        move.w  (a0,d0.w*2),d3
        move.w  d0,d4
.higher: dbf    d1,.look
        rts
        ; standing: she turns to what she shines at
.stands: clr.w  steps
        tst.w   facing_held
        beq.s   .looks
        subq.w  #1,facing_held
        bra     .poses
.looks: fmove.s target,fp0
        fsub.s  june_fx,fp0
        fmove.s target+4,fp1
        fsub.s  june_fy,fp1
        fmove.l fp0,d0
        fmove.l fp1,d1
        move.l  d0,d2                           ; (not when it is at her own feet)
        muls.w  d2,d2
        move.l  d1,d3
        muls.w  d3,d3
        add.l   d3,d2
        cmp.l   #30*30,d2
        blt.s   .poses
        bsr     eighth
        cmp.w   facing,d0
        beq.s   .same
        cmp.w   turn_to,d0                      ; (when it has been the same a little while)
        beq.s   .again
        move.w  d0,turn_to
        clr.w   turn_time
        bra.s   .poses
.again: addq.w  #1,turn_time
        cmp.w   #7,turn_time
        blo.s   .poses
        move.w  d0,facing
        move.w  #1,p_moved
.same:  clr.w   turn_time
.poses: ; her picture: how she holds the torch, or which step it is
        fmove.l june_x,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fx
        fmove.l june_y,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fy
        moveq   #1,d0
        tst.w   walking
        bne.s   .armed
        fmove.s target+8,fp0                    ; how high it is she shines, by how far
        fsub.s  #48.0,fp0
        fmove.s target_far,fp1
        fadd.s  #20.0,fp1
        fdiv.x  fp1,fp0
        move.w  arm,d0
        fcmp.s  #0.34,fp0                       ; (a little slack, so that it does not flutter)
        fbgt    .high
        fcmp.s  #-0.34,fp0
        fblt    .downs
        fcmp.s  #0.24,fp0
        fbgt    .ormore
        fcmp.s  #-0.24,fp0
        fblt    .orless
.level: moveq   #1,d0
        bra.s   .armed
.ormore: tst.w  d0
        beq.s   .level
        bra.s   .armed
.orless: cmp.w  #2,d0
        beq.s   .level
        bra.s   .armed
.high:  moveq   #2,d0
        bra.s   .armed
.downs: moveq   #0,d0
.armed: move.w  d0,arm
        move.w  d0,d1
        tst.w   walking
        beq.s   .posed
        move.w  steps,d1
        ext.l   d1
        divu.w  #28,d1
        swap    d1
        lsl.w   #1,d1
        ext.l   d1
        divu.w  #7,d1
        addq.w  #POSE_WALK,d1
.posed: cmp.w   pose,d1
        beq.s   .asit
        move.w  d1,pose
        move.w  #1,p_moved
.asit:  moveq   #0,d1                           ; she blinks, and her mouth goes while she speaks
        bsr     faces
        cmp.w   face,d0
        beq.s   .done
        move.w  d0,face
        move.w  #1,p_moved
.done:  rts

; Is the way from square D2 to D6 free? Z set if it is. Keeps D2 – D7
free_way:
        movem.l d2-d7/a0,-(sp)
        and.l   #$FFFF,d2
        divu.w  #WALK_X,d2
        move.w  d2,d1                           ; row, column
        swap    d2
        move.w  d2,d0
        and.l   #$FFFF,d6
        divu.w  #WALK_X,d6
        move.w  d6,d5
        swap    d6
        move.w  d6,d4
        sub.w   d0,d4
        sub.w   d1,d5
        move.w  d4,d2
        bpl.s   .ax
        neg.w   d2
.ax:    move.w  d5,d3
        bpl.s   .ay
        neg.w   d3
.ay:    cmp.w   d3,d2
        bge.s   .most
        move.w  d3,d2
.most:  tst.w   d2
        beq.s   .free
        lsl.w   #1,d2                           ; (two looks a square)
        ext.l   d4
        lsl.l   #8,d4
        divs.w  d2,d4
        ext.l   d5
        lsl.l   #8,d5
        divs.w  d2,d5
        lsl.w   #8,d0
        lsl.w   #8,d1
        add.w   #128,d0
        add.w   #128,d1
        lea     room_walk,a0
        subq.w  #1,d2
.step:  add.w   d4,d0
        add.w   d5,d1
        move.w  d1,d3
        lsr.w   #8,d3
        mulu.w  #WALK_X,d3
        move.w  d0,d6
        lsr.w   #8,d6
        add.w   d6,d3
        tst.b   (a0,d3.w)
        beq.s   .shut
        dbf     d2,.step
.free:  movem.l (sp)+,d2-d7/a0
        ori.b   #4,ccr
        rts
.shut:  movem.l (sp)+,d2-d7/a0
        andi.b  #$FB,ccr
        rts

; D0, D1 = a way along x and into the room → D0 = which eighth: 0 right, 2 away, 4 left, 6 to you. Changes D1 – D3
eighth: moveq   #0,d3
        tst.w   d1
        bpl.s   .up
        neg.w   d1
        moveq   #1,d3
.up:    move.w  d0,d2
        bpl.s   .right
        neg.w   d2
.right: ext.l   d1
        ext.l   d2
        move.l  d1,-(sp)
        lsl.l   #2,d1                           ; (tan 22.5: 0.414 = 53 / 128)
        add.l   (sp),d1
        lsr.l   #1,d1                           ; y x 2.5: less than x: along
        cmp.l   d2,d1
        blt.s   .side
        move.l  (sp),d1
        move.l  d2,-(sp)
        lsl.l   #2,d2
        add.l   (sp)+,d2
        lsr.l   #1,d2
        cmp.l   d1,d2
        blt.s   .ahead
        addq.l  #4,sp                           ; aslant
        moveq   #1,d1
        tst.w   d0
        bpl.s   .turned
        moveq   #3,d1
        bra.s   .turned
.side:  addq.l  #4,sp
        moveq   #0,d1
        tst.w   d0
        bpl.s   .turned
        moveq   #4,d1
        bra.s   .turned
.ahead: addq.l  #4,sp
        moveq   #2,d1
.turned: tst.w  d3
        beq.s   .away
        neg.w   d1
        and.w   #7,d1
.away:  move.w  d1,d0
        rts

; She turns to where the pointer is
face_pointer:
        bsr     pointer_place
        fmove.s place,fp0
        fsub.s  june_fx,fp0
        fmove.s place+4,fp1
        fsub.s  june_fy,fp1
        fmove.w fp0,d0
        fmove.w fp1,d1
        bsr     eighth
        move.w  d0,facing
        move.w  #1,p_moved
        rts

; --- Where things are -----------------------------------------------------------------------------------

; The camera: at 300, -760, 230, looking in and 0.1768 down; 912 pixels a unit at a distance of one
; place = where what is under the pointer is, units; place_far = how far from the camera
pointer_place:
        move.w  ptr_y,d1
        move.w  ptr_x,d0
        move.w  d1,d2
        mulu.w  #SW,d2
        ext.l   d0
        add.l   d0,d2
        lea     room_far,a0
        moveq   #0,d3
        move.b  (a0,d2.l),d3
        fmove.l d3,fp0                          ; how far: 640 + 1.4 of these
        fmul.s  #1.4,fp0
        fadd.s  #640.0,fp0
        fmove.s fp0,place_far
        fmove.x fp0,fp3
        fdiv.s  #912.0,fp3
        sub.w   #SW/2,d0
        neg.w   d1
        add.w   #SH/2,d1
        fmove.w d0,fp1
        fmul.x  fp3,fp1                         ; to its right
        fmove.w d1,fp2
        fmul.x  fp3,fp2                         ; above its middle
        fadd.s  #300.0,fp1
        fmove.s fp1,place
        fmove.x fp0,fp1
        fmul.s  #0.984411,fp1
        fmove.x fp2,fp3
        fmul.s  #0.175881,fp3
        fadd.x  fp3,fp1
        fsub.s  #760.0,fp1
        fmove.s fp1,place+4
        fmul.s  #0.984411,fp2
        fmul.s  #0.175881,fp0
        fsub.x  fp0,fp2
        fadd.s  #230.0,fp2
        fmove.s fp2,place+8
        rts

; Where the torch is and what it shines at, and how its beam lies there
aim:    bsr     pointer_place
        fmove.s place,fp0
        fmove.s fp0,target
        fmove.s place+4,fp0
        fmove.s fp0,target+4
        fmove.s place+8,fp0
        fmove.s fp0,target+8
        fmove.s #300.0,fp0
        fmove.s #-240.0,fp1
        fmove.s #90.0,fp2
        tst.w   title                           ; (nobody holds it there)
        bne.s   .held
        ; its glass: by which way she is turned and how she holds it
        move.w  facing,d0
        mulu.w  #3,d0
        add.w   arm,d0
        lsl.w   #3,d0
        lea     june_file+PF_LENSES,a0
        add.w   d0,a0
        fmove.w (a0)+,fp0
        fmul.s  #0.0625,fp0
        fadd.s  june_fx,fp0
        fmove.w (a0)+,fp1
        fmul.s  #0.0625,fp1
        fadd.s  june_fy,fp1
        fmove.w (a0)+,fp2
        fmul.s  #0.0625,fp2
        fadd.s  june_fz,fp2
.held:  fmove.s fp0,hand
        fmove.s fp1,hand+4
        fmove.s fp2,hand+8
        ; the way from it to the target, one long
        fmove.s target,fp3
        fsub.x  fp0,fp3
        fmove.s target+4,fp4
        fsub.x  fp1,fp4
        fmove.s target+8,fp5
        fsub.x  fp2,fp5
        fmove.x fp3,fp0
        fmul.x  fp3,fp0
        fmove.x fp4,fp1
        fmul.x  fp4,fp1
        fadd.x  fp1,fp0
        fmove.x fp5,fp1
        fmul.x  fp5,fp1
        fadd.x  fp1,fp0
        fadd.s  #1.0,fp0
        fsqrt.x fp0,fp0
        fmove.s fp0,target_far
        fmove.s #1.0,fp1
        fdiv.x  fp0,fp1
        fmul.x  fp1,fp3
        fmul.x  fp1,fp4
        fmul.x  fp1,fp5
        fmove.s fp3,beam_way
        fmove.s fp4,beam_way+4
        fmove.s fp5,beam_way+8
        ; which way what it shines at faces
        move.w  ptr_y,d0
        lsr.w   #1,d0
        mulu.w  #SW/2,d0
        move.w  ptr_x,d1
        lsr.w   #1,d1
        ext.l   d1
        add.l   d1,d0
        lea     way0,a0
        moveq   #0,d1
        move.b  (a0,d0.l),d1
        cmp.w   #NO_TORCH,d1
        bne.s   .faces
        moveq   #1,d1
.faces: lea     normals,a0
        lsl.w   #3,d1
        add.w   d1,a0
        fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        fmul.s  #0.00006103515625,fp0
        fmul.s  #0.00006103515625,fp1
        fmul.s  #0.00006103515625,fp2
        fmove.s surface,fp6                     ; (slowly from one to another)
        bsr     .ease
        fmove.x fp6,fp0
        fmove.s fp6,surface
        fmove.s surface+4,fp6
        fmove.x fp1,fp7
        bsr     .ease2
        fmove.x fp6,fp1
        fmove.s fp6,surface+4
        fmove.s surface+8,fp6
        fmove.x fp2,fp7
        bsr     .ease2
        fmove.x fp6,fp2
        fmove.s fp6,surface+8
        ; how straight it meets it
        fmove.x fp0,fp6
        fmul.x  fp3,fp6
        fmove.x fp1,fp7
        fmul.x  fp4,fp7
        fadd.x  fp7,fp6
        fmove.x fp2,fp7
        fmul.x  fp5,fp7
        fadd.x  fp7,fp6                         ; (less than 0: towards it)
        ; along the surface, away from her: the beam less what goes into it
        fmove.x fp0,fp7
        fmul.x  fp6,fp7
        fsub.x  fp7,fp3
        fmove.x fp1,fp7
        fmul.x  fp6,fp7
        fsub.x  fp7,fp4
        fmove.x fp2,fp7
        fmul.x  fp6,fp7
        fsub.x  fp7,fp5
        fmove.x fp3,fp7
        fmul.x  fp3,fp7
        fmove.s fp6,meets
        fmove.x fp4,fp6
        fmul.x  fp4,fp6
        fadd.x  fp6,fp7
        fmove.x fp5,fp6
        fmul.x  fp5,fp6
        fadd.x  fp6,fp7
        fcmp.s  #0.0009,fp7
        fbgt    .slants
        fmove.s #1.0,fp3                        ; straight on: any two ways will do
        fmove.s #0.0,fp4
        fmove.s #0.0,fp5
        fmove.s #1.0,fp7
.slants: fsqrt.x fp7,fp7
        fdiv.x  fp7,fp3
        fdiv.x  fp7,fp4
        fdiv.x  fp7,fp5
        fmove.s fp3,along
        fmove.s fp4,along+4
        fmove.s fp5,along+8
        ; and across it
        fmove.x fp1,fp6
        fmul.x  fp5,fp6
        fmove.x fp2,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6
        fmove.s fp6,across
        fmove.x fp2,fp6
        fmul.x  fp3,fp6
        fmove.x fp0,fp7
        fmul.x  fp5,fp7
        fsub.x  fp7,fp6
        fmove.s fp6,across+4
        fmove.x fp0,fp6
        fmul.x  fp4,fp6
        fmove.x fp1,fp7
        fmul.x  fp3,fp7
        fsub.x  fp7,fp6
        fmove.s fp6,across+8
        ; how wide: pixels; along the surface longer, the more it slants
        fmove.s target_far,fp0
        fmul.s  #0.12,fp0
        fadd.s  #28.0,fp0
        fcmp.s  #44.0,fp0
        fbgt    .wide
        fmove.s #44.0,fp0
.wide:  fcmp.s  #74.0,fp0
        fblt    .narrow
        fmove.s #68.0,fp0
.narrow: fmul.s #912.0,fp0
        fdiv.s  place_far,fp0
        fmove.s fp0,beam_size
        fmove.s meets,fp1
        fneg.x  fp1,fp1
        fcmp.s  #0.55,fp1
        fbgt    .steep
        fmove.s #0.55,fp1
.steep: fmove.x fp0,fp2
        fdiv.x  fp1,fp2
        lea     along,a0
        bsr     .to_screen
        fmove.x fp3,fp5                         ; along: FP5, FP6 on the screen
        fmove.x fp4,fp6
        fmove.x fp0,fp2
        lea     across,a0
        bsr     .to_screen                      ; across: FP3, FP4
        ; the ellipse these two make on the screen, and never thinner than so, for what stands round it is in the beam too:
        ; A = along^2 + across^2 + THIN^2, in both ways, and B how they go together
        fmove.x fp5,fp0
        fmul.x  fp5,fp0
        fmove.x fp3,fp1
        fmul.x  fp3,fp1
        fadd.x  fp1,fp0
        fadd.s  #1150.0,fp0                     ; FP0 = A across the screen
        fmul.x  fp6,fp5
        fmul.x  fp4,fp3
        fadd.x  fp3,fp5                         ; FP5 = B
        fmul.x  fp6,fp6
        fmul.x  fp4,fp4
        fadd.x  fp4,fp6
        fadd.s  #1150.0,fp6                     ; FP6 = A down it
        fsqrt.x fp0,fp1                         ; how far it reaches, for what has to be looked at
        fmove.x fp1,fp2
        fmul.s  #1.37,fp2
        fmove.l fp2,d0
        move.w  d0,reach_x
        fsqrt.x fp6,fp2
        fmul.s  #1.37,fp2
        fmove.l fp2,d0
        move.w  d0,reach_y
        ; and back: from pixels to where in the beam, 28 to its edge, 9.7 numbers: u = x / sqrt A, v = (y - x B / A) / the rest
        fmove.s #3584.0,fp2
        fdiv.x  fp1,fp2
        fmove.l fp2,d0
        move.w  d0,u_x
        clr.w   u_y
        fmove.x fp5,fp3
        fdiv.x  fp0,fp3                         ; B / A
        fmul.x  fp3,fp5
        fsub.x  fp5,fp6
        fsqrt.x fp6,fp6
        fmove.s #3584.0,fp2
        fdiv.x  fp6,fp2
        fmove.l fp2,d0
        move.w  d0,v_y
        fmul.x  fp2,fp3
        fneg.x  fp3,fp3
        fmove.l fp3,d0
        move.w  d0,v_x
        ; how strong it is on each way to face, by how it meets it: 24 levels x 32 ways, half in shadow and in the open
        fmove.s target_far,fp0
        fmul.s  #-0.0011,fp0
        fadd.s  #1.36,fp0
        fcmp.s  #0.72,fp0
        fbgt    .bright
        fmove.s #0.72,fp0
.bright: fmul.s #-0.015625,fp0                  ; (/ 16384, x 256)
        lea     normals,a0
        lea     facings,a1
        moveq   #31,d7
.way:   fmove.w (a0)+,fp1
        fmul.s  beam_way,fp1
        fmove.w (a0)+,fp2
        fmul.s  beam_way+4,fp2
        fadd.x  fp2,fp1
        fmove.w (a0)+,fp2
        fmul.s  beam_way+8,fp2
        fadd.x  fp2,fp1
        addq.l  #2,a0
        fmul.x  fp0,fp1                         ; (0 – 256 and more: straight on)
        moveq   #0,d0
        fcmp.s  #6.0,fp1
        fble    .away
        fmul.s  #0.62,fp1
        fadd.s  #112.0,fp1
        fmove.l fp1,d0
.away:  move.w  d0,(a1)+
        dbf     d7,.way
        lea     torch_on,a3                     ; (in shadow a third of it all the same: it is thrown back by the walls)
        lea     torch_on+(1024*2),a1
        lea     torch_on+(2048*2),a2
        lea     strengths,a4                    ; (level after level: so much more for each way)
        moveq   #31,d7
.zero:  clr.w   (a4)+
        dbf     d7,.zero
        lea     a_third,a5
        moveq   #LEVELS-1,d6
        moveq   #0,d0
.level: lea     facings,a0
        lea     strengths,a4
        moveq   #31,d7
.each:  move.w  (a4),d1
        move.w  d1,d2
        add.w   (a0)+,d1
        move.w  d1,(a4)+
        lsr.w   #8,d2
        cmp.w   #LEVELS-1,d2
        bls.s   .most
        moveq   #LEVELS-1,d2
.most:  move.w  (a5,d2.w*2),(a3)+               ; in shadow, half in it, in the open
        move.w  a_half-a_third(a5,d2.w*2),(a1)+
        move.w  a_whole-a_third(a5,d2.w*2),(a2)+
        dbf     d7,.each
        dbf     d6,.level
        ; where across the beam each column of 2 x 2 pixels is, as it is looked up: 0 – 127
        lea     columns,a0
        move.w  ptr_x,d1
        neg.w   d1
        muls.w  u_x,d1
        add.l   #(64<<7),d1
        move.w  u_x,d0
        ext.l   d0
        add.l   d0,d0
        move.w  #(SW/2)-1,d7
        move.w  #127,d3
.column: move.l d1,d2
        asr.l   #7,d2
        and.w   d3,d2
        move.w  d2,(a0)+
        add.l   d0,d1
        dbf     d7,.column
        rts
.ease:  fmove.x fp0,fp7
.ease2: fsub.x  fp6,fp7
        fmul.s  #0.22,fp7
        fadd.x  fp7,fp6
        rts
; (a way at A0, FP2 pixels long → FP3, FP4 = it on the screen)
.to_screen:
        fmove.s (a0),fp3
        fmul.x  fp2,fp3
        fmove.s 4(a0),fp4
        fmul.s  #-0.175881,fp4
        fmove.s 8(a0),fp7
        fmul.s  #-0.984411,fp7
        fadd.x  fp7,fp4
        fmul.x  fp2,fp4
        rts

; --- People drawn ----------------------------------------------------------------------------------------

; Whoever has moved: the room is put back where they were, and then they are drawn, the farther one first
draw_people:
        move.w  #6,often                        ; (frames)
        bsr     stirs
        bsr     place_who
        tst.w   other+(p_here-who)
        bne.s   .two
        tst.w   p_dirty
        beq.s   .none
        bsr     clear_who
        bra     draw_who
.none:  rts
.two:   move.w  #14,often
        cmp.w   #R_GATE,room                    ; (Sixten sits still, with his table before him: that is slow)
        bne.s   .stirs
        move.w  #36,often
.stirs:
        tst.w   p_dirty                         ; (seldom while June moves: that is enough to do)
        beq.s   .hers1
        move.w  #40,often
.hers1: bsr     swap_who
        bsr     stirs
        bsr     place_who
        bsr     swap_who
        move.w  p_dirty,d0
        or.w    other+(p_dirty-who),d0
        beq.s   .none
        movem.w p_clip,d0-d3                    ; if they touch, both
        movem.w other+(p_clip-who),d4-d7
        cmp.w   d6,d0
        bge.s   .apart
        cmp.w   d4,d2
        ble.s   .apart
        cmp.w   d7,d1
        bge.s   .apart
        cmp.w   d5,d3
        ble.s   .apart
        move.w  #1,p_dirty
        move.w  #1,other+(p_dirty-who)
.apart: tst.w   p_dirty
        beq.s   .hers
        bsr     clear_who
.hers:  tst.w   other+(p_dirty-who)
        beq.s   .cleared
        bsr     swap_who
        bsr     clear_who
        bsr     swap_who
.cleared: move.w depth,d0
        cmp.w   other+(depth-who),d0
        blt.s   .mara
        bsr.s   .june
        bra.s   .maras
.mara:  bsr.s   .maras
.june:  tst.w   p_dirty
        beq     .none
        bra     draw_who
.maras: tst.w   other+(p_dirty-who)
        beq     .none
        bsr     swap_who
        bsr     draw_who
        bra     swap_who

; What she shines at throws light back on her: when that is another place now, she is to be drawn anew (not every frame)
stirs:  move.w  clock,d0
        sub.w   p_lit_at,d0
        cmp.w   often,d0
        blo.s   .same
        lea     target,a0
        lea     p_lit_by,a1
        fmove.s #0.0,fp0
        moveq   #2,d0
.axis:  fmove.s (a0)+,fp1
        fsub.s  (a1)+,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        dbf     d0,.axis
        fcmp.s  #150.0,fp0
        fblt    .same
        move.w  #1,p_moved
.same:  rts

; Where somebody is on the screen, which picture it is and how large; p_clip = what has to be drawn anew
place_who:
        tst.w   p_moved
        bne.s   .moved
        clr.w   p_dirty
        movem.w p_was,d0-d3
        movem.w d0-d3,p_clip
        rts
.moved: clr.w   p_moved
        move.w  #1,p_dirty
        fmove.s june_fy,fp0
        fadd.s  #760.0,fp0
        fmove.x fp0,fp1
        fmul.s  #0.984411,fp1
        fadd.s  #40.4526,fp1                    ; (230 x sin)
        fmove.s fp1,june_far
        fmul.s  #0.175881,fp0
        fsub.s  #226.4145,fp0                   ; (230 x cos)
        fmove.s june_fz,fp2
        fmul.s  #0.984411,fp2
        fadd.x  fp2,fp0
        fmove.s #912.0,fp2
        fdiv.x  fp1,fp2                         ; pixels a unit there
        fmul.x  fp2,fp0
        fneg.x  fp0,fp0
        fadd.s  #180.0,fp0
        fmove.l fp0,d0
        move.w  d0,feet_y
        fmove.s june_fx,fp0
        fsub.s  #300.0,fp0
        fmul.x  fp2,fp0
        fadd.s  #320.0,fp0
        fmove.l fp0,d0
        move.w  d0,feet_x
        fsub.s  #640.0,fp1
        fmul.s  #0.7142857,fp1
        fmove.l fp1,d0
        cmp.l   #255,d0
        ble.s   .seen
        move.l  #255,d0
.seen:  move.w  d0,depth
        move.l  p_file,a5
        fmove.l (a5),fp0                         ; pixels a pixel of the pictures, 16.16, and the other way
        fmul.x  fp2,fp0
        fmove.l fp0,d6
        move.l  d6,size
        fmove.s #4294967296.0,fp1
        fdiv.x  fp0,fp1
        fmove.l fp1,d0
        move.l  d0,unsize
        move.w  pose,d0                         ; which picture
        bsr     picture
        move.l  a0,p_piece
        ; where it goes
        move.w  PI_LEFT(a0),d0
        ext.l   d0
        move.l  d0,d2
        moveq   #0,d1
        move.w  PI_WIDE(a0),d1
        add.l   d1,d2
        muls.l  d6,d0
        muls.l  d6,d2
        swap    d0
        swap    d2
        add.w   feet_x,d0
        add.w   feet_x,d2
        move.w  PI_TOP(a0),d1
        ext.l   d1
        move.l  d1,d3
        moveq   #0,d4
        move.w  PI_HIGH(a0),d4
        add.l   d4,d3
        muls.l  d6,d1
        muls.l  d6,d3
        swap    d1
        swap    d3
        add.w   feet_y,d1
        add.w   feet_y,d3
        movem.w d0-d3,p_rect
        ; with the dark place under their feet, inside the screen, in whole fours
        move.w  feet_x,d4
        move.w  d4,d5
        sub.w   #23,d4
        add.w   #24,d5
        cmp.w   d4,d0
        ble.s   .lft
        move.w  d4,d0
.lft:   cmp.w   d5,d2
        bge.s   .rgt
        move.w  d5,d2
.rgt:   move.w  feet_y,d5
        addq.w  #8,d5
        cmp.w   d5,d3
        bge.s   .low
        move.w  d5,d3
.low:   addq.w  #3,d2
        addq.w  #1,d3
        and.w   #$FFFC,d0
        and.w   #$FFFC,d2
        and.w   #$FFFE,d1
        and.w   #$FFFE,d3
        tst.w   d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    cmp.w   #SW,d2
        ble.s   .x1
        move.w  #SW,d2
.x1:    tst.w   d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    cmp.w   #SH,d3
        ble.s   .y1
        move.w  #SH,d3
.y1:    movem.w p_was,d4-d7
        movem.w d0-d3,p_was
        tst.w   d6
        beq.s   .first
        cmp.w   d4,d0
        ble.s   .u0
        move.w  d4,d0
.u0:    cmp.w   d5,d1
        ble.s   .u1
        move.w  d5,d1
.u1:    cmp.w   d6,d2
        bge.s   .u2
        move.w  d6,d2
.u2:    cmp.w   d7,d3
        bge.s   .first
        move.w  d7,d3
.first: movem.w d0-d3,p_clip
        rts

; → A0 = picture D0 of somebody (p_file), as they are turned. Changes D1
picture:
        move.w  facing,d1
        mulu.w  #POSES,d1
        add.w   d0,d1
        move.l  p_file,a0
        lsl.w   #2,d1
        add.w   #PF_PICTURES,d1
        move.l  (a0,d1.w),d1
        add.l   d1,a0
        rts

; The room again where they were and are to be
clear_who:
        movem.w p_clip,d0-d3
        movem.w d0-d3,clip
        bsr     put_back
        bra     new_tiles

; Somebody drawn
draw_who:
        bsr     blob
        bsr     lighten
        ; what of them is on the screen: D0, D1 where, D2, D3 how much; D4 – D7 the same in the picture
        move.l  p_piece,a5
        movem.w p_rect,d0-d3
        moveq   #0,d4
        moveq   #0,d5
        move.w  PI_WIDE(a5),d6
        move.w  PI_HIGH(a5),d7
        tst.w   d0
        bpl.s   .left
        neg.w   d0
        bsr     .off
        move.w  d0,d4
        sub.w   d0,d6
        moveq   #0,d0
.left:  cmp.w   #SW,d2
        ble.s   .right
        move.w  d0,-(sp)
        move.w  d2,d0
        sub.w   #SW,d0
        bsr     .off
        sub.w   d0,d6
        move.w  (sp)+,d0
        move.w  #SW,d2
.right: tst.w   d1
        bpl.s   .top
        move.w  d0,-(sp)
        move.w  d1,d0
        neg.w   d0
        bsr     .off
        move.w  d0,d5
        sub.w   d0,d7
        moveq   #0,d1
        move.w  (sp)+,d0
.top:   cmp.w   #SH,d3
        ble.s   .bottom
        move.w  d0,-(sp)
        move.w  d3,d0
        sub.w   #SH,d0
        bsr     .off
        sub.w   d0,d7
        move.w  (sp)+,d0
        move.w  #SH,d3
.bottom: sub.w  d0,d2
        sub.w   d1,d3
        cmp.w   #2,d2
        blt     .gone
        cmp.w   #2,d3
        blt     .gone
        cmp.w   #2,d6
        blt     .gone
        cmp.w   #2,d7
        blt     .gone
        lea     BLT,a2
        move.l  p_file,a3
        ; their colours, …
        bsr     wait_blitter
        move.l  p_colours,a0
        moveq   #0,d5
        move.w  PI_WIDE(a5),d5
        add.l   d5,d5
        move.l  d5,BLT_SRC_STRIDE(a2)
        moveq   #0,d5
        move.w  d4,d5
        add.l   d5,a0
        add.l   d5,a0
        move.l  a0,BLT_SRC(a2)
        move.w  d1,d5
        mulu.w  #SW,d5
        ext.l   d0
        add.l   d0,d5
        lea     pic,a1
        add.l   d5,a1
        add.l   d5,a1
        move.l  a1,BLT_DST(a2)
        move.l  #SW*2,BLT_DST_STRIDE(a2)
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  d6,BLT_SRC_W(a2)
        move.w  d7,BLT_SRC_H(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        move.w  #BLT_MASK,BLT_FLAGS(a2)
        move.l  #NOTHING,BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        ; … the light on them, …
        bsr     wait_blitter
        move.l  p_made,a0
        add.w   d4,a0
        move.l  a0,BLT_SRC(a2)
        moveq   #0,d5
        move.w  PI_WIDE(a5),d5
        move.l  d5,BLT_SRC_STRIDE(a2)
        move.w  d1,d5
        mulu.w  #SW,d5
        add.l   d0,d5
        lea     shade,a1
        add.l   d5,a1
        move.l  a1,BLT_DST(a2)
        move.l  #SW,BLT_DST_STRIDE(a2)
        move.w  #BLT_8BIT,BLT_FORMAT(a2)
        clr.l   BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        ; … and that the torch does not light them
        bsr     wait_blitter
        move.l  PI_HALVES(a5),a0
        add.l   a3,a0
        lsr.w   #1,d4
        add.w   d4,a0
        move.l  a0,BLT_SRC(a2)
        moveq   #0,d5
        move.w  PI_WIDE(a5),d5
        lsr.w   #1,d5
        move.l  d5,BLT_SRC_STRIDE(a2)
        move.w  d1,d5
        lsr.w   #1,d5
        mulu.w  #SW/2,d5
        lsr.w   #1,d0
        add.l   d0,d5
        lea     way,a1
        add.l   d5,a1
        move.l  a1,BLT_DST(a2)
        move.l  #SW/2,BLT_DST_STRIDE(a2)
        lsr.w   #1,d2
        lsr.w   #1,d3
        lsr.w   #1,d6
        lsr.w   #1,d7
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        move.w  d6,BLT_SRC_W(a2)
        move.w  d7,BLT_SRC_H(a2)
        move.l  #255,BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        bsr     wait_blitter
        bra     nearer
.gone:  rts
; (D0 pixels of the screen → pixels of the picture, even)
.off:   and.l   #$FFFF,d0
        mulu.l  unsize,d0
        swap    d0
        and.w   #$FFFE,d0
        rts

; What stands nearer than they, over them again: by tiles, only those where something does
nearer: movem.w p_was,d0-d3
        lsr.w   #4,d0
        lsr.w   #4,d1
        subq.w  #1,d2
        subq.w  #1,d3
        lsr.w   #4,d2
        lsr.w   #4,d3
        move.w  depth,d6
        tst.l   june_fz                         ; (below the floor it is)
        bmi.s   .ty
        sub.w   #10,d6                          ; (the floor just before their feet is not over them)
.ty:    move.w  d0,d4
.tx:    move.w  d1,d5
        mulu.w  #TILES_X,d5
        add.w   d4,d5
        lea     near_tile,a0
        cmp.b   (a0,d5.l),d6
        bhi.s   .some
.next:  addq.w  #1,d4
        cmp.w   d2,d4
        bls.s   .tx
        addq.w  #1,d1
        cmp.w   d3,d1
        bls.s   .ty
        rts
.some:  movem.l d0-d5,-(sp)
        move.w  d1,d5                           ; its first pixel
        mulu.w  #SW*16,d5
        lsl.w   #4,d4
        ext.l   d4
        add.l   d4,d5
        lea     room_far,a0
        add.l   d5,a0
        lea     pic0,a1
        add.l   d5,a1
        add.l   d5,a1
        lea     pic,a2
        add.l   d5,a2
        add.l   d5,a2
        lea     shade0,a3
        add.l   d5,a3
        lea     shade,a4
        add.l   d5,a4
        lea     15*2(a1),a1                     ; (each row's last)
        lea     15*2(a2),a2
        lea     15(a3),a3
        lea     15(a4),a4
        moveq   #15,d1
.row:   moveq   #15,d0
.px:    cmp.b   (a0)+,d6
        bhi.s   .put
.on:    dbf     d0,.px
        lea     SW-16(a0),a0
        lea     SW*2(a1),a1
        lea     SW*2(a2),a2
        lea     SW(a3),a3
        lea     SW(a4),a4
        dbf     d1,.row
        bra.s   .halves
.put:   move.w  d0,d2
        neg.w   d2
        move.w  (a1,d2.w*2),(a2,d2.w*2)
        move.b  (a3,d2.w),(a4,d2.w)
        bra.s   .on
.halves:
        lea     room_far,a0                     ; and for each 2 x 2
        add.l   d5,a0
        movem.l (sp),d0-d5
        move.w  d1,d5
        mulu.w  #SW/2*8,d5
        lsl.w   #3,d4
        ext.l   d4
        add.l   d4,d5
        lea     way0,a1
        add.l   d5,a1
        lea     way,a2
        add.l   d5,a2
        moveq   #7,d1
.hrow:  moveq   #7,d0
.half:  cmp.b   (a0),d6
        bls.s   .hnot
        move.b  (a1),(a2)
.hnot:  addq.l  #2,a0
        addq.l  #1,a1
        addq.l  #1,a2
        dbf     d0,.half
        lea     SW*2-16(a0),a0
        lea     SW/2-8(a1),a1
        lea     SW/2-8(a2),a2
        dbf     d1,.hrow
        movem.l (sp)+,d0-d5
        bra     .next

; How near what is nearest is in each tile, for the room as it is now
near_tiles:
        lea     room_far,a0
        lea     near_tile,a1
        moveq   #TILES_Y-1,d5
.ty:    moveq   #TILES_X-1,d4
.tx:    move.l  a0,a2
        moveq   #-1,d2
        moveq   #7,d1                           ; (every other pixel is enough)
.row:   moveq   #7,d0
.px:    move.b  (a2),d3
        addq.l  #2,a2
        cmp.b   d2,d3
        bhs.s   .not
        move.b  d3,d2
.not:   dbf     d0,.px
        lea     SW*2-16(a2),a2
        dbf     d1,.row
        move.b  d2,(a1)+
        lea     16(a0),a0
        dbf     d4,.tx
        lea     SW*15(a0),a0
        dbf     d5,.ty
        rts

; The light on somebody's picture: when it is another picture, or some frames old. p_colours = its colours, with their face
; as it is now
lighten:
        move.l  p_piece,a5
        move.w  face,d1
        move.l  p_made_of,d0
        cmp.l   a5,d0
        bne.s   .new
        cmp.w   p_made_face,d1
        bne.s   .new
        move.w  clock,d0
        sub.w   p_lit_at,d0
        cmp.w   #5,d0
        bhs.s   .new
        rts
.new:   move.l  a5,p_made_of
        move.w  d1,p_made_face
        move.w  clock,p_lit_at
        move.l  target,p_lit_by
        move.l  target+4,p_lit_by+4
        move.l  target+8,p_lit_by+8
        lea     BLT,a2                          ; nothing …
        bsr     wait_blitter
        move.l  p_made,BLT_DST(a2)
        moveq   #0,d0
        move.w  PI_WIDE(a5),d0
        move.l  d0,BLT_DST_STRIDE(a2)
        move.w  d0,BLT_W(a2)
        move.w  PI_HIGH(a5),BLT_H(a2)
        move.w  #BLT_8BIT,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        clr.l   BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        bsr     june_light
        bsr     wait_blitter
        move.l  p_file,a3                       ; … and then row by row what there is
        move.l  PI_WAYS(a5),a0
        add.l   a3,a0
        move.l  PI_ROWS(a5),a1
        add.l   a3,a1
        move.l  p_made,a2
        lea     june_shade,a4
        moveq   #0,d4
        move.w  PI_WIDE(a5),d4
        move.w  PI_HIGH(a5),d5
        subq.w  #1,d5
        moveq   #0,d2
.row:   moveq   #0,d0
        move.w  (a1)+,d0
        move.w  (a1)+,d1
        beq.s   .none
        lea     (a0,d0.l),a3
        lea     (a2,d0.l),a6
        move.w  d1,d3
        lsr.w   #2,d3
        and.w   #3,d1
        bra.s   .in4
.four:  rept    4
        move.b  (a3)+,d2
        move.b  (a4,d2.w),(a6)+
        endr
.in4:   dbf     d3,.four
        bra.s   .in1
.one:   move.b  (a3)+,d2
        move.b  (a4,d2.w),(a6)+
.in1:   dbf     d1,.one
.none:  add.l   d4,a0
        add.l   d4,a2
        dbf     d5,.row
        move.l  PI_COLOURS(a5),d0
        add.l   p_file,d0
        move.l  d0,p_colours
        move.w  face,d0
        bne.s   .face
        rts
        ; blinking, speaking: that part of the face over it
.face:  bsr     picture
        move.l  a0,a6                           ; A6: that picture
        move.l  p_made,d6                       ; its colours, and theirs
        add.l   #MADE_COLOURS,d6
        lea     BLT,a2
        move.l  p_colours,BLT_SRC(a2)
        move.l  d6,p_colours
        move.l  d6,BLT_DST(a2)
        move.l  d4,d0
        add.l   d0,d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.l  d0,BLT_DST_STRIDE(a2)
        move.w  d4,BLT_W(a2)
        move.w  PI_HIGH(a5),BLT_H(a2)
        clr.l   BLT_SRC_W(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        move.w  PI_TOP(a6),d1                   ; where in the other it is
        sub.w   PI_TOP(a5),d1
        bpl.s   .under
        moveq   #0,d1
.under: mulu.w  d4,d1
        move.w  PI_LEFT(a6),d2
        sub.w   PI_LEFT(a5),d2
        bpl.s   .beside
        moveq   #0,d2
.beside: ext.l  d2
        add.l   d2,d1
        move.l  p_made,a1
        add.l   d1,a1                           ; (the light there)
        add.l   d1,d6
        add.l   d1,d6
        bsr     wait_blitter
        move.l  p_file,a3
        move.l  PI_COLOURS(a6),d0
        add.l   a3,d0
        move.l  d0,BLT_SRC(a2)
        move.l  d6,BLT_DST(a2)
        moveq   #0,d0
        move.w  PI_WIDE(a6),d0
        move.w  d0,BLT_W(a2)
        add.l   d0,d0
        move.l  d0,BLT_SRC_STRIDE(a2)
        move.w  PI_HIGH(a6),BLT_H(a2)
        move.w  #BLT_MASK,BLT_FLAGS(a2)
        move.l  #NOTHING,BLT_MASK_COLOR(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        move.l  PI_WAYS(a6),a0
        add.l   a3,a0
        move.w  PI_HIGH(a6),d5
        subq.w  #1,d5
        moveq   #0,d3
        move.w  PI_WIDE(a6),d3
        moveq   #0,d2
        sub.l   d3,d4                           ; (to its next row)
.frow:  move.w  d3,d0
        subq.w  #1,d0
.fpx:   move.b  (a0)+,d2
        cmp.b   #255,d2
        beq.s   .fnot
        move.b  (a4,d2.w),(a1)
.fnot:  addq.l  #1,a1
        dbf     d0,.fpx
        add.l   d4,a1
        dbf     d5,.frow
        rts

; A dark place on the floor under her
blob:   moveq   #-7,d7
.row:   move.w  feet_y,d0
        add.w   d7,d0
        bmi     .next
        cmp.w   #SH,d0
        bge     .next
        move.w  d7,d1
        bpl.s   .abs
        neg.w   d1
.abs:   lea     round,a0
        moveq   #0,d2
        move.b  (a0,d1.w),d2
        move.w  feet_x,d3
        sub.w   d2,d3
        bmi     .next
        add.w   d2,d2
        move.w  d3,d4
        add.w   d2,d4
        cmp.w   #SW,d4
        bge     .next
        mulu.w  #SW,d0
        ext.l   d3
        add.l   d3,d0
        lea     shade,a1
        add.l   d0,a1
        lea     room_far,a2
        add.l   d0,a2
        move.w  depth,d5
        subq.w  #6,d5
.px:    moveq   #0,d0
        move.b  (a2)+,d0
        cmp.w   d5,d0                           ; (not on what stands before her)
        blt.s   .not
        move.b  (a1),d0
        cmp.b   #AS_IT_IS,d0
        beq.s   .not
        sub.b   #LEVELS,d0
        bcs.s   .not
        beq.s   .not
        move.b  d0,(a1)
.not:   addq.l  #1,a1
        dbf     d2,.px
.next:  addq.w  #1,d7
        cmp.w   #8,d7
        bne     .row
        rts

; The room's light on her, for each way to face: a little from everywhere, the lamp's if it is on, the door's blue; and
; what comes back from what she shines at, in the torch's colour
june_light:
        fmove.s #1.25,fp7
        tst.w   lamp_here
        beq.s   .dark
        fmove.s #2.8,fp7
.dark:  fmove.s fp7,ambient
        lea     warm_place,a0
        lea     from_lamp,a1
        bsr     .way
        lea     cold_place,a0
        lea     from_door,a1
        bsr     .way
        fmove.s target,fp0                      ; (a way like the other two)
        fmove.s fp0,shone
        fmove.s target+4,fp0
        fsub.s  #12.0,fp0
        fmove.s fp0,shone+4
        fmove.s target+8,fp0
        fmove.s fp0,shone+8
        lea     shone,a0
        lea     from_wall,a1
        bsr     .way
        lea     normals,a0
        lea     june_shade,a1
        moveq   #30,d7
.each:  fmove.w (a0)+,fp0
        fmove.w (a0)+,fp1
        fmove.w (a0)+,fp2
        addq.l  #2,a0
        fmul.s  #0.00006103515625,fp0
        fmul.s  #0.00006103515625,fp1
        fmul.s  #0.00006103515625,fp2
        fmove.s ambient,fp7
        fmove.x fp2,fp3                         ; (more on what faces up)
        fmul.s  #0.5,fp3
        fadd.x  fp3,fp7
        lea     from_door,a2                    ; the cold light: never more than the room's blue levels
        fmove.s cold_much,fp6
        bsr     .shines
        tst.w   lamp_here
        bne.s   .warm
        fcmp.s  #3.3,fp7
        fble    .cold
        fmove.s #3.3,fp7
.cold:  tst.w   switched                        ; (the lamp is out)
        bne.s   .nolamp
.warm:  lea     from_lamp,a2
        fmove.s warm_much,fp6
        bsr     .shines
.nolamp:
        fmove.l fp7,d0
        tst.l   d0
        bpl.s   .some
        moveq   #0,d0
.some:  cmp.w   #7,d0
        ble.s   .most
        moveq   #7,d0
.most:  mulu.w  #LEVELS,d0
        addq.w  #1,d0
        fmove.s #0.0,fp7                        ; the torch's
        lea     from_wall,a2
        fmove.s #980.0,fp6
        bsr     .shines
        fmove.l fp7,d1
        cmp.w   #13,d1
        ble.s   .faint
        moveq   #13,d1
.faint: add.w   d1,d0
        move.b  d0,(a1)+
        dbf     d7,.each
        move.b  #AS_IT_IS,(a1)                  ; (31: the torch's own glass)
        rts
; (from her middle to A0 → A1: that way, one long, and 1 / (how far + 40))
.way:   fmove.s (a0)+,fp0
        fsub.s  june_fx,fp0
        fmove.s (a0)+,fp1
        fsub.s  june_fy,fp1
        fmove.s (a0)+,fp2
        fsub.s  #60.0,fp2
        fmove.x fp0,fp3
        fmul.x  fp0,fp3
        fmove.x fp1,fp4
        fmul.x  fp1,fp4
        fadd.x  fp4,fp3
        fmove.x fp2,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp3
        fadd.s  #1.0,fp3
        fsqrt.x fp3,fp3
        fdiv.x  fp3,fp0
        fdiv.x  fp3,fp1
        fdiv.x  fp3,fp2
        fmove.s fp0,(a1)+
        fmove.s fp1,(a1)+
        fmove.s fp2,(a1)+
        fadd.s  #40.0,fp3
        fmove.s #1.0,fp4
        fdiv.x  fp3,fp4
        fmove.s fp4,(a1)
        rts
; (FP7 more by the light A2, FP6 strong, on what faces FP0, FP1, FP2)
.shines: fmove.s (a2)+,fp3
        fmul.x  fp0,fp3
        fmove.s (a2)+,fp4
        fmul.x  fp1,fp4
        fadd.x  fp4,fp3
        fmove.s (a2)+,fp4
        fmul.x  fp2,fp4
        fadd.x  fp4,fp3
        fadd.s  #0.18,fp3                       ; (a little round the edge)
        fcmp.s  #0.0,fp3
        fble    .past
        fmul.s  (a2),fp3
        fmul.x  fp6,fp3
        fadd.x  fp3,fp7
.past:  rts

; The clip's place put back as the room is without her
put_back:
        moveq   #0,d4
        move.w  clip,d4
        moveq   #0,d5
        move.w  clip+2,d5
        move.w  clip+4,d6
        sub.w   d4,d6                           ; pixels across, down
        move.w  clip+6,d7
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
        bsr     blit
        move.l  d5,d0
        add.l   d0,d0
        move.w  #SW*2,d1
        move.w  d6,d2
        lea     pic0,a0
        lea     pic,a1
        bsr     blit
        moveq   #0,d0                           ; the 2 x 2 ones, a byte each
        move.w  clip+2,d0
        lsr.w   #1,d0
        mulu.w  #SW/2,d0
        lsr.l   #1,d4
        add.l   d4,d0
        lsr.w   #2,d2
        lsr.w   #1,d3
        move.w  #SW/2,d1
        lea     way0,a0
        lea     way,a1
        bsr     blit
        bra     wait_blitter

; Words from A0 to A1, D0 bytes in: D1 bytes a row, D2 words across, D3 rows
blit:   move.l  d4,-(sp)
        lea     BLT,a2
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
        move.w  d2,BLT_W(a2)
        move.w  d3,BLT_H(a2)
        clr.w   BLT_SRC_W(a2)
        clr.w   BLT_SRC_H(a2)
        move.w  #BLT_RGB565,BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        move.l  #BLT_COPY,BLT_CMD(a2)
        move.l  (sp)+,d4
        rts
wait_blitter:
        btst    #0,BLT+BLT_CMD+3
        bne.s   wait_blitter
        rts

; The clip's tiles are to be shown anew
new_tiles:
        movem.w clip,d0-d3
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
.acr:   move.b  #1,(a0)+
        dbf     d5,.acr
        addq.w  #1,d1
        cmp.w   d3,d1
        bls.s   .y
        rts

; --- The torch's shadows -------------------------------------------------------------------------------------

; Which of the cubes in the beam it reaches. One keeps what was found out about it as long as she holds the torch where it
; is; when that changes they are to be looked at anew, those in the beam only, and half of them each frame. Each goes from
; dark to light, or back, in two steps
RAYS            equ     2700                    ; so much of it a frame (about 48 cycles each)
shadows:
        lea     hand,a0                         ; has she moved it?
        lea     rayed_from,a1
        fmove.s #0.0,fp0
        moveq   #2,d0
.axis:  fmove.s (a0)+,fp1
        fsub.s  (a1)+,fp1
        fmul.x  fp1,fp1
        fadd.x  fp1,fp0
        dbf     d0,.axis
        fcmp.s  #4.0,fp0
        fblt    .still
        move.l  hand,rayed_from
        move.l  hand+4,rayed_from+4
        move.l  hand+8,rayed_from+8
        addq.b  #1,ray_age
        bne.s   .aged
        addq.b  #1,ray_age
.aged:  fmove.s hand,fp0                        ; where it is among the cubes, 8.8
        fadd.s  #20.0,fp0
        fmul.s  #25.6,fp0
        fmove.l fp0,d0
        move.w  d0,ray_x
        fmove.s hand+4,fp0
        fadd.s  #150.0,fp0
        fmul.s  #25.6,fp0
        fmove.l fp0,d0
        move.w  d0,ray_y
        fmove.s hand+8,fp0
        fmul.s  #25.6,fp0
        fmove.l fp0,d0
        move.w  d0,ray_z
.still: move.w  #RAYS,rays_left
        move.w  p_dirty,d0                      ; (fewer when there has been much to draw)
        or.w    other+(p_dirty-who),d0
        beq.s   .rays
        move.w  #RAYS/2,rays_left
.rays:
        move.w  ptr_x,d0                        ; the 32 x 32 pixels the beam is in
        move.w  d0,d2
        sub.w   reach_x,d0
        bpl.s   .x0
        moveq   #0,d0
.x0:    add.w   reach_x,d2
        lsr.w   #5,d0
        lsr.w   #5,d2
        cmp.w   #BUCKETS_X-1,d2
        bls.s   .x1
        moveq   #BUCKETS_X-1,d2
.x1:    move.w  ptr_y,d1
        move.w  d1,d3
        sub.w   reach_y,d1
        bpl.s   .y0
        moveq   #0,d1
.y0:    add.w   reach_y,d3
        lsr.w   #5,d1
        lsr.w   #5,d3
        cmp.w   #BUCKETS_Y-1,d3
        bls.s   .y1
        moveq   #BUCKETS_Y-1,d3
.y1:    lea     cube_state,a3
        lea     cube_want,a4
        move.b  clock+1,d7                      ; (this frame, and the last time these had their turn)
        move.b  d7,d6
        subq.b  #2,d6
.by:    move.w  d0,-(sp)
.bx:    move.w  d0,d4                           ; every other place, the others the next frame
        add.w   d1,d4
        add.w   clock,d4
        btst    #0,d4
        bne     .nb
        move.w  d1,d4
        mulu.w  #BUCKETS_X,d4
        add.w   d0,d4
        lea     room_list,a0
        move.w  2(a0,d4.w*2),d5
        move.w  (a0,d4.w*2),d4
        sub.w   d4,d5
        beq     .nb
        and.l   #$FFFF,d4
        lea     LIST_AT(a0),a0
        lea     (a0,d4.l*2),a0
        subq.w  #1,d5
        movem.w d0-d3,-(sp)
.cube:  moveq   #0,d0
        move.w  (a0)+,d0
        lea     cube_age,a1
        add.l   d0,a1
        move.b  ray_age,d1
        cmp.b   (a1),d1
        beq.s   .known
        tst.w   rays_left
        ble.s   .known
        move.b  d1,(a1)
        bsr     ray                             ; → D1 = 8 lit, 0 not
        move.b  d1,(a4,d0.l)
.known: lea     cube_seen,a1
        move.b  (a1,d0.l),d1
        move.b  d7,(a1,d0.l)
        cmp.b   d7,d1                           ; (in another of these too: done)
        beq.s   .nc
        cmp.b   d6,d1
        beq.s   .steps
        move.b  (a4,d0.l),(a3,d0.l*2)           ; just come into the beam: as it is
        bra.s   .nc
.steps: move.b  (a3,d0.l*2),d1
        cmp.b   (a4,d0.l),d1
        beq.s   .nc
        bhi.s   .darker
        addq.b  #4,d1
        bra.s   .set
.darker: subq.b #4,d1
.set:   move.b  d1,(a3,d0.l*2)
.nc:    dbf     d5,.cube
        movem.w (sp)+,d0-d3
.nb:    addq.w  #1,d0
        cmp.w   d2,d0
        bls     .bx
        move.w  (sp)+,d0
        addq.w  #1,d1
        cmp.w   d3,d1
        bls     .by
        rts

; From the torch to cube D0, a cube at a time → D1 = 8 if nothing is between, else 0
ray:    movem.l d0/d2-d7/a0-a4,-(sp)
        divu.w  #CUBES_L,d0                     ; its layer, row, column: their middles
        move.w  d0,d5
        clr.w   d0
        swap    d0
        divu.w  #CUBES_X,d0
        move.w  d0,d4
        swap    d0
        move.w  d0,d3
        lsl.w   #8,d3
        lsl.w   #8,d4
        lsl.w   #8,d5
        add.w   #128,d3
        add.w   #128,d4
        add.w   #128,d5
        move.w  ray_x,d0
        move.w  ray_y,d1
        move.w  ray_z,d2
        sub.w   d0,d3
        sub.w   d1,d4
        sub.w   d2,d5
        move.w  d3,d6                           ; the longest: so many steps
        bpl.s   .ax
        neg.w   d6
.ax:    move.w  d4,d7
        bpl.s   .ay
        neg.w   d7
.ay:    cmp.w   d6,d7
        bls.s   .my
        move.w  d7,d6
.my:    move.w  d5,d7
        bpl.s   .az
        neg.w   d7
.az:    cmp.w   d6,d7
        bls.s   .mz
        move.w  d7,d6
.mz:    lsr.w   #8,d6
        cmp.w   #2,d6
        bls.s   .free
        ext.l   d3
        divs.w  d6,d3
        ext.l   d4
        divs.w  d6,d4
        ext.l   d5
        divs.w  d6,d5
        sub.w   d6,rays_left
        subq.w  #8,rays_left
        add.w   d3,d0                           ; (not the first: her hand)
        add.w   d4,d1
        add.w   d5,d2
        subq.w  #3,d6
        lea     room_solid,a0
        lea     layers,a1
        lea     rows,a3
        moveq   #0,d7
.step:  add.w   d3,d0
        add.w   d4,d1
        add.w   d5,d2
        move.w  d2,d7
        lsr.w   #8,d7
        move.l  (a1,d7.w*4),a4
        move.w  d1,d7
        lsr.w   #8,d7
        add.w   (a3,d7.w*2),a4
        move.w  d0,d7
        lsr.w   #8,d7
        add.l   d7,a4
        tst.b   (a4)
        bne.s   .shut
        dbf     d6,.step
.free:  moveq   #8,d1
        movem.l (sp)+,d0/d2-d7/a0-a4
        rts
.shut:  moveq   #0,d1
        movem.l (sp)+,d0/d2-d7/a0-a4
        rts

; --- The light layer --------------------------------------------------------------------------------------------

; The tiles the beam is in are worked out anew, every other row of the 2 x 2 pixels each frame; those it has left, or that have changed, are as the room lights them
light:  lea     lit,a5
        lea     tile_was,a4
        moveq   #0,d5
.ty:    moveq   #0,d4
.tx:    move.w  d4,d0                           ; is it in the beam? its middle from the pointer
        lsl.w   #4,d0
        addq.w  #8,d0
        sub.w   ptr_x,d0
        move.w  d0,d2
        bpl.s   .ax
        neg.w   d2
.ax:    sub.w   #8,d2
        cmp.w   reach_x,d2
        bgt     .out
        move.w  d5,d1
        lsl.w   #4,d1
        addq.w  #8,d1
        sub.w   ptr_y,d1
        move.w  d1,d2
        bpl.s   .ay
        neg.w   d2
.ay:    sub.w   #8,d2
        cmp.w   reach_y,d2
        bgt     .out
        move.w  d0,d2                           ; where in the beam: u, v (9.7)
        muls.w  u_x,d2
        move.w  d1,d3
        muls.w  u_y,d3
        add.l   d3,d2
        muls.w  v_x,d0
        muls.w  v_y,d1
        add.l   d0,d1                           ; D2 = u, D1 = v
        move.l  d2,d0
        asr.l   #7,d0
        move.l  d1,d3
        asr.l   #7,d3
        cmp.l   #60,d0
        bgt     .out
        cmp.l   #-60,d0
        blt     .out
        cmp.l   #60,d3
        bgt     .out
        cmp.l   #-60,d3
        blt     .out
        muls.w  d0,d0
        muls.w  d3,d3
        add.l   d3,d0
        cmp.l   #43*43,d0
        bgt     .out
        move.b  #1,(a4)
        clr.b   tile_new-tile_was(a4)
        movem.l d4-d5/a4-a5,-(sp)
        move.w  v_x,d0                          ; (its first row of 2 x 2 pixels, from its middle; the table's middle is 64)
        add.w   v_y,d0
        muls.w  #7,d0
        sub.l   d0,d1
        add.l   #(64<<7),d1
        move.w  d1,d6
        move.w  d5,d0                           ; where it is in all of them
        mulu.w  #SW*16,d0
        move.w  d4,d3
        lsl.w   #4,d3
        ext.l   d3
        lea     shade,a6
        add.l   d0,a6
        add.l   d3,a6
        lsr.l   #2,d0                           ; 8 rows of 320
        lsr.l   #1,d3
        add.l   d3,d0
        lea     way,a0
        add.l   d0,a0
        lea     room_cubes,a2
        add.l   d0,a2
        add.l   d0,a2
        lea     columns,a4
        add.l   d3,a4
        add.l   d3,a4
        move.l  a4,a_column
        lea     cookie,a1
        btst    #0,clock+1                      ; this frame the even rows of them, or the odd
        beq.s   .rows
        lea     SW/2(a0),a0
        lea     SW(a2),a2
        lea     SW*2(a6),a6
        lea     32(a5),a5
        add.w   v_y,d6
        add.w   v_y,d6
.rows:  move.w  v_x,d3
        add.w   d3,d3
        move.w  #$3F80,d7
        moveq   #3,d5
        moveq   #0,d1
.brow:  swap    d5
        move.w  d6,d5
        move.l  a_column,a4
        lea     cube_state,a3
        rept    8
        move.w  d5,d0                           ; how near its middle it is
        and.w   d7,d0
        add.w   (a4)+,d0
        add.w   d3,d5
        move.w  (a1,d0.w*2),d0
        or.b    (a0)+,d0                        ; how it is faced there
        move.w  (a2)+,d1                        ; and is it seen?
        move.w  (a3,d1.l*2),d2
        add.w   d0,d2
        add.w   d2,d2                           ; (rmac forgets the * 2 in this mode)
        move.w  (TORCH_ON,a1,d2.w),d0
        move.w  d0,d4
        add.w   SW(a6),d4
        add.w   (a6)+,d0
        move.w  d4,16(a5)
        move.w  d0,(a5)+
        endr
        swap    d5
        add.w   v_y,d6                          ; (two rows of them on)
        add.w   v_y,d6
        add.w   v_y,d6
        add.w   v_y,d6
        lea     SW-8(a0),a0
        lea     SW*2-16(a2),a2
        lea     SW*4-16(a6),a6
        lea     48(a5),a5
        dbf     d5,.brow
        movem.l (sp)+,d4-d5/a4-a5
        bra.s   .next
.out:   move.b  (a4),d0
        or.b    tile_new-tile_was(a4),d0
        beq.s   .next
        clr.b   (a4)
        clr.b   tile_new-tile_was(a4)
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
.copy:  move16  (a6)+,(a0)+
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

; --- The room ---------------------------------------------------------------------------------------------------------

; Room `room` of `rooms`, read from its file: all it is made of to where the game looks for it
RO_COLOURS      equ     0                       ; L  each: where in the file
RO_PIC          equ     4
RO_LIT          equ     8
RO_FAR          equ     12                      ; (from here in room_parts' order)
RO_STANDS       equ     40
RO_BULBS        equ     44
RO_SHINE        equ     48                      ; W  the cold light on people, and the warm: x, y, z, how much
RO_PLACES       equ     52
enter_room:
        lea     VID+VID_SPRITE,a0
        move.w  #SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        move.w  #-1,labelled
        clr.w   walking
        clr.w   to_do
        clr.w   flash
        clr.w   lock_at
        move.w  room,d0
        lea     rooms,a0
        move.l  (a0,d0.w*4),a0
        lea     room_file,a1
        move.l  #$00200000,d1
        rom     ROM_LOAD
        tst.l   d0
        bgt.s   .read
        move.w  #1,quit
        rts
.read:  lea     room_file,a4
        move.l  RO_STANDS(a4),d0
        add.l   a4,d0
        move.l  d0,room_stands
        move.l  RO_BULBS(a4),d0
        add.l   a4,d0
        move.l  d0,room_bulbs
        lea     (a4),a2
        add.l   (a4),a2                          ; its colours
        lea     (a4),a0
        add.l   RO_PIC(a4),a0
        lea     pic0,a1
        move.l  #(SW*SH/4)-1,d1
.four:  rept    4
        moveq   #0,d0
        move.b  (a0)+,d0
        move.w  (a2,d0.w*2),(a1)+
        endr
        subq.l  #1,d1
        bpl.s   .four
        lea     (a4),a0                         ; the light its lamps give: with the big one off, and on
        add.l   RO_LIT(a4),a0
        lea     shade_off,a1
        lea     shade_on,a2
        lea     light_numbers,a3
        move.l  #(SW*SH)-1,d1
        moveq   #0,d0
.lit:   move.b  (a0)+,d0
        move.w  d0,d2
        and.w   #15,d2
        move.b  (a3,d2.w),(a2)+
        lsr.w   #4,d0
        move.b  (a3,d0.w),(a1)+
        subq.l  #1,d1
        bpl.s   .lit
        lea     RO_FAR(a4),a3                   ; and the rest as it is
        lea     room_parts,a2
.part:  move.l  (a2)+,d0
        beq.s   .parts
        move.l  d0,a1
        move.l  (a2)+,d1                        ; (longs)
        lea     (a4),a0
        add.l   (a3)+,a0
.long:  move.l  (a0)+,(a1)+
        subq.l  #1,d1
        bne.s   .long
        bra.s   .part
.parts: lea     way0,a0
        lea     way,a1
        move.w  #(SW/2*SH/2/4)-1,d1
.way:   move.l  (a0)+,(a1)+
        dbf     d1,.way
        lea     tile_was,a0
        move.w  #TILES_N-1,d1
.tile:  clr.b   (a0)+
        dbf     d1,.tile
        bsr     near_tiles
        clr.w   coloured
        move.w  #16,fade
        move.w  #-1,fading
        lea     layers,a0                       ; (where each layer of cubes is, each row)
        lea     room_solid,a1
        moveq   #31,d1
.layer: move.l  a1,(a0)+
        lea     CUBES_L(a1),a1
        dbf     d1,.layer
        lea     rows,a0
        moveq   #0,d0
        moveq   #63,d1
.rowat: move.w  d0,(a0)+
        add.w   #CUBES_X,d0
        dbf     d1,.rowat
        lea     cube_age,a0
        move.w  #(CUBES_N/4)-1,d1
.none:  clr.l   (a0)+
        dbf     d1,.none
        move.b  #1,ray_age
        move.l  at_x,june_x
        move.l  at_y,june_y
        move.w  at_way,facing
        move.w  #20,facing_held
        move.w  #1,arm
        move.w  #120,blink
        fmove.l june_x,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fx
        fmove.l june_y,fp0
        fmul.s  #0.00390625,fp0
        fmove.s fp0,june_fy
        clr.l   june_fz
        lea     room_file,a4                    ; the light on people here
        move.l  RO_SHINE(a4),a0
        add.l   a4,a0
        lea     cold_place,a1
        moveq   #7,d1
.light: fmove.w (a0)+,fp0
        fmove.s fp0,(a1)+
        dbf     d1,.light
        clr.w   other+(p_here-who)              ; who is here
        clr.l   other+(p_made_of-who)
        clr.w   mara_walks
        clr.w   mara_pose
        move.l  #mara_file,other+(p_file-who)
        clr.w   not_her
        lea     name_mara,a0
        cmp.w   #R_GATE,room
        bne.s   .named
        move.l  #sixten_file,other+(p_file-who)
        move.w  #1,other+(p_here-who)
        move.l  #286<<8,other+(june_x-who)
        move.l  #92<<8,other+(june_y-who)
        move.w  #6,other+(facing-who)
        move.w  #90,other+(blink-who)
        cmp.w   #4,cup_is
        bne.s   .cold1
        move.w  #1,mara_pose
.cold1: lea     name_sixten,a0
.named: lea     mara_stand+TH_NAME,a1
        moveq   #9,d1
.name:  move.b  (a0)+,(a1)+
        dbf     d1,.name
        fmove.s #1.0,fp0
        fmove.s fp0,target_far
        bsr     room_light
        ; what has changed in it
        move.w  room,d2
        beq     title_is
        cmp.w   #R_HALL,d2
        bhs     below_is
        cmp.w   #R_JUNE,d2
        bne.s   .cup
        tst.w   block_is
        beq.s   .pile
        moveq   #PL_PILE,d0
        moveq   #1,d1
        bsr     look_so
.pile:  move.w  door_is,d1
        beq.s   .same
        moveq   #PL_DOOR,d0
        bra     look_so
.cup:   move.w  cup_is,d1
        cmp.w   #R_CANTEEN,d2
        beq.s   .gone
        move.w  aid_is,d1
        cmp.w   #R_WORKSHOP,d2
        beq.s   .gone
        move.w  gate_open,d1
        cmp.w   #R_GATE,d2
        beq.s   .gone
.same:  rts
.gone:  tst.w   d1
        beq.s   .same
        moveq   #PL_ONLY,d0
        moveq   #1,d1
        bra     look_so

; Place D0 of the room is to look like D1 (RO_PLACES)
PL_X            equ     0                       ; W  a place: where, how wide, how high; then L where each of its looks is:
PL_Y            equ     2
PL_W            equ     4
PL_H            equ     6
PL_LOOKS        equ     8
LO_PIC          equ     0                       ; L  each: as the room's own
LO_LIT          equ     4
LO_FAR          equ     8
LO_WAY          equ     12
LO_CUBES        equ     16
LO_THINGS       equ     20
LO_SOLID        equ     24                      ; W how many, then W which cube, W 1 solid
LO_WALK         equ     28                      ; W how many, then W which square, W 1 free
look_so:
        movem.l d0-d7/a0-a6,-(sp)
        tst.w   d0
        bne.s   .other
        cmp.w   #R_JUNE,room
        bne.s   .other
        move.w  d1,door_is
.other: lea     room_file,a4
        lea     (a4),a5
        add.l   RO_PLACES(a4),a5
        addq.l  #4,a5                           ; (how many there are)
        move.l  (a5,d0.w*4),a5
        add.l   a4,a5                           ; A5: the place
        lea     PL_LOOKS(a5),a6
        move.l  (a6,d1.w*4),a6
        add.l   a4,a6                           ; A6: the look
        move.w  PL_X(a5),clip
        move.w  PL_Y(a5),clip+2
        move.w  PL_X(a5),d0
        add.w   PL_W(a5),d0
        move.w  d0,clip+4
        move.w  PL_Y(a5),d0
        add.w   PL_H(a5),d0
        move.w  d0,clip+6
        moveq   #0,d5                           ; D5: its first pixel
        move.w  PL_Y(a5),d5
        mulu.w  #SW,d5
        moveq   #0,d0
        move.w  PL_X(a5),d0
        add.l   d0,d5
        move.l  #SW,d6                          ; D6: from the end of a row of it to the next
        sub.w   PL_W(a5),d6
        ; colours
        lea     (a4),a2
        add.l   RO_COLOURS(a4),a2
        move.l  LO_PIC(a6),a0
        add.l   a4,a0
        lea     pic0,a1
        add.l   d5,a1
        add.l   d5,a1
        moveq   #0,d0
        move.w  PL_H(a5),d3
.prow:  move.w  PL_W(a5),d2
.pic:   move.b  (a0)+,d0
        move.w  (a2,d0.w*2),(a1)+
        subq.w  #1,d2
        bne.s   .pic
        add.l   d6,a1
        add.l   d6,a1
        subq.w  #1,d3
        bne.s   .prow
        ; light, both kinds, and as it is now
        move.l  LO_LIT(a6),a0
        add.l   a4,a0
        lea     shade_off,a1
        add.l   d5,a1
        lea     shade_on,a2
        add.l   d5,a2
        lea     light_numbers,a3
        move.w  PL_H(a5),d3
.lrow:  move.w  PL_W(a5),d2
.lit:   moveq   #0,d0
        move.b  (a0)+,d0
        move.w  d0,d1
        and.w   #15,d1
        move.b  (a3,d1.w),(a2)+
        lsr.w   #4,d0
        move.b  (a3,d0.w),(a1)+
        subq.w  #1,d2
        bne.s   .lit
        add.l   d6,a1
        add.l   d6,a2
        subq.w  #1,d3
        bne.s   .lrow
        lea     shade_off,a0
        tst.w   lamp_here
        beq.s   .off
        lea     shade_on,a0
.off:   add.l   d5,a0
        lea     shade0,a1
        add.l   d5,a1
        move.w  PL_H(a5),d3
.nrow:  move.w  PL_W(a5),d2
        lsr.w   #2,d2
.now:   move.l  (a0)+,(a1)+
        subq.w  #1,d2
        bne.s   .now
        add.l   d6,a0
        add.l   d6,a1
        subq.w  #1,d3
        bne.s   .nrow
        ; how far
        move.l  LO_FAR(a6),a0
        add.l   a4,a0
        lea     room_far,a1
        add.l   d5,a1
        move.w  PL_H(a5),d3
.frow:  move.w  PL_W(a5),d2
        lsr.w   #2,d2
.far:   move.l  (a0)+,(a1)+
        subq.w  #1,d2
        bne.s   .far
        add.l   d6,a1
        subq.w  #1,d3
        bne.s   .frow
        ; which way each 2 x 2 faces, and its cube
        moveq   #0,d5
        move.w  PL_Y(a5),d5
        lsr.w   #1,d5
        mulu.w  #SW/2,d5
        moveq   #0,d0
        move.w  PL_X(a5),d0
        lsr.w   #1,d0
        add.l   d0,d5
        lsr.w   #1,d6
        move.l  LO_WAY(a6),a0
        add.l   a4,a0
        move.l  LO_CUBES(a6),a2
        add.l   a4,a2
        lea     way0,a1
        add.l   d5,a1
        lea     room_cubes,a3
        add.l   d5,a3
        add.l   d5,a3
        move.w  PL_H(a5),d3
        lsr.w   #1,d3
.wrow:  move.w  PL_W(a5),d2
        lsr.w   #1,d2
.way:   move.b  (a0)+,(a1)+
        move.w  (a2)+,(a3)+
        subq.w  #1,d2
        bne.s   .way
        add.l   d6,a1
        add.l   d6,a3
        add.l   d6,a3
        subq.w  #1,d3
        bne.s   .wrow
        ; what is pointed at
        move.l  LO_THINGS(a6),a0
        add.l   a4,a0
        moveq   #0,d5
        move.w  PL_Y(a5),d5
        lsr.w   #2,d5
        mulu.w  #SW/4,d5
        moveq   #0,d0
        move.w  PL_X(a5),d0
        lsr.w   #2,d0
        add.l   d0,d5
        lsr.w   #1,d6
        lea     room_things,a1
        add.l   d5,a1
        move.w  PL_H(a5),d3
        lsr.w   #2,d3
.trow:  move.w  PL_W(a5),d2
        lsr.w   #2,d2
.thing: move.b  (a0)+,(a1)+
        subq.w  #1,d2
        bne.s   .thing
        add.l   d6,a1
        subq.w  #1,d3
        bne.s   .trow
        ; which cubes stop the light now, and where she can walk
        move.l  LO_SOLID(a6),a0
        lea     room_solid,a1
        bsr.s   .change
        move.l  LO_WALK(a6),a0
        lea     room_walk,a1
        bsr.s   .change
        addq.b  #1,ray_age                      ; (all the shadows anew)
        bne.s   .aged
        addq.b  #1,ray_age
.aged:  bsr     near_tiles
        bsr     put_back
        bsr     new_tiles
        move.w  #1,p_moved
        move.w  #1,other+(p_moved-who)
        movem.l (sp)+,d0-d7/a0-a6
        rts
.change: add.l  a4,a0
        move.w  (a0)+,d2
        beq.s   .changed
.each:  moveq   #0,d0
        move.w  (a0)+,d0
        move.w  (a0)+,d1
        move.b  d1,(a1,d0.l)
        subq.w  #1,d2
        bne.s   .each
.changed: rts

; The room's light as the lamp is now, and all of it drawn anew. (June's lamp is only in June's room; on level two there are
; those that go out with the power; and the others are what they are)
room_light:
        clr.w   lamp_here
        clr.w   switched
        clr.w   coloured
        move.w  room,d0
        lea     room_lights,a0                  ; what colour the light is, …
        move.w  d0,d1
        lsl.w   #2,d1
        move.l  (a0,d1.w),palette_now
        tst.w   d0
        bne.s   .evening
        tst.w   ended                           ; (it is day on the title, at the end)
        beq.s   .there
        move.l  #palette_day,palette_now
        bra.s   .there
.evening:
        cmp.w   #R_JUNE,d0
        bne.s   .below
        move.w  #1,switched
        move.w  lamp_on,lamp_here
        bra.s   .there
.below: cmp.w   #R_HALL,d0
        blo.s   .there
        cmp.w   #R_OFFICE,d0
        bhs.s   .there
        move.w  #1,switched
        move.w  #1,lamp_here
        tst.w   dark_is                         ; … if there is any
        beq.s   .power
        clr.w   lamp_here
        move.l  #palette_dark,palette_now
        bra.s   .there
.power: cmp.w   #R_QUIET,d0
        bne.s   .there
        tst.w   loud_is                         ; (the blue glass before the yellow lamp)
        beq.s   .there
        move.l  #palette_green,palette_now
.there: lea     shade_off,a0
        tst.w   lamp_here
        beq.s   .off
        lea     shade_on,a0
.off:   move.l  a0,-(sp)
        lea     shade0,a1
        bsr     .all
        move.l  (sp)+,a0
        lea     shade,a1
        bsr     .all
        lea     pic0,a0
        lea     pic,a1
        moveq   #0,d0
        move.w  #SW*2,d1
        move.w  #SW,d2
        move.w  #SH,d3
        bsr     blit
        bsr     wait_blitter
        lea     tile_new,a0
        move.w  #TILES_N-1,d0
.tiles: move.b  #1,(a0)+
        dbf     d0,.tiles
        move.w  #1,p_moved
        clr.l   p_made_of
        clr.w   p_was+4
        move.w  #1,other+(p_moved-who)
        clr.l   other+(p_made_of-who)
        clr.w   other+(p_was+4-who)
        rts
.all:   moveq   #0,d0
        move.w  #SW,d1
        move.w  #SW/2,d2
        move.w  #SH,d3
        bra     blit

; --- Colours -----------------------------------------------------------------------------------------------------------

; The darkness's: for each of the room's 8 levels each of the torch's 24
make_palette:                                   ; (to A0, from the colours at A2; so much of the room's own light, of 256)
        moveq   #7,d4
.level: moveq   #0,d3
.torch: movem.l d4,-(sp)
        lea     torch_colour,a3
        lea     mixed,a4
        moveq   #2,d7
.part:  move.w  (a2)+,d0
        mulu.w  room_share,d0
        lsr.l   #8,d0
        move.w  (a3)+,d1
        mulu.w  d3,d1
        divu.w  #LEVELS-1,d1
        add.w   d1,d0
        move.w  d0,(a4)+
        dbf     d7,.part
        subq.l  #6,a2
        move.w  mixed,d0                        ; too much of it: all three less, so that it keeps its hue
        cmp.w   mixed+2,d0
        bhs.s   .red
        move.w  mixed+2,d0
.red:   cmp.w   mixed+4,d0
        bhs.s   .blue
        move.w  mixed+4,d0
.blue:  cmp.w   #255,d0
        bls.s   .fits
        lea     mixed,a4
        moveq   #2,d7
.less:  move.w  (a4),d1
        mulu.w  #255,d1
        divu.w  d0,d1
        move.w  d1,(a4)+
        dbf     d7,.less
.fits:  ; what passes of the picture: between the least of the three and the most; the rest a haze of the light's colour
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
        moveq   #0,d5
        move.b  d7,d5
        bsr.s   .haze
        move.w  d1,d0
        bsr.s   .haze
        move.w  d2,d0
        bsr.s   .haze
        move.l  d5,(a0)+
        movem.l (sp)+,d4
        addq.w  #1,d3
        cmp.w   #LEVELS,d3
        bne     .torch
        addq.l  #6,a2
        dbf     d4,.level
        rts
; (part D0 more than D4: in the haze, over its cover D7 → one more byte of D5)
.haze:  sub.w   d4,d0
        bpl.s   .has
        moveq   #0,d0
.has:   mulu.w  #115,d0
        tst.w   d7
        beq.s   .none
        divu.w  d7,d0
        cmp.w   #255,d0
        bls.s   .ok
        move.w  #255,d0
        bra.s   .ok
.none:  moveq   #0,d0
.ok:    lsl.l   #8,d5
        move.b  d0,d5
        rts

; The sprites' colours: the warm glow's, the small lamps', the words'
fixed_colours:
        lea     VID+VID_PALETTE,a0
        move.w  #255,d0
.none:  clr.l   (a0)+
        dbf     d0,.none
        lea     VID+VID_PALETTE+(C_GLOW*4),a0
        moveq   #0,d0
.glow:  move.w  d0,d1
        mulu.w  #9,d1
        swap    d1
        lsl.l   #8,d1
        or.l    #$00FFE6B4,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #16,d0
        bne.s   .glow
        lea     bulb_colours,a1
        moveq   #4,d2
.bulb:  move.l  (a1)+,d3
        moveq   #1,d0
.step:  move.w  d0,d1
        mulu.w  #30,d1
        swap    d1
        lsl.l   #8,d1
        or.l    d3,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #8,d0
        bne.s   .step
        dbf     d2,.bulb
        move.l  #$FFB88048,VID+VID_PALETTE+(255*4)
        lea     VID+VID_PALETTE+(C_DUST*4),a0
        move.l  #$B0FFF4D8,(a0)+
        move.l  #$E8080610,(a0)+                ; the words' edge
        move.l  #$FFFFD860,(a0)+                ; June's
        move.l  #$FFE6E0D2,(a0)+                ; names
        move.l  #$D0F0ECE0,(a0)+                ; the pointer
        move.l  #$FF9CE0D0,(a0)+                ; Mara's
        move.l  #$FFF0E8CC,(a0)+                ; what is in the pocket
        move.l  #$FFC83028,(a0)+
        move.l  #$FF44904C,(a0)+
        move.l  #$FF3E5A90,(a0)+
        rts

; Each frame: the darkness's colours, all the darker as the room comes and goes
colours:
        move.w  fading,d0
        beq.s   .full
        move.w  clock,d1
        and.w   #1,d1
        bne.s   .same
        add.w   d0,fade
        move.w  fade,d2
        beq.s   .there
        cmp.w   #16,d2
        blt.s   .dark
        move.w  #16,fade
        moveq   #16,d2
        bra.s   .dark
.there: clr.w   fading
        bra.s   .dark
.same:  rts
.full:  move.w  dim,d2                          ; (darker round a drawing)
        cmp.w   dim_was,d2
        bne.s   .dims
        tst.w   coloured
        bne.s   .same
.dims:  move.w  #1,coloured
        move.w  d2,dim_was
.dark:  move.l  palette_now,a0
        lea     VID+VID_PALETTE+4,a1
        moveq   #16,d3
        sub.w   d2,d3
        move.w  #(LEVELS*8)-1,d7
.one:   move.b  (a0)+,d0                        ; its cover: up to all
        and.w   #255,d0
        move.w  d0,d4                           ; (its haze is as much less, whatever covers now)
        mulu.w  d3,d4
        move.w  #255,d1
        sub.w   d0,d1
        mulu.w  d2,d1
        lsr.w   #4,d1
        add.w   d1,d0
        move.w  d0,d5
        bne.s   .covers
        moveq   #1,d5
.covers: moveq  #2,d6
.part:  lsl.l   #8,d0
        moveq   #0,d1
        move.b  (a0)+,d1
        mulu.w  d4,d1
        lsr.l   #4,d1
        divu.w  d5,d1
        move.b  d1,d0
        dbf     d6,.part
        move.l  d0,(a1)+
        dbf     d7,.one
        moveq   #0,d0                           ; and what shines by itself
        tst.w   dim
        bne.s   .shines
        move.w  d2,d0
        lsl.w   #4,d0
        cmp.w   #255,d0
        bls.s   .shines
        move.w  #255,d0
.shines: ror.l  #8,d0
        and.l   #$FF000000,d0
        move.l  d0,VID+VID_PALETTE+(AS_IT_IS*4)
        rts

; --- Sprites: the beam in the air, dust in it, the small lamps, the pointer ------------------------------------------------

; The small lamps' soft lights: 16 x 16, for each of the five colours
make_bulbs:
        lea     bulb_images,a0
        moveq   #0,d5
.colour: moveq  #-8,d1
.row:   moveq   #-8,d0
.px:    move.w  d0,d2                           ; how far from the middle, doubled and one
        add.w   d2,d2
        addq.w  #1,d2
        muls.w  d2,d2
        move.w  d1,d3
        add.w   d3,d3
        addq.w  #1,d3
        muls.w  d3,d3
        add.w   d3,d2
        moveq   #0,d4
        cmp.w   #220,d2
        bge.s   .set
        move.w  #220,d4
        sub.w   d2,d4
        mulu.w  d4,d4
        divu.w  #7000,d4                        ; 0 – 6
        cmp.w   #6,d4
        bls.s   .fits
        moveq   #6,d4
.fits:  add.w   #C_BULB,d4
        add.w   d5,d4
.set:   move.b  d4,(a0)+
        addq.w  #1,d0
        cmp.w   #8,d0
        bne.s   .px
        addq.w  #1,d1
        cmp.w   #8,d1
        bne.s   .row
        addq.w  #7,d5
        cmp.w   #35,d5
        bne.s   .colour
        lea     bulb_images,a1                  ; and one that is dark
        move.w  #255,d0
.dark:  tst.b   (a1)+
        sne     d1
        and.b   #C_INK,d1
        move.b  d1,(a0)+
        dbf     d0,.dark
        rts

sprites:
        lea     VID+VID_SPRITE,a0
        move.w  fade,d0
        or.w    showing,d0
        beq.s   .on
        move.w  #SPR_WORDS-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        bsr     speech
        bra     pointer
.on:    ; where the torch's glass is on the screen
        fmove.s hand+4,fp0
        fadd.s  #760.0,fp0
        fmove.s hand+8,fp1
        fsub.s  #230.0,fp1
        fmove.x fp0,fp2
        fmul.s  #0.984411,fp2
        fmove.x fp1,fp3
        fmul.s  #0.175881,fp3
        fsub.x  fp3,fp2                         ; how far
        fmul.s  #0.175881,fp0
        fmul.s  #0.984411,fp1
        fadd.x  fp1,fp0                         ; up
        fmove.s #912.0,fp3
        fdiv.x  fp2,fp3
        fmul.x  fp3,fp0
        fneg.x  fp0,fp0
        fadd.s  #180.0,fp0
        fmove.s hand,fp1
        fsub.s  #300.0,fp1
        fmul.x  fp3,fp1
        fadd.s  #320.0,fp1
        fmove.s fp1,glass_x
        fmove.s fp0,glass_y
        ; the beam: from there to the pointer, as long and as wide as that
        fmove.w ptr_x,fp2
        fsub.x  fp1,fp2
        fmove.w ptr_y,fp3
        fsub.x  fp0,fp3
        fmove.x fp2,fp4
        fmul.x  fp2,fp4
        fmove.x fp3,fp5
        fmul.x  fp3,fp5
        fadd.x  fp5,fp4
        fsqrt.x fp4,fp4
        fadd.s  #1.0,fp4
        fmove.s fp4,beam_long
        fmove.x fp2,fp5                         ; its middle
        fmul.s  #0.5,fp5
        fadd.x  fp1,fp5
        fsub.s  #32.0,fp5
        fmul.s  #65536.0,fp5
        fmove.l fp5,d0
        move.l  d0,SPR_X(a0)
        fmove.x fp3,fp5
        fmul.s  #0.5,fp5
        fadd.x  fp0,fp5
        fsub.s  #32.0,fp5
        fmul.s  #65536.0,fp5
        fmove.l fp5,d0
        move.l  d0,SPR_Y(a0)
        fmove.x fp4,fp5
        fmul.s  #1024.0,fp5
        fmove.l fp5,d0
        move.l  d0,SPR_SCALEX(a0)
        fmove.s beam_size,fp5
        fmul.s  #2300.0,fp5
        fmove.l fp5,d0
        move.l  d0,SPR_SCALEY(a0)
        fmove.x fp2,fp0                         ; its angle: by how far right, and down
        fmove.x fp3,fp1
        bsr     angle
        move.w  d0,SPR_ANGLE(a0)
        move.l  #beam,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.w  #96,d0
        tst.w   lamp_here
        beq.s   .thin
        move.w  #150,d0
.thin:  move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bsr     halo
        bra     sprites_on
; What comes back from where the torch shines: a wide soft light. A0 = its sprite → the next
halo:   move.w  ptr_x,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  ptr_y,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        move.l  #$70000,SPR_SCALEX(a0)
        move.l  #$58000,SPR_SCALEY(a0)
        move.w  #196,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        rts
sprites_on:
        ; a warm light round what shines most here: x, y, how large (8.8), how clear, and if it is a fire
        clr.w   SPR_CTRL(a0)
        move.w  room,d0
        mulu.w  #12,d0
        lea     glows,a1
        add.w   d0,a1
        tst.w   (a1)
        beq     .nolamp
        tst.w   switched
        beq.s   .lamp
        tst.w   lamp_here
        beq     .nolamp
        cmp.w   #R_QUIET,room                   ; (it is not warm when it is green)
        bne.s   .lamp
        tst.w   loud_is
        bne     .nolamp
.lamp:  move.w  (a1)+,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  (a1)+,d0
        sub.w   #32,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.l  #glow,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #64,SPR_H(a0)
        moveq   #0,d0
        move.w  (a1)+,d0
        lsl.l   #8,d0
        move.l  d0,SPR_SCALEX(a0)
        moveq   #0,d0
        move.w  (a1)+,d0
        lsl.l   #8,d0
        move.l  d0,SPR_SCALEY(a0)
        move.w  (a1)+,d1
        tst.w   (a1)
        beq.s   .steady
        move.w  clock,d0                        ; (two waves that never meet)
        lsr.w   #1,d0
        and.w   #63,d0
        lea     sines,a2
        move.b  (a2,d0.w),d0
        ext.w   d0
        asr.w   #3,d0
        add.w   d0,d1
        move.w  clock,d0
        mulu.w  #5,d0
        lsr.w   #2,d0
        and.w   #63,d0
        move.b  (a2,d0.w),d0
        ext.w   d0
        asr.w   #3,d0
        add.w   d0,d1
.steady: move.w d1,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.nolamp: lea    VID_SPRITE_SIZE(a0),a0
        clr.w   SPR_CTRL(a0)
        cmp.w   #R_JUNE,room
        beq.s   .hers
        tst.w   flash                           ; in the corridor: the lamp that was pressed
        beq     .open
        subq.w  #1,flash
        move.w  flash_key,d0
        muls.w  #1243,d0                        ; (12.43 pixels from one to the next)
        divs.w  #100,d0
        add.w   #429-8,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.l  #((136-8)<<16),SPR_Y(a0)
        move.w  #16,SPR_W(a0)
        move.w  #16,SPR_H(a0)
        move.w  flash_key,d0
        lea     key_colours,a1
        move.w  (a1,d0.w*2),d0
        lsl.w   #8,d0
        ext.l   d0
        add.l   #bulb_images,d0
        move.l  d0,SPR_IMAGE(a0)
        move.l  #$38000,d0
        move.w  flash,d1
        mulu.w  #8,d1
        neg.w   d1
        add.w   #230,d1
        bra     .blue
.hers:  tst.w   door_is                         ; June's door's pane (it is not seen when the door is open)
        beq.s   .pane
        cmp.w   #3,door_is
        bne     .open
.pane:  move.l  #((549-8)<<16),SPR_X(a0)
        move.l  #((93-8)<<16),SPR_Y(a0)
        move.w  #16,SPR_W(a0)
        move.w  #16,SPR_H(a0)
        move.l  #bulb_images+(3*256),SPR_IMAGE(a0)
        move.l  #$48000,d0
        move.w  #170,d1
        tst.w   pane_dark                       ; somebody stands before it
        beq.s   .blue
        move.l  #bulb_images+(5*256),SPR_IMAGE(a0)
        move.l  #$1C000,d0
        addq.w  #5,pane_dark
        cmp.w   #200,pane_dark
        blo.s   .darker
        move.w  #200,pane_dark
.darker: move.w #255,d1
        sub.w   pane_dark,d1
.blue:  move.l  d0,SPR_SCALEX(a0)
        move.l  d0,SPR_SCALEY(a0)
        move.w  d1,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.open:  lea     VID_SPRITE_SIZE(a0),a0
        ; the small lamps: each comes and goes a little
        move.l  room_bulbs,a1
        moveq   #0,d7
.bulb:  move.w  (a1)+,d0
        bmi.s   .bulbs
        subq.w  #8,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  (a1)+,d0
        subq.w  #8,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        move.w  (a1)+,d0
        lsl.w   #8,d0
        ext.l   d0
        add.l   #bulb_images,d0
        move.l  d0,SPR_IMAGE(a0)
        move.w  #16,SPR_W(a0)
        move.w  #16,SPR_H(a0)
        move.l  #$14000,SPR_SCALEX(a0)
        move.l  #$14000,SPR_SCALEY(a0)
        move.w  d7,d0
        mulu.w  #23,d0
        move.w  clock,d1
        lsr.w   #2,d1
        add.w   d1,d0
        and.w   #63,d0
        lea     sines,a2
        move.b  (a2,d0.w),d0
        ext.w   d0
        asr.w   #2,d0
        add.w   #96,d0
        move.w  d0,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        bra.s   .bulb
.bulbs: ; dust, that is seen only in the beam
        lea     VID+VID_SPRITE+(SPR_DUST*VID_SPRITE_SIZE),a0
        lea     motes,a1
        moveq   #DUST-1,d7
.mote:  tst.w   8(a1)                           ; a new one somewhere along it, for a while
        bgt     .floats
        bsr     random
        move.l  d0,d3
        and.w   #127,d0
        add.w   #60,d0
        move.w  d0,8(a1)
        lsr.l   #8,d3
        moveq   #0,d0
        move.b  d3,d0                           ; how far along: 0 – 255
        fmove.w d0,fp4
        fmul.s  #0.0037,fp4
        fmove.x fp4,fp0
        fmul.x  fp2,fp0
        fadd.s  glass_x,fp0
        fmove.x fp4,fp1
        fmul.x  fp3,fp1
        fadd.s  glass_y,fp1
        lsr.l   #8,d3
        moveq   #0,d0
        move.b  d3,d0
        sub.w   #128,d0
        fmove.w d0,fp5
        fmul.x  fp4,fp5
        fmul.s  #0.30,fp5
        fadd.x  fp5,fp1
        fmove.l fp0,d0
        move.w  d0,(a1)
        clr.w   2(a1)
        fmove.l fp1,d0
        move.w  d0,4(a1)
        clr.w   6(a1)
        move.b  d3,d0
        ext.w   d0
        muls.w  #60,d0
        move.l  d0,10(a1)
.floats: subq.w #1,8(a1)
        move.l  10(a1),d0
        add.l   d0,(a1)
        sub.l   #$0A00,4(a1)
        move.l  (a1),SPR_X(a0)
        move.l  4(a1),SPR_Y(a0)
        move.l  #mote,SPR_IMAGE(a0)
        move.w  #1,SPR_W(a0)
        move.w  #1,SPR_H(a0)
        ; how near the beam's middle it is now: across it, against how wide it is there
        fmove.w (a1),fp0
        fsub.s  glass_x,fp0
        fmove.w 4(a1),fp1
        fsub.s  glass_y,fp1
        fmove.x fp0,fp4                         ; along
        fmul.x  fp2,fp4
        fmove.x fp1,fp5
        fmul.x  fp3,fp5
        fadd.x  fp5,fp4
        fdiv.s  beam_long,fp4
        fmul.x  fp3,fp0                         ; across
        fmul.x  fp2,fp1
        fsub.x  fp1,fp0
        fdiv.s  beam_long,fp0
        fabs.x  fp0,fp0
        fmul.s  #0.26,fp4
        fadd.s  #3.0,fp4
        fsub.x  fp0,fp4
        fmul.s  #14.0,fp4
        fmove.l fp4,d0
        clr.w   SPR_CTRL(a0)
        tst.l   d0
        ble.s   .unseen
        cmp.l   #150,d0
        ble.s   .faint
        move.l  #150,d0
.faint: move.w  8(a1),d1                        ; (and it comes and goes)
        cmp.w   #30,d1
        bhs.s   .old
        mulu.w  d1,d0
        divu.w  #30,d0
.old:   move.w  #255,d1
        sub.w   d0,d1
        move.w  d1,SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.unseen: lea    16(a1),a1
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d7,.mote
        bsr     speech
        bra     pointer

; Her pocket, when there is something in it, with that sticking up out of it; and what is in her hand, at the pointer
ITEM_X          equ     12
ITEM_WIDE       equ     54
ITEM_Y          equ     268
POCKET_Y        equ     304
pockets:
        lea     VID+VID_SPRITE+(SPR_ITEMS*VID_SPRITE_SIZE),a0
        lea     pocket,a1
        moveq   #0,d7
        moveq   #0,d6                           ; (is there anything?)
        tst.w   pocket_new
        beq.s   .item
        subq.w  #1,pocket_new
.item:  clr.w   SPR_CTRL(a0)
        move.w  (a1)+,d0
        beq     .none
        moveq   #1,d6
        cmp.w   held,d0
        beq     .none
        move.w  fade,d1
        or.w    showing,d1
        bne     .none
        move.w  d7,d1
        mulu.w  #ITEM_WIDE,d1
        add.w   #ITEM_X+12,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a0)
        move.w  #ITEM_Y+14,d1
        cmp.w   pointed,d0                      ; it comes up when it is pointed at, and when it is new
        beq.s   .up
        tst.w   pocket_new
        beq.s   .down
.up:    sub.w   #12,d1
.down:  swap    d1
        clr.w   d1
        move.l  SPR_Y(a0),d2                    ; (softly)
        sub.l   d2,d1
        asr.l   #2,d1
        add.l   d2,d1
        move.l  d1,SPR_Y(a0)
        bsr     .image
        move.l  #$20000,SPR_SCALEX(a0)
        move.l  #$20000,SPR_SCALEY(a0)
.none:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #POCKET_N,d7
        bne     .item
        moveq   #0,d7                           ; the pockets themselves: the other when there is something in it
.bib:   clr.w   SPR_CTRL(a0)
        lea     pocket,a1
        move.w  d7,d0
        lsl.w   #2,d0
        add.w   d0,a1
        move.w  (a1),d6
        or.w    2(a1),d6
        beq.s   .bare
        move.w  fade,d1
        or.w    showing,d1
        bne.s   .bare
        move.w  d7,d1
        mulu.w  #ITEM_WIDE*2,d1
        add.w   #4+32,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a0)
        move.l  #((POCKET_Y+16)<<16),SPR_Y(a0)
        move.l  #pocket_images,SPR_IMAGE(a0)
        move.w  #64,SPR_W(a0)
        move.w  #32,SPR_H(a0)
        move.l  #$1B800,SPR_SCALEX(a0)
        move.l  #$20000,SPR_SCALEY(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
.bare:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d7
        cmp.w   #POCKET_N/2,d7
        bne     .bib
.hand:  clr.w   SPR_CTRL(a0)
        move.w  held,d0
        beq.s   .free
        move.w  ptr_x,d1
        addq.w  #6,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a0)
        move.w  ptr_y,d1
        addq.w  #6,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        bsr.s   .image
.free:  rts
.image: sub.w   #ITEMS,d0
        mulu.w  #24*28,d0
        add.l   #pocket_images+(64*32),d0
        move.l  d0,SPR_IMAGE(a0)
        move.w  #24,SPR_W(a0)
        move.w  #28,SPR_H(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        rts

; The pointer: a small ring, yellow round what can be pointed at
pointer:
        lea     VID+VID_SPRITE+(SPR_POINTER*VID_SPRITE_SIZE),a0
        move.w  ptr_x,d0
        subq.w  #5,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a0)
        move.w  ptr_y,d0
        subq.w  #5,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a0)
        lea     ring1,a1
        tst.w   pointed
        beq.s   .plain
        lea     ring2,a1
.plain: move.l  a1,SPR_IMAGE(a0)
        move.w  #11,SPR_W(a0)
        move.w  #11,SPR_H(a0)
        clr.w   SPR_ALPHA(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        rts

; FP0 right, FP1 down → D0 = the angle, clockwise, 65536 a turn. Changes FP6, FP7
angle:  fmove.s fp0,save_fp
        fmove.s fp1,save_fp+4
        fabs.x  fp0,fp6
        fabs.x  fp1,fp7
        fadd.s  #0.001,fp6
        fcmp.x  fp7,fp6
        fblt    .steep
        fdiv.x  fp0,fp1                         ; (within an eighth of level)
        fatan.x fp1,fp1
        fmul.s  #10430.378,fp1
        fmove.l fp1,d0
        fmove.s save_fp,fp0
        fmove.s save_fp+4,fp1
        ftst.x  fp0
        fbge    .done
        add.w   #$8000,d0
.done:  rts
.steep: fdiv.x  fp1,fp0
        fatan.x fp0,fp0
        fmul.s  #-10430.378,fp0
        fmove.l fp0,d0
        add.w   #$4000,d0
        fmove.s save_fp,fp0
        fmove.s save_fp+4,fp1
        ftst.x  fp1
        fbge    .done
        add.w   #$8000,d0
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

; --- Words ------------------------------------------------------------------------------------------------------------------

; June says the next of thing D7's lines of the kind A2; D6 = which count of them (0 look, 1 use, 2 the rest)
say_thing:
        bsr     thing_at
        lea     TH_NAME(a1),a1
        move.w  d7,d0                           ; (each room's things by themselves, and what is in the pocket)
        cmp.w   #ITEMS,d7
        bhs.s   .item
        move.w  room,d1
        addq.w  #1,d1
        lsl.w   #4,d1
        add.w   d1,d0
.item:  mulu.w  #3,d0
        add.w   d6,d0
        lea     said,a0
        add.w   d0,a0
        moveq   #0,d0
        move.b  (a0),d0
        addq.b  #1,(a0)
; … or she says line D0 (round and round) of the kind A2 under [A1]
say_line:
        clr.w   speaker
        bsr     find_line                       ; → A0 = the words, or 0
        move.l  a0,d0
        beq.s   .none
        bra     say
.none:  rts

; Line D0 of the kind A2 under [A1] of the script → A0 = its words (to the end of the line), or 0
find_line:
        movem.l d1-d5/a3-a4,-(sp)
        bsr     find_section
        move.l  a0,d1
        beq     .no
        move.l  a0,a3                           ; how many there are of that kind
        moveq   #0,d2
        moveq   #-1,d3
        bsr     .count
        tst.w   d2
        beq     .no
        and.l   #$FFFF,d0
        divu.w  d2,d0
        swap    d0
        move.w  d0,d3                           ; and that one
        move.l  a3,a0
        moveq   #0,d2
        bsr     .count
        move.l  a4,a0
        bra     .out
.no:    sub.l   a0,a0
.out:   movem.l (sp)+,d1-d5/a3-a4
        rts
; (through the lines from A0 to the next section: D2 counts those of the kind; stops at number D3 with A4 = its words)
.count: bsr     .at_line
        move.b  (a0),d1
        beq.s   .counted
        cmp.b   #'[',d1
        beq.s   .counted
        move.l  a0,a4
        move.l  a2,-(sp)
.kind:  move.b  (a2)+,d1
        beq.s   .is
        cmp.b   (a4)+,d1
        beq.s   .kind
        move.l  (sp)+,a2
        bra.s   .other
.is:    move.l  (sp)+,a2
        bsr     .spaces
        cmp.b   #'=',(a4)
        bne.s   .other
        addq.l  #1,a4
        bsr     .spaces
        cmp.w   d3,d2
        beq.s   .counted
        addq.w  #1,d2
.other: bsr     .to_end
        bra.s   .count
.counted: rts
.spaces: cmp.b  #' ',(a4)
        beq.s   .space
        cmp.b   #9,(a4)
        bne.s   .word
.space: addq.l  #1,a4
        bra.s   .spaces
.word:  rts
.at_line: cmp.b #' ',(a0)                       ; past what is empty, and the comments
        beq.s   .blank
        cmp.b   #9,(a0)
        beq.s   .blank
        cmp.b   #10,(a0)
        beq.s   .blank
        cmp.b   #13,(a0)
        beq.s   .blank
        cmp.b   #'#',(a0)
        bne.s   .word
        bsr.s   .to_end
        bra.s   .at_line
.blank: addq.l  #1,a0
        bra.s   .at_line
.to_end: move.b (a0),d1
        beq.s   .ended
        addq.l  #1,a0
        cmp.b   #10,d1
        bne.s   .to_end
.ended: rts

; The speaker says the words at A0, to the end of their line: in rows over their head, for as long as it takes to read them
ROW_MOST        equ     36                      ; letters in a row
say:    movem.l d0-d7/a0-a5,-(sp)
        lea     speech_rows,a1                  ; into rows: each ends at a space
        moveq   #0,d5                           ; how many rows
        moveq   #0,d6                           ; how many letters
.row:   cmp.b   #' ',(a0)
        bne.s   .begins
        addq.l  #1,a0
        bra.s   .row
.begins: move.b (a0),d0
        beq.s   .all
        cmp.b   #10,d0
        beq.s   .all
        cmp.b   #13,d0
        beq.s   .all
        move.l  a1,a2                           ; A2: the row's place, A3: its last space there, A4: and in the words
        sub.l   a3,a3
        moveq   #0,d4
.letter: move.b (a0),d0
        beq.s   .ends
        cmp.b   #10,d0
        beq.s   .ends
        cmp.b   #13,d0
        beq.s   .ends
        cmp.b   #' ',d0
        bne.s   .in
        move.l  a2,a3
        move.l  a0,a4
.in:    move.b  d0,(a2)+
        addq.l  #1,a0
        and.b   #$C0,d0                         ; (the rest of a letter from outside ASCII is none more)
        cmp.b   #$80,d0
        beq.s   .letter
        addq.w  #1,d4
        cmp.w   #ROW_MOST,d4
        bls.s   .letter
        move.l  a3,d0                           ; too long: back to its last space
        beq.s   .ends
        move.l  a3,a2
        move.l  a4,a0
.ends:  clr.b   (a2)
        add.w   d4,d6
        lea     ROW_BYTES(a1),a1
        addq.w  #1,d5
        cmp.w   #ROWS_MOST,d5
        blo.s   .row
.all:   move.w  d5,speech_n
        move.w  speaker,d0                      ; (Sixten's are his, and all the others' their own)
        cmp.w   #1,d0
        bne.s   .whose
        cmp.w   #R_GATE,room
        bne.s   .whose
        moveq   #0,d0
.whose: lea     voice_colours,a1
        move.l  (a1,d0.w*4),VID+VID_PALETTE+(C_MARA*4)
        move.w  d6,d0                           ; four frames a letter and a little more
        lsl.w   #2,d0
        add.w   #70,d0
        move.w  d0,speech_time
        clr.w   speech_age
        ; each row as sprites
        move.l  #VID+VID_SPRITE+(SPR_WORDS*VID_SPRITE_SIZE),word_next
        move.l  #word_images,word_image
        lea     speech_rows,a4
        lea     speech_wide,a5
        moveq   #0,d7
.draw:  cmp.w   speech_n,d7
        bhs.s   .drawn
        move.l  a4,a0
        move.w  #C_JUNE,d3
        tst.w   speaker
        beq.s   .hers
        move.w  #C_MARA,d3
.hers:
        bsr     words
        move.w  d0,(a5)+
        lea     ROW_BYTES(a4),a4
        addq.w  #1,d7
        bra.s   .draw
.drawn: move.l  word_next,a0
.rest:  cmp.l   #VID+VID_SPRITE+(SPR_LABEL*VID_SPRITE_SIZE),a0
        bhs.s   .done
        clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        bra.s   .rest
.done:  move.w  #1,p_moved
        movem.l (sp)+,d0-d7/a0-a5
        rts

hush:   clr.w   speech_time
        lea     VID+VID_SPRITE+(SPR_WORDS*VID_SPRITE_SIZE),a0
        moveq   #WORDS_N-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        rts

; Each frame: her words where she is, till they are over
speech: tst.w   speech_time
        beq     .done
        addq.w  #1,speech_age
        subq.w  #1,speech_time
        beq     hush
        move.w  #SW/2,d6                        ; over their head; or under a drawing
        move.w  #PAPER_Y+PAPER_H+8,d5
        tst.w   showing
        bne.s   .under
        tst.w   speaker
        beq.s   .june
        cmp.w   #1,speaker
        beq.s   .somebody
        bsr     from_where
        bra.s   .under
.somebody: tst.w other+(p_here-who)
        beq.s   .june
        bsr     swap_who
        bsr.s   .over
        bsr     swap_who
        bra.s   .under
.june:  bsr.s   .over
.under: move.w  speech_n,d0
        mulu.w  #ROW_HIGH,d0
        tst.w   showing
        beq.s   .above
        moveq   #0,d0
.above:
        sub.w   d0,d5
        cmp.w   #4,d5
        bge.s   .fits
        moveq   #4,d5
.fits:  lea     VID+VID_SPRITE+(SPR_WORDS*VID_SPRITE_SIZE),a0
        lea     speech_wide,a1
        moveq   #0,d7
.row:   cmp.w   speech_n,d7
        bhs.s   .done
        move.w  (a1)+,d2                        ; its middle over them, but all of it on the screen
        move.w  d6,d0
        move.w  d2,d1
        lsr.w   #1,d1
        sub.w   d1,d0
        cmp.w   #8,d0
        bge.s   .left
        moveq   #8,d0
.left:  move.w  d0,d1
        add.w   d2,d1
        cmp.w   #SW-8,d1
        ble.s   .place
        move.w  #SW-8,d0
        sub.w   d2,d0
.place: bsr     place_words
        add.w   #ROW_HIGH,d5
        addq.w  #1,d7
        bra.s   .row
.done:  rts
; (→ D6, D5 = over their head)
.over:  fmove.s june_far,fp0
        fmove.s #912.0,fp1
        fdiv.x  fp0,fp1
        move.l  p_file,a0
        fmul.l  PF_TALL(a0),fp1
        fmove.l fp1,d0
        move.w  feet_y,d5
        sub.w   d0,d5
        move.w  feet_x,d6
        rts

; → D6, D5 = where a voice is heard from: Tomas's tape, or his back; the hatch in number four, the one who stands there, or
; the big door; the radio; the horn on the wall
from_where:
        move.w  speaker,d0
        move.w  #322,d6
        move.w  #100,d5                         ; (over Mara, too)
        cmp.w   #2,d0
        bne.s   .four
        cmp.w   #R_WORKSHOP,room
        bne.s   .is
        move.w  #232,d6
        move.w  #118,d5
        rts
.four:  cmp.w   #3,d0
        bne.s   .valley
        move.w  #112,d6
        move.w  #80,d5
        cmp.w   #R_CORRIDOR,room
        beq.s   .is
        move.w  #331,d6
        move.w  #138,d5
        cmp.w   #2,four_is
        blo.s   .is
        move.w  #92,d5
        rts
.valley: cmp.w  #4,d0
        bne.s   .horn
        move.w  #462,d6
        move.w  #102,d5
        rts
.horn:  move.w  #273,d6
        move.w  speech_n,d5                     ; (under it)
        mulu.w  #ROW_HIGH,d5
        add.w   #42,d5
.is:    rts

; The sprites from A0 on, for words D2 pixels wide, put at D0, D5 → A0 = the next
place_words:
        move.w  d2,d3
        add.w   #32,d0                          ; (twice the size, from their middle)
.one:   move.w  d0,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a0)
        move.w  d5,d1
        addq.w  #7,d1
        swap    d1
        clr.w   d1
        move.l  d1,SPR_Y(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        add.w   #128,d0
        sub.w   #128,d3
        bgt.s   .one
        rts

; The name of what is pointed at, below in the middle
show_label:
        lea     VID+VID_SPRITE+(SPR_LABEL*VID_SPRITE_SIZE),a0
        moveq   #LABEL_N-1,d0
.off:   clr.w   SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        lea     label_row,a4
        move.w  held,d7
        beq.s   .one
        bsr.s   .name
        move.w  pointed,d7
        beq.s   .ready
        cmp.w   held,d7
        beq.s   .ready
        move.b  #' ',(a4)+
        move.b  #'>',(a4)+
        move.b  #' ',(a4)+
.one:   move.w  pointed,d7
        beq.s   .ready
        bsr.s   .name
.ready: clr.b   (a4)
        tst.b   label_row
        beq.s   .none
        bra.s   show_row
.none:  rts
; (the name of thing D7 to A4)
.name:  bsr     thing_at
        lea     TH_NAME(a1),a1
        lea     key_name,a2
        moveq   #0,d0
        bsr     find_line
        move.l  a0,d0
        beq.s   .none
        moveq   #40,d1
.copy:  move.b  (a0)+,d0
        beq.s   .none
        cmp.b   #10,d0
        beq.s   .none
        cmp.b   #13,d0
        beq.s   .none
        move.b  d0,(a4)+
        dbf     d1,.copy
        rts
; The words at A0, to the end of their line, there
label:  lea     label_row,a4
        moveq   #ROW_BYTES-2,d1
.copy:  move.b  (a0)+,d0
        beq.s   .copied
        cmp.b   #10,d0
        beq.s   .copied
        cmp.b   #13,d0
        beq.s   .copied
        move.b  d0,(a4)+
        dbf     d1,.copy
.copied: clr.b  (a4)
show_row:
        move.l  #VID+VID_SPRITE+(SPR_LABEL*VID_SPRITE_SIZE),word_next
        move.l  #label_images,word_image
        lea     label_row,a0
        move.w  #C_NAME,d3
        bsr     words
        move.w  d0,d2
        lsr.w   #1,d0
        neg.w   d0
        add.w   #SW/2,d0
        lea     pocket,a0                       ; (to the right of her pockets, if there are many)
        moveq   #12,d1
        moveq   #(POCKET_N/2)-1,d5
.pocket: tst.w  (a0)
        beq.s   .bare
        add.w   #ITEM_WIDE*2,d1
        addq.l  #4,a0
        dbf     d5,.pocket
.bare:  tst.w   title
        bne.s   .there
        cmp.w   d1,d0
        bge.s   .there
        move.w  d1,d0
        add.w   d2,d1
        cmp.w   #SW-8,d1
        ble.s   .there
        move.w  #SW-8,d0
        sub.w   d2,d0
.there: move.w  #330,d5
        lea     VID+VID_SPRITE+(SPR_LABEL*VID_SPRITE_SIZE),a0
        bra     place_words

; Text A0 in colour D3 with a dark edge, twice the size of the ROM's letters, as sprites from word_next on (64 pixels
; each), not yet placed → D0 = how wide it is on the screen
words:  movem.l d1-d7/a0-a4,-(sp)
        move.w  d3,-(sp)
        move.l  a0,-(sp)
        lea     canvas,a0
        move.w  #(256*14/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        lea     canvas,a0
        move.l  #256,d1
        move.l  #256,d2
        moveq   #14,d3
        rom     ROM_GFXCANVAS
        lea     edge,a3                         ; its edge first: all round, and then the words
.edge:  move.w  (a3)+,d1
        bmi.s   .inked
        move.w  (a3)+,d2
        ext.l   d1
        ext.l   d2
        move.l  (sp),a0
        moveq   #0,d3
        move.b  #C_INK,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .edge
.inked: move.l  (sp)+,a0
        moveq   #0,d3
        move.w  (sp)+,d3
        moveq   #1,d1
        moveq   #2,d2
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.w  #255,d6                         ; how wide it is
.column: lea    canvas,a0
        add.w   d6,a0
        moveq   #13,d0
.look:  tst.b   (a0)
        bne.s   .wide
        lea     256(a0),a0
        dbf     d0,.look
        dbf     d6,.column
.wide:  addq.w  #1,d6
        move.w  d6,d5
        lea     canvas,a2
.piece: move.l  word_next,a0
        move.l  word_image,a1
        move.l  a1,SPR_IMAGE(a0)
        move.l  a2,a3
        moveq   #13,d0
.row:   moveq   #15,d7
.four:  move.l  (a3)+,(a1)+
        dbf     d7,.four
        lea     256-64(a3),a3
        dbf     d0,.row
        move.l  a1,word_image
        clr.w   SPR_ALPHA(a0)
        move.w  #64,SPR_W(a0)
        move.w  #14,SPR_H(a0)
        move.l  #$20000,SPR_SCALEX(a0)
        move.l  #$20000,SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        move.l  #(-200<<16),SPR_Y(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        move.l  a0,word_next
        lea     64(a2),a2
        sub.w   #64,d6
        bgt.s   .piece
        moveq   #0,d0
        move.w  d5,d0
        add.w   d0,d0
        movem.l (sp)+,d1-d7/a0-a4
        rts

; --- Sounds --------------------------------------------------------------------------------------------------------------------

SFX_STEP        equ     0
SFX_CLICK       equ     1
SFX_DOOR        equ     2
SFX_KNOCK       equ     3
SFX_ANSWER      equ     4
SFX_ANSWER4     equ     100                     ; (the fourth knock, that does not always come)
SFX_WHEEL       equ     5
SFX_OPEN        equ     6
SFX_SHUT        equ     7
SFX_WOOD        equ     8
SFX_CRAYON      equ     9
SFX_PAPER       equ     10
SFX_STEAM       equ     11
SFX_NOTE        equ     12
SFX_KEYS        equ     13
SFX_BANG        equ     14                      ; (on the big door, from outside)
SFX_VOICES      equ     15
SFX_VOICE       equ     16
X_WAVE          equ     0                       ; W
X_FRAMES        equ     2                       ; W  how long until it is let go
X_PITCH         equ     4                       ; L  semitones, 16.16
X_SLIDE         equ     8                       ; L  … and what it changes a frame
X_VOLUME        equ     12                      ; L  percent, 16.16
X_ATTACK        equ     16                      ; L  ms
X_DECAY         equ     20                      ; L  ms
X_CUTOFF        equ     24                      ; L  Hz; less than 0: only what is round that pitch
X_ECHO          equ     28                      ; L  percent of the room in it

; One of the five lamps' notes: semitone D0
note:   move.w  d0,note_pitch
        moveq   #SFX_NOTE,d0
; Sound D0, heard from where June is
sfx:    movem.l d0-d2/a0-a2,-(sp)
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
        move.w  feet_x,d1
        sub.w   #SW/2,d1
        muls.w  #11000,d1
        move.l  d1,AUD_PAN(a0)
        moveq   #0,d0
        move.w  X_WAVE(a1),d0
        move.l  d0,AUD_WAVE(a0)
        bsr     random                          ; (never quite the same twice)
        and.l   #$FFFF,d0
        add.l   X_PITCH(a1),d0
        cmp.l   #effects+(SFX_NOTE*32),a1
        bne.s   .noise
        move.w  note_pitch,d0                   ; (this one is in tune)
        swap    d0
        clr.w   d0
.noise: move.l  d0,AUD_PITCH(a0)
        move.l  X_VOLUME(a1),AUD_VOLUME(a0)
        move.l  X_ATTACK(a1),AUD_ATTACK(a0)
        move.l  X_DECAY(a1),AUD_DECAY(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  X_CUTOFF(a1),d0
        bpl.s   .low
        neg.l   d0
        move.l  #FILTER_BAND,AUD_FILTER(a0)
.low:   move.l  d0,AUD_CUTOFF(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #120<<16,AUD_RELEASE(a0)
        move.l  X_ECHO(a1),AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; What hums on level two, as long as there is power: louder in the hall, where it is
HUM_VOICE       equ     31
hum:    moveq   #0,d0
        tst.w   title
        bne.s   .so
        tst.w   dark_is
        bne.s   .so
        move.w  room,d1
        cmp.w   #R_HALL,d1
        blo.s   .so
        moveq   #2,d0
        cmp.w   #R_HALL,d1
        bne.s   .so
        moveq   #5,d0
.so:    move.w  hum_is,d1
        cmp.w   d0,d1
        beq.s   .same
        move.w  d0,hum_is
        lea     AUD+(HUM_VOICE*AUD_VOICE),a0
        tst.w   d0
        bne.s   .hums
        move.l  #CMD_KEYOFF,AUD_CMD(a0)
.same:  rts
.hums:  swap    d0                              ; (percent)
        clr.w   d0
        move.l  d0,AUD_VOLUME(a0)
        tst.w   d1
        bne.s   .same
        clr.l   AUD_PAN(a0)
        move.l  #WAVE_SAWTRI,AUD_WAVE(a0)
        move.l  #43<<16,AUD_PITCH(a0)           ; (the pink lamp's note, three octaves down)
        move.l  #600<<16,AUD_ATTACK(a0)
        move.l  #100<<16,AUD_DECAY(a0)
        move.l  #100<<16,AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        move.l  #FILTER_LOW,AUD_FILTER(a0)
        move.l  #420<<16,AUD_CUTOFF(a0)
        move.l  #30<<16,AUD_REVERB_SEND(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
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
        lea     32(a1),a1
        dbf     d7,.voice
        rts

        data

            even
rooms:      dc.l    title_name,bedroom_name,corridor_name,canteen_name,workshop_name,gate_name
            dc.l    hall_name,cells_name,quiet_name,office_name
; What a room is made of goes where, and how much of it, longs
room_parts: dc.l    room_far,(SW*SH/4),way0,(SW/2*SH/2/4),room_cubes,(SW/2*SH/2/2),room_solid,(CUBES_N/4)
            dc.l    room_list,(LIST_MOST/4),room_things,(SW/4*SH/4/4),room_walk,(WALK_N/4),0
title_name: dc.b    "title.room",0
bedroom_name: dc.b  "bedroom.room",0
corridor_name: dc.b "corridor.room",0
canteen_name: dc.b  "canteen.room",0
workshop_name: dc.b "workshop.room",0
gate_name:  dc.b    "gate.room",0
hall_name:  dc.b    "hall.room",0
cells_name: dc.b    "cells.room",0
quiet_name: dc.b    "quiet.room",0
office_name: dc.b   "office.room",0
sixten_name: dc.b   "sixten.bin",0
save_name:  dc.b    "greenhill.sav",0
name_mara:  dc.b    "mara",0,0,0,0,0,0
name_sixten: dc.b   "sixten",0,0,0,0
june_name:  dc.b    "june.bin",0
mara_name:  dc.b    "mara.bin",0
            even
song:       incbin  "june.n68s"
            even
normals:    incbin  "normals.bin"
torch:      incbin  "torch.bin"
glow:       incbin  "glow.bin"
beam:       incbin  "beam.bin"
pocket_images: incbin "pocket.bin"
mote:       dc.b    C_DUST,0
            even
script_name: dc.b   "script.txt",0
id_start:   dc.b    "start",0
key_say:    dc.b    "say",0
key_end:    dc.b    "end",0
key_go_on:  dc.b    "go on",0
key_no_green: dc.b  "nogreen",0
key_enough: dc.b    "enough",0
key_no_cup: dc.b    "nocup",0
key_tea:    dc.b    "tea",0
id_lock:    dc.b    "lock",0
id_unlock:  dc.b    "unlock",0
id_reach:   dc.b    "she reaches",0
id_tape1:   dc.b    "tape 1",0
id_tape2:   dc.b    "tape 2",0
id_tape3:   dc.b    "tape 3",0
id_deaf1:   dc.b    "sixten deaf 1",0
id_deaf2:   dc.b    "sixten deaf 2",0
id_deaf3:   dc.b    "sixten deaf 3",0
id_aid:     dc.b    "sixten aid",0
id_cold:    dc.b    "sixten cold",0
id_cold2:   dc.b    "sixten cold again",0
id_tea:     dc.b    "sixten tea",0
id_tea_deaf: dc.b   "sixten tea deaf",0
id_hill:    dc.b    "sixten hill",0
id_hill2:   dc.b    "sixten hill again",0
id_sees:    dc.b    "sixten sees",0
id_rests:   dc.b    "sixten rests",0
id_sleeps:  dc.b    "sixten sleeps",0
id_bars:    dc.b    "sixten bars",0
id_bars_deaf: dc.b  "sixten bars deaf",0
id_yellow:  dc.b    "she draws yellow",0
id_blue:    dc.b    "she draws blue",0
id_down:    dc.b    "she goes down",0
key_then:   dc.b    "then",0
key_not_yet: dc.b   "notyet",0
key_shut:   dc.b    "shut",0
key_gone:   dc.b    "gone",0
key_wait:   dc.b    "wait",0
key_shhh:   dc.b    "shhh",0
id_white:   dc.b    "level two",0
id_near:    dc.b    "level two near",0
id_first_cells: dc.b "cells first",0
id_there:   dc.b    "cells there",0
id_hatch:   dc.b    "four first",0
id_four1:   dc.b    "four talk 1",0
id_four2:   dc.b    "four talk 2",0
id_four3:   dc.b    "four talk 3",0
id_four4:   dc.b    "four talk 4",0
id_grass:   dc.b    "four grass",0
id_left:    dc.b    "four left",0
id_needs_key: dc.b  "four key",0
id_to_draw: dc.b    "four draw",0
id_to_wedge: dc.b   "four wedge",0
id_good:    dc.b    "four good",0
id_vent:    dc.b    "vent open",0
id_valve:   dc.b    "radio lit",0
id_call1:   dc.b    "valley first",0
id_call2:   dc.b    "valley 1",0
id_call3:   dc.b    "valley 2",0
id_call4:   dc.b    "valley 3",0
id_first_quiet: dc.b "tomas first",0
id_tomas1:  dc.b    "tomas talk 1",0
id_tomas2:  dc.b    "tomas talk 2",0
id_tomas3:  dc.b    "tomas talk 3",0
id_tomas4:  dc.b    "tomas talk 4",0
id_green:   dc.b    "tomas green",0
id_no_valve: dc.b   "tomas valve",0
id_no_wave: dc.b    "tomas shhh",0
id_calling: dc.b    "tomas hears",0
id_told:    dc.b    "tomas told",0
id_go_after: dc.b   "tomas go",0
id_asks:    dc.b    "tomas asks",0
id_asks_door: dc.b  "tomas door",0
id_asks_again: dc.b "tomas again",0
id_quiet1:  dc.b    "mara quiet 1",0
id_quiet2:  dc.b    "mara quiet 2",0
id_quiet3:  dc.b    "mara quiet 3",0
id_four_minutes: dc.b "mara minutes",0
id_doctors: dc.b    "mara doctors",0
id_open:    dc.b    "mara unlocks",0
id_hale:    dc.b    "hale calls",0
id_shuts:   dc.b    "mara doors",0
id_mara_draw: dc.b  "mara draw",0
id_ours:    dc.b    "she draws ours",0
id_who:     dc.b    "mara who",0
id_back:    dc.b    "mara writes",0
id_wedge:   dc.b    "she wedges",0
id_office:  dc.b    "office first",0
id_do_not:  dc.b    "she takes the fuse",0
id_hummed:  dc.b    "no hum",0
id_not_four: dc.b   "three doors",0
id_torch:   dc.b    "the torch",0
id_dark:    dc.b    "in the dark",0
id_third:   dc.b    "the third night",0
id_three:   dc.b    "three knocks",0
id_waits:   dc.b    "somebody waits",0
id_says_four: dc.b  "she says four",0
id_light:   dc.b    "light round it",0
file_ours:  dc.b    "ours.drawing",0
file_hill1: dc.b    "hill1.drawing",0
file_hill2: dc.b    "hill2.drawing",0
id_title:   dc.b    "title",0
key_name:   dc.b    "name",0
key_look:   dc.b    "look",0
key_use:    dc.b    "use",0
key_on:     dc.b    "on",0
key_off:    dc.b    "off",0
key_answer: dc.b    "answer",0
key_not:    dc.b    "not",0
key_sneak:  dc.b    "sneak",0
key_leave:  dc.b    "leave",0
key_quiet:  dc.b    "quiet",0
key_take:   dc.b    "take",0
key_again:  dc.b    "again",0
key_dark:   dc.b    "dark",0
key_door:   dc.b    "door",0
key_watched: dc.b   "watched",0
key_placed: dc.b    "placed",0
key_else:   dc.b    "else",0
key_june:   dc.b    "june",0
id_block:   dc.b    "block",0
id_hint:    dc.b    "hint",0
id_comes:   dc.b    "mara comes",0
id_again:   dc.b    "mara again",0
id_night:   dc.b    "mara night",0
id_where:   dc.b    "mara where",0
id_hush:    dc.b    "mara hush",0
id_talk1:   dc.b    "mara talk 1",0
id_talk2:   dc.b    "mara talk 2",0
id_talk3:   dc.b    "mara talk 3",0
id_pipes:   dc.b    "mara pipes",0
id_bed:     dc.b    "mara bed",0
id_show:    dc.b    "mara show",0
id_reads:   dc.b    "mara reads",0
id_knocks:  dc.b    "mara knocks",0
id_hears:   dc.b    "mara hears",0
id_leaves:  dc.b    "mara leaves",0
id_last:    dc.b    "mara last",0
id_after:   dc.b    "after",0
id_draws:   dc.b    "she draws",0
id_out:     dc.b    "out",0
file_knocker: dc.b  "knocker.drawing",0
            even
; What can be in her pocket: as the room's things, but it stands nowhere
items:      dc.w    0,0,0
            dc.b    "knocker",0,0,0
            dc.w    0,0,0
            dc.b    "block",0,0,0,0,0
            dc.w    0,0,0
            dc.b    "mug",0,0,0,0,0,0,0
            dc.w    0,0,0
            dc.b    "leaves",0,0,0,0
            dc.w    0,0,0
            dc.b    "tea",0,0,0,0,0,0,0
            dc.w    0,0,0
            dc.b    "hearing",0,0,0
            dc.w    0,0,0
            dc.b    "hill",0,0,0,0,0,0
            dc.w    0,0,0
            dc.b    "mycrayons",0
            dc.w    0,0,0
            dc.b    "spoon",0,0,0,0,0
            dc.w    0,0,0
            dc.b    "blueglass",0
            dc.w    0,0,0
            dc.b    "grass",0,0,0,0,0
            dc.w    0,0,0
            dc.b    "valve",0,0,0,0,0
            dc.w    0,0,0
            dc.b    "fuse",0,0,0,0,0,0
            dc.w    0,0,0
            dc.b    "ours",0,0,0,0,0,0

; What looks another way when something has happened to it: room, thing, L what has
changes:    dc.w    R_HALL,FUSEBOX
            dc.l    dark_is
            dc.w    R_HALL,GLASSES
            dc.l    blue_is
            dc.w    R_HALL,WHITE_HALL
            dc.l    dark_is
            dc.w    R_CELLS,FOUR
            dc.l    four_is
            dc.w    R_CELLS,TRAY
            dc.l    spoon_is
            dc.w    R_CELLS,VENT
            dc.l    vent_is
            dc.w    R_CELLS,WIRELESS
            dc.l    radio_is
            dc.w    R_CELLS,WHITE_CELLS
            dc.l    dark_is
            dc.w    R_QUIET,LOUD_LAMP
            dc.l    loud_is
            dc.w    R_OFFICE,JAR
            dc.l    jar_is
            dc.w    R_OFFICE,DOME
            dc.l    valve_is
            dc.w    -1

; What comes of trying each thing, by room: 0 nothing, 1 - 11 the room's, 12 whoever is there, 13 - 15
uses:       dc.l    uses_june,uses_june,uses_corridor,uses_canteen,uses_workshop,uses_gate
            dc.l    uses_hall,uses_cells,uses_quiet,uses_office
uses_june:  dc.l    use_says,use_says,use_says,use_crayons,use_lamp,use_door,use_says,use_mole
            dc.l    use_pipe,use_says,use_says,use_blocks,use_mara,use_says,use_says,use_says
uses_corridor: dc.l use_says,use_big_door,use_way,use_way,use_shop,use_key,use_key,use_key
            dc.l    use_key,use_key,use_way,use_says,use_says,use_says,use_says,use_says
uses_canteen: dc.l  use_says,use_way,use_says,use_cup,use_says,use_says,use_says,use_says
            dc.l    use_says,use_says,use_says,use_says,use_says,use_says,use_says,use_says
uses_workshop: dc.l use_says,use_way,use_recorder,use_says,use_aid,use_says,use_says,use_says
            dc.l    use_says,use_says,use_says,use_says,use_says,use_says,use_says,use_says
uses_gate:  dc.l    use_says,use_way,use_bars,use_says,use_says,use_says,use_says,use_says
            dc.l    use_says,use_says,use_bars,use_says,use_sixten,use_says,use_says,use_says
uses_hall:  dc.l    use_says,use_up,use_way,use_fuse,use_quiet,use_says,use_says,use_says
            dc.l    use_glasses,use_says,use_says,use_says,use_says,use_says,use_says,use_says
uses_cells: dc.l    use_says,use_way,use_four,use_says,use_tray,use_vent,use_wireless,use_says
            dc.l    use_says,use_says,use_says,use_says,use_mara_here,use_says,use_says,use_says
uses_quiet: dc.l    use_says,use_way,use_says,use_says,use_tomas,use_says,use_says,use_says
            dc.l    use_says,use_says,use_says,use_says,use_mara_there,use_says,use_says,use_says
uses_office: dc.l   use_says,use_says,use_way,use_says,use_jar,use_dome,use_says,use_says
            dc.l    use_says,use_says,use_says,use_says,use_says,use_says,use_says,use_says
; … and what happens when she tries something she carries on one: item, room, thing; then the routine
withs:      dc.w    IT_KNOCKER,R_JUNE,SOMEBODY
            dc.l    with_mara
            dc.w    IT_BLOCK,R_JUNE,DOOR
            dc.l    with_door
            dc.w    IT_BLOCK,R_CANTEEN,TIN
            dc.l    with_tin
            dc.w    IT_LEAVES,R_CANTEEN,STOVE
            dc.l    with_stove
            dc.w    IT_AID,R_GATE,SOMEBODY
            dc.l    with_aid
            dc.w    IT_TEA,R_GATE,SOMEBODY
            dc.l    with_tea
            dc.w    IT_HILL,R_GATE,SOMEBODY
            dc.l    with_hill
            dc.w    IT_SPOON,R_CELLS,VENT
            dc.l    with_spoon
            dc.w    IT_JAR,R_CELLS,FOUR
            dc.l    with_jar
            dc.w    IT_VALVE,R_CELLS,WIRELESS
            dc.l    with_valve
            dc.w    IT_BLUE,R_QUIET,LOUD_LAMP
            dc.l    with_blue
            dc.w    IT_CRAYONS,R_CELLS,FOUR
            dc.l    with_crayons
            dc.w    IT_CRAYONS,R_CELLS,BENCH
            dc.l    with_crayons
            dc.w    IT_CRAYONS,R_CELLS,SOMEBODY
            dc.l    with_crayons
            dc.w    IT_BLOCK,R_CELLS,FOUR
            dc.l    with_wedge
            dc.w    -1
; The ways between the rooms: from, the thing there that is a door, to, and where she stands there
WY_TO           equ     4
WY_X            equ     6
WY_Y            equ     8
WY_WAY          equ     10
WY_SIZE         equ     12
doors:
way_out:    dc.w    R_JUNE,DOOR,R_CORRIDOR,212,140,6
            dc.w    R_CORRIDOR,2,R_JUNE,540,140,6
            dc.w    R_CORRIDOR,3,R_CANTEEN,72,140,6
            dc.w    R_CANTEEN,1,R_CORRIDOR,326,140,6
            dc.w    R_CORRIDOR,4,R_WORKSHOP,72,140,6
            dc.w    R_WORKSHOP,1,R_CORRIDOR,440,140,6
            dc.w    R_CORRIDOR,10,R_GATE,72,140,6
            dc.w    R_GATE,1,R_CORRIDOR,550,140,6
way_down:   dc.w    R_GATE,2,R_HALL,72,140,6
            dc.w    R_HALL,1,R_GATE,478,130,6
            dc.w    R_HALL,2,R_CELLS,72,140,6
            dc.w    R_CELLS,1,R_HALL,186,140,6
            dc.w    R_HALL,4,R_QUIET,72,140,6
            dc.w    R_QUIET,1,R_HALL,388,130,6
way_vent:   dc.w    R_CELLS,VENT,R_OFFICE,62,130,6
            dc.w    R_OFFICE,2,R_CELLS,530,120,6
            dc.w    -1
; The lock of the workshop: five lamps from the left, blue, red, yellow, green, pink; what each plays (semitones), which of
; the small lamps' colours it has, and the order in his song, the same as on June's wall
KEYS            equ     5                       ; (the thing the first of them is)
key_notes:  dc.w    76,71,78,74,79
key_colours: dc.w   3,0,1,2,4
key_order:  dc.w    1,3,4,2,0
; A warm light round what shines most in each room: x, y, how wide and high (8.8), how clear (0 much), and 1 a fire
glows:      dc.w    0,0,0,0,0,0
            dc.w    462,158,$280,$200,96,0
            dc.w    556,150,$200,$380,120,0
            dc.w    542,212,$180,$140,70,1
            dc.w    310,40,$580,$180,160,0
            dc.w    369,170,$240,$1C0,90,0
            dc.w    0,0,0,0,0,0
            dc.w    0,0,0,0,0,0
            dc.w    438,112,$280,$200,120,0
            dc.w    270,166,$280,$1C0,110,0
; Which of the darkness's colours a room has; and how they are made: to where, from which, and how much of them
room_lights: dc.l   palette_title,palette,palette,palette,palette,palette
            dc.l    palette_white,palette_white,palette_yellow,palette
palettes:   dc.l    palette,room_colours
            dc.w    256
            dc.l    palette_title,room_colours
            dc.w    92                          ; (on the title it is darker still)
            dc.l    palette_white,white_colours
            dc.w    256
            dc.l    palette_yellow,yellow_colours
            dc.w    256
            dc.l    palette_green,green_colours
            dc.w    256
            dc.l    palette_dark,room_colours
            dc.w    120
            dc.l    palette_day,day_colours
            dc.w    256
            dc.l    0
; Who is heard from somewhere and not seen to speak, by the first letter of their name; and everybody's colour (Sixten's
; first, then Mara's)
voices:     dc.b    "tfvh",0,0
voice_colours: dc.l $FFF4B478,$FF9CE0D0,$FF90E890,$FFD8C4F4,$FFA8D0FF,$FFFF9080

; The scenes
sq_comes:   dc.w    SQ_SET
            dc.l    pane_dark
            dc.w    1, SQ_WAIT,80
            dc.w    SQ_SFX,SFX_WHEEL, SQ_WAIT,44, SQ_SFX,SFX_WHEEL, SQ_WAIT,46
            dc.w    SQ_SFX,SFX_OPEN, SQ_HERE,1,548,236,6, SQ_LOOK,PL_DOOR,1, SQ_SET
            dc.l    pane_dark
            dc.w    0, SQ_WAIT,20, SQ_WALK,540,186, SQ_TURN,5, SQ_WAIT,20, SQ_TALK
            dc.l    id_comes
            dc.w    SQ_SET
            dc.l    mara_is
            dc.w    1, SQ_END
sq_again:   dc.w    SQ_SET
            dc.l    pane_dark
            dc.w    1, SQ_WAIT,60, SQ_SFX,SFX_WHEEL, SQ_WAIT,46
            dc.w    SQ_SFX,SFX_OPEN, SQ_HERE,1,548,236,6, SQ_LOOK,PL_DOOR,1, SQ_SET
            dc.l    pane_dark
            dc.w    0, SQ_WAIT,10, SQ_WALK,540,186, SQ_TURN,5, SQ_TALK
            dc.l    id_again
            dc.w    SQ_SET
            dc.l    mara_is
            dc.w    1, SQ_END
sq_night:   dc.w    SQ_WAIT,20, SQ_TALK
            dc.l    id_night
            dc.w    SQ_WALK,548,236, SQ_SFX,SFX_SHUT, SQ_LOOK,PL_DOOR,0, SQ_HERE,0,548,236,2
            dc.w    SQ_WAIT,30, SQ_SFX,SFX_WHEEL, SQ_WAIT,40, SQ_SET
            dc.l    mara_is
            dc.w    0, SQ_END
sq_where:   dc.w    SQ_TALK
            dc.l    id_where
            dc.w    SQ_END
sq_hush:    dc.w    SQ_TALK
            dc.l    id_hush
            dc.w    SQ_END
sq_talk1:   dc.w    SQ_TALK
            dc.l    id_talk1
            dc.w    SQ_END
sq_talk2:   dc.w    SQ_TALK
            dc.l    id_talk2
            dc.w    SQ_END
sq_talk3:   dc.w    SQ_TALK
            dc.l    id_talk3
            dc.w    SQ_END
sq_pipes:   dc.w    SQ_TALK
            dc.l    id_pipes
            dc.w    SQ_END
sq_bed:     dc.w    SQ_TALK
            dc.l    id_bed
            dc.w    SQ_END
sq_draws:   dc.w    SQ_SFX,SFX_PAPER, SQ_DRAW
            dc.l    file_knocker,id_draws
            dc.w    SQ_SET
            dc.l    drawn
            dc.w    1, SQ_SFX,SFX_PAPER, SQ_GIVE,IT_KNOCKER, SQ_END
; She shows Mara who knocks, and Mara goes to listen
sq_show:    dc.w    SQ_TALK
            dc.l    id_show
            dc.w    SQ_SFX,SFX_PAPER, SQ_TAKE,IT_KNOCKER, SQ_POSE,2, SQ_WAIT,70, SQ_TALK
            dc.l    id_reads
            dc.w    SQ_POSE,0, SQ_JUNE,352,92, SQ_WALK,520,140, SQ_WALK,430,92, SQ_WALK,318,124, SQ_WALK,303,158
            dc.w    SQ_TURN,4, SQ_WAIT,20, SQ_POSE,1, SQ_WAIT,50, SQ_TALK
            dc.l    id_knocks
            dc.w    SQ_SFX,SFX_KNOCK, SQ_WAIT,26, SQ_SFX,SFX_KNOCK, SQ_WAIT,26, SQ_SFX,SFX_KNOCK, SQ_WAIT,110
            dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,42
            dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,90, SQ_TALK
            dc.l    id_hears
            dc.w    SQ_SET
            dc.l    mara_is
            dc.w    2, SQ_END
; The block is in the gap: she has heard enough, and goes, and does not see that the door does not shut
sq_leaves:  dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,42
            dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,60, SQ_POSE,0, SQ_WAIT,20, SQ_TALK
            dc.l    id_leaves
            dc.w    SQ_WALK,322,124, SQ_WALK,430,92, SQ_WALK,456,92, SQ_TURN,2, SQ_WAIT,14, SQ_LAMP,0, SQ_WAIT,30
            dc.w    SQ_WALK,520,130, SQ_WALK,540,186, SQ_TURN,5, SQ_TALK
            dc.l    id_last
            dc.w    SQ_WALK,548,236, SQ_SFX,SFX_SHUT, SQ_LOOK,PL_DOOR,3, SQ_HERE,0,548,236,2, SQ_SET
            dc.l    mara_is
            dc.w    3, SQ_WAIT,90, SQ_TALK
            dc.l    id_after
            dc.w    SQ_END
sq_out:     dc.w    SQ_SFX,SFX_OPEN, SQ_LOOK,PL_DOOR,2, SQ_WAIT,30, SQ_TALK
            dc.l    id_out
            dc.w    SQ_SFX,SFX_WOOD, SQ_LOOK,PL_DOOR,1, SQ_GIVE,IT_BLOCK, SQ_WAIT,40
            dc.w    SQ_LEAD,540,176, SQ_LEAD,546,226, SQ_GO
            dc.l    way_out
talks:      dc.l    sq_talk1,sq_talk2,sq_talk3
; The hill, without the green one: yellow, and blue over it
sq_draws_hill: dc.w SQ_SFX,SFX_PAPER, SQ_MORE
            dc.l    file_hill1,id_yellow
            dc.w    SQ_DRAW
            dc.l    file_hill2,id_blue
            dc.w    SQ_SET
            dc.l    hill_is
            dc.w    2, SQ_SFX,SFX_PAPER, SQ_GIVE,IT_HILL, SQ_END
; The five lamps played right: the lock plays them too, and opens
sq_unlock:  dc.w    SQ_WAIT,50, SQ_NOTE,1, SQ_WAIT,13, SQ_NOTE,3, SQ_WAIT,13, SQ_NOTE,4, SQ_WAIT,13, SQ_NOTE,2, SQ_WAIT,13
            dc.w    SQ_NOTE,0, SQ_WAIT,40, SQ_SFX,SFX_CLICK, SQ_WAIT,24, SQ_TALK
            dc.l    id_unlock
            dc.w    SQ_END
; One A taller
sq_tin:     dc.w    SQ_SFX,SFX_WOOD, SQ_LIFT,15, SQ_TURN,2, SQ_WAIT,40, SQ_TALK
            dc.l    id_reach
            dc.w    SQ_SFX,SFX_PAPER, SQ_TAKE,IT_CUP, SQ_GIVE,IT_LEAVES, SQ_SET
            dc.l    cup_is
            dc.w    2, SQ_WAIT,30, SQ_LIFT,0, SQ_SFX,SFX_WOOD, SQ_END
sq_tape1:   dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,40, SQ_TALK
            dc.l    id_tape1
            dc.w    SQ_WAIT,20, SQ_SFX,SFX_CLICK, SQ_END
sq_tape2:   dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,40, SQ_TALK
            dc.l    id_tape2
            dc.w    SQ_WAIT,20, SQ_SFX,SFX_CLICK, SQ_END
sq_tape3:   dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,40, SQ_TALK
            dc.l    id_tape3
            dc.w    SQ_WAIT,20, SQ_SFX,SFX_CLICK, SQ_END
tape_scenes: dc.l   sq_tape1,sq_tape2,sq_tape3
sq_deaf1:   dc.w    SQ_TALK
            dc.l    id_deaf1
            dc.w    SQ_END
sq_deaf2:   dc.w    SQ_TALK
            dc.l    id_deaf2
            dc.w    SQ_END
sq_deaf3:   dc.w    SQ_TALK
            dc.l    id_deaf3
            dc.w    SQ_END
deaf_scenes: dc.l   sq_deaf1,sq_deaf2,sq_deaf3
sq_aid:     dc.w    SQ_TAKE,IT_AID, SQ_SET
            dc.l    aid_is
            dc.w    2, SQ_SET
            dc.l    aid_given
            dc.w    1, SQ_SFX,SFX_CLICK, SQ_WAIT,20, SQ_TALK
            dc.l    id_aid
            dc.w    SQ_END
sq_cold:    dc.w    SQ_TALK
            dc.l    id_cold
            dc.w    SQ_SET
            dc.l    told_cold
            dc.w    1, SQ_END
sq_cold_again: dc.w SQ_TALK
            dc.l    id_cold2
            dc.w    SQ_END
sq_tea:     dc.w    SQ_TAKE,IT_TEA, SQ_SET
            dc.l    cup_is
            dc.w    4, SQ_POSE,1, SQ_WAIT,20, SQ_TALK
            dc.l    id_tea
            dc.w    SQ_WAIT,30, SQ_SET
            dc.l    hill_is
            dc.w    1, SQ_TALK
            dc.l    id_hill
            dc.w    SQ_END
sq_tea_deaf: dc.w   SQ_TALK
            dc.l    id_tea_deaf
            dc.w    SQ_TAKE,IT_TEA, SQ_SET
            dc.l    cup_is
            dc.w    4, SQ_POSE,1, SQ_END
sq_hill:    dc.w    SQ_SET
            dc.l    hill_is
            dc.w    1, SQ_TALK
            dc.l    id_hill
            dc.w    SQ_END
sq_hill_again: dc.w SQ_TALK
            dc.l    id_hill2
            dc.w    SQ_END
; He sees it again
sq_sees:    dc.w    SQ_SFX,SFX_PAPER, SQ_TAKE,IT_HILL, SQ_SET
            dc.l    hill_is
            dc.w    3, SQ_POSE,2, SQ_WAIT,60, SQ_TALK
            dc.l    id_sees
            dc.w    SQ_WAIT,30, SQ_SFX,SFX_KEYS, SQ_WAIT,40, SQ_SFX,SFX_WHEEL, SQ_LOOK,PL_ONLY,1, SQ_WAIT,50, SQ_TALK
            dc.l    id_rests
            dc.w    SQ_POSE,1, SQ_SET
            dc.l    gate_open
            dc.w    1, SQ_END
sq_sleeps:  dc.w    SQ_TALK
            dc.l    id_sleeps
            dc.w    SQ_END
sq_bars:    dc.w    SQ_SFX,SFX_DOOR, SQ_WAIT,20, SQ_TALK
            dc.l    id_bars
            dc.w    SQ_END
sq_bars_deaf: dc.w  SQ_SFX,SFX_DOOR, SQ_WAIT,20, SQ_TALK
            dc.l    id_bars_deaf
            dc.w    SQ_END
sq_down:    dc.w    SQ_LEAD,530,170, SQ_TALK
            dc.l    id_down
            dc.w    SQ_LEAD,528,222, SQ_LEAD,520,300, SQ_GO
            dc.l    way_down
; ── Level two ──
just_talk:  dc.w    SQ_TALK
            dc.l    0
            dc.w    SQ_END
four_ids:   dc.w    4,2
            dc.l    id_four1,id_four2,id_four3,id_four4
call_ids:   dc.w    3,0
            dc.l    id_call2,id_call3,id_call4
tomas_ids:  dc.w    4,2
            dc.l    id_tomas1,id_tomas2,id_tomas3,id_tomas4
quiet_ids:  dc.w    3,1
            dc.l    id_quiet1,id_quiet2,id_quiet3
; (whether she has been there; and what comes of it the first time)
first_times: dc.l   hall_seen,sq_white, cells_seen,sq_first_cells, quiet_seen,sq_first_quiet, office_seen,sq_office
sq_white:   dc.w    SQ_WAIT,30, SQ_JUNE,150,90, SQ_TALK
            dc.l    id_white
            dc.w    SQ_GIVE,IT_CRAYONS, SQ_WAIT,40
            dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,26, SQ_SFX,SFX_ANSWER, SQ_WAIT,42
            dc.w    SQ_SFX,SFX_ANSWER, SQ_WAIT,60, SQ_TALK
            dc.l    id_near
            dc.w    SQ_END
sq_first_cells: dc.w SQ_WAIT,30, SQ_TALK
            dc.l    id_first_cells
            dc.w    SQ_SFX,SFX_KNOCK, SQ_WAIT,26, SQ_SFX,SFX_KNOCK, SQ_WAIT,26, SQ_SFX,SFX_KNOCK, SQ_WAIT,42
            dc.w    SQ_SFX,SFX_KNOCK, SQ_WAIT,50, SQ_TALK
            dc.l    id_there
            dc.w    SQ_END
sq_office:  dc.w    SQ_WAIT,20, SQ_TALK
            dc.l    id_office
            dc.w    SQ_END
sq_hatch:   dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,20, SQ_SFX,SFX_WHEEL, SQ_LOOK,PL_FOUR,1, SQ_SET
            dc.l    four_is
            dc.w    1, SQ_WAIT,50, SQ_TALK
            dc.l    id_hatch
            dc.w    SQ_END
sq_vent:    dc.w    SQ_SFX,SFX_KEYS, SQ_WAIT,30, SQ_SFX,SFX_KEYS, SQ_WAIT,30, SQ_SFX,SFX_KEYS, SQ_WAIT,30
            dc.w    SQ_SFX,SFX_DOOR, SQ_LOOK,PL_VENT,1, SQ_TAKE,IT_SPOON, SQ_SET
            dc.l    vent_is
            dc.w    1, SQ_WAIT,30, SQ_TALK
            dc.l    id_vent
            dc.w    SQ_END
; The jar with the grass from their boots, in through the hatch
sq_grass:   dc.w    SQ_TAKE,IT_JAR, SQ_SET
            dc.l    jar_is
            dc.w    2, SQ_SFX,SFX_WOOD, SQ_WAIT,20, SQ_TALK
            dc.l    id_grass
            dc.w    SQ_END
sq_valve:   dc.w    SQ_TAKE,IT_VALVE, SQ_SET
            dc.l    valve_is
            dc.w    2, SQ_SFX,SFX_CLICK, SQ_WAIT,20, SQ_LOOK,PL_SET,1, SQ_SET
            dc.l    radio_is
            dc.w    1, SQ_SFX,SFX_STEAM, SQ_WAIT,50, SQ_TALK
            dc.l    id_valve
            dc.w    SQ_END
sq_valve_calls: dc.w SQ_TAKE,IT_VALVE, SQ_SET
            dc.l    valve_is
            dc.w    2, SQ_SFX,SFX_CLICK, SQ_WAIT,20, SQ_LOOK,PL_SET,1, SQ_SET
            dc.l    radio_is
            dc.w    1, SQ_SFX,SFX_STEAM, SQ_WAIT,50, SQ_TALK
            dc.l    id_valve                    ; (and on)
sq_calls:   dc.w    SQ_SFX,SFX_CLICK, SQ_SFX,SFX_STEAM, SQ_WAIT,60, SQ_SET
            dc.l    radio_is
            dc.w    2, SQ_TALK
            dc.l    id_call1
            dc.w    SQ_END
sq_first_quiet: dc.w SQ_WAIT,20, SQ_JUNE,130,70, SQ_TALK
            dc.l    id_first_quiet
            dc.w    SQ_END
; Blue on top of yellow
sq_green:   dc.w    SQ_TAKE,IT_BLUE, SQ_SFX,SFX_CLICK, SQ_SET
            dc.l    loud_is
            dc.w    1, SQ_LOOK,PL_ONLY,1, SQ_LIGHT, SQ_WAIT,70, SQ_TALK
            dc.l    id_green
            dc.w    SQ_END
sq_hears:   dc.w    SQ_WAIT,40, SQ_TALK
            dc.l    id_calling
            dc.w    SQ_WALK,206,122, SQ_WALK,110,122, SQ_WALK,72,150, SQ_SFX,SFX_OPEN, SQ_HERE,0,72,150,2, SQ_SET
            dc.l    mara_at
            dc.w    1, SQ_WAIT,60, SQ_TALK
            dc.l    id_told
            dc.w    SQ_END
; She has heard it, and has the keys
sq_unlocks: dc.w    SQ_JUNE,250,60, SQ_WAIT,40, SQ_TALK
            dc.l    id_doctors
            dc.w    SQ_WALK,384,100, SQ_TURN,3, SQ_WAIT,20, SQ_SFX,SFX_KEYS, SQ_WAIT,40, SQ_SFX,SFX_WHEEL, SQ_WAIT,44
            dc.w    SQ_SFX,SFX_OPEN, SQ_SET
            dc.l    four_is
            dc.w    2, SQ_LOOK,PL_FOUR,2, SQ_WAIT,50, SQ_TALK
            dc.l    id_open
            dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,30, SQ_TALK
            dc.l    id_hale
            dc.w    SQ_SFX,SFX_CLICK, SQ_WAIT,30, SQ_TALK
            dc.l    id_shuts
            dc.w    SQ_END
; All of them, with the green one
sq_ours:    dc.w    SQ_SFX,SFX_PAPER, SQ_DRAW
            dc.l    file_ours,id_ours
            dc.w    SQ_SFX,SFX_PAPER, SQ_TAKE,IT_CRAYONS, SQ_SET
            dc.l    ours_is
            dc.w    1, SQ_TALK
            dc.l    id_who
            dc.w    SQ_SFX,SFX_CRAYON, SQ_WAIT,20, SQ_SFX,SFX_CRAYON, SQ_WAIT,24, SQ_SFX,SFX_CRAYON, SQ_WAIT,40, SQ_TALK
            dc.l    id_back
            dc.w    SQ_SFX,SFX_PAPER, SQ_GIVE,IT_OURS, SQ_WALK,250,50, SQ_WALK,100,90, SQ_WALK,72,150, SQ_SFX,SFX_OPEN
            dc.w    SQ_HERE,0,72,150,2, SQ_SET
            dc.l    mara_at
            dc.w    2, SQ_END
sq_wedge:   dc.w    SQ_SFX,SFX_WOOD, SQ_TAKE,IT_BLOCK, SQ_LOOK,PL_FOUR,3, SQ_SET
            dc.l    block_is
            dc.w    3, SQ_WAIT,30, SQ_TALK
            dc.l    id_wedge
            dc.w    SQ_END
sq_asks:    dc.w    SQ_WAIT,20, SQ_TALK
            dc.l    id_asks
            dc.w    SQ_SET
            dc.l    fuse_wanted
            dc.w    1, SQ_END
; It goes dark; and four minutes later three doors shut, and not four
sq_fuse:    dc.w    SQ_TALK
            dc.l    id_do_not
            dc.w    SQ_SFX,SFX_CLICK, SQ_SET
            dc.l    dark_is
            dc.w    1, SQ_LOOK,PL_FUSE,1, SQ_LIGHT, SQ_GIVE,IT_FUSE, SQ_WAIT,110, SQ_TALK
            dc.l    id_hummed
            dc.w    SQ_WAIT,60, SQ_SFX,SFX_SHUT, SQ_WAIT,50, SQ_SFX,SFX_SHUT, SQ_WAIT,50, SQ_SFX,SFX_SHUT, SQ_WAIT,110, SQ_TALK
            dc.l    id_not_four
            dc.w    SQ_END
; Her torch is somebody else's now; and up in the dark
sq_torch:   dc.w    SQ_TALK
            dc.l    id_torch
            dc.w    SQ_SFX,SFX_CLICK, SQ_FADE, SQ_WAIT,60, SQ_TALK
            dc.l    id_dark
            dc.w    SQ_WAIT,80, SQ_TAKE,IT_FUSE, SQ_TAKE,IT_OURS, SQ_SET
            dc.l    dark_is
            dc.w    0, SQ_SET
            dc.l    end_is
            dc.w    1, SQ_ROOM,R_CORRIDOR,250,90,4, SQ_WAIT,70, SQ_TALK
            dc.l    id_third
            dc.w    SQ_WAIT,50, SQ_SFX,SFX_BANG, SQ_WAIT,30, SQ_SFX,SFX_BANG, SQ_WAIT,30, SQ_SFX,SFX_BANG, SQ_WAIT,70, SQ_TALK
            dc.l    id_three
            dc.w    SQ_END
sq_end:     dc.w    SQ_WAIT,20, SQ_SFX,SFX_BANG, SQ_WAIT,30, SQ_SFX,SFX_BANG, SQ_WAIT,30, SQ_SFX,SFX_BANG, SQ_WAIT,46
            dc.w    SQ_SFX,SFX_BANG, SQ_WAIT,60, SQ_TALK
            dc.l    id_says_four
            dc.w    SQ_WAIT,90, SQ_SFX,SFX_STEAM, SQ_SFX,SFX_WHEEL, SQ_LOOK,PL_ONLY,1, SQ_WAIT,110, SQ_TALK
            dc.l    id_light
            dc.w    SQ_WAIT,90, SQ_FADE, SQ_WAIT,60, SQ_SET
            dc.l    end_is
            dc.w    2, SQ_TITLE
; The room's light, the night's and then the lamp's: red, green, blue of 256; and the torch's
room_colours: dc.w  26,31,54, 44,54,86, 70,88,130, 104,118,146, 140,118,98, 186,144,98, 230,178,112, 276,216,134
; … the white lamps' on level two, the yellow one's in the quiet room, and with the blue glass before it
white_colours: dc.w 24,30,48, 42,54,74, 66,82,102, 96,114,130, 132,150,162, 172,190,198, 214,230,232, 256,272,268
yellow_colours: dc.w 24,27,46, 44,48,66, 74,72,74, 112,100,76, 152,128,78, 198,166,88, 240,202,100, 276,236,124
green_colours: dc.w 22,30,42, 34,52,58, 46,78,66, 58,106,72, 74,138,82, 96,176,96, 120,216,114, 148,262,138
; … and the day's
day_colours: dc.w   150,160,172, 180,188,196, 204,210,212, 222,226,222, 236,238,230, 250,248,238, 264,260,246, 280,272,254
torch_colour: dc.w  276,252,204
light_numbers: dc.b 1,25,49,73,97,121,145,169,AS_IT_IS,0,0,0,0,0,0,0
a_third:    dc.w    $0000,$0000,$0000,$0000,$0101,$0101,$0101,$0202,$0202,$0202,$0303,$0303,$0303,$0404,$0404,$0404,$0505,$0505,$0505,$0505,$0606,$0606,$0606,$0707
a_half:     dc.w    $0000,$0000,$0101,$0101,$0202,$0303,$0303,$0404,$0505,$0505,$0606,$0707,$0707,$0808,$0909,$0909,$0A0A,$0B0B,$0B0B,$0C0C,$0D0D,$0D0D,$0E0E,$0F0F
a_whole:    dc.w    $0000,$0101,$0202,$0303,$0404,$0505,$0606,$0707,$0808,$0909,$0A0A,$0B0B,$0C0C,$0D0D,$0E0E,$0F0F,$1010,$1111,$1212,$1313,$1414,$1515,$1616,$1717
bulb_colours: dc.l  $00FF5048,$00FFC840,$0058E070,$0060A0FF,$00FF80C0
neighbours: dc.w    1,-1,WALK_X,-WALK_X
round:      dc.b    22,22,21,20,18,15,11,6
mouth:      dc.b    1,1,0,1,0,1,1,0,1,0,0,1,1,0,1,0
edge:       dc.w    0,1, 0,2, 0,3, 1,1, 1,3, 2,1, 2,2, 2,3, -1
; When which knock is heard: hers, and then the other's
knock_list: dc.w    20,SFX_KNOCK, 46,SFX_KNOCK, 72,SFX_KNOCK, 170,SFX_ANSWER, 196,SFX_ANSWER, 222,SFX_ANSWER, 262,SFX_ANSWER4, -1
; (Noise is played high: low down it is single crackles, and the filter makes it soft)
effects:    dc.w    WAVE_NOISE,4                ; a step: a boot on concrete
            dc.l    106<<16,0,26<<16,2<<16,70<<16,300<<16,30<<16
            dc.w    WAVE_TRIANGLE,2             ; the lamp's switch
            dc.l    94<<16,-$8000,14<<16,0,22<<16,5200<<16,24<<16
            dc.w    WAVE_NOISE,14               ; the door: it does not give
            dc.l    106<<16,0,44<<16,8<<16,240<<16,260<<16,50<<16
            dc.w    WAVE_TRIANGLE,8             ; on the pipe
            dc.l    57<<16,-$1000,30<<16,0,240<<16,2600<<16,46<<16
            dc.w    WAVE_TRIANGLE,10            ; … from far down
            dc.l    52<<16,-$1000,12<<16,2<<16,420<<16,700<<16,90<<16
            dc.w    WAVE_TRIANGLE,34            ; the wheel in the door
            dc.l    50<<16,$1400,12<<16,110<<16,520<<16,1100<<16,60<<16
            dc.w    WAVE_NOISE,50               ; the door, slowly
            dc.l    106<<16,0,22<<16,300<<16,900<<16,240<<16,60<<16
            dc.w    WAVE_NOISE,12               ; … and shut
            dc.l    106<<16,0,60<<16,3<<16,460<<16,200<<16,80<<16
            dc.w    WAVE_TRIANGLE,3             ; wood
            dc.l    76<<16,-$4000,26<<16,0,60<<16,3200<<16,24<<16
            dc.w    WAVE_NOISE,8                ; a crayon
            dc.l    106<<16,0,7<<16,50<<16,120<<16,-(1300<<16),8<<16
            dc.w    WAVE_NOISE,7                ; paper
            dc.l    106<<16,0,8<<16,40<<16,150<<16,-(1900<<16),12<<16
            dc.w    WAVE_NOISE,60               ; hot water
            dc.l    106<<16,0,9<<16,90<<16,1300<<16,-(2400<<16),20<<16
            dc.w    WAVE_SINE,40                ; a lamp's note
            dc.l    0,0,20<<16,2<<16,900<<16,9000<<16,56<<16
            dc.w    WAVE_SINE,3                 ; keys
            dc.l    103<<16,-$3000,14<<16,0,150<<16,9000<<16,50<<16
            dc.w    WAVE_TRIANGLE,20            ; on the big door, from the other side
            dc.l    34<<16,-$1800,64<<16,0,620<<16,900<<16,100<<16
sines:      dc.b    0,12,25,37,49,60,71,81,90,98,106,112,117,122,125,126,127,126,125,122,117,112,106,98,90,81,71,60,49,37,25,12
            dc.b    0,-12,-25,-37,-49,-60,-71,-81,-90,-98,-106,-112,-117,-122,-125,-126,-127,-126,-125,-122,-117,-112,-106,-98,-90,-81,-71,-60,-49,-37,-25,-12
ring1:
            dc.b    0,0,C_INK,C_INK,C_POINT,C_POINT,C_POINT,C_INK,C_INK,0,0
            dc.b    0,C_INK,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_INK,0
            dc.b    C_INK,C_POINT,C_POINT,C_INK,C_INK,C_INK,C_INK,C_INK,C_POINT,C_POINT,C_INK
            dc.b    C_INK,C_POINT,C_INK,0,0,0,0,0,C_INK,C_POINT,C_INK
            dc.b    C_POINT,C_POINT,C_INK,0,0,0,0,0,C_INK,C_POINT,C_POINT
            dc.b    C_POINT,C_POINT,C_INK,0,0,0,0,0,C_INK,C_POINT,C_POINT
            dc.b    C_POINT,C_POINT,C_INK,0,0,0,0,0,C_INK,C_POINT,C_POINT
            dc.b    C_INK,C_POINT,C_INK,0,0,0,0,0,C_INK,C_POINT,C_INK
            dc.b    C_INK,C_POINT,C_POINT,C_INK,C_INK,C_INK,C_INK,C_INK,C_POINT,C_POINT,C_INK
            dc.b    0,C_INK,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_POINT,C_INK,0
            dc.b    0,0,C_INK,C_INK,C_POINT,C_POINT,C_POINT,C_INK,C_INK,0,0
ring2:
            dc.b    0,0,C_INK,C_INK,C_POINT2,C_POINT2,C_POINT2,C_INK,C_INK,0,0
            dc.b    0,C_INK,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_INK,0
            dc.b    C_INK,C_POINT2,C_POINT2,C_INK,C_INK,C_INK,C_INK,C_INK,C_POINT2,C_POINT2,C_INK
            dc.b    C_INK,C_POINT2,C_INK,0,0,0,0,0,C_INK,C_POINT2,C_INK
            dc.b    C_POINT2,C_POINT2,C_INK,0,0,0,0,0,C_INK,C_POINT2,C_POINT2
            dc.b    C_POINT2,C_POINT2,C_INK,0,0,C_POINT2,0,0,C_INK,C_POINT2,C_POINT2
            dc.b    C_POINT2,C_POINT2,C_INK,0,0,0,0,0,C_INK,C_POINT2,C_POINT2
            dc.b    C_INK,C_POINT2,C_INK,0,0,0,0,0,C_INK,C_POINT2,C_INK
            dc.b    C_INK,C_POINT2,C_POINT2,C_INK,C_INK,C_INK,C_INK,C_INK,C_POINT2,C_POINT2,C_INK
            dc.b    0,C_INK,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_POINT2,C_INK,0
            dc.b    0,0,C_INK,C_INK,C_POINT2,C_POINT2,C_POINT2,C_INK,C_INK,0,0
            even
            even

        bss

seed:       ds.l    1
clock:      ds.w    1
quit:       ds.w    1
fade:       ds.w    1                           ; 0 all there – 16 dark …
fading:     ds.w    1                           ; … and which way it goes
title:      ds.w    1
coloured:   ds.w    1
dim:        ds.w    1                           ; as fade, but not for what shines
dim_was:    ds.w    1
start_wait: ds.w    1
mouse_x:    ds.w    1
mouse_y:    ds.w    1
ptr_x:      ds.w    1
ptr_y:      ds.w    1
buttons:    ds.w    1
left_new:   ds.w    1
right_new:  ds.w    1
pointed:    ds.w    1                           ; which thing, 0 none
labelled:   ds.w    1
to_do:      ds.w    1                           ; the thing she goes to
; Somebody: June
who:
june_x:     ds.l    1                           ; where, units 24.8 …
june_y:     ds.l    1
june_fx:    ds.l    1                           ; … and as the FPU has them
june_fy:    ds.l    1
june_far:   ds.l    1
june_fz:    ds.l    1                           ; how high over the floor, or under it
size:       ds.l    1                           ; pixels a pixel of the pictures, 16.16, and the other way
unsize:     ds.l    1
p_file:     ds.l    1
p_made:     ds.l    1                           ; where the light on the picture is made, a byte a pixel, and at MADE_COLOURS its colours
p_piece:    ds.l    1                           ; the picture; and for which of them the light is made, …
p_made_of:  ds.l    1
p_colours:  ds.l    1
p_lit_by:   ds.l    3                           ; … by what light, …
p_lit_at:   ds.w    1                           ; … when, …
p_made_face: ds.w   1                           ; … with which face
p_here:     ds.w    1
facing:     ds.w    1                           ; which eighth they look
pose:       ds.w    1
face:       ds.w    1                           ; 0 as it is, POSE_BLINK, POSE_TALK
blink:      ds.w    1
feet_x:     ds.w    1
feet_y:     ds.w    1
depth:      ds.w    1                           ; how far they are, as room_far has it
p_moved:    ds.w    1                           ; to be drawn anew
p_dirty:    ds.w    1
p_rect:     ds.w    4                           ; where the picture goes: from, to
p_was:      ds.w    4                           ; … and all that was drawn on, inside the screen
p_clip:     ds.w    4                           ; what has to be drawn anew now
who_end:
facing_held: ds.w   1
turn_to:    ds.w    1
turn_time:  ds.w    1
arm:        ds.w    1                           ; how she holds the torch: 0 low, 1 straight, 2 high
steps:      ds.w    1
walking:    ds.w    1
goal:       ds.w    1
toward:     ds.w    1                           ; the square she goes straight to just now
clip:       ds.w    4
often:      ds.w    1
other:      ds.b    who_end-who                 ; and Mara, the same
mara_to:    ds.w    2
mara_walks: ds.w    1
mara_steps: ds.w    1
mara_pose:  ds.w    1
mara_stand: ds.w    3
            ds.b    10
; What goes on just now
now_vars:
lamp_since: ds.w    1                           ; how long somebody could have seen her lamp's light
knock_time: ds.w    1
pane_dark:  ds.w    1
idle:       ds.w    1                           ; frames without a click
pocket_new: ds.w    1
held:       ds.w    1                           ; what of it is in her hand, 0 nothing; and then with what she goes to `to_do`
with:       ds.w    1
seq:        ds.l    1                           ; where in a scene it is, 0 none
seq_time:   ds.w    1
talk_line:  ds.w    1
led:        ds.w    1
led_to:     ds.w    2
showing:    ds.w    1                           ; a drawing is
keeps:      ds.w    1
drawn_to:   ds.w    1
leaving:    ds.l    1                           ; through which door (doors)
lock_at:    ds.w    1                           ; how many of the five are right so far
tries:      ds.w    1
flash:      ds.w    1
flash_key:  ds.w    1
; What has happened this evening: what is saved
story_vars:
save_mark:  ds.l    1
room:       ds.w    1
at_x:       ds.l    1                           ; where she stands when she comes in
at_y:       ds.l    1
at_way:     ds.w    1
lamp_on:    ds.w    1
answers:    ds.w    1                           ; how often the pipe has been knocked on
drawn:      ds.w    1                           ; the one who knocks is
mara_is:    ds.w    1                           ; 0 not here, 1 in the door, 2 at the pipe, 3 gone, and the door is ajar
mara_talks: ds.w    1                           ; what has been talked of
visits:     ds.w    1
block_is:   ds.w    1                           ; 0 in its pile, 1 in the pocket, 2 in the gap
door_is:    ds.w    1                           ; (PL_DOOR)
heard:      ds.w    1                           ; frames she listens on when the block is in the gap
hints:      ds.w    1
stripe_seen: ds.w   1
shop_open:  ds.w    1
cup_is:     ds.w    1                           ; 0 on its hook, 1 in the pocket, 2 with leaves, 3 with tea, 4 Sixten has it
aid_is:     ds.w    1                           ; 0 on the tray, 1 in the pocket, 2 he has it
aid_given:  ds.w    1
tapes:      ds.w    1
deaf:       ds.w    1
told_cold:  ds.w    1
hill_is:    ds.w    1                           ; 0 nothing, 1 he would like to remember it, 2 drawn, 3 he has it
gate_open:  ds.w    1
pocket:     ds.w    POCKET_N
said:       ds.b    192*3
; (from here: level two)
hall_seen:  ds.w    1                           ; she has been there
cells_seen: ds.w    1
quiet_seen: ds.w    1
office_seen: ds.w   1
blue_is:    ds.w    1                           ; the blue glass: 0 on its trolley, 1 in the pocket
spoon_is:   ds.w    1
vent_is:    ds.w    1                           ; 1 the grating is down
jar_is:     ds.w    1                           ; 0 on Hale's shelf, 1 in the pocket, 2 number four has smelled it, and remembers
valve_is:   ds.w    1                           ; 0 under its glass, 1 in the pocket, 2 in the radio
radio_is:   ds.w    1                           ; 0 dead, 1 it says shhh, 2 the valley is heard
four_is:    ds.w    1                           ; 0 shut, 1 the hatch is open, 2 the door is
four_talks: ds.w    1
loud_is:    ds.w    1                           ; the yellow lamp: 1 the blue glass is before it, and it is green, and quiet
tomas_talks: ds.w   1
quiet_talks: ds.w   1
mara_at:    ds.w    1                           ; 0 with Tomas, 1 in the cells, 2 with Tomas again
ours_is:    ds.w    1                           ; 1 all of them are drawn, on their hill
fuse_wanted: ds.w   1
dark_is:    ds.w    1                           ; 1 the fuse is in her pocket
calls:      ds.w    1
hears_not:  ds.w    1
end_is:     ds.w    1                           ; 1 somebody knocks on the big door, 2 it is over
story_end:
saved_story: ds.b   story_end-story_vars
saved:      ds.w    1                           ; there is one
goes_on:    ds.w    1
lamp_here:  ds.w    1                           ; the lamp here is on (June's in June's room; those on level two), …
switched:   ds.w    1                           ; … and this is a room with one that can go out
palette_now: ds.l   1                           ; which of the darkness's colours
not_her:    ds.w    1                           ; what goes on is not with Mara, though she is here
bang_time:  ds.w    1
hum_is:     ds.w    1                           ; how loud, percent
cold_place: ds.l    3                           ; the light on people here: from where, how much
cold_much:  ds.l    1
warm_place: ds.l    3
warm_much:  ds.l    1
note_pitch: ds.w    1
ended:      ds.w    1
speaker:    ds.w    1                           ; 0 June, 1 Mara
room_stands: ds.l   1
room_bulbs: ds.l    1
place:      ds.l    3
place_far:  ds.l    1
target:     ds.l    3
target_far: ds.l    1
hand:       ds.l    3
beam_way:   ds.l    3
surface:    ds.l    3
meets:      ds.l    1
along:      ds.l    3
across:     ds.l    3
beam_size:  ds.l    1
beam_long:  ds.l    1
glass_x:    ds.l    1
glass_y:    ds.l    1
rayed_from: ds.l    3
shone:      ds.l    3
ambient:    ds.l    1
from_lamp:  ds.l    4
from_door:  ds.l    4
from_wall:  ds.l    4
save_fp:    ds.l    2
reach_x:    ds.w    1
reach_y:    ds.w    1
u_x:        ds.w    1                           ; where in the beam a pixel is: what one to the right adds, one down
u_y:        ds.w    1
v_x:        ds.w    1
v_y:        ds.w    1
a_column:   ds.l    1
ray_x:      ds.w    1
ray_y:      ds.w    1
ray_z:      ds.w    1
rays_left:  ds.w    1
ray_age:    ds.b    2
speech_time: ds.w   1
speech_age: ds.w    1
speech_n:   ds.w    1
ROWS_MOST       equ     4
ROW_BYTES       equ     112
ROW_HIGH        equ     22
speech_rows: ds.b   ROWS_MOST*ROW_BYTES
speech_wide: ds.w   ROWS_MOST
label_row:  ds.b    ROW_BYTES
word_next:  ds.l    1
word_image: ds.l    1
sfx_left:   ds.w    SFX_VOICES+1
mixed:      ds.w    3
strengths:  ds.w    32
facings:    ds.w    32
june_shade: ds.b    256                         ; which light on what faces which way; 255 none
motes:      ds.b    DUST*16
palette:    ds.l    LEVELS*8
palette_title: ds.l LEVELS*8
palette_white: ds.l LEVELS*8
palette_yellow: ds.l LEVELS*8
palette_green: ds.l LEVELS*8
palette_dark: ds.l  LEVELS*8
palette_day: ds.l   LEVELS*8
room_share: ds.w    1
cookie:     ds.w    128*128                     ; (torch, here so that the next is a known way from it)
torch_on:   ds.w    1024*3                      ; no light, half of it, all: how strong x which way
columns:    ds.w    SW/2
layers:     ds.l    32
rows:       ds.w    64
tile_map:   ds.w    TILES_N
tile_was:   ds.b    TILES_N
tile_new:   ds.b    TILES_N
near_tile:  ds.b    TILES_N
            even
MADE_COLOURS    equ     24576
made_june:  ds.b    MADE_COLOURS*3
made_mara:  ds.b    MADE_COLOURS*3
far_off:    ds.w    WALK_N
wave:       ds.w    WALK_N
canvas:     ds.b    256*14
word_images: ds.b   WORDS_N*64*14
label_images: ds.b  LABEL_N*64*14
bulb_images: ds.b   256*6
            even
LIST_MOST       equ     32768
room_far:   ds.b    SW*SROWS                    ; the room she is in: how far each pixel is, …
room_cubes: ds.w    SW/2*SROWS/2                ; … which cube each 2 x 2 are in, …
room_solid: ds.b    CUBES_N                     ; … which cubes stop the light, …
            ds.b    CUBES_L*2                   ; (over them there is nothing)
room_list:  ds.b    LIST_MOST                   ; … which there are in each 32 x 32 pixels, …
room_things: ds.b   SW/4*SH/4                   ; … what is pointed at, …
room_walk:  ds.b    WALK_N                      ; … and where she can walk
            even
cube_state: ds.w    CUBES_N                     ; as it is shown: 0, $400, $800
cube_want:  ds.b    CUBES_N
cube_age:   ds.b    CUBES_N
cube_seen:  ds.b    CUBES_N
            even
pic0:       ds.w    SW*SROWS                    ; the room without June: its colours, …
shade0:     ds.b    SW*SROWS                    ; … its own light, …
way0:       ds.b    SW/2*SROWS/2                ; … and which way each 2 x 2 pixels face
pic:        ds.w    SW*SROWS                    ; and with her
way:        ds.b    SW/2*SROWS/2
shade_off:  ds.b    SW*SROWS
shade_on:   ds.b    SW*SROWS
SCRIPT_MOST     equ     131072
script:     ds.b    SCRIPT_MOST
            even
sections:   ds.l    SECTIONS
            even
