; Bobs: pictures the blitter draws into the screen itself. At WAIT VBL each bob is drawn,
; and what was under it is put back before the next frame, so they move over a drawn
; picture without wiping it out. GET IMAGE makes a picture from the screen, and PASTE
; IMAGE stamps one for good.

; A ball drawn on the empty screen (colour 0 is see-through) with ELLIPSE, taken into image bank 2 with GET IMAGE
PALETTE 62, $FFD040 : PALETTE 63, $FFF0B0
INKG 62 : CIRCLEF 16, 16, 15
INKG 63 : CIRCLEF 11, 10, 5
GET IMAGE 2, 0, 0, 32, 32
CLSG

; A background to move over: stripes and a checkerboard
FOR I = 0 TO 15
  PALETTE 40 + I, (20 + I * 6) * $10000 + (10 + I * 3) * $100 + 60 + I * 8
NEXT
FOR Y = 0 TO 359
  INKG 40 + ((Y / 8) MOD 16) : LINE 0, Y, 639, Y
NEXT
PALETTE 60, $203048 : PALETTE 61, $304868
FOR Y = 0 TO 4
  FOR X = 0 TO 9
    INKG 60 + ((X + Y) MOD 2) : BAR 120 + X * 40, 80 + Y * 40, 159 + X * 40, 119 + Y * 40
  NEXT
NEXT

IMAGE LOAD 1, "pictures/planet.png"
IMAGE LOAD 3, "pictures/star.png"

; Stamps that stay
FOR I = 0 TO 7
  PASTE IMAGE 40 + I * 76, 310, 3
NEXT

INK 15 : PAPER 40 : LOCATE 1, 1 : PRINT "24 bobs over a drawn picture"
DO
  WAIT VBL
  INC T
  FOR I = 0 TO 19
    A = T * 1.5 + I * 18
    BOB I, 304 + COS(A) * (200 + I * 4), 164 + SIN(A * 1.3) * 120, 2
  NEXT
  BOB 20, 290 + SIN(T) * 240, 140, 1
  FOR I = 21 TO 23
    BOB I, ((T * (I - 19) + I * 150) MOD 680) - 20, 40 + (I - 21) * 100, 3
  NEXT
LOOP
