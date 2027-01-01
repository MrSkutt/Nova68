;  Markdown laid out and drawn in an app's window: its sizes and codes (markdown.s is the code).
;  Help and Browser include this at their top and markdown.s at their end.

MARGIN          equ     14
SB_W            equ     8                       ; where it is: a thin bar at the right
LINE_H          equ     13                      ; a row of text …
CODE_H          equ     12                      ; … of code …
GAP_H           equ     6                       ; … between paragraphs …
H1_H            equ     28                      ; … and the headings'
H2_H            equ     22
H3_H            equ     18
FONT_H          equ     10
ROWS_MEM        equ     $100000                 ; its rows, as they are laid out
ROWS_MAX        equ     16000
LINKS_MAX       equ     600
LINK_SIZE       equ     512                     ; a link's target (a web page's address may be long)
HEADS_MAX       equ     400
HEAD_SIZE       equ     64                      ; a heading: its row.l, its name as links have it
PARA_MAX        equ     8192
LINE_MAX        equ     1024
WORD_MAX        equ     400
LRECTS_MAX      equ     160                     ; the links seen: where they are
MD_MEMORY       equ     ROWS_MEM+(ROWS_MAX*12)+(LINKS_MAX*LINK_SIZE)+(HEADS_MAX*HEAD_SIZE)

; In a row: its height.b, flags.b, indent.w, then its text with these codes in it
K_LINK          equ     5                       ; a link from here: its number, two bytes (each + 1)
K_UNLINK        equ     6                       ; … to here
K_STYLE         equ     $10                     ; the style from here: K_STYLE | S_…
S_BOLD          equ     1                       ; (= STYLE_BOLD)
S_CODE          equ     2                       ; (= STYLE_FIXED)
S_EMPH          equ     4                       ; (italic: dim)
F_CODE          equ     1                       ; a row of code: on grey
F_BULLET        equ     2                       ; a list's item: a square before it
F_H1            equ     4
F_H2            equ     8
F_H3            equ     16
F_RULE          equ     32                      ; a line across
F_PICTURE       equ     64                      ; a picture's rows: no text in it, but where its pixels are.l,
                                                ;   its width.w and its link + 1.w (0 none)
PIC_SLICE       equ     32                      ; a picture is laid out in rows so high

; Paragraphs' kinds
P_TEXT          equ     1
P_LIST          equ     2
P_QUOTE         equ     3
P_HEAD          equ     4
P_TABLE         equ     5

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_ONACCENT      equ     255                     ; text on the accent: white in every look
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16

KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
