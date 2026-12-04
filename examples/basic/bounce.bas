; Double buffering: everything is drawn again every frame in a hidden screen, and
; WAIT VBL shows it, so nothing flickers. In 320 × 180, as on the old home computers.

SCREEN 320, 180
DOUBLE BUFFER

CONST Balls = 30
DIM X(Balls), Y(Balls), VX(Balls), VY(Balls), C%(Balls)
FOR I = 0 TO Balls
  X(I) = RND(290) + 15 : Y(I) = RND(90) + 10
  VX(I) = RND(3) - 1.5 : VY(I) = 0
  C%(I) = 1 + I MOD 14
NEXT

; A sky in colours 100–131
FOR I = 0 TO 31
  PALETTE 100 + I, (10 + I * 2) * $10000 + (20 + I * 3) * $100 + 60 + I * 4
NEXT

DO
  ; The background, from scratch every frame
  FOR Y = 0 TO 163 STEP 6
    INKG 100 + Y / 6 : BAR 0, Y, 319, Y + 5
  NEXT
  INKG 2 : BAR 0, 170, 319, 179

  FOR I = 0 TO Balls
    VY(I) = VY(I) + 0.15
    X(I) = X(I) + VX(I) : Y(I) = Y(I) + VY(I)
    IF Y(I) > 164 THEN
      Y(I) = 164 : VY(I) = -VY(I) * 0.85
      IF ABS(VY(I)) < 1.5 THEN VY(I) = -4 - RND(2)
    END IF
    IF X(I) < 6 OR X(I) > 313 THEN VX(I) = -VX(I)
    INKG 0 : CIRCLEF X(I) + 2, 170, 5, 1
    INKG C%(I) : CIRCLEF X(I), Y(I), 6
    INKG 15 : PLOT X(I) - 2, Y(I) - 2
  NEXT

  INK 15 : PAPER 100 : LOCATE 1, 1 : PRINT "DOUBLE BUFFER  frame "; Frames
  INC Frames
  WAIT VBL
LOOP
