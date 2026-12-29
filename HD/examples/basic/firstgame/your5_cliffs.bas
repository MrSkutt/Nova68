; Make it your own, 5: cliffs from the map editor to fly between

CONST ShipSpeed = 2.5
CONST StarCount = 4
CONST StarPoints = 10
CONST RockCount = 4
CONST ShotCount = 3
CONST RockPoints = 5
CONST SaucerPoints = 50
CONST StartLives = 3
CONST LevelPoints = 100             ; points for each new level …
CONST Faster = 0.25                 ; … and how much faster it is
Title$ = "MY FIRST GAME"

SCREEN 320, 180
DOUBLE BUFFER
PALETTE 1, $0A0C22                  ; the night sky
PALETTE 2, $3A4270                  ; far stars
PALETTE 3, $8890C0                  ; nearer ones
PALETTE 4, $FFFFFF                  ; white
PALETTE 5, $FFD23F                  ; gold
PALETTE 6, $5FE3FF                  ; cyan
PALETTE 7, $FF5A5A                  ; red
PAPER 1

SPRITE LOAD 1, "myship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8

IMAGE LOAD 2, "star_W16_H16_B4.png"
DIM StarX(StarCount), StarY(StarCount), StarV(StarCount)
FOR I = 1 TO StarCount
  SPRITE 10 + I, 0, 0, 2
  SPRITE HANDLE 10 + I, 8, 8
  SPRITE GROUP 10 + I, "stars"
NEXT

IMAGE LOAD 3, "rock_W16_H16_B1.png"
DIM RockX(RockCount), RockY(RockCount), RockV(RockCount), Turn(RockCount)
FOR I = 1 TO RockCount
  SPRITE 20 + I, 0, 0, 3
  SPRITE HANDLE 20 + I, 8, 8
  SPRITE GROUP 20 + I, "rocks"
NEXT

IMAGE LOAD 4, "boom_W16_H16_B4.png"
SPRITE 30, 0, 0, 4
SPRITE HANDLE 30, 8, 8
SPRITE ZOOM 30, 200
SPRITE OFF 30

IMAGE LOAD 5, "shot_W4_H8_B1.png"
DIM ShotX(ShotCount), ShotY(ShotCount)
FOR I = 1 TO ShotCount
  SPRITE 40 + I, 0, 0, 5
  SPRITE HANDLE 40 + I, 2, 4
  SPRITE OFF 40 + I
NEXT

SPRITE LOAD 50, "saucer_W16_H16_B2.png"
SPRITE HANDLE 50, 8, 8
SPRITE GROUP 50, "rocks"            ; as hard as a rock

SCREEN SELECT 1
TILE LOAD "cliffs_tiles.png", 16
MAP LOAD "cliffs.amosmap"
TILE DRAW 0, 0
CONST MapHeight = 512               ; 32 tiles of 16 dots

TRACK SFX LOAD "mysounds.amostrk"
TRACK LOAD "mysong.n68s"
TRACK LOOP 1

CONST SkyCount = 50
DIM SkyX(SkyCount), SkyY(SkyCount), SkyV(SkyCount)
FOR I = 1 TO SkyCount
  SkyX(I) = RND(320) : SkyY(I) = RND(180) : SkyV(I) = 0.2 + RND(100) / 100
NEXT
Speed = 1

GOSUB LoadBest

DO
  GOSUB TitleScreen
  GOSUB PlayGame
  GOSUB GameOver
LOOP

; The title: the ship alone, until Space is pressed
TitleScreen:
  GOSUB HideAll
  SPRITE ON 1
  GOSUB LetGo
  REPEAT
    WAIT VBL
    INC T
    GOSUB DrawSky
    SPRITE POS 1, 160, 118 + SIN(T * 4) * 3
    SPRITE FRAME 1, (T / 4) MOD 2
    INKG 5 : TEXT Centre(Title$), 40, Title$
    INKG 6 : TEXT Centre("PRESS SPACE"), 146, "PRESS SPACE"
    INKG 4 : TEXT Centre("BEST " & Best), 166, "BEST " & Best
    IF KEYSTATE("Escape") THEN END
  UNTIL Fire()
  TRACK SFX "Start", "C-4"
  RETURN

; A game, until the last ship is lost
PlayGame:
  RANDOMIZE T
  X = 160 : Y = 150
  Score = 0 : Lives = StartLives : Level = 1 : Speed = 1
  Safe = 60                         ; frames the ship cannot be hit
  Boom = 0
  FOR I = 1 TO StarCount : GOSUB NewStar : NEXT
  FOR I = 1 TO RockCount : GOSUB NewRock : NEXT
  FOR I = 1 TO ShotCount : ShotY(I) = 0 : NEXT
  GOSUB NewSaucer
  TRACK PLAY
  DO
    WAIT VBL
    INC T
    GOSUB DrawSky
    IF KEYSTATE("Left") THEN X = X - ShipSpeed
    IF KEYSTATE("Right") THEN X = X + ShipSpeed
    IF KEYSTATE("Up") THEN Y = Y - ShipSpeed
    IF KEYSTATE("Down") THEN Y = Y + ShipSpeed
    X = MAX(8, MIN(312, X))
    Y = MAX(24, MIN(172, Y))
    SPRITE POS 1, X, Y
    SPRITE FRAME 1, (T / 4) MOD 2
    IF Safe > 0 THEN
      DEC Safe
      IF (Safe / 4) MOD 2 = 1 THEN SPRITE OFF 1 ELSE SPRITE ON 1
    END IF

    FOR I = 1 TO StarCount
      StarY(I) = StarY(I) + Speed * StarV(I)
      IF StarY(I) > 196 THEN GOSUB NewStar
      SPRITE POS 10 + I, StarX(I), StarY(I)
      SPRITE FRAME 10 + I, (T / 6 + I) MOD 4
    NEXT

    FOR I = 1 TO RockCount
      RockY(I) = RockY(I) + Speed * RockV(I)
      IF RockY(I) > 196 THEN GOSUB NewRock
      SPRITE POS 20 + I, RockX(I), RockY(I)
      SPRITE ROTATE 20 + I, T * Turn(I)
    NEXT

    SaucerY = SaucerY + Speed
    IF SaucerY > 196 THEN GOSUB NewSaucer
    SPRITE POS 50, 160 + SIN(T * 2) * 90, SaucerY
    SPRITE FRAME 50, (T / 8) MOD 2

    IF Reload > 0 THEN DEC Reload
    IF Fire() AND Reload = 0 THEN GOSUB Shoot
    FOR I = 1 TO ShotCount
      IF ShotY(I) > 0 THEN GOSUB MoveShot
    NEXT

    Caught = HITGROUP(1, "stars")
    IF Caught > 0 THEN
      Score = Score + StarPoints
      TRACK SFX "Catch", "C-4"
      I = Caught - 10
      GOSUB NewStar
    END IF

    Struck = 0
    IF Safe = 0 THEN Struck = HITGROUP(1, "rocks")
    IF Struck > 0 THEN
      GOSUB Crash
      Hit = Struck : GOSUB Gone
    END IF
    IF Safe = 0 AND TILE(1, X, (Y + Way) MOD MapHeight) >= 0 THEN GOSUB Crash
    IF Score >= Level * LevelPoints THEN INC Level : Speed = Speed + Faster : TRACK SFX "Level", "C-4"

    IF Boom > 0 THEN
      DEC Boom
      SPRITE FRAME 30, 3 - INT(Boom / 6)
      IF Boom = 0 THEN SPRITE OFF 30
    END IF

    INKG 4
    TEXT 40, 4, "SCORE " & Score
    INKG 6
    TEXT Centre("LEVEL " & Level), 4, "LEVEL " & Level
    INKG 5
    TEXT 224, 4, "SHIPS " & Lives
  LOOP UNTIL Lives = 0
  TRACK STOP
  RETURN

; The ship is hit
Crash:
  DEC Lives
  TRACK SFX "Crash", "C-4"
  Boom = 24 : SPRITE POS 30, X, Y
  Safe = 120
  RETURN

; Fires the first shot that is not already flying
Shoot:
  FOR I = 1 TO ShotCount
    IF ShotY(I) = 0 AND Reload = 0 THEN
      ShotX(I) = X : ShotY(I) = Y - 12
      Reload = 12                   ; frames before the next
      TRACK SFX "Shot", "C-4"
    END IF
  NEXT
  RETURN

; Shot I flies on, until it is off the screen or hits something
MoveShot:
  ShotY(I) = ShotY(I) - 5
  IF ShotY(I) < 12 THEN ShotY(I) = 0 : SPRITE OFF 40 + I : RETURN
  SPRITE POS 40 + I, ShotX(I), ShotY(I)
  Hit = HITGROUP(40 + I, "rocks")
  IF Hit = 0 THEN RETURN
  ShotY(I) = 0 : SPRITE OFF 40 + I
  TRACK SFX "Crash", "C-4"
  Boom = 24 : SPRITE POS 30, SPRITE#X(Hit), SPRITE#Y(Hit)
  IF Hit = 50 THEN Score = Score + SaucerPoints ELSE Score = Score + RockPoints
  GOSUB Gone
  RETURN

; The rock or the saucer that is sprite Hit is gone: another one comes
Gone:
  IF Hit = 50 THEN
    GOSUB NewSaucer
  ELSE
    J = I                           ; I may be in use: it is put back
    I = Hit - 20
    GOSUB NewRock
    I = J
  END IF
  RETURN

; The saucer: far above the screen, so that it comes now and then
NewSaucer:
  SaucerY = -100 - RND(300)
  RETURN

; Game over: how it went, until Space is pressed
GameOver:
  GOSUB HideAll
  Speed = 1
  NewBest = Score > Best
  IF NewBest THEN Best = Score : GOSUB SaveBest
  GOSUB LetGo
  REPEAT
    WAIT VBL
    GOSUB DrawSky
    INKG 7 : TEXT Centre("GAME OVER"), 64, "GAME OVER"
    INKG 4 : TEXT Centre("SCORE " & Score), 84, "SCORE " & Score
    IF NewBest THEN INKG 5 : TEXT Centre("A NEW BEST!"), 100, "A NEW BEST!"
    INKG 6 : TEXT Centre("PRESS SPACE"), 146, "PRESS SPACE"
  UNTIL Fire()
  GOSUB LetGo
  RETURN

; Star I: somewhere above the screen, to fall in
NewStar:
  StarX(I) = 44 + RND(232)
  StarY(I) = -16 - RND(120)
  StarV(I) = 0.8 + RND(60) / 100
  RETURN

; Rock I: the same, a little faster, turning one way or the other
NewRock:
  RockX(I) = 44 + RND(232)
  RockY(I) = -16 - RND(160)
  RockV(I) = 1 + RND(80) / 100
  Turn(I) = RND(6) - 3
  RETURN

; The sky: dots that fall, the slow ones darker
DrawSky:
  Way = Way - Speed
  IF Way < 0 THEN Way = Way + MapHeight
  SCROLL 1, 0, Way
  CLSG
  FOR J = 1 TO SkyCount
    SkyY(J) = SkyY(J) + Speed * SkyV(J)
    IF SkyY(J) > 180 THEN SkyY(J) = 0 : SkyX(J) = RND(320)
    INKG 2
    IF SkyV(J) > 0.6 THEN INKG 3
    IF SkyV(J) > 1.1 THEN INKG 4
    PLOT SkyX(J), SkyY(J)
  NEXT
  RETURN

; The best score, in a file beside the game (the first time there is none)
LoadBest:
  Best = 0
  ON ERROR GOTO NoBest
  OPEN IN 1, "best.txt"
  INPUT #1, Best
  CLOSE 1
BestRead:
  ON ERROR GOTO 0
  RETURN
NoBest:
  RESUME BestRead

SaveBest:
  OPEN OUT 1, "best.txt"
  PRINT #1, Best
  CLOSE 1
  RETURN

; Every sprite away
HideAll:
  SPRITE OFF 1
  FOR I = 1 TO StarCount : SPRITE OFF 10 + I : NEXT
  FOR I = 1 TO RockCount : SPRITE OFF 20 + I : NEXT
  FOR I = 1 TO ShotCount : SPRITE OFF 40 + I : NEXT
  SPRITE OFF 30
  SPRITE OFF 50
  RETURN

; Waits until Space is let go, so that one press does not count twice
LetGo:
  REPEAT : WAIT VBL : UNTIL NOT Fire()
  RETURN

; Is Space, or a controller's A, held down?
FUNCTION Fire()
  RETURN KEYSTATE("Space") OR JOYSTATE(1, "A")
END FUNCTION

; Where a text begins for its middle to be the screen's: a letter is 8 dots wide
FUNCTION Centre(A$)
  RETURN 160 - LEN(A$) * 4
END FUNCTION
