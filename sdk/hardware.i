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

IRQ_VBLANK      equ     6               ; avbrottsnivå för vertikal blank

; --- Video ($FF01 0000) -----------------------------------------------------

VID             equ     $FF010000
VID_MODE        equ     $00             ; W  RW   läge 0–3
VID_CTRL        equ     $02             ; W  RW   bit 0 = bitmapplagret på
VID_BITMAP      equ     $04             ; L  RW   framebufferns adress
VID_WIDTH       equ     $08             ; W  R
VID_HEIGHT      equ     $0A             ; W  R
VID_BACKDROP    equ     $0C             ; L  RW   $00RRGGBB
VID_PALETTE     equ     $1000           ; 256 × L $AARRGGBB

VID_CTRL_BITMAP equ     1

; --- Undantagsvektorer (VBR = 0) --------------------------------------------

VEC_SPURIOUS    equ     24*4            ; $60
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
