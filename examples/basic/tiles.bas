; Tile layers: a level built from tiles, scrolling with parallax. Layer 1 (behind) holds
; clouds of 16 × 16 tiles, layer 2 (in front) the ground and walls of 32 × 32 tiles. Up
; and Down steer the rocket; TILE() tells when it hits a wall.

; The sky in the bitmap behind the layers
FOR I = 0 TO 31
  PALETTE 40 + I, (30 + I * 3) * $10000 + (60 + I * 4) * $100 + 150 + I * 3
NEXT
FOR Y = 0 TO 359
  INKG 40 + Y / 12 : LINE 0, Y, 639, Y
NEXT

; Layer 1: clouds, each three tiles wide
SCREEN SELECT 1
TILE LOAD "pictures/cloud_tiles.png", 16, 16
TILE MAP 60, 23
FOR I = 1 TO 14
  CX = INT(RND(57)) : CY = 2 + INT(RND(10))
  TILE SET CX, CY, 0 : TILE SET CX + 1, CY, 1 : TILE SET CX + 2, CY, 2
NEXT
TILE DRAW 0, 0

; Layer 2: the ground with walls to fly between
CONST W = 40
SCREEN SELECT 2
TILE LOAD "pictures/ground_tiles.png", 32, 32
TILE MAP W, 12
FOR X = 0 TO W - 1
  TILE SET X, 10, 0 : TILE SET X, 11, 1
NEXT
FOR X = 6 TO W - 1 STEP 6
  Gap = 2 + INT(RND(5))
  FOR Y = 0 TO 9
    IF Y < Gap OR Y > Gap + 3 THEN TILE SET X, Y, 2
  NEXT
  TILE SET X + 2, 9, 3
NEXT
TILE DRAW 0, 0

SPRITE LOAD 1, "pictures/rocket_W32_H32_B4.png"
SPRITE HANDLE 1, 16, 16
Y = 150 : Crashes = 0

DO
  WAIT VBL
  INC T
  ; Parallax: the ground twice as fast as the clouds
  Front = T * 2
  SCROLL 1, T, 0
  SCROLL 2, Front, 0
  IF KEYSTATE("Up") OR JOYSTATE(1, "Up") THEN Y = Y - 2.5
  IF KEYSTATE("Down") OR JOYSTATE(1, "Down") THEN Y = Y + 2.5
  Y = MAX(16, MIN(300, Y))
  SPRITE POS 1, 160, Y
  SPRITE ROTATE 1, 90
  SPRITE FRAME 1, 1 + T MOD 3

  ; The rocket's nose, in the level's coordinates (the map repeats every W · 32 pixels)
  LevelX = (Front + 176) MOD (W * 32)
  IF TILE(2, LevelX, Y) >= 0 THEN
    INC Crashes
    PLAY EXPLOSION
    Y = 150
  END IF
  INK 15 : PAPER 40 : LOCATE 1, 1 : PRINT "Crashes: "; Crashes; " "
LOOP
