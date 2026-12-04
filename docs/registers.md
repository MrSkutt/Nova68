# Nova 68 – hardware registers

All registers are big endian. Sizes: **B** = byte, **W** = word (16 bits), **L** = long (32 bits).
Registers can be read and written with any size. A byte or word access hits the corresponding part of the register.

## Start-up

The first two longs in ROM ($F000 0000) are the initial SSP and PC, like vectors 0 and 1 on an ordinary 68k.
On reset the emulator reads them, and the CPU starts in supervisor mode with SR = $2700 and VBR = 0.
The ROM (or the program) then fills the vector table in RAM from address 0.

Interrupts use autovectors: level *n* goes to vector 24 + *n*, i.e. address $60 + 4·*n*.
Vblank (level 6) therefore lands on **$78**.

## System registers – $FF00 0000

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | SYS_ID | L | R | `$4E363801`: "N68" + version 1 |
| $10 | IRQ_PENDING | L | R / W1C | Bit *n* = an interrupt on level *n* is pending. Write 1 to a bit to acknowledge it |
| $14 | IRQ_ENABLE | L | RW | Bit *n* = level *n* may reach the CPU. Bit 0 is unused |
| $18 | FRAME_COUNT | L | R | Frames since reset |
| $20 | TIMER_CTRL | L | RW | Bit 0 = timer running, bit 1 = audio sync, bit 2 = first tick at once on start. When bit 0 goes from 0 to 1 the counter restarts |
| $24 | TIMER_PERIOD | L | RW | The period in audio samples (48 kHz), 16.16 fixed point, at least 1. Applies from the next tick. 960 after reset |
| $28 | TIMER_TICKS | L | R | Ticks since the timer was started |
| $2C | TIMER_TEMPO | L | RW | ProTracker tempo (integer). Sets the period to the sample rate / (tempo · 0.4), computed exactly as AMOS Like Basic does. Reads as 0 when the period was written directly |

### The timer

The timer interrupts on level 5 (vector $74). It counts in audio samples rather than CPU cycles, so music played from the timer stays exactly in time with the sound.

- **The tick counter** works like the tracker in AMOS Like Basic: for each sample a counter goes down by 1, and when it reaches 0 or below there is a tick and the period is added.
- **The first tick** therefore comes ⌈period⌉ − 1 samples after the start, and tick *k* comes ⌈*k* · period⌉ − 1 samples after the start.
- **Fractional periods** keep time without drifting. ProTracker tempo *T* gives *T* · 0.4 ticks per second, i.e. a period of 120 000 / *T* samples. Tempo 125 gives 960 and tempo 128 gives 937.5.
- **Audio sync (bit 1):** when the timer ticks, audio rendering stops at the tick's sample until level 5 is acknowledged in IRQ_PENDING. Everything the interrupt routine writes to the sound chip before the acknowledgement is heard exactly on the tick's sample, however long the routine takes. So acknowledge last in the routine.

Interrupts are level triggered. An interrupt stays pending until it is acknowledged in IRQ_PENDING, so an interrupt routine must acknowledge before `rte`:

```asm
vbl:    move.l  #$40,$ff000010      ; acknowledge level 6
        rte
```

## Video – $FF01 0000

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | VID_MODE | W | RW | Graphics mode 0–6 (see below). Invalid values become 0 |
| $02 | VID_CTRL | W | RW | Bit 0 = bitmap layer on, bit 1 = line list on |
| $04 | VID_BITMAP | L | RW | Address of the frame buffer in RAM |
| $08 | VID_WIDTH | W | R | Width in pixels in the current mode |
| $0A | VID_HEIGHT | W | R | Height in pixels in the current mode |
| $0C | VID_BACKDROP | L | RW | Backdrop colour `$00RRGGBB`, shown where no layer covers it |
| $10 | VID_COPPER | L | RW | Address of the line list in RAM (see below) |
| $14 | VID_HIT | L | RW | Collision test: write two sprite numbers as `a << 16 \| b`, then read 1 if visible (non-zero) pixels of the two overlap on the screen, as they are drawn now (size, zoom, rotation, flips), otherwise 0 |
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

### Layers and priority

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

### The line list ("copper")

The line list changes video registers in the middle of the picture. It is used for split screens with parts that scroll on their own, re-pointed graphics, banded parallax, colour gradients and raster bars, and sprites reused further down the screen.

The list is in RAM, and VID_COPPER points at it. It is on when bit 1 of VID_CTRL is set. Each entry is 8 bytes:

| Offset | Size | Contents |
| --- | --- | --- |
| 0 | W | The line the entry applies to. $FFFF ends the list |
| 2 | W | The register, as an offset in the video block ($0000–$3FFF). Bit 14 ($4000) means the value is written as a word, otherwise as a long |
| 4 | L | The value. A word write uses the low word |

- **Order:** the entries must be in line order. All entries for a line run before the line is drawn, so entries for line 0 apply to the whole picture from the start. At most 8192 entries per frame.
- **What can be changed:** all video registers: the layers, scroll, maps, tile graphics, VID_BITMAP, backdrop colour, palette and sprites. The exceptions are VID_MODE, the read-only size registers and VID_COPPER, which do not change mid-picture.
- **This frame only:** the changes apply only to the frame being drawn. Each frame starts with the registers the CPU wrote, so the list only needs the deviations, and the CPU never sees the line list's values.
- **Line *y* always shows line *y* of what is pointed at:** VID_BITMAP shows line *y* of the frame buffer, and a tile layer shows map line *y* + TL_SCROLLY. To make another buffer or map start from its top on line *L*, set VID_BITMAP = buffer − *L* · line length, or TL_SCROLLY = wanted line − *L*.
- **When it is read:** the list is read when the picture is drawn at the end of the frame. Build it in vblank.

### Tile layers – $FF01 0100 and $FF01 0120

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

### Sprites – $FF01 2000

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

## Blitter – $FF02 0000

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
| $1C | BLT_FORMAT | W | 0 = 8 bits per pixel (palette index), 1 = 16 bits (RGB565, big endian) |
| $1E | BLT_FLAGS | W | Bit 0 = mask, bit 1 = blend, bit 2 = flip horizontally, bit 3 = flip vertically |
| $20 | BLT_MASK_COLOR | L | With the mask flag, source pixels with this value are skipped (transparent) |
| $24 | BLT_FILL_COLOR | L | The colour a fill writes |
| $28 | BLT_ALPHA | W | With the blend flag: 0–255, how much of the source to blend in (RGB565 only) |

- **Fill** writes BLT_FILL_COLOR into the destination rectangle. With the blend flag, it is blended over what is there.
- **Copy** copies the source rectangle to the destination. When BLT_SRC_W/H differ from BLT_W/H, the source is scaled to the destination size with the nearest pixel. Source and destination may overlap, for example to scroll a bitmap in place: the whole source is read before anything is written.
- **Blending** only applies to RGB565, channel by channel: destination = source · alpha/255 + destination · (1 − alpha/255). Palette indices cannot be blended.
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

## Sound – $FF03 0000

The sound chip has 32 voices with the same voice model as the synth in AMOS Like Basic. Each voice is a synth with two oscillators, or plays a sample from RAM instead of oscillator 1. The voices are mixed to 48 kHz 16-bit stereo. Instruments from the tracker in AMOS Like Basic sound the same, which `tools/AlbCompare` checks sample by sample.

Voice *n* is at $FF03 0000 + *n* · $100. All registers are longs.

- **Fixed point:** fractional values are signed 16.16 fixed point (`#60<<16` = 60.0), in the same units as the tracker's instruments: semitones, Hz, ms, percent and cents. Whole numbers are exact.
- **Integers:** registers marked *integer* are plain integers.
- **The right sample:** sound is rendered up to the current CPU cycle before a register changes, so a change is heard on the right sample within the frame.
- **The music itself:** the voices handle everything that happens per sample. Notes, effects, wave tables and point envelopes are handled per tick by a player in 68k code that writes the registers.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $00 | CMD | integer | Write: 1 key on, 2 key off, 3 silence at once, 4 clear the echo. Read: bit 0 = the voice is sounding, bits 8–10 = envelope stage (0 off, 1 attack, 2 decay, 3 sustain, 4 release) | – |
| $04 | PITCH | semitones | Pitch with MIDI numbering, A4 = 69. The frequency is 440 · 2^((*n* − 69) / 12) | 60 |
| $08 | VOLUME | percent | Volume 0–100 | 30 |
| $0C | PAN | percent | −100 left, 0 centre, 100 right | 0 |
| $10 | WAVE | integer | Oscillator 1: 0 square, 1 triangle, 2 sawtooth, 3 noise, 4 pulse, 5 reserved, 6 sine, 7 pulse & saw, 8 pulse & triangle, 9 saw & triangle, 10 pulse & saw & triangle (the SID's combined waveforms) | 0 |
| $14 | OSC2 | integer | Bits 0–7: waveform + 1 for oscillator 2, 0 = off. Bits 8–9: 0 mixed in, 1 ring-modulates oscillator 1, 2 syncs oscillator 1 | 0 |
| $18 | OSC2_PITCH | cents | Oscillator 2's pitch relative to the note | 0 |
| $1C | OSC2_MIX | percent | Share of oscillator 2 in the sound | 50 |
| $20 | PULSEWIDTH | percent | Pulse width 1–99 for pulse and the combined waveforms | 25 |
| $24 | PWM_DEPTH | percent | Pulse width modulation 0–49 | 0 |
| $28 | PWM_RATE | Hz | Rate of the pulse width modulation | 0 |
| $2C | ATTACK | ms | | 20 |
| $30 | DECAY | ms | | 50 |
| $34 | SUSTAIN | percent | | 70 |
| $38 | RELEASE | ms | | 100 |
| $3C | FILTER | integer | Bits 0–1: 0 off, 1 low-pass, 2 high-pass, 3 band-pass. Bit 8: the Amiga's "LED" filter (low-pass at 3.3 kHz) | 0 |
| $40 | CUTOFF | Hz | Cut-off frequency 20–18 000 | 2000 |
| $44 | RESONANCE | percent | 0–98 | 0 |
| $48 | FENV_DEPTH | Hz | Depth of the filter envelope, ±18 000 | 0 |
| $4C | FENV_ATTACK | ms | The filter envelope rises linearly | 5 |
| $50 | FENV_DECAY | ms | and then falls exponentially | 200 |
| $54 | VIB_DEPTH | cents | Vibrato | 0 |
| $58 | VIB_RATE | Hz | | 6 |
| $5C | MOD_SOURCE | integer | Bits 0–7: voice + 1 that ring-modulates this one, bits 8–15: voice + 1 that syncs it. 0 = none | 0 |
| $60 | ECHO_TIME | ms | 1–2000 | 300 |
| $64 | ECHO_FB | percent | How much of the echo comes back, 0–90 | 40 |
| $68 | ECHO_MIX | percent | Echo level, 0 = off. The echo is cleared when it is turned on | 0 |
| $6C | SMP_ADDR | integer | Address of the sample in RAM. A new address starts from the beginning | 0 |
| $70 | SMP_LENGTH | integer | Length in frames | 0 |
| $74 | LOOP_START | integer | Frame | 0 |
| $78 | LOOP_END | integer | Frame. At most LOOP_START means no loop | 0 |
| $7C | SMP_RATE | integer | The sample's own rate in Hz | 44100 |
| $80 | SMP_NOTE | semitones | The note at which the sample plays at its own rate | 60 |
| $84 | SMP_FORMAT | integer | 0 = oscillator, 1 = signed 8-bit, 2 = signed 16-bit (big endian), mono | 0 |
| $88 | SMP_POS | integer | Readable and writable position in the sample, in whole frames | 0 |
| $90 | LFO1 | integer | Bits 0–7 shape: 0 sine, 1 triangle, 2 square, 3 saw up, 4 saw down, 5 random. Bits 8–15 target: 0 off, 1 pitch, 2 volume, 3 cut-off, 4 resonance, 5 pulse width, 6 osc 2 pitch, 7 osc 2 mix, 8 pan. Bit 16: restart on key on | 0 |
| $94 | LFO1_RATE | Hz | 0–100 | 0 |
| $98 | LFO1_DEPTH | see text | Cents for pitch, semitones for cut-off, otherwise percent | 0 |
| $9C | LFO1_DELAY | ms | Time until the LFO reaches full depth after key on | 0 |
| $A0–$AC | LFO2… | | Like LFO1 | |

**Key on** starts the envelope from its current level (without a click) and restarts the filter envelope, the vibrato, the LFOs' delay and LFOs with bit 16. The sample also restarts. The oscillators' phase carries on where it was.

**Global registers**, $FF03 2000:

| Offset | Name | Unit | Description |
| --- | --- | --- | --- |
| $00 | AUD_RATE | integer | The sample rate, 48000 (read) |
| $04 | AUD_MASTER | percent | Master volume, 100 after reset |

Mixing: a voice in the centre is equally loud on both sides. Towards a side, the other side fades out. The sum goes through a soft clip above ±0.75.

### Reverb and delay

Each voice can send part of its sound to a global reverb and a global delay. They come after the voices' own echo and panning, so a voice's position in the stereo picture carries into the delay. With no sends they are off, and the voices sound exactly as in AMOS Like Basic.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| voice + $B0 | REVERB_SEND | percent | How much of the voice goes to the reverb | 0 |
| voice + $B4 | DELAY_SEND | percent | How much of the voice goes to the delay | 0 |
| $2010 | REVERB_SIZE | percent | The size of the room | 50 |
| $2014 | REVERB_DAMP | percent | How much the high frequencies are damped | 50 |
| $2018 | REVERB_LEVEL | percent | The reverb's level in the mix, 0–200 | 100 |
| $2020 | DELAY_TIME | ms | 1–2000 | 300 |
| $2024 | DELAY_FB | percent | How much of each repeat comes back, 0–95. The repeats get a little darker | 40 |
| $2028 | DELAY_LEVEL | percent | The delay's level in the mix, 0–200 | 100 |
| $202C | DELAY_MODE | integer | 0 stereo, 1 ping-pong: the repeats alternate left and right | 0 |

The reverb is Freeverb (eight comb filters and four all-pass filters per side). The effects keep running for 12 seconds after the last send is turned off, so the tails ring out.

### Streaming sound

The program can play its own sound from a ring buffer in RAM, for example a software mixer, a module player or sound made on the fly. The stream is mixed with the voices and goes through the master volume.

| Offset | Name | Unit | Description | After reset |
| --- | --- | --- | --- | --- |
| $2040 | STREAM_CTRL | integer | Bit 0: on. Bit 2: interrupt at each half. Bits 4–5: format, 0 = 16-bit stereo (left first), 1 = 16-bit mono, 2 = 8-bit mono. Read: bit 8 = the second half is playing | 0 |
| $2044 | STREAM_ADDR | integer | The buffer in RAM | 0 |
| $2048 | STREAM_FRAMES | integer | The buffer's length in frames (one sample, or a left and right pair), even | 0 |
| $204C | STREAM_POS | integer | The frame being played. Can be written to start somewhere else | 0 |
| $2050 | STREAM_RATE | integer | The stream's rate in Hz, 0 = the chip's own rate. Other rates are resampled linearly | 0 |
| $2054 | STREAM_VOLUME | percent | 0–200 | 100 |

- **Samples** are signed and big endian, as the 68000 writes them.
- **Double buffering:** with bit 2 set, the chip interrupts on level 4 (vector $70) each time it has played half the buffer, exactly on that sample. The interrupt routine fills the half that was just played: if bit 8 of STREAM_CTRL is set, the second half is playing, so fill the first. Acknowledge with bit 4 in SYS_IRQ_PENDING, and enable the level with bit 4 in SYS_IRQ_ENABLE.
- **The buffer** goes round: after the last frame comes the first.

```asm
        move.l  #stream_irq,(VEC_LEVEL4).w
        lea     AUD+AUD_GLOBAL,a0
        move.l  #buffer,AUD_STREAM_ADDR(a0)
        move.l  #2048,AUD_STREAM_FRAMES(a0)
        move.l  #8000,AUD_STREAM_RATE(a0)
        move.l  #STREAM_ON|STREAM_IRQ|STREAM_MONO8,AUD_STREAM_CTRL(a0)
        or.l    #1<<IRQ_STREAM,SYS+SYS_IRQ_ENABLE
```

See [examples/asm/stream](../examples/asm/stream/stream.s) and [examples/asm/effects](../examples/asm/effects/effects.s).

## File and host interface – $FF05 0000

A folder on the host computer is mounted as a drive. The program writes the arguments and then the command, and the result is in HOST_RESULT straight away. Negative results are error codes.

| Offset | Name | Size | Access | Description |
| --- | --- | --- | --- | --- |
| $00 | HOST_CMD | L | W | The command. It runs when the register is written |
| $04 | HOST_ARG0 | L | RW | Argument 0 |
| $08 | HOST_ARG1 | L | RW | Argument 1 |
| $0C | HOST_ARG2 | L | RW | Argument 2 |
| $10 | HOST_RESULT | L | R | Result of the last command |

| Command | Name | ARG0 | ARG1 | ARG2 | Result |
| --- | --- | --- | --- | --- | --- |
| 1 | OPEN | Path (UTF-8, zero-terminated) | Mode | – | Handle 1–16 |
| 2 | CLOSE | Handle | – | – | 0 |
| 3 | READ | Handle | Buffer | Length | Bytes read, 0 at end of file |
| 4 | WRITE | Handle | Buffer | Length | Bytes written |
| 5 | SEEK | Handle | Position (signed) | 0 start, 1 current, 2 end | New position |
| 6 | BOOTPATH | Buffer | Buffer size | – | Length of the start-up program's path, 0 = none |

- **Modes:** 0 read, 1 write (creates or empties), 2 read and write (existing file), 3 append (creates the file if it is missing).
- **Paths** are relative to the mounted folder. Both `/` and `\` work as separators, and a leading `/` means the drive's root. Paths that point out of the folder give an access error.
- **Buffers** must lie entirely in RAM.
- **Error codes:** −1 not found, −2 bad handle, −3 access denied, −4 too many open files, −5 I/O error, −6 bad argument, −7 no drive mounted, −8 unknown command.

## Input – $FF04 0000

Keyboard, mouse and up to four game controllers. Key codes are USB HID usage IDs, the same as SDL scancodes: A–Z = $04–$1D, 1–9, 0 = $1E–$27, Return $28, Esc $29, Backspace $2A, Tab $2B, Space $2C, F1–F12 $3A–$45, Right/Left/Down/Up $4F/$50/$51/$52, and the modifiers $E0–$E7.

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $00 | INP_KEY | L | Next key event, read as a long (it pops the queue): the key code, with bit 31 set when pressed and clear when released. 0 = queue empty |
| $04 | INP_CHAR | L | Next typed character as Unicode (pops). Return = 10, Backspace = 8, Tab = 9, Esc = 27. 0 = queue empty |
| $08 | INP_MODS | W | Held modifiers: bit 0 Shift, 1 Ctrl, 2 Alt, 3 Cmd/Win |
| $0A | INP_CTRL | W | RW. Bit 0: the keyboard plays controller 0 (on after reset) |
| $10 | INP_MOUSE_X | W | Mouse x in machine pixels, signed (can be outside the screen) |
| $12 | INP_MOUSE_Y | W | Mouse y. A long read at $10 gives x << 16 \| y |
| $14 | INP_MOUSE_BTN | W | Bit 0 left, 1 right, 2 middle |
| $16 | INP_MOUSE_WHEEL | W | Wheel steps since the last read, signed. Reading clears it |
| $40 + n·$10 | INP_PAD | 16 bytes | Controller n = 0–3, see below |
| $100 | INP_KEYS | 32 bytes | Held keys: bit k & 7 of byte k / 8 = key k is held |

Each controller:

| Offset | Name | Size | Description |
| --- | --- | --- | --- |
| $0 | PAD_BUTTONS | W | Bit 0 A, 1 B, 2 X, 3 Y, 4 LB, 5 RB, 6 Back, 7 Start, 8 left stick, 9 right stick, 10 up, 11 down, 12 left, 13 right, 14 Guide |
| $2 | PAD_CONNECTED | W | Bit 0 = connected |
| $4 | PAD_LX | W | Left stick x, −32768–32767 |
| $6 | PAD_LY | W | Left stick y (down is positive) |
| $8 | PAD_RX | W | Right stick x |
| $A | PAD_RY | W | Right stick y |
| $C | PAD_LT | W | Left trigger 0–32767 |
| $E | PAD_RT | W | Right trigger 0–32767 |

- **Queues:** both queues hold 64 entries; when one is full, the oldest entry goes. Each key event and each character raises interrupt level 2 (vector $68). Programs that poll can ignore the interrupt.
- **Key events or characters?** Use INP_KEY or INP_KEYS for games (which key, held or not), and INP_CHAR for typing text (the host's keyboard layout, dead keys and Shift are already applied).
- **The keyboard as controller 0:** while INP_CTRL bit 0 is set, the arrows give the d-pad, Z = A, X = B, A = X, S = Y, Return = Start and Tab = Back, on top of a real controller 0. Clear the bit to stop it.
- **The host keeps** F12 (reset) and Cmd+Q / Ctrl+Q (quit). All other keys, Esc included, go to the machine.

```asm
        lea     INP,a5
.keys:  move.l  INP_KEY(a5),d0          ; the next key event
        beq.s   .done
        cmp.l   #INP_PRESSED|$29,d0     ; Esc pressed?
        beq     quit
        bra.s   .keys
.done:  move.w  INP_PAD+PAD_BUTTONS(a5),d0
        btst    #10,d0                  ; up on controller 0 (or the arrow key)
```
