; NOVA BLASTER – a shoot'em up in Nova 68 Basic
;
; Fly through the cave, shoot the saucers and the drones, and keep away from the walls and
; the bombs. Arrows or the left stick fly, Space or the A button shoots.
;
; It shows most of Nova 68 Basic at once: two tile layers scrolling with parallax, a cave
; made by the program, sprites with animations in groups, pixel-exact collisions (HITGROUP)
; and collisions with the cave (TILE), sound effects from a tracker sound bank (TRACK SFX),
; a tracker song, and a high score list kept in a file. make_graphics.py drew the pictures.

SCREEN 320, 240

; ── Pictures and sounds ─────────────────────────────────────────────
SPRITE LOAD 1, "ship_W32_H16_B2.png"
IMAGE LOAD 2, "shot_W16_H4_B1.png"
IMAGE LOAD 3, "saucer_W24_H24_B4.png"
IMAGE LOAD 4, "drone_W24_H16_B2.png"
IMAGE LOAD 5, "bomb_W8_H8_B2.png"
IMAGE LOAD 6, "boom_W32_H32_B6.png"
IMAGE LOAD 7, "logo_W32_H25_B12.png"
TRACK SFX LOAD "../sounds/sfx.amostrk"
TRACK SFX VOLUME 0.8
TRACK LOAD "nova_rainbow.n68s"
TRACK LOOP 1

; Sprites: 1 the ship, 2–9 its shots, 20–29 enemies, 40–49 bombs, 60–67 explosions, 70–81 the title
CONST Shots = 8
CONST Enemies = 10
CONST Bombs = 10
CONST Booms = 8
CONST MapW = 128
DIM SX(Shots), SOn(Shots)
DIM EX(Enemies), EY(Enemies), EBase(Enemies), EKind(Enemies), EOn(Enemies), EAge(Enemies), EHp(Enemies), EFire(Enemies)
DIM BX(Bombs), BY(Bombs), BVX(Bombs), BVY(Bombs), BOn(Bombs)
DIM XOn(Booms), XAge(Booms)
DIM Ceil(MapW), Floor(MapW)
DIM HName$(5), HScore(5)

FOR I = 0 TO Enemies - 1 : SPRITE GROUP 20 + I, "enemies" : NEXT
FOR I = 0 TO Bombs - 1 : SPRITE GROUP 40 + I, "bombs" : NEXT

; ── The sky, the far mountains and the cave ─────────────────────────
PALETTE 16, $06061A
PALETTE 40, $8088A0 : PALETTE 41, $C0C8E0 : PALETTE 42, $FFFFFF
PAPER 16 : CLSG
GOSUB Stars

; The mountains far away (layer 1, 32 × 32 tiles): slopes, tops and solid rock below
SCREEN SELECT 1
TILE LOAD "far_tiles.png", 32, 32
TILE MAP 40, 8
FOR X = 0 TO 39 : TILE SET X, 7, 3 : NEXT
X = 0
WHILE X < 37
  W = INT(RND(3))
  TILE SET X, 6, 0
  FOR K = 1 TO W : TILE SET X + K, 6, 1 : NEXT
  TILE SET X + W + 1, 6, 2
  X = X + W + 3 + INT(RND(3))
WEND
TILE DRAW 0, 0

; The cave (layer 2, 16 × 16 tiles): a ceiling and a floor that wander, row 0 left free for the score
SCREEN SELECT 2
TILE LOAD "cave_tiles.png", 16, 16
TILE MAP MapW, 15
C = 2 : F = 12
FOR X = 0 TO MapW - 1
  IF X MOD 3 = 0 AND X > 12 AND X < MapW - 8 THEN
    C = MAX(1, MIN(5, C + INT(RND(3)) - 1))
    F = MAX(9, MIN(13, F + INT(RND(3)) - 1))
    IF F - C < 7 THEN F = C + 7
  END IF
  IF X >= MapW - 8 THEN C = 2 : F = 12            ; the end meets the start: the map wraps
  Ceil(X) = C : Floor(X) = F
  FOR Y = 1 TO C - 1 : TILE SET X, Y, 0 : NEXT
  TILE SET X, C, 2
  TILE SET X, F, 1
  FOR Y = F + 1 TO 14 : TILE SET X, Y, 0 : NEXT
  IF RND(1) < 0.08 AND F < 13 THEN TILE SET X, F + 1, 3 + INT(RND(2))
NEXT
TILE DRAW 0, 0

GOSUB LoadScores
TRACK PLAY

; ── The title ───────────────────────────────────────────────────────
Title:
GOSUB ClearAll
SPRITE OFF 1
SCREEN OFF 2                                   ; only the mountains behind the title
FOR I = 0 TO 11
  IF I <> 4 THEN SPRITE 70 + I, 0, 0, 7 : SPRITE FRAME 70 + I, I : SPRITE ZOOM 70 + I, 75
NEXT
GOSUB HudClear
DO
  WAIT VBL
  INC T
  GOSUB ScrollWorld
  FOR I = 0 TO 11
    IF I <> 4 THEN SPRITE POS 70 + I, 16 + I * 24, 50 + SIN(T * 4 + I * 30) * 10
  NEXT
  INK 14 : LOCATE 12, 9 : PRINT "PRESS FIRE TO START"
  INK 15 : LOCATE 15, 13 : PRINT "HIGH SCORES"
  FOR I = 0 TO 4
    IF I = 0 THEN INK 10 ELSE INK 7
    LOCATE 17 + I, 11 : PRINT LEFT$(HName$(I) + "          ", 10); RIGHT$("     " + STR$(HScore(I)), 6)
  NEXT
  IF Fire() THEN EXIT
LOOP
WHILE Fire() : WAIT VBL : WEND
FOR I = 70 TO 81 : SPRITE OFF I : NEXT

; ── The game ────────────────────────────────────────────────────────
Score = 0 : Lives = 3 : Level = 1 : Wave = 60 : Clock = 0
GOSUB HudClear
SCREEN ON 2
GOSUB NewShip

DO
  WAIT VBL
  INC T : INC Clock
  GOSUB ScrollWorld
  IF Clock MOD 1800 = 0 THEN INC Level : TRACK SFX "Powerup", "C-5"

  IF Alive THEN GOSUB MoveShip ELSE GOSUB WaitForShip
  GOSUB MoveShots
  GOSUB MoveEnemies
  GOSUB MoveBombs
  GOSUB MoveBooms

  ; A new wave now and then, more often on later levels
  DEC Wave
  IF Wave <= 0 THEN
    GOSUB NewWave
    Wave = MAX(45, 140 - Level * 12)
  END IF

  INK 15 : LOCATE 1, 1 : PRINT "SCORE "; RIGHT$("00000" + STR$(Score), 6); "   LIVES "; Lives; "   LEVEL "; Level; "  "
  IF Lives = 0 AND Dead > 90 THEN EXIT
LOOP

; ── Game over ───────────────────────────────────────────────────────
SCREEN OFF 2                                   ; the cave goes, so the text shows
INK 10 : LOCATE 10, 16 : PRINT "GAME OVER"
FOR I = 1 TO 120 : WAIT VBL : INC T : GOSUB ScrollWorld : GOSUB MoveEnemies : GOSUB MoveBombs : GOSUB MoveBooms : NEXT
IF Score > HScore(4) THEN
  GOSUB ClearAll
  INK 14 : LOCATE 12, 8 : PRINT "A NEW HIGH SCORE!"
  LOCATE 14, 8 : INPUT "Your name: "; N$
  N$ = UPPER$(LEFT$(TRIM$(N$), 10))
  IF N$ = "" THEN N$ = "PILOT"
  P = 4
  WHILE P > 0
    IF HScore(P - 1) >= Score THEN EXIT
    HName$(P) = HName$(P - 1) : HScore(P) = HScore(P - 1)
    DEC P
  WEND
  HName$(P) = N$ : HScore(P) = Score
  GOSUB SaveScores
END IF
GOTO Title

; ── The world ───────────────────────────────────────────────────────
ScrollWorld:
  Front = T MOD (MapW * 16)
  SCROLL 2, Front, 0
  SCROLL 1, T / 2, 16                        ; the mountains at half the speed, at the bottom
  RETURN

; Is the point (x, y) on the screen inside the cave's rock?
FUNCTION Rock(X, Y)
  RETURN TILE(2, (Front + X) MOD (MapW * 16), Y) >= 0
END FUNCTION

FUNCTION Fire()
  RETURN KEYSTATE("Space") OR JOYSTATE(1, "A")
END FUNCTION

; ── The ship ────────────────────────────────────────────────────────
NewShip:
  PX = 40 : PY = 112 : Alive = 1 : Safe = 150 : Dead = 0 : Cool = 0
  SPRITE POS 1, PX, PY : SPRITE ON 1
  RETURN

MoveShip:
  IF KEYSTATE("Up") OR JOYSTATE(1, "Up") THEN PY = PY - 2
  IF KEYSTATE("Down") OR JOYSTATE(1, "Down") THEN PY = PY + 2
  IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN PX = PX - 2
  IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN PX = PX + 2
  PX = PX + JOYAXIS(1, "LeftX") / 40 : PY = PY + JOYAXIS(1, "LeftY") / 40
  PX = MAX(0, MIN(288, PX)) : PY = MAX(10, MIN(222, PY))
  SPRITE POS 1, PX, PY
  SPRITE FRAME 1, INT(T / 4) MOD 2
  ; Blinks while it is safe after starting
  IF Safe > 0 THEN
    DEC Safe
    SPRITE ALPHA 1, 255 * (INT(Safe / 6) MOD 2)
  ELSE
    SPRITE ALPHA 1, 255
  END IF

  DEC Cool
  IF Fire() AND Cool <= 0 THEN
    FOR I = 0 TO Shots - 1
      IF SOn(I) = 0 THEN
        SOn(I) = 1 : SX(I) = PX + 24
        SPRITE 2 + I, SX(I), PY + 6, 2
        TRACK SFX "Laser", "C-6"
        Cool = 8
        EXIT
      END IF
    NEXT
  END IF

  IF Safe = 0 THEN
    Hit = Rock(PX + 30, PY + 8) OR Rock(PX + 8, PY + 2) OR Rock(PX + 8, PY + 14)
    IF Hit OR HITGROUP(1, "enemies") > 0 OR HITGROUP(1, "bombs") > 0 THEN GOSUB Crash
  END IF
  RETURN

Crash:
  Alive = 0 : Dead = 0 : DEC Lives
  SPRITE OFF 1
  Boom PX, PY - 8
  TRACK SFX "Explosion", "C-3"
  RETURN

WaitForShip:
  INC Dead
  IF Dead = 100 AND Lives > 0 THEN GOSUB NewShip
  RETURN

MoveShots:
  FOR I = 0 TO Shots - 1
    IF SOn(I) THEN
      SX(I) = SX(I) + 6
      S = 2 + I
      SPRITE POS S, SX(I), SPRITE#Y(S)
      E = HITGROUP(S, "enemies")
      IF E > 0 THEN
        GOSUB ShotOff
        HitEnemy E - 20
      ELSEIF SX(I) > 320 OR Rock(SX(I) + 15, SPRITE#Y(S) + 2) THEN
        GOSUB ShotOff
      END IF
    END IF
  NEXT
  RETURN

ShotOff:
  SOn(I) = 0 : SPRITE OFF 2 + I
  RETURN

; ── Enemies ─────────────────────────────────────────────────────────
NewWave:
  ; Where the cave is open on the right
  Col = INT((Front + 320) / 16) MOD MapW
  Top = Ceil(Col) * 16 + 24 : Bottom = Floor(Col) * 16 - 24
  IF RND(1) < 0.6 THEN
    ; Saucers in a train, waving
    Base = Top + (Bottom - Top) / 2
    FOR K = 0 TO 4 : NewEnemy 1, 330 + K * 30, Base : NEXT
  ELSE
    ; Drones flying straight, shooting
    FOR K = 0 TO 1 + MIN(3, Level / 2)
      NewEnemy 2, 330 + K * 50, Top + RND(1) * (Bottom - Top)
    NEXT
  END IF
  RETURN

PROC NewEnemy(Kind, X, Y)
  FOR N = 0 TO Enemies - 1
    IF EOn(N) = 0 THEN
      EOn(N) = 1 : EKind(N) = Kind : EX(N) = X : EY(N) = Y : EBase(N) = Y : EAge(N) = 0
      EHp(N) = Kind : EFire(N) = 60 + INT(RND(90))
      SPRITE 20 + N, X, Y, 2 + Kind
      EXIT PROC
    END IF
  NEXT
END PROC

MoveEnemies:
  FOR N = 0 TO Enemies - 1
    IF EOn(N) THEN
      INC EAge(N)
      IF EKind(N) = 1 THEN
        EX(N) = EX(N) - 1.6 - Level * 0.1
        EY(N) = EBase(N) + SIN(EAge(N) * 4 + N * 40) * 28
        SPRITE FRAME 20 + N, INT(EAge(N) / 6) MOD 4
      ELSE
        EX(N) = EX(N) - 2.2 - Level * 0.15
        SPRITE FRAME 20 + N, INT(EAge(N) / 10) MOD 2
        DEC EFire(N)
        IF EFire(N) <= 0 AND Alive AND EX(N) < 310 THEN
          Shoot EX(N), EY(N) + 4
          EFire(N) = MAX(40, 120 - Level * 10) + INT(RND(60))
        END IF
      END IF
      SPRITE POS 20 + N, EX(N), EY(N)
      IF EX(N) < -32 THEN EOn(N) = 0 : SPRITE OFF 20 + N
    END IF
  NEXT
  RETURN

PROC HitEnemy(N)
  DEC EHp(N)
  IF EHp(N) > 0 THEN TRACK SFX "Bonk", "C-5" : EXIT PROC
  EOn(N) = 0 : SPRITE OFF 20 + N
  Boom EX(N) - 4, EY(N) - 6
  Score = Score + 50 + EKind(N) * 50
  TRACK SFX "Explosion", "C-4"
END PROC

; A bomb from (X, Y) at the ship
PROC Shoot(X, Y)
  FOR B = 0 TO Bombs - 1
    IF BOn(B) = 0 THEN
      DX = PX + 16 - X : DY = PY + 8 - Y
      D = MAX(1, SQR(DX * DX + DY * DY))
      BOn(B) = 1 : BX(B) = X : BY(B) = Y
      BVX(B) = DX / D * 2.2 : BVY(B) = DY / D * 2.2
      SPRITE 40 + B, X, Y, 5
      EXIT PROC
    END IF
  NEXT
END PROC

MoveBombs:
  FOR B = 0 TO Bombs - 1
    IF BOn(B) THEN
      BX(B) = BX(B) + BVX(B) : BY(B) = BY(B) + BVY(B)
      SPRITE POS 40 + B, BX(B), BY(B)
      SPRITE FRAME 40 + B, INT(T / 4) MOD 2
      IF BX(B) < -8 OR BX(B) > 320 OR BY(B) < 0 OR BY(B) > 240 OR Rock(BX(B) + 4, BY(B) + 4) THEN
        BOn(B) = 0 : SPRITE OFF 40 + B
      END IF
    END IF
  NEXT
  RETURN

; ── Explosions ──────────────────────────────────────────────────────
PROC Boom(X, Y)
  FOR K = 0 TO Booms - 1
    IF XOn(K) = 0 THEN
      XOn(K) = 1 : XAge(K) = 0
      SPRITE 60 + K, X, Y, 6
      EXIT PROC
    END IF
  NEXT
END PROC

MoveBooms:
  FOR K = 0 TO Booms - 1
    IF XOn(K) THEN
      INC XAge(K)
      IF XAge(K) >= 24 THEN
        XOn(K) = 0 : SPRITE OFF 60 + K
      ELSE
        SPRITE FRAME 60 + K, INT(XAge(K) / 4)
        SPRITE MOVE 60 + K, -1, 0                ; drifting with the cave
      END IF
    END IF
  NEXT
  RETURN

ClearAll:
  FOR I = 0 TO Shots - 1 : SOn(I) = 0 : SPRITE OFF 2 + I : NEXT
  FOR I = 0 TO Enemies - 1 : EOn(I) = 0 : SPRITE OFF 20 + I : NEXT
  FOR I = 0 TO Bombs - 1 : BOn(I) = 0 : SPRITE OFF 40 + I : NEXT
  FOR I = 0 TO Booms - 1 : XOn(I) = 0 : SPRITE OFF 60 + I : NEXT
  RETURN

; Clears the text: the sky again, with its stars
HudClear:
  PAPER 16 : CLSG
Stars:
  RANDOMIZE 68
  FOR I = 1 TO 120 : INKG 40 + INT(RND(3)) : PLOT INT(RND(320)), 10 + INT(RND(220)) : NEXT
  RANDOMIZE MILLIS
  RETURN

; ── The high scores, in blaster.hi beside the program ──────────────
LoadScores:
  FOR I = 0 TO 4 : HName$(I) = "NOVA" : HScore(I) = 5000 - I * 1000 : NEXT
  ON ERROR GOTO NoScores
  OPEN IN 1, "blaster.hi"
  FOR I = 0 TO 4
    IF NOT EOF(1) THEN INPUT #1, HName$(I), HScore(I)
  NEXT
  CLOSE 1
ScoresRead:
  ON ERROR GOTO 0
  RETURN
NoScores:
  RESUME ScoresRead

SaveScores:
  OPEN OUT 1, "blaster.hi"
  FOR I = 0 TO 4 : PRINT #1, HName$(I) : PRINT #1, HScore(I) : NEXT
  CLOSE 1
  RETURN
