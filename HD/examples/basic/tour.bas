; A tour of Nova 68 Basic: the language of AMOS Like Basic, compiled to 68k code.
; Run it with F5 in the editor, or:  dotnet run --project ../../../src/Nova68.Host -- tour.bas

INK 3 : PRINT "Nova 68 Basic" : INK 14
PRINT

; Numbers have decimals, names ending in % are whole numbers, names ending in $ are texts
Price = 7 / 2 : Count% = 7 / 2 : Name$ = "Nova"
PRINT "Price: "; Price; "   Count: "; Count%; "   Name: "; Name$

; Loops and decisions
PRINT "Squares:";
FOR I = 1 TO 8
  PRINT " "; I * I;
NEXT I
PRINT

; Texts
S$ = "PINECONE"
PRINT LEFT$(S$, 4) & " + " & RIGHT$(S$, 4) & " has " & LEN(S$) & " letters, " & UPPER$("räksmörgås")

; Procedures and functions, with recursion
PROC Ruler(Width%, C$)
  PRINT STRING$(Width%, C$)
END PROC

FUNCTION Fib(N)
  IF N < 2 THEN RETURN N
  RETURN Fib(N - 1) + Fib(N - 2)
END FUNCTION

Ruler 40, "-"
PRINT "Fibonacci:";
FOR I = 0 TO 15
  PRINT " "; Fib(I);
NEXT
PRINT
Ruler 40, "-"

; Arrays, DATA and SELECT CASE
DIM Planet$(4)
RESTORE Planets
FOR I = 0 TO 4
  READ Planet$(I), Moons
  SELECT CASE Moons
    CASE 0 : Note$ = "no moons"
    CASE 1 : Note$ = "one moon"
    CASE 2 TO 20 : Note$ = "a few moons"
    CASE ELSE : Note$ = "many moons"
  END SELECT
  PRINT Planet$(I); SPACE$(10 - LEN(Planet$(I))); Note$
NEXT

; The FPU does the maths
PRINT "SIN(30) = "; SIN(30); "   SQR(2) = "; SQR(2); "   2 ^ 0.5 = "; 2 ^ 0.5
PRINT "That took "; MILLIS(); " ms"
END

Planets:
DATA "Mercury", 0, "Venus", 0, "Earth", 1, "Mars", 2, "Jupiter", 95
