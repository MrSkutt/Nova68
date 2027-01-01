; Nova 68 – hardware registers and memory map.
; See the manual: docs/manual, Part 2 (the hardware) and 34-rom.md (the ROM).

; --- Memory map --------------------------------------------------------------

RAM_SIZE        equ     128*1024*1024
ROM_BASE        equ     $F0000000

; --- System registers ($FF00 0000) -------------------------------------------

SYS             equ     $FF000000
SYS_ID          equ     $00             ; L  R    "N68" + version
SYS_IRQ_PENDING equ     $10             ; L  R/W1C
SYS_IRQ_ENABLE  equ     $14             ; L  RW
SYS_FRAME_COUNT equ     $18             ; L  R
SYS_TIMER_CTRL  equ     $20             ; L  RW   TIMER_RUN | TIMER_SYNC | TIMER_NOW
SYS_TIMER_PERIOD equ    $24             ; L  RW   period in audio samples, 16.16
SYS_TIMER_TICKS equ     $28             ; L  R    ticks since the timer started
SYS_TIMER_TEMPO equ     $2C             ; L  RW   ProTracker tempo: the period becomes rate / (tempo · 0.4)
SYS_RESET       equ     $30             ; L  R    0 switched on (or a hard reset, Shift+F12), 1 a reset (F12)
SYS_IDLE_COUNT  equ     $34             ; L  R    the CPU's cycles waited in STOP since reset (100 M a second)

TIMER_RUN       equ     1               ; the timer runs (0 → 1 restarts the counter)
TIMER_SYNC      equ     2               ; audio waits at the tick's sample until the interrupt is acknowledged
TIMER_NOW       equ     4               ; on start: the first tick at once, not after a period

IRQ_VBLANK      equ     6               ; interrupt level of the vertical blank
IRQ_TIMER       equ     5               ; interrupt level of the timer
IRQ_STREAM      equ     4               ; interrupt level of the sound stream (half a buffer played)
IRQ_BLITTER     equ     3               ; interrupt level of the blitter (done)
IRQ_INPUT       equ     2               ; interrupt level of input (a key or character event)

; --- Video ($FF01 0000) ------------------------------------------------------

VID             equ     $FF010000
VID_MODE        equ     $00             ; W  RW   mode 0–8: 0 320×180, 1 640×360, 2 640×360 RGB565, 3 1280×720,
                                        ;         4 320×240, 5 640×480, 6 640×480 RGB565, 7 640×360 RGB888,
                                        ;         8 640×480 RGB888
VID_CTRL        equ     $02             ; W  RW   VID_CTRL_BITMAP | VID_CTRL_COPPER
VID_BITMAP      equ     $04             ; L  RW   address of the frame buffer
VID_WIDTH       equ     $08             ; W  R
VID_HEIGHT      equ     $0A             ; W  R
VID_BACKDROP    equ     $0C             ; L  RW   $00RRGGBB
VID_COPPER      equ     $10             ; L  RW   address of the line list
VID_HIT         equ     $14             ; L  RW   write a << 16 | b, read: 1 if sprites a and b touch
VID_BEAM        equ     $18             ; W  R    the line being drawn now (0 at the frame's start)
VID_BEAM_X      equ     $1A             ; W  R    and where on it, in pixels
VID_CRT         equ     $20             ; W  RW   the picture tube: CRT_USER, CRT_OFF or CRT_ON with:
VID_CRT_SCAN    equ     $22             ; W  RW   percent: scanlines
VID_CRT_CURVE   equ     $24             ; W  RW   the curve of the glass
VID_CRT_MASK    equ     $26             ; W  RW   the phosphor's stripes
VID_CRT_VIGNETTE equ    $28             ; W  RW   darker corners
VID_CRT_BRIGHT  equ     $2A             ; W  RW   brightness, 50–200 (100 = as it is)
VID_CRT_SOFT    equ     $2C             ; W  RW   soft pixels
CRT_USER        equ     0               ; as the user chose (Cmd+T): after a reset
CRT_OFF         equ     1
CRT_ON          equ     2
VID_FRAME       equ     $2E             ; W  RW   a monitor round the picture: FRAME_USER, FRAME_NONE or one of:
FRAME_USER      equ     0               ; as the user chose (Cmd+B): after a reset
FRAME_NONE      equ     1
FRAME_C64       equ     2
FRAME_ATARI     equ     3
FRAME_TV        equ     4
FRAME_VGA       equ     5
VID_SCROLLX     equ     $30             ; L  RW   the bitmap moved this many pixels left (signed; bitplanes too)
VID_MODULO      equ     $34             ; L  RW   bytes skipped after each line of the bitmap (each plane's line)
VID_PLANES      equ     $38             ; W  RW   bitplanes: how many, 1–8 (0 = 8)
VID_PLANESTEP   equ     $3C             ; L  RW   bitplanes: bytes from one plane to the next (0 = a plane's size)
VID_PLANESCROLL equ     $40             ; 8 × L   each plane's own scroll, on top of VID_SCROLLX (signed)
VID_PLANEADDR   equ     $60             ; 8 × L   each plane's own address, 0 = VID_BITMAP + k · VID_PLANESTEP
; The palette and the backdrop change where the beam is when they are written (the line,
; and the place on it);
; the other registers are read once a frame.
VID_PALETTE     equ     $1000           ; 256 × L $AARRGGBB

VID_CTRL_BITMAP equ     1               ; the bitmap layer on
VID_CTRL_COPPER equ     2               ; the line list on
VID_CTRL_PLANES equ     4               ; the bitmap as 8 bitplanes after each other (palette modes)

; The line list: 8-byte entries in RAM, in line order: W line, W register, L value.
; An entry runs before its line is drawn. The line COP_END ends the list.
COP_END         equ     $FFFF
COP_WORD        equ     $4000           ; in the register word: write the value as a word
COP_HPOS        equ     $8000           ; the register word of a position: the entries after it on its
                                        ; line happen at x = its value (as the beam gets there)

; Tile layer n at VID + VID_TILE + n · VID_TILE_SIZE
VID_TILE        equ     $100
VID_TILE_SIZE   equ     $20
TL_CTRL         equ     $00             ; W  TL_ON | TL_16
TL_MAPW         equ     $02             ; W  map width in tiles, 1–256
TL_MAPH         equ     $04             ; W  map height in tiles, 1–256
TL_MAP          equ     $08             ; L  the map: one word per tile
TL_TILES        equ     $0C             ; L  the tile graphics, 8 bits per pixel
TL_SCROLLX      equ     $10             ; L  pixels, signed
TL_SCROLLY      equ     $14             ; L

TL_ON           equ     1
TL_16           equ     2               ; 16 × 16 tiles (otherwise 8 × 8)
MAP_FLIPX       equ     $1000           ; in the map entry: tile 0–4095 in bits 0–11
MAP_FLIPY       equ     $2000

; Sprite n at VID + VID_SPRITE + n · VID_SPRITE_SIZE
VID_SPRITE      equ     $2000
VID_SPRITE_SIZE equ     $20
VID_SPRITES     equ     256
SPR_CTRL        equ     $00             ; W  SPR_ON | SPR_FLIPX | SPR_FLIPY | priority << 4
SPR_ALPHA       equ     $02             ; W  transparency, 0 = opaque – 255
SPR_X           equ     $04             ; L  left edge, pixels 16.16
SPR_Y           equ     $08             ; L  top edge, pixels 16.16
SPR_IMAGE       equ     $0C             ; L  the image, 8 bits per pixel, row by row
SPR_W           equ     $10             ; W  1–64
SPR_H           equ     $12             ; W  1–64
SPR_SCALEX      equ     $14             ; L  16.16, 0 = 1.0
SPR_SCALEY      equ     $18             ; L  16.16, 0 = 1.0
SPR_ANGLE       equ     $1C             ; W  clockwise, 65536 = one turn

SPR_ON          equ     1
SPR_FLIPX       equ     2
SPR_FLIPY       equ     4
SPR_PRIO        equ     4               ; priority 0–3 in bits 4–5: SPR_ON|(3<<SPR_PRIO)

; --- Blitter ($FF02 0000) ----------------------------------------------------

BLT             equ     $FF020000
BLT_CMD         equ     $00             ; L  W: BLT_FILL or BLT_COPY starts, R: bit 0 = busy
BLT_SRC         equ     $04             ; L  source address (top left)
BLT_SRC_STRIDE  equ     $08             ; L  bytes per source row
BLT_DST         equ     $0C             ; L  destination address (top left)
BLT_DST_STRIDE  equ     $10             ; L  bytes per destination row
BLT_W           equ     $14             ; W  destination width in pixels
BLT_H           equ     $16             ; W  destination height in pixels
BLT_SRC_W       equ     $18             ; W  source width for scaling, 0 = same as BLT_W
BLT_SRC_H       equ     $1A             ; W  source height for scaling, 0 = same as BLT_H
BLT_FORMAT      equ     $1C             ; W  BLT_8BIT or BLT_RGB565
BLT_FLAGS       equ     $1E             ; W  BLT_MASK | BLT_BLEND | BLT_FLIPX | BLT_FLIPY
BLT_MASK_COLOR  equ     $20             ; L  source pixels with this value are skipped
BLT_FILL_COLOR  equ     $24             ; L  the colour BLT_FILL writes
BLT_ALPHA       equ     $28             ; W  0–255, share of the source (RGB565 only)

BLT_FILL        equ     1
BLT_COPY        equ     2
BLT_8BIT        equ     0
BLT_RGB565      equ     1
BLT_RGB888      equ     2
BLT_MASK        equ     1
BLT_BLEND       equ     2
BLT_FLIPX       equ     4
BLT_FLIPY       equ     8

; --- Sound ($FF03 0000) ------------------------------------------------------
; 32 voices of $100 bytes. All registers are longs. Fractional values are signed
; 16.16 fixed point: write e.g. #60<<16 for note 60 or #50<<16 for 50 %.

AUD             equ     $FF030000
AUD_VOICE       equ     $100            ; distance between the voices
AUD_VOICES      equ     32

AUD_CMD         equ     $00             ; W: command, R: status (bit 0 = sounding)
AUD_PITCH       equ     $04             ; semitones, A4 = 69
AUD_VOLUME      equ     $08             ; percent
AUD_PAN         equ     $0C             ; percent, -100 left – 100 right
AUD_WAVE        equ     $10             ; WAVE_* (integer)
AUD_OSC2        equ     $14             ; bits 0–7 WAVE_* + 1 (0 = off), bits 8–9 OSC2_*
AUD_OSC2_PITCH  equ     $18             ; cents from the note
AUD_OSC2_MIX    equ     $1C             ; percent
AUD_PULSEWIDTH  equ     $20             ; percent
AUD_PWM_DEPTH   equ     $24             ; percent
AUD_PWM_RATE    equ     $28             ; Hz
AUD_ATTACK      equ     $2C             ; ms
AUD_DECAY       equ     $30             ; ms
AUD_SUSTAIN     equ     $34             ; percent
AUD_RELEASE     equ     $38             ; ms
AUD_FILTER      equ     $3C             ; FILTER_*, bit 8 = the LED filter
AUD_CUTOFF      equ     $40             ; Hz
AUD_RESONANCE   equ     $44             ; percent
AUD_FENV_DEPTH  equ     $48             ; Hz
AUD_FENV_ATTACK equ     $4C             ; ms
AUD_FENV_DECAY  equ     $50             ; ms
AUD_VIB_DEPTH   equ     $54             ; cents
AUD_VIB_RATE    equ     $58             ; Hz
AUD_MOD_SOURCE  equ     $5C             ; bits 0–7 ring source + 1, bits 8–15 sync source + 1 (integer)
AUD_ECHO_TIME   equ     $60             ; ms
AUD_ECHO_FB     equ     $64             ; percent
AUD_ECHO_MIX    equ     $68             ; percent
AUD_SMP_ADDR    equ     $6C             ; address (integer)
AUD_SMP_LENGTH  equ     $70             ; frames (integer)
AUD_LOOP_START  equ     $74             ; frame (integer)
AUD_LOOP_END    equ     $78             ; frame (integer), <= start = no loop
AUD_SMP_RATE    equ     $7C             ; Hz (integer)
AUD_SMP_NOTE    equ     $80             ; the note at which the sample plays at its own rate
AUD_SMP_FORMAT  equ     $84             ; 0 oscillator, 1 = 8 bits, 2 = 16 bits (integer)
AUD_SMP_POS     equ     $88             ; frames (integer)
AUD_LFO1        equ     $90             ; bits 0–7 LFO_*, bits 8–15 LFOT_*, bit 16 = restart (integer)
AUD_LFO1_RATE   equ     $94             ; Hz
AUD_LFO1_DEPTH  equ     $98             ; cents (pitch), semitones (cut-off), otherwise percent
AUD_LFO1_DELAY  equ     $9C             ; ms
AUD_LFO2        equ     $A0
AUD_LFO2_RATE   equ     $A4
AUD_LFO2_DEPTH  equ     $A8
AUD_LFO2_DELAY  equ     $AC
AUD_REVERB_SEND equ     $B0             ; percent of the voice sent to the reverb
AUD_DELAY_SEND  equ     $B4             ; percent of the voice sent to the delay
AUD_ENV_CURVE   equ     $B8             ; 0 decay and release straight, 1 as the SID's (fast, then slower)
AUD_GLIDE       equ     $BC             ; ms: a new pitch is gone to in this time, 0 = at once
AUD_ACCENT      equ     $C0             ; percent: how much the next note struck is accented (louder, brighter)

; The YM2149 (the Atari ST's chip), in the sound chip's block at AUD + AUD_YM. All registers are longs.
AUD_YM          equ     $3000           ; + n * 4: the chip's register n (0–15), bits 0–7 (R13: the
                                        ;   envelope starts again whenever it is written)
AUD_YM_CLOCK    equ     $3040           ; Hz (integer), 2000000 (the ST's) after reset
AUD_YM_VOLUME   equ     $3044           ; percent, 100
AUD_YM_PAN      equ     $3048           ; percent, -100 left – 100 right: A, B and C a long each (0)
AUD_YM_FX       equ     $3060           ; + channel * $10: YMFX_* (integer; a digidrum written starts again)
AUD_YM_FX_RATE  equ     $3064           ;   its rate, Hz (the MFP timer's that ST players used)
AUD_YM_FX_ADDR  equ     $3068           ;   a digidrum: its address in RAM (signed 8 bits) …
AUD_YM_FX_LEN   equ     $306C           ;   … and its length in bytes
YMFX_NONE       equ     0
YMFX_SID        equ     1               ; a SID voice: the channel's level on and off at the rate
YMFX_DRUM       equ     2               ; a digidrum: the channel's level a sample at the rate, once
YMFX_SYNC       equ     3               ; a sync buzzer: the envelope starts again at the rate

AUD_GLOBAL      equ     $2000
AUD_RATE        equ     $00             ; R: sample rate, Hz (integer)
AUD_MASTER      equ     $04             ; percent
AUD_REVERB_SIZE equ     $10             ; percent, the size of the room (50)
AUD_REVERB_DAMP equ     $14             ; percent, damping of the high frequencies (50)
AUD_REVERB_LEVEL equ    $18             ; percent, the reverb in the mix (100)
AUD_DELAY_TIME  equ     $20             ; ms, 1–2000 (300)
AUD_DELAY_FB    equ     $24             ; percent, feedback 0–95 (40)
AUD_DELAY_LEVEL equ     $28             ; percent, the delay in the mix (100)
AUD_DELAY_MODE  equ     $2C             ; integer: 0 stereo, 1 ping-pong
AUD_STREAM_CTRL equ     $40             ; integer: STREAM_* bits. R: bit 8 = playing the second half
AUD_STREAM_ADDR equ     $44             ; integer: the ring buffer in RAM
AUD_STREAM_FRAMES equ   $48             ; integer: its length in frames (even)
AUD_STREAM_POS  equ     $4C             ; integer: the frame being played
AUD_STREAM_RATE equ     $50             ; integer: Hz, 0 = the chip's rate
AUD_STREAM_VOLUME equ   $54             ; percent (100)
AUD_TAP_ADDR    equ     $60             ; integer: what is heard, copied as it plays into a ring in RAM:
                                        ;   16-bit samples (both sides together), 0 = none
AUD_TAP_FRAMES  equ     $64             ; integer: the ring's length in samples
AUD_TAP_POS     equ     $68             ; integer: where the next sample goes (the newest is before it)

; The mixer: the machine's own faders, after what programs set (NovaOS's mixer). A reset leaves them.
AUD_MIX_MASTER  equ     $100            ; percent (100): all that is heard
AUD_MIX_MASTER_FLAGS equ $104           ; integer: MIX_MUTED
AUD_MIX_LEVEL_L equ     $108            ; R: the loudest since the last read, percent of full scale
AUD_MIX_LEVEL_R equ     $10C            ;   (reading starts it again from 0)
AUD_MIX_STRIP   equ     $200            ; + strip * MIX_STRIP_SIZE: a source's strip
MIX_GAIN        equ     $0              ;   percent (100), its fader
MIX_FLAGS       equ     $4              ;   integer: MIX_MUTED, MIX_SOLO
MIX_LEVEL       equ     $8              ;   R: the loudest since the last read (after its fader), percent
MIX_STRIP_SIZE  equ     $10
MIX_MUTED       equ     1
MIX_SOLO        equ     2               ; any strip solo: only the solo ones heard
MIX_VOICE       equ     0               ; the strips: the voices 0–31, …
MIX_YM          equ     32              ; … the YM's A, B and C, …
MIX_STREAM      equ     35              ; … the stream, …
MIX_REVERB      equ     36              ; … the reverb's and …
MIX_DELAY       equ     37              ; … the delay's returns
MIX_STRIPS      equ     38

STREAM_ON       equ     1
STREAM_IRQ      equ     4               ; interrupt (level 4) at the middle and the end of the buffer
STREAM_STEREO16 equ     $00             ; format, bits 4–5: 16-bit stereo, left first
STREAM_MONO16   equ     $10
STREAM_MONO8    equ     $20
STREAM_SECOND_HALF equ  $100

CMD_KEYON       equ     1
CMD_KEYOFF      equ     2
CMD_CUT         equ     3
CMD_CLEARECHO   equ     4

WAVE_SQUARE     equ     0
WAVE_TRIANGLE   equ     1
WAVE_SAW        equ     2
WAVE_NOISE      equ     3
WAVE_PULSE      equ     4
WAVE_SINE       equ     6
WAVE_PULSESAW   equ     7
WAVE_PULSETRI   equ     8
WAVE_SAWTRI     equ     9
WAVE_PULSESAWTRI equ    10

OSC2_MIX        equ     0
OSC2_RING       equ     1
OSC2_SYNC       equ     2

FILTER_OFF      equ     0
FILTER_LOW      equ     1
FILTER_HIGH     equ     2
FILTER_BAND     equ     3
FILTER_LED      equ     $100
FILTER_LOWOUT   equ     $10             ; bits 4–6: the outputs added, as the SID's mode bits (instead of
FILTER_BANDOUT  equ     $20             ;   bits 0–1 when any is set; low and high: a notch)
FILTER_HIGHOUT  equ     $40
FILTER_LADDER   equ     $80             ; the TB-303's low-pass, a ladder of four poles (instead of the others)

LFO_SINE        equ     0
LFO_TRIANGLE    equ     1
LFO_SQUARE      equ     2
LFO_SAWUP       equ     3
LFO_SAWDOWN     equ     4
LFO_RANDOM      equ     5

LFOT_PITCH      equ     1
LFOT_VOLUME     equ     2
LFOT_CUTOFF     equ     3
LFOT_RESONANCE  equ     4
LFOT_PULSEWIDTH equ     5
LFOT_OSC2PITCH  equ     6
LFOT_OSC2MIX    equ     7
LFOT_PAN        equ     8
LFO_RETRIGGER   equ     $10000

; --- Input ($FF04 0000) ------------------------------------------------------
; Key codes are USB HID usage IDs (SDL scancodes): A = $04, Return = $28, Esc = $29,
; Space = $2C, Right/Left/Down/Up = $4F/$50/$51/$52.

INP             equ     $FF040000
INP_KEY         equ     $00             ; L  R: next key event (pops): code | INP_PRESSED, 0 = none
INP_CHAR        equ     $04             ; L  R: next typed character (pops), Unicode, 0 = none
INP_MODS        equ     $08             ; W  R: INP_SHIFT | INP_CTRL | INP_ALT | INP_GUI
INP_CTRL        equ     $0A             ; W  RW: INP_KEYPAD | INP_HIDEPOINTER
INP_MOUSE_X     equ     $10             ; W  R: signed, machine pixels
INP_MOUSE_Y     equ     $12             ; W  R
INP_MOUSE_BTN   equ     $14             ; W  R: bit 0 left, 1 right, 2 middle
INP_MOUSE_WHEEL equ     $16             ; W  R: signed steps since the last read (reading clears)
INP_MOUSE_CLICKS equ    $18             ; W  R: bit n: button n pressed and let go again unseen (clears)
INP_MOUSE_PRESSED equ   $1A             ; W  R: bit n: button n pressed since this was last read (clears)
INP_PAD         equ     $40             ; controller n at INP_PAD + n · INP_PAD_SIZE
INP_PAD_SIZE    equ     $10
PAD_BUTTONS     equ     $00             ; W  PAD_* bits
PAD_CONNECTED   equ     $02             ; W  bit 0
PAD_LX          equ     $04             ; W  signed −32768–32767
PAD_LY          equ     $06
PAD_RX          equ     $08
PAD_RY          equ     $0A
PAD_LT          equ     $0C             ; W  0–32767
PAD_RT          equ     $0E
INP_KEYS        equ     $100            ; 32 bytes: bit n%8 of byte n/8 = key n is held

INP_PRESSED     equ     $80000000       ; in INP_KEY: pressed (otherwise released)
INP_SHIFT       equ     1
INP_CTRL_KEY    equ     2               ; (INP_CTRL is the control register)
INP_ALT         equ     4
INP_GUI         equ     8
INP_KEYPAD      equ     1               ; the keyboard plays controller 0 (on after reset)
INP_HIDEPOINTER equ     2               ; the computer's own pointer hidden over the picture (the program draws one)

PAD_A           equ     $0001
PAD_B           equ     $0002
PAD_X           equ     $0004
PAD_Y           equ     $0008
PAD_LB          equ     $0010
PAD_RB          equ     $0020
PAD_BACK        equ     $0040
PAD_START       equ     $0080
PAD_LSTICK      equ     $0100
PAD_RSTICK      equ     $0200
PAD_UP          equ     $0400
PAD_DOWN        equ     $0800
PAD_LEFT        equ     $1000
PAD_RIGHT       equ     $2000
PAD_GUIDE       equ     $4000

; --- Exception vectors (VBR = 0) ---------------------------------------------

VEC_SPURIOUS    equ     24*4            ; $60
VEC_LEVEL2      equ     26*4            ; $68  input
VEC_LEVEL3      equ     27*4            ; $6C  blitter
VEC_LEVEL4      equ     28*4            ; $70  sound stream
VEC_LEVEL5      equ     29*4            ; $74  timer
VEC_LEVEL6      equ     30*4            ; $78  vblank
VEC_TRAP0       equ     32*4            ; $80
VEC_TRAP1       equ     33*4            ; $84  the system ROM's API

; --- File and host interface ($FF05 0000) ------------------------------------

HOST            equ     $FF050000
HOST_CMD        equ     $00             ; L  W    write the command to run it
HOST_ARG0       equ     $04             ; L  RW
HOST_ARG1       equ     $08             ; L  RW
HOST_ARG2       equ     $0C             ; L  RW
HOST_RESULT     equ     $10             ; L  R    result, negative = error
HOST_ARG3       equ     $14             ; L  RW   a fourth argument (HOST_SONG's tune), 0 again after every command

HOST_OPEN       equ     1               ; ARG0 = path, ARG1 = mode → handle
HOST_CLOSE      equ     2               ; ARG0 = handle
HOST_READ       equ     3               ; ARG0 = handle, ARG1 = buffer, ARG2 = length → bytes
HOST_WRITE      equ     4               ; ARG0 = handle, ARG1 = buffer, ARG2 = length → bytes
HOST_SEEK       equ     5               ; ARG0 = handle, ARG1 = position, ARG2 = origin → position
HOST_BOOTPATH   equ     6               ; ARG0 = buffer, ARG1 = size → length, 0 = none
HOST_DIRENTRY   equ     7               ; ARG0 = folder ("" = the drive), ARG1 = index, ARG2 = buffer (64 bytes)
                                        ;   → length, 0 = no more: folders ("name/") first, then .n68 programs
HOST_SETDIR     equ     8               ; ARG0 = a folder ("" = the top): relative paths start there
HOST_DIRINFO    equ     9               ; ARG0 = folder, ARG1 = index, ARG2 = buffer (64 bytes) → the name's length,
                                        ;   0 = no more: every file, folders first. Size.l (−1 = folder), time.l
                                        ;   (local, seconds since 1970), then the name (zero-terminated, at most 55 bytes)
HOST_TIME       equ     10              ; ARG0 = 0 or a buffer for year.w, month.b, day.b, weekday.b (0 = Sunday)
                                        ;   → hours << 16 | minutes << 8 | seconds, the local time
HOST_MKDIR      equ     11              ; ARG0 = path → 0: a new folder
HOST_RENAME     equ     12              ; ARG0 = path, ARG1 = new path (another folder: moved there) → 0
HOST_COPY       equ     13              ; ARG0 = path, ARG1 = the copy's path, a folder with all in it → 0
HOST_DELETE     equ     14              ; ARG0 = path, a folder with all in it, for good → 0
HOST_BUILD      equ     15              ; ARG0 = a source (.bas, .s), ARG1 = a buffer (256 bytes) → 0 its .n68 beside
                                        ;   it (an app's: .app) is up to date, 1 being built (ask HOST_BUILT after a
                                        ;   frame), or an error
HOST_BUILT      equ     16              ; → 1 still being built, 0 built, ERR_BUILD: the first error's line.l (0 if
                                        ;   not in the source) and the errors (text, a line each) in the buffer
HOST_SONG       equ     17              ; ARG0 = a song: .n68s, or a tracker song (.amostrk), MOD, XM, YM or SID
                                        ;   made one, ARG1 = a buffer, ARG2 = its size, ARG3 = the tune of a SID
                                        ;   with several (from 1; 0 its own first) → the .n68s's length (as much
                                        ;   as fits copied: more than ARG2, it did not all), or ERR_NOT_SONG
HOST_CLIPPUT    equ     18              ; ARG0 = text, ARG1 = its length → 0: the host's clipboard, shared by all
HOST_CLIPGET    equ     19              ; ARG0 = a buffer, ARG1 = its size → the clipboard's length (as much as
                                        ;   fits copied): the computer's text, its lines ending with LF
HOST_APPLOADED  equ     20              ; ARG0 = an app's path, ARG1 = where it was loaded → 0: NovaOS tells it, so
                                        ;   that the editor's debugger finds the app's lines there
HOST_SONGINFO   equ     21              ; ARG0 = a song, ARG1 = a buffer, ARG2 = its size → what the file says about
                                        ;   itself (title, author, comment … a line each, UTF-8) and its length, or
                                        ;   ERR_NOT_SONG
HOST_SOUNDPLAY  equ     22              ; ARG0 = a sound's "N68P" header (SONG gives one for an MP3), ARG1 = 1 to
                                        ;   start again at its end → 0: the host fills its ring (the chip's stream,
                                        ;   set up first) and keeps it filled as it is played
HOST_SOUNDPOS   equ     23              ; ARG0 = its handle → the frame playing, from its start; −1 at its end
HOST_SOUNDSTOP  equ     24              ; ARG0 = its handle → 0: its ring no longer filled, its decoder closed
HOST_TRACKREAD  equ     25              ; ARG0 = a tracker song (.amostrk), a module (.mod, .xm: a new song, its
                                        ;   samples kept by the host), "" a new one, ARG1 = a buffer, ARG2 = its
                                        ;   size → the image's length (TRK_…, as much as fits copied: more than
                                        ;   ARG2, it did not all), or ERR_NOT_SONG
HOST_TRACKWRITE equ     26              ; ARG0 = a path (.amostrk), ARG1 = an image → 0: its song saved there (a
                                        ;   module's samples beside it, Samples/module/…wav)
HOST_TRACKSONG  equ     27              ; ARG0 = an image, ARG1 = a buffer, ARG2 = its size → what the image asks to
                                        ;   hear (TRK_PLAY …) as an .n68s's length (as much as fits copied), or
                                        ;   ERR_NOT_SONG
HOST_TRACKINSTS equ     28              ; ARG0 = an image (TRK_SIZE of room), ARG1 = a tracker song → its instruments
                                        ;   the image's: the image's new length, or ERR_NOT_SONG
HOST_TRACKINSTGET equ   29              ; ARG0 = an image, ARG1 = an instrument (from 1), ARG2 = a block (IP_SIZE)
                                        ;   → 0: its parameters there
HOST_TRACKINSTSET equ   30              ; ARG0 = an image (TRK_SIZE of room), ARG1 = an instrument (0: a new one
                                        ;   after the last, the block not looked at), ARG2 = a block → its
                                        ;   number: those of the block's parameters that differ from what it
                                        ;   has given it
HOST_NETGET     equ     31              ; ARG0 = an address (gemini://, gopher://, ftp://) in NET_URL bytes, ARG1 = a
                                        ;   buffer, ARG2 = its size, ARG3 = a search's text or 0 → 1: fetched
                                        ;   while the program goes on (HOST_NETDONE), or ERR_NO_NET
HOST_NETDONE    equ     32              ; → 1 still being fetched, 0 there: the page as Markdown in the buffer
                                        ;   (what went wrong a page too), 2 it asks for a text (what for, in
                                        ;   the buffer), 3 a
                                        ;   file that is no page, kept for HOST_NETSAVE (its page in the
                                        ;   buffer), 4 it asks for a text not to be shown (a password):
                                        ;   the page's own address written back over ARG0's
NET_URL         equ     512
HOST_NETPICTURE equ     81              ; ARG0 = a web page's picture's address (http://, https://), ARG1 = a
                                        ;   buffer, ARG2 = its size, ARG3 = the most it may be: width << 16 |
                                        ;   height → 1: it is being fetched while the program goes on (asked
                                        ;   again, the same address, until it is not); else the bytes written:
                                        ;   width.w, height.w, then its pixels row by row, a long each,
                                        ;   $AARRGGBB, made smaller to fit, and to what the buffer holds, its
                                        ;   shape kept. ERR_NOT_PICTURE: it could not be fetched, or is none that
                                        ;   is read (a PNG, a JPEG and a GIF are); ERR_NO_NET. The host keeps
                                        ;   the pictures it has fetched a while: one asked for again comes at once
HOST_NETVIEW    equ     82              ; ARG0 = a web page's address (as NETGET takes it), ARG3 = how wide it
                                        ;   is to be laid out (200–2048) → 1: the computer lays it out as it
                                        ;   looks, as a web browser does, its own scripts not run, while the
                                        ;   program goes on. ERR_BAD_ARG: no address of the web's;
                                        ;   ERR_BAD_CMD: pages cannot be shown as they look on this computer
HOST_NETVIEWDONE equ    83              ; ARG1 = a buffer, ARG2 = its size → 1 while that page is still coming;
                                        ;   else the bytes written: its width.w, its rows.l, its address
                                        ;   (where it ended) and its title, each ending with 0.
                                        ;   ERR_NOT_PICTURE: it cannot be shown as a page (a file, no answer)
HOST_NETVIEWROWS equ    84              ; ARG0 = the first row, ARG1 = where, ARG2 = how many, ARG3 = bytes a
                                        ;   line << 16 | pixels a row (0: the page's width, row after row) →
                                        ;   the pixels written: those rows of the page, a byte a pixel (the
                                        ;   colours for pictures, 76–255), white beyond its end and its right
                                        ;   edge: a window's own pixels can be given (ROM_GFXCANVASGET).
                                        ;   The host keeps the page; ERR_NOT_PICTURE: it has none
HOST_NETVIEWLINK equ    85              ; ARG0 = x, ARG3 = y in the page, ARG1 = a buffer, ARG2 = its size → 0:
                                        ;   no link there; else the bytes written: where the link there goes
HOST_NETSAVE    equ     36              ; ARG0 = a path (a folder's, ending in /: the file's own name there;
                                        ;   the path used written back, 256 bytes) or 0: the file NETDONE
                                        ;   kept (3) saved or forgotten; ARG1 = a buffer, ARG2 = its size:
                                        ;   the page after it; ARG3 = 1 over a file there, 2 a name of its
                                        ;   own (name 2 …), 4 only the path written back → 0, or an error
HOST_ARCLIST    equ     33              ; ARG0 = an archive (zip, lha, tar, tgz, gz, 7z, rar, arc, arj …), ARG1 = a
                                        ;   buffer, ARG2 = its size → its entries (ARC_ENTRY bytes each, as
                                        ;   many as fit), or ERR_NOT_ARCHIVE
HOST_ARCEXTRACT equ     34              ; ARG0 = an archive, ARG1 = a folder (made), ARG2 = the entries to take
                                        ;   (paths one after the other, "" after the last; a folder's all in
                                        ;   it) or 0 all, ARG3 = 1 replace files there, 2 a folder of its
                                        ;   own named as it (unless all in it is in one folder, or it is one
                                        ;   file), its path written back over ARG1's (256 bytes) → the files
                                        ;   written
HOST_ARCCREATE  equ     35              ; ARG0 = a new archive (.zip, .tar, .tar.gz, .tgz, .gz), ARG1 = files
                                        ;   and folders (paths one after the other, "" after the last) → the
                                        ;   files in it
HOST_PRNWRITE   equ     37              ; ARG0 = bytes for the printer, ARG1 = how many → how many it took: a
                                        ;   9-pin dot matrix printer's (ESC/P): text, CR, LF, FF, ESC E bold …
HOST_PRNEND     equ     38              ; ARG0 = the printout's name or 0, ARG1 = a buffer (256) or 0 → its
                                        ;   pages: printed as /Printouts/name.pdf on green-bar paper (and the
                                        ;   bytes as name.prn), its path written into the buffer
HOST_PRNOPEN    equ     39              ; ARG0 = a printout's .prn, ARG1 = a buffer for its sound or 0 (as
                                        ;   HOST_SONG's: an N68P header and its ring, PRN_SOUND bytes, for
                                        ;   ROM_MUSICPLAY) → its length in ms: watched with HOST_PRNVIEW
HOST_PRNVIEW    equ     40              ; ARG0 = pixels (a byte each, NovaOS's colours), ARG1 = width << 16 |
                                        ;   height, ARG2 = the moment (ms), ARG3 = a line's bytes (0: the
                                        ;   width; an app's canvas: ROM_GFXCANVASGET's) → the printer then:
                                        ;   the paper out of it as far as printed, its head; its sheet << 16,
                                        ;   $8000 at the end, $4000 if its pictures were made for another kind
                                        ;   of printer than it is shown on (pins' dots printed close, on a
                                        ;   laser printer; a laser printer's own, on pins; with $2000: a colour
                                        ;   laser printer's toners, on a laser printer with black alone)
HOST_PRNPAPER   equ     41              ; ARG0 = the paper printed on: 0 green-bar fan-fold, 1 white
                                        ;   fan-fold, 2 a laser printer's sheets; + 16 sideways (landscape:
                                        ;   PRN_LANDSCAPE), + 32 a 24-pin head (PRN_24PIN), + 64 a laser printer (PRN_LASER) or + 96 a colour laser printer (PRN_COLOUR); −1 asks → the
                                        ;   paper (kept in /system/printer.cfg)
HOST_PRNPAGES   equ     63              ; ARG0 = the first page (from 1), ARG1 = the last (0: to the end), ARG2
                                        ;   = copies (1–99) → 0: of the printout ended next (HOST_PRNEND) the
                                        ;   printer prints those pages, that many times (its bytes cut where
                                        ;   it begins its pages, what set it before them sent first); all of
                                        ;   it once again after that. What Print's sheet asks (ROM_PRINTASK).
                                        ;   ARG2 + $100 (PRN_PREVIEW): that printout is only looked at: nothing
                                        ;   in /Printouts, its .prn in a hidden folder (HOST_PRNPRINT prints it)
HOST_PRNPRINT   equ     66              ; ARG0 = a preview's .prn (HOST_PRNPAGES with PRN_PREVIEW, HOST_PRNEND), ARG1
                                        ;   = a buffer (256) or 0 → its pages: printed after all, as any printout
                                        ;   (/Printouts), the path of its .prn there written into the buffer
HOST_DIRSTAMP   equ     67              ; ARG0 = folder → a number (0 or more) for what HOST_DIRINFO tells of it
                                        ;   now: another one when a file or folder in it is new, gone, or has
                                        ;   another name, size or time; an error if it is not there. A program
                                        ;   that shows a folder asks now and then, and reads it again when it
                                        ;   changes. ARG1 = 1: looked at anew; 0: the files' own sizes and times
                                        ;   may be up to three seconds old (quicker, in a folder with many)
HOST_DRIVEFREE  equ     68              ; ARG0 = buffer (8 bytes) → the room on the disk the drive is kept on:
                                        ;   free kilobytes.l, all of it in kilobytes.l (2 TB - 1 KB if there is
                                        ;   more). The result 0, or an error where it is not told (in a browser)
HOST_ICONREAD   equ     69              ; ARG0 = an Amiga's icon (a .info file; a disk's own is "Disk.info"),
                                        ;   ARG1 = buffer, ARG2 = the most it may be: width << 16 | height (each
                                        ;   1–128) → its picture, made smaller to fit: width.w, height.w, then
                                        ;   its pixels row by row, a long each, $AARRGGBB (A 0: see-through), in
                                        ;   the colours of the Amiga's desktop. The bytes written, or an error
HOST_COPYSTART  equ     70              ; ARG0 = path, ARG1 = the copy's path, ARG2 = buffer (16 bytes) or 0 → a
                                        ;   copy as HOST_COPY makes, begun and not yet made: what there is to
                                        ;   copy as HOST_DIRSIZE tells it (here every file). 0, or HOST_COPY's
                                        ;   errors. One at a time: one begun before and not ended is stopped.
                                        ;   ARG1 = 0: nothing is begun, only counted
HOST_COPYSTEP   equ     71              ; ARG0 = the most bytes to copy now, ARG1 = buffer (16 bytes) or 0, ARG2
                                        ;   = buffer (64 bytes) or 0 for the name of the file at hand → the copy
                                        ;   begun goes on: files done.l, files in all.l, bytes done.l, bytes in
                                        ;   all.l. 1 there is more, 0 all of it is copied, or an error (and the
                                        ;   copy is stopped). A program calls it each frame, and shows how far
HOST_COPYSTOP   equ     72              ; the copy begun is ended, and what was made of it removed
HOST_FLOPPYINFO equ     73              ; ARG0 = buffer, ARG1 = its size → what the host's real disk drive is on
                                        ;   ("Greaseweazle F1, firmware 1.6"), its length. ERR_NOT_FOUND: none is
                                        ;   plugged in; ERR_BAD_CMD: this host has none (a browser)
HOST_FLOPPYREAD equ     74              ; ARG0 = a folder for the image → 0: the disk in the real drive begins to
                                        ;   be read, in the background (a PC's of 720 KB or 1.44 MB, an Atari
                                        ;   ST's, an Amiga's). Nothing is written to the disk
HOST_FLOPPYSTEP equ     75              ; ARG0 = buffer (20 bytes), ARG1 = buffer (256 bytes) → how far it is:
                                        ;   the track at hand.l (both sides counted; 0: the disk is looked for),
                                        ;   the tracks in all.l, the sectors that could not be read.l, whose disk
                                        ;   it is.l (1 Amiga, 2 Atari ST, 3 PC), why not.l. 1: it is being read.
                                        ;   0: it is read, its image written in the folder (.adf, .st or .img,
                                        ;   named as the disk is) and its path in ARG1's buffer. ERR_FLOPPY: it
                                        ;   could not be; why: 1 no device, 2 it has no drive, 3 no disk is in
                                        ;   it, 4 a disk of no kind that is read, 5 the device gave up. A program
                                        ;   calls it each frame. Of a disk shown that is written again
                                        ;   (HOST_FLOPPYWRITE with no image): 2 when it has been read and is being
                                        ;   written, 0 when it is written and shown as it is now; why not also 8
                                        ;   another disk is in the drive, 9 some of it could not be read, 10 more
                                        ;   than it holds, 11 not a kind that is laid out again. Left half written
                                        ;   (the sectors not read are 1 then), it is not shown any more, and what
                                        ;   was to be on it is an image in Disks, its path in ARG1's buffer
HOST_FLOPPYSTOP equ     76              ; the reading or the writing is stopped (the drive's motor off)
                                        ;   ARG0 = buffer (256 bytes) or 0 → 0; of a disk shown that was being
                                        ;   written again and is left half written: 1, what was to be on it is
                                        ;   kept as an image, its path in the buffer; 2, none could be kept
HOST_FLOPPYWATCH equ    77              ; ARG0 = 1: the real drive is watched (every few seconds it is looked
                                        ;   whether a disk is in it: its motor is heard for a moment), 0: not any
                                        ;   more → 1: a disk has been put in since it was asked last, 2: the disk
                                        ;   has been taken out, 0: neither
HOST_FLOPPYWRITE equ    80              ; ARG0 = a disk's image (of 720 KB, 880 KB or 1.44 MB: a PC's, an Atari
                                        ;   ST's, an Amiga's), or 0 and ARG1 = a kind of disk + 1 (DISK_…): an
                                        ;   empty one of that kind → 0: it begins to be written to the disk in
                                        ;   the real drive, in the background, over ALL that is on that disk, each
                                        ;   track read back and checked. HOST_FLOPPYSTEP tells how far it is (0
                                        ;   when it is written; why not, in its buffer, also 6: the disk is
                                        ;   write-protected, 7: a track did not read back as it was written);
                                        ;   HOST_FLOPPYSTOP leaves the disk half written. ERR_NOT_ARCHIVE: not an
                                        ;   image that is written. ARG0 = 0 and ARG1 = 0: the real disk that is
                                        ;   shown (HOST_FLOPPYREAD with 1) is written again as its folder is now:
                                        ;   the rest of it is read, it is laid out anew as HOST_DISKSAVE lays out
                                        ;   an image, and only the tracks that differ are written (ERR_FLOPPY at
                                        ;   once: the drive has not that disk). Ask the user first
HOST_DISKNEW    equ     78              ; ARG0 = a file's path, ARG1 = the kind of disk (DISK_…) → 0: the file is
                                        ;   an empty disk of that kind, formatted as its computer does it, no
                                        ;   files on it. ERR_EXISTS: the path is taken (nothing is replaced)
DISK_PC720      equ     0               ; (a PC's of 720 KB: .img)
DISK_PC1440     equ     1               ; (a PC's of 1.44 MB: .img)
DISK_ST720      equ     2               ; (an Atari ST's of 720 KB, which a PC reads too: .st)
DISK_AMIGA      equ     3               ; (an Amiga's of 880 KB, the file system every Amiga reads: .adf)
DISK_AMIGAFFS   equ     4               ; (the same with the fast file system, Kickstart 2's and later)
DISK_KINDS      equ     5
DISK_AGAIN      equ     256             ; (added to the kind: the file is there, an empty disk just made, and is
                                        ;   made anew: an Amiga's disk is named as its file, so one renamed gets
                                        ;   its new name. ERR_EXISTS if the file is anything but an empty disk)
HOST_DISKSAVE   equ     79              ; ARG0 = the folder a disk's image was unpacked to (HOST_ARCEXTRACT with
                                        ;   flag 4: a disk going in a drive), ARG1 = 0: told; 1: the image written
                                        ;   from the folder if it has been changed, ARG2 = buffer (8 bytes) or 0
                                        ;   → 0: the folder holds what the image does (or has been written to it);
                                        ;   1: it has been changed, and can be written; 2: changed, but the image
                                        ;   is not of a kind that is written (a PC's, an Atari ST's and an Amiga's
                                        ;   plain images are: .img, .ima, .st, .adf); 3: changed, and more than
                                        ;   the disk holds (the buffer: the kilobytes it takes.l, the kilobytes
                                        ;   the disk has for files.l); 4: the image is not where it was (moved,
                                        ;   renamed or deleted: whether the folder has been changed is not known).
                                        ;   The folder of a real disk that is shown (HOST_FLOPPYREAD): only told
                                        ;   of, 0 or 1 (HOST_FLOPPYWRITE writes it)
HOST_DIRSIZE    equ     65              ; ARG0 = folder, ARG1 = buffer (16 bytes) → how much is in it, and in the
                                        ;   folders in it, of what HOST_DIRINFO tells of: files.l, folders.l,
                                        ;   bytes.l (2 GB - 1 if there are more), kilobytes.l. The result 0, or 1
                                        ;   if there is more than was counted (it stops at 200 000 of them)
HOST_POWER      equ     64              ; The machine's power button: closing its window. ARG0 = POWER_BUTTON
                                        ;   → 1 if it was pressed since this was last asked (once), else 0. A
                                        ;   program that asks each frame sees to the button itself: the window
                                        ;   then stays when it is closed, the press is its to answer, with
                                        ;   POWER_STAY (the machine stays on) or POWER_OFF (it is switched
                                        ;   off: its window closes; on the web it starts again). One that has
                                        ;   not asked for a second, or has a press unanswered, is closed at
                                        ;   once. NovaOS asks, and shows its question (Shut Down). While a
                                        ;   program sees to the button the window leaves it the keys with Cmd
                                        ;   (Ctrl): its own need Alt too. POWER_LEAVE: another program is to
                                        ;   start in its place, the button and those keys the window's again
POWER_BUTTON    equ     0
POWER_STAY      equ     1
POWER_OFF       equ     2
POWER_LEAVE     equ     3
HOST_PRNSCROLL  equ     42              ; ARG0 = how far the paper watched is pulled back (1/72 inch, from
                                        ;   the view's own), ARG1 = width << 16 | height, ARG2 = the moment
                                        ;   (ms) → as far as it went (kept within the paper)
HOST_PICREAD    equ     43              ; ARG0 = a picture of the Atari ST's or the Amiga's (DEGAS .pi1–.pi3,
                                        ;   .pc1–.pc3, NEOchrome .neo, Spectrum 512 .spu .spc, IFF .iff
                                        ;   .ilbm .lbm; GEM's .img, Calamus's .crg; a Calamus .cvg and
                                        ;   Outline Art's .ol drawn 256 on the longer side, see-through
                                        ;   round it; True Paint's .tpa, its first frame), a GIF, a TIFF
                                        ;   or a JPEG, ARG1 = a buffer, ARG2 = its size → it as a PNG (as
                                        ;   much as fits), its whole length; ERR_NOT_PICTURE if it is none.
                                        ;   ARG3, all of it optional: bit 0 = an .n68i of the picture's own
                                        ;   palette instead, if it has one of 255 colours or fewer; bit 1
                                        ;   with it = an animation's frames (a .tpa's), all of them, as the
                                        ;   .n68i's frames (those without a palette in one of 255 colours
                                        ;   chosen for them), 8,192 rows at most; the most it may be across
                                        ;   << 4 and down << 18 (0: as it is): a larger one is made
                                        ;   smaller, its shape kept, and smaller yet until it is no more
                                        ;   than the buffer holds.
                                        ;   ARG3 = 1: an .n68i of its own palette (and a CRNG block of
                                        ;   its colour cycling) if it has one, else the PNG
HOST_MAPREAD    equ     48              ; ARG0 = a map (.amosmap, the map editors' JSON; a Tiled .tmx or .tmj:
                                        ;   its first tile layer), ARG1 = a buffer, ARG2 =
                                        ;   its size → its image's length (as much of it as fits): "N68M", width.w,
                                        ;   height.w, the tile size.w (0: it says none), 0.w, the tileset's path
                                        ;   (MAP_TILESET bytes, as the map has it: from its folder; "" none), then
                                        ;   width × height words, a tile each (−1 empty); ERR_DAMAGED if it is none
HOST_MAPWRITE   equ     49              ; ARG0 = a path (.amosmap), ARG1 = an image as HOST_MAPREAD's → 0: saved
                                        ;   (what else a file there had in it kept), or an error
MAP_HEADER      equ     140             ; (the image: the cells after so many bytes …)
MAP_TILESET     equ     128             ; (… the tileset's path, at 12, at most so long)
HOST_SFXREAD    equ     51              ; ARG0 = a sound bank (the sound effect workshop's .amostrk, as TRACK SFX
                                        ;   reads it), "" a new one (a coin in it), ARG1 = a buffer, ARG2 = its
                                        ;   size → its image's length (BNK_… in nova68.i; as much as fits), or
                                        ;   ERR_NOT_SONG
HOST_SFXWRITE   equ     52              ; ARG0 = a path (.amostrk), ARG1 = a bank's image → 0: saved (an effect read
                                        ;   and not changed kept as the file had it, the rest of the song too)
HOST_SFXSOUND   equ     53              ; ARG0 = a bank's image, ARG1 = an effect (from 0), ARG2 = a buffer, ARG3 =
                                        ;   its size → it played once at C-4, as TRACK SFX plays it, as an
                                        ;   .n68s's length (ROM_MUSICPLAY plays it)
HOST_SFXMAKE    equ     54              ; ARG0 = an effect (EFX_SIZE), ARG1 = EFXK_…, ARG2 = a seed → 0: new numbers
                                        ;   in it, as the editor's workshop makes them: an effect of the kind, or
                                        ;   (EFXK_MUTATE) its own changed a little
HOST_SFXCURVE   equ     55              ; ARG0 = an effect (EFX_SIZE), ARG1 = a buffer, ARG2 = width | height << 16,
                                        ;   ARG3 = colours, a byte each from the lowest: the background, the
                                        ;   volume, the pitch, C-4's line → its length in ms; drawn in the buffer
                                        ;   a byte a pixel, as the editor's workshop draws it: its volume the shape
                                        ;   at the bottom, its pitch the line, C-4 (the note played) dotted
HOST_SFXINST    equ     56              ; ARG0 = a path (.amosinst), ARG1 = a bank's image, ARG2 = an effect (from
                                        ;   0) → 0: saved as an instrument the tracker loads
HOST_ALIGNASM   equ     57              ; ARG0 = assembler (UTF-8), ARG1 = its length, ARG2 = a buffer, ARG3 =
                                        ;   its room → its whole length: it put in Devpac's columns there (as much
                                        ;   as fits), as the editor's Align Columns puts it: labels at the start,
                                        ;   instructions at 8, operands at 16, comments where most are
HOST_TRACKMAKE  equ     58              ; ARG0 = an image (TRK_SIZE of room), ARG1 = a 303's line or a drum
                                        ;   groove (a block of TMB_SIZE bytes, TMB_… in nova68.i), ARG2 = what
                                        ;   to do with it (TMK_…), ARG3 = its value → what that gives, or an
                                        ;   error: made by chance, a ready-made one taken, put in the image's
                                        ;   pattern, kept on the drive
HOST_DOCREAD    equ     61              ; ARG0 = a Calamus document of the Atari ST's (.cdk), ARG1 = a buffer,
                                        ;   ARG2 = its size → it as a .folio (as much as fits), its whole
                                        ;   length: its pages, frames, texts, lines, rectangles and vector
                                        ;   pictures; ERR_NOT_DOCUMENT if it is none.
HOST_FONTREAD   equ     62              ; ARG0 = a Calamus font of the Atari ST's (.cfn: outlines), ARG1 = a
                                        ;   buffer, ARG2 = its size, ARG3 = its letters' rows (6 to 32; 0: 16)
                                        ;   → it as an .n68f (as much as fits): its length, and << 16 how many
                                        ;   letters were wider than 16 pixels and were narrowed to them;
                                        ;   ERR_NOT_FONT if it is none. The letters it has of Latin-1's, 32 on.
                                        ;   ARG3 = FONT_OUTLINE: as an outline font instead (an .n68o, Folio's:
                                        ;   drawn at any size) → its length; FONT_OUTLINEBOLD: so the bold font
                                        ;   that goes with it by Calamus's names (TIME__50: TIME_100), if it is
                                        ;   beside it (ERR_NOT_FOUND: none)
HOST_PACK       equ     60              ; ARG0 = a program on the drive (.n68) → it packed beside it as
                                        ;   name-packed.n68 (an unpacker in front of it squeezed): its size;
                                        ;   0 if it would not get smaller (nothing written), or an error
HOST_SAY        equ     59              ; ARG0 = a speech block (SPK_SIZE), ARG1 = a buffer, ARG2 = its size →
                                        ;   the speech's length in frames: the block's English words (phonemes
                                        ;   in brackets: "[HH EH L OW]") spoken into the buffer as a sound,
                                        ;   [frames.l][rate.l][16-bit samples], as many frames as fit
SPK_TEXT        equ     0               ; L  the words (UTF-8)
SPK_LENGTH      equ     4               ; L  their length in bytes
SPK_PITCH       equ     8               ; L  16.16 Hz, 0: 110
SPK_SPEED       equ     12              ; L  16.16, 0: 1 (above: faster)
SPK_THROAT      equ     16              ; L  16.16, 0: 1 (above: a smaller throat, a child's or a woman's)
SPK_MELODY      equ     20              ; L  16.16, 0: 1, below 0: none (a robot's flat voice)
SPK_VOICE       equ     24              ; L  0: the voice of the 1980s; SPK_ELEANOR: a modern one, whose
                                        ;   only setting is its speed. She is fetched the first time (a
                                        ;   second, perhaps): asked with SPK_LENGTH 0 it is done meanwhile.
                                        ;   Where there is none (in a browser) the old voice speaks
SPK_ELEANOR     equ     1
SPK_SIZE        equ     32
HOST_APPRELOAD  equ     50              ; ARG0 = a buffer, ARG1 = its size → 0, or the length of the path
                                        ;   of an app the host asks to be opened again, rebuilt (the
                                        ;   editor's Run), put in the buffer: NovaOS asks each frame
HOST_BUILDINFO  equ     47              ; ARG0 = a buffer, ARG1 = its size → the length of what is in it: the
                                        ;   host's build, "Nova 68 0.7.0 (5544f5e)" (its release, the commit
                                        ;   it was built from), UTF-8, ending with 0
HOST_NETSIZE    equ     46              ; ARG0 = a connection's handle, ARG1 = columns, ARG2 = rows → 0: the
                                        ;   terminal's new size told the other end (an ssh:// session's)
HOST_NETPUT     equ     45              ; ARG0 = an FTP folder's address (NET_URL bytes), ARG1 = a buffer,
                                        ;   ARG2 = its size, ARG3 = a file on the drive → 1: sent while the
                                        ;   program goes on (HOST_NETDONE: the folder's page after it, the
                                        ;   file named at its top, or what went wrong), or ERR_NO_NET
HOST_NETSTATE   equ     44              ; ARG0 = a connection's handle (HOST_OPEN of tcp://host:port,
                                        ;   tls://host:port or link://name, the link cable to the other
                                        ;   machine that opens the same name; link://name?4 a room for four;
                                        ;   link://server/name over the internet) → its state << 24 | the bytes that have come and
                                        ;   are not read: NET_CONNECTING, NET_OPEN, NET_CLOSED (the other end
                                        ;   closed it; what it sent can still be read); an error if it failed
NET_CONNECTING  equ     0               ; (HOST_NETSTATE's top byte: still being made)
NET_OPEN        equ     1               ; (made: READ gives what has come, 0 if nothing has)
NET_CLOSED      equ     2               ; (closed at the other end: READ gives ERR_CLOSED once all is read)
NET_ANYCERT     equ     1               ; (HOST_OPEN's mode for tls://: any certificate trusted, as Gemini's)
FONT_OUTLINE    equ     256             ; (HOST_FONTREAD's ARG3: the font as outlines, an .n68o)
FONT_OUTLINEBOLD equ    257             ; (… the bold font beside it, so)
PRN_LANDSCAPE   equ     16              ; (HOST_PRNPAPER: its pages turned, landscape)
PRN_24PIN       equ     32              ; (HOST_PRNPAPER: a 24-pin head, letter quality; else 9 pins)
PRN_LASER       equ     64              ; (HOST_PRNPAPER: a laser printer, 300 dots an inch, on sheets. ESC * 30 n1 n2 is
                                        ;   its own graphics, 300 columns an inch, a byte's 8 rows 1/300 inch apart;
                                        ;   ESC + n the paper on n/300 inch)
PRN_COLOUR      equ     96              ; (HOST_PRNPAPER: a colour laser printer, PRN_LASER and PRN_24PIN together: a laser
                                        ;   printer with four toners. What is sent in an ink, ESC r n, is that toner, whole
                                        ;   dots of it: 0 black, 1 magenta, 2 cyan, 4 yellow; ESC < takes the sheet back to
                                        ;   its top, for the next toner over what is on it. A program that tests PRN_LASER's
                                        ;   bit prints on it as on a laser printer.)
PRN_PREVIEW     equ     $100            ; (HOST_PRNPAGES, with the copies: the printout is only to be looked at)
PRN_SOUND       equ     (64+(8192*4))
ARC_ENTRY       equ     128             ; an entry: size.l (−1 a folder), time.l (as DIRINFO's), packed.l,
ARC_SIZE        equ     0               ;   0.l, its path from 16 (UTF-8, "/" between its folders)
ARC_TIME        equ     4
ARC_PACKED      equ     8
ARC_NAME        equ     16

ERR_NOT_FOUND   equ     -1
ERR_BAD_HANDLE  equ     -2
ERR_ACCESS      equ     -3
ERR_TOO_MANY    equ     -4
ERR_IO          equ     -5
ERR_BAD_ARG     equ     -6
ERR_NO_DRIVE    equ     -7
ERR_BAD_CMD     equ     -8
ERR_EXISTS      equ     -9              ; MKDIR, RENAME, COPY: the new path is taken
ERR_BUILD       equ     -10             ; HOST_BUILT: the source has errors
ERR_NOT_SAME    equ     -11             ; HOST_TRACKSONG in place: the song there is laid out otherwise
ERR_NO_NET      equ     -12             ; HOST_NETGET, OPEN of tcp://: no net to reach from here (a web page without the relay)
ERR_CLOSED      equ     -13             ; HOST_READ, WRITE: the connection is closed at the other end, all read
ERR_NOT_PROGRAM equ     -20             ; from the ROM: not a runnable .n68 program
ERR_TOO_BIG     equ     -21             ; from the ROM: the program does not fit in RAM
ERR_NOT_SONG    equ     -22             ; from the ROM, and HOST_SONG: not a song that can be played
ERR_NOT_ARCHIVE equ     -23             ; HOST_ARCLIST, ARCEXTRACT: not an archive that can be read
ERR_DAMAGED     equ     -24             ; HOST_ARCEXTRACT: damaged, or packed in a way that cannot be read
ERR_NOT_PICTURE equ     -25             ; HOST_PICREAD: not one of the old computers' pictures
ERR_NOT_DOCUMENT equ    -26             ; HOST_DOCREAD: not a Calamus document
ERR_NOT_FONT    equ     -27             ; HOST_FONTREAD: not a Calamus font
ERR_FLOPPY      equ     -29             ; HOST_FLOPPYSTEP: the real disk could not be read (why: in its buffer)
ERR_FULL        equ     -28             ; HOST_ARCEXTRACT: a CD's or a hard disk's image holds more than the drive has room for
