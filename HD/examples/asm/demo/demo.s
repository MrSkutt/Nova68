; An oldskool demo in the Amiga's spirit, in 320 × 240 (4:3):
;
;   - the copper (the line list) gives each line its own background colour: a night
;     sky with three raster bars swinging through it
;   - and the font's red its own colour: a rainbow running through the letters
;   - a starfield in three layers
;   - the logo, waving line by line
;   - a sine scroller with the big font, from an Atari ST and Amiga demo of the
;     late 1980s (font.png; nova_font.png is one drawn for Nova 68 by make_font.py)
;   - music from the tracker in AMOS Like Basic, played by the ROM
;
; Everything is drawn in the back buffer and shown at the vertical blank, with a
; line list for each buffer. make_data.py (in tools/assets/examples/asm/demo) makes font.bin and
; tables.i from font.png, and make_song.py the song (converted with nova68-convert).
;
; Build:  rmac -p -m68040 -i../../../../sdk -o demo.n68 demo.s
; Run:    dotnet run --project ../../../../src/Nova68.Host -- demo.n68

        include "nova68.i"

W               equ     320
H               equ     240
CW              equ     32              ; a character: 32 × 25 pixels
CH              equ     25
GLYPH           equ     CW*CH
RED             equ     23              ; the font's red: the rainbow colour
STARS           equ     150
LOGO_Y          equ     30
SCROLL_Y        equ     160             ; the scroller's middle line
SCROLL_SPEED    equ     3
COP_SIZE        equ     (H*2*8)+8

        text

start:
        lea     VID,a5
        move.w  #4,VID_MODE(a5)         ; 320 × 240

        ; The palette: 1–3 the stars, 17–23 the font
        lea     VID+VID_PALETTE,a0
        move.l  #$FF000000,(a0)
        move.l  #$FF505A70,4(a0)
        move.l  #$FF98A4C0,8(a0)
        move.l  #$FFFFFFFF,12(a0)
        lea     font_palette,a1
        lea     (17*4)(a0),a0
        moveq   #7-1,d0
.pal:   move.l  (a1)+,(a0)+
        dbf     d0,.pal

        bsr     init_stars

        lea     song,a0
        moveq   #1,d1                   ; over and over
        rom     ROM_MUSICPLAY

        move.l  #buf0,front
        move.l  #buf1,back
        move.l  #cop0,frontcop
        move.l  #cop1,backcop
        move.l  #-W,scrollx
        clr.l   frame

main:   move.l  back,a4
        bsr     clear
        bsr     stars
        bsr     logo
        bsr     scroller
        move.l  backcop,a0
        bsr     build_copper

        ; Shown from the next frame on
        move.l  back,VID_BITMAP(a5)
        move.l  backcop,VID_COPPER(a5)
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID_CTRL(a5)
        rom     ROM_WAITVBL
        move.l  front,d0
        move.l  back,front
        move.l  d0,back
        move.l  frontcop,d0
        move.l  backcop,frontcop
        move.l  d0,backcop
        addq.l  #1,frame
        bra     main

; ── Clearing the back buffer (A4) with the blitter ────────────────

clear:  lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)
        bne.s   .busy
        move.l  a4,BLT_DST(a0)
        move.l  #W,BLT_DST_STRIDE(a0)
        move.w  #W,BLT_W(a0)
        move.w  #H,BLT_H(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        clr.l   BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
.done:  btst    #0,BLT_CMD+3(a0)
        bne.s   .done
        rts

; ── Stars: [x in quarter pixels.w][y.w][speed.w][colour.w] ─────────

init_stars:
        lea     starlist,a0
        move.l  #$1234567,d6            ; the random seed
        moveq   #0,d7
.one:   bsr.s   random
        divul.l #W*4,d1:d0
        move.w  d1,(a0)+                ; x
        bsr.s   random
        divul.l #H,d1:d0
        move.w  d1,(a0)+                ; y
        move.l  d7,d0
        divul.l #3,d1:d0                ; the layer, 0–2
        moveq   #2,d0
        lsl.w   d1,d0
        move.w  d0,(a0)+                ; 2, 4 or 8 quarter pixels a frame
        addq.w  #1,d1
        move.w  d1,(a0)+                ; colour 1–3: the faster, the brighter
        addq.l  #1,d7
        cmp.l   #STARS,d7
        blo.s   .one
        rts

; D6 = the seed → D0 = a random number (and the new seed)
random: move.l  d6,d0
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,d6
        lsr.l   #8,d0
        rts

stars:  lea     starlist,a0
        move.w  #STARS-1,d7
.star:  move.w  (a0),d0
        sub.w   4(a0),d0
        bpl.s   .in
        add.w   #W*4,d0
.in:    move.w  d0,(a0)
        moveq   #0,d1
        move.w  2(a0),d1
        mulu.l  #W,d1
        lsr.w   #2,d0
        ext.l   d0
        add.l   d0,d1
        move.b  7(a0),(a4,d1.l)
        addq.l  #8,a0
        dbf     d7,.star
        rts

; ── The logo, every line of it moved sideways by its own wave ─────

LOGO_LEN        equ     7
LOGO_X          equ     (W-(LOGO_LEN*CW))/2

logo:   move.l  frame,d0                ; the whole logo bobs up and down
        add.l   d0,d0
        and.w   #255,d0
        lea     sine,a0
        move.w  (a0,d0.w*2),d0
        asr.w   #4,d0                   ; ±8
        add.w   #LOGO_Y,d0
        ext.l   d0
        mulu.l  #W,d0
        lea     (a4,d0.l),a3            ; its top line on the screen
        moveq   #0,d6                   ; the line in the font, 0–24
.line:  move.l  frame,d0                ; this line's wave: sin(10 · line + 5 · frame) · 7
        mulu.w  #5,d0
        move.w  d6,d1
        mulu.w  #10,d1
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a0,d0.w*2),d0
        muls.w  #7,d0
        asr.w   #7,d0
        add.w   #LOGO_X,d0
        ext.l   d0
        lea     (a3,d0.l),a2            ; where the line starts
        lea     logo_text,a1
        moveq   #LOGO_LEN-1,d5
.char:  moveq   #0,d0
        move.b  (a1)+,d0
        sub.w   #32,d0
        mulu.w  #GLYPH,d0
        move.w  d6,d1
        lsl.w   #5,d1                   ; × CW
        add.l   d1,d0
        lea     font,a6
        add.l   d0,a6                   ; the character's line
        moveq   #CW-1,d4
.px:    move.b  (a6)+,d0
        beq.s   .clear
        move.b  d0,(a2)
.clear: addq.l  #1,a2
        dbf     d4,.px
        dbf     d5,.char
        lea     W(a3),a3
        addq.w  #1,d6
        cmp.w   #CH,d6
        blo.s   .line
        rts

; ── The sine scroller: each column of the screen at its own height ──

scroller:
        move.l  scrollx,d6              ; the text's pixel at the screen's left edge
        lea     sine,a3
        lea     scroll_text,a1
        moveq   #0,d5                   ; the column on the screen
.col:   move.l  d6,d0
        add.l   d5,d0
        bmi     .next                   ; the text has not come in yet
        move.l  d0,d1
        lsr.l   #5,d1                   ; the character
        and.w   #CW-1,d0                ; the column in it
        moveq   #0,d2
        move.b  (a1,d1.l),d2
        beq     .next                   ; past the end
        sub.w   #32,d2
        bls     .next                   ; a space
        mulu.w  #GLYPH,d2
        lea     font,a2
        add.l   d2,a2
        add.w   d0,a2                   ; the column in the font
        ; its height: two waves running the other way from the text, so that the
        ; letters rise and fall as they go: sin(column − 2 · frame) · 20 + sin(2 · column + 5 · frame) · 8
        move.l  frame,d1
        add.w   d1,d1
        move.w  d5,d0
        sub.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d2
        muls.w  #20,d2
        move.l  frame,d1
        mulu.w  #5,d1
        move.w  d5,d0
        add.w   d0,d0
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a3,d0.w*2),d0
        muls.w  #8,d0
        add.l   d2,d0
        asr.l   #7,d0
        add.w   #SCROLL_Y-(CH/2),d0
        ext.l   d0
        mulu.l  #W,d0
        add.l   d5,d0
        lea     (a4,d0.l),a0            ; the column's top on the screen
        moveq   #CH-1,d4
.px:    move.b  (a2),d0
        beq.s   .clear
        move.b  d0,(a0)
.clear: lea     CW(a2),a2
        lea     W(a0),a0
        dbf     d4,.px
.next:  addq.l  #1,d5
        cmp.l   #W,d5
        blo     .col
        ; On; after the end the text comes in from the right again
        addq.l  #SCROLL_SPEED,d6
        bmi.s   .keep                   ; still coming in from the right
        move.l  d6,d0
        lsr.l   #5,d0
        cmp.l   #scroll_end-scroll_text,d0
        blo.s   .keep
        move.l  #-W,d6
.keep:  move.l  d6,scrollx
        rts

; ── The line list: the sky and bars in colour 0, the rainbow in the red ──

BARS            equ     3
BAR_LINES       equ     15

build_copper:
        ; The bars' top lines: 112 + sin(2 · frame + 85 · bar) · 95 / 127
        lea     sine,a1
        lea     bar_top,a2
        moveq   #0,d5
.bar:   move.l  frame,d0
        add.w   d0,d0
        move.w  d5,d1
        mulu.w  #85,d1
        add.w   d1,d0
        and.w   #255,d0
        move.w  (a1,d0.w*2),d0
        muls.w  #95,d0
        asr.l   #7,d0
        add.w   #(H/2)-(BAR_LINES/2),d0
        move.w  d0,(a2)+
        addq.w  #1,d5
        cmp.w   #BARS,d5
        blo.s   .bar

        move.l  frame,d7
        mulu.w  #3,d7                   ; where the rainbow starts
        moveq   #0,d6                   ; the line
.line:  lea     sky,a1
        move.l  (a1,d6.w*4),d0
        ; a bar over it? The last one is in front
        lea     bar_top,a2
        lea     bars,a1
        moveq   #BARS-1,d5
.test:  move.w  d6,d1
        sub.w   (a2)+,d1
        bmi.s   .nobar
        cmp.w   #BAR_LINES,d1
        bhs.s   .nobar
        move.l  (a1,d1.w*4),d0
.nobar: lea     BAR_LINES*4(a1),a1
        dbf     d5,.test
        move.w  d6,(a0)+
        move.w  #VID_PALETTE,(a0)+
        move.l  d0,(a0)+
        ; the rainbow: four steps a line, moving with time
        move.w  d6,d0
        lsl.w   #2,d0
        add.w   d7,d0
        and.w   #255,d0
        lea     rainbow,a1
        move.w  d6,(a0)+
        move.w  #VID_PALETTE+(RED*4),(a0)+
        move.l  (a1,d0.w*4),(a0)+
        addq.w  #1,d6
        cmp.w   #H,d6
        blo.s   .line
        move.w  #COP_END,(a0)+
        clr.w   (a0)+
        clr.l   (a0)+
        rts

        data

logo_text:      dc.b    "NOVA 68"
scroll_text:
        dc.b    "@  NOVA 68 PRESENTS AN OLDSKOOL DEMO IN THE SPIRIT OF THE AMIGA ...    "
        dc.b    "RAINBOW RASTERS FROM THE COPPER, RASTER BARS, STARS AND A SINE SCROLLER, "
        dc.b    "ALL IN 320 X 240 ON A 68040 WITH AN FPU ...    "
        dc.b    "THE MUSIC WAS WRITTEN FOR THE TRACKER IN AMOS LIKE BASIC AND IS PLAYED BY THE ROM'S "
        dc.b    "OWN 68K REPLAY ROUTINE ON EIGHT OF THE THIRTY-TWO VOICES ...    "
        dc.b    "GREETINGS TO EVERYONE WHO EVER TYPED IN A DEMO FROM A MAGAZINE, "
        dc.b    "AND TO ALL THE AMIGA AND ATARI ST SCENERS OUT THERE!    "
        dc.b    "$ % # @    LET'S WRAP ...                    "
scroll_end:
        dc.b    0
        even

        include "tables.i"

        even
font:   incbin  "font.bin"
        even
song:   incbin  "demo.n68s"

        bss

frame:          ds.l    1
scrollx:        ds.l    1
front:          ds.l    1
back:           ds.l    1
frontcop:       ds.l    1
backcop:        ds.l    1
bar_top:        ds.w    BARS
starlist:       ds.w    STARS*4
        even
buf0:           ds.b    W*H
buf1:           ds.b    W*H
cop0:           ds.b    COP_SIZE
cop1:           ds.b    COP_SIZE
