; A new app in Basic: Alt+X builds it and opens it, a window of its own in NovaOS (a
; double-click on {name}.bas does too).
;
; Its window is its form, {name}.form beside it: a double-click on that opens the form
; designer, which places the controls and names them. Each control with a name is a
; constant, ID_ and its name (ID_MESSAGE, ID_HELLO), and a press on a button calls PROC
; and its name and _Click, where its code goes. CONTROL TEXT changes what a control
; shows, CONTROL(id) is its value (a box ticked, a slider from 0 to 1000). What is
; before the first PROC runs when the window opens. The manual's Apps tells the rest.

APP "{name}.form"

N% = 0

PROC Hello_Click
  N% = N% + 1
  CONTROL TEXT ID_MESSAGE, "Presses: " & N%
END PROC
