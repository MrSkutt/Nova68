; Collisions and sprite groups. Steer the rocket among drifting planets: HITGROUP tests
; the visible pixels, so the rocket can pass close to a planet's round edge, and the
; rocket's rotation counts. The stars are picked up with HITCIRCLEGROUP.
; Left/Right turn, Up fires the engine.

SPRITE LOAD 1, "pictures/rocket_W32_H32_B4.png"
SPRITE HANDLE 1, 16, 16
IMAGE LOAD 2, "pictures/planet.png"
IMAGE LOAD 3, "pictures/star.png"

CONST Planets = 4
CONST Stars = 8
DIM PX(Planets), PY(Planets), PVX(Planets), PVY(Planets)
DIM SX(Stars), SY(Stars)

FOR I = 0 TO Planets - 1
  PX(I) = 60 + I * 150 : PY(I) = 40 + (I MOD 2) * 220
  PVX(I) = (RND(2) - 1) * 1.2 : PVY(I) = (RND(2) - 1) * 1.2
  SPRITE 10 + I, PX(I), PY(I), 2
  SPRITE GROUP 10 + I, "rocks"
NEXT
FOR I = 0 TO Stars - 1
  SX(I) = RND(600) + 10 : SY(I) = RND(320) + 20
  SPRITE 30 + I, SX(I), SY(I), 3
  SPRITE GROUP 30 + I, "stars"
NEXT

X = 320 : Y = 180 : VX = 0 : VY = 0 : Angle = 0 : Score = 0 : Crashes = 0
INK 15 : PAPER 0

DO
  WAIT VBL
  INC T
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN Angle = Angle - 4
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN Angle = Angle + 4
  IF KEYSTATE("Up") OR JOYSTATE(1, "A") THEN
    VX = VX + SIN(Angle) * 0.12 : VY = VY - COS(Angle) * 0.12
    SPRITE FRAME 1, 1 + (T MOD 3)
  ELSE
    SPRITE FRAME 1, 0
  END IF
  VX = VX * 0.99 : VY = VY * 0.99
  X = (X + VX + 640) MOD 640 : Y = (Y + VY + 360) MOD 360
  SPRITE POS 1, X, Y
  SPRITE ROTATE 1, Angle

  ; The planets drift and bounce off the edges
  FOR I = 0 TO Planets - 1
    PX(I) = PX(I) + PVX(I) : PY(I) = PY(I) + PVY(I)
    IF PX(I) < 0 OR PX(I) > 576 THEN PVX(I) = -PVX(I)
    IF PY(I) < 16 OR PY(I) > 296 THEN PVY(I) = -PVY(I)
    SPRITE POS 10 + I, PX(I), PY(I)
  NEXT
  ; The stars twinkle
  FOR I = 0 TO Stars - 1
    SPRITE ZOOM 30 + I, 100 + SIN(T * 6 + I * 45) * 25
  NEXT

  ; A star picked up moves somewhere else
  S = HITCIRCLEGROUP(1, "stars")
  IF S > 0 THEN
    INC Score : PLAY COIN
    SX(S - 30) = RND(600) + 10 : SY(S - 30) = RND(320) + 20
    SPRITE POS S, SX(S - 30), SY(S - 30)
  END IF

  ; A planet touched: back to the middle
  IF HITGROUP(1, "rocks") > 0 THEN
    INC Crashes : PLAY EXPLOSION
    X = 320 : Y = 180 : VX = 0 : VY = 0
  END IF

  LOCATE 1, 1 : PRINT "Stars: "; Score; "   Crashes: "; Crashes; "  "
LOOP
