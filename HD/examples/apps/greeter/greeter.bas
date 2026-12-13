; Greeter: an app in Basic that is typed into (see the manual's Basic: Apps).
;
; Its form, greeter.form, has a field: pressed, it has the cursor, and what is typed goes into it.
; PROC Name_Change comes after each change to the field named Name, PROC Name_Enter at Return.
; Name.Text is its text, and Answer.Text = … changes the label named Answer (as CONTROL TEXT
; ID_ANSWER, … does). The keys that do not go into a field come to PROC Key(C%, K%): Esc here
; closes the window.
;
; Build:  double-click greeter.bas in NovaOS (built into greeter.app, and opened)

APP "greeter.form"

PROC Hello_Click
  IF Name.Text = "" THEN Answer.Text = "Who are you?" ELSE Answer.Text = "Hello, " & Name.Text & "!"
END PROC

PROC Name_Enter
  Hello_Click
END PROC

PROC Name_Change
  Letters.Text = LEN(Name.Text) & " letters"
END PROC

PROC Key(C%, K%)
  IF K% = KEYCODE("Esc") THEN END
END PROC
