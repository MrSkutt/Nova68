; Pages: an app in Basic with more than one form (see the manual's Basic: Apps). Its window starts
; with pages.form, a menu; FORM "converter.form" shows another form in the window instead, the
; window its size and its title the form's, and FORM "pages.form" the menu again.
;
; Each form keeps its controls' values while another is shown: the converter's field still has
; what was typed when it is shown again. The names of all the forms' controls can be used whichever
; form is shown (Rolls.Text changes the menu's label while the dice are shown). A name that more
; than one form has, as Back here, is the control in the form shown, and PROC Back_Click is called
; by each of them. FORM$ is the file of the form shown.
;
; Build:  double-click pages.bas in NovaOS (built into pages.app, and opened)

APP "pages.form"

Rolled$ = ""
Count% = 0

PROC Converter_Click
  FORM "converter.form"
END PROC

PROC Dice_Click
  FORM "dice.form"
END PROC

PROC Back_Click
  Status.Text = "Last used: " & FORM$
  FORM "pages.form"
END PROC

PROC Celsius_Change
  F = VAL(Celsius.Text) * 9 / 5 + 32
  Result.Text = Celsius.Text & " C is " & F & " F"
END PROC

PROC Celsius_Enter
  Back_Click
END PROC

PROC Roll_Click
  N% = INT(RND(6)) + 1
  INC Count%
  Rolled.Text = "You rolled " & N%
  IF Rolled$ = "" THEN Rolled$ = "Roll " & Count% & ": " & N% ELSE Rolled$ = "Roll " & Count% & ": " & N% & "|" & Rolled$
  History.Text = Rolled$
  Rolls.Text = Count% & " rolls of the dice"
END PROC
