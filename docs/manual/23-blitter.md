# The blitter

The blitter fills and copies rectangles of pixels while the CPU goes on. A copy can scale, flip, skip a mask colour, and in RGB565 and RGB888 blend with alpha. It is set up with registers and started by writing `BLT_FILL` or `BLT_COPY` to `BLT_CMD`; bit 0 of `BLT_CMD` reads 1 while it works, and level 3 interrupts when it is done.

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
