; ECHO VALLEY – a flight along a river between mountains, through a cave, into a city at night and out over the sea,
; in time with the music. Every pixel of the ground, the rock, the houses and the metal is worked out by the 68040 each
; frame, 60 a second.
;
; The ground is a height map and a colour map, 256 × 1024 points, and nothing else: no polygons. It is drawn as in the
; helicopter games of the early nineties: for each of 63 distances from the nearest to the farthest a line across the
; map as wide as you see there; each of the 160 columns of the screen looks up its point's height, a table made for
; that distance says how high up on the screen that is, and what is higher than all before it in the column is drawn,
; from there down to it. So nothing is drawn twice, and what is hidden costs only a look.
;
; The music leads the picture (ROM_MUSICSYNC): each stroke of the kick sends a wave out through the ground (the heights'
; tables are made anew for each distance each frame, so a wave costs nothing more), the snare shakes the camera, each note
; of the arpeggio lights the villages, and markers in the song, the tracker's effect Sxx, say when night falls (S02), when
; the sun is back (S01), when the title comes (S10) and goes (S11), when it goes dark (S20) or white (S21), and when we
; are in the cave (S03) and see light at its end (S04), in the city (S05) and its dawn (S06), at the sea
; (S07) and night there (S08), and which of the end's texts is shown (S30 – S34, none S2F).
;
; The cave is the same thing rolled up: its 160 columns are directions round the middle, the heights how far in the rock
; reaches, and the distances rings, each moved to one side as the cave bends. It is drawn in a picture of directions by
; distances from the middle, and a table that says for each place on the screen which of these it is lays it out there.
; A ring lies at the same place in the rock all the time and comes nearer with it, so that the wall glides. Now and then
; there is a gate, a wall with a hole in it and a light round that: the sound chip copies all it plays to RAM (AUD_TAP), and
; the hole slowly takes the shape of the sound's wave, bent round. The arpeggio's notes light the gates.
;
; The city is drawn by rays: from each column of the screen one goes out through a grid of blocks, from edge to edge, and
; where it meets a house that column of its facade is stretched to the height it has there, and drawn upside down in the
; wet street below. A ray ends when no house farther off could be seen over what is drawn. The windows are of 16 groups,
; each a colour of the palette: a note of the arpeggio lights one group, all over the city, by changing its colour only.
;
; The metal over the sea is six drops, each a field that is strongest in its middle. The fields are added up, a table makes
; heights of them (their root, so that a drop alone is a ball), and where that is high enough the slope across and up
; picks a shade from a picture of what metal that leans so mirrors: the last light, the night, a lamp. A drop swells when a
; bell is struck. The water is the lines over it once more, upside down, in colours of their own.
;
;   colours      the palette is 30 colours in 8 steps of haze: the farther off, the nearer the sky's own colour. Dusk and
;                night are two such palettes, one mixed into the other
;   the sky      a picture of the sun and the stars, copied by the blitter while the CPU draws the ground, its colours
;                changed line by line by the line list
;   three        pictures: one shown, one the ground is drawn in, one the blitter copies the sky to
;
; Space or a mouse button goes on to the next part, Esc ends it. The landscape, the colours and the song are made by the scripts in tools/assets/examples/asm/echovalley.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o echovalley.n68 echovalley.s

        include "nova68.i"
        include "assets.i"
        include "parts.i"

SW              equ     320
SH              equ     180
COLUMNS         equ     160                     ; the ground's, two pixels each
MAP_SIZE        equ     256*1024

; The ground has lines of its own, 0 – GROUND_H: line GROUND_UP is the screen's first where the horizon is level, and a
; column at the screen's side is moved up or down as the camera rolls. A picture has lines above and below what is
; shown, so nothing need be cut
GROUND_H        equ     220
GROUND_UP       equ     20
HORIZON         equ     78+GROUND_UP
PIC_TOP         equ     40                      ; the picture's line that is shown first
PIC_H           equ     260
PIC_SIZE        equ     SW*PIC_H

SPEED           equ     1760000                 ; along the valley a frame, 10.22 (0.42 points)
HAZES           equ     8
SHADES          equ     30                      ; colours in a step of haze
WAVES           equ     3
WAVE_WIDTH      equ     40
PRIO1           equ     SPR_ON|(1<<SPR_PRIO)

; The cave: drawn as the ground is, but round: a picture of 160 directions by 220 distances from the middle (polar), then
; laid out on the screen by a table that says for each point of it which direction and distance it is (polar_map)
CAVE_LOW        equ     255                     ; farther out than any that is seen
CAVE_HEIGHTS    equ     160
CAVE_R          equ     180                     ; its radius, thirds of a point
CAVE_NEAR       equ     11                      ; the nearest ring, points
CAVE_FAR        equ     250
CAVE_SPEED      equ     $4900                   ; along it a frame, 16.16: a gate each second bar of the song
CAVE_START      equ     242                     ; (so that the first comes on a bar)
SOUND_MAX       equ     24                      ; how far in or out the sound moves a gate's edge
MAP_W           equ     240                     ; the table: wider and higher than the screen, so that the middle can move
MAP_H           equ     270
TAP_N           equ     2048                    ; what is heard, the last so many samples
FRAME_N         equ     800                     ; a frame's
GATE            equ     64                      ; as far between the gates: walls with a hole shaped by what is heard, round it a light
GATES           equ     4                       ; (as many as go round)
GATE_IN         equ     58                      ; how far in a gate reaches
GATE_EDGE       equ     6                       ; how wide its light is
VALLEY          equ     0                       ; the scenes
CAVE            equ     1
CITY            equ     2
SEA             equ     3

; The sea: drops of metal that melt together over it. Each adds its field, strongest in its middle, to a picture of fields,
; 192 × 196 cells two pixels wide, larger than the screen all round so that nothing has to be cut
DROPS           equ     6
FIELD_W         equ     192                     ; cells
FIELD_H         equ     196
FIELD_B         equ     FIELD_W*2
FIELD_LEFT      equ     16                      ; what is outside the screen
FIELD_TOP       equ     34
HEIGHT_W        equ     COLUMNS+2               ; the metal's height: the screen, and one more all round
HEIGHT_B        equ     HEIGHT_W*2
SWELL_R         equ     46                      ; a drop swells at a note: one more field on it, as wide as this …
SWELLS          equ     8                       ; … in so many strengths
SEA_ROWS        equ     180                     ; its lines have colours all the way down
SUN_W           equ     56
C_SUN_MIRROR    equ     (METALS*2)+1
C_GLINT         equ     (METALS*2)+2
INS_BELL        equ     6

; The city: 160 rays through a grid of blocks, 256 × 256 of them that go round. Distances are in blocks, 16.16
CITY_FAR        equ     20<<16                  ; as far as is seen
CITY_F          equ     208                     ; lines a block is high at one block's distance
CITY_LOW        equ     92                      ; the camera's height down in the street, 8.8 …
CITY_RISE       equ     490                     ; … and how much higher it ends
CITY_HORIZON    equ     102                     ; the horizon's line from down there …
CITY_TILT       equ     40                      ; … and how many lines higher it ends, as we look down
CITY_SPEED      equ     720                     ; on a frame, 16.16
CITY_UP         equ     900                     ; the frame it begins to rise …
CITY_UP_N       equ     800                     ; … and how many it does so
CITY_TOWER      equ     21                      ; a house as high as this (eighths) has a mast with a light
FACADE          equ     (64*256)+(32*128)+(16*64)+(8*32) ; its colours, all sizes
WINDOWS         equ     16                      ; groups of windows, a note lights one
WINDOW_STAYS    equ     170                     ; how lit it stays
TITLE_N         equ     10                      ; its letters
TITLE_Y         equ     30

; the song's instruments that the picture listens to
INS_ARP         equ     3
PAD_KICK        equ     SYNC_PAD+1
PAD_SNARE       equ     SYNC_PAD+3

        text

start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        move.w  #1,held
        bsr     wide_colours
        bsr     make_polar
        bsr     make_city
        bsr     make_sea
        move.w  #SKY_LINES,sky_rows
        lea     pics,a0                         ; the three pictures' skies
        moveq   #2,d7
.sky:   move.l  a0,d0
        bsr     copy_sky
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        add.l   #PIC_SIZE,a0
        dbf     d7,.sky
        move.l  #-1,mood_done                   ; (the colours to be made)
        bsr     colours
        bsr     sky_lines
        move.l  #tap,AUD+AUD_GLOBAL+AUD_TAP_ADDR        ; what is heard, copied to RAM
        move.l  #TAP_N,AUD+AUD_GLOBAL+AUD_TAP_FRAMES
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)

frame:  rom     ROM_WAITVBL
        bsr     show                            ; the picture drawn last, its colours and its letters
        btst    #1,INP+INP_KEYS+5               ; Esc ($29)
        bne     quit
        bsr     skip
        addq.l  #1,frames
        bsr     listen
        bsr     fly
        bsr     colours
        cmp.w   #SEA,scene
        bne.s   .title
        bsr     cards
        bra.s   .texts
.title: bsr     title
.texts: cmp.w   #CAVE,scene
        beq     .cave
        clr.w   sky_down
        cmp.w   #CITY,scene
        bne.s   .nocity
        bsr     city_move
.nocity:
        bsr     sky_lines
        cmp.w   #SEA,scene
        beq     .sea
        tst.w   no_sky                          ; (just out of the cave: this picture has none yet)
        beq.s   .sky
        clr.w   no_sky
        move.w  picture,d0
        bsr     picture_at
        bsr     copy_sky
.wait:  btst    #0,BLT+BLT_CMD+3
        bne.s   .wait
.sky:   move.w  picture,d0                      ; the blitter gives the next picture its sky …
        addq.w  #1,d0
        bsr     picture_at
        bsr     copy_sky
        cmp.w   #CITY,scene
        beq.s   .city
        bsr     ground                          ; … while the ground is drawn in this one
        bra     frame
.city:  bsr     city
        bra     frame
.sea:   tst.w   no_sky
        beq.s   .stars
        clr.w   no_sky
        move.w  picture,d0
        bsr     picture_at
        bsr     sea_stars
        bsr     sea_sun
.stars: move.w  picture,d0
        addq.w  #1,d0
        bsr     picture_at
        bsr     sea_stars
        bsr     sea
        bra     frame
.cave:  bsr     gates_listen
        bsr     cave
        bra     frame

quit:   clr.l   AUD+AUD_GLOBAL+AUD_TAP_ADDR
        rom     ROM_MUSICSTOP
        moveq   #0,d1
        rom     ROM_EXIT

; D0 = a picture's number, or one or two more → D0 = its address (from its top line, those not shown too)
picture_at:
        and.l   #$FFFF,d0
        cmp.w   #3,d0
        blo.s   .in
        subq.w  #3,d0
.in:    mulu.l  #PIC_SIZE,d0
        add.l   #pics,d0
        rts

; Each colour twice in a word, 1 on (0 is the sky), so that two pixels are drawn at a time
wide_colours:
        lea     colour_map,a0
        lea     wide,a1
        move.l  #MAP_SIZE,d1
.next:  moveq   #0,d0
        move.b  (a0)+,d0
        addq.w  #1,d0
        mulu.w  #$0101,d0
        move.w  d0,(a1)+
        subq.l  #1,d1
        bne.s   .next
        rts

; ── What is shown ───────────────────────────────────────────────────────

show:   movem.l d0-d1/a0-a1,-(sp)
        move.w  picture,d0
        bsr     picture_at
        add.l   #PIC_TOP*SW,d0
        move.l  d0,VID+VID_BITMAP
        move.w  picture,d0                      ; the next one to draw in: its sky is there
        addq.w  #1,d0
        cmp.w   #3,d0
        blo.s   .in
        moveq   #0,d0
.in:    move.w  d0,picture
        move.w  #VID_CTRL_BITMAP,d0             ; (the sky's lines are the valley's)
        cmp.w   #CAVE,scene
        beq.s   .plain
        move.l  sky_list,VID+VID_COPPER
        or.w    #VID_CTRL_COPPER,d0
.plain: move.w  d0,VID+VID_CTRL
        lea     palette+4,a0
        lea     VID+VID_PALETTE+4,a1
        move.w  #(HAZES*SHADES)-1,d0
.colour:
        move.l  (a0)+,(a1)+
        dbf     d0,.colour
        move.l  #$FFFFF4E0,VID+VID_PALETTE+(C_TITLE*4)
        lea     letter_sprites,a0
        lea     VID+VID_SPRITE,a1
        move.w  #((TITLE_N*VID_SPRITE_SIZE)/4)-1,d0
.sprite:
        move.l  (a0)+,(a1)+
        dbf     d0,.sprite
        movem.l (sp)+,d0-d1/a0-a1
        rts

; D0 = a picture's address: the sky copied into it, begun (the blitter goes on by itself). It turns as the camera does
copy_sky:
        movem.l d0-d1/a0,-(sp)
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        add.l   #PIC_TOP*SW,d0
        move.l  d0,BLT_DST(a0)
        moveq   #0,d1
        move.w  sky_down,d1
        mulu.w  #SKY_W,d1
        moveq   #0,d0
        move.w  sky_x,d0
        add.l   d0,d1
        add.l   #sky_picture,d1
        cmp.w   #CITY,scene
        bne.s   .valley
        add.l   #city_sky-sky_picture,d1
.valley:
        move.l  d1,BLT_SRC(a0)
        move.l  #SKY_W,BLT_SRC_STRIDE(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        moveq   #SKY_LINES,d0
        sub.w   sky_down,d0
        move.w  d0,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        movem.l (sp)+,d0-d1/a0
        rts

; ── The music ───────────────────────────────────────────────────────────

; What the song has done since the last frame
listen: movem.l d0-d3/a0,-(sp)
        move.w  #PAD_KICK,d1                    ; the kick: a wave from here
        lea     heard_kick,a0
        bsr     new_one
        beq.s   .nokick
        move.w  wave_next,d0
        addq.w  #1,d0
        cmp.w   #WAVES,d0
        blo.s   .slot
        moveq   #0,d0
.slot:  move.w  d0,wave_next
        lea     waves,a0
        move.w  #8*16,(a0,d0.w*4)
        move.w  #180,2(a0,d0.w*4)
        move.w  #256,surge
.nokick:
        move.w  #PAD_SNARE,d1                   ; the snare: a shake
        lea     heard_snare,a0
        bsr     new_one
        beq.s   .nosnare
        move.w  #256,shake
.nosnare:
        moveq   #INS_ARP,d1                     ; a note of the arpeggio: the lights of one village of four
        lea     heard_arp,a0
        bsr     new_one
        beq.s   .noarp
        move.w  (a0),d0
        and.w   #3,d0
        lea     glow,a0
        move.w  #256,(a0,d0.w*2)
        lea     heard_arp,a0                    ; … and one group of the city's windows of sixteen
        move.w  (a0),d0
        mulu.w  #7,d0
        and.w   #WINDOWS-1,d0
        lea     windows,a0
        move.w  #256,(a0,d0.w*2)
.noarp: moveq   #INS_BELL,d1                    ; a bell: a drop swells
        lea     heard_bell,a0
        bsr     new_one
        beq.s   .nobell
        moveq   #0,d0
        move.w  (a0),d0
        divu.w  #DROPS,d0
        swap    d0
        lea     swell,a0
        lea     (a0,d0.w*2),a0
        move.w  (a0),d0                         ; from as much as it does already
        cmp.w   #SWELLS*16,d0
        bhi.s   .nobell
        add.w   #15,d0
        lsr.w   #4,d0
        neg.w   d0
        add.w   #SWELLS,d0
        add.w   d0,d0
        add.w   #SWELLS*16,d0
        move.w  d0,(a0)
.nobell:
        moveq   #0,d1                           ; a marker
        lea     heard_marker,a0
        bsr     new_one
        beq     .nomark
        cmp.w   #$01,d3                         ; the valley, at dusk …
        bne.s   .notdusk
        moveq   #VALLEY,d0
        moveq   #0,d1
        bsr     to_scene
.notdusk:
        cmp.w   #$02,d3                         ; … or at night
        bne.s   .notnight
        moveq   #VALLEY,d0
        move.w  #256,d1
        bsr     to_scene
.notnight:
        cmp.w   #$03,d3                         ; the cave …
        bne.s   .notcave
        moveq   #CAVE,d0
        moveq   #0,d1
        bsr     to_scene
.notcave:
        cmp.w   #$04,d3                         ; … and light at its end
        bne.s   .notend
        moveq   #CAVE,d0
        move.w  #256,d1
        bsr     to_scene
.notend:
        cmp.w   #$05,d3                         ; the city …
        bne.s   .notcity
        moveq   #CITY,d0
        moveq   #0,d1
        bsr     to_scene
.notcity:
        cmp.w   #$06,d3                         ; … and its dawn
        bne.s   .notdawn
        moveq   #CITY,d0
        move.w  #256,d1
        bsr     to_scene
.notdawn:
        cmp.w   #$07,d3                         ; the sea …
        bne.s   .notsea
        moveq   #SEA,d0
        moveq   #0,d1
        bsr     to_scene
.notsea:
        cmp.w   #$08,d3                         ; … and night there
        bne.s   .notseanight
        moveq   #SEA,d0
        move.w  #256,d1
        bsr     to_scene
.notseanight:
        move.w  d3,d0                           ; a text of the end: S30 – S34, none S2F
        sub.w   #$2F,d0
        cmp.w   #CARDS,d0
        bhi.s   .notcard
        move.w  d0,card_to
.notcard:
        cmp.w   #$20,d3                         ; all into the dark, or into light
        bne.s   .notdark
        move.l  #$FF000004,veil_colour
        move.w  #256,veil_to
.notdark:
        cmp.w   #$21,d3
        bne.s   .notlight
        move.l  #$FFFFE2B0,veil_colour
        move.w  #256,veil_to
.notlight:
        cmp.w   #$10,d3
        bne.s   .nottitle
        move.w  #1,title_on
.nottitle:
        cmp.w   #$11,d3
        bne.s   .nomark
        clr.w   title_on
.nomark:
        movem.l (sp)+,d0-d3/a0
        rts

; Space or a mouse button: on to the next part. The song is started where that begins, and the markers there do the rest
skip:   movem.l d0-d3/a0-a1,-(sp)
        moveq   #0,d2
        move.w  INP+INP_MOUSE_BTN,d2
        btst    #4,INP+INP_KEYS+5               ; Space ($2C)
        beq.s   .nospace
        moveq   #1,d2
.nospace:
        tst.w   d2
        beq.s   .up
        tst.w   held                            ; (once each time; the click that started the demo is none)
        bne.s   .done
        rom     ROM_MUSICPOS
        swap    d0                              ; D0: where in the order it is
        lea     parts(pc),a1
.part:  move.w  (a1)+,d3
        beq.s   .this                           ; (past the last: the first)
        cmp.w   d3,d0
        bge.s   .part
.this:  lea     song,a0
        move.w  d3,$2C(a0)                      ; the song's own place to start at (docs/manual/35-songs.md)
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        clr.w   song+$2C                        ; (at its end it begins from the start)
        clr.l   heard_kick
        clr.l   heard_arp
        clr.w   title_on
        clr.w   heard_bell
        clr.w   card_to
        clr.w   surge
        move.w  #1,skipped
        move.l  #$FF000004,veil_colour
        move.w  #256,veil
.up:    move.w  d2,held
.done:  movem.l (sp)+,d0-d3/a0-a1
        rts
parts:  dc.w    PART_NIGHT,PART_CAVE,PART_CITY,PART_SEA,0

; D0 = the scene, D1 = its mood (0–256): to it, slowly if it is on already, and out of the veil
to_scene:
        move.w  d1,mood_to
        clr.w   veil_to
        tst.w   skipped                         ; (just jumped to: at once)
        bne.s   .new
        cmp.w   scene,d0
        beq.s   .on
.new:   clr.w   skipped
        cmp.w   #CAVE,d0
        bne.s   .nocave
        move.l  #CAVE_START<<16,cave_v
.nocave:
        cmp.w   #CITY,d0
        bne.s   .there
        bsr     city_begins
.there: clr.l   sea_t
        move.w  #56,sun_y
        clr.w   card_to
        move.w  #SKY_LINES,sky_rows
        cmp.w   #SEA,d0
        bne.s   .nosea
        move.w  #SEA_ROWS,sky_rows
.nosea: move.w  d0,scene
        move.w  d1,mood
        move.l  #-1,mood_done
        move.w  #1,no_sky
.on:    rts

; D1 = what (as MusicSync's), A0 = how many there had been → Z clear if there is a new one; D3 = the answer's lower word
new_one:
        rom     ROM_MUSICSYNC
        move.w  d0,d3
        swap    d0
        cmp.w   (a0),d0
        beq.s   .same
        move.w  d0,(a0)                         ; (0: the song begun anew)
.same:  rts

; ── The flight ──────────────────────────────────────────────────────────

; Along the valley's middle, turning and leaning with it: cam_u, cam_v (16.16, 10.22), cam_h (12.4), the way it faces
; (heading, its sine and cosine · 16384), how it leans (roll, lines a column 16.16). FP0–FP2 used
fly:    movem.l d0-d3/a0,-(sp)
        move.l  #SPEED,d0                       ; (a little faster after a stroke of the kick)
        moveq   #0,d1
        move.w  surge,d1
        mulu.l  #5200,d1
        add.l   d1,d0
        add.l   d0,cam_v
        move.w  surge,d0
        mulu.w  #240,d0
        lsr.l   #8,d0
        move.w  d0,surge
        move.l  cam_v,d0                        ; where the valley is here, between two points of its path
        bsr     path_at
        move.l  d0,d3
        lsl.l   #8,d0
        move.l  d0,cam_u
        move.l  cam_v,d0                        ; the way: to where it is 26 points on
        add.l   #26<<22,d0
        bsr     path_at
        sub.l   d3,d0
        fmove.l d0,fp0
        fmul.s  #0.000127704,fp0                ; (· 0.85 / (26 · 256): not quite all the way round)
        fmove.s heading,fp1
        fsub.x  fp1,fp0
        fmul.s  #0.045,fp0                      ; … turned to smoothly
        fadd.x  fp0,fp1
        fmove.s fp1,heading
        fmul.s  #13.0,fp0                       ; it leans as it turns
        fmove.s lean,fp2
        fsub.x  fp2,fp0
        fmul.s  #0.06,fp0
        fadd.x  fp0,fp2
        fmove.s fp2,lean
        fmove.x fp1,fp0
        fsin.x  fp0
        fmul.s  #16384.0,fp0
        fmove.l fp0,head_sin
        fmove.x fp1,fp0
        fcos.x  fp0
        fmul.s  #16384.0,fp0
        fmove.l fp0,head_cos
        fmul.s  #160.0,fp1                      ; the sky turns too, as much as what is far away
        fadd.s  #160.0,fp1                      ; (its middle: (SKY_W − SW) / 2)
        fmove.l fp1,d0
        tst.l   d0                              ; (the FPU sets no flags of the CPU's)
        bpl.s   .left
        moveq   #0,d0
.left:  cmp.l   #SKY_W-SW,d0
        bls.s   .right
        move.l  #SKY_W-SW,d0
.right: move.w  d0,sky_x
        move.w  shake,d1                        ; the snare: a jolt one way and the other, dying away
        ext.l   d1
        btst    #1,frames+3
        beq.s   .way
        neg.l   d1
.way:   fmove.l d1,fp0
        fmul.s  #0.000175781,fp0                ; (· 0.045 / 256)
        fadd.x  fp0,fp2
        fmul.s  #65536.0,fp2
        fmove.l fp2,roll
        move.l  frames,d0                       ; up and down a little, slowly
        fmove.l d0,fp0
        fmul.s  #0.0105,fp0
        fsin.x  fp0
        fmul.s  #80.0,fp0
        fadd.s  #752.0,fp0                      ; (47 ± 5, 12.4)
        fmove.l fp0,d0
        move.w  shake,d1
        lsr.w   #3,d1
        sub.w   d1,d0
        move.w  d0,cam_h
        move.w  shake,d0
        mulu.w  #215,d0
        lsr.l   #8,d0
        move.w  d0,shake
        lea     waves,a0                        ; the waves on, and weaker
        moveq   #WAVES-1,d2
.wave:  add.w   #62,(a0)+
        move.w  (a0),d0
        mulu.w  #251,d0
        lsr.l   #8,d0
        move.w  d0,(a0)+
        dbf     d2,.wave
        lea     glow,a0                         ; the lights fade
        moveq   #3,d2
.glow:  move.w  (a0),d0
        mulu.w  #246,d0
        lsr.l   #8,d0
        move.w  d0,(a0)+
        dbf     d2,.glow
        movem.l (sp)+,d0-d3/a0
        rts

; D0 = a place along the valley (10.22) → D0 = where its middle is across (8.8)
path_at:
        movem.l d1-d2/a0,-(sp)
        move.l  d0,d1
        moveq   #22,d2
        lsr.l   d2,d1                           ; D1: the point before
        lsr.l   #8,d0
        lsr.l   #6,d0
        and.l   #$FF,d0                         ; D0: how far on to the next, 256ths
        lea     path,a0
        lea     (a0,d1.w*2),a0
        moveq   #0,d1
        move.w  (a0)+,d1
        moveq   #0,d2
        move.w  (a0),d2
        sub.l   d1,d2
        muls.w  d0,d2
        asr.l   #8,d2
        add.l   d2,d1
        move.l  d1,d0
        movem.l (sp)+,d1-d2/a0
        rts

; ── The colours ─────────────────────────────────────────────────────────

; palette, for the next picture: the two moods mixed (made anew only while one gives way to the other), the water moving,
; the villages' lights as bright as they are
colours:
        movem.l d0-d7/a0-a3,-(sp)
        move.w  mood,d0                         ; on towards the mood asked for
        cmp.w   mood_to,d0
        beq.s   .there
        blo.s   .more
        subq.w  #2,d0
.more:  addq.w  #1,d0
        cmp.w   #CAVE,scene                     ; (the valley's twice as fast)
        beq.s   .slow
        cmp.w   mood_to,d0
        beq.s   .slow
        blo.s   .more2
        subq.w  #2,d0
.more2: addq.w  #1,d0
.slow:  move.w  d0,mood
.there: move.l  frames,d2                       ; the colours one frame, the sky's the next; at once if it is another scene
        cmp.w   mood_done,d0
        beq.s   .mixed
        tst.w   mood_done
        bmi.s   .now
        btst    #0,d2
        bne.s   .mixed
.now:   move.w  d0,mood_done
        lea     palettes,a0                     ; each scene has two moods
        move.w  scene,d1
        mulu.w  #((HAZES*SHADES)+HAZES)*4*2,d1
        add.l   d1,a0
        lea     (((HAZES*SHADES)+HAZES)*4)(a0),a1
        lea     mixed,a2
        move.w  #(HAZES*SHADES)+HAZES-1,d1
        bsr     mix
.mixed: cmp.w   #CAVE,scene                     ; (no sky in there)
        beq.s   .made
        cmp.w   sky_done,d0
        beq.s   .made
        tst.w   sky_done
        bmi.s   .sky
        btst    #0,d2
        beq.s   .made
.sky:   move.w  d0,sky_done
        lea     skies,a0
        cmp.w   #CITY,scene
        bne.s   .valley
        lea     (SKY_LINES*3*4*2)(a0),a0
.valley:
        lea     (SKY_LINES*3*4)(a0),a1
        move.w  #(SKY_LINES*3)-1,d1
        cmp.w   #SEA,scene
        bne.s   .lines
        lea     sea_lines,a0
        lea     (SEA_ROWS*3*4)(a0),a1
        move.w  #(SEA_ROWS*3)-1,d1
.lines: lea     sky_now,a2
        bsr     mix
.made:  lea     mixed,a0
        lea     palette+4,a1
        move.w  #(HAZES*SHADES)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
        cmp.w   #SEA,scene
        beq     .lit
        cmp.w   #CITY,scene
        bne.s   .nocity
        bsr     city_colours
        bra     .lit
.nocity:
        lea     mixed+(22*4),a0                 ; the water: its four colours going round
        lea     palette+4+(22*4),a1
        move.l  frames,d2
        lsr.l   #3,d2
        moveq   #HAZES-1,d7
.water: moveq   #3,d6
.four:  move.w  d6,d0
        add.w   d2,d0
        and.w   #3,d0
        move.l  (a0,d0.w*4),(a1,d6.w*4)
        dbf     d6,.four
        lea     SHADES*4(a0),a0
        lea     SHADES*4(a1),a1
        dbf     d7,.water
        lea     glow,a3                         ; the lights: from how they are unlit to lit
        lea     palette+4+(26*4),a2
        moveq   #3,d7
.village:
        move.w  (a3)+,d0
        move.l  a2,a0                           ; (each from its own colour)
        sub.l   #palette+4-mixed,a0
        lea     mixed+(HAZES*SHADES*4),a1
        move.l  a2,-(sp)
        moveq   #HAZES-1,d6
.haze:  moveq   #0,d1
        bsr     mix                             ; (one colour)
        lea     SHADES*4(a0),a0
        lea     4(a1),a1
        lea     SHADES*4(a2),a2
        dbf     d6,.haze
        move.l  (sp)+,a2
        addq.l  #4,a2
        dbf     d7,.village
.lit:   move.w  veil,d0                         ; all of it behind a veil, coming or going
        cmp.w   veil_to,d0
        beq.s   .veiled
        blo.s   .thicker
        sub.w   #5+4,d0
        bpl.s   .thinner
        moveq   #-5,d0
.thinner:
.thicker:
        addq.w  #5,d0
        cmp.w   #256,d0
        bls.s   .veil
        move.w  #256,d0
.veil:  move.w  d0,veil
.veiled:
        lea     palette+4,a0
        move.l  a0,a1
        move.w  #(HAZES*SHADES)-1,d1
        bsr     behind_veil
        movem.l (sp)+,d0-d7/a0-a3
        rts

; D1 + 1 colours at A0 as they are behind the veil, to A1
behind_veil:
        movem.l d0-d7/a0-a1,-(sp)
        moveq   #0,d0
        move.w  veil,d0
        beq.s   .none
        move.l  #256,d6
        sub.l   d0,d6
        move.l  #$00FF00FF,d7
        move.l  veil_colour,d3                  ; the veil's part, the same for all
        move.l  d3,d5
        and.l   d7,d5
        mulu.l  d0,d5
        lsr.l   #8,d3
        and.l   d7,d3
        mulu.l  d0,d3
.next:  move.l  (a0)+,d2
        move.l  d2,d4
        and.l   d7,d4
        mulu.l  d6,d4
        add.l   d5,d4
        lsr.l   #8,d4
        and.l   d7,d4
        lsr.l   #8,d2
        and.l   d7,d2
        mulu.l  d6,d2
        add.l   d3,d2
        and.l   #$FF00FF00,d2
        or.l    d4,d2
        move.l  d2,(a1)+
        dbf     d1,.next
        bra.s   .done
.none:  cmp.l   a0,a1
        beq.s   .done
.copy:  move.l  (a0)+,(a1)+
        dbf     d1,.copy
.done:  movem.l (sp)+,d0-d7/a0-a1
        rts

; D1 + 1 colours at A0 mixed with those at A1, D0/256 of these, to A2
mix:    movem.l d0-d7/a0-a2,-(sp)
        and.l   #$FFFF,d0
        move.l  #256,d6
        sub.l   d0,d6
        move.l  #$00FF00FF,d7
.next:  move.l  (a0)+,d2
        move.l  (a1)+,d3
        move.l  d2,d4                           ; red and blue together …
        and.l   d7,d4
        move.l  d3,d5
        and.l   d7,d5
        mulu.l  d6,d4
        mulu.l  d0,d5
        add.l   d5,d4
        lsr.l   #8,d4
        and.l   d7,d4
        lsr.l   #8,d2                           ; … and alpha and green
        and.l   d7,d2
        lsr.l   #8,d3
        and.l   d7,d3
        mulu.l  d6,d2
        mulu.l  d0,d3
        add.l   d3,d2
        and.l   #$FF00FF00,d2
        or.l    d4,d2
        move.l  d2,(a2)+
        dbf     d1,.next
        movem.l (sp)+,d0-d7/a0-a2
        rts

; The line list: the sky's, the sun's and the stars' colours on each line (sky_now)
sky_lines:
        movem.l d0-d2/a0-a1,-(sp)
        lea     list_a,a1
        cmp.l   sky_list,a1                     ; (the one not shown)
        bne.s   .other
        lea     list_b,a1
.other: move.l  a1,sky_list
        move.l  a1,-(sp)
        lea     sky_now,a0
        lea     sky_veiled,a1
        move.w  sky_rows,d1
        mulu.w  #3,d1
        subq.w  #1,d1
        bsr     behind_veil
        move.l  (sp)+,a1
        lea     sky_veiled,a0
        move.w  sky_down,d0
        mulu.w  #12,d0
        add.l   d0,a0
        move.w  sky_rows,d2
        sub.w   sky_down,d2
        moveq   #0,d0
.line:  move.w  d0,(a1)+
        move.w  #VID_PALETTE,(a1)+
        move.l  (a0)+,(a1)+
        move.w  d0,(a1)+
        move.w  #VID_PALETTE+(C_SUN*4),(a1)+
        move.l  (a0)+,(a1)+
        move.w  d0,(a1)+
        move.w  #VID_PALETTE+(C_STAR*4),(a1)+
        move.l  (a0)+,(a1)+
        addq.w  #1,d0
        cmp.w   d2,d0
        blo.s   .line
        move.w  #COP_END,(a1)+
        clr.w   (a1)+
        clr.l   (a1)+
        movem.l (sp)+,d0-d2/a0-a1
        rts

; ── The title ───────────────────────────────────────────────────────────

; Its letters come one after another while title_on, and go so
title:  movem.l d0-d4/a0-a2,-(sp)
        lea     letter_sprites,a0
        lea     letter_light,a1
        lea     words(pc),a2
        moveq   #0,d4                           ; D4: which
.letter:
        move.w  (a1),d0
        move.w  d4,d1                           ; its turn: when the one before is a sixth of the way
        beq.s   .turn
        move.w  -2(a1),d2
        tst.w   title_on
        beq.s   .goes
        cmp.w   #42,d2
        blo.s   .set
        bra.s   .turn
.goes:  cmp.w   #213,d2
        bhi.s   .set
.turn:  tst.w   title_on
        beq.s   .away
        addq.w  #4,d0
        cmp.w   #255,d0
        bls.s   .set
        move.w  #255,d0
        bra.s   .set
.away:  subq.w  #5,d0
        bpl.s   .set
        moveq   #0,d0
.set:   move.w  d0,(a1)+
        clr.w   SPR_CTRL(a0)
        moveq   #0,d1
        move.b  (a2)+,d1                        ; the letter, its place
        mulu.w  #LETTER_W*LETTER_H,d1
        add.l   #letters,d1
        move.l  d1,SPR_IMAGE(a0)
        moveq   #0,d1
        move.b  (a2)+,d1
        swap    d1
        lsl.l   #1,d1
        move.l  d1,SPR_X(a0)
        move.l  #TITLE_Y<<16,SPR_Y(a0)
        move.l  #(LETTER_W<<16)|LETTER_H,SPR_W(a0)
        move.w  #255,d1
        sub.w   d0,d1
        move.w  d1,SPR_ALPHA(a0)
        tst.w   d0
        beq.s   .unseen
        move.w  #PRIO1,SPR_CTRL(a0)
.unseen:
        lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d4
        cmp.w   #TITLE_N,d4
        blo     .letter
        movem.l (sp)+,d0-d4/a0-a2
        rts
; ECHO VALLEY: each letter's number in letters.bin (E C H O V A L Y), and its place, half pixels
words:  dc.b    0,9,1,22,2,35,3,48, 4,69,5,82,6,95,6,108,0,121,7,134
        even

; ── The ground ──────────────────────────────────────────────────────────

ground: movem.l d0-d7/a0-a6,-(sp)
        move.w  picture,d0                      ; each column: the ground's lowest line, where it is in the picture, moved by
        bsr     picture_at                      ; the camera's lean
        add.l   #(GROUND_H-1-GROUND_UP+PIC_TOP)*SW,d0
        move.l  d0,a0
        lea     columns,a1
        move.l  roll,d3
        move.l  d3,d2
        muls.l  #-(COLUMNS-1),d2
        asr.l   #1,d2                           ; D2: the first column's move, 16.16
        move.w  #COLUMNS-1,d1
.column:
        move.l  d2,d0
        add.l   #$8000,d0
        swap    d0
        muls.w  #SW,d0
        add.l   a0,d0
        move.b  #GROUND_H,(a1)
        move.l  d0,4(a1)
        addq.l  #8,a1
        addq.l  #2,a0
        add.l   d3,d2
        dbf     d1,.column
        lea     slices,a3
        move.w  #SLICES-1,slices_left

.slice: move.w  10(a3),d0                       ; how high the ground is there now: 256 as it is, more under a wave
        bsr     wave_at
        move.l  4(a3),d2                        ; lines a unit of height there, 16.16
        move.l  d2,d3
        mulu.l  d1,d3
        lsr.l   #8,d3                           ; D3: … with the wave
        moveq   #0,d4
        move.w  cam_h,d4
        mulu.l  d4,d2
        lsr.l   #4,d2
        add.l   #HORIZON<<16,d2                 ; D2: the line of height 0
        move.l  #GROUND_H,d4
        move.l  #128,d5
        bsr     heights_at

        move.l  (a3),d0                         ; the line across the map: from its left end (D7 across 16.16, D6 along 10.22),
        move.l  d0,d1                           ; A5 and A6 a column
        muls.l  head_cos,d0
        muls.l  head_sin,d1
        move.l  d0,d2
        divs.l  #(COLUMNS/2)*64,d2              ; (·.22 → 16.16)
        move.l  d2,a5
        move.l  d1,d3
        divs.l  #-(COLUMNS/2),d3
        move.l  d3,a6
        move.l  d1,d7
        sub.l   d0,d7
        asr.l   #6,d7
        asr.l   #1,d2
        add.l   d2,d7
        add.l   cam_u,d7
        move.l  d0,d6
        add.l   d1,d6
        asr.l   #1,d3
        add.l   d3,d6
        add.l   cam_v,d6
        moveq   #0,d0                           ; its haze, for two pixels
        move.w  8(a3),d0
        mulu.w  #$0101,d0
        move.w  d0,haze
        lea     12(a3),a3
        move.l  a3,-(sp)

        lea     height_map,a0
        lea     on_screen,a1
        lea     columns,a2
        lea     wide,a4
        moveq   #0,d2
        moveq   #0,d3
        moveq   #14,d5
        rept    COLUMNS
        move.l  d6,d0                           ; the point: along × 256 + across
        lsr.l   d5,d0
        move.l  d7,d1
        swap    d1
        move.b  d1,d0
        move.b  (a0,d0.l),d2                    ; its height …
        move.b  (a1,d2.w),d3                    ; … on the screen
        cmp.b   (a2),d3                         ; above all nearer?
        bhs.s   *+6
        bsr.w   rise
        addq.l  #8,a2
        add.l   a5,d7
        add.l   a6,d6
        endr
        move.l  (sp)+,a3
        subq.w  #1,slices_left
        bpl     .slice
        movem.l (sp)+,d0-d7/a0-a6
        rts

; A column (A2) whose ground rises to line D3, the point D0's colour: drawn from what was there up to it, by a jump into as many
; moves as there are lines (up to 32 at a time)
rise:   moveq   #0,d4
        move.b  (a2),d4
        move.b  d3,(a2)
        sub.w   d3,d4                           ; D4: how many lines
        move.w  (a4,d0.l*2),d1
        add.w   haze,d1
        move.l  4(a2),a3
        move.l  #-SW,d3
.more:  sub.w   #32,d4
        bhi     .many
        neg.w   d4
        jmp     .moves(pc,d4.w*4)
.moves: rept    32
        move.w  d1,(a3)
        add.l   d3,a3
        endr
        move.l  a3,4(a2)
        moveq   #0,d3
        rts
.many:  rept    32
        move.w  d1,(a3)
        add.l   d3,a3
        endr
        bra     .more

; D0 = a distance → D1 = how high the ground is there, 256 as it is: the waves the kick sent out
wave_at:
        movem.l d2-d5/a0-a1,-(sp)
        move.w  d0,d5
        move.l  #256,d1
        lea     waves,a0
        lea     bump(pc),a1
        moveq   #WAVES-1,d4
.wave:  move.w  (a0)+,d2
        move.w  (a0)+,d3
        beq.s   .next
        lsr.w   #4,d2
        sub.w   d5,d2
        bpl.s   .off
        neg.w   d2
.off:   cmp.w   #WAVE_WIDTH,d2
        bhs.s   .next
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        mulu.w  d3,d0
        lsr.l   #8,d0
        add.w   d0,d1
.next:  dbf     d4,.wave
        movem.l (sp)+,d2-d5/a0-a1
        rts
bump:   dc.b    255,254,251,246,240,232,222,212,200,188,175,162,149,136,123,111,99,88,78,68
        dc.b    59,51,44,38,32,27,23,19,16,13,11,9,7,6,5,4,3,2,1,0

; D2 = the line of height 0, D3 = lines a unit of height (16.16), D4 = the lowest line, D5 = how many heights (to 160)
; → on_screen: the line of each height, no lower than D4 and no higher than 0
heights_at:
        movem.l d0-d6/a0-a1,-(sp)
        lea     on_screen,a0
        move.l  d2,d0
        move.l  d4,d1
        swap    d1
        sub.l   d1,d0
        bmi.s   .seen
        divu.l  d3,d0                           ; those below the screen
        addq.l  #1,d0
        cmp.l   d5,d0
        bls.s   .below
        move.l  d5,d0
.below: move.l  d3,d1
        mulu.l  d0,d1
        sub.l   d1,d2
        sub.l   d0,d5
        move.w  d4,d1
        bsr     .same
        tst.l   d5
        beq     .done
.seen:  tst.l   d2
        bmi     .above
        move.l  d2,d0                           ; those on it: D0 of them
        divu.l  d3,d0
        addq.l  #1,d0
        cmp.l   d5,d0
        bls.s   .on
        move.l  d5,d0
.on:    sub.l   d0,d5
        move.w  d2,d1                           ; D2: the line, D1: its fraction; D4, D3: a step
        swap    d2
        move.l  d3,d4
        swap    d4
        neg.w   d0
        muls.w  #6,d0
        lea     .steps(pc),a1
        jmp     (a1,d0.w)
        rept    CAVE_HEIGHTS
        move.b  d2,(a0)+
        sub.w   d3,d1
        subx.w  d4,d2
        endr
.steps: tst.l   d5
        beq.s   .done
.above: move.l  d5,d0                           ; and those over it
        moveq   #0,d1
        bsr.s   .same
.done:  movem.l (sp)+,d0-d6/a0-a1
        rts
; D0 (1–160) times D1 at A0
.same:  neg.w   d0
        lea     .all(pc),a1
        jmp     (a1,d0.w*2)
        rept    CAVE_HEIGHTS
        move.b  d1,(a0)+
        endr
.all:   rts

; ── The cave ────────────────────────────────────────────────────────────

; The gates listen: each takes the shape of what is heard, but slowly (a 16th of the way a frame), so that it is the tone
; you see and not each sample. The wave is taken from where it goes up through zero, or it would be new each time. The four
; look at it from ever farther off, so that no two are the same. shapes: 0–2 · SOUND_MAX, the same on the left as on the right
gates_listen:
        movem.l d0-d7/a0-a4,-(sp)
        lea     tap,a3
        move.l  AUD+AUD_GLOBAL+AUD_TAP_POS,d1
        sub.l   #TAP_N-24,d1                    ; the oldest there is, and on to where it goes up through zero
        moveq   #127,d5
.seek:  and.l   #TAP_N-1,d1
        tst.w   (a3,d1.l*2)
        bpl.s   .notup
        move.l  d1,d2
        addq.l  #4,d2
        and.l   #TAP_N-1,d2
        tst.w   (a3,d2.l*2)
        bpl.s   .up
.notup: addq.l  #4,d1
        dbf     d5,.seek
.up:    lea     shapes,a0
        lea     shapes_soft,a4
        moveq   #0,d7                           ; D7: the gate
.gate:  move.l  d1,-(sp)
        lea     (ROUND*3/4)(a0),a1              ; A1: from the top, right round; A2: left round
        move.l  a1,a2
        move.w  d7,d6
        add.w   d6,d6
        addq.w  #6,d6
        ext.l   d6                              ; D6: samples a step
        moveq   #0,d4
.next:  and.l   #TAP_N-1,d1
        move.w  (a3,d1.l*2),d2                  ; (two samples, a little smoother)
        asr.w   #1,d2
        move.w  10(a3,d1.l*2),d3
        asr.w   #1,d3
        add.w   d3,d2
        cmp.w   #SOUND_MAX*256,d2
        ble.s   .notmore
        move.w  #SOUND_MAX*256,d2
.notmore:
        cmp.w   #-SOUND_MAX*256,d2
        bge.s   .notless
        move.w  #-SOUND_MAX*256,d2
.notless:
        move.w  (a4),d3
        sub.w   d3,d2
        asr.w   #4,d2
        add.w   d3,d2
        move.w  d2,(a4)+
        asr.w   #8,d2
        add.w   #SOUND_MAX,d2
        cmp.w   #ROUND/4,d4                     ; (right round: past the ring's end, from its start)
        bne.s   .in
        lea     -ROUND(a1),a1
.in:    move.b  d2,(a1)+
        move.b  d2,-(a2)
        add.l   d6,d1
        addq.w  #1,d4
        cmp.w   #ROUND/2,d4
        blo.s   .next
        move.l  (sp)+,d1
        lea     ROUND(a0),a0
        addq.w  #1,d7
        cmp.w   #GATES,d7
        blo     .gate
        movem.l (sp)+,d0-d7/a0-a4
        rts

cave:   movem.l d0-d7/a0-a6,-(sp)
        bsr     bend
        lea     columns,a1                      ; each direction: as far out as can be seen
        lea     polar+(((GROUND_H-1)*256)*2),a0
        move.w  #ROUND-1,d1
.column:
        move.w  #GROUND_H,(a1)
        move.l  a0,4(a1)
        addq.l  #8,a1
        addq.l  #2,a0
        dbf     d1,.column
        move.w  cave_v,d0                       ; the rings lie at whole points of the wall and come nearer with it, or it would
        add.w   #CAVE_NEAR,d0                   ; not glide but jump from one to the next; the farther off, the more between them
        move.w  d0,ring_row

.ring:  moveq   #0,d7
        move.w  ring_row,d7
        lsl.l   #8,d7
        move.l  cave_v,d0
        lsr.l   #8,d0
        sub.l   d0,d7                           ; D7: how far off, 24.8
        cmp.l   #CAVE_FAR<<8,d7
        bhs     .far
        move.l  #503316480,d3                   ; lines a unit in from the wall, 16.16: 88 / 3 / the distance
        divu.l  d7,d3
        move.l  d3,d2
        mulu.l  #(CAVE_R*13)/16,d2              ; to one side as the cave bends, the more the farther off, but the middle always
        swap    d2                              ; in it
        moveq   #0,d1
        move.w  bend_much,d1
        mulu.l  d7,d1
        swap    d1
        cmp.w   d2,d1
        bls.s   .inside
        move.w  d2,d1
.inside:
        cmp.w   #95,d1
        bls.s   .most
        moveq   #95,d1
.most:  mulu.w  #ROUND*4,d1
        lea     bends,a5
        add.l   d1,a5
        moveq   #0,d0
        move.w  bend_way,d0
        add.l   d0,d0
        add.l   d0,a5
        lsr.l   #8,d7                           ; D7: whole points off
        move.w  d7,d0
        bsr     wave_at
        sub.w   #256,d1                         ; (a wave is a quarter as high here as in the ground)
        lsr.w   #2,d1
        add.w   #256,d1
        move.l  d3,d2
        mulu.l  d1,d3
        lsr.l   #8,d3
        mulu.l  #CAVE_R,d2
        move.l  #CAVE_LOW,d4
        move.l  #CAVE_HEIGHTS,d5
        bsr     heights_at
        lsr.w   #3,d7
        lea     ring_haze,a0
        move.w  (a0,d7.w*2),haze
        move.w  ring_row,d1
        move.w  d1,d6
        and.l   #$FF,d1
        mulu.w  #ROUND*2,d1
        lea     rock,a0
        add.l   d1,a0
        lea     wide_rock,a4
        add.l   d1,a4
        add.l   d1,a4
        lea     on_screen,a1
        clr.w   passes
        and.w   #GATE-1,d6
        bne.s   .draw
        move.w  #1,passes                       ; a gate: its wall, and then the light round its hole
        bsr     gate_row
        lea     gate_wall,a4
        lea     GATE_IN(a1),a1
        move.w  surge,d0                        ; (it breathes with the kick)
        lsr.w   #6,d0
        ext.l   d0
        add.l   d0,a1

.draw:  move.l  a5,-(sp)
        lea     columns,a2
        moveq   #0,d2
        rept    ROUND
        move.b  (a0)+,d2
        moveq   #0,d3
        move.b  (a1,d2.w),d3                    ; how far from the middle that is
        add.w   (a5)+,d3
        cmp.w   (a2),d3
        bge.s   *+6
        bsr.w   close
        addq.l  #8,a2
        addq.l  #2,a4
        endr
        move.l  (sp)+,a5
        subq.w  #1,passes
        bmi.s   .drawn
        bsr     gate_row
        lea     gate_lights,a4
        add.l   d0,a4
        add.l   d0,a4
        lea     GATE_EDGE(a1),a1
        sub.w   #(SHADES*2)*$0101,haze          ; (it shines through the haze)
        bcc     .draw
        clr.w   haze
        bra     .draw

.drawn: move.w  ring_row,d0
        move.w  d0,d2
        sub.w   cave_v,d2
        moveq   #1,d1                           ; the next: 1 point on, 2, 4, 8 or 16, the coarser among the finer
        cmp.w   #16,d2
        blo.s   .next
        moveq   #2,d1
        cmp.w   #32,d2
        blo.s   .next
        moveq   #4,d1
        cmp.w   #64,d2
        blo.s   .next
        moveq   #8,d1
        cmp.w   #128,d2
        blo.s   .next
        moveq   #16,d1
.next:  add.w   d1,d0
        neg.w   d1
        and.w   d1,d0
        move.w  d0,ring_row
        bra     .ring

.far:   move.w  #(1+((HAZES-1)*SHADES))*$0101,d1 ; what is left in the middle: the haze at the end
        move.w  d1,-(sp)
        move.l  sp,a4
        clr.w   haze
        lea     columns,a2
        move.w  #ROUND-1,d5
.end:   moveq   #0,d3
        cmp.w   (a2),d3
        bge.s   .full
        bsr     close
.full:  addq.l  #8,a2
        dbf     d5,.end
        addq.l  #2,sp

        move.w  picture,d0                      ; laid out on the screen
        bsr     picture_at
        add.l   #PIC_TOP*SW,d0
        move.l  d0,a2
        move.w  middle_y,d0
        mulu.w  #MAP_W,d0
        moveq   #0,d1
        move.w  middle_x,d1
        add.l   d1,d0
        add.l   d0,d0
        lea     polar_map,a0
        add.l   d0,a0
        lea     polar+$10000,a1
        move.w  #SH-1,d7
.line:
        rept    COLUMNS
        move.w  (a0)+,d0
        move.w  (a1,d0.w*2),(a2)+
        endr
        lea     ((MAP_W-COLUMNS)*2)(a0),a0
        dbf     d7,.line
        movem.l (sp)+,d0-d7/a0-a6
        rts

; The gate at ring_row → A0 = its hole's shape, D0 = ROUND · its number
gate_row:
        move.w  ring_row,d0
        lsr.w   #6,d0
        and.l   #GATES-1,d0
        mulu.w  #ROUND,d0
        lea     shapes,a0
        add.l   d0,a0
        rts

; A direction (A2) whose wall comes in to D3 from the middle, its colour at A4: drawn from what was there in to it (as rise)
close:  tst.w   d3
        bpl.s   .in
        moveq   #0,d3
.in:    move.w  (a2),d4
        move.w  d3,(a2)
        sub.w   d3,d4
        beq     .none
        move.w  (a4),d1
        add.w   haze,d1
        move.l  4(a2),a3
        move.l  #-512,d3
.more:  sub.w   #32,d4
        bhi     .many
        neg.w   d4
        jmp     .moves(pc,d4.w*4)
.moves: rept    32
        move.w  d1,(a3)
        add.l   d3,a3
        endr
        move.l  a3,4(a2)
.none:  rts
.many:  rept    32
        move.w  d1,(a3)
        add.l   d3,a3
        endr
        bra     .more

; Where the cave goes: on along it, how much it bends (bend_much, 8.8 lines a point) and which way (bend_way, 0–159), and
; where its middle is on the screen. All of it slowly: it is the sound that is to move
bend:   movem.l d0-d1,-(sp)
        move.l  cave_v,d0
        add.l   #CAVE_SPEED,d0
        and.l   #$00FFFFFF,d0
        move.l  d0,cave_v
        move.l  frames,d0
        fmove.l d0,fp0
        fmove.x fp0,fp1
        fmul.s  #0.0023,fp1
        fsin.x  fp1,fp1
        fmul.s  #45.0,fp1
        fadd.s  #75.0,fp1
        fmove.l fp1,d1
        move.w  d1,bend_much
        fmul.s  #0.0016,fp0
        fsin.x  fp0,fp0
        fmul.s  #90.0,fp0
        fadd.s  #400.0,fp0
        fmove.l fp0,d1
        divu.w  #ROUND,d1
        swap    d1
        move.w  d1,bend_way
        moveq   #0,d0                           ; the middle: away from where it bends, as you look into it
        move.w  d1,d0
        fmove.l d0,fp1
        fmul.s  #0.0392699,fp1                  ; (· 2π / 160)
        fmove.x fp1,fp2
        fcos.x  fp1,fp1
        fsin.x  fp2,fp2
        fmul.s  #-16.0,fp1
        fmul.s  #-20.0,fp2
        fmove.l fp1,d0
        add.w   #(MAP_W-COLUMNS)/2,d0
        fmove.l fp2,d1
        add.w   #(MAP_H-SH)/2,d1
        move.w  d0,middle_x
        move.w  d1,middle_y
        movem.l (sp)+,d0-d1
        rts

; polar_map: for each place round the middle, two pixels wide, which direction (0–159) and how far from it (0–219), as a word
; less $8000; and the rock's colours, each twice in a word
make_polar:
        movem.l d0-d7/a0-a1,-(sp)
        lea     polar_map,a0
        move.l  #-(MAP_H/2),d7
.row:   move.l  #-(MAP_W/2),d6
.place: fmove.l d6,fp0                          ; its middle, pixels
        fadd.s  #0.5,fp0
        fadd.x  fp0,fp0
        fmove.l d7,fp1
        fadd.s  #0.5,fp1
        fmove.x fp0,fp2
        fmul.x  fp2,fp2
        fmove.x fp1,fp3
        fmul.x  fp3,fp3
        fadd.x  fp3,fp2
        fsqrt.x fp2,fp2
        fmul.s  #0.95,fp2
        fmove.l fp2,d1
        cmp.l   #GROUND_H-1,d1
        bls.s   .near
        move.l  #GROUND_H-1,d1
.near:  fabs.x  fp0                             ; the direction: in the first quarter, then as the signs say
        fabs.x  fp1,fp1
        fdiv.x  fp0,fp1
        fatan.x fp1,fp1
        fmul.s  #25.4647909,fp1                 ; (· 160 / 2π)
        fmove.l fp1,d0
        tst.l   d6
        bpl.s   .right
        neg.l   d0
        add.l   #ROUND/2,d0
.right: tst.l   d7
        bpl.s   .below
        neg.l   d0
.below: bpl.s   .whole
        add.l   #ROUND,d0
.whole: cmp.l   #ROUND,d0
        blo.s   .in
        sub.l   #ROUND,d0
.in:    lsl.w   #8,d1
        or.w    d0,d1
        eor.w   #$8000,d1
        move.w  d1,(a0)+
        addq.l  #1,d6
        cmp.l   #MAP_W/2,d6
        blt     .place
        addq.l  #1,d7
        cmp.l   #MAP_H/2,d7
        blt     .row
        lea     rock_colours,a0
        lea     wide_rock,a1
        move.w  #255,d7
.along: move.w  #ROUND-1,d6
.round: moveq   #0,d0
        move.b  (a0)+,d0
        addq.w  #1,d0
        mulu.w  #$0101,d0
        move.w  d0,(a1)
        move.w  d0,ROUND*2(a1)
        addq.l  #2,a1
        dbf     d6,.round
        lea     ROUND*2(a1),a1
        dbf     d7,.along
        lea     gate_lights,a0
        move.w  #(1+26)*$0101,d0
        moveq   #3,d7
.light: move.w  #ROUND-1,d6
.same:  move.w  d0,(a0)+
        dbf     d6,.same
        add.w   #$0101,d0
        dbf     d7,.light
        lea     gate_wall,a0
        move.w  #(1+3)*$0101,d0
        move.w  #ROUND-1,d6
.wall:  move.w  d0,(a0)+
        dbf     d6,.wall
        movem.l (sp)+,d0-d7/a0-a1
        rts

; ── The city ────────────────────────────────────────────────────────────

; The blocks, 32 × 32, laid out until they are 256 × 256 (so that a place wraps by itself), and the facades' colours, each
; twice in a word
make_city:
        movem.l d0-d2/a0-a2,-(sp)
        lea     blocks,a0
        lea     city_map,a1
        moveq   #0,d0
.block: move.w  d0,d1                           ; (D0: z · 256 + x)
        and.w   #$1F1F,d1
        move.w  d1,d2
        lsr.w   #3,d2
        and.w   #$3E0,d2
        and.w   #$1F,d1
        or.w    d1,d2
        move.b  (a0,d2.w),(a1)+
        addq.l  #1,d0
        cmp.l   #$10000,d0
        blo.s   .block
        lea     facade_bytes,a0
        lea     facades,a1
        move.l  #FACADE*8,d1
.wide:  moveq   #0,d0
        move.b  (a0)+,d0
        mulu.w  #$0101,d0
        move.w  d0,(a1)+
        subq.l  #1,d1
        bne.s   .wide
        movem.l (sp)+,d0-d2/a0-a2
        rts

city_begins:
        move.l  d0,-(sp)
        clr.l   city_t
        move.l  #$10000,city_x                  ; the middle of the avenue, which is two wide
        move.l  #$8000,city_z
        lea     windows,a0
        moveq   #WINDOWS-1,d0
.dark:  clr.w   (a0)+
        dbf     d0,.dark
        move.l  (sp)+,d0
        rts

; Where the camera is: on along the avenue, swaying a little; after a while it rises over the roofs. And the windows' light
city_move:
        movem.l d0-d3/a0,-(sp)
        addq.l  #1,city_t
        add.l   #CITY_SPEED,city_z
        move.l  city_t,d0                       ; D0: how far up, 0–256, slowly at first and at last
        sub.l   #CITY_UP,d0
        bpl.s   .rising
        moveq   #0,d0
.rising:
        cmp.l   #CITY_UP_N,d0
        bls.s   .notup
        move.l  #CITY_UP_N,d0
.notup: lsl.l   #8,d0
        divu.w  #CITY_UP_N,d0
        and.l   #$FFFF,d0
        move.l  #768,d1
        sub.l   d0,d1
        sub.l   d0,d1                           ; (3 − 2x)
        mulu.l  d0,d1
        mulu.l  d0,d1
        swap    d1
        moveq   #0,d0
        move.w  d1,d0
        move.l  d0,d1
        mulu.w  #CITY_RISE,d1
        lsr.l   #8,d1
        add.w   #CITY_LOW,d1
        move.w  d1,city_h
        move.l  d0,d1
        mulu.w  #CITY_TILT,d1
        lsr.l   #8,d1
        move.w  d1,sky_down
        move.w  #CITY_HORIZON,d2
        sub.w   d1,d2
        move.w  d2,horizon
        swap    d2
        clr.w   d2
        move.l  d2,horizon_16
        fmove.l city_t,fp0                      ; the way we look: to and fro, more so from up there
        fmul.s  #0.0041,fp0
        fsin.x  fp0
        fmove.l d0,fp1
        fmul.s  #0.0008,fp1
        fadd.s  #0.09,fp1
        fmul.x  fp1,fp0                         ; FP0: radians
        fmove.x fp0,fp1                         ; the sky turns as much
        fmul.s  #208.0,fp1
        fadd.s  #160.0,fp1
        fmove.l fp1,d1
        move.w  d1,sky_x
        fmove.x fp0,fp1
        fsin.x  fp0
        fcos.x  fp1,fp1
        fmove.x fp0,fp2                         ; the first ray: the way we look, less 79.5 / 104 of what is to the right
        fmove.x fp1,fp3
        fmul.s  #-0.764423,fp2
        fmul.s  #-0.764423,fp3
        fadd.x  fp0,fp3                         ; x: sin + k · cos
        fsub.x  fp1,fp2                         ; z: cos − k · sin, here less than nothing
        fmul.s  #268435456.0,fp3
        fmul.s  #-268435456.0,fp2
        fmove.l fp3,ray_x                       ; 4.28
        fmove.l fp2,d1
        move.l  d1,ray_z
        fmul.s  #2581110.15,fp1                 ; (2 ^ 28 / 104)
        fmul.s  #-2581110.15,fp0
        fmove.l fp1,ray_x_step
        fmove.l fp0,ray_z_step
        fmove.l city_t,fp0                      ; and a little from side to side
        fmul.s  #0.0029,fp0
        fsin.x  fp0
        fmul.s  #14000.0,fp0
        fadd.s  #65536.0,fp0
        fmove.l fp0,city_x
        move.w  mood,d1                         ; the windows: lit by a note, and then they stay so, less at dawn
        lsr.w   #1,d1
        move.w  #WINDOW_STAYS,d2
        sub.w   d1,d2
        lea     windows,a0
        moveq   #WINDOWS-1,d3
.window:
        move.w  (a0),d0
        cmp.w   d2,d0
        bls.s   .stays
        subq.w  #2,d0
.stays: move.w  d0,(a0)+
        dbf     d3,.window
        movem.l (sp)+,d0-d3/a0
        rts

; Its colours beside the mood's: the windows' 16 groups as lit as they are, and the masts' light, on and off
city_colours:
        movem.l d0-d7/a0-a4,-(sp)
        lea     windows,a3
        lea     mixed+(CC_WINDOW*4),a0
        lea     city_lit,a1
        lea     windows_now,a2
        moveq   #WINDOWS-1,d7
.group: moveq   #0,d0
        move.w  (a3)+,d0
        move.w  d7,d1                           ; (half of them a frame)
        add.w   frames+2,d1
        btst    #0,d1
        bne     .next
        movem.l d7/a0-a2,-(sp)
        moveq   #HAZES-1,d1
        move.l  #256,d6
        sub.l   d0,d6
        move.l  #$00FF00FF,d7
.haze:  move.l  (a0),d2
        move.l  (a1),d3
        move.l  d2,d4
        and.l   d7,d4
        move.l  d3,d5
        and.l   d7,d5
        mulu.l  d6,d4
        mulu.l  d0,d5
        add.l   d5,d4
        lsr.l   #8,d4
        and.l   d7,d4
        lsr.l   #8,d2
        and.l   d7,d2
        lsr.l   #8,d3
        and.l   d7,d3
        mulu.l  d6,d2
        mulu.l  d0,d3
        add.l   d3,d2
        and.l   #$FF00FF00,d2
        or.l    d4,d2
        move.l  d2,(a2)
        lea     SHADES*4(a0),a0
        lea     WINDOWS*4(a1),a1
        lea     WINDOWS*4(a2),a2
        dbf     d1,.haze
        movem.l (sp)+,d7/a0-a2
.next:  addq.l  #4,a0
        addq.l  #4,a1
        addq.l  #4,a2
        dbf     d7,.group
        lea     windows_now,a0
        lea     palette+4+(CC_WINDOW*4),a2
        moveq   #HAZES-1,d1
.set:   rept    WINDOWS
        move.l  (a0)+,(a2)+
        endr
        lea     ((SHADES-WINDOWS)*4)(a2),a2
        dbf     d1,.set
        btst    #5,frames+3
        beq.s   .on
        lea     mixed+(CC_ROOF*4),a0
        lea     palette+4+(CC_BEACON*4),a2
        moveq   #HAZES-1,d1
.off:   move.l  (a0),(a2)
        lea     SHADES*4(a0),a0
        lea     SHADES*4(a2),a2
        dbf     d1,.off
.on:    movem.l (sp)+,d0-d7/a0-a4
        rts

; The wet street, line by line: its colour (street), and where the moon is seen in it, the strip's middle and its edges
street_lines:
        movem.l d0-d7/a0-a4,-(sp)
        move.w  horizon,d7
        lea     street,a0
        lea     (a0,d7.w*2),a0
        lea     street_moon,a1
        lea     (a1,d7.w*2),a1
        lea     street_edge,a2
        lea     (a2,d7.w*2),a2
        lea     sine,a3
        lea     city_haze+(48*2*2),a4
        moveq   #0,d6                           ; D6: the camera's height · lines a block is high, 16.16
        move.w  city_h,d6
        mulu.l  #CITY_F<<8,d6
        move.l  frames,d5
        moveq   #1,d4                           ; D4: how many half lines under the horizon
.line:  move.l  d6,d0
        add.l   d0,d0
        divu.l  d4,d0                           ; D0: how far off
        cmp.l   #CITY_FAR,d0
        bls.s   .near
        move.l  #CITY_FAR,d0
.near:  move.l  d0,d1                           ; ripples: long ones that lie in the street, and short ones on them
        add.l   city_z,d1
        lsr.l   #8,d1
        add.w   d5,d1
        and.w   #$FF,d1
        move.b  (a3,d1.w),d1
        ext.w   d1
        move.w  d7,d2
        mulu.w  #83,d2
        sub.w   d5,d2
        sub.w   d5,d2
        and.w   #$FF,d2
        move.b  (a3,d2.w),d2
        ext.w   d2
        add.w   d2,d1                           ; D1: −254–254
        moveq   #15,d2
        lsr.l   d2,d0
        move.w  (a4,d0.w*2),d2                  ; D2: the haze there
        move.w  d2,d3
        add.w   #(1+CC_ROAD)*$0101,d3
        move.w  d3,(a0)
        move.w  d3,(a1)
        move.w  d3,(a2)
        move.w  surge,d0                        ; (more of them after a stroke of the kick)
        lsr.w   #1,d0
        add.w   d1,d0
        cmp.w   #130,d0
        blt.s   .still
        add.w   #$0101,(a0)
.still: cmp.w   #-60,d1
        blt.s   .nomoon
        move.w  #(1+CC_MOON1)*$0101,(a1)
        cmp.w   #30,d1
        blt.s   .nomoon
        move.w  #(1+CC_MOON2)*$0101,(a1)
        cmp.w   #90,d1
        blt.s   .nomoon
        move.w  #(1+CC_MOON1)*$0101,(a2)
.nomoon:
        addq.l  #2,a0
        addq.l  #2,a1
        addq.l  #2,a2
        addq.l  #2,d4
        addq.w  #1,d7
        cmp.w   #SH,d7
        blo     .line
        movem.l (sp)+,d0-d7/a0-a4
        rts

; Each column of the screen is a ray from us through the blocks, from one block's edge to the next. Where it meets a house
; its front is drawn from the street up to its roof, as much as is not behind what is drawn already, one of the facade's
; columns stretched; under it its mirror in the wet street; and over it the roof, if we are higher. So on until the ray is
; far off or the column full. Over the houses is the sky, which the blitter has put there
city:   movem.l d0-d7/a0-a6,-(sp)
        bsr     street_lines
        move.w  picture,d0
        bsr     picture_at
        add.l   #PIC_TOP*SW,d0
        move.l  d0,column_at
        clr.w   column
        move.w  #SH,d0
        sub.w   horizon,d0
        mulu.w  #20165,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        addq.w  #1,d0
        move.w  d0,slope_street

.column:
        lea     street,a0                       ; the street here: in the middle under the moon it is lit
        move.w  #320,d0
        sub.w   sky_x,d0
        lsr.w   #1,d0
        sub.w   column,d0
        bpl.s   .right
        neg.w   d0
.right: cmp.w   #8,d0
        bhi.s   .nomoon
        lea     street_edge,a0
        cmp.w   #4,d0
        bhi.s   .nomoon
        lea     street_moon,a0
.nomoon:
        move.l  a0,street_at
        move.l  ray_x,d2                        ; the ray, 16.16
        move.l  ray_z,d3
        moveq   #12,d0
        asr.l   d0,d2
        asr.l   d0,d3
        move.l  d2,way_x
        move.l  d3,way_z
        moveq   #0,d0                           ; D0: the block, z · 256 + x
        move.w  city_z,d0
        lsl.w   #8,d0
        move.b  city_x+1,d0
        moveq   #1,d6                           ; D4, D5: how far off the next edge is, across and along; A1, A2: and from
        moveq   #0,d1                           ; one to the next; D6, A3: the way
        move.w  city_x+2,d1
        tst.l   d2
        bpl.s   .east
        neg.l   d2
        moveq   #-1,d6
        bra.s   .across
.east:  neg.l   d1
        add.l   #$10000,d1
.across:
        cmp.l   #512,d2
        bhs.s   .xok
        move.l  #512,d2
.xok:   moveq   #-1,d4
        divu.l  d2,d4
        move.l  d4,a1
        mulu.l  d1,d2:d4
        clr.w   d4
        swap    d4
        swap    d2
        clr.w   d2
        add.l   d2,d4
        move.w  #256,a3
        moveq   #0,d1
        move.w  city_z+2,d1
        tst.l   d3
        bpl.s   .north
        neg.l   d3
        move.w  #-256,a3
        bra.s   .ahead
.north: neg.l   d1
        add.l   #$10000,d1
.ahead: cmp.l   #512,d3
        bhs.s   .zok
        move.l  #512,d3
.zok:   moveq   #-1,d5
        divu.l  d3,d5
        move.l  d5,a2
        mulu.l  d1,d2:d5
        clr.w   d5
        swap    d5
        swap    d2
        clr.w   d2
        add.l   d2,d5
        lea     city_map,a0
        move.l  #CITY_FAR,a4
        move.w  #SH,a5                          ; A5: the line drawn up to
        clr.w   slope
        move.w  slope_street,slope_down
        moveq   #0,d1

.step:  cmp.l   d5,d4
        bhs.s   .along
        move.l  d4,d7                           ; D7: how far off
        add.l   a1,d4
        add.b   d6,d0
        cmp.l   a4,d7
        bhs     .far
        move.b  (a0,d0.l),d1
        beq.s   .step
        moveq   #31,d2                          ; a house: D2: how much higher than we are, 8.8
        and.w   d1,d2
        lsl.w   #5,d2
        sub.w   city_h,d2
        bgt.s   .overx
        move.l  d4,d3                           ; lower: seen if its roof, where the ray leaves it, is over what is drawn
        cmp.l   d5,d4
        blo.s   .out0
        move.l  d5,d3
.out0:  lsr.l   #8,d3
        mulu.w  slope_down,d3
        lsr.l   #8,d3
        lsr.l   #4,d3
        add.w   d2,d3
        ble     .step
        moveq   #0,d3
        bra     .seen
.overx:  move.l  d7,d3                           ; (not higher than what is drawn hides there: not seen)
        lsr.l   #8,d3
        mulu.w  slope,d3
        lsr.l   #8,d3
        lsr.l   #4,d3
        cmp.w   d2,d3
        bge     .step
        moveq   #0,d3                          ; D3: 1 if its front faces us, 0 if we look along it
        bra.s   .seen
.along: move.l  d5,d7
        add.l   a2,d5
        add.w   a3,d0
        cmp.l   a4,d7
        bhs     .far
        move.b  (a0,d0.l),d1
        beq     .step
        moveq   #31,d2                          ; a house: D2: how much higher than we are, 8.8
        and.w   d1,d2
        lsl.w   #5,d2
        sub.w   city_h,d2
        bgt.s   .overz
        move.l  d4,d3                           ; lower: seen if its roof, where the ray leaves it, is over what is drawn
        cmp.l   d5,d4
        blo.s   .out1
        move.l  d5,d3
.out1:  lsr.l   #8,d3
        mulu.w  slope_down,d3
        lsr.l   #8,d3
        lsr.l   #4,d3
        add.w   d2,d3
        ble     .step
        moveq   #1,d3
        bra     .seen
.overz:  move.l  d7,d3                           ; (not higher than what is drawn hides there: not seen)
        lsr.l   #8,d3
        mulu.w  slope,d3
        lsr.l   #8,d3
        lsr.l   #4,d3
        cmp.w   d2,d3
        bge     .step
        moveq   #1,d3                          ; D3: 1 if its front faces us, 0 if we look along it
.seen:  movem.l d0/d4-d6/a1-a4,-(sp)
        ext.l   d2
        move.w  d1,house
        move.l  d7,d0                           ; the haze there, by half blocks
        moveq   #15,d1
        lsr.l   d1,d0
        lea     city_haze,a2
        lea     (a2,d0.w*2),a2
        move.w  (a2),wall_haze
        move.l  d7,d5
        lsr.l   #4,d5
        move.l  #CITY_F<<20,d4
        divu.l  d5,d4                           ; D4: lines a block, 24.8
        move.l  d4,block_lines
        move.l  d2,d6
        muls.l  d4,d6
        neg.l   d6
        add.l   horizon_16,d6                   ; D6: its top's line, 16.16
        move.l  d6,d0
        add.l   #$FFFF,d0
        swap    d0
        tst.w   d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,top
        cmp.w   a5,d0
        blt.s   .front
        tst.w   d2                              ; its front is not seen; its roof may be
        bgt     .done
        bra     .roof
.front: move.w  d2,higher
        moveq   #0,d5
        move.w  city_h,d5
        mulu.l  d4,d5
        add.l   horizon_16,d5                   ; D5: the street's line there, 16.16
        move.l  d7,d4
        lsr.l   #4,d4
        mulu.l  #5041,d4                        ; (64 · 16 · 1024 / 208, · 1024)
        lsr.l   #8,d4
        lsr.l   #2,d4                           ; D4: how much of the facade a line is, 16.16
        moveq   #0,d2                           ; D2: which size of it
        cmp.l   #5<<16,d7
        blo.s   .size
        moveq   #1,d2
        cmp.l   #10<<16,d7
        blo.s   .size
        moveq   #2,d2
        cmp.l   #18<<16,d7
        blo.s   .size
        moveq   #3,d2
.size:  lsr.l   d2,d4
        tst.w   d3                              ; where on it the ray meets it
        bne.s   .facing
        move.l  way_z,d0
        muls.l  d7,d0
        swap    d0
        add.w   city_z+2,d0
        bra.s   .place
.facing:
        move.l  way_x,d0
        muls.l  d7,d0
        swap    d0
        add.w   city_x+2,d0
.place: and.l   #$FFFF,d0
        move.w  d0,across
        moveq   #10,d1
        add.w   d2,d1
        lsr.l   d1,d0
        moveq   #9,d1
        sub.w   d2,d1
        lsl.l   d1,d0
        lea     sizes(pc),a1
        add.l   (a1,d2.w*4),d0
        moveq   #0,d1
        move.b  house+1,d1                      ; which facade: one of two, by the way it faces
        lsr.w   #5,d1
        and.w   #6,d1
        or.w    d3,d1
        mulu.l  #FACADE*2,d1
        add.l   d1,d0
        lea     facades,a1
        add.l   d0,a1                           ; A1: the column of it
        clr.w   mast_wide                       ; a tower has a mast in the middle of its front: a column wide, however far off
        tst.w   d3
        beq.s   .nomast
        moveq   #31,d0
        and.w   house,d0
        cmp.w   #CITY_TOWER,d0
        blo.s   .nomast
        lsr.l   #8,d7
        mulu.w  #320,d7
        lsr.l   #8,d7
        move.w  d7,mast_wide
.nomast:

        move.l  d5,d0                           ; the street in front of it, if that is seen
        swap    d0
        cmp.w   a5,d0
        bge     .wall
        move.w  d0,-(sp)
        move.l  d5,d1                           ; its mirror: as far down as it is high
        add.l   d5,d1
        sub.l   d6,d1
        swap    d1
        cmp.w   a5,d1
        blt.s   .mirror
        move.w  a5,d1
.mirror:
        sub.w   d0,d1
        ble.s   .nomirror
        move.w  d1,-(sp)
        movem.l d4-d5,-(sp)
        move.w  d0,d7
        mulu.w  #SW,d7
        move.l  column_at,a3
        add.l   d7,a3
        move.w  #SW,a4
        move.w  d1,d3                           ; D3: how many lines
        neg.w   d5                              ; (the part of a line to the next whole one)
        and.l   #$FFFF,d5
        mulu.l  d4,d0:d5
        swap    d5
        move.w  d5,d1
        move.w  96(a2),d5
        bsr     strip
        movem.l (sp)+,d4-d5
        move.w  (sp)+,d1
        move.w  (sp),d0
        add.w   d1,d0
.nomirror:
        move.w  a5,d3                           ; and the street between that and what is drawn
        sub.w   d0,d3
        ble.s   .nostreet
        bsr     street_strip
.nostreet:
        move.w  (sp)+,a5

.wall:  move.w  a5,d3                           ; the front, from below
        sub.w   top,d3
        ble     .roof2
        move.w  a5,d0
        subq.w  #1,d0
        move.w  d0,d7
        mulu.w  #SW,d7
        move.l  column_at,a3
        add.l   d7,a3
        move.w  #-SW,a4
        swap    d0
        clr.w   d0
        sub.l   d0,d5
        mulu.l  d4,d0:d5
        swap    d5
        move.w  d5,d1
        move.w  (a2),d5
        bsr     strip
        move.w  top,a5
        move.w  horizon,d0                      ; over the horizon: what is behind has to be higher the farther off it is
        sub.w   a5,d0
        ble.s   .low
        move.w  d0,d1
        mulu.w  #20165,d1                       ; (4096 · 1024 / 208)
        lsr.l   #8,d1
        lsr.l   #2,d1
        move.w  d1,slope                        ; blocks higher than we are a block off, 4.12
        and.l   #$FFFF,d0
        move.l  #31*32,d1                       ; farther off than this none is high enough
        sub.w   city_h,d1
        mulu.l  #CITY_F<<8,d1
        divu.l  d0,d1
        cmp.l   28(sp),d1
        bhs.s   .low
        move.l  d1,28(sp)                       ; (A4)
.low:   move.w  across,d0                       ; its mast
        sub.w   #$8000,d0
        bpl.s   .off
        neg.w   d0
.off:   cmp.w   mast_wide,d0
        bhs.s   .roof2
        bsr     mast
.roof2: move.w  higher,d2
        ble.s   .roof
        clr.w   slope_down                      ; (nothing lower is seen over this one)
        bra     .done

.roof:  movem.l (sp),d0/d4-d5                   ; the roof: to where the ray leaves it
        cmp.l   d5,d4
        blo.s   .leaves
        move.l  d5,d4
.leaves:
        lsr.l   #4,d4
        move.l  #CITY_F<<20,d5
        divu.l  d4,d5
        ext.l   d2
        neg.l   d2
        mulu.l  d5,d2
        add.l   horizon_16,d2
        swap    d2                              ; D2: its line there
        move.w  a5,d3
        sub.w   d2,d3
        ble.s   .changed
        move.w  a5,d0
        subq.w  #1,d0
        move.w  d2,a5
        mulu.w  #SW,d0
        move.l  column_at,a3
        add.l   d0,a3
        move.w  #(1+CC_ROOF)*$0101,d1
        add.w   wall_haze,d1
.tiles: move.w  d1,(a3)
        lea     -SW(a3),a3
        subq.w  #1,d3
        bne.s   .tiles
.changed:
        move.w  a5,d1                           ; under the horizon: what is behind has to be less far down the farther off it is
        sub.w   horizon,d1
        bgt.s   .down
        moveq   #0,d1
        bra.s   .flat
.down:  mulu.w  #20165,d1
        lsr.l   #8,d1
        lsr.l   #2,d1
        addq.w  #1,d1
.flat:  move.w  d1,slope_down                   ; blocks lower than we are a block off, 4.12
.done:  movem.l (sp)+,d0/d4-d6/a1-a4
        moveq   #0,d1
        cmp.w   #0,a5
        bgt     .step
        bra.s   .full

.far:   move.w  horizon,d0                      ; the street, as far as it goes
        move.w  a5,d3
        sub.w   d0,d3
        ble.s   .full
        bsr     street_strip
.full:  addq.l  #2,column_at
        move.l  ray_x_step,d0
        add.l   d0,ray_x
        move.l  ray_z_step,d0
        add.l   d0,ray_z
        addq.w  #1,column
        cmp.w   #COLUMNS,column
        blo     .column
        movem.l (sp)+,d0-d7/a0-a6
        rts
sizes:  dc.l    0,(64*256)*2,((64*256)+(32*128))*2,((64*256)+(32*128)+(16*64))*2

; D3 lines of a facade's column (A1) at A3, a line A4 on for each: D0, D1 = where in it, whole and part, D4 = how much a line
; is, 16.16, D5 = the haze
strip:  move.w  d4,d6
        move.l  d4,d7
        swap    d7
.more:  cmp.w   #32,d3
        ble.s   .last
        bsr.s   .lines
        sub.w   #32,d3
        bra.s   .more
.last:  moveq   #32,d2                          ; (14 bytes a line)
        sub.w   d3,d2
        move.w  d2,d3
        lsl.w   #3,d3
        sub.w   d2,d3
        add.w   d3,d3
        lea     .lines(pc),a6
        jmp     (a6,d3.w)
.lines: rept    32
        move.w  (a1,d0.w*2),d2
        add.w   d5,d2
        move.w  d2,(a3)
        add.l   a4,a3
        add.w   d6,d1
        addx.w  d7,d0
        endr
        rts

; D3 lines of the street from line D0
street_strip:
        move.l  street_at,a6
        lea     (a6,d0.w*2),a6
        mulu.w  #SW,d0
        move.l  column_at,a3
        add.l   d0,a3
        move.w  #SW,a4
.more:  sub.w   #32,d3
        bgt.s   .many
        neg.w   d3
        jmp     .lines(pc,d3.w*4)
.many:  bsr.s   .lines
        bra.s   .more
.lines: rept    32
        move.w  (a6)+,(a3)
        add.l   a4,a3
        endr
        rts

; A mast on the tower just drawn, from its top (A5): a quarter of a block high, a light on it
mast:   move.l  block_lines,d3
        lsr.l   #8,d3
        lsr.l   #2,d3
        cmp.w   a5,d3
        ble.s   .high
        move.w  a5,d3
.high:  subq.w  #2,d3
        ble.s   .none
        move.w  a5,d0
        subq.w  #1,d0
        mulu.w  #SW,d0
        move.l  column_at,a3
        add.l   d0,a3
        move.w  #(1+CC_EDGE)*$0101,d1
        add.w   wall_haze,d1
.up:    move.w  d1,(a3)
        lea     -SW(a3),a3
        subq.w  #1,d3
        bne.s   .up
        move.w  #(1+CC_BEACON)*$0101,d1
        move.w  d1,(a3)
        move.w  d1,-SW(a3)
.none:  rts

; ── The sea ─────────────────────────────────────────────────────────────

; What the drops are made of, once: the fields of the six and of the swelling, each for a middle on a pixel and between two
; cells, (1 − r² / R²)² of METAL_STRONG, and the shades twice in a word
make_sea:
        movem.l d0-d7/a0-a4,-(sp)
        lea     fields,a0
        lea     fields_at,a1
        lea     spans,a4
        lea     moves,a2
        moveq   #DROPS-1,d7
.drop:  move.l  (a2),d0
        lea     28(a2),a2
        fmove.s #4096.0,fp3
        bsr     .both
        dbf     d7,.drop
        moveq   #1,d6
.swell: move.l  #SWELL_R,d0
        move.l  d6,d1
        lsl.l   #8,d1                           ; (each a sixteenth more)
        fmove.l d1,fp3
        bsr     .both
        addq.l  #1,d6
        cmp.l   #SWELLS,d6
        bls.s   .swell
        lea     metal_bytes,a0
        lea     metal,a1
        move.l  #$10000,d1
.wide:  moveq   #0,d0
        move.b  (a0)+,d0
        mulu.w  #$0101,d0
        move.w  d0,(a1)+
        subq.l  #1,d1
        bne.s   .wide
        lea     mirror,a0                       ; what each colour is in the water, and in the sun's strip on it
        lea     mirror_sun,a1
        moveq   #0,d0
.colour:
        moveq   #0,d1
        move.w  #C_GLINT*$0101,d2
        tst.w   d0
        beq.s   .set
        cmp.w   #METALS,d0
        bhi.s   .nometal
        move.w  d0,d1
        add.w   #METALS,d1
        mulu.w  #$0101,d1
        move.w  d1,d2
        bra.s   .set
.nometal:
        cmp.w   #C_SUN,d0
        bne.s   .set
        move.w  #C_SUN_MIRROR*$0101,d1
        move.w  d1,d2
.set:   move.w  d1,(a0)+
        move.w  d2,(a1)+
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .colour
        movem.l (sp)+,d0-d7/a0-a4
        rts
; D0 = the radius, FP3 = how strong: both its fields at A0, where they are at (A1)
.both:  moveq   #0,d1
        bsr.s   .field
        moveq   #1,d1
.field: move.l  a0,(a1)+
        move.l  a4,(a1)+                        ; (and its lines' spans)
        move.l  d0,d2
        mulu.l  d0,d2                           ; D2: R²
        fmove.l d2,fp1
        fmul.x  fp1,fp1
        fmove.x fp3,fp2
        fdiv.x  fp1,fp2                         ; FP2: how strong / R⁴
        move.l  d0,d3
        neg.l   d3                              ; D3: the line
.line:  move.l  d3,d4
        muls.l  d3,d4
        neg.l   d4
        add.l   d2,d4                           ; D4: R² − y²
        move.l  d0,d5
        addq.l  #2,d5
        neg.l   d5
        sub.l   d1,d5                           ; D5: x, two pixels a cell
.cell:  move.l  d5,-(sp)
        muls.l  d5,d5
        neg.l   d5
        add.l   d4,d5
        bpl.s   .in
        moveq   #0,d5
.in:    fmove.l d5,fp0
        fmul.x  fp0,fp0
        fmul.x  fp2,fp0
        fmove.l fp0,d5
        move.w  d5,(a0)+
        move.l  (sp)+,d5
        addq.l  #2,d5
        cmp.l   d0,d5
        ble.s   .cell
        movem.l d0-d2/a0,-(sp)                  ; the line's span, longs: from the first that is not nothing to the last
        addq.w  #2,d0
        lsr.w   #1,d0                           ; D0: longs a line (R + 2 cells, in both)
        move.w  d0,d2
.after: tst.l   -(a0)
        bne.s   .last
        subq.w  #1,d2
        bne.s   .after
        bra.s   .empty
.last:  move.l  12(sp),a0
        move.w  d0,d1
        lsl.w   #2,d1
        sub.w   d1,a0
        moveq   #0,d1
.before:
        tst.l   (a0)+
        bne.s   .first
        addq.w  #1,d1
        bra.s   .before
.first: sub.w   d1,d2
        bra.s   .span
.empty: moveq   #0,d1
.span:  lsl.w   #2,d1
        move.w  d1,(a4)+                        ; where it starts, bytes
        moveq   #32,d0
        sub.w   d2,d0
        lsl.w   #2,d0
        move.w  d0,(a4)+                        ; where to jump in among 32 longs
        add.w   d2,d2
        move.w  d2,(a4)+                        ; how many cells
        movem.l (sp)+,d0-d2/a0
        addq.l  #1,d3
        cmp.l   d0,d3
        ble     .line
        rts

; D0 = a picture's address: the stars copied into it, begun
sea_stars:
        movem.l d0/a0,-(sp)
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        add.l   #PIC_TOP*SW,d0
        move.l  d0,BLT_DST(a0)
        move.l  #sea_sky,BLT_SRC(a0)
        move.l  #SW,BLT_SRC_STRIDE(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        move.w  #SEA_LINE,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

; D0 = a picture's address: the sun copied into it, as much as is over the sea, when the stars are there
sea_sun:
        movem.l d0-d2/a0,-(sp)
        moveq   #0,d1
        move.w  sun_y,d1
        moveq   #0,d2
        move.w  #SEA_LINE,d2
        sub.w   d1,d2
        ble.s   .down
        cmp.w   #SUN_W,d2
        bls.s   .whole
        moveq   #SUN_W,d2
.whole: lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        add.w   #PIC_TOP,d1
        mulu.w  #SW,d1
        add.l   d1,d0
        add.l   #(SW-SUN_W)/2,d0
        move.l  d0,BLT_DST(a0)
        move.l  #sun,BLT_SRC(a0)
        move.l  #SUN_W,BLT_SRC_STRIDE(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SUN_W,BLT_W(a0)
        move.w  d2,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
.down:  movem.l (sp)+,d0-d2/a0
        rts

; The drops move, their fields are added up, made into heights, and each cell that is metal gets the shade that is mirrored
; where it slopes so. Then the water mirrors all of it
sea:    movem.l d0-d7/a0-a6,-(sp)
        addq.l  #1,sea_t
        move.l  sea_t,d0                        ; the sun: down behind the sea in half a minute
        move.l  d0,d1
        mulu.w  #38,d1
        moveq   #10,d2
        lsr.l   d2,d1
        add.w   #56,d1
        move.w  d1,sun_y
        fmove.l d0,fp7
        lea     moves,a5
        lea     swell,a4
        move.w  #SEA_LINE,first_row
        clr.w   last_row
        lea     reach,a0
        move.w  #FIELD_H-1,d0
        move.l  #FIELD_W<<16,d1
.nothing:
        move.l  d1,(a0)+
        dbf     d0,.nothing
        moveq   #0,d7                           ; D7: which drop
.drop:  move.l  (a5)+,d6                        ; D6: its radius
        fmove.x fp7,fp0
        fmul.s  (a5)+,fp0
        fadd.s  (a5)+,fp0
        fsin.x  fp0
        fmove.x fp7,fp1
        fmul.s  (a5)+,fp1
        fadd.s  (a5)+,fp1
        fmove.x fp1,fp2
        fmul.s  #0.6,fp2
        fsin.x  fp2,fp2
        fmul.s  #18.0,fp2
        fcos.x  fp1,fp1
        fmul.s  (a5)+,fp0
        fadd.x  fp2,fp0
        fadd.s  #160.0,fp0
        fmul.s  (a5)+,fp1
        fadd.s  #63.0,fp1
        fmove.l fp0,d4                          ; D4, D5: its middle
        fmove.l fp1,d5
        move.w  d5,d0                           ; the lines there is metal on
        sub.w   d6,d0
        cmp.w   first_row,d0
        bge.s   .notfirst
        move.w  d0,first_row
.notfirst:
        move.w  d5,d0
        add.w   d6,d0
        cmp.w   last_row,d0
        ble.s   .notlast
        move.w  d0,last_row
.notlast:
        lea     fields_at,a1
        move.w  d7,d0
        lsl.w   #4,d0
        add.w   d0,a1
        bsr     add_field
        move.w  (a4),d0                         ; and more, if it swells
        beq.s   .still
        subq.w  #1,(a4)
        sub.w   #SWELLS*16,d0                   ; over this: it rises, two frames a step
        bls.s   .falls
        addq.w  #1,d0
        lsr.w   #1,d0
        neg.w   d0
        addq.w  #SWELLS-1,d0
        bmi.s   .still
        bra.s   .more
.falls: add.w   #(SWELLS*16)-1,d0               ; and then slowly falls, sixteen a step
        lsr.w   #4,d0
.more:  lea     fields_at+(DROPS*16),a1
        lsl.w   #4,d0
        add.w   d0,a1
        move.l  #SWELL_R,d6
        bsr     add_field
.still: addq.l  #2,a4
        addq.w  #1,d7
        cmp.w   #DROPS,d7
        blo     .drop

        move.w  picture,d0                      ; (the next picture's stars are copied by now)
        addq.w  #1,d0
        bsr     picture_at
        bsr     sea_sun

        move.w  first_row,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,first_row
        move.w  last_row,d1
        cmp.w   #SEA_LINE-1,d1
        ble.s   .bottom
        move.w  #SEA_LINE-1,d1
.bottom:
        sub.w   d0,d1
        move.w  d1,rows
        move.w  d0,d2                           ; the heights, from one line over to one under, where there is a field
        add.w   #FIELD_TOP-1,d2
        lea     reach,a5
        lea     (a5,d2.w*4),a5
        mulu.w  #FIELD_B,d2
        lea     field+((FIELD_LEFT-1)*2),a3
        add.l   d2,a3
        lea     height,a1
        lea     heights,a4
        move.w  d1,d7
        addq.w  #2,d7
        moveq   #HEIGHT_W/2,d6
        add.w   d6,d6
.row:   move.w  (a5)+,d2                        ; D2: from which cell, D3: how many
        move.w  (a5)+,d3
        sub.w   #FIELD_LEFT-1,d2
        bpl.s   .from
        moveq   #0,d2
.from:  sub.w   #FIELD_LEFT-1,d3
        cmp.w   d6,d3
        ble.s   .to
        move.w  d6,d3
.to:    sub.w   d2,d3
        ble     .none
        lea     (a3,d2.w*2),a0
        lea     (a4,d2.w*2),a2
        neg.w   d3                              ; (six bytes a cell)
        add.w   d6,d3
        move.w  d3,d0
        add.w   d3,d3
        add.w   d0,d3
        add.w   d3,d3
        lea     .cells(pc),a6
        jmp     (a6,d3.w)
.cells: rept    HEIGHT_W
        move.w  (a0)+,d0
        move.w  (a1,d0.w*2),(a2)+
        endr
.none:  lea     FIELD_B(a3),a3
        lea     HEIGHT_B(a4),a4
        dbf     d7,.row

        lea     BLT,a0                          ; the fields are done with: cleared by the blitter for the next frame
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  #field,BLT_DST(a0)
        move.l  #FIELD_B,BLT_DST_STRIDE(a0)
        move.w  #FIELD_B,BLT_W(a0)
        move.w  #FIELD_H,BLT_H(a0)
        clr.l   BLT_FILL_COLOR(a0)
        move.w  #BLT_8BIT,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)

        move.w  picture,d0
        bsr     picture_at
        add.l   #PIC_TOP*SW,d0
        move.l  d0,a4                           ; A4: the picture
        move.w  first_row,d0
        lea     reach+(FIELD_TOP*4),a6
        lea     (a6,d0.w*4),a6
        mulu.w  #SW,d0
        lea     (a4,d0.l),a1
        lea     heights+HEIGHT_B+2,a5
        lea     metal+$10000,a2
        move.w  #METAL_EDGE,d7                  ; D7: as high as this it is metal; a little lower after a stroke of the kick
        move.w  surge,d0
        sub.w   d0,d7
        move.w  rows,d6
.line:  move.w  (a6)+,d2                        ; D2: from which cell, D3: to which
        move.w  (a6)+,d3
        sub.w   #FIELD_LEFT,d2
        bpl.s   .left
        moveq   #0,d2
.left:  sub.w   #FIELD_LEFT,d3
        cmp.w   #COLUMNS,d3
        ble.s   .right
        move.w  #COLUMNS,d3
.right: sub.w   d2,d3
        ble     .empty
        lea     (a5,d2.w*2),a0
        lea     (a1,d2.w*2),a3
        neg.w   d3                              ; (32 bytes a cell)
        add.w   #COLUMNS,d3
        lsl.w   #5,d3
        lea     .shades(pc),a4
        jmp     (a4,d3.w)
.shades:
        rept    COLUMNS
        move.w  (a0)+,d0
        cmp.w   d7,d0
        blo.s   *+26
        move.w  (a0),d0                         ; how it slopes across, and up
        sub.w   -4(a0),d0
        move.w  (HEIGHT_B-2)(a0),d1
        sub.w   (-HEIGHT_B-2)(a0),d1
        lsl.w   #5,d1
        lsr.w   #4,d0
        move.b  d0,d1
        move.w  (a2,d1.w*2),(a3)
        addq.l  #2,a3
        endr
.empty: lea     HEIGHT_B(a5),a5
        lea     SW(a1),a1
        dbf     d6,.line

        move.w  picture,d0
        bsr     picture_at
        add.l   #PIC_TOP*SW,d0
        move.l  d0,a4
        move.l  a4,a3
        add.l   #SEA_LINE*SW,a3                 ; the water: line by line what is over it, twice as steep, and unsteady
        moveq   #0,d7                           ; D7: how far down
        lea     sine,a5
.water: move.w  d7,d0
        mulu.w  #77,d0
        move.l  frames,d1
        add.w   d1,d0
        add.w   d1,d0
        and.w   #$FF,d0
        move.b  (a5,d0.w),d0
        ext.w   d0                              ; D0: −127–127
        move.w  d0,d2
        move.w  d7,d1
        addq.w  #6,d1
        muls.w  d1,d0
        asr.l   #8,d0
        asr.l   #2,d0
        move.w  d7,d1
        mulu.w  #9,d1
        lsr.w   #2,d1
        add.w   d0,d1
        bpl.s   .over
        moveq   #0,d1
.over:  move.w  #SEA_LINE-1,d0
        sub.w   d1,d0
        mulu.w  #SW,d0
        lea     (a4,d0.l),a0
        moveq   #0,d4                           ; D4: half as wide as the sun's strip is there, if it is up
        move.w  #SEA_LINE,d1
        sub.w   sun_y,d1
        ble.s   .nosun
        lsr.w   #3,d1
        move.w  d7,d0
        lsr.w   #3,d0
        add.w   d0,d1
        asr.w   #4,d2
        add.w   d2,d1
        ble.s   .nosun
        cmp.w   #30,d1
        bls.s   .strip
        moveq   #30,d1
.strip: move.w  d1,d4
.nosun: lea     mirror,a1
        move.w  #COLUMNS/2,d1
        sub.w   d4,d1
        move.w  d1,d5
        bsr     mirrored
        lea     mirror_sun,a1
        move.w  d4,d1
        add.w   d1,d1
        bsr     mirrored
        lea     mirror,a1
        move.w  d5,d1
        bsr     mirrored
        addq.w  #1,d7
        cmp.w   #SH-SEA_LINE,d7
        blo     .water
        movem.l (sp)+,d0-d7/a0-a6
        rts

; D1 cells of the picture at A0 as the water has them (A1), to A3
mirrored:
        move.w  #COLUMNS,d0
        sub.w   d1,d0
        moveq   #0,d2
        lea     .cells(pc),a2
        lsl.w   #3,d0
        jmp     (a2,d0.w)
.cells: rept    COLUMNS
        move.b  (a0),d2
        addq.l  #2,a0
        move.w  (a1,d2.w*2),(a3)+
        endr
        rts

; A drop's field, one of the two at (A1), its middle at D4, D5, its radius D6, added to the others, each line from where there
; is something to where it ends; and how far that reaches (reach)
add_field:
        movem.l d0-d7/a0-a5,-(sp)
        moveq   #1,d0
        and.w   d4,d0
        lea     (a1,d0.w*8),a1
        move.l  (a1)+,a0                        ; A0: the field
        move.l  (a1),a2                         ; A2: its spans
        sub.w   d6,d5
        add.w   #FIELD_TOP,d5                   ; D5: the line
        lea     reach,a5
        lea     (a5,d5.w*4),a5
        mulu.w  #FIELD_B,d5
        asr.w   #1,d4
        move.w  d6,d2
        lsr.w   #1,d2
        addq.w  #1,d2                           ; D2: longs a line, half as many as cells: R / 2 + 1
        sub.w   d2,d4
        add.w   #FIELD_LEFT,d4                  ; D4: the first cell
        moveq   #0,d0
        move.w  d4,d0
        add.l   d0,d0
        add.l   d5,d0
        lea     field,a1
        add.l   d0,a1
        moveq   #0,d5
        move.w  d2,d5
        lsl.w   #2,d5
        move.w  d6,d7
        add.w   d7,d7                           ; D7: 2 R + 1 lines
.line:  move.w  (a2)+,d0
        move.w  (a2)+,d1
        lea     (a0,d0.w),a3
        lea     (a1,d0.w),a4
        lsr.w   #1,d0
        add.w   d4,d0
        cmp.w   (a5),d0
        bhs.s   .notfirst
        move.w  d0,(a5)
.notfirst:
        addq.l  #2,a5
        add.w   (a2)+,d0
        cmp.w   (a5),d0
        bls.s   .notlast
        move.w  d0,(a5)
.notlast:
        addq.l  #2,a5
        jmp     .longs(pc,d1.w)
.longs: rept    32
        move.l  (a3)+,d0
        add.l   d0,(a4)+
        endr
        add.l   d5,a0
        lea     FIELD_B(a1),a1
        dbf     d7,.line
        movem.l (sp)+,d0-d7/a0-a5
        rts

; The end's texts: the one the song asks for, two lines of four sprites each, coming and going softly
cards:  movem.l d0-d3/a0,-(sp)
        move.w  card_light,d0
        move.w  card,d1
        cmp.w   card_to,d1
        beq.s   .this
        subq.w  #6,d0                           ; another: this one goes first
        bpl.s   .set
        move.w  card_to,card
        moveq   #0,d0
        bra.s   .set
.this:  addq.w  #4,d0
        cmp.w   #255,d0
        bls.s   .set
        move.w  #255,d0
.set:   move.w  d0,card_light
        lea     letter_sprites,a0
        moveq   #0,d3
.sprite:
        clr.w   SPR_CTRL(a0)
        move.w  card,d1
        beq.s   .none
        cmp.w   #8,d3
        bhs.s   .none
        tst.w   d0
        beq.s   .none
        subq.w  #1,d1
        lsl.w   #3,d1
        add.w   d3,d1
        mulu.w  #64*16,d1
        add.l   #card_lines,d1
        move.w  d3,d2                           ; its place: the third part of the screen under the horizon
        and.w   #3,d2
        lsl.w   #6,d2
        add.w   #(SW-256)/2,d2
        swap    d2
        clr.w   d2
        move.l  d2,SPR_X(a0)
        move.l  #142<<16,d2
        cmp.w   #4,d3
        blo.s   .upper
        move.l  #155<<16,d2
.upper: move.l  d2,SPR_Y(a0)
        move.l  d1,SPR_IMAGE(a0)
        move.l  #(64<<16)|16,SPR_W(a0)
        move.w  #255,d2
        sub.w   d0,d2
        move.w  d2,SPR_ALPHA(a0)
        move.w  #PRIO1,SPR_CTRL(a0)
.none:  lea     VID_SPRITE_SIZE(a0),a0
        addq.w  #1,d3
        cmp.w   #TITLE_N,d3
        blo.s   .sprite
        movem.l (sp)+,d0-d3/a0
        rts

        data
        even
song:           incbin  "echovalley.n68s"
                even
height_map:     incbin  "heights.bin"
colour_map:     incbin  "colours.bin"
palettes:       incbin  "palettes.bin"
skies:          incbin  "sky.bin"
sky_picture:    incbin  "skypic.bin"
path:           incbin  "path.bin"
slices:         incbin  "slices.bin"
rock:           incbin  "rock.bin"
rock_colours:   incbin  "rockcol.bin"
ring_haze:      incbin  "ringhaze.bin"
bends:          incbin  "bends.bin"
city_sky:       incbin  "citysky.bin"
blocks:         incbin  "city.bin"
facade_bytes:   incbin  "facades.bin"
city_lit:       incbin  "citylit.bin"
city_haze:      incbin  "cityhaze.bin"
sine:           incbin  "sine.bin"
sea_sky:        incbin  "seasky.bin"
sea_lines:      incbin  "sealines.bin"
sun:            incbin  "sun.bin"
metal_bytes:    incbin  "metal.bin"
height:         incbin  "height.bin"
moves:          incbin  "moves.bin"
card_lines:     incbin  "cards.bin"
letters:        incbin  "letters.bin"
                even

        bss
        even
frames:         ds.l    1
cam_u:          ds.l    1                       ; the camera: across the map, 16.16 …
cam_v:          ds.l    1                       ; … along it, 10.22 …
heading:        ds.l    1                       ; … the way it faces, radians …
lean:           ds.l    1                       ; (both floats)
head_sin:       ds.l    1                       ; … its sine and cosine · 16384 …
head_cos:       ds.l    1
roll:           ds.l    1                       ; … how it leans, lines a column 16.16 …
cam_h:          ds.w    1                       ; … and its height, 12.4
sky_x:          ds.w    1                       ; the sky picture's column shown first
picture:        ds.w    1                       ; the picture drawn in, 0–2
haze:           ds.w    1
slices_left:    ds.w    1
heard_kick:     ds.w    1                       ; how many there had been
heard_snare:    ds.w    1
heard_arp:      ds.w    1
heard_marker:   ds.w    1
heard_bell:     ds.w    1
wave_next:      ds.w    1
waves:          ds.w    WAVES*2                 ; how far out (12.4), how high (256: twice the ground's height)
surge:          ds.w    1
shake:          ds.w    1
glow:           ds.w    4                       ; the villages' lights, 0–256
mood:           ds.w    1                       ; 0 dusk – 256 night …
mood_to:        ds.w    1                       ; … on its way to this …
mood_done:      ds.w    1                       ; … and the one the colours are made for …
sky_done:       ds.w    1                       ; … and the sky's
title_on:       ds.w    1
held:           ds.w    1                       ; Space or a mouse button is down
skipped:        ds.w    1                       ; the part was jumped to
scene:          ds.w    1
no_sky:         ds.w    1                       ; 1: the next picture has no sky yet
veil:           ds.w    1                       ; how thick, 0–256 …
veil_to:        ds.w    1                       ; … and is to be
passes:         ds.w    1                       ; as many more times a ring is drawn
ring_row:       ds.w    1                       ; the wall's point it lies at
bend_much:      ds.w    1
bend_way:       ds.w    1
middle_x:       ds.w    1                       ; the place in polar_map that is the screen's top left
middle_y:       ds.w    1
sky_down:       ds.w    1                       ; the sky's line shown first: more when we look down
horizon:        ds.w    1                       ; the city's: its line
city_h:         ds.w    1                       ; the camera's height, blocks 8.8
column:         ds.w    1
house:          ds.w    1                       ; the one being drawn: its byte …
higher:         ds.w    1                       ; … how much higher than the camera, 8.8 …
top:            ds.w    1                       ; … its top's line …
wall_haze:      ds.w    1
slope:          ds.w    1                       ; what is seen of a house has to be over this, 4.12 blocks a block off: up …
slope_down:     ds.w    1                       ; … or down
slope_street:   ds.w    1                       ; (down to the screen's last line)
mast_wide:      ds.w    1                       ; half of it, as across; 0 none
across:         ds.w    1                       ; … and where on its front the ray meets it, 0.16
windows:        ds.w    WINDOWS                 ; how lit each group is, 0–256
sky_rows:       ds.w    1                       ; how many lines have colours of their own
sun_y:          ds.w    1                       ; the sun's first line over the sea
swell:          ds.w    DROPS                   ; how far each drop is in its swelling, 0: not at all
first_row:      ds.w    1                       ; the lines there may be metal on …
last_row:       ds.w    1
rows:           ds.w    1                       ; … and how many, less one
card:           ds.w    1                       ; the text shown, 0 none …
card_to:        ds.w    1                       ; … the one it is to be …
card_light:     ds.w    1                       ; … and how much of it is seen, 0–255
letter_light:   ds.w    TITLE_N
                even
sea_t:          ds.l    1                       ; frames at the sea
city_t:         ds.l    1                       ; frames in the city
city_x:         ds.l    1                       ; the camera, blocks 16.16
city_z:         ds.l    1
horizon_16:     ds.l    1
ray_x:          ds.l    1                       ; the column's ray, 4.28, and from one column to the next
ray_z:          ds.l    1
ray_x_step:     ds.l    1
ray_z_step:     ds.l    1
way_x:          ds.l    1                       ; the ray, 16.16
way_z:          ds.l    1
block_lines:    ds.l    1                       ; how many lines a block is there, 24.8
column_at:      ds.l    1                       ; the column's first line in the picture
street_at:      ds.l    1                       ; the street's colours there
cave_v:         ds.l    1                       ; along the cave, 16.16
sky_list:       ds.l    1
veil_colour:    ds.l    1
letter_sprites: ds.b    TITLE_N*VID_SPRITE_SIZE
palette:        ds.l    256
mixed:          ds.l    (HAZES*SHADES)+HAZES
windows_now:    ds.l    HAZES*WINDOWS
sky_now:        ds.l    SEA_ROWS*3
list_a:         ds.l    ((SEA_ROWS*3)+1)*2
list_b:         ds.l    ((SEA_ROWS*3)+1)*2
on_screen:      ds.b    CAVE_HEIGHTS
columns:        ds.l    COLUMNS*2               ; each: the line its ground is up to (B), and where the next one is drawn (L)
wide:           ds.w    MAP_SIZE
sky_veiled:     ds.l    SEA_ROWS*3
tap:            ds.w    TAP_N+8
shapes:         ds.b    GATES*ROUND
shapes_soft:    ds.w    GATES*(ROUND/2)
wide_rock:      ds.w    ROUND*2*256
gate_lights:    ds.w    ROUND*4
gate_wall:      ds.w    ROUND
polar_map:      ds.w    MAP_W*MAP_H
polar:          ds.w    256*256
street:         ds.w    SH
street_moon:    ds.w    SH
street_edge:    ds.w    SH
city_map:       ds.b    65536
facades:        ds.w    FACADE*8
mirror:         ds.w    256
mirror_sun:     ds.w    256
metal:          ds.w    65536
fields_at:      ds.l    (DROPS+SWELLS)*4        ; each: the field and its spans, on a pixel and between two
spans:          ds.w    (DROPS+SWELLS)*2*3*120
reach:          ds.w    FIELD_H*2               ; for each line of the fields: the first cell there is something in, and the last + 1
fields:         ds.w    136000
field:          ds.w    FIELD_W*FIELD_H
heights:        ds.w    HEIGHT_W*(SEA_LINE+2)
pics:           ds.b    PIC_SIZE*3
