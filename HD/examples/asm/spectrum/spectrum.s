; Spectrum 512: thousands of colours from a 16-colour screen, the Atari ST trick.
;
; The screen is 320 × 180 in four bitplanes: 16 colours. But the CPU follows the beam down
; the picture and gives every 32-pixel segment of every line its own 16 colours, so the
; picture (a ray-traced scene made by make_picture.py) shows over 13,000 colours.
;
; The timing is made easy with a fifth plane, the same on every line: 0 in the even segments,
; 1 in the odd. So even segments show colours 0–15 (bank 0) and odd ones 16–31 (bank 1), and
; while one bank is on the screen the CPU fills the other for the next segment. It has a
; whole segment's time to do it in (about 930 cycles), not one exact moment.
;
; As on the ST the CPU does nothing else: it is busy the whole frame.
; Space or the left mouse button: the same picture with 16 colours, and back.
;
; Build:  rmac -p -m68040 -i../../../../sdk -o spectrum.n68 spectrum.s

        include "nova68.i"

LINES           equ     180
SEG_W           equ     32                      ; pixels a segment
SEGMENTS        equ     320/SEG_W               ; segments a line
PLANE           equ     (320/8)*LINES           ; bytes a plane

        text
start:  lea     VID,a5
        bsr     make_banks
        clr.w   VID_MODE(a5)                    ; 320 × 180
        clr.l   VID_PLANESTEP(a5)               ; the picture's planes after each other …
        move.l  #banks,VID_PLANEADDR+(4*4)(a5)  ; … and the fifth plane on its own
        move.w  #VID_CTRL_BITMAP|VID_CTRL_PLANES,VID_CTRL(a5)

spectrum:
        rom     ROM_WAITVBL                     ; the beam at the top
        move.l  #picture,VID_BITMAP(a5)
        move.w  #5,VID_PLANES(a5)
        lea     palettes,a0                     ; the first segment's colours into bank 0
        lea     VID_PALETTE(a5),a1              ; (from then on the frame's last write does it)
        moveq   #16-1,d0
.first: move.l  (a0)+,(a1)+
        dbf     d0,.first
.frame: bsr     chase                           ; the whole frame
        bsr     pressed
        bne.s   plain
        rom     ROM_WAITVBL
        bra.s   .frame

plain:  rom     ROM_WAITVBL                     ; the picture in 16 colours
        move.l  #plain_picture,VID_BITMAP(a5)
        move.w  #4,VID_PLANES(a5)
        lea     plain_picture+(PLANE*4),a0
        lea     VID_PALETTE(a5),a1
        moveq   #16-1,d0
.pal:   move.l  (a0)+,(a1)+
        dbf     d0,.pal
.frame: rom     ROM_WAITVBL
        bsr     pressed
        beq.s   .frame
        bra.s   spectrum

; The frame: as the beam gets to each segment, the colours of the next segment go into the
; bank that is not on the screen (the one the segment before showed)
chase:  lea     palettes+64,a0                  ; segment 1 is the first to fill
        moveq   #0,d1                           ; where to wait for: line << 16 | x
        move.w  #LINES-1,d7
.line:  moveq   #(SEGMENTS/2)-1,d6
.pair:
.wait1: cmp.l   VID_BEAM(a5),d1                 ; VID_BEAM and VID_BEAM_X as one long
        bhi.s   .wait1
        movem.l (a0)+,d0/d2-d5/a2-a4            ; an even segment shows: fill bank 1
        movem.l d0/d2-d5/a2-a4,VID_PALETTE+64(a5)
        movem.l (a0)+,d0/d2-d5/a2-a4
        movem.l d0/d2-d5/a2-a4,VID_PALETTE+96(a5)
        add.w   #SEG_W,d1
.wait2: cmp.l   VID_BEAM(a5),d1
        bhi.s   .wait2
        cmpa.l  #palettes_end,a0
        bne.s   .bank0
        lea     palettes,a0                     ; the frame's last: the next frame's first
.bank0: movem.l (a0)+,d0/d2-d5/a2-a4            ; an odd segment shows: fill bank 0
        movem.l d0/d2-d5/a2-a4,VID_PALETTE(a5)
        movem.l (a0)+,d0/d2-d5/a2-a4
        movem.l d0/d2-d5/a2-a4,VID_PALETTE+32(a5)
        add.w   #SEG_W,d1
        dbf     d6,.pair
        add.l   #$10000-320,d1                  ; the next line's start
        dbf     d7,.line
        rts

; The fifth plane: four bytes of 0 and four of $FF, along every line
make_banks:
        lea     banks,a0
        moveq   #-1,d1
        move.w  #(PLANE/8)-1,d0
.fill:  clr.l   (a0)+
        move.l  d1,(a0)+
        dbf     d0,.fill
        rts

; Z clear when Space or the left mouse button has just been pressed
pressed:
        moveq   #0,d0
        btst    #4,INP+INP_KEYS+5               ; Space ($2C)
        beq.s   .key
        moveq   #1,d0
.key:   btst    #0,INP+INP_MOUSE_BTN+1          ; the left button
        beq.s   .mouse
        moveq   #1,d0
.mouse: move.b  held,d1
        move.b  d0,held
        not.b   d1
        and.b   d1,d0                           ; held now, not before
        rts

        data
        even
picture:        incbin  "spectrum.dat"          ; four planes, then a palette a segment
palettes        equ     picture+(PLANE*4)
palettes_end:
plain_picture:  incbin  "plain.dat"             ; four planes, then 16 colours

        bss
        even
held:   ds.w    1
banks:  ds.b    PLANE
