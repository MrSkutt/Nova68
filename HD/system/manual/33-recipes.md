# Recipes

Short pieces of code for the things almost every program needs, ready to copy. Each one assembles as it stands with `include "nova68.i"` at the top; the longer ones are whole programs. More recipes live in the chapters about the chips; they are listed at the end.

## The shape of a program

Most games and demos have the same skeleton: set everything up once, then do the same four things every frame until it is time to stop.

```asm
        include "nova68.i"

        text
start:  bsr     init                            ; once: screens, palette, tables
.frame: rom     ROM_WAITVBL                     ; wait for the next frame
        bsr     input                           ; read the keys and controllers
        bsr     move                            ; move everything
        bsr     draw                            ; draw the picture
        btst    #($29&7),INP+INP_KEYS+($29>>3)  ; Esc held?
        beq.s   .frame
        moveq   #0,d1                           ; the exit code
        rom     ROM_EXIT                        ; back to the ROM, which tidies up
```

`ROM_WAITVBL` keeps it at 60 frames a second on every computer. The ROM restores the screen, the vectors and the interrupts when the program ends, so a program may change anything it likes.

## Double buffering

On Nova 68 the picture is made from RAM at the end of each frame. A program that has finished its drawing by then never shows a half-drawn screen, even with one buffer. Double buffering is for the frames when it has not: two screens, one shown while the program draws in the other, swapped when the drawing is done. The picture shown is always a whole one, however long the drawing takes.

```asm
; Squares bouncing on a 320 × 180 screen, drawn by the blitter into the hidden one
        include "nova68.i"

SQUARES equ     8

        text
start:  lea     VID,a5
        clr.w   VID_MODE(a5)                    ; 320 × 180
        move.l  #screen1,shown
        move.l  #screen2,hidden
        move.l  #screen1,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        move.l  #$FF101838,VID_PALETTE(a5)      ; colour 0: dark blue
        move.l  #$FFFFC020,VID_PALETTE+4(a5)    ; colour 1: gold
.frame: move.l  hidden,a0                       ; draw where it is not seen …
        bsr     clear
        bsr     draw
.blit:  btst    #0,BLT+BLT_CMD+3                ; … until the blitter is done too,
        bne.s   .blit
        rom     ROM_WAITVBL
        move.l  hidden,d0                       ; then show it, and draw in the other
        move.l  shown,hidden
        move.l  d0,shown
        move.l  d0,VID_BITMAP(a5)
        bra.s   .frame

; Clear the screen at A0 with the blitter
clear:  lea     BLT,a2
        move.l  a0,BLT_DST(a2)
        move.l  #320,BLT_DST_STRIDE(a2)
        move.l  #(320<<16)|180,BLT_W(a2)        ; BLT_W and BLT_H
        clr.w   BLT_FORMAT(a2)
        clr.w   BLT_FLAGS(a2)
        clr.l   BLT_FILL_COLOR(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)
        rts

; Move the squares, and fill each one on the screen at A0
draw:   lea     squares,a1
        lea     BLT,a2
        move.l  #(12<<16)|12,BLT_W(a2)
        moveq   #1,d0
        move.l  d0,BLT_FILL_COLOR(a2)
        moveq   #SQUARES-1,d7
.next:  movem.w (a1),d0-d3                      ; x, y, dx, dy
        add.w   d2,d0
        cmp.w   #320-12,d0                      ; outside? (unsigned: both edges)
        blo.s   .xok
        neg.w   d2
        add.w   d2,d0
.xok:   add.w   d3,d1
        cmp.w   #180-12,d1
        blo.s   .yok
        neg.w   d3
        add.w   d3,d1
.yok:   movem.w d0-d3,(a1)
        addq.l  #8,a1
        mulu.w  #320,d1                         ; the square's top-left pixel
        add.l   d0,d1
        add.l   a0,d1
        move.l  d1,BLT_DST(a2)
        move.l  #BLT_FILL,BLT_CMD(a2)           ; the blitter does them in order
        dbf     d7,.next
        rts

        data
squares:
        dc.w    10,20,2,1, 100,50,-1,2, 200,90,3,-1, 50,150,-2,-2
        dc.w    280,30,1,3, 150,120,-3,1, 30,80,2,-3, 250,140,-1,-1

        bss
shown:  ds.l    1
hidden: ds.l    1
screen1: ds.b   320*180
screen2: ds.b   320*180
```

The swap is just a new address in `VID_BITMAP`: the screens are never copied. The program waits for the blitter before the swap, so that the screen it shows is finished; the fills themselves need no waiting, as the blitter does them in the order they were started.

## Lines

Bresenham's way draws a line with nothing but additions: it steps along the longer axis one pixel at a time, and keeps an error term that says when to step along the shorter one too.

```asm
; A line from (D0, D1) to (D2, D3) in colour D4, on a 640 × 360 screen at A0,
; a byte a pixel. Keeps every register.
line:   movem.l d0-d7/a0,-(sp)
        move.w  d1,d5
        mulu.w  #640,d5
        add.l   d5,a0
        adda.w  d0,a0                           ; A0 = the first pixel
        moveq   #1,d6                           ; a step in x: one byte …
        sub.w   d0,d2                           ; dx
        bpl.s   .right
        neg.w   d2
        moveq   #-1,d6                          ; … or back one
.right: move.l  #640,d7                         ; a step in y: a line down …
        sub.w   d1,d3                           ; dy
        bpl.s   .down
        neg.w   d3
        neg.l   d7                              ; … or up
.down:  cmp.w   d3,d2
        bhs.s   .long
        exg     d2,d3                           ; steeper than 45°: y is the long axis
        exg     d6,d7
.long:  move.w  d2,d5                           ; the pixels: the long axis's length + 1
        move.w  d2,d1
        asr.w   #1,d1                           ; the error starts at half
.plot:  move.b  d4,(a0)
        sub.w   d3,d1
        bpl.s   .same
        add.w   d2,d1
        add.l   d7,a0                           ; a step along the short axis
.same:  add.l   d6,a0                           ; a step along the long axis
        dbf     d5,.plot
        movem.l (sp)+,d0-d7/a0
        rts
```

A horizontal line is quicker as a blitter fill of height 1, and a filled rectangle is a fill of the whole of it.

## Text and numbers

The ROM writes text on its own screen, 80 × 45 characters in mode 1, which is what a program sees when it starts. It is a bitmap at `$0001 0000`; a program that changes the mode or `VID_BITMAP` no longer shows it.

```asm
        moveq   #30,d1                          ; column 30 …
        moveq   #10,d2                          ; … row 10
        rom     ROM_LOCATE
        moveq   #15,d1                          ; white …
        moveq   #2,d2                           ; … on blue
        rom     ROM_SETCOLOR
        lea     score_text,a0
        rom     ROM_PRINT
        move.l  score,d1
        rom     ROM_PRINTDEC                    ; the number, in decimal
        ; …
score_text:
        dc.b    "Score: ",0
        even
```

`ROM_PRINT` takes UTF-8, so `"Hög poäng"` comes out as written. `ROM_PRINTHEX` writes a number in hexadecimal, handy while looking for a bug.

## Keys and controllers

For a game, read the keys held now, or controller 0, which the keyboard plays too (the arrows, Z and X), so one piece of code serves both:

```asm
        move.w  INP+INP_PAD+PAD_BUTTONS,d0      ; controller 0, or the keyboard
        btst    #12,d0                          ; left
        beq.s   .notleft
        subq.w  #2,player_x
.notleft:
        btst    #13,d0                          ; right
        beq.s   .notright
        addq.w  #2,player_x
.notright:
```

Something that should happen once when a button goes down, not every frame while it is held (a shot, a menu choice), needs the state of the last frame too:

```asm
; Z clear when A (Z on the keyboard) has just been pressed
fire_pressed:
        move.w  INP+INP_PAD+PAD_BUTTONS,d0
        and.w   #1,d0                           ; A is bit 0
        move.w  fire_held,d1                    ; as it was last frame
        move.w  d0,fire_held
        not.w   d1
        and.w   d1,d0                           ; down now and not before
        rts

        bss
fire_held: ds.w 1
```

## Random numbers

A xorshift generator gives a new 32-bit number from the last one with three shifts and three exclusive ors. It repeats only after four billion numbers.

```asm
; → D0 = a random long. The seed may be anything but 0.
random: move.l  seed,d0
        move.l  d0,d1
        moveq   #13,d2
        lsl.l   d2,d1
        eor.l   d1,d0                           ; x ^= x << 13
        move.l  d0,d1
        moveq   #17,d2
        lsr.l   d2,d1
        eor.l   d1,d0                           ; x ^= x >> 17
        move.l  d0,d1
        lsl.l   #5,d1
        eor.l   d1,d0                           ; x ^= x << 5
        move.l  d0,seed
        rts

        data
seed:   dc.l    2463534242
```

A number from 0 to *n* − 1 (for *n* up to 65,535) is the top word times *n*, divided by 65,536:

```asm
        bsr     random
        swap    d0                              ; the top 16 bits
        mulu.w  #6,d0                           ; × 6 …
        swap    d0                              ; … ÷ 65536: a die, 0–5
```

The same seed gives the same numbers every time, which is good for testing. For different ones every time, add the frame counter (`SYS+SYS_FRAME_COUNT`) to the seed when the player presses Start.

## Raster bars

Coloured bars that swing up and down behind everything, the oldest trick of the demo scene: the line list gives the backdrop a new colour on every line. Built anew every frame, from a table of colours.

```asm
        include "nova68.i"

LINES   equ     360

        text
start:  lea     VID,a5
        move.w  #VID_CTRL_COPPER,VID_CTRL(a5)   ; no bitmap: the backdrop is the picture
        move.l  #list,VID_COPPER(a5)
.frame: bsr     bars
        rom     ROM_WAITVBL
        addq.w  #2,angle
        bra.s   .frame

bars:   lea     colours,a0                      ; all lines black
        move.w  #LINES-1,d0
.black: clr.l   (a0)+
        dbf     d0,.black
        lea     bar,a1                          ; three bars
        moveq   #3-1,d7
.bar:   move.w  angle,d0
        move.w  d7,d1
        mulu.w  #85,d1                          ; a third of a turn apart
        add.w   d1,d0
        and.w   #255,d0
        lea     sine,a2
        move.b  (a2,d0.w),d1                    ; −127 … 127
        ext.w   d1
        add.w   #127+40,d1                      ; the bar's top line: 40 … 294
        lea     colours,a0
        lea     (a0,d1.w*4),a0
        lea     bar,a1
        moveq   #26-1,d0                        ; the bar: 26 lines
.line:  move.l  (a1)+,d1
        move.w  d7,d2                           ; the bars further back are darker:
        beq.s   .put
.dim:   lsr.l   #1,d1                           ; half as bright …
        and.l   #$7F7F7F,d1                     ; … in each channel
        subq.w  #1,d2
        bne.s   .dim
.put:   move.l  d1,(a0)+
        dbf     d0,.line
        dbf     d7,.bar
        lea     colours,a0                      ; the list: the backdrop on every line
        lea     list,a1
        moveq   #0,d0
.list:  move.w  d0,(a1)+
        move.w  #VID_BACKDROP,(a1)+
        move.l  (a0)+,(a1)+
        addq.w  #1,d0
        cmp.w   #LINES,d0
        blo.s   .list
        move.w  #COP_END,(a1)
        rts

        data
bar:    dc.l    $200800,$401000,$601800,$802000,$A02800,$C03000,$E03800,$FF4000
        dc.l    $FF6020,$FF8040,$FFA060,$FFC080,$FFE0C0,$FFE0C0,$FFC080,$FFA060
        dc.l    $FF8040,$FF6020,$FF4000,$E03800,$C03000,$A02800,$802000,$601800
        dc.l    $401000,$200800
sine:                                           ; sin(i · 2π / 256) × 127
        dc.b    0,3,6,9,12,16,19,22,25,28,31,34,37,40,43,46
        dc.b    49,51,54,57,60,63,65,68,71,73,76,78,81,83,85,88
        dc.b    90,92,94,96,98,100,102,104,106,107,109,111,112,113,115,116
        dc.b    117,118,120,121,122,122,123,124,125,125,126,126,126,127,127,127
        dc.b    127,127,127,127,126,126,126,125,125,124,123,122,122,121,120,118
        dc.b    117,116,115,113,112,111,109,107,106,104,102,100,98,96,94,92
        dc.b    90,88,85,83,81,78,76,73,71,68,65,63,60,57,54,51
        dc.b    49,46,43,40,37,34,31,28,25,22,19,16,12,9,6,3
        dc.b    0,-3,-6,-9,-12,-16,-19,-22,-25,-28,-31,-34,-37,-40,-43,-46
        dc.b    -49,-51,-54,-57,-60,-63,-65,-68,-71,-73,-76,-78,-81,-83,-85,-88
        dc.b    -90,-92,-94,-96,-98,-100,-102,-104,-106,-107,-109,-111,-112,-113,-115,-116
        dc.b    -117,-118,-120,-121,-122,-122,-123,-124,-125,-125,-126,-126,-126,-127,-127,-127
        dc.b    -127,-127,-127,-127,-126,-126,-126,-125,-125,-124,-123,-122,-122,-121,-120,-118
        dc.b    -117,-116,-115,-113,-112,-111,-109,-107,-106,-104,-102,-100,-98,-96,-94,-92
        dc.b    -90,-88,-85,-83,-81,-78,-76,-73,-71,-68,-65,-63,-60,-57,-54,-51
        dc.b    -49,-46,-43,-40,-37,-34,-31,-28,-25,-22,-19,-16,-12,-9,-6,-3

        bss
angle:  ds.w    1
colours: ds.l   LINES
list:   ds.b    (LINES*8)+2
```

The bars are drawn back to front into the table, so the front one covers the others where they cross. The list costs the CPU nothing to show; building it is a few thousand cycles a frame.

## More recipes in the other chapters

| To … | See |
|---|---|
| Set a pixel in each format | [How a pixel becomes a colour](22-video.md#how-a-pixel-becomes-a-colour) |
| Clear the screen as fast as possible | [The blitter](23-blitter.md#clearing-the-screen-as-fast-as-possible) |
| Move bobs over a background | [Bobs over a background](23-blitter.md#bobs-over-a-background) |
| See how long a routine takes | [The beam](22-video.md#the-beam-raster-timing) |
| Show a picture made in the sprite editor | [Pictures: the .n68i file](32-assembler.md#pictures-the-n68i-file) |
| Do something every frame, behind the program | [Interrupts and the frame counter](26-system.md#interrupts-and-the-frame-counter) |
| Load a file | [Files](26-system.md#files) |
| Play a note | [Playing a note](24-sound.md#playing-a-note) |
| Play a song from the tracker | [The tracker player](34-rom.md#the-tracker-player) |
| Make a sine table with the FPU | [What the 68020 and 68040 added](31-68040.md#what-the-68020-and-68040-added) |
