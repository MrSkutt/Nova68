; Sprites: pictures from PNG files on Nova 68's hardware sprites. A rocket flies a figure
; of eight and turns along its path, and catches the stars that bounce around the screen.
; The pictures are read when the program is compiled, and get one palette from colour 16 on.

SPRITE LOAD 0, "pictures/planet.png"
SPRITE POS 0, 520, 40

IMAGE LOAD 1, "pictures/star.png"
CONST Stars = 12
DIM VX(Stars), VY(Stars)
FOR I = 1 TO Stars
  SPRITE I, RND(600), RND(320), 1
  VX(I) = RND(4) - 2 : VY(I) = RND(4) - 2
NEXT

SPRITE LOAD 20, "pictures/rocket_W32_H32_B4.png"
SPRITE HANDLE 20, 16, 16

FUNCTION Heading(DX, DY)
  ; degrees clockwise from straight up, for a move of DX, DY
  IF DY = 0 THEN
    IF DX > 0 THEN RETURN 90
    RETURN 270
  END IF
  A = ATN(DX / -DY)
  IF DY > 0 THEN A = A + 180
  RETURN A
END FUNCTION

; Some stars in the background, drawn once
FOR I = 1 TO 120
  INKG 7 + INT(RND(2)) * 8 : PLOT RND(640), RND(360)
NEXT

TRACK LOAD "acid_sunrise.n68s"
TRACK PLAY
Caught = 0
DO
  WAIT VBL
  INC T
  ; The rocket: a figure of eight
  X = 320 + COS(T) * 230 : Y = 180 + SIN(T * 2) * 120
  SPRITE POS 20, X, Y
  SPRITE ROTATE 20, Heading(-SIN(T) * 230, COS(T * 2) * 240)
  SPRITE FRAME 20, (T / 4) MOD 4
  ; The stars bounce off the edges, and are caught by the rocket
  FOR I = 1 TO Stars
    SPRITE MOVE I, VX(I), VY(I)
    IF SPRITE#X(I) < 0 OR SPRITE#X(I) > 624 THEN VX(I) = -VX(I)
    IF SPRITE#Y(I) < 0 OR SPRITE#Y(I) > 344 THEN VY(I) = -VY(I)
    IF HITBOX(20, I) THEN
      INC Caught
      SPRITE POS I, RND(600), 0
    END IF
  NEXT
  LOCATE 1, 2 : INK 15 : PRINT "Stars caught: "; Caught; "   "
LOOP
