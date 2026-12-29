; Your first game, step 6: rocks to keep away from, and three ships

CONST ShipSpeed = 2.5
CONST StarCount = 4
CONST StarPoints = 10
CONST RockCount = 4
CONST StartLives = 3

SCREEN 320, 180
DOUBLE BUFFER
PALETTE 1, $0A0C22                  ; the night sky
PALETTE 4, $FFFFFF                  ; white
PALETTE 5, $FFD23F                  ; gold
PALETTE 7, $FF5A5A                  ; red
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

IMAGE LOAD 3, "rock_W16_H16_B1.png"
DIM RockX(RockCount), RockY(RockCount), RockV(RockCount), Turn(RockCount)
FOR I = 1 TO RockCount
  SPRITE 20 + I, 0, 0, 3
  SPRITE HANDLE 20 + I, 8, 8
  SPRITE GROUP 20 + I, "rocks"
  GOSUB NewRock
NEXT

IMAGE LOAD 4, "boom_W16_H16_B4.png"
SPRITE 30, 0, 0, 4
SPRITE HANDLE 30, 8, 8
SPRITE ZOOM 30, 200
SPRITE OFF 30

X = 160 : Y = 150
Lives = StartLives
Safe = 60                           ; frames the ship cannot be hit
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
  IF Safe > 0 THEN
    DEC Safe
    IF (Safe / 4) MOD 2 = 1 THEN SPRITE OFF 1 ELSE SPRITE ON 1
  END IF

  FOR I = 1 TO StarCount
    StarY(I) = StarY(I) + StarV(I)
    IF StarY(I) > 196 THEN GOSUB NewStar
    SPRITE POS 10 + I, StarX(I), StarY(I)
    SPRITE FRAME 10 + I, (T / 6 + I) MOD 4
  NEXT

  FOR I = 1 TO RockCount
    RockY(I) = RockY(I) + RockV(I)
    IF RockY(I) > 196 THEN GOSUB NewRock
    SPRITE POS 20 + I, RockX(I), RockY(I)
    SPRITE ROTATE 20 + I, T * Turn(I)
  NEXT

  Caught = HITGROUP(1, "stars")
  IF Caught > 0 THEN
    Score = Score + StarPoints
    PLAY COIN
    I = Caught - 10
    GOSUB NewStar
  END IF

  Struck = 0
  IF Safe = 0 THEN Struck = HITGROUP(1, "rocks")
  IF Struck > 0 THEN
    DEC Lives
    PLAY EXPLOSION
    Boom = 24 : SPRITE POS 30, X, Y
    Safe = 120
    I = Struck - 20
    GOSUB NewRock
  END IF

  IF Boom > 0 THEN
    DEC Boom
    SPRITE FRAME 30, 3 - INT(Boom / 6)
    IF Boom = 0 THEN SPRITE OFF 30
  END IF

  INKG 4
  TEXT 4, 4, "SCORE " & Score
  INKG 5
  TEXT 252, 4, "SHIPS " & Lives
LOOP UNTIL Lives = 0

SPRITE OFF 1
INKG 7
TEXT 124, 80, "GAME OVER"
END

; Star I: somewhere above the screen, to fall in
NewStar:
  StarX(I) = 12 + RND(296)
  StarY(I) = -16 - RND(120)
  StarV(I) = 0.8 + RND(60) / 100
  RETURN

; Rock I: the same, a little faster, turning one way or the other
NewRock:
  RockX(I) = 12 + RND(296)
  RockY(I) = -16 - RND(160)
  RockV(I) = 1 + RND(80) / 100
  Turn(I) = RND(6) - 3
  RETURN
