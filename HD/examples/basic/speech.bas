; Speech: SAY speaks English words, with the rules of 1976 that the old speech programs
; used; words it reads wrong can be written as phonemes in brackets: SAY "[HH EH L OW]".
; The words can be any string, made as the program runs. Each SAY plays on one of
; voices 24–31.

PROC Menu
  CLS
  PRINT "Speech"
  PRINT
  PRINT "  1  Hello"
  PRINT "  2  Welcome to the bunker"
  PRINT "  3  Warning, battery low"
  PRINT "  4  Is anybody there?"
  PRINT "  5  Count to ten"
  PRINT "  6  In phonemes"
  PRINT "  T  Type something to say"
END PROC

INK 15
Menu
SAY "Hello. I am Nova sixty eight."

DO
  K$ = UPPER$(INKEY$)
  IF K$ = "1" THEN SAY "Hello. I am Nova sixty eight."
  IF K$ = "2" THEN SAY "Welcome to the bunker, June. The lights are green."
  IF K$ = "3" THEN SAY "Warning! Battery low."
  IF K$ = "4" THEN SAY "Is anybody there?"
  IF K$ = "5" THEN
    FOR I = 1 TO 10
      SAY STR$(I)
      WAIT 600
    NEXT
  ENDIF
  IF K$ = "6" THEN SAY "[DH IH S _ IH Z _ AX _ R OW B AA T]"
  IF K$ = "T" THEN
    PRINT
    INPUT "Say: ", A$
    SAY A$
    Menu
  ENDIF
  WAIT VBL
LOOP
