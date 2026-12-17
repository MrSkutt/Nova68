; A new Basic program: Alt+X runs it, Alt+A only builds it (in the editor on the computer F5
; and F7). It ends after three seconds, back where it was started from.

INK 3
PRINT "Hello from Nova 68 Basic!"
INK 14
FOR I = 1 TO 5
  PRINT I; " squared is "; I * I
NEXT
WAIT 3000
