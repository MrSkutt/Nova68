; Files and ON ERROR: a high score list kept in hiscore.txt, on the machine's drive (the
; program's folder). The first time there is no file: ON ERROR catches that, and the
; list starts empty. Run it a few times and the list grows.

DIM Name$(10), Score(10)
Count = 0

ON ERROR GOTO NoFile
OPEN IN 1, "hiscore.txt"
WHILE NOT EOF(1) AND Count < 10
  INPUT #1, Name$(Count), Score(Count)
  INC Count
WEND
CLOSE 1
Loaded:
ON ERROR GOTO 0

INK 15 : CLS
PRINT "High scores"
PRINT
GOSUB ShowList
PRINT
INPUT "Your name: "; N$
RANDOMIZE MILLIS                ; how long the typing took
S = INT(RND(10000))
PRINT "You scored "; S; "!"

; In at its place, the lowest falls off the end
P = 0
WHILE P < Count
  IF Score(P) < S THEN EXIT
  INC P
WEND
IF P < 10 THEN
  FOR I = MIN(Count, 9) TO P + 1 STEP -1
    Name$(I) = Name$(I - 1) : Score(I) = Score(I - 1)
  NEXT
  Name$(P) = N$ : Score(P) = S
  Count = MIN(Count + 1, 10)
END IF

OPEN OUT 1, "hiscore.txt"
FOR I = 0 TO Count - 1
  PRINT #1, Name$(I)
  PRINT #1, Score(I)
NEXT
CLOSE 1

PRINT
GOSUB ShowList
PRINT
PRINT "Saved in hiscore.txt. Run it again!"
END

ShowList:
  IF Count = 0 THEN PRINT "  (none yet)" : RETURN
  FOR I = 0 TO Count - 1
    PRINT "  "; I + 1; ". "; Name$(I), Score(I)
  NEXT
  RETURN

NoFile:
  RESUME Loaded
