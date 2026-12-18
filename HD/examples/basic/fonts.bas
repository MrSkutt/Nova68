; Fonts of your own: FONT LOAD reads one as the program is compiled (an .n68f, made with
; the editor's Graphics → Font Editor), FONT chooses it, and TEXT draws with it. TEXT WIDTH
; tells how wide a text is in it, here to put a title in the middle and to wave a word a
; letter at a time. An 8 × 8 font is PRINT's too. FONT 0 is the ROM's again.
; big.n68f is NovaOS's font drawn twice as large, bold8.n68f the ROM's made bold.

SCREEN 640,360
DOUBLE BUFFER
PALETTE 1, $0B1226 : PALETTE 2, $FFD040 : PALETTE 3, $6FC8FF : PALETTE 4, $F0F0F0
PALETTE 5, $FF6F91
FONT LOAD 1, "fonts/big.n68f"
FONT LOAD 2, "fonts/bold8.n68f"

T$ = "Fonts of your own"
W$ = "Waving"
DO
  PAPER 1 : CLSG
  FONT 1
  INKG 2 : TEXT (SCREEN WIDTH - TEXT WIDTH(T$)) / 2, 40, T$
  ; A word a letter at a time, each a little higher or lower
  X = (SCREEN WIDTH - TEXT WIDTH(W$)) / 2
  FOR I = 1 TO LEN(W$)
    L$ = MID$(W$, I, 1)
    INKG 5 : TEXT X, 150 + SIN(T * 6 + I * 40) * 12, L$
    X = X + TEXT WIDTH(L$)
  NEXT
  FONT 0
  M$ = "made with the editor's Graphics > Font Editor"
  INKG 3 : TEXT (SCREEN WIDTH - TEXT WIDTH(M$)) / 2, 80, M$
  FONT 2
  INK 4 : PAPER 1 : LOCATE 30, 1
  PRINT "  PRINT with an 8 × 8 font of your own"
  FONT 0
  PRINT "  and with the ROM's again"
  WAIT VBL
  INC T
LOOP
