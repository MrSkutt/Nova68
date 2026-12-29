; Trails: a game for two on two machines, joined by a link (OPEN NET of "link://trails"). Each steers
; a trail with the arrow keys (or the d-pad); the one who runs into a wall or a trail loses the round.
; First to five.
;
; The two who give the same room meet: with no server on one computer (start Nova 68 twice and run this
; in both), with one over the internet, through its relay.
;
; The machines send each other their keys every frame, some frames ahead, and each works out the
; whole game from both: the same keys give the same game, so the two screens never differ. How far
; ahead is as long as a line is on its way between them, which they measure before they begin.

CONST W = 160 : CONST H = 82 : CONST CELL = 4 : CONST TOP = 24     ; the field: cells, and where it starts
CONST PACE = 3 : CONST WINS = 5                                     ; frames a cell; rounds to win
CONST MOST = 30 : CONST PINGS = 8                                   ; frames ahead at most; how often it is measured
CONST HELLO$ = "TRAILS2"                                            ; what this version says first
DIM Field%(W - 1, H - 1)
DIM Keys%(1, 63)                                                    ; (twice MOST and some: the other may be as far ahead)
DIM X%(1), Y%(1), Dir%(1), Turn%(1), Score%(1), Crashed%(1)
DIM DX%(4) = [0, 0, 1, 0, -1]
DIM DY%(4) = [0, -1, 0, 1, 0]

PALETTE 200, $FF8A3D : PALETTE 201, $FFE0B0 : PALETTE 202, $3DA5FF : PALETTE 203, $C8E8FF
PALETTE 204, $4A5060 : PALETTE 205, $0C1018 : PALETTE 206, $E8ECF4 : PALETTE 207, $8890A0
BACKDROP $0C1018

; The room and the server as they were last
ON ERROR RESUME NEXT                                                ; (none yet: both stay blank)
OPEN IN 2, "trails.net"
INPUT #2, Room$, Server$
CLOSE 2
ON ERROR GOTO 0

Begin:
Ahead% = 0
INKG 205 : BAR 0, 0, 639, 359
FOR I = 0 TO 1                                                      ; two trails for a picture
  INKG 200 + I * 2
  BAR 60 + I * 400, 118, 179 + I * 400, 121 : BAR 60 + I * 516, 60, 63 + I * 516, 121
  INKG 201 + I * 2 : BAR 176 + I * 284, 118, 179 + I * 284, 121
NEXT
INKG 206 : Middle "TRAILS", 116
INKG 207
TEXT 160, 160, "Room" : TEXT 160, 184, "Server"
Middle "Both give the same room and meet. Return goes on.", 220
Middle "No server: Nova 68 once more on this computer (on the web: its server).", 236
IF Why$ <> "" THEN INKG 200 : Middle Why$, 272
INKG 206 : TEXT 224, 184, Server$
Room$ = Ask$(160, Room$, 16)
Server$ = Ask$(184, Server$, 40)
ON ERROR RESUME NEXT
OPEN OUT 2, "trails.net"
PRINT #2, Room$
PRINT #2, Server$
CLOSE 2
ON ERROR GOTO Broke
INKG 205 : BAR 0, 216, 639, 359
INKG 207 : Middle "Waiting for the other...", 220 : Middle "Esc: back", 236
OPEN NET 1, Address$()

; Who is who: each sends a number of its own, and the larger one is orange, on the left
REPEAT
  Mine% = (MILLIS() MOD 100000) * 1000 + RND(999)
  PRINT #1, HELLO$ & " " & Mine%
  REPEAT : WAIT VBL : UNTIL LOC(1) > 0 OR EOF(1) OR KEYSTATE("Esc")
  IF LOC(1) = 0 THEN
    IF EOF(1) THEN PRINT #1, ""                                     ; (nobody was there: the error says why)
    Why$ = "" : GOTO Out
  END IF
  INPUT #1, L$
  IF WORD$(L$, 1) <> HELLO$ THEN Why$ = "Another version of Trails is there." : GOTO Out
  Theirs% = VAL(WORD$(L$, 2))
UNTIL Mine% <> Theirs%
IF Mine% > Theirs% THEN Me = 0 ELSE Me = 1
Other = 1 - Me

; How long a line is on its way: P and the time to the other, who sends it back as Q; then how many
; frames ahead that makes, A. The larger of the two is what both use
Back = 0 : Slow% = 0 : Mine% = 0 : Theirs% = 0
PRINT #1, "P " & INT(MILLIS())
REPEAT
  WAIT VBL
  WHILE LOC(1) > 0 AND Theirs% = 0
    INPUT #1, L$
    N% = VAL(WORD$(L$, 2))
    SELECT CASE LEFT$(L$, 1)
    CASE "P"
      PRINT #1, "Q " & N%
    CASE "Q"
      Slow% = MAX(Slow%, INT(MILLIS()) - N%)
      INC Back
      IF Back < PINGS THEN
        PRINT #1, "P " & INT(MILLIS())
      ELSE
        Mine% = MIN(MOST, 3 + Slow% * 30 DIV 1000)                  ; (half of it, there and back, in frames)
        PRINT #1, "A " & Mine%
      END IF
    CASE "A"
      Theirs% = N%                                                  ; (what comes after it is keys)
    END SELECT
  WEND
  IF EOF(1) THEN GOTO Gone
UNTIL Mine% > 0 AND Theirs% > 0
Ahead% = MAX(Mine%, Theirs%)

Score%(0) = 0 : Score%(1) = 0
F% = 0 : Sent% = Ahead% : Got% = Ahead%
FOR I = 0 TO 63 : Keys%(0, I) = 0 : Keys%(1, I) = 0 : NEXT
NewRound

DO
  WAIT VBL
  ; my key for the frame Ahead% from now: sent, and kept
  IF Sent% < F% + Ahead% THEN
    Want = 0
    IF KEYSTATE("Up") OR JOYSTATE(1, "Up") THEN Want = 1
    IF KEYSTATE("Right") OR JOYSTATE(1, "Right") THEN Want = 2
    IF KEYSTATE("Down") OR JOYSTATE(1, "Down") THEN Want = 3
    IF KEYSTATE("Left") OR JOYSTATE(1, "Left") THEN Want = 4
    Keys%(Me, Sent% MOD 64) = Want
    PRINT #1, Want
    INC Sent%
  END IF
  ; the other's, as they come
  WHILE LOC(1) > 0
    INPUT #1, K%
    Keys%(Other, Got% MOD 64) = K%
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
Why$ = "The other has gone."
Out:
ON ERROR RESUME NEXT
CLOSE 1
ON ERROR GOTO 0
WHILE INKEY$ <> "" : WEND
GOTO Begin

Broke:                                                              ; no such server, a link that broke …
IF Ahead% > 0 THEN Why$ = "The other has gone." ELSE Why$ = "Not connected: " & ERR$
RESUME Out

; A line typed at TY, V$ there from the start; Return ends it
FUNCTION Ask$(TY, V$, Longest)
  LOCAL C$
  DO
    INKG 205 : BAR 220, TY - 3, 560, TY + 11
    INKG 204 : BOX 220, TY - 3, 560, TY + 11
    INKG 206 : TEXT 224, TY, V$ & "_"
    REPEAT : WAIT VBL : C$ = INKEY$ : UNTIL C$ <> ""
    IF C$ = CHR$(13) OR C$ = CHR$(10) THEN EXIT DO
    IF C$ = CHR$(8) THEN
      IF LEN(V$) > 0 THEN V$ = LEFT$(V$, LEN(V$) - 1)
    ELSE IF C$ >= " " AND LEN(V$) < Longest THEN
      V$ = V$ & C$
    END IF
  LOOP
  INKG 205 : BAR 220, TY - 3, 560, TY + 11
  INKG 206 : TEXT 224, TY, V$
  RETURN V$
END FUNCTION

; link://[server/]trails[-room]: small letters, digits and - are what a link's name can have
FUNCTION Address$()
  LOCAL A$, C$, I
  A$ = TRIM$(Server$)
  I = INSTR(A$, "//") : IF I > 0 THEN A$ = MID$(A$, I + 2)          ; (copied from a browser)
  I = INSTR(A$, "/") : IF I > 0 THEN A$ = LEFT$(A$, I - 1)
  IF A$ <> "" THEN A$ = A$ & "/"
  A$ = "link://" & A$ & "trails"
  IF Room$ <> "" THEN A$ = A$ & "-"
  FOR I = 1 TO LEN(Room$)
    C$ = LOWER$(MID$(Room$, I, 1))
    IF INSTR("abcdefghijklmnopqrstuvwxyz0123456789", C$) = 0 THEN C$ = "-"
    A$ = A$ & C$
  NEXT
  RETURN A$
END FUNCTION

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
      K = Keys%(P, F% MOD 64)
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
