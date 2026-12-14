; Gallery: one of each kind of control a form can have, in an app in Basic (see the manual's
; Basic: Apps). gallery_asm.s is the same app in assembler, on the same form, gallery.form.
;
; Each control's PROC tells in the line at the bottom (Status) what was done. Name.Text and
; Name.Value are a control's text and value. For segments, options (Colour), a list (Planets) or
; a popup (Fruit), .Value is the one chosen, from 0, and .Text its text; Planets.Text = "a|b|c"
; gives the list its items. The stepper (Count) calls PROC Count_Down for its < and Count_Up for
; its >, then Count_Click. The slider (Volume) moves the bar (Level) under it.
;
; Build:  double-click gallery.bas in NovaOS (built into gallery.app, and opened)

APP "gallery.form"

N% = 0
Planets.Text = "Mercury|Venus|Earth|Mars|Jupiter|Saturn|Uranus|Neptune"
Planets.Value = 2
Volume.Value = 300
Level.Value = 300

PROC Hello_Click
  IF Name.Text = "" THEN A$ = "Hello! Who are you?" ELSE A$ = "Hello, " & Name.Text & "!"
  IF Loud.Value THEN A$ = UPPER$(A$)
  Status.Text = A$
END PROC

PROC Name_Enter
  Hello_Click
END PROC

PROC Loud_Click
  IF Loud.Value THEN Status.Text = "Loud" ELSE Status.Text = "Quiet"
END PROC

PROC Size_Click
  Status.Text = "Size: " & Size.Text
END PROC

PROC Colour_Click
  Status.Text = "Colour: " & Colour.Text
END PROC

PROC Count_Down
  IF N% > 0 THEN N% = N% - 1
END PROC

PROC Count_Up
  N% = N% + 1
END PROC

PROC Count_Click
  Count.Text = "Count: " & N%
  Status.Text = "Counted to " & N%
END PROC

PROC Fruit_Click
  Status.Text = "Fruit: " & Fruit.Text
END PROC

PROC Planets_Click
  Status.Text = "Planet " & (Planets.Value + 1) & ": " & Planets.Text
END PROC

PROC Volume_Click
  Level.Value = Volume.Value
  Status.Text = "Volume: " & Volume.Value DIV 10 & "%"
END PROC
