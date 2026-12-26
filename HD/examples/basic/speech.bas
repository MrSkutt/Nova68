; Speech: SAY turns English words into speech when the program is compiled, with the
; rules of 1976 that the old speech programs used. Words it reads wrong can be written as
; phonemes in brackets: SAY "[HH EH L OW]". Each SAY plays on one of voices 24–31.

INK 15 : CLS
PRINT "Speech"
PRINT
PRINT "  1  Hello"
PRINT "  2  Welcome to the bunker"
PRINT "  3  Warning, battery low"
PRINT "  4  Is anybody there?"
PRINT "  5  The numbers 1 to 10"
PRINT "  6  In phonemes"
PRINT

SAY "Hello. I am Nova sixty eight."

DO
  K$ = UPPER$(INKEY$)
  IF K$ = "1" THEN SAY "Hello. I am Nova sixty eight."
  IF K$ = "2" THEN SAY "Welcome to the bunker, June. The lights are green."
  IF K$ = "3" THEN SAY "Warning! Battery low."
  IF K$ = "4" THEN SAY "Is anybody there?"
  IF K$ = "5" THEN SAY "1, 2, 3, 4, 5, 6, 7, 8, 9, 10."
  IF K$ = "6" THEN SAY "[DH IH S _ IH Z _ AX _ R OW B AA T]"
  WAIT VBL
LOOP
