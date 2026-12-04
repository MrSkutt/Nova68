; Nova 68 – hårdvaruregister och minneskarta.
; Se docs/registers.md och docs/rom.md.

; --- Minneskarta ------------------------------------------------------------

RAM_SIZE        equ     128*1024*1024
ROM_BASE        equ     $F0000000

; --- Systemregister ($FF00 0000) --------------------------------------------

SYS             equ     $FF000000
SYS_ID          equ     $00             ; L  R    "N68" + version
SYS_IRQ_PENDING equ     $10             ; L  R/W1C
SYS_IRQ_ENABLE  equ     $14             ; L  RW
SYS_FRAME_COUNT equ     $18             ; L  R
SYS_TIMER_CTRL  equ     $20             ; L  RW   TIMER_RUN | TIMER_SYNC
SYS_TIMER_PERIOD equ    $24             ; L  RW   period i ljudsampel, 16.16
SYS_TIMER_TICKS equ     $28             ; L  R    tick sedan timern startade
SYS_TIMER_TEMPO equ     $2C             ; L  RW   ProTracker-tempo: perioden blir takt / (tempo · 0,4)

TIMER_RUN       equ     1               ; timern går (0 → 1 startar om räknaren)
TIMER_SYNC      equ     2               ; ljudet väntar på tickens sampel tills avbrottet kvitteras
TIMER_NOW       equ     4               ; vid start: första ticket direkt, inte efter en period

IRQ_VBLANK      equ     6               ; avbrottsnivå för vertikal blank
IRQ_TIMER       equ     5               ; avbrottsnivå för timern

; --- Video ($FF01 0000) -----------------------------------------------------

VID             equ     $FF010000
VID_MODE        equ     $00             ; W  RW   läge 0–3
VID_CTRL        equ     $02             ; W  RW   bit 0 = bitmapplagret på
VID_BITMAP      equ     $04             ; L  RW   framebufferns adress
VID_WIDTH       equ     $08             ; W  R
VID_HEIGHT      equ     $0A             ; W  R
VID_BACKDROP    equ     $0C             ; L  RW   $00RRGGBB
VID_COPPER      equ     $10             ; L  RW   radlistans adress
VID_PALETTE     equ     $1000           ; 256 × L $AARRGGBB

VID_CTRL_BITMAP equ     1
VID_CTRL_COPPER equ     2               ; radlistan på

; Radlistan: poster à 8 byte i RAM, i radordning: W rad, W register, L värde.
; Posten utförs innan raden ritas. Raden COP_END avslutar listan.
COP_END         equ     $FFFF
COP_WORD        equ     $4000           ; i registerordet: skriv värdet som word

; Tile-lager n på VID + VID_TILE + n · VID_TILE_SIZE
VID_TILE        equ     $100
VID_TILE_SIZE   equ     $20
TL_CTRL         equ     $00             ; W  TL_ON | TL_16
TL_MAPW         equ     $02             ; W  kartans bredd i tiles, 1–256
TL_MAPH         equ     $04             ; W  kartans höjd i tiles, 1–256
TL_MAP          equ     $08             ; L  kartan: ett word per tile
TL_TILES        equ     $0C             ; L  tilegrafiken, 8 bitar per pixel
TL_SCROLLX      equ     $10             ; L  pixlar, med tecken
TL_SCROLLY      equ     $14             ; L

TL_ON           equ     1
TL_16           equ     2               ; tiles 16 × 16 (annars 8 × 8)
MAP_FLIPX       equ     $1000           ; i kartposten: tile 0–4095 i bit 0–11
MAP_FLIPY       equ     $2000

; Sprite n på VID + VID_SPRITE + n · VID_SPRITE_SIZE
VID_SPRITE      equ     $2000
VID_SPRITE_SIZE equ     $20
VID_SPRITES     equ     256
SPR_CTRL        equ     $00             ; W  SPR_ON | SPR_FLIPX | SPR_FLIPY | prioritet << 4
SPR_ALPHA       equ     $02             ; W  genomskinlighet, 0 = ogenomskinlig – 255
SPR_X           equ     $04             ; L  vänsterkant, pixlar 16.16
SPR_Y           equ     $08             ; L  överkant, pixlar 16.16
SPR_IMAGE       equ     $0C             ; L  bilden, 8 bitar per pixel, rad för rad
SPR_W           equ     $10             ; W  1–64
SPR_H           equ     $12             ; W  1–64
SPR_SCALEX      equ     $14             ; L  16.16, 0 = 1,0
SPR_SCALEY      equ     $18             ; L  16.16, 0 = 1,0
SPR_ANGLE       equ     $1C             ; W  medurs, 65536 = ett varv

SPR_ON          equ     1
SPR_FLIPX       equ     2
SPR_FLIPY       equ     4
SPR_PRIO        equ     4               ; prioritet 0–3 i bit 4–5: SPR_ON|(3<<SPR_PRIO)

; --- Ljud ($FF03 0000) ------------------------------------------------------
; 32 röster à $100 byte. Alla register är långord. Bråkvärden är 16.16 fixtal
; med tecken: skriv t.ex. #60<<16 för ton 60 eller #50<<16 för 50 %.

AUD             equ     $FF030000
AUD_VOICE       equ     $100            ; avstånd mellan rösterna
AUD_VOICES      equ     32

AUD_CMD         equ     $00             ; W: kommando, R: status (bit 0 = låter)
AUD_PITCH       equ     $04             ; halvtoner, A4 = 69
AUD_VOLUME      equ     $08             ; procent
AUD_PAN         equ     $0C             ; procent, -100 vänster – 100 höger
AUD_WAVE        equ     $10             ; WAVE_* (heltal)
AUD_OSC2        equ     $14             ; bit 0–7 WAVE_* + 1 (0 = av), bit 8–9 OSC2_*
AUD_OSC2_PITCH  equ     $18             ; cent från tonen
AUD_OSC2_MIX    equ     $1C             ; procent
AUD_PULSEWIDTH  equ     $20             ; procent
AUD_PWM_DEPTH   equ     $24             ; procent
AUD_PWM_RATE    equ     $28             ; Hz
AUD_ATTACK      equ     $2C             ; ms
AUD_DECAY       equ     $30             ; ms
AUD_SUSTAIN     equ     $34             ; procent
AUD_RELEASE     equ     $38             ; ms
AUD_FILTER      equ     $3C             ; FILTER_*, bit 8 = LED-filtret
AUD_CUTOFF      equ     $40             ; Hz
AUD_RESONANCE   equ     $44             ; procent
AUD_FENV_DEPTH  equ     $48             ; Hz
AUD_FENV_ATTACK equ     $4C             ; ms
AUD_FENV_DECAY  equ     $50             ; ms
AUD_VIB_DEPTH   equ     $54             ; cent
AUD_VIB_RATE    equ     $58             ; Hz
AUD_MOD_SOURCE  equ     $5C             ; bit 0–7 ringkälla + 1, bit 8–15 synkkälla + 1 (heltal)
AUD_ECHO_TIME   equ     $60             ; ms
AUD_ECHO_FB     equ     $64             ; procent
AUD_ECHO_MIX    equ     $68             ; procent
AUD_SMP_ADDR    equ     $6C             ; adress (heltal)
AUD_SMP_LENGTH  equ     $70             ; ramar (heltal)
AUD_LOOP_START  equ     $74             ; ram (heltal)
AUD_LOOP_END    equ     $78             ; ram (heltal), <= start = ingen loop
AUD_SMP_RATE    equ     $7C             ; Hz (heltal)
AUD_SMP_NOTE    equ     $80             ; ton där samplingen spelas i sin takt
AUD_SMP_FORMAT  equ     $84             ; 0 oscillator, 1 = 8 bitar, 2 = 16 bitar (heltal)
AUD_SMP_POS     equ     $88             ; ramar (heltal)
AUD_LFO1        equ     $90             ; bit 0–7 LFO_*, bit 8–15 LFOT_*, bit 16 = starta om (heltal)
AUD_LFO1_RATE   equ     $94             ; Hz
AUD_LFO1_DEPTH  equ     $98             ; cent (tonhöjd), halvtoner (cutoff), annars procent
AUD_LFO1_DELAY  equ     $9C             ; ms
AUD_LFO2        equ     $A0
AUD_LFO2_RATE   equ     $A4
AUD_LFO2_DEPTH  equ     $A8
AUD_LFO2_DELAY  equ     $AC

AUD_GLOBAL      equ     $2000
AUD_RATE        equ     $00             ; R: samplingsfrekvens, Hz (heltal)
AUD_MASTER      equ     $04             ; procent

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

; --- Undantagsvektorer (VBR = 0) --------------------------------------------

VEC_SPURIOUS    equ     24*4            ; $60
VEC_LEVEL5      equ     29*4            ; $74  timer
VEC_LEVEL6      equ     30*4            ; $78  vblank
VEC_TRAP0       equ     32*4            ; $80
VEC_TRAP1       equ     33*4            ; $84  system-ROM:ens API

; --- Fil- och värd-gränssnittet ($FF05 0000) --------------------------------

HOST            equ     $FF050000
HOST_CMD        equ     $00             ; L  W    skriv kommandot för att köra det
HOST_ARG0       equ     $04             ; L  RW
HOST_ARG1       equ     $08             ; L  RW
HOST_ARG2       equ     $0C             ; L  RW
HOST_RESULT     equ     $10             ; L  R    svar, negativt = fel

HOST_OPEN       equ     1               ; ARG0 = sökväg, ARG1 = läge → handtag
HOST_CLOSE      equ     2               ; ARG0 = handtag
HOST_READ       equ     3               ; ARG0 = handtag, ARG1 = buffert, ARG2 = längd → antal byte
HOST_WRITE      equ     4               ; ARG0 = handtag, ARG1 = buffert, ARG2 = längd → antal byte
HOST_SEEK       equ     5               ; ARG0 = handtag, ARG1 = position, ARG2 = varifrån → position
HOST_BOOTPATH   equ     6               ; ARG0 = buffert, ARG1 = storlek → längd, 0 = inget

ERR_NOT_FOUND   equ     -1
ERR_BAD_HANDLE  equ     -2
ERR_ACCESS      equ     -3
ERR_TOO_MANY    equ     -4
ERR_IO          equ     -5
ERR_BAD_ARG     equ     -6
ERR_NO_DRIVE    equ     -7
ERR_BAD_CMD     equ     -8
ERR_NOT_PROGRAM equ     -20             ; från ROM:en: inte ett körbart .n68-program
ERR_TOO_BIG     equ     -21             ; från ROM:en: programmet ryms inte i RAM
ERR_NOT_SONG    equ     -22             ; från ROM:en: inte en .n68s-låt
