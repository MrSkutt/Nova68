; Sound effects and samples. PLAY plays AMOS Like Basic's effects; SAM PLAY and SAM LOOP
; play WAV files; TRACK SFX plays the instruments of a tracker sound bank. All of them are
; made when the program is compiled. Up to eight sounds play at once, on the sound chip's
; voices 24–31, beside a song.

TRACK SFX LOAD "sounds/sfx.amostrk"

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
PRINT
PRINT "TRACK SFX, from the tracker:"
PRINT "  J  Jump   B  Bonk    F  Fall   C  Coin   X  Explosion  L  Laser"
PRINT "  U  Powerup  O  Ouch  I  Blip   T  Step   M  Complete"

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
  IF K$ = "J" THEN TRACK SFX "Jump", "C-4"
  IF K$ = "B" THEN TRACK SFX "Bonk", "C-4"
  IF K$ = "F" THEN TRACK SFX "Fall", "C-5"
  IF K$ = "C" THEN TRACK SFX "Coin", "B-5"
  IF K$ = "X" THEN TRACK SFX "Explosion", "C-4"
  IF K$ = "L" THEN TRACK SFX "Laser", "C-5"
  IF K$ = "U" THEN TRACK SFX "Powerup", "C-4"
  IF K$ = "O" THEN TRACK SFX "Ouch", "C-4"
  IF K$ = "I" THEN TRACK SFX "Blip", "C-5"
  IF K$ = "T" THEN TRACK SFX "Step", "C-3"
  IF K$ = "M" THEN TRACK SFX "Complete", "C-4"
  IF K$ <> "" THEN LOCATE 17, 1 : PRINT "Last key: "; K$; "  "
  WAIT VBL
LOOP
