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
