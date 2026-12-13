# The blitter

The blitter fills and copies rectangles of pixels while the CPU goes on with something else. A copy can scale, flip, skip a mask colour, and in RGB565 and RGB888 blend with alpha. It is how a game clears its screen, draws its bobs, restores the background behind them and scrolls, without spending the CPU's time on moving bytes.

![A copy: a rectangle from a sheet of graphics to a place on the screen.](figures/blitter.svg)

## How it works

The blitter sees a rectangle in memory as four numbers: the address of its top-left pixel, the **stride** (the bytes from one row to the next, that is the width of the whole picture it is part of), and its width and height in pixels. The source and the destination each have their own address and stride, so a 32 × 32 bob can come from a sheet of 256 pixels' width and go to a screen of 640.

- **Set up, then start:** the registers are written first, and the command (`BLT_FILL` or `BLT_COPY`) last, to `BLT_CMD`. Starting takes a copy of the registers, so the next operation can be set up straight away.
- **The format** (`BLT_FORMAT`) is the size of a pixel: `BLT_8BIT` for palette indices, `BLT_RGB565`, or `BLT_RGB888`. The strides are always in bytes.
- **The time:** 16 cycles to start and 2 for each pixel it writes, while the CPU runs on.
- **The result lands in RAM all at once when it is done.** Then the busy bit (bit 0 of `BLT_CMD`) reads 0 and the level 3 interrupt comes. A new command while it is busy finishes the one before at once, so operations started one after the other always happen in order and none is lost.

| What | Pixels | Cycles | Of a frame |
|---|---|---|---|
| A 32 × 32 bob | 1,024 | 2,064 | 0.12 % |
| A 64 × 64 bob | 4,096 | 8,208 | 0.5 % |
| A 320 × 180 screen | 57,600 | 115,216 | 6.9 % |
| A 640 × 360 screen | 230,400 | 460,816 | 27.7 % |
| A 1280 × 720 screen | 921,600 | 1,843,216 | 110 % |

The cost is per pixel, whatever its size: an RGB888 pixel is three bytes for the same 2 cycles, so the blitter is at its best in the RGB modes.

> **Note:** As the result arrives all at once, the CPU must not draw into a rectangle the blitter is still working on: what the CPU writes there now is overwritten when the blitter is done. Wait for it first. Blitter operations among themselves need no waiting.

## Waiting for it

There are three ways, from the simplest to the quickest.

**Ask it.** Bit 0 of `BLT_CMD` is 1 while it works:

```asm
.busy:  btst    #0,BLT+BLT_CMD+3
        bne.s   .busy
```

**Let it tell you.** The level 3 interrupt comes when it is done. Put a routine at vector `$6C`, turn on bit 3 of `SYS_IRQ_ENABLE`, and acknowledge it in the routine:

```asm
        move.l  #blitter_done,$6C               ; the vector of level 3
        or.l    #1<<3,SYS+SYS_IRQ_ENABLE
        ; …
blitter_done:
        move.l  #1<<3,SYS+SYS_IRQ_PENDING      ; acknowledge level 3
        st      blit_ready                      ; tell the main loop
        rte
```

**Do not wait.** Start it and let the CPU do other work: move the players, read the controllers, play the music. Wait only where its result is needed. A program that keeps both busy gets the most out of the machine.

## Filling a rectangle

```asm
        lea     BLT,a0
.busy:  btst    #0,BLT_CMD+3(a0)                ; wait while it works
        bne.s   .busy
        move.l  #screen+(20*320)+10,BLT_DST(a0)  ; x 10, y 20
        move.l  #320,BLT_DST_STRIDE(a0)
        move.w  #100,BLT_W(a0)
        move.w  #50,BLT_H(a0)
        clr.w   BLT_FORMAT(a0)                  ; 8 bits a pixel
        clr.w   BLT_FLAGS(a0)
        move.l  #5,BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
```

## Clearing the screen as fast as possible

Almost every frame of a game or a demo starts by clearing the screen it is about to draw. Here are the ways to clear a 640 × 360 screen of a byte a pixel (230,400 bytes), measured on Nova 68:

| How | Cycles | Of a frame |
|---|---|---|
| A byte at a time: `clr.b (a0)+`, `subq.l`, `bne` | 3,686,580 | 221 % |
| A long at a time: `clr.l (a0)+`, `dbf` | 806,423 | 48 % |
| 16 × `move.l d1,(a0)+` a turn of the loop | 252,025 | 15 % |
| `movem.l` of 12 registers, 48 bytes a turn | 278,458 | 17 % |
| `move16`, 16 bytes a turn | 144,047 | 8.6 % |
| The blitter, waiting for it | 460,916 | 27.7 % |
| The blitter and `move16` together | 110,200 | 6.6 % |
| The blitter, not waiting | 87 | 0 % |

What it shows:

- **Fewer turns of the loop.** The loop's own instructions cost as much as the clearing: unrolling 16 writes a turn is three times as fast as one.
- **`move16` is the CPU's quickest:** the 68040 copies a whole line of 16 bytes in one instruction. It needs addresses on a 16-byte boundary, and it copies, so it clears by copying zeros forward from a line it has cleared first.
- **The blitter is not the fastest at bytes** (2 cycles a pixel, and a pixel is a byte here), **but it costs the CPU nothing.** Started at the top of a frame, it has cleared the screen while the CPU moves everything in the game, and the CPU only waits if it gets there first.
- **Both together are the quickest:** the blitter clears the top quarter while the CPU clears the rest with `move16`, and both are done after 6.6 % of the frame.

```asm
; Clear a 640 × 360 screen (a byte a pixel, at A0, on a 16-byte boundary):
; the blitter the top 86 lines, the CPU the other 274
clear:  lea     BLT,a1
        move.l  a0,BLT_DST(a1)
        move.l  #640,BLT_DST_STRIDE(a1)
        move.w  #640,BLT_W(a1)
        move.w  #86,BLT_H(a1)
        clr.w   BLT_FORMAT(a1)
        clr.w   BLT_FLAGS(a1)
        clr.l   BLT_FILL_COLOR(a1)
        move.l  #BLT_FILL,BLT_CMD(a1)
        adda.l  #86*640,a0                      ; the CPU's part
        move.l  a0,a2
        clr.l   (a0)+                           ; its first 16 bytes …
        clr.l   (a0)+
        clr.l   (a0)+
        clr.l   (a0)+
        move.w  #((274*640)/16)-2,d0
.copy:  move16  (a2)+,(a0)+                     ; … copied on, 16 bytes at a time
        dbf     d0,.copy
.wait:  btst    #0,BLT_CMD+3(a1)                ; and the blitter is done too
        bne.s   .wait
        rts
```

`move16` ignores the lowest four bits of its addresses, so the screen must start on a 16-byte boundary. Reserve 16 bytes more and round the address up once, at the start, and use that address as the screen's:

```asm
        lea     screen_mem+15,a0
        move.l  a0,d0
        and.w   #$FFF0,d0                       ; rounded up to a multiple of 16
        move.l  d0,screen
        move.l  d0,VID+VID_BITMAP
        ; …
        bss
screen:     ds.l    1
screen_mem: ds.b    (640*360)+16
```

The split of 86 lines is where both take as long. In the RGB modes the blitter does three bytes for the cost of one, so there it can take the larger part, or all of it.

> **Tip:** A screen does not always need clearing. If the background is drawn anyway (a tile layer, a picture copied in), or only a few bobs move, restore just the rectangles they covered: see the next sections.

## Copying with a mask

A copy reads `BLT_SRC` (with its own stride) and writes `BLT_DST`. With `BLT_MASK` the pixels of `BLT_MASK_COLOR` are left out, which is how bobs are drawn over a background. Setting `BLT_SRC_W` and `BLT_SRC_H` to another size than `BLT_W` × `BLT_H` scales.

```asm
        move.l  #ball,BLT_SRC(a0)
        move.l  #32,BLT_SRC_STRIDE(a0)
        move.l  #screen+(100*320)+150,BLT_DST(a0)
        move.l  #320,BLT_DST_STRIDE(a0)
        move.w  #64,BLT_W(a0)                   ; drawn 64 × 64 …
        move.w  #64,BLT_H(a0)
        move.w  #32,BLT_SRC_W(a0)               ; … from 32 × 32
        move.w  #32,BLT_SRC_H(a0)
        move.w  #BLT_MASK,BLT_FLAGS(a0)
        clr.l   BLT_MASK_COLOR(a0)              ; colour 0 is see-through
        move.l  #BLT_COPY,BLT_CMD(a0)
```

## Bobs over a background

A bob ("blitter object") is a picture drawn into the bitmap, unlike a sprite, which the video chip draws over it. The classic way to move bobs over a background without clearing the whole screen, every frame:

1. **Restore:** copy the background back over the rectangle where the bob was drawn last time, from a clean copy of the background.
2. **Draw:** copy the bob to its new place, with the mask.

With two screens (double buffering) each screen remembers where it drew its bobs, two frames ago. The restore is a plain copy between two pictures of the same width, so source and destination have the same stride:

```asm
; Restore the 32 × 32 rectangle at D0 (an offset into the screen) from the background
restore: lea    BLT,a0
        lea     background,a1
        add.l   d0,a1
        move.l  a1,BLT_SRC(a0)
        move.l  screen_back,a1                  ; the screen being drawn
        add.l   d0,a1
        move.l  a1,BLT_DST(a0)
        move.l  #640,BLT_SRC_STRIDE(a0)
        move.l  #640,BLT_DST_STRIDE(a0)
        move.l  #(32<<16)|32,BLT_W(a0)          ; BLT_W and BLT_H in one write
        clr.l   BLT_SRC_W(a0)                   ; the same size: no scaling
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
        rts
```

Restore all the bobs first and draw them after, so that no bob's restore wipes out another bob. As the blitter does them in order, the CPU can start them all without waiting.

## Scrolling a picture in place

Source and destination may overlap: the blitter reads the whole source before it writes anything. So a screen can be moved up a line by copying it onto itself one line higher, and only the new bottom line needs drawing:

```asm
        lea     BLT,a0
        move.l  #screen+640,BLT_SRC(a0)         ; from line 1 …
        move.l  #screen,BLT_DST(a0)             ; … to line 0
        move.l  #640,BLT_SRC_STRIDE(a0)
        move.l  #640,BLT_DST_STRIDE(a0)
        move.w  #640,BLT_W(a0)
        move.w  #359,BLT_H(a0)
        clr.l   BLT_SRC_W(a0)
        clr.w   BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #BLT_COPY,BLT_CMD(a0)
```

For scrolling a whole screen, `VID_SCROLLX`, the modulo and `VID_BITMAP` are free (see [Scrolling and modulo](22-video.md#scrolling-and-modulo)); the blitter is for moving parts of it, a text scroller in a window for instance.

## Scaling and flipping

`BLT_SRC_W` and `BLT_SRC_H` are the size to read; `BLT_W` and `BLT_H` the size to write. When they differ, the picture is scaled to fit, with the nearest pixel: twice the size, half, or stretched one way only. `BLT_FLIPX` and `BLT_FLIPY` mirror it, so a character needs its graphics facing one way only. 0 in `BLT_SRC_W` or `BLT_SRC_H` means the same as the destination.

## Blending in the RGB modes

In RGB565 and RGB888 a copy or a fill with `BLT_BLEND` mixes with what is there: `BLT_ALPHA` is how much of the new colour, 0–255. A black fill with a low alpha over the whole screen every frame, instead of clearing it, leaves trails behind everything that moves; a half-transparent black rectangle is a shadow or a panel behind text.

```asm
        lea     BLT,a0                          ; darken a 640 × 360 RGB565 screen a little
        move.l  #screen,BLT_DST(a0)
        move.l  #640*2,BLT_DST_STRIDE(a0)
        move.w  #640,BLT_W(a0)
        move.w  #360,BLT_H(a0)
        move.w  #BLT_RGB565,BLT_FORMAT(a0)
        move.w  #BLT_BLEND,BLT_FLAGS(a0)
        move.w  #40,BLT_ALPHA(a0)               ; 40/255 of black
        clr.l   BLT_FILL_COLOR(a0)
        move.l  #BLT_FILL,BLT_CMD(a0)
```

### Blitter – $FF02 0000

The blitter fills and copies rectangles in RAM, with scaling, flipping, a mask colour and alpha blending. It works alongside the CPU and interrupts on level 3 (vector $6C) when it is done.

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $00 | BLT_CMD | L | Write 1 (fill) or 2 (copy) to start. Read: bit 0 = busy |
| $04 | BLT_SRC | L | Source address (top left pixel) |
| $08 | BLT_SRC_STRIDE | L | Bytes per source row, signed |
| $0C | BLT_DST | L | Destination address (top left pixel) |
| $10 | BLT_DST_STRIDE | L | Bytes per destination row, signed |
| $14 | BLT_W | W | Destination width in pixels |
| $16 | BLT_H | W | Destination height in pixels |
| $18 | BLT_SRC_W | W | Source width for scaling, 0 = the same as BLT_W |
| $1A | BLT_SRC_H | W | Source height for scaling, 0 = the same as BLT_H |
| $1C | BLT_FORMAT | W | 0 = 8 bits per pixel (palette index), 1 = 16 bits (RGB565, big endian), 2 = 24 bits (RGB888: red, green, blue) |
| $1E | BLT_FLAGS | W | Bit 0 = mask, bit 1 = blend, bit 2 = flip horizontally, bit 3 = flip vertically |
| $20 | BLT_MASK_COLOR | L | With the mask flag, source pixels with this value are skipped (transparent) |
| $24 | BLT_FILL_COLOR | L | The colour a fill writes |
| $28 | BLT_ALPHA | W | With the blend flag: 0–255, how much of the source to blend in (RGB565 and RGB888) |

- **Fill** writes BLT_FILL_COLOR into the destination rectangle. With the blend flag, it is blended over what is there.
- **Copy** copies the source rectangle to the destination. When BLT_SRC_W/H differ from BLT_W/H, the source is scaled to the destination size with the nearest pixel. Source and destination may overlap, for example to scroll a bitmap in place: the whole source is read before anything is written.
- **Blending** applies to RGB565 and RGB888, channel by channel: destination = source · alpha/255 + destination · (1 − alpha/255). Palette indices cannot be blended. In RGB888 the fill colour and the mask colour are `$00RRGGBB`.
- **Timing:** writing BLT_CMD takes a copy of the registers and starts the operation, so the next one can be set up straight away. It takes 16 + 2 CPU cycles per destination pixel; a whole 640 × 360 screen is about 4.6 ms. The result is in RAM when it is done: then the busy bit clears and level 3 is raised.
- **A new command while busy** first finishes the previous one at once, so no operation is lost.

```asm
        lea     BLT,a0
        move.l  #screen,BLT_DST(a0)
        move.l  #640*2,BLT_DST_STRIDE(a0)
        move.w  #640,BLT_W(a0)
        move.w  #360,BLT_H(a0)
        move.w  #BLT_RGB565,BLT_FORMAT(a0)
        clr.w   BLT_FLAGS(a0)
        move.l  #$001F,BLT_FILL_COLOR(a0)   ; blue
        move.l  #BLT_FILL,BLT_CMD(a0)
.wait:  btst    #0,BLT_CMD+3(a0)
        bne.s   .wait
```
