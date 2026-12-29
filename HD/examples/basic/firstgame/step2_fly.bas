; Your first game, step 2: the ship is flown with the arrows

CONST ShipSpeed = 2.5

SCREEN 320, 180
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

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
LOOP
