; Sketch: an app in Basic that is drawn on with the mouse (see the manual's Basic: Apps).
;
; PROC Press(X%, Y%, B%) comes for a press where there is no control: B% 1 the button (5 a
; double-click), 2 the right one (or Ctrl+click). PROC Drag(X%, Y%) comes each frame the button
; is held after it, the pointer where it is: each step is kept as a line, and PROC Draw draws them
; all. The right button opens a menu at the pointer (POPUP); the item chosen comes to
; PROC Menu(N%), from 1, its lines ("-") not counted. The paper is white and the inks are of
; NovaOS's colour cube (76 + R * 30 + G * 5 + B), so that a drawing stays as it is whatever the
; look chosen in the Control Panel.
;
; Build:  double-click sketch.bas in NovaOS (built into sketch.app, and opened)

APP "sketch.form"

Most% = 2000
DIM X1%(Most%), Y1%(Most%), X2%(Most%), Y2%(Most%), C%(Most%)
Lines% = 0
Ink% = 76

PROC Draw
  INKG 255 : BAR 0, 0, SCREEN WIDTH - 1, 213
  FOR I% = 0 TO Lines% - 1
    INKG C%(I%) : LINE X1%(I%), Y1%(I%), X2%(I%), Y2%(I%)
  NEXT
  INKG 12 : LINE 0, 214, SCREEN WIDTH - 1, 214
END PROC

PROC Press(X%, Y%, B%)
  IF B% = 2 THEN
    POPUP "Black", "Red", "Green", "Blue", "-", "Clear"
  ELSE
    LastX% = X% : LastY% = Y%
    Add(X%, Y%)
  END IF
END PROC

PROC Drag(X%, Y%)
  IF X% <> LastX% OR Y% <> LastY% THEN Add(X%, Y%)
END PROC

PROC Add(X%, Y%)
  IF Lines% < Most% AND Y% < 214 THEN
    X1%(Lines%) = LastX% : Y1%(Lines%) = LastY% : X2%(Lines%) = X% : Y2%(Lines%) = Y%
    C%(Lines%) = Ink%
    Lines% = Lines% + 1
    FORM REDRAW
  END IF
  LastX% = X% : LastY% = Y%
END PROC

PROC Menu(N%)
  SELECT CASE N%
    CASE 1 : Ink% = 76
    CASE 2 : Ink% = 76 + 5 * 30
    CASE 3 : Ink% = 76 + 0 * 30 + 4 * 5 + 1
    CASE 4 : Ink% = 76 + 0 * 30 + 2 * 5 + 4
    CASE 5 : Lines% = 0 : FORM REDRAW
  END SELECT
END PROC
