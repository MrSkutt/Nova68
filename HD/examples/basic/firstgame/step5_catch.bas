; Your first game, step 5: a star caught gives points

CONST ShipSpeed = 2.5
CONST StarCount = 4
CONST StarPoints = 10

SCREEN 320, 180
DOUBLE BUFFER
PALETTE 1, $0A0C22                  ; the night sky
PALETTE 4, $FFFFFF                  ; white
PAPER 1

SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

IMAGE LOAD 2, "star_W16_H16_B4.png"
DIM StarX(StarCount), StarY(StarCount), StarV(StarCount)
FOR I = 1 TO StarCount
  SPRITE 10 + I, 0, 0, 2
  SPRITE HANDLE 10 + I, 8, 8
  SPRITE GROUP 10 + I, "stars"
  GOSUB NewStar
NEXT

X = 160 : Y = 150
DO
  WAIT VBL
  INC T
  CLSG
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

  Caught = HITGROUP(1, "stars")
  IF Caught > 0 THEN
    Score = Score + StarPoints
    PLAY COIN
    I = Caught - 10
    GOSUB NewStar
  END IF

  INKG 4
  TEXT 4, 4, "SCORE " & Score
LOOP

; Star I: somewhere above the screen, to fall in
NewStar:
  StarX(I) = 12 + RND(296)
  StarY(I) = -16 - RND(120)
  StarV(I) = 0.8 + RND(60) / 100
  RETURN
