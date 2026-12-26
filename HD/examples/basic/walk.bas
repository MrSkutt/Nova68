; Bean walks: an Aseprite picture (pictures/bean.aseprite) and its tags, idle, walk and jump,
; played by SPRITE ANIM as Aseprite plays them, each frame as long as it was drawn to be.
; Left and Right (or the d-pad) walk, Space (or A) jumps.

SPRITE LOAD 1, "pictures/bean.aseprite"
SPRITE HANDLE 1, 12, 22
X = 320 : Y = 300 : VY = 0 : Dir = 1 : Air = 0

PALETTE 120, $1C2440 : PALETTE 121, $3A6B3A : PALETTE 122, $5A9A4A
INKG 120 : BAR 0, 0, 639, 359
INKG 121 : BAR 0, 301, 639, 359
INKG 122 : BAR 0, 301, 639, 303
INK 15 : PRINT "Left and Right walk, Space jumps"

DO
  WAIT VBL
  Walk = 0
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN X = X - 2 : Dir = -1 : Walk = 1
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN X = X + 2 : Dir = 1 : Walk = 1
  IF X < -30 THEN X = 670
  IF X > 670 THEN X = -30

  ; A jump: its tag plays once, and its last frame (in the air) stays till Bean lands
  IF Air = 0 AND (KEYSTATE("Space") OR JOYSTATE(1, "A")) THEN
    VY = -6.5 : Air = 1
    SPRITE ANIM 1, "jump"
  END IF
  IF Air THEN
    VY = VY + 0.3 : Y = Y + VY
    IF Y >= 300 THEN Y = 300 : VY = 0 : Air = 0
  END IF

  ; On the ground: walking or standing (the same tag again plays on as it is)
  IF Air = 0 THEN
    IF Walk THEN
      SPRITE ANIM 1, "walk"
    ELSE
      SPRITE ANIM 1, "idle"
    END IF
  END IF

  SPRITE ZOOM 1, 300 * Dir, 300
  SPRITE POS 1, X, Y
LOOP
