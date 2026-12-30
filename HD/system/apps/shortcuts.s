; Keyboard Shortcuts: what the keys do, in NovaOS, in the machine's window and in every app, an app
; (see the manual's Apps). NovaOS → Keyboard Shortcuts... opens it.
;
; At the left the programs, at the right the keys of the one chosen, each drawn as a key. It begins
; at the program that was in front (NovaOS's table of windows, NI_PICTURES, says which), and goes
; there again when another has been in front since. Letters typed look for words in what every
; program's keys do, and in the keys themselves ("cmd+s"). Up and Down choose a program, Page Up and
; Down and the wheel scroll, Esc empties the field, and once more closes the window. Cmd+P prints
; the keys shown, and the menu's Print All the whole list.
;
; The list is /system/shortcuts.txt, which tools/shortcuts.py makes from the apps' own menus.
;
; Build:  rmac -p -m68040 -i../../../sdk -o shortcuts.app shortcuts.s

        include "nova68.i"

W               equ     560                     ; its contents' size, at first
H               equ     290
PAD             equ     8
SIDE_W          equ     138                     ; the programs, at the left
FIELD_H         equ     20
LIST_Y          equ     (PAD+FIELD_H+8)
ROW_H           equ     16
FONT_H          equ     10
SB_W            equ     8                       ; a scroll bar
KEYS_X          equ     (SIDE_W+12)
KEYS_W          equ     140                     ; the keys' column, then what they do
CAP_H           equ     13                      ; a key drawn
QUERY_MAX       equ     40
PROGS_MAX       equ     100
LINES_MAX       equ     1600
ROWS_MAX        equ     1900
FILE_MAX        equ     $10000                  ; the list: 64 KB at most
PRINT_MAX       equ     $20000                  ; … and as it is printed

P_NAME          equ     0                       ; L  a program: its name …
P_PATH          equ     4                       ; L  … its file, from the drive's top
P_FIRST         equ     8                       ; W  its lines: the first …
P_COUNT         equ     10                      ; W  … and how many
P_SIZE          equ     12
L_KEYS          equ     0                       ; L  a line: its keys (or a heading) …
L_WHAT          equ     4                       ; L  … and what they do (0: it is a heading)
L_SIZE          equ     8
R_TYPE          equ     0                       ; W  a row shown: T_…
R_KEYS          equ     2                       ; L
R_WHAT          equ     6                       ; L
R_SIZE          equ     10
T_BLANK         equ     0
T_NAME          equ     1                       ; a program's name
T_HEAD          equ     2                       ; a heading
T_KEYS          equ     3

KEY_P           equ     $13
KEY_PAGEUP      equ     $4B
KEY_PAGEDOWN    equ     $4E

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_TITLEOFF      equ     4
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    FILE_MAX+PRINT_MAX              ; memory after its BSS: the list, what is printed
        dc.l    0
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_FILLS|APPK_SYSTEM

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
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
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened (D1 = 1: NovaOS starts again with it, what it kept is back): the list read, and the
; program that was in front chosen
open:   move.l  d2,ni
        move.l  d1,d7
        move.w  #W,win_w
        move.w  #H,win_h
        lea     lc_table,a0                     ; each byte as a small letter
        moveq   #0,d0
.lc:    move.b  d0,d1
        cmp.b   #'A',d1
        blo.s   .put
        cmp.b   #'Z',d1
        bhi.s   .put
        add.b   #32,d1
.put:   move.b  d1,(a0)+
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .lc
        bsr     read_list
        tst.l   d7
        beq.s   .new
        move.w  k_sel,d0                        ; (kept: if the list still has as many)
        cmp.w   n_progs,d0
        blo.s   .shown
.new:   bsr     in_front                        ; → D0
        move.w  d0,k_sel
        move.w  d0,k_from
        clr.w   k_top
.shown: move.w  #1,follow
        bsr     make_rows
        bra     none

; ── The list ────────────────────────────────────────────────────────────────

; /system/shortcuts.txt into programs and lines, its text left where it was read, each part ended
; with a 0
read_list:
        movem.l d0-d3/a0-a5,-(sp)
        clr.w   n_progs
        clr.w   n_lines
        lea     list_path,a0
        lea     room,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        ble     .done
        lea     room,a0
        lea     (a0,d0.l),a5                    ; A5: its end
        move.b  #10,(a5)+
.line:  cmp.l   a5,a0
        bhs     .done
        move.l  a0,a1                           ; A1: the line
        sub.l   a2,a2                           ; A2: what is after its tab
.char:  move.b  (a0)+,d0
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #13,d0
        beq.s   .cr
        cmp.b   #9,d0
        bne.s   .char
        clr.b   -1(a0)
        move.l  a0,a2
        bra.s   .char
.cr:    clr.b   -1(a0)
        bra.s   .char
.end:   clr.b   -1(a0)
        tst.b   (a1)
        beq.s   .line                           ; (an empty one)
        move.l  a2,d0
        bne.s   .add
        cmp.b   #'[',(a1)
        bne.s   .add
        move.w  n_progs,d0                      ; [Name]=file: a program
        cmp.w   #PROGS_MAX,d0
        bhs.s   .done
        addq.w  #1,n_progs
        mulu.w  #P_SIZE,d0
        lea     progs,a3
        add.l   d0,a3
        addq.l  #1,a1
        move.l  a1,P_NAME(a3)
.name:  move.b  (a1)+,d0
        beq.s   .bare
        cmp.b   #']',d0
        bne.s   .name
        clr.b   -1(a1)
        cmp.b   #'=',(a1)
        bne.s   .path
        addq.l  #1,a1
        bra.s   .path
.bare:  subq.l  #1,a1
.path:  move.l  a1,P_PATH(a3)
        move.w  n_lines,P_FIRST(a3)
        clr.w   P_COUNT(a3)
        bra     .line
.add:   tst.w   n_progs                         ; a line of the program before it
        beq     .line
        move.w  n_lines,d0
        cmp.w   #LINES_MAX,d0
        bhs.s   .done
        addq.w  #1,n_lines
        addq.w  #1,P_COUNT(a3)
        mulu.w  #L_SIZE,d0
        lea     lines,a4
        add.l   d0,a4
        move.l  a1,L_KEYS(a4)
        move.l  a2,L_WHAT(a4)
        bra     .line
.done:  movem.l (sp)+,d0-d3/a0-a5
        rts

; → D0: the program whose window is in front, this one's aside (0, NovaOS, if none is, or if it is
; not in the list)
in_front:
        movem.l d1-d4/a0-a3,-(sp)
        moveq   #0,d0
        move.l  ni,d1
        beq     .done
        move.l  d1,a0
        cmp.w   #4,NI_VERSION(a0)
        blo.s   .done
        move.w  NI_WINDOWS(a0),d3
        moveq   #0,d1
        move.w  NI_PICTURES(a0),d1
        add.l   d1,a0
        moveq   #0,d2                           ; D2: how far forward, A3 its path
        sub.l   a3,a3
        bra.s   .next
.window:
        move.w  NP_ORDER(a0),d1
        cmp.w   d2,d1
        bls.s   .on
        move.l  NP_PATH(a0),d4
        beq.s   .on
        move.l  d4,a1
        lea     own_path,a2
        bsr     same
        beq.s   .on
        move.w  d1,d2
        move.l  d4,a3
.on:    lea     NP_SIZE(a0),a0
.next:  dbf     d3,.window
        move.l  a3,d1
        beq.s   .done
        lea     progs,a0                        ; which of the list's it is
        moveq   #0,d1
.prog:  cmp.w   n_progs,d1
        bhs.s   .done
        move.l  P_PATH(a0),a2
        tst.b   (a2)                            ; (one without a file is no window's: the drive's own
        beq.s   .not                            ; folder has an empty path)
        move.l  a3,a1
        bsr     same
        beq.s   .this
.not:   lea     P_SIZE(a0),a0
        addq.w  #1,d1
        bra.s   .prog
.this:  move.w  d1,d0
.done:  movem.l (sp)+,d1-d4/a0-a3
        rts

; Z set if the texts A1 and A2 are the same
same:   movem.l d0/a1-a2,-(sp)
.char:  move.b  (a1)+,d0
        cmp.b   (a2)+,d0
        bne.s   .done
        tst.b   d0
        bne.s   .char
.done:  movem.l (sp)+,d0/a1-a2
        rts

; Z set if what is looked for (query) is in the text A0
has:    movem.l d0-d1/a0-a3,-(sp)
        lea     lc_table,a3
        moveq   #0,d0
        move.l  a0,a2
.from:  move.l  a2,a0
        lea     query,a1
.cmp:   move.b  (a1)+,d1
        beq.s   .done                           ; (all of it: Z set)
        move.b  (a0)+,d0
        beq.s   .no
        cmp.b   (a3,d0.w),d1
        beq.s   .cmp
        addq.l  #1,a2
        bra.s   .from
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a3
        rts

; The rows shown: the chosen program's, or with something typed every program's that have it
make_rows:
        movem.l d0-d7/a0-a4,-(sp)
        clr.w   n_rows
        clr.w   n_found
        lea     field,a0                        ; what is typed, in small letters, no space round it
        lea     query,a1
        lea     lc_table,a2
        moveq   #0,d0
.lead:  cmp.b   #' ',(a0)
        bne.s   .cp
        addq.l  #1,a0
        bra.s   .lead
.cp:    move.b  (a0)+,d0
        move.b  (a2,d0.w),(a1)+
        bne.s   .cp
        subq.l  #1,a1
.trail: cmp.l   #query,a1
        bls.s   .cut
        cmp.b   #' ',-1(a1)
        bne.s   .cut
        subq.l  #1,a1
        bra.s   .trail
.cut:   clr.b   (a1)
        tst.w   n_progs
        beq     .done
        tst.b   query
        bne.s   .find
        moveq   #0,d7
        move.w  k_sel,d7
        moveq   #0,d6                           ; (D6 = 0: all of its lines)
        bsr     .program
        bra     .done
.find:  moveq   #0,d7
.each:  moveq   #0,d6                           ; its name has it: all of it
        move.w  d7,d0
        mulu.w  #P_SIZE,d0
        lea     progs,a3
        move.l  P_NAME(a3,d0.l),a0
        bsr     has
        beq.s   .all
        moveq   #1,d6
.all:   bsr     .program
        addq.w  #1,d7
        cmp.w   n_progs,d7
        blo.s   .each
.done:  movem.l (sp)+,d0-d7/a0-a4
        rts

; Program D7's rows: all of them, or (D6 ≠ 0) those with the words
.program:
        move.w  d7,d0
        mulu.w  #P_SIZE,d0
        lea     progs,a3
        add.l   d0,a3
        moveq   #0,d5                           ; D5: its name is there
        tst.w   d6
        bne.s   .lines
        bsr     .named
.lines: move.w  P_FIRST(a3),d0
        mulu.w  #L_SIZE,d0
        lea     lines,a4
        add.l   d0,a4
        move.w  P_COUNT(a3),d4
        bra.s   .next
.line:  move.l  L_WHAT(a4),d1
        beq.s   .head
        tst.w   d6
        beq.s   .keys
        move.l  d1,a0
        bsr     has
        beq.s   .keys
        move.l  L_KEYS(a4),a0
        bsr     has
        bne.s   .on
.keys:  tst.w   d5
        bne.s   .there
        bsr     .named
.there: moveq   #2,d5
        moveq   #T_KEYS,d0
        move.l  L_KEYS(a4),a0
        move.l  d1,a1
        bsr     add_row
        addq.w  #1,n_found
        bra.s   .on
.head:  tst.w   d6                              ; (a heading: only with all of it)
        bne.s   .on
        cmp.w   #1,d5                           ; (the first right under the name)
        beq.s   .put
        moveq   #T_BLANK,d0
        bsr     add_row
.put:   moveq   #2,d5
        moveq   #T_HEAD,d0
        move.l  L_KEYS(a4),a0
        bsr     add_row
.on:    addq.l  #L_SIZE,a4
.next:  dbf     d4,.line
        rts

; Its name, a row over it if it is not the first
.named: tst.w   n_rows
        beq.s   .top
        moveq   #T_BLANK,d0
        bsr     add_row
.top:   moveq   #T_NAME,d0
        move.l  P_NAME(a3),a0
        bsr     add_row
        moveq   #1,d5
        rts

; A row more: its kind D0, A0 its keys or its text, A1 what they do
add_row:
        movem.l d1/a2,-(sp)
        move.w  n_rows,d1
        cmp.w   #ROWS_MAX,d1
        bhs.s   .full
        addq.w  #1,n_rows
        mulu.w  #R_SIZE,d1
        lea     rows,a2
        add.l   d1,a2
        move.w  d0,(a2)+
        move.l  a0,(a2)+
        move.l  a1,(a2)
.full:  movem.l (sp)+,d1/a2
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        moveq   #0,d1                           ; the grounds: the programs' side darker
        moveq   #0,d2
        move.l  #SIDE_W-1,d3
        moveq   #0,d4
        move.w  win_h,d4
        moveq   #C_TITLEOFF,d5
        rom     ROM_GFXFILL
        move.l  #SIDE_W-1,d1
        moveq   #1,d3
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        move.l  #SIDE_W,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   d1,d3
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        lea     field,a0                        ; the field: what is looked for
        moveq   #PAD,d1
        moveq   #PAD,d2
        moveq   #SIDE_W-(2*PAD)-1,d3
        moveq   #FIELD_H,d4
        move.l  fcur,d5
        tst.w   infront
        bne.s   .cursor
        moveq   #-1,d5
.cursor:
        rom     ROM_GUIFIELD
        tst.b   field
        bne.s   .typed
        lea     txt_find,a0                     ; (nothing typed: what it is for)
        moveq   #PAD+8,d1
        moveq   #PAD+((FIELD_H-FONT_H)/2),d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.typed: bsr     draw_progs
        bsr     draw_rows
        bra     none

; The programs, from ltop
draw_progs:
        bsr     fit_tops
        move.w  ltop,d7
.row:   cmp.w   n_progs,d7
        bhs     .bar
        moveq   #0,d2
        move.w  d7,d2
        sub.w   ltop,d2
        mulu.w  #ROW_H,d2
        add.l   #LIST_Y,d2
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #ROW_H,d0
        cmp.l   d0,d2
        bgt.s   .bar
        move.w  d7,d0
        mulu.w  #P_SIZE,d0
        lea     progs,a4
        move.l  P_NAME(a4,d0.l),a4
        moveq   #C_TEXT,d6
        cmp.w   k_sel,d7
        bne.s   .name
        tst.b   query                           ; (what is found is of them all)
        bne.s   .name
        moveq   #4,d1
        move.l  #SIDE_W-1-4-SB_W-2,d3
        moveq   #ROW_H,d4
        moveq   #1,d5
        lea     txt_none,a0
        rom     ROM_GUILISTROW
        sub.l   a0,a0                           ; (its letters in the theme's own)
        rom     ROM_GUITHEME
        move.l  d0,a0
        moveq   #0,d6
        move.b  TH_ONACCENT(a0),d6
.name:  move.l  a4,a0
        moveq   #PAD+4,d1
        addq.l  #(ROW_H-FONT_H)/2,d2
        move.l  d6,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        addq.w  #1,d7
        bra     .row
.bar:   bsr     prog_room                       ; where it is in them
        move.l  d0,d6
        moveq   #0,d7
        move.w  n_progs,d7
        moveq   #0,d0
        move.w  ltop,d0
        move.l  #SIDE_W-1-SB_W,d1
        moveq   #LIST_Y,d2
        bra     draw_bar

; The keys, from k_top
draw_rows:
        tst.w   n_rows
        bne.s   .some
        lea     txt_nothing,a0                  ; nothing: not found, or no list
        tst.w   n_progs
        bne.s   .say
        lea     txt_nolist,a0
.say:   move.l  #KEYS_X,d1
        moveq   #PAD+3,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        rts
.some:  moveq   #0,d3                           ; (nothing on the scroll bar, in a narrow window)
        move.w  win_w,d3
        sub.l   #SB_W+4,d3
        bsr     clip_to
        move.w  k_top,d7
.row:   cmp.w   n_rows,d7
        bhs     .bar
        moveq   #0,d2
        move.w  d7,d2
        sub.w   k_top,d2
        mulu.w  #ROW_H,d2
        addq.l  #PAD,d2
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #ROW_H,d0
        cmp.l   d0,d2
        bgt     .bar
        move.w  d7,d0
        mulu.w  #R_SIZE,d0
        lea     rows,a4
        add.l   d0,a4
        move.w  (a4),d0
        beq     .next
        cmp.w   #T_KEYS,d0
        beq.s   .keys
        addq.l  #(ROW_H-FONT_H)/2,d2
        move.l  R_KEYS(a4),a0
        move.l  #KEYS_X,d1
        moveq   #STYLE_BOLD,d4
        moveq   #C_TEXTDIM,d3                   ; a heading
        cmp.w   #T_NAME,d0
        bne.s   .words
        moveq   #C_TEXT,d3                      ; a program's name, a line after it
        rom     ROM_GFXTEXT
        move.l  d0,d1
        addq.l  #8,d1
        addq.l  #(FONT_H/2),d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #SB_W+8,d3
        sub.l   d1,d3
        ble.s   .next
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bra.s   .next
.words: rom     ROM_GFXTEXT
        bra.s   .next
.keys:  move.l  R_KEYS(a4),a0
        move.l  #KEYS_X,d1
        bsr     draw_keys                       ; → D1: after them
        addq.l  #6,d1
        cmp.l   #KEYS_X+KEYS_W,d1
        bge.s   .far
        move.l  #KEYS_X+KEYS_W,d1
.far:   addq.l  #(ROW_H-FONT_H)/2,d2
        move.l  R_WHAT(a4),a0
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.next:  addq.w  #1,d7
        bra     .row
.bar:   moveq   #0,d3
        move.w  win_w,d3
        bsr     clip_to
        bsr     row_room
        move.l  d0,d6
        moveq   #0,d7
        move.w  n_rows,d7
        moveq   #0,d0
        move.w  k_top,d0
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SB_W+1,d1
        moveq   #PAD,d2

; What is drawn from now on no further right than D3
clip_to:
        movem.l d0-d4,-(sp)
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts

; A thin bar at D1, D2: D0 the first shown of D7, D6 of them seen
draw_bar:
        movem.l d0-d7,-(sp)
        cmp.l   d6,d7
        ble.s   .done
        move.l  d0,-(sp)
        moveq   #SB_W,d3
        move.l  d6,d4
        mulu.w  #ROW_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        move.l  d4,d0                           ; its thumb: height · seen / all, at height · first / all
        mulu.l  d6,d4
        divu.l  d7,d4
        cmp.l   #12,d4
        bge.s   .big
        moveq   #12,d4
.big:   sub.l   d4,d0                           ; (the way it has, over the rows it can go)
        mulu.l  (sp)+,d0
        sub.l   d6,d7
        divu.l  d7,d0
        add.l   d0,d2
        addq.l  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
.done:  movem.l (sp)+,d0-d7
        rts

; The keys A0 drawn as keys from D1, D2 → D1: after them. "Shift+Cmd+S" is three keys, "Up, Down"
; two of them to choose from; what is no key (click, drag, Arrows) is only written
draw_keys:
        movem.l d0/d2-d7/a0-a3,-(sp)
        move.l  d1,d6
        move.l  d2,d7
        move.l  a0,a2
.key:   lea     cap,a1
        moveq   #0,d5                           ; D5: the gap after it
.char:  move.b  (a2)+,d0
        beq.s   .last
        cmp.b   #'+',d0
        bne.s   .notplus
        cmp.l   #cap,a1                         ; (the first in it: the key +)
        beq.s   .put
        moveq   #2,d5
        bra.s   .whole
.notplus:
        cmp.b   #',',d0
        bne.s   .put
        cmp.b   #' ',(a2)
        bne.s   .put
        cmp.l   #cap,a1
        beq.s   .put
        addq.l  #1,a2
        moveq   #8,d5
        bra.s   .whole
.put:   cmp.l   #cap+CAP_MAX-1,a1
        bhs.s   .char
        move.b  d0,(a1)+
        bra.s   .char
.last:  subq.l  #1,a2
.whole: clr.b   (a1)
        lea     cap,a0
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d0,d3
        lea     plain_words,a3                  ; no key: a small first letter, or one of these
        cmp.b   #'a',(a0)
        blo.s   .word
        cmp.b   #'z',(a0)
        bls.s   .plain
.word:  tst.b   (a3)
        beq.s   .cap
        move.l  a2,-(sp)
        move.l  a3,a1
        move.l  a0,a2
        bsr     same
        move.l  (sp)+,a2                        ; (the flags as they are)
        beq.s   .plain
.skip:  tst.b   (a3)+
        bne.s   .skip
        bra.s   .word
.cap:   addq.l  #8,d3                           ; a key: its letters in the middle of it
        cmp.l   #15,d3
        bge.s   .wide
        moveq   #15,d3
.wide:  move.l  d6,d1
        move.l  d7,d2
        addq.l  #1,d2
        moveq   #CAP_H,d4
        move.l  d5,-(sp)
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        move.l  (sp)+,d5
        add.l   d3,d6
        bra.s   .after
.plain: move.l  d6,d1
        addq.l  #1,d1
        move.l  d7,d2
        addq.l  #(ROW_H-FONT_H)/2,d2
        moveq   #C_TEXT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        move.l  d0,d6
        addq.l  #1,d6
.after: add.l   d5,d6
        tst.b   (a2)
        bne     .key
        move.l  d6,d1
        movem.l (sp)+,d0/d2-d7/a0-a3
        rts

; → D0: how many programs, or keys, there is room for
prog_room:
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #LIST_Y+2,d0
        bra.s   rows_in
row_room:
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #PAD+2,d0
rows_in:
        bpl.s   .some
        moveq   #0,d0
.some:  divu.w  #ROW_H,d0
        and.l   #$FFFF,d0
        bne.s   .done
        moveq   #1,d0
.done:  rts

; Both lists kept within what there is (the program chosen in sight, if follow says so)
fit_tops:
        movem.l d0-d2,-(sp)
        bsr     prog_room
        tst.w   follow
        beq.s   .clamp
        clr.w   follow
        move.w  k_sel,d1
        cmp.w   ltop,d1
        bge.s   .below
        move.w  d1,ltop
.below: sub.w   d0,d1
        addq.w  #1,d1
        cmp.w   ltop,d1
        ble.s   .clamp
        move.w  d1,ltop
.clamp: move.w  n_progs,d1
        sub.w   d0,d1
        lea     ltop,a0
        bsr     .within
        bsr     row_room
        move.w  n_rows,d1
        sub.w   d0,d1
        lea     k_top,a0
        bsr     .within
        movem.l (sp)+,d0-d2
        rts
.within:
        bpl.s   .most                           ; (A0) from 0 to D1
        moveq   #0,d1
.most:  cmp.w   (a0),d1
        bge.s   .least
        move.w  d1,(a0)
.least: tst.w   (a0)
        bpl.s   .ok
        clr.w   (a0)
.ok:    rts

; ── Pressed, typed, scrolled ────────────────────────────────────────────────

; Each frame: in front again, with another program there since: that one's keys
tick:   cmp.w   infront,d1
        beq     none
        move.w  d1,infront
        beq     redraw
        bsr     in_front                        ; → D0
        cmp.w   k_from,d0
        beq     redraw
        move.w  d0,k_from
        cmp.w   n_progs,d0
        bhs     redraw

; Program D0 chosen: its keys from the first, nothing looked for
choose: move.w  d0,k_sel
        clr.b   field
        clr.l   fcur
        move.w  #1,follow
        clr.w   k_top
        bsr     make_rows
        bra     redraw

; Pressed at D1, D2: the field, a program, a scroll bar
press:  move.l  d1,d5
        move.l  d2,d6
        clr.w   dragged
        cmp.l   #SIDE_W,d5
        bge.s   .right
        cmp.l   #LIST_Y,d6
        blt.s   .field
        cmp.l   #SIDE_W-1-SB_W,d5
        bge.s   .bar
        move.l  d6,d0
        sub.l   #LIST_Y,d0
        divu.w  #ROW_H,d0
        add.w   ltop,d0
        cmp.w   n_progs,d0
        bhs     none
        bra     choose
.bar:   move.w  #1,dragged
        bra     drag_to
.right: moveq   #0,d0
        move.w  win_w,d0
        sub.l   #SB_W+3,d0
        cmp.l   d0,d5
        blt     none
        move.w  #2,dragged
        bra     drag_to
.field: lea     field,a0                        ; its cursor where it is pressed
        moveq   #PAD,d1
        move.l  d5,d2
        moveq   #SIDE_W-(2*PAD)-1,d3
        move.l  fcur,d5
        rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        bra     redraw

; The button held (D1, D2): the scroll bar's thumb with it
drag:   move.l  d2,d6
drag_to:
        move.w  dragged,d0
        beq     none
        lea     ltop,a0
        moveq   #0,d3
        move.w  n_progs,d3
        sub.l   #LIST_Y,d6
        bsr     prog_room
        cmp.w   #1,dragged
        beq.s   .which
        add.l   #LIST_Y-PAD,d6
        lea     k_top,a0
        move.w  n_rows,d3
        bsr     row_room
.which: move.l  d0,d4                           ; the first: the pointer at its thumb's middle
        sub.l   d0,d3
        ble     none
        mulu.w  #ROW_H,d4                       ; (D4: the bar's height, D3 the rows it can go)
        tst.l   d6
        bpl.s   .low
        moveq   #0,d6
.low:   cmp.l   d4,d6
        ble.s   .in
        move.l  d4,d6
.in:    mulu.l  d3,d6
        divu.l  d4,d6
        cmp.w   (a0),d6
        beq     none
        move.w  d6,(a0)
        bra     redraw

; The wheel: what is under the pointer scrolled
wheel:  muls.w  #3,d1
        cmp.l   #SIDE_W,d2
        blt.s   .progs
        add.w   d1,k_top
        bra     redraw
.progs: add.w   d1,ltop
        bra     redraw

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    btst    #3,d3
        beq.s   .plain
        cmp.w   #KEY_P,d2                       ; Cmd+P: printed (Shift: all of it)
        bne.s   .plain
        btst    #0,d3
        bne     print_all
        bra     print_shown
.plain: tst.l   d1
        bne.s   .field
        cmp.w   #KEY_ESC,d2                     ; Esc: the field emptied, and then its window closed
        beq.s   .esc
        moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        beq.s   .move
        cmp.w   #KEY_PAGEUP,d2
        beq     .pageup
        cmp.w   #KEY_PAGEDOWN,d2
        beq     .pagedown
.field: lea     field,a0                        ; the field's keys (the ROM's)
        move.l  #QUERY_MAX,d4
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        move.l  d0,d1
        and.l   #$FFFF,d1
        move.l  d1,fcur
        btst    #GFK_CHANGED,d0
        beq     redraw
        clr.w   k_top
        bsr     make_rows
        bra     redraw
.esc:   tst.b   field
        beq.s   .close
        clr.b   field
        clr.l   fcur
        clr.w   k_top
        bsr     make_rows
        bra     redraw
.close: moveq   #APP_CLOSE,d0
        rts
.move:  tst.b   query                           ; Up and Down: the program before, after; in what is
        bne.s   .scroll                         ; found, a row
        add.w   k_sel,d0
        bmi     none
        cmp.w   n_progs,d0
        bhs     none
        bra     choose
.scroll:
        add.w   d0,k_top
        bra     redraw
.pageup:
        bsr     row_room
        subq.l  #1,d0
        sub.w   d0,k_top
        bra     redraw
.pagedown:
        bsr     row_room
        subq.l  #1,d0
        add.w   d0,k_top
        bra     redraw

; An item of its menu (D1)
menu_chosen:
        cmp.w   #M_PRINT,d1
        beq.s   print_shown
        cmp.w   #M_ALL,d1
        beq.s   print_all
        bra     none

; ── Printed ─────────────────────────────────────────────────────────────────

; Every program's keys: the rows made of them all for as long as it takes
print_all:
        clr.w   n_rows
        movem.l d7,-(sp)
        moveq   #0,d7
.prog:  cmp.w   n_progs,d7
        bhs.s   .made
        bsr     all_rows
        addq.w  #1,d7
        bra.s   .prog
.made:  movem.l (sp)+,d7
        bsr.s   print_shown
        movem.l d0/a0,-(sp)
        bsr     make_rows
        movem.l (sp)+,d0/a0
        rts

; The rows shown, on the machine's printer: a program's name wide, headings bold, the keys in a
; column of their own; the printout opened, so that the Printer shows it printed
print_shown:
        tst.w   n_rows
        beq     none
        moveq   #0,d1                           ; Print's sheet first (the printer, the pages, the copies)
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        beq     none                            ; (Cancel)
        lea     room,a1
        add.l   #FILE_MAX,a1
        move.l  a1,a3                           ; A3: what is printed, A2 no further than this
        move.l  a1,a2
        add.l   #PRINT_MAX-1024,a2
        lea     prn_head,a0
        bsr     copy_str
        moveq   #0,d7
        lea     rows,a4
.row:   cmp.w   n_rows,d7
        bhs     .sent
        cmp.l   a2,a1
        bhs     .sent
        move.w  (a4),d0
        beq.s   .end                            ; (an empty row)
        cmp.w   #T_NAME,d0
        bne.s   .notname
        lea     prn_name,a0
        bsr     copy_str
        move.l  R_KEYS(a4),a0
        bsr     copy_str
        lea     prn_nameoff,a0
        bsr     copy_str
        bra.s   .end
.notname:
        cmp.w   #T_HEAD,d0
        bne.s   .keys
        lea     prn_bold,a0
        bsr     copy_str
        move.l  R_KEYS(a4),a0
        bsr     copy_str
        lea     prn_boldoff,a0
        bsr     copy_str
        bra.s   .end
.keys:  move.b  #' ',(a1)+
        move.b  #' ',(a1)+
        move.l  R_KEYS(a4),a0
        move.l  a1,d1
        bsr     copy_str
        sub.l   a1,d1                           ; (as wide as the column, a space at least)
        add.l   #28,d1
        bgt.s   .pad
        moveq   #1,d1
.pad:   move.b  #' ',(a1)+
        subq.l  #1,d1
        bgt.s   .pad
        move.l  R_WHAT(a4),a0
        bsr     copy_str
.end:   move.b  #13,(a1)+
        move.b  #10,(a1)+
        lea     R_SIZE(a4),a4
        addq.w  #1,d7
        bra     .row
.sent:  move.b  #12,(a1)+
        move.l  a3,HOST+HOST_ARG0
        move.l  a1,d0
        sub.l   a3,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        move.l  #title,HOST+HOST_ARG0
        move.l  #prn_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi     none
        lea     prn_path,a0                     ; its .prn beside the PDF: opened, in the Printer
.last:  tst.b   (a0)+
        bne.s   .last
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        lea     prn_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts

; Program D7's rows added, all of them (for the paper)
all_rows:
        movem.l d0-d4/a0-a4,-(sp)
        move.w  d7,d0
        mulu.w  #P_SIZE,d0
        lea     progs,a3
        add.l   d0,a3
        tst.w   n_rows
        beq.s   .name
        moveq   #T_BLANK,d0
        bsr     add_row
.name:  moveq   #T_NAME,d0
        move.l  P_NAME(a3),a0
        bsr     add_row
        move.w  P_FIRST(a3),d0
        mulu.w  #L_SIZE,d0
        lea     lines,a4
        add.l   d0,a4
        move.w  P_COUNT(a3),d4
        bra.s   .next
.line:  move.l  L_KEYS(a4),a0
        move.l  L_WHAT(a4),a1
        moveq   #T_KEYS,d0
        cmp.l   #0,a1
        bne.s   .add
        moveq   #T_HEAD,d0
.add:   bsr     add_row
        addq.l  #L_SIZE,a4
.next:  dbf     d4,.line
        movem.l (sp)+,d0-d4/a0-a4
        rts

; The text A0 copied to A1 → A1: its end (its 0)
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

        data

M_PRINT         equ     1
M_ALL           equ     2
        even
menu:   dc.l    txt_menu
        dc.w    M_PRINT
        dc.l    txt_print
        dc.w    M_ALL
        dc.l    txt_printall
        dc.w    -1

title:          dc.b    "Keyboard Shortcuts",0
txt_menu:       dc.b    "List",0
txt_print:      dc.b    "Print",9,"Cmd+P",0
txt_printall:   dc.b    "Print All",9,"Shift+Cmd+P",0
txt_find:       dc.b    "Find",0
txt_none:       dc.b    0
txt_nothing:    dc.b    "Nothing found.",0
txt_nolist:     dc.b    "The list is not there (/system/shortcuts.txt).",0
list_path:      dc.b    "/system/shortcuts.txt",0
own_path:       dc.b    "system/apps/shortcuts.app",0
plain_words:    dc.b    "Arrows",0,"Digits",0,"Letters",0,0
prn_head:       dc.b    27,"@",0
prn_name:       dc.b    27,"W1",27,"E",0
prn_nameoff:    dc.b    27,"F",27,"W0",0
prn_bold:       dc.b    27,"E",0
prn_boldoff:    dc.b    27,"F",0
        even
icon_pic:       incbin  "shortcuts_icon.bin"

        bss
CAP_MAX         equ     48
ni:             ds.l    1                       ; NovaOS's information
fcur:           ds.l    1                       ; the field's cursor
win_w:          ds.w    1
win_h:          ds.w    1
infront:        ds.w    1
follow:         ds.w    1                       ; the program chosen is to be in sight
ltop:           ds.w    1                       ; the first program shown
dragged:        ds.w    1                       ; the scroll bar held: 1 the programs', 2 the keys'
n_progs:        ds.w    1
n_lines:        ds.w    1
n_rows:         ds.w    1
n_found:        ds.w    1
keep:                                           ; (what NovaOS keeps, APP_KEEPSIZE bytes)
k_sel:          ds.w    1                       ; the program chosen
k_from:         ds.w    1                       ; … and the last one that was in front
k_top:          ds.w    1                       ; the first row shown
                ds.b    APP_KEEPSIZE-6
field:          ds.b    QUERY_MAX+2             ; what is typed, and in small letters
query:          ds.b    QUERY_MAX+2
cap:            ds.b    CAP_MAX
prn_path:       ds.b    264
lc_table:       ds.b    256
        even
progs:          ds.b    PROGS_MAX*P_SIZE
lines:          ds.b    LINES_MAX*L_SIZE
rows:           ds.b    ROWS_MAX*R_SIZE
        even
room:                                           ; its memory: the list, then what is printed
