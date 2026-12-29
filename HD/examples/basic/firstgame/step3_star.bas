; Your first game, step 3: a star falls

CONST ShipSpeed = 2.5

SCREEN 320, 180
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

IMAGE LOAD 2, "star_W16_H16_B4.png"
SPRITE 10, 0, 0, 2
SPRITE HANDLE 10, 8, 8
StarX = 100 : StarY = -16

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

  StarY = StarY + 1.2
  IF StarY > 196 THEN StarX = 12 + RND(296) : StarY = -16
  SPRITE POS 10, StarX, StarY
  SPRITE FRAME 10, (T / 6) MOD 4
LOOP
