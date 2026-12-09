# Video

The video chip draws the picture line by line from what is in RAM: a bitmap, two tile layers and 256 sprites, in a mode chosen with `VID_MODE`. Everything is in place again for the next frame, so moving a sprite is one write.

## Modes

| Mode | Size | Pixels |
|---|---|---|
| 0 | 320 × 180 | 1 byte, palette |
| 1 | 640 × 360 | 1 byte, palette (what the ROM starts in) |
| 2 | 640 × 360 | 2 bytes, RGB565 |
| 3 | 1280 × 720 | 1 byte, palette |
| 4 | 320 × 240 (4:3) | 1 byte, palette |
| 5 | 640 × 480 (4:3) | 1 byte, palette |
| 6 | 640 × 480 (4:3) | 2 bytes, RGB565 |
| 7 | 640 × 360 | 3 bytes, RGB888: red, green, blue, every colour |
| 8 | 640 × 480 (4:3) | 3 bytes, RGB888 |

In the palette modes the bitmap can also be eight bitplanes instead of a byte a pixel, see [Bitplanes](#bitplanes).

The palette has 256 colours of `$AARRGGBB`; alpha is used by sprites and tiles. From the back to the front the layers are: the backdrop colour, sprites of priority 0, the bitmap, priority 1, tile layer 1, priority 2, tile layer 0, priority 3.

## A bitmap and a palette

```asm
        include "nova68.i"

        text
start:  lea     VID,a5
        move.w  #4,VID_MODE(a5)                 ; 320 × 240
        move.l  #screen,VID_BITMAP(a5)
        move.w  #VID_CTRL_BITMAP,VID_CTRL(a5)
        move.l  #$FF2050C0,VID_PALETTE+(1*4)(a5) ; colour 1: blue
        lea     screen,a0
        move.l  #320*240,d0
.fill:  move.b  #1,(a0)+                        ; fill the screen with it
        subq.l  #1,d0
        bne.s   .fill
.wait:  rom     ROM_WAITVBL
        bra.s   .wait

        bss
screen: ds.b    320*240
```

> **Note:** rmac computes expressions from left to right, so `VID_PALETTE+1*4` becomes `(VID_PALETTE+1)*4`. Write the parentheses, as above.

For smooth movement, draw in one buffer while the other is shown, and swap `VID_BITMAP` after `ROM_WAITVBL`: the change is seen from the next frame.

## Scrolling and modulo

`VID_SCROLLX` moves the bitmap that many pixels to the left (negative: to the right), and `VID_MODULO` is the number of bytes skipped after each line. Together they make the screen a window on a larger picture: a picture 1280 pixels wide in mode 1 has the modulo 640 (its lines are 1280 bytes, the screen shows 640 of them), and the scroll pans across it. Up and down is `VID_BITMAP`, a line further on. Both work in every bitmap mode, and the line list can change them line by line, for waves or a split screen.

```asm
        move.l  #640,VID+VID_MODULO             ; a picture twice the screen's width
        move.l  d0,VID+VID_SCROLLX              ; seen from x = D0
```

## 24-bit colour

Modes 7 and 8 show every colour: three bytes a pixel, red, green and blue, the bitmap's lines 640 × 3 bytes long (and the modulo). The blitter fills, copies and blends in the same format (`BLT_RGB888`). Sprites and tiles still have the palette's colours and are drawn over it.

## Bitplanes

With `VID_CTRL_PLANES` in `VID_CTRL` the bitmap of a palette mode is read as eight bitplanes instead of a byte a pixel, as on the Atari ST and the Amiga but freer: the planes lie one after the other in memory, each a picture of one bit a pixel (the leftmost pixel in bit 7), and plane *k* gives bit *k* of the colour.

- A plane's line is the screen's width / 8 bytes, and the modulo after it. A plane is that many lines; `VID_PLANESTEP` gives another distance from one plane to the next.
- `VID_PLANES` uses fewer planes (1–8): 4 planes are 16 colours in half the memory.
- `VID_SCROLLX` scrolls them pixel by pixel, also within a byte. Each plane also has its own scroll on top of it (`VID_PLANESCROLL`) and its own address (`VID_PLANEADDR`, 0 = where it would be): planes 0–3 can be a background and 4–7 a foreground that scroll at their own speeds, each plane anywhere in memory.

```asm
        move.w  #VID_CTRL_BITMAP|VID_CTRL_PLANES,VID+VID_CTRL
        move.w  #4,VID+VID_PLANES               ; 16 colours
        move.l  d0,VID+VID_PLANESCROLL+(2*4)    ; plane 2 scrolls on its own
```

## Sprites

A sprite is an image in RAM, 1–64 pixels each way, one byte per pixel; colour 0 is see-through. Its position is in 16.16 fixed point, so it can move by fractions of a pixel, and it can be scaled, rotated about its centre, flipped and made transparent.

```asm
        lea     VID+VID_SPRITE,a0               ; sprite 0
        move.l  #rocket,SPR_IMAGE(a0)
        move.w  #32,SPR_W(a0)
        move.w  #32,SPR_H(a0)
        move.l  #160<<16,SPR_X(a0)              ; x = 160.0
        move.l  #100<<16,SPR_Y(a0)
        move.l  #$18000,SPR_SCALEX(a0)          ; 1.5 times as wide
        move.w  #16384,SPR_ANGLE(a0)            ; a quarter turn
        move.w  #SPR_ON|(3<<SPR_PRIO),SPR_CTRL(a0)
```

`VID_HIT` tests whether two sprites touch: write `a << 16 | b`, then read 1 if visible pixels of them overlap, as they are drawn (with zoom, rotation and flips).

## Tile layers

A tile layer is a map of 1–256 × 1–256 words, each a tile number (bits 0–11) and flips, over tiles of 8 × 8 or 16 × 16 bytes. The map repeats in every direction, so scrolling is one write per layer and the level can go on for ever.

```asm
        lea     VID+VID_TILE,a0                 ; tile layer 0, in front
        move.w  #64,TL_MAPW(a0)
        move.w  #32,TL_MAPH(a0)
        move.l  #map,TL_MAP(a0)
        move.l  #tiles,TL_TILES(a0)
        move.w  #TL_ON|TL_16,TL_CTRL(a0)
        move.l  d7,TL_SCROLLX(a0)               ; scroll
```

## The line list ("copper")

The line list is a list in RAM of 8-byte entries, `line.w, register.w, value.l`, that change any video register just before a line is drawn: a new background colour on every line, a split screen where each part scrolls on its own, raster bars, the same sprite used again further down. With `COP_WORD` in the register word the value is written as a word.

```asm
        lea     list,a0
        moveq   #0,d0                           ; the line
.line:  move.w  d0,(a0)+
        move.w  #VID_PALETTE,(a0)+              ; colour 0 …
        move.l  d0,d1                           ; … a blue that gets brighter downwards
        or.l    #$FF000000,d1
        move.l  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #240,d0
        blo.s   .line
        move.w  #COP_END,(a0)+
        move.l  #list,VID+VID_COPPER
        move.w  #VID_CTRL_BITMAP|VID_CTRL_COPPER,VID+VID_CTRL
```

The examples `copper` and `demo` use it for skies, raster bars, split scrollers and a rainbow through a font, and `chunky` for a whole picture with no bitmap at all: the backdrop changed every eight pixels along every line.

```asm
        move.w  d7,(a0)+                        ; on line D7 …
        move.w  #COP_HPOS,(a0)+                 ; … at x = 160 …
        move.l  #160,(a0)+
        move.w  d7,(a0)+                        ; … the backdrop red
        move.w  #VID_BACKDROP,(a0)+
        move.l  #$FF0000,(a0)+
```

## The beam: raster timing

The picture is drawn down the screen during the frame, as on a television: line *y* at cycle *y* × 1,666,666 / the picture's height, and along the line from left to right in that line's time. The frame starts, and the vertical blank interrupt comes, with the beam on line 0. `VID_BEAM` reads the line it is on now and `VID_BEAM_X` where on it.

The palette and the backdrop change where the beam is when the CPU writes them, on the line and along it, as on the Atari ST and the Amiga. In 640 × 360 a line is about 4,630 cycles, 7 a pixel, and a write to the palette takes about 4, so the CPU can change colours many times along a line: Spectrum 512's trick, with time to spare. It costs the CPU the lines it does it on; the line list (`COP_HPOS`) does the same at no cost.

The example `spectrum` does it the ST's way. A 16-colour picture in four bitplanes gets 16 new colours every 32 pixels of every line, over 13,000 in all. A fifth plane, the same on every line, makes the even segments use colours 0–15 and the odd ones 16–31, so while one bank shows, the CPU fills the other for the next segment: it waits for the beam with `VID_BEAM` and `VID_BEAM_X` read as one long (line × 65,536 + x) and has a whole segment's time, about 930 cycles, for 16 writes. The old way to see how long a routine takes works: change colour 0 before it and back after it, and it leaves a band as tall as its time. The other registers (the bitmap's address, the layers, the sprites) are read once a frame, so changing them while drawing does not tear the picture.

```asm
main:   rom     ROM_WAITVBL
        move.l  #$FFD02828,VID+VID_PALETTE      ; colour 0 red …
        bsr     my_routine
        move.l  #$FF000000,VID+VID_PALETTE      ; … and black again: the red band is its time
        bra.s   main
```

The machine runs the same cycles every frame, so the edges stand perfectly still; an interrupt, such as the music player's, takes its time from whatever it lands in. The example `raster` shows it. The editor's profiler (Debug → Profiler…) tells the same by routine and line.

## The picture tube

The host can show the picture as on a television or a monitor of the time: scanlines, a curved glass, the phosphor's stripes, darker corners and soft pixels. The user chooses it (Cmd+T in the machine's window, **View → CRT Settings…** in the editor); a program that wants a look of its own asks for it in `VID_CRT`. Its wish wins until the user presses Cmd+T, and a reset gives the choice back to the user. The effect is drawn as the picture is shown: it changes nothing in the picture the program draws, and costs it no time.

```asm
        move.w  #75,VID+VID_CRT_SCAN            ; the arcade monitor look
        move.w  #30,VID+VID_CRT_CURVE
        move.w  #70,VID+VID_CRT_MASK
        move.w  #40,VID+VID_CRT_VIGNETTE
        move.w  #135,VID+VID_CRT_BRIGHT
        move.w  #70,VID+VID_CRT_SOFT
        move.w  #CRT_ON,VID+VID_CRT
```

In Basic: `SCREEN CRT 1, 75, 30, 70, 40, 135, 70`. The CRT Settings window gives the line for the look on its sliders.

### Video – $FF01 0000

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | VID_MODE | W | RW | Graphics mode 0–8 (see [Modes](#modes)). Invalid values become 0 |
| $02 | VID_CTRL | W | RW | Bit 0 = bitmap layer on, bit 1 = line list on, bit 2 = the bitmap as bitplanes |
| $04 | VID_BITMAP | L | RW | Address of the frame buffer in RAM |
| $08 | VID_WIDTH | W | R | Width in pixels in the current mode |
| $0A | VID_HEIGHT | W | R | Height in pixels in the current mode |
| $0C | VID_BACKDROP | L | RW | Backdrop colour `$00RRGGBB`, shown where no layer covers it |
| $10 | VID_COPPER | L | RW | Address of the line list in RAM (see below) |
| $14 | VID_HIT | L | RW | Collision test: write two sprite numbers as `a << 16 \| b`, then read 1 if visible (non-zero) pixels of the two overlap on the screen, as they are drawn now (size, zoom, rotation, flips), otherwise 0 |
| $18 | VID_BEAM | W | R | The line the picture is being drawn on now: 0 at the frame's start, the picture's height − 1 at its end. See [The beam](#the-beam-raster-timing) |
| $1A | VID_BEAM_X | W | R | Where on that line the beam is, in pixels |
| $20 | VID_CRT | W | RW | The picture tube effect: 0 (`CRT_USER`) as the user chose, 1 (`CRT_OFF`) off, 2 (`CRT_ON`) on with the six below. A reset sets 0. See [The picture tube](#the-picture-tube) |
| $22–$2C | VID_CRT_SCAN, _CURVE, _MASK, _VIGNETTE, _BRIGHT, _SOFT | 6 × W | RW | In percent: scanlines, the curve of the glass, the phosphor's stripes, darker corners, brightness (50–200, 100 = as it is), soft pixels |
| $30 | VID_SCROLLX | L | RW | The bitmap moved this many pixels to the left (signed), in every bitmap mode. See [Scrolling and modulo](#scrolling-and-modulo) |
| $34 | VID_MODULO | L | RW | Bytes skipped after each line of the bitmap (of each plane), signed |
| $38 | VID_PLANES | W | RW | Bitplanes: how many, 1–8 (0 = 8) |
| $3C | VID_PLANESTEP | L | RW | Bitplanes: bytes from one plane to the next (0 = one plane's size) |
| $40–$5C | VID_PLANESCROLL | 8 × L | RW | Each plane's own scroll, on top of VID_SCROLLX |
| $60–$7C | VID_PLANEADDR | 8 × L | RW | Each plane's own address (0 = VID_BITMAP + k × VID_PLANESTEP) |
| $1000–$13FF | VID_PALETTE | L × 256 | RW | Palette, `$AARRGGBB` per entry |

| Mode | Resolution | Format | Frame buffer |
| --- | --- | --- | --- |
| 0 | 320 × 180 | 1 byte/pixel, palette | 57 600 bytes |
| 1 | 640 × 360 | 1 byte/pixel, palette | 230 400 bytes |
| 2 | 640 × 360 | 2 bytes/pixel, RGB565 | 460 800 bytes |
| 3 | 1280 × 720 | 1 byte/pixel, palette | 921 600 bytes |
| 4 | 320 × 240 (4:3) | 1 byte/pixel, palette | 76 800 bytes |
| 5 | 640 × 480 (4:3) | 1 byte/pixel, palette | 307 200 bytes |
| 6 | 640 × 480 (4:3) | 2 bytes/pixel, RGB565 | 614 400 bytes |

- The frame buffer is line by line without padding: the line length is width × bytes per pixel.
- The picture is drawn at the end of each frame, and then vblank is raised. Swapping VID_BITMAP in the vblank routine gives clean double buffering.
- If the frame buffer does not fit in RAM, the backdrop colour is shown.
- The bitmap layer is always opaque. The palette's alpha is used by the tile layers and sprites.

#### Layers and priority

The picture is built from the back to the front:

1. The backdrop colour
2. Sprites with priority 0
3. The bitmap layer
4. Sprites with priority 1
5. Tile layer 1
6. Sprites with priority 2
7. Tile layer 0
8. Sprites with priority 3

- **Order within a priority:** a sprite with a higher number is in front of one with a lower number.
- **Colours:** tiles and sprites are 8 bits per pixel with palette indices. Index 0 is always transparent. The palette's alpha (`$AA` in `$AARRGGBB`) blends the colour with what is behind it: 255 is opaque and 0 invisible. The ROM's palette has alpha 255. Remember the alpha when you write your own colours: `$FF5050` is `$00FF5050` and is invisible in tiles and sprites.
- **When the registers are read:** when the picture is drawn at the end of each frame. Change them in vblank for smooth movement.

#### The line list ("copper")

The line list changes video registers in the middle of the picture. It is used for split screens with parts that scroll on their own, re-pointed graphics, banded parallax, colour gradients and raster bars, and sprites reused further down the screen.

The list is in RAM, and VID_COPPER points at it. It is on when bit 1 of VID_CTRL is set. Each entry is 8 bytes:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | W | The line the entry applies to. $FFFF ends the list |
| 2 | W | The register, as an offset in the video block ($0000–$3FFF). Bit 14 ($4000) means the value is written as a word, otherwise as a long |
| 4 | L | The value. A word write uses the low word |

- **Order:** the entries must be in line order. All entries for a line run before the line is drawn, so entries for line 0 apply to the whole picture from the start. At most 65,536 entries per frame.
- **On the line:** an entry with the register word `COP_HPOS` is a place: the entries after it on the same line happen when the beam gets to x = its value, and the line is drawn in pieces, each with the registers as they are then. Colours, scrolls, pointers and sprites can all change along a line.
- **What can be changed:** all video registers: the layers, scroll, maps, tile graphics, VID_BITMAP, backdrop colour, palette and sprites. The exceptions are VID_MODE, the read-only size registers and VID_COPPER, which do not change mid-picture.
- **This frame only:** the changes apply only to the frame being drawn. Each frame starts with the registers the CPU wrote, so the list only needs the deviations, and the CPU never sees the line list's values.
- **Line *y* always shows line *y* of what is pointed at:** VID_BITMAP shows line *y* of the frame buffer, and a tile layer shows map line *y* + TL_SCROLLY. To make another buffer or map start from its top on line *L*, set VID_BITMAP = buffer − *L* · line length, or TL_SCROLLY = wanted line − *L*.
- **When it is read:** the list is read when the picture is drawn at the end of the frame. Build it in vblank.

#### Tile layers – $FF01 0100 and $FF01 0120

Two layers, *n* = 0 and 1, at $FF01 0100 + *n* · $20.

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $00 | TL_CTRL | W | Bit 0 = layer on, bit 1 = 16 × 16 pixel tiles (otherwise 8 × 8) |
| $02 | TL_MAPW | W | Map width in tiles, 1–256 |
| $04 | TL_MAPH | W | Map height in tiles, 1–256 |
| $08 | TL_MAP | L | Address of the map in RAM. One word per tile, row by row |
| $0C | TL_TILES | L | Address of the tile graphics. Tile *t* is at TL_TILES + *t* · 64 (8 × 8) or *t* · 256 (16 × 16), row by row |
| $10 | TL_SCROLLX | L | Where the layer starts, in pixels, signed |
| $14 | TL_SCROLLY | L | |

- **The map entry:** bits 0–11 are the tile number (0–4095), bit 12 flips horizontally and bit 13 vertically.
- **The map wraps** in all directions, so scrolling forever is just counting TL_SCROLLX up.
- **Parallax** comes from scrolling the layers at different speeds.

#### Sprites – $FF01 2000

256 sprites, *n* = 0–255, at $FF01 2000 + *n* · $20.

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $00 | SPR_CTRL | W | Bit 0 = on, bit 1 = flip horizontally, bit 2 = flip vertically, bits 4–5 = priority 0–3 |
| $02 | SPR_ALPHA | W | Transparency: 0 opaque – 255 invisible |
| $04 | SPR_X | L | Left edge in pixels, 16.16 (sub-pixels for smooth movement) |
| $08 | SPR_Y | L | Top edge in pixels, 16.16 |
| $0C | SPR_IMAGE | L | Address of the image in RAM: 8 bits per pixel, row by row, width × height bytes |
| $10 | SPR_W | W | Width 1–64 |
| $12 | SPR_H | W | Height 1–64 |
| $14 | SPR_SCALEX | L | Scale, 16.16. 0 counts as 1.0 |
| $18 | SPR_SCALEY | L | |
| $1C | SPR_ANGLE | W | Clockwise rotation, 65536 = one turn |

- **Scaling and rotation** happen around the sprite's centre, (X + width/2, Y + height/2). Without scaling and rotation, the image's top left corner is at (X, Y).
- **Limits:** there is no limit to how many sprites may be visible on a line.
