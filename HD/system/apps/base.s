; Base: a database, an app (see the manual's Apps), one of NovaOS's office: tables of rows and
; fields, kept in a file that any program reads and writes (system/db.s, which this app is built
; on: its routines and the file are described there).
;
; The tables are listed at the left (a click chooses one, a double-click renames it). The one chosen
; is the grid beside them: its fields' names across the top (a click chooses a field, a double-click
; renames it), a row a line. A click in a cell types there: Tab and Shift+Tab go to the cell after
; and before, Return and the arrows down and up, Esc leaves it; Return or Tab at the end of the
; last row starts a new one. A field is Text, a Number (sorted as numbers) or Yes/No (a box, ticked
; with a click or Space): chosen in the bar for the field chosen.
;
; The bar: New Table, New Field, New Row (Cmd+N), Delete Row, and the field's type. The menu has
; Rename and Delete for the table and the field too, and Sort A to Z and Z to A (the table's rows by
; the field chosen). The wheel scrolls the rows.
;
; A question is asked in the field at the foot (a click there, or Cmd+F; Return asks it), as in SQL:
; select Name, Born from People where Born > 1960 order by Name. Its answer is a table of its own,
; Result, which is shown (see db.s for all a question may say).
;
; Cmd+S saves, Shift+Cmd+S saves as, Cmd+O opens: a .base (a text, see db.s).
;
; Build:  rmac -p -m68040 -i../../../sdk -o base.app base.s

        include "nova68.i"

W               equ     600                     ; its contents' size, at first
H               equ     330
PATH            equ     192
BAR_H           equ     32
LIST_W          equ     120
HEAD_H          equ     18
ROW_H           equ     16
STATUS_H        equ     18
QUERY_H         equ     22                      ; the question, above the foot
QUERY_X         equ     50
QUERY_MAX       equ     200
NT_X            equ     8                       ; the bar's controls
NT_W            equ     72
NF_X            equ     84
NF_W            equ     72
NR_X            equ     160
NR_W            equ     64
DR_X            equ     228
DR_W            equ     80
TYPE_X          equ     320
TYPE_W          equ     60
F_CELL          equ     1                       ; what is typed in: a cell, the table's name, the field's
F_TABLE         equ     2
F_FIELD         equ     3
F_QUERY         equ     4                       ;   … or the question

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_ONACCENT      equ     255                     ; (white, whatever the look)
FONT_H          equ     10
C_TRACK         equ     15

KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E
KEY_TAB         equ     $2B

M_OPEN          equ     1
M_SAVE          equ     2
M_SAVEAS        equ     3
M_NEWTABLE      equ     4
M_RENTABLE      equ     5
M_DELTABLE      equ     6
M_NEWFIELD      equ     7
M_RENFIELD      equ     8
M_DELFIELD      equ     9
M_NEWROW        equ     10
M_DELROW        equ     11
M_SORTUP        equ     12
M_SORTDOWN      equ     13
M_QUERY         equ     14
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    DB_MEMORY
        dc.l    exts
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPK_OFFICE

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  tst.w   fs_on                           ; the file sheet open: it first (files.s)
        bne     fs_event
fs_app: cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
        cmp.l   #EV_CLOSE,d0
        beq     closed
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: an empty database (or the one NovaOS kept)
open:   move.l  d1,d7
        move.w  #W,win_w
        move.w  #H,win_h
        lea     room,a0
        bsr     db_init
        bsr     sel_none
        clr.w   tbl
        clr.w   modified
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        bsr     load_doc
        beq.s   .new
        clr.b   keep
.new:   bsr     make_title
        bra     none

; A file opened with it
file:   move.l  d1,a0
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        bra     redraw

; Nothing chosen in the table
sel_none:
        move.w  #-1,row
        clr.w   col
        clr.w   top
        clr.w   left
        clr.w   focus
        move.w  #1,follow
        rts

; The table chosen → A4 its header; Z set if there is none
cur_table:
        movem.l d0/a0,-(sp)
        moveq   #0,d0
        move.w  tbl,d0
        bsr     db_table
        move.l  a0,a4
        movem.l (sp)+,d0/a0
        tst.w   db_nt
        rts

; Field D0 of the table A4 → D0 its type
field_type:
        mulu    #DF_SIZE,d0
        move.w  DT_FIELDS+DF_TYPE(a4,d0.l),d0
        and.l   #3,d0
        rts

; Field D0 of the table A4 → D0 how wide its column is
col_width:
        move.l  a0,-(sp)
        bsr     field_type
        lea     col_w,a0
        move.w  (a0,d0.l*2),d0
        move.l  (sp)+,a0
        rts

; What is typed in → A0 its text, D4 its room (A4: the table)
target: movem.l d0-d2,-(sp)
        bsr     cur_table
        cmp.w   #F_QUERY,focus
        bne.s   .name
        lea     query,a0
        move.l  #QUERY_MAX,d4
        bra.s   .done
.name:  cmp.w   #F_TABLE,focus
        bne.s   .field
        move.l  a4,a0
        moveq   #DB_NAME,d4
        bra.s   .done
.field: cmp.w   #F_FIELD,focus
        bne.s   .cell
        moveq   #0,d0
        move.w  col,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a0
        moveq   #DB_NAME,d4
        bra.s   .done
.cell:  moveq   #0,d0
        move.w  tbl,d0
        moveq   #0,d1
        move.w  row,d1
        moveq   #0,d2
        move.w  col,d2
        bsr     db_cell
        moveq   #DB_CELL,d4
.done:  movem.l (sp)+,d0-d2
        rts

; The cursor at the end of what is typed in
set_cur:
        clr.w   fresh
        movem.l d0/d4/a0/a4,-(sp)
        bsr     target
        moveq   #0,d4
.char:  move.b  (a0)+,d0
        beq.s   .end
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .char
        addq.l  #1,d4
        bra.s   .char
.end:   move.l  d4,cur
        movem.l (sp)+,d0/d4/a0/a4
        rts

; Nothing typed in any more (a name left empty is Untitled)
leave:  clr.w   fresh
        movem.l d0/d4/a0-a1/a4,-(sp)
        cmp.w   #F_TABLE,focus
        blo.s   .done
        cmp.w   #F_QUERY,focus
        beq.s   .done
        bsr     target
        tst.b   (a0)
        bne.s   .done
        move.l  a0,a1
        lea     txt_untitled,a0
        bsr     copy
.done:  clr.w   focus
        movem.l (sp)+,d0/d4/a0-a1/a4
        rts

; Changed: its title says so
touched:
        move.w  #1,modified
        bra     make_title

; What is chosen kept within what there is, and (after a move) in sight
clamp:  movem.l d0-d3/a4,-(sp)
        moveq   #0,d0                           ; the rows there is room for
        move.w  win_h,d0
        sub.l   #BAR_H+HEAD_H+QUERY_H+STATUS_H,d0
        bpl.s   .room
        moveq   #0,d0
.room:  divu    #ROW_H,d0
        bne.s   .some
        moveq   #1,d0
.some:  move.w  d0,vis
        tst.w   db_nt
        bne.s   .tables
        clr.w   tbl
        move.w  focus,d0                        ; (a question may still be typed)
        bsr     sel_none
        cmp.w   #F_QUERY,d0
        bne     .done
        move.w  d0,focus
        bra     .done
.tables:
        move.w  tbl,d0
        cmp.w   db_nt,d0
        blo.s   .table
        move.w  db_nt,d0
        subq.w  #1,d0
        move.w  d0,tbl
.table: bsr     cur_table
        move.w  DT_NF(a4),d0
        bne.s   .fields
        move.w  #-1,row                         ; no fields: nothing to choose
        clr.w   col
        cmp.w   #F_TABLE,focus
        beq.s   .cols
        cmp.w   #F_QUERY,focus
        beq.s   .cols
        clr.w   focus
        bra.s   .cols
.fields:
        cmp.w   col,d0
        bhi.s   .cols
        subq.w  #1,d0
        move.w  d0,col
.cols:  move.w  row,d0
        bmi.s   .norow
        cmp.w   DT_NR(a4),d0
        blt.s   .rows
        move.w  DT_NR(a4),d0
        subq.w  #1,d0
        move.w  d0,row
        bpl.s   .rows
.norow: cmp.w   #F_CELL,focus
        bne.s   .rows
        clr.w   focus
.rows:  move.w  DT_NR(a4),d0                    ; the first row shown: one there is
        sub.w   vis,d0
        bpl.s   .max
        moveq   #0,d0
.max:   cmp.w   top,d0
        bge.s   .top
        move.w  d0,top
.top:   tst.w   top
        bpl.s   .seen
        clr.w   top
.seen:  tst.w   follow
        beq     .done
        clr.w   follow
        move.w  row,d0                          ; the row chosen in sight
        bmi.s   .across
        cmp.w   top,d0
        bge.s   .below
        move.w  d0,top
.below: move.w  top,d1
        add.w   vis,d1
        cmp.w   d1,d0
        blt.s   .across
        sub.w   vis,d0
        addq.w  #1,d0
        move.w  d0,top
.across:
        move.w  col,d0                          ; … and the field
        cmp.w   left,d0
        bhs.s   .right
        move.w  d0,left
.right: moveq   #0,d1
        move.w  left,d1
        move.l  #LIST_W+1,d2
.sum:   move.l  d1,d0
        bsr     col_width
        add.l   d0,d2
        cmp.w   col,d1
        bhs.s   .summed
        addq.l  #1,d1
        bra.s   .sum
.summed:
        cmp.w   win_w,d2
        ble.s   .done
        move.w  left,d0
        cmp.w   col,d0
        bhs.s   .done
        addq.w  #1,left
        bra.s   .right
.done:  movem.l (sp)+,d0-d3/a4
        rts

; ── The window ───────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     clamp
        bsr     draw_bar
        bsr     draw_list
        bsr     draw_grid
        bsr     draw_query
        bsr     draw_status
        moveq   #0,d0
        rts

; Drawn within D1, D2 to D3, D4 (not included), and no further than the window
clip:   cmp.w   win_w,d3
        ble.s   .clip
        moveq   #0,d3
        move.w  win_w,d3
.clip:  rom     ROM_GFXCLIP
        rts
unclip: movem.l d1-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d1-d4
        rts

draw_bar:
        lea     txt_newtable,a0
        moveq   #NT_X,d1
        moveq   #5,d2
        moveq   #NT_W,d3
        moveq   #22,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_newfield,a0
        moveq   #NF_X,d1
        moveq   #NF_W,d3
        rom     ROM_GUIBUTTON
        lea     txt_newrow,a0
        move.l  #NR_X,d1
        moveq   #NR_W,d3
        rom     ROM_GUIBUTTON
        lea     txt_delrow,a0
        move.l  #DR_X,d1
        moveq   #DR_W,d3
        rom     ROM_GUIBUTTON
        moveq   #3,d5                           ; the type of the field chosen (none: none)
        bsr     cur_table
        beq.s   .type
        tst.w   DT_NF(a4)
        beq.s   .type
        moveq   #0,d0
        move.w  col,d0
        bsr     field_type
        move.l  d0,d5
.type:  lea     txt_types,a0
        move.l  #TYPE_X,d1
        moveq   #5,d2
        moveq   #TYPE_W,d3
        moveq   #22,d4
        rom     ROM_GUISEGMENTS
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The tables, the one chosen marked (its name a field while it is renamed)
draw_list:
        moveq   #LIST_W-1,d1
        moveq   #BAR_H,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.l   #BAR_H+QUERY_H+STATUS_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        moveq   #0,d7
        moveq   #BAR_H,d6
.each:  cmp.w   db_nt,d7
        bhs.s   .done
        move.l  d7,d0
        bsr     db_table
        moveq   #0,d1
        move.l  d6,d2
        moveq   #LIST_W-1,d3
        moveq   #ROW_H,d4
        cmp.w   tbl,d7
        bne.s   .other
        cmp.w   #F_TABLE,focus
        bne.s   .chosen
        moveq   #2,d1
        moveq   #LIST_W-5,d3
        move.l  cur,d5
        rom     ROM_GUIFIELD
        bsr     draw_fresh
        bra.s   .next
.chosen:
        moveq   #1,d5
        rom     ROM_GUILISTROW
        bra.s   .next
.other: moveq   #0,d5
        rom     ROM_GUILISTROW
.next:  addq.l  #1,d7
        add.l   #ROW_H,d6
        bra.s   .each
.done:  rts

; The table chosen: its fields' names, and its rows from the first shown
draw_grid:
        bsr     cur_table
        beq     .hint
        move.l  #LIST_W,d1
        moveq   #BAR_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #LIST_W,d3
        moveq   #HEAD_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        tst.w   DT_NF(a4)
        beq     .nofields
        moveq   #0,d7
        move.w  left,d7
        move.l  #LIST_W+1,d6
.head:  cmp.w   DT_NF(a4),d7
        bhs     .headed
        cmp.w   win_w,d6
        bge     .headed
        move.l  d7,d0
        bsr     col_width
        move.l  d0,g_w
        move.l  d7,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a0
        cmp.w   #F_FIELD,focus
        bne.s   .name
        cmp.w   col,d7
        bne.s   .name
        move.l  d6,d1
        moveq   #BAR_H+1,d2
        move.l  g_w,d3
        subq.l  #1,d3
        moveq   #HEAD_H-2,d4
        move.l  cur,d5
        rom     ROM_GUIFIELD
        bsr     draw_fresh
        bra.s   .hnext
.name:  move.l  d6,d1
        moveq   #BAR_H,d2
        move.l  d6,d3
        add.l   g_w,d3
        subq.l  #2,d3
        moveq   #BAR_H+HEAD_H,d4
        bsr     clip
        move.l  d6,d1
        addq.l  #4,d1
        moveq   #BAR_H+5,d2
        moveq   #C_TEXT,d3
        cmp.w   col,d7
        bne.s   .colour
        moveq   #C_ACCENT,d3
.colour:
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        bsr     unclip
.hnext: add.l   g_w,d6
        addq.l  #1,d7
        bra     .head
.headed:
        moveq   #0,d0
        move.w  top,d0
        move.l  d0,g_r
        move.l  #BAR_H+HEAD_H,g_y
.row:   move.l  g_r,d0
        cmp.w   DT_NR(a4),d0
        bhs     .done
        move.l  g_y,d0
        add.l   #ROW_H+QUERY_H+STATUS_H,d0
        cmp.w   win_h,d0
        bgt     .done
        moveq   #0,d7
        move.w  left,d7
        move.l  #LIST_W+1,d6
.cell:  cmp.w   DT_NF(a4),d7
        bhs     .rnext
        cmp.w   win_w,d6
        bge     .rnext
        move.l  d7,d0
        bsr     col_width
        move.l  d0,g_w
        moveq   #0,d0
        move.w  tbl,d0
        move.l  g_r,d1
        move.l  d7,d2
        bsr     db_cell
        move.l  a0,a3
        moveq   #-1,d5                          ; the cursor, in the cell typed in
        clr.w   g_on
        cmp.w   #F_CELL,focus
        bne.s   .drawn
        move.l  g_r,d0
        cmp.w   row,d0
        bne.s   .drawn
        cmp.w   col,d7
        bne.s   .drawn
        move.l  cur,d5
        move.w  #1,g_on
.drawn: move.l  d7,d0
        bsr     field_type
        cmp.w   #DBT_YES,d0
        beq.s   .yes
        move.l  a3,a0
        move.l  d6,d1
        move.l  g_y,d2
        move.l  g_w,d3
        subq.l  #1,d3
        moveq   #ROW_H,d4
        rom     ROM_GUIFIELD
        bra.s   .cnext
.yes:   lea     txt_empty,a0                    ; a box, ticked
        move.l  d6,d1
        move.l  g_y,d2
        move.l  g_w,d3
        subq.l  #1,d3
        moveq   #ROW_H,d4
        moveq   #-1,d5
        rom     ROM_GUIFIELD
        lea     txt_empty,a0
        move.l  g_w,d1
        sub.l   #14,d1
        asr.l   #1,d1
        add.l   d6,d1
        move.l  g_y,d2
        addq.l  #2,d2
        moveq   #0,d5
        tst.b   (a3)
        beq.s   .box
        moveq   #1,d5
.box:   rom     ROM_GUICHECKBOX
        tst.w   g_on
        beq.s   .cnext
        move.l  d6,d1
        move.l  g_y,d2
        move.l  g_w,d3
        subq.l  #1,d3
        moveq   #ROW_H,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFRAME
.cnext: add.l   g_w,d6
        addq.l  #1,d7
        bra     .cell
.rnext: addq.l  #1,g_r
        add.l   #ROW_H,g_y
        bra     .row
.nofields:
        lea     txt_hint_field,a0
        bra.s   .say
.hint:  lea     txt_hint_table2,a0              ; (two lines: in the window in a look's wide letters)
        move.l  #LIST_W+16,d1
        moveq   #BAR_H+HEAD_H+24,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     txt_hint_table,a0
.say:   move.l  #LIST_W+16,d1
        moveq   #BAR_H+HEAD_H+12,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; The question: a field across the window, above the foot
draw_query:
        moveq   #0,d6
        move.w  win_h,d6
        sub.l   #QUERY_H+STATUS_H,d6            ; its top
        moveq   #0,d1
        move.l  d6,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #QUERY_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     txt_query,a0
        moveq   #8,d1
        move.l  d6,d2
        addq.l  #7,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        lea     query,a0
        moveq   #-1,d5
        cmp.w   #F_QUERY,focus
        bne.s   .field
        move.l  cur,d5
.field: moveq   #QUERY_X,d1
        move.l  d6,d2
        addq.l  #3,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #QUERY_X+8,d3
        moveq   #16,d4
        rom     ROM_GUIFIELD
        tst.b   query                           ; empty and not typed in: what one looks like
        bne.s   .done
        cmp.w   #F_QUERY,focus
        beq.s   .done
        lea     txt_query_hint,a0
        moveq   #QUERY_X+4,d1
        move.l  d6,d2
        addq.l  #7,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; The foot: the table's rows, and what there is to say
draw_status:
        lea     line,a1
        bsr     cur_table
        beq.s   .said
        move.l  a4,a0
        bsr     append
        lea     txt_colon,a0
        bsr     append
        moveq   #0,d0
        move.w  DT_NR(a4),d0
        bsr     dec
        lea     txt_rows,a0
        bsr     append
        tst.l   msg
        beq.s   .said
        lea     txt_gap,a0
        bsr     append
.said:  move.l  msg,d0
        beq.s   .end
        move.l  d0,a0
        bsr     append
.end:   clr.b   (a1)
        lea     line,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #STATUS_H-4,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts

; A name just given, in the field drawn (A0 its text, D1, D2 its place, D3, D4 its size): shown as
; chosen, all of it, since what is typed takes its place
draw_fresh:
        tst.w   fresh
        beq.s   .not
        movem.l d0-d6,-(sp)
        move.l  d1,d5
        move.l  d3,d6
        moveq   #0,d1
        rom     ROM_GFXTEXTW                    ; → D0 its width
        addq.l  #2,d0
        subq.l  #4,d6                           ; (no wider than the field)
        cmp.l   d6,d0
        bls.s   .fits
        move.l  d6,d0
.fits:  move.l  d5,d1
        addq.l  #2,d1
        addq.l  #2,d2
        move.l  d0,d3
        subq.l  #4,d4
        moveq   #C_ACCENT,d5
        rom     ROM_GFXFILL
        add.l   d1,d3                           ; its text on it, cut to it
        move.l  d4,d6
        add.l   d2,d4
        rom     ROM_GFXCLIP
        addq.l  #1,d1
        sub.l   #FONT_H,d6
        asr.l   #1,d6
        add.l   d6,d2
        move.l  #C_ONACCENT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d6
.not:   rts

; ── Keys ─────────────────────────────────────────────────────────────────────

key:    clr.w   closing
        clr.l   msg
        btst    #3,d3                           ; Cmd: its own keys, the rest a field's
        beq.s   .plain
        cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_S,d2
        bne.s   .n
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.n:     cmp.w   #KEY_N,d2
        beq     new_row
        cmp.w   #KEY_F,d2
        beq     ask
.plain: tst.w   focus
        beq     .nofocus
        cmp.w   #F_CELL,focus
        bne.s   .field
        bsr     cur_table
        moveq   #0,d0
        move.w  col,d0
        bsr     field_type
        cmp.w   #DBT_YES,d0
        bne.s   .field
        cmp.l   #' ',d1                         ; a box: Space ticks it
        bne.s   .other
        bsr     toggle
        bra     redraw
.field: tst.w   fresh                           ; a name just given (Table, Field) is all chosen: a
        beq.s   .typed                          ; letter typed is in its place, another key keeps it
        clr.w   fresh
        tst.l   d1
        beq.s   .typed
        btst    #3,d3
        bne.s   .typed
        cmp.l   #' ',d1
        blo.s   .typed
        bsr     target
        clr.b   (a0)
        clr.l   cur
.typed: movem.l d1-d3,-(sp)
        bsr     target
        move.l  cur,d5
        rom     ROM_GUIFIELDKEY
        movem.l (sp)+,d1-d3
        tst.l   d0
        bmi.s   .other
        btst    #GFK_CHANGED,d0
        beq.s   .same
        bsr     touched
.same:  and.l   #$FFFF,d0
        move.l  d0,cur
        bra     redraw
.other: tst.l   d1
        bne     none
        move.w  #1,follow
        cmp.w   #KEY_ESC,d2
        bne.s   .notesc
        bsr     leave
        bra     redraw
.notesc:
        cmp.w   #F_CELL,focus
        beq.s   .cell
        cmp.w   #F_QUERY,focus
        bne.s   .aname
        cmp.w   #KEY_RETURN,d2                  ; the question: Return asks it
        beq     run_query
        cmp.w   #KEY_ENTER,d2
        beq     run_query
        bra     none
.aname: cmp.w   #KEY_RETURN,d2                  ; a name: Return, Tab leave it
        beq.s   .named
        cmp.w   #KEY_ENTER,d2
        beq.s   .named
        cmp.w   #KEY_TAB,d2
        bne     none
.named: bsr     leave
        bra     redraw
.cell:  bsr     cur_table
        cmp.w   #KEY_RETURN,d2
        beq.s   .down
        cmp.w   #KEY_ENTER,d2
        beq.s   .down
        cmp.w   #KEY_DOWN,d2
        bne.s   .up
        move.w  row,d0                          ; Down: the row below, if there is one
        addq.w  #1,d0
        cmp.w   DT_NR(a4),d0
        bhs     none
        bra.s   .torow
.down:  move.w  row,d0                          ; Return: the row below, a new one after the last
        addq.w  #1,d0
        cmp.w   DT_NR(a4),d0
        bhs     new_row
.torow: move.w  d0,row
        bsr     set_cur
        bra     redraw
.up:    cmp.w   #KEY_UP,d2
        bne.s   .tab
        tst.w   row
        beq     none
        subq.w  #1,row
        bsr     set_cur
        bra     redraw
.tab:   cmp.w   #KEY_TAB,d2
        bne.s   .page
        btst    #0,d3
        bne.s   .back
        move.w  col,d0                          ; Tab: the cell after, the next row's first after the last
        addq.w  #1,d0
        cmp.w   DT_NF(a4),d0
        bhs.s   .wrap
        move.w  d0,col
        bsr     set_cur
        bra     redraw
.wrap:  clr.w   col
        bra     .down
.back:  tst.w   col                             ; Shift+Tab: the cell before
        beq.s   .rowup
        subq.w  #1,col
        bsr     set_cur
        bra     redraw
.rowup: tst.w   row
        beq     none
        subq.w  #1,row
        move.w  DT_NF(a4),d0
        subq.w  #1,d0
        move.w  d0,col
        bsr     set_cur
        bra     redraw
.page:  move.w  vis,d0
        cmp.w   #KEY_PAGEDOWN,d2
        beq.s   .paged
        cmp.w   #KEY_PAGEUP,d2
        bne     none
        neg.w   d0
.paged: add.w   row,d0
        bpl.s   .p0
        moveq   #0,d0
.p0:    cmp.w   DT_NR(a4),d0
        blt     .torow
        move.w  DT_NR(a4),d0
        subq.w  #1,d0
        bra     .torow
.nofocus:
        tst.l   d1
        bne     none
        move.w  #1,follow
        cmp.w   #KEY_UP,d2                      ; nothing typed in: the tables
        bne.s   .tdown
        tst.w   tbl
        beq     none
        subq.w  #1,tbl
        bsr     sel_none
        bra     redraw
.tdown: cmp.w   #KEY_DOWN,d2
        bne.s   .enter
        move.w  tbl,d0
        addq.w  #1,d0
        cmp.w   db_nt,d0
        bhs     none
        move.w  d0,tbl
        bsr     sel_none
        bra     redraw
.enter: cmp.w   #KEY_RETURN,d2                  ; Return: its first cell (or the row chosen's)
        bne     none
        bsr     cur_table
        beq     none
        tst.w   DT_NF(a4)
        beq     none
        tst.w   DT_NR(a4)
        beq     new_row
        tst.w   row
        bpl.s   .inrow
        clr.w   row
.inrow: move.w  #F_CELL,focus
        bsr     set_cur
        bra     redraw

; Cmd+F: the question typed in
ask:    bsr     leave
        move.w  #F_QUERY,focus
        bsr     set_cur
        bra     redraw

; The question asked: its answer, the table Result, shown
run_query:
        lea     query,a0
        bsr     db_query
        bpl.s   .answer
        move.l  a0,msg
        bsr     beep
        bra     redraw
.answer:
        move.w  d0,tbl
        bsr     sel_none
        bsr     touched
        bra     redraw

; The box typed in ticked, or not
toggle: movem.l d4/a0/a4,-(sp)
        bsr     target
        tst.b   (a0)
        beq.s   .on
        clr.b   (a0)
        bra.s   .done
.on:    move.b  #'1',(a0)+
        clr.b   (a0)
.done:  bsr     touched
        movem.l (sp)+,d4/a0/a4
        rts

; ── What the bar and the menu do ─────────────────────────────────────────────

; New Table: after the others, with a field (Name), its name typed in
new_table:
        bsr     leave
        lea     txt_table,a0
        bsr     db_addtable
        tst.l   d0
        bmi     full
        move.w  d0,tbl
        lea     txt_name,a0
        moveq   #DBT_TEXT,d1
        bsr     db_addfield
        bsr     sel_none
        move.w  #F_TABLE,focus
        bsr     set_cur
        move.w  #1,fresh                        ; (what is typed is its name, not after "Table")
        bsr     touched
        bra     redraw

; New Field: the table's last, its name typed in
new_field:
        bsr     leave
        bsr     cur_table
        beq     cannot
        moveq   #0,d0
        move.w  tbl,d0
        lea     txt_field,a0
        moveq   #DBT_TEXT,d1
        bsr     db_addfield
        tst.l   d0
        bmi     full
        move.w  d0,col
        move.w  #F_FIELD,focus
        move.w  #1,follow
        bsr     set_cur
        move.w  #1,fresh
        bsr     touched
        bra     redraw

; New Row: the table's last, its first cell typed in
new_row:
        bsr     leave
        bsr     cur_table
        beq     cannot
        tst.w   DT_NF(a4)
        beq     cannot
        moveq   #0,d0
        move.w  tbl,d0
        bsr     db_addrow
        tst.l   d0
        bmi     full
        move.w  d0,row
        clr.w   col                             ; (its first cell)
        move.w  #F_CELL,focus
        move.w  #1,follow
        bsr     set_cur
        bsr     touched
        bra     redraw

; Delete Row: the one chosen
del_row:
        bsr     cur_table
        beq     cannot
        tst.w   row
        bmi     cannot
        moveq   #0,d0
        move.w  tbl,d0
        moveq   #0,d1
        move.w  row,d1
        bsr     db_delrow
        move.w  #1,follow
        bsr     clamp                           ; (the row there now, or none)
        tst.w   focus
        beq.s   .done
        bsr     set_cur
.done:  bsr     touched
        bra     redraw

; The field chosen is of the type D7
set_type:
        bsr     cur_table
        beq     cannot
        tst.w   DT_NF(a4)
        beq     cannot
        moveq   #0,d0
        move.w  col,d0
        mulu    #DF_SIZE,d0
        cmp.w   DT_FIELDS+DF_TYPE(a4,d0.l),d7
        beq     none
        move.w  d7,DT_FIELDS+DF_TYPE(a4,d0.l)
        bsr     touched
        bra     redraw

rename_table:
        bsr     leave
        bsr     cur_table
        beq     cannot
        move.w  #F_TABLE,focus
        bsr     set_cur
        bra     redraw

rename_field:
        bsr     leave
        bsr     cur_table
        beq     cannot
        tst.w   DT_NF(a4)
        beq     cannot
        move.w  #F_FIELD,focus
        move.w  #1,follow
        bsr     set_cur
        bra     redraw

; Delete Table, Delete Field: asked first
del_table:
        bsr     leave
        bsr     cur_table
        beq     cannot
        lea     txt_ask_table,a0
        bsr     sure
        bne     redraw
        moveq   #0,d0
        move.w  tbl,d0
        bsr     db_deltable
        bsr     sel_none
        bsr     touched
        bra     redraw

del_field:
        bsr     leave
        bsr     cur_table
        beq     cannot
        tst.w   DT_NF(a4)
        beq     cannot
        lea     txt_ask_field,a0
        bsr     sure
        bne     redraw
        moveq   #0,d0
        move.w  tbl,d0
        moveq   #0,d1
        move.w  col,d1
        bsr     db_delfield
        move.w  #1,follow
        bsr     touched
        bra     redraw

; The question A0 asked → Z set if the answer is Delete
sure:   movem.l d1/a1-a2,-(sp)
        lea     txt_ask_delete,a1
        sub.l   a2,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        movem.l (sp)+,d1/a1-a2
        cmp.l   #1,d0
        rts

; Sort: the table's rows by the field chosen, D7 ≠ 0 from Z to A
sort:   bsr     leave
        bsr     cur_table
        beq     cannot
        tst.w   DT_NF(a4)
        beq     cannot
        moveq   #0,d0
        move.w  tbl,d0
        moveq   #0,d1
        move.w  col,d1
        move.l  d7,d2
        bsr     db_sort
        move.w  #-1,row
        clr.w   top
        bsr     touched
        bra     redraw

full:   move.l  #txt_full,msg
        bsr     beep
        bra     redraw
cannot: move.l  #txt_cannot,msg
        bsr     beep
        bra     redraw

; ── The pointer ──────────────────────────────────────────────────────────────

press:  clr.w   closing
        clr.l   msg
        clr.w   fresh
        move.l  d1,d5
        move.l  d2,d6
        move.l  d3,p_mods
        cmp.l   #BAR_H,d6
        bhs     .below
        moveq   #NT_X,d1                        ; the bar
        moveq   #5,d2
        moveq   #NT_W,d3
        moveq   #22,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     new_table
        moveq   #NF_X,d1
        moveq   #NF_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     new_field
        move.l  #NR_X,d1
        moveq   #NR_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     new_row
        move.l  #DR_X,d1
        moveq   #DR_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     del_row
        moveq   #2,d7
.seg:   move.l  d7,d1
        mulu    #TYPE_W,d1
        add.l   #TYPE_X,d1
        moveq   #TYPE_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     set_type
        dbf     d7,.seg
        bra     none
.below: moveq   #0,d0
        move.w  win_h,d0
        sub.l   #STATUS_H,d0
        cmp.l   d0,d6
        bge     none
        sub.l   #QUERY_H,d0
        cmp.l   d0,d6
        blt.s   .above
        moveq   #-1,d7                          ; the question: typed in where it is pressed
        cmp.w   #F_QUERY,focus
        bne.s   .quit
        move.l  cur,d7
.quit:  bsr     leave
        move.w  #F_QUERY,focus
        lea     query,a0
        moveq   #QUERY_X,d1
        move.l  d5,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #QUERY_X+8,d3
        move.l  d7,d5
        rom     ROM_GUIFIELDHIT
        move.l  d0,cur
        bra     redraw
.above:
        cmp.l   #LIST_W,d5
        bge.s   .grid
        bsr     leave                           ; the list: that table (a double-click renames it)
        move.l  d6,d0
        sub.l   #BAR_H,d0
        divu    #ROW_H,d0
        cmp.w   db_nt,d0
        bhs     redraw
        cmp.w   tbl,d0
        beq.s   .same
        move.w  d0,tbl
        bsr     sel_none
.same:  move.l  p_mods,d0
        btst    #4,d0
        beq     redraw
        move.w  #F_TABLE,focus
        bsr     set_cur
        bra     redraw
.grid:  bsr     cur_table
        beq     none
        moveq   #0,d2                           ; which field is it over?
        move.w  left,d2
        move.l  #LIST_W+1,d1
.find:  cmp.w   DT_NF(a4),d2
        bhs.s   .nowhere
        move.l  d2,d0
        bsr     col_width
        move.l  d0,d3
        move.l  d1,d4
        add.l   d3,d4
        cmp.l   d4,d5
        blt.s   .found
        move.l  d4,d1
        addq.l  #1,d2
        bra.s   .find
.nowhere:
        bsr     leave
        bra     redraw
.found: move.l  d1,p_x                          ; (its column's left and width)
        move.l  d3,p_w
        cmp.l   #BAR_H+HEAD_H,d6
        bge.s   .rows
        bsr     leave                           ; its name: that field (a double-click renames it)
        move.w  d2,col
        move.l  p_mods,d0
        btst    #4,d0
        beq     redraw
        move.w  #F_FIELD,focus
        bsr     set_cur
        bra     redraw
.rows:  move.l  d6,d0
        sub.l   #BAR_H+HEAD_H,d0
        divu    #ROW_H,d0
        add.w   top,d0
        cmp.w   DT_NR(a4),d0
        bhs.s   .nowhere
        moveq   #-1,d7                          ; (the cursor it was drawn with: none, unless it is typed in)
        cmp.w   #F_CELL,focus
        bne.s   .other
        cmp.w   row,d0
        bne.s   .other
        cmp.w   col,d2
        bne.s   .other
        move.l  cur,d7
.other: move.l  d0,-(sp)
        bsr     leave
        move.l  (sp)+,d0
        move.w  d0,row
        move.w  d2,col
        move.w  #F_CELL,focus
        move.w  #1,follow
        move.l  d2,d0
        bsr     field_type
        cmp.w   #DBT_YES,d0
        bne.s   .text
        clr.l   cur
        bsr     toggle                          ; a box: ticked
        bra     redraw
.text:  bsr     target                          ; the cursor where it is pressed
        move.l  p_x,d1
        move.l  d5,d2
        move.l  p_w,d3
        subq.l  #1,d3
        move.l  d7,d5
        rom     ROM_GUIFIELDHIT
        move.l  d0,cur
        bra     redraw

; The wheel: the rows
wheel:  move.l  d1,d0
        muls    #3,d0
        add.w   top,d0
        bpl.s   .top
        moveq   #0,d0
.top:   move.w  d0,top
        bra     redraw

menu_chosen:
        clr.w   closing
        clr.l   msg
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_NEWTABLE,d1
        beq     new_table
        cmp.w   #M_RENTABLE,d1
        beq     rename_table
        cmp.w   #M_DELTABLE,d1
        beq     del_table
        cmp.w   #M_NEWFIELD,d1
        beq     new_field
        cmp.w   #M_RENFIELD,d1
        beq     rename_field
        cmp.w   #M_DELFIELD,d1
        beq     del_field
        cmp.w   #M_NEWROW,d1
        beq     new_row
        cmp.w   #M_DELROW,d1
        beq     del_row
        moveq   #0,d7
        cmp.w   #M_SORTUP,d1
        beq     sort
        moveq   #1,d7
        cmp.w   #M_SORTDOWN,d1
        beq     sort
        cmp.w   #M_QUERY,d1
        beq     ask
        bra     none

; Its window closes: with changes, asked first
closed: tst.w   modified
        beq     none
        lea     txt_ask,a0
        lea     txt_ask_buttons,a1
        sub.l   a2,a2
        moveq   #ALERT_QUESTION,d1
        rom     ROM_ALERT
        cmp.l   #2,d0
        beq     none                            ; Don't Save
        cmp.l   #1,d0
        beq.s   .save
        moveq   #APP_STAY,d0                    ; Cancel
        rts
.save:  tst.b   keep
        bne.s   .named
        move.w  #1,closing
        bsr     save_sheet
        moveq   #APP_STAY|APP_REDRAW,d0
        rts
.named: bsr     save_doc
        beq     none
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; ── Files ────────────────────────────────────────────────────────────────────

do_save:
        tst.b   keep
        beq     save_sheet
        bsr     save_doc
        bne     redraw
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts

; Save As: a sheet, to name it and choose its folder
save_sheet:
        bsr     leave
        lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        lea     txt_untitled_path,a0
.file:  moveq   #FS_SAVE,d0
        moveq   #S_SAVE,d1
        lea     save_kinds,a1
        lea     txt_t_saveas,a2
        bsr     fs_start
        bra     redraw

; Open: a sheet, in its file's folder
open_sheet:
        bsr     leave
        tst.w   modified
        beq.s   .open
        bsr     beep
        move.l  #txt_savefirst,msg
        bra     redraw
.open:  lea     keep,a0
        tst.b   (a0)
        bne.s   .file
        sub.l   a0,a0
.file:  moveq   #FS_OPEN,d0
        moveq   #S_OPEN,d1
        lea     save_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw

; The sheet's file chosen (A0, D1 what for): opened, or the database saved as it
fs_chosen:
        cmp.w   #S_OPEN,d1
        bne.s   .save
        lea     keep,a1
        bsr     copy
        bsr     load_doc
        beq.s   .read
        clr.b   keep
        bsr     beep
        move.l  #txt_notread,msg
.read:  bsr     make_title
        moveq   #APP_REDRAW,d0
        rts
.save:  lea     new_path,a1
        bsr     copy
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
        clr.w   closing
        bra     redraw
.saved: tst.w   closing
        bne.s   .close
        moveq   #APP_REDRAW|APP_RELOAD,d0
        rts
.close: clr.w   closing
        moveq   #APP_CLOSE|APP_RELOAD,d0
        rts

; The database saved as keep names it → Z set if it was (a beep and a message if not)
save_doc:
        move.l  a0,-(sp)
        bsr     leave
        lea     keep,a0
        bsr     db_save
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        move.l  (sp)+,a0
        moveq   #0,d0
        rts
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        move.l  (sp)+,a0
        moveq   #-1,d0
        rts

; The file keep names read → Z set if it was a database
load_doc:
        move.l  a0,-(sp)
        lea     keep,a0
        bsr     db_load
        bne.s   .fail
        clr.w   tbl
        bsr     sel_none
        clr.w   modified
        clr.l   msg
        move.l  (sp)+,a0
        moveq   #0,d0
        rts
.fail:  move.l  (sp)+,a0
        moveq   #-1,d0
        rts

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
        lea     txt_base,a1
.named: move.l  a1,a0
        lea     title,a1
        moveq   #70,d0
.copy:  move.b  (a0)+,(a1)+
        dbeq    d0,.copy
        clr.b   -(a1)
        tst.w   modified
        beq.s   .done
        lea     txt_star,a0
        bsr     append
        clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The text A0 copied to A1, with its 0
copy:   movem.l a0-a1,-(sp)
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        movem.l (sp)+,a0-a1
        rts

; The text A0 put at A1 → A1 after it (no 0)
append: move.l  a0,-(sp)
.copy:  tst.b   (a0)
        beq.s   .done
        move.b  (a0)+,(a1)+
        bra.s   .copy
.done:  move.l  (sp)+,a0
        rts

; The number D0 (0–9999) put at A1 → A1 after it
dec:    movem.l d0-d2,-(sp)
        and.l   #$FFFF,d0
        moveq   #0,d2
        move.l  #1000,d1
.digit: divu    d1,d0
        tst.w   d0
        bne.s   .put
        tst.l   d2
        bne.s   .put
        cmp.w   #1,d1
        bne.s   .skip
.put:   add.b   #'0',d0
        move.b  d0,(a1)+
        moveq   #1,d2
.skip:  clr.w   d0
        swap    d0
        divu    #10,d1
        ext.l   d1
        bne.s   .digit
        movem.l (sp)+,d0-d2
        rts

; A beep: something that cannot be done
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

; The database itself, and Open and Save As: the file sheet
        include "../db.s"
        include "../files.s"

        data

menu:   dc.l    txt_menu
        dc.w    M_OPEN
        dc.l    txt_m_open
        dc.w    M_SAVE
        dc.l    txt_m_save
        dc.w    M_SAVEAS
        dc.l    txt_m_saveas
        dc.w    0
        dc.l    0
        dc.w    M_NEWTABLE
        dc.l    txt_newtable
        dc.w    M_RENTABLE
        dc.l    txt_m_rentable
        dc.w    M_DELTABLE
        dc.l    txt_m_deltable
        dc.w    0
        dc.l    0
        dc.w    M_NEWFIELD
        dc.l    txt_newfield
        dc.w    M_RENFIELD
        dc.l    txt_m_renfield
        dc.w    M_DELFIELD
        dc.l    txt_m_delfield
        dc.w    0
        dc.l    0
        dc.w    M_NEWROW
        dc.l    txt_m_newrow
        dc.w    M_DELROW
        dc.l    txt_delrow
        dc.w    0
        dc.l    0
        dc.w    M_SORTUP
        dc.l    txt_m_sortup
        dc.w    M_SORTDOWN
        dc.l    txt_m_sortdown
        dc.w    0
        dc.l    0
        dc.w    M_QUERY
        dc.l    txt_m_query
        dc.w    -1

col_w:          dc.w    140,80,60,140           ; a column's width: Text, Number, Yes/No

txt_types:      dc.b    "Text",0,"Number",0,"Yes/No",0,0
txt_newtable:   dc.b    "New Table",0
txt_newfield:   dc.b    "New Field",0
txt_newrow:     dc.b    "New Row",0
txt_delrow:     dc.b    "Delete Row",0
txt_table:      dc.b    "Table",0
txt_field:      dc.b    "Field",0
txt_name:       dc.b    "Name",0
txt_untitled:   dc.b    "Untitled",0
txt_base:       dc.b    "Base",0
txt_star:       dc.b    " *",0
txt_empty:      dc.b    0
txt_colon:      dc.b    ": ",0
txt_rows:       dc.b    " rows",0
txt_gap:        dc.b    "   -   ",0
txt_hint_table: dc.b    "New Table starts a database:",0
txt_hint_table2: dc.b   "a table of rows, each with the same fields.",0
txt_hint_field: dc.b    "New Field gives the table a field.",0
txt_menu:       dc.b    "Base",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_rentable: dc.b    "Rename Table",0
txt_m_deltable: dc.b    "Delete Table",0
txt_m_renfield: dc.b    "Rename Field",0
txt_m_delfield: dc.b    "Delete Field",0
txt_m_newrow:   dc.b    "New Row",9,"Cmd+N",0
txt_m_sortup:   dc.b    "Sort A to Z",0
txt_m_sortdown: dc.b    "Sort Z to A",0
txt_m_query:    dc.b    "Ask",9,"Cmd+F",0
txt_query:      dc.b    "Query",0
txt_query_hint: dc.b    "select * from People where Born > 1960 order by Name",0
txt_t_open:     dc.b    "Open a Database",0
txt_t_saveas:   dc.b    "Save the Database As",0
txt_untitled_path:
                dc.b    "/untitled.base",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "It could not be saved",0
txt_notread:    dc.b    "That is not a database",0
txt_savefirst:  dc.b    "Save this database first (Cmd+S)",0
txt_full:       dc.b    "There is no room for more (8 tables, 12 fields, 1000 rows)",0
txt_cannot:     dc.b    "There is nothing chosen to do that with",0
txt_ask:        dc.b    "Save the changes to this database?",0
txt_ask_buttons:
                dc.b    "Save|Don't Save|Cancel",0
txt_ask_table:  dc.b    "Delete this table and all its rows?",0
txt_ask_field:  dc.b    "Delete this field from every row?",0
txt_ask_delete: dc.b    "Delete|Cancel",0
exts:           dc.b    "base",0,0
save_kinds:     dc.b    ".base",0,0
                even
icon_pic:       incbin  "base_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: its file's path first
title:          ds.b    80
new_path:       ds.b    PATH
old_path:       ds.b    PATH
line:           ds.b    128
query:          ds.b    QUERY_MAX
                even
win_w:          ds.w    1
win_h:          ds.w    1
tbl:            ds.w    1                       ; the table chosen
row:            ds.w    1                       ; its row chosen, −1 none
col:            ds.w    1                       ; its field chosen
top:            ds.w    1                       ; the first row shown
left:           ds.w    1                       ; the first field shown
vis:            ds.w    1                       ; the rows there is room for
focus:          ds.w    1                       ; what is typed in (F_…), 0 nothing
fresh:          ds.w    1                       ; a name just given is typed over, not added to
follow:         ds.w    1                       ; what is chosen is to be brought in sight
modified:       ds.w    1
closing:        ds.w    1
g_on:           ds.w    1
cur:            ds.l    1                       ; the cursor (letters)
msg:            ds.l    1
g_w:            ds.l    1                       ; the grid drawn: a column's width, the row, its y
g_r:            ds.l    1
g_y:            ds.l    1
p_mods:         ds.l    1                       ; a press: the keys held, the column's left and width
p_x:            ds.l    1
p_w:            ds.l    1
room:           ds.l    1                       ; the last: DB_MEMORY bytes from here (the database)
