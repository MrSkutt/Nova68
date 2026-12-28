# Glossary

The words of the old machines and of this book, in short. The chapter in brackets tells more.

| Word | Means |
|---|---|
| **Address register** | One of the CPU's registers A0–A7, which hold addresses: pointers into memory. A7 is the stack pointer. ([The 68040 in brief](31-68040.md)) |
| **Alpha** | How opaque a colour is, 0–255: the `$AA` of `$AARRGGBB`. Sprites and tiles use it; the bitmap ignores it |
| **Backdrop** | The one colour at the very back of the picture, seen wherever no layer covers it |
| **Beam** | Where the picture is being drawn right now. Nova 68 draws it top to bottom during the frame, as a television did, so colour changes land where the beam is ([Video](22-video.md#the-beam-raster-timing)) |
| **Big endian** | The most significant byte first. Every word and long in Nova 68 is stored that way |
| **Bitplane** | A picture of one bit a pixel. Several of them together give each pixel a colour index, one bit from each ([Video](22-video.md#bitplanes)) |
| **Blitter** | The chip that fills and copies rectangles of pixels while the CPU does other work ([The blitter](23-blitter.md)) |
| **Bob** | "Blitter object": a picture the blitter draws into the bitmap, unlike a sprite, which the video chip draws over it |
| **BSS** | The part of a program that is only reserved space, cleared to 0 when it is loaded; it takes no room in the file |
| **Byte, word, long** | 8, 16 and 32 bits: the sizes `.b`, `.w` and `.l` |
| **CCR** | The CPU's flags: X, N, Z, V and C, set by most instructions and tested by the branches |
| **Chunky pixels** | A byte (or more) for each pixel, as opposed to bitplanes |
| **Colour cycling** | Animation by changing palette entries instead of pixels: water that flows, a rotating stripe |
| **Copper** | The Amiga's co-processor that changed the video registers as the picture was drawn. Nova 68's line list does the same ([Video](22-video.md#the-line-list-copper)) |
| **Cycle** | The CPU's unit of time: 100 million a second, 1,666,666 a frame |
| **Data register** | One of the CPU's registers D0–D7, which hold numbers |
| **Double buffering** | Drawing into one screen while another is shown, then swapping them ([Recipes](33-recipes.md#double-buffering)) |
| **Fixed point** | A fraction kept in a whole number: 16.16 has 16 bits of whole number and 16 of fraction, so `$00018000` is 1.5. Signed, the whole part's top bit is the sign (−32,768 to 32,767; `$FFFF8000` is −0.5), which some write S15.16 |
| **FPU** | The floating-point unit, built into the 68040: real numbers, square roots, sines |
| **Frame** | One picture: 60 a second. Programs usually do their work once a frame |
| **HID code** | The number of a key, as USB keyboards give it: A is `$04`, Space `$2C` ([Input](25-input.md)) |
| **Interrupt** | A chip stopping the CPU to run a routine, then letting it go on where it was. The vertical blank is one |
| **Line list** | A list in RAM of video register changes, each for a line (and a place on it) of the picture ([Video](22-video.md#the-line-list-copper)) |
| **Local label** | A label starting with a dot, which only needs to be unique between two ordinary labels |
| **Modulo** | Bytes skipped after each line of the bitmap, to show part of a wider picture |
| **Palette** | The 256 colours that colour indices stand for, at `VID_PALETTE` |
| **Parallax** | Layers that scroll at different speeds, so the far ones seem further away |
| **Priority** | Which layer a sprite is drawn in front of, 0–3 |
| **Raster bars** | Bands of colour made by changing a colour on every line as the picture is drawn |
| **Relocation** | Adding the load address to the addresses in a program as it is loaded, so it can run where it lands |
| **RGB565, RGB888** | Pixels that are colours themselves: 16 bits (5 red, 6 green, 5 blue) or 24 bits (8 of each) |
| **ROM** | The system's own program, in read-only memory at `$F000 0000`: start-up, text, files, the music player ([The system ROM](34-rom.md)) |
| **Sprite** | An image the video chip draws over the picture at a position, without touching the bitmap |
| **Stack** | Memory the CPU uses for return addresses and saved registers, growing down from the top of RAM |
| **Stride** | The bytes from one line of a picture to the next: the width of the whole picture |
| **Supervisor mode** | The CPU's mode with every privilege. Nova 68 programs run in it |
| **Tile** | A small square picture, 8 × 8 or 16 × 16, used again and again by a tile map |
| **Tile map** | A grid of words, each choosing a tile: a whole level drawn from a few tiles |
| **Vector** | An address in the table at the bottom of RAM that says where the CPU goes on an interrupt or an exception |
| **Vertical blank** | The moment between two frames; the interrupt on level 6, which `ROM_WAITVBL` waits for |
