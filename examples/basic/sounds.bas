; Sound effects and samples. PLAY plays AMOS Like Basic's effects; SAM PLAY and SAM LOOP
; play WAV files, which are read when the program is compiled. Up to eight sounds play at
; once, on the sound chip's voices 24–31, beside a song.

INK 15 : CLS
PRINT "Sound effects and samples"
PRINT
PRINT "  1  LASER      5  BLIP"
PRINT "  2  EXPLOSION  6  HIT"
PRINT "  3  JUMP       7  POWERUP"
PRINT "  4  COIN"
PRINT
PRINT "  D  drums on (SAM LOOP)   S  drums off (SAM STOP)"
PRINT "  P  the drums once (SAM PLAY)"

DO
  K$ = UPPER$(INKEY$)
  IF K$ = "1" THEN PLAY LASER
  IF K$ = "2" THEN PLAY EXPLOSION
  IF K$ = "3" THEN PLAY JUMP
  IF K$ = "4" THEN PLAY COIN
  IF K$ = "5" THEN PLAY BLIP
  IF K$ = "6" THEN PLAY HIT
  IF K$ = "7" THEN PLAY POWERUP
  IF K$ = "D" THEN SAM LOOP "sounds/drums.wav"
  IF K$ = "S" THEN SAM STOP "sounds/drums.wav"
  IF K$ = "P" THEN SAM PLAY "sounds/drums.wav"
  IF K$ <> "" THEN LOCATE 1, 12 : PRINT "Last key: "; K$; "  "
  WAIT VBL
LOOP
