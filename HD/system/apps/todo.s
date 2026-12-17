; To Do: a list of things to do, ticked off as they are done, an app (see the manual's Apps).
;
; The list is a text file, as Markdown writes one ("# A heading", "- [ ] to do", "- [x] done"), so
; that the editor, Help and anyone else can read it and write in it too: /system/To Do.todo, or one
; opened (a double-click on a .todo). It is read again when the window comes to the front, and
; each second while it is in front if it changed on the drive (nothing being typed), and saved at
; each change.
;
; Typed text goes into the field at the top; Return adds it as a task (after the row chosen, or at
; the end of the first part, before its second heading), "# …" as a heading. A click on a task's box ticks it; a click on a row chooses it, Up
; and Down too; a double-click (or Return with nothing typed) edits its text in the field, Return
; keeps it, Esc not. Space ticks the row chosen, Backspace (nothing typed) takes it away, Cmd+Up
; and Cmd+Down move it. Clear Done takes away the tasks done. The right button (or Ctrl+click) on
; a row chooses it and has a menu: Mark Done (or Not Done), Edit, Move Up, Move Down and Delete;
; below the rows, Clear Done and Print.
;
; Build:  rmac -p -m68040 -i../../../sdk -o todo.app todo.s

        include "nova68.i"

W               equ     440
H               equ     280
PAD             equ     8
BAR_H           equ     36
FIELD_H         equ     22
ADD_W           equ     60
FOOT_H          equ     32
ROW_H           equ     18
BOX             equ     12                      ; a task's box
TEXT_X          equ     (PAD+24)
SB_W            equ     8
ITEMS_MAX       equ     400
ITEM            equ     256                     ; kind.b, done.b, its text (TEXT_MAX bytes and its 0)
I_KIND          equ     0
I_DONE          equ     1
I_TEXT          equ     2
TEXT_MAX        equ     240
K_TASK          equ     1
K_HEAD          equ     2
K_NOTE          equ     3
FILE_MAX        equ     $20000                  ; (ITEMS_MAX lines of TEXT_MAX and more)
KEY_P           equ     $13
PATH            equ     192

; NovaOS's palette (system/assets.i)
C_WHITE         equ     2
C_ONACCENT      equ     255                     ; text on the accent: white in every look
C_TEXT          equ     7
C_TEXTDIM       equ     8
C_ACCENT        equ     9
C_SEPARATOR     equ     12
C_TRACK         equ     15
C_THUMB         equ     16
C_GREEN         equ     24

        text

; The header NovaOS reads
        dc.l    "NAPP"
        dc.l    event
        dc.w    W,H
        dc.l    title
        dc.l    0
        dc.l    types
        dc.l    icon_pic
        dc.l    menu
        dc.l    keep
        dc.l    APPF_SIZE|APPF_DOCS|APPF_RIGHT|APPK_TOOLS

; D0 = what happened, D1, D2, D3 its values → D0 = the answer
event:  cmp.l   #EV_DRAW,d0
        beq     draw
        cmp.l   #EV_TICK,d0
        beq     tick
        cmp.l   #EV_PRESS,d0
        beq     press
        cmp.l   #EV_KEY,d0
        beq     key
        cmp.l   #EV_SCROLL,d0
        beq     wheel
        cmp.l   #EV_MENU,d0
        beq     menu_chosen
        cmp.l   #EV_FILE,d0
        beq     file
        cmp.l   #EV_OPEN,d0
        beq     open
none:   moveq   #0,d0
        rts
redraw: moveq   #APP_REDRAW,d0
        rts

; Opened: its list read (the one it had, kept with the window, or /system/To Do.todo)
open:   move.w  #W,win_w
        move.w  #H,win_h
        move.w  #-1,sel
        move.w  #-1,editing
        clr.b   field
        bsr     move_old
        tst.l   d1
        beq.s   .new
        tst.b   keep
        beq.s   .new
        lea     keep,a0                         ; (the list at the drive's top, as it was: moved)
        lea     txt_oldtodo,a1
.same:  move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .read
        tst.b   d0
        bne.s   .same
.new:   lea     txt_default,a0
        lea     keep,a1
        bsr     copy_str
.read:  bsr     load
        bra     none

; The list that was at the drive's top before 0.8 moved into /system (there, they are not
; thrown away by mistake); one already there kept as it is
move_old:
        movem.l d0,-(sp)
        move.l  #txt_oldtodo,HOST+HOST_ARG0
        move.l  #txt_default,HOST+HOST_ARG1
        move.l  #HOST_RENAME,HOST+HOST_CMD
        movem.l (sp)+,d0
        rts

; A file opened with it: that list
file:   move.l  d1,a0
        lea     keep,a1
        bsr     copy_str
        move.w  #-1,sel
        bsr     load
        bra     redraw

; Each frame: back in front, the list read again (someone may have written in it)
tick:   move.w  infront,d0
        move.w  d1,infront
        tst.w   d1
        beq     none
        tst.w   d0
        bne.s   .poll
        bsr     load
        bra     redraw
.poll:  addq.w  #1,polled                       ; in front: each second, changed on the drive
        cmp.w   #60,polled                      ; (written by someone else) and nothing being
        blo     none                            ; typed: read again, not written over later
        clr.w   polled
        tst.w   editing
        bpl     none
        tst.b   field
        bne     none
        lea     keep,a0
        lea     fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bmi     none
        lea     fbuf,a0
        bsr     sum_of
        cmp.l   file_sum,d1
        beq     none
        bsr     load
        bra     redraw

; ── The list and its file ───────────────────────────────────────────────────

; The file (keep) read into the items: its headings, tasks and other lines
load:   movem.l d0-d3/a0-a3,-(sp)
        clr.w   n_items
        lea     keep,a0
        lea     fbuf,a1
        move.l  #FILE_MAX-1,d1
        rom     ROM_LOAD
        tst.l   d0
        bpl.s   .read
        moveq   #0,d0                           ; (none yet: an empty list)
.read:  lea     fbuf,a0
        bsr     sum_of                          ; (what it was, to see it changed)
        move.l  d1,file_sum
        clr.b   (a0,d0.l)
        lea     keep,a0                         ; the window's title: the file's name
        bsr     set_title
        lea     fbuf,a2
.line:  tst.b   (a2)
        beq     .done
        cmp.w   #ITEMS_MAX,n_items
        bhs     .done
        lea     line_buf,a1                     ; the line, without its end (what is past its room passed
        move.w  #TEXT_MAX+8,d1                  ; over: not moveq, which takes 128 and more as less than 0)
.cp:    move.b  (a2),d0
        beq.s   .eol
        addq.l  #1,a2
        cmp.b   #10,d0
        beq.s   .eol
        cmp.b   #13,d0
        beq.s   .cp
        tst.w   d1
        beq.s   .cp
        move.b  d0,(a1)+
        subq.w  #1,d1
        bra.s   .cp
.eol:   clr.b   (a1)
        lea     line_buf,a0
.lead:  cmp.b   #' ',(a0)                       ; (spaces before it)
        bne.s   .what
        addq.l  #1,a0
        bra.s   .lead
.what:  tst.b   (a0)
        beq     .line                           ; (an empty line: none)
        moveq   #K_NOTE,d2
        moveq   #0,d3
        cmp.b   #'#',(a0)                       ; # a heading
        bne.s   .nothead
.hash:  cmp.b   #'#',(a0)
        bne.s   .hsp
        addq.l  #1,a0
        bra.s   .hash
.hsp:   cmp.b   #' ',(a0)
        bne.s   .head
        addq.l  #1,a0
        bra.s   .hsp
.head:  moveq   #K_HEAD,d2
        bra.s   .add
.nothead:
        cmp.b   #'-',(a0)                       ; - or * : a task ([ ] or [x] after it)
        beq.s   .dash
        cmp.b   #'*',(a0)
        bne.s   .add
.dash:  cmp.b   #' ',1(a0)
        bne.s   .add
        addq.l  #2,a0
        moveq   #K_TASK,d2
        cmp.b   #'[',(a0)
        bne.s   .add
        cmp.b   #']',2(a0)
        bne.s   .add
        move.b  1(a0),d0
        cmp.b   #' ',d0
        beq.s   .box
        or.b    #$20,d0
        cmp.b   #'x',d0
        bne.s   .add
        moveq   #1,d3
.box:   addq.l  #3,a0
        cmp.b   #' ',(a0)
        bne.s   .add
        addq.l  #1,a0
.add:   move.w  n_items,d0
        bsr     item_ptr                        ; → A3
        move.b  d2,I_KIND(a3)
        move.b  d3,I_DONE(a3)
        lea     I_TEXT(a3),a1
        move.w  #TEXT_MAX-1,d1
.text:  move.b  (a0)+,(a1)+
        dbeq    d1,.text
        tst.w   d1                              ; cut short: not in the middle of a letter (UTF-8)
        bpl.s   .ended
        moveq   #0,d2                           ; (the bytes after a letter's first, at the end)
        move.l  a1,a0
.back:  move.b  -(a0),d0
        move.b  d0,d3
        and.b   #$C0,d3
        cmp.b   #$80,d3
        bne.s   .first
        addq.w  #1,d2
        bra.s   .back
.first: cmp.b   #$C0,d3                         ; (one of more bytes: how many it has)
        bne.s   .ended
        moveq   #2,d3
        btst    #5,d0
        beq.s   .len
        moveq   #3,d3
        btst    #4,d0
        beq.s   .len
        moveq   #4,d3
.len:   addq.w  #1,d2
        cmp.w   d3,d2
        beq.s   .ended                          ; (all of it there)
        move.l  a0,a1                           ; cut: from its first byte
.ended: clr.b   (a1)
        addq.w  #1,n_items
        bra     .line
.done:  move.w  n_items,d0
        cmp.w   sel,d0
        bgt.s   .sel
        move.w  #-1,sel
.sel:   movem.l (sp)+,d0-d3/a0-a3
        rts

; The items written to the file (keep), as Markdown: a heading after an empty line
save:   movem.l d0-d2/a0-a3,-(sp)
        lea     fbuf,a1
        moveq   #0,d2
.each:  cmp.w   n_items,d2
        bhs.s   .write
        move.w  d2,d0
        bsr     item_ptr
        move.b  I_KIND(a3),d0
        cmp.b   #K_HEAD,d0
        bne.s   .nothead
        tst.w   d2
        beq.s   .first
        move.b  #10,(a1)+
.first: lea     txt_hash,a0
        bra.s   .put
.nothead:
        lea     txt_none,a0
        cmp.b   #K_TASK,d0
        bne.s   .put
        lea     txt_open,a0
        tst.b   I_DONE(a3)
        beq.s   .put
        lea     txt_ticked,a0
.put:   bsr     copy_str
        lea     I_TEXT(a3),a0
        bsr     copy_str
        move.b  #10,(a1)+
        addq.w  #1,d2
        bra.s   .each
.write: move.l  a1,d2                           ; its length
        sub.l   #fbuf,d2
        move.l  d2,d0                           ; (what it is now)
        lea     fbuf,a0
        bsr     sum_of
        move.l  d1,file_sum
        lea     keep,a0
        moveq   #MODE_WRITE,d1
        rom     ROM_OPEN
        tst.l   d0
        bmi.s   .done
        move.l  d0,d1
        move.l  d1,-(sp)
        lea     fbuf,a0
        rom     ROM_WRITE
        move.l  (sp)+,d1
        rom     ROM_CLOSE
.done:  movem.l (sp)+,d0-d2/a0-a3
        rts

; → A3: item D0
item_ptr:
        move.l  d0,-(sp)
        and.l   #$FFFF,d0
        lsl.l   #8,d0                           ; (ITEM)
        lea     items,a3
        add.l   d0,a3
        move.l  (sp)+,d0
        rts

; A new item at D0 (those from it moved down one): kind D1, the text A0 → D0 where it is
insert: movem.l d1-d2/a0-a3,-(sp)
        cmp.w   #ITEMS_MAX,n_items
        bhs.s   .full
        move.w  n_items,d2                      ; (from the last down to it: each one place on)
.move:  cmp.w   d0,d2
        ble.s   .room
        movem.l d0/a0,-(sp)
        move.w  d2,d0
        subq.w  #1,d0
        bsr     item_ptr
        move.l  a3,a2
        lea     ITEM(a3),a3
        moveq   #(ITEM/4)-1,d0
.cp:    move.l  (a2)+,(a3)+
        dbf     d0,.cp
        movem.l (sp)+,d0/a0
        subq.w  #1,d2
        bra.s   .move
.room:  bsr     item_ptr
        move.b  d1,I_KIND(a3)
        clr.b   I_DONE(a3)
        lea     I_TEXT(a3),a1
        bsr     copy_str
        addq.w  #1,n_items
.full:  movem.l (sp)+,d1-d2/a0-a3
        rts

; Item D0 taken away (those after it moved up)
remove: movem.l d0-d1/a2-a3,-(sp)
.move:  move.w  d0,d1
        addq.w  #1,d1
        cmp.w   n_items,d1
        bhs.s   .last
        bsr     item_ptr
        lea     ITEM(a3),a2
        moveq   #(ITEM/4)-1,d1
.cp:    move.l  (a2)+,(a3)+
        dbf     d1,.cp
        addq.w  #1,d0
        bra.s   .move
.last:  subq.w  #1,n_items
        movem.l (sp)+,d0-d1/a2-a3
        rts

; Items D0 and D0 + 1 change places
swap_items:
        movem.l d0-d1/a2-a3,-(sp)
        bsr     item_ptr
        lea     ITEM(a3),a2
        moveq   #(ITEM/4)-1,d0
.sw:    move.l  (a3),d1
        move.l  (a2),(a3)+
        move.l  d1,(a2)+
        dbf     d0,.sw
        movem.l (sp)+,d0-d1/a2-a3
        rts

; What is typed: a new item (after the row chosen, or at the end), or the one edited given it
commit: tst.b   field
        beq     .edit
        lea     field,a0                        ; "# …": a heading
        moveq   #K_TASK,d1
        cmp.b   #'#',(a0)
        bne.s   .kind
        moveq   #K_HEAD,d1
.hash:  cmp.b   #'#',(a0)
        bne.s   .sp
        addq.l  #1,a0
        bra.s   .hash
.sp:    cmp.b   #' ',(a0)
        bne.s   .kind
        addq.l  #1,a0
        bra.s   .sp
.kind:  move.w  editing,d0
        bmi.s   .new
        bsr     item_ptr                        ; the one edited: its text (and kind, a heading)
        lea     I_TEXT(a3),a1
        bsr     copy_str
        cmp.b   #K_NOTE,I_KIND(a3)
        beq.s   .kept
        move.b  d1,I_KIND(a3)
.kept:  move.w  #-1,editing
        bra.s   .saved
.new:   move.w  sel,d0
        addq.w  #1,d0
        bne.s   .at
        moveq   #1,d0                           ; (none chosen: at the end of the first part,
.first: cmp.w   n_items,d0                      ; before the second heading)
        bhs.s   .at
        bsr     item_ptr
        cmp.b   #K_HEAD,I_KIND(a3)
        beq.s   .at
        addq.w  #1,d0
        bra.s   .first
.at:    bsr     insert
        move.w  d0,sel
        bsr     show_sel
.saved: clr.b   field
        bsr     save
        rts
.edit:  move.w  sel,d0                          ; nothing typed: the row chosen edited
        bmi.s   .out
        bsr     edit_row
.out:   rts

; Row D0's text into the field, to be edited
edit_row:
        movem.l a0-a1/a3,-(sp)
        move.w  d0,editing
        bsr     item_ptr
        lea     field,a1
        cmp.b   #K_HEAD,I_KIND(a3)
        bne.s   .text
        move.b  #'#',(a1)+
        move.b  #' ',(a1)+
.text:  lea     I_TEXT(a3),a0
        bsr     copy_str
        move.l  #-1,fcur                        ; (the cursor at its end)
        movem.l (sp)+,a0-a1/a3
        rts

; The tasks done taken away
clear_done:
        moveq   #0,d0
.each:  cmp.w   n_items,d0
        bhs.s   .done
        bsr     item_ptr
        cmp.b   #K_TASK,I_KIND(a3)
        bne.s   .next
        tst.b   I_DONE(a3)
        beq.s   .next
        bsr     remove
        bra.s   .each
.next:  addq.w  #1,d0
        bra.s   .each
.done:  move.w  #-1,sel
        move.w  #-1,editing
        bsr     save
        rts

; → D0: the tasks done, D1: all the tasks
counts: movem.l d2-d3/a3,-(sp)
        moveq   #0,d1
        moveq   #0,d3
        moveq   #0,d2
.each:  cmp.w   n_items,d2
        bhs.s   .done
        move.w  d2,d0
        bsr     item_ptr
        cmp.b   #K_TASK,I_KIND(a3)
        bne.s   .next
        addq.l  #1,d1
        tst.b   I_DONE(a3)
        beq.s   .next
        addq.l  #1,d3
.next:  addq.w  #1,d2
        bra.s   .each
.done:  move.l  d3,d0
        movem.l (sp)+,d2-d3/a3
        rts

; ── Drawn ───────────────────────────────────────────────────────────────────

draw:   move.w  d1,win_w
        move.w  d2,win_h
        bsr     fit_top
        lea     field,a0                        ; the field: what is typed, its cursor (the ROM keeps
        moveq   #PAD,d1                         ; it in sight)
        moveq   #7,d2
        bsr     field_w                         ; → D3
        moveq   #FIELD_H,d4
        bsr     letters                         ; (its letters: the cursor no further than its end)
        move.l  fcur,d5
        bmi.s   .atend
        cmp.l   d0,d5
        bls.s   .cursor
.atend: move.l  d0,d5
.cursor:
        rom     ROM_GUIFIELD
        tst.b   field                           ; empty: what to type, dim
        bne.s   .typed
        lea     txt_hint,a0
        move.w  editing,d0
        bmi.s   .hint
        lea     txt_hint_edit,a0
.hint:  moveq   #PAD+10,d1
        moveq   #13,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
.typed: lea     txt_add,a0                      ; Add (or Keep, editing)
        move.w  editing,d0
        bmi.s   .addb
        lea     txt_keep,a0
.addb:  bsr     add_place                       ; → D1 … D4
        moveq   #1,d5
        rom     ROM_GUIBUTTON
        moveq   #0,d1
        moveq   #BAR_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     draw_rows
        bsr     draw_place
        bsr     draw_foot
        bra     none

; → D3: the field's width
field_w:
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #PAD+PAD+ADD_W+8,d3
        rts

; → D1 … D4: Add's place
add_place:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #PAD+ADD_W,d1
        moveq   #7,d2
        moveq   #ADD_W,d3
        moveq   #FIELD_H,d4
        rts

; → D0: the rows there is room for
room_rows:
        moveq   #0,d0
        move.w  win_h,d0
        sub.l   #BAR_H+FOOT_H+4,d0
        divu.w  #ROW_H,d0
        ext.l   d0
        rts

fit_top:
        movem.l d0-d1,-(sp)
        bsr     room_rows
        move.w  n_items,d1
        sub.w   d0,d1
        bpl.s   .most
        moveq   #0,d1
.most:  cmp.w   top,d1
        bge.s   .least
        move.w  d1,top
.least: tst.w   top
        bpl.s   .done
        clr.w   top
.done:  movem.l (sp)+,d0-d1
        rts

; The row chosen scrolled into sight
show_sel:
        movem.l d0-d1,-(sp)
        move.w  sel,d1
        bmi.s   .done
        cmp.w   top,d1
        bge.s   .below
        move.w  d1,top
        bra.s   .done
.below: bsr     room_rows
        sub.w   d0,d1
        addq.w  #1,d1
        cmp.w   top,d1
        ble.s   .done
        move.w  d1,top
.done:  movem.l (sp)+,d0-d1
        rts

; The rows: headings bold with a line, tasks with their boxes (done: dim, struck through), notes dim
draw_rows:
        bsr     room_rows
        move.l  d0,d6
        moveq   #0,d7
        move.w  top,d7
.row:   tst.l   d6
        beq     .done
        cmp.w   n_items,d7
        bhs     .done
        move.l  d7,d2                           ; its top
        sub.w   top,d2
        mulu.w  #ROW_H,d2
        add.l   #BAR_H+2,d2
        move.l  d2,row_y
        move.w  d7,d0
        bsr     item_ptr
        moveq   #0,d5                           ; its ground: chosen, or none
        cmp.w   sel,d7
        bne.s   .plain
        moveq   #1,d5
        moveq   #0,d1
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #SB_W,d3
        moveq   #ROW_H,d4
        lea     txt_none,a0
        rom     ROM_GUILISTROW
.plain: move.b  I_KIND(a3),d0
        cmp.b   #K_HEAD,d0
        beq     .head
        cmp.b   #K_TASK,d0
        beq.s   .task
        lea     I_TEXT(a3),a0                   ; a note: dim
        moveq   #PAD+4,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_TEXTDIM,d3
        bsr     on_chosen
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bra     .next
.task:  moveq   #PAD+6,d1                       ; its box
        move.l  row_y,d2
        addq.l  #3,d2
        moveq   #BOX,d3
        moveq   #BOX,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFRAME
        addq.l  #1,d1
        addq.l  #1,d2
        moveq   #BOX-2,d3
        moveq   #BOX-2,d4
        moveq   #C_WHITE,d5
        tst.b   I_DONE(a3)
        beq.s   .box
        moveq   #C_GREEN,d5
.box:   rom     ROM_GFXFILL
        tst.b   I_DONE(a3)                      ; (done: a tick in it)
        beq.s   .text
        lea     txt_tick,a0
        moveq   #PAD+8,d1
        move.l  row_y,d2
        addq.l  #4,d2
        move.l  #C_ONACCENT,d3
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
.text:  lea     I_TEXT(a3),a0
        move.l  #TEXT_X,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_TEXT,d3
        tst.b   I_DONE(a3)
        beq.s   .col
        moveq   #C_TEXTDIM,d3
.col:   bsr     on_chosen
        moveq   #0,d4
        rom     ROM_GFXTEXT                     ; → D0 after it
        tst.b   I_DONE(a3)                      ; done: struck through
        beq.s   .next
        move.l  d0,d3
        move.l  #TEXT_X,d1
        sub.l   d1,d3
        move.l  row_y,d2
        add.l   #9,d2
        moveq   #1,d4
        moveq   #C_TEXTDIM,d5
        rom     ROM_GFXFILL
        bra.s   .next
.head:  lea     I_TEXT(a3),a0                   ; a heading: bold, a line under it
        moveq   #PAD+4,d1
        move.l  row_y,d2
        addq.l  #4,d2
        moveq   #C_ACCENT,d3
        bsr     on_chosen
        moveq   #STYLE_BOLD,d4
        rom     ROM_GFXTEXT
        moveq   #PAD,d1
        move.l  row_y,d2
        add.l   #ROW_H-1,d2
        moveq   #0,d3
        move.w  win_w,d3
        sub.l   #PAD*2+SB_W,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
.next:  addq.l  #1,d7
        subq.l  #1,d6
        bra     .row
.done:  rts

; D3 white if row D7 is the one chosen (on the accent)
on_chosen:
        cmp.w   sel,d7
        bne.s   .no
        move.l  #C_ONACCENT,d3
.no:    rts

; Where it is in the list: a thin bar at the right
draw_place:
        bsr     room_rows
        move.l  d0,d6
        moveq   #0,d7
        move.w  n_items,d7
        cmp.l   d6,d7
        ble.s   .done
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #SB_W,d1
        moveq   #BAR_H,d2
        moveq   #SB_W,d3
        move.l  d6,d4
        mulu.w  #ROW_H,d4                       ; (its height: D4 stays as it is through the call,
        moveq   #C_TRACK,d5                     ; D0 does not)
        rom     ROM_GFXFILL
        mulu.l  d6,d4
        divu.l  d7,d4
        cmp.l   #12,d4
        bge.s   .big
        moveq   #12,d4
.big:   moveq   #0,d2
        move.w  top,d2
        mulu.l  d0,d2
        divu.l  d7,d2
        add.l   #BAR_H,d2
        addq.l  #2,d1
        moveq   #SB_W-4,d3
        moveq   #C_THUMB,d5
        rom     ROM_GFXFILL
.done:  rts

; At the foot: how many are done, and Clear Done
draw_foot:
        moveq   #0,d7
        move.w  win_h,d7
        sub.l   #FOOT_H,d7
        moveq   #0,d1
        move.l  d7,d2
        moveq   #0,d3
        move.w  win_w,d3
        moveq   #1,d4
        moveq   #C_SEPARATOR,d5
        rom     ROM_GFXFILL
        bsr     counts                          ; "3 of 12 done"
        lea     line_buf,a1
        move.l  d1,-(sp)
        bsr     put_num
        lea     txt_of,a0
        bsr     copy_str
        move.l  (sp)+,d0
        bsr     put_num
        lea     txt_done,a0
        bsr     copy_str
        lea     line_buf,a0
        moveq   #PAD,d1
        move.l  d7,d2
        add.l   #11,d2
        moveq   #C_TEXTDIM,d3
        moveq   #0,d4
        rom     ROM_GFXTEXT
        bsr     clear_place
        lea     txt_clear,a0
        moveq   #0,d5
        rom     ROM_GUIBUTTON
        rts

; → D1 … D4: Clear Done's place
clear_place:
        moveq   #0,d1
        move.w  win_w,d1
        sub.l   #PAD+96,d1
        moveq   #0,d2
        move.w  win_h,d2
        sub.l   #FOOT_H-5,d2
        moveq   #96,d3
        moveq   #22,d4
        rts

; ── Pressed, typed, scrolled ───────────────────────────────────────────────

; Pressed at D1, D2 (D3 the keys held): Add, Clear Done, a task's box, or a row
press:  move.l  d1,d5
        move.l  d2,d6
        move.w  d3,mods
        btst    #5,d3                           ; the right button (MOD_RIGHT): its menu
        bne     right_press
        bsr     add_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notadd
        bsr     commit
        bra     redraw
.notadd:
        bsr     clear_place
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notclear
        bsr     clear_done
        bra     redraw
.notclear:
        moveq   #PAD,d1                         ; the field: its cursor where it is pressed
        moveq   #7,d2
        bsr     field_w
        moveq   #FIELD_H,d4
        rom     ROM_GUIHIT
        tst.l   d0
        beq.s   .notfield
        lea     field,a0
        move.l  d5,d2
        move.l  fcur,d5                         ; (as it is drawn: −1 at its end)
        bpl.s   .hit
        move.l  #$7FFF,d5
.hit:   rom     ROM_GUIFIELDHIT
        move.l  d0,fcur
        bra     redraw
.notfield:
        move.l  d6,d0                           ; a row
        sub.l   #BAR_H+2,d0
        bmi     none
        divu.w  #ROW_H,d0
        bsr     room_rows
        move.l  d6,d1
        sub.l   #BAR_H+2,d1
        divu.w  #ROW_H,d1
        cmp.w   d0,d1
        bhs     none
        add.w   top,d1
        cmp.w   n_items,d1
        bhs.s   .nothing
        move.w  d1,d0
        bsr     item_ptr
        cmp.b   #K_TASK,I_KIND(a3)              ; its box: ticked, or not
        bne.s   .choose
        cmp.l   #PAD+6+BOX+4,d5
        bgt.s   .choose
        not.b   I_DONE(a3)
        and.b   #1,I_DONE(a3)
        bsr     save
        bra     redraw
.choose:
        move.w  sel,d1
        move.w  d0,sel
        btst    #4,mods+1                       ; a double-click on the same row: edited
        beq     redraw
        cmp.w   d0,d1
        bne     redraw
        bsr     edit_row
        bra     redraw
.nothing:
        move.w  #-1,sel                         ; (below the last: none chosen)
        bra     redraw

; The right button (or Ctrl+click): on a row, it chosen and its menu (Mark Done or Not Done, Edit,
; Move Up and Down, Delete); below them the list's (Clear Done, Print)
right_press:
        lea     popup_list,a0
        move.l  d6,d1
        sub.l   #BAR_H+2,d1
        bmi.s   .popup
        divu.w  #ROW_H,d1
        bsr     room_rows                       ; → D0
        cmp.w   d0,d1
        bhs.s   .popup
        add.w   top,d1
        cmp.w   n_items,d1
        bhs.s   .popup
        move.w  d1,sel
        move.w  d1,d0
        bsr     item_ptr
        lea     popup_head,a0
        cmp.b   #K_TASK,I_KIND(a3)
        bne.s   .popup
        lea     popup_open,a0
        tst.b   I_DONE(a3)
        beq.s   .popup
        lea     popup_done,a0
.popup: move.l  #APP_POPUP|APP_REDRAW,d0
        rts

; An item of a menu chosen (D1): Print the menu bar's, the rest those at the pointer
menu_chosen:
        cmp.w   #M_PRINT,d1
        beq     print_list
        cmp.w   #M_CLEAR,d1
        bne.s   .notclear
        bsr     clear_done
        bra     redraw
.notclear:
        move.w  sel,d0
        bmi     none
        bsr     item_ptr
        cmp.w   #M_TICK,d1
        bne.s   .nottick
        not.b   I_DONE(a3)
        and.b   #1,I_DONE(a3)
        bsr     save
        bra     redraw
.nottick:
        cmp.w   #M_EDIT,d1
        bne.s   .notedit
        clr.b   field
        bsr     edit_row
        bra     redraw
.notedit:
        cmp.w   #M_DELETE,d1
        bne.s   .notdel
        move.w  #-1,editing
        clr.b   field
        bsr     remove
        move.w  n_items,d1
        cmp.w   sel,d1
        bgt.s   .still
        subq.w  #1,sel
.still: bsr     save
        bra     redraw
.notdel:
        move.l  #KEY_UP,d2                      ; Move Up and Down: as Cmd+Up and Cmd+Down
        cmp.w   #M_UP,d1
        beq.s   .move
        move.l  #KEY_DOWN,d2
.move:  moveq   #0,d1
        moveq   #MOD_CMD,d3
        bra     key

wheel:  muls.w  #3,d1
        add.w   d1,top
        bra     redraw

; A character (D1), or a key (D1 = 0, D2), D3 the keys held
key:    tst.l   d1
        beq.s   .bs
        btst    #3,d3                           ; (with Cmd: the clipboard's, the field's)
        bne.s   .field
        cmp.l   #' ',d1                         ; Space, nothing typed: the row chosen ticked
        bne.s   .field
        tst.b   field
        bne.s   .field
        move.w  sel,d0
        bmi     none
        bsr     item_ptr
        cmp.b   #K_TASK,I_KIND(a3)
        bne     none
        not.b   I_DONE(a3)
        and.b   #1,I_DONE(a3)
        bsr     save
        bra     redraw
.bs:    cmp.w   #KEY_BACKSPACE,d2               ; Backspace, nothing typed: the row chosen out
        bne.s   .field
        tst.b   field
        beq     .take
.field: lea     field,a0                        ; the field's keys: letters in at its cursor, the
        move.l  #TEXT_MAX,d4                    ; arrows, Backspace, Delete, Cmd+C, X, V (the ROM's)
        move.l  fcur,d5
        rom     ROM_GUIFIELDKEY
        tst.l   d0
        bmi.s   .own
        and.l   #$FFFF,d0
        move.l  d0,fcur
        bra     redraw
.own:   tst.l   d1
        bne     none
.key:   cmp.w   #KEY_P,d2                       ; Cmd+P: printed
        bne.s   .notp
        btst    #3,d3
        bne     print_list
.notp:  cmp.w   #KEY_RETURN,d2
        beq.s   .return
        cmp.w   #KEY_ENTER,d2
        bne.s   .notret
.return:
        bsr     commit
        bra     redraw
.notret:
        cmp.w   #KEY_ESC,d2                     ; Esc: what is typed gone, editing too
        bne.s   .notesc
        clr.b   field
        move.w  #-1,editing
        bra     redraw
.notesc:
        bra.s   .notbs
.take:  move.w  sel,d0                          ; nothing typed: the row chosen taken away
        bmi     none
        move.w  #-1,editing
        bsr     remove
        move.w  n_items,d1
        cmp.w   sel,d1
        bgt.s   .still
        subq.w  #1,sel
.still: bsr     save
        bra     redraw
.notbs: moveq   #-1,d0
        cmp.w   #KEY_UP,d2
        beq.s   .move
        moveq   #1,d0
        cmp.w   #KEY_DOWN,d2
        bne     none
.move:  btst    #3,d3                           ; Cmd: the row moved
        bne.s   .shift
        move.w  sel,d1
        bpl.s   .from
        moveq   #-1,d1
        tst.w   d0
        bpl.s   .from
        move.w  n_items,d1
.from:  add.w   d0,d1
        bmi     none
        cmp.w   n_items,d1
        bhs     none
        move.w  d1,sel
        bsr     show_sel
        bra     redraw
.shift: move.w  sel,d1
        bmi     none
        tst.w   d0
        bpl.s   .downward
        tst.w   d1
        beq     none
        subq.w  #1,d1
        move.w  d1,d0
        bsr     swap_items
        move.w  d1,sel
        bra.s   .moved
.downward:
        move.w  d1,d0
        addq.w  #1,d0
        cmp.w   n_items,d0
        bhs     none
        move.w  d1,d0
        bsr     swap_items
        addq.w  #1,sel
.moved: bsr     show_sel
        bsr     save
        bra     redraw

; ── Printed ─────────────────────────────────────────────────────────────────

; The list on the machine's printer: its name wide at the top, its headings bold, its tasks [ ] and
; [x]; the printout opened, so that the Printer shows it printed
print_list:
        lea     fbuf,a1
        lea     prn_head,a0
        bsr     copy_str
        lea     title,a0
        bsr     copy_str
        lea     prn_title,a0
        bsr     copy_str
        moveq   #0,d2
.each:  cmp.w   n_items,d2
        bhs.s   .sent
        move.w  d2,d0
        bsr     item_ptr
        move.b  I_KIND(a3),d0
        lea     prn_note,a0
        cmp.b   #K_HEAD,d0
        bne.s   .nothead
        lea     prn_headon,a0
        bsr     copy_str
        lea     I_TEXT(a3),a0
        bsr     copy_str
        lea     prn_headoff,a0
        bra.s   .put
.nothead:
        cmp.b   #K_TASK,d0
        bne.s   .text
        lea     prn_open,a0
        tst.b   I_DONE(a3)
        beq.s   .text
        lea     prn_ticked,a0
.text:  bsr     copy_str
        lea     I_TEXT(a3),a0
        bsr     copy_str
        lea     prn_nl,a0
.put:   bsr     copy_str
        addq.w  #1,d2
        bra.s   .each
.sent:  lea     prn_end,a0
        bsr     copy_str
        move.l  #fbuf,HOST+HOST_ARG0
        move.l  a1,d0
        sub.l   #fbuf,d0
        move.l  d0,HOST+HOST_ARG1
        move.l  #HOST_PRNWRITE,HOST+HOST_CMD
        move.l  #title,HOST+HOST_ARG0           ; printed under its name
        move.l  #prn_path,HOST+HOST_ARG1
        move.l  #HOST_PRNEND,HOST+HOST_CMD
        tst.l   HOST+HOST_RESULT
        bmi     none
        lea     prn_path,a0                     ; its .prn beside the PDF: opened, in the Printer
.end:   tst.b   (a0)+
        bne.s   .end
        move.b  #'n',-2(a0)
        move.b  #'r',-3(a0)
        move.b  #'p',-4(a0)
        lea     prn_path,a0
        move.l  #APP_OPEN|APP_RELOAD|APP_REDRAW,d0
        rts

; ── Small things ────────────────────────────────────────────────────────────

; → D1: a sum of the D0 bytes at A0 (each step · 31 + the byte)
sum_of: movem.l d0/d2/a0,-(sp)
        moveq   #0,d1
        tst.l   d0
        beq.s   .done
.byte:  move.l  d1,d2
        lsl.l   #5,d1
        sub.l   d2,d1
        moveq   #0,d2
        move.b  (a0)+,d2
        add.l   d2,d1
        subq.l  #1,d0
        bne.s   .byte
.done:  movem.l (sp)+,d0/d2/a0
        rts

; → D0: the letters (not bytes) of the UTF-8 text A0
letters:
        movem.l d1/a0,-(sp)
        moveq   #0,d0
.byte:  move.b  (a0)+,d1
        beq.s   .done
        and.b   #$C0,d1
        cmp.b   #$80,d1
        beq.s   .byte
        addq.l  #1,d0
        bra.s   .byte
.done:  movem.l (sp)+,d1/a0
        rts

; The character D0 as UTF-8 at A1, A1 after it
utf8:   cmp.l   #$80,d0
        bhs.s   .two
        move.b  d0,(a1)+
        rts
.two:   movem.l d0-d1,-(sp)
        cmp.l   #$800,d0
        bhs.s   .three
        move.l  d0,d1
        lsr.l   #6,d1
        or.b    #$C0,d1
        move.b  d1,(a1)+
        bra.s   .last
.three: move.l  d0,d1
        lsr.l   #8,d1
        lsr.l   #4,d1
        or.b    #$E0,d1
        move.b  d1,(a1)+
        move.l  d0,d1
        lsr.l   #6,d1
        and.b   #$3F,d1
        or.b    #$80,d1
        move.b  d1,(a1)+
.last:  and.b   #$3F,d0
        or.b    #$80,d0
        move.b  d0,(a1)+
        movem.l (sp)+,d0-d1
        rts

; The number D0 (unsigned) at A1, A1 after it
put_num:
        movem.l d0-d2/a0,-(sp)
        lea     num_buf+12,a0
        clr.b   (a0)
.digit: divul.l #10,d2:d0
        add.b   #'0',d2
        move.b  d2,-(a0)
        tst.l   d0
        bne.s   .digit
.copy:  move.b  (a0)+,(a1)+
        bne.s   .copy
        subq.l  #1,a1
        movem.l (sp)+,d0-d2/a0
        rts

; The window's title: the file's name (A0 its path), without .todo
set_title:
        movem.l d0-d1/a0-a1,-(sp)
        move.l  a0,a1
.last:  tst.b   (a1)
        beq.s   .name
        cmp.b   #'/',(a1)+
        bne.s   .last
        move.l  a1,a0
        bra.s   .last
.name:  lea     title,a1
        moveq   #58,d0
.copy:  move.b  (a0)+,d1
        beq.s   .end
        cmp.b   #'.',d1
        beq.s   .end
        move.b  d1,(a1)+
        dbf     d0,.copy
.end:   clr.b   (a1)
        movem.l (sp)+,d0-d1/a0-a1
        rts

; The text A0 into A1, A1 left at its 0
copy_str:
        move.b  (a0)+,(a1)+
        bne.s   copy_str
        subq.l  #1,a1
        rts

; → D0: the bytes of the text A0
length: move.l  a0,-(sp)
        moveq   #-1,d0
.byte:  addq.l  #1,d0
        tst.b   (a0)+
        bne.s   .byte
        move.l  (sp)+,a0
        rts

        data

title:          dc.b    "To Do",0
                ds.b    64
types:          dc.b    "todo",0,0
txt_default:    dc.b    "/system/To Do.todo",0
txt_oldtodo:    dc.b    "/To Do.todo",0
txt_hint:       dc.b    "Something to do (# a heading), then Return",0
txt_hint_edit:  dc.b    "Its text, then Return (Esc: as it was)",0
txt_add:        dc.b    "Add",0
txt_keep:       dc.b    "Keep",0
txt_clear:      dc.b    "Clear Done",0
txt_of:         dc.b    " of ",0
txt_done:       dc.b    " done",0
txt_tick:       dc.b    "v",0
txt_hash:       dc.b    "# ",0
txt_open:       dc.b    "- [ ] ",0
txt_ticked:     dc.b    "- [x] ",0
txt_none:       dc.b    0
prn_head:       dc.b    27,"@",27,"W1",27,"E",0
prn_title:      dc.b    27,"F",27,"W0",13,10,13,10,0
prn_headon:     dc.b    13,10,27,"E",0
prn_headoff:    dc.b    27,"F",13,10,0
prn_open:       dc.b    "  [ ] ",0
prn_ticked:     dc.b    "  [x] ",0
prn_note:       dc.b    "  ",0
prn_nl:         dc.b    13,10,0
prn_end:        dc.b    12,0
        even
; Its menus: in the menu bar, and at the pointer (APP_POPUP)
M_PRINT         equ     1
M_TICK          equ     2
M_EDIT          equ     3
M_UP            equ     4
M_DOWN          equ     5
M_DELETE        equ     6
M_CLEAR         equ     7
menu:   dc.l    txt_menu
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    -1
popup_open:
        dc.w    M_TICK
        dc.l    txt_m_tick
        dc.w    0
        dc.l    0
popup_head:
        dc.w    M_EDIT
        dc.l    txt_m_edit
        dc.w    M_UP
        dc.l    txt_m_up
        dc.w    M_DOWN
        dc.l    txt_m_down
        dc.w    0
        dc.l    0
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    -1
popup_done:
        dc.w    M_TICK
        dc.l    txt_m_untick
        dc.w    0
        dc.l    0
        dc.w    M_EDIT
        dc.l    txt_m_edit
        dc.w    M_UP
        dc.l    txt_m_up
        dc.w    M_DOWN
        dc.l    txt_m_down
        dc.w    0
        dc.l    0
        dc.w    M_DELETE
        dc.l    txt_m_delete
        dc.w    -1
popup_list:
        dc.w    M_CLEAR
        dc.l    txt_clear
        dc.w    M_PRINT
        dc.l    txt_m_print
        dc.w    -1
txt_m_tick:     dc.b    "Mark Done",0
txt_m_untick:   dc.b    "Mark Not Done",0
txt_m_edit:     dc.b    "Edit",0
txt_m_up:       dc.b    "Move Up",0
txt_m_down:     dc.b    "Move Down",0
txt_m_delete:   dc.b    "Delete",0
txt_menu:       dc.b    "List",0
txt_m_print:    dc.b    "Print",9,"Cmd+P",0
        even
icon_pic:       incbin  "todo_icon.bin"

        bss

keep:           ds.b    APP_KEEPSIZE            ; what NovaOS keeps: its file's path
prn_path:       ds.b    264                     ; its printout's path
n_items:        ds.w    1
sel:            ds.w    1                       ; the row chosen (−1 none)
editing:        ds.w    1                       ; the row whose text is in the field (−1 none)
        even
fcur:           ds.l    1                       ; the field's cursor: before its letter fcur (−1 at its end)
top:            ds.w    1
infront:        ds.w    1
polled:         ds.w    1                       ; (frames since the drive was looked at)
file_sum:       ds.l    1                       ; the file's sum as it was read or written
mods:           ds.w    1
win_w:          ds.w    1
win_h:          ds.w    1
row_y:          ds.l    1
num_buf:        ds.b    16
field:          ds.b    TEXT_MAX+8
line_buf:       ds.b    TEXT_MAX+16
items:          ds.b    ITEMS_MAX*ITEM
fbuf:           ds.b    FILE_MAX
        even
