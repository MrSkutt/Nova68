; Calc: a spreadsheet, an app (see the manual's Apps), the second of NovaOS's office (after Write).
;
; Columns A to Z, rows 1 to 250. A cell holds a number (12.5, -3, 1E6, 15% …), a text, or a formula:
; = and then numbers, cells (B3, or $B$3 kept as it is when copied), + - * / ^ (and × ÷ −), brackets,
; comparisons (< <= > >= = <>, 1 if true, 0 if not) and functions: SUM, AVERAGE (AVG), MIN, MAX and
; COUNT of ranges (A1:A9) and values, IF(test, then, else), ABS, INT, ROUND(x, places), ROUNDUP,
; ROUNDDOWN, SQRT, MOD(x, y), PI(), RAND() (0 to 1), RANDBETWEEN(low, high), and dates as numbers
; (days, 1 = 1 January 1900, as other spreadsheets count): TODAY(), DATE(year, month, day), YEAR,
; MONTH, DAY and WEEKDAY (1 Sunday … 7 Saturday) of one; the number format Date shows 2026-12-26.
; A formula gives #ERR (not a formula), #DIV/0, #REF (no such cell), #CIRC (it needs itself),
; #VALUE (a text where a number must be) or #NUM (no such number). Every change works out all the
; formulas again.
;
; A cell is typed in where the cursor is (the field at the top shows what is in it): typing starts,
; Return ends (and goes down, Tab right, Shift back), Esc leaves it as it was; F2, a double-click or
; a click in the field edits what is in it. The arrows move (Shift chooses a range, Cmd to the edge),
; dragging chooses one, a click on a column's or a row's head all of it; Backspace and Delete empty
; what is chosen. Cmd+C copies it (the formulas as they are typed, a tab between cells: what other
; programs paste as a table), Cmd+V pastes, its formulas' cells moved as far as it was (one cell
; pasted on a range fills it), Cmd+D fills down and Cmd+R right from the first row or column chosen,
; Cmd+T sums the numbers above (or at the left). Cmd+Z undoes, Shift+Cmd+Z redoes. Insert Rows and
; Delete Rows (Insert Columns, Delete Columns) in its menu Sheet (four menus in the bar, MENU_MORE:
; Calc, Cells, Sheet, Format), or Cmd+= and Cmd+- (columns if whole
; columns are chosen, rows if not), put in or take away as many as are chosen,
; the formulas' cells moved with them (a cell taken away: #REF; a range shrinks). Sort Ascending and
; Sort Descending sort the rows chosen (one chosen: from it to the last with something in it) by the
; cursor's column: numbers before texts (letters' case aside, å ä ö after z), empty cells last.
; A column is made wider or narrower by dragging the line at its head's right, or with Cmd+] and
; Cmd+[. A range chosen tells its count, sum and average at the foot. Number Format (Cmd+1) gives the
; cells chosen the next of the formats: General, 0.00, 1 234, 1 234.00, 12.5 % and 1 234.00 kr (kept
; in an .n68c as "F B3 2").
;
; Cmd+F finds and replaces, in fields at the foot (Tab between them): Return (or Next) goes to the next cell, a row at
; a time, that has what is typed in the first in what was typed in it or in what it shows, letters' case aside, round
; from the first again; with Shift back. Return in the second (or Replace) puts that in its place, everywhere in what
; was typed in the cell, and goes on; All does it in the cells chosen, or in all of them if it is one. Esc closes it.
;
; Cmd+S saves (an .n68c keeps the formulas and the widths; any other name, such as a .csv, is saved
; as CSV: the values as they are shown), Shift+Cmd+S saves as, Cmd+O opens an .n68c or a CSV (its
; separator a comma, a semicolon or a tab, whichever its first line has most of; with semicolons
; 1,5 is a number), Cmd+P prints the cells that have something in them on the dot matrix printer.
; Unsaved changes are asked about when the window closes, and saved when NovaOS makes way for a
; program (a sheet without a file in a new one at the drive's top, untitled.n68c …).
;
; An .n68c is text, a line each: "N68C 1", then "W C 14" for a column not 9 letters wide, then each
; cell that has something in it, "B3", a tab, and what was typed in it, and "F B3 2" after a cell with a
; number format (1 0.00, 2 1 234, 3 1 234.00, 4 12.5 %, 5 1 234.00 kr).
;
; Build:  rmac -p -m68040 -i../../../sdk -o calc.app calc.s

        include "nova68.i"

W               equ     540                     ; its contents' size, at first
H               equ     360
PATH            equ     192
NCOLS           equ     26                      ; A to Z
NROWS           equ     250
CELL_SIZE       equ     80                      ; a cell:
CE_VALUE        equ     0                       ;   .d its number (a formula's result)
CE_KIND         equ     8                       ;   .b K_…
CE_STATE        equ     9                       ;   .b S_… (a formula's, as it is worked out)
CE_ERR          equ     10                      ;   .b 0, or a formula's E_…
CE_FMT          equ     11                      ;   .b its number's format: 0 General, 1–6 (FMTS) in bits 0–2,
FMT_MASK        equ     7                       ;      bit 3 its letters bold, bits 4–6 their colour (INKS)
FMT_BOLD        equ     8
CE_GROUND       equ     78                      ;   .b its ground's colour (GROUNDS), 0 none
CE_ISTEXT       equ     79                      ;   .b a formula's result a text: CE_VALUE its address .l, length .w
SPOOL_MAX       equ     32768
RES_MAX         equ     256                   ; the texts formulas make (with &), made again at each recalc
INKS            equ     7
GROUNDS         equ     7
FMTS            equ     7
F_DATE          equ     6
CE_TEXT         equ     12                      ;   what was typed in it, and its 0
TEXT_MAX        equ     66                      ; (its 0 too)
CELLS_BYTES     equ     (NCOLS*NROWS*CELL_SIZE)
K_EMPTY         equ     0
K_NUMBER        equ     1
K_TEXT          equ     2
K_FORMULA       equ     3
S_TODO          equ     0
S_BUSY          equ     1                       ; being worked out (met again: it needs itself)
S_DONE          equ     2
S_WAIT          equ     3                       ; too deep for now: the next round
E_ERR           equ     1
E_DIV           equ     2
E_REF           equ     3
E_CIRC          equ     4
E_VALUE         equ     5
E_NUM           equ     6
E_WAIT          equ     7                       ; (not shown: worked out in a later round)
MAX_DEPTH       equ     120                     ; cells needing cells, so deep in one round at most
FILE_MAX        equ     $A0000
CLIP_MAX        equ     $10000
KEY_MINUS       equ     $2D                     ; (Cmd+- takes away, Cmd+= puts in)
KEY_EQUAL       equ     $2E
UNDO_MAX        equ     $200000                 ; the steps undone and redone: the sheets as they were
LINE_MAX        equ     400
DEF_W           equ     9                       ; a column's letters
MIN_W           equ     2
MAX_W           equ     40
CELL            equ     6                       ; a letter's width (STYLE_FIXED)
LINE_H          equ     14
TOP_H           equ     30                      ; the cell's name and its field
HEAD_H          equ     14                      ; the columns' letters
ROWHEAD_W       equ     30                      ; the rows' numbers
STATUS_H        equ     18
SB_W            equ     10
NAME_W          equ     52
FIELD_X         equ     (NAME_W+8)
PRN_MARGIN      equ     5                       ; printed: so many letters at the left
PRN_WIDTH       equ     75                      ; … and so many for the columns
PRN_TOP         equ     3
PAGE_LINES      equ     54
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
BTN_H           equ     22

; the place in the keep block (APP_KEEP) of what NovaOS keeps: the file's path first, then
KP_CUR          equ     PATH                    ; W W  the cursor's column and row
KP_TOP          equ     (PATH+4)                ; W W  the first column and row shown

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_ACCENTLIGHT   equ     10
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16
C_SILVER        equ     67                      ; (these stay, whatever the look)
C_BLACK         equ     76
C_RED           equ     (76+(4*30))             ; the colour cube's 4, 0, 0
C_SEL           equ     220                     ; light blue (4, 4, 4)
C_SNOW          equ     255

; the keys it uses beyond nova68.i's
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_TAB         equ     $2B
KEY_P           equ     $13
KEY_R           equ     $15

; its menu's items
M_OPEN          equ     1
M_SAVE          equ     2
M_SAVEAS        equ     3
M_PRINT         equ     4
M_FILLDOWN      equ     5
M_FILLRIGHT     equ     6
M_SUM           equ     7
M_CLEAR         equ     8
M_WIDER         equ     9
M_NARROWER      equ     10
M_CUT           equ     11                      ; (its menu at the pointer)
M_COPY          equ     12
M_PASTE         equ     13
M_INSROWS       equ     14
M_DELROWS       equ     15
M_INSCOLS       equ     16
M_DELCOLS       equ     17
M_SORTUP        equ     18
M_SORTDOWN      equ     19
M_FORMAT        equ     20
M_BOLD          equ     21
M_INK           equ     22
M_GROUND        equ     23
M_FREEZE        equ     24
M_CHART         equ     25
M_FIND          equ     26
M_FMT0          equ     32                      ; the number formats, the texts' colours, the cells' colours, one after the
M_INK0          equ     40                      ;   other (FMTS, INKS, GROUNDS of them)
M_GROUND0       equ     48
FB_ROOM         equ     64                      ; the find bar: a field's bytes, its 0 too
FB_Y            equ     2                       ; its fields and buttons: below the foot's top
FB_H            equ     14
FB_FL           equ     8                       ; "Find", its field
FB_FX           equ     34
FB_W            equ     90
FB_RL           equ     130                     ; "Replace", its field
FB_TX           equ     176
FB_NX           equ     272                     ; Next, Replace, All
FB_NW           equ     40
FB_RX           equ     316
FB_RW           equ     52
FB_AX           equ     372
FB_AW           equ     30
FB_MSG          equ     410
CH_W            equ     600                     ; the chart's sheet
CH_H            equ     400
CH_SER          equ     6                       ; its columns of numbers, at most
CH_CAT          equ     40                      ; its rows, at most
CH_LX           equ     70                      ; its plot: from the sheet's left, top, right, bottom
CH_TY           equ     62
CH_RX           equ     24
CH_BY           equ     76
PC_W            equ     540                     ; the chart printed: 7.5 × 5 inches at 72 dots an inch
PC_H            equ     360
PC_LEFT         equ     18                      ; (in the middle of the 8 inches)
KEY_K           equ     $0E
KEY_1           equ     $1E
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    CELLS_BYTES+FILE_MAX+(2*CLIP_MAX)+UNDO_MAX      ; memory after its BSS
        dc.l    exts                            ; the files it opens
        dc.l    icon_pic                        ; its icon
        dc.l    menu                            ; its menu
        dc.l    keep                            ; what NovaOS keeps for it
        dc.l    APPF_SIZE|APPF_DOCS|APPF_RIGHT|APPK_OFFICE

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  bsr     ticks
        tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_DRAG,d0
        beq     drag
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_CLOSE,d0
        beq     close
        cmp.l   #EV_LEAVE,d0
        beq     leave
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: bsr     changed
redraw_only:
        moveq   #APP_REDRAW,d0
        rts

; ── Opened, given a file, closed ───────────────────────────────────────────

; Opened: its memory shared out; with what NovaOS kept (D1 = 1), its file read again
open:   move.l  d1,d7
        lea     room,a0                         ; (after its BSS: APP_MEMORY)
        move.l  a0,cells
        add.l   #CELLS_BYTES,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,clip
        add.l   #CLIP_MAX,a0
        move.l  a0,mine
        add.l   #CLIP_MAX,a0
        move.l  a0,ubuf
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     geom
        bsr     empty
        tst.l   d7
        beq     .new
        tst.b   keep
        beq     .new
        bsr     load_doc
        bne     .gone
        move.w  keep+KP_CUR,d0                  ; where it was
        cmp.w   #NCOLS,d0
        bhs     .new
        move.w  keep+KP_CUR+2,d1
        cmp.w   #NROWS,d1
        bhs     .new
        move.w  d0,cur_c
        move.w  d0,anc_c
        move.w  d1,cur_r
        move.w  d1,anc_r
        move.w  keep+KP_TOP,d0
        cmp.w   #NCOLS,d0
        bhs     .new
        move.w  keep+KP_TOP+2,d1
        cmp.w   #NROWS,d1
        bhs     .new
        move.w  d0,lcol
        move.w  d1,trow
        bra     .new
.gone:  clr.b   keep                            ; (no longer there)
        bsr     empty
.new:   bsr     make_title
        bra     none

; No cells: an empty sheet, no file
empty:  movem.l d0/a0,-(sp)
        move.l  cells,a0
        move.l  #(CELLS_BYTES/4)-1,d0
.clear: clr.l   (a0)+
        subq.l  #1,d0
        bpl.s   .clear
        lea     widths,a0
        moveq   #NCOLS-1,d0
.width: move.b  #DEF_W,(a0)+
        dbf     d0,.width
        clr.w   cur_c
        clr.w   cur_r
        clr.w   anc_c
        clr.w   anc_r
        clr.w   lcol
        clr.w   trow
        clr.w   frz
        clr.w   modified
        clr.w   editing
        clr.l   msg
        clr.l   mine_len
        clr.l   u_top                           ; nothing to undo or redo
        move.l  #UNDO_MAX,r_bot
        movem.l (sp)+,d0/a0
        rts

; A file given (D1 its path, D2 = 1 dropped)
file:   move.l  d1,a2
        lea     keep,a0                         ; the one it has
        move.l  a2,a1
        bsr     same_text
        beq     redraw_only
        tst.l   d2                              ; dropped: only on a window without a file
        beq.s   .take
        tst.b   keep
        bne     beep_none
.take:  tst.w   modified
        bne     beep_none
        move.l  a2,a0
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     empty
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        bra     redraw

; Its window closes: with changes, asked first (and kept open)
close:  bsr     commit_editing
        tst.w   modified
        beq     none
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved
leave:  bsr     commit_editing
        tst.w   modified
        beq     none
        tst.b   keep
        bne.s   .save
        bsr     used_extent                     ; no file: a new one, if it has something
        tst.l   d0
        bmi     none
        bsr     free_name                       ; → keep
        tst.b   keep
        beq     none
        bsr     save_doc
        beq     none
        clr.b   keep                            ; (not saved: no file after all)
        bra     none
.save:  bsr     save_doc
        bra     none

; keep: a name at the drive's top that no file has, /untitled.n68c, /untitled 2.n68c … (none, keep
; empty, if they all are)
free_name:
        movem.l d0-d2/a0-a1,-(sp)
        moveq   #1,d2
.try:   lea     keep,a1
        lea     txt_newname,a0
        bsr     append
        cmp.l   #1,d2
        beq.s   .ext
        move.b  #' ',(a1)+
        move.l  d2,d0
        bsr     number
.ext:   lea     txt_dotn68c,a0
        bsr     append
        lea     keep,a0
        moveq   #MODE_READ,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        rom     ROM_CLOSE
        addq.l  #1,d2
        cmp.l   #100,d2
        blo.s   .try
        clr.b   keep
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; Each frame: what NovaOS keeps, and the field's cursor blinking as a cell is typed in the window
; in front (D1 = 1)
tick:   addq.l  #1,frames
        move.w  cur_c,keep+KP_CUR
        move.w  cur_r,keep+KP_CUR+2
        move.w  lcol,keep+KP_TOP
        move.w  trow,keep+KP_TOP+2
        move.w  d1,d2
        cmp.w   infront,d2
        beq.s   .same
        move.w  d2,infront
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only
.same:  tst.w   d2
        beq     none
        tst.w   editing
        beq     none
        move.l  frames,d0
        sub.l   t0,d0
        divu.l  #30,d0
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        bra     redraw_only

; ── Its places ───────────────────────────────────────────────────────────────

; From its size (win_w, win_h): the grid's band and the rows it has room for
geom:   movem.l d0-d1,-(sp)
        move.w  #TOP_H+HEAD_H,grid_y0
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        move.w  d0,grid_y1
        sub.w   grid_y0,d0
        ext.l   d0
        divs.w  #LINE_H,d0
        tst.w   d0
        bgt.s   .rows
        moveq   #1,d0
.rows:  move.w  d0,rows
        move.w  win_w,d0
        sub.w   #SB_W,d0
        move.w  d0,area_w
        movem.l (sp)+,d0-d1
        rts

; Column D0's width → D1 (pixels)
col_w:  moveq   #0,d1
        move.l  a0,-(sp)
        lea     widths,a0
        move.b  (a0,d0.w),d1
        move.l  (sp)+,a0
        mulu.w  #CELL,d1
        addq.l  #6,d1
        rts

; Column D0's left on the screen → D1 (from the first one shown; a column before it: its left)
col_x:  movem.l d0/d2,-(sp)
        move.w  d0,d2
        moveq   #0,d0
        move.w  lcol,d0
        moveq   #ROWHEAD_W,d1
        move.l  d1,-(sp)
.each:  cmp.w   d2,d0
        bhs.s   .done
        bsr     col_w
        add.l   d1,(sp)
        addq.w  #1,d0
        bra.s   .each
.done:  move.l  (sp)+,d1
        movem.l (sp)+,d0/d2
        rts

; The column at x D5 → D0 (−1 none: past the last; before the first shown: it)
col_at: movem.l d1-d2,-(sp)
        moveq   #0,d0
        move.w  lcol,d0
        moveq   #ROWHEAD_W,d2
.each:  cmp.w   #NCOLS,d0
        bhs.s   .none
        bsr     col_w
        add.l   d1,d2
        cmp.w   d2,d5
        blt.s   .done
        addq.w  #1,d0
        bra.s   .each
.none:  moveq   #-1,d0
.done:  movem.l (sp)+,d1-d2
        rts

; The row at y D6 → D0 (rows above the first shown, or below the last: as far as they go)
row_at: moveq   #0,d0
        move.w  d6,d0
        sub.w   grid_y0,d0
        bpl.s   .below
        moveq   #0,d0
        move.w  trow,d0
        cmp.w   frz,d0                          ; (the rows frozen at the top: the first, then)
        bls.s   .first
        subq.w  #1,d0
        rts
.first: moveq   #0,d0
        rts
.below: divu.w  #LINE_H,d0
        and.l   #$FFFF,d0
        move.l  d6,-(sp)
        move.l  d7,-(sp)
        move.l  d0,d7
        bsr     row_of_line
        move.l  d6,d0
        move.l  (sp)+,d7
        move.l  (sp)+,d6
        cmp.w   #NROWS,d0
        blo.s   .done
        move.w  #NROWS-1,d0
.done:  rts

; The cursor in sight, scrolled to it as little as can be
show_cur:
        movem.l d0-d2,-(sp)
        move.w  cur_r,d0
        cmp.w   frz,d0                          ; (a row frozen at the top is always in sight)
        blo.s   .cols
        cmp.w   trow,d0
        bhs.s   .low
        move.w  d0,trow
.low:   move.w  trow,d1
        add.w   rows,d1
        sub.w   frz,d1
        cmp.w   d1,d0
        blo.s   .cols
        sub.w   rows,d0
        add.w   frz,d0
        addq.w  #1,d0
        move.w  d0,trow
.cols:  move.w  cur_c,d0
        cmp.w   lcol,d0
        bhs.s   .right
        move.w  d0,lcol
        bra.s   .done
.right: bsr     col_x                           ; its right past the grid's: on, a column at a time
        move.l  d1,d2
        bsr     col_w
        add.l   d1,d2
        cmp.w   area_w,d2
        ble.s   .done
        cmp.w   lcol,d0
        beq.s   .done
        addq.w  #1,lcol
        bra.s   .right
.done:  bsr     clamp_view
        movem.l (sp)+,d0-d2
        rts

; The first row shown after those frozen at the top, as far as it may go
clamp_view:
        movem.l d0,-(sp)
        move.w  #NROWS,d0
        sub.w   rows,d0
        add.w   frz,d0
        bpl.s   .max
        moveq   #0,d0
.max:   cmp.w   trow,d0
        bge.s   .low
        move.w  d0,trow
.low:   move.w  frz,d0
        cmp.w   trow,d0
        ble.s   .done
        move.w  d0,trow
.done:  movem.l (sp)+,d0
        rts

; Line D7 of the grid (0 its first) → D6 the row shown there: the rows frozen at the top, then from trow
row_of_line:
        moveq   #0,d6
        move.w  d7,d6
        cmp.w   frz,d6
        blo.s   .done
        add.w   trow,d6
        sub.w   frz,d6
.done:  rts

; Row D2 → D2 the grid's line it is shown on, or −1 if it is not
line_of_row:
        cmp.w   frz,d2
        blo.s   .done
        sub.w   trow,d2
        bmi.s   .hidden
        add.w   frz,d2
.done:  rts
.hidden:
        moveq   #-1,d2
        rts

; Column D6 (its left), D5 (its width): its rows chosen light, on each line they are shown on
sel_fill:
        movem.l d0-d7,-(sp)
        move.l  d5,d3
        move.l  d6,d1
        moveq   #0,d7
.line:  cmp.w   rows,d7
        bhi.s   .done
        bsr     row_of_line
        cmp.w   sr0,d6
        blo.s   .next
        cmp.w   sr1,d6
        bhi.s   .next
        move.l  d7,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        moveq   #LINE_H,d4
        move.l  #C_SEL,d5
        rom     ROM_GFXFILL
.next:  addq.w  #1,d7
        bra.s   .line
.done:  movem.l (sp)+,d0-d7
        rts

; Freeze Rows Above: the rows above the cursor kept at the top as the others scroll, or none again
do_freeze:
        tst.w   frz
        beq.s   .on
        clr.w   frz
        move.l  #txt_unfrozen,msg
        bra.s   .done
.on:    move.w  cur_r,d0
        beq     beep_none
        move.w  rows,d1
        subq.w  #2,d1
        cmp.w   d1,d0
        bhs     beep_none
        move.w  d0,frz
        move.w  d0,trow
        move.l  #txt_frozen,msg
.done:  move.w  #1,modified
        bsr     make_title
        bsr     clamp_view
        bra     redraw

; After a change: the cursor in sight, its title as it is
changed:
        move.l  frames,t0
        clr.w   blink
        bsr     make_title
        bra     show_cur

; What is chosen → sc0, sr0 (its top left), sc1, sr1 (its bottom right)
sel_rect:
        movem.l d0-d1,-(sp)
        move.w  cur_c,d0
        move.w  anc_c,d1
        cmp.w   d1,d0
        bls.s   .ccx
        exg     d0,d1
.ccx:     move.w  d0,sc0
        move.w  d1,sc1
        move.w  cur_r,d0
        move.w  anc_r,d1
        cmp.w   d1,d0
        bls.s   .rrx
        exg     d0,d1
.rrx:     move.w  d0,sr0
        move.w  d1,sr1
        movem.l (sp)+,d0-d1
        rts

; Z clear if what is chosen is more than a cell
is_range:
        move.l  d0,-(sp)
        move.w  cur_c,d0
        cmp.w   anc_c,d0
        bne.s   .done
        move.w  cur_r,d0
        cmp.w   anc_r,d0
.done:  movem.l (sp)+,d0                        ; (the flags kept)
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     geom
        bsr     clamp_view
        bsr     sel_rect
        bsr     draw_top
        bsr     draw_grid
        bsr     draw_bar
        bsr     draw_foot
        tst.w   charting
        beq.s   .ask
        bsr     draw_chart
.ask:   tst.w   asking
        beq.s   .done
        bsr     draw_ask
.done:  moveq   #0,d0
        rts

; The cell's name (or the range's) and the field: what is typed, or what is in the cell
draw_top:
        lea     name_buf,a1
        bsr     sel_name
        lea     name_buf,a0
        moveq   #8,d1
        moveq   #10,d2
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        tst.w   editing
        beq.s   .cell
        lea     field,a0
        bsr     letters                         ; (the cursor no further than its end)
        move.l  fcur,d5
        bmi.s   .atend
        cmp.l   d0,d5
        bls.s   .blink
.atend: move.l  d0,d5
.blink: tst.w   infront                         ; (blinking, in the window in front)
        beq.s   .hide
        tst.w   blink
        beq.s   .draw
.hide:  moveq   #-1,d5
        bra.s   .draw
.cell:  move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        lea     CE_TEXT(a2),a0
        moveq   #-1,d5
.draw:  moveq   #FIELD_X,d1
        moveq   #6,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   #FIELD_X+8,d3
        moveq   #18,d4
        rom     ROM_GUIFIELD
        moveq   #0,d1                           ; a line under it
        moveq   #TOP_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The letters in the text A0 → D0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.each:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .each
        addq.l  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d1/a0
        rts

; The grid: the heads, what is chosen, the lines, the cells, the cursor's frame
draw_grid:
        bsr     grid_clip
        moveq   #0,d1                           ; the heads' ground
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  area_w,d3
        moveq   #HEAD_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        moveq   #0,d1
        moveq   #0,d2
        move.w  grid_y0,d2
        moveq   #ROWHEAD_W,d3
        moveq   #0,d4
        move.w  grid_y1,d4
        sub.w   d2,d4
        rom     ROM_GFXFILL
        moveq   #ROWHEAD_W,d1                   ; the cells' ground
        move.w  area_w,d3
        sub.w   #ROWHEAD_W,d3
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #0,d7                           ; each column shown: D7 it, D6 its left
        move.w  lcol,d7
        moveq   #ROWHEAD_W,d6
.col:   cmp.w   area_w,d6
        bge     .rows
        cmp.w   #NCOLS,d7
        bhs     .rows
        move.l  d7,d0
        bsr     col_w
        move.l  d1,d5                           ; (its width)
        cmp.w   sc0,d7                          ; chosen: its head lit, its rows chosen light
        blo.s   .line
        cmp.w   sc1,d7
        bhi.s   .line
        move.l  d6,d1
        moveq   #TOP_H,d2
        move.l  d5,d3
        moveq   #HEAD_H,d4
        move.l  d5,-(sp)
        moveq   #C_ACCENTLIGHT,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        bsr     is_range
        beq.s   .line
        bsr     sel_fill
.line:  move.l  d6,d1                           ; the line at its right
        add.w   d5,d1
        subq.w  #1,d1
        moveq   #TOP_H,d2
        moveq   #1,d3
        moveq   #HEAD_H,d4
        move.l  d5,-(sp)
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d2
        move.w  grid_y0,d2
        moveq   #0,d4
        move.w  grid_y1,d4
        sub.w   d2,d4
        moveq   #C_SILVER,d5
        rom     ROM_GFXFILL
        move.l  (sp)+,d5
        lea     num_buf2,a0                     ; its letter, in the middle
        move.b  d7,(a0)
        add.b   #'A',(a0)
        clr.b   1(a0)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d5,d1
        sub.l   d0,d1
        asr.l   #1,d1
        add.l   d6,d1
        moveq   #TOP_H+2,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        add.w   d5,d6
        addq.w  #1,d7
        bra     .col
.rows:  moveq   #0,d7                           ; each row shown: its head, the line under it
.row:   cmp.w   rows,d7
        bhi     .cells
        bsr     row_of_line
        cmp.w   #NROWS,d6
        bhs     .cells
        move.l  d7,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        cmp.w   sr0,d6                          ; chosen: lit
        blo.s   .rline
        cmp.w   sr1,d6
        bhi.s   .rline
        moveq   #0,d1
        moveq   #ROWHEAD_W,d3
        moveq   #LINE_H,d4
        moveq   #C_ACCENTLIGHT,d5
        rom     ROM_GFXFILL
.rline: move.l  d2,-(sp)
        add.w   #LINE_H-1,d2
        moveq   #0,d1
        moveq   #ROWHEAD_W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #ROWHEAD_W,d1
        moveq   #0,d3
        move.w  area_w,d3
        sub.w   #ROWHEAD_W,d3
        moveq   #C_SILVER,d5
        move.w  d7,d0                           ; (under the rows frozen at the top: a darker line)
        addq.w  #1,d0
        cmp.w   frz,d0
        bne.s   .silver
        moveq   #0,d1
        move.w  area_w,d3
        moveq   #C_TEXTDIM,d5
.silver:
        rom     ROM_GFXFILL
        move.l  (sp)+,d2
        move.l  d6,d0                           ; its number, at the right
        addq.l  #1,d0
        lea     num_buf2,a1
        bsr     number
        lea     num_buf2,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        moveq   #ROWHEAD_W-4,d1
        sub.l   d0,d1
        addq.w  #2,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra     .row
.cells: bsr     draw_cells
        bsr     draw_cursor
        bra     all_clip

; Each cell shown that has something in it: a number at its right, a text at its left (on over
; the cells after it that are empty), an error red
draw_cells:
        moveq   #0,d7                           ; D7 the line, D6 the row shown on it
.row:   cmp.w   rows,d7
        bhi     .done
        bsr     row_of_line
        cmp.w   #NROWS,d6
        bhs     .done
        moveq   #0,d5                           ; D5 the column, D4 its left
        move.w  lcol,d5
        moveq   #ROWHEAD_W,d4
.col:   cmp.w   area_w,d4
        bge     .next
        cmp.w   #NCOLS,d5
        bhs     .next
        move.l  d5,d0
        bsr     col_w
        move.l  d1,d3                           ; D3 its width
        move.l  d6,d1
        bsr     cell_at
        tst.b   CE_GROUND(a2)
        beq.s   .nogr
        bsr     cell_ground
.nogr:  tst.b   CE_KIND(a2)
        beq     .on
        movem.l d3-d7,-(sp)
        move.l  d3,d0                           ; its letters
        subq.l  #6,d0
        divu.w  #CELL,d0
        and.l   #$FFFF,d0
        bsr     cell_shown                      ; → A0, D0 its side, D1 its colour
        bsr     styled                          ; (its letters' colour and look)
        move.l  d1,cs_colour
        move.l  d4,d1                           ; its left …
        tst.l   d0
        bne.s   .right
        move.l  d4,d2                           ; … its clip's right: on over the empty ones
        add.l   d3,d2
        move.l  d5,d0
.over:  addq.w  #1,d0
        cmp.w   #NCOLS,d0
        bhs.s   .clip
        cmp.w   area_w,d2
        bge.s   .clip
        movem.l d1/a0/a2,-(sp)
        move.l  d6,d1
        bsr     cell_at
        move.b  CE_KIND(a2),d1                  ; (not over one with something in it, or a ground)
        or.b    CE_GROUND(a2),d1
        movem.l (sp)+,d1/a0/a2                  ; (the flags kept)
        bne.s   .clip
        movem.l d1,-(sp)
        bsr     col_w
        add.l   d1,d2
        movem.l (sp)+,d1
        bra.s   .over
.clip:  addq.l  #3,d1
        bra.s   .text
.right: movem.l d0/a0,-(sp)
        bsr     letters
        mulu.w  #CELL,d0
        add.l   d3,d1
        subq.l  #3,d1
        sub.l   d0,d1
        movem.l (sp)+,d0/a0
        move.l  d4,d2
        add.l   d3,d2
.text:  move.l  d2,-(sp)                        ; the cell's band the clip
        movem.l d1/a0,-(sp)
        move.l  d4,d1
        move.l  d7,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        move.l  8(sp),d3
        subq.l  #1,d3
        cmp.w   area_w,d3
        ble.s   .cr
        move.w  area_w,d3
.cr:    move.l  d2,d4
        add.l   #LINE_H-1,d4
        cmp.w   grid_y1,d4
        ble.s   .cb
        move.w  grid_y1,d4
.cb:    rom     ROM_GFXCLIP
        movem.l (sp)+,d1/a0
        addq.l  #4,sp
        move.l  d7,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        addq.w  #2,d2
        move.l  cs_colour,d3
        move.l  cs_style,d4
        rom     ROM_GFXTEXT
        bsr     grid_clip
        movem.l (sp)+,d3-d7
.on:    add.w   d3,d4
        addq.w  #1,d5
        bra     .col
.next:  addq.w  #1,d7
        bra     .row
.done:  rts

; The ground of cell A2 (D4 its left, D3 its width, D5 its column, D6 its row, D7 its row shown), unless it
; is chosen in a range
cell_ground:
        movem.l d0-d5/a1,-(sp)
        bsr     is_range
        beq.s   .fill
        cmp.w   sc0,d5
        blo.s   .fill
        cmp.w   sc1,d5
        bhi.s   .fill
        cmp.w   sr0,d6
        blo.s   .fill
        cmp.w   sr1,d6
        bls.s   .done
.fill:  moveq   #0,d0
        move.b  CE_GROUND(a2),d0
        lea     ground_cols,a1
        moveq   #0,d5
        move.b  (a1,d0.w),d5
        move.l  d4,d1
        move.l  d7,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        subq.l  #1,d3
        moveq   #LINE_H-1,d4
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d5/a1
        rts

; Cell A2's letters: D1 their colour (its own, unless an error's red), cs_style their look
styled: movem.l d0/a1,-(sp)
        moveq   #STYLE_FIXED,d0
        btst    #3,CE_FMT(a2)
        beq.s   .plain
        or.w    #STYLE_BOLD,d0
.plain: move.l  d0,cs_style
        cmp.l   #C_BLACK,d1
        bne.s   .done
        moveq   #0,d0
        move.b  CE_FMT(a2),d0
        lsr.b   #4,d0
        and.w   #7,d0
        beq.s   .done
        lea     ink_cols,a1
        moveq   #0,d1
        move.b  (a1,d0.w),d1
.done:  movem.l (sp)+,d0/a1
        rts

; The cursor's cell framed in the accent (and kept white in what is chosen)
draw_cursor:
        move.w  cur_c,d0
        cmp.w   lcol,d0
        blo     .done
        move.w  cur_r,d2
        bsr     line_of_row
        tst.w   d2
        bmi     .done
        cmp.w   rows,d2
        bhi     .done
        bsr     col_x
        cmp.w   area_w,d1
        bge     .done
        move.l  d1,d6
        bsr     col_w
        move.l  d1,d3
        move.l  d6,d1
        and.l   #$FFFF,d2
        mulu.w  #LINE_H,d2
        add.w   grid_y0,d2
        subq.w  #1,d1
        subq.w  #1,d2
        addq.w  #1,d3
        moveq   #LINE_H+1,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
        addq.w  #1,d1
        addq.w  #1,d2
        subq.w  #2,d3
        subq.w  #2,d4
        rom     ROM_GFXFRAME
.done:  rts

; The grid the clip (no further than its scroll bar and its foot), or all the window
grid_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  area_w,d3
        moveq   #0,d4
        move.w  grid_y1,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts
all_clip:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; The cell A2 as it is shown, D0 letters wide → A0 its text, D0 its side (0 left, 1 right), D1 its
; colour
cell_shown:
        move.b  CE_KIND(a2),d1
        cmp.b   #K_TEXT,d1
        beq.s   .text
        cmp.b   #K_NUMBER,d1
        beq.s   .number
        cmp.b   #K_FORMULA,d1
        beq.s   .formula
        lea     txt_nothing,a0
        moveq   #0,d0
        moveq   #C_BLACK,d1
        rts
.text:  lea     CE_TEXT(a2),a0
        cmp.b   #$27,(a0)                       ; (a ' first: a text, whatever it looks like)
        bne.s   .ttx
        addq.l  #1,a0
.ttx:     moveq   #0,d0
        moveq   #C_BLACK,d1
        rts
.formula:
        moveq   #0,d1
        move.b  CE_ERR(a2),d1
        bne.s   .error
        tst.b   CE_ISTEXT(a2)                   ; a text: as it is, at the left
        beq.s   .number
        bsr     result_text
        moveq   #0,d0
        moveq   #C_BLACK,d1
        rts
.error: subq.w  #1,d1
        lsl.w   #2,d1
        lea     err_texts,a0
        move.l  (a0,d1.w),a0
        moveq   #1,d0
        move.l  #C_RED,d1
        rts
.number:
        fmove.d CE_VALUE(a2),fp0
        moveq   #0,d1
        move.b  CE_FMT(a2),d1
        and.b   #FMT_MASK,d1
        beq.s   .general
        bsr     fmt_fixed
        bra.s   .shown
.general:
        bsr     fmt_num
.shown: moveq   #1,d0
        moveq   #C_BLACK,d1
        rts

; The text formula A2 gave → A0, 0-ended (in res_buf, no more than its room)
result_text:
        movem.l d1/a1,-(sp)
        move.l  CE_VALUE(a2),a0
        move.w  CE_VALUE+4(a2),d1
        lea     res_buf,a1
        cmp.w   #RES_MAX-1,d1
        bls.s   .n
        move.w  #RES_MAX-1,d1
.n:     subq.w  #1,d1
        bmi.s   .end
.each:  move.b  (a0)+,(a1)+
        dbf     d1,.each
.end:   clr.b   (a1)
        lea     res_buf,a0
        movem.l (sp)+,d1/a1
        rts

; The scroll bar at the right of the grid
draw_bar:
        moveq   #0,d1
        move.w  area_w,d1
        moveq   #0,d2
        move.w  grid_y0,d2
        moveq   #SB_W,d3
        moveq   #0,d4
        move.w  grid_y1,d4
        sub.w   d2,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     thumb_place                     ; → D2 its top, D4 its height
        moveq   #0,d1
        move.w  area_w,d1
        addq.w  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
        rts

; The thumb → D2 its top, D4 its height (the rows shown of all of them)
thumb_place:
        movem.l d0-d1/d3/d5-d6,-(sp)
        moveq   #0,d6
        move.w  grid_y1,d6
        sub.w   grid_y0,d6                      ; the bar's height
        moveq   #0,d5
        move.w  rows,d5
        move.l  #NROWS,d0
        move.l  d6,d4
        mulu.l  d5,d4
        divul.l d0,d1:d4
        cmp.l   #16,d4
        bhs.s   .tall
        moveq   #16,d4
.tall:  cmp.l   d6,d4
        bls.s   .fits
        move.l  d6,d4
.fits:  sub.l   d5,d0                           ; how far it may go
        move.l  d6,d2
        sub.l   d4,d2
        tst.l   d0
        ble.s   .top
        moveq   #0,d1
        move.w  trow,d1
        mulu.l  d1,d2
        divul.l d0,d1:d2
        bra.s   .at
.top:   moveq   #0,d2
.at:    add.w   grid_y0,d2
        movem.l (sp)+,d0-d1/d3/d5-d6
        rts

; The foot: a message; or what is chosen's count, sum and average; or what an error means
draw_status:
        moveq   #0,d1
        moveq   #0,d2
        move.w  grid_y1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     status_buf,a1
        clr.b   (a1)
        move.l  msg,d0
        beq.s   .range
        move.l  d0,a0
        bsr     append
        bra     .draw
.range: bsr     is_range
        beq     .error
        bsr     sel_stats                       ; → D2 the count, FP0 the sum
        lea     txt_count,a0
        bsr     append
        move.l  d2,d0
        bsr     number
        tst.l   d2
        beq     .draw
        lea     txt_sum,a0
        bsr     append
        fmove.x fp0,-(sp)
        bsr     shown_number
        lea     txt_average,a0
        bsr     append
        fmove.x (sp)+,fp0
        fdiv.l  d2,fp0
        bsr     shown_number
        bra.s   .draw
.error: move.w  cur_c,d0                        ; an error: what it means
        move.w  cur_r,d1
        bsr     cell_at
        cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .draw
        moveq   #0,d0
        move.b  CE_ERR(a2),d0
        beq.s   .draw
        subq.w  #1,d0
        lsl.w   #2,d0
        lea     err_means,a0
        move.l  (a0,d0.w),a0
        bsr     append
.draw:  lea     status_buf,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  grid_y1,d2
        addq.w  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; FP0 after A1, as a cell 14 letters wide would show it
shown_number:
        move.l  a0,-(sp)
        moveq   #14,d0
        bsr     fmt_num
        bsr     append
        move.l  (sp)+,a0
        rts

; What is chosen: its numbers → D2 their count, FP0 their sum
sel_stats:
        movem.l d0-d1/d3-d7/a2,-(sp)
        fmove.l #0,fp0
        moveq   #0,d2
        move.w  sr0,d7
.row:   move.w  sc0,d6
.col:   move.l  d6,d0
        move.l  d7,d1
        bsr     cell_at
        move.b  CE_KIND(a2),d0
        cmp.b   #K_NUMBER,d0
        beq.s   .take
        cmp.b   #K_FORMULA,d0
        bne.s   .on
        tst.b   CE_ERR(a2)
        bne.s   .on
        tst.b   CE_ISTEXT(a2)
        bne.s   .on
.take:  fadd.d  CE_VALUE(a2),fp0
        addq.l  #1,d2
.on:    addq.w  #1,d6
        cmp.w   sc1,d6
        bls.s   .col
        addq.w  #1,d7
        cmp.w   sr1,d7
        bls.s   .row
        movem.l (sp)+,d0-d1/d3-d7/a2
        rts

; The question when it closes with changes: Save, Don't Save, Cancel
draw_ask:
        bsr     ask_box                         ; → D1, D2 its top left
        movem.l d1-d2,-(sp)
        move.l  #ASK_W,d3
        moveq   #ASK_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp),d1-d2
        lea     txt_ask,a0
        add.w   #16,d1
        add.w   #18,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d6
.button:
        movem.l (sp),d1-d2
        bsr     ask_button                      ; → D1–D4 its place
        lea     txt_save,a0
        moveq   #1,d5
        tst.w   d6
        beq.s   .label
        moveq   #0,d5
        lea     txt_dontsave,a0
        cmp.w   #1,d6
        beq.s   .label
        lea     txt_cancel,a0
.label: rom     ROM_GUIBUTTON
        addq.w  #1,d6
        cmp.w   #3,d6
        blo.s   .button
        addq.l  #8,sp
        rts

; The question's box → D1, D2 its top left, in the middle
ask_box:
        moveq   #0,d1
        move.w  win_w,d1
        sub.w   #ASK_W,d1
        asr.w   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #ASK_H,d2
        asr.w   #1,d2
        rts

; Its button D6 (0 Save, 1 Don't Save, 2 Cancel) in the box at D1, D2 → D1–D4 its place
ask_button:
        move.w  #ASK_W-(3*(BTN_W+8)),d0
        add.w   d0,d1
        move.w  d6,d0
        mulu.w  #BTN_W+8,d0
        add.w   d0,d1
        add.w   #ASK_H-BTN_H-14,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; ── Pressed, dragged ─────────────────────────────────────────────────────────

press:  tst.w   asking
        bne     ask_press
        tst.w   charting
        bne     chart_press
        move.l  d1,d5                           ; the point
        move.l  d2,d6
        move.l  d3,d7                           ; the keys held
        clr.l   msg
        btst    #5,d7                           ; the right button: its menu
        beq.s   .left
        bsr     commit_editing
        lea     popup,a0
        move.l  #APP_POPUP,d0
        rts
.left:  cmp.w   #TOP_H,d6
        blt     top_press
        cmp.w   grid_y1,d6
        bge     find_press
        clr.w   ffocus                          ; (the keys the sheet's again)
        cmp.w   area_w,d5
        bge     bar_press
        bsr     commit_editing
        cmp.w   grid_y0,d6
        blt     head_press
        cmp.w   #ROWHEAD_W,d5
        blt     row_press
        bsr     col_at
        tst.l   d0
        bmi     redraw_only
        move.w  d0,cur_c
        bsr     row_at
        move.w  d0,cur_r
        btst    #0,d7                           ; Shift: from where it was chosen
        bne.s   .held
        move.w  cur_c,anc_c
        move.w  cur_r,anc_r
.held:  btst    #4,d7                           ; a double-click: what is in it edited
        beq.s   .drag
        moveq   #1,d0
        bsr     begin_edit
        bra     redraw
.drag:  move.w  #1,dragging
        bra     redraw

; The band at the top pressed: in the field, what is in the cell edited, the cursor where it is pressed
top_press:
        cmp.w   #FIELD_X,d5
        blt     none
        tst.w   editing
        bne.s   .at
        moveq   #1,d0
        bsr     begin_edit
.at:    lea     field,a0
        moveq   #FIELD_X,d1
        move.l  d5,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   #FIELD_X+8,d3
        move.l  fcur,d5
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only

; A column's head pressed: at the line at its right, its width dragged; else all of it chosen
head_press:
        moveq   #0,d0
        move.w  lcol,d0
        moveq   #ROWHEAD_W,d2
.each:  cmp.w   #NCOLS,d0
        bhs.s   .choose
        bsr     col_w
        add.l   d1,d2
        move.l  d5,d3
        sub.l   d2,d3
        addq.l  #3,d3
        cmp.l   #5,d3
        bls.s   .line
        cmp.w   area_w,d2
        bge.s   .choose
        addq.w  #1,d0
        bra.s   .each
.line:  bsr     remember                        ; (its width as it was: a step)
        move.w  d0,rcol
        move.w  #3,dragging
        bra     redraw_only
.choose:
        bsr     col_at
        tst.l   d0
        bmi     none
        move.w  d0,cur_c
        move.w  d0,anc_c
        clr.w   cur_r
        move.w  #NROWS-1,anc_r
        bsr     make_title
        bra     redraw_only

; A row's head pressed: all of it chosen
row_press:
        bsr     row_at
        move.w  d0,cur_r
        move.w  d0,anc_r
        clr.w   cur_c
        move.w  #NCOLS-1,anc_c
        bra     redraw

; The scroll bar pressed: on the thumb it is dragged, above or below it a page
bar_press:
        bsr     thumb_place
        cmp.w   d2,d6
        blt.s   .up
        add.w   d2,d4
        cmp.w   d4,d6
        bge.s   .down
        move.w  #2,dragging
        sub.w   d2,d6
        move.w  d6,grab
        bra     redraw_only
.up:    move.w  rows,d0
        sub.w   d0,trow
        bra.s   .clamp
.down:  move.w  rows,d0
        add.w   d0,trow
.clamp: bsr     clamp_view
        bra     redraw_only

; Each frame the button is held: the cells chosen to the pointer (scrolled at the edges), the thumb,
; or a column's width
drag:   move.l  d1,d5
        move.l  d2,d6
        cmp.w   #2,dragging
        beq     .thumb
        cmp.w   #3,dragging
        beq     .width
        cmp.w   #1,dragging
        bne     none
        cmp.w   grid_y0,d6                      ; at the edges: scrolled
        bge.s   .low
        move.w  frz,d0
        cmp.w   trow,d0
        bhs.s   .low
        subq.w  #1,trow
.low:   move.w  grid_y1,d0
        subq.w  #2,d0
        cmp.w   d0,d6
        blt.s   .side
        addq.w  #1,trow
        bsr     clamp_view
.side:  cmp.w   #ROWHEAD_W,d5
        bge.s   .rightedge
        tst.w   lcol
        beq.s   .at
        subq.w  #1,lcol
        bra.s   .at
.rightedge:
        cmp.w   area_w,d5
        blt.s   .at
        cmp.w   #NCOLS-1,lcol
        bhs.s   .at
        addq.w  #1,lcol
.at:    bsr     col_at
        tst.l   d0
        bpl.s   .col
        move.w  #NCOLS-1,d0
.col:   move.w  d0,cur_c
        bsr     row_at
        move.w  d0,cur_r
        bsr     make_title
        bra     redraw_only
.thumb: sub.w   grab,d6                         ; the thumb's top where the pointer has it
        sub.w   grid_y0,d6
        bpl.s   .pos
        moveq   #0,d6
.pos:   bsr     thumb_place                     ; (D4 its height)
        moveq   #0,d0
        move.w  grid_y1,d0
        sub.w   grid_y0,d0
        sub.w   d4,d0                           ; how far it goes
        ble     redraw_only
        ext.l   d6
        move.l  #NROWS,d1
        sub.w   rows,d1
        ble     redraw_only
        mulu.l  d1,d6
        divul.l d0,d2:d6
        move.w  d6,trow
        bsr     clamp_view
        bra     redraw_only
.width: move.w  rcol,d0                         ; its width: as far as the pointer, in letters
        bsr     col_x
        move.l  d5,d2
        sub.l   d1,d2
        subq.l  #6-3,d2
        bpl.s   .wpos
        moveq   #0,d2
.wpos:  divu.w  #CELL,d2
        cmp.w   #MIN_W,d2
        bhs.s   .wmin
        moveq   #MIN_W,d2
.wmin:  cmp.w   #MAX_W,d2
        bls.s   .wmax
        moveq   #MAX_W,d2
.wmax:  lea     widths,a0
        cmp.b   (a0,d0.w),d2
        beq     none
        move.b  d2,(a0,d0.w)
        move.w  #1,modified
        bsr     make_title
        bra     redraw_only

; The wheel: three rows a step
wheel:  muls.w  #3,d1
        add.w   d1,trow
        bsr     clamp_view
        bra     redraw_only

; The question pressed (D1, D2): Save, Don't Save or Cancel
ask_press:
        move.l  d1,d5
        move.l  d2,d6
        moveq   #0,d7
.each:  bsr     ask_box
        move.l  d6,-(sp)
        move.w  d7,d6
        bsr     ask_button
        move.l  (sp)+,d6
        rom     ROM_GUIHIT
        tst.l   d0
        bne.s   .hit
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .each
        bra     none
.hit:   move.l  d7,d0
; The answer D0: 0 saved (closed after), 1 not saved (closed), 2 not closed
ask_answer:
        clr.w   asking
        tst.w   d0
        bne.s   .other
        tst.b   keep                            ; no file yet: its name asked first
        beq.s   .sheet
        bsr     save_doc
        bne     redraw_only
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts
.sheet: move.w  #1,closing
        bra     save_sheet
.other: cmp.w   #1,d0
        bne     redraw_only
        clr.w   modified
        moveq   #APP_CLOSE,d0
        rts

; ── Keys ─────────────────────────────────────────────────────────────────────

key:    clr.w   dragging
        tst.w   charting
        bne     chart_key
        tst.w   asking
        beq.s   .keys
        cmp.w   #KEY_RETURN,d2                  ; Return saves, Esc cancels
        bne.s   .esc
        moveq   #0,d0
        bra     ask_answer
.esc:   cmp.w   #KEY_ESC,d2
        bne     none
        moveq   #2,d0
        bra     ask_answer
.keys:  clr.l   msg
        tst.w   editing
        bne     edit_key
        tst.w   finding                         ; the find bar: its field's
        beq.s   .sheet
        bsr     find_key
        beq     redraw_only
.sheet: btst    #3,d3                           ; Cmd
        bne     cmd_key
        btst    #1,d3                           ; (Ctrl: not typed)
        bne     none
        cmp.w   #KEY_F2,d2
        bne.s   .ret
        moveq   #1,d0
        bsr     begin_edit
        bra     redraw
.ret:   cmp.w   #KEY_RETURN,d2
        beq.s   .down
        cmp.w   #KEY_ENTER,d2
        bne.s   .tab
.down:  moveq   #0,d0                           ; down (Shift: up)
        moveq   #1,d1
        btst    #0,d3
        beq.s   .go
        moveq   #-1,d1
.go:    bsr     step
        bra     redraw
.tab:   cmp.w   #KEY_TAB,d2
        bne.s   .clear
        moveq   #1,d0
        btst    #0,d3
        beq.s   .tgo
        moveq   #-1,d0
.tgo:   moveq   #0,d1
        bra.s   .go
.clear: cmp.w   #KEY_BACKSPACE,d2
        beq.s   .empty
        cmp.w   #KEY_DELETE,d2
        bne.s   .escape
.empty: bsr     clear_range
        bra     redraw
.escape:
        cmp.w   #KEY_ESC,d2
        bne.s   .move
        move.w  cur_c,anc_c
        move.w  cur_r,anc_r
        bra     redraw
.move:  bsr     move_key                        ; Z set if it was one
        beq     redraw
        tst.l   d1                              ; a letter: a cell typed, from nothing
        beq     none
        cmp.l   #32,d1
        blo     none
        cmp.l   #127,d1
        beq     none
        moveq   #0,d0
        bsr     begin_edit
; A key while a cell is typed in: the field's (letters, Left, Right, Backspace …); Return, Tab,
; Up and Down put it in the cell and move on, Esc leaves the cell as it was
edit_key:
        movem.l d1-d3,-(sp)
        lea     field,a0
        moveq   #TEXT_MAX,d4
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        movem.l (sp)+,d1-d3
        tst.l   d0
        bmi.s   .other
        and.l   #$FFFF,d0
        move.l  d0,fcur
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only
.other: cmp.w   #KEY_ESC,d2
        bne.s   .ret
        clr.w   editing
        bra     redraw
.ret:   btst    #3,d3                           ; Cmd: it put in, then the Cmd key
        beq.s   .keys
        cmp.w   #KEY_Z,d2                       ; (Cmd+Z: what is typed forgotten, as Esc)
        bne.s   .cmd
        clr.w   editing
        bra     redraw
.cmd:   bsr     commit_editing
        bra     cmd_key
.keys:  cmp.w   #KEY_RETURN,d2
        beq.s   .down
        cmp.w   #KEY_ENTER,d2
        bne.s   .tab
.down:  moveq   #0,d0
        moveq   #1,d1
        btst    #0,d3
        beq.s   .go
        moveq   #-1,d1
.go:    bsr     commit_editing
        bsr     step
        bra     redraw
.tab:   cmp.w   #KEY_TAB,d2
        bne.s   .up
        moveq   #1,d0
        btst    #0,d3
        beq.s   .tgo
        moveq   #-1,d0
.tgo:   moveq   #0,d1
        bra.s   .go
.up:    moveq   #0,d0
        moveq   #-1,d1
        cmp.w   #KEY_UP,d2
        beq.s   .go
        moveq   #1,d1
        cmp.w   #KEY_DOWN,d2
        beq.s   .go
        bra     none

; The cursor a step D0 columns, D1 rows on (as far as it may go), nothing chosen
step:   movem.l d0-d1,-(sp)
        add.w   cur_c,d0
        bpl.s   .c0
        moveq   #0,d0
.c0:    cmp.w   #NCOLS,d0
        blo.s   .c1
        move.w  #NCOLS-1,d0
.c1:    move.w  d0,cur_c
        move.w  d0,anc_c
        add.w   cur_r,d1
        bpl.s   .r0
        moveq   #0,d1
.r0:    cmp.w   #NROWS,d1
        blo.s   .r1
        move.w  #NROWS-1,d1
.r1:    move.w  d1,cur_r
        move.w  d1,anc_r
        movem.l (sp)+,d0-d1
        rts

; The moving keys (D2, D3 those held), Shift choosing → Z set if it was one
move_key:
        movem.l d0-d1/d4-d7,-(sp)
        move.l  d3,d7
        move.w  cur_c,d5
        move.w  cur_r,d6
        cmp.w   #KEY_LEFT,d2
        bne.s   .right
        subq.w  #1,d5
        btst    #3,d7
        beq     .moved
        moveq   #0,d5
        bra     .moved
.right: cmp.w   #KEY_RIGHT,d2
        bne.s   .up
        addq.w  #1,d5
        btst    #3,d7
        beq     .moved
        bsr     used_extent                     ; Cmd: to the last column used (or Z)
        move.l  d1,d5
        bpl     .moved
        move.w  #NCOLS-1,d5
        bra     .moved
.up:    cmp.w   #KEY_UP,d2
        bne.s   .down
        subq.w  #1,d6
        btst    #3,d7
        beq     .moved
        moveq   #0,d6
        bra     .moved
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .home
        addq.w  #1,d6
        btst    #3,d7
        beq     .moved
        bsr     used_extent                     ; Cmd: to the last row used
        move.l  d0,d6
        bpl     .moved
        moveq   #0,d6
        bra     .moved
.home:  cmp.w   #KEY_HOME,d2
        bne.s   .end
        moveq   #0,d5
        btst    #3,d7
        beq     .moved
        moveq   #0,d6
        bra     .moved
.end:   cmp.w   #KEY_END,d2
        bne.s   .pgup
        bsr     used_extent
        move.l  d1,d5
        bpl.s   .endrow
        moveq   #0,d5
.endrow:
        btst    #3,d7
        beq     .moved
        move.l  d0,d6
        bpl     .moved
        moveq   #0,d6
        bra     .moved
.pgup:  cmp.w   #KEY_PAGEUP,d2
        bne.s   .pgdn
        sub.w   rows,d6
        move.w  rows,d0
        sub.w   d0,trow
        bra     .moved
.pgdn:  cmp.w   #KEY_PAGEDOWN,d2
        bne     .not
        add.w   rows,d6
        move.w  rows,d0
        add.w   d0,trow
.moved: tst.w   d5                              ; as far as they may go
        bpl.s   .c0
        moveq   #0,d5
.c0:    cmp.w   #NCOLS,d5
        blt.s   .c1
        move.w  #NCOLS-1,d5
.c1:    tst.w   d6
        bpl.s   .r0
        moveq   #0,d6
.r0:    cmp.w   #NROWS,d6
        blt.s   .r1
        move.w  #NROWS-1,d6
.r1:    move.w  d5,cur_c
        move.w  d6,cur_r
        btst    #0,d7                           ; Shift: chosen from where it was
        bne.s   .shift
        move.w  d5,anc_c
        move.w  d6,anc_r
.shift: bsr     clamp_view
        movem.l (sp)+,d0-d1/d4-d7
        cmp.w   d0,d0                           ; (Z set: it was one)
        rts
.not:   movem.l (sp)+,d0-d1/d4-d7
        moveq   #1,d0
        rts

; Keys with Cmd (D2 the key, D3 those held)
cmd_key:
        cmp.w   #KEY_Z,d2                       ; Cmd+Z undoes, Shift redoes
        bne.s   .sav
        btst    #0,d3
        bne     do_redo
        bra     do_undo
.sav:   cmp.w   #KEY_1,d2                       ; Cmd+1: the next number format
        beq     do_format
        cmp.w   #KEY_B,d2                       ; Cmd+B bold, Cmd+K the letters' colour, Shift+Cmd+K the ground's
        beq     do_bold
        cmp.w   #KEY_K,d2
        bne.s   .nok
        btst    #0,d3
        bne     do_ground
        bra     do_ink
.nok:
        cmp.w   #KEY_EQUAL,d2                   ; Cmd+= puts in, Cmd+- takes away
        beq.s   .ins
        cmp.w   #KEY_MINUS,d2
        bne.s   .save
        bsr     whole_cols
        beq     del_cols
        bra     del_rows
.ins:   bsr     whole_cols
        beq     ins_cols
        bra     ins_rows
.save:  cmp.w   #KEY_S,d2
        bne.s   .oox
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.oox:     cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_P,d2
        beq     print_doc
        cmp.w   #KEY_A,d2
        beq     do_all
        cmp.w   #KEY_X,d2
        beq     do_cut
        cmp.w   #KEY_C,d2
        beq     do_copy
        cmp.w   #KEY_V,d2
        beq     do_paste
        cmp.w   #KEY_D,d2
        beq     fill_down
        cmp.w   #KEY_R,d2
        beq     fill_right
        cmp.w   #KEY_T,d2
        beq     auto_sum
        cmp.w   #KEY_F,d2
        beq     open_find
        cmp.w   #KEY_G,d2                       ; Cmd+G: the cells chosen as a chart
        beq     open_chart
        cmp.w   #KEY_RBRACKET,d2
        beq     wider
        cmp.w   #KEY_LBRACKET,d2
        beq     narrower
        bsr     move_key                        ; Cmd and the arrows: to the edges
        bne     none
        bra     redraw

; An item of its menu
menu_chosen:
        clr.l   msg
        bsr     commit_editing
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_PRINT,d1
        beq     print_doc
        cmp.w   #M_FILLDOWN,d1
        beq     fill_down
        cmp.w   #M_FILLRIGHT,d1
        beq     fill_right
        cmp.w   #M_SUM,d1
        beq     auto_sum
        cmp.w   #M_CLEAR,d1
        beq     .clear
        cmp.w   #M_WIDER,d1
        beq     wider
        cmp.w   #M_NARROWER,d1
        beq     narrower
        cmp.w   #M_CUT,d1
        beq     do_cut
        cmp.w   #M_COPY,d1
        beq     do_copy
        cmp.w   #M_PASTE,d1
        beq     do_paste
        cmp.w   #M_INSROWS,d1
        beq     ins_rows
        cmp.w   #M_DELROWS,d1
        beq     del_rows
        cmp.w   #M_INSCOLS,d1
        beq     ins_cols
        cmp.w   #M_DELCOLS,d1
        beq     del_cols
        cmp.w   #M_SORTUP,d1
        beq     sort_up
        cmp.w   #M_SORTDOWN,d1
        beq     sort_down
        cmp.w   #M_FORMAT,d1
        beq     do_format
        cmp.w   #M_BOLD,d1
        beq     do_bold
        cmp.w   #M_INK,d1
        beq     do_ink
        cmp.w   #M_GROUND,d1
        beq     do_ground
        cmp.w   #M_CHART,d1
        beq     open_chart
        cmp.w   #M_FREEZE,d1
        beq     do_freeze
        cmp.w   #M_FMT0,d1                      ; (each kind's own)
        blo.s   .rest
        moveq   #7,d2
        and.w   d1,d2
        cmp.w   #M_GROUND0,d1
        bhs     set_ground
        move.l  d2,d3
        cmp.w   #M_INK0,d1
        bhs     set_ink
        bra     set_format
.rest:
        cmp.w   #M_FIND,d1
        beq     open_find
        bra     none
.clear: bsr     clear_range
        bra     redraw

; ── Found ────────────────────────────────────────────────────────────────────

; Cmd+F: the find bar at the foot, the cursor after what was looked for last
open_find:
        move.w  #1,finding
        move.w  #1,ffocus
        lea     find_buf,a0
        bsr     letters
        move.w  d0,fcurf
        bra     redraw_only

; A key with the find bar open (D1–D3 as EV_KEY gives it) → Z set if it was the bar's
find_key:
        movem.l d0-d5/a0-a1,-(sp)
        cmp.w   #KEY_ESC,d2                     ; Esc closes it
        bne.s   .focus
        clr.w   finding
        clr.w   ffocus
        bra.s   .took
.focus: tst.w   ffocus
        beq     .not
        cmp.w   #KEY_TAB,d2                     ; Tab: the other field
        bne.s   .ret
        eor.w   #3,ffocus
        bra     .took
.ret:   cmp.w   #KEY_RETURN,d2                  ; Return: the next found (Shift: the one before)
        beq.s   .go
        cmp.w   #KEY_ENTER,d2
        bne.s   .field
.go:    cmp.w   #2,ffocus                       ; (in the second: replaced, and the next)
        bne.s   .next
        bsr     replace_one
        bra.s   .took
.next:  moveq   #1,d0
        btst    #0,d3
        beq.s   .way
        moveq   #-1,d0
.way:   bsr     find_next
        bra.s   .took
.field: bsr     its_field
        move.l  a1,-(sp)
        moveq   #FB_ROOM,d4
        moveq   #0,d5
        move.w  (a1),d5
        rom     ROM_GUIFIELDKEY
        move.l  (sp)+,a1
        tst.l   d0
        bmi.s   .other
        move.w  d0,(a1)
.took:  movem.l (sp)+,d0-d5/a0-a1
        cmp.w   d0,d0                           ; (Z set)
        rts
.other: movem.l (sp),d0-d3                      ; not the field's: the Cmd keys, and those that go up and
        btst    #3,d3                           ;   down, are the sheet's; no other does anything to it
        bne.s   .not
        cmp.w   #KEY_UP,d2
        beq.s   .not
        cmp.w   #KEY_DOWN,d2
        beq.s   .not
        cmp.w   #KEY_PAGEUP,d2
        beq.s   .not
        cmp.w   #KEY_PAGEDOWN,d2
        bne.s   .took
.not:   movem.l (sp)+,d0-d5/a0-a1
        moveq   #1,d0                           ; (Z clear; D0 changed)
        rts

; The field typed in → A0 its text, A1 where its cursor is kept
its_field:
        lea     find_buf,a0
        lea     fcurf,a1
        cmp.w   #2,ffocus
        bne.s   .done
        lea     repl_buf,a0
        lea     fcurr,a1
.done:  rts

; The foot pressed (D5, D6 the point, D7 the keys held): one of the find bar's fields, Next, Replace or All
find_press:
        tst.w   finding
        beq     none
        moveq   #1,d4
        moveq   #FB_FX,d1
        moveq   #FB_W,d3
        bsr     .hit
        bne.s   .field
        moveq   #2,d4
        move.l  #FB_TX,d1
        moveq   #FB_W,d3
        bsr     .hit
        beq.s   .next
.field: bsr     commit_editing
        move.w  d4,ffocus
        bsr     its_field
        move.l  a1,-(sp)
        moveq   #FB_FX,d1
        cmp.w   #1,d4
        beq.s   .its
        move.l  #FB_TX,d1
.its:   move.l  d5,d2
        moveq   #FB_W,d3
        moveq   #0,d5
        move.w  (a1),d5
        rom     ROM_GUIFIELDHIT
        move.l  (sp)+,a1
        move.w  d0,(a1)
        bra     redraw
.next:  move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr.s   .hit
        beq.s   .repl
        bsr     commit_editing
        moveq   #1,d0
        btst    #0,d7                           ; (Shift: the one before)
        beq.s   .way
        moveq   #-1,d0
.way:   bsr     find_next
        bra     redraw
.repl:  move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr.s   .hit
        beq.s   .all
        bsr     commit_editing
        bsr     replace_one
        bra     redraw
.all:   move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr.s   .hit
        beq     none
        bsr     commit_editing
        bsr     replace_all
        bra     redraw
.hit:   move.l  d4,-(sp)                        ; (Z clear: pressed)
        moveq   #0,d2
        move.w  grid_y1,d2
        addq.w  #FB_Y,d2
        moveq   #FB_H,d4
        rom     ROM_GUIHIT
        move.l  (sp)+,d4
        tst.l   d0
        rts

; The next cell that has find_buf in it (D0 = 1; −1 the one before), from the cursor on, a row at a time and
; round again: the cursor there; a beep and "Not found" if there is none
find_next:
        movem.l d0-d7/a0-a2,-(sp)
        clr.l   msg
        move.l  d0,d7
        tst.b   find_buf
        beq     .out
        moveq   #0,d6                           ; D6 the cell: row × columns + column
        move.w  cur_r,d6
        mulu.w  #NCOLS,d6
        moveq   #0,d0
        move.w  cur_c,d0
        add.l   d0,d6
        move.l  #(NCOLS*NROWS),d5               ; (each once, where it stands the last)
.each:  add.l   d7,d6
        bpl.s   .low
        move.l  #(NCOLS*NROWS)-1,d6
.low:   cmp.l   #(NCOLS*NROWS),d6
        blo.s   .cell
        moveq   #0,d6
.cell:  move.l  d6,d1
        divul.l #NCOLS,d0:d1                    ; D0 its column, D1 its row
        bsr     cell_at
        tst.b   CE_KIND(a2)
        beq.s   .on
        lea     CE_TEXT(a2),a0                  ; what was typed
        bsr     has_found
        beq.s   .found
        movem.l d0-d1/d5-d7,-(sp)               ; what it shows, as wide as its column is
        lea     widths,a0
        move.b  (a0,d0.w),d0
        and.l   #$FF,d0
        bsr     cell_shown
        movem.l (sp)+,d0-d1/d5-d7
        bsr     has_found
        beq.s   .found
.on:    subq.l  #1,d5
        bne.s   .each
        bsr     beep
        move.l  #txt_notfound,msg
        bra.s   .out
.found: move.w  d0,cur_c
        move.w  d0,anc_c
        move.w  d1,cur_r
        move.w  d1,anc_r
        bsr     show_cur
.out:   movem.l (sp)+,d0-d7/a0-a2
        rts

; Has the text A0 find_buf in it, letters' case aside? → Z set if it has
has_found:
        move.l  a0,-(sp)
.from:  bsr.s   starts_with
        beq.s   .out
        tst.b   (a0)+
        bne.s   .from
        cmp.l   #0,a0                           ; (Z clear)
.out:   movem.l (sp)+,a0
        rts

; Does the text A0 start with find_buf, letters' case aside? → Z set if it does
starts_with:
        movem.l d0-d4/a0-a1,-(sp)
        lea     find_buf,a1
        moveq   #0,d3                           ; the bytes before (the text's, the found's)
        moveq   #0,d4
.each:  move.b  (a1)+,d1
        beq.s   .out                            ; (Z set)
        move.b  (a0)+,d0
        beq.s   .no
        move.b  d0,d2
        bsr     small                           ; (D3 the one before)
        move.b  d2,d3
        exg     d0,d1
        exg     d3,d4
        move.b  d0,d2
        bsr     small
        move.b  d2,d3
        exg     d3,d4
        cmp.b   d0,d1
        beq.s   .each
.no:    moveq   #1,d0
.out:   movem.l (sp)+,d0-d4/a0-a1
        rts

; What was typed in cell A2 with repl_buf in the place of every find_buf → in repl_line; D2 how many there were, −1
; if that is longer than a cell has room for
replace_in:
        movem.l d0-d1/d3-d4/a0-a1/a3,-(sp)
        moveq   #0,d2
        moveq   #TEXT_MAX-1,d4                  ; D4 the bytes there is room for
        lea     find_buf,a0
        moveq   #-1,d3                          ; D3 the bytes looked for
.len:   addq.l  #1,d3
        tst.b   (a0)+
        bne.s   .len
        lea     CE_TEXT(a2),a0
        lea     repl_line,a1
.at:    tst.b   (a0)
        beq.s   .end
        bsr.s   starts_with
        beq.s   .put
        subq.l  #1,d4
        bmi.s   .long
        move.b  (a0)+,(a1)+
        bra.s   .at
.put:   addq.l  #1,d2
        add.l   d3,a0
        lea     repl_buf,a3
.byte:  move.b  (a3)+,d0
        beq.s   .at
        subq.l  #1,d4
        bmi.s   .long
        move.b  d0,(a1)+
        bra.s   .byte
.long:  moveq   #-1,d2
.end:   clr.b   (a1)
        movem.l (sp)+,d0-d1/d3-d4/a0-a1/a3
        rts

; Replace: what is looked for in the cell the cursor is in; then the next that has it
replace_one:
        movem.l d0-d2/a0-a2,-(sp)
        tst.b   find_buf
        beq.s   .out
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        bsr.s   replace_in
        tst.l   d2
        bmi.s   .long
        beq.s   .next
        bsr     remember
        lea     repl_line,a0
        bsr     set_cell
        bsr     recalc
        move.w  #1,modified
        bsr     make_title
.next:  moveq   #1,d0
        bsr     find_next
        bra.s   .out
.long:  bsr     beep
        move.l  #txt_noroom,msg
.out:   movem.l (sp)+,d0-d2/a0-a2
        rts

; All: what is looked for in every cell of those chosen, or in all there are if only one is; one step to undo.
; "N changed", and how many it did not fit in
replace_all:
        movem.l d0-d4/a0-a2,-(sp)
        tst.b   find_buf
        beq     .out
        bsr     sel_rect
        bsr     is_range
        bne.s   .these
        clr.w   sc0
        clr.w   sr0
        move.w  #NCOLS-1,sc1
        move.w  #NROWS-1,sr1
.these: moveq   #0,d3                           ; D3 the cells changed, D4 those it does not fit in
        moveq   #0,d4
        moveq   #0,d0
        moveq   #0,d1
        move.w  sr0,d1
.row:   move.w  sc0,d0
.cell:  bsr     cell_at
        tst.b   CE_KIND(a2)
        beq.s   .on
        bsr     replace_in
        tst.l   d2
        beq.s   .on
        bmi.s   .long
        tst.l   d3
        bne.s   .set
        bsr     remember
.set:   addq.l  #1,d3
        lea     repl_line,a0
        bsr     set_cell
        bra.s   .on
.long:  addq.l  #1,d4
.on:    addq.w  #1,d0
        cmp.w   sc1,d0
        bls.s   .cell
        addq.w  #1,d1
        cmp.w   sr1,d1
        bls.s   .row
        move.l  d3,d0
        or.l    d4,d0
        bne.s   .some
        bsr     beep
        move.l  #txt_notfound,msg
        bra.s   .out
.some:  tst.l   d3
        beq.s   .say
        bsr     recalc
        move.w  #1,modified
        bsr     make_title
.say:   lea     repl_said,a1
        move.l  d3,d0
        bsr     number
        lea     txt_changed,a0
        bsr     append
        tst.l   d4
        beq.s   .said
        move.b  #',',(a1)+
        move.b  #' ',(a1)+
        move.l  d4,d0
        bsr     number
        lea     txt_toolong,a0
        bsr     append
        bsr     beep
.said:  move.l  #repl_said,msg
.out:   movem.l (sp)+,d0-d4/a0-a2
        rts

; The byte D0 (D3 the byte before it) as a small letter: A–Z, and À–Þ in UTF-8 (after $C3)
small:  cmp.b   #'A',d0
        blo.s   .c3
        cmp.b   #'Z',d0
        bhi.s   .c3
        add.b   #32,d0
        rts
.c3:    cmp.b   #$C3,d3
        bne.s   .done
        cmp.b   #$80,d0
        blo.s   .done
        cmp.b   #$9E,d0
        bhi.s   .done
        cmp.b   #$97,d0                         ; (× is not a letter)
        beq.s   .done
        add.b   #$20,d0
.done:  rts

; The foot: the find bar if it is open (Find and Replace, their fields, Next, Replace, All, a message), or the status line
draw_foot:
        tst.w   finding
        beq     draw_status
        moveq   #0,d1
        moveq   #0,d2
        move.w  grid_y1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d6
        move.w  grid_y1,d6                      ; D6 its top
        lea     txt_find,a0
        moveq   #FB_FL,d1
        bsr.s   .text
        lea     txt_replace,a0
        move.l  #FB_RL,d1
        bsr.s   .text
        lea     find_buf,a0
        moveq   #FB_FX,d1
        moveq   #1,d7
        move.w  fcurf,d5
        bsr.s   .field
        lea     repl_buf,a0
        move.l  #FB_TX,d1
        moveq   #2,d7
        move.w  fcurr,d5
        bsr.s   .field
        lea     txt_next,a0
        move.l  #FB_NX,d1
        moveq   #FB_NW,d3
        bsr.s   .button
        lea     txt_replace,a0
        move.l  #FB_RX,d1
        moveq   #FB_RW,d3
        bsr.s   .button
        lea     txt_all,a0
        move.l  #FB_AX,d1
        moveq   #FB_AW,d3
        bsr.s   .button
        move.l  msg,d0
        beq.s   .done
        move.l  d0,a0
        move.l  #FB_MSG,d1
.text:  move.l  d6,d2
        addq.l  #5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts
.field: ext.l   d5                              ; (its cursor, if it is the one typed in)
        cmp.w   ffocus,d7
        beq.s   .typed
        moveq   #-1,d5
.typed: move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_W,d3
        moveq   #FB_H,d4
        rom     ROM_GUIFIELD
        rts
.button:
        move.l  d6,d2
        addq.l  #FB_Y,d2
        moveq   #FB_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        rts

; ── What is done ─────────────────────────────────────────────────────────────

; A cell typed in where the cursor is: from nothing (D0 = 0) or from what is in it (D0 = 1)
begin_edit:
        movem.l d0-d1/a0-a2,-(sp)
        clr.b   field
        clr.l   fcur
        tst.l   d0
        beq.s   .on
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        lea     CE_TEXT(a2),a0
        lea     field,a1
        bsr     copy
        move.l  #-1,fcur                        ; (at its end)
.on:    move.w  #1,editing
        move.l  frames,t0
        clr.w   blink
        movem.l (sp)+,d0-d1/a0-a2
        rts

; What is typed put in the cell (if a cell is typed in)
commit_editing:
        tst.w   editing
        beq.s   .done
        movem.l d0-d1/a0,-(sp)
        clr.w   editing
        bsr     remember
        move.w  cur_c,d0
        move.w  cur_r,d1
        lea     field,a0
        bsr     set_cell
        bsr     recalc
        move.w  #1,modified
        movem.l (sp)+,d0-d1/a0
.done:  rts

; What is chosen emptied
clear_range:
        movem.l d0-d1/a0,-(sp)
        bsr     remember
        bsr     sel_rect
        lea     txt_nothing,a0
        move.w  sr0,d1
.row:   move.w  sc0,d0
.col:   bsr     set_cell
        addq.w  #1,d0
        cmp.w   sc1,d0
        bls.s   .col
        addq.w  #1,d1
        cmp.w   sr1,d1
        bls.s   .row
        bsr     recalc
        move.w  #1,modified
        movem.l (sp)+,d0-d1/a0
        rts

; All chosen
do_all: move.w  #NCOLS-1,anc_c
        move.w  #NROWS-1,anc_r
        clr.w   cur_c
        clr.w   cur_r
        bra     redraw

; Cut, copy: what is chosen onto the host's clipboard, the cells as they are typed, a tab between
; them and a line each row; and kept, to know them again when they are pasted (their cells moved)
do_cut: bsr     do_copy
        bsr     clear_range
        bra     redraw
do_copy:
        bsr     sel_rect
        move.l  clip,a1
        move.l  clip,a3
        add.l   #CLIP_MAX-TEXT_MAX-4,a3         ; (as much as there is room for)
        move.w  sr0,d1
.row:   move.w  sc0,d0
.col:   cmp.l   a3,a1
        bhs.s   .full
        bsr     cell_at
        lea     CE_TEXT(a2),a0
.text:  move.b  (a0)+,(a1)+
        bne.s   .text
        subq.l  #1,a1
        cmp.w   sc1,d0
        beq.s   .eol
        move.b  #9,(a1)+
        addq.w  #1,d0
        bra.s   .col
.eol:   move.b  #10,(a1)+
        addq.w  #1,d1
        cmp.w   sr1,d1
        bls.s   .row
.full:  move.l  a1,d0
        sub.l   clip,d0
        move.l  d0,mine_len                     ; kept: the text, and where it came from
        move.l  clip,a0
        move.l  mine,a1
        move.l  d0,d1
        bra.s   .kn
.keep:  move.b  (a0)+,(a1)+
.kn:    subq.l  #1,d1
        bpl.s   .keep
        move.w  sc0,copy_c
        move.w  sr0,copy_r
        move.l  clip,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        bra     redraw_only

; Paste: the clipboard's text into the cells from the cursor, a tab between cells and a line each
; row (as Calc copies, and other programs copy a table); what Calc copied has its formulas' cells
; moved as far as it is from where it was copied. One cell pasted on a range fills it.
do_paste:
        move.l  clip,HOST+HOST_ARG0
        move.l  #CLIP_MAX,HOST+HOST_ARG1
        move.l  #HOST_CLIPGET,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d7
        ble     beep_none
        bsr     remember
        cmp.l   #CLIP_MAX,d7
        blo.s   .some
        move.l  #CLIP_MAX-1,d7
.some:  move.l  clip,a0
        clr.b   (a0,d7.l)                       ; (a 0 after it)
        clr.w   shifting                        ; Calc's own: the same as was copied
        cmp.l   mine_len,d7
        bne.s   .size
        move.l  clip,a0
        move.l  mine,a1
        move.l  d7,d0
        subq.l  #1,d0
.cmp:   cmpm.b  (a0)+,(a1)+
        bne.s   .size
        subq.l  #1,d0
        bpl.s   .cmp
        move.w  #1,shifting
.size:  move.l  clip,a0                         ; its rows and columns
        bsr     table_size                      ; → D0 columns, D1 rows
        bsr     sel_rect
        cmp.w   #1,d0                           ; one cell on a range: each of its cells
        bne.s   .table
        cmp.w   #1,d1
        bne.s   .table
        bsr     is_range
        beq.s   .table
        move.w  sr0,d6
.frow:  move.w  sc0,d5
.fcol:  move.w  d5,d0                           ; (each moved as far as it is from where it came)
        sub.w   copy_c,d0
        move.w  d0,move_c
        move.w  d6,d0
        sub.w   copy_r,d0
        move.w  d0,move_r
        move.l  clip,a0
        bsr     paste_cell
        addq.w  #1,d5
        cmp.w   sc1,d5
        bls.s   .fcol
        addq.w  #1,d6
        cmp.w   sr1,d6
        bls.s   .frow
        bra     .done
.table: move.l  d0,d2                           ; the cells from the cursor: chosen after
        move.l  d1,d3
        move.w  sc0,d0                          ; (all moved as far as the cursor is from where
        sub.w   copy_c,d0                       ; they came)
        move.w  d0,move_c
        move.w  sr0,d0
        sub.w   copy_r,d0
        move.w  d0,move_r
        move.w  sc0,d5
        move.w  sr0,d6
        move.l  clip,a0
.cell:  tst.b   (a0)
        beq.s   .chosen
        bsr     paste_cell                      ; (A0 after it, at its tab or its line's end)
        move.b  (a0),d0
        beq.s   .chosen
        addq.l  #1,a0
        cmp.b   #9,d0
        bne.s   .line
        addq.w  #1,d5
        bra.s   .cell
.line:  move.w  sc0,d5                          ; (a CR before the line's end: in the text, cut)
        addq.w  #1,d6
        bra.s   .cell
.chosen:
        move.w  sc0,cur_c
        move.w  sr0,cur_r
        move.w  sc0,d0
        add.w   d2,d0
        subq.w  #1,d0
        cmp.w   #NCOLS,d0
        blo.s   .ac
        move.w  #NCOLS-1,d0
.ac:    move.w  d0,anc_c
        move.w  sr0,d0
        add.w   d3,d0
        subq.w  #1,d0
        cmp.w   #NROWS,d0
        blo.s   .ar
        move.w  #NROWS-1,d0
.ar:    move.w  d0,anc_r
.done:  bsr     recalc
        move.w  #1,modified
        bra     redraw

; The cell's text at A0 (up to a tab, a line's end or the end) into the cell D5, D6 (if there is
; one), its formula's cells moved if it is Calc's own (shifting) → A0 at its end
paste_cell:
        movem.l d0-d4/a1-a2,-(sp)
        lea     line_buf,a1
        lea     line_buf+TEXT_MAX-1,a2
.take:  move.b  (a0),d0
        beq.s   .taken
        cmp.b   #9,d0
        beq.s   .taken
        cmp.b   #10,d0
        beq.s   .taken
        addq.l  #1,a0
        cmp.b   #13,d0
        beq.s   .take
        cmp.l   a2,a1
        bhs.s   .take
        move.b  d0,(a1)+
        bra.s   .take
.taken: clr.b   (a1)
        bsr     cut_utf8                        ; (no letter cut in two)
        cmp.w   #NCOLS,d5
        bhs.s   .done
        cmp.w   #NROWS,d6
        bhs.s   .done
        move.l  a0,-(sp)
        lea     line_buf,a0
        tst.w   shifting
        beq.s   .put
        move.w  move_c,d0                       ; moved as far as it is from where it was copied
        ext.l   d0
        move.w  move_r,d1
        ext.l   d1
        lea     shift_buf,a1
        bsr     shift_refs
        lea     shift_buf,a0
.put:   move.l  d5,d0
        move.l  d6,d1
        bsr     set_cell
        move.l  (sp)+,a0
.done:  movem.l (sp)+,d0-d4/a1-a2
        rts

; The text in line_buf: a letter its end cuts in two taken away
cut_utf8:
        movem.l d0-d2/a0-a1,-(sp)
        lea     line_buf,a1
        move.l  a1,a0
.end:   tst.b   (a0)+
        bne.s   .end
        subq.l  #1,a0                           ; (its 0)
        move.l  a0,d2
.back:  cmp.l   a1,a0                           ; back over the later bytes to the letter's first
        beq.s   .done
        move.b  -1(a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .lead
        subq.l  #1,a0
        bra.s   .back
.lead:  move.b  -1(a0),d0                       ; its first byte: how many it needs
        cmp.b   #$C0,d0
        blo.s   .done
        moveq   #2,d1
        cmp.b   #$E0,d0
        blo.s   .need
        moveq   #3,d1
        cmp.b   #$F0,d0
        blo.s   .need
        moveq   #4,d1
.need:  sub.l   a0,d2                           ; how many it has
        addq.l  #1,d2
        cmp.l   d1,d2
        bhs.s   .done
        clr.b   -1(a0)                          ; cut: it goes
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The table's size in the text A0 → D0 its columns (the most a row has), D1 its rows
table_size:
        movem.l d2-d3/a0,-(sp)
        moveq   #0,d0
        moveq   #0,d1
        moveq   #1,d2                           ; this row's
.each:  move.b  (a0)+,d3
        beq.s   .end
        cmp.b   #9,d3
        bne.s   .line
        addq.l  #1,d2
        bra.s   .each
.line:  cmp.b   #10,d3
        bne.s   .each
        addq.l  #1,d1
        cmp.l   d2,d0
        bhs.s   .row
        move.l  d2,d0
.row:   moveq   #1,d2
        tst.b   (a0)
        bne.s   .each
        bra.s   .done
.end:   addq.l  #1,d1                           ; the last row, without its line's end
        cmp.l   d2,d0
        bhs.s   .done
        move.l  d2,d0
.done:  movem.l (sp)+,d2-d3/a0
        rts

; Fill down: each column's first row chosen into the rows under it, its formula's cells moved as
; far down; fill right, the first column into those at its right
fill_down:
        bsr     sel_rect
        move.w  sr0,d0
        cmp.w   sr1,d0
        beq     beep_none
        bsr     remember
        move.w  sc0,d5
.col:   move.w  sr0,d6
.row:   addq.w  #1,d6
        cmp.w   sr1,d6
        bhi.s   .next
        move.l  d5,d0
        move.w  sr0,d1
        bsr     cell_at
        lea     CE_TEXT(a2),a0
        lea     shift_buf,a1
        moveq   #0,d0
        move.l  d6,d1
        sub.w   sr0,d1
        ext.l   d1
        bsr     shift_refs
        lea     shift_buf,a0
        move.l  d5,d0
        move.l  d6,d1
        bsr     set_cell
        bra.s   .row
.next:  addq.w  #1,d5
        cmp.w   sc1,d5
        bls.s   .col
        bra     filled
fill_right:
        bsr     sel_rect
        move.w  sc0,d0
        cmp.w   sc1,d0
        beq     beep_none
        bsr     remember
        move.w  sr0,d6
.row:   move.w  sc0,d5
.col:   addq.w  #1,d5
        cmp.w   sc1,d5
        bhi.s   .next
        move.w  sc0,d0
        move.l  d6,d1
        bsr     cell_at
        lea     CE_TEXT(a2),a0
        lea     shift_buf,a1
        move.l  d5,d0
        sub.w   sc0,d0
        ext.l   d0
        moveq   #0,d1
        bsr     shift_refs
        lea     shift_buf,a0
        move.l  d5,d0
        move.l  d6,d1
        bsr     set_cell
        bra.s   .col
.next:  addq.w  #1,d6
        cmp.w   sr1,d6
        bls.s   .row
filled: bsr     recalc
        move.w  #1,modified
        bra     redraw

; AutoSum: =SUM( ) of the numbers right above the cursor (or, with none, right at its left) put in it
auto_sum:
        move.w  cur_c,d5
        move.w  cur_r,d6
        move.l  d6,d7                           ; above: the first row with a number, up from it
.up:    tst.w   d7
        beq.s   .upend
        move.l  d5,d0
        move.l  d7,d1
        subq.w  #1,d1
        bsr     cell_at
        bsr     has_number
        bne.s   .upend
        subq.w  #1,d7
        bra.s   .up
.upend: cmp.w   d6,d7
        beq.s   .left
        lea     line_buf,a1                     ; =SUM(B2:B5)
        lea     txt_sumof,a0
        bsr     append
        move.l  d5,d0
        move.l  d7,d1
        bsr     ref_name
        move.b  #':',(a1)+
        move.l  d5,d0
        move.l  d6,d1
        subq.w  #1,d1
        bsr     ref_name
        bra.s   .put
.left:  move.l  d5,d7
.lloop: tst.w   d7
        beq.s   .lend
        move.l  d7,d0
        subq.w  #1,d0
        move.l  d6,d1
        bsr     cell_at
        bsr     has_number
        bne.s   .lend
        subq.w  #1,d7
        bra.s   .lloop
.lend:  cmp.w   d5,d7
        beq     beep_none
        lea     line_buf,a1
        lea     txt_sumof,a0
        bsr     append
        move.l  d7,d0
        move.l  d6,d1
        bsr     ref_name
        move.b  #':',(a1)+
        move.l  d5,d0
        subq.w  #1,d0
        move.l  d6,d1
        bsr     ref_name
.put:   move.b  #')',(a1)+
        clr.b   (a1)
        bsr     remember
        lea     line_buf,a0
        move.l  d5,d0
        move.l  d6,d1
        bsr     set_cell
        move.w  d5,anc_c
        move.w  d6,anc_r
        bsr     recalc
        move.w  #1,modified
        bra     redraw

; Z set if the cell A2 has a number (a formula's too)
has_number:
        cmp.b   #K_NUMBER,CE_KIND(a2)
        beq.s   .done
        cmp.b   #K_FORMULA,CE_KIND(a2)
.done:  rts

; The columns chosen a letter wider, or narrower
wider:  moveq   #1,d2
        bra.s   widths_by
narrower:
        moveq   #-1,d2
widths_by:
        bsr     remember
        bsr     sel_rect
        lea     widths,a0
        move.w  sc0,d0
.each:  move.b  (a0,d0.w),d1
        add.b   d2,d1
        cmp.b   #MIN_W,d1
        blt.s   .next
        cmp.b   #MAX_W,d1
        bgt.s   .next
        move.b  d1,(a0,d0.w)
.next:  addq.w  #1,d0
        cmp.w   sc1,d0
        bls.s   .each
        move.w  #1,modified
        bra     redraw

; ── Undone, redone ──────────────────────────────────────────────────────────

; Before a change: the sheet as it is kept to come back to (and nothing to redo)
remember:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  fbuf,a0
        bsr     snap_write
        move.l  #UNDO_MAX,r_bot
        bsr     push_undo
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The sheet as it is at A0: its bytes (a long), the widths, the cursor and where the choice starts,
; then each cell with something in it (its place, a word as two bytes, and its text and 0), $FFFF
snap_write:
        movem.l d0-d2/a0-a3,-(sp)
        move.l  a0,a3
        addq.l  #4,a0
        lea     widths,a1
        moveq   #NCOLS-1,d0
.wd:    move.b  (a1)+,(a0)+
        dbf     d0,.wd
        move.w  cur_c,(a0)+
        move.w  cur_r,(a0)+
        move.w  anc_c,(a0)+
        move.w  anc_r,(a0)+
        move.l  cells,a2
        moveq   #0,d1
.cell:  tst.b   CE_KIND(a2)
        bne.s   .keep
        tst.b   CE_FMT(a2)
        bne.s   .keep
        tst.b   CE_GROUND(a2)
        beq.s   .next
.keep:  move.w  d1,d0
        lsr.w   #8,d0
        move.b  d0,(a0)+
        move.b  d1,(a0)+
        move.b  CE_FMT(a2),(a0)+
        move.b  CE_GROUND(a2),(a0)+
        lea     CE_TEXT(a2),a1
.tx:    move.b  (a1)+,(a0)+
        bne.s   .tx
.next:  lea     CELL_SIZE(a2),a2
        addq.w  #1,d1
        cmp.w   #NCOLS*NROWS,d1
        blo.s   .cell
        st      (a0)+
        st      (a0)+
        move.l  a0,d0
        addq.l  #1,d0
        and.l   #-2,d0
        sub.l   a3,d0
        move.l  d0,(a3)
        movem.l (sp)+,d0-d2/a0-a3
        rts

; The sheet put back as it was kept at A0 (every formula worked out again)
snap_read:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  a0,-(sp)
        move.l  cells,a1
        move.l  #(CELLS_BYTES/4)-1,d0
.clr:   clr.l   (a1)+
        subq.l  #1,d0
        bpl.s   .clr
        move.l  (sp)+,a0
        addq.l  #4,a0
        lea     widths,a1
        moveq   #NCOLS-1,d0
.wd:    move.b  (a0)+,(a1)+
        dbf     d0,.wd
        move.w  (a0)+,cur_c
        move.w  (a0)+,cur_r
        move.w  (a0)+,anc_c
        move.w  (a0)+,anc_r
.cell:  moveq   #0,d1
        move.b  (a0)+,d1
        lsl.w   #8,d1
        move.b  (a0)+,d1
        cmp.w   #$FFFF,d1
        beq.s   .done
        divu.w  #NCOLS,d1                       ; its column and row
        move.l  d1,d0
        swap    d0
        ext.l   d0
        ext.l   d1
        move.b  (a0)+,d2                        ; its format, its ground, its text
        move.b  (a0)+,-(sp)
        bsr     set_cell
        bsr     cell_at
        move.b  d2,CE_FMT(a2)
        move.b  (sp)+,CE_GROUND(a2)
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .cell
.done:  bsr     recalc
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The sheet kept at A0 onto the steps undone: after the others, its size after it (the oldest
; dropped to make room)
push_undo:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  (a0),d2
.room:  move.l  u_top,d0
        add.l   d2,d0
        addq.l  #4,d0
        cmp.l   r_bot,d0
        bls.s   .fits
        tst.l   u_top
        beq.s   .done
        bsr     drop_oldest
        bra.s   .room
.fits:  move.l  ubuf,a1
        add.l   u_top,a1
        move.l  d2,d0
        lsr.l   #1,d0
        bra.s   .cn
.cp:    move.w  (a0)+,(a1)+
.cn:    subq.l  #1,d0
        bpl.s   .cp
        move.l  d2,(a1)
        addq.l  #4,d2
        add.l   d2,u_top
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The sheet kept at A0 onto the steps to redo: before the others, from the top down
push_redo:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  (a0),d2
.room:  move.l  r_bot,d0
        sub.l   d2,d0
        cmp.l   u_top,d0
        bge.s   .fits
        tst.l   u_top
        beq.s   .done
        bsr     drop_oldest
        bra.s   .room
.fits:  move.l  d0,r_bot
        move.l  ubuf,a1
        add.l   d0,a1
        lsr.l   #1,d2
        bra.s   .cn
.cp:    move.w  (a0)+,(a1)+
.cn:    subq.l  #1,d2
        bpl.s   .cp
.done:  movem.l (sp)+,d0-d2/a0-a1
        rts

; The oldest step undone forgotten (the rest moved down)
drop_oldest:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  ubuf,a1
        move.l  (a1),d2
        addq.l  #4,d2                           ; (its size after it)
        lea     (a1,d2.l),a0
        move.l  u_top,d0
        sub.l   d2,d0
        move.l  d0,u_top
        lsr.l   #1,d0
        bra.s   .mn
.mv:    move.w  (a0)+,(a1)+
.mn:    subq.l  #1,d0
        bpl.s   .mv
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Cmd+Z: the sheet as it was before the last change (as it is now, to be redone)
do_undo:
        tst.l   u_top
        beq     beep_none
        move.l  fbuf,a0
        bsr     snap_write
        move.l  ubuf,a1
        add.l   u_top,a1
        move.l  -(a1),d2
        sub.l   d2,a1
        move.l  a1,d0
        sub.l   ubuf,d0
        move.l  d0,u_top
        move.l  a1,a0
        bsr     snap_read
        move.l  fbuf,a0
        bsr     push_redo
        bra.s   undone

; Shift+Cmd+Z: the change undone last done again
do_redo:
        cmp.l   #UNDO_MAX,r_bot
        beq     beep_none
        move.l  fbuf,a0
        bsr     snap_write
        move.l  ubuf,a0
        add.l   r_bot,a0
        move.l  (a0),d2
        add.l   d2,r_bot
        bsr     snap_read
        move.l  fbuf,a0
        bsr     push_undo
undone: clr.w   editing
        move.w  #1,modified
        bsr     show_cur
        bsr     make_title
        bra     redraw

; ── Rows and columns put in, taken away ───────────────────────────────────

; As many rows as are chosen put in above them, or taken away; columns at their left
ins_rows:
        moveq   #1,d0
        moveq   #0,d1
        bra.s   restructure
del_rows:
        moveq   #1,d0
        moveq   #1,d1
        bra.s   restructure
ins_cols:
        moveq   #0,d0
        moveq   #0,d1
        bra.s   restructure
del_cols:
        moveq   #0,d0
        moveq   #1,d1
; Z set if whole columns are chosen (and not all of the sheet)
whole_cols:
        bsr     sel_rect
        tst.w   sr0
        bne.s   .no
        cmp.w   #NROWS-1,sr1
        bne.s   .no
        tst.w   sc0
        bne.s   .yes
        cmp.w   #NCOLS-1,sc1
        beq.s   .no
.yes:   cmp.w   d0,d0
        rts
.no:    moveq   #1,d0
        rts

; D0 rows (1) or columns (0), D1 taken away (1) or put in (0)
restructure:
        move.w  d0,rs_axis
        move.w  d1,rs_del
        bsr     sel_rect
        move.w  sc0,d2                          ; the first, how many, all there are
        move.w  sc1,d3
        move.w  #NCOLS,d4
        tst.w   rs_axis
        beq.s   .cols
        move.w  sr0,d2
        move.w  sr1,d3
        move.w  #NROWS,d4
.cols:  sub.w   d2,d3
        addq.w  #1,d3
        move.w  d2,rs_at
        move.w  d3,rs_n
        tst.w   rs_del
        bne.s   .ok
        move.w  d4,d5                           ; put in: the last ones must have nothing in them
        sub.w   d3,d5
.last:  move.w  d5,d0
        bsr     line_empty
        bne     .full
        addq.w  #1,d5
        cmp.w   d4,d5
        blo.s   .last
.ok:    bsr     remember
        bsr     move_lines
        move.l  cells,a2                        ; every formula's cells moved
        moveq   #0,d6
.each:  cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .next
        lea     CE_TEXT(a2),a0
        lea     shift_buf,a1
        bsr     restruct_refs
        move.l  d6,d1
        divu.w  #NCOLS,d1
        move.l  d1,d0
        swap    d0
        ext.l   d0
        ext.l   d1
        lea     shift_buf,a0
        bsr     set_cell
.next:  lea     CELL_SIZE(a2),a2
        addq.w  #1,d6
        cmp.w   #NCOLS*NROWS,d6
        blo.s   .each
        bsr     recalc
        move.w  #1,modified
        bsr     make_title
        bra     redraw
.full:  move.l  #txt_notempty,msg
        bra     beep_none

; Row (or column, rs_axis) D0 has nothing in it? → Z set if so
line_empty:
        movem.l d0-d2/a2,-(sp)
        moveq   #0,d1
.each:  tst.w   rs_axis
        beq.s   .col
        movem.l d0-d1,-(sp)
        exg     d0,d1
        bsr     cell_at
        movem.l (sp)+,d0-d1
        bra.s   .at
.col:   movem.l d0-d1,-(sp)
        bsr     cell_at
        movem.l (sp)+,d0-d1
.at:    tst.b   CE_KIND(a2)
        bne.s   .no
        addq.w  #1,d1
        move.w  #NROWS,d2
        tst.w   rs_axis
        beq.s   .lim
        move.w  #NCOLS,d2
.lim:   cmp.w   d2,d1
        blo.s   .each
        movem.l (sp)+,d0-d2/a2
        cmp.w   d0,d0
        rts
.no:    movem.l (sp)+,d0-d2/a2
        moveq   #1,d0
        rts

; The cells (and the columns' widths) moved: rs_n lines at rs_at put in (empty) or taken away
move_lines:
        movem.l d0-d7/a0-a2,-(sp)
        move.w  rs_at,d4
        move.w  rs_n,d5
        tst.w   rs_axis
        beq     .columns
        move.w  #NROWS,d7                       ; rows: whole rows of cells at once
        tst.w   rs_del
        bne.s   .rdel
        move.w  d7,d6                           ; put in: from the last down, each from n above
.rins:  subq.w  #1,d6
        move.w  d6,d0
        sub.w   d5,d0
        cmp.w   d4,d0
        blt.s   .rclear
        bsr     .rowcopy
        bra.s   .rins
.rclear:
        move.w  d4,d6                           ; the rows put in: empty
        move.w  d5,d3
        bra.s   .rcn
.rdel:  move.w  d4,d6                           ; taken away: from the first up, each from n below
.rd:    move.w  d6,d0
        add.w   d5,d0
        cmp.w   d7,d0
        bhs.s   .rdend
        bsr     .rowcopy
        addq.w  #1,d6
        bra.s   .rd
.rdend: move.w  d7,d6                           ; the last n: empty
        sub.w   d5,d6
        move.w  d5,d3
.rcn:   subq.w  #1,d3
        bmi     .done
        moveq   #0,d0
        move.w  d6,d1
        bsr     cell_at
        move.w  #(NCOLS*CELL_SIZE/4)-1,d2
.rz:    clr.l   (a2)+
        dbf     d2,.rz
        addq.w  #1,d6
        bra.s   .rcn
.rowcopy:                                       ; (row D0 to row D6)
        move.w  d0,d1
        moveq   #0,d0
        bsr     cell_at
        move.l  a2,a0
        move.w  d6,d1
        bsr     cell_at
        move.w  #(NCOLS*CELL_SIZE/4)-1,d2
.rc:    move.l  (a0)+,(a2)+
        dbf     d2,.rc
        rts
.columns:                                       ; columns: in each row, and the widths
        lea     widths,a1
        moveq   #-1,d1                          ; (the widths first, as a row of their own)
.crow:  move.w  #NCOLS,d7
        tst.w   rs_del
        bne.s   .cdel
        move.w  d7,d6
.cins:  subq.w  #1,d6
        move.w  d6,d0
        sub.w   d5,d0
        cmp.w   d4,d0
        blt.s   .cclear
        bsr     .cellcopy
        bra.s   .cins
.cclear:
        move.w  d4,d6
        move.w  d5,d3
        bra.s   .ccn
.cdel:  move.w  d4,d6
.cd:    move.w  d6,d0
        add.w   d5,d0
        cmp.w   d7,d0
        bhs.s   .cdend
        bsr     .cellcopy
        addq.w  #1,d6
        bra.s   .cd
.cdend: move.w  d7,d6
        sub.w   d5,d6
        move.w  d5,d3
.ccn:   subq.w  #1,d3
        bmi.s   .cnext
        tst.w   d1
        bpl.s   .cz
        move.b  #DEF_W,(a1,d6.w)
        bra.s   .cz2
.cz:    move.w  d6,d0
        bsr     cell_at
        moveq   #(CELL_SIZE/4)-1,d2
.czl:   clr.l   (a2)+
        dbf     d2,.czl
.cz2:   addq.w  #1,d6
        bra.s   .ccn
.cnext: addq.w  #1,d1
        cmp.w   #NROWS,d1
        blo     .crow
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts
.cellcopy:                                      ; (in row D1, column D0 to column D6)
        tst.w   d1
        bpl.s   .cc
        move.b  (a1,d0.w),(a1,d6.w)
        rts
.cc:    bsr     cell_at
        move.l  a2,a0
        move.w  d6,d0
        bsr     cell_at
        moveq   #(CELL_SIZE/4)-1,d2
.ccl:   move.l  (a0)+,(a2)+
        dbf     d2,.ccl
        rts

; The text A0 to A1 with its cells moved as rows or columns are put in or taken away (rs_…): those
; after them on by as many; one taken away #REF, or the nearest still there if it ends a range
restruct_refs:
        movem.l d0-d7/a0-a4,-(sp)
        lea     TEXT_MAX-8(a1),a3
        move.l  a0,a2
.sp:    cmp.b   #' ',(a2)
        bne.s   .is
        addq.l  #1,a2
        bra.s   .sp
.is:    cmp.b   #'=',(a2)
        beq.s   .formula
.plain: move.b  (a0)+,(a1)+
        bne.s   .plain
        bra     .done
.formula:
        moveq   #0,d5
.each:  tst.b   (a0)
        beq     .end
        cmp.l   a3,a1
        bhs     .end
        tst.l   d5
        bne     .copy
        move.l  a0,a4
        bsr     scan_ref                        ; → D0 column, D1 row, D2 its $s, A4 after it
        bne     .copy
        move.l  a0,d6                           ; (where it started)
        move.l  a4,a0
        move.l  d0,d3                           ; D3 its place on the axis
        tst.w   rs_axis
        beq.s   .ax
        move.l  d1,d3
.ax:    move.w  rs_at,d4
        ext.l   d4
        move.w  rs_n,d7
        ext.l   d7
        tst.w   rs_del
        bne.s   .del
        cmp.l   d4,d3                           ; put in: on by n from the first
        blt.s   .put
        add.l   d7,d3
        bra.s   .put
.del:   cmp.l   d4,d3                           ; taken away: after them back by n
        blt.s   .put
        sub.l   d7,d3
        cmp.l   d4,d3
        bge.s   .put
        add.l   d7,d3
.gone:  cmp.l   d4,d3
        blt.s   .put
        cmp.b   #':',(a0)                       ; one taken away: starts a range → the first after
        bne.s   .ends
        move.l  d4,d3
        bra.s   .put
.ends:  move.l  d6,a4                           ; ends one → the last before
        cmp.l   a2,a4
        bls.s   .off
        cmp.b   #':',-1(a4)
        bne.s   .off
        move.l  d4,d3
        subq.l  #1,d3
        bmi.s   .off
.put:   tst.w   rs_axis                         ; its place back in the column or the row
        bne.s   .prow
        move.l  d3,d0
        bra.s   .chk
.prow:  move.l  d3,d1
.chk:   cmp.l   #NCOLS,d0
        bhs.s   .off
        cmp.l   #NROWS,d1
        bhs.s   .off
        btst    #0,d2
        beq.s   .ccx
        move.b  #'$',(a1)+
.ccx:   add.b   #'A',d0
        move.b  d0,(a1)+
        btst    #1,d2
        beq.s   .rrx
        move.b  #'$',(a1)+
.rrx:   move.l  d1,d0
        addq.l  #1,d0
        bsr     number
        moveq   #1,d5
        bra     .each
.off:   lea     txt_refword,a4
.offc:  move.b  (a4)+,(a1)+
        bne.s   .offc
        subq.l  #1,a1
        moveq   #1,d5
        bra     .each
.copy:  move.b  (a0)+,d0
        move.b  d0,(a1)+
        cmp.b   #'"',d0                         ; a text: as it is, to its end
        bne.s   .nquote
.quote: tst.b   (a0)
        beq     .each
        cmp.l   a3,a1
        bhs     .each
        move.b  (a0)+,d0
        move.b  d0,(a1)+
        cmp.b   #'"',d0
        bne.s   .quote
        moveq   #0,d5
        bra     .each
.nquote:
        moveq   #1,d5
        cmp.b   #'$',d0
        beq     .each
        cmp.b   #'_',d0
        beq     .each
        cmp.b   #'.',d0
        beq     .each
        cmp.b   #'0',d0
        blo.s   .out
        cmp.b   #'9',d0
        bls     .each
        cmp.b   #'A',d0
        blo.s   .out
        cmp.b   #'Z',d0
        bls     .each
        cmp.b   #'a',d0
        blo.s   .out
        cmp.b   #'z',d0
        bls     .each
        cmp.b   #$80,d0
        bhs     .each
.out:   moveq   #0,d5
        bra     .each
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; ── Sorted ────────────────────────────────────────────────────────────────

sort_up:
        clr.w   sort_desc
        bra.s   do_sort
sort_down:
        move.w  #1,sort_desc
; The rows chosen (one: from it to the last with something in it) sorted by the cursor's column,
; whole rows moved, their formulas' cells moved with them as when they are pasted
do_sort:
        bsr     sel_rect
        moveq   #0,d6
        move.w  sr0,d6                          ; D6 the first, D7 the last
        moveq   #0,d7
        move.w  sr1,d7
        cmp.w   d6,d7
        bne.s   .rows
        bsr     used_extent
        move.l  d0,d7
.rows:  cmp.l   d6,d7
        ble     beep_none
        move.w  cur_c,sort_key
        bsr     remember
        lea     sort_idx,a0                     ; their order: as they are, then sorted
        move.l  d6,d0
.fill:  move.w  d0,(a0)+
        addq.l  #1,d0
        cmp.l   d7,d0
        bls.s   .fill
        move.l  d7,d5                           ; D5 how many
        sub.l   d6,d5
        addq.l  #1,d5
        moveq   #1,d4                           ; (each put where it goes among those before it)
.ins:   cmp.l   d5,d4
        bhs.s   .sorted
        lea     sort_idx,a0
        move.w  (a0,d4.l*2),d3                  ; D3 its row
        move.l  d4,d2
.back:  subq.l  #1,d2
        bmi.s   .place
        move.w  (a0,d2.l*2),d0
        move.w  d3,d1
        bsr     row_cmp
        ble.s   .place
        move.w  (a0,d2.l*2),2(a0,d2.l*2)
        bra.s   .back
.place: move.w  d3,2(a0,d2.l*2)
        addq.l  #1,d4
        bra.s   .ins
.sorted:
        move.l  d6,d0                           ; the rows as they were, aside
        moveq   #0,d1
        exg     d0,d1
        bsr     cell_at
        move.l  a2,a0
        move.l  fbuf,a1
        move.l  d5,d0
        mulu.l  #NCOLS*CELL_SIZE/4,d0
        bra.s   .cn
.cp:    move.l  (a0)+,(a1)+
.cn:    subq.l  #1,d0
        bpl.s   .cp
        moveq   #0,d4                           ; each in its place
.put:   cmp.l   d5,d4
        bhs     .done
        lea     sort_idx,a0
        moveq   #0,d3
        move.w  (a0,d4.l*2),d3                  ; D3 the row it was
        moveq   #0,d2                           ; D2 the column
.col:   move.l  d3,d0
        sub.l   d6,d0
        mulu.w  #NCOLS,d0
        add.l   d2,d0
        mulu.l  #CELL_SIZE,d0
        move.l  fbuf,a2
        add.l   d0,a2
        move.b  CE_FMT(a2),d7                   ; (its format and its ground go with it)
        lsl.w   #8,d7
        move.b  CE_GROUND(a2),d7
        lea     CE_TEXT(a2),a0
        tst.b   CE_KIND(a2)
        bne.s   .some
        lea     txt_nothing,a0
        bra.s   .set
.some:  lea     shift_buf,a1
        moveq   #0,d0
        move.l  d6,d1
        add.l   d4,d1
        sub.l   d3,d1
        bsr     shift_refs
        lea     shift_buf,a0
.set:   move.l  d2,d0
        move.l  d6,d1
        add.l   d4,d1
        bsr     set_cell
        move.l  a2,-(sp)
        bsr     cell_at
        move.b  d7,CE_GROUND(a2)
        move.w  d7,-(sp)
        move.b  (sp)+,CE_FMT(a2)
        move.l  (sp)+,a2
        addq.l  #1,d2
        cmp.l   #NCOLS,d2
        blo.s   .col
        addq.l  #1,d4
        bra     .put
.done:  bsr     recalc
        move.w  #1,modified
        bsr     make_title
        bra     redraw

; Rows D0 and D1 by the sort's column: → D0 below 0 if D0's goes first, 0 the same, above 0 after;
; flags as D0's (empty cells last either way)
row_cmp:
        movem.l d1-d3/a0-a3,-(sp)
        move.l  d1,-(sp)
        move.l  d0,d1
        moveq   #0,d0
        move.w  sort_key,d0
        and.l   #$FFFF,d1
        bsr     cell_at
        move.l  a2,a3                           ; A3 the first's
        move.l  (sp)+,d1
        and.l   #$FFFF,d1
        bsr     cell_at                         ; A2 the second's
        move.l  a3,a0
        bsr     sort_class
        move.l  d0,d2
        move.l  a2,a0
        bsr     sort_class
        move.l  d0,d3                           ; D2, D3 their classes: 0 number, 1 text, 2 empty
        cmp.l   #2,d2
        beq.s   .e1
        cmp.l   #2,d3
        beq.s   .first                          ; (only the second empty)
        move.l  d2,d0
        sub.l   d3,d0
        bne.s   .dir
        tst.l   d2
        bne.s   .text
        fmove.d CE_VALUE(a3),fp0
        fcmp.d  CE_VALUE(a2),fp0
        fblt    .lt
        fbgt    .gt
        moveq   #0,d0
        bra.s   .dir
.lt:    moveq   #-1,d0
        bra.s   .dir
.gt:    moveq   #1,d0
        bra.s   .dir
.text:  move.l  a2,-(sp)                        ; (a formula's text too)
        move.l  a3,a2
        lea     cmp_a,a1
        bsr     sort_text
        move.l  a0,-(sp)
        move.l  4(sp),a2
        lea     cmp_b,a1
        bsr     sort_text
        move.l  a0,a1
        move.l  (sp)+,a0
        move.l  (sp)+,a2
        bsr     text_cmp
.dir:   tst.w   sort_desc
        beq.s   .out
        neg.l   d0
        bra.s   .out
.e1:    moveq   #0,d0                           ; the first empty: after, unless both are
        cmp.l   #2,d3
        beq.s   .out
        moveq   #1,d0
        bra.s   .out
.first: moveq   #-1,d0
.out:   movem.l (sp)+,d1-d3/a0-a3
        tst.l   d0
        rts

; The cell A0 as it is sorted → D0: 0 a number (a formula's too), 1 a text, 2 nothing (or an error)
sort_class:
        moveq   #2,d0
        move.b  CE_KIND(a0),d1
        beq.s   .done
        moveq   #1,d0
        cmp.b   #K_TEXT,d1
        beq.s   .done
        moveq   #0,d0
        cmp.b   #K_NUMBER,d1
        beq.s   .done
        moveq   #2,d0                           ; a formula: its number, its text, or nothing if it is an error
        tst.b   CE_ERR(a0)
        bne.s   .done
        moveq   #1,d0
        tst.b   CE_ISTEXT(a0)
        bne.s   .done
        moveq   #0,d0
.done:  rts

; The text cell A2 is sorted by → A0 it, 0-ended (a formula's copied to A1, TEXT_MAX at most)
sort_text:
        lea     CE_TEXT(a2),a0
        cmp.b   #K_FORMULA,CE_KIND(a2)
        beq.s   .formula
        rts
.formula:
        movem.l d1/a1,-(sp)
        move.l  CE_VALUE(a2),a0
        move.w  CE_VALUE+4(a2),d1
        bsr     copy_n
        movem.l (sp)+,d1/a0
        rts

; The texts A0 and A1 compared, letters' case aside (å, ä, ö after z) → D0 −1, 0, 1
text_cmp:
        movem.l d1-d2/a0-a1,-(sp)
.each:  move.b  (a0)+,d0
        move.b  (a1)+,d1
        bsr.s   .fold
        exg     d0,d1
        bsr.s   .fold
        exg     d0,d1
        cmp.b   d1,d0
        blo.s   .lt
        bhi.s   .gt
        tst.b   d0
        bne.s   .each
        moveq   #0,d0
        bra.s   .done
.lt:    moveq   #-1,d0
        bra.s   .done
.gt:    moveq   #1,d0
.done:  movem.l (sp)+,d1-d2/a0-a1
        rts
.fold:  cmp.b   #'A',d0                         ; (D0 small; after $C3 (A0, A1 past it), å ä ö
        blo.s   .hi                             ;  Å Ä Ö in Swedish order at the top)
        cmp.b   #'Z',d0
        bhi.s   .hi
        add.b   #32,d0
        rts
.hi:    cmp.b   #$80,d0
        blo.s   .f
        cmp.b   #$9E,d0
        bhi.s   .small
        cmp.b   #$97,d0
        beq.s   .f
        add.b   #$20,d0
.small: cmp.b   #$A5,d0
        bne.s   .ae
        move.b  #$F0,d0
        rts
.ae:    cmp.b   #$A4,d0
        bne.s   .oe
        move.b  #$F1,d0
        rts
.oe:    cmp.b   #$B6,d0
        bne.s   .f
        move.b  #$F2,d0
.f:     rts

; ── A chart ─────────────────────────────────────────────────────────────────
; The cells chosen as bars or lines, on a sheet over them: each column of numbers a series (its name
; the text over it, if there is one), each row a place along (its name the text at its left)

open_chart:
        bsr     commit_editing
        bsr     sel_rect
        bsr     is_range
        beq     .none
        clr.w   ch_names                        ; names over them: the top right cell a text
        move.w  sc1,d0
        move.w  sr0,d1
        bsr     cell_at
        bsr     ch_is_text
        bne.s   .nonames
        move.w  #1,ch_names
.nonames:
        clr.w   ch_labs                         ; names at their left: the bottom left cell a text
        move.w  sc0,d0
        move.w  sr1,d1
        bsr     cell_at
        bsr     ch_is_text
        bne.s   .nolabs
        move.w  #1,ch_labs
.nolabs:
        move.w  sc0,d0
        add.w   ch_labs,d0
        move.w  d0,ch_c0
        move.w  sr0,d1
        add.w   ch_names,d1
        move.w  d1,ch_r0
        move.w  sc1,d2                          ; how many series, how many along
        sub.w   d0,d2
        addq.w  #1,d2
        ble.s   .none
        cmp.w   #CH_SER,d2
        bls.s   .ser
        moveq   #CH_SER,d2
.ser:   move.w  d2,ch_nser
        move.w  sr1,d2
        sub.w   d1,d2
        addq.w  #1,d2
        ble.s   .none
        cmp.w   #CH_CAT,d2
        bls.s   .cat
        moveq   #CH_CAT,d2
.cat:   move.w  d2,ch_ncat
        move.w  #1,charting
        bra     redraw_only
.none:  move.l  #txt_nochart,msg
        bra     beep_none

; Z set if cell A2 is a text (typed, or a formula's)
ch_is_text:
        cmp.b   #K_TEXT,CE_KIND(a2)
        beq.s   .done
        cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .done
        tst.b   CE_ERR(a2)
        bne.s   .done
        cmp.b   #1,CE_ISTEXT(a2)
.done:  rts

; Series D0, place D1 → FP0 its number (0 if it is none)
ch_value:
        movem.l d0-d1/a2,-(sp)
        add.w   ch_c0,d0
        add.w   ch_r0,d1
        bsr     cell_at
        fmove.l #0,fp0
        cmp.b   #K_NUMBER,CE_KIND(a2)
        beq.s   .num
        cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .done
        tst.b   CE_ERR(a2)
        bne.s   .done
        tst.b   CE_ISTEXT(a2)
        bne.s   .done
.num:   fmove.d CE_VALUE(a2),fp0
.done:  movem.l (sp)+,d0-d1/a2
        rts

; Cell A2's text, or its number as one, → A0 (ch_lab, 0-ended, 24 bytes at most)
ch_label:
        movem.l d0-d1/a1,-(sp)
        lea     ch_lab,a1
        cmp.b   #K_TEXT,CE_KIND(a2)
        bne.s   .formula
        lea     CE_TEXT(a2),a0
        moveq   #23,d1
.copy:  move.b  (a0)+,(a1)+
        dbeq    d1,.copy
        clr.b   (a1)
        bra.s   .done
.formula:
        cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .number
        tst.b   CE_ISTEXT(a2)
        beq.s   .number
        move.l  CE_VALUE(a2),a0
        move.w  CE_VALUE+4(a2),d1
        cmp.w   #24,d1
        bls.s   .most
        moveq   #24,d1
.most:     bsr     copy_n
        bra.s   .done
.number:
        clr.b   (a1)
        cmp.b   #K_EMPTY,CE_KIND(a2)
        beq.s   .done
        fmove.d CE_VALUE(a2),fp0
        moveq   #10,d0
        bsr     fmt_num
        lea     ch_lab,a1
.cn:    move.b  (a0)+,(a1)+
        bne.s   .cn
.done:  lea     ch_lab,a0
        movem.l (sp)+,d0-d1/a1
        rts

; Its sheet → D1, D2 its top left (ch_bx, ch_by too), D3, D4 its size
chart_box:
        tst.w   ch_print                        ; (being printed: all the canvas)
        beq.s   .shown
        moveq   #0,d1
        moveq   #0,d2
        move.l  #PC_W,d3
        move.l  #PC_H,d4
        move.w  d1,ch_bx
        move.w  d2,ch_by
        move.w  d3,ch_bw
        move.w  d4,ch_bh
        rts
.shown: move.l  #CH_W,d3
        moveq   #0,d0
        move.w  win_w,d0
        sub.l   #16,d0
        cmp.l   d0,d3
        bls.s   .wide
        move.l  d0,d3
.wide:     move.l  #CH_H,d4
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #16,d0
        cmp.l   d0,d4
        bls.s   .high
        move.l  d0,d4
.high:     moveq   #0,d1
        move.w  win_w,d1
        sub.l   d3,d1
        asr.l   #1,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   d4,d2
        asr.l   #1,d2
        move.w  d1,ch_bx
        move.w  d2,ch_by
        move.w  d3,ch_bw
        move.w  d4,ch_bh
        rts

; Its radio D7 (0 Bars, 1 Lines, 2 Pie) → D1, D2, A0
ch_radio:
        moveq   #0,d1
        move.w  ch_bx,d1
        add.w   ch_bw,d1
        sub.w   #250,d1
        move.w  d7,d0
        mulu.w  #80,d0
        add.w   d0,d1
        moveq   #0,d2
        move.w  ch_by,d2
        add.w   #12,d2
        lea     txt_bars,a0
        tst.w   d7
        beq.s   .done
        lea     txt_lines,a0
        cmp.w   #1,d7
        beq.s   .done
        lea     txt_pie,a0
.done:  rts

; Its Close button → D1–D4
ch_button:
        moveq   #0,d1
        move.w  ch_bx,d1
        add.w   ch_bw,d1
        sub.w   #BTN_W+16,d1
        moveq   #0,d2
        move.w  ch_by,d2
        add.w   ch_bh,d2
        sub.w   #BTN_H+12,d2
        moveq   #BTN_W,d3
        moveq   #BTN_H,d4
        rts

; Its Print button, left of Close → D1–D4
ch_pbutton:
        bsr     ch_button
        sub.w   #BTN_W+8,d1
        rts

; Its Copy button, left of Print → D1–D4
ch_cbutton:
        bsr     ch_pbutton
        sub.w   #BTN_W+8,d1
        rts

; The chart printed (its Print, or Cmd+P): drawn on a canvas of its own as large as the paper has
; room for, then struck a dot a pixel (ESC * 5: 72 an inch, as the pins are apart), its colours as
; greys of their darkness, a band of 8 rows at a time
print_chart:
        movem.l d0-d2/a1,-(sp)                  ; Print's sheet first (ROM_PRINTASK: the printer, the pages, the copies)
        moveq   #0,d1
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        movem.l (sp)+,d0-d2/a1                  ; (the flags as they are)
        bne.s   .pask
        jmp     none                            ; (Cancel)
.pask:
        movem.l d1-d7/a0-a4,-(sp)
        bsr     chart_canvas
        bra     chart_struck

; The chart copied (its Copy, or Cmd+C): drawn as it is printed, then written as the picture on the
; scrap (/system/scrap.n68i, a byte a pixel in NovaOS's colours) for Folio to paste: its ground
; see-through, the look's colours as ones that stay whatever the look (its texts black and grey)
copy_chart:
        movem.l d1-d7/a0-a4,-(sp)
        bsr     chart_canvas
        lea     pcbuf,a0
        move.l  #PC_W*PC_H,d1
.px:    moveq   #0,d0
        move.b  (a0),d0
        cmp.w   #40,d0
        bhs.s   .next
        moveq   #0,d2                           ; its ground: see-through
        cmp.w   #C_WHITE,d0
        bls.s   .put
        moveq   #C_BLACK,d2
        cmp.w   #C_TEXT,d0
        beq.s   .put
        move.w  #148,d2                         ; (the cube's 2, 2, 2: grey)
        cmp.w   #C_TEXTDIM,d0
        beq.s   .put
        moveq   #C_SILVER,d2
.put:   move.b  d2,(a0)
.next:  addq.l  #1,a0
        subq.l  #1,d1
        bne.s   .px
        lea     txt_scrap,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        lea     scrap_head,a0
        moveq   #32,d2
        rom     ROM_WRITE
        lea     pcbuf,a0
        move.l  #PC_W*PC_H,d2
        rom     ROM_WRITE
        move.l  d0,d4
        rom     ROM_CLOSE
        cmp.l   #PC_W*PC_H,d4
        bne.s   .fail
        clr.l   HOST+HOST_ARG0                  ; (the text copied before it is not what Cmd+V means now)
        clr.l   HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        move.l  #txt_chcopied,msg
        movem.l (sp)+,d1-d7/a0-a4
        bra     chart_close
.fail:  move.l  #txt_chnotcopied,msg
        movem.l (sp)+,d1-d7/a0-a4
        bra     beep_none

; The chart drawn on a canvas of its own (pcbuf, PC_W × PC_H), as it is printed: no frame, no buttons
chart_canvas:
        movem.l d0-d4/a0,-(sp)
        moveq   #0,d1                           ; the canvas as it is, for after
        rom     ROM_GFXCANVASGET
        move.l  d0,pc_keep
        moveq   #1,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,pc_keep+4
        moveq   #2,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,pc_keep+8
        moveq   #3,d1
        rom     ROM_GFXCANVASGET
        move.l  d0,pc_keep+12
        lea     pcbuf,a0
        move.l  #PC_W,d1
        move.l  #PC_W,d2
        move.l  #PC_H,d3
        rom     ROM_GFXCANVAS
        moveq   #0,d1
        moveq   #0,d2
        move.l  #PC_W,d3
        move.l  #PC_H,d4
        rom     ROM_GFXCLIP
        move.w  #1,ch_print
        bsr     draw_chart
        clr.w   ch_print
        move.l  pc_keep,a0
        move.l  pc_keep+4,d1
        move.l  pc_keep+8,d2
        move.l  pc_keep+12,d3
        rom     ROM_GFXCANVAS
        moveq   #0,d1
        moveq   #0,d2
        move.l  pc_keep+8,d3
        move.l  pc_keep+12,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4/a0
        rts

; (print_chart goes on: the canvas struck)
chart_struck:
        lea     VID+VID_PALETTE,a0              ; each colour's darkness, 0–64
        lea     pc_dark,a1
        move.w  #255,d7
.pal:   move.l  (a0)+,d0
        moveq   #0,d1                           ; its brightness: (2R + 5G + B) / 8
        move.b  d0,d1
        lsr.l   #8,d0
        moveq   #0,d2
        move.b  d0,d2
        mulu.w  #5,d2
        add.l   d2,d1
        lsr.l   #8,d0
        and.l   #$FF,d0
        add.l   d0,d0
        add.l   d0,d1
        lsr.l   #3,d1                           ; 0–255
        neg.l   d1
        add.l   #255,d1
        lsr.l   #2,d1                           ; dark 0–63
        cmp.l   #4,d1
        bhs.s   .pk
        moveq   #0,d1                           ; (the near white: none)
.pk:    move.b  d1,(a1)+
        dbf     d7,.pal
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d7                           ; D7 the band's first row
.band:  lea     prn_buf,a2
        move.b  #27,(a2)+                       ; ESC * 5, its count, the margin
        move.b  #'*',(a2)+
        move.b  #5,(a2)+
        move.b  #(PC_LEFT+PC_W)&255,(a2)+
        move.b  #(PC_LEFT+PC_W)>>8,(a2)+
        moveq   #PC_LEFT-1,d0
.mar:   clr.b   (a2)+
        dbf     d0,.mar
        moveq   #0,d6                           ; D6 the column
.col:   moveq   #0,d5                           ; its pins
        moveq   #0,d4                           ; D4 the pin (0 the top: bit 7)
.pin:   move.l  d7,d0
        add.l   d4,d0
        cmp.l   #PC_H,d0
        bhs.s   .pdone
        move.l  d0,d1
        mulu.l  #PC_W,d1
        lea     pcbuf,a0
        add.l   d1,a0
        moveq   #0,d1
        move.b  (a0,d6.l),d1
        lea     pc_dark,a0
        move.b  (a0,d1.w),d1                    ; its darkness, against the 8 × 8's
        and.w   #7,d0
        lsl.w   #3,d0
        move.l  d6,d2
        and.w   #7,d2
        add.w   d2,d0
        lea     bayer8,a0
        cmp.b   (a0,d0.w),d1
        bls.s   .nodot
        moveq   #7,d2
        sub.w   d4,d2
        bset    d2,d5
.nodot: addq.w  #1,d4
        cmp.w   #8,d4
        blo.s   .pin
.pdone: move.b  d5,(a2)+
        addq.l  #1,d6
        cmp.l   #PC_W,d6
        blo.s   .col
        move.b  #13,(a2)+                       ; back, and on 8 pins' worth: ESC J 24
        move.b  #27,(a2)+
        move.b  #'J',(a2)+
        move.b  #24,(a2)+
        lea     prn_buf,a0
        move.l  a2,d0
        sub.l   a0,d0
        move.l  a0,HOST+HOST_ARG0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        addq.l  #8,d7
        cmp.l   #PC_H,d7
        blo     .band
        lea     prn_ff,a0
        bsr     prn_str
        movem.l (sp)+,d1-d7/a0-a4
        bra     print_end

; Its plot → D1, D2 its top left, D3, D4 its size (each 16 at least)
ch_plot:
        moveq   #0,d1
        move.w  ch_bx,d1
        add.w   #CH_LX,d1
        moveq   #0,d2
        move.w  ch_by,d2
        add.w   #CH_TY,d2
        moveq   #0,d3
        move.w  ch_bw,d3
        sub.w   #CH_LX+CH_RX,d3
        cmp.w   #16,d3
        bge.s   .wide
        moveq   #16,d3
.wide:     moveq   #0,d4
        move.w  ch_bh,d4
        sub.w   #CH_TY+CH_BY,d4
        cmp.w   #16,d4
        bge.s   .high
        moveq   #16,d4
.high:     rts

; FP0, a number → D0 its place down the plot (D2 its top, D4 its height)
ch_y:   fmove.x fp1,-(sp)
        fsub.d  ch_lo,fp0
        fmove.l d4,fp1
        fmul.x  fp1,fp0
        fmove.d ch_hi,fp1
        fsub.d  ch_lo,fp1
        fdiv.x  fp1,fp0
        fmove.l fp0,d0
        neg.l   d0
        add.l   d4,d0
        add.l   d2,d0
        fmove.x (sp)+,fp1
        rts

draw_chart:
        movem.l d0-d7/a0-a2,-(sp)
        bsr     chart_box
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        tst.w   ch_print                        ; (on paper: no frame round it)
        bne.s   .framed
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
.framed:
        add.w   #16,d1                          ; its title
        add.w   #14,d2
        lea     txt_chart,a0
        moveq   #C_TEXT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        tst.w   ch_print                        ; (on paper: no radios, no buttons)
        bne.s   .kinds
        moveq   #0,d7                           ; Bars, Lines
.radio: bsr     ch_radio
        moveq   #0,d5
        cmp.w   ch_kind,d7
        bne.s   .rad
        moveq   #1,d5
.rad:   rom     ROM_GUIRADIO
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .radio
        bsr     ch_button
        lea     txt_close,a0
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        bsr     ch_pbutton
        lea     txt_print,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        bsr     ch_cbutton
        lea     txt_chcopy,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
.kinds: cmp.w   #2,ch_kind                      ; a pie: of its first series
        bne.s   .series
        bsr     ch_pie
        bra     .done
.series:
        moveq   #0,d7                           ; its series: a square in its colour, its name
.legend:
        moveq   #0,d1
        move.w  ch_bx,d1
        add.w   #16,d1
        move.w  d7,d0
        mulu.w  #96,d0
        add.l   d0,d1
        moveq   #0,d2
        move.w  ch_by,d2
        add.w   #36,d2
        moveq   #10,d3
        moveq   #10,d4
        lea     ch_cols,a0
        moveq   #0,d5
        move.b  (a0,d7.w),d5
        rom     ROM_GFXFILL
        movem.l d1-d2,-(sp)
        tst.w   ch_names
        beq.s   .unnamed
        move.w  ch_c0,d0
        add.w   d7,d0
        move.w  ch_r0,d1
        subq.w  #1,d1
        bsr     cell_at
        bsr     ch_label
        bra.s   .named
.unnamed:
        lea     txt_series,a0
        lea     ch_lab,a1
        bsr     copy
        moveq   #0,d0
        move.w  d7,d0
        addq.l  #1,d0
        bsr     number
        clr.b   (a1)
        lea     ch_lab,a0
.named: movem.l (sp)+,d1-d2
        add.w   #14,d1
        subq.w  #1,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        cmp.w   ch_nser,d7
        blo     .legend
        fmove.l #0,fp2                          ; the lowest and highest (0 among them)
        fmove.l #0,fp3
        moveq   #0,d6
.ms:    moveq   #0,d7
.mc:    move.w  d6,d0
        move.w  d7,d1
        bsr     ch_value
        fcmp.x  fp2,fp0
        fbge    .notlow
        fmove.x fp0,fp2
.notlow:
        fcmp.x  fp3,fp0
        fble    .nothigh
        fmove.x fp0,fp3
.nothigh:
        addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo.s   .mc
        addq.w  #1,d6
        cmp.w   ch_nser,d6
        blo.s   .ms
        fcmp.x  fp2,fp3
        fbgt    .span
        fmove.x fp2,fp3
        fadd.l  #1,fp3
.span:  fmove.x fp3,fp4                         ; a step: 1, 2 or 5 × 10^n, 4 to 10 of them
        fsub.x  fp2,fp4                         ; FP4 the span
        fmove.l #1,fp5                          ; FP5 the step
.up:    fmove.x fp4,fp0
        fdiv.x  fp5,fp0
        fcmp.l  #10,fp0
        fble    .down
        fmul.l  #10,fp5
        bra.s   .up
.down:  fmove.x fp4,fp0
        fdiv.x  fp5,fp0
        fcmp.l  #1,fp0
        fbge    .fine
        fdiv.l  #10,fp5
        bra.s   .down
.fine:  fcmp.l  #2,fp0
        fbgt    .two
        fdiv.l  #5,fp5
        bra.s   .stepped
.two:   fcmp.l  #5,fp0
        fbgt    .stepped
        fdiv.l  #2,fp5
.stepped:
        fmove.d fp5,ch_step
        fmove.x fp2,fp0                         ; the lowest and highest at whole steps
        fdiv.x  fp5,fp0
        fintrz.x fp0,fp1                        ; (down)
        fcmp.x  fp1,fp0
        fbge    .lo
        fsub.l  #1,fp1
.lo:    fmul.x  fp5,fp1
        fmove.d fp1,ch_lo
        fmove.x fp3,fp0
        fdiv.x  fp5,fp0
        fintrz.x fp0,fp1                        ; (up)
        fcmp.x  fp1,fp0
        fble    .hi
        fadd.l  #1,fp1
.hi:    fmul.x  fp5,fp1
        fmove.d fp1,ch_hi
        bsr     ch_plot                         ; the lines across, each with its number
        fmove.d ch_lo,fp0
.grid:  fmove.x fp0,-(sp)                       ; (sp+4) the number
        bsr     ch_plot
        bsr     ch_y                            ; → D0
        move.l  d0,-(sp)                        ; (sp) its place down
        move.l  d0,d2
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        fmove.x 4(sp),fp0
        ftst.x  fp0
        fbne    .gl
        moveq   #C_TEXTDIM,d5
.gl:    rom     ROM_GFXFILL
        fmove.x 4(sp),fp0
        moveq   #9,d0
        bsr     fmt_num                         ; → A0
        move.l  a0,-(sp)
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        bsr     ch_plot
        sub.l   d0,d1
        subq.l  #6,d1
        move.l  4(sp),d2                        ; (its middle on the line)
        subq.l  #6,d2
        move.l  (sp)+,a0
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.l  #4,sp
        fmove.x (sp)+,fp0
        fadd.d  ch_step,fp0
        fmove.d ch_step,fp1                     ; (no further than the highest, a little over)
        fdiv.l  #2,fp1
        fadd.d  ch_hi,fp1
        fcmp.x  fp1,fp0
        fblt    .grid
        bsr     ch_plot                         ; its left edge
        moveq   #1,d3
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        moveq   #0,d6                           ; the places along: their names under them
        bsr     ch_plot
        move.l  d3,d0
        divu.w  ch_ncat,d0
        and.l   #$FFFF,d0
        bne.s   .gw
        moveq   #1,d0
.gw:    move.w  d0,ch_gw                        ; (one's width)
.names: tst.w   ch_labs
        beq     .bars
        move.w  ch_c0,d0
        subq.w  #1,d0
        move.w  ch_r0,d1
        add.w   d6,d1
        bsr     cell_at
        bsr     ch_label
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        cmp.w   ch_gw,d0                        ; (only if it fits)
        bhs.s   .nextname
        move.l  d0,d5
        bsr     ch_plot
        move.w  d6,d0
        mulu.w  ch_gw,d0
        add.l   d0,d1
        moveq   #0,d0
        move.w  ch_gw,d0
        sub.l   d5,d0
        asr.l   #1,d0
        add.l   d0,d1
        add.l   d4,d2
        addq.l  #6,d2
        lea     ch_lab,a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.nextname:
        addq.w  #1,d6
        cmp.w   ch_ncat,d6
        blo     .names
.bars:  tst.w   ch_kind
        bne     .lines
        moveq   #0,d6                           ; each series' bars, side by side in each place
.bs:    moveq   #0,d7
.bc:    move.w  d6,d0
        move.w  d7,d1
        bsr     ch_value
        bsr     ch_plot
        bsr     ch_y
        move.l  d0,a1                           ; A1 its top (or bottom)
        fmove.l #0,fp0
        bsr     ch_plot
        bsr     ch_y
        move.l  d0,a0                           ; A0 where 0 is
        moveq   #0,d0                           ; its width: four fifths of the place, shared
        move.w  ch_gw,d0
        mulu.w  #4,d0
        divu.w  #5,d0
        and.l   #$FFFF,d0
        divu.w  ch_nser,d0
        and.l   #$FFFF,d0
        bne.s   .bw
        moveq   #1,d0
.bw:    move.l  d0,a2                           ; A2 its width
        bsr     ch_plot                         ; across: the place, a tenth in, the series' share
        move.w  d7,d0
        mulu.w  ch_gw,d0
        add.l   d0,d1
        moveq   #0,d0
        move.w  ch_gw,d0
        divu.w  #10,d0
        and.l   #$FFFF,d0
        add.l   d0,d1
        move.l  a2,d0
        mulu.w  d6,d0
        add.l   d0,d1
        move.l  a2,d3
        move.l  a0,d0
        cmp.l   a1,d0
        bgt.s   .above
        move.l  d0,d2                           ; below 0: from 0 down
        move.l  a1,d4
        sub.l   d0,d4
        bra.s   .tall
.above: move.l  a1,d2                           ; above: from its top to 0
        move.l  d0,d4
        sub.l   a1,d4
.tall:  tst.l   d4
        bne.s   .bh
        moveq   #1,d4
.bh:    lea     ch_cols,a0
        moveq   #0,d5
        move.b  (a0,d6.w),d5
        rom     ROM_GFXFILL
        addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo     .bc
        addq.w  #1,d6
        cmp.w   ch_nser,d6
        blo     .bs
        bra     .done
.lines: moveq   #0,d6                           ; each series a line through its places' middles
.ls:    moveq   #0,d7
.lc:    move.w  d6,d0
        move.w  d7,d1
        bsr     ch_value
        bsr     ch_plot
        bsr     ch_y
        move.l  d0,d2
        move.w  d7,d0
        mulu.w  ch_gw,d0
        add.l   d0,d1
        moveq   #0,d0
        move.w  ch_gw,d0
        lsr.l   #1,d0
        add.l   d0,d1                           ; D1, D2 the point
        lea     ch_cols,a0
        moveq   #0,d5
        move.b  (a0,d6.w),d5
        tst.w   d7
        beq.s   .first
        move.l  ch_px,d3
        move.l  ch_py,d4
        bsr     ch_line
.first: move.l  d1,ch_px
        move.l  d2,ch_py
        subq.l  #2,d1                           ; a dot on it
        subq.l  #2,d2
        moveq   #5,d3
        moveq   #5,d4
        rom     ROM_GFXFILL
        addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo.s   .lc
        addq.w  #1,d6
        cmp.w   ch_nser,d6
        blo.s   .ls
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; The first series as a pie: each place a slice as large as its share (those under 0 none), from the
; top round as the clock goes, its name and its share in % at the right
ch_pie:
        movem.l d0-d7/a0-a2,-(sp)
        fmove.l #0,fp2                          ; FP2 their sum
        moveq   #0,d7
.sum:   moveq   #0,d0
        move.w  d7,d1
        bsr     ch_value
        ftst.x  fp0
        fble    .ns
        fadd.x  fp0,fp2
.ns:    addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo.s   .sum
        ftst.x  fp2
        fble    .done
        fmove.d fp2,ch_sum
        fmove.l #1,fp3                          ; FP3 a whole turn: 8 × atan(1)
        fatan.x fp3,fp3
        fmul.l  #8,fp3
        fmove.d fp3,ch_turn
        fmove.l #0,fp4                          ; where each slice ends
        lea     ch_ends,a0
        moveq   #0,d7
.cum:   moveq   #0,d0
        move.w  d7,d1
        bsr     ch_value
        ftst.x  fp0
        fbgt    .pos
        fmove.l #0,fp0
.pos:   fadd.x  fp0,fp4
        fmove.x fp4,fp0
        fdiv.x  fp2,fp0
        fmul.x  fp3,fp0
        fmove.d fp0,(a0)+
        addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo.s   .cum
        bsr     ch_plot                         ; its middle and radius: at the plot's left
        move.l  d3,d0
        cmp.l   d4,d0
        bls.s   .small
        move.l  d4,d0
.small: lsr.l   #1,d0
        subq.l  #4,d0
        cmp.l   #8,d0
        bge.s   .big
        moveq   #8,d0
.big:   move.w  d0,ch_r
        add.l   d0,d1
        addq.l  #8,d1
        move.w  d1,ch_cx
        lsr.l   #1,d4
        add.l   d4,d2
        move.w  d2,ch_cy
        moveq   #0,d6                           ; D6 down from the middle
        move.w  ch_r,d6
        neg.l   d6
.row:   moveq   #0,d0                           ; D7 half its width there
        move.w  ch_r,d0
        muls.w  d0,d0
        move.l  d6,d1
        muls.w  d1,d1
        sub.l   d1,d0
        fmove.l d0,fp0
        fsqrt.x fp0,fp0
        fmove.l fp0,d7
        move.l  d7,d5                           ; D5 across, from its left
        neg.l   d5
        move.l  d5,d4                           ; D4 the span's start
        moveq   #-1,d3                          ; D3 its slice (none yet)
.px:    bsr     ch_slice                        ; → D0
        cmp.l   d3,d0
        beq.s   .same
        tst.l   d3
        bmi.s   .first
        bsr     ch_span
.first: move.l  d0,d3
        move.l  d5,d4
.same:  addq.l  #1,d5
        cmp.l   d7,d5
        ble.s   .px
        tst.l   d3
        bmi.s   .nrow
        bsr     ch_span
.nrow:  addq.l  #1,d6
        cmp.w   ch_r,d6
        ble.s   .row
        moveq   #0,d7                           ; its places: a square, the name, the share
.key:   moveq   #0,d1
        move.w  ch_cx,d1
        add.w   ch_r,d1
        add.l   #24,d1
        moveq   #0,d2
        move.w  ch_cy,d2
        sub.w   ch_r,d2
        move.w  d7,d0
        mulu.w  #16,d0
        add.l   d0,d2
        moveq   #0,d0
        move.w  ch_cy,d0
        add.w   ch_r,d0
        cmp.l   d0,d2                           ; (as many as fit beside it)
        bgt     .done
        movem.l d1-d2,-(sp)
        moveq   #10,d3
        moveq   #10,d4
        move.l  d7,d0
        bsr     ch_colour
        rom     ROM_GFXFILL
        tst.w   ch_labs
        beq.s   .nolab
        move.w  ch_c0,d0
        subq.w  #1,d0
        move.w  ch_r0,d1
        add.w   d7,d1
        bsr     cell_at
        bsr     ch_label
        lea     ch_line_buf,a1
        bsr     append
        bra.s   .share
.nolab: lea     ch_line_buf,a1
        moveq   #0,d0
        move.w  d7,d0
        addq.l  #1,d0
        bsr     number
.share: move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d7,d1
        bsr     ch_value
        ftst.x  fp0
        fbge    .pc
        fmove.l #0,fp0
.pc:    fmul.l  #100,fp0
        fdiv.d  ch_sum,fp0
        fmove.l #1,fp1
        fdiv.l  #2,fp1
        fadd.x  fp1,fp0
        fintrz.x fp0,fp0
        fmove.l fp0,d0
        bsr     number
        move.b  #' ',(a1)+
        move.b  #'%',(a1)+
        clr.b   (a1)
        movem.l (sp)+,d1-d2
        add.l   #14,d1
        subq.l  #1,d2
        lea     ch_line_buf,a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        cmp.w   ch_ncat,d7
        blo     .key
.done:  movem.l (sp)+,d0-d7/a0-a2
        rts

; Place D0's colour → D5 (the six again and again)
ch_colour:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        divu.w  #6,d0
        swap    d0
        lea     ch_cols,a0
        moveq   #0,d5
        move.b  (a0,d0.w),d5
        move.l  (sp)+,d0
        rts

; The slice the point D5 across, D6 down from the middle is in → D0 (D3 the last one's, tried first)
ch_slice:
        fmove.l d5,fp0                          ; its angle from the top, as the clock goes: atan2(x, -y)
        fmove.l d6,fp1
        fneg.x  fp1,fp1
        ftst.x  fp1
        fbne    .den
        fmove.d ch_turn,fp0                     ; (straight across: a quarter, or three)
        fdiv.l  #4,fp0
        tst.l   d5
        bpl.s   .angle
        fmul.l  #3,fp0
        bra.s   .angle
.den:   fmove.x fp1,fp2
        fdiv.x  fp2,fp0
        fatan.x fp0,fp0
        ftst.x  fp2
        fbgt    .right
        fmove.d ch_turn,fp1                     ; (below the middle: half a turn on)
        fdiv.l  #2,fp1
        fadd.x  fp1,fp0
        bra.s   .angle
.right: ftst.x  fp0
        fbge    .angle
        fadd.d  ch_turn,fp0
.angle: lea     ch_ends,a0
        tst.l   d3                              ; the last one's?
        bmi.s   .search
        move.l  d3,d0
        fcmp.d  (a0,d0.l*8),fp0
        fbge    .search
        tst.l   d0
        beq.s   .found
        fcmp.d  -8(a0,d0.l*8),fp0
        fbge    .found
.search:
        moveq   #0,d0
.try:   fcmp.d  (a0,d0.l*8),fp0
        fblt    .found
        addq.l  #1,d0
        cmp.w   ch_ncat,d0
        blo.s   .try
        subq.l  #1,d0
.found: rts

; A span of slice D3, from D4 to D5 (not it) across, at D6 down from the middle
ch_span:
        movem.l d0-d5/a0,-(sp)
        moveq   #0,d1
        move.w  ch_cx,d1
        add.l   d4,d1
        moveq   #0,d2
        move.w  ch_cy,d2
        add.l   d6,d2
        move.l  d5,d3
        sub.l   d4,d3
        ble.s   .none
        moveq   #1,d4
        move.l  4*3(sp),d0                      ; (D3 as it was: the slice)
        bsr     ch_colour
        rom     ROM_GFXFILL
.none:  movem.l (sp)+,d0-d5/a0
        rts

; A line two pixels wide from D1, D2 to D3, D4 in colour D5
ch_line:
        movem.l d0-d7,-(sp)
        move.l  d1,d6
        move.l  d2,d7
        sub.l   d1,d3                           ; D3, D4 how far
        sub.l   d2,d4
        move.l  d3,d0                           ; D0 its steps: the longer way
        bpl.s   .ax
        neg.l   d0
.ax:    move.l  d4,d1
        bpl.s   .ay
        neg.l   d1
.ay:    cmp.l   d1,d0
        bhs.s   .most
        move.l  d1,d0
.most:     tst.l   d0
        bne.s   .some
        moveq   #1,d0
.some:  move.w  d0,ch_n
        moveq   #0,d0
.step:  move.l  d3,d1                           ; at step k: from + how far × k / steps
        muls.w  d0,d1
        divs.w  ch_n,d1
        ext.l   d1
        add.l   d6,d1
        move.l  d4,d2
        muls.w  d0,d2
        divs.w  ch_n,d2
        ext.l   d2
        add.l   d7,d2
        movem.l d0/d3-d4,-(sp)                  ; (D0 goes to the ROM call)
        moveq   #2,d3
        moveq   #2,d4
        rom     ROM_GFXFILL
        movem.l (sp)+,d0/d3-d4
        addq.w  #1,d0
        cmp.w   ch_n,d0
        bls.s   .step
        movem.l (sp)+,d0-d7
        rts

; A press on its sheet: Bars, Lines, Close
chart_press:
        move.l  d1,d5
        move.l  d2,d6
        moveq   #0,d7
.radio: bsr     ch_radio
        moveq   #60,d3
        moveq   #16,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .nr
        move.w  d7,ch_kind
        bra     redraw_only
.nr:    addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .radio
        bsr     ch_button
        rom     ROM_GUIHIT
        tst.l   d0
        bne     chart_close
        bsr     ch_pbutton
        rom     ROM_GUIHIT
        tst.l   d0
        bne     print_chart
        bsr     ch_cbutton
        rom     ROM_GUIHIT
        tst.l   d0
        bne     copy_chart
        bra     none

; A key: Esc or Return closes it, B bars, L lines, P a pie, Cmd+P prints it, Cmd+C copies it
chart_key:
        btst    #3,d3
        beq.s   .plain
        cmp.w   #$13,d2                         ; Cmd+P
        beq     print_chart
        cmp.w   #$06,d2                         ; Cmd+C
        beq     copy_chart
        bra     none
.plain: cmp.w   #KEY_ESC,d2
        beq.s   chart_close
        cmp.w   #KEY_RETURN,d2
        beq.s   chart_close
        move.l  d1,d0                           ; (a letter typed: as small)
        or.b    #$20,d0
        cmp.b   #'b',d0
        beq.s   .bars
        cmp.b   #'l',d0
        beq.s   .lines
        cmp.b   #'p',d0
        beq.s   .pie
        cmp.w   #$05,d2                         ; B
        bne.s   .lkey
.bars:  clr.w   ch_kind
        bra     redraw_only
.lkey:  cmp.w   #$0F,d2                         ; L
        bne     none
.lines:
        move.w  #1,ch_kind
        bra     redraw_only
.pie:   move.w  #2,ch_kind
        bra     redraw_only
chart_close:
        clr.w   charting
        bra     redraw_only

; ── The cells ────────────────────────────────────────────────────────────────

; Column D0, row D1 → A2 its cell
cell_at:
        movem.l d0-d1,-(sp)
        and.l   #$FFFF,d0
        and.l   #$FFFF,d1
        mulu.w  #NCOLS,d1
        add.l   d0,d1
        mulu.l  #CELL_SIZE,d1
        move.l  cells,a2
        add.l   d1,a2
        movem.l (sp)+,d0-d1
        rts

; The text A0 typed in cell D0, D1: kept as it is (65 bytes at most), and what it is: nothing, a
; number, a text (a ' first: whatever it looks like) or a formula (= first)
set_cell:
        movem.l d0-d2/a0-a2,-(sp)
        bsr     cell_at
        lea     CE_TEXT(a2),a1
        moveq   #TEXT_MAX-2,d0
.copy:  move.b  (a0)+,d1
        beq.s   .copied
        cmp.b   #9,d1                           ; (no tab or line's end in a cell)
        beq.s   .space
        cmp.b   #10,d1
        beq.s   .copied
        cmp.b   #13,d1
        beq.s   .copied
        bra.s   .put
.space: moveq   #' ',d1
.put:   move.b  d1,(a1)+
        dbf     d0,.copy
.copied:
        clr.b   (a1)
        lea     CE_TEXT(a2),a0                  ; (a letter cut in two at its end: away)
        move.l  a1,d0
.utf:   cmp.l   a0,a1
        beq.s   .whole
        move.b  -1(a1),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .lead
        subq.l  #1,a1
        bra.s   .utf
.lead:  move.b  -1(a1),d1
        cmp.b   #$C0,d1                         ; its first byte: how many it is
        blo.s   .whole
        moveq   #2,d2
        cmp.b   #$E0,d1
        blo.s   .need
        moveq   #3,d2
        cmp.b   #$F0,d1
        blo.s   .need
        moveq   #4,d2
.need:  move.l  d0,d1                           ; it has from a1−1 to the end
        sub.l   a1,d1
        addq.l  #1,d1
        cmp.l   d2,d1
        bhs.s   .whole
        clr.b   -1(a1)                          ; cut: it goes
.whole: clr.b   CE_STATE(a2)
        clr.b   CE_ERR(a2)
        lea     CE_TEXT(a2),a0
.lead1: cmp.b   #' ',(a0)
        bne.s   .first
        addq.l  #1,a0
        bra.s   .lead1
.first: tst.b   (a0)
        bne.s   .some
        move.b  #K_EMPTY,CE_KIND(a2)            ; only spaces: nothing
        clr.b   CE_TEXT(a2)
        bra.s   .done
.some:  move.b  #K_FORMULA,CE_KIND(a2)
        cmp.b   #'=',(a0)
        beq.s   .done
        move.b  #K_TEXT,CE_KIND(a2)
        cmp.b   #$27,(a0)
        beq.s   .done
        bsr     parse_entry                     ; a number: all of it
        bne.s   .done
        move.b  #K_NUMBER,CE_KIND(a2)
        fmove.d fp0,CE_VALUE(a2)
.done:  movem.l (sp)+,d0-d2/a0-a2
        rts

; Every formula worked out again, in rounds: a formula whose cells need cells too deep for this
; round waits for the next; one that needs itself (or a formula that does) is #CIRC
recalc: movem.l d0-d7/a0-a6,-(sp)
        move.l  #spool,spool_at
        move.l  cells,a2
        move.w  #(NCOLS*NROWS)-1,d7
.mark:  move.b  #S_DONE,CE_STATE(a2)
        cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .marked
        move.b  #S_TODO,CE_STATE(a2)
.marked:
        lea     CELL_SIZE(a2),a2
        dbf     d7,.mark
.round: moveq   #0,d5                           ; worked out
        moveq   #0,d6                           ; waiting
        move.l  cells,a2
        move.w  #(NCOLS*NROWS)-1,d7
.each:  cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .on
        cmp.b   #S_DONE,CE_STATE(a2)
        beq.s   .on
        clr.w   depth
        bsr     eval_cell
        cmp.b   #S_DONE,CE_STATE(a2)
        bne.s   .wait
        addq.l  #1,d5
        bra.s   .on
.wait:  addq.l  #1,d6
.on:    lea     CELL_SIZE(a2),a2
        dbf     d7,.each
        tst.l   d6
        beq.s   .done
        tst.l   d5
        bne.s   .round
        move.l  cells,a2                        ; none worked out: those left need themselves
        move.w  #(NCOLS*NROWS)-1,d7
.circ:  cmp.b   #K_FORMULA,CE_KIND(a2)
        bne.s   .cn
        cmp.b   #S_DONE,CE_STATE(a2)
        beq.s   .cn
        move.b  #S_DONE,CE_STATE(a2)
        move.b  #E_CIRC,CE_ERR(a2)
.cn:    lea     CELL_SIZE(a2),a2
        dbf     d7,.circ
.done:  movem.l (sp)+,d0-d7/a0-a6
        rts

; The cell A2's value → FP0, D0 0 (or an error: E_…; E_WAIT, not worked out in this round). An
; empty cell is 0, a text #VALUE.
eval_cell:
        clr.w   vtext
        clr.w   vempty
        move.b  CE_KIND(a2),d0
        cmp.b   #K_NUMBER,d0
        bne.s   .notnum
        fmove.d CE_VALUE(a2),fp0
        moveq   #0,d0
        rts
.notnum:
        cmp.b   #K_EMPTY,d0
        bne.s   .some
        fmove.l #0,fp0
        move.w  #1,vempty
        moveq   #0,d0
        rts
.some:  cmp.b   #K_TEXT,d0
        bne.s   .formula
        move.l  a0,-(sp)                        ; a text: its letters (past a ' first)
        lea     CE_TEXT(a2),a0
        cmp.b   #$27,(a0)
        bne.s   .tstart
        addq.l  #1,a0
.tstart:
        move.l  a0,vptr
        moveq   #-1,d0
.tlen:  addq.w  #1,d0
        tst.b   (a0)+
        bne.s   .tlen
        move.w  d0,vlen
        move.w  #1,vtext
        move.l  (sp)+,a0
        fmove.l #0,fp0
        moveq   #0,d0
        rts
.formula:
        move.b  CE_STATE(a2),d0
        cmp.b   #S_DONE,d0
        bne.s   .notdone
        tst.b   CE_ISTEXT(a2)
        beq.s   .fnum
        move.l  CE_VALUE(a2),vptr
        move.w  CE_VALUE+4(a2),vlen
        move.w  #1,vtext
        fmove.l #0,fp0
        moveq   #0,d0
        move.b  CE_ERR(a2),d0
        rts
.fnum:  fmove.d CE_VALUE(a2),fp0
        moveq   #0,d0
        move.b  CE_ERR(a2),d0
        rts
.notdone:
        cmp.b   #S_BUSY,d0
        bne.s   .work
        moveq   #E_CIRC,d0
        rts
.work:  cmp.w   #MAX_DEPTH,depth
        blo.s   .deep
        moveq   #E_WAIT,d0
        rts
.deep:  movem.l d1-d7/a0-a6,-(sp)
        move.w  perr,-(sp)
        move.b  #S_BUSY,CE_STATE(a2)
        addq.w  #1,depth
        lea     CE_TEXT(a2),a4
        bsr     skip_sp
        addq.l  #1,a4                           ; (past its =)
        bsr     formula
        subq.w  #1,depth
        moveq   #0,d0
        move.w  perr,d0
        cmp.w   #E_WAIT,d0
        bne.s   .result
        move.b  #S_WAIT,CE_STATE(a2)
        bra.s   .back
.result:
        move.b  d0,CE_ERR(a2)
        clr.b   CE_ISTEXT(a2)
        tst.w   vtext                           ; a text: where it is
        beq.s   .rnum
        tst.w   d0
        bne.s   .rnum
        move.b  #1,CE_ISTEXT(a2)
        move.l  vptr,CE_VALUE(a2)
        move.w  vlen,CE_VALUE+4(a2)
        bra.s   .rdone
.rnum:  fmove.d fp0,CE_VALUE(a2)
.rdone: move.b  #S_DONE,CE_STATE(a2)
.back:  move.w  (sp)+,perr
        movem.l (sp)+,d1-d7/a0-a6
        rts

; The cells used: D0 the last row with something in it, D1 the last column (−1, −1: none)
used_extent:
        movem.l d2-d3/a2,-(sp)
        moveq   #-1,d0
        moveq   #-1,d1
        move.l  cells,a2
        moveq   #0,d3                           ; the row
.row:   moveq   #0,d2                           ; the column
.col:   tst.b   CE_KIND(a2)
        beq.s   .on
        move.l  d3,d0
        cmp.l   d2,d1
        bge.s   .on
        move.l  d2,d1
.on:    lea     CELL_SIZE(a2),a2
        addq.l  #1,d2
        cmp.l   #NCOLS,d2
        blo.s   .col
        addq.l  #1,d3
        cmp.l   #NROWS,d3
        blo.s   .row
        movem.l (sp)+,d2-d3/a2
        rts

; Cell D0, D1's name after A1 (B3), A1 at its end
ref_name:
        movem.l d0,-(sp)
        add.b   #'A',d0
        move.b  d0,(a1)+
        moveq   #0,d0
        move.w  d1,d0
        addq.l  #1,d0
        bsr     number
        movem.l (sp)+,d0
        rts

; What is chosen's name at A1: B3, or B3:D7
sel_name:
        movem.l d0-d1,-(sp)
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     is_range
        beq.s   .one
        move.w  sc0,d0
        move.w  sr0,d1
        bsr     ref_name
        move.b  #':',(a1)+
        move.w  sc1,d0
        move.w  sr1,d1
.one:   bsr     ref_name
        clr.b   (a1)
        movem.l (sp)+,d0-d1
        rts

; The text A0 copied to A1 (TEXT_MAX bytes at most), a formula's cells moved D0 columns and D1 rows
; on (not those with $: $B$3 stays, B$3 moves only its column); a cell moved off the sheet is #REF
shift_refs:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  d0,d6
        move.l  d1,d7
        lea     TEXT_MAX-8(a1),a3               ; (room for a name after it)
        move.l  a0,a2                           ; a formula?
.sp:    cmp.b   #' ',(a2)
        bne.s   .is
        addq.l  #1,a2
        bra.s   .sp
.is:    cmp.b   #'=',(a2)
        beq.s   .formula
.plain: move.b  (a0)+,(a1)+                     ; not: as it is
        bne.s   .plain
        bra     .done
.formula:
        moveq   #0,d5                           ; in a word (no name starts there)
.each:  tst.b   (a0)
        beq     .end
        cmp.l   a3,a1
        bhs     .end
        tst.l   d5
        bne.s   .copy
        move.l  a0,a4
        bsr     scan_ref                        ; → D0 column, D1 row, D2 its $s, A4 after it
        bne.s   .copy
        move.l  a4,a0
        btst    #0,d2                           ; its column moved
        bne.s   .colkept
        add.l   d6,d0
.colkept:
        btst    #1,d2
        bne.s   .rowkept
        add.l   d7,d1
.rowkept:
        cmp.l   #NCOLS,d0
        bhs.s   .off
        cmp.l   #NROWS,d1
        bhs.s   .off
        btst    #0,d2
        beq.s   .ccx
        move.b  #'$',(a1)+
.ccx:     add.b   #'A',d0
        move.b  d0,(a1)+
        btst    #1,d2
        beq.s   .rrx
        move.b  #'$',(a1)+
.rrx:     move.l  d1,d0
        addq.l  #1,d0
        bsr     number
        moveq   #1,d5
        bra.s   .each
.off:   lea     txt_refword,a4                  ; #REF
.offc:  move.b  (a4)+,(a1)+
        bne.s   .offc
        subq.l  #1,a1
        moveq   #1,d5
        bra.s   .each
.copy:  move.b  (a0)+,d0                        ; a byte as it is: in a word after it?
        move.b  d0,(a1)+
        cmp.b   #'"',d0                         ; a text: as it is, to its end
        bne.s   .nquote
.quote: tst.b   (a0)
        beq     .each
        cmp.l   a3,a1
        bhs     .each
        move.b  (a0)+,d0
        move.b  d0,(a1)+
        cmp.b   #'"',d0
        bne.s   .quote
        moveq   #0,d5
        bra     .each
.nquote:
        moveq   #1,d5
        cmp.b   #'$',d0
        beq     .each
        cmp.b   #'_',d0
        beq     .each
        cmp.b   #'.',d0
        beq     .each
        cmp.b   #'0',d0
        blo.s   .out
        cmp.b   #'9',d0
        bls     .each
        cmp.b   #'A',d0
        blo.s   .out
        cmp.b   #'Z',d0
        bls     .each
        cmp.b   #'a',d0
        blo.s   .out
        cmp.b   #'z',d0
        bls     .each
        cmp.b   #$80,d0
        bhs     .each
.out:   moveq   #0,d5
        bra     .each
.end:   clr.b   (a1)
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; ── Formulas ─────────────────────────────────────────────────────────────────
;
; Read at A4 (moved on as they are), each giving its value in FP0; the first error found is kept in
; perr, and from then on nothing more is worked out. Every FP register may be changed by them.

; A formula (after its =) → FP0, perr
formula:
        clr.w   perr
        bsr     cond
        tst.w   perr
        bne.s   .done
        bsr     skip_sp
        tst.b   (a4)
        beq.s   .finite
        moveq   #E_ERR,d0                       ; more after it: not a formula
        bra     set_err
.finite:
        tst.w   vtext                           ; (a text: as it is)
        bne.s   .done
        fcmp.x  fp0,fp0                         ; no number, or too large: #NUM
        fbun    .num
        fmove.x fp0,fp1
        fabs.x  fp1,fp1
        fcmp.d  #1.0e300,fp1
        fbgt    .num
.done:  rts
.num:   moveq   #E_NUM,d0
        bra     set_err

; The error D0, if none was found before
set_err:
        tst.w   perr
        bne.s   .kept
        move.w  d0,perr
.kept:  rts

; A test: two values compared (1 or 0), or one value
cond:   bsr     concat
        tst.w   perr
        bne.s   .done
        bsr     skip_sp
        bsr     relop                           ; → D0 0 (none), 1 < 2 <= 3 > 4 >= 5 = 6 <>
        tst.w   d0
        beq.s   .done
        movem.l d1-d4/a0,-(sp)
        bsr     cond_right
        movem.l (sp)+,d1-d4/a0
.done:  rts

; The comparison D0 after a value (FP0, vtext …): the value after it, the two compared → FP0 1 or 0
cond_right:
        move.w  d0,-(sp)
        move.w  vempty,-(sp)                    ; (the left's kind, and its text)
        move.w  vtext,-(sp)
        move.w  vlen,-(sp)
        move.l  vptr,-(sp)
        fmove.x fp0,-(sp)
        bsr     concat
        fmove.x (sp)+,fp1
        move.l  (sp)+,a0
        move.w  (sp)+,d2                        ; D2 the left's length, D3 whether a text, D4 empty
        move.w  (sp)+,d3
        move.w  (sp)+,d4
        move.w  (sp)+,d0
        tst.w   perr
        bne     .done
        move.w  d0,-(sp)
        bsr     compare_vals                    ; texts: −1, 0, 1 as FP1 against an FP0 of 0
        move.w  (sp)+,d0
        clr.w   vtext
        clr.w   vempty
        moveq   #0,d1
        fcmp.x  fp0,fp1                         ; the left (FP1) against the right (FP0)
        cmp.w   #1,d0
        bne.s   .le
        fblt    .true
        bra.s   .set
.le:    cmp.w   #2,d0
        bne.s   .gt
        fble    .true
        bra.s   .set
.gt:    cmp.w   #3,d0
        bne.s   .ge
        fbgt    .true
        bra.s   .set
.ge:    cmp.w   #4,d0
        bne.s   .eq
        fbge    .true
        bra.s   .set
.eq:    cmp.w   #5,d0
        bne.s   .ne
        fbeq    .true
        bra.s   .set
.ne:    fbne    .true
        bra.s   .set
.true:  moveq   #1,d1
.set:   fmove.l d1,fp0
.done:  rts

; The left value (FP1; A0, D2 its text if D3; D4 an empty cell) and the right (FP0, vtext …): two
; numbers as they are; otherwise FP1 −1, 0 or 1 as the left is before, as, or after the right, FP0 0
; (a number before a text; an empty cell as ""; texts as Calc sorts them, case aside)
compare_vals:
        tst.w   d3
        bne.s   .some
        tst.w   vtext
        bne.s   .some
        rts
.some:  movem.l d0-d5/a0-a2,-(sp)
        tst.w   d4                              ; an empty cell against a text: as ""
        beq.s   .lnot
        tst.w   vtext
        beq.s   .lnot
        moveq   #1,d3
        moveq   #0,d2
.lnot:  tst.w   vempty
        beq.s   .rnot
        tst.w   d3
        beq.s   .rnot
        move.w  #1,vtext
        clr.w   vlen
.rnot:  moveq   #0,d0
        tst.w   d3
        beq.s   .lnum
        tst.w   vtext
        beq.s   .after                          ; a text, a number: after
        lea     cmp_a,a1                        ; both texts: as 0-ended copies
        move.w  d2,d1
        bsr     copy_n
        move.l  vptr,a0
        lea     cmp_b,a1
        move.w  vlen,d1
        bsr     copy_n
        lea     cmp_a,a0
        lea     cmp_b,a1
        bsr     text_cmp
        bra.s   .set
.lnum:  moveq   #-1,d0                          ; a number, a text: before
        bra.s   .set
.after: moveq   #1,d0
.set:   fmove.l d0,fp1
        fmove.l #0,fp0
        movem.l (sp)+,d0-d5/a0-a2
        rts

; D1 bytes at A0 → A1, a 0 after them (no more than TEXT_MAX-1)
copy_n: cmp.w   #TEXT_MAX-1,d1
        bls.s   .n
        move.w  #TEXT_MAX-1,d1
.n:     subq.w  #1,d1
        bmi.s   .end
.each:  move.b  (a0)+,(a1)+
        dbf     d1,.each
.end:   clr.b   (a1)
        rts

; Values joined with &: each as text (a number as it is shown in General), the whole made anew at
; the pool's end
concat: bsr     expr
.loop:  tst.w   perr
        bne.s   .done
        bsr     skip_sp
        cmp.b   #'&',(a4)
        bne.s   .done
        addq.l  #1,a4
        bsr     as_text                         ; the left as a text, kept
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        bsr     expr
        bsr     as_text
        move.w  (sp)+,d1
        move.l  (sp)+,a0
        tst.w   perr
        bne.s   .done
        move.l  spool_at,a1                     ; both, one after the other
        move.l  a1,-(sp)
        bsr     .copy
        move.l  vptr,a0
        move.w  vlen,d1
        bsr     .copy
        move.l  a1,spool_at
        move.l  (sp)+,vptr
        move.l  a1,d0
        sub.l   vptr,d0
        move.w  d0,vlen
        move.w  #1,vtext
        bra.s   .loop
.done:  rts
.copy:  bra.s   .cn                             ; (D1 bytes at A0 → A1, no further than the pool)
.each:  cmp.l   #spool+SPOOL_MAX-1,a1
        bhs.s   .full
        move.b  (a0)+,(a1)+
.cn:    dbf     d1,.each
        rts
.full:  moveq   #E_NUM,d0
        bra     set_err

; The value (FP0, or vtext …) as a text → vptr, vlen (a number made one in the pool)
as_text:
        tst.w   perr
        bne.s   .done
        tst.w   vtext
        bne.s   .done
        move.l  spool_at,-(sp)
        bsr     val_to_pool
        move.l  (sp)+,vptr
        move.l  spool_at,d0
        sub.l   vptr,d0
        move.w  d0,vlen
        move.w  #1,vtext
.done:  rts

; The value (FP0, or vtext …) added at the pool's end, as text (no more than it has room for)
val_to_pool:
        movem.l d0-d6/a0-a1,-(sp)
        move.l  spool_at,a1
        tst.w   vtext
        beq.s   .num
        move.l  vptr,a0
        move.w  vlen,d0
        bra.s   .cn
.copy:  cmp.l   #spool+SPOOL_MAX-1,a1
        bhs.s   .full
        move.b  (a0)+,(a1)+
.cn:    dbf     d0,.copy
        bra.s   .done
.num:   cmp.l   #spool+SPOOL_MAX-40,a1
        bhs.s   .full
        tst.w   vempty                          ; (an empty cell: nothing)
        bne.s   .done
        moveq   #10,d6
        bsr     format
.done:  move.l  a1,spool_at
        movem.l (sp)+,d0-d6/a0-a1
        rts
.full:  moveq   #E_NUM,d0
        bsr     set_err
        bra.s   .done

; ── Texts' functions ── (letters counted as letters: å is one, though it is two bytes)

; A value as a text → vptr, vlen (a number as General shows it, in the pool)
text_arg:
        bsr     cond
        bra     as_text

; The letters in D1 bytes at A0 → D0
count_letters:
        movem.l d1-d2/a0,-(sp)
        moveq   #0,d0
        bra.s   .cn
.each:  move.b  (a0)+,d2
        and.b   #$C0,d2
        cmp.b   #$80,d2                         ; (a letter's later bytes not counted)
        beq.s   .cn
        addq.l  #1,d0
.cn:    dbf     d1,.each
        movem.l (sp)+,d1-d2/a0
        rts

; The first D2 letters of D1 bytes at A0 → D0 their bytes (all, if there are no more)
letters_bytes:
        movem.l d1-d3/a0,-(sp)
        moveq   #0,d0
        tst.l   d2
        ble.s   .done
.each:  cmp.w   d1,d0
        bhs.s   .done
        addq.w  #1,d0                           ; a letter: its first byte, then its later ones
.later: cmp.w   d1,d0
        bhs.s   .done
        move.b  (a0,d0.w),d3
        and.b   #$C0,d3
        cmp.b   #$80,d3
        bne.s   .next
        addq.w  #1,d0
        bra.s   .later
.next:  subq.l  #1,d2
        bne.s   .each
.done:  movem.l (sp)+,d1-d3/a0
        rts

; A whole number of letters → D2 (at A4, after a comma; none: D2 as it is)
count_arg:
        bsr     skip_sp
        cmp.b   #')',(a4)
        beq.s   .done
        bsr     arg_sep
        bne.s   .done
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .done
        bsr     floor0
        fmove.l fp0,d2
        tst.l   d2
        bpl.s   .done
        moveq   #E_VALUE,d0
        bsr     set_err
.done:  rts

; LEN(text): its letters
fn_len: bsr     text_arg
        tst.w   perr
        bne.s   .done
        bsr     close_bracket
        move.l  vptr,a0
        move.w  vlen,d1
        bsr     count_letters
        fmove.l d0,fp0
        clr.w   vtext
.done:  rts

; LEFT(text) or LEFT(text, letters): its first letters (1 if not said)
fn_left:
        bsr     text_arg
        tst.w   perr
        bne.s   .done
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        moveq   #1,d2
        bsr     count_arg
        move.w  (sp)+,d1
        move.l  (sp)+,a0
        tst.w   perr
        bne.s   .done
        bsr     close_bracket
        bsr     letters_bytes
        move.l  a0,vptr
        move.w  d0,vlen
        move.w  #1,vtext
.done:  rts

; RIGHT(text) or RIGHT(text, letters): its last letters
fn_right:
        bsr     text_arg
        tst.w   perr
        bne.s   .done
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        moveq   #1,d2
        bsr     count_arg
        move.w  (sp)+,d1
        move.l  (sp)+,a0
        tst.w   perr
        bne.s   .done
        bsr     close_bracket
        bsr     count_letters                   ; the letters before them skipped
        sub.l   d2,d0
        bpl.s   .some
        moveq   #0,d0
.some:  move.l  d0,d2
        bsr     letters_bytes
        add.w   d0,a0
        sub.w   d0,d1
        move.l  a0,vptr
        move.w  d1,vlen
        move.w  #1,vtext
.done:  rts

; MID(text, from, letters): letters from the one at from (1 the first)
fn_mid: bsr     text_arg
        tst.w   perr
        bne.s   .done
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        moveq   #-1,d2
        bsr     count_arg                       ; from
        move.l  d2,-(sp)
        moveq   #-1,d2
        bsr     count_arg                       ; how many
        move.l  (sp)+,d3
        move.w  (sp)+,d1
        move.l  (sp)+,a0
        tst.w   perr
        bne.s   .done
        tst.l   d3                              ; (both needed, from 1 on)
        ble.s   .value
        tst.l   d2
        bmi.s   .value
        bsr     close_bracket
        move.l  d2,-(sp)
        move.l  d3,d2
        subq.l  #1,d2
        bsr     letters_bytes                   ; the letters before it skipped
        add.w   d0,a0
        sub.w   d0,d1
        move.l  (sp)+,d2
        bsr     letters_bytes
        move.l  a0,vptr
        move.w  d0,vlen
        move.w  #1,vtext
.done:  rts
.value: moveq   #E_VALUE,d0
        bra     set_err

; UPPER(text), LOWER(text): its letters made capitals, or small (å ä ö é and the rest too)
fn_upper:
        moveq   #1,d3
        bra.s   case_fn
fn_lower:
        moveq   #0,d3
case_fn:
        bsr     text_arg
        tst.w   perr
        bne     .done
        bsr     close_bracket
        move.l  vptr,a0
        move.w  vlen,d1
        move.l  spool_at,a1
        move.l  a1,vptr
        moveq   #0,d4                           ; D4 the byte before (C3: one of Latin-1's letters)
        bra.s   .cn
.each:  cmp.l   #spool+SPOOL_MAX-1,a1
        bhs.s   .end
        move.b  (a0)+,d0
        cmp.b   #$C3,d4
        beq.s   .latin
        tst.w   d3
        beq.s   .small
        cmp.b   #'a',d0
        blo.s   .put
        cmp.b   #'z',d0
        bhi.s   .put
        sub.b   #$20,d0
        bra.s   .put
.small: cmp.b   #'A',d0
        blo.s   .put
        cmp.b   #'Z',d0
        bhi.s   .put
        add.b   #$20,d0
        bra.s   .put
.latin: tst.w   d3
        beq.s   .lsmall
        cmp.b   #$A0,d0                         ; à to þ (not ÷) → À to Þ
        blo.s   .put
        cmp.b   #$BE,d0
        bhi.s   .put
        cmp.b   #$B7,d0
        beq.s   .put
        sub.b   #$20,d0
        bra.s   .put
.lsmall:
        cmp.b   #$80,d0                         ; À to Þ (not ×) → à to þ
        blo.s   .put
        cmp.b   #$9E,d0
        bhi.s   .put
        cmp.b   #$97,d0
        beq.s   .put
        add.b   #$20,d0
.put:   move.b  d0,(a1)+
        move.b  d0,d4
.cn:    dbf     d1,.each
.end:   move.l  a1,d0
        sub.l   vptr,d0
        move.w  d0,vlen
        move.l  a1,spool_at
        move.w  #1,vtext
.done:  rts

; TRIM(text): its spaces at its start and end taken away, and those between words made one
fn_trim:
        bsr     text_arg
        tst.w   perr
        bne.s   .done
        bsr     close_bracket
        move.l  vptr,a0
        move.w  vlen,d1
        move.l  spool_at,a1
        move.l  a1,vptr
        moveq   #1,d2                           ; D2: after a space (or at the start)
        bra.s   .cn
.each:  cmp.l   #spool+SPOOL_MAX-1,a1
        bhs.s   .end
        move.b  (a0)+,d0
        cmp.b   #' ',d0
        bne.s   .put
        tst.w   d2
        bne.s   .cn
        moveq   #1,d2
        move.b  d0,(a1)+
        bra.s   .cn
.put:   moveq   #0,d2
        move.b  d0,(a1)+
.cn:    dbf     d1,.each
.end:   cmp.l   vptr,a1                         ; (no space at its end)
        beq.s   .made
        cmp.b   #' ',-1(a1)
        bne.s   .made
        subq.l  #1,a1
.made:  move.l  a1,d0
        sub.l   vptr,d0
        move.w  d0,vlen
        move.l  a1,spool_at
        move.w  #1,vtext
.done:  rts

; FIND(what, in) or FIND(what, in, from): where what is first in it, from the letter at from on (1 the
; first), as letters' case has it → its first letter's place (1 the first); not there: #VALUE
fn_find:
        bsr     text_arg                        ; what
        tst.w   perr
        bne     .done
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        bsr     arg_sep
        bne     .pop2
        bsr     text_arg                        ; in
        tst.w   perr
        bne     .pop2
        move.l  vptr,-(sp)
        move.w  vlen,-(sp)
        moveq   #1,d2
        bsr     count_arg                       ; from
        move.w  (sp)+,d1                        ; D1, A0: in; D3, A1: what
        move.l  (sp)+,a0
        move.w  (sp)+,d3
        move.l  (sp)+,a1
        tst.w   perr
        bne     .done
        bsr     close_bracket
        tst.l   d2
        ble     .value
        move.l  d2,d4                           ; D4: the letter it is looked for from
        subq.l  #1,d2
        bsr     letters_bytes                   ; (those before it passed by)
        moveq   #0,d5
        move.w  d0,d5                           ; D5: the byte looked at
.look:  move.w  d1,d0                           ; what fits from here?
        sub.w   d5,d0
        cmp.w   d3,d0
        blt.s   .value
        moveq   #0,d0
.same:  cmp.w   d3,d0
        bhs.s   .found
        move.w  d5,d6
        add.w   d0,d6
        move.b  (a0,d6.w),d2
        cmp.b   (a1,d0.w),d2
        bne.s   .next
        addq.w  #1,d0
        bra.s   .same
.next:  addq.w  #1,d5                           ; on a letter: past its later bytes
.later: cmp.w   d1,d5
        bhs.s   .value
        move.b  (a0,d5.w),d2
        and.b   #$C0,d2
        cmp.b   #$80,d2
        bne.s   .on
        addq.w  #1,d5
        bra.s   .later
.on:    addq.l  #1,d4
        bra.s   .look
.found: fmove.l d4,fp0
        clr.w   vtext
.done:  rts
.pop2:  addq.l  #6,sp
        rts
.value: moveq   #E_VALUE,d0
        bra     set_err

; TEXT(number, format): the number as a text, as the format says: its 0s or #s after a point its
; decimals, a comma or a space before it three digits apart, a % ×100 with %; "0.00", "# ##0", "0 %"
fn_textf:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne     .done
        fmove.x fp0,-(sp)
        bsr     arg_sep
        bne     .pop
        bsr     text_arg
        tst.w   perr
        bne     .pop
        bsr     close_bracket
        tst.w   perr
        bne     .pop
        move.l  vptr,a0
        move.w  vlen,d1
        moveq   #0,d2                           ; D2 its decimals
        moveq   #0,d3                           ; D3 three apart
        moveq   #0,d4                           ; D4 ×100
        moveq   #0,d5                           ; D5 past the point
        bra.s   .fn
.each:  move.b  (a0)+,d0
        cmp.b   #'.',d0
        bne.s   .digit
        moveq   #1,d5
        bra.s   .fn
.digit: cmp.b   #'0',d0
        beq.s   .dec
        cmp.b   #'#',d0
        bne.s   .apart
.dec:   tst.w   d5
        beq.s   .fn
        addq.w  #1,d2
        bra.s   .fn
.apart: cmp.b   #',',d0
        beq.s   .three
        cmp.b   #' ',d0
        bne.s   .per
.three: tst.w   d5
        bne.s   .fn
        moveq   #1,d3
        bra.s   .fn
.per:   cmp.b   #'%',d0
        bne.s   .fn
        moveq   #1,d4
.fn:    dbf     d1,.each
        cmp.w   #9,d2
        bls.s   .made
        moveq   #9,d2
.made:  lea     fmt_mine,a0                     ; (A2 is the cell's)
        move.b  d2,(a0)+
        move.b  d3,(a0)+
        move.b  d4,(a0)+
        clr.b   (a0)
        fmove.x (sp)+,fp0
        moveq   #7,d1
        moveq   #40,d0
        bsr     fmt_fixed                       ; → A0, D0
        move.l  spool_at,a1
        cmp.l   #spool+SPOOL_MAX-44,a1
        bhs.s   .full
        move.l  a1,vptr
        move.w  d0,vlen
        bra.s   .cn
.copy:  move.b  (a0)+,(a1)+
.cn:    dbf     d0,.copy
        move.l  a1,spool_at
        move.w  #1,vtext
.done:  rts
.full:  moveq   #E_VALUE,d0
        bra     set_err
.pop:   add.l   #12,sp
        rts

; VALUE(text): the number it is (spaces round it; a comma for the point, as in Sweden, too)
fn_value:
        bsr     text_arg
        tst.w   perr
        bne.s   .done
        bsr     close_bracket
        move.l  vptr,a0
        lea     cmp_a,a1
        move.w  vlen,d1
        bsr     copy_n
        lea     cmp_a,a0                        ; (a comma: a point)
.comma: move.b  (a0)+,d0
        beq.s   .read
        cmp.b   #',',d0
        bne.s   .comma
        move.b  #'.',-1(a0)
        bra.s   .comma
.read:  move.l  a4,-(sp)
        lea     cmp_a,a4
        bsr     skip_sp
        moveq   #0,d1                           ; a minus before it
        cmp.b   #'-',(a4)
        bne.s   .num
        moveq   #1,d1
        addq.l  #1,a4
.num:   bsr     read_number
        bne.s   .bad
        bsr     skip_sp
        tst.b   (a4)
        bne.s   .bad
        move.l  (sp)+,a4
        tst.w   d1
        beq.s   .pos
        fneg.x  fp0,fp0
.pos:   clr.w   vtext
.done:  rts
.bad:   move.l  (sp)+,a4
        moveq   #E_VALUE,d0
        bra     set_err

; A text where a number is needed: #VALUE
num_only:
        clr.w   vempty
        tst.w   vtext
        beq.s   .done
        move.l  d0,-(sp)
        moveq   #E_VALUE,d0
        bsr     set_err
        move.l  (sp)+,d0
.done:  rts

; A comparison at A4 → D0 (0 none; A4 past it)
relop:  move.b  (a4),d1
        cmp.b   #'<',d1
        bne.s   .more
        cmp.b   #'=',1(a4)
        bne.s   .lessmore
        addq.l  #2,a4
        moveq   #2,d0
        rts
.lessmore:
        cmp.b   #'>',1(a4)
        bne.s   .less
        addq.l  #2,a4
        moveq   #6,d0
        rts
.less:  addq.l  #1,a4
        moveq   #1,d0
        rts
.more:  cmp.b   #'>',d1
        bne.s   .same
        cmp.b   #'=',1(a4)
        bne.s   .greater
        addq.l  #2,a4
        moveq   #4,d0
        rts
.greater:
        addq.l  #1,a4
        moveq   #3,d0
        rts
.same:  cmp.b   #'=',d1
        bne.s   .wide
        addq.l  #1,a4
        moveq   #5,d0
        rts
.wide:  cmp.b   #$E2,d1                         ; ≤ ≥ ≠
        bne.s   .none
        cmp.b   #$89,1(a4)
        bne.s   .none
        move.b  2(a4),d1
        moveq   #2,d0
        cmp.b   #$A4,d1
        beq.s   .three
        moveq   #4,d0
        cmp.b   #$A5,d1
        beq.s   .three
        moveq   #6,d0
        cmp.b   #$A0,d1
        bne.s   .none
.three: addq.l  #3,a4
        rts
.none:  moveq   #0,d0
        rts

; Terms added and taken away
expr:   bsr     term
.loop:  tst.w   perr
        bne.s   .done
        bsr     skip_sp
        bsr     peek_op
        cmp.b   #'+',d0
        beq.s   .add
        cmp.b   #'-',d0
        beq.s   .sub
.done:  rts
.add:   add.l   d1,a4
        bsr     num_only
        fmove.x fp0,-(sp)
        bsr     term
        bsr     num_only
        fmove.x (sp)+,fp1
        fadd.x  fp1,fp0
        bra.s   .loop
.sub:   add.l   d1,a4
        bsr     num_only
        fmove.x fp0,-(sp)
        bsr     term
        bsr     num_only
        fmove.x (sp)+,fp1
        fsub.x  fp0,fp1
        fmove.x fp1,fp0
        bra.s   .loop

; Powers multiplied and divided
term:   bsr     power
.loop:  tst.w   perr
        bne.s   .done
        bsr     skip_sp
        bsr     peek_op
        cmp.b   #'*',d0
        beq.s   .mul
        cmp.b   #'/',d0
        beq.s   .div
.done:  rts
.mul:   add.l   d1,a4
        bsr     num_only
        fmove.x fp0,-(sp)
        bsr     power
        bsr     num_only
        fmove.x (sp)+,fp1
        fmul.x  fp1,fp0
        bra.s   .loop
.div:   add.l   d1,a4
        bsr     num_only
        fmove.x fp0,-(sp)
        bsr     power
        bsr     num_only
        fmove.x (sp)+,fp1
        tst.w   perr
        bne.s   .done
        ftst.x  fp0
        fbeq    .zero
        fdiv.x  fp0,fp1
        fmove.x fp1,fp0
        bra.s   .loop
.zero:  moveq   #E_DIV,d0
        bra     set_err

; A value to a power (2^3^2 is 2^9)
power:  bsr     unary
        tst.w   perr
        bne.s   .done
        bsr     skip_sp
        cmp.b   #'^',(a4)
        bne.s   .done
        addq.l  #1,a4
        bsr     num_only
        fmove.x fp0,-(sp)
        bsr     power
        bsr     num_only
        fmove.x (sp)+,fp1
        tst.w   perr
        bne.s   .done
        bsr     raise
.done:  rts

; FP1 to the power FP0 → FP0: a whole power up to 1024 multiplied out (exact, and a negative number
; may have it), any other by logarithms
raise:  fintrz.x fp0,fp2
        fcmp.x  fp0,fp2
        fbne    .real
        fmove.x fp2,fp3
        fabs.x  fp3,fp3
        fcmp.d  #1024.0,fp3
        fbgt    .real
        fmove.l fp3,d1
        fmove.l #1,fp3
        bra.s   .mn
.mul:   fmul.x  fp1,fp3
.mn:    dbf     d1,.mul
        ftst.x  fp0
        fbge    .whole
        ftst.x  fp3
        fbeq    .divz
        fmove.l #1,fp2
        fdiv.x  fp3,fp2
        fmove.x fp2,fp0
        rts
.whole: fmove.x fp3,fp0
        rts
.real:  ftst.x  fp1
        fbgt    .pos
        fbeq    .zero
        moveq   #E_NUM,d0
        bra     set_err
.pos:   flogn.x fp1,fp1
        fmul.x  fp0,fp1
        fetox.x fp1,fp0
        rts
.zero:  ftst.x  fp0
        fbgt    .z0
.divz:  moveq   #E_DIV,d0
        bra     set_err
.z0:    fmove.l #0,fp0
        rts

; A value with a sign before it, or without
unary:  bsr     skip_sp
        bsr     peek_op
        cmp.b   #'-',d0
        bne.s   .plus
        add.l   d1,a4
        bsr     unary
        bsr     num_only
        fneg.x  fp0,fp0
        rts
.plus:  cmp.b   #'+',d0
        bne.s   primary
        add.l   d1,a4
        bra.s   unary

; A number, a cell, a function, or a formula in brackets
primary:
        clr.w   vtext
        clr.w   vempty
        bsr     skip_sp
        move.b  (a4),d0
        cmp.b   #'"',d0                         ; "a text"
        beq.s   .string
        cmp.b   #'(',d0
        bne.s   .num
        addq.l  #1,a4
        bsr     cond
        tst.w   perr
        bne.s   .done
        bsr     skip_sp
        cmp.b   #')',(a4)
        bne.s   .syntax
        addq.l  #1,a4
.done:  rts
.num:   cmp.b   #'.',d0
        beq.s   .number
        cmp.b   #'#',d0                         ; #REF (a cell moved off the sheet)
        beq.s   .ref
        cmp.b   #'0',d0
        blo.s   .name
        cmp.b   #'9',d0
        bhi.s   .name
.number:
        bsr     read_number
        bne.s   .syntax
        rts
.name:  bsr     try_ref
        bne     function
        bra     ref_value
.ref:   moveq   #E_REF,d0
        bra     set_err
.string:
        addq.l  #1,a4
        move.l  a4,vptr
        moveq   #0,d0
.letter:
        move.b  (a4),d1
        beq.s   .syntax                         ; (no " at its end)
        addq.l  #1,a4
        cmp.b   #'"',d1
        beq.s   .strend
        addq.w  #1,d0
        bra.s   .letter
.strend:
        move.w  d0,vlen
        move.w  #1,vtext
        fmove.l #0,fp0
        rts
.syntax:
        moveq   #E_ERR,d0
        bra     set_err

; Cell D0, D1's value → FP0 (no such cell: #REF)
ref_value:
        cmp.l   #NCOLS,d0
        bhs.s   .ref
        cmp.l   #NROWS,d1
        bhs.s   .ref
        move.l  a2,-(sp)
        bsr     cell_at
        bsr     eval_cell
        move.l  (sp)+,a2
        tst.l   d0
        bne     set_err
        rts
.ref:   moveq   #E_REF,d0
        bra     set_err

; A cell's name at A4 → Z set and D0 its column, D1 its row (from 0), A4 past it; Z clear if not
try_ref:
        movem.l d2/a0,-(sp)
        move.l  a4,a0
        move.l  a4,-(sp)
        bsr     scan_ref                        ; (on A4)
        bne.s   .no
        addq.l  #4,sp
        movem.l (sp)+,d2/a0
        cmp.l   d0,d0
        rts
.no:    move.l  (sp)+,a4
        movem.l (sp)+,d2/a0
        moveq   #-1,d0
        rts

; A cell's name at A4: [$]letter[$]digits, not followed by a letter, a digit or ( → Z set, D0 its
; column, D1 its row (from 0; a row of none: past the last), D2 bit 0 its column kept ($), bit 1 its
; row, A4 past it; Z clear if not (A4 changed)
scan_ref:
        move.l  d3,-(sp)
        moveq   #0,d2
        cmp.b   #'$',(a4)
        bne.s   .col
        bset    #0,d2
        addq.l  #1,a4
.col:   moveq   #0,d0
        move.b  (a4)+,d0
        cmp.b   #'a',d0
        blo.s   .upper
        sub.b   #'a'-'A',d0
.upper: sub.b   #'A',d0
        cmp.b   #NCOLS-1,d0
        bhi.s   .no
        cmp.b   #'$',(a4)
        bne.s   .row
        bset    #1,d2
        addq.l  #1,a4
.row:   moveq   #0,d1
        move.b  (a4),d3
        sub.b   #'0',d3
        cmp.b   #9,d3
        bhi.s   .no                             ; (no digit)
.digit: move.b  (a4),d3
        sub.b   #'0',d3
        cmp.b   #9,d3
        bhi.s   .end
        addq.l  #1,a4
        cmp.l   #6000,d1
        bhs.s   .digit
        mulu.w  #10,d1
        and.l   #$FF,d3
        add.l   d3,d1
        bra.s   .digit
.end:   move.b  (a4),d3                         ; a letter, digit or ( after it: a name, not a cell
        cmp.b   #'(',d3
        beq.s   .no
        cmp.b   #'_',d3
        beq.s   .no
        or.b    #$20,d3
        cmp.b   #'a',d3
        blo.s   .yes
        cmp.b   #'z',d3
        bls.s   .no
.yes:   subq.l  #1,d1                           ; (row 0: past the last, as unsigned)
        move.l  (sp)+,d3
        cmp.l   d0,d0
        rts
.no:    move.l  (sp)+,d3
        moveq   #-1,d0
        rts

; A range at A4 (B2:D9) → Z set, D0, D1 its top left, D2, D3 its bottom right; Z clear if not (A4
; where it was)
try_range:
        move.l  a4,-(sp)
        bsr     try_ref
        bne.s   .no
        cmp.b   #':',(a4)
        bne.s   .no
        addq.l  #1,a4
        move.l  d0,d2
        move.l  d1,d3
        bsr     try_ref
        bne.s   .no
        exg     d0,d2
        exg     d1,d3
        cmp.l   d2,d0
        bls.s   .ccx
        exg     d0,d2
.ccx:     cmp.l   d3,d1
        bls.s   .rrx
        exg     d1,d3
.rrx:     addq.l  #4,sp
        cmp.l   d0,d0
        rts
.no:    move.l  (sp)+,a4
        moveq   #-1,d0
        rts

; A function: its name, ( , its values, )
function:
        lea     fname,a0
        moveq   #14,d1
.name:  move.b  (a4),d0
        cmp.b   #'a',d0
        blo.s   .up
        cmp.b   #'z',d0
        bhi.s   .up
        sub.b   #'a'-'A',d0
.up:    cmp.b   #'A',d0
        blo.s   .digit
        cmp.b   #'Z',d0
        bls.s   .take
.digit: cmp.b   #'0',d0
        blo.s   .named
        cmp.b   #'9',d0
        bhi.s   .named
.take:  move.b  d0,(a0)+
        addq.l  #1,a4
        dbf     d1,.name
        bra     .syntax
.named: clr.b   (a0)
        bsr     skip_sp
        cmp.b   #'(',(a4)
        bne     .syntax
        addq.l  #1,a4
        lea     fnames,a1                       ; which it is → D0
        moveq   #0,d0
.find:  tst.b   (a1)
        beq     .syntax
        lea     fname,a0
.cmp:   move.b  (a0)+,d1
        cmp.b   (a1)+,d1
        bne     .other
        tst.b   d1
        bne.s   .cmp
        cmp.w   #5,d0                           ; 0–5: of ranges and values
        bls     aggregate
        sub.w   #6,d0
        beq     fn_if
        subq.w  #1,d0
        beq     fn_abs
        subq.w  #1,d0
        beq     fn_int
        subq.w  #1,d0
        beq     fn_round
        subq.w  #1,d0
        beq     fn_sqrt
        subq.w  #1,d0
        beq     fn_mod
        subq.w  #1,d0
        beq     fn_pi
        subq.w  #1,d0
        beq     fn_rand
        subq.w  #1,d0
        beq     fn_randbetween
        subq.w  #1,d0
        beq     fn_today
        subq.w  #1,d0
        beq     fn_date
        subq.w  #1,d0
        beq     fn_year
        subq.w  #1,d0
        beq     fn_month
        subq.w  #1,d0
        beq     fn_day
        subq.w  #1,d0
        beq     fn_weekday
        subq.w  #1,d0
        beq     fn_roundup
        subq.w  #1,d0
        beq     fn_rounddown
        subq.w  #1,d0
        beq     fn_len
        subq.w  #1,d0
        beq     fn_left
        subq.w  #1,d0
        beq     fn_right
        subq.w  #1,d0
        beq     fn_mid
        subq.w  #1,d0
        beq     fn_upper
        subq.w  #1,d0
        beq     fn_lower
        subq.w  #1,d0
        beq     fn_trim
        subq.w  #1,d0
        beq     fn_find
        subq.w  #1,d0
        beq     fn_value
        bra     fn_textf
.other: tst.b   -1(a1)                          ; the next name
        beq.s   .next
.skip:  tst.b   (a1)+
        bne.s   .skip
.next:  addq.w  #1,d0
        bra     .find
.syntax:
        moveq   #E_ERR,d0
        bra     set_err

; SUM, AVERAGE, AVG, MIN, MAX, COUNT (D0 0 to 5) of ranges and values, a comma (or ;) between them
; → FP0; a range's empty cells and texts are left out
aggregate:
        link    a6,#-24                         ; -2 which, -6 how many, -14 the sum, -22 the least or most
        move.w  d0,-2(a6)
        clr.l   -6(a6)
        fmove.l #0,fp0
        fmove.d fp0,-14(a6)
        fmove.d fp0,-22(a6)
        bsr     skip_sp
        cmp.b   #')',(a4)
        beq     .close
.item:  bsr     skip_sp
        bsr     try_range
        bne     .single
        cmp.l   #NCOLS,d2
        bhs     .ref
        cmp.l   #NROWS,d3
        bhs     .ref
        movem.l d4-d5/a2,-(sp)
        move.l  d1,d5
.rrow:  move.l  d0,d4
.rcol:  movem.l d0-d3,-(sp)
        move.l  d4,d0
        move.l  d5,d1
        bsr     cell_at
        move.b  CE_KIND(a2),d0
        beq.s   .rskip
        cmp.b   #K_TEXT,d0
        beq.s   .rskip
        bsr     eval_cell
        tst.l   d0
        bne.s   .rerr
        tst.w   vtext                           ; (a formula's text: left out)
        bne.s   .rskip
        bsr     agg_add
.rskip: movem.l (sp)+,d0-d3
        addq.l  #1,d4
        cmp.l   d2,d4
        bls.s   .rcol
        addq.l  #1,d5
        cmp.l   d3,d5
        bls.s   .rrow
        movem.l (sp)+,d4-d5/a2
        bra.s   .sep
.rerr:  bsr     set_err
        movem.l (sp)+,d0-d3
        movem.l (sp)+,d4-d5/a2
        bra     .done
.single:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne     .done
        bsr     agg_add
.sep:   tst.w   perr
        bne     .done
        bsr     skip_sp
        move.b  (a4),d0
        cmp.b   #',',d0
        beq.s   .next
        cmp.b   #';',d0
        beq.s   .next
        cmp.b   #')',d0
        bne.s   .syntax
.close: addq.l  #1,a4
        move.w  -2(a6),d0                       ; the result
        fmove.d -14(a6),fp0
        tst.w   d0                              ; SUM
        beq.s   .done
        cmp.w   #2,d0                           ; AVERAGE, AVG
        bhi.s   .minmax
        move.l  -6(a6),d1
        beq.s   .div0
        fdiv.l  d1,fp0
        bra.s   .done
.minmax:
        cmp.w   #5,d0                           ; COUNT
        beq.s   .count
        fmove.d -22(a6),fp0                     ; MIN, MAX (0 of nothing)
        bra.s   .done
.count: fmove.l -6(a6),fp0
        bra.s   .done
.next:  addq.l  #1,a4
        bra     .item
.div0:  moveq   #E_DIV,d0
        bsr     set_err
        bra.s   .done
.ref:   moveq   #E_REF,d0
        bsr     set_err
        bra.s   .done
.syntax:
        moveq   #E_ERR,d0
        bsr     set_err
.done:  clr.w   vtext
        clr.w   vempty
        unlk    a6
        rts

; FP0 taken into the aggregate whose frame A6 is
agg_add:
        fmove.d -14(a6),fp1
        fadd.x  fp0,fp1
        fmove.d fp1,-14(a6)
        tst.l   -6(a6)
        beq.s   .take
        fmove.d -22(a6),fp1
        cmp.w   #3,-2(a6)
        bne.s   .max
        fcmp.x  fp1,fp0
        fblt    .take
        bra.s   .count
.max:   cmp.w   #4,-2(a6)
        bne.s   .count
        fcmp.x  fp1,fp0
        fbgt    .take
        bra.s   .count
.take:  fmove.d fp0,-22(a6)
.count: addq.l  #1,-6(a6)
        rts

; IF(test, then, else): the value it chooses (the other is not worked out)
fn_if:  bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .done
        bsr     arg_sep
        bne.s   .done
        ftst.x  fp0
        fbeq    .false
        bsr     cond
        tst.w   perr
        bne.s   .done
        bsr     arg_sep
        bne.s   .done
        bsr     skip_arg
        bra.s   .close
.false: bsr     skip_arg
        bsr     arg_sep
        bne.s   .done
        bsr     cond
        tst.w   perr
        bne.s   .done
.close: bsr     close_bracket
.done:  rts

; ABS, INT (the whole number at or below it), SQRT (of a number not below 0)
fn_abs: bsr     one_arg
        fabs.x  fp0,fp0
        rts
fn_int: bsr     one_arg
        fintrz.x fp0,fp1
        fcmp.x  fp1,fp0
        fbge    .whole
        fsub.l  #1,fp1
.whole: fmove.x fp1,fp0
        rts
fn_sqrt:
        bsr     one_arg
        tst.w   perr
        bne.s   .done
        ftst.x  fp0
        fblt    .num
        fsqrt.x fp0,fp0
.done:  rts
.num:   moveq   #E_NUM,d0
        bra     set_err

; ROUND(x) or ROUND(x, places): halves away from 0; ROUNDUP away from 0, ROUNDDOWN towards it
fn_roundup:
        move.w  #1,round_mode
        bra.s   round_any
fn_rounddown:
        move.w  #2,round_mode
        bra.s   round_any
fn_round:
        clr.w   round_mode
round_any:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne     .done
        fmove.l #0,fp1
        bsr     skip_sp
        move.b  (a4),d0
        cmp.b   #',',d0
        beq.s   .places
        cmp.b   #';',d0
        bne.s   .round
.places:
        addq.l  #1,a4
        fmove.x fp0,-(sp)
        bsr     cond
        bsr     num_only
        fmove.x fp0,fp1
        fmove.x (sp)+,fp0
        tst.w   perr
        bne     .done
        fint.x  fp1,fp1
.round: fmove.x fp1,-(sp)
        bsr     close_bracket
        fmove.x (sp)+,fp1
        tst.w   perr
        bne.s   .done
        ftentox.x fp1,fp1                       ; m = 10^places: |x|·m + ½, down, ÷ m
        moveq   #0,d1
        ftst.x  fp0
        fbge    .pos
        moveq   #1,d1
        fneg.x  fp0,fp0
.pos:   fmul.x  fp1,fp0
        tst.w   round_mode
        bne.s   .updown
        fadd.d  #0.5,fp0
        fintrz.x fp0,fp0
        bra.s   .scaled
.updown:
        fintrz.x fp0,fp2                        ; (down: as far as the whole; up: one more if not whole)
        cmp.w   #2,round_mode
        beq.s   .down
        fcmp.x  fp2,fp0
        fble    .down
        fadd.l  #1,fp2
.down:  fmove.x fp2,fp0
.scaled:
        fdiv.x  fp1,fp0
        tst.l   d1
        beq.s   .done
        fneg.x  fp0,fp0
.done:  rts

; Two values, a comma between, and the ) → FP0, FP1
two_args:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .done
        fmove.x fp0,-(sp)
        bsr     arg_sep
        bne.s   .out
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .out
        fmove.x fp0,-(sp)
        bsr     close_bracket
        fmove.x (sp)+,fp1
        fmove.x (sp)+,fp0
        rts
.out:   fmove.x (sp)+,fp0
.done:  rts

; FP0 down to a whole number (towards −∞)
floor0: fintrz.x fp0,fp1
        fcmp.x  fp1,fp0
        fbge    .whole
        fsub.l  #1,fp1
.whole: fmove.x fp1,fp0
        rts

; MOD(x, y): what is left of x over y, as y's sign (#DIV/0 for y = 0)
fn_mod: bsr     two_args
        tst.w   perr
        bne.s   .done
        ftst.x  fp1
        fbeq    .div
        fmove.x fp0,fp3
        fdiv.x  fp1,fp0
        fmove.x fp1,-(sp)
        bsr     floor0
        fmove.x (sp)+,fp1
        fmul.x  fp1,fp0
        fsub.x  fp0,fp3
        fmove.x fp3,fp0
.done:  rts
.div:   moveq   #E_DIV,d0
        bra     set_err

fn_pi:  bsr     close_bracket
        fmove.d #3.14159265358979324,fp0
        rts

; RAND(): a number from 0 up to (not) 1, another each time the formulas are worked out
fn_rand:
        bsr     close_bracket
rand01: move.l  seed,d0
        bne.s   .seeded
        move.l  frames,d0
        add.l   #$1234567,d0
.seeded:
        mulu.l  #1103515245,d0
        add.l   #12345,d0
        move.l  d0,seed
        lsr.l   #8,d0                           ; 24 bits ÷ 2^24
        fmove.l d0,fp0
        fdiv.l  #16777216,fp0
        rts

; RANDBETWEEN(low, high): a whole number from low to high
fn_randbetween:
        bsr     two_args
        tst.w   perr
        bne.s   .done
        fintrz.x fp0,fp0
        fintrz.x fp1,fp1
        fmove.x fp0,-(sp)
        fsub.x  fp0,fp1
        fadd.l  #1,fp1
        fmove.x fp1,-(sp)
        bsr     rand01
        fmove.x (sp)+,fp1
        fmul.x  fp1,fp0
        fintrz.x fp0,fp0
        fmove.x (sp)+,fp1
        fadd.x  fp1,fp0
.done:  rts

; TODAY(): the date as a number (the host's clock)
fn_today:
        bsr     close_bracket
        tst.w   perr
        bne.s   .done
        move.l  #time_buf,HOST+HOST_ARG0
        move.l  #HOST_TIME,HOST+HOST_CMD
        moveq   #0,d0
        move.w  time_buf,d0
        moveq   #0,d1
        move.b  time_buf+2,d1
        moveq   #0,d2
        move.b  time_buf+3,d2
        bsr     date_serial
        fmove.l d0,fp0
.done:  rts

; DATE(year, month, day): its number (days past a month's end go on into the next)
fn_date:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne     .done
        fmove.x fp0,-(sp)
        bsr     arg_sep
        bne     .out1
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .out1
        fmove.x fp0,-(sp)
        bsr     arg_sep
        bne.s   .out2
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .out2
        fmove.x fp0,-(sp)
        bsr     close_bracket
        fmove.x (sp)+,fp2                       ; the day
        fmove.x (sp)+,fp1                       ; the month
        fmove.x (sp)+,fp0                       ; the year
        tst.w   perr
        bne.s   .done
        fmove.l fp0,d0
        fmove.l fp1,d1
        cmp.l   #1,d1
        blt.s   .num
        cmp.l   #12,d1
        bgt.s   .num
        cmp.l   #1900,d0
        blt.s   .num
        cmp.l   #9999,d0
        bgt.s   .num
        moveq   #1,d2
        bsr     date_serial
        fmove.l d0,fp0
        fadd.x  fp2,fp0
        fsub.l  #1,fp0
        rts
.out2:  fmove.x (sp)+,fp0
.out1:  fmove.x (sp)+,fp0
.done:  rts
.num:   moveq   #E_NUM,d0
        bra     set_err

; YEAR, MONTH, DAY, WEEKDAY of a date's number
fn_year:
        moveq   #0,d3
        bra.s   date_part
fn_month:
        moveq   #1,d3
        bra.s   date_part
fn_day: moveq   #2,d3
        bra.s   date_part
fn_weekday:
        moveq   #3,d3
date_part:
        move.l  d3,-(sp)
        bsr     one_arg
        move.l  (sp)+,d3
        tst.w   perr
        bne.s   .done
        bsr     floor0
        fmove.l fp0,d0
        cmp.l   #1,d0
        blt.s   .num
        cmp.l   #2958465,d0                     ; (31 December 9999)
        bgt.s   .num
        cmp.w   #3,d3
        beq.s   .week
        bsr     serial_date                     ; → D0 year, D1 month, D2 day
        cmp.w   #1,d3
        bne.s   .nm
        move.l  d1,d0
.nm:    cmp.w   #2,d3
        bne.s   .nd
        move.l  d2,d0
.nd:    fmove.l d0,fp0
.done:  rts
.week:  addq.l  #6,d0                           ; 1 Sunday … 7 Saturday
        divul.l #7,d1:d0
        addq.l  #1,d1
        fmove.l d1,fp0
        rts
.num:   moveq   #E_NUM,d0
        bra     set_err

; Year D0, month D1, day D2 → D0 its number (1 = 1 January 1900, as spreadsheets count: their
; 29 February 1900 that never was counted too, so 1 March 1900 is 61)
date_serial:
        movem.l d1-d4,-(sp)
        cmp.l   #2,d1                           ; (the year from March)
        bhi.s   .mar
        subq.l  #1,d0
.mar:   move.l  d0,d3                           ; D3 the year in its 400
        divsl.l #400,d4:d3                      ; (D3 its 400s, D4 the year in them)
        move.l  d1,d0                           ; the day in its year from March: (153 m' + 2) / 5 + d − 1
        cmp.l   #2,d0
        bhi.s   .m3
        add.l   #9,d0
        bra.s   .mm
.m3:    subq.l  #3,d0
.mm:    mulu.l  #153,d0
        addq.l  #2,d0
        divul.l #5,d1:d0
        add.l   d2,d0
        subq.l  #1,d0                           ; D0 the day in the year
        move.l  d4,d1                           ; + year·365 + year/4 − year/100
        mulu.l  #365,d1
        add.l   d1,d0
        move.l  d4,d1
        lsr.l   #2,d1
        add.l   d1,d0
        move.l  d4,d1
        divul.l #100,d2:d1
        sub.l   d1,d0
        mulu.l  #146097,d3                      ; + its 400s
        add.l   d3,d0
        sub.l   #719468-25569,d0                ; days past 1 Jan 1970, and 25569 before that
        cmp.l   #61,d0                          ; (from March 1900: one more, the day that never was)
        blt.s   .done
        addq.l  #1,d0
.done:  subq.l  #1,d0
        movem.l (sp)+,d1-d4
        rts

; A date's number D0 → D0 year, D1 month, D2 day
serial_date:
        movem.l d3-d5,-(sp)
        addq.l  #1,d0
        cmp.l   #61,d0
        blt.s   .early
        subq.l  #1,d0
.early: add.l   #719468-25569,d0                ; days from 1 March of the year 0
        move.l  d0,d3
        divul.l #146097,d4:d3                   ; D3 its 400s, D4 the day in them
        move.l  d4,d5                           ; the year in them: (d − d/1460 + d/36524 − d/146096) / 365
        move.l  d4,d0
        divul.l #1460,d1:d0
        sub.l   d0,d5
        move.l  d4,d0
        divul.l #36524,d1:d0
        add.l   d0,d5
        move.l  d4,d0
        divul.l #146096,d1:d0
        sub.l   d0,d5
        divul.l #365,d1:d5                      ; D5 the year in its 400
        move.l  d5,d0                           ; the day in that year: d − (365 y + y/4 − y/100)
        mulu.l  #365,d0
        move.l  d5,d1
        lsr.l   #2,d1
        add.l   d1,d0
        move.l  d5,d1
        divul.l #100,d2:d1
        sub.l   d1,d0
        sub.l   d0,d4                           ; D4 the day in the year (from March)
        move.l  d4,d1                           ; its month from March: (5 d + 2) / 153
        mulu.l  #5,d1
        addq.l  #2,d1
        divul.l #153,d2:d1
        move.l  d1,d2                           ; its day: d − (153 m + 2) / 5 + 1
        mulu.l  #153,d2
        addq.l  #2,d2
        divul.l #5,d0:d2
        sub.l   d2,d4
        addq.l  #1,d4
        cmp.l   #10,d1                          ; the month: March … February
        bhs.s   .jan
        addq.l  #3,d1
        bra.s   .yr
.jan:   sub.l   #9,d1
.yr:    mulu.l  #400,d3
        add.l   d5,d3
        cmp.l   #2,d1
        bhi.s   .y
        addq.l  #1,d3
.y:     move.l  d3,d0
        move.l  d4,d2
        movem.l (sp)+,d3-d5
        rts

; A function's one value and its ) → FP0
one_arg:
        bsr     cond
        bsr     num_only
        tst.w   perr
        bne.s   .done
        fmove.x fp0,-(sp)
        bsr     close_bracket
        fmove.x (sp)+,fp0
.done:  rts

; ) expected at A4 (#ERR if not)
close_bracket:
        bsr     skip_sp
        cmp.b   #')',(a4)
        bne.s   .syntax
        addq.l  #1,a4
        rts
.syntax:
        moveq   #E_ERR,d0
        bra     set_err

; A comma (or ;) between values expected at A4 → Z set; #ERR and Z clear if not
arg_sep:
        bsr     skip_sp
        move.b  (a4),d0
        cmp.b   #',',d0
        beq.s   .yes
        cmp.b   #';',d0
        beq.s   .yes
        moveq   #E_ERR,d0
        bsr     set_err
        moveq   #1,d0
        rts
.yes:   addq.l  #1,a4
        cmp.l   d0,d0
        rts

; A value not worked out: A4 past it, to the comma, ; or ) after it, outside brackets
skip_arg:
        moveq   #0,d1
.each:  move.b  (a4),d0
        beq.s   .done
        cmp.b   #'"',d0                         ; a text: to its end
        bne.s   .open
.str:   addq.l  #1,a4
        move.b  (a4),d0
        beq.s   .done
        cmp.b   #'"',d0
        bne.s   .str
        bra.s   .on
.open:  cmp.b   #'(',d0
        bne.s   .close
        addq.l  #1,d1
        bra.s   .on
.close: cmp.b   #')',d0
        bne.s   .sep
        tst.l   d1
        beq.s   .done
        subq.l  #1,d1
        bra.s   .on
.sep:   tst.l   d1
        bne.s   .on
        cmp.b   #',',d0
        beq.s   .done
        cmp.b   #';',d0
        beq.s   .done
.on:    addq.l  #1,a4
        bra.s   .each
.done:  rts

; A4 past the spaces at it
skip_sp:
        cmp.b   #' ',(a4)
        bne.s   .done
        addq.l  #1,a4
        bra.s   skip_sp
.done:  rts

; The operator at A4 → D0 + - * / ^ (× ÷ − as * / -) or 0, D1 its bytes
peek_op:
        moveq   #1,d1
        moveq   #0,d0
        move.b  (a4),d0
        cmp.b   #'+',d0
        beq.s   .yes
        cmp.b   #'-',d0
        beq.s   .yes
        cmp.b   #'*',d0
        beq.s   .yes
        cmp.b   #'/',d0
        beq.s   .yes
        cmp.b   #'^',d0
        beq.s   .yes
        cmp.b   #$C3,d0
        bne.s   .minus
        moveq   #2,d1
        move.b  1(a4),d0
        cmp.b   #$97,d0
        bne.s   .div
        moveq   #'*',d0
        rts
.div:   cmp.b   #$B7,d0
        bne.s   .none
        moveq   #'/',d0
        rts
.minus: cmp.b   #$E2,d0
        bne.s   .none
        cmp.b   #$88,1(a4)
        bne.s   .none
        cmp.b   #$92,2(a4)
        bne.s   .none
        moveq   #3,d1
        moveq   #'-',d0
        rts
.none:  moveq   #0,d0
.yes:   rts

; ── Numbers ─────────────────────────────────────────────────────────────────

; A number at A4: digits, a point and decimals, an exponent (E5, e-3) → Z set, FP0, A4 past it;
; Z clear if there is none (A4 where it was)
read_number:
        movem.l d1-d4/a0,-(sp)
        move.l  a4,a0
        fmove.l #0,fp0
        moveq   #0,d2                           ; its digits
        moveq   #0,d3                           ; its decimals
        moveq   #0,d4                           ; past the point
.dig:   moveq   #0,d1
        move.b  (a0),d1
        cmp.b   #'.',d1
        bne.s   .digit
        tst.l   d4
        bne.s   .end
        moveq   #1,d4
        addq.l  #1,a0
        bra.s   .dig
.digit: sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .end
        fmul.l  #10,fp0
        fadd.l  d1,fp0
        add.l   d4,d3
        addq.l  #1,d2
        addq.l  #1,a0
        bra.s   .dig
.end:   tst.l   d2
        beq     .no
        move.b  (a0),d1                         ; an exponent: only with digits
        or.b    #$20,d1
        cmp.b   #'e',d1
        bne.s   .scale
        lea     1(a0),a1
        moveq   #0,d4                           ; its sign
        cmp.b   #'-',(a1)
        bne.s   .eplus
        moveq   #1,d4
        addq.l  #1,a1
        bra.s   .edig
.eplus: cmp.b   #'+',(a1)
        bne.s   .edig
        addq.l  #1,a1
.edig:  moveq   #0,d1
        move.b  (a1),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .scale                          ; (none: the E not the number's)
        moveq   #0,d2
.eloop: moveq   #0,d1
        move.b  (a1),d1
        sub.b   #'0',d1
        cmp.b   #9,d1
        bhi.s   .eend
        addq.l  #1,a1
        cmp.l   #10000,d2
        bhs.s   .eloop
        mulu.w  #10,d2
        add.l   d1,d2
        bra.s   .eloop
.eend:  move.l  a1,a0
        tst.l   d4
        beq.s   .epos
        neg.l   d2
.epos:  sub.l   d2,d3                           ; decimals − exponent: divided by 10 so many times
.scale: tst.l   d3
        beq.s   .ok
        fmove.l d3,fp1
        ftentox.x fp1,fp1
        fdiv.x  fp1,fp0
.ok:    move.l  a0,a4
        movem.l (sp)+,d1-d4/a0
        cmp.l   d0,d0
        rts
.no:    movem.l (sp)+,d1-d4/a0
        moveq   #1,d0
        rts

; Whether the text A0 is a number, all of it (spaces around it, a sign, a % after it) → Z set and FP0
parse_entry:
        movem.l d1/a4,-(sp)
        move.l  a0,a4
        bsr     skip_sp
        moveq   #0,d1
        cmp.b   #'-',(a4)
        bne.s   .plus
        moveq   #1,d1
        addq.l  #1,a4
        bra.s   .num
.plus:  cmp.b   #'+',(a4)
        bne.s   .num
        addq.l  #1,a4
.num:   bsr     read_number
        bne.s   .no
        cmp.b   #'%',(a4)
        bne.s   .sp
        addq.l  #1,a4
        fdiv.l  #100,fp0
.sp:    bsr     skip_sp
        tst.b   (a4)
        bne.s   .no
        tst.l   d1
        beq.s   .yes
        fneg.x  fp0,fp0
.yes:   movem.l (sp)+,d1/a4
        cmp.l   d0,d0
        rts
.no:    movem.l (sp)+,d1/a4
        moveq   #1,d0
        rts

; FP0 as text at most D0 letters long (as many digits as fit, ten at most; #### if it cannot) →
; A0 the text, D0 its length
fmt_num:
        movem.l d1-d7/a1,-(sp)
        fmove.x fp0,-(sp)
        move.l  d0,d7
        moveq   #10,d6
.try:   fmove.x (sp),fp0
        lea     num_out,a1
        bsr     format
        move.l  a1,d0
        sub.l   #num_out,d0
        cmp.l   d7,d0
        bls.s   .fits
        subq.l  #1,d6
        bne.s   .try
        lea     num_out,a1                      ; none fits: #s
        move.l  d7,d0
        bra.s   .hn
.hash:  move.b  #'#',(a1)+
.hn:    subq.l  #1,d0
        bpl.s   .hash
        clr.b   (a1)
        move.l  d7,d0
.fits:  fmove.x (sp)+,fp0
        lea     num_out,a0
        movem.l (sp)+,d1-d7/a1
        rts

; FP0 as text in format D1 (1–5: fmt_table), D0 letters at most (#s if it does not fit) → A0
; (num_out), D0 its letters; General if it is too large for it
fmt_fixed:
        movem.l d1-d7/a1-a2,-(sp)
        fmove.x fp0,-(sp)
        fmove.x fp1,-(sp)
        fmove.x fp2,-(sp)
        move.l  d0,d7                           ; D7 its room
        cmp.w   #F_DATE,d1
        beq     .date
        lea     fmt_table,a2
        lsl.l   #2,d1
        add.l   d1,a2                           ; A2 its four
        moveq   #0,d5
        move.b  (a2),d5                         ; D5 decimals
        fabs.x  fp0,fp1                         ; (two operands: rmac gets one wrong)
        tst.b   2(a2)
        beq.s   .noper
        fmul.l  #100,fp1
.noper: move.l  d5,d0                           ; × 10^decimals, rounded
        beq.s   .scaled
.sc:    fmul.l  #10,fp1
        subq.l  #1,d0
        bne.s   .sc
.scaled:
        fmove.l #1,fp0                          ; (a half up, as people round: 2.5 is 3)
        fdiv.l  #2,fp0
        fadd.x  fp0,fp1
        fintrz.x fp1,fp1
        fmove.l #1000000000,fp0                 ; (10^15 and more: General)
        fmul.l  #1000000,fp0
        fcmp.x  fp0,fp1
        fbge    .general
        lea     num_digits+24,a1                ; its digits, the last first
        moveq   #0,d6                           ; D6 how many
.dig:   fmove.x fp1,fp2
        fdiv.l  #10,fp2
        fintrz.x fp2,fp2
        fmove.x fp2,fp0
        fmul.l  #10,fp0
        fsub.x  fp0,fp1
        fmove.l fp1,d0
        add.b   #'0',d0
        move.b  d0,-(a1)
        addq.l  #1,d6
        fmove.x fp2,fp1
        ftst.x  fp1
        fbne    .dig
        move.l  d5,d0                           ; at least one before the point
        addq.l  #1,d0
.pad:   cmp.l   d0,d6
        bhs.s   .padded
        move.b  #'0',-(a1)
        addq.l  #1,d6
        bra.s   .pad
.padded:
        move.l  a1,a0                           ; A0 the digits, D6 of them
        lea     num_out,a1
        fmove.x 2*12(sp),fp0                    ; (its sign: not for a 0 shown)
        ftst.x  fp0
        fbge    .pos
        moveq   #0,d1
.nz:    cmp.l   d1,d6
        beq.s   .pos
        cmp.b   #'0',(a0,d1.l)
        bne.s   .neg
        addq.l  #1,d1
        bra.s   .nz
.neg:   move.b  #'-',(a1)+
.pos:   move.l  d6,d4                           ; D4 the digits before the point
        sub.l   d5,d4
.ip:    move.b  (a0)+,(a1)+
        subq.l  #1,d4
        beq.s   .ipend
        tst.b   1(a2)                           ; (a space before each three)
        beq.s   .ip
        move.l  d4,d0
        divu.w  #3,d0
        swap    d0
        tst.w   d0
        bne.s   .ip
        move.b  #' ',(a1)+
        bra.s   .ip
.ipend: tst.l   d5
        beq.s   .after
        move.b  #'.',(a1)+
        move.l  d5,d0
        subq.l  #1,d0
.fp:    move.b  (a0)+,(a1)+
        dbf     d0,.fp
.after: tst.b   2(a2)
        beq.s   .kr
        move.b  #' ',(a1)+
        move.b  #'%',(a1)+
.kr:    tst.b   3(a2)
        beq.s   .end
        move.b  #' ',(a1)+
        move.b  #'k',(a1)+
        move.b  #'r',(a1)+
.end:   clr.b   (a1)
        move.l  a1,d0
        sub.l   #num_out,d0
        cmp.l   d7,d0
        bls     .done
        lea     num_out,a1                      ; too wide: #s
        move.l  d7,d0
        bra.s   .hn
.hash:  move.b  #'#',(a1)+
.hn:    subq.l  #1,d0
        bpl.s   .hash
        clr.b   (a1)
        move.l  d7,d0
        bra.s   .done
.general:
        fmove.x 2*12(sp),fp0
        move.l  d7,d0
        bsr     fmt_num
        bra.s   .done
.date:  bsr     floor0                          ; 2026-12-26 (General outside 1900–9999)
        fmove.l fp0,d0
        cmp.l   #1,d0
        blt.s   .general
        cmp.l   #2958465,d0
        bgt.s   .general
        bsr     serial_date
        lea     num_out,a1
        movem.l d1-d2,-(sp)
        bsr     number
        movem.l (sp)+,d1-d2
        move.b  #'-',(a1)+
        move.l  d1,d0
        bsr     .two
        move.b  #'-',(a1)+
        move.l  d2,d0
        bsr     .two
        clr.b   (a1)
        bra     .end
.two:   divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        rts
.done:  lea     num_out,a0
        fmove.x (sp)+,fp2
        fmove.x (sp)+,fp1
        fmove.x (sp)+,fp0
        movem.l (sp)+,d1-d7/a1-a2
        rts

; Number Format (Cmd+1): the cells chosen given the format after the cursor's
do_format:
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        moveq   #0,d2
        move.b  CE_FMT(a2),d2
        and.b   #FMT_MASK,d2
        addq.b  #1,d2
        cmp.b   #FMTS,d2
        blo.s   set_format
        moveq   #0,d2
; The format D2
set_format:
        bsr     remember
        lea     fmt_names,a0
        move.l  (a0,d2.w*4),msg
        move.l  d2,d3
        move.b  #~FMT_MASK,d2
        bsr     style_range
        bra     styled_done

; Bold (Cmd+B): the cells chosen bold, or not, as the cursor's is not
do_bold:
        bsr     remember
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        moveq   #FMT_BOLD,d3
        move.l  #txt_bold,msg
        btst    #3,CE_FMT(a2)
        beq.s   .set
        moveq   #0,d3
        move.l  #txt_notbold,msg
.set:   move.b  #~FMT_BOLD,d2
        bsr     style_range
        bra     styled_done

; Text Colour (Cmd+K): the cells chosen given the colour after the cursor's
do_ink:
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        moveq   #0,d3
        move.b  CE_FMT(a2),d3
        lsr.b   #4,d3
        and.b   #7,d3
        addq.b  #1,d3
        cmp.b   #INKS,d3
        blo.s   set_ink
        moveq   #0,d3
; The colour D3
set_ink:
        bsr     remember
        lea     ink_names,a0
        move.l  (a0,d3.w*4),msg
        lsl.b   #4,d3
        move.b  #$8F,d2
        bsr     style_range
        bra     styled_done

; Cell Colour (Shift+Cmd+K): the cells chosen given the ground after the cursor's
do_ground:
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        moveq   #0,d2
        move.b  CE_GROUND(a2),d2
        addq.b  #1,d2
        cmp.b   #GROUNDS,d2
        blo.s   set_ground
        moveq   #0,d2
; The ground D2
set_ground:
        bsr     remember
        lea     ground_names,a0
        move.l  (a0,d2.w*4),msg
        bsr     sel_rect
        move.w  sr0,d1
.row:   move.w  sc0,d0
.col:   bsr     cell_at
        move.b  d2,CE_GROUND(a2)
        addq.w  #1,d0
        cmp.w   sc1,d0
        bls.s   .col
        addq.w  #1,d1
        cmp.w   sr1,d1
        bls.s   .row
styled_done:
        move.w  #1,modified
        bsr     make_title
        bra     redraw

; The menus' ticks: what the cell the cursor is in has, and whether rows are frozen
ticks:  movem.l d0-d3/a0-a2,-(sp)
        and.w   #$FFFF-MENU_CHECKED,mi_bold
        and.w   #$FFFF-MENU_CHECKED,mi_freeze
        tst.w   frz
        beq.s   .cell
        or.w    #MENU_CHECKED,mi_freeze
.cell:  moveq   #0,d2                           ; (not opened yet: none)
        moveq   #0,d3
        tst.l   cells
        beq.s   .kinds
        move.w  cur_c,d0
        move.w  cur_r,d1
        bsr     cell_at
        move.b  CE_FMT(a2),d2
        move.b  CE_GROUND(a2),d3
        btst    #3,d2
        beq.s   .kinds
        or.w    #MENU_CHECKED,mi_bold
.kinds: moveq   #FMT_MASK,d0
        and.w   d2,d0
        lea     mi_formats,a0
        moveq   #FMTS,d1
        bsr.s   .one
        moveq   #0,d0
        move.b  d2,d0
        lsr.w   #4,d0
        and.w   #7,d0
        lea     mi_inks,a0
        moveq   #INKS,d1
        bsr.s   .one
        move.w  d3,d0
        lea     mi_grounds,a0
        moveq   #GROUNDS,d1
        bsr.s   .one
        movem.l (sp)+,d0-d3/a0-a2
        rts
.one:   subq.w  #1,d1                           ; the items at A0, D1 of them: number D0 ticked
.each:  and.w   #$FFFF-MENU_CHECKED,(a0)
        tst.w   d0
        bne.s   .not
        or.w    #MENU_CHECKED,(a0)
.not:   addq.l  #6,a0
        subq.w  #1,d0
        dbf     d1,.each
        rts

; The format byte of every cell chosen: D2 its bits kept, D3 those set
style_range:
        movem.l d0-d1/d4/a2,-(sp)
        bsr     sel_rect
        move.w  sr0,d1
.row:   move.w  sc0,d0
.col:   bsr     cell_at
        move.b  CE_FMT(a2),d4
        and.b   d2,d4
        or.b    d3,d4
        move.b  d4,CE_FMT(a2)
        addq.w  #1,d0
        cmp.w   sc1,d0
        bls.s   .col
        addq.w  #1,d1
        cmp.w   sr1,d1
        bls.s   .row
        movem.l (sp)+,d0-d1/d4/a2
        rts

; FP0 as text at A1 with D6 digits at most (1 to 15; powers of ten for the very large and small),
; A1 left at its 0
format: movem.l d0-d6/a0,-(sp)
        fmove.x fp2,-(sp)
        fmove.x fp3,-(sp)
        fmove.x fp4,-(sp)
        fmove.x fp0,fp2
        ftst.x  fp2
        fbne    .notzero
        move.b  #'0',(a1)+
        bra     .made
.notzero:
        fboge   .positive
        move.b  #'-',(a1)+
        fneg.x  fp2,fp2
.positive:
        flog10.x fp2,fp1                        ; e = floor(log10 v), m = round(v · 10^(digits−1−e))
        fintrz.x fp1,fp0
        fcmp.x  fp0,fp1
        fbge    .eok
        fsub.l  #1,fp0
.eok:   fmove.l fp0,d4
        move.l  d6,d0
        subq.l  #1,d0
        fmove.l d0,fp4
        ftentox.x fp4,fp4                       ; 10^(digits−1): the least m may be
        sub.l   d4,d0
        fmove.l d0,fp1
        ftentox.x fp1,fp1
        fmul.x  fp2,fp1
        fint.x  fp1,fp3
        fmove.x fp4,fp1
        fmul.l  #10,fp1
        fcmp.x  fp1,fp3
        fblt    .mlow
        addq.l  #1,d4                           ; rounded up to 10^digits
        fdiv.l  #10,fp3
        fint.x  fp3,fp3
        bra.s   .mok
.mlow:  fcmp.x  fp4,fp3
        fbge    .mok
        subq.l  #1,d4
        fmul.l  #10,fp3
.mok:   lea     num_digits,a0                   ; its digits, the last first
        add.l   d6,a0
        move.l  d6,d1
        subq.l  #1,d1
.dig:   fmove.x fp3,fp1
        fdiv.l  #10,fp1
        fintrz.x fp1,fp1
        fmove.x fp1,fp0
        fmul.l  #10,fp0
        fsub.x  fp0,fp3
        fmove.l fp3,d2
        add.b   #'0',d2
        move.b  d2,-(a0)
        fmove.x fp1,fp3
        dbf     d1,.dig
        move.l  d6,d5                           ; D5: those that count (no 0s at the end)
        lea     num_digits,a0
.trim:  cmp.w   #1,d5
        beq.s   .trimmed
        cmp.b   #'0',-1(a0,d5.w)
        bne.s   .trimmed
        subq.w  #1,d5
        bra.s   .trim
.trimmed:
        cmp.l   d6,d4                           ; 10^digits and more, or below 10^-6: 1.5E+20
        bge.s   .sci
        cmp.l   #-6,d4
        blt.s   .sci
        tst.l   d4
        bmi.s   .small
        move.l  d4,d0                           ; 1 ≤ v: e + 1 digits before the point
.ip:    move.b  (a0)+,(a1)+
        subq.w  #1,d5
        dbf     d0,.ip
        tst.w   d5
        ble.s   .made
        move.b  #'.',(a1)+
        subq.w  #1,d5
.fp:    move.b  (a0)+,(a1)+
        dbf     d5,.fp
        bra.s   .made
.small: move.b  #'0',(a1)+                      ; v < 1: 0.000ddd
        move.b  #'.',(a1)+
        move.l  d4,d0
        not.l   d0
        bra.s   .zt
.zl:    move.b  #'0',(a1)+
.zt:    dbf     d0,.zl
        subq.w  #1,d5
.sl:    move.b  (a0)+,(a1)+
        dbf     d5,.sl
        bra.s   .made
.sci:   move.b  (a0)+,(a1)+                     ; d.dddE+xx
        subq.w  #1,d5
        ble.s   .exp
        move.b  #'.',(a1)+
        subq.w  #1,d5
.sc:    move.b  (a0)+,(a1)+
        dbf     d5,.sc
.exp:   move.b  #'E',(a1)+
        move.b  #'+',(a1)+
        move.l  d4,d0
        bpl.s   .ep
        move.b  #'-',-1(a1)
        neg.l   d0
.ep:    cmp.l   #100,d0
        blo.s   .two
        divu.w  #100,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        clr.w   d0
        swap    d0
.two:   divu.w  #10,d0
        add.b   #'0',d0
        move.b  d0,(a1)+
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a1)+
.made:  clr.b   (a1)
        fmove.x (sp)+,fp4
        fmove.x (sp)+,fp3
        fmove.x (sp)+,fp2
        movem.l (sp)+,d0-d6/a0
        rts

; ── Files ────────────────────────────────────────────────────────────────────

do_save:
        tst.b   keep
        beq     save_sheet
        bsr     save_doc
        bne     redraw_only
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; Save As: a sheet, to name it and choose its folder
save_sheet:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        lea     txt_untitled_path,a0
.file:  moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     save_kinds,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw_only

; Open: a sheet, in its file's folder
open_sheet:
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     open_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw_only

; The sheet's file chosen (A0, D1 what for): opened (here if this one is empty and has no file, an
; .n68c in a window of its own otherwise); or the cells saved as it
fs_chosen:
        cmp.w   #S_OPEN,d1
        bne.s   .save
        tst.w   modified
        bne.s   .other
        tst.b   keep
        bne.s   .other
        move.l  a0,a2
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     empty
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        bsr     changed
        moveq   #APP_REDRAW,d0
        rts
.other: bsr     is_n68c                         ; an .n68c: NovaOS opens it in a window of its own
        bne.s   .not
        moveq   #APP_OPEN|APP_REDRAW,d0
        rts
.not:   bsr     beep
        move.l  #txt_savefirst,msg
        moveq   #APP_REDRAW,d0
        rts
.save:  lea     new_path,a1
        bsr     copy
        bra     save_to

; The cells saved as new_path, its file from now on (or the one it had, if it cannot be)
save_to:
        lea     keep,a0
        lea     old_path,a1
        bsr     copy
        lea     new_path,a0
        lea     keep,a1
        bsr     copy
        bsr     save_doc
        beq.s   .saved
        lea     old_path,a0
        lea     keep,a1
        bsr     copy
        bsr     make_title
        bra     redraw_only
.saved: tst.w   closing
        bne.s   .close
        bsr     changed
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.close: clr.w   closing
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; Whether the path A0 ends with .n68c → Z set if it does
is_n68c:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #5,d0
        blo.s   .no
        lea     -5(a1),a0
        lea     txt_dotn68c,a1
.cmp:   move.b  (a0)+,d0
        beq.s   .yes
        cmp.b   #'A',d0
        blo.s   .low
        cmp.b   #'Z',d0
        bhi.s   .low
        add.b   #'a'-'A',d0
.low:   cmp.b   (a1)+,d0
        beq.s   .cmp
.no:    moveq   #1,d0
        bra.s   .done
.yes:   tst.b   (a1)
        bne.s   .no
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The file keep names read: an .n68c (N68C first) as it is, any other as CSV → Z set if it was
load_doc:
        movem.l d1-d7/a0-a4,-(sp)
        lea     keep,a0
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .fail
        move.l  fbuf,a0
        clr.b   (a0,d0.l)                       ; (its end a 0)
        bsr     empty
        move.l  fbuf,a0
        cmp.l   #"N68C",(a0)
        beq.s   .ours
        bsr     read_csv
        bra.s   .read
.ours:  bsr     read_n68c
.read:  bsr     recalc
        clr.w   modified
        clr.w   cur_c
        clr.w   cur_r
        clr.w   anc_c
        clr.w   anc_r
        moveq   #0,d0
        bra.s   .done
.fail:  moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; An .n68c at A0 (ending with 0): its widths and its cells
read_n68c:
        clr.w   frz
.line:  bsr     next_line                       ; → line_buf, A0 after it (Z set at the end)
        beq     .done
        lea     line_buf,a4
        moveq   #0,d5
        move.b  (a4),d5
        cmp.b   #'F',d5                         ; F B3 2: a cell's format (and bold, its colour); G B3 1: its ground
        beq.s   .fmt
        cmp.b   #'R',d5                         ; R 2: rows frozen at the top
        beq     .frz
        cmp.b   #'G',d5
        bne     .wid
.fmt:   cmp.b   #' ',1(a4)
        bne     .wid
        move.l  a0,-(sp)
        addq.l  #2,a4
        bsr     scan_ref
        bne.s   .fskip
        cmp.l   #NROWS,d1
        bhs.s   .fskip
        cmp.b   #' ',(a4)+
        bne.s   .fskip
        moveq   #0,d2
.fdig:  moveq   #0,d4
        move.b  (a4)+,d4
        sub.b   #'0',d4
        cmp.b   #9,d4
        bhi.s   .fdigs
        mulu.w  #10,d2
        add.w   d4,d2
        bra.s   .fdig
.fdigs: bsr     cell_at
        cmp.b   #'G',d5
        beq.s   .fgr
        cmp.w   #$7F,d2
        bhi.s   .fskip
        move.w  d2,d4
        and.w   #FMT_MASK,d4
        cmp.w   #FMTS,d4
        bhs.s   .fskip
        move.b  d2,CE_FMT(a2)
        bra.s   .fskip
.fgr:   cmp.w   #GROUNDS,d2
        bhs.s   .fskip
        move.b  d2,CE_GROUND(a2)
.fskip: move.l  (sp)+,a0
        bra     .line
.frz:   cmp.b   #' ',1(a4)
        bne     .line
        addq.l  #2,a4
        moveq   #0,d2
.rdig:  moveq   #0,d4
        move.b  (a4)+,d4
        sub.b   #'0',d4
        cmp.b   #9,d4
        bhi.s   .rdigs
        mulu.w  #10,d2
        add.w   d4,d2
        bra.s   .rdig
.rdigs: cmp.w   #40,d2                          ; (no more than a window shows)
        bhi     .line
        move.w  d2,frz
        move.w  d2,trow
        bra     .line
.wid:   cmp.b   #'W',(a4)                       ; W C 14: a column's width
        bne.s   .cell
        cmp.b   #' ',1(a4)
        bne.s   .cell
        moveq   #0,d0
        move.b  2(a4),d0
        sub.b   #'A',d0
        cmp.b   #NCOLS-1,d0
        bhi     .line
        lea     3(a4),a4
        movem.l d0/a0,-(sp)
        bsr     skip_sp
        bsr     read_number
        fmove.l fp0,d1
        movem.l (sp)+,d0/a0
        cmp.l   #MIN_W,d1
        blt     .line
        cmp.l   #MAX_W,d1
        bgt     .line
        lea     widths,a1
        move.b  d1,(a1,d0.w)
        bra     .line
.cell:  move.l  a0,-(sp)                        ; B3, a tab, what is in it
        bsr     scan_ref
        bne.s   .skip
        cmp.b   #9,(a4)
        bne.s   .skip
        cmp.l   #NROWS,d1
        bhs.s   .skip
        lea     1(a4),a0
        bsr     set_cell
.skip:  move.l  (sp)+,a0
        bra     .line
.done:  rts

; The line at A0 into line_buf (its CR left out, cut at LINE_MAX), A0 after its line's end → Z set
; if there was none (the end)
next_line:
        tst.b   (a0)
        beq.s   .end
        movem.l d0/a1-a2,-(sp)
        lea     line_buf,a1
        lea     line_buf+LINE_MAX-1,a2
.each:  move.b  (a0),d0
        beq.s   .ended
        addq.l  #1,a0
        cmp.b   #10,d0
        beq.s   .ended
        cmp.b   #13,d0
        beq.s   .each
        cmp.l   a2,a1
        bhs.s   .each
        move.b  d0,(a1)+
        bra.s   .each
.ended: clr.b   (a1)
        movem.l (sp)+,d0/a1-a2
        moveq   #1,d0                           ; (Z clear)
        rts
.end:   moveq   #0,d0
        rts

; A CSV at A0 (ending with 0): its separator a comma, a semicolon or a tab, whichever its first line
; has most of (outside quotes); a field in quotes may have the separator, "" for a quote, and line
; ends (spaces here). With semicolons a number may have a decimal comma (1,5).
read_csv:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a1                           ; the separator
        moveq   #0,d2                           ; commas
        moveq   #0,d3                           ; semicolons
        moveq   #0,d4                           ; tabs
        moveq   #0,d5                           ; in quotes
.count: move.b  (a1)+,d0
        beq.s   .counted
        cmp.b   #10,d0
        beq.s   .counted
        cmp.b   #'"',d0
        bne.s   .cq
        eor.b   #1,d5
        bra.s   .count
.cq:    tst.b   d5
        bne.s   .count
        cmp.b   #',',d0
        bne.s   .c1
        addq.l  #1,d2
.c1:    cmp.b   #';',d0
        bne.s   .c2
        addq.l  #1,d3
.c2:    cmp.b   #9,d0
        bne.s   .count
        addq.l  #1,d4
        bra.s   .count
.counted:
        moveq   #',',d7
        cmp.l   d2,d3
        bls.s   .ntab
        moveq   #';',d7
        move.l  d3,d2
.ntab:  cmp.l   d2,d4
        bls.s   .sep
        moveq   #9,d7
.sep:   move.b  d7,csv_sep
        moveq   #0,d5                           ; D5 the column, D6 the row
        moveq   #0,d6
.field: tst.b   (a0)
        beq     .done
        lea     line_buf,a1
        lea     line_buf+TEXT_MAX-1,a2
        cmp.b   #'"',(a0)
        bne.s   .bare
        addq.l  #1,a0                           ; in quotes
.quoted:
        move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #'"',d0
        bne.s   .qput
        cmp.b   #'"',(a0)
        bne.s   .qend
        addq.l  #1,a0                           ; "": a quote
.qput:  cmp.b   #10,d0
        beq.s   .qsp
        cmp.b   #13,d0
        bne.s   .qc
.qsp:   moveq   #' ',d0
.qc:    cmp.l   a2,a1
        bhs.s   .quoted
        move.b  d0,(a1)+
        bra.s   .quoted
.qend:  move.b  (a0),d0                         ; (to its separator, the rest left out)
        beq.s   .end
        cmp.b   d7,d0
        beq.s   .end
        cmp.b   #10,d0
        beq.s   .end
        addq.l  #1,a0
        bra.s   .qend
.bare:  move.b  (a0),d0
        beq.s   .end
        cmp.b   d7,d0
        beq.s   .end
        cmp.b   #10,d0
        beq.s   .end
        addq.l  #1,a0
        cmp.b   #13,d0
        beq.s   .bare
        cmp.l   a2,a1
        bhs.s   .bare
        move.b  d0,(a1)+
        bra.s   .bare
.end:   clr.b   (a1)
        bsr     cut_utf8
        cmp.w   #NCOLS,d5
        bhs.s   .next
        cmp.w   #NROWS,d6
        bhs.s   .next
        cmp.b   #';',d7                         ; 1,5 with semicolons: 1.5
        bne.s   .put
        bsr     decimal_comma
.put:   move.l  a0,-(sp)
        lea     line_buf,a0
        move.l  d5,d0
        move.l  d6,d1
        bsr     set_cell
        move.l  (sp)+,a0
.next:  move.b  (a0),d0
        beq.s   .done
        addq.l  #1,a0
        cmp.b   d7,d0
        bne.s   .row
        addq.l  #1,d5
        bra     .field
.row:   moveq   #0,d5                           ; a line's end
        addq.l  #1,d6
        bra     .field
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; line_buf: a number with a decimal comma (1,5 or -12,25) has a point instead
decimal_comma:
        movem.l d0-d1/a0-a1,-(sp)
        lea     line_buf,a0
        sub.l   a1,a1                           ; the comma
        moveq   #0,d1                           ; digits
        cmp.b   #'-',(a0)
        bne.s   .each
        addq.l  #1,a0
.each:  move.b  (a0)+,d0
        beq.s   .end
        cmp.b   #',',d0
        bne.s   .digit
        cmp.l   #0,a1
        bne.s   .not
        lea     -1(a0),a1
        bra.s   .each
.digit: sub.b   #'0',d0
        cmp.b   #9,d0
        bhi.s   .not
        addq.l  #1,d1
        bra.s   .each
.end:   cmp.l   #0,a1
        beq.s   .not
        tst.l   d1
        beq.s   .not
        move.b  #'.',(a1)
.not:   movem.l (sp)+,d0-d1/a0-a1
        rts

; The cells saved as keep names it: an .n68c with its formulas and widths, any other name as CSV
; (the values as they are shown) → Z set if they were (a beep and a message if not)
save_doc:
        movem.l d1-d7/a0-a4,-(sp)
        lea     keep,a0
        bsr     is_n68c
        bne.s   .csv
        bsr     make_n68c                       ; → D7 its bytes in fbuf
        clr.l   msg
        bra.s   .write
.csv:   bsr     make_csv
        move.l  #txt_csv,msg
.write: lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  d7,d2
        rom     ROM_WRITE
        move.l  d0,d4
        move.l  d3,d1
        rom     ROM_CLOSE
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   d7,d4
        bne.s   .fail
        clr.w   modified
        tst.l   msg
        bne.s   .saved
        move.l  #txt_saved,msg
.saved: bsr     make_title
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; An .n68c in fbuf → D7 its bytes
make_n68c:
        move.l  fbuf,a1
        lea     txt_head,a0
        bsr     append
        lea     widths,a2                       ; W C 14
        moveq   #0,d0
.width: moveq   #0,d1
        move.b  (a2,d0.w),d1
        cmp.b   #DEF_W,d1
        beq.s   .wnext
        move.b  #'W',(a1)+
        move.b  #' ',(a1)+
        move.b  d0,(a1)
        add.b   #'A',(a1)+
        move.b  #' ',(a1)+
        movem.l d0,-(sp)
        move.l  d1,d0
        bsr     number
        movem.l (sp)+,d0
        move.b  #10,(a1)+
.wnext: addq.w  #1,d0
        cmp.w   #NCOLS,d0
        blo.s   .width
        tst.w   frz                             ; R 2: the rows frozen at the top
        beq.s   .nofrz
        move.b  #'R',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  frz,d0
        bsr     number
        move.b  #10,(a1)+
.nofrz:
        move.l  fbuf,a3                         ; (no further than its room)
        add.l   #FILE_MAX-200,a3
        moveq   #0,d6                           ; each cell with something in it: B3, a tab, it
.row:   moveq   #0,d5
.col:   cmp.l   a3,a1
        bhs     .full
        move.l  d5,d0
        move.l  d6,d1
        bsr     cell_at
        tst.b   CE_KIND(a2)                     ; (an empty one may have a format or a ground)
        beq.s   .style
        bsr     ref_name
        move.b  #9,(a1)+
        lea     CE_TEXT(a2),a0
        bsr     append
        move.b  #10,(a1)+
.style: tst.b   CE_FMT(a2)                      ; F B3 2: its format (and bold, its colour)
        beq.s   .gr
        move.b  #'F',(a1)+
        move.b  #' ',(a1)+
        move.l  d5,d0
        move.l  d6,d1
        bsr     ref_name
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.b  CE_FMT(a2),d0
        bsr     number
        move.b  #10,(a1)+
.gr:    tst.b   CE_GROUND(a2)                   ; G B3 1: its ground
        beq.s   .on
        move.b  #'G',(a1)+
        move.b  #' ',(a1)+
        move.l  d5,d0
        move.l  d6,d1
        bsr     ref_name
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.b  CE_GROUND(a2),d0
        bsr     number
        move.b  #10,(a1)+
.on:    addq.w  #1,d5
        cmp.w   #NCOLS,d5
        blo.s   .col
        addq.w  #1,d6
        cmp.w   #NROWS,d6
        blo     .row
.full:  move.l  a1,d7
        sub.l   fbuf,d7
        rts

; A CSV in fbuf (commas; the values as they are shown, a number with all its digits; a text in
; quotes if it has a comma, a quote or a line's end) → D7 its bytes
make_csv:
        move.l  fbuf,a1
        move.l  fbuf,a3                         ; (no further than its room)
        add.l   #FILE_MAX-200,a3
        bsr     used_extent                     ; → D0 the last row, D1 the last column
        move.l  d0,d4
        bmi.s   .end
        move.l  d1,d3
        moveq   #0,d6
.row:   moveq   #0,d5
.col:   cmp.l   a3,a1
        bhs.s   .end
        move.l  d5,d0
        move.l  d6,d1
        bsr     cell_at
        bsr     csv_field
        cmp.l   d3,d5
        beq.s   .eol
        move.b  #',',(a1)+
        addq.l  #1,d5
        bra.s   .col
.eol:   move.b  #10,(a1)+
        addq.l  #1,d6
        cmp.l   d4,d6
        bls.s   .row
.end:   move.l  a1,d7
        sub.l   fbuf,d7
        rts

; The cell A2 as a CSV field after A1
csv_field:
        move.b  CE_KIND(a2),d0
        beq.s   .done
        cmp.b   #K_TEXT,d0
        beq.s   .text
        cmp.b   #K_FORMULA,d0
        bne.s   .number
        moveq   #0,d0
        move.b  CE_ERR(a2),d0
        beq.s   .fok
        subq.w  #1,d0
        lsl.w   #2,d0
        lea     err_texts,a0
        move.l  (a0,d0.w),a0
        bra     append
.fok:   tst.b   CE_ISTEXT(a2)                   ; a formula's text: as a text
        beq.s   .number
        bsr     result_text
        bra.s   .ttx
.number:
        fmove.d CE_VALUE(a2),fp0
        movem.l d6,-(sp)
        moveq   #15,d6
        bsr     format
        movem.l (sp)+,d6
        rts
.text:  lea     CE_TEXT(a2),a0
        cmp.b   #$27,(a0)
        bne.s   .ttx
        addq.l  #1,a0
.ttx:     move.l  a0,a4                           ; quotes needed?
.need:  move.b  (a4)+,d0
        beq.s   .plain
        cmp.b   #',',d0
        beq.s   .quote
        cmp.b   #'"',d0
        bne.s   .need
.quote: move.b  #'"',(a1)+
.qqx:     move.b  (a0)+,d0
        beq.s   .qend
        move.b  d0,(a1)+
        cmp.b   #'"',d0
        bne.s   .qqx
        move.b  d0,(a1)+
        bra.s   .qqx
.qend:  move.b  #'"',(a1)+
.done:  rts
.plain: bra     append

; Its title: its file's name, a star after it when it has changes
make_title:
        movem.l d0/a0-a1,-(sp)
        lea     keep,a0
        move.l  a0,a1
.find:  move.b  (a0)+,d0
        beq.s   .found
        cmp.b   #'/',d0
        bne.s   .find
        move.l  a0,a1
        bra.s   .find
.found: tst.b   (a1)
        bne.s   .named
        lea     txt_calc,a1
.named: move.l  a1,a0
        lea     title,a1
        bsr     copy
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
.done:  movem.l (sp)+,d0/a0-a1
        rts

; ── Printed ──────────────────────────────────────────────────────────────────

; The cells used on the printer, as wide as the screen has them (the columns that fit on the paper),
; numbers at their right; a few lines over each page, its number under it, and fed out
print_doc:
        bsr     commit_editing
        bsr     used_extent
        move.l  d0,d7                           ; D7 the last row
        bmi     beep_none
        movem.l d0-d2/a1,-(sp)                  ; Print's sheet first (ROM_PRINTASK: the printer, the pages, the copies)
        moveq   #0,d1
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        movem.l (sp)+,d0-d2/a1                  ; (the flags as they are)
        bne.s   .pask
        jmp     none                            ; (Cancel)
.pask:
        move.l  d1,d6                           ; D6 the last column printed: as many as fit
        lea     widths,a0
        moveq   #0,d0
        moveq   #0,d2
.fit:   moveq   #0,d1
        move.b  (a0,d0.w),d1
        add.l   d1,d2
        addq.l  #1,d2
        cmp.l   #PRN_WIDTH+1,d2
        bhi.s   .cut
        addq.l  #1,d0
        cmp.l   d6,d0
        bls.s   .fit
        bra.s   .fits
.cut:   subq.l  #1,d0
        bmi     beep_none
        move.l  d0,d6
        move.l  #txt_cut,msg
.fits:  move.l  d6,print_cols
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d5                           ; the row
        clr.w   prn_page
.page:  addq.w  #1,prn_page
        moveq   #PRN_TOP-1,d1
.over:  lea     prn_crlf,a0
        bsr     prn_str
        dbf     d1,.over
        moveq   #0,d4                           ; its rows
        cmp.w   #1,prn_page                     ; after the first page: the rows frozen at the top first
        beq.s   .line
        move.w  frz,d0
        cmp.w   #PAGE_LINES/2,d0                ; (not if they would be most of it)
        bhs.s   .line
        moveq   #0,d0
.frozen:
        cmp.w   frz,d0
        bhs.s   .line
        bsr     prn_row
        addq.w  #1,d4
        addq.l  #1,d0
        bra.s   .frozen
.line:  cmp.l   d7,d5
        bhi.s   .foot
        cmp.w   #PAGE_LINES,d4
        bhs.s   .foot
        move.l  d5,d0
        bsr     prn_row
        addq.l  #1,d5
        addq.w  #1,d4
        bra.s   .line
.foot:  lea     prn_crlf,a0                     ; its number, in the middle under it
        bsr     prn_str
        bsr     prn_str
        lea     prn_buf,a1
        moveq   #PRN_MARGIN+(PRN_WIDTH/2)-3,d0
.pad:   move.b  #' ',(a1)+
        dbf     d0,.pad
        move.b  #'-',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  prn_page,d0
        bsr     number
        move.b  #' ',(a1)+
        move.b  #'-',(a1)+
        move.b  #12,(a1)+                       ; (fed out)
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        cmp.l   d7,d5
        bls     .page
print_end:
        lea     keep,a0                         ; printed under its name
        move.l  a0,a2
.last:  tst.b   (a0)
        beq.s   .name
        cmp.b   #'/',(a0)+
        bne.s   .last
        move.l  a0,a2
        bra.s   .last
.name:  tst.b   (a2)
        bne.s   .named
        lea     txt_untitled,a2
.named: move.l  a2,HOST+HOST_ARG0
        move.l  #prn_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        move.l  HOST+HOST_RESULT,d0
        bmi.s   .none
        lea     prn_path,a0                     ; its .prn beside the PDF: opened, in the Printer
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        lea     prn_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts
.none:  move.l  #txt_noprinter,msg
        bra     redraw_only

; Row D0 to the printer: the margin, each column printed as wide as it is (a number at its right, a
; text at its left, cut at its width), a space between them
prn_row:
        movem.l d0-d7/a0-a3,-(sp)
        move.l  d0,d7
        lea     prn_buf,a1
        moveq   #PRN_MARGIN-1,d1
.margin:
        move.b  #' ',(a1)+
        dbf     d1,.margin
        moveq   #0,d6                           ; the column
.col:   cmp.l   print_cols,d6
        bhi     .done
        lea     widths,a0
        moveq   #0,d5
        move.b  (a0,d6.w),d5                    ; D5 its letters
        move.l  d6,d0
        move.l  d7,d1
        bsr     cell_at
        move.b  CE_FMT(a2),prn_bold             ; (bold: ESC E before it, ESC F after)
        and.b   #FMT_BOLD,prn_bold
        move.l  d5,d0
        movem.l a1,-(sp)
        bsr     cell_shown                      ; → A0, D0 its side
        movem.l (sp)+,a1
        move.l  d0,d4
        bsr     letters                         ; → D0
        move.l  d0,d3
        cmp.l   d5,d3                           ; (no wider than its column)
        bls.s   .wwx
        move.l  d5,d3
.wwx:     move.l  d5,d2                           ; the spaces before it (at the right) or after it
        sub.l   d3,d2
        tst.l   d4
        beq.s   .text
        bra.s   .pn
.pad:   move.b  #' ',(a1)+
.pn:    subq.l  #1,d2
        bpl.s   .pad
        moveq   #0,d2
.text:  tst.b   prn_bold
        beq.s   .tx0
        move.b  #27,(a1)+
        move.b  #'E',(a1)+
.tx0:   move.l  d3,d1                           ; its letters (UTF-8: each with its bytes)
        bra.s   .ln
.letter:
        move.b  (a0)+,(a1)+
.more:  move.b  (a0),d0
        and.b   #$C0,d0
        cmp.b   #$80,d0
        bne.s   .ln
        move.b  (a0)+,(a1)+
        bra.s   .more
.ln:    subq.l  #1,d1
        bpl.s   .letter
        tst.b   prn_bold
        beq.s   .an
        move.b  #27,(a1)+
        move.b  #'F',(a1)+
        bra.s   .an
.after: move.b  #' ',(a1)+
.an:    subq.l  #1,d2
        bpl.s   .after
        move.b  #' ',(a1)+                      ; between the columns
        addq.l  #1,d6
        bra     .col
.done:  move.b  #13,(a1)+
        move.b  #10,(a1)+
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        movem.l (sp)+,d0-d7/a0-a3
        rts

; The text A0 (ending with 0) to the printer
prn_str:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.len:   tst.b   (a1)+
        bne.s   .len
        sub.l   a0,a1
        subq.l  #1,a1
        move.l  a0,HOST+HOST_ARG0
        move.l  a1,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        movem.l (sp)+,d0/a0-a1
        rts

; ── Small things ─────────────────────────────────────────────────────────────

; Z set if the texts A0 and A1 are the same
same_text:
        movem.l d0/a0-a1,-(sp)
.cmp:   move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .cmp
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The text A0 into A1, PATH bytes at most: A1 left at its end (its 0)
copy:   move.l  d0,-(sp)
        move.l  #PATH-2,d0
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        tst.b   -1(a1)
        bne.s   .done
        subq.l  #1,a1
.done:  move.l  (sp)+,d0
        rts

; The text A0 after A1: A1 left at its end
append: move.b  (a0)+,(a1)+
        bne.s   append
        subq.l  #1,a1
        rts

; The number D0 after A1
number: movem.l d0-d1/a0,-(sp)
        lea     num_buf+10,a0
        clr.b   (a0)
.digit: divul.l #10,d1:d0
        add.b   #'0',d1
        move.b  d1,-(a0)
        tst.l   d0
        bne.s   .digit
        bsr.s   append
        movem.l (sp)+,d0-d1/a0
        rts

; A beep, and nothing more to do
beep_none:
        bsr     beep
        bra     redraw_only

; A short sound: something cannot be done
beep:   movem.l d0/a0,-(sp)
        lea     AUD+(31*AUD_VOICE),a0
        move.l  #CMD_CUT,AUD_CMD(a0)
        move.l  #WAVE_TRIANGLE,AUD_WAVE(a0)
        clr.l   AUD_OSC2(a0)
        clr.l   AUD_FILTER(a0)
        move.l  #64<<16,AUD_PITCH(a0)
        move.l  #30<<16,AUD_VOLUME(a0)
        clr.l   AUD_ATTACK(a0)
        move.l  #180<<16,AUD_DECAY(a0)
        clr.l   AUD_SUSTAIN(a0)
        move.l  #60<<16,AUD_RELEASE(a0)
        move.l  #CMD_KEYON,AUD_CMD(a0)
        movem.l (sp)+,d0/a0
        rts

; Open and Save As: the file sheet
        include "../files.s"

        data

menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    0
        dc.l    0
        dc.w    M_CHART
        dc.l    txt_m_chart
        dc.w    MENU_MORE                       ; Cells: beside it in the bar
        dc.l    txt_mt_cells
        dc.w    M_FILLDOWN
        dc.l    txt_m_filldown
        dc.w    M_FILLRIGHT
        dc.l    txt_m_fillright
        dc.w    M_SUM
        dc.l    txt_m_sum
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    0
        dc.l    0
        dc.w    M_FIND
        dc.l    txt_m_find
        dc.w    MENU_MORE                       ; Sheet
        dc.l    txt_mt_sheet
        dc.w    M_INSROWS
        dc.l    txt_m_insrows
        dc.w    M_DELROWS
        dc.l    txt_m_delrows
        dc.w    M_INSCOLS
        dc.l    txt_m_inscols
        dc.w    M_DELCOLS
        dc.l    txt_m_delcols
        dc.w    0
        dc.l    0
        dc.w    M_WIDER
        dc.l    txt_m_wider
        dc.w    M_NARROWER
        dc.l    txt_m_narrower
        dc.w    0
        dc.l    0
        dc.w    M_SORTUP
        dc.l    txt_m_sortup
        dc.w    M_SORTDOWN
        dc.l    txt_m_sortdown
        dc.w    0
        dc.l    0
mi_freeze:
        dc.w    M_FREEZE
        dc.l    txt_m_freeze
        dc.w    MENU_MORE                       ; Format
        dc.l    txt_mt_format
        dc.w    MENU_SUB
        dc.l    sub_formats
        dc.w    0
        dc.l    0
mi_bold:
        dc.w    M_BOLD
        dc.l    txt_m_bold
        dc.w    MENU_SUB
        dc.l    sub_inks
        dc.w    MENU_SUB
        dc.l    sub_grounds
        dc.w    -1

; The formats and the colours, the cursor's cell's ticked (ticks)
sub_formats:
        dc.l    txt_m_formats
mi_formats:
        dc.w    M_FMT0
        dc.l    txt_mf0
        dc.w    M_FMT0+1
        dc.l    txt_mf1
        dc.w    M_FMT0+2
        dc.l    txt_mf2
        dc.w    M_FMT0+3
        dc.l    txt_mf3
        dc.w    M_FMT0+4
        dc.l    txt_mf4
        dc.w    M_FMT0+5
        dc.l    txt_mf5
        dc.w    M_FMT0+6
        dc.l    txt_mf6
        dc.w    0
        dc.l    0
        dc.w    M_FORMAT
        dc.l    txt_m_format
        dc.w    -1
sub_inks:
        dc.l    txt_m_inks
mi_inks:
        dc.w    M_INK0
        dc.l    txt_mi0
        dc.w    M_INK0+1
        dc.l    txt_mi1
        dc.w    M_INK0+2
        dc.l    txt_mi2
        dc.w    M_INK0+3
        dc.l    txt_mi3
        dc.w    M_INK0+4
        dc.l    txt_mi4
        dc.w    M_INK0+5
        dc.l    txt_mi5
        dc.w    M_INK0+6
        dc.l    txt_mi6
        dc.w    0
        dc.l    0
        dc.w    M_INK
        dc.l    txt_m_ink
        dc.w    -1
sub_grounds:
        dc.l    txt_m_grounds
mi_grounds:
        dc.w    M_GROUND0
        dc.l    txt_mg0
        dc.w    M_GROUND0+1
        dc.l    txt_mg1
        dc.w    M_GROUND0+2
        dc.l    txt_mg2
        dc.w    M_GROUND0+3
        dc.l    txt_mg3
        dc.w    M_GROUND0+4
        dc.l    txt_mg4
        dc.w    M_GROUND0+5
        dc.l    txt_mg5
        dc.w    M_GROUND0+6
        dc.l    txt_mg6
        dc.w    0
        dc.l    0
        dc.w    M_GROUND
        dc.l    txt_m_ground
        dc.w    -1

; Its menu at the pointer (APP_POPUP)
popup:  dc.w    M_CUT
        dc.l    txt_m_cut
        dc.w    M_COPY
        dc.l    txt_m_copy
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    M_CLEAR
        dc.l    txt_m_clear
        dc.w    0
        dc.l    0
        dc.w    M_FILLDOWN
        dc.l    txt_m_filldown
        dc.w    M_FILLRIGHT
        dc.l    txt_m_fillright
        dc.w    M_SUM
        dc.l    txt_m_sum
        dc.w    0
        dc.l    0
        dc.w    M_INSROWS
        dc.l    txt_m_insrows
        dc.w    M_DELROWS
        dc.l    txt_m_delrows
        dc.w    M_INSCOLS
        dc.l    txt_m_inscols
        dc.w    M_DELCOLS
        dc.l    txt_m_delcols
        dc.w    0
        dc.l    0
        dc.w    M_CHART
        dc.l    txt_m_chart
        dc.w    -1

err_texts:
        dc.l    txt_e_err,txt_e_div,txt_e_ref,txt_e_circ,txt_e_value,txt_e_num,txt_e_err
err_means:
        dc.l    txt_m_err,txt_m_div,txt_m_ref,txt_m_circ,txt_m_value,txt_m_num,txt_m_err

txt_menu:       dc.b    "Calc",0
txt_mt_cells:   dc.b    "Cells",0
txt_mt_sheet:   dc.b    "Sheet",0
txt_mt_format:  dc.b    "Format",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_print:    dc.b    "Print",9,"Cmd+P",0
txt_m_filldown: dc.b    "Fill Down",9,"Cmd+D",0
txt_m_fillright:
                dc.b    "Fill Right",9,"Cmd+R",0
txt_m_sum:      dc.b    "AutoSum",9,"Cmd+T",0
txt_m_clear:    dc.b    "Clear",9,"Delete",0
txt_m_find:     dc.b    "Find and Replace...",9,"Cmd+F",0
txt_find:       dc.b    "Find",0
txt_next:       dc.b    "Next",0
txt_replace:    dc.b    "Replace",0
txt_all:        dc.b    "All",0
txt_changed:    dc.b    " changed",0
txt_toolong:    dc.b    " too long",0
txt_noroom:     dc.b    "Too long for the cell",0
txt_notfound:   dc.b    "Not found",0
txt_m_insrows:  dc.b    "Insert Rows",9,"Cmd+=",0
txt_m_delrows:  dc.b    "Delete Rows",9,"Cmd+-",0
txt_m_inscols:  dc.b    "Insert Columns",0
txt_m_sortup:   dc.b    "Sort Ascending",0
txt_m_sortdown: dc.b    "Sort Descending",0
txt_m_formats:  dc.b    "Number Format",0
txt_mf0:        dc.b    "General",0
txt_mf1:        dc.b    "0.00",0
txt_mf2:        dc.b    "1 234",0
txt_mf3:        dc.b    "1 234.00",0
txt_mf4:        dc.b    "12.5 %",0
txt_mf5:        dc.b    "1 234.00 kr",0
txt_mf6:        dc.b    "2026-12-26",0
txt_m_format:   dc.b    "Next Format",9,"Cmd+1",0
txt_m_bold:     dc.b    "Bold",9,"Cmd+B",0
txt_m_inks:     dc.b    "Text Colour",0
txt_mi0:        dc.b    "Black",0
txt_mi1:        dc.b    "Red",0
txt_mi2:        dc.b    "Orange",0
txt_mi3:        dc.b    "Green",0
txt_mi4:        dc.b    "Blue",0
txt_mi5:        dc.b    "Purple",0
txt_mi6:        dc.b    "Grey",0
txt_m_ink:      dc.b    "Next Colour",9,"Cmd+K",0
txt_m_grounds:  dc.b    "Cell Colour",0
txt_mg0:        dc.b    "None",0
txt_mg1:        dc.b    "Yellow",0
txt_mg2:        dc.b    "Green",0
txt_mg3:        dc.b    "Blue",0
txt_mg4:        dc.b    "Pink",0
txt_mg5:        dc.b    "Grey",0
txt_mg6:        dc.b    "Orange",0
txt_m_ground:   dc.b    "Next Colour",9,"Shift+Cmd+K",0
txt_m_freeze:   dc.b    "Freeze Rows Above",0
txt_frozen:     dc.b    "The rows above stay at the top",0
txt_unfrozen:   dc.b    "No rows stay at the top",0
txt_bold:       dc.b    "Bold",0
txt_notbold:    dc.b    "Not bold",0
ch_cols:        dc.b    76+(3*5)+4,76+(4*30),76+(1*30)+(4*5)+1,76+(5*30)+(3*5),76+(3*30)+5+4,76+(3*5)+2
txt_m_chart:    dc.b    "Chart",9,"Cmd+G",0
txt_chart:      dc.b    "Chart",0
txt_chcopy:     dc.b    "Copy",0
txt_chcopied:   dc.b    "The chart is copied: Paste puts it on a page in Folio.",0
txt_chnotcopied:
                dc.b    "The chart could not be copied.",0
txt_scrap:      dc.b    "/system/scrap.n68i",0
        even
scrap_head:     dc.l    "N68I"                  ; the scrap's picture: a byte a pixel, NovaOS's colours
                dc.w    1,IMGF_INDEXED,PC_W,PC_H,1,0,0,0
                dc.l    32,PC_W*PC_H,PC_W*PC_H
txt_bars:       dc.b    "Bars",0
txt_lines:      dc.b    "Lines",0
txt_pie:        dc.b    "Pie",0
txt_close:      dc.b    "Close",0
txt_print:      dc.b    "Print",0
txt_series:     dc.b    "Series ",0
txt_nochart:    dc.b    "Choose the cells to chart: a column of numbers or more, their names at the left and on top",0
        even
ink_cols:       dc.b    C_BLACK,76+(4*30),76+(5*30)+(3*5),76+(3*5)+1,76+(2*5)+3,76+(3*30)+5+3,76+(2*30)+(2*5)+2
ground_cols:    dc.b    0,254,224,220,249,219,248
txt_i0:         dc.b    "Text colour: black",0
txt_i1:         dc.b    "Text colour: red",0
txt_i2:         dc.b    "Text colour: orange",0
txt_i3:         dc.b    "Text colour: green",0
txt_i4:         dc.b    "Text colour: blue",0
txt_i5:         dc.b    "Text colour: purple",0
txt_i6:         dc.b    "Text colour: grey",0
txt_g0:         dc.b    "Cell colour: none",0
txt_g1:         dc.b    "Cell colour: yellow",0
txt_g2:         dc.b    "Cell colour: green",0
txt_g3:         dc.b    "Cell colour: blue",0
txt_g4:         dc.b    "Cell colour: pink",0
txt_g5:         dc.b    "Cell colour: grey",0
txt_g6:         dc.b    "Cell colour: orange",0
        even
ink_names:      dc.l    txt_i0,txt_i1,txt_i2,txt_i3,txt_i4,txt_i5,txt_i6
ground_names:   dc.l    txt_g0,txt_g1,txt_g2,txt_g3,txt_g4,txt_g5,txt_g6
        even
fmt_names:      dc.l    txt_f0,txt_f1,txt_f2,txt_f3,txt_f4,txt_f5,txt_f6
txt_f0:         dc.b    "Number format: General",0
txt_f1:         dc.b    "Number format: 0.00",0
txt_f2:         dc.b    "Number format: 1 234",0
txt_f3:         dc.b    "Number format: 1 234.00",0
txt_f4:         dc.b    "Number format: 12.5 %",0
txt_f5:         dc.b    "Number format: 1 234.00 kr",0
txt_f6:         dc.b    "Number format: a date, 2026-12-26",0
fmt_table:      dc.b    0,0,0,0                 ; each: decimals, thousands apart, ×100 with %, kr after (6: a date)
                dc.b    2,0,0,0
                dc.b    0,1,0,0
                dc.b    2,1,0,0
                dc.b    1,0,1,0
                dc.b    2,1,0,1
                dc.b    0,0,0,0                 ; (6: a date, not from here)
fmt_mine:       dc.b    0,0,0,0                 ; 7: TEXT's, as its format says
        even
txt_m_delcols:  dc.b    "Delete Columns",0
txt_notempty:   dc.b    "The last rows or columns are not empty",0
txt_m_wider:    dc.b    "Wider Column",9,"Cmd+]",0
txt_m_narrower: dc.b    "Narrower Column",9,"Cmd+[",0
txt_m_cut:      dc.b    "Cut",9,"Cmd+X",0
txt_m_copy:     dc.b    "Copy",9,"Cmd+C",0
txt_m_paste:    dc.b    "Paste",9,"Cmd+V",0
txt_e_err:      dc.b    "#ERR",0
txt_e_div:      dc.b    "#DIV/0",0
txt_e_ref:      dc.b    "#REF",0
txt_e_circ:     dc.b    "#CIRC",0
txt_e_value:    dc.b    "#VALUE",0
txt_e_num:      dc.b    "#NUM",0
txt_m_err:      dc.b    "#ERR: not a formula Calc knows",0
txt_m_div:      dc.b    "#DIV/0: divided by 0, or the average of nothing",0
txt_m_ref:      dc.b    "#REF: a cell that is not on the sheet",0
txt_m_circ:     dc.b    "#CIRC: it needs itself, through its cells",0
txt_m_value:    dc.b    "#VALUE: a text where a number must be",0
txt_m_num:      dc.b    "#NUM: no such number (too large, or the root of one below 0)",0
txt_refword:    dc.b    "#REF",0
txt_nothing:    dc.b    0
txt_count:      dc.b    "Count ",0
txt_sum:        dc.b    "   Sum ",0
txt_average:    dc.b    "   Average ",0
txt_sumof:      dc.b    "=SUM(",0
txt_head:       dc.b    "N68C 1",10,0
txt_calc:       dc.b    "Calc",0
txt_star:       dc.b    " *",0
txt_untitled:   dc.b    "untitled.n68c",0
txt_untitled_path:
                dc.b    "/untitled.n68c",0
txt_newname:    dc.b    "/untitled",0
txt_dotn68c:    dc.b    ".n68c",0
txt_t_open:     dc.b    "Open a Sheet",0
txt_t_saveas:   dc.b    "Save the Sheet As",0
txt_saved:      dc.b    "Saved",0
txt_csv:        dc.b    "Saved as CSV: the values as they are shown (no formulas or widths)",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_notread:    dc.b    "Could not be read",0
txt_savefirst:  dc.b    "Save this one first, or open it in a new window",0
txt_cut:        dc.b    "Only the columns that fit on the paper were printed",0
txt_noprinter:  dc.b    "No printer here",0
txt_ask:        dc.b    "Save the changes before it closes?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
fnames:         dc.b    "SUM",0,"AVERAGE",0,"AVG",0,"MIN",0,"MAX",0,"COUNT",0
                dc.b    "IF",0,"ABS",0,"INT",0,"ROUND",0,"SQRT",0
                dc.b    "MOD",0,"PI",0,"RAND",0,"RANDBETWEEN",0,"TODAY",0,"DATE",0,"YEAR",0,"MONTH",0
                dc.b    "DAY",0,"WEEKDAY",0,"ROUNDUP",0,"ROUNDDOWN",0
                dc.b    "LEN",0,"LEFT",0,"RIGHT",0,"MID",0,"UPPER",0,"LOWER",0,"TRIM",0,"FIND",0,"VALUE",0,"TEXT",0,0
        even
prn_reset:      dc.b    27,"@",0
prn_ff:         dc.b    12,0
bayer8:         dc.b    0,32,8,40,2,34,10,42,48,16,56,24,50,18,58,26,12,44,4,36,14,46,6,38,60,28,52,20,62,30,54,22
                dc.b    3,35,11,43,1,33,9,41,51,19,59,27,49,17,57,25,15,47,7,39,13,45,5,37,63,31,55,23,61,29,53,21
prn_crlf:       dc.b    13,10,0
exts:           dc.b    "n68c",0,0
save_kinds:     dc.b    ".n68c",0,".csv",0,0
open_kinds:     dc.b    ".n68c",0,".csv",0,".txt",0,0
        even
icon_pic:       incbin  "calc_icon.bin"

        bss

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
prn_path:   ds.b    264                         ; a printout's path
ch_print:   ds.w    1                           ; the chart being drawn for the paper
pc_keep:    ds.l    4                           ; the canvas before it
pc_dark:    ds.b    256                         ; each colour's darkness, 0–63
pcbuf:      ds.b    PC_W*PC_H                   ; the chart drawn for the paper
cells:      ds.l    1                           ; the cells (in room) …
fbuf:       ds.l    1                           ; … a file, as it is read or written …
clip:       ds.l    1                           ; … what is copied or pasted …
mine:       ds.l    1                           ; … and what Calc copied last
mine_len:   ds.l    1
msg:        ds.l    1
frames:     ds.l    1
t0:         ds.l    1
fcur:       ds.l    1                           ; the field's cursor (letters; −1 its end)
cs_colour:  ds.l    1
cs_style:   ds.l    1                           ; (its letters' look)
prn_bold:   ds.b    1
            even
prn_page:   ds.w    1                           ; the page being printed (1 the first)
        even
print_cols: ds.l    1
cur_c:      ds.w    1                           ; the cursor's cell
cur_r:      ds.w    1
anc_c:      ds.w    1                           ; where what is chosen starts (the cursor: one cell)
anc_r:      ds.w    1
sc0:        ds.w    1                           ; what is chosen, its corners
sr0:        ds.w    1
sc1:        ds.w    1
sr1:        ds.w    1
lcol:       ds.w    1                           ; the first column and row shown
trow:       ds.w    1
frz:        ds.w    1                           ; the rows frozen at the top (0 none)
copy_c:     ds.w    1                           ; where what Calc copied came from
copy_r:     ds.w    1
shifting:   ds.w    1                           ; (what is pasted is what Calc copied)
move_c:     ds.w    1                           ; … and how far its cells move
move_r:     ds.w    1
depth:      ds.w    1                           ; cells needing cells, as a formula is worked out
perr:       ds.w    1                           ; its first error
vtext:      ds.w    1                           ; the value worked out a text: at vptr, vlen bytes
vempty:     ds.w    1                           ; … an empty cell's
vptr:       ds.l    1
vlen:       ds.w    1
spool_at:   ds.l    1                           ; the pool's end
cmp_a:      ds.b    TEXT_MAX
cmp_b:      ds.b    TEXT_MAX
res_buf:    ds.b    RES_MAX
spool:      ds.b    SPOOL_MAX
editing:    ds.w    1
modified:   ds.w    1
asking:     ds.w    1
charting:   ds.w    1                           ; the chart's sheet open
ch_kind:    ds.w    1                           ; 0 bars, 1 lines
ch_names:   ds.w    1                           ; 1: the series' names over them
ch_labs:    ds.w    1                           ; 1: the places' names at their left
ch_c0:      ds.w    1                           ; the first series' column, the first place's row
ch_r0:      ds.w    1
ch_nser:    ds.w    1
ch_ncat:    ds.w    1
ch_bx:      ds.w    1                           ; its sheet
ch_by:      ds.w    1
ch_bw:      ds.w    1
ch_bh:      ds.w    1
ch_gw:      ds.w    1                           ; a place's width
ch_n:       ds.w    1                           ; a line's steps
ch_cx:      ds.w    1                           ; a pie's middle and radius
ch_cy:      ds.w    1
ch_r:       ds.w    1
        even
ch_px:      ds.l    1                           ; a line's last point
ch_py:      ds.l    1
ch_lo:      ds.l    2                           ; its numbers: the lowest, highest, a step (doubles)
ch_hi:      ds.l    2
ch_step:    ds.l    2
ch_lab:     ds.b    32
ch_line_buf: ds.b   48
        even
ch_sum:     ds.l    2                           ; a pie's: its sum, a whole turn, where each slice ends
ch_turn:    ds.l    2
ch_ends:    ds.l    2*CH_CAT
finding:    ds.w    1                           ; the find bar open; the keys go to a field: 1 Find, 2 Replace, 0 none
ffocus:     ds.w    1
fcurf:      ds.w    1                           ; … the cursors in them
fcurr:      ds.w    1
find_buf:   ds.b    FB_ROOM
repl_buf:   ds.b    FB_ROOM
repl_line:  ds.b    TEXT_MAX+2
repl_said:  ds.b    48
closing:    ds.w    1
dragging:   ds.w    1                           ; 1 cells, 2 the thumb, 3 a column's width
grab:       ds.w    1
rcol:       ds.w    1                           ; the column whose width is dragged
blink:      ds.w    1
infront:    ds.w    1
win_w:      ds.w    1
win_h:      ds.w    1
grid_y0:    ds.w    1
grid_y1:    ds.w    1
rows:       ds.w    1
area_w:     ds.w    1
csv_sep:    ds.b    1
            even
widths:     ds.b    NCOLS
            even
title:      ds.b    80
new_path:   ds.b    PATH
old_path:   ds.b    PATH
field:      ds.b    TEXT_MAX+2
name_buf:   ds.b    16
fname:      ds.b    16
num_buf:    ds.b    12
num_buf2:   ds.b    12
num_out:    ds.b    48
num_digits: ds.b    24
status_buf: ds.b    200
line_buf:   ds.b    LINE_MAX+4
shift_buf:  ds.b    TEXT_MAX+8
ubuf:       ds.l    1                           ; the steps undone (from the bottom) and to redo (from the top)
u_top:      ds.l    1
r_bot:      ds.l    1
rs_axis:    ds.w    1                           ; rows or columns put in or taken away: 0 columns, 1 rows
rs_at:      ds.w    1                           ; the first
rs_n:       ds.w    1                           ; how many
rs_del:     ds.w    1                           ; taken away
sort_desc:  ds.w    1                           ; sorted: from the largest
round_mode: ds.w    1                           ; ROUND 0, ROUNDUP 1, ROUNDDOWN 2
seed:       ds.l    1                           ; RAND's
time_buf:   ds.b    8                           ; the host's date: year.w, month, day, weekday
sort_key:   ds.w    1                           ; … by this column
sort_idx:   ds.w    NROWS                       ; … the rows in their new order
prn_buf:    ds.b    400
        even
room:                                           ; APP_MEMORY from here: the cells and the rest
