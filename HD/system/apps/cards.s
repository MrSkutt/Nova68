; Cards: a card file, an app (see the manual's Apps), the third of NovaOS's office (after Write and
; Calc): addresses, records, recipes, anything with the same few things written about each.
;
; Each card has the same fields (up to 8: Name, Address, Postcode, City, Phone, Email and Notes on a
; new file): of one line, of several (Notes; menu Field makes any of them so: cards_field.i, cards_note.i), or a
; picture (Cmd+I, or a file dropped on the card: cards_photo.i). The cards are listed at the left by their first field; the one chosen is at the right,
; its fields typed in where they are clicked (Tab and Return go to the next, Shift back, Esc leaves
; them). Letters typed with no field in use find: the list shows only the cards with that text in a
; field. Up and Down choose a card in the list. New (Cmd+N) adds a card, Delete (Cmd+Backspace)
; takes the one chosen away, pressed again at Sure?. Three menus in the bar (MENU_MORE):
; Cards (its file, and what it prints: a list, labels, letters, or the cards with all there is on them), Card
; (New, Delete, and sorting them by the field in use, or the first) and Field, which renames it (or a double-click
; on its name), adds a field and removes one (chosen again to be sure), says which kind it is, one line or
; several (cards_field.i, cards_note.i), and has the card's picture (cards_photo.i). Cmd+Z undoes a change, Shift+Cmd+Z redoes it (typing on in one field is one step).
;
; Cmd+S saves, Shift+Cmd+S saves as, Cmd+O opens: a file of cards is a CSV, its first line the fields'
; names (a .cards, or any .csv: its first 8 columns), or a table of a database (a .base, as Base
; keeps: the table Cards or its first, the database's other tables kept as they are). Cmd+P prints the cards found as a list, the
; menu Cards' Print Labels as labels three across. Unsaved changes are asked about when the window
; closes, and saved when NovaOS makes way for a program (a file without a name in a new one at the
; drive's top, untitled.cards …).
;
; Build:  rmac -p -m68040 -i../../../sdk -o cards.app cards.s

        include "nova68.i"

W               equ     540                     ; its contents' size, at first
H               equ     360
PATH            equ     192
NF              equ     8                       ; fields, at most
FLEN            equ     64                      ; a field's bytes, its 0 too
CARD            equ     (NF*FLEN)
MAX_CARDS       equ     1000
NAME_LEN        equ     32                      ; a field's name, its 0 too
K_LINE          equ     0                       ; a field's kind: a line, in its slot …
K_LINES         equ     1                       ; … several lines, in the pool …
K_PICTURE       equ     2                       ; … or a picture's path, there too
NOTE_MAX        equ     4096                    ; the bytes of one of several lines, its 0 too
NOTE_LH         equ     12                      ; its lines' height
NOTE_LEAST      equ     28                      ; its own, at least
PHOTO_LEAST     equ     64                      ; a picture's place: a third of the card, no less and no more than this
PHOTO_MOST      equ     200
PHOTO_NAME      equ     14                      ; its name, under it
POOL_START      equ     16                      ; the pool's first text (0 is none)
POOL_MAX        equ     $100000
FILE_MAX        equ     (((MAX_CARDS+1)*NF*((2*FLEN)+4))+(2*POOL_MAX))  ; (a field in quotes, each quote two)
LINE_MAX        equ     1200
UNDO_MAX        equ     $600000                 ; the steps undone and redone: the cards as they were
TOP_H           equ     32                      ; the search field and the buttons
LIST_W          equ     180
ROW_H           equ     16
STATUS_H        equ     18
FIELD_H         equ     16
FIELD_GAP       equ     18
LABEL_W         equ     78
CARD_PAD        equ     12
SEARCH_W        equ     170
BTN_H           equ     20
NEW_X           equ     (8+SEARCH_W+10)
NEW_W           equ     56
DEL_X           equ     (NEW_X+NEW_W+6)
DEL_W           equ     64
F_SEARCH        equ     NF                      ; the focus: a field (0–7), the search field, a name
F_NAME          equ     16                      ;   (16 + its field), or none (−1)
PRN_MARGIN      equ     5
PRN_WIDTH       equ     75
PRN_TOP         equ     3
PAGE_LINES      equ     54
LABEL_COLS      equ     25                      ; a label: 25 letters wide, 8 lines high
LABEL_LINES     equ     8
ASK_W           equ     300
ASK_H           equ     92
BTN_W           equ     82
ABTN_H          equ     22

; the place in the keep block (APP_KEEP) of what NovaOS keeps: the file's path first, then
KP_CUR          equ     PATH                    ; W  the card chosen (in the order)

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_BORDER        equ     5
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16
C_SILVER        equ     67                      ; (these stay, whatever the look: a card is a card)
C_BLACK         equ     76
C_RED           equ     (76+(5*30)+(1*5)+1)     ; the colour cube's 5, 1, 1
C_RULE          equ     (76+(3*30)+(4*5)+4)     ; 3, 4, 4: a card's light blue lines
C_SNOW          equ     255
C_FAINT         equ     (76+(2*30)+(2*5)+2)     ; 2, 2, 2: a field's name on it
C_EDGE          equ     (76+(4*30)+(4*5)+3)     ; 4, 4, 3: a field's frame on it

; the keys it uses beyond nova68.i's
KEY_HOME        equ     $4A
KEY_PAGEUP      equ     $4B
KEY_END         equ     $4D
KEY_PAGEDOWN    equ     $4E
KEY_TAB         equ     $2B
KEY_P           equ     $13
KEY_I           equ     $0C

; its menu's items
M_NEW           equ     1
M_DELETE        equ     2
M_OPEN          equ     3
M_SAVE          equ     4
M_SAVEAS        equ     5
M_PRINT         equ     6
M_LABELS        equ     7
M_SORT          equ     8
M_RENAME        equ     9
M_ADD           equ     10
M_REMOVE        equ     11
M_LETTERS       equ     12
M_LINE          equ     13
M_LINES         equ     14
M_PHOTO         equ     15
M_PASTE         equ     16
M_NOPHOTO       equ     17
M_CARDS         equ     18
PICS            equ     8                       ; the pictures kept (../pictures.s)
L_MARGIN        equ     10                      ; a letter: as Write prints it, 65 letters an inch in
L_COLS          equ     65
EXP_MAX         equ     ((NF*NOTE_MAX)+2048)    ; a paragraph, its fields put in; or a card copied
S_OPEN          equ     1                       ; what the file sheet is for
S_SAVE          equ     2
S_LETTER        equ     3
S_PHOTO         equ     4

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    (MAX_CARDS*CARD)+FILE_MAX+UNDO_MAX+POOL_MAX+DB_MEMORY    ; memory after its BSS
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
        move.l  a0,cards
        add.l   #MAX_CARDS*CARD,a0
        move.l  a0,fbuf
        add.l   #FILE_MAX,a0
        move.l  a0,ubuf
        add.l   #UNDO_MAX,a0
        move.l  a0,pool
        add.l   #POOL_MAX,a0                    ; (and a database, for a .base: db.s)
        bsr     db_init
        move.w  #W,win_w
        move.w  #H,win_h
        bsr     geom
        bsr     empty
        tst.l   d7
        beq.s   .new
        tst.b   keep
        beq.s   .new
        bsr     load_doc
        bne.s   .gone
        move.w  keep+KP_CUR,d0                  ; the card it had
        cmp.w   ncards,d0
        bhs.s   .new
        bsr     choose_card
        bra.s   .new
.gone:  clr.b   keep                            ; (no longer there)
        bsr     empty
.new:   bsr     make_title
        bra     none

; No cards, a new file's fields
empty:  movem.l d0-d1/a0-a2,-(sp)
        clr.w   ncards
        move.l  #POOL_START,pool_top
        clr.w   lost
        move.w  #-1,note_card
        lea     names,a1                        ; Name, Address …
        lea     default_names,a0
        lea     kinds,a2
        moveq   #0,d1
.name:  tst.b   (a0)
        beq.s   .named
        bsr     kind_named
        move.w  d0,(a2)+
        moveq   #NAME_LEN,d0
        bsr     copy_n
        lea     NAME_LEN(a1),a1
        addq.w  #1,d1
.skip:  tst.b   (a0)+
        bne.s   .skip
        bra.s   .name
.named: move.w  d1,nfields
        clr.b   search
        clr.w   cur
        clr.w   ltop
        move.w  #-1,focus
        clr.w   modified
        clr.w   sure
        clr.w   removing
        clr.l   msg
        clr.l   u_top                           ; nothing to undo or redo
        move.l  #UNDO_MAX,r_bot
        clr.w   u_kind
        bsr     refind
        movem.l (sp)+,d0-d1/a0-a2
        rts

; A file given (D1 its path, D2 = 1 dropped)
file:   move.l  d1,a2
        tst.l   d2                              ; a picture dropped: the card's
        beq.s   .cards
        move.l  a2,a0
        bsr     is_photo
        beq     photo_use
.cards:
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
close:  tst.w   modified
        beq     none
        move.w  #1,asking
        moveq   #APP_STAY|APP_REDRAW,d0
        rts

; NovaOS makes way for a program: the changes saved
leave:  tst.w   modified
        beq     none
        tst.b   keep
        bne.s   .save
        tst.w   ncards                          ; no file: a new one, if it has cards
        beq     none
        bsr     free_name                       ; → keep
        tst.b   keep
        beq     none
        bsr     save_doc
        beq     none
        clr.b   keep                            ; (not saved: no file after all)
        bra     none
.save:  bsr     save_doc
        bra     none

; keep: a name at the drive's top that no file has, /untitled.cards, /untitled 2.cards … (none, keep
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
.ext:   lea     txt_dotcards,a0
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

; Each frame: what NovaOS keeps, and the cursor blinking in the field in use, in the window in front
tick:   addq.l  #1,frames
        bsr     shown_card                      ; (the card chosen, in the order)
        move.w  d0,keep+KP_CUR
        move.w  d1,d2
        cmp.w   infront,d2
        beq.s   .same
        move.w  d2,infront
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only
.same:  tst.w   d2
        beq     none
        tst.w   focus
        bmi     none
        move.l  frames,d0
        sub.l   t0,d0
        divu.l  #30,d0
        and.w   #1,d0
        cmp.w   blink,d0
        beq     none
        move.w  d0,blink
        bra     redraw_only

; ── Its places ───────────────────────────────────────────────────────────────

; From its size (win_w, win_h): the list's rows, the card's place
geom:   movem.l d0,-(sp)
        move.w  win_h,d0
        sub.w   #TOP_H+STATUS_H,d0
        ext.l   d0
        divs.w  #ROW_H,d0
        tst.w   d0
        bgt.s   .rows
        moveq   #1,d0
.rows:  move.w  d0,rows
        movem.l (sp)+,d0
        rts

; The card shown → D0 its place in the order (−1: none found)
shown_card:
        moveq   #-1,d0
        tst.w   nfound
        beq.s   .done
        moveq   #0,d0
        move.w  cur,d0
        movem.l a0,-(sp)
        lea     found,a0
        add.l   d0,d0
        move.w  (a0,d0.l),d0
        movem.l (sp)+,a0
.done:  rts

; Card D0 (in the order) → A2 its fields
card_at:
        movem.l d0,-(sp)
        and.l   #$FFFF,d0
        mulu.l  #CARD,d0
        move.l  cards,a2
        add.l   d0,a2
        movem.l (sp)+,d0
        rts

; Field D1 (0 to 7) of the card shown → A0 (0: none shown)
field_ptr:
        movem.l d0/a2,-(sp)
        sub.l   a0,a0
        bsr     shown_card
        tst.l   d0
        bmi.s   .done
        bsr     card_at
        bsr     field_at
.done:  movem.l (sp)+,d0/a2
        rts

; After a change: the card chosen in the list's sight, its title as it is
changed:
        move.l  frames,t0
        clr.w   blink
        bsr     make_title
        bra     show_cur

; The row chosen in the list's sight
show_cur:
        movem.l d0,-(sp)
        move.w  cur,d0
        cmp.w   ltop,d0
        bhs.s   .low
        move.w  d0,ltop
.low:   move.w  ltop,d0
        add.w   rows,d0
        cmp.w   cur,d0
        bhi.s   .done
        move.w  cur,d0
        sub.w   rows,d0
        addq.w  #1,d0
        move.w  d0,ltop
.done:  bsr     clamp_list
        movem.l (sp)+,d0
        rts

; The list's first row as far as it may go
clamp_list:
        movem.l d0,-(sp)
        move.w  nfound,d0
        sub.w   rows,d0
        bpl.s   .max
        moveq   #0,d0
.max:   cmp.w   ltop,d0
        bge.s   .low
        move.w  d0,ltop
.low:   tst.w   ltop
        bpl.s   .done
        clr.w   ltop
.done:  movem.l (sp)+,d0
        rts

; The card D0 (in the order) chosen: found again with no search if it is not among those found
choose_card:
        movem.l d0-d2/a0,-(sp)
        move.w  d0,d2
.look:  lea     found,a0
        moveq   #0,d1
.each:  cmp.w   nfound,d1
        bhs.s   .none
        cmp.w   (a0)+,d2
        beq.s   .at
        addq.w  #1,d1
        bra.s   .each
.at:    move.w  d1,cur
        bra.s   .done
.none:  tst.b   search
        beq.s   .done
        clr.b   search
        bsr     refind
        bra.s   .look
.done:  movem.l (sp)+,d0-d2/a0
        rts

; The cards found again: those with the search's text in a field (all if it is empty), in the
; order; the one chosen kept if it still is
refind: movem.l d0-d4/a0-a4,-(sp)
        bsr     search_in                       ; → D4 the one field looked in (or -1), A4 what is looked for
        bsr     shown_card
        move.l  d0,d3                           ; (the one chosen)
        lea     found,a3
        moveq   #0,d2                           ; how many
        moveq   #0,d0
.card:  cmp.w   ncards,d0
        bhs.s   .done
        tst.b   (a4)
        beq.s   .take
        bsr     card_at                         ; any of its fields with it (or the one)
        moveq   #0,d1
        tst.w   d4
        bmi.s   .field
        move.w  d4,d1
.field: cmp.w   nfields,d1
        bhs.s   .next
        move.l  a4,a1
        move.l  d0,-(sp)
        bsr     kind_of                         ; (not in a picture's name)
        cmp.w   #K_PICTURE,d0
        beq.s   .not
        bsr     field_at
        bsr     contains
        movem.l (sp)+,d0                        ; (the flags kept)
        beq.s   .take
.on:    tst.w   d4
        bpl.s   .next
        addq.w  #1,d1
        bra.s   .field
.not:   move.l  (sp)+,d0
        bra.s   .on
.take:  move.w  d0,(a3)+
        addq.w  #1,d2
.next:  addq.w  #1,d0
        bra.s   .card
.done:  move.w  d2,nfound
        clr.w   cur                             ; the one chosen, if it is found
        tst.l   d3
        bmi.s   .kept
        lea     found,a0
        moveq   #0,d0
.find:  cmp.w   d2,d0
        bhs.s   .kept
        cmp.w   (a0)+,d3
        beq.s   .is
        addq.w  #1,d0
        bra.s   .find
.is:    move.w  d0,cur
.kept:  bsr     clamp_list
        movem.l (sp)+,d0-d4/a0-a4
        rts

; The search's text: "name: text" looks only in the field whose name begins with name (City: Lund,
; post: 22) → D4 that field (-1: all of them), A4 the text looked for
search_in:
        movem.l d0-d3/a0-a3,-(sp)
        moveq   #-1,d4
        lea     search,a4
        move.l  a4,a0
.colon: move.b  (a0)+,d0
        beq     .done
        cmp.b   #':',d0
        bne.s   .colon
        lea     search,a2                       ; the word before it, its spaces taken off
.sk:    cmp.b   #' ',(a2)
        bne.s   .cw
        addq.l  #1,a2
        bra.s   .sk
.cw:    lea     sw_buf,a1
        move.l  a0,d1
        subq.l  #1,d1                           ; (the colon)
.cpy:   cmp.l   d1,a2
        bhs.s   .cend
        move.b  (a2)+,(a1)+
        bra.s   .cpy
.cend:  cmp.l   #sw_buf,a1
        beq.s   .done                           ; (nothing before it)
.trim:  cmp.b   #' ',-1(a1)
        bne.s   .term
        subq.l  #1,a1
        bra.s   .trim
.term:  clr.b   (a1)
        moveq   #0,d3                           ; each field's name
.name:  cmp.w   nfields,d3
        bhs.s   .done
        move.l  d3,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a2
        add.l   d0,a2
        lea     sw_buf,a3
        bsr     begins
        beq.s   .found
        addq.w  #1,d3
        bra.s   .name
.found: move.l  d3,d4
.sp:    cmp.b   #' ',(a0)                       ; what is looked for: after the colon
        bne.s   .at
        addq.l  #1,a0
        bra.s   .sp
.at:    move.l  a0,a4
.done:  movem.l (sp)+,d0-d3/a0-a3
        rts

; Z set if the text A2 begins with the text A3, letters taken as sort_key has them
begins: movem.l d0-d2/a0-a1,-(sp)
        move.l  a2,a0
        move.l  a3,a1
.cmp:   tst.b   (a1)
        beq.s   .yes
        tst.b   (a0)
        beq.s   .no
        bsr     sort_key
        move.l  d0,d2
        exg     a0,a1
        bsr     sort_key
        exg     a0,a1
        cmp.l   d0,d2
        beq.s   .cmp
.no:    moveq   #1,d1                           ; (Z clear: movem keeps it)
        movem.l (sp)+,d0-d2/a0-a1
        rts
.yes:   moveq   #0,d1
        movem.l (sp)+,d0-d2/a0-a1
        rts

; Z set (D0 = 0) if the text A0 has the text A1 in it, letters taken as sort_key has them (A as a,
; É as e …); D0 = 1 if not
contains:
        movem.l d1-d2/a0-a3,-(sp)
        move.l  a0,a2                           ; where it is tried from
        move.l  a1,a3
.start: move.l  a2,a0
        move.l  a3,a1
.cmp:   tst.b   (a1)
        beq.s   .yes
        tst.b   (a0)
        beq.s   .no
        bsr     sort_key                        ; the text's letter, the one looked for
        move.l  d0,d2
        exg     a0,a1
        bsr     sort_key
        exg     a0,a1
        cmp.l   d0,d2
        beq.s   .cmp
        move.l  a2,a0                           ; on from the next letter
        bsr     sort_key
        move.l  a0,a2
        tst.b   (a2)
        bne.s   .start
.no:    movem.l (sp)+,d1-d2/a0-a3
        moveq   #1,d0
        rts
.yes:   movem.l (sp)+,d1-d2/a0-a3
        moveq   #0,d0
        rts

; The texts A0, A1 compared by their letters' sort keys, an empty one after the others → D0 < 0, 0,
; > 0 (A0 first, alike, A1 first)
compare:
        movem.l d1-d2/a0-a1,-(sp)
        tst.b   (a0)
        bne.s   .full
        moveq   #0,d0
        tst.b   (a1)
        beq.s   .done
        moveq   #1,d0
        bra.s   .done
.full:  moveq   #-1,d0
        tst.b   (a1)
        beq.s   .done
.each:  bsr     sort_key
        move.l  d0,d2
        exg     a0,a1
        bsr     sort_key
        exg     a0,a1
        sub.l   d0,d2
        bne.s   .differ
        tst.l   d0
        bne.s   .each
        moveq   #0,d0
        bra.s   .done
.differ:
        move.l  d2,d0
.done:  movem.l (sp)+,d1-d2/a0-a1
        rts

; The letter at A0 → D0 its sort key, A0 past it (0 at the text's end, where A0 stays): A to Z as a
; to z, Latin-1's capitals as its small letters, å ä ö after z as in Swedish (æ as ä, ø as ö), é è
; ê ë as e and the like, other letters after all those
sort_key:
        movem.l d1/a1,-(sp)
        moveq   #0,d0
        move.b  (a0),d0
        beq     .done
        addq.l  #1,a0
        cmp.b   #$80,d0
        blo.s   .ascii
        cmp.b   #$C0,d0
        blo.s   .after                          ; (a byte astray)
        cmp.b   #$E0,d0
        bhs.s   .long
        and.w   #$1F,d0                         ; two bytes: its code point
        lsl.w   #6,d0
        move.b  (a0),d1
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .after
        move.b  (a0)+,d1
        and.w   #$3F,d1
        or.w    d1,d0
        cmp.w   #$C0,d0                         ; capitals as small letters (× is not one)
        blo.s   .table
        cmp.w   #$DE,d0
        bhi.s   .table
        cmp.w   #$D7,d0
        beq.s   .table
        add.w   #$20,d0
.table: lea     key_table,a1
.look:  move.w  (a1)+,d1
        beq.s   .after
        cmp.w   d1,d0
        beq.s   .found
        addq.l  #2,a1
        bra.s   .look
.found: move.w  (a1),d0
        bra.s   .done
.long:  move.b  (a0),d1                         ; three or four bytes: after the rest
        and.b   #$C0,d1
        cmp.b   #$80,d1
        bne.s   .big
        addq.l  #1,a0
        bra.s   .long
.big:   add.w   #$1000,d0
        bra.s   .done
.after: add.w   #$100,d0
        bra.s   .done
.ascii: cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #'a'-'A',d0
.done:  movem.l (sp)+,d1/a1
        rts

; D0's letter: A to Z as a to z
lower:  cmp.b   #'A',d0
        blo.s   .done
        cmp.b   #'Z',d0
        bhi.s   .done
        add.b   #'a'-'A',d0
.done:  rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     geom
        bsr     clamp_list
        bsr     draw_top
        bsr     draw_list
        bsr     draw_card
        bsr     draw_status
        tst.w   asking
        beq.s   .done
        bsr     draw_ask
.done:  moveq   #0,d0
        rts

; The search field (what to find, dim, when it is empty), New and Delete (Sure? when pressed once)
draw_top:
        lea     search,a0
        moveq   #F_SEARCH,d0
        bsr     cursor_for                      ; → D5
        moveq   #8,d1
        moveq   #7,d2
        move.l  #SEARCH_W,d3
        moveq   #FIELD_H,d4
        rom     ROM_GUIFIELD
        tst.b   search
        bne.s   .buttons
        cmp.w   #F_SEARCH,focus
        beq.s   .buttons
        lea     txt_find,a0
        moveq   #14,d1
        moveq   #11,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.buttons:
        lea     txt_new,a0
        move.l  #NEW_X,d1
        moveq   #7,d2
        moveq   #NEW_W,d3
        moveq   #BTN_H,d4
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        lea     txt_delete,a0
        tst.w   sure
        beq.s   .del
        lea     txt_sure,a0
.del:   move.l  #DEL_X,d1
        moveq   #DEL_W,d3
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        moveq   #0,d1                           ; a line under them
        moveq   #TOP_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The cursor for the field D0 (its text A0) as GuiField takes it → D5: −1 if it is not the one in
; use, or it blinks out
cursor_for:
        moveq   #-1,d5
        cmp.w   focus,d0
        bne.s   .done
        tst.w   infront
        beq.s   .done
        tst.w   blink
        bne.s   .done
        bsr     letters                         ; (no further than its end)
        move.l  fcur,d5
        bmi.s   .end
        cmp.l   d0,d5
        bls.s   .done
.end:   move.l  d0,d5
.done:  rts

; The letters in the text A0 → D0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.each:  move.b  (a0)+,d1
        beq.s   .done
        cmp.b   #10,d1                          ; (a note's first line)
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .each
        addq.l  #1,d0
        bra.s   .each
.done:  movem.l (sp)+,d1/a0
        rts

; The list at the left: each card found by its first field, the one chosen lit
draw_list:
        moveq   #0,d1
        moveq   #TOP_H,d2
        move.l  #LIST_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_WHITE,d5
        rom     ROM_GFXFILL
        moveq   #0,d7                           ; each row shown
.row:   cmp.w   rows,d7
        bhs     .line
        moveq   #0,d6
        move.w  ltop,d6
        add.w   d7,d6
        cmp.w   nfound,d6
        bhs     .line
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        move.l  a2,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_noname,a0
.named: moveq   #0,d1
        moveq   #0,d2
        move.w  d7,d2
        mulu.w  #ROW_H,d2
        add.w   #TOP_H,d2
        move.l  #LIST_W-1,d3
        moveq   #ROW_H,d4
        moveq   #0,d5
        btst    #0,d6
        beq.s   .plain
        moveq   #2,d5
.plain: cmp.w   cur,d6
        bne.s   .draw
        moveq   #1,d5
.draw:  rom     ROM_GUILISTROW
        addq.w  #1,d7
        bra     .row
.line:  move.l  #LIST_W-1,d1                    ; a line at its right
        moveq   #TOP_H,d2
        moveq   #1,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        rts

; The card chosen at the right: an index card, its fields' names and its fields
draw_card:
        move.l  #LIST_W,d1                      ; the ground
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   #LIST_W,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #TOP_H+STATUS_H,d4
        moveq   #C_TRACK,d5
        rom     ROM_GFXFILL
        bsr.s   clip_card
        bsr.s   draw_card_on
        moveq   #0,d1
        moveq   #0,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        rom     ROM_GFXCLIP
        rts
; Drawn on the card's side only, and no further down than the foot
clip_card:
        movem.l d0-d4,-(sp)
        move.l  #LIST_W,d1
        moveq   #TOP_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #0,d4
        move.w  win_h,d4
        sub.w   #STATUS_H,d4
        rom     ROM_GFXCLIP
        movem.l (sp)+,d0-d4
        rts
draw_card_on:
        bsr     shown_card
        tst.l   d0
        bmi     .nocard
        move.l  #LIST_W+CARD_PAD,d1             ; the card: white, a red line under its first field,
        moveq   #TOP_H+CARD_PAD,d2              ; blue ones under the others
        moveq   #0,d3
        move.w  win_w,d3
        sub.w   #LIST_W+(2*CARD_PAD),d3
        bsr     card_high                       ; → D4
        movem.l d1-d4,-(sp)
        move.l  #C_SNOW,d5
        rom     ROM_GFXFILL
        moveq   #C_BORDER,d5
        rom     ROM_GFXFRAME
        movem.l (sp)+,d1-d4
        bsr     card_look                       ; (its fields black on white, whatever the look)
        move.w  #-1,photo_no_f                  ; (its picture: not yet)
        moveq   #0,d6                           ; each field
.field: cmp.w   nfields,d6
        bhs     .fields
        movem.l d1-d4,-(sp)
        move.l  d6,d1
        bsr     kind_of
        cmp.w   #K_PICTURE,d0                   ; (the picture after the others, over their lines)
        beq     .drawn
        bsr     field_high                      ; its line, under it, as far as it goes
        bsr     field_place
        add.w   d0,d2
        addq.w  #1,d2
        move.w  win_w,d0
        sub.w   #LIST_W+(2*CARD_PAD)+20+LABEL_W,d0
        cmp.w   d0,d3
        beq.s   .wide
        subq.w  #7,d3                           ; (beside the picture: not in under it)
.wide:  add.w   #LABEL_W+18,d3
        move.l  #LIST_W+CARD_PAD+1,d1
        moveq   #1,d4
        move.l  #C_RULE,d5
        tst.w   d6
        bne.s   .rule
        move.l  #C_RED,d5
.rule:  rom     ROM_GFXFILL
.name:  lea     names,a0                        ; its name, at the right of its place
        move.l  d6,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a0
        move.l  d6,d0
        add.w   #F_NAME,d0
        cmp.w   focus,d0
        beq.s   .rename
        moveq   #0,d1
        rom     ROM_GFXTEXTW
        move.l  d6,d1
        bsr     field_place
        cmp.w   photo_no_f,d6
        beq.s   .under
        sub.l   d0,d1
        subq.l  #8,d1
        addq.w  #3,d2
        bra.s   .named
.under: add.l   d3,d2                           ; (the picture's: under it, in the middle)
        addq.l  #3,d2
        sub.l   d0,d3
        asr.l   #1,d3
        add.l   d3,d1
.named:
        move.l  #C_FAINT,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra.s   .value
.rename:
        bsr     cursor_for                      ; (its name in a field, being renamed)
        move.l  d6,d1
        bsr     field_place
        cmp.w   photo_no_f,d6
        beq.s   .below
        sub.l   #LABEL_W,d1
        move.l  #LABEL_W-6,d3
        bra.s   .typed
.below: add.l   d3,d2
.typed: moveq   #FIELD_H,d4
        rom     ROM_GUIFIELD
.value: move.l  d6,d1                           ; its field
        bsr     kind_of
        beq.s   .line
        cmp.w   #K_PICTURE,d0
        beq.s   .drawn
        bsr     note_draw
        bra.s   .drawn
.line:  bsr     field_ptr
        move.l  d6,d0
        bsr     cursor_for
        move.l  d6,d1
        bsr     field_place
        moveq   #FIELD_H,d4
        rom     ROM_GUIFIELD
.drawn: movem.l (sp)+,d1-d4
        cmp.w   photo_no_f,d6
        beq.s   .fields
        addq.w  #1,d6
        bra     .field
.fields:
        tst.w   photo_no_f                      ; the picture and its name last
        bpl.s   .last
        bsr     photo_field
        move.w  d1,photo_no_f
        bmi.s   .last
        bsr     photo_draw
        move.l  d1,d6
        movem.l d1-d4,-(sp)
        bra     .name
.last:  bra     window_look
.nocard:
        lea     txt_nocards,a0                  ; none: what to do
        tst.w   ncards
        beq.s   .say
        lea     txt_nonefound,a0
.say:   move.l  #LIST_W+CARD_PAD+8,d1
        moveq   #TOP_H+CARD_PAD+8,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.done:  rts

; The ROM's colours for what is drawn on the card (a card is white in any look, so its fields are
; too, and their text black), and the look's again after it
card_look:
        movem.l d0/a0-a1,-(sp)
        sub.l   a0,a0
        rom     ROM_GUITHEME                    ; → D0 the colours it draws with
        move.l  d0,a0
        lea     look_kept,a1
        move.l  (a0),(a1)+
        move.l  4(a0),(a1)
        lea     look_kept,a0
        lea     look_card,a1
        move.l  (a0)+,(a1)+
        move.l  (a0),(a1)
        lea     look_card,a0
        move.b  #C_BLACK,TH_TEXT(a0)
        move.b  #C_FAINT,TH_TEXTDIM(a0)
        move.b  #C_SNOW,TH_WINDOW(a0)
        move.b  #C_EDGE,TH_SHADE(a0)
        rom     ROM_GUITHEME
        movem.l (sp)+,d0/a0-a1
        rts
window_look:
        movem.l d0/a0,-(sp)
        lea     look_kept,a0
        rom     ROM_GUITHEME
        movem.l (sp)+,d0/a0
        rts

; The foot: a message, or which card of how many
draw_status:
        moveq   #0,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        lea     status_buf,a1
        clr.b   (a1)
        move.l  msg,d0
        beq.s   .where
        move.l  d0,a0
        bsr     append
        bra     .draw
.where: tst.w   nfound                          ; Card 3 of 12, or 2 of 5 found
        beq     .draw
        moveq   #0,d1                           ; (the picture in use: its name first)
        move.w  focus,d1
        cmp.w   #NF,d1
        bhs.s   .card
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        bne.s   .card
        bsr     field_ptr
        cmp.l   #0,a0
        beq.s   .card
        tst.b   (a0)
        beq.s   .card
        move.l  a1,a2
        lea     photo_name,a1
        bsr     pic_beside
        move.l  a1,a0
        move.l  a2,a1
        move.l  #100,d0
        bsr     copy_n
.pend:  tst.b   (a1)+
        bne.s   .pend
        subq.l  #1,a1
        lea     txt_dash,a0
        bsr     append
.card:
        lea     txt_card,a0
        bsr     append
        moveq   #0,d0
        move.w  cur,d0
        addq.l  #1,d0
        bsr     number
        lea     txt_of,a0
        bsr     append
        moveq   #0,d0
        move.w  nfound,d0
        bsr     number
        tst.b   search
        beq.s   .draw
        lea     txt_found,a0
        bsr     append
.draw:  lea     status_buf,a0
        moveq   #8,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.w   #STATUS_H-5,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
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
        add.w   #ASK_H-ABTN_H-14,d2
        moveq   #BTN_W,d3
        moveq   #ABTN_H,d4
        rts

; ── Pressed ─────────────────────────────────────────────────────────────────

press:  tst.w   asking
        bne     ask_press
        move.l  d1,d5                           ; the point
        move.l  d2,d6
        move.l  d3,d7                           ; the keys held
        clr.l   msg
        clr.w   removing
        clr.w   fresh
        cmp.w   #TOP_H,d6
        blt     top_press
        move.w  win_h,d0
        sub.w   #STATUS_H,d0
        cmp.w   d0,d6
        bge     none
        clr.w   sure
        cmp.w   #LIST_W,d5
        blt     list_press
        bsr     photo_hit                       ; the picture, or its name
        cmp.w   #1,d0
        beq     photo_press
        cmp.w   #2,d0
        beq     .label
        moveq   #0,d4                           ; a field's name (double-click: renamed), or a field
.each:  cmp.w   nfields,d4
        bhs     .nothing
        move.l  d4,d1
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .next
        bsr     field_high
        bsr     field_place
        cmp.w   d2,d6
        blt.s   .next
        add.w   d0,d2
        cmp.w   d2,d6
        bge.s   .next
        cmp.w   d1,d5
        bge.s   .field
.label: btst    #4,d7
        beq     redraw_only
        move.l  d4,d0
        bra     rename_field
.field: move.l  d4,d1
        bsr     field_ptr
        cmp.l   #0,a0
        beq     none
        bsr     kind_of
        bne     note_press
        move.l  d5,d6                           ; (the press's x)
        move.l  d4,d0
        bsr     drawn_cursor
        move.w  d4,focus
        move.l  d4,d1
        bsr     field_place
        move.l  d6,d2
        bra     field_hit
.next:  addq.w  #1,d4
        bra.s   .each
.nothing:
        move.w  #-1,focus
        bra     redraw_only

; The cursor the field D0 (its text A0) was drawn with, its blinking aside → D5 (−1: not in use)
drawn_cursor:
        moveq   #-1,d5
        cmp.w   focus,d0
        bne.s   .done
        move.l  d0,-(sp)
        bsr     letters
        move.l  fcur,d5
        bmi.s   .end
        cmp.l   d0,d5
        bls.s   .kept
.end:   move.l  d0,d5
.kept:  move.l  (sp)+,d0
.done:  rts

; The field A0 (at x D1, width D3, drawn with the cursor D5) pressed at x D2: its cursor there
field_hit:
        rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only

; The band at the top pressed: the search field, New, Delete
top_press:
        cmp.w   #8+SEARCH_W,d5
        bge.s   .buttons
        clr.w   sure
        move.l  d5,d6                           ; (the press's x)
        lea     search,a0
        moveq   #F_SEARCH,d0
        bsr     drawn_cursor
        move.w  #F_SEARCH,focus
        moveq   #8,d1
        move.l  d6,d2
        move.l  #SEARCH_W,d3
        bra     field_hit
.buttons:
        move.l  #NEW_X,d1
        moveq   #7,d2
        moveq   #NEW_W,d3
        moveq   #BTN_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        bne     new_card
        move.l  #DEL_X,d1
        moveq   #DEL_W,d3
        rom     ROM_GUIHIT
        tst.l   d0
        bne     delete_card
        bra     none

; The list pressed: the card there chosen
list_press:
        move.w  #-1,focus
        moveq   #0,d0
        move.w  d6,d0
        sub.w   #TOP_H,d0
        divu.w  #ROW_H,d0
        add.w   ltop,d0
        cmp.w   nfound,d0
        bhs     redraw_only
        move.w  d0,cur
        btst    #4,d7                           ; a double-click: its first field
        beq     redraw
        clr.w   focus
        move.l  #-1,fcur
        bra     redraw

; The wheel: the list, three rows a step
wheel:  bsr     note_wheel                      ; (over a note: its lines)
        bne     redraw_only
        muls.w  #3,d1
        add.w   d1,ltop
        bsr     clamp_list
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

key:    tst.w   asking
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
        btst    #3,d3                           ; Cmd and another: its own (not the field's C, X, V)
        beq.s   .field
        cmp.w   #KEY_C,d2
        beq.s   .field
        cmp.w   #KEY_X,d2
        beq.s   .field
        cmp.w   #KEY_V,d2
        beq.s   .field
        cmp.w   #KEY_LEFT,d2
        beq.s   .field
        cmp.w   #KEY_RIGHT,d2
        beq.s   .field
        bra     cmd_key
.field: move.w  focus,d0
        bmi     list_key
        cmp.w   #NF,d0                          ; several lines, a picture: as they have it
        bhs.s   .one
        move.l  d1,-(sp)
        move.w  d0,d1
        bsr     kind_of
        movem.l (sp)+,d1                        ; (the flags kept)
        beq.s   .kind
        cmp.w   #K_LINES,d0
        beq     note_key
        bra     photo_key
.kind:  move.w  focus,d0
.one:   bsr     focus_text                      ; → A0 its text, D4 its room
        cmp.l   #0,a0
        beq     none
        movem.l d0/a0-a1,-(sp)                  ; (as it was: a step undone)
        lea     u_old,a1
        moveq   #FLEN-1,d0
.old:   move.b  (a0)+,(a1)+
        dbf     d0,.old
        movem.l (sp)+,d0/a0-a1
        tst.w   fresh                           ; a name to be renamed: the first letter typed
        beq.s   .typed                          ; replaces it, another key keeps it
        clr.w   fresh
        move.b  d3,d0
        and.b   #%1010,d0
        bne.s   .typed
        cmp.l   #32,d1
        blo.s   .typed
        clr.b   (a0)
        move.l  #-1,fcur
.typed:
        movem.l d1-d3,-(sp)
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        movem.l (sp)+,d1-d3
        tst.l   d0
        bmi     key_other
        move.l  d0,d1
        and.l   #$FFFF,d0
        move.l  d0,fcur
        move.l  frames,t0
        clr.w   blink
        btst    #16,d1                          ; changed
        beq     redraw_only
        clr.w   sure
        cmp.w   #F_SEARCH,focus                 ; the search: found again
        bne.s   .card
        bsr     refind
        bra     redraw
.card:  bsr     typed_step
        move.w  #1,modified                     ; a card's field or a field's name
        bsr     make_title
        bra     redraw_only
key_other:                                      ; not one a field takes
        cmp.w   #KEY_ESC,d2                     ; Esc: no field (the search: emptied)
        bne.s   .tab
        cmp.w   #F_SEARCH,focus
        bne.s   .leave
        tst.b   search
        beq.s   .leave
        clr.b   search
        clr.l   fcur
        bsr     refind
        bra     redraw
.leave: move.w  #-1,focus
        clr.w   u_kind
        bra     redraw_only
.tab:   cmp.w   #KEY_TAB,d2                     ; Tab, Return: the next field (Shift: back)
        beq.s   .next
        cmp.w   #KEY_RETURN,d2
        beq.s   .next
        cmp.w   #KEY_ENTER,d2
        beq.s   .next
        cmp.w   #F_SEARCH,focus                 ; Up and Down in the search: the list
        bne     none
        bra     list_key
.next:  move.w  focus,d0
        cmp.w   #F_NAME,d0                      ; a name: done
        bhs.s   .leave
        cmp.w   #F_SEARCH,d0                    ; the search: the card's first field
        bne.s   .step
        bsr     shown_card
        tst.l   d0
        bmi.s   .leave
        moveq   #0,d0
        bra.s   .to
.step:  btst    #0,d3
        bne.s   .back
        addq.w  #1,d0
        cmp.w   nfields,d0
        blo.s   .to
        moveq   #0,d0
        bra.s   .to
.back:  subq.w  #1,d0
        bpl.s   .to
        move.w  nfields,d0
        subq.w  #1,d0
.to:    move.w  d0,focus
        clr.w   u_kind
        move.l  #-1,fcur
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only

; ── Undone, redone ──────────────────────────────────────────────────────────

; A field typed in (u_old as it was): a step, unless typing goes on in the same field of the same card
typed_step:
        movem.l d0-d4/a0-a2,-(sp)
        bsr     shown_card
        cmp.w   #1,u_kind
        bne.s   .new
        cmp.w   u_card,d0
        bne.s   .new
        move.w  focus,d1
        cmp.w   u_focus,d1
        beq.s   .done
.new:   move.w  d0,u_card
        move.w  focus,d0
        move.w  d0,u_focus
        bsr     focus_text                      ; (as it was put back a moment, kept, then as it is)
        lea     u_new,a1
        move.l  a0,a2
        moveq   #FLEN-1,d0
.keep:  move.b  (a2)+,(a1)+
        dbf     d0,.keep
        lea     u_old,a1
        move.l  a0,a2
        move.l  d4,d0
        subq.l  #1,d0
.back:  move.b  (a1)+,(a2)+
        dbf     d0,.back
        bsr     remember
        lea     u_new,a1
        move.l  a0,a2
        move.l  d4,d0
        subq.l  #1,d0
.again: move.b  (a1)+,(a2)+
        dbf     d0,.again
        move.w  #1,u_kind
.done:  movem.l (sp)+,d0-d4/a0-a2
        rts

; Before a change: the cards as they are kept to come back to (and nothing to redo)
remember:
        movem.l d0-d2/a0-a2,-(sp)
        move.l  fbuf,a0
        bsr     snap_write
        move.l  #UNDO_MAX,r_bot
        bsr     push_undo
        clr.w   u_kind
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The cards as they are at A0: its bytes (a long), how many cards and fields, the one chosen, the
; fields' names and kinds, the cards, the pool
snap_write:
        movem.l d0/a0-a2,-(sp)
        move.l  a0,a2
        addq.l  #4,a0
        move.w  ncards,(a0)+
        move.w  nfields,(a0)+
        move.w  cur,(a0)+
        lea     names,a1
        move.w  #(NF*NAME_LEN/2)-1,d0
.nm:    move.w  (a1)+,(a0)+
        dbf     d0,.nm
        lea     kinds,a1
        moveq   #NF-1,d0
.kd:    move.w  (a1)+,(a0)+
        dbf     d0,.kd
        move.l  pool_top,(a0)+
        move.l  cards,a1
        moveq   #0,d0
        move.w  ncards,d0
        mulu.l  #CARD/4,d0
        bra.s   .cn
.cp:    move.l  (a1)+,(a0)+
.cn:    subq.l  #1,d0
        bpl.s   .cp
        move.l  pool,a1
        move.l  pool_top,d0
        lsr.l   #2,d0
.pl:    move.l  (a1)+,(a0)+
        subq.l  #1,d0
        bne.s   .pl
        move.l  a0,d0
        sub.l   a2,d0
        move.l  d0,(a2)
        movem.l (sp)+,d0/a0-a2
        rts

; The cards put back as they were kept at A0
snap_read:
        movem.l d0/a0-a1,-(sp)
        addq.l  #4,a0
        move.w  (a0)+,ncards
        move.w  (a0)+,nfields
        move.w  (a0)+,cur
        lea     names,a1
        move.w  #(NF*NAME_LEN/2)-1,d0
.nm:    move.w  (a0)+,(a1)+
        dbf     d0,.nm
        lea     kinds,a1
        moveq   #NF-1,d0
.kd:    move.w  (a0)+,(a1)+
        dbf     d0,.kd
        move.l  (a0)+,pool_top
        move.l  cards,a1
        moveq   #0,d0
        move.w  ncards,d0
        mulu.l  #CARD/4,d0
        bra.s   .cn
.cp:    move.l  (a0)+,(a1)+
.cn:    subq.l  #1,d0
        bpl.s   .cp
        move.l  pool,a1
        move.l  pool_top,d0
        lsr.l   #2,d0
.pl:    move.l  (a0)+,(a1)+
        subq.l  #1,d0
        bne.s   .pl
        movem.l (sp)+,d0/a0-a1
        rts

; The cards kept at A0 onto the steps undone: after the others, its size after it (the oldest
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

; The cards kept at A0 onto the steps to redo: before the others, from the top down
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
        addq.l  #4,d2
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

; Cmd+Z: the cards as they were before the last change (as they are now, to be redone)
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
undone: clr.w   u_kind
        clr.w   sure
        clr.w   removing
        move.w  #-1,focus
        move.w  cur,d3                          ; the one chosen, if it is still there
        bsr     refind
        cmp.w   nfound,d3
        blo.s   .cur
        move.w  nfound,d3
        subq.w  #1,d3
        bpl.s   .cur
        moveq   #0,d3
.cur:   move.w  d3,cur
        move.w  #1,modified
        bsr     changed
        bra     redraw

; The text in use (focus D0) → A0 it, D4 its room (A0 0: none)
focus_text:
        cmp.w   #F_SEARCH,d0
        bne.s   .name
        lea     search,a0
        moveq   #FLEN,d4
        rts
.name:  cmp.w   #F_NAME,d0
        blo.s   .field
        sub.w   #F_NAME,d0
        and.l   #$FFFF,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
        moveq   #NAME_LEN,d4
        rts
.field: move.l  d1,-(sp)
        move.w  d0,d1
        bsr     field_ptr
        move.l  (sp)+,d1
        moveq   #FLEN,d4
        rts

; Keys with no field in use: Up and Down, Home, End, Page Up and Down choose in the list; a letter
; finds; Return goes to the card's first field
list_key:
        btst    #3,d3                           ; Cmd+C: the card as text
        beq.s   .keys
        cmp.w   #KEY_C,d2
        beq     copy_card
        cmp.w   #KEY_V,d2
        beq     photo_vkey
.keys:  moveq   #0,d0
        move.w  cur,d0
        cmp.w   #KEY_UP,d2
        bne.s   .down
        subq.w  #1,d0
        bra.s   .move
.down:  cmp.w   #KEY_DOWN,d2
        bne.s   .home
        addq.w  #1,d0
        bra.s   .move
.home:  cmp.w   #KEY_HOME,d2
        bne.s   .end
        moveq   #0,d0
        bra.s   .move
.end:   cmp.w   #KEY_END,d2
        bne.s   .pgup
        move.w  nfound,d0
        subq.w  #1,d0
        bra.s   .move
.pgup:  cmp.w   #KEY_PAGEUP,d2
        bne.s   .pgdn
        sub.w   rows,d0
        bra.s   .move
.pgdn:  cmp.w   #KEY_PAGEDOWN,d2
        bne.s   .ret
        add.w   rows,d0
.move:  tst.w   nfound
        beq     none
        tst.w   d0
        bpl.s   .low
        moveq   #0,d0
.low:   cmp.w   nfound,d0
        blo.s   .set
        move.w  nfound,d0
        subq.w  #1,d0
.set:   move.w  d0,cur
        clr.w   sure
        bra     redraw
.ret:   cmp.w   #F_SEARCH,focus                 ; (in the search: only the list)
        beq     none
        cmp.w   #KEY_RETURN,d2
        bne.s   .letter
        bsr     shown_card
        tst.l   d0
        bmi     none
        clr.w   focus
        move.l  #-1,fcur
        bra     redraw_only
.letter:
        move.b  d3,d0                           ; a letter (no Ctrl, no Cmd): the search, from it
        and.b   #%1010,d0
        bne     none
        cmp.l   #32,d1
        blo     none
        move.w  #F_SEARCH,focus
        clr.b   search
        clr.l   fcur
        lea     search,a0
        moveq   #FLEN,d4
        moveq   #0,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi     none
        and.l   #$FFFF,d0
        move.l  d0,fcur
        bsr     refind
        bra     redraw

; Cmd+C with no field in use: the card shown onto the clipboard as text, a line each field that is
; not empty (a postcode and its city on one), an address to paste in Write
copy_card:
        bsr     shown_card
        tst.l   d0
        bmi     none
        bsr     card_at
        lea     exp_buf,a1
        moveq   #0,d1
.f:     cmp.w   nfields,d1
        bhs.s   .put
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .n
        bsr     field_at
        tst.b   (a0)
        beq.s   .n
        bsr     is_postcode
        bne.s   .one
        bsr     append
        move.b  #' ',(a1)+
        addq.w  #1,d1
        bsr     field_at
.one:   bsr     append
        move.b  #10,(a1)+
.n:     addq.w  #1,d1
        bra.s   .f
.put:   move.l  a1,d1
        lea     exp_buf,a0
        sub.l   a0,d1
        move.l  a0,HOST+HOST_ARG0
        move.l  d1,HOST+HOST_ARG1
        move.l  #HOST_CLIPPUT,HOST+HOST_CMD
        move.l  #txt_copied,msg
        bra     redraw_only

; Keys with Cmd (D2 the key, D3 those held)
cmd_key:
        cmp.w   #KEY_Z,d2                       ; Cmd+Z undoes, Shift redoes
        bne.s   .sav
        btst    #0,d3
        bne     do_redo
        bra     do_undo
.sav:   cmp.w   #KEY_S,d2
        bne.s   .o
        btst    #0,d3
        bne     save_sheet
        bra     do_save
.o:     cmp.w   #KEY_O,d2
        beq     open_sheet
        cmp.w   #KEY_P,d2
        beq     print_list
        cmp.w   #KEY_N,d2
        beq     new_card
        cmp.w   #KEY_I,d2
        beq     photo_sheet
        cmp.w   #KEY_BACKSPACE,d2
        beq     delete_card
        cmp.w   #KEY_F,d2                       ; Cmd+F: the search
        bne.s   .up
        move.w  #F_SEARCH,focus
        move.l  #-1,fcur
        bra     redraw_only
.up:    cmp.w   #KEY_UP,d2
        beq     list_key
        cmp.w   #KEY_DOWN,d2
        beq     list_key
        bra     none

; An item of its menu
menu_chosen:
        clr.l   msg
        cmp.w   #M_REMOVE,d1
        beq.s   .remove
        clr.w   removing
.remove:
        cmp.w   #M_NEW,d1
        beq     new_card
        cmp.w   #M_DELETE,d1
        beq     delete_card
        cmp.w   #M_OPEN,d1
        beq     open_sheet
        cmp.w   #M_SAVE,d1
        beq     do_save
        cmp.w   #M_SAVEAS,d1
        beq     save_sheet
        cmp.w   #M_PRINT,d1
        beq     print_list
        cmp.w   #M_LABELS,d1
        beq     print_labels
        cmp.w   #M_LETTERS,d1
        beq     letter_sheet
        cmp.w   #M_CARDS,d1
        beq     print_cards
        cmp.w   #M_SORT,d1
        beq     sort_cards
        cmp.w   #M_RENAME,d1
        beq.s   .rename
        cmp.w   #M_ADD,d1
        beq     add_field
        cmp.w   #M_REMOVE,d1
        beq     remove_field
        moveq   #K_LINE,d2
        cmp.w   #M_LINE,d1
        beq     set_kind
        moveq   #K_LINES,d2
        cmp.w   #M_LINES,d1
        beq     set_kind
        cmp.w   #M_PHOTO,d1
        beq     photo_sheet
        cmp.w   #M_PASTE,d1
        beq     photo_paste
        cmp.w   #M_NOPHOTO,d1
        beq     photo_remove
        bra     none
.rename:
        bsr     field_in_use
        bra     rename_field

; The field in use → D0 (its name's, being renamed: it; none: the first)
field_in_use:
        moveq   #0,d0
        move.w  focus,d0
        bmi.s   .first
        cmp.w   #F_NAME,d0
        blo.s   .field
        sub.w   #F_NAME,d0
        rts
.field: cmp.w   #F_SEARCH,d0
        bne.s   .done
.first: moveq   #0,d0
.done:  rts

; ── What is done ─────────────────────────────────────────────────────────────

; A new card, empty, after the others: chosen, its first field in use
new_card:
        clr.w   sure
        move.w  ncards,d0
        cmp.w   #MAX_CARDS,d0
        bhs     beep_none
        bsr     remember
        bsr     card_at
        move.l  a2,a0
        move.w  #(CARD/4)-1,d1
.clear: clr.l   (a0)+
        dbf     d1,.clear
        addq.w  #1,ncards
        clr.b   search
        bsr     refind
        bsr     choose_card
        clr.w   focus
        clr.l   fcur
        move.w  #1,modified
        bra     redraw

; Delete: pressed once, Sure?; again, the card chosen taken away
delete_card:
        bsr     shown_card
        tst.l   d0
        bmi     beep_none
        tst.w   sure
        bne.s   .sure
        move.w  #1,sure
        bra     redraw_only
.sure:  clr.w   sure
        bsr     remember
        move.l  d0,d2                           ; the cards after it moved down
        bsr     card_at
        move.l  a2,a1
        lea     CARD(a2),a0
        move.w  ncards,d1
        sub.w   d0,d1
        subq.w  #1,d1
        mulu.w  #CARD/4,d1
        bra.s   .mn
.move:  move.l  (a0)+,(a1)+
.mn:    subq.l  #1,d1
        bpl.s   .move
        subq.w  #1,ncards
        move.w  cur,d3                          ; the one after it chosen (or the last)
        bsr     refind
        cmp.w   nfound,d3
        blo.s   .cur
        move.w  nfound,d3
        subq.w  #1,d3
        bpl.s   .cur
        moveq   #0,d3
.cur:   move.w  d3,cur
        move.w  #-1,focus
        move.w  #1,modified
        bra     redraw

; Sort: the cards in the order of the field in use (or the first), as sort_key has its letters,
; those alike as they were, empty ones last; the card chosen stays chosen
sort_cards:
        tst.w   ncards
        beq     redraw_only
        bsr     remember
        bsr     field_in_use
        move.l  d0,d7
        bsr     shown_card                      ; the one chosen remembered by what is on it
        move.l  d0,d6
        bmi.s   .order
        bsr     card_at
        move.l  a2,a0
        lea     sort_buf,a1
        move.w  #(CARD/4)-1,d1
.keep:  move.l  (a0)+,(a1)+
        dbf     d1,.keep
.order: lea     order,a3                        ; their numbers in order: each put in among those
        moveq   #0,d5                           ; before it
.ins:   cmp.w   ncards,d5
        bhs.s   .sorted
        move.w  d5,d4                           ; where it goes
.down:  tst.w   d4
        beq.s   .put
        move.w  -2(a3,d4.w*2),d0                ; the one before it: does it come after?
        bsr     card_at
        move.l  d7,d1
        bsr     field_at
        move.l  a0,a1
        move.w  d5,d0
        bsr     card_at
        bsr     field_at
        bsr     compare
        tst.l   d0
        bge.s   .put
        move.w  -2(a3,d4.w*2),(a3,d4.w*2)
        subq.w  #1,d4
        bra.s   .down
.put:   move.w  d5,(a3,d4.w*2)
        addq.w  #1,d5
        bra.s   .ins
.sorted:
        move.l  fbuf,a1                         ; the cards in that order, through fbuf
        moveq   #0,d5
.copy:  cmp.w   ncards,d5
        bhs.s   .back
        move.w  (a3,d5.w*2),d0
        bsr     card_at
        move.w  #(CARD/4)-1,d1
.cc:    move.l  (a2)+,(a1)+
        dbf     d1,.cc
        addq.w  #1,d5
        bra.s   .copy
.back:  move.l  fbuf,a0
        move.l  cards,a1
        move.w  ncards,d1
        mulu.w  #CARD/4,d1
        bra.s   .bn
.bc:    move.l  (a0)+,(a1)+
.bn:    subq.l  #1,d1
        bpl.s   .bc
        bsr     refind
        tst.l   d6                              ; the one chosen found again
        bmi.s   .done
        moveq   #0,d0
.find:  cmp.w   ncards,d0
        bhs.s   .done
        bsr     card_at
        move.l  a2,a0
        lea     sort_buf,a1
        move.w  #(CARD/4)-1,d1
.same:  cmpm.l  (a0)+,(a1)+
        dbne    d1,.same
        beq.s   .is
        addq.w  #1,d0
        bra.s   .find
.is:    bsr     choose_card
.done:  move.w  #1,modified
        move.l  #txt_sorted,msg
        bra     redraw

; Field D0's name in a field to be typed in
rename_field:
        add.w   #F_NAME,d0
        move.w  d0,focus
        move.w  #1,fresh
        move.l  #-1,fcur
        move.l  frames,t0
        clr.w   blink
        bra     redraw_only

; A field added (Field 8 …), its name to be typed
add_field:
        move.w  nfields,d0
        cmp.w   #NF,d0
        bhs     beep_none
        bsr     remember
        lea     names,a1
        and.l   #$FFFF,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a1
        lea     txt_field,a0
        bsr     append
        moveq   #0,d0
        move.w  nfields,d0
        addq.l  #1,d0
        bsr     number
        move.l  d0,d1                           ; (empty in every card)
        subq.l  #1,d1
        lea     kinds,a0
        clr.w   (a0,d1.l*2)
        moveq   #0,d0
.card:  cmp.w   ncards,d0
        bhs.s   .done
        bsr     card_at
        move.l  d1,d2
        lsl.l   #6,d2
        clr.l   (a2,d2.l)
        clr.l   4(a2,d2.l)
        addq.w  #1,d0
        bra.s   .card
.done:  move.w  nfields,d0
        addq.w  #1,nfields
        move.w  #1,modified
        bra     rename_field

; Remove Field: chosen once, asked; again, the field in use taken out of every card
remove_field:
        cmp.w   #1,nfields
        bls     beep_none
        bsr     field_in_use
        tst.w   d0                              ; (the first has one line: so must the one after it)
        bne.s   .may
        tst.w   kinds+2
        beq.s   .may
        move.l  #txt_firstline,msg
        bra     beep_none
.may:   tst.w   removing
        bne.s   .sure
        move.w  #1,removing
        move.l  #txt_removeq,msg
        bra     redraw_only
.sure:  clr.w   removing
        bsr     remember
        move.l  d0,d6                           ; the names after it moved down
        lea     names,a1
        move.l  d6,d1
        mulu.w  #NAME_LEN,d1
        add.l   d1,a1
        lea     NAME_LEN(a1),a0
        move.w  nfields,d1
        sub.w   d6,d1
        subq.w  #1,d1
        mulu.w  #NAME_LEN,d1
        bra.s   .nn
.name:  move.b  (a0)+,(a1)+
.nn:    subq.w  #1,d1
        bpl.s   .name
        lea     kinds,a1                        ; … and the kinds
        move.l  d6,d1
.kind:  move.w  2(a1,d1.l*2),(a1,d1.l*2)
        addq.w  #1,d1
        cmp.w   nfields,d1
        blo.s   .kind
        lea     names,a1                        ; (the last one empty)
        move.w  nfields,d1
        subq.w  #1,d1
        mulu.w  #NAME_LEN,d1
        clr.b   (a1,d1.l)
        moveq   #0,d0                           ; and in each card its fields after it
.card:  cmp.w   ncards,d0
        bhs.s   .done
        bsr     card_at
        move.l  d6,d1
        lsl.l   #6,d1
        lea     (a2,d1.l),a1
        lea     FLEN(a1),a0
        move.l  #CARD,d1
        sub.l   #FLEN,d1
        move.l  d6,d2
        lsl.l   #6,d2
        sub.l   d2,d1
        bra.s   .fn
.field: move.b  (a0)+,(a1)+
.fn:    subq.l  #1,d1
        bpl.s   .field
        clr.l   CARD-FLEN(a2)                   ; (the last one empty)
        clr.l   CARD-FLEN+4(a2)
        addq.w  #1,d0
        bra.s   .card
.done:  subq.w  #1,nfields
        move.w  #-1,focus
        move.w  #1,modified
        bsr     refind
        bra     redraw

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
        lea     save_kinds,a1
        lea     txt_t_open,a2
        bsr     fs_start
        bra     redraw_only

; The sheet's file chosen (A0, D1 what for): opened (here if this one is empty and has no file, a
; .cards in a window of its own otherwise); or the cards saved as it
fs_chosen:
        cmp.w   #S_LETTER,d1
        beq     print_letters
        cmp.w   #S_PHOTO,d1
        beq     photo_use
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
.other: bsr     is_cards                        ; a .cards: NovaOS opens it in a window of its own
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

; The cards saved as new_path, its file from now on (or the one it had, if they cannot be)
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

; Whether the path A0 ends with .cards → Z set if it does
is_cards:
        movem.l d0/a0-a1,-(sp)
        move.l  a0,a1
.end:   tst.b   (a1)+
        bne.s   .end
        subq.l  #1,a1
        move.l  a1,d0
        sub.l   a0,d0
        cmp.l   #6,d0
        blo.s   .no
        lea     -6(a1),a0
        lea     txt_dotcards,a1
.cmp:   move.b  (a0)+,d0
        beq.s   .yes
        bsr     lower
        cmp.b   (a1)+,d0
        beq.s   .cmp
.no:    moveq   #1,d0
        bra.s   .done
.yes:   tst.b   (a1)
        bne.s   .no
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The file keep names read: a CSV, its first line the fields' names → Z set if it was
load_doc:
        move.l  a0,-(sp)
        lea     keep,a0
        bsr     is_base
        move.l  (sp)+,a0
        beq     load_base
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
        move.w  #1,reading
        bsr     read_csv
        clr.w   reading
        tst.w   nfields
        beq.s   .fail
        tst.w   lost
        beq.s   .whole
        move.l  #txt_lost,msg
.whole:
        clr.w   modified
        clr.b   search
        bsr     refind
        clr.w   cur
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     empty
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; A CSV at A0 (ending with 0): its first line the fields' names (8 at most), each line after it a
; card. Its separator a comma, a semicolon or a tab, whichever its first line has most of (outside
; quotes); a field in quotes may have the separator, "" for a quote, and line ends.
read_csv:
        movem.l d0-d7/a0-a4,-(sp)
        move.l  a0,a1                           ; the separator
        moveq   #0,d2
        moveq   #0,d3
        moveq   #0,d4
        moveq   #0,d5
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
.sep:   clr.w   nfields
        clr.w   ncards
        moveq   #0,d5                           ; D5 the column, D6 the line (0: the names), D4 1
        moveq   #0,d6                           ; while the line's card is kept
        moveq   #0,d4
.line:  tst.w   d6
        beq.s   .field
.blank: move.b  (a0),d0                         ; (empty lines left out)
        beq     .done
        cmp.b   #13,d0
        beq.s   .skip
        cmp.b   #10,d0
        bne.s   .card
.skip:  addq.l  #1,a0
        bra.s   .blank
.card:  moveq   #0,d4                           ; a card for the line, if there is room
        cmp.w   #MAX_CARDS,ncards
        bhs.s   .field
        move.w  ncards,d0
        bsr     card_at
        move.w  #(CARD/4)-1,d0
.clear: clr.l   (a2)+
        dbf     d0,.clear
        addq.w  #1,ncards
        moveq   #1,d4
.field: tst.b   (a0)
        beq     .done
        lea     line_buf,a1
        lea     line_buf+NOTE_MAX-1,a2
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
.qput:  cmp.b   #13,d0                          ; (CR LF, or CR alone: LF)
        bne.s   .qc
        cmp.b   #10,(a0)
        beq.s   .quoted
        moveq   #10,d0
.qc:    cmp.l   a2,a1
        bhs     .qcut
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
        bhs.s   .bcut
        move.b  d0,(a1)+
        bra.s   .bare
.bcut:  move.w  #1,lost
        bra.s   .bare
.qcut:  move.w  #1,lost
        bra.s   .quoted
.end:   clr.b   (a1)
        move.l  a0,-(sp)
        cmp.w   #NF,d5
        bhs.s   .put
        tst.w   d6
        bne.s   .value
        lea     names,a1                        ; the first line: a field's name
        move.l  d5,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a1
        lea     line_buf,a0
        bsr     kind_said                       ; (what it says of its kind taken off)
        tst.w   d5
        bne.s   .kind
        moveq   #K_LINE,d0
.kind:  lea     kinds,a2
        move.w  d0,(a2,d5.l*2)
        moveq   #NAME_LEN,d0
        bsr     copy_n
        move.w  d5,d0
        addq.w  #1,d0
        move.w  d0,nfields
        bra.s   .put
.value: tst.w   d4                              ; a card's field
        beq.s   .put
        cmp.w   nfields,d5
        bhs.s   .put
        move.w  ncards,d0
        subq.w  #1,d0
        bsr     card_at
        bsr     read_field
.put:   move.l  (sp)+,a0
        move.b  (a0),d0                         ; its separator, or the line's end
        beq.s   .done
        addq.l  #1,a0
        cmp.b   d7,d0
        bne.s   .eol
        addq.w  #1,d5
        bra     .field
.eol:   addq.w  #1,d6
        moveq   #0,d5
        bra     .line
.done:  moveq   #0,d5                           ; names left empty: Field 1 …
.fill:  cmp.w   nfields,d5
        bhs.s   .filled
        lea     names,a1
        move.l  d5,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a1
        tst.b   (a1)
        bne.s   .fnext
        lea     txt_field,a0
        bsr     append
        move.l  d5,d0
        addq.l  #1,d0
        bsr     number
.fnext: addq.w  #1,d5
        bra.s   .fill
.filled:
        movem.l (sp)+,d0-d7/a0-a4
        rts

; line_buf, read from a file, in field D5 of card A2: a field of one line it does not fit in has several from now on, in
; every card (the first field has always one)
read_field:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  d5,d1
        lea     line_buf,a0
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .picture
        tst.w   d0
        bne.s   .put
        bsr     is_line
        beq.s   .put
        tst.w   d1
        beq.s   .cut
        bsr     kind_long
        beq.s   .put
.cut:   move.w  #1,lost                         ; no room: on one line, and cut
        move.l  a0,a1
.sp:    move.b  (a1)+,d0
        beq.s   .put
        cmp.b   #10,d0
        bne.s   .sp
        move.b  #' ',-1(a1)
        bra.s   .sp
.picture:
        tst.b   (a0)
        beq.s   .put
        clr.b   PATH-1(a0)
        lea     photo_path,a1
        bsr     pic_whole_path
        move.l  a1,a0
.put:   bsr     put_field
        beq.s   .done
        move.w  #1,lost
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; The cards as a CSV in fbuf: its first line the fields' names, a line for each card → flen its bytes
make_csv:
        movem.l d0-d1/d5-d6/a0-a2,-(sp)
        move.l  fbuf,a1
        moveq   #0,d5                           ; the names
.name:  move.l  d5,d1
        move.l  a1,a2
        lea     line_buf,a1
        bsr     name_said
        move.l  a2,a1
        lea     line_buf,a0
        bsr     csv_field
        addq.w  #1,d5
        cmp.w   nfields,d5
        bhs.s   .names
        move.b  #',',(a1)+
        bra.s   .name
.names: move.b  #10,(a1)+
        moveq   #0,d6                           ; each card
.card:  cmp.w   ncards,d6
        bhs.s   .done
        move.l  d6,d0
        bsr     card_at
        moveq   #0,d5
.field: move.l  d5,d1
        bsr     field_written                   ; → A0
        bsr     csv_field
        addq.w  #1,d5
        cmp.w   nfields,d5
        bhs.s   .eol
        move.b  #',',(a1)+
        bra.s   .field
.eol:   move.b  #10,(a1)+
        addq.w  #1,d6
        bra.s   .card
.done:  move.l  a1,d0
        sub.l   fbuf,d0
        move.l  d0,flen
        movem.l (sp)+,d0-d1/d5-d6/a0-a2
        rts

; Field D1 of card A2 as a file has it → A0 (a picture's: its name alone if it is beside the file)
field_written:
        movem.l d0/a1,-(sp)
        bsr     field_at
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        bne.s   .done
        tst.b   (a0)
        beq.s   .done
        lea     photo_name,a1
        bsr     pic_beside
        move.l  a1,a0
.done:  movem.l (sp)+,d0/a1
        rts

; The text A0 as a CSV field at A1 (A1 left after it): in quotes if it has a comma, a quote or a
; line's end in it, "" for a quote
csv_field:
        movem.l d0/a0/a2,-(sp)
        move.l  a0,a2
.need:  move.b  (a2)+,d0
        beq.s   .bare
        cmp.b   #',',d0
        beq.s   .quote
        cmp.b   #'"',d0
        beq.s   .quote
        cmp.b   #10,d0
        beq.s   .quote
        cmp.b   #13,d0
        bne.s   .need
.quote: move.b  #'"',(a1)+
.qch:   move.b  (a0)+,d0
        beq.s   .qend
        move.b  d0,(a1)+
        cmp.b   #'"',d0
        bne.s   .qch
        move.b  d0,(a1)+
        bra.s   .qch
.qend:  move.b  #'"',(a1)+
        bra.s   .done
.bare:  move.b  (a0)+,(a1)+
        bne.s   .bare
        subq.l  #1,a1
.done:  movem.l (sp)+,d0/a0/a2
        rts

; The cards saved as the file keep names → Z set if they were
save_doc:
        move.l  a0,-(sp)
        lea     keep,a0
        bsr     is_base
        move.l  (sp)+,a0
        beq     save_base
        movem.l d1-d3/a0-a1,-(sp)
        bsr     make_csv
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .fail
        move.l  d0,d3
        move.l  d3,d1
        move.l  fbuf,a0
        move.l  flen,d2
        rom     ROM_WRITE
        move.l  d0,-(sp)
        move.l  d3,d1
        rom     ROM_CLOSE
        move.l  (sp)+,d1
        tst.l   d0                              ; (a full drive may be told of first now)
        bmi.s   .fail
        cmp.l   flen,d1
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d3/a0-a1
        tst.l   d0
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
        lea     txt_cards,a1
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

; Print: the cards found as a list, a column for each field that fits (as wide as its widest), its
; names bold over them; pages of PAGE_LINES rows, their numbers under them
print_list:
        tst.w   nfound
        beq     beep_none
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
        moveq   #0,d5                           ; each field's width
.wf:    cmp.w   nfields,d5
        bhs.s   .wdone
        moveq   #0,d4
        move.l  d5,d1
        bsr     kind_of                         ; (a picture: no column)
        cmp.w   #K_PICTURE,d0
        beq.s   .wset
        lea     names,a0
        move.l  d5,d0
        mulu.w  #NAME_LEN,d0
        add.l   d0,a0
        bsr     letters
        move.l  d0,d4
        moveq   #0,d6
.wc:    cmp.w   nfound,d6
        bhs.s   .wset
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        move.l  d5,d1
        bsr     field_at
        bsr     letters                         ; (a note's first line)
        cmp.l   d4,d0
        bls.s   .wn
        move.l  d0,d4
.wn:    addq.w  #1,d6
        bra.s   .wc
.wset:  cmp.l   #30,d4
        bls.s   .wmax
        moveq   #30,d4
.wmax:  lea     widths,a0
        move.w  d4,(a0,d5.l*2)
        addq.w  #1,d5
        bra.s   .wf
.wdone: moveq   #0,d7                           ; the columns that fit
        moveq   #0,d3
.fit:   cmp.w   nfields,d7
        bhs.s   .fitted
        lea     widths,a0
        tst.w   (a0,d7.l*2)
        beq.s   .fnext
        add.w   (a0,d7.l*2),d3
        cmp.w   #PRN_WIDTH,d3
        bhi.s   .fitted
        addq.w  #2,d3
.fnext: addq.w  #1,d7
        bra.s   .fit
.fitted:
        move.w  d7,pcols
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d6                           ; the card (of those found)
        moveq   #0,d4                           ; the page
.page:  addq.w  #1,d4
        moveq   #PRN_TOP-1,d1
.over:  lea     prn_crlf,a0
        bsr     prn_str
        dbf     d1,.over
        lea     prn_bold,a0                     ; the names, bold, a line under them
        bsr     prn_str
        lea     names,a2
        moveq   #NAME_LEN,d2
        bsr     prn_row
        lea     prn_plain,a0
        bsr     prn_str
        bsr     prn_rule
        moveq   #2,d5
.line:  cmp.w   nfound,d6
        bhs.s   .foot
        cmp.w   #PAGE_LINES,d5
        bhs.s   .foot
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        moveq   #0,d2
        bsr     prn_row
        addq.w  #1,d6
        addq.w  #1,d5
        bra.s   .line
.foot:  bsr     prn_foot
        cmp.w   nfound,d6
        blo     .page
        bra     prn_end

; A row: the texts at A2, D2 apart (0: card A2's fields), in the columns that fit, each as wide as widths has it
prn_row:
        movem.l d0-d5/a0-a2,-(sp)
        bsr     prn_margin
        moveq   #0,d5
.col:   cmp.w   pcols,d5
        bhs.s   .end
        lea     widths,a0
        move.w  (a0,d5.l*2),d3
        beq.s   .next
        move.l  d5,d1
        bsr     field_at
        move.l  d5,d0
        mulu.w  d2,d0
        beq.s   .field
        lea     (a2,d0.l),a0
.field: bsr     put_cell
        move.b  #' ',(a1)+
        move.b  #' ',(a1)+
.next:  addq.w  #1,d5
        bra.s   .col
.end:   bsr     line_out
        movem.l (sp)+,d0-d5/a0-a2
        rts

; A line of - under the names, as wide as the columns
prn_rule:
        movem.l d0-d1/a0-a1,-(sp)
        bsr     prn_margin
        moveq   #0,d1
        moveq   #0,d0
.width: cmp.w   pcols,d1
        bhs.s   .made
        lea     widths,a0
        tst.w   (a0,d1.l*2)
        beq.s   .next
        add.w   (a0,d1.l*2),d0
        addq.w  #2,d0
.next:  addq.w  #1,d1
        bra.s   .width
.made:  subq.w  #2+1,d0
        bmi.s   .out
.dash:  move.b  #'-',(a1)+
        dbf     d0,.dash
.out:   bsr     line_out
        movem.l (sp)+,d0-d1/a0-a1
        rts

; Print Labels: the cards found as labels three across, each its fields that are not empty, a line
; each (as many as fit)
print_labels:
        tst.w   nfound
        beq     beep_none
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
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d6                           ; the card (of those found)
        moveq   #0,d4                           ; the page
.page:  addq.w  #1,d4
        moveq   #PRN_TOP-1,d1
.over:  lea     prn_crlf,a0
        bsr     prn_str
        dbf     d1,.over
        moveq   #0,d5                           ; its rows of labels
.row:   cmp.w   nfound,d6
        bhs     .foot
        cmp.w   #PAGE_LINES/LABEL_LINES,d5
        bhs     .foot
        lea     lab_ptrs,a3                     ; the row's three: their lines
        moveq   #0,d7
.lab:   move.l  a3,a4
        moveq   #LABEL_LINES-2-1,d1
.empty: move.l  #txt_empty,(a4)+
        dbf     d1,.empty
        cmp.w   nfound,d6
        bhs.s   .next
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        addq.w  #1,d6
        move.l  a3,a4
        moveq   #0,d1                           ; its fields
        moveq   #0,d2                           ; its lines
.lf:    cmp.w   nfields,d1
        bhs.s   .next
        cmp.w   #LABEL_LINES-2,d2
        bhs.s   .next
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .lfn
        bsr     field_at
        tst.b   (a0)
        beq.s   .lfn
        bsr     is_postcode                     ; a postcode: the city after it on its line
        bne.s   .one
        move.l  d7,d0
        lsl.l   #7,d0
        lea     lab_join,a1
        add.l   d0,a1
        move.l  a1,(a4)+
        bsr     append
        move.b  #' ',(a1)+
        addq.w  #1,d1                           ; (the city done too)
        bsr     field_at
        move.w  #FLEN-1,d0                      ; (as much of it as there is room for)
.city:  move.b  (a0)+,(a1)+
        dbeq    d0,.city
        clr.b   -(a1)
        addq.w  #1,d2
        bra.s   .lfn
.one:   move.l  a0,(a4)+
        addq.w  #1,d2
.lfn:   addq.w  #1,d1
        bra.s   .lf
.next:  lea     ((LABEL_LINES-2)*4)(a3),a3
        addq.w  #1,d7
        cmp.w   #3,d7
        blo     .lab
        lea     prn_crlf,a0                     ; (its top)
        bsr     prn_str
        moveq   #0,d2                           ; its lines
.ln:    bsr     prn_margin
        moveq   #0,d7
.lj:    lea     lab_ptrs,a3
        move.l  d7,d0
        mulu.w  #(LABEL_LINES-2)*4,d0
        add.l   d0,a3
        move.l  (a3,d2.l*4),a0
        moveq   #LABEL_COLS-1,d3
        bsr     put_cell
        move.b  #' ',(a1)+
        addq.w  #1,d7
        cmp.w   #3,d7
        blo.s   .lj
        bsr     line_out
        addq.w  #1,d2
        cmp.w   #LABEL_LINES-2,d2
        blo.s   .ln
        lea     prn_crlf,a0                     ; (its foot)
        bsr     prn_str
        addq.w  #1,d5
        bra     .row
.foot:  bsr     prn_foot
        cmp.w   nfound,d6
        blo     .page
        bra     prn_end

; ── Letters ─────────────────────────────────────────────────────────────────
; Print Letters: a letter (Write's .n68w, or a text) printed for each card found, a page each (or
; more), a field's name in braces ({Name}) its value on that card; as Write prints, 65 letters wide

letter_sheet:
        tst.w   nfound
        beq     beep_none
        sub.l   a0,a0
        moveq   #FS_OPEN,d0
        moveq   #S_LETTER,d1
        lea     letter_kinds,a1
        lea     txt_t_letter,a2
        bsr     fs_start
        bra     redraw_only

; The letter A0 printed to each card found
print_letters:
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
        move.l  fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     .bad
        move.l  fbuf,a0                         ; A0 its text, D0 its bytes
        clr.b   (a0,d0.l)
        cmp.l   #12,d0
        blo.s   .text
        cmp.l   #"N68W",(a0)
        bne.s   .text
        move.l  8(a0),d1                        ; (Write's: its text after the head, its styles after it)
        sub.l   #12,d0
        cmp.l   d0,d1
        bhi.s   .bad
        lea     12(a0),a0
        clr.b   (a0,d1.l)
.text:  move.l  a0,a5                           ; A5 the letter
        lea     prn_reset,a0
        bsr     prn_str
        moveq   #0,d6                           ; D6 the card (of those found)
.card:  cmp.w   nfound,d6
        bhs.s   .end
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        move.l  a2,a4                           ; A4 the card
        bsr     letter_top
        move.l  a5,a3                           ; each paragraph: its fields put in, then cut into lines
.para:  tst.b   (a3)
        beq.s   .done
        bsr     expand                          ; → exp_buf, A3 past it
        bsr     wrap_out
        bra.s   .para
.done:  lea     prn_ff,a0
        bsr     prn_str
        addq.w  #1,d6
        bra.s   .card
.end:   bra     prn_end
.bad:   move.l  #txt_noletter,msg
        bra     beep_none

; Print Cards: all that is on each card found but its picture: its first field bold, then a line for each field that is
; not empty, a note's own lines under its name. A card is not cut in two by the page's end if it fits on one
print_cards:
        tst.w   nfound
        beq     beep_none
        movem.l d0-d2/a1,-(sp)                  ; Print's sheet first
        moveq   #0,d1
        moveq   #0,d2
        sub.l   a1,a1
        rom     ROM_PRINTASK
        tst.l   d0
        movem.l (sp)+,d0-d2/a1                  ; (the flags as they are)
        bne.s   .pask
        jmp     none                            ; (Cancel)
.pask:  lea     prn_reset,a0
        bsr     prn_str
        bsr     letter_top                      ; → D7 the lines on the page
        moveq   #0,d6                           ; D6 the card (of those found)
.card:  cmp.w   nfound,d6
        bhs.s   .end
        lea     found,a0
        move.w  (a0,d6.l*2),d0
        bsr     card_at
        move.w  d7,d5
        move.w  #1,counting                     ; how many lines it has
        bsr.s   .print
        clr.w   counting
        tst.w   d5
        beq.s   .here
        cmp.w   #PAGE_LINES,d7
        bls.s   .here
        moveq   #0,d5
        lea     prn_ff,a0
        bsr     prn_str
        bsr     letter_top
.here:  move.w  d5,d7
        bsr.s   .print
        addq.w  #1,d6
        bra.s   .card
.end:   lea     prn_ff,a0
        bsr     prn_str
        bra     prn_end
        ; the card A2, or only its lines counted: D7 on
.print: tst.w   d7                              ; (an empty line before it, if it is not the page's first)
        beq.s   .top
        clr.b   exp_buf
        bsr     wrap_out
.top:   moveq   #0,d1
.field: cmp.w   nfields,d1
        bhs.s   .printed
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .next
        bsr     field_at
        tst.b   (a0)
        beq.s   .next
        lea     exp_buf,a1
        tst.w   d1
        beq.s   .first
        move.l  a0,a3
        move.l  d1,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
        bsr     append
        move.b  #':',(a1)+
        move.b  #' ',(a1)+
        bsr     kind_of
        beq.s   .value
        move.b  #10,-1(a1)
.value: move.l  a3,a0
        bsr     append
        bsr     wrap_out
.next:  addq.w  #1,d1
        bra.s   .field
.printed:
        rts
.first: bsr     append
        lea     prn_bold,a0
        tst.w   counting
        bne.s   .c1
        bsr     prn_str
.c1:    bsr     wrap_out
        lea     prn_plain,a0
        tst.w   counting
        bne.s   .next
        bsr     prn_str
        bra.s   .next

; A page begun: its lines over the text; D7 the lines on it
letter_top:
        movem.l d1/a0,-(sp)
        moveq   #PRN_TOP-1,d1
.over:  lea     prn_crlf,a0
        bsr     prn_str
        dbf     d1,.over
        moveq   #0,d7
        movem.l (sp)+,d1/a0
        rts

; The paragraph at A3 (to its line feed or 0) → exp_buf, each {name} of a field its value on card
; A4 (a name not a field's: as it is); CR and tabs left out; A3 past it
expand:
        movem.l d0-d2/a0-a2,-(sp)
        lea     exp_buf,a1
.ch:    cmp.l   #exp_buf+EXP_MAX-NOTE_MAX-2,a1
        bhs.s   .skip
        move.b  (a3),d0
        beq.s   .end
        addq.l  #1,a3
        cmp.b   #10,d0
        beq.s   .end
        cmp.b   #13,d0
        beq.s   .ch
        cmp.b   #9,d0
        bne.s   .shown
        moveq   #' ',d0
.shown: cmp.b   #' ',d0                         ; (a picture of Write's, or no letter: left out)
        blo.s   .ch
.brace: cmp.b   #'{',d0
        bne.s   .put
        bsr     field_named                     ; A3 after the brace → D1 the field (−1), D2 its name's bytes
        tst.l   d1
        bmi.s   .put
        exg     a2,a4                           ; its value (a picture's: nothing)
        lea     txt_empty,a0
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .have
        bsr     field_at
.have:  exg     a2,a4
.val:   move.b  (a0)+,(a1)+
        bne.s   .val
        subq.l  #1,a1
        add.l   d2,a3                           ; (past the name and the brace)
        addq.l  #1,a3
        bra.s   .ch
.put:   move.b  d0,(a1)+
        bra.s   .ch
.skip:  move.b  (a3),d0                         ; (too long: the rest of it left out)
        beq.s   .end
        addq.l  #1,a3
        cmp.b   #10,d0
        bne.s   .skip
.end:   clr.b   (a1)
        movem.l (sp)+,d0-d2/a0-a2
        rts

; The name at A3 up to a } → D1 the field so named (its case aside; −1 none), D2 its bytes
field_named:
        movem.l d0/d3-d4/a0-a2,-(sp)
        moveq   #0,d2
.len:   move.b  (a3,d2.l),d0
        beq.s   .none
        cmp.b   #10,d0
        beq.s   .none
        cmp.b   #'}',d0
        beq.s   .named
        addq.l  #1,d2
        cmp.l   #NAME_LEN,d2
        blo.s   .len
.none:  moveq   #-1,d1
        bra.s   .done
.named: moveq   #0,d1                           ; each field's name
.field: cmp.w   nfields,d1
        bhs.s   .none
        move.l  d1,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
        move.l  a3,a1
        move.l  d2,d3
.same:  subq.l  #1,d3
        bmi.s   .end
        move.b  (a0)+,d0
        bsr     lower
        move.b  d0,d4
        move.b  (a1)+,d0
        bsr     lower
        cmp.b   d0,d4
        beq.s   .same
        bra.s   .other
.end:   tst.b   (a0)                            ; (all of its name)
        beq.s   .done
.other: addq.w  #1,d1
        bra.s   .field
.done:  movem.l (sp)+,d0/d3-d4/a0-a2
        rts

; exp_buf printed as lines no more than 65 letters, cut at a space (an empty paragraph: an empty
; line), each after the margin; a page full: fed out, the next begun
wrap_out:
        movem.l d0-d5/a0-a2,-(sp)
        lea     exp_buf,a0
        tst.b   (a0)
        bne.s   .line
        bsr     .emit0
        bra.s   .done
.line:  tst.b   (a0)
        beq.s   .done
        move.l  a0,a2                           ; A2 the end, D4 its letters, A1 its last space
        sub.l   a1,a1
        moveq   #0,d4
.scan:  move.b  (a2),d0
        beq.s   .all
        cmp.b   #10,d0                          ; (a note's own lines)
        beq.s   .all
        cmp.b   #' ',d0
        bne.s   .letter
        move.l  a2,a1
.letter:
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cont
        cmp.w   #L_COLS,d4
        bhs.s   .cut
        addq.w  #1,d4
.cont:  addq.l  #1,a2
        bra.s   .scan
.cut:   cmp.l   #0,a1                           ; at its last space, if it has one
        beq.s   .all
        move.l  a1,a2
.all:   bsr     .emit                           ; A0 to A2
        move.l  a2,a0
        cmp.b   #' ',(a0)
        beq.s   .past
        cmp.b   #10,(a0)
        bne.s   .line
.past:  addq.l  #1,a0
        bra.s   .line
.done:  movem.l (sp)+,d0-d5/a0-a2
        rts
.emit0: move.l  a0,a2
.emit:  tst.w   counting                        ; (only how many they are)
        beq.s   .out1
        addq.w  #1,d7
        rts
.out1:  movem.l a0-a2,-(sp)
        cmp.w   #PAGE_LINES,d7                  ; (a page full: the next)
        blo.s   .room
        move.l  a0,-(sp)
        lea     prn_ff,a0
        bsr     prn_str
        move.l  (sp)+,a0
        bsr     letter_top
.room:  move.l  a2,d5
        lea     prn_buf,a1
        moveq   #L_MARGIN-1,d0
.sp:    move.b  #' ',(a1)+
        dbf     d0,.sp
.cp:    cmp.l   d5,a0
        bhs.s   .out
        move.b  (a0)+,(a1)+
        bra.s   .cp
.out:   bsr     line_out
        addq.w  #1,d7
        movem.l (sp)+,a0-a2
        rts

; Z set if field D1 of card A2 is a postcode (its name Postcode, Postnummer or Zip, its case aside)
; and the next one is not empty: they go on one line on a label (222 22 Lund)
is_postcode:
        movem.l d0-d1/a0-a1,-(sp)
        addq.w  #1,d1
        cmp.w   nfields,d1
        bhs.s   .no
        bsr     kind_of
        cmp.w   #K_PICTURE,d0
        beq.s   .no
        bsr     field_at
        tst.b   (a0)
        beq.s   .no
        subq.w  #1,d1
        move.l  d1,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
        lea     postcode_names,a1
.word:  tst.b   (a1)
        beq.s   .no
        move.l  a0,d1
.cmp:   move.b  (a0)+,d0
        bsr     lower
        cmp.b   (a1)+,d0
        bne.s   .skip
        tst.b   d0
        bne.s   .cmp
        moveq   #0,d0                           ; (Z set)
        bra.s   .done
.skip:  tst.b   -1(a1)
        beq.s   .nextw
.sk:    tst.b   (a1)+
        bne.s   .sk
.nextw: move.l  d1,a0
        bra.s   .word
.no:    moveq   #1,d0
.done:  movem.l (sp)+,d0-d1/a0-a1
        rts

; prn_buf begun: its margin → A1 after it
prn_margin:
        move.l  d0,-(sp)
        lea     prn_buf,a1
        moveq   #PRN_MARGIN-1,d0
.sp:    move.b  #' ',(a1)+
        dbf     d0,.sp
        move.l  (sp)+,d0
        rts

; The text A0 at A1, D3 letters wide: cut to it, or spaces after it
put_cell:
        movem.l d0/d4/a0,-(sp)
        moveq   #0,d4
.ch:    move.b  (a0),d0
        beq.s   .pad
        cmp.b   #10,d0                          ; (a note: its first line)
        beq.s   .pad
        and.b   #$C0,d0
        cmp.b   #$80,d0
        beq.s   .cont
        cmp.w   d3,d4
        bhs.s   .pad
        addq.w  #1,d4
.cont:  move.b  (a0)+,(a1)+
        bra.s   .ch
.pad:   cmp.w   d3,d4
        bhs.s   .done
        move.b  #' ',(a1)+
        addq.w  #1,d4
        bra.s   .pad
.done:  movem.l (sp)+,d0/d4/a0
        rts

; prn_buf to A1 to the printer, the spaces at its end left out, a line's end after it
line_out:
        movem.l a0,-(sp)
.trim:  cmp.l   #prn_buf,a1
        bls.s   .nl
        cmp.b   #' ',-1(a1)
        bne.s   .nl
        subq.l  #1,a1
        bra.s   .trim
.nl:    move.b  #13,(a1)+
        move.b  #10,(a1)+
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        movem.l (sp)+,a0
        rts

; A page's foot: its number D4 in the middle under it, and fed out
prn_foot:
        movem.l d0/a0-a1,-(sp)
        lea     prn_crlf,a0
        bsr     prn_str
        bsr     prn_str
        lea     prn_buf,a1
        moveq   #PRN_MARGIN+(PRN_WIDTH/2)-3,d0
.pad:   move.b  #' ',(a1)+
        dbf     d0,.pad
        move.b  #'-',(a1)+
        move.b  #' ',(a1)+
        moveq   #0,d0
        move.w  d4,d0
        bsr     number
        move.b  #' ',(a1)+
        move.b  #'-',(a1)+
        move.b  #12,(a1)+                       ; (fed out)
        clr.b   (a1)
        lea     prn_buf,a0
        bsr     prn_str
        movem.l (sp)+,d0/a0-a1
        rts

; The printout ended under the file's name: its .prn opened, in the Printer
prn_end:
        lea     keep,a0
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
        lea     prn_path,a0                     ; its .prn beside the PDF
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

; The text A0 into A1, D0 bytes at most with its 0 (a letter its end would cut in two left out)
copy_n: movem.l d0/a0-a2,-(sp)
        move.l  a1,a2
        subq.l  #2,d0
        bmi.s   .empty
.cp:    move.b  (a0)+,(a1)+
        dbeq    d0,.cp
        clr.b   (a1)
        move.l  a2,a0
        bsr     cut_utf8
        bra.s   .done
.empty: clr.b   (a1)
.done:  movem.l (sp)+,d0/a0-a2
        rts

; The text A0: a letter its end cuts in two taken away
cut_utf8:
        movem.l d0-d2/a0-a1,-(sp)
        move.l  a0,a1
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

; ── A table of a database (a .base, see system/db.s) ──────────────────────

; Whether the path A0 ends with .base → Z set if it does
is_base:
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
        lea     txt_dotbase,a1
.cmp:   move.b  (a0)+,d0
        beq.s   .yes
        bsr     lower
        cmp.b   (a1)+,d0
        beq.s   .cmp
.no:    moveq   #1,d0
        bra.s   .done
.yes:   tst.b   (a1)
        bne.s   .no
        moveq   #0,d0
.done:  movem.l (sp)+,d0/a0-a1
        rts

; The database keep names read: its table Cards (or its first) the cards, its first 8 fields theirs
; → Z set if it was
load_base:
        movem.l d1-d7/a0-a4,-(sp)
        lea     keep,a0
        bsr     db_load
        bne     .fail
        tst.w   db_nt
        beq     .fail
        lea     txt_cardstable,a0
        bsr     db_find
        tst.l   d0
        bpl.s   .have
        moveq   #0,d0
.have:  move.l  d0,d7
        bsr     db_table
        move.l  a0,a4
        tst.w   DT_NF(a4)
        beq     .fail
        bsr     empty
        move.l  a4,a0                           ; (the table they are saved in again)
        lea     base_table,a1
        moveq   #DB_NAME,d0
        bsr     copy_n
        moveq   #0,d6
        move.w  DT_NF(a4),d6
        cmp.w   #NF,d6
        bls.s   .nf
        moveq   #NF,d6
.nf:    move.w  d6,nfields
        moveq   #0,d5
.name:  cmp.l   d6,d5
        bhs.s   .rows
        move.l  d5,d0
        mulu    #DF_SIZE,d0
        lea     DT_FIELDS(a4,d0.l),a0
        lea     line_buf,a1                     ; (its kind may be said after it)
        moveq   #NAME_LEN,d0
        bsr     copy_n
        move.l  a1,a0
        bsr     kind_said
        tst.w   d5
        bne.s   .kind
        moveq   #K_LINE,d0
.kind:  lea     kinds,a1
        move.w  d0,(a1,d5.l*2)
        move.l  d5,d0
        mulu    #NAME_LEN,d0
        lea     names,a1
        add.l   d0,a1
        moveq   #NAME_LEN,d0
        bsr     copy_n
        move.l  d5,d0                           ; (its type, for when it is saved)
        mulu    #DF_SIZE,d0
        lea     base_types,a1
        move.w  DT_FIELDS+DF_TYPE(a4,d0.l),(a1,d5.l*2)
        addq.l  #1,d5
        bra.s   .name
.rows:  moveq   #0,d4
.row:   cmp.w   DT_NR(a4),d4
        bhs.s   .read
        cmp.w   #MAX_CARDS,d4
        bhs.s   .read
        move.l  d4,d0
        bsr     card_at
        move.l  a2,a3
        move.w  #(CARD/4)-1,d0
.clear: clr.l   (a3)+
        dbf     d0,.clear
        moveq   #0,d5
.cell:  cmp.l   d6,d5
        bhs.s   .rnext
        move.l  d7,d0
        move.l  d4,d1
        move.l  d5,d2
        bsr     db_cell
        lea     line_buf,a1
        moveq   #FLEN,d0
        bsr     copy_n
        bsr     read_field
        addq.l  #1,d5
        bra.s   .cell
.rnext: addq.l  #1,d4
        bra.s   .row
.read:  move.w  d4,ncards
        clr.w   modified
        clr.b   search
        bsr     refind
        clr.w   cur
        moveq   #0,d0
        bra.s   .done
.fail:  bsr     empty
        moveq   #1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; The cards saved as a table of the database keep names: the table they were read from (Cards in a
; new one), its other tables kept as they are, a field's type too → Z set if they were
save_base:
        movem.l d1-d7/a0-a4,-(sp)
        moveq   #0,d4                           ; (a cell has one line: does all of it fit?)
.look:  cmp.w   ncards,d4
        bhs.s   .fits
        move.l  d4,d0
        bsr     card_at
        moveq   #0,d1
.lf:    cmp.w   nfields,d1
        bhs.s   .ln
        bsr     field_written
        bsr     is_line
        bne     .long
        addq.w  #1,d1
        bra.s   .lf
.ln:    addq.w  #1,d4
        bra.s   .look
.fits:
        lea     keep,a0
        bsr     db_load
        beq.s   .loaded
        bsr     db_new
.loaded:
        lea     base_table,a0
        tst.b   (a0)
        bne.s   .named
        lea     txt_cardstable,a0
.named: move.l  a0,a3
        bsr     db_find
        tst.l   d0
        bpl.s   .have
        move.l  a3,a0
        bsr     db_addtable
        tst.l   d0
        bmi     .fail
.have:  move.l  d0,d7
        bsr     db_table
        move.l  a0,a4
        cmp.w   #NF,DT_NF(a4)                   ; (more fields than the cards have: they would be lost)
        bhi     .more
        moveq   #0,d5
.type:  cmp.w   nfields,d5
        bhs.s   .typed
        bsr     base_name                       ; → A0
        bsr     dq_findfield
        tst.l   d0
        bmi.s   .asread
        mulu    #DF_SIZE,d0
        move.w  DT_FIELDS+DF_TYPE(a4,d0.l),d1
        bra.s   .t
.asread:
        moveq   #DBT_TEXT,d1                    ; a new table: as it was read, if it was
        tst.b   base_table
        beq.s   .t
        lea     base_types,a0
        move.w  (a0,d5.l*2),d1
.t:     lea     base_types,a0
        move.w  d1,(a0,d5.l*2)
        addq.l  #1,d5
        bra.s   .type
.typed: clr.w   DT_NF(a4)
        clr.w   DT_NR(a4)
        moveq   #0,d5
.field: cmp.w   nfields,d5
        bhs.s   .rows
        bsr     base_name                       ; → A0
        lea     base_types,a1
        moveq   #0,d1
        move.w  (a1,d5.l*2),d1
        move.l  d7,d0
        bsr     db_addfield
        addq.l  #1,d5
        bra.s   .field
.rows:  moveq   #0,d4
.row:   cmp.w   ncards,d4
        bhs.s   .write
        move.l  d7,d0
        bsr     db_addrow
        tst.l   d0
        bmi.s   .write
        move.l  d4,d0
        bsr     card_at
        moveq   #0,d5
.cell:  cmp.w   nfields,d5
        bhs.s   .rnext
        move.l  d7,d0
        move.l  d4,d1
        move.l  d5,d2
        bsr     db_cell
        move.l  a0,a1
        move.l  d5,d1
        bsr     field_written
        moveq   #DB_CELL,d0
        bsr     db_put
        addq.l  #1,d5
        bra.s   .cell
.rnext: addq.l  #1,d4
        bra.s   .row
.write: lea     keep,a0
        bsr     db_save
        bne.s   .fail
        clr.w   modified
        move.l  #txt_saved,msg
        bsr     make_title
        moveq   #0,d0
        bra.s   .done
.long:  bsr     beep
        move.l  #txt_basecell,msg
        moveq   #-1,d0
        bra.s   .done
.more:  bsr     beep
        move.l  #txt_morefields,msg
        moveq   #-1,d0
        bra.s   .done
.fail:  bsr     beep
        move.l  #txt_notsaved,msg
        moveq   #-1,d0
.done:  movem.l (sp)+,d1-d7/a0-a4
        tst.l   d0
        rts

; Field D5's name as a database has it, with its kind if that needs saying and there is room → A0
base_name:
        movem.l d0-d1/a1,-(sp)
        move.l  d5,d1
        lea     line_buf,a1
        bsr     name_said
        lea     line_buf,a0
        sub.l   a0,a1
        cmp.l   #DB_NAME,a1
        blo.s   .done
        move.l  d5,d0
        mulu.w  #NAME_LEN,d0
        lea     names,a0
        add.l   d0,a0
.done:  movem.l (sp)+,d0-d1/a1
        rts

; Fields of several lines, a picture on the card
        include "../pictures.s"
        include "../png.s"
        include "../vector.s"
        include "cards_field.i"
        include "cards_note.i"
        include "cards_photo.i"

; Open and Save As: the file sheet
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
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    M_LABELS
        dc.l    txt_m_labels
        dc.w    M_LETTERS
        dc.l    txt_m_letters
        dc.w    M_CARDS
        dc.l    txt_m_cards
        dc.w    MENU_MORE                       ; Card: beside it in the bar
        dc.l    txt_mt_card
        dc.w    M_NEW
        dc.l    txt_m_new
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    0
        dc.l    0
        dc.w    M_SORT
        dc.l    txt_m_sort
        dc.w    MENU_MORE                       ; Field
        dc.l    txt_mt_field
        dc.w    M_RENAME
        dc.l    txt_m_rename
        dc.w    M_ADD
        dc.l    txt_m_add
        dc.w    M_REMOVE
        dc.l    txt_m_remove
        dc.w    0
        dc.l    0
mi_line:                                        ; (ticked as the field in use is: ticks)
        dc.w    M_LINE
        dc.l    txt_m_line
mi_lines:
        dc.w    M_LINES
        dc.l    txt_m_lines
        dc.w    0
        dc.l    0
        dc.w    M_PHOTO
        dc.l    txt_m_photo
        dc.w    M_PASTE
        dc.l    txt_m_paste
        dc.w    M_NOPHOTO
        dc.l    txt_m_nophoto
        dc.w    -1

; Sort keys beyond A to Z: the letter's code point, its key (0 ends it)
key_table:
        dc.w    $E5,'z'+1,$E4,'z'+2,$E6,'z'+2,$F6,'z'+3,$F8,'z'+3     ; å ä æ ö ø
        dc.w    $E0,'a',$E1,'a',$E2,'a',$E3,'a',$E7,'c'                 ; à á â ã ç
        dc.w    $E8,'e',$E9,'e',$EA,'e',$EB,'e'                         ; è é ê ë
        dc.w    $EC,'i',$ED,'i',$EE,'i',$EF,'i',$F1,'n'                 ; ì í î ï ñ
        dc.w    $F2,'o',$F3,'o',$F4,'o',$F5,'o'                         ; ò ó ô õ
        dc.w    $F9,'u',$FA,'u',$FB,'u',$FC,'y',$FD,'y',$FF,'y'         ; ù ú û ü ý ÿ
        dc.w    0

txt_menu:       dc.b    "Cards",0
txt_mt_card:    dc.b    "Card",0
txt_mt_field:   dc.b    "Field",0
txt_m_new:      dc.b    "New Card",9,"Cmd+N",0
txt_m_delete:   dc.b    "Delete Card",9,"Cmd+Backspace",0
txt_m_open:     dc.b    "Open",9,"Cmd+O",0
txt_m_save:     dc.b    "Save",9,"Cmd+S",0
txt_m_saveas:   dc.b    "Save As",9,"Shift+Cmd+S",0
txt_m_print:    dc.b    "Print List",9,"Cmd+P",0
txt_m_labels:   dc.b    "Print Labels",0
txt_m_sort:     dc.b    "Sort by This Field",0
txt_m_rename:   dc.b    "Rename This Field",0
txt_m_add:      dc.b    "Add a Field",0
txt_m_remove:   dc.b    "Remove This Field",0
txt_m_line:     dc.b    "One Line",0
txt_m_lines:    dc.b    "Several Lines",0
txt_m_photo:    dc.b    "Picture...",9,"Cmd+I",0
txt_m_paste:    dc.b    "Paste Picture",9,"Cmd+V",0
txt_m_nophoto:  dc.b    "Remove Picture",0
default_names:  dc.b    "Name",0,"Address",0,"Postcode",0,"City",0,"Phone",0,"Email",0,"Notes",0,0
txt_find:       dc.b    "Find",0
txt_new:        dc.b    "New",0
txt_delete:     dc.b    "Delete",0
txt_sure:       dc.b    "Sure?",0
txt_noname:     dc.b    "(no name)",0
txt_nocards:    dc.b    "No cards yet: New makes one",0
txt_nonefound:  dc.b    "No card has that in it",0
txt_card:       dc.b    "Card ",0
txt_of:         dc.b    " of ",0
txt_dash:       dc.b    "  -  ",0
txt_found:      dc.b    " found",0
txt_field:      dc.b    "Field ",0
txt_copied:     dc.b    "The card copied: Cmd+V pastes it as text",0
txt_sorted:     dc.b    "Sorted",0
txt_removeq:    dc.b    "Remove This Field again takes it out of every card",0
txt_cards:      dc.b    "Cards",0
txt_star:       dc.b    " *",0
txt_empty:      dc.b    0
txt_untitled:   dc.b    "untitled.cards",0
txt_untitled_path:
                dc.b    "/untitled.cards",0
txt_newname:    dc.b    "/untitled",0
txt_dotcards:   dc.b    ".cards",0
txt_dotbase:    dc.b    ".base",0
txt_cardstable: dc.b    "Cards",0
txt_morefields: dc.b    "That table has more fields than the cards: save as another file",0
txt_basecell:   dc.b    "A database has one line in a field, 63 letters: save as .cards",0
txt_t_open:     dc.b    "Open Cards",0
txt_t_saveas:   dc.b    "Save the Cards As",0
txt_saved:      dc.b    "Saved",0
txt_notsaved:   dc.b    "Could not be saved",0
txt_notread:    dc.b    "Could not be read",0
txt_savefirst:  dc.b    "Save these first, or open it in a new window",0
txt_noprinter:  dc.b    "No printer here",0
txt_ask:        dc.b    "Save the changes before it closes?",0
txt_save:       dc.b    "Save",0
txt_cancel:     dc.b    "Cancel",0
txt_dontsave:   dc.b    "Don't Save",0
prn_reset:      dc.b    27,"@",0
prn_ff:         dc.b    12,0
prn_crlf:       dc.b    13,10,0
prn_bold:       dc.b    27,"E",0
prn_plain:      dc.b    27,"F",0
exts:           dc.b    "cards",0,0
save_kinds:     dc.b    ".cards",0,".csv",0,".base",0,0
postcode_names: dc.b    "postcode",0,"postnummer",0,"zip",0,"zip code",0,0
letter_kinds:   dc.b    ".n68w",0,".txt",0,0
txt_m_letters:  dc.b    "Print Letters...",0
txt_m_cards:    dc.b    "Print Cards",0
txt_t_letter:   dc.b    "Print a letter to each card found",0
txt_noletter:   dc.b    "That is not a letter: a Write document or a text",0
        even
icon_pic:       incbin  "cards_icon.bin"

        bss

keep:       ds.b    APP_KEEPSIZE                ; what NovaOS keeps: its file's path first
prn_path:   ds.b    264                         ; a printout's path
cards:      ds.l    1                           ; the cards (in room) …
fbuf:       ds.l    1                           ; … and a file, as it is read or written
flen:       ds.l    1                           ; its bytes, written
msg:        ds.l    1
frames:     ds.l    1
t0:         ds.l    1                           ; (the cursor shown since)
fcur:       ds.l    1                           ; the cursor in the field in use (letters; −1 its end)
ncards:     ds.w    1
nfields:    ds.w    1
look_kept:  ds.b    8                           ; the look's colours while the card's are the ROM's
look_card:  ds.b    8
nfound:     ds.w    1
cur:        ds.w    1                           ; the card chosen: in those found
ltop:       ds.w    1                           ; the list's first row shown
rows:       ds.w    1
focus:      ds.w    1
fresh:      ds.w    1                           ; (a name being renamed, not typed in yet)                           ; the field in use (F_SEARCH, F_NAME + a field; −1 none)
modified:   ds.w    1
sure:       ds.w    1                           ; Delete pressed once
removing:   ds.w    1                           ; Remove This Field chosen once
asking:     ds.w    1
closing:    ds.w    1
blink:      ds.w    1
infront:    ds.w    1
win_w:      ds.w    1
win_h:      ds.w    1
pcols:      ds.w    1                           ; the columns printed
widths:     ds.w    NF
found:      ds.w    MAX_CARDS                   ; the cards found: their places in the order
order:      ds.w    MAX_CARDS                   ; (sorting)
names:      ds.b    NF*NAME_LEN
base_table: ds.b    DB_NAME                     ; a .base: the table the cards are
base_types: ds.w    NF
photo_no_f: ds.w    1                           ; the picture's field while it is drawn (−1: not drawn yet)
ubuf:       ds.l    1                           ; the steps undone (from the bottom) and to redo (from the top)
u_top:      ds.l    1
r_bot:      ds.l    1
u_kind:     ds.w    1                           ; the last step: 1 typed (0 another, or none)
u_card:     ds.w    1                           ; … in this card's
u_focus:    ds.w    1                           ; … field
u_old:      ds.b    FLEN                        ; the field as it was before a key
u_new:      ds.b    FLEN
search:     ds.b    FLEN
sw_buf:     ds.b    FLEN                        ; the search's field name, before its colon
line_buf:   ds.b    NOTE_MAX+8
sort_buf:   ds.b    CARD
lab_ptrs:   ds.l    3*(LABEL_LINES-2)
title:      ds.b    80
new_path:   ds.b    PATH
old_path:   ds.b    PATH
num_buf:    ds.b    12
status_buf: ds.b    160
exp_buf:        ds.b    EXP_MAX
counting:       ds.w    1                       ; lines counted, not printed (print_cards)
lab_join:       ds.b    3*2*FLEN                ; a row's labels: a postcode and its city
prn_buf:    ds.b    400
        even
room:                                           ; APP_MEMORY from here: the cards, a file
