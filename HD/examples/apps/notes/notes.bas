; Notes: an app in Basic whose forms have windows of their own (see the manual's Basic: Apps).
;
; Its window is notes.form, a list of notes. New Note… opens note.form as a dialog, FORM DIALOG:
; a window of its own in front of the app's, which waits while it is open (a press on it beeps and
; brings the dialog forward). About opens about.form beside it, FORM OPEN, and the app goes on.
; Print prints the notes (LPRINT, then LPRINT END: named as its window, and watched in the Printer).
; FORM CLOSE closes the window whose button called it. Each form's controls can be used from any
; of its windows: Ok_Click, in the dialog, reads the dialog's field and fills the first window's
; list.
;
; Build:  double-click notes.bas in NovaOS (built into notes.app, and opened)

APP "notes.form"

All$ = ""
N% = 0

PROC Add_Click
  Text.Text = ""
  FORM DIALOG "note.form"
END PROC

PROC Print_Click
  LPRINT CHR$(27); "E"; "Notes"; CHR$(27); "F"
  LPRINT
  IF All$ = "" THEN LPRINT "(none yet)" ELSE LPRINT "- " & REPLACE$(All$, "|", CHR$(10) & "- ")
  LPRINT END
END PROC

PROC About_Click
  FORM OPEN "about.form"
END PROC

PROC Ok_Click
  IF Text.Text <> "" THEN
    INC N%
    IF All$ = "" THEN All$ = Text.Text ELSE All$ = All$ & "|" & Text.Text
    Notes.Text = All$
    Count.Text = N% & " notes"
  END IF
  FORM CLOSE
END PROC

PROC Text_Enter
  Ok_Click
END PROC

PROC Cancel_Click
  FORM CLOSE
END PROC

PROC Close_Click
  FORM CLOSE
END PROC
