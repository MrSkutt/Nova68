; Steer the rocket: KEYSTATE for the keyboard, JOYSTATE and JOYAXIS for a gamepad,
; and the mouse. Left and Right (or the left stick) turn, Up (or A) fires the engine,
; C clears the trail, and a mouse click puts the rocket where you click.

SPRITE LOAD 1, "pictures/rocket_W32_H32_B4.png"
SPRITE HANDLE 1, 16, 16
X = 320 : Y = 180 : VX = 0 : VY = 0 : Angle = 0

PALETTE 120, $4060A0
INK 15 : PRINT "Left/Right turn, Up fires the engine, C clears the trail, click to move"

DO
  WAIT VBL
  ; Turning: keys, the d-pad or the left stick
  Turn = JOYAXIS(1, "LeftX") / 25
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN Turn = -4
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN Turn = 4
  Angle = Angle + Turn

  ; The engine pushes the way the rocket points
  Engine = KEYSTATE("Up") OR JOYSTATE(1, "A")
  IF Engine THEN
    VX = VX + SIN(Angle) * 0.15
    VY = VY - COS(Angle) * 0.15
    SPRITE FRAME 1, 1 + (T MOD 3)
  ELSE
    SPRITE FRAME 1, 0
  END IF
  VX = VX * 0.99 : VY = VY * 0.99
  X = X + VX : Y = Y + VY

  ; Round the edges
  IF X < 0 THEN X = X + 640
  IF X >= 640 THEN X = X - 640
  IF Y < 12 THEN Y = Y + 348
  IF Y >= 360 THEN Y = Y - 348

  IF MOUSEKEY AND 1 THEN X = MOUSEX : Y = MOUSEY : VX = 0 : VY = 0
  IF KEYSTATE("C") THEN CLSG : INK 15 : LOCATE 1, 1 : PRINT "Trail cleared"

  INKG 120 : PLOT X, Y
  SPRITE POS 1, X, Y
  SPRITE ROTATE 1, Angle
  INC T
LOOP
