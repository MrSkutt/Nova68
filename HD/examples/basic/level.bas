; A level from a map file: MAP LOAD reads a map made in AMOS Like Basic's map editor
; (.amosmap), and MAP OBJECTS turns its marker tiles (the crates, tile 3) into stars.
; Left and Right scroll the level; the stars follow it.

FOR I = 0 TO 31
  PALETTE 40 + I, (40 + I * 3) * $10000 + (70 + I * 4) * $100 + 160 + I * 2
NEXT
FOR Y = 0 TO 359
  INKG 40 + Y / 12 : LINE 0, Y, 639, Y
NEXT

SCREEN SELECT 2
TILE LOAD "pictures/ground_tiles.png", 32, 32
MAP LOAD "pictures/level.amosmap"
MAP OBJECTS 3, SX(), SY(), Stars
TILE DRAW 0, 0

IMAGE LOAD 1, "pictures/star.png"
FOR I = 0 TO Stars - 1
  SPRITE 10 + I, SX(I) + 8, SY(I) + 8, 1
NEXT

INK 15 : PAPER 40 : LOCATE 1, 1 : PRINT Stars; " stars from the map. Left and Right scroll."
CamX = 0
DO
  WAIT VBL
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN CamX = MIN(CamX + 4, 60 * 32 - 640)
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN CamX = MAX(CamX - 4, 0)
  SCROLL 2, CamX, 0
  INC T
  FOR I = 0 TO Stars - 1
    SPRITE POS 10 + I, SX(I) + 8 - CamX, SY(I) + 8 + SIN(T * 4 + I * 40) * 3
  NEXT
LOOP
