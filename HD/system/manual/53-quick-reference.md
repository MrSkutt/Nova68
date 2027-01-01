# Quick reference

Every name the SDK gives, as `hardware.i` and `nova68.i` have them: the registers with their offset in their chip, size and access (R read, W write, W1C write 1 to clear), the bits and values that go in them, and the ROM's calls. The chapters of Part 2 tell what they do. *This chapter is written from the SDK when the manual is built.*

## The hardware

### Memory map

| Name | Value | |
|---|---|---|
| `RAM_SIZE` | `128*1024*1024` |  |
| `ROM_BASE` | `$F0000000` |  |

### System registers ($FF00 0000)

| Name | Value | |
|---|---|---|
| `SYS` | `$FF000000` |  |
| `SYS_ID` | `$00` | L  R    "N68" + version |
| `SYS_IRQ_PENDING` | `$10` | L  R/W1C |
| `SYS_IRQ_ENABLE` | `$14` | L  RW |
| `SYS_FRAME_COUNT` | `$18` | L  R |
| `SYS_TIMER_CTRL` | `$20` | L  RW   TIMER_RUN \| TIMER_SYNC \| TIMER_NOW |
| `SYS_TIMER_PERIOD` | `$24` | L  RW   period in audio samples, 16.16 |
| `SYS_TIMER_TICKS` | `$28` | L  R    ticks since the timer started |
| `SYS_TIMER_TEMPO` | `$2C` | L  RW   ProTracker tempo: the period becomes rate / (tempo · 0.4) |
| `SYS_RESET` | `$30` | L  R    0 switched on (or a hard reset, Shift+F12), 1 a reset (F12) |
| `SYS_IDLE_COUNT` | `$34` | L  R    the CPU's cycles waited in STOP since reset (100 M a second) |
| `TIMER_RUN` | `1` | the timer runs (0 → 1 restarts the counter) |
| `TIMER_SYNC` | `2` | audio waits at the tick's sample until the interrupt is acknowledged |
| `TIMER_NOW` | `4` | on start: the first tick at once, not after a period |
| `IRQ_VBLANK` | `6` | interrupt level of the vertical blank |
| `IRQ_TIMER` | `5` | interrupt level of the timer |
| `IRQ_STREAM` | `4` | interrupt level of the sound stream (half a buffer played) |
| `IRQ_BLITTER` | `3` | interrupt level of the blitter (done) |
| `IRQ_INPUT` | `2` | interrupt level of input (a key or character event) |

### Video ($FF01 0000)

| Name | Value | |
|---|---|---|
| `VID` | `$FF010000` |  |
| `VID_MODE` | `$00` | W  RW   mode 0–8: 0 320×180, 1 640×360, 2 640×360 RGB565, 3 1280×720, |
| `VID_CTRL` | `$02` | W  RW   VID_CTRL_BITMAP \| VID_CTRL_COPPER |
| `VID_BITMAP` | `$04` | L  RW   address of the frame buffer |
| `VID_WIDTH` | `$08` | W  R |
| `VID_HEIGHT` | `$0A` | W  R |
| `VID_BACKDROP` | `$0C` | L  RW   $00RRGGBB |
| `VID_COPPER` | `$10` | L  RW   address of the line list |
| `VID_HIT` | `$14` | L  RW   write a &lt;&lt; 16 \| b, read: 1 if sprites a and b touch |
| `VID_BEAM` | `$18` | W  R    the line being drawn now (0 at the frame's start) |
| `VID_BEAM_X` | `$1A` | W  R    and where on it, in pixels |
| `VID_CRT` | `$20` | W  RW   the picture tube: CRT_USER, CRT_OFF or CRT_ON with: |
| `VID_CRT_SCAN` | `$22` | W  RW   percent: scanlines |
| `VID_CRT_CURVE` | `$24` | W  RW   the curve of the glass |
| `VID_CRT_MASK` | `$26` | W  RW   the phosphor's stripes |
| `VID_CRT_VIGNETTE` | `$28` | W  RW   darker corners |
| `VID_CRT_BRIGHT` | `$2A` | W  RW   brightness, 50–200 (100 = as it is) |
| `VID_CRT_SOFT` | `$2C` | W  RW   soft pixels |
| `CRT_USER` | `0` | as the user chose (Cmd+T): after a reset |
| `CRT_OFF` | `1` |  |
| `CRT_ON` | `2` |  |
| `VID_FRAME` | `$2E` | W  RW   a monitor round the picture: FRAME_USER, FRAME_NONE or one of: |
| `FRAME_USER` | `0` | as the user chose (Cmd+B): after a reset |
| `FRAME_NONE` | `1` |  |
| `FRAME_C64` | `2` |  |
| `FRAME_ATARI` | `3` |  |
| `FRAME_TV` | `4` |  |
| `FRAME_VGA` | `5` |  |
| `VID_SCROLLX` | `$30` | L  RW   the bitmap moved this many pixels left (signed; bitplanes too) |
| `VID_MODULO` | `$34` | L  RW   bytes skipped after each line of the bitmap (each plane's line) |
| `VID_PLANES` | `$38` | W  RW   bitplanes: how many, 1–8 (0 = 8) |
| `VID_PLANESTEP` | `$3C` | L  RW   bitplanes: bytes from one plane to the next (0 = a plane's size) |
| `VID_PLANESCROLL` | `$40` | 8 × L   each plane's own scroll, on top of VID_SCROLLX (signed) |
| `VID_PLANEADDR` | `$60` | 8 × L   each plane's own address, 0 = VID_BITMAP + k · VID_PLANESTEP |
| `VID_PALETTE` | `$1000` | 256 × L $AARRGGBB |
| `VID_CTRL_BITMAP` | `1` | the bitmap layer on |
| `VID_CTRL_COPPER` | `2` | the line list on |
| `VID_CTRL_PLANES` | `4` | the bitmap as 8 bitplanes after each other (palette modes) |
| `COP_END` | `$FFFF` |  |
| `COP_WORD` | `$4000` | in the register word: write the value as a word |
| `COP_HPOS` | `$8000` | the register word of a position: the entries after it on its |
| `VID_TILE` | `$100` |  |
| `VID_TILE_SIZE` | `$20` |  |
| `TL_CTRL` | `$00` | W  TL_ON \| TL_16 |
| `TL_MAPW` | `$02` | W  map width in tiles, 1–256 |
| `TL_MAPH` | `$04` | W  map height in tiles, 1–256 |
| `TL_MAP` | `$08` | L  the map: one word per tile |
| `TL_TILES` | `$0C` | L  the tile graphics, 8 bits per pixel |
| `TL_SCROLLX` | `$10` | L  pixels, signed |
| `TL_SCROLLY` | `$14` | L |
| `TL_ON` | `1` |  |
| `TL_16` | `2` | 16 × 16 tiles (otherwise 8 × 8) |
| `MAP_FLIPX` | `$1000` | in the map entry: tile 0–4095 in bits 0–11 |
| `MAP_FLIPY` | `$2000` |  |
| `VID_SPRITE` | `$2000` |  |
| `VID_SPRITE_SIZE` | `$20` |  |
| `VID_SPRITES` | `256` |  |
| `SPR_CTRL` | `$00` | W  SPR_ON \| SPR_FLIPX \| SPR_FLIPY \| priority &lt;&lt; 4 |
| `SPR_ALPHA` | `$02` | W  transparency, 0 = opaque – 255 |
| `SPR_X` | `$04` | L  left edge, pixels 16.16 |
| `SPR_Y` | `$08` | L  top edge, pixels 16.16 |
| `SPR_IMAGE` | `$0C` | L  the image, 8 bits per pixel, row by row |
| `SPR_W` | `$10` | W  1–64 |
| `SPR_H` | `$12` | W  1–64 |
| `SPR_SCALEX` | `$14` | L  16.16, 0 = 1.0 |
| `SPR_SCALEY` | `$18` | L  16.16, 0 = 1.0 |
| `SPR_ANGLE` | `$1C` | W  clockwise, 65536 = one turn |
| `SPR_ON` | `1` |  |
| `SPR_FLIPX` | `2` |  |
| `SPR_FLIPY` | `4` |  |
| `SPR_PRIO` | `4` | priority 0–3 in bits 4–5: SPR_ON\|(3&lt;&lt;SPR_PRIO) |

### Blitter ($FF02 0000)

| Name | Value | |
|---|---|---|
| `BLT` | `$FF020000` |  |
| `BLT_CMD` | `$00` | L  W: BLT_FILL or BLT_COPY starts, R: bit 0 = busy |
| `BLT_SRC` | `$04` | L  source address (top left) |
| `BLT_SRC_STRIDE` | `$08` | L  bytes per source row |
| `BLT_DST` | `$0C` | L  destination address (top left) |
| `BLT_DST_STRIDE` | `$10` | L  bytes per destination row |
| `BLT_W` | `$14` | W  destination width in pixels |
| `BLT_H` | `$16` | W  destination height in pixels |
| `BLT_SRC_W` | `$18` | W  source width for scaling, 0 = same as BLT_W |
| `BLT_SRC_H` | `$1A` | W  source height for scaling, 0 = same as BLT_H |
| `BLT_FORMAT` | `$1C` | W  BLT_8BIT or BLT_RGB565 |
| `BLT_FLAGS` | `$1E` | W  BLT_MASK \| BLT_BLEND \| BLT_FLIPX \| BLT_FLIPY |
| `BLT_MASK_COLOR` | `$20` | L  source pixels with this value are skipped |
| `BLT_FILL_COLOR` | `$24` | L  the colour BLT_FILL writes |
| `BLT_ALPHA` | `$28` | W  0–255, share of the source (RGB565 only) |
| `BLT_FILL` | `1` |  |
| `BLT_COPY` | `2` |  |
| `BLT_8BIT` | `0` |  |
| `BLT_RGB565` | `1` |  |
| `BLT_RGB888` | `2` |  |
| `BLT_MASK` | `1` |  |
| `BLT_BLEND` | `2` |  |
| `BLT_FLIPX` | `4` |  |
| `BLT_FLIPY` | `8` |  |

### Sound ($FF03 0000)

| Name | Value | |
|---|---|---|
| `AUD` | `$FF030000` |  |
| `AUD_VOICE` | `$100` | distance between the voices |
| `AUD_VOICES` | `32` |  |
| `AUD_CMD` | `$00` | W: command, R: status (bit 0 = sounding) |
| `AUD_PITCH` | `$04` | semitones, A4 = 69 |
| `AUD_VOLUME` | `$08` | percent |
| `AUD_PAN` | `$0C` | percent, -100 left – 100 right |
| `AUD_WAVE` | `$10` | WAVE_* (integer) |
| `AUD_OSC2` | `$14` | bits 0–7 WAVE_* + 1 (0 = off), bits 8–9 OSC2_* |
| `AUD_OSC2_PITCH` | `$18` | cents from the note |
| `AUD_OSC2_MIX` | `$1C` | percent |
| `AUD_PULSEWIDTH` | `$20` | percent |
| `AUD_PWM_DEPTH` | `$24` | percent |
| `AUD_PWM_RATE` | `$28` | Hz |
| `AUD_ATTACK` | `$2C` | ms |
| `AUD_DECAY` | `$30` | ms |
| `AUD_SUSTAIN` | `$34` | percent |
| `AUD_RELEASE` | `$38` | ms |
| `AUD_FILTER` | `$3C` | FILTER_*, bit 8 = the LED filter |
| `AUD_CUTOFF` | `$40` | Hz |
| `AUD_RESONANCE` | `$44` | percent |
| `AUD_FENV_DEPTH` | `$48` | Hz |
| `AUD_FENV_ATTACK` | `$4C` | ms |
| `AUD_FENV_DECAY` | `$50` | ms |
| `AUD_VIB_DEPTH` | `$54` | cents |
| `AUD_VIB_RATE` | `$58` | Hz |
| `AUD_MOD_SOURCE` | `$5C` | bits 0–7 ring source + 1, bits 8–15 sync source + 1 (integer) |
| `AUD_ECHO_TIME` | `$60` | ms |
| `AUD_ECHO_FB` | `$64` | percent |
| `AUD_ECHO_MIX` | `$68` | percent |
| `AUD_SMP_ADDR` | `$6C` | address (integer) |
| `AUD_SMP_LENGTH` | `$70` | frames (integer) |
| `AUD_LOOP_START` | `$74` | frame (integer) |
| `AUD_LOOP_END` | `$78` | frame (integer), &lt;= start = no loop |
| `AUD_SMP_RATE` | `$7C` | Hz (integer) |
| `AUD_SMP_NOTE` | `$80` | the note at which the sample plays at its own rate |
| `AUD_SMP_FORMAT` | `$84` | 0 oscillator, 1 = 8 bits, 2 = 16 bits (integer) |
| `AUD_SMP_POS` | `$88` | frames (integer) |
| `AUD_LFO1` | `$90` | bits 0–7 LFO_*, bits 8–15 LFOT_*, bit 16 = restart (integer) |
| `AUD_LFO1_RATE` | `$94` | Hz |
| `AUD_LFO1_DEPTH` | `$98` | cents (pitch), semitones (cut-off), otherwise percent |
| `AUD_LFO1_DELAY` | `$9C` | ms |
| `AUD_LFO2` | `$A0` |  |
| `AUD_LFO2_RATE` | `$A4` |  |
| `AUD_LFO2_DEPTH` | `$A8` |  |
| `AUD_LFO2_DELAY` | `$AC` |  |
| `AUD_REVERB_SEND` | `$B0` | percent of the voice sent to the reverb |
| `AUD_DELAY_SEND` | `$B4` | percent of the voice sent to the delay |
| `AUD_ENV_CURVE` | `$B8` | 0 decay and release straight, 1 as the SID's (fast, then slower) |
| `AUD_GLIDE` | `$BC` | ms: a new pitch is gone to in this time, 0 = at once |
| `AUD_ACCENT` | `$C0` | percent: how much the next note struck is accented (louder, brighter) |
| `AUD_YM` | `$3000` | + n * 4: the chip's register n (0–15), bits 0–7 (R13: the |
| `AUD_YM_CLOCK` | `$3040` | Hz (integer), 2000000 (the ST's) after reset |
| `AUD_YM_VOLUME` | `$3044` | percent, 100 |
| `AUD_YM_PAN` | `$3048` | percent, -100 left – 100 right: A, B and C a long each (0) |
| `AUD_YM_FX` | `$3060` | + channel * $10: YMFX_* (integer; a digidrum written starts again) |
| `AUD_YM_FX_RATE` | `$3064` | its rate, Hz (the MFP timer's that ST players used) |
| `AUD_YM_FX_ADDR` | `$3068` | a digidrum: its address in RAM (signed 8 bits) … |
| `AUD_YM_FX_LEN` | `$306C` | … and its length in bytes |
| `YMFX_NONE` | `0` |  |
| `YMFX_SID` | `1` | a SID voice: the channel's level on and off at the rate |
| `YMFX_DRUM` | `2` | a digidrum: the channel's level a sample at the rate, once |
| `YMFX_SYNC` | `3` | a sync buzzer: the envelope starts again at the rate |
| `AUD_GLOBAL` | `$2000` |  |
| `AUD_RATE` | `$00` | R: sample rate, Hz (integer) |
| `AUD_MASTER` | `$04` | percent |
| `AUD_REVERB_SIZE` | `$10` | percent, the size of the room (50) |
| `AUD_REVERB_DAMP` | `$14` | percent, damping of the high frequencies (50) |
| `AUD_REVERB_LEVEL` | `$18` | percent, the reverb in the mix (100) |
| `AUD_DELAY_TIME` | `$20` | ms, 1–2000 (300) |
| `AUD_DELAY_FB` | `$24` | percent, feedback 0–95 (40) |
| `AUD_DELAY_LEVEL` | `$28` | percent, the delay in the mix (100) |
| `AUD_DELAY_MODE` | `$2C` | integer: 0 stereo, 1 ping-pong |
| `AUD_STREAM_CTRL` | `$40` | integer: STREAM_* bits. R: bit 8 = playing the second half |
| `AUD_STREAM_ADDR` | `$44` | integer: the ring buffer in RAM |
| `AUD_STREAM_FRAMES` | `$48` | integer: its length in frames (even) |
| `AUD_STREAM_POS` | `$4C` | integer: the frame being played |
| `AUD_STREAM_RATE` | `$50` | integer: Hz, 0 = the chip's rate |
| `AUD_STREAM_VOLUME` | `$54` | percent (100) |
| `AUD_TAP_ADDR` | `$60` | integer: what is heard, copied as it plays into a ring in RAM: |
| `AUD_TAP_FRAMES` | `$64` | integer: the ring's length in samples |
| `AUD_TAP_POS` | `$68` | integer: where the next sample goes (the newest is before it) |
| `AUD_MIX_MASTER` | `$100` | percent (100): all that is heard |
| `AUD_MIX_MASTER_FLAGS` | `$104` | integer: MIX_MUTED |
| `AUD_MIX_LEVEL_L` | `$108` | R: the loudest since the last read, percent of full scale |
| `AUD_MIX_LEVEL_R` | `$10C` | (reading starts it again from 0) |
| `AUD_MIX_STRIP` | `$200` | + strip * MIX_STRIP_SIZE: a source's strip |
| `MIX_GAIN` | `$0` | percent (100), its fader |
| `MIX_FLAGS` | `$4` | integer: MIX_MUTED, MIX_SOLO |
| `MIX_LEVEL` | `$8` | R: the loudest since the last read (after its fader), percent |
| `MIX_STRIP_SIZE` | `$10` |  |
| `MIX_MUTED` | `1` |  |
| `MIX_SOLO` | `2` | any strip solo: only the solo ones heard |
| `MIX_VOICE` | `0` | the strips: the voices 0–31, … |
| `MIX_YM` | `32` | … the YM's A, B and C, … |
| `MIX_STREAM` | `35` | … the stream, … |
| `MIX_REVERB` | `36` | … the reverb's and … |
| `MIX_DELAY` | `37` | … the delay's returns |
| `MIX_STRIPS` | `38` |  |
| `STREAM_ON` | `1` |  |
| `STREAM_IRQ` | `4` | interrupt (level 4) at the middle and the end of the buffer |
| `STREAM_STEREO16` | `$00` | format, bits 4–5: 16-bit stereo, left first |
| `STREAM_MONO16` | `$10` |  |
| `STREAM_MONO8` | `$20` |  |
| `STREAM_SECOND_HALF` | `$100` |  |
| `CMD_KEYON` | `1` |  |
| `CMD_KEYOFF` | `2` |  |
| `CMD_CUT` | `3` |  |
| `CMD_CLEARECHO` | `4` |  |
| `WAVE_SQUARE` | `0` |  |
| `WAVE_TRIANGLE` | `1` |  |
| `WAVE_SAW` | `2` |  |
| `WAVE_NOISE` | `3` |  |
| `WAVE_PULSE` | `4` |  |
| `WAVE_SINE` | `6` |  |
| `WAVE_PULSESAW` | `7` |  |
| `WAVE_PULSETRI` | `8` |  |
| `WAVE_SAWTRI` | `9` |  |
| `WAVE_PULSESAWTRI` | `10` |  |
| `OSC2_MIX` | `0` |  |
| `OSC2_RING` | `1` |  |
| `OSC2_SYNC` | `2` |  |
| `FILTER_OFF` | `0` |  |
| `FILTER_LOW` | `1` |  |
| `FILTER_HIGH` | `2` |  |
| `FILTER_BAND` | `3` |  |
| `FILTER_LED` | `$100` |  |
| `FILTER_LOWOUT` | `$10` | bits 4–6: the outputs added, as the SID's mode bits (instead of |
| `FILTER_BANDOUT` | `$20` | bits 0–1 when any is set; low and high: a notch) |
| `FILTER_HIGHOUT` | `$40` |  |
| `FILTER_LADDER` | `$80` | the TB-303's low-pass, a ladder of four poles (instead of the others) |
| `LFO_SINE` | `0` |  |
| `LFO_TRIANGLE` | `1` |  |
| `LFO_SQUARE` | `2` |  |
| `LFO_SAWUP` | `3` |  |
| `LFO_SAWDOWN` | `4` |  |
| `LFO_RANDOM` | `5` |  |
| `LFOT_PITCH` | `1` |  |
| `LFOT_VOLUME` | `2` |  |
| `LFOT_CUTOFF` | `3` |  |
| `LFOT_RESONANCE` | `4` |  |
| `LFOT_PULSEWIDTH` | `5` |  |
| `LFOT_OSC2PITCH` | `6` |  |
| `LFOT_OSC2MIX` | `7` |  |
| `LFOT_PAN` | `8` |  |
| `LFO_RETRIGGER` | `$10000` |  |

### Input ($FF04 0000)

| Name | Value | |
|---|---|---|
| `INP` | `$FF040000` |  |
| `INP_KEY` | `$00` | L  R: next key event (pops): code \| INP_PRESSED, 0 = none |
| `INP_CHAR` | `$04` | L  R: next typed character (pops), Unicode, 0 = none |
| `INP_MODS` | `$08` | W  R: INP_SHIFT \| INP_CTRL \| INP_ALT \| INP_GUI |
| `INP_CTRL` | `$0A` | W  RW: INP_KEYPAD \| INP_HIDEPOINTER |
| `INP_MOUSE_X` | `$10` | W  R: signed, machine pixels |
| `INP_MOUSE_Y` | `$12` | W  R |
| `INP_MOUSE_BTN` | `$14` | W  R: bit 0 left, 1 right, 2 middle |
| `INP_MOUSE_WHEEL` | `$16` | W  R: signed steps since the last read (reading clears) |
| `INP_MOUSE_CLICKS` | `$18` | W  R: bit n: button n pressed and let go again unseen (clears) |
| `INP_MOUSE_PRESSED` | `$1A` | W  R: bit n: button n pressed since this was last read (clears) |
| `INP_PAD` | `$40` | controller n at INP_PAD + n · INP_PAD_SIZE |
| `INP_PAD_SIZE` | `$10` |  |
| `PAD_BUTTONS` | `$00` | W  PAD_* bits |
| `PAD_CONNECTED` | `$02` | W  bit 0 |
| `PAD_LX` | `$04` | W  signed −32768–32767 |
| `PAD_LY` | `$06` |  |
| `PAD_RX` | `$08` |  |
| `PAD_RY` | `$0A` |  |
| `PAD_LT` | `$0C` | W  0–32767 |
| `PAD_RT` | `$0E` |  |
| `INP_KEYS` | `$100` | 32 bytes: bit n%8 of byte n/8 = key n is held |
| `INP_PRESSED` | `$80000000` | in INP_KEY: pressed (otherwise released) |
| `INP_SHIFT` | `1` |  |
| `INP_CTRL_KEY` | `2` | (INP_CTRL is the control register) |
| `INP_ALT` | `4` |  |
| `INP_GUI` | `8` |  |
| `INP_KEYPAD` | `1` | the keyboard plays controller 0 (on after reset) |
| `INP_HIDEPOINTER` | `2` | the computer's own pointer hidden over the picture (the program draws one) |
| `PAD_A` | `$0001` |  |
| `PAD_B` | `$0002` |  |
| `PAD_X` | `$0004` |  |
| `PAD_Y` | `$0008` |  |
| `PAD_LB` | `$0010` |  |
| `PAD_RB` | `$0020` |  |
| `PAD_BACK` | `$0040` |  |
| `PAD_START` | `$0080` |  |
| `PAD_LSTICK` | `$0100` |  |
| `PAD_RSTICK` | `$0200` |  |
| `PAD_UP` | `$0400` |  |
| `PAD_DOWN` | `$0800` |  |
| `PAD_LEFT` | `$1000` |  |
| `PAD_RIGHT` | `$2000` |  |
| `PAD_GUIDE` | `$4000` |  |

### Exception vectors (VBR = 0)

| Name | Value | |
|---|---|---|
| `VEC_SPURIOUS` | `24*4` | $60 |
| `VEC_LEVEL2` | `26*4` | $68  input |
| `VEC_LEVEL3` | `27*4` | $6C  blitter |
| `VEC_LEVEL4` | `28*4` | $70  sound stream |
| `VEC_LEVEL5` | `29*4` | $74  timer |
| `VEC_LEVEL6` | `30*4` | $78  vblank |
| `VEC_TRAP0` | `32*4` | $80 |
| `VEC_TRAP1` | `33*4` | $84  the system ROM's API |

### File and host interface ($FF05 0000)

| Name | Value | |
|---|---|---|
| `HOST` | `$FF050000` |  |
| `HOST_CMD` | `$00` | L  W    write the command to run it |
| `HOST_ARG0` | `$04` | L  RW |
| `HOST_ARG1` | `$08` | L  RW |
| `HOST_ARG2` | `$0C` | L  RW |
| `HOST_RESULT` | `$10` | L  R    result, negative = error |
| `HOST_ARG3` | `$14` | L  RW   a fourth argument (HOST_SONG's tune), 0 again after every command |
| `HOST_OPEN` | `1` | ARG0 = path, ARG1 = mode → handle |
| `HOST_CLOSE` | `2` | ARG0 = handle |
| `HOST_READ` | `3` | ARG0 = handle, ARG1 = buffer, ARG2 = length → bytes |
| `HOST_WRITE` | `4` | ARG0 = handle, ARG1 = buffer, ARG2 = length → bytes |
| `HOST_SEEK` | `5` | ARG0 = handle, ARG1 = position, ARG2 = origin → position |
| `HOST_BOOTPATH` | `6` | ARG0 = buffer, ARG1 = size → length, 0 = none |
| `HOST_DIRENTRY` | `7` | ARG0 = folder ("" = the drive), ARG1 = index, ARG2 = buffer (64 bytes) |
| `HOST_SETDIR` | `8` | ARG0 = a folder ("" = the top): relative paths start there |
| `HOST_DIRINFO` | `9` | ARG0 = folder, ARG1 = index, ARG2 = buffer (64 bytes) → the name's length, |
| `HOST_TIME` | `10` | ARG0 = 0 or a buffer for year.w, month.b, day.b, weekday.b (0 = Sunday) |
| `HOST_MKDIR` | `11` | ARG0 = path → 0: a new folder |
| `HOST_RENAME` | `12` | ARG0 = path, ARG1 = new path (another folder: moved there) → 0 |
| `HOST_COPY` | `13` | ARG0 = path, ARG1 = the copy's path, a folder with all in it → 0 |
| `HOST_DELETE` | `14` | ARG0 = path, a folder with all in it, for good → 0 |
| `HOST_BUILD` | `15` | ARG0 = a source (.bas, .s), ARG1 = a buffer (256 bytes) → 0 its .n68 beside |
| `HOST_BUILT` | `16` | → 1 still being built, 0 built, ERR_BUILD: the first error's line.l (0 if |
| `HOST_SONG` | `17` | ARG0 = a song: .n68s, or a tracker song (.amostrk), MOD, XM, YM or SID |
| `HOST_CLIPPUT` | `18` | ARG0 = text, ARG1 = its length → 0: the host's clipboard, shared by all |
| `HOST_CLIPGET` | `19` | ARG0 = a buffer, ARG1 = its size → the clipboard's length (as much as |
| `HOST_APPLOADED` | `20` | ARG0 = an app's path, ARG1 = where it was loaded → 0: NovaOS tells it, so |
| `HOST_SONGINFO` | `21` | ARG0 = a song, ARG1 = a buffer, ARG2 = its size → what the file says about |
| `HOST_SOUNDPLAY` | `22` | ARG0 = a sound's "N68P" header (SONG gives one for an MP3), ARG1 = 1 to |
| `HOST_SOUNDPOS` | `23` | ARG0 = its handle → the frame playing, from its start; −1 at its end |
| `HOST_SOUNDSTOP` | `24` | ARG0 = its handle → 0: its ring no longer filled, its decoder closed |
| `HOST_TRACKREAD` | `25` | ARG0 = a tracker song (.amostrk), a module (.mod, .xm: a new song, its |
| `HOST_TRACKWRITE` | `26` | ARG0 = a path (.amostrk), ARG1 = an image → 0: its song saved there (a |
| `HOST_TRACKSONG` | `27` | ARG0 = an image, ARG1 = a buffer, ARG2 = its size → what the image asks to |
| `HOST_TRACKINSTS` | `28` | ARG0 = an image (TRK_SIZE of room), ARG1 = a tracker song → its instruments |
| `HOST_TRACKINSTGET` | `29` | ARG0 = an image, ARG1 = an instrument (from 1), ARG2 = a block (IP_SIZE) |
| `HOST_TRACKINSTSET` | `30` | ARG0 = an image (TRK_SIZE of room), ARG1 = an instrument (0: a new one |
| `HOST_NETGET` | `31` | ARG0 = an address (gemini://, gopher://, ftp://) in NET_URL bytes, ARG1 = a |
| `HOST_NETDONE` | `32` | → 1 still being fetched, 0 there: the page as Markdown in the buffer |
| `NET_URL` | `512` |  |
| `HOST_NETPICTURE` | `81` | ARG0 = a web page's picture's address (http://, https://), ARG1 = a |
| `HOST_NETVIEW` | `82` | ARG0 = a web page's address (as NETGET takes it), ARG3 = how wide it |
| `HOST_NETVIEWDONE` | `83` | ARG1 = a buffer, ARG2 = its size → 1 while that page is still coming; |
| `HOST_NETVIEWROWS` | `84` | ARG0 = the first row, ARG1 = where, ARG2 = how many, ARG3 = bytes a |
| `HOST_NETVIEWLINK` | `85` | ARG0 = x, ARG3 = y in the page, ARG1 = a buffer, ARG2 = its size → 0: |
| `HOST_NETSAVE` | `36` | ARG0 = a path (a folder's, ending in /: the file's own name there; |
| `HOST_ARCLIST` | `33` | ARG0 = an archive (zip, lha, tar, tgz, gz, 7z, rar, arc, arj …), ARG1 = a |
| `HOST_ARCEXTRACT` | `34` | ARG0 = an archive, ARG1 = a folder (made), ARG2 = the entries to take |
| `HOST_ARCCREATE` | `35` | ARG0 = a new archive (.zip, .tar, .tar.gz, .tgz, .gz), ARG1 = files |
| `HOST_PRNWRITE` | `37` | ARG0 = bytes for the printer, ARG1 = how many → how many it took: a |
| `HOST_PRNEND` | `38` | ARG0 = the printout's name or 0, ARG1 = a buffer (256) or 0 → its |
| `HOST_PRNOPEN` | `39` | ARG0 = a printout's .prn, ARG1 = a buffer for its sound or 0 (as |
| `HOST_PRNVIEW` | `40` | ARG0 = pixels (a byte each, NovaOS's colours), ARG1 = width &lt;&lt; 16 \| |
| `HOST_PRNPAPER` | `41` | ARG0 = the paper printed on: 0 green-bar fan-fold, 1 white |
| `HOST_PRNPAGES` | `63` | ARG0 = the first page (from 1), ARG1 = the last (0: to the end), ARG2 |
| `HOST_PRNPRINT` | `66` | ARG0 = a preview's .prn (HOST_PRNPAGES with PRN_PREVIEW, HOST_PRNEND), ARG1 |
| `HOST_DIRSTAMP` | `67` | ARG0 = folder → a number (0 or more) for what HOST_DIRINFO tells of it |
| `HOST_DRIVEFREE` | `68` | ARG0 = buffer (8 bytes) → the room on the disk the drive is kept on: |
| `HOST_ICONREAD` | `69` | ARG0 = an Amiga's icon (a .info file; a disk's own is "Disk.info"), |
| `HOST_COPYSTART` | `70` | ARG0 = path, ARG1 = the copy's path, ARG2 = buffer (16 bytes) or 0 → a |
| `HOST_COPYSTEP` | `71` | ARG0 = the most bytes to copy now, ARG1 = buffer (16 bytes) or 0, ARG2 |
| `HOST_COPYSTOP` | `72` | the copy begun is ended, and what was made of it removed |
| `HOST_FLOPPYINFO` | `73` | ARG0 = buffer, ARG1 = its size → what the host's real disk drive is on |
| `HOST_FLOPPYREAD` | `74` | ARG0 = a folder for the image → 0: the disk in the real drive begins to |
| `HOST_FLOPPYSTEP` | `75` | ARG0 = buffer (20 bytes), ARG1 = buffer (256 bytes) → how far it is: |
| `HOST_FLOPPYSTOP` | `76` | the reading or the writing is stopped (the drive's motor off) |
| `HOST_FLOPPYWATCH` | `77` | ARG0 = 1: the real drive is watched (every few seconds it is looked |
| `HOST_FLOPPYWRITE` | `80` | ARG0 = a disk's image (of 720 KB, 880 KB or 1.44 MB: a PC's, an Atari |
| `HOST_DISKNEW` | `78` | ARG0 = a file's path, ARG1 = the kind of disk (DISK_…) → 0: the file is |
| `DISK_PC720` | `0` | (a PC's of 720 KB: .img) |
| `DISK_PC1440` | `1` | (a PC's of 1.44 MB: .img) |
| `DISK_ST720` | `2` | (an Atari ST's of 720 KB, which a PC reads too: .st) |
| `DISK_AMIGA` | `3` | (an Amiga's of 880 KB, the file system every Amiga reads: .adf) |
| `DISK_AMIGAFFS` | `4` | (the same with the fast file system, Kickstart 2's and later) |
| `DISK_KINDS` | `5` |  |
| `DISK_AGAIN` | `256` | (added to the kind: the file is there, an empty disk just made, and is |
| `HOST_DISKSAVE` | `79` | ARG0 = the folder a disk's image was unpacked to (HOST_ARCEXTRACT with |
| `HOST_DIRSIZE` | `65` | ARG0 = folder, ARG1 = buffer (16 bytes) → how much is in it, and in the |
| `HOST_POWER` | `64` | The machine's power button: closing its window. ARG0 = POWER_BUTTON |
| `POWER_BUTTON` | `0` |  |
| `POWER_STAY` | `1` |  |
| `POWER_OFF` | `2` |  |
| `POWER_LEAVE` | `3` |  |
| `HOST_PRNSCROLL` | `42` | ARG0 = how far the paper watched is pulled back (1/72 inch, from |
| `HOST_PICREAD` | `43` | ARG0 = a picture of the Atari ST's or the Amiga's (DEGAS .pi1–.pi3, |
| `HOST_MAPREAD` | `48` | ARG0 = a map (.amosmap, the map editors' JSON; a Tiled .tmx or .tmj: |
| `HOST_MAPWRITE` | `49` | ARG0 = a path (.amosmap), ARG1 = an image as HOST_MAPREAD's → 0: saved |
| `MAP_HEADER` | `140` | (the image: the cells after so many bytes …) |
| `MAP_TILESET` | `128` | (… the tileset's path, at 12, at most so long) |
| `HOST_SFXREAD` | `51` | ARG0 = a sound bank (the sound effect workshop's .amostrk, as TRACK SFX |
| `HOST_SFXWRITE` | `52` | ARG0 = a path (.amostrk), ARG1 = a bank's image → 0: saved (an effect read |
| `HOST_SFXSOUND` | `53` | ARG0 = a bank's image, ARG1 = an effect (from 0), ARG2 = a buffer, ARG3 = |
| `HOST_SFXMAKE` | `54` | ARG0 = an effect (EFX_SIZE), ARG1 = EFXK_…, ARG2 = a seed → 0: new numbers |
| `HOST_SFXCURVE` | `55` | ARG0 = an effect (EFX_SIZE), ARG1 = a buffer, ARG2 = width \| height &lt;&lt; 16, |
| `HOST_SFXINST` | `56` | ARG0 = a path (.amosinst), ARG1 = a bank's image, ARG2 = an effect (from |
| `HOST_ALIGNASM` | `57` | ARG0 = assembler (UTF-8), ARG1 = its length, ARG2 = a buffer, ARG3 = |
| `HOST_TRACKMAKE` | `58` | ARG0 = an image (TRK_SIZE of room), ARG1 = a 303's line or a drum |
| `HOST_DOCREAD` | `61` | ARG0 = a Calamus document of the Atari ST's (.cdk), ARG1 = a buffer, |
| `HOST_FONTREAD` | `62` | ARG0 = a Calamus font of the Atari ST's (.cfn: outlines), ARG1 = a |
| `HOST_PACK` | `60` | ARG0 = a program on the drive (.n68) → it packed beside it as |
| `HOST_SAY` | `59` | ARG0 = a speech block (SPK_SIZE), ARG1 = a buffer, ARG2 = its size → |
| `SPK_TEXT` | `0` | L  the words (UTF-8) |
| `SPK_LENGTH` | `4` | L  their length in bytes |
| `SPK_PITCH` | `8` | L  16.16 Hz, 0: 110 |
| `SPK_SPEED` | `12` | L  16.16, 0: 1 (above: faster) |
| `SPK_THROAT` | `16` | L  16.16, 0: 1 (above: a smaller throat, a child's or a woman's) |
| `SPK_MELODY` | `20` | L  16.16, 0: 1, below 0: none (a robot's flat voice) |
| `SPK_VOICE` | `24` | L  0: the voice of the 1980s; SPK_ELEANOR: a modern one, whose |
| `SPK_ELEANOR` | `1` |  |
| `SPK_SIZE` | `32` |  |
| `HOST_APPRELOAD` | `50` | ARG0 = a buffer, ARG1 = its size → 0, or the length of the path |
| `HOST_BUILDINFO` | `47` | ARG0 = a buffer, ARG1 = its size → the length of what is in it: the |
| `HOST_NETSIZE` | `46` | ARG0 = a connection's handle, ARG1 = columns, ARG2 = rows → 0: the |
| `HOST_NETPUT` | `45` | ARG0 = an FTP folder's address (NET_URL bytes), ARG1 = a buffer, |
| `HOST_NETSTATE` | `44` | ARG0 = a connection's handle (HOST_OPEN of tcp://host:port, |
| `NET_CONNECTING` | `0` | (HOST_NETSTATE's top byte: still being made) |
| `NET_OPEN` | `1` | (made: READ gives what has come, 0 if nothing has) |
| `NET_CLOSED` | `2` | (closed at the other end: READ gives ERR_CLOSED once all is read) |
| `NET_ANYCERT` | `1` | (HOST_OPEN's mode for tls://: any certificate trusted, as Gemini's) |
| `FONT_OUTLINE` | `256` | (HOST_FONTREAD's ARG3: the font as outlines, an .n68o) |
| `FONT_OUTLINEBOLD` | `257` | (… the bold font beside it, so) |
| `PRN_LANDSCAPE` | `16` | (HOST_PRNPAPER: its pages turned, landscape) |
| `PRN_24PIN` | `32` | (HOST_PRNPAPER: a 24-pin head, letter quality; else 9 pins) |
| `PRN_LASER` | `64` | (HOST_PRNPAPER: a laser printer, 300 dots an inch, on sheets. ESC * 30 n1 n2 is |
| `PRN_COLOUR` | `96` | (HOST_PRNPAPER: a colour laser printer, PRN_LASER and PRN_24PIN together: a laser |
| `PRN_PREVIEW` | `$100` | (HOST_PRNPAGES, with the copies: the printout is only to be looked at) |
| `PRN_SOUND` | `(64+(8192*4))` |  |
| `ARC_ENTRY` | `128` | an entry: size.l (−1 a folder), time.l (as DIRINFO's), packed.l, |
| `ARC_SIZE` | `0` | 0.l, its path from 16 (UTF-8, "/" between its folders) |
| `ARC_TIME` | `4` |  |
| `ARC_PACKED` | `8` |  |
| `ARC_NAME` | `16` |  |
| `ERR_NOT_FOUND` | `-1` |  |
| `ERR_BAD_HANDLE` | `-2` |  |
| `ERR_ACCESS` | `-3` |  |
| `ERR_TOO_MANY` | `-4` |  |
| `ERR_IO` | `-5` |  |
| `ERR_BAD_ARG` | `-6` |  |
| `ERR_NO_DRIVE` | `-7` |  |
| `ERR_BAD_CMD` | `-8` |  |
| `ERR_EXISTS` | `-9` | MKDIR, RENAME, COPY: the new path is taken |
| `ERR_BUILD` | `-10` | HOST_BUILT: the source has errors |
| `ERR_NOT_SAME` | `-11` | HOST_TRACKSONG in place: the song there is laid out otherwise |
| `ERR_NO_NET` | `-12` | HOST_NETGET, OPEN of tcp://: no net to reach from here (a web page without the relay) |
| `ERR_CLOSED` | `-13` | HOST_READ, WRITE: the connection is closed at the other end, all read |
| `ERR_NOT_PROGRAM` | `-20` | from the ROM: not a runnable .n68 program |
| `ERR_TOO_BIG` | `-21` | from the ROM: the program does not fit in RAM |
| `ERR_NOT_SONG` | `-22` | from the ROM, and HOST_SONG: not a song that can be played |
| `ERR_NOT_ARCHIVE` | `-23` | HOST_ARCLIST, ARCEXTRACT: not an archive that can be read |
| `ERR_DAMAGED` | `-24` | HOST_ARCEXTRACT: damaged, or packed in a way that cannot be read |
| `ERR_NOT_PICTURE` | `-25` | HOST_PICREAD: not one of the old computers' pictures |
| `ERR_NOT_DOCUMENT` | `-26` | HOST_DOCREAD: not a Calamus document |
| `ERR_NOT_FONT` | `-27` | HOST_FONTREAD: not a Calamus font |
| `ERR_FLOPPY` | `-29` | HOST_FLOPPYSTEP: the real disk could not be read (why: in its buffer) |
| `ERR_FULL` | `-28` | HOST_ARCEXTRACT: a CD's or a hard disk's image holds more than the drive has room for |

## The system ROM and the SDK

### The system ROM's API: function number in D0, then TRAP #1

| Name | Value | |
|---|---|---|
| `ROM_VERSION` | `0` | → D0 = version |
| `ROM_PUTCHAR` | `1` | D1 = Unicode character |
| `ROM_PRINT` | `2` | A0 = UTF-8 string, zero-terminated |
| `ROM_LOCATE` | `3` | D1 = column, D2 = row |
| `ROM_CLS` | `4` |  |
| `ROM_SETCOLOR` | `5` | D1 = text colour, D2 = background colour |
| `ROM_WAITVBL` | `6` | → D0 = the vblank counter |
| `ROM_PRINTHEX` | `7` | D1 = value, D2 = number of digits 1–8 |
| `ROM_PRINTDEC` | `8` | D1 = signed number |
| `ROM_GETCURSOR` | `9` | → D0 = column &lt;&lt; 16 \| row |
| `ROM_SETVBLHOOK` | `10` | A0 = routine (ending with RTS) or 0 |
| `ROM_OPEN` | `11` | A0 = path, D1 = mode → D0 = handle or error |
| `ROM_CLOSE` | `12` | D1 = handle |
| `ROM_READ` | `13` | D1 = handle, A0 = buffer, D2 = length → D0 = bytes |
| `ROM_WRITE` | `14` | D1 = handle, A0 = buffer, D2 = length → D0 = bytes |
| `ROM_SEEK` | `15` | D1 = handle, D2 = position, D3 = origin → D0 = position |
| `ROM_EXIT` | `16` | D1 = exit code |
| `ROM_LOAD` | `17` | A0 = path, A1 = buffer, D1 = at most this many bytes → D0 = bytes or error |
| `ROM_MUSICPLAY` | `18` | A0 = .n68s song in RAM, D1 ≠ 0: start again at the end → D0 = 0 or error |
| `ROM_MUSICSTOP` | `19` |  |
| `ROM_MUSICPOS` | `20` | → D0 = −1 if no song is playing, otherwise position &lt;&lt; 16 \| row |
| `ROM_GETCHAR` | `21` | D1 = 0: at once, ≠ 0: wait → D0 = typed character (Unicode), 0 = none |
| `ROM_RUN` | `22` | A0 = a program's path from the drive's top: it starts instead of this |
| `ROM_GFXCANVAS` | `23` | A0 = pixels (a byte each), D1 = bytes a line, D2 = width, D3 = height |
| `ROM_GFXCLIP` | `24` | D1, D2 = top left, D3, D4 = bottom right (not included) |
| `ROM_GFXFILL` | `25` | D1 = x, D2 = y, D3 = width, D4 = height, D5 = colour |
| `ROM_GFXFRAME` | `26` | the same, a frame a pixel wide |
| `ROM_GFXTEXT` | `27` | A0 = UTF-8, D1 = x, D2 = y, D3 = colour, D4 = style → D0 = x after |
| `ROM_GFXTEXTW` | `28` | A0 = UTF-8, D1 = style → D0 = its width |
| `ROM_GFXPICTURE` | `29` | A0 = pixels (0 see-through), D1 = x, D2 = y, D3 = width, D4 = height |
| `ROM_GUIBUTTON` | `30` | A0 = label, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 1 the default |
| `ROM_GUITHEME` | `31` | A0 = 8 colours (TH_TEXT …) or 0 → D0 = the theme's address |
| `ROM_GUISEGMENTS` | `32` | A0 = labels (each ending with 0, then an empty one), D1 = x, D2 = y, |
| `ROM_GUICHECKBOX` | `33` | A0 = label, D1 = x, D2 = y, D5 ≠ 0 ticked → D0 = its width with the label |
| `ROM_GUISLIDER` | `34` | D1 = x, D2 = y, D3 = width, D5 = value 0–1000 (14 high) |
| `ROM_GUIFIELD` | `35` | A0 = text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = cursor (−1 none; |
| `ROM_GUILISTROW` | `36` | A0 = text, D1 = x, D2 = y, D3 = width, D4 = height, D5 = 0, 1 chosen, 2 stripe |
| `ROM_GUISTEPPER` | `37` | A0 = text, D1 = x, D2 = y, D3 = width, D4 = height |
| `ROM_GUIHIT` | `38` | D1 = x, D2 = y, D3 = width, D4 = height, D5, D6 = a point → D0 = 1 in it |
| `ROM_LOADAT` | `39` | A0 = a program's path, A1 = where (even), D1 = the room there |
| `ROM_FORMDRAW` | `40` | A0 = a form (.form), A1 = its values (a long for each id, from 1) or 0, |
| `ROM_FORMHIT` | `41` | A0 = a form, A1 = its values, D1, D2 = a point → D0 = the id there (0 |
| `ROM_FORMFIND` | `42` | A0 = a form, D1 = an id → D0 = its control (CTL_…), or 0 |
| `ROM_GFXCANVASGET` | `43` | D1 = 0 → D0 = the canvas's pixels (its top left), 1 its bytes a line, |
| `ROM_MUSICMUTE` | `44` | D1 = the channels the song plays not heard (bit n: channel n), 0 all |
| `ROM_MUSICSPEED` | `45` | D1 = the song's speed 1–31, D2 = its tempo 32–255 (0: as it is), from |
| `ROM_ALERT` | `46` | A0 = the message (UTF-8, a line feed a new line, long lines wrapped), |
| `ROM_ALERTDRAW` | `47` | D1, D2 = where on the canvas, D3 = the button pressed (0 none), D4 = 1 |
| `ROM_ALERTHIT` | `48` | D1, D2 = a point in the last alert's box → D0 = its button there, or 0 |
| `ROM_ALERTHOOK` | `49` | A0 = what shows alerts instead of the ROM (NovaOS), 0 none: called with |
| `ROM_MEMALLOC` | `50` | D1 = bytes (−1: → D0 the most there is in one block), D2 = MEM_CLEAR or 0 |
| `ROM_MEMFREE` | `51` | A0 = a block MemAlloc gave → D0 = 0, −1 if it is not one |
| `ROM_MEMHOOK` | `52` | A0 = what gives memory instead of the ROM (NovaOS's), or 0 |
| `MEM_CLEAR` | `1` | (MemAlloc) the block cleared to 0 |
| `ROM_FORMTEXT` | `53` | A0 = a form, D1 = an id, A1 = a text in place of that control's (for |
| `ROM_GUIRADIO` | `54` | A0 = label, D1 = x, D2 = y, D5 ≠ 0 chosen → D0 = its width with the label |
| `ROM_GUIPOPUP` | `55` | A0 = the text chosen, D1 = x, D2 = y, D3 = width, D4 = height: a popup |
| `ROM_GUIPROGRESS` | `56` | D1 = x, D2 = y, D3 = width, D4 = height, D5 = how far, 0–1000 |
| `ROM_APPWINDOW` | `57` | (an app, in NovaOS) D1 = a window's number of its own (1–15), D2 × D3 its |
| `ROM_APPWINCLOSE` | `58` | D1 = a window's number of its own (0: all of them, the app ends) → D0 |
| `ROM_APPWINHOOK` | `59` | A0 = what opens an app's own windows instead (NovaOS's), or 0 |
| `ROM_GUIFIELDKEY` | `60` | a key for a text field, as EV_KEY gives it (D1 a character, or 0 and |
| `GFK_CHANGED` | `16` | (bit) ROM_GUIFIELDKEY: the text changed |
| `ROM_GUIFIELDHIT` | `61` | A0 = a field's text, D1 = its x, D2 = a press's x, D3 = its width, D5 |
| `ROM_FONTTEXT` | `62` | A0 = UTF-8, A1 = a font (.n68f), D1 = x, D2 = y (its letters' top), D3 = |
| `ROM_FONTTEXTW` | `63` | A0 = UTF-8, A1 = a font, D1 = style → D0 = its width |
| `ROM_CONSOLEFONT` | `64` | A0 = an 8 × 8 font (.n68f) for PRINT and the console, or 0 the ROM's |
| `ROM_MUSICSYNC` | `65` | what the song has just done, for a picture that goes with it. D1 = 0: its |
| `SYNC_PAD` | `$100` |  |
| `ROM_GUIFONT` | `66` | A0 = a font (.n68f) at most 10 rows high, or 0: the ROM's. The text of |
| `ROM_PRINTASK` | `67` | Print's sheet, asked before a printout is sent: D1 = its pages (0: not |
| `ROM_PRINTHOOK` | `68` | A0 = what shows Print's sheet (NovaOS's), 0 none: called with |
| `ROM_GUISHAPE` | `69` | the controls' boxes: D1 = 0 round corners, 1 square, 2 square and raised |
| `FORM_MAGIC` | `0` | L  "NFRM" |
| `FORM_VERSION` | `4` | W  1 |
| `FORM_W` | `6` | W  its size: the window's contents |
| `FORM_H` | `8` |  |
| `FORM_COUNT` | `10` | W  its controls, after the header |
| `FORM_TITLE` | `12` | L  its title (from the form's start), or 0 |
| `FORM_HEAD` | `16` |  |
| `CTL_KIND` | `0` | B  FK_… |
| `CTL_FLAGS` | `1` | B  FF_… |
| `CTL_ID` | `2` | W  its number (1 on; its value is the id's long), 0: not pressed |
| `CTL_X` | `4` | W  its place and size in the window's contents |
| `CTL_Y` | `6` |  |
| `CTL_W` | `8` |  |
| `CTL_H` | `10` |  |
| `CTL_TEXT` | `12` | L  its text (from the form's start; segments: one after another, |
| `CTL_NAME` | `16` | L  its name (from the form's start), or 0 |
| `CTL_SIZE` | `20` |  |
| `FK_LABEL` | `1` | text; its value a text in place of the form's |
| `FK_BUTTON` | `2` | its value a text in place of the form's |
| `FK_CHECKBOX` | `3` | its value ≠ 0: ticked |
| `FK_SEGMENTS` | `4` | its value: the one chosen |
| `FK_SLIDER` | `5` | its value 0–1000 |
| `FK_FIELD` | `6` | its value: its text |
| `FK_STEPPER` | `7` | its value a text in place of the form's |
| `FK_BOX` | `8` | a frame round others |
| `FK_RADIO` | `9` | options, one under another: its value the one chosen |
| `FK_LIST` | `10` | a list: its value the one chosen (low word, $FFFF none), the first shown |
| `FK_POPUP` | `11` | a popup: its value the one chosen (low word), its menu open (upper ≠ 0) |
| `FK_PROGRESS` | `12` | a bar: its value how far, 0–1000 |
| `FF_BOLD` | `1` | a label's text bold; a button: the default |
| `FF_DIM` | `2` | a label's text less seen |
| `FF_RIGHT` | `4` | a label's text at its right … |
| `FF_CENTRE` | `8` | … or in its middle |
| `FF_FIXED` | `16` | a label's letters each 6 wide |
| `FNT_MAGIC` | `0` | L  "N68F" |
| `FNT_H` | `4` | W  its letters' rows (1–32) |
| `FNT_RB` | `6` | W  bytes a row: 1 (letters up to 8 wide) or 2 (up to 16) |
| `FNT_FIRST` | `8` | W  the first letter's code (Latin-1) |
| `FNT_COUNT` | `10` | W  how many letters |
| `FNT_FIXED` | `12` | W  every letter's width (8 for 8 × 8), 0: each its own |
| `FNT_SPACE` | `14` | W  pixels between letters |
| `FNT_WIDTHS` | `16` | B  each letter's width |
| `STYLE_BOLD` | `1` |  |
| `STYLE_FIXED` | `2` | each letter 6 pixels wide |
| `TH_TEXT` | `0` |  |
| `TH_TEXTDIM` | `1` |  |
| `TH_ACCENT` | `2` | the default button, a chosen thing |
| `TH_ONACCENT` | `3` | text on the accent |
| `TH_BUTTON` | `4` | a button's face |
| `TH_EDGE` | `5` | a button's edge |
| `TH_WINDOW` | `6` | a window's inside |
| `TH_SHADE` | `7` | lines, a field's edge |

### Keys: the codes INP_KEY gives (USB HID usage codes) for some of them

| Name | Value | |
|---|---|---|
| `KEY_SPACE` | `$2C` |  |
| `KEY_W` | `$1A` |  |
| `KEY_M` | `$10` |  |
| `KEY_LBRACKET` | `$2F` | [ and ]: back and forward |
| `KEY_RBRACKET` | `$30` |  |
| `KEY_O` | `$12` |  |
| `ALERT_NONE` | `0` |  |
| `ALERT_INFO` | `1` |  |
| `ALERT_WARNING` | `2` |  |
| `ALERT_QUESTION` | `3` |  |
| `ALERT_ERROR` | `4` |  |
| `AL_W` | `0` | W  the alert's box: its width … |
| `AL_H` | `2` | W  … and its height |
| `AL_COUNT` | `6` | W  its buttons (Esc answers the last) |
| `KEY_RETURN` | `$28` |  |
| `KEY_ESC` | `$29` |  |
| `KEY_BACKSPACE` | `$2A` |  |
| `KEY_RIGHT` | `$4F` |  |
| `KEY_LEFT` | `$50` |  |
| `KEY_DOWN` | `$51` |  |
| `KEY_UP` | `$52` |  |
| `KEY_ENTER` | `$58` |  |
| `KEY_D` | `$07` |  |
| `KEY_N` | `$11` |  |
| `KEY_F2` | `$3B` |  |
| `KEY_DELETE` | `$4C` |  |
| `KEY_A` | `$04` |  |
| `KEY_B` | `$05` |  |
| `KEY_F` | `$09` |  |
| `KEY_G` | `$0A` |  |
| `KEY_S` | `$16` |  |
| `KEY_T` | `$17` |  |
| `KEY_X` | `$1B` |  |
| `KEY_Y` | `$1C` |  |
| `KEY_C` | `$06` |  |
| `KEY_V` | `$19` |  |
| `KEY_Z` | `$1D` |  |

### An app (.app): a program NovaOS runs in a window of its own

| Name | Value | |
|---|---|---|
| `APP_MAGIC` | `0` | L  "NAPP" |
| `APP_EVENT` | `4` | L  its event routine |
| `APP_W` | `8` | W  its contents' width … |
| `APP_H` | `10` | W  … and height |
| `APP_TITLE` | `12` | L  its name (UTF-8), for its window's title bar |
| `APP_MEMORY` | `16` | L  memory it wants after its BSS (not cleared), or 0 |
| `APP_TYPES` | `20` | L  the kinds of file it opens, or 0: their extensions in small letters, |
| `APP_ICON` | `24` | L  its icon, or 0 (NovaOS's for apps): 32 × 32, a byte a pixel in |
| `APP_MENU` | `28` | L  its menu in the menu bar while its window is in front, or 0: its |
| `MENU_SUB` | `$7FFE` | (an item's id) a submenu: its text.l a menu, as APP_MENU's |
| `MENU_MORE` | `-2` | (after a menu's last item) the app's next menu follows |
| `MENU_CHECKED` | `$4000` | (in an item's id, below $4000) a tick before it: the option on, |
| `APP_KEEP` | `32` | L  APP_KEEPSIZE bytes of its own that NovaOS keeps with its window |
| `APP_FLAGS` | `36` | L  APPF_… |
| `APP_HEADER` | `40` | (the header's size) |
| `APP_KEEPSIZE` | `256` |  |
| `APPF_SIZE` | `1` | its window can be sized and zoomed (EV_DRAW gives its size) |
| `APPF_DOCS` | `2` | a window for each file: a file opened with it opens one of its own, |
| `APPF_KIND` | `$F00` | its kind: where the Apps menu lists it (none: at its foot) |
| `APPK_DEVELOP` | `$100` | Development |
| `APPK_GRAPHICS` | `$200` | Graphics |
| `APPK_MUSIC` | `$300` | Music |
| `APPK_INTERNET` | `$400` | Internet |
| `APPK_GAMES` | `$500` | Games |
| `APPK_TOOLS` | `$600` | Tools |
| `APPK_SYSTEM` | `$700` | System |
| `APPK_OFFICE` | `$800` | Office |
| `APPF_RIGHT` | `8` | the right button (and Ctrl+click) in its contents is its own: |
| `APPF_FILLS` | `4` | it fills all its contents itself (EV_DRAW): NovaOS does not make |
| `EV_OPEN` | `0` | its window opened: D1 = 1 when NovaOS starts again with it, what |
| `EV_DRAW` | `1` | draw your contents: D1 = width, D2 = height |
| `EV_PRESS` | `2` | pressed: D1 = x, D2 = y in its contents, D3 = MOD_… (MOD_DOUBLE: |
| `EV_KEY` | `3` | its window in front: D1 = a character typed, or 0 and D2 = a key |
| `EV_TICK` | `4` | once a frame: D1 = 1 if its window is in front, D2, D3 = the |
| `EV_CLOSE` | `5` | its window closes (it may answer APP_STAY, and ask first) |
| `EV_FILE` | `6` | a file given to it: D1 = its path ("/Music/song.mod"), D2 = 0 opened |
| `EV_SCROLL` | `7` | the wheel over its window: D1 = steps, &gt; 0 down; D2, D3 = the pointer |
| `EV_MENU` | `8` | an item of its menu (APP_MENU) chosen: D1 = its id |
| `EV_DRAG` | `9` | each frame the button is held after a press in it: D1 = x, D2 = y |
| `EV_LEAVE` | `10` | NovaOS makes way for a program, starts again or is shut down: save what must be |
| `MOD_SHIFT` | `1` |  |
| `MOD_CTRL` | `2` |  |
| `MOD_ALT` | `4` |  |
| `MOD_CMD` | `8` |  |
| `MOD_DOUBLE` | `16` | (EV_PRESS) the second click of a double-click |
| `MOD_RIGHT` | `32` | (EV_PRESS) the right button, or a Ctrl+click (APPF_RIGHT) |
| `APP_REDRAW` | `1` | draw me again (EV_DRAW) |
| `APP_CLOSE` | `2` | close my window |
| `APP_STAY` | `4` | (to EV_CLOSE) not yet: my window stays open, in front |
| `APP_RUN` | `8` | run the program A0 (its path from the drive's top; a source is built |
| `APP_RELOAD` | `16` | files changed (one saved, made): NovaOS's folders read again |
| `APP_OPEN` | `32` | open the file or folder A0 (its path from the drive's top) as a |
| `APP_EDIT` | `64` | open the file A0 as text, in the app for texts (the editor); a picture |
| `APP_QUIT` | `128` | close window A0 (its number, NI_LIST's) as its close button does: |
| `APP_FRONT` | `256` | bring window A0 (its number) to the front, out of the Dock |
| `APP_LINE` | `512` | (with APP_EDIT) A1 = the line to show, from 1 |
| `APP_RESIZE` | `1024` | my window's contents this size: A1 = the width in its upper word, the |
| `APP_POPUP` | `2048` | a menu at the pointer: A0 = its items, as APP_MENU's after its title |
| `APP_REDRAWALL` | `4096` | all my windows drawn again (EV_DRAW, each its D4) |
| `APP_HIDE` | `8192` | my window off the screen, and not in the Dock: the one behind it is in |
| `APP_SHOW` | `16384` | … and there again, in front |
| `NI_MAGIC` | `0` | L  "NOSI" |
| `NI_VERSION` | `4` | W  4 |
| `NI_WINDOWS` | `6` | W  the windows' entries at NI_LIST (window n is entry n) |
| `NI_CPU` | `8` | W  the CPU's share used in the last second, in tenths of a percent |
| `NI_HISTORY_AT` | `10` | W  the newest of NI_HISTORY's (a ring of 128) |
| `NI_HISTORY` | `12` | 128 × B: each second's share of the CPU, percent ($FF: before NovaOS) |
| `NI_RAM` | `140` | L  the RAM's size |
| `NI_SYSTEM` | `144` | L  NovaOS's memory: its start (its program) … |
| `NI_SYSSIZE` | `148` | L  … and its size (its program, screens and buffers) |
| `NI_POOL` | `152` | L  the apps' memory: its start … |
| `NI_POOLSIZE` | `156` | L  … and its size |
| `NI_FRAMES` | `160` | L  frames NovaOS has drawn |
| `NI_BLOCKS` | `164` | L  the apps' blocks (ROM_MEMALLOC): where their list is … |
| `NI_BLOCKCOUNT` | `168` | W  … and how many (BI_SIZE each) |
| `NI_PICTURES` | `170` | W  how far into this the windows' pictures are, NI_WINDOWS × NP_SIZE |
| `NI_LIST` | `172` | NI_WINDOWS × WI_SIZE: its windows |
| `WI_KIND` | `0` | W  0 not open, or WK_… |
| `WI_FLAGS` | `2` | W  WF_… |
| `WI_ROOM` | `4` | L  an app's memory: its start … |
| `WI_ROOMSIZE` | `8` | L  … and its bytes (0: not an app) |
| `WI_CPU` | `12` | W  its app's share of the CPU in the last second, tenths of a percent |
| `WI_NAME` | `16` | 32 B: its title (UTF-8, ending with 0) |
| `WI_BLOCKS` | `48` | L  its app's blocks (ROM_MEMALLOC): their bytes |
| `WI_SIZE` | `52` |  |
| `NP_X` | `0` | W  a window's place on the screen, its frame too (signed) … |
| `NP_Y` | `2` |  |
| `NP_W` | `4` | W  … and its size |
| `NP_H` | `6` |  |
| `NP_PIXELS` | `8` | L  what is in it: NP_W × NP_H bytes, NovaOS's colours, 0 see-through (its |
| `NP_ORDER` | `12` | W  1 the one behind all others, 2 the next …; 0 not on the screen |
| `NP_PATH` | `16` | L  its folder's or its file's path, an app's own ("system/apps/paint.app") |
| `NP_SIZE` | `20` |  |
| `BI_ADDR` | `0` | L  a block in NI_BLOCKS's list: where it is … |
| `BI_LEN` | `4` | L  … and its bytes |
| `BI_SIZE` | `12` |  |
| `WK_FOLDER` | `1` |  |
| `WK_APP` | `2` |  |
| `WK_PICTURE` | `3` |  |
| `WK_OTHER` | `4` | About, the Control Panel, a question |
| `WF_FRONT` | `1` | in front |
| `WF_DOCK` | `2` | put away in the Dock |
| `TRK_MAGIC` | `0` | L  "N68T" |
| `TRK_VERSION` | `4` | W  1 |
| `TRK_CHANNELS` | `6` | W  3–32 |
| `TRK_SPEED` | `8` | W  ticks a row, 1–31 |
| `TRK_TEMPO` | `10` | W  32–255 |
| `TRK_NPOS` | `12` | W  positions in the order list, 1–256 |
| `TRK_NPAT` | `14` | W  patterns, 1–256 |
| `TRK_NINST` | `16` | W  instruments (their names at TRK_NAMES) |
| `TRK_FLAGS` | `18` | W  TRKF_… |
| `TRK_RESTLEN` | `20` | L  the JSON's length (with its 0) |
| `TRK_PLAY` | `24` | W  what HOST_TRACKSONG makes: TRK_PLAYSONG, …PATTERN, …NOTE or …PLACE |
| `TRK_PLAYA` | `26` | W  the song from position …, the pattern …, the note … (MIDI), the position … |
| `TRK_PLAYB` | `28` | W  … and row …, … from row …, … with instrument, … from row |
| `TRK_PLAYFLAGS` | `30` | W  bit 0: in place, over the song in the buffer (playing), only if it |
| `TRK_TITLE` | `$20` | 64 B: the song's title (UTF-8, ending with 0) |
| `TRK_TRYLINE` | `$60` | L  a 303's line tried (TMB_…): heard in HOST_TRACKSONG's, though not in the image; 0 none |
| `TRK_TRYDRUMS` | `$64` | L  a drum groove tried, the same |
| `TRK_LOOPFROM` | `$68` | W  a loop: TRK_PLAYSONG plays only the positions from this one, + 1 (0: no loop) … |
| `TRK_LOOPTO` | `$6A` | W  … to this one, + 1, round and round (started outside it: from its first) |
| `TRK_LOOPROW` | `$6C` | W  a loop of one position: from this row … |
| `TRK_LOOPROWS` | `$6E` | W  … so many rows of it (0: all of them) |
| `TRK_PATH` | `$100` | 256 B: its file on the drive ("/Music/a.amostrk"), "" none yet |
| `TRK_ORDER` | `$200` | 256 × W: the order list, each a pattern |
| `TRK_ROWS` | `$400` | 256 × W: each pattern's rows, 1–256 |
| `TRK_NAMES` | `$600` | 255 × 32 B: the instruments' names (UTF-8, ending with 0) |
| `TRK_PAT` | `$2800` | 256 × TRK_PATSIZE: the patterns |
| `TRK_REST` | `$1002800` | the rest, JSON, ending with 0 |
| `TRK_OWN` | `$10FE800` | 256 × 32 × W: the pattern each channel has of its own at each position, |
| `TRK_PATSIZE` | `$10000` | a pattern: 256 rows … |
| `TRK_ROWSIZE` | `256` | … of 32 cells … |
| `TRK_CELL` | `8` | … of 8 bytes: note (0 none, $FF let go, MIDI), instrument, |
| `TRK_RESTMAX` | `$FC000` |  |
| `TRK_OWNSIZE` | `$4000` | its table: a position's 32 channels are 64 bytes |
| `TRK_SIZE` | `(TRK_OWN+TRK_OWNSIZE)` | an image, at most |
| `TRKF_OWNORDER` | `1` | channels have patterns of their own (TRK_OWN); the image is TRK_SIZE then |
| `TRKF_YM` | `2` | for the Atari's YM chip: not played here |
| `TRK_PLAYSONG` | `0` |  |
| `TRK_PLAYPATTERN` | `1` | looped |
| `TRK_PLAYNOTE` | `2` | on the first channel, let go after 4 rows |
| `TRK_PLAYPLACE` | `3` | a position's pattern looped, the channels' own there with it |
| `TMB_KIND` | `0` | 0 a line, 1 a groove |
| `TMB_PATTERN` | `2` | the pattern it is for |
| `TMB_CHANNEL` | `4` | its channel from 0 (a groove's first of four) |
| `TMB_OTHER` | `6` | the other one's (kept away from), −1 none |
| `TMB_NAME` | `8` | 32 B: its name |
| `TMB_LENGTH` | `40` | its steps: a line's 1–32, a groove's 16 or 32 |
| `TMB_INST` | `42` | a line's 303 among the song's instruments, 0 none yet (the library's) |
| `TMB_HOMEPAT` | `44` | where in the song it is (a line written elsewhere is taken out of there) |
| `TMB_HOMECH` | `46` |  |
| `TML_ROOT` | `48` | its lowest note (MIDI 24–48) |
| `TML_SCALE` | `50` | its scale, 0 – TML_SCALES−1 |
| `TML_SCALES` | `11` |  |
| `TML_NOTES` | `52` | how much of each there is by chance, percent … |
| `TML_SLIDES` | `54` |  |
| `TML_ACCENTS` | `56` |  |
| `TML_OCTAVES` | `58` |  |
| `TML_WAVE` | `60` | the 303's wave: 0 sawtooth, 1 square |
| `TML_MASK` | `62` | the scale's notes: bit n, n semitones over the root |
| `TML_KNOBS` | `64` | the 303's knobs, 0–1000: cut off, resonance, env mod, decay, accent, slide, gate, echo, volume |
| `TML_NKNOBS` | `9` |  |
| `TML_TEXTS` | `84` | 9 × 12 B: what they say ("420 Hz") |
| `TML_ROOTNAME` | `192` | 8 B: "A-1" |
| `TML_SCALENAME` | `200` | 24 B |
| `TML_STEPS` | `256` | 32 × 4 B: semitones over the root (0–24), TMS_…, 0.w |
| `TMS_ON` | `0` | (bits) it sounds, slides into the next, is accented |
| `TMS_SLIDE` | `1` |  |
| `TMS_ACCENT` | `2` |  |
| `TMG_KIT` | `48` | 24 B: the kit that plays it |
| `TMG_BPM` | `72` | the tempo it is at home at |
| `TMG_SWING` | `74` | ticks every other step is late, 0–2 |
| `TMG_LIFE` | `76` | how much the bars after the first differ, percent |
| `TMG_FILL` | `78` | 1: its last half bar is a fill |
| `TMG_SEED` | `80` | what the life is chosen by |
| `TMG_EACH` | `82` | 1: volumes of their own each time round … |
| `TMG_LEAST` | `84` | … (and by chance) from this, 1–64 … |
| `TMG_MOST` | `86` | … to this |
| `TMG_TEMPO` | `88` | 1: its tempo is the song's too |
| `TMG_ROWS` | `90` | its drums, 0–10, each: |
| `TMG_MOSTROWS` | `10` |  |
| `TMG_ROW` | `96` |  |
| `TMG_ROWSIZE` | `48` |  |
| `TMR_VOICE` | `0` | 4 B: the kit's sound ("BD") |
| `TMR_SHIFTED` | `4` | how many steps later than it was made |
| `TMR_CHOSEN` | `6` | 1: volumes by chance are for it too |
| `TMR_VOLUMES` | `8` | 32 B: each step's volume, 0 (nothing) – 64 |
| `TMB_PLACE` | `600` | (both) the position it is for + 1: each channel's own pattern there; 0: the pattern |
| `TMB_SIZE` | `640` |  |
| `TMK_LIST` | `0` | the names there are, 32 B each at the address (room for 128) → how many; |
| `TMK_TAKE` | `1` | the one at a place in the list |
| `TMK_READ` | `2` | what the pattern has (TMB_CHANNEL the cursor's) → 1; 0 nothing: a channel for it |
| `TMK_RANDOM` | `3` | by chance: a seed (28 bits), above it a line's part: 0 all, 1 notes, 2 rests, |
| `TMK_FIT` | `4` | its names as things are; another length (bits 0–7), a line's notes into its scale (bit 8) |
| `TMK_KIT` | `5` | the next kit (1), or the one before (−1) |
| `TMK_VOICE` | `6` | a drum's sound another (bit 8: the one before); after the last drum: one more |
| `TMK_CHANNEL` | `7` | the next channel (1) with room for it, or the one before (−1) |
| `TMK_SOUND` | `8` | the 303 as the knobs have it → its number (0: not in the song yet) |
| `TMK_ISIN` | `9` | → 1 if the pattern has it as it is |
| `TMK_WRITE` | `10` | into the pattern; ERR_EXISTS: other notes there |
| `TMK_KEEP` | `11` | kept under its name (/system/Tracker Lines.json, … Grooves.json) → its place in the list |
| `TMK_FORGET` | `12` | the one of one's own at a place in the list |
| `IP_WAVE` | `0` | 0 Pulse, Square, Triangle, Sawtooth, Sine, Noise, Sample, PulseSaw, |
| `IP_VOLUME` | `2` | percent |
| `IP_WIDTH` | `4` | the pulse's width, percent 1–99 |
| `IP_PWM` | `6` | its modulation, percent 0–49 … |
| `IP_PWMRATE` | `8` | … at tenths of Hz |
| `IP_ATTACK` | `10` | ms 1–5000 |
| `IP_DECAY` | `12` | ms |
| `IP_SUSTAIN` | `14` | percent |
| `IP_RELEASE` | `16` | ms |
| `IP_FILTER` | `18` | 0 Off, Low, High, 3 Band |
| `IP_CUTOFF` | `20` | Hz 20–18000 |
| `IP_RESONANCE` | `22` | percent |
| `IP_VIBRATO` | `24` | cents 0–200 … |
| `IP_VIBRATE` | `26` | … at tenths of Hz |
| `IP_PAN` | `28` | −100 left – 100 right |
| `IP_OSC2` | `30` | the second oscillator: 0 Off, Pulse, Square, Triangle, Sawtooth, Sine, 6 Noise |
| `IP_SEMI` | `32` | its semitones −24 – 24 |
| `IP_DETUNE` | `34` | its cents −100 – 100 |
| `IP_MIX` | `36` | its part in the sound, percent |
| `IP_NAME` | `40` | 24 B: the instrument's name (UTF-8, ending with 0) |
| `IP_LFO1` | `64` | its LFOs, IPL_… from each |
| `IP_LFO2` | `78` |  |
| `IP_ECHOMIX` | `92` | its echo: how much of it, percent … |
| `IP_ECHOTIME` | `94` | … its time, ms 10–2000 … |
| `IP_ECHOFB` | `96` | … its feedback, percent 0–90 … |
| `IP_ECHOROWS` | `98` | … or its time in the song's rows (0: the time) |
| `IP_FADEOUT` | `100` | ms 0–20000 a note let go fades out in (0: as its envelope goes) |
| `IP_ENV` | `128` | its volume envelope drawn with points (IPE_…) … |
| `IP_PANENV` | `240` | … and its pan envelope (levels: 0 left, 32 the middle, 64 right) |
| `IP_TABLE` | `352` | its table: how many steps (one a tick) 0–64 … |
| `IP_TLOOP` | `354` | … the step it goes on again from (−1: it stays at the last) … |
| `IP_STEPS` | `356` | … and its steps, IPS_SIZE each |
| `IP_SAMPLE` | `1024` | 128 B: its sample's file (a path on the drive, or as the song has it) … |
| `IP_SNOTE` | `1152` | … the note it sounds at as it was recorded (60: C-4) … |
| `IP_SLOOP` | `1154` | … its loop's start and end, tenths of a percent of it (the end |
| `IP_SLOOPEND` | `1156` | 0: it is played once) … |
| `IP_SFRAMES` | `1160` | … L its frames (0: none, or not found) … |
| `IP_SRATE` | `1164` | … L its frames a second … |
| `IP_SPEAKS` | `1168` | … and 512 B: how loud each 512th of it is, 0–255 |
| `IP_SIZE` | `2048` |  |
| `IPL_TARGET` | `0` | 0 Off, Pitch, Volume, Cutoff, Resonance, Pulse width, Osc 2 pitch, |
| `IPL_SHAPE` | `2` | 0 Sine, Triangle, Square, Saw up, Saw down, 5 Random |
| `IPL_DEPTH` | `4` | −1200 – 1200: cents (pitch), semitones (cutoff), percent |
| `IPL_RATE` | `6` | hundredths of Hz 5–5000 … |
| `IPL_ROWS` | `8` | … or a turn in so many of the song's rows (0: the rate) |
| `IPL_DELAY` | `10` | ms before it starts |
| `IPL_RESTART` | `12` | 1: from its start at each note |
| `IPE_ON` | `0` | 1: drawn with points (made from the ADSR when it is turned on), 0 not |
| `IPE_COUNT` | `2` | its points 2–25 … |
| `IPE_SUSTAIN` | `4` | … the one a held note stays at (−1 none) … |
| `IPE_LOOPSTART` | `6` | … the loop's first and last (−1 none) |
| `IPE_LOOPEND` | `8` |  |
| `IPE_POINTS` | `10` | each point: its tick (the first's 0), its level 0–64 |
| `IPE_MAX` | `25` |  |
| `IPS_WAVE` | `0` | 0 as it was, 1 Pulse, Square, Triangle, Sawtooth, Sine, Noise, |
| `IPS_SEMI` | `2` | semitones from the note, hundredths −9600 – 9600 |
| `IPS_WIDTH` | `4` | the pulse's width 1–99 (0: as it was) |
| `IPS_OSC2` | `6` | osc 2's semitones, hundredths (IPS_NOOSC2: as they were) |
| `IPS_SIZE` | `8` |  |
| `IPS_MAX` | `64` |  |
| `IPS_NOOSC2` | `-9700` |  |
| `BNK_MAGIC` | `0` | L  "N68X" |
| `BNK_VERSION` | `4` | W  1 |
| `BNK_COUNT` | `6` | W  its effects, 0–BNK_MAX |
| `BNK_RESTLEN` | `8` | L  the JSON's length (with its 0) |
| `BNK_EFFECTS` | `32` | BNK_COUNT × EFX_SIZE: the effects |
| `BNK_REST` | `$8000` | the bank's JSON, ending with 0 |
| `BNK_RESTMAX` | `$100000` |  |
| `BNK_SIZE` | `(BNK_REST+BNK_RESTMAX)` | an image, at most |
| `BNK_MAX` | `255` |  |
| `EFX_WAVE` | `0` | W  0 Square, 1 Pulse, 2 Triangle, 3 Sawtooth, 4 Sine, 5 Noise |
| `EFX_FROM` | `2` | W  the bank's instrument it was read from (from 1), 0 a new one |
| `EFX_VOLUME` | `4` | L  each number in thousandths: 0–1000 (1000 the loudest) |
| `EFX_WIDTH` | `8` | L  the pulse's width, percent 5–95 |
| `EFX_PITCH` | `12` | L  where the pitch starts: semitones from C-4, −36 – 36 |
| `EFX_SLIDE` | `16` | L  semitones it slides a tick (50 a second), −3 – 3 |
| `EFX_CURVE` | `20` | L  what the slide changes by a tick, −0.2 – 0.2 |
| `EFX_JUMP` | `24` | L  semitones it jumps, −24 – 24 … |
| `EFX_JUMPAFTER` | `28` | L  … after so many ms, 0–500 |
| `EFX_REPEAT` | `32` | L  ms: its slide and jump again every so long, 0–500 (0 once) |
| `EFX_VIBRATO` | `36` | L  cents 0–200 … |
| `EFX_VIBRATE` | `40` | L  … at Hz 1–30 |
| `EFX_ATTACK` | `44` | L  ms 0–500 |
| `EFX_LENGTH` | `48` | L  ms it rings after its attack, dying away, 20–2000 |
| `EFX_RELEASE` | `52` | L  ms 0–1000 |
| `EFX_CUTOFF` | `56` | L  a low-pass filter, Hz 100–18000 (18000: none) … |
| `EFX_SWEEP` | `60` | L  … starting this many Hz higher (− lower), −8000 – 8000 … |
| `EFX_RESONANCE` | `64` | L  … its resonance, percent 0–90 |
| `EFX_ECHO` | `68` | L  how loud its echo is, percent 0–100 … |
| `EFX_ECHOTIME` | `72` | L  … its time, ms 20–1000 |
| `EFX_NAME` | `76` | 32 B: its name (UTF-8, ending with 0): TRACK SFX "Coin" |
| `EFX_NUMBERS` | `18` | (the numbers, EFX_VOLUME on, a long each) |
| `EFX_SIZE` | `128` |  |
| `EFXK_COIN` | `0` | HOST_SFXMAKE's kinds: Coin, Laser, Explosion, Power-up, Hit, |
| `EFXK_RANDOM` | `7` | Jump, Blip, Random … |
| `EFXK_MUTATE` | `8` | … and its own changed a little |
| `MODE_READ` | `0` |  |
| `MODE_WRITE` | `1` | create or empty |
| `MODE_READWRITE` | `2` | existing file |
| `MODE_APPEND` | `3` | create if missing, write at the end |
| `SEEK_SET` | `0` |  |
| `SEEK_CUR` | `1` |  |
| `SEEK_END` | `2` |  |

### A .n68i picture (made by the sprite editor or nova68-convert; incbin it)

| Name | Value | |
|---|---|---|
| `IMG_MAGIC` | `0` | L  "N68I" |
| `IMG_VERSION` | `4` | W  1 |
| `IMG_FORMAT` | `6` | W  IMGF_INDEXED, IMGF_RGB565, IMGF_RGB888 or IMGF_PLANES |
| `IMG_W` | `8` | W  width |
| `IMG_H` | `10` | W  height |
| `IMG_FRAMES` | `12` | W  frames, one after the other |
| `IMG_PLANES` | `14` | W  bitplanes: how many (else 0) |
| `IMG_FIRST` | `16` | W  the palette's first colour |
| `IMG_COLOURS` | `18` | W  the palette's colours (0 = none) |
| `IMG_DATA` | `20` | L  where the pixels start, from the picture's start |
| `IMG_SIZE` | `24` | L  the pixels' bytes, all frames |
| `IMG_FRAMESIZE` | `28` | L  a frame's bytes |
| `IMG_PALETTE` | `32` | IMG_COLOURS × L $AARRGGBB, for VID_PALETTE+(IMG_FIRST*4) |
| `IMGF_INDEXED` | `1` | a byte a pixel, palette indices (0 = see-through) |
| `IMGF_RGB565` | `2` |  |
| `IMGF_RGB888` | `3` |  |
| `IMGF_PLANES` | `4` | each frame: its planes after each other, (w+7)/8 bytes a row |
