; Greeter: an app in Basic that is typed into (see the manual's Basic: Apps).
;
; Its form, greeter.form, has a field: pressed, it has the cursor, and what is typed goes into it.
; PROC Name_Change comes after each change to the field named Name, PROC Name_Enter at Return;
; CONTROL$(ID_NAME) is its text. The keys that do not go into a field come to PROC Key(C%, K%):
; Esc here closes the window.
;
; Build:  double-click greeter.bas in NovaOS (built into greeter.app, and opened)

APP "greeter.form"

PROC Hello_Click
  N$ = CONTROL$(ID_NAME)
  IF N$ = "" THEN CONTROL TEXT ID_ANSWER, "Who are you?" ELSE CONTROL TEXT ID_ANSWER, "Hello, " & N$ & "!"
END PROC

PROC Name_Enter
  Hello_Click
END PROC

PROC Name_Change
  CONTROL TEXT ID_LETTERS, LEN(CONTROL$(ID_NAME)) & " letters"
END PROC

PROC Key(C%, K%)
  IF K% = KEYCODE("Esc") THEN END
END PROC
