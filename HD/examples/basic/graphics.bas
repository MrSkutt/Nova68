; Drawing: the drawing commands of AMOS Like Basic on Nova 68's 640 × 360 screen.
; Colours are palette numbers: 0–15 are the text colours, and PALETTE sets your own.

; A sky from dark blue to orange, in colours 100–163, drawn one line at a time
FOR I = 0 TO 63
  PALETTE 100 + I, (I * 4) * $10000 + (I * 2) * $100 + 80 - I
NEXT
FOR Y = 0 TO 359
  INKG 100 + Y * 64 / 360
  LINE 0, Y, 639, Y
NEXT

; The sun with rings, and the ground
PALETTE 200, $FFE080 : PALETTE 201, $FFB040 : PALETTE 202, $203018 : PALETTE 203, $40602C
INKG 201 : CIRCLEF 470, 250, 70
INKG 200 : CIRCLEF 470, 250, 60
INKG 201 : ELLIPSE 470, 250, 110, 30
ELLIPSE 470, 250, 140, 40
INKG 202 : BAR 0, 280, 639, 359
INKG 203
FOR X = 0 TO 639 STEP 4
  LINE X, 280, X + 2, 276 - (X MOD 24) / 3
NEXT

; A house: a bar for the walls, lines for the roof, a box around it
PALETTE 204, $C04030 : PALETTE 205, $E8D8B0
INKG 205 : BAR 80, 200, 220, 300
INKG 204
FOR Y = 140 TO 200
  LINE 150 - (Y - 140) * 4 / 3, Y, 150 + (Y - 140) * 4 / 3, Y
NEXT
INKG 15 : BOX 80, 200, 220, 300
LINE 70, 200, 150, 140 : LINE 150, 140, 230, 200 : LINE 70, 200, 230, 200
INKG 3 : BAR 135, 250, 165, 299
INKG 14 : BAR 100, 220, 125, 240 : BAR 175, 220, 200, 240

; A pond: an ellipse on the ground, filled with FILL
PALETTE 206, $3070C0
INKG 15 : ELLIPSE 300, 320, 60, 18
INKG 206 : FILL 300, 320

; Rays from a point, and some stars
INKG 200
FOR A = 0 TO 359 STEP 15
  LINE 560, 60, 560 + COS(A) * 40, 60 + SIN(A) * 40
NEXT
INKG 15
FOR I = 1 TO 60
  PLOT RND(640), RND(120)
NEXT

INKG 15 : TEXT 8, 8, "Nova 68 Basic: PLOT LINE BOX BAR CIRCLE CIRCLEF ELLIPSE FILL TEXT"
INKG 0 : TEXT 8, 330, "The pond was filled with FILL."
TEXT 8, 342, "Drawn in " & MILLIS() & " ms."
