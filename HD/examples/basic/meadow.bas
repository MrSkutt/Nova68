; A meadow made in Tiled (maps/meadow.tmx): its two layers, Back behind Bean and Front before him, its
; tiles turned over as Tiled turned them, and its objects: where Bean starts and where the coins are.
; Left and Right (or the d-pad) walk, Space (or A) jumps. Pick up all the coins.

CONST LEVELW = 1280
CONST TOP = 8

; The sky, drawn once on the bitmap behind the layers
FOR I = 0 TO 14
  PALETTE 100 + I, $3A78C8 + I * $040402
  INKG 100 + I : BAR 0, I * 24, 639, I * 24 + 23
NEXT

; The map: a layer of it in each tile layer, with the tiles it uses
SCREEN SELECT 1
TILE LOAD "maps/meadow.tmx", "Back"
MAP LOAD "maps/meadow.tmx", "Back"
SCREEN SELECT 2
TILE LOAD "maps/meadow.tmx", "Front"
MAP LOAD "maps/meadow.tmx", "Front"

; Its objects: where Bean starts, and the coins
MAP OBJECTS "maps/meadow.tmx", "bean", BX(), BY()
MAP OBJECTS "maps/meadow.tmx", "coin", CX(), CY(), Coins
DIM Got(Coins)

; Bean, twice his size, between the layers (priority 2: before Back, behind Front)
SPRITE LOAD 1, "pictures/bean.aseprite"
SPRITE HANDLE 1, 12, 12
SPRITE PRIORITY 1, 2
X = BX(0) : Y = BY(0) : VY = 0 : Dir = 1 : Air = 0

IMAGE LOAD 2, "pictures/coin_W12_H12_B4.png"
FOR I = 0 TO Coins - 1
  SPRITE 10 + I, CX(I), CY(I), 2
  SPRITE PRIORITY 10 + I, 2
NEXT

Score = 0 : GOSUB ShowScore

DO
  WAIT VBL
  T = T + 1

  ; Walking, unless a wall (a solid tile at the side) is in the way
  Walk = 0
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN
    Dir = -1 : Walk = 1
    IF NOT Solid(X - 12, Y - 8) THEN X = X - 2
  END IF
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN
    Dir = 1 : Walk = 1
    IF NOT Solid(X + 12, Y - 8) THEN X = X + 2
  END IF
  IF X < 8 THEN X = 8
  IF X > LEVELW - 8 THEN X = LEVELW - 8

  ; Jumping, falling, and landing on the ground or a stone
  IF Air = 0 AND (KEYSTATE("Space") OR JOYSTATE(1, "A")) THEN
    VY = -6.8 : Air = 1
    SPRITE ANIM 1, "jump"
    PLAY JUMP
  END IF
  IF Air = 0 AND NOT Solid(X, Y) THEN Air = 1 : VY = 0
  IF Air THEN
    VY = VY + 0.3
    IF VY > 7 THEN VY = 7
    Y = Y + VY
    IF VY < 0 AND Solid(X, Y - 36) THEN VY = 0
    IF VY > 0 AND Solid(X, Y) THEN Y = INT(Y / 16) * 16 : VY = 0 : Air = 0
    ; Fallen into a gap: back to the start
    IF Y > 400 THEN X = BX(0) : Y = BY(0) : VY = 0
  END IF
  IF Air = 0 THEN
    IF Walk THEN
      SPRITE ANIM 1, "walk"
    ELSE
      SPRITE ANIM 1, "idle"
    END IF
  END IF

  ; The view follows Bean: both layers and every sprite move with it
  CamX = X - 320
  IF CamX < 0 THEN CamX = 0
  IF CamX > LEVELW - 640 THEN CamX = LEVELW - 640
  SCREEN SELECT 1 : TILE DRAW -CamX, -TOP
  SCREEN SELECT 2 : TILE DRAW -CamX, -TOP
  ; (zoomed about the picture's middle: his feet are 10 pixels below it, 20 at twice the size)
  SPRITE ZOOM 1, 200 * Dir, 200
  SPRITE POS 1, X - CamX, Y - TOP - 20

  ; The coins turn, and one Bean touches is his
  FOR I = 0 TO Coins - 1
    IF Got(I) = 0 THEN
      SPRITE POS 10 + I, CX(I) - CamX, CY(I) - TOP
      SPRITE IMAGE 10 + I, 2, (INT(T / 6) + I) MOD 4
      IF ABS(CX(I) + 6 - X) < 18 AND ABS(CY(I) + 6 - (Y - 18)) < 24 THEN
        Got(I) = 1 : SPRITE OFF 10 + I : Score = Score + 1 : PLAY COIN : GOSUB ShowScore
      END IF
    END IF
  NEXT
LOOP

; The coins picked up, written over the sky (its top band drawn again first)
ShowScore:
  INKG 100 : BAR 0, 0, 639, 23
  INKG 15
  IF Score = Coins THEN
    TEXT 12, 8, "All " + STR$(Coins) + " coins! Well done."
  ELSE
    TEXT 12, 8, "Coins " + STR$(Score) + " of " + STR$(Coins)
  END IF
RETURN

; Whether the point x, y of the level is in a solid tile of Back: the ground, its edges, and the stones
FUNCTION Solid(PX, PY)
  Cell = TILE(1, PX, PY)
  RETURN Cell >= 0 AND Cell MOD 4096 <= 4
END FUNCTION
