; Speech: SAY speaks English words, with the rules of 1976 that the old speech programs
; used; words it reads wrong can be written as phonemes in brackets: SAY "[HH EH L OW]".
; The words can be any string, made as the program runs. SAY VOICE pitch, speed, throat,
; melody changes the voice (SAY VOICE alone: the default one). SAY VOICE "Eleanor" is a
; modern one, easy to understand; a number after her name is her speed. Each SAY plays on
; one of voices 24–31.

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
  PRINT
  PRINT "  Voices:  N normal   D deep   C child   R robot   S slow"
  PRINT "           E Eleanor, a modern one"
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
  IF K$ = "N" THEN SAY VOICE : SAY "This is my own voice."
  IF K$ = "D" THEN SAY VOICE 70, 0.9, 0.9 : SAY "I am the voice from the cellar."
  IF K$ = "C" THEN SAY VOICE 260, 1.1, 1.25, 1.4 : SAY "Can we go to the hill?"
  IF K$ = "R" THEN SAY VOICE 100, 1, 1, 0 : SAY "I am a robot. Take me to your leader."
  IF K$ = "S" THEN SAY VOICE 110, 0.6 : SAY "Very, slowly, now."
  IF K$ = "E" THEN SAY VOICE "Eleanor" : SAY "Hello. I am Eleanor. I can say your words too."
  IF K$ = "T" THEN
    PRINT
    INPUT "Say: ", A$
    SAY A$
    Menu
  ENDIF
  WAIT VBL
LOOP
