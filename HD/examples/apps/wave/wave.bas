; Wave: an app in Basic that draws in its window (see the manual's Basic: Apps).
;
; PROC Draw is called each time NovaOS draws the window: PLOT, LINE, BOX, BAR, CIRCLE, FILL,
; TEXT and the rest draw on the window's contents, 0, 0 their top left, and the form's controls
; are drawn over what it drew. SCREEN WIDTH and SCREEN HEIGHT are the contents' size there.
; FORM REDRAW asks for it to be drawn again; here a control's PROC changes what is drawn, and
; PROC Tick moves the wave on while Moving is ticked.
;
; Colours are NovaOS's: 2 a window's inside (white, or dark in a dark look), 7 its text, 8 dim
; text, 9 the accent, 19 red, 24 green, 36 yellow, which the look chosen in the Control Panel
; gives; and 76 + R * 30 + G * 5 + B any of its 180 others (R and G 0-5, B 0-4), the same in
; every look: 255 white, 76 black.
;
; Build:  double-click wave.bas in NovaOS (built into wave.app, and opened)

APP "wave.form"

Phase% = 0
Freq.Value = 250
Grid.Value = 1

PROC Draw
  W% = SCREEN WIDTH - 16
  H% = 160
  Mid% = 8 + H% / 2
  Waves% = 1 + Freq.Value * 9 DIV 1000
  INKG 76 + 0 * 30 + 1 * 5 + 2 : BAR 8, 8, 7 + W%, 7 + H%
  IF Grid.Value THEN
    INKG 76 + 0 * 30 + 2 * 5 + 3
    FOR X% = 8 TO 7 + W% STEP 24
      LINE X%, 8, X%, 7 + H%
    NEXT
    FOR Y% = Mid% - 72 TO Mid% + 72 STEP 24
      LINE 8, Y%, 7 + W%, Y%
    NEXT
  END IF
  INKG 8 : LINE 8, Mid%, 7 + W%, Mid%
  INKG 76 + 5 * 30 + 4 * 5 + 1
  LastY% = Mid%
  FOR X% = 0 TO W% - 1
    A = X% * 360 * Waves% / W% + Phase%
    SELECT CASE Shape.Value
      CASE 0 : V = SIN(A)
      CASE 1 : IF SIN(A) >= 0 THEN V = 1 ELSE V = -1
      CASE 2 : V = (INT(A) MOD 360) / 180 - 1
    END SELECT
    Y% = Mid% - V * 64
    IF X% = 0 THEN LastY% = Y%
    LINE 7 + X%, LastY%, 8 + X%, Y%
    LastY% = Y%
  NEXT
  INKG 255 : TEXT 14, 12, Shape.Text & ", " & Waves% & " waves"
  INKG 7 : BOX 7, 7, 8 + W%, 8 + H%
END PROC

PROC Shape_Click
  FORM REDRAW
END PROC

PROC Grid_Click
  FORM REDRAW
END PROC

PROC Freq_Click
  FreqText.Text = "Waves: " & (1 + Freq.Value * 9 DIV 1000)
  FORM REDRAW
END PROC

PROC Tick
  IF Moving.Value THEN
    Phase% = (Phase% + 6) MOD 360
    FORM REDRAW
  END IF
END PROC
