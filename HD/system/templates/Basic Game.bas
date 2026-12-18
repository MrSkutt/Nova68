; {name}
;
; Catch the falling stars and keep away from the rocks. The arrows (or a controller's left stick)
; fly the ship; Space (or the A button) starts. Every 100 points everything falls faster.
; Esc on the title leaves.
;
; Made from Nova 68's game template, to be made your own:
;   - The pictures are the PNG files beside this one. Open one in the sprite editor (Graphics →
;     Sprite Editor) or in NovaOS's Paint, draw your own, and run again: the name tells the
;     size and the frames (ship_W16_H16_B2.png is two frames of 16 × 16).
;   - The numbers under SETTINGS change how it plays.
;   - Each part below says what it does. The manual's Basic chapters (Help → The Manual) have
;     the rest: more sprites, tile maps, music with TRACK, the mouse, and so on.

SCREEN 320, 180                     ; big pixels, as on the 16-bit machines
DOUBLE BUFFER                       ; drawn in a hidden screen, shown at WAIT VBL: nothing flickers

; ── SETTINGS ──────────────────────────────────────────────────────────
CONST StartLives = 3                ; ships at the start
CONST StarCount = 4                 ; stars falling at once (up to 10)
CONST RockCount = 4                 ; rocks falling at once (up to 10)
CONST ShipSpeed = 2.5               ; how fast the ship flies, in pixels a frame
CONST FallSpeed = 0.8               ; how fast things fall at the start
CONST Faster = 0.25                 ; how much faster at each new level
CONST LevelPoints = 100             ; points for each new level
CONST StarPoints = 10               ; points for a star
Title$ = UPPER$("{name}")

; ── PICTURES ──────────────────────────────────────────────────────────
; Sprites: 1 the ship, 10–19 the stars, 20–29 the rocks, 30 the explosion. The pictures are read
; when the program is compiled; their colours go in the palette from colour 16.
SPRITE LOAD 1, "ship_W16_H16_B2.png"
SPRITE HANDLE 1, 8, 8               ; (its middle is where it is)
IMAGE LOAD 2, "star_W16_H16_B4.png"
IMAGE LOAD 3, "rock_W16_H16_B1.png"
IMAGE LOAD 4, "boom_W16_H16_B4.png"

; The colours of the sky and the text: 1–7 (the pictures have 16 and on)
PALETTE 1, $0A0C22                  ; the night sky
PALETTE 2, $3A4270                  ; far stars
PALETTE 3, $8890C0                  ; nearer stars
PALETTE 4, $FFFFFF                  ; white
PALETTE 5, $FFD23F                  ; gold
PALETTE 6, $5FE3FF                  ; cyan
PALETTE 7, $FF5A5A                  ; red
PAPER 1

; ── THE WORLD ─────────────────────────────────────────────────────────
DIM SX(10), SY(10), SV(10)          ; the stars: where, and how fast each falls
DIM RX(10), RY(10), RV(10), RA(10), RS(10)   ; the rocks: where, how fast, their angle and turn
CONST SkyCount = 50
DIM SkyX(SkyCount), SkyY(SkyCount), SkyV(SkyCount)
FOR I = 0 TO SkyCount - 1
  SkyX(I) = RND(320) : SkyY(I) = RND(180) : SkyV(I) = 0.2 + RND(100) / 100
NEXT
FOR I = 0 TO StarCount - 1
  SPRITE 10 + I, 0, 0, 2 : SPRITE HANDLE 10 + I, 8, 8 : SPRITE GROUP 10 + I, "stars"
NEXT
FOR I = 0 TO RockCount - 1
  SPRITE 20 + I, 0, 0, 3 : SPRITE HANDLE 20 + I, 8, 8 : SPRITE GROUP 20 + I, "rocks"
NEXT
SPRITE 30, 0, 0, 4 : SPRITE HANDLE 30, 8, 8 : SPRITE ZOOM 30, 200

Best = 0
GOSUB LoadBest
Speed = FallSpeed

; ── THE GAME: the title, a game, game over, and again ─────────────────
DO
  GOSUB TitleScreen
  GOSUB PlayGame
  GOSUB GameOver
LOOP

; ── The title screen ──────────────────────────────────────────────────
TitleScreen:
  GOSUB HideAll
  Speed = FallSpeed
  GOSUB WaitLetGo
  T = 0
  REPEAT
    WAIT VBL : INC T
    GOSUB DrawSky
    SPRITE POS 1, 160, 118 + SIN(T * 4) * 3 : SPRITE FRAME 1, (T / 4) MOD 2
    INKG 5 : TEXT Centre(Title$), 40, Title$
    INKG 3 : TEXT Centre("CATCH THE STARS"), 68, "CATCH THE STARS"
    TEXT Centre("KEEP AWAY FROM THE ROCKS"), 80, "KEEP AWAY FROM THE ROCKS"
    IF (T / 30) MOD 2 = 0 THEN INKG 6 : TEXT Centre("PRESS SPACE OR FIRE"), 146, "PRESS SPACE OR FIRE"
    B$ = "BEST " + TRIM$(STR$(Best))
    INKG 4 : TEXT Centre(B$), 166, B$
    IF KEYSTATE("Escape") THEN END      ; Esc: back to NovaOS
  UNTIL Fire()
  PLAY BLIP
  RETURN

; ── A game ────────────────────────────────────────────────────────────
PlayGame:
  Score = 0 : Lives = StartLives : Level = 1 : Speed = FallSpeed
  Safe = 60 : Boom = 0              ; Safe: frames the ship cannot be hit (it blinks)
  X = 160 : Y = 150
  FOR I = 0 TO StarCount - 1 : GOSUB NewStar : NEXT
  FOR I = 0 TO RockCount - 1 : GOSUB NewRock : NEXT
  DO
    WAIT VBL : INC T
    GOSUB DrawSky

    ; The ship: flown with the arrows or the stick, kept on the screen
    IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN X = X - ShipSpeed
    IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN X = X + ShipSpeed
    IF KEYSTATE("Up") OR JOYSTATE(1, "Up") THEN Y = Y - ShipSpeed
    IF KEYSTATE("Down") OR JOYSTATE(1, "Down") THEN Y = Y + ShipSpeed
    X = MAX(8, MIN(312, X)) : Y = MAX(24, MIN(172, Y))
    SPRITE POS 1, X, Y : SPRITE FRAME 1, (T / 4) MOD 2
    IF Safe > 0 THEN
      DEC Safe
      IF (Safe / 4) MOD 2 = 1 THEN SPRITE OFF 1 ELSE SPRITE ON 1
    END IF

    ; The stars and the rocks fall; one that has fallen out comes again from the top
    FOR I = 0 TO StarCount - 1
      SY(I) = SY(I) + Speed * SV(I)
      IF SY(I) > 196 THEN GOSUB NewStar
      SPRITE POS 10 + I, SX(I), SY(I) : SPRITE FRAME 10 + I, (T / 6 + I) MOD 4
    NEXT
    FOR I = 0 TO RockCount - 1
      RY(I) = RY(I) + Speed * RV(I) : RA(I) = RA(I) + RS(I)
      IF RY(I) > 196 THEN GOSUB NewRock
      SPRITE POS 20 + I, RX(I), RY(I) : SPRITE ROTATE 20 + I, RA(I)
    NEXT

    ; A star caught: points, and a new level now and then
    S = HITGROUP(1, "stars")
    IF S > 0 THEN
      Score = Score + StarPoints : PLAY COIN
      I = S - 10 : GOSUB NewStar
      IF Score >= Level * LevelPoints THEN INC Level : Speed = Speed + Faster : PLAY POWERUP
    END IF

    ; A rock hit: a ship lost, and a moment's safety
    R = 0
    IF Safe = 0 THEN R = HITGROUP(1, "rocks")
    IF R > 0 THEN
      DEC Lives : PLAY EXPLOSION
      Boom = 1 : SPRITE POS 30, X, Y
      I = R - 20 : GOSUB NewRock
      Safe = 120
    END IF

    GOSUB Explosion
    GOSUB DrawScore
  LOOP UNTIL Lives = 0
  SPRITE OFF 1
  RETURN

; ── Game over ─────────────────────────────────────────────────────────
GameOver:
  FOR I = 0 TO 9 : SPRITE OFF 10 + I : SPRITE OFF 20 + I : NEXT   ; (the explosion plays on)
  NewBest = Score > Best
  IF NewBest THEN Best = Score : GOSUB SaveBest
  Shown = 0
  REPEAT
    WAIT VBL : INC T : INC Shown
    GOSUB DrawSky
    GOSUB Explosion
    INKG 7 : TEXT Centre("GAME OVER"), 64, "GAME OVER"
    S$ = "SCORE " + TRIM$(STR$(Score))
    INKG 4 : TEXT Centre(S$), 84, S$
    IF NewBest AND (T / 15) MOD 2 = 0 THEN INKG 5 : TEXT Centre("A NEW BEST!"), 100, "A NEW BEST!"
    IF Shown > 90 THEN INKG 6 : TEXT Centre("PRESS SPACE OR FIRE"), 146, "PRESS SPACE OR FIRE"
  UNTIL Shown > 90 AND Fire()
  RETURN

; ── The parts ─────────────────────────────────────────────────────────

; The sky: dots falling at different speeds, the far ones slower and darker
DrawSky:
  CLSG
  FOR J = 0 TO SkyCount - 1
    SkyY(J) = SkyY(J) + SkyV(J) * (0.5 + Speed)
    IF SkyY(J) > 180 THEN SkyY(J) = 0 : SkyX(J) = RND(320)
    IF SkyV(J) < 0.6 THEN INKG 2 ELSE INKG 3
    IF SkyV(J) > 1.1 THEN INKG 4
    PLOT SkyX(J), SkyY(J)
  NEXT
  RETURN

; The score, the level and the ships left, at the top
DrawScore:
  INKG 4 : TEXT 4, 4, "SCORE " + TRIM$(STR$(Score))
  INKG 6 : TEXT Centre("LEVEL " + TRIM$(STR$(Level))), 4, "LEVEL " + TRIM$(STR$(Level))
  INKG 5 : TEXT 316 - 8 * 7, 4, "SHIPS " + TRIM$(STR$(Lives))
  RETURN

; Star I: somewhere above the screen, to fall in
NewStar:
  SX(I) = 12 + RND(296) : SY(I) = -16 - RND(120) : SV(I) = 0.8 + RND(60) / 100
  RETURN

; Rock I: the same, turning as it falls
NewRock:
  RX(I) = 12 + RND(296) : RY(I) = -16 - RND(160) : RV(I) = 1 + RND(80) / 100
  RS(I) = RND(6) - 3
  RETURN

; The explosion's four pictures, then gone
Explosion:
  IF Boom > 0 THEN
    SPRITE FRAME 30, Boom / 6 : INC Boom
    IF Boom >= 24 THEN Boom = 0 : SPRITE OFF 30
  END IF
  RETURN

; Every sprite away (the title has only the ship)
HideAll:
  FOR I = 0 TO 9 : SPRITE OFF 10 + I : SPRITE OFF 20 + I : NEXT
  SPRITE OFF 30
  SPRITE ON 1
  RETURN

; Until Space or the button is let go (so that one press does not start and skip at once)
WaitLetGo:
  REPEAT : WAIT VBL : UNTIL NOT Fire()
  RETURN

; The best score, kept in a file beside the game
LoadBest:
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

; Space, Return or a controller's A: pressed
FUNCTION Fire()
  RETURN KEYSTATE("Space") OR KEYSTATE("Return") OR JOYSTATE(1, "A")
END FUNCTION

; Where a text starts for its middle to be the screen's (8 pixels a letter)
FUNCTION Centre(A$)
  RETURN 160 - LEN(A$) * 4
END FUNCTION
