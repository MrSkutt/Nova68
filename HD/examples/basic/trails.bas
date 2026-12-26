; Trails: a game for two on two machines, joined by the link cable (OPEN NET of "link://trails").
; Start Nova 68 twice and run this in both: the first waits for the second. Each steers a trail
; with the arrow keys (or the d-pad); the one who runs into a wall or a trail loses the round.
; First to five.
;
; The machines send each other their keys every frame, three frames ahead, and each works out the
; whole game from both: the same keys give the same game, so the two screens never differ.

CONST W = 160 : CONST H = 82 : CONST CELL = 4 : CONST TOP = 24     ; the field: cells, and where it starts
CONST AHEAD = 3 : CONST PACE = 3 : CONST WINS = 5                   ; keys sent ahead; frames a cell; rounds to win
DIM Field%(W - 1, H - 1)
DIM Keys%(1, 15)
DIM X%(1), Y%(1), Dir%(1), Turn%(1), Score%(1), Crashed%(1)
DIM DX%(4) = [0, 0, 1, 0, -1]
DIM DY%(4) = [0, -1, 0, 1, 0]

PALETTE 200, $FF8A3D : PALETTE 201, $FFE0B0 : PALETTE 202, $3DA5FF : PALETTE 203, $C8E8FF
PALETTE 204, $4A5060 : PALETTE 205, $0C1018 : PALETTE 206, $E8ECF4 : PALETTE 207, $8890A0
BACKDROP $0C1018

Begin:
INKG 205 : BAR 0, 0, 639, 359
INKG 206 : Middle "TRAILS", 140
INKG 207 : Middle "Waiting for the other machine...", 170
Middle "Start Nova 68 once more and run trails there too.", 186
OPEN NET 1, "link://trails"

; Who is who: each sends a number of its own, and the larger one is orange, on the left
REPEAT
  Mine% = (MILLIS() MOD 100000) * 1000 + RND(999)
  PRINT #1, Mine%
  REPEAT : WAIT VBL : UNTIL LOC(1) > 0 OR EOF(1)
  IF EOF(1) THEN GOTO Gone
  INPUT #1, Theirs%
UNTIL Mine% <> Theirs%
IF Mine% > Theirs% THEN Me = 0 ELSE Me = 1
Other = 1 - Me

Score%(0) = 0 : Score%(1) = 0
F% = 0 : Sent% = AHEAD : Got% = AHEAD
FOR I = 0 TO 15 : Keys%(0, I) = 0 : Keys%(1, I) = 0 : NEXT
NewRound

DO
  WAIT VBL
  ; my key for the frame AHEAD from now: sent, and kept
  IF Sent% < F% + AHEAD THEN
    Want = 0
    IF KEYSTATE("Up") OR JOYSTATE(1, "Up") THEN Want = 1
    IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN Want = 2
    IF KEYSTATE("Down") OR JOYSTATE(1, "Down") THEN Want = 3
    IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN Want = 4
    Keys%(Me, Sent% MOD 16) = Want
    PRINT #1, Want
    INC Sent%
  END IF
  ; the other's, as they come
  WHILE LOC(1) > 0
    INPUT #1, K%
    Keys%(Other, Got% MOD 16) = K%
    INC Got%
  WEND
  IF EOF(1) THEN GOTO Gone
  ; a frame of the game, when both keys for it are here (else it waits for the other)
  IF Got% > F% AND Sent% > F% THEN
    Frame
    INC F%
  END IF
LOOP

Gone:
CLOSE 1
INKG 205 : BAR 0, 0, 639, 359
INKG 207 : Middle "The other machine has gone.", 170
WAIT 2000
GOTO Begin

; One frame of the game, the same on both machines
PROC Frame
  SELECT CASE Phase
  CASE 0                                      ; counting down
    IF Clock MOD 60 = 0 THEN
      INKG 205 : BAR 280, 150, 360, 170
      INKG 206 : Middle STR$(3 - Clock DIV 60), 156
      PLAY BLIP
    END IF
    INC Clock
    IF Clock = 180 THEN
      Phase = 1 : Clock = 0
      INKG 205 : BAR 280, 150, 360, 170 : BAR 100, 196, 540, 210
    END IF
  CASE 1                                      ; playing
    FOR P = 0 TO 1
      K = Keys%(P, F% MOD 16)
      IF K > 0 AND (K + 1) MOD 4 + 1 <> Dir%(P) THEN Turn%(P) = K
    NEXT
    INC Clock
    IF Clock MOD PACE = 0 THEN Move
  CASE 2                                      ; a round is over
    INC Clock
    IF Clock = 150 THEN
      IF Score%(0) = WINS OR Score%(1) = WINS THEN Score%(0) = 0 : Score%(1) = 0
      NewRound
    END IF
  END SELECT
END PROC

; Both trails a cell on, and whether they ran into something
PROC Move
  FOR P = 0 TO 1
    IF Turn%(P) > 0 THEN Dir%(P) = Turn%(P)
    INKG 200 + P * 2 : Cell X%(P), Y%(P)
    X%(P) = X%(P) + DX%(Dir%(P)) : Y%(P) = Y%(P) + DY%(Dir%(P))
    Crashed%(P) = 0
    IF X%(P) < 0 OR X%(P) >= W OR Y%(P) < 0 OR Y%(P) >= H THEN
      Crashed%(P) = 1
    ELSE IF Field%(X%(P), Y%(P)) THEN
      Crashed%(P) = 1
    END IF
  NEXT
  IF X%(0) = X%(1) AND Y%(0) = Y%(1) THEN Crashed%(0) = 1 : Crashed%(1) = 1
  FOR P = 0 TO 1
    IF Crashed%(P) = 0 THEN Field%(X%(P), Y%(P)) = 1 : INKG 201 + P * 2 : Cell X%(P), Y%(P)
  NEXT
  IF Crashed%(0) OR Crashed%(1) THEN
    Phase = 2 : Clock = 0
    PLAY EXPLOSION
    IF Crashed%(0) AND Crashed%(1) THEN
      T$ = "Both ran into it."
    ELSE IF Crashed%(1) THEN
      INC Score%(0) : T$ = "Orange takes the round."
    ELSE
      INC Score%(1) : T$ = "Blue takes the round."
    END IF
    IF Score%(0) = WINS THEN T$ = "Orange wins!"
    IF Score%(1) = WINS THEN T$ = "Blue wins!"
    ShowScore
    INKG 205 : BAR 160, 166, 480, 186
    INKG 206 : Middle T$, 172
  END IF
END PROC

PROC NewRound
  FOR I = 0 TO W - 1 : FOR J = 0 TO H - 1 : Field%(I, J) = 0 : NEXT : NEXT
  INKG 205 : BAR 0, 0, 639, 359
  INKG 204 : BOX 0, TOP - 2, 639, TOP + H * CELL + 1
  X%(0) = 30 : Y%(0) = H / 2 : Dir%(0) = 2 : Turn%(0) = 0
  X%(1) = W - 31 : Y%(1) = H / 2 : Dir%(1) = 4 : Turn%(1) = 0
  FOR P = 0 TO 1 : Field%(X%(P), Y%(P)) = 1 : INKG 201 + P * 2 : Cell X%(P), Y%(P) : NEXT
  ShowScore
  INKG 207
  IF Me = 0 THEN Middle "You are orange, on the left", 200 ELSE Middle "You are blue, on the right", 200
  Phase = 0 : Clock = 0
END PROC

PROC ShowScore
  INKG 205 : BAR 0, 0, 639, TOP - 4
  INKG 200 : TEXT 8, 6, "ORANGE " & STR$(Score%(0))
  INKG 202 : TEXT 632 - TEXT WIDTH("BLUE " & STR$(Score%(1))), 6, "BLUE " & STR$(Score%(1))
  INKG 207 : Middle "First to " & STR$(WINS), 6
END PROC

PROC Cell(CX, CY)
  BAR CX * CELL, TOP + CY * CELL, CX * CELL + CELL - 1, TOP + CY * CELL + CELL - 1
END PROC

PROC Middle(T$, TY)
  TEXT (640 - TEXT WIDTH(T$)) / 2, TY, T$
END PROC
