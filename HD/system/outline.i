; outline.i — the tables of outline.s: a font read, an edge of an outline, the letters kept for a font at a size
; (SLOT_GLYPHS, how many letters a font may have, is the app's: before this)

; a font (FN_SIZE bytes)
FN_DATA         equ     0                       ; L its .n68o (0: not there)
FN_COUNT        equ     4                       ; W its letters
FN_ASC          equ     6                       ; W its ascent, descent, line gap (of 1000 an em)
FN_DESC         equ     8
FN_GAP          equ     10
FN_LUT          equ     12                      ; 256 W: the letter of each code point below 256 (−1 none)
FN_SIZE         equ     (12+512)

; an edge to fill by (E_SIZE bytes), in 16ths of a pixel, its top first
E_Y0            equ     0
E_Y1            equ     4
E_X0            equ     8
E_X1            equ     12
E_DIR           equ     16                      ; W 1 down, −1 up
E_SIZE          equ     20

; letters kept for a font at a size (SL_SIZE bytes)
SL_FONT         equ     0                       ; W the font (−1 free)
SL_SCALE        equ     2                       ; L its em (1/16 px)
SL_ROT          equ     6                       ; W how they are turned (tenths of a degree)
SL_TABLE        equ     8                       ; SLOT_GLYPHS L: each letter's place in the pool + 1
SL_SIZE         equ     (8+(SLOT_GLYPHS*4))
