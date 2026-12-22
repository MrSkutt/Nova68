; ECHO VALLEY – a flight along a river between mountains and through a cave, in time with the music. Every pixel of the
; ground and the rock is worked out by the 68040 each frame, 60 a second.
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
; are in the cave (S03) and see light at its end (S04).
;
; The cave is the same thing rolled up: its 160 columns are directions round the middle, the heights how far in the rock
; reaches, and the 41 distances rings, each moved to one side as the cave bends. It is drawn in a picture of directions by
; distances from the middle, and a table that says for each place on the screen which of these it is lays it out there.
; The walls move with what is heard: the sound chip copies all it plays to RAM (AUD_TAP), and each ring of rock is pushed
; in and out by it. Every 32 steps there is a gate, a wall whose hole is the sound's wave bent round, with a light on its
; edge that the arpeggio's notes light.
;
;   colours      the palette is 30 colours in 8 steps of haze: the farther off, the nearer the sky's own colour. Dusk and
;                night are two such palettes, one mixed into the other
;   the sky      a picture of the sun and the stars, copied by the blitter while the CPU draws the ground, its colours
;                changed line by line by the line list
;   three        pictures: one shown, one the ground is drawn in, one the blitter copies the sky to
;
; Esc ends it. The landscape, the colours and the song are made by the scripts in tools/assets/examples/asm/echovalley.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o echovalley.n68 echovalley.s

        include "nova68.i"
        include "assets.i"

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
SOUND_MAX       equ     27                      ; how far in the sound reaches, either way
SOUND_ROWS      equ     64                      ; a ring's sound: a frame's, so many frames back
MAP_W           equ     240                     ; the table: wider and higher than the screen, so that the middle can move
MAP_H           equ     270
TAP_N           equ     2048                    ; what is heard, the last so many samples
FRAME_N         equ     800                     ; a frame's
GATE            equ     32                      ; as far between the gates: walls with a hole that is what is heard, round it a light
GATE_IN         equ     40                      ; how much farther in than the sound in the rock
VALLEY          equ     0                       ; the scenes
CAVE            equ     1
TITLE_N         equ     10                      ; its letters
TITLE_Y         equ     30

; the song's instruments that the picture listens to
INS_ARP         equ     3
PAD_KICK        equ     SYNC_PAD+1
PAD_SNARE       equ     SYNC_PAD+3

        text

start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        bsr     wide_colours
        bsr     make_polar
        lea     pics,a0                         ; the three pictures' skies
        moveq   #2,d7
.sky:   move.l  a0,d0
        bsr     copy_sky
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
        add.l   #PIC_SIZE,a0
        dbf     d7,.sky
        move.w  #-1,mood_done                   ; (the colours to be made)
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
        addq.l  #1,frames
        bsr     listen
        bsr     fly
        bsr     colours
        bsr     title
        cmp.w   #CAVE,scene
        beq.s   .cave
        bsr     sky_lines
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
        bsr     ground                          ; … while the ground is drawn in this one
        bra     frame
.cave:  bsr     ring_of_sound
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
        move.w  sky_x,d1
        add.l   #sky_picture,d1
        move.l  d1,BLT_SRC(a0)
        move.l  #SKY_W,BLT_SRC_STRIDE(a0)
        move.l  #SW,BLT_DST_STRIDE(a0)
        move.w  #SW,BLT_W(a0)
        move.w  #SKY_LINES,BLT_H(a0)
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
.noarp: moveq   #0,d1                           ; a marker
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

; D0 = the scene, D1 = its mood (0–256): to it, slowly if it is on already, and out of the veil
to_scene:
        move.w  d1,mood_to
        clr.w   veil_to
        cmp.w   scene,d0
        beq.s   .on
        move.w  d0,scene
        move.w  d1,mood
        move.w  #-1,mood_done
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
.there: cmp.w   mood_done,d0
        beq.s   .made
        move.w  d0,mood_done
        lea     palettes,a0
        cmp.w   #CAVE,scene
        bne.s   .valley
        lea     (((HAZES*SHADES)+HAZES)*4*2)(a0),a0
.valley:
        lea     (((HAZES*SHADES)+HAZES)*4)(a0),a1
        lea     mixed,a2
        move.w  #(HAZES*SHADES)+HAZES-1,d1
        bsr     mix
        cmp.w   #CAVE,scene                     ; (no sky in there)
        beq.s   .made
        lea     skies,a0
        lea     (SKY_LINES*3*4)(a0),a1
        lea     sky_now,a2
        move.w  #(SKY_LINES*3)-1,d1
        bsr     mix
.made:  lea     mixed,a0
        lea     palette+4,a1
        move.w  #(HAZES*SHADES)-1,d0
.copy:  move.l  (a0)+,(a1)+
        dbf     d0,.copy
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
        lea     mixed+(26*4),a0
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
        move.w  veil,d0                         ; all of it behind a veil, coming or going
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
        move.w  #(SKY_LINES*3)-1,d1
        bsr     behind_veil
        move.l  (sp)+,a1
        lea     sky_veiled,a0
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
        cmp.w   #SKY_LINES,d0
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
        movem.l d2-d4/a0-a1,-(sp)
        move.l  #256,d1
        lea     waves,a0
        lea     bump(pc),a1
        moveq   #WAVES-1,d4
.wave:  move.w  (a0)+,d2
        move.w  (a0)+,d3
        beq.s   .next
        lsr.w   #4,d2
        sub.w   d0,d2
        bpl.s   .off
        neg.w   d2
.off:   cmp.w   #WAVE_WIDTH,d2
        bhs.s   .next
        moveq   #0,d0
        move.b  (a1,d2.w),d0
        mulu.w  d3,d0
        lsr.l   #8,d0
        add.w   d0,d1
        move.w  -4(a0),d0                       ; (D0 again)
        lsr.w   #4,d0
.next:  dbf     d4,.wave
        movem.l (sp)+,d2-d4/a0-a1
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

; What was heard since the last frame: a ring of the wall (sounds), 0–2 · SOUND_MAX, the same on the left as on the right
ring_of_sound:
        movem.l d0-d5/a0-a3,-(sp)
        move.l  frames,d0
        and.w   #SOUND_ROWS-1,d0
        mulu.w  #ROUND,d0
        lea     sounds,a0
        add.l   d0,a0
        lea     (ROUND*3/4)(a0),a1              ; A1: from the top, right round; A2: left round
        move.l  a1,a2
        lea     tap,a3
        move.l  AUD+AUD_GLOBAL+AUD_TAP_POS,d1
        sub.l   #FRAME_N,d1
        moveq   #(ROUND/2)-1,d5
        moveq   #0,d4
.next:  and.l   #TAP_N-1,d1
        move.w  (a3,d1.l*2),d2                  ; (two samples, a little smoother)
        ext.l   d2
        move.w  10(a3,d1.l*2),d3
        ext.l   d3
        add.l   d3,d2
        asr.l   #8,d2
        asr.l   #2,d2
        cmp.w   #SOUND_MAX,d2
        ble.s   .notmore
        moveq   #SOUND_MAX,d2
.notmore:
        cmp.w   #-SOUND_MAX,d2
        bge.s   .notless
        moveq   #-SOUND_MAX,d2
.notless:
        add.w   #SOUND_MAX,d2
        cmp.w   #ROUND/4,d4                     ; (right round: past the ring's end, from its start)
        bne.s   .in
        lea     -ROUND(a1),a1
.in:    move.b  d2,(a1)+
        move.b  d2,-(a2)
        add.l   #FRAME_N/(ROUND/2),d1
        addq.w  #1,d4
        dbf     d5,.next
        movem.l (sp)+,d0-d5/a0-a3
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
        move.w  cave_v,d0                       ; no gate at the first ring
        lsr.w   #8,d0
        lea     rings,a3
        add.w   10(a3),d0
        lsr.w   #5,d0
        move.w  d0,gate_was
        clr.w   gate_lit
        move.w  #RINGS-1,slices_left

.ring:  move.w  10(a3),d0
        bsr     wave_at
        sub.w   #256,d1                         ; (a wave is half as high here as in the ground)
        lsr.w   #1,d1
        add.w   #256,d1
        move.l  4(a3),d2                        ; lines a unit in from the wall, 16.16
        move.l  d2,d3
        mulu.l  d1,d3
        lsr.l   #8,d3
        mulu.l  #CAVE_R+SOUND_MAX,d2
        move.l  #CAVE_LOW,d4
        move.l  #CAVE_HEIGHTS,d5
        bsr     heights_at

        moveq   #0,d7
        move.w  10(a3),d7                       ; D7: how far off
        move.l  4(a3),d0                        ; to one side as the cave bends, the more the farther off, but the middle always in
        mulu.l  #(CAVE_R*13)/16,d0              ; it
        swap    d0
        move.w  bend_much,d1
        mulu.w  d7,d1
        lsr.l   #8,d1
        cmp.w   d0,d1
        bls.s   .inside
        move.w  d0,d1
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
        move.w  twist,d0                        ; the wall there: turned, the more the farther off
        muls.w  d7,d0
        asr.l   #8,d0
        add.w   turned,d0
        ext.l   d0
        add.l   #ROUND*64,d0
        divu.w  #ROUND,d0
        clr.w   d0
        swap    d0
        move.w  cave_v,d1
        lsr.w   #8,d1
        add.w   d7,d1
        move.w  d1,d2
        lsr.w   #5,d2                           ; D2: the gate it is past, one each GATE
        and.l   #$FF,d1
        mulu.w  #ROUND*2,d1
        add.l   d0,d1
        lea     rock,a0
        add.l   d1,a0
        lea     wide_rock,a4
        add.l   d1,a4
        add.l   d1,a4
        lsr.w   #2,d7                           ; the sound: older the farther off
        move.l  frames,d0
        sub.w   d7,d0
        and.w   #SOUND_ROWS-1,d0
        mulu.w  #ROUND,d0
        lea     sounds,a6
        add.l   d0,a6
        move.w  8(a3),d0
        mulu.w  #$0101,d0
        move.w  d0,haze
        lea     12(a3),a3
        move.l  a3,-(sp)
        lea     on_screen,a1
        lea     columns,a2
        tst.w   gate_lit                        ; just behind a gate: the light round its hole
        beq.s   .notlit
        clr.w   gate_lit
        and.w   #3,d2                           ; (one of four, as the notes)
        mulu.w  #ROUND*2,d2
        lea     gate_lights,a4
        add.l   d2,a4
        sub.w   #(SHADES*2)*$0101,haze          ; (it shines through the haze)
        bcc.s   .hole
        clr.w   haze
        bra.s   .hole
.notlit:
        cmp.w   gate_was,d2
        beq.s   .rock
        move.w  d2,gate_was
        move.w  #1,gate_lit
.hole:  move.l  a6,a0                           ; the hole: the sound, twice as high as in the rock
        lea     GATE_IN(a1),a1
.rock:  moveq   #0,d2
        rept    ROUND
        move.b  (a0)+,d2                        ; the rock, and the sound
        add.b   (a6)+,d2
        moveq   #0,d3
        move.b  (a1,d2.w),d3                    ; how far from the middle that is
        add.w   (a5)+,d3
        cmp.w   (a2),d3
        bge.s   *+6
        bsr.w   close
        addq.l  #8,a2
        addq.l  #2,a4
        endr
        move.l  (sp)+,a3
        subq.w  #1,slices_left
        bpl     .ring

        move.w  #(1+((HAZES-1)*SHADES))*$0101,d1 ; what is left in the middle: the haze at the end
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

; Where the cave goes: on along it, how much it bends (bend_much, 8.8 lines a point) and which way (bend_way, 0–159), how it
; is turned (turned, twist), and where its middle is on the screen
bend:   movem.l d0-d2,-(sp)
        move.w  surge,d0                        ; on, faster after a stroke of the kick
        lsr.w   #1,d0
        add.w   #150,d0
        add.w   d0,cave_v
        move.l  frames,d0
        fmove.l d0,fp0
        fmove.x fp0,fp1
        fmul.s  #0.0061,fp1
        fsin.x  fp1,fp1
        fmul.s  #75.0,fp1
        fadd.s  #95.0,fp1
        fmove.l fp1,d1
        move.w  d1,bend_much
        fmove.x fp0,fp1
        fmul.s  #0.0043,fp1
        fsin.x  fp1,fp1
        fmul.s  #110.0,fp1
        fadd.s  #400.0,fp1
        fmove.l fp1,d1
        divu.w  #ROUND,d1
        swap    d1
        move.w  d1,bend_way
        fmove.x fp0,fp1
        fmul.s  #0.0072,fp1
        fsin.x  fp1,fp1
        fmul.s  #70.0,fp1
        fmove.l fp1,d1
        move.w  d1,twist
        fmove.x fp0,fp1
        fmul.s  #0.0037,fp1
        fsin.x  fp1,fp1
        fmul.s  #60.0,fp1
        fmove.l fp1,d1
        move.w  d1,turned
        moveq   #0,d0                           ; the middle: away from where it bends, as you look into it
        move.w  bend_way,d0
        fmove.l d0,fp1
        fmul.s  #0.0392699,fp1                  ; (· 2π / 160)
        fmove.x fp1,fp2
        fcos.x  fp1,fp1
        fsin.x  fp2,fp2
        fmul.s  #-24.0,fp1
        fmul.s  #-26.0,fp2
        fmove.l fp1,d0
        add.w   #(MAP_W-COLUMNS)/2,d0
        fmove.l fp2,d1
        add.w   #(MAP_H-SH)/2,d1
        move.w  shake,d2                        ; the snare: a jolt
        lsr.w   #5,d2
        btst    #1,frames+3
        beq.s   .way
        neg.w   d2
.way:   add.w   d2,d0
        add.w   d2,d1
        move.w  d0,middle_x
        move.w  d1,middle_y
        movem.l (sp)+,d0-d2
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
        movem.l (sp)+,d0-d7/a0-a1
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
rings:          incbin  "rings.bin"
bends:          incbin  "bends.bin"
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
wave_next:      ds.w    1
waves:          ds.w    WAVES*2                 ; how far out (12.4), how high (256: twice the ground's height)
surge:          ds.w    1
shake:          ds.w    1
glow:           ds.w    4                       ; the villages' lights, 0–256
mood:           ds.w    1                       ; 0 dusk – 256 night …
mood_to:        ds.w    1                       ; … on its way to this …
mood_done:      ds.w    1                       ; … and the one the colours are made for
title_on:       ds.w    1
scene:          ds.w    1
no_sky:         ds.w    1                       ; 1: the next picture has no sky yet
veil:           ds.w    1                       ; how thick, 0–256 …
veil_to:        ds.w    1                       ; … and is to be
cave_v:         ds.w    1                       ; along the cave, 8.8
bend_much:      ds.w    1
bend_way:       ds.w    1
twist:          ds.w    1                       ; how much more it is turned a point farther off, 8.8 of 160ths
turned:         ds.w    1
gate_was:       ds.w    1                       ; the gate last drawn …
gate_lit:       ds.w    1                       ; … and whether its light is next
middle_x:       ds.w    1                       ; the place in polar_map that is the screen's top left
middle_y:       ds.w    1
letter_light:   ds.w    TITLE_N
                even
sky_list:       ds.l    1
veil_colour:    ds.l    1
letter_sprites: ds.b    TITLE_N*VID_SPRITE_SIZE
palette:        ds.l    256
mixed:          ds.l    (HAZES*SHADES)+HAZES
sky_now:        ds.l    SKY_LINES*3
list_a:         ds.l    ((SKY_LINES*3)+1)*2
list_b:         ds.l    ((SKY_LINES*3)+1)*2
on_screen:      ds.b    CAVE_HEIGHTS
columns:        ds.l    COLUMNS*2               ; each: the line its ground is up to (B), and where the next one is drawn (L)
wide:           ds.w    MAP_SIZE
sky_veiled:     ds.l    SKY_LINES*3
tap:            ds.w    TAP_N+8
sounds:         ds.b    SOUND_ROWS*ROUND
wide_rock:      ds.w    ROUND*2*256
gate_lights:    ds.w    ROUND*4
polar_map:      ds.w    MAP_W*MAP_H
polar:          ds.w    256*256
pics:           ds.b    PIC_SIZE*3
