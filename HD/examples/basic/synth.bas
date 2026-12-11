; Music with the synth, as in AMOS Like Basic: four channels, each with its own sound, and
; the melodies as notes in text. A lead with pulse width modulation, vibrato and echo, a
; bass whose filter opens on every note and sweeps up each lap, chords as an arpeggio
; that changes between minor and major with effects in the notes, and drums. The bars show
; the pitch of each channel, read from the sound chip (channel n is voice 15 + n).

PLAY BPM 150

PLAY WAVE 1, "Pulse"
PLAY PULSE 1, 25, 20, 1.5
PLAY ADSR 1, 5, 200, 70, 250
PLAY VIBRATO 1, 18, 5.5
PLAY ECHO 1, 30, 357, 40
PLAY VOLUME 1, 0.16
PLAY PAN 1, 20

PLAY WAVE 2, "Sawtooth"
PLAY ADSR 2, 2, 0, 100, 60
PLAY FILTER 2, "LOW", 180, 60
PLAY FILTERENV 2, 2200, 2, 160
PLAY VOLUME 2, 0.2

PLAY WAVE 3, "Square"
PLAY ARP 3, "0 3 7 12", 40
PLAY ADSR 3, 2, 300, 40, 200
PLAY VOLUME 3, 0.08
PLAY PAN 3, -40

PLAY WAVE 4, "Drums"
PLAY VOLUME 4, 0.3

Lead$ = "E5:8 G5 A5:4 G5:8 E5 D5:4 E5:8 C5:4. R:8 A4:8 C5:4 D5:4 E5:8 D5 C5:4 A4:4 G4:2 R:2 "
Lead$ = Lead$ + "E5:8 G5 A5:4 C6:8 B5 A5:4 G5:8 E5:4. R:8 D5:8 E5 G5 A5:4 G5:8 E5 D5:4 C5:4 A4:1"
Bass$ = "{CUT 180; SWEEP 900, 6000} A2:8 A2 A3 A2 A2 A3 A2 G2 F2 F2 F3 F2 F2 F3 F2 E2 C3 C3 C4 C3 C3 C4 C3 C3 G2 G2 G3 G2 G2 G3 G2 B2"
Chords$ = "{ARP 0 3 7 12} A4:1 {ARP 0 4 7 12} F4 C4 G4"
Drums$ = "BD:8 HH SD HH BD BD SD HH BD:8 HH SD HH BD HH SD OH"

PLAY LOOP 1, Lead$
PLAY LOOP 2, Bass$
PLAY LOOP 3, Chords$
PLAY LOOP 4, Drums$

INK 15 : CLS
PRINT "Four channels of the synth: lead, bass, arpeggio and drums"
PALETTE 40, $F0D060 : PALETTE 41, $60E0A0 : PALETTE 42, $60A0F0 : PALETTE 43, $F06080
DOUBLE BUFFER
DO
  CLSG : LOCATE 1, 1 : PRINT "Four channels of the synth: lead, bass, arpeggio and drums"
  FOR C = 1 TO 3
    P = LEEK($FF030000 + (15 + C) * 256 + 4) / 65536
    H = MAX(0, (P - 30) * 5)
    INKG 39 + C : BAR 60 + C * 120, 330 - H, 150 + C * 120, 330
  NEXT
  ; the drums: a flash on each hit
  IF LEEK($FF030000 + 19 * 256 + $88) < 1500 THEN INKG 43 : BAR 40, 300, 120, 330
  WAIT VBL
LOOP
