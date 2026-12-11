; OVERDRIVE – a demo that pushes Nova 68 to its limits, in four parts that loop:
;
;   1. Warp: 4096 stars flying in 3D (a division per star and axis), with the logo as
;      sprites zoomed twice, its red running through the rainbow.
;   2. Plasma: every pixel of the 320 × 180 screen computed by the CPU every frame, with
;      palette cycling, and all 256 hardware sprites swarming over it.
;   3. Rotozoomer: a 256 × 256 texture turned and zoomed pixel by pixel every frame, its
;      colours running along a loop of calm ones (calm.i, made by make_palette.py).
;   4. Vector: a flat-shaded icosahedron rotated with the FPU and filled by the CPU, over a
;      sky and raster bars from the line list, with a sine scroller in the demo's font.
;   5. Tube: a tube of rasters across the screen, and the scroller wrapped round it: the
;      line list picks, for every line of the tube, the line of the text that is there on
;      a cylinder (fewer and fewer towards its edges). It rolls up and down round the tube,
;      and after a while sweeps round it in a slow, tall wave.
;
; Space or the left mouse button goes on to the next part.
;
; The music, "Overdrive", is played by the ROM. Each part draws into the back buffer and it
; is shown at the next vertical blank. The font and the tables come from ../demo.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o overdrive.n68 overdrive.s

        include "nova68.i"

PARTS           equ     5
FIRST_PART      equ     0                       ; 1–4 starts at that part, for trying it
PART_FRAMES     equ     1800                    ; 30 seconds each
CW              equ     32                      ; a character of the font: 32 × 25
CH              equ     25
GLYPH           equ     CW*CH
RED             equ     23                      ; the font's red

        text

start:  lea     VID,a5
        bsr     init_tables
        lea     song,a0
        moveq   #1,d1
        rom     ROM_MUSICPLAY
        move.l  #buf0,front
        move.l  #buf1,back
        move.l  #FIRST_PART,part

next_part:
        bsr     sprites_off
        move.l  part,d0
        mulu.w  #12,d0
        lea     parts,a0
        move.l  4(a0,d0.l),part_frame
        move.l  8(a0,d0.l),part_colours
        move.l  (a0,d0.l),a1
        clr.l   pframe
        jsr     (a1)                            ; the part's start
.frame: move.l  back,a4
        move.l  part_frame,a1
        jsr     (a1)                            ; draws the frame in A4
        move.l  back,VID_BITMAP(a5)
        rom     ROM_WAITVBL
        ; the colours change here, with the beam at the top: the palette changes on the
        ; line it is written on, so written while drawing it would split the picture
        move.l  part_colours,d0
        beq.s   .still
        move.l  d0,a1
        move.l  pframe,d7
        jsr     (a1)
.still: move.l  front,d0
        move.l  back,front
        move.l  d0,back
        addq.l  #1,frame
        addq.l  #1,pframe
        bsr     skip_pressed                    ; Space or the left button: the next part
        bne.s   .next
        cmp.l   #PART_FRAMES,pframe
        blo     .frame
.next:
        move.l  part,d0
        addq.l  #1,d0
        cmp.l   #PARTS,d0
        blo.s   .keep
        moveq   #0,d0
.keep:  move.l  d0,part
        bra     next_part

parts:  dc.l    warp_init,warp_frame,warp_colours     ; the start, a frame, its colours (or 0)
        dc.l    plasma_init,plasma_frame,cycle_palette
        dc.l    roto_init,roto_frame,calm_palette
        dc.l    vector_init,vector_frame,0
        dc.l    tube_init,tube_frame,0

; Z clear when Space or the left mouse button has just been pressed
skip_pressed:
        moveq   #0,d0
        btst    #4,INP+INP_KEYS+5               ; Space ($2C)
        beq.s   .key
        moveq   #1,d0
.key:   btst    #0,INP+INP_MOUSE_BTN+1          ; the left button
        beq.s   .mouse
        moveq   #1,d0
.mouse: move.b  skip_held,d1
        move.b  d0,skip_held
        not.b   d1
        and.b   d1,d0                           ; held now, not before
        rts

; ── Shared ──────────────────────────────────────────────────────────

; The tables made once: a fine sine, the plasma's field, the balls and the texture
init_tables:
        ; sin1024: sin(i · 2π / 1024) · 16384, words
        lea     sin1024,a0
        moveq   #0,d0
.sin:   fmove.l d0,fp0
        fmul.d  #0.006135923151542565,fp0       ; 2π / 1024
        fsin.x  fp0,fp0
        fmul.l  #16384,fp0
        fmove.w fp0,(a0)+
        addq.l  #1,d0
        cmp.l   #1024,d0
        blo.s   .sin
        bsr     make_field
        bsr     make_ball
        bsr     make_texture
        rts

; D6 = the seed → D0 = a random number
random: move.l  d6,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,d6
        lsr.l   #8,d0
        rts

; Clears the back buffer (A4), D0 × D1 pixels, with the blitter
clear:  lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  a4,BLT_DST(a0)
        move.l  d0,BLT_DST_STRIDE(a0)
        move.w  d0,BLT_W(a0)
        move.w  d1,BLT_H(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        clr.l   BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
.done:  btst    #0,BLT_CMD+3(a0)
        bne.s   .done
        rts

sprites_off:
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.off:   clr.w   SPR_CTRL(a0)
        clr.l   SPR_SCALEX(a0)
        clr.l   SPR_SCALEY(a0)
        clr.w   SPR_ANGLE(a0)
        clr.w   SPR_ALPHA(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.off
        rts

; The font's colours, 17–23
font_colours:
        lea     font_palette,a1
; A1 = seven colours for the font
set_font_colours:
        lea     VID+VID_PALETTE+(17*4),a0
        moveq   #7-1,d0
.c:     move.l  (a1)+,(a0)+
        dbf     d0,.c
        rts

; D0 = an angle (0–255) → D0 = sin · 127 (the demo's table)
sin256: and.w   #255,d0
        lea     sine,a0
        move.w  (a0,d0.w*2),d0
        rts

; ── Part 1: warp ────────────────────────────────────────────────────

STARS           equ     4096
STAR_SPEED      equ     28
LOGO1           equ     7                       ; "NOVA 68"
LOGO2           equ     9                       ; "OVERDRIVE"

warp_init:
        move.w  #1,VID_MODE(a5)                 ; 640 × 360
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        lea     VID+VID_PALETTE,a0
        move.l  #$FF000008,(a0)
        ; the stars' colours, 32–63: dark blue to white
        lea     (32*4)(a0),a0
        moveq   #0,d0
.pal:   move.l  d0,d1
        lsl.l   #3,d1                           ; 0–248
        move.l  d1,d2
        swap    d2
        move.l  d1,d3
        lsl.l   #8,d3
        or.l    d3,d2                           ; red and green
        add.l   #24,d1
        cmp.l   #255,d1
        bls.s   .blue
        move.l  #255,d1
.blue:  or.l    d1,d2
        or.l    #$FF000000,d2
        move.l  d2,(a0)+
        addq.l  #1,d0
        cmp.l   #32,d0
        blo.s   .pal
        bsr     font_colours

        ; the stars: x, y in −4096…4095, z in 64…4095
        lea     stars,a0
        move.l  #$4E6F7661,d6
        move.w  #STARS-1,d7
.star:  bsr     random
        and.w   #8191,d0
        sub.w   #4096,d0
        move.w  d0,(a0)+
        bsr     random
        and.w   #8191,d0
        sub.w   #4096,d0
        move.w  d0,(a0)+
        bsr     random
        and.w   #4031,d0
        add.w   #64,d0
        move.w  d0,(a0)+
        dbf     d7,.star

        ; the logo: "NOVA 68" zoomed twice, "OVERDRIVE" as it is
        lea     logo_text,a1
        lea     VID+VID_SPRITE,a2
        moveq   #(LOGO1+LOGO2)-1,d7
.letter:
        moveq   #0,d0
        move.b  (a1)+,d0
        sub.w   #32,d0
        beq.s   .space
        mulu.w  #GLYPH,d0
        add.l   #font,d0
        move.l  d0,SPR_IMAGE(a2)
        move.w  #CW,SPR_W(a2)
        move.w  #CH,SPR_H(a2)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a2)
        move.w  #255,SPR_ALPHA(a2)
.space: lea     VID_SPRITE_SIZE(a2),a2
        dbf     d7,.letter
        lea     VID+VID_SPRITE,a2
        moveq   #LOGO1-1,d7
.zoom:  move.l  #$20000,SPR_SCALEX(a2)
        move.l  #$20000,SPR_SCALEY(a2)
        lea     VID_SPRITE_SIZE(a2),a2
        dbf     d7,.zoom
        rts

warp_frame:
        move.l  #640,d0
        move.l  #360,d1
        bsr     clear
        lea     stars,a1
        move.w  #STARS-1,d7
.star:  move.w  4(a1),d2
        sub.w   #STAR_SPEED,d2
        cmp.w   #64,d2
        bgt.s   .ahead
        add.w   #4000,d2                        ; past us: far away again
.ahead: move.w  d2,4(a1)
        move.w  (a1),d0
        ext.l   d0
        asl.l   #8,d0
        divs.w  d2,d0
        add.w   #320,d0
        cmp.w   #639,d0
        bhi.s   .next                           ; also negative
        move.w  2(a1),d1
        ext.l   d1
        asl.l   #8,d1
        divs.w  d2,d1
        add.w   #180,d1
        cmp.w   #359,d1
        bhi.s   .next
        and.l   #$FFFF,d0
        mulu.w  #640,d1
        add.l   d0,d1
        lea     (a4,d1.l),a0
        move.w  d2,d3                           ; the nearer, the brighter: 63 – z / 256
        lsr.w   #8,d3
        moveq   #63,d4
        sub.w   d3,d4
        move.b  d4,(a0)
        cmp.w   #2000,d2
        bhi.s   .next
        move.b  d4,1(a0)                        ; near ones are bigger
        move.b  d4,640(a0)
        move.b  d4,641(a0)
        cmp.w   #700,d2
        bhi.s   .next
        move.b  d4,2(a0)                        ; and the nearest bigger still
        move.b  d4,642(a0)
        move.b  d4,1280(a0)
        move.b  d4,1281(a0)
        move.b  d4,1282(a0)
.next:  addq.l  #6,a1
        dbf     d7,.star

        ; the logo bobs; it fades in and out
        move.l  pframe,d5
        move.l  d5,d4
        lsl.l   #2,d4
        moveq   #0,d3                           ; the alpha (0 = solid)
        cmp.l   #64,d5
        bhs.s   .faded
        move.l  #255,d3
        sub.l   d4,d3
.faded: move.l  #PART_FRAMES-64,d4
        cmp.l   d4,d5
        blo.s   .shown
        sub.l   d4,d5
        lsl.l   #2,d5
        move.l  d5,d3
.shown: lea     VID+VID_SPRITE,a2
        moveq   #0,d6                           ; the letter
.logo:  move.l  frame,d0
        mulu.w  #3,d0
        move.w  d6,d1
        mulu.w  #24,d1
        add.w   d1,d0
        bsr     sin256
        cmp.w   #LOGO1,d6
        bhs.s   .second
        muls.w  #30,d0
        asr.l   #7,d0
        add.w   #110,d0                         ; "NOVA 68": y
        move.w  d6,d1
        mulu.w  #72,d1
        add.w   #68,d1                          ; x
        bra.s   .place
.second:
        muls.w  #12,d0
        asr.l   #7,d0
        add.w   #210,d0                         ; "OVERDRIVE"
        move.w  d6,d1
        sub.w   #LOGO1,d1
        mulu.w  #40,d1
        add.w   #142,d1
.place: swap    d0
        clr.w   d0
        swap    d1
        clr.w   d1
        move.l  d1,SPR_X(a2)
        move.l  d0,SPR_Y(a2)
        move.w  d3,SPR_ALPHA(a2)
        lea     VID_SPRITE_SIZE(a2),a2
        addq.w  #1,d6
        cmp.w   #LOGO1+LOGO2,d6
        blo.s   .logo
        rts

; The red through the rainbow
warp_colours:
        move.l  frame,d0
        add.l   d0,d0
        and.w   #255,d0
        lea     rainbow,a0
        move.l  (a0,d0.w*4),VID+VID_PALETTE+(RED*4)
        rts

; ── Part 2: plasma and the sprite storm ────────────────────────────

FW              equ     640                     ; the plasma's field
FH              equ     360

; The field: circles from the middle plus waves across and down, −96…96 per byte
make_field:
        lea     field,a0
        lea     sin1024,a1
        moveq   #0,d7                           ; y
.row:   move.l  d7,d0
        mulu.w  #9,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d5
        asr.w   #8,d5
        asr.w   #1,d5                           ; ±32
        moveq   #0,d6                           ; x
.col:   move.l  d6,d0
        sub.l   #FW/2,d0
        muls.w  d0,d0
        move.l  d7,d1
        sub.l   #FH/2,d1
        muls.w  d1,d1
        add.l   d1,d0
        fmove.l d0,fp0
        fsqrt.x fp0,fp0
        fmul.l  #24,fp0
        fmove.l fp0,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d1
        asr.w   #8,d1
        asr.w   #1,d1
        move.l  d6,d0
        mulu.w  #6,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d2
        asr.w   #8,d2
        asr.w   #1,d2
        add.w   d2,d1
        add.w   d5,d1
        move.b  d1,(a0)+
        addq.l  #1,d6
        cmp.l   #FW,d6
        blo.s   .col
        addq.l  #1,d7
        cmp.l   #FH,d7
        blo.s   .row
        rts

; A shaded golden ball, 16 × 16, colours 1–15 (lit from the top left)
make_ball:
        lea     ball,a0
        moveq   #0,d7                           ; y
.row:   moveq   #0,d6
.col:   move.l  d6,d0
        sub.l   #8,d0
        muls.w  d0,d0
        move.l  d7,d1
        sub.l   #8,d1
        muls.w  d1,d1
        add.l   d1,d0
        moveq   #0,d2
        cmp.l   #56,d0
        bgt.s   .put                            ; outside: see-through
        move.l  d6,d0
        subq.l  #5,d0
        muls.w  d0,d0
        move.l  d7,d1
        subq.l  #5,d1
        muls.w  d1,d1
        add.l   d1,d0
        divu.w  #6,d0
        moveq   #15,d2
        sub.w   d0,d2
        cmp.w   #1,d2
        bge.s   .put
        moveq   #1,d2
.put:   move.b  d2,(a0)+
        addq.l  #1,d6
        cmp.l   #16,d6
        blo.s   .col
        addq.l  #1,d7
        cmp.l   #16,d7
        blo.s   .row
        rts

plasma_init:
        clr.w   VID_MODE(a5)                    ; 320 × 180
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        ; the balls' colours 1–15: dark to bright gold
        lea     VID+VID_PALETTE+4,a0
        moveq   #1,d0
.pal:   move.l  d0,d1
        mulu.w  #17,d1                          ; 17–255
        move.l  d1,d2
        swap    d2                              ; red
        move.l  d1,d3
        mulu.w  #200,d3
        lsr.l   #8,d3
        lsl.l   #8,d3                           ; green
        or.l    d3,d2
        move.l  d1,d3
        mulu.w  #90,d3
        lsr.l   #8,d3                           ; blue
        or.l    d3,d2
        or.l    #$FF000000,d2
        move.l  d2,(a0)+
        addq.l  #1,d0
        cmp.l   #16,d0
        blo.s   .pal
        ; all 256 sprites are balls
        lea     VID+VID_SPRITE,a0
        move.w  #VID_SPRITES-1,d0
.spr:   move.l  #ball,SPR_IMAGE(a0)
        move.w  #16,SPR_W(a0)
        move.w  #16,SPR_H(a0)
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
        lea     VID_SPRITE_SIZE(a0),a0
        dbf     d0,.spr
        rts

plasma_frame:
        move.l  pframe,d7                       ; the time
        lea     sin1024,a1
        ; the waves of this frame across (XT) and down (YT)
        lea     xt,a0
        moveq   #0,d6
.xt:    move.l  d6,d0
        lsl.l   #3,d0
        move.l  d7,d1
        mulu.w  #7,d1
        add.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d1
        asr.w   #8,d1
        asr.w   #1,d1
        move.b  d1,(a0)+
        addq.l  #1,d6
        cmp.l   #320,d6
        blo.s   .xt
        lea     yt,a0
        moveq   #0,d6
.yt:    move.l  d6,d0
        mulu.w  #11,d0
        move.l  d7,d1
        mulu.w  #5,d1
        sub.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d1
        asr.w   #8,d1
        asr.w   #1,d1
        move.b  d1,(a0)+
        addq.l  #1,d6
        cmp.l   #180,d6
        blo.s   .yt
        ; where the window into the field is: wandering
        move.l  d7,d0
        mulu.w  #3,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d4
        muls.w  #155,d4
        asr.l   #8,d4
        asr.l   #6,d4
        add.w   #160,d4                         ; x 5…315
        move.l  d7,d0
        lsl.l   #2,d0
        add.l   #256,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d5
        muls.w  #88,d5
        asr.l   #8,d5
        asr.l   #6,d5
        add.w   #90,d5                          ; y 2…178
        ext.l   d4
        ext.l   d5
        mulu.w  #FW,d5
        add.l   d4,d5
        lea     field,a3
        add.l   d5,a3                           ; the window's top left
        ; every pixel: field + across + down, into colours 128–255, four pixels at a time
        ; (a carry from one byte into the next only moves that colour one step)
        move.l  a4,a0
        lea     yt,a6
        move.l  #$7F7F7F7F,d5
        move.l  #$80808080,d6
        move.w  #180-1,d7
.line:  move.l  a3,a1
        lea     xt,a2
        moveq   #0,d3
        move.b  (a6)+,d3                        ; this line's wave in all four bytes
        move.l  d3,d0
        lsl.l   #8,d0
        or.l    d0,d3
        move.l  d3,d0
        swap    d0
        or.l    d0,d3
        moveq   #(320/4)-1,d4
.pixel: move.l  (a1)+,d0
        add.l   (a2)+,d0
        add.l   d3,d0
        and.l   d5,d0
        or.l    d6,d0
        move.l  d0,(a0)+
        dbf     d4,.pixel
        lea     FW(a3),a3
        dbf     d7,.line

        ; (the palette turns after the vertical blank: cycle_palette)
        move.l  pframe,d7

        ; the storm: 256 balls on a curve that slowly changes its shape, with a wave sweeping
        ; along it up and down, and the balls growing and shrinking (angles of sin1024)
        lea     sin1024,a1
        lea     VID+VID_SPRITE,a2
        move.l  d7,d0                           ; how the curve bends now: −8…8 per ball
        and.w   #1023,d0
        move.w  (a1,d0.w*2),a3
        moveq   #0,d6                           ; the ball
.ball:  ; x = 152 + sin(16 i + 3 t + i · bend) · 140
        move.l  d6,d0
        lsl.l   #4,d0
        move.l  d7,d1
        mulu.w  #3,d1
        add.l   d1,d0
        move.w  a3,d1
        muls.w  d6,d1
        asr.l   #8,d1
        asr.l   #3,d1
        add.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d0
        muls.w  #140,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.w   #152,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_X(a2)
        ; y = 82 + sin(24 i + 5 t) · 40 + sin(4 i − 2 t) · 34: the sweep
        move.l  d6,d0
        mulu.w  #24,d0
        move.l  d7,d1
        mulu.w  #5,d1
        add.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d2
        muls.w  #40,d2
        move.l  d6,d0
        lsl.l   #2,d0
        move.l  d7,d1
        add.l   d1,d1
        sub.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d0
        muls.w  #34,d0
        add.l   d2,d0
        asr.l   #8,d0
        asr.l   #6,d0
        add.w   #82,d0
        swap    d0
        clr.w   d0
        move.l  d0,SPR_Y(a2)
        ; the zoom: 0.5…1.5, a pulse running along the chain
        move.l  d6,d0
        lsl.l   #5,d0
        move.l  d7,d1
        mulu.w  #6,d1
        add.l   d1,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d0
        ext.l   d0
        asl.l   #1,d0                           ; ±0.5 in 16.16
        add.l   #$10000,d0
        move.l  d0,SPR_SCALEX(a2)
        move.l  d0,SPR_SCALEY(a2)
        lea     VID_SPRITE_SIZE(a2),a2
        addq.l  #1,d6
        cmp.l   #256,d6
        blo     .ball
        rts

; Colours 128–255 run along the rainbow (the plasma) or the calm colours (the rotozoomer):
; D7 = the time
cycle_palette:
        lea     rainbow,a1
        bra.s   cycle
calm_palette:
        lea     calm,a1
cycle:  lea     VID+VID_PALETTE+(128*4),a0
        moveq   #0,d6
.cyc:   move.l  d6,d0
        add.l   d0,d0
        move.l  d7,d1
        mulu.w  #3,d1
        add.l   d1,d0
        and.w   #255,d0
        move.l  (a1,d0.w*4),(a0)+
        addq.l  #1,d6
        cmp.l   #128,d6
        blo.s   .cyc
        rts

; ── Part 3: the rotozoomer ──────────────────────────────────────────

; The texture, 256 × 256: an XOR pattern in colours 128–255, with "NOVA" and "68" in the font
make_texture:
        lea     texture,a0
        moveq   #0,d7                           ; v
.row:   moveq   #0,d6                           ; u
.col:   move.l  d6,d0
        eor.l   d7,d0
        and.b   #127,d0
        or.b    #128,d0
        move.b  d0,(a0)+
        addq.l  #1,d6
        cmp.l   #256,d6
        blo.s   .col
        addq.l  #1,d7
        cmp.l   #256,d7
        blo.s   .row
        lea     tex_text,a2
        lea     texture+(70*256)+64,a3          ; "NOVA" at 64, 70
        bsr.s   .stamp
        lea     texture+(140*256)+96,a3         ; "68" at 96, 140
.stamp: moveq   #0,d0
        move.b  (a2)+,d0
        beq.s   .done
        sub.w   #32,d0
        mulu.w  #GLYPH,d0
        lea     font,a1
        add.l   d0,a1
        move.l  a3,a0
        moveq   #CH-1,d5
.grow:  moveq   #CW-1,d4
.gpix:  move.b  (a1)+,d0
        beq.s   .clear
        move.b  d0,(a0)
.clear: addq.l  #1,a0
        dbf     d4,.gpix
        lea     256-CW(a0),a0
        dbf     d5,.grow
        lea     CW(a3),a3
        bra.s   .stamp
.done:  ; every texel twice, as a word: one read draws two pixels
        lea     texture,a0
        lea     texture2,a1
        move.l  #(256*256)-1,d0
.dbl:   move.b  (a0),(a1)+
        move.b  (a0)+,(a1)+
        subq.l  #1,d0
        bpl.s   .dbl
        rts

roto_init:
        clr.w   VID_MODE(a5)                    ; 320 × 180
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        lea     calm_font,a1                    ; calm letters, as the texture's colours
        bra     set_font_colours

roto_frame:
        move.l  pframe,d7
        lea     sin1024,a1
        ; the angle turns; the zoom swings between near and far
        move.l  d7,d0
        add.l   d0,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d2                  ; sin · 16384
        add.w   #256,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d3                  ; cos · 16384
        move.l  d7,d0
        mulu.w  #3,d0
        and.w   #1023,d0
        move.w  (a1,d0.w*2),d1
        asr.w   #7,d1                           ; ±128
        add.w   #256,d1                         ; the zoom in 8.8: 0.5…1.5 texels a pixel
        muls.w  d1,d2
        asr.l   #8,d2
        asr.l   #6,d2                           ; dv = sin · zoom, 8.8
        muls.w  d1,d3
        asr.l   #8,d3
        asr.l   #6,d3                           ; du = cos · zoom
        ; the centre glides over the texture
        move.l  d7,d4
        lsl.l   #8,d4                           ; u: one texel a frame
        move.l  d7,d5
        lsl.l   #7,d5                           ; v: half that
        ; the top left corner: centre − 160 · (du, dv) − 90 · (−dv, du)
        move.l  d3,d0
        muls.w  #160,d0
        sub.l   d0,d4
        move.l  d2,d0
        muls.w  #90,d0
        add.l   d0,d4
        move.l  d2,d0
        muls.w  #160,d0
        sub.l   d0,d5
        move.l  d3,d0
        muls.w  #90,d0
        sub.l   d0,d5
        lea     texture2+65536,a1               ; a signed index (× 2) reaches all of it
        add.w   d2,d2                           ; along a line two pixels at a time
        add.w   d3,d3
        move.l  a4,a0
        move.w  #180-1,d7
.line:  move.w  d4,a2                           ; this line's start
        move.w  d5,a3
        moveq   #0,d0
        move.w  #(320/2)-1,d6
.pixel: move.w  d5,d0                           ; v's whole part in the high byte
        move.w  d4,d1
        lsr.w   #8,d1
        move.b  d1,d0                           ; u's in the low byte
        move.w  (a1,d0.w*2),(a0)+               ; the texel, two pixels wide
        add.w   d3,d4
        add.w   d2,d5
        dbf     d6,.pixel
        move.w  a2,d4                           ; the next line: one step (−dv, du)
        move.w  a3,d5
        move.w  d2,d0
        asr.w   #1,d0
        sub.w   d0,d4
        move.w  d3,d0
        asr.w   #1,d0
        add.w   d0,d5
        dbf     d7,.line
        rts

; ── Part 4: the vector object and the scroller ─────────────────────

VERTS           equ     12
FACES           equ     20
SCROLL_Y        equ     300                     ; the scroller's middle line
COP_SIZE        equ     (360*2*8)+8

vector_init:
        move.w  #1,VID_MODE(a5)                 ; 640 × 360
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        bsr     font_colours
        ; the object's shades, 64–95: deep violet to icy white
        lea     VID+VID_PALETTE+(64*4),a0
        moveq   #0,d0
.pal:   move.l  d0,d1
        mulu.w  #7,d1
        add.l   #30,d1                          ; red 30–247
        swap    d1
        move.l  d0,d2
        mulu.w  d0,d2
        divu.w  #5,d2
        add.w   #30,d2                          ; green 30–222, late
        and.l   #$FFFF,d2
        lsl.l   #8,d2
        or.l    d2,d1
        move.l  d0,d2
        mulu.w  #5,d2
        add.l   #100,d2                         ; blue 100–255
        or.l    d2,d1
        or.l    #$FF000000,d1
        move.l  d1,(a0)+
        addq.l  #1,d0
        cmp.l   #32,d0
        blo.s   .pal
        move.l  #-640,scrollx
        rts

vector_frame:
        move.l  #640,d0
        move.l  #360,d1
        bsr     clear
        bsr     build_copper
        bsr     rotate
        bsr     draw_object
        bsr     scroller
        rts

; The rotation of this frame, and every vertex turned and seen in perspective
rotate:
        move.l  pframe,d0
        fmove.l d0,fp7
        lea     trig,a0
        fmove.x fp7,fp0
        fmul.d  #0.013,fp0
        fsin.x  fp0,fp1
        fmove.d fp1,(a0)+                       ; sin x
        fcos.x  fp0,fp1
        fmove.d fp1,(a0)+                       ; cos x
        fmove.x fp7,fp0
        fmul.d  #0.021,fp0
        fsin.x  fp0,fp1
        fmove.d fp1,(a0)+                       ; sin y
        fcos.x  fp0,fp1
        fmove.d fp1,(a0)+
        fmove.x fp7,fp0
        fmul.d  #0.008,fp0
        fsin.x  fp0,fp1
        fmove.d fp1,(a0)+                       ; sin z
        fcos.x  fp0,fp1
        fmove.d fp1,(a0)+

        lea     ico_verts,a1
        lea     rotated,a2
        lea     projected,a3
        lea     trig,a0
        moveq   #VERTS-1,d7
.vert:  fmove.d (a1)+,fp0                       ; x
        fmove.d (a1)+,fp1                       ; y
        fmove.d (a1)+,fp2                       ; z
        ; around z: x1 = x cz − y sz, y1 = x sz + y cz
        fmove.x fp0,fp3
        fmul.d  40(a0),fp3
        fmove.x fp1,fp4
        fmul.d  32(a0),fp4
        fsub.x  fp4,fp3                         ; x1
        fmul.d  32(a0),fp0
        fmul.d  40(a0),fp1
        fadd.x  fp0,fp1                         ; y1
        ; around x: y2 = y1 cx − z sx, z2 = y1 sx + z cx
        fmove.x fp1,fp4
        fmul.d  8(a0),fp4
        fmove.x fp2,fp5
        fmul.d  (a0),fp5
        fsub.x  fp5,fp4                         ; y2
        fmul.d  (a0),fp1
        fmul.d  8(a0),fp2
        fadd.x  fp1,fp2                         ; z2
        ; around y: x3 = x1 cy + z2 sy, z3 = z2 cy − x1 sy
        fmove.x fp3,fp5
        fmul.d  24(a0),fp5
        fmove.x fp2,fp6
        fmul.d  16(a0),fp6
        fadd.x  fp6,fp5                         ; x3
        fmul.d  24(a0),fp2
        fmul.d  16(a0),fp3
        fsub.x  fp3,fp2                         ; z3
        fmove.d fp5,(a2)+
        fmove.d fp4,(a2)+
        fmove.d fp2,(a2)+
        ; perspective: 52000 / (z · 135 + 700)
        fmul.l  #135,fp2
        fadd.l  #700,fp2
        fmove.l #52000,fp6
        fdiv.x  fp2,fp6
        fmul.x  fp6,fp5
        fadd.l  #320,fp5
        fmul.x  fp6,fp4
        fadd.l  #165,fp4
        fmove.w fp5,(a3)+
        fmove.w fp4,(a3)+
        dbf     d7,.vert
        rts

; The faces that face us, each lit by how it turns to the light
draw_object:
        lea     ico_faces,a1
        moveq   #FACES-1,d7
.face:  move.w  (a1)+,d0
        move.w  (a1)+,d1
        move.w  (a1)+,d2
        movem.l d7/a1,-(sp)
        lea     projected,a0
        lea     tri,a2
        move.l  (a0,d0.w*4),(a2)                ; x.w y.w
        move.l  (a0,d1.w*4),4(a2)
        move.l  (a0,d2.w*4),8(a2)
        ; facing us? (x1 − x0)(y2 − y0) − (y1 − y0)(x2 − x0) < 0
        move.w  4(a2),d3
        sub.w   (a2),d3
        move.w  10(a2),d4
        sub.w   2(a2),d4
        muls.w  d4,d3
        move.w  6(a2),d4
        sub.w   2(a2),d4
        move.w  8(a2),d5
        sub.w   (a2),d5
        muls.w  d5,d4
        sub.l   d4,d3
        bge     .skip
        ; the light: the normal (v1 − v0) × (v2 − v0) against the light's way, normalised
        lea     rotated,a0
        mulu.w  #24,d0
        mulu.w  #24,d1
        mulu.w  #24,d2
        fmove.d (a0,d1.l),fp0
        fsub.d  (a0,d0.l),fp0                   ; e1x
        fmove.d 8(a0,d1.l),fp1
        fsub.d  8(a0,d0.l),fp1                  ; e1y
        fmove.d 16(a0,d1.l),fp2
        fsub.d  16(a0,d0.l),fp2                 ; e1z
        fmove.d (a0,d2.l),fp3
        fsub.d  (a0,d0.l),fp3                   ; e2x
        fmove.d 8(a0,d2.l),fp4
        fsub.d  8(a0,d0.l),fp4                  ; e2y
        fmove.d 16(a0,d2.l),fp5
        fsub.d  16(a0,d0.l),fp5                 ; e2z
        ; n = e1 × e2
        fmove.x fp1,fp6
        fmul.x  fp5,fp6
        fmove.x fp2,fp7
        fmul.x  fp4,fp7
        fsub.x  fp7,fp6                         ; nx = e1y e2z − e1z e2y
        fmul.x  fp3,fp2
        fmul.x  fp0,fp5
        fsub.x  fp5,fp2                         ; ny = e1z e2x − e1x e2z
        fmul.x  fp4,fp0
        fmul.x  fp3,fp1
        fsub.x  fp1,fp0                         ; nz = e1x e2y − e1y e2x
        ; brightness = n · L / |n|, L = (−0.35, −0.45, −0.82)
        fmove.x fp6,fp3
        fmul.x  fp3,fp3
        fmove.x fp2,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fmove.x fp0,fp4
        fmul.x  fp4,fp4
        fadd.x  fp4,fp3
        fsqrt.x fp3,fp3
        fmul.d  #-0.35,fp6
        fmul.d  #-0.45,fp2
        fmul.d  #-0.82,fp0
        fadd.x  fp2,fp6
        fadd.x  fp0,fp6
        fdiv.x  fp3,fp6                         ; −1…1
        fmul.d  #27.0,fp6
        fmove.l fp6,d7
        bpl.s   .lit
        moveq   #0,d7
.lit:   addq.l  #4,d7
        cmp.l   #31,d7
        ble.s   .colour
        moveq   #31,d7
.colour:
        add.l   #64,d7
        bsr     fill_tri
.skip:  movem.l (sp)+,d7/a1
        dbf     d7,.face
        rts

; Fills the triangle at tri ([x.w y.w] × 3) in colour D7, into A4 (640 × 360)
fill_tri:
        lea     tri,a2
        move.l  (a2),d0
        move.l  4(a2),d1
        move.l  8(a2),d2
        cmp.w   d0,d1                           ; sorted from the top
        bge.s   .s1
        exg     d0,d1
.s1:    cmp.w   d1,d2
        bge.s   .s2
        exg     d1,d2
.s2:    cmp.w   d0,d1
        bge.s   .s3
        exg     d0,d1
.s3:    move.w  d0,ty0
        move.w  d1,ty1
        move.w  d2,ty2
        swap    d0
        swap    d1
        swap    d2
        ext.l   d0
        ext.l   d1
        ext.l   d2
        swap    d0
        clr.w   d0                              ; the x's in 16.16
        swap    d1
        clr.w   d1
        swap    d2
        clr.w   d2
        move.l  d0,tx0
        move.l  d1,tx1
        move.l  d2,tx2
        move.w  ty2,d3
        sub.w   ty0,d3
        ble     .done                           ; no height
        ext.l   d3
        move.l  d2,d5
        sub.l   d0,d5
        divs.l  d3,d5                           ; the long edge's step
        move.l  d0,d3                           ; its x
        ; the upper half: from v0 to v1
        move.w  ty1,d6
        sub.w   ty0,d6
        ble.s   .lower
        ext.l   d6
        move.l  d1,d4
        sub.l   d0,d4
        divs.l  d6,d4                           ; the short edge's step
        move.l  d4,a3
        move.l  d0,d4
        move.w  ty0,d6
.up:    cmp.w   ty1,d6
        bge.s   .lower
        bsr.s   span
        add.l   d5,d3
        add.l   a3,d4
        addq.w  #1,d6
        bra.s   .up
.lower: move.w  ty2,d6
        sub.w   ty1,d6
        ble.s   .done
        ext.l   d6
        move.l  tx2,d4
        sub.l   tx1,d4
        divs.l  d6,d4
        move.l  d4,a3
        move.l  tx1,d4
        move.w  ty1,d6
.down:  cmp.w   ty2,d6
        bge.s   .done
        bsr.s   span
        add.l   d5,d3
        add.l   a3,d4
        addq.w  #1,d6
        bra.s   .down
.done:  rts

; One line of a triangle: y = D6, from x D3 to D4 (16.16), colour D7
span:   cmp.w   #359,d6
        bhi.s   .out                            ; also negative
        move.l  d3,d0
        swap    d0
        move.l  d4,d1
        swap    d1
        cmp.w   d0,d1
        bge.s   .order
        exg     d0,d1
.order: tst.w   d0
        bpl.s   .left
        moveq   #0,d0
.left:  cmp.w   #639,d1
        ble.s   .right
        move.w  #639,d1
.right: sub.w   d0,d1                           ; the count − 1
        bmi.s   .out
        moveq   #0,d2
        move.w  d6,d2
        mulu.w  #640,d2
        ext.l   d0
        add.l   d0,d2
        lea     (a4,d2.l),a0
        cmp.w   #8,d1
        blo.s   .bytes
        ; long: bytes to a long boundary, longs, then the rest
.align: move.l  a0,d0
        and.w   #3,d0
        beq.s   .longs
        move.b  d7,(a0)+
        subq.w  #1,d1
        bra.s   .align
.longs: move.b  d7,d0                           ; the colour in all four bytes
        lsl.w   #8,d0
        move.b  d7,d0
        move.w  d0,d2
        swap    d0
        move.w  d2,d0
        addq.w  #1,d1                           ; the count
        move.w  d1,d2
        lsr.w   #2,d2
        subq.w  #1,d2
.long:  move.l  d0,(a0)+
        dbf     d2,.long
        and.w   #3,d1
        subq.w  #1,d1
        bmi.s   .out
.bytes: move.b  d7,(a0)+
        dbf     d1,.bytes
.out:   rts

; The line list: the sky and three raster bars in colour 0, the rainbow in the font's red
build_copper:
        lea     cop0,a0
        btst    #0,frame+3
        beq.s   .which
        lea     cop1,a0
.which: move.l  a0,-(sp)
        ; the bars' top lines: 172 + sin(2t + 85 · bar) · 150
        lea     bar_top,a2
        moveq   #0,d5
.bar:   move.l  pframe,d0
        add.l   d0,d0
        move.w  d5,d1
        mulu.w  #85,d1
        add.w   d1,d0
        bsr     sin256
        muls.w  #150,d0
        asr.l   #7,d0
        add.w   #172,d0
        move.w  d0,(a2)+
        addq.w  #1,d5
        cmp.w   #3,d5
        blo.s   .bar
        move.l  (sp),a0
        move.l  pframe,d7
        mulu.w  #3,d7
        moveq   #0,d6                           ; the line
.line:  move.w  d6,d0                           ; the sky: its 240 lines over our 360
        mulu.w  #2,d0
        divu.w  #3,d0
        lea     sky,a1
        move.l  (a1,d0.w*4),d0
        lea     bar_top,a2
        lea     bars,a1
        moveq   #3-1,d5
.test:  move.w  d6,d1
        sub.w   (a2)+,d1
        bmi.s   .nobar
        cmp.w   #15,d1
        bhs.s   .nobar
        move.l  (a1,d1.w*4),d0
.nobar: lea     15*4(a1),a1
        dbf     d5,.test
        move.w  d6,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d0,(a0)+
        move.w  d6,d0                           ; the rainbow: four steps a line
        lsl.w   #2,d0
        add.w   d7,d0
        and.w   #255,d0
        lea     rainbow,a1
        move.w  d6,(a0)+
        move.w  #VID_PALETTE+(RED*4),(a0)+
        move.l  (a1,d0.w*4),(a0)+
        addq.w  #1,d6
        cmp.w   #360,d6
        blo.s   .line
        move.w  #COP_END,(a0)+
        clr.w   (a0)+
        clr.l   (a0)+
        move.l  (sp)+,VID_COPPER(a5)
        rts

; The sine scroller: each column at its own height, the waves running against the text
scroller:
        move.l  scrollx,d6
        lea     sine,a3
        lea     scroll_text,a1
        moveq   #0,d5                           ; the column
.col:   move.l  d6,d0
        add.l   d5,d0
        bmi     .next
        move.l  d0,d1
        lsr.l   #5,d1
        and.w   #CW-1,d0
        moveq   #0,d2
        move.b  (a1,d1.l),d2
        beq     .next
        sub.w   #32,d2
        bls     .next
        mulu.w  #GLYPH,d2
        lea     font,a2
        add.l   d2,a2
        add.w   d0,a2
        move.l  pframe,d1                       ; sin(column / 2 − 3t) · 24 + sin(column + 4t) · 8
        mulu.w  #3,d1
        move.w  d5,d0
        lsr.w   #1,d0
        sub.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d2
        muls.w  #24,d2
        move.l  pframe,d1
        lsl.l   #2,d1
        move.w  d5,d0
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d0
        muls.w  #8,d0
        add.l   d2,d0
        asr.l   #7,d0
        add.w   #SCROLL_Y-(CH/2),d0
        ext.l   d0
        mulu.w  #640,d0
        add.l   d5,d0
        lea     (a4,d0.l),a0
        moveq   #CH-1,d4
.px:    move.b  (a2),d0
        beq.s   .clear
        move.b  d0,(a0)
.clear: lea     CW(a2),a2
        lea     640(a0),a0
        dbf     d4,.px
.next:  addq.l  #1,d5
        cmp.l   #640,d5
        blo     .col
        addq.l  #4,d6
        bmi.s   .keep
        move.l  d6,d0
        lsr.l   #5,d0
        cmp.l   #scroll_end-scroll_text,d0
        blo.s   .keep
        move.l  #-640,d6
.keep:  move.l  d6,scrollx
        rts


; ── Part 5: the raster tube ────────────────────────────────────────

BAND_W          equ     640                     ; the scroller's band: the text drawn flat
BAND_H          equ     224                     ; room for the wave to sweep round the tube
BAND_MID        equ     112
BLANK_ROW       equ     BAND_H                  ; an empty line after it
WAVE_AFTER      equ     900                     ; frames before it starts to wave (15 s)

tube_init:
        move.w  #1,VID_MODE(a5)                 ; 640 × 360
        lea     band,a0
        move.w  #((BAND_H+1)*BAND_W/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        move.l  #-BAND_W,tscroll
        move.l  #tube_copper,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        rts

tube_frame:
        lea     band,a0                         ; the band cleared, the text drawn in it
        move.w  #(BAND_H*BAND_W/4)-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        bsr     tube_text
        bra     tube_list

; The scroller into the band: flat at first, then a slow, tall wave that sweeps it round
; nearly the whole tube (faded in), with a small ripple on it
tube_text:
        move.l  pframe,d7                       ; how much it waves: 0 – 256
        sub.l   #WAVE_AFTER,d7
        bpl.s   .waves
        moveq   #0,d7
.waves: lsl.l   #2,d7
        cmp.l   #256,d7
        ble.s   .most
        move.l  #256,d7
.most:  move.l  tscroll,d6
        lea     sine,a3
        lea     tube_message,a1
        moveq   #0,d5                           ; the column
.col:   move.l  d6,d0
        add.l   d5,d0
        bmi     .next
        move.l  d0,d1
        lsr.l   #5,d1
        and.w   #CW-1,d0
        moveq   #0,d2
        move.b  (a1,d1.l),d2
        beq     .next
        sub.w   #32,d2
        bls     .next
        mulu.w  #GLYPH,d2
        lea     font,a2
        add.l   d2,a2
        add.w   d0,a2
        move.l  pframe,d1                       ; sin(column / 4 − t) · 85 + sin(column / 2 + 2t) · 12
        move.w  d5,d0
        lsr.w   #2,d0
        sub.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d2
        muls.w  #85,d2
        move.l  pframe,d1
        add.l   d1,d1
        move.w  d5,d0
        lsr.w   #1,d0
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d0
        muls.w  #12,d0
        add.l   d2,d0
        muls.w  d7,d0                           ; × how much it waves
        asr.l   #8,d0
        asr.l   #7,d0
        add.w   #BAND_MID-(CH/2),d0
        ext.l   d0
        mulu.w  #BAND_W,d0
        add.l   d5,d0
        lea     band,a0
        add.l   d0,a0
        moveq   #CH-1,d4
.px:    move.b  (a2),(a0)
        lea     CW(a2),a2
        lea     BAND_W(a0),a0
        dbf     d4,.px
.next:  addq.l  #1,d5
        cmp.l   #BAND_W,d5
        blo     .col
        addq.l  #4,d6
        bmi.s   .keep
        move.l  d6,d0
        lsr.l   #5,d0
        cmp.l   #tube_end-tube_message,d0
        blo.s   .keep
        move.l  #-BAND_W,d6
.keep:  move.l  d6,tscroll
        rts

; The line list: for every line of the screen its colour, and the line of the band the
; bitmap shows there. On the tube that is the line its curve brings round to the front
; (none when it is beyond the band), rolled up and down, with the letters lit as the tube.
tube_list:
        lea     tube_copper,a0
        lea     tube_bg,a1
        lea     tube_shade,a2
        lea     tube_font,a3
        lea     tube_arc,a6
        move.l  pframe,d0                       ; the roll: ±110 lines of the band, fading
        mulu.w  #3,d0                           ; out as the wave fades in
        lsr.l   #2,d0
        and.w   #255,d0
        lea     sine,a4
        move.w  (a4,d0.w*2),d5
        muls.w  #110,d5
        asr.l   #7,d5
        move.l  pframe,d0
        sub.l   #WAVE_AFTER,d0
        bmi.s   .rolls
        lsl.l   #2,d0                           ; as tube_text: 0 – 256 over 64 frames
        cmp.l   #256,d0
        ble.s   .fade
        move.l  #256,d0
.fade:  neg.l   d0
        add.l   #256,d0
        muls.w  d0,d5
        asr.l   #8,d5
.rolls:
        moveq   #0,d7                           ; the line
.line:  move.l  d7,d1
        mulu.w  #BAND_W,d1                      ; the bitmap shows (address + line · 640)
        move.l  d7,d2
        sub.l   #TUBE_TOP,d2
        bmi.s   .off
        cmp.l   #TUBE_LINES,d2
        bhs.s   .off
        move.w  (a6,d2.l*2),d3                  ; round the tube
        ext.l   d3
        add.l   d5,d3
        add.l   #BAND_MID,d3
        bmi.s   .blank
        cmp.l   #BAND_H,d3
        blt.s   .row
.blank: move.l  #BLANK_ROW,d3
.row:   mulu.w  #BAND_W,d3
        add.l   #band,d3
        sub.l   d1,d3
        move.w  d7,(a0)+
        move.w  #VID_BITMAP,(a0)+
        move.l  d3,(a0)+
        move.w  d7,(a0)+                        ; the tube's colour
        move.w  #VID_PALETTE,(a0)+
        move.l  (a2,d2.l*4),(a0)+
        move.l  d2,d3                           ; and the letters'
        mulu.w  #7*4,d3
        lea     (a3,d3.l),a4
        moveq   #0,d4
.font:  move.w  d7,(a0)+
        move.w  d4,d3
        add.w   #17,d3
        lsl.w   #2,d3
        add.w   #VID_PALETTE,d3
        move.w  d3,(a0)+
        move.l  (a4)+,(a0)+
        addq.w  #1,d4
        cmp.w   #7,d4
        blo.s   .font
        bra.s   .done
.off:   move.l  #band+(BLANK_ROW*BAND_W),d3     ; off the tube: an empty line, and the sky
        sub.l   d1,d3
        move.w  d7,(a0)+
        move.w  #VID_BITMAP,(a0)+
        move.l  d3,(a0)+
        move.w  d7,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  (a1,d7.l*4),(a0)+
.done:  addq.l  #1,d7
        cmp.l   #360,d7
        blo     .line
        move.w  #COP_END,(a0)+
        rts

        data
logo_text:      dc.b    "NOVA 68OVERDRIVE"
tex_text:       dc.b    "NOVA",0,"68",0
tube_message:
        dc.b    "ROUND AND ROUND ON THE TUBE ...   A TUBE OF RASTERS, AND THE SCROLLER WRAPPED ROUND IT: "
        dc.b    "FOR EVERY LINE OF THE TUBE THE LINE LIST PICKS THE LINE OF THE TEXT THAT IS THERE ON A "
        dc.b    "CYLINDER ...   AND NOW IT SWEEPS ROUND IT IN A WAVE ...   SPACE OR THE MOUSE FOR THE NEXT PART ...   "
        dc.b    "GREETINGS TO GHOST, VECTOR AND PHALANX ...      "
tube_end:
        even
scroll_text:
        dc.b    "@  OVERDRIVE ... NOVA 68 AT FULL SPEED ...   4096 STARS, EACH DIVIDED BY ITS DEPTH ...   "
        dc.b    "A PLASMA OF 57600 PIXELS EVERY FRAME, UNDER ALL 256 HARDWARE SPRITES ...   "
        dc.b    "A ROTOZOOMER ...   AND THIS ICOSAHEDRON, TURNED BY THE FPU AND FILLED BY THE 68040, "
        dc.b    "OVER A SKY FROM THE COPPER ...   ALL AT 60 FRAMES A SECOND!    "
        dc.b    "THIS ONE IS NAMED AFTER OVERDRIVE BY PHALANX, GHOST AND VECTOR ON THE ATARI ST ...   "
        dc.b    "GREETINGS TO GHOST, VECTOR AND PHALANX, AND TO EVERYONE WHO EVER COUNTED CYCLES ...   $ % # @                    "
scroll_end:
        dc.b    0
        even
; The icosahedron: 12 vertices (0, ±1, ±φ) and their turns, and 20 faces
ico_verts:
        dc.d    -1.0,1.618034,0.0, 1.0,1.618034,0.0, -1.0,-1.618034,0.0, 1.0,-1.618034,0.0
        dc.d    0.0,-1.0,1.618034, 0.0,1.0,1.618034, 0.0,-1.0,-1.618034, 0.0,1.0,-1.618034
        dc.d    1.618034,0.0,-1.0, 1.618034,0.0,1.0, -1.618034,0.0,-1.0, -1.618034,0.0,1.0
ico_faces:
        dc.w    0,11,5, 0,5,1, 0,1,7, 0,7,10, 0,10,11
        dc.w    1,5,9, 5,11,4, 11,10,2, 10,7,6, 7,1,8
        dc.w    3,9,4, 3,4,2, 3,2,6, 3,6,8, 3,8,9
        dc.w    4,9,5, 2,4,11, 6,2,10, 8,6,7, 9,8,1
        even

        include "../demo/tables.i"
        include "calm.i"
        include "tube.i"

        even
font:   incbin  "../demo/font.bin"
        even
song:   incbin  "overdrive.n68s"

        bss

frame:          ds.l    1
pframe:         ds.l    1
part:           ds.l    1
part_frame:     ds.l    1
part_colours:   ds.l    1
front:          ds.l    1
back:           ds.l    1
sin1024:        ds.w    1024
stars:          ds.w    STARS*3
xt:             ds.b    320
yt:             ds.b    180
ball:           ds.b    16*16
        even
field:          ds.b    FW*FH
texture:        ds.b    256*256
texture2:       ds.w    256*256
scrollx:        ds.l    1
tscroll:        ds.l    1                       ; the tube's scroller
skip_held:      ds.b    1                       ; Space or the left button, last frame
        even
band:           ds.b    (BAND_H+1)*BAND_W       ; the tube's text, flat, and an empty line
tube_copper:    ds.l    2*((360*2)+(TUBE_LINES*7)+1)
trig:           ds.l    6*2                     ; doubles (ds.d is 16 bytes in rmac)
rotated:        ds.l    VERTS*3*2
projected:      ds.w    VERTS*2
tri:            ds.w    6
tx0:            ds.l    1
tx1:            ds.l    1
tx2:            ds.l    1
ty0:            ds.w    1
ty1:            ds.w    1
ty2:            ds.w    1
bar_top:        ds.w    3
        even
cop0:           ds.b    COP_SIZE
cop1:           ds.b    COP_SIZE
buf0:           ds.b    640*360
buf1:           ds.b    640*360
