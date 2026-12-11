; Falling stars on the text screen, with music: WAIT VBL, LOCATE, INKEY$ and TRACK.
; Space changes the colours, Esc stops the music.

CONST Stars = 40
DIM X(Stars), Y(Stars), Speed(Stars)
FOR I = 0 TO Stars
  X(I) = INT(RND(80)) + 1 : Y(I) = RND(45) + 1 : Speed(I) = 0.1 + RND(0.6)
NEXT

TRACK LOAD "acid_sunrise.n68s"
TRACK PLAY
Colour = 3
DO
  WAIT VBL
  K$ = INKEY$
  IF K$ = " " THEN Colour = Colour + 1 : IF Colour > 15 THEN Colour = 1
  IF K$ = CHR$(27) THEN TRACK STOP
  FOR I = 0 TO Stars
    LOCATE INT(Y(I)), X(I) : PRINT " ";
    Y(I) = Y(I) + Speed(I)
    IF Y(I) >= 45 THEN Y(I) = 1 : X(I) = INT(RND(80)) + 1
    INK Colour : LOCATE INT(Y(I)), X(I) : PRINT "*";
  NEXT
  INK 14 : LOCATE 1, 2 : PRINT "Nova 68 Basic  ·  row "; TRACKROW(); " of position "; TRACKPOS(); "   ";
LOOP
