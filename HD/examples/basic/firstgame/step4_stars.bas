; Your first game, step 4: many stars, each at a speed of its own

CONST ShipSpeed = 2.5
CONST StarCount = 4

SCREEN 320, 180
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

IMAGE LOAD 2, "star_W16_H16_B4.png"
DIM StarX(StarCount), StarY(StarCount), StarV(StarCount)
FOR I = 1 TO StarCount
  SPRITE 10 + I, 0, 0, 2
  SPRITE HANDLE 10 + I, 8, 8
  GOSUB NewStar
NEXT

X = 160 : Y = 150
DO
  WAIT VBL
  INC T
  IF KEYSTATE("Left") THEN X = X - ShipSpeed
  IF KEYSTATE("Right") THEN X = X + ShipSpeed
  IF KEYSTATE("Up") THEN Y = Y - ShipSpeed
  IF KEYSTATE("Down") THEN Y = Y + ShipSpeed
  X = MAX(8, MIN(312, X))
  Y = MAX(24, MIN(172, Y))
  SPRITE POS 1, X, Y
  SPRITE FRAME 1, (T / 4) MOD 2

  FOR I = 1 TO StarCount
    StarY(I) = StarY(I) + StarV(I)
    IF StarY(I) > 196 THEN GOSUB NewStar
    SPRITE POS 10 + I, StarX(I), StarY(I)
    SPRITE FRAME 10 + I, (T / 6 + I) MOD 4
  NEXT
LOOP

; Star I: somewhere above the screen, to fall in
NewStar:
  StarX(I) = 12 + RND(296)
  StarY(I) = -16 - RND(120)
  StarV(I) = 0.8 + RND(60) / 100
  RETURN
