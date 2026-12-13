; Counter: an app in Basic, a program NovaOS runs in a window of its own (see the manual's Apps).
;
; APP makes the program an app: its window is its form, counter.form, which the form designer
; lays out. Each control with a name is a constant, ID_ and its name (ID_COUNT, ID_PLUS …), and a
; press on it calls PROC and its name and _Click. CONTROL TEXT and CONTROL VALUE change what a
; control shows; CONTROL(id) is its value: a box ticked, the slider's 0–1000. What is before the
; first PROC runs when the window opens.
;
; Build:  double-click counter.bas in NovaOS (built into counter.app, and opened)

APP "counter.form"

N% = 0
CONTROL VALUE ID_SPEED, 500

PROC Plus_Click
  IF CONTROL(ID_TEN) THEN N% = N% + 10 ELSE N% = N% + 1
  Show
END PROC

PROC Minus_Click
  IF CONTROL(ID_TEN) THEN N% = N% - 10 ELSE N% = N% - 1
  Show
END PROC

PROC Reset_Click
  N% = 0
  Show
END PROC

PROC Speed_Click
  CONTROL TEXT ID_SPEEDTEXT, "Speed: " & CONTROL(ID_SPEED) DIV 10 & "%"
END PROC

PROC Show
  CONTROL TEXT ID_COUNT, "Count: " & N%
END PROC
