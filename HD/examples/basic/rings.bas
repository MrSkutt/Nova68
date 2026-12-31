; Two ships fly round three rings: objects made in Solid (examples/models), drawn by OBJECT.
; What is nearer is in front, whatever is drawn first. The camera goes round them the other way. Esc ends it.

SCREEN 640, 360
DOUBLE BUFFER ON

OBJECT LOAD 1, "../models/ship.n68m"
OBJECT LOAD 2, "../models/rings.n68m"
OBJECT MIDDLE 1 : OBJECT MIDDLE 2       ; each turns round its own middle

DIM StarX(59), StarY(59)
FOR I = 0 TO 59
  StarX(I) = RND(640) : StarY(I) = RND(360)
NEXT

REPEAT
  CLSG
  INKG 7
  FOR I = 0 TO 59 : PLOT StarX(I), StarY(I) : NEXT

  ; The camera, 330 steps from the middle and a little above, turned to look there
  C = T * 0.3
  OBJECT CAMERA SIN(C) * 330, COS(C) * -330, 100, C, -17

  OBJECT 2, 0, 0, 0

  ; The ships, on a circle across from each other: turned the way they fly, and rolled to lean inwards
  FOR I = 0 TO 1
    A = -T * 1.5 + I * 180
    OBJECT 1, COS(A) * 120, SIN(A) * 120, SIN(T * 2) * 25, A, 0, 30
  NEXT

  T = T + 1
  WAIT VBL
UNTIL INKEY$ = CHR$(27)
